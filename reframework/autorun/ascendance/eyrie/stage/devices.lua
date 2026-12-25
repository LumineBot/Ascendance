local core = require("ascendance.core")
local data = require("ascendance.eyrie.data.eyrie").devices
local M = {}

local HOST = core.enum("app.FieldDef.STAGE", "ST405")
local ABNORMAL = core.enum("app.EnvironmentType.ENVIRONMENT", "ABNORMAL")
local FERTILITY = core.enum("app.EnvironmentType.ENVIRONMENT", "FERTILITY")
local STONES = core.enum("app.EffectID_Common.ID", "GIMMICK_COMMON_EX0")

local API = core.api {
    scene = { "via.SceneManager", "get_CurrentScene()" },
    find = { "via.Scene", "findGameObject(System.Guid)" },
    valid = { "via.GameObject", "get_Valid()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    count = { "via.motion.Motion", "getLayerCount()" },
    controller = { "app.cEffectController", ".ctor(via.GameObject)" },
    play = { "app.cEffectController", "playEffect(app.EffectID_Common.ID, via.GameObject, app.cEffectOverwriteParams)" },
    destroy = { "app.cEffectController", "destroy()" },
    parameter = { "via.effect.script.CreatedEffectContainer", "setExternParameter(System.String, System.Single)" },
    finish = { "via.effect.script.CreatedEffectContainer", "finishAll()" },
    phase = { "app.EnvironmentManager", "getEnvironmentType(app.FieldDef.STAGE, System.UInt32)" },
    transition = { "app.EnvironmentManager", "getEnvTransitionRate(app.FieldDef.STAGE, System.UInt32)" },
}

local travel, stones, muzzle, owner, controller, effect, idle

local function guid(words)
    local value = ValueType.new(sdk.find_type_definition("System.Guid"))

    for i, word in ipairs(words) do
        value:write_dword((i - 1) * 4, word)
    end

    return value
end

function M.install(context)
    travel = context
    stones = guid(data.guid)
    muzzle = guid(data.muzzle)
end

function M.reset()
    if idle then
        idle:release()
        idle = nil
    end

    if effect then
        if owner:call(API.valid) then
            effect:call(API.finish)
        end

        effect:release()
        effect = nil
    end

    if controller then
        controller:call(API.destroy)
        controller:release()
        controller = nil
    end

    if owner then
        owner:release()
        owner = nil
    end
end

local function find(key)
    local scene = sdk.find_type_definition("via.SceneManager"):get_method(API.scene):call(nil)
    local object = scene and scene:call(API.find, key)
    return object and object:call(API.valid) and object
end

-- GM909 starts its muzzle idle before the STORY_001420 slinger check.
local function idle_motion()
    if idle then
        if idle:call(API.valid) then
            return
        end

        idle:release()
        idle = nil
    end

    local object = find(muzzle)
    local motion = object and object:call(API.component, sdk.typeof("via.motion.Motion"))
    if not motion or motion:call(API.count) == 0 then
        return
    end

    local layer = motion:call(core.API.layer, 0)
    if layer and layer:call(core.API.layer_bank) == data.bank and layer:call(core.API.layer_motion) == data.motion then
        idle = object:add_ref()
    elseif layer then
        layer:call(core.API.change_motion, data.bank, data.motion, 0.0)
    end
end

local function play()
    if not owner then
        local object = find(stones)
        if not object then
            return
        end

        owner = object:add_ref()
        controller = sdk.create_instance("app.cEffectController"):add_ref()
        controller:call(API.controller, owner)
    end

    local created = controller:call(API.play, STONES, nil, nil)
    if created then
        effect = created:add_ref()
        effect:call(API.parameter, "PROCESS", 0.0)
        effect:call(API.parameter, "NOISE", 0.0)
    end
end

function M.update()
    local fields = core.cfg.enabled and travel.active() and sdk.get_managed_singleton("app.MasterFieldManager")
    if not fields or fields:call(core.API.stage) ~= HOST then
        M.reset()
        return
    end

    if owner and not owner:call(API.valid) then
        M.reset()
    end

    idle_motion()

    if not effect then
        play()
    end

    local manager = effect and sdk.get_managed_singleton("app.EnvironmentManager")
    if not manager then
        return
    end

    -- FlyStone_MR.ExternLinerUpdate (0x45e260). The NOISE callback is ST104-only.
    local phase = manager:call(API.phase, HOST, data.mask)
    if phase == ABNORMAL or phase == FERTILITY then
        local rate = math.max(0.0, math.min(1.0, manager:call(API.transition, HOST, data.mask)))
        effect:call(API.parameter, "PROCESS", phase == FERTILITY and 1.0 - rate or rate)
    end
end

return M
