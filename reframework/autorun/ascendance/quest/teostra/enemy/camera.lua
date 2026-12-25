local core = require("ascendance.core")
local camera = {}
local active, installed, make_key, range_type

local methods = {
    request = { "app.CameraManager", "get_PlCameraRequest()" },
    weak = { "app.cPlayerCameraGlobalRequest", "isRequestedWeakLockon(app.TARGET_ACCESS_KEY)" },
    key = { "app.TargetAccessKeyUtil", "makeTargetAccessKey(app.CharacterBase)" },
    track = { "app.EnemyCharacter.cMotionSupporter", "get_CameraMotionSeq()" },
    ground = { "app.motion_track.EnemyCamera", "get_LockonIncludeGround()" },
    update = { "app.mcCam_Lockon", "updateMain()" },
    setting = { "app.mcCam_Lockon", "get_Setting()" },
    set = { "app.mcCam_Lockon", "set_Setting(app.mcCam_Lockon.cSetting)" },
    init = { "app.mcCam_Lockon.cSetting", ".ctor()" },
    character = { "app.EnemyAccessor", "get_Character()" },
    holder = { "app.EnemyAccessor", "get_ContextHolder()" },
}

local api = core.api(methods)

local fields = {
    "_AimAddRange",
    "_SmoothTimeScale",
    "_AccelerateLimit",
    "_BreakLimit",
    "_BreakPadThreshold",
    "_BreakAreaMoveTime",
    "_CoreTrackRange",
    "_RangeOutThreshold",
    "_TerrainCheckDeg",
    "_TerrainCheckSmoothRate",
}

local function owned(t)
    local b = t.b
    return b.allowed() and core.same(t.character, b.accessor:call(api.character))
        and core.same(b.holder, b.accessor:call(api.holder))
end

-- The only ground requests are bank 2, motions 28, 31 and 35. Their pitch windows coincide.
local function requested(t)
    local support = t.character:get_field("_EmMotionSupporter")
    local track = support and support:call(api.track)
    if not track or not track:call(api.ground) then
        return false
    end

    local manager = sdk.get_managed_singleton("app.CameraManager")
    local request = manager and manager:call(api.request)
    return request and request:call(api.weak, make_key:call(nil, t.character))
end

-- Requests last until CameraManager.lateUpdate clears them at 0x4ff837a, after the lock-on update.
local function apply(t, lock)
    local player = lock:get_field("_PlCamera")
    if not player or not core.same(player:get_field("_MiniComponents"):get_field("Lockon"), lock)
        or not core.same(lock:get_field("_TargetEmCharacter"), t.character) or not owned(t) or not requested(t) then
        return
    end

    local original = lock:call(api.setting)
    if not original or core.same(original, t.setting) then
        return
    end

    for _, field in ipairs(fields) do
        t.setting:set_field(field, original:get_field(field))
    end

    local frame = thread.get_hook_storage()
    frame.original, frame.lock, frame.t = original:add_ref(), lock, t
    lock:call(api.set, t.setting)
end

local function before(args)
    local t = active
    if t then
        core.guard("Teostra pitch", apply, t, sdk.to_managed_object(args[2]))
    end
end

local function finish(frame)
    if core.same(frame.lock:call(api.setting), frame.t.setting) then
        frame.lock:call(api.set, frame.original)
    end
end

local function after(result)
    local frame = thread.get_hook_storage()
    if frame.original then
        core.guard("Teostra camera", finish, frame)
        frame.original:release()
    end

    return result
end

function camera.install()
    if installed then
        return true
    end

    for name, pair in pairs(methods) do
        assert(api[name], pair[2])
    end

    local settings = assert(sdk.find_type_definition("app.mcCam_Lockon.cSetting"))

    for _, field in ipairs(fields) do
        assert(settings:get_field(field), field)
    end

    assert(sdk.find_type_definition("app.PlayerCameraController"):get_field("_MiniComponents"))
    make_key = assert(sdk.find_type_definition(methods.key[1]):get_method(api.key))
    range_type = assert(sdk.find_type_definition("via.Range"))
    sdk.hook(sdk.find_type_definition(methods.update[1]):get_method(api.update), before, after)
    installed = true
    return true
end

function camera.bind(b, character)
    assert(installed and not active and core.same(b.character, character))
    local pitch = ValueType.new(range_type)
    pitch:set_field("s", -5.0)
    pitch:set_field("r", 10.0)
    local setting = assert(sdk.create_instance("app.mcCam_Lockon.cSetting"))
    setting:call(api.init)
    setting:set_field("_PitchRange", pitch)
    active = { b = b, character = character, setting = setting:add_ref() }
    return true
end

function camera.unbind(b)
    if not active or active.b ~= b then
        return false
    end

    active.setting:release()
    active = nil
    return true
end

return camera
