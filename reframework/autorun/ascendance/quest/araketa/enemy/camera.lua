local core = require("ascendance.core")
local camera = {}

local bindings = {
    em = { "app.cEnemyContextHolder", "get_Em()" },
    enable = { "app.cEnemyContext", "onContinueFlag(app.EnemyDef.CONTINUE_FLAG)" },
    rotate = { "app.mcCam_Lockon", "getTargetRotationDegree(via.vec2)" },
    pitch = { "app.mcCam_Lockon.cSetting", "get_PitchRange()" },
    frame = { "via.Application", "get_FrameCount()" },
}

local API = core.api(bindings)
local disable = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_TARGET_CAMERA")
local pending, installed
local ranges = {}
local rangeType, frame

local function owner(entry)
    return entry and ranges[entry.row] == entry and entry.row.owns(entry.row.character)
end

-- 0x6a68492 returns via.vec2 through args[1]. The receiver is in r8.
local function before(args)
    local entry = pending
    if not owner(entry) or frame:call(nil) - entry.frame > 1 then
        pending = nil
        return
    end

    local target = sdk.to_managed_object(args[3])
    local controller = target:get_field("_PlCamera")
    if controller and core.same(controller:get_field("_MiniComponents"):get_field("Lockon"), target) then
        local setting = target:get_field("_Setting")
        local storage = thread.get_hook_storage()
        storage.pitch = setting:call(API.pitch)
        storage.setting = setting
        setting:set_field("_PitchRange", entry.range)
    end
end

local function after(value)
    local storage = thread.get_hook_storage()
    if storage.setting then
        storage.setting:set_field("_PitchRange", storage.pitch)
    end

    return value
end

local function install()
    assert(rangeType and disable and thread.get_hook_storage)
    assert(sdk.find_type_definition("app.PlayerCameraController"):get_field("_MiniComponents"))

    for key in pairs(bindings) do
        assert(API[key], "missing camera binding " .. key)
    end

    if not installed then
        frame = sdk.find_type_definition(bindings.frame[1]):get_method(API.frame)

        sdk.hook(sdk.find_type_definition(bindings.rotate[1]):get_method(API.rotate), function(args)
            if pending then
                core.guard("Araketa camera", before, args)
            end
        end, after)

        installed = true
    end
end

function camera.prepare()
    rangeType = sdk.find_type_definition("via.Range")
    local ok, reason = pcall(install)
    if not ok then
        return nil, reason
    end

    return true
end

function camera.request(row, key, start, span)
    if not row.owns(row.character) then
        return
    end

    if key == "DisableTargetCamera" then
        row.holder:call(API.em):call(API.enable, disable)
    elseif key == "EnemyCamera" then
        local entry = ranges[row]
        if not entry or entry.start ~= start or entry.span ~= span then
            local range = ValueType.new(rangeType)
            range:set_field("s", start)
            range:set_field("r", span)
            entry = { row = row, start = start, span = span, range = range }
            ranges[row] = entry
        end

        entry.frame = frame:call(nil)
        pending = entry
    end
end

function camera.cleanup(row)
    if pending and pending.row == row then
        pending = nil
    end

    ranges[row] = nil
end

function camera.finish(row, key)
    if key == "EnemyCamera" then
        camera.cleanup(row)
    end
end

return camera
