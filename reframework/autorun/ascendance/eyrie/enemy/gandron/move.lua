local core = require("ascendance.core")
local M = {}

local API = core.api {
    enter = { "app.PlayerCommonAction.cBarrelBombLLiftBase", "doEnter()" },
    update = { "app.PlayerCommonAction.cBarrelBombLLiftBase", "doUpdate()" },
    exit = { "app.PlayerCommonAction.cBarrelBombLLiftBase", "doExit()" },
    adjust = { "app.cGunnerAimAdjustParam", ".ctor()" },
    cog = { "app.cConstantSpeedValue", ".ctor()" },
    town = { "app.HunterCharacter", "get_IsInLifeArea()" },
    context = { "app.HunterCharacter", "get_HunterContext()" },
    area = { "app.cHunterContext", "get_LifeAreaInfo()" },
    game = { "app.cHunterLifeAreaInfo", "get_IsBombGameZone()" },
    flag = { "app.HunterCharacter", "checkHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    command = { "app.HunterCharacter", "onHunterBTableCommandFlag(app.HunterDef.BTABLE_COMMAND_FLAG)" },
}

local MOVE = "app.PlayerCommonAction.cBarrelBombLMove"
local AIM = "app.PlayerCommonAction.cBarrelBombLAimMove"
local STOP = "app.PlayerCommonAction.cBarrelBombLMoveStop"
local PORTER = core.enum("app.HunterDef.CONTINUE_FLAG", "PORTER_CALL_REQUEST")
local KEEP = core.enum("app.HunterDef.CONTINUE_FLAG", "BOMB_L_NO_PUT_AWAY")
local PUT = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "BOMB_L_FORCE_PUT")
local AWAY = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "BOMB_L_FORCE_PUT_AWAY")
local NORMAL = core.enum("ace.ActionDef.ENTER_RESULT", "NORMAL")
local SKIP = core.enum("ace.ActionDef.ENTER_RESULT", "SKIP_UPDATE")
local CONTINUE = core.enum("ace.ActionDef.UPDATE_RESULT", "CONTINUE")
local END = core.enum("ace.ActionDef.UPDATE_RESULT", "END")

local active = {}

-- cGm043LiftBase.doUpdate (0x907f16c). Both commands lead to LiftEnd.
function M.update(hunter)
    local area = hunter:call(API.town) and hunter:call(API.context):call(API.area)
    if area and not area:call(API.game) or hunter:call(API.flag, PORTER) then
        hunter:call(API.command, hunter:call(API.flag, KEEP) and PUT or AWAY)
    end
end

local function release(s)
    for field, value in pairs(s.previous) do
        s.action:set_field(field, value)
    end

    for _, ref in ipairs(s.refs) do
        ref:release()
    end

    s.action:release()
end

function M.reset()
    for id, s in pairs(active) do
        if s then
            -- doExit can arrive after the carry was interrupted.
            active[id] = false
            release(s)
        end
    end
end

local function replace(s, field, value)
    s.previous[field] = assert(s.action:get_field(field):add_ref())
    s.refs[#s.refs + 1] = s.previous[field]
    s.refs[#s.refs + 1] = value:add_ref()
    s.action:set_field(field, value)
end

local function prepare(s, kind, config)
    local action = s.action
    local old = s.previous
    old._IsConst = action:get_field("_IsConst")
    old._IsReplicaWaitGmCreate = action:get_field("_IsReplicaWaitGmCreate")
    old._IsReplicaNoBomb = action:get_field("_IsReplicaNoBomb")
    action:set_field("_IsReplicaWaitGmCreate", false)
    action:set_field("_IsReplicaNoBomb", false)

    if kind == MOVE then
        old._Phase = action:get_field("_Phase")
        old._TurnSpeed = action:get_field("_TurnSpeed")
        action:set_field("_TurnSpeed", config.turn)
    elseif kind == AIM then
        old._MoveDir = action:get_field("_MoveDir")
        old._IntoSkipZoneDir = action:get_field("_IntoSkipZoneDir")
        old._PrevInputDir = action:get_field("_PrevInputDir")

        for field, value in pairs(config.aim) do
            old[field] = action:get_field(field)
            action:set_field(field, value)
        end

        local adjust = sdk.create_instance("app.cGunnerAimAdjustParam")
        adjust:call(API.adjust)

        for field, value in pairs(config.adjust) do
            adjust:set_field(field, value)
        end

        local cog = sdk.create_instance("app.cConstantSpeedValue")
        cog:call(API.cog)
        replace(s, "_AimAdjustParam", adjust)
        replace(s, "_CogTurnY", cog)
    end
end

function M.install(config, callbacks)
    local base = sdk.find_type_definition("app.PlayerCommonAction.cBarrelBombLLiftBase")

    local function dispatch(action, phase)
        local id = action:get_address()
        local s = active[id]

        if phase == "enter" then
            local kind = action:get_type_definition():get_full_name()
            if kind ~= MOVE and kind ~= AIM and kind ~= STOP then
                return
            end

            if s then
                release(s)
            end

            active[id] = false
            local hunter = callbacks.claim(action, phase)
            if not hunter then
                active[id] = nil
                return
            end

            s = { action = action:add_ref(), owner = hunter:get_address(), previous = {}, refs = {}, ready = false }
            active[id] = s
            prepare(s, kind, config)

            if callbacks.enter(action, hunter) == false or active[id] ~= s then
                return SKIP
            end

            s.ready = true
            return NORMAL
        end

        if s == nil then
            return
        end

        if phase == "exit" then
            active[id] = nil

            if s then
                release(s)
                local hunter = callbacks.claim(action, phase)
                if hunter and hunter:get_address() == s.owner then
                    callbacks.exit(action, hunter)
                end
            end

            return true
        end

        if not s or not s.ready then
            return END
        end

        s.ready = false
        local hunter = callbacks.claim(action, phase)
        if not hunter or hunter:get_address() ~= s.owner or callbacks.update(action, hunter) == false or active[id] ~= s then
            return END
        end

        M.update(hunter)
        s.ready = true
        return CONTINUE
    end

    local function hook(phase)
        sdk.hook(base:get_method(API[phase]), function(args)
            if not next(active) and not callbacks.carrying() then
                return
            end

            local action = sdk.to_managed_object(args[2])
            local id = action:get_address()
            local claimed = phase ~= "enter" and active[id] ~= nil
            local result = core.guard("Eyrie carry " .. phase, dispatch, action, phase)
            if result ~= nil or claimed or active[id] ~= nil then
                if phase ~= "exit" then
                    thread.get_hook_storage().result = result or (phase == "enter" and SKIP or END)
                end

                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end, function(ret)

            if not next(active) then
                return ret
            end

            local result = thread.get_hook_storage().result
            return result and sdk.to_ptr(result) or ret
        end)
    end

    hook("enter")
    hook("update")
    hook("exit")
end

return M

