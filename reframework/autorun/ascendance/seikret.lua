local core = require("ascendance.core")
local kit = require("ascendance.kit")
local data = require("ascendance.data.seikret")
local handoff = require("ascendance.seikret_motion")
local notice = require("ascendance.seikret_notice")
local seikret = {}

function seikret.preload(list)
    handoff.preload(list)
    list[#list + 1] = { "via.gui.GUIResource", data.notice.asset }
end

local API = core.api {
    option = { "app.OptionUtil", "getOptionValue(app.Option.ID)" },
    allowed = { "app.PlayerUtil", "isEnablePorterWpChange(app.HunterCharacter)" },
    dkey = { "app.PlayerUtil", "isPorterCallButtonOptionSucess(app.HunterCharacter, System.Boolean)" },
    result = { "app.cHunterContext", "get_CommandResult()" },
    bit_on = { "ace.Bitset", "isOn(System.Int32)" },
    set = { "ace.Bitset", "set(System.Int32, System.Boolean)" },
    riding = { "app.HunterCharacter", "get_IsPorterRiding()" },
    weapon_id = { "app.HunterCharacter", "get_WeaponID()" },
    reserve = { "app.HunterCharacter", "get_ReserveWeaponType()" },
    reserve_id = { "app.HunterCharacter", "get_ReserveWeaponID()" },
    comm = { "app.HunterCharacter", "get_PorterComm()" },
    bound = { "app.mcPorterCommunicator", "get_Binding()" },
    porter = { "app.mcPorterCommunicator", "get_Character()" },
    context = { "app.mcPorterCommunicator", "get_Context()" },
    cancel = { "app.mcPorterCommunicator", "callCancel()" },
    info = { "app.cPorterContext", "get_CommInfo()" },
    move = { "app.cPorterContext", "get_MoveInfo()" },
    call_type = { "app.cPorterMoveInfo", "get_CallType()" },
    order = { "app.cPorterCommunicateInfo", "get_RidersOrder()" },
    called = { "app.cPorterCommunicateInfo", "get_CallRequest()" },
    request = { "app.cPorterCommunicateInfo", "get_CallRequestInfo()" },
    queued = { "app.cPorterCommunicateInfo.cCallRequestInfo", "checkRequest(app.PorterDef.CALL_TYPE)" },
    player = { "app.cPlayerBTableCommandWork", "get_Character()" },
    pending = { "ace.cActionController", "get_NextActionID()" },
    bound_work = { "app.cPlayerBTableCommandWork", "get_IsBindingPorter()" },
    check_pt = { "app.cPorterContext", "checkPtContinueFlag(app.PorterDef.CONTINUE_FLAG)" },
    stand = { "app.CharacterBase", "get_StandState()" },
    owner_position = { "app.PorterCharacter", "getRideOwnerPosition()" },
    accessor = { "app.PorterAIBasicState", "get_Accessor()" },
    character = { "app.PorterAccessor", "get_Character()" },
    mountable = { "app.PorterAIStateAlone", "isMountable()" },
    approach = { "app.PorterAIStateAlone", "updateCallRequest()" },
    turn_motion = { "app.PorterCommonAction.cMotionSetInfo",
        "setMotion(app.cPorterActionBase, System.Nullable`1<via.vec3>, System.Nullable`1<System.Single>)" },
    judge = { "app.btable.PlCommand.cPorterWpChangeStartJudge",
        "judge(app.cPlayerBTableCommandWork, app.btable.PlCommand.cOptionArg)" },
    enter = { "app.PlayerCommonAction.cPorterRideStart", "doEnter()" },
    update = { "app.PlayerCommonAction.cPorterRideStart", "doUpdate()" },
    exit = { "app.PlayerCommonAction.cPorterRideStart", "doExit()" },
    visual = { "app.Weapon.cWeaponMotionSupporter",
        "requestSetMotionID(app.WeaponDef.MOTION_SET_USER, System.UInt32, System.UInt32, System.Single, System.Int32)" },
}

local CHANGE = core.enum("app.PlayerCommand.TYPE", "WEAPON_CHANGE")
local KEY = core.enum("app.PlayerKey.PAD", "WEAPON_CHANGE")
local REQUEST = core.enum("app.PorterDef.CALL_TYPE", "REQ_WP_CHANGE")
local SLIDER = core.enum("app.HunterDef.CONTINUE_FLAG", "OPEN_ITEM_SLIDER")
local NO_RIDE = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_PORTER_RIDE")
local NO_RIDER = core.enum("app.PorterDef.CONTINUE_FLAG", "DISABLE_RIDE_HUNTER")
local GROUND = core.enum("app.CharacterDef.STAND_STATE", "GROUND")
local LONG_PRESS = core.enum("app.Option.ID", "LONG_PRESS_TO_CONFIRM")
local DKEY = core.enum("app.Option.ID", "DKEY_AND_BUTTON_OP")
local DIRECT = core.enum("app.btable.PlCommand.cPorterWpChangeStartJudge.RESULT", "OFF_PORTER_STAY")
local COMMANDS = { CHANGE }
local option, allowed, dkey
local installed, press, active, walking, walk_action

local function valid(p, s)
    return p and core.same(p.hunter, s.hunter) and core.cfg.enabled and not p.event and not p.hurt
        and (not p.health_left or p.health_left > 0) and not p.hunter:call(API.riding)
        and s.comm:call(API.bound) and core.same(s.porter, s.comm:call(API.porter))
        and (s.swapped and p.weapon == s.reserve or not s.swapped and p.weapon == s.weapon
            and s.hunter:call(API.reserve) == s.reserve and s.hunter:call(API.reserve_id) == s.reserve_id)
end

local function ordered(s)
    local order = s.info:call(API.order)
    if order ~= 0 and order & REQUEST == 0 then
        return false
    end

    if s.info:call(API.called) then
        return s.context:call(API.move):call(API.call_type) & REQUEST ~= 0
    end

    return order & REQUEST ~= 0
end

local function cancel_order(s)
    if ordered(s) then
        s.comm:call(API.cancel)
    end
end

local function idle(s)
    local action = core.action(s.hunter, 0, 1)
    if action and core.request_action(s.hunter, 0, 1) then
        core.reset_sub(s.hunter, action)
        return true
    end

    return false
end

local function stop(p)
    local s = active
    active = nil

    if not s then
        return
    end

    if p and core.same(p.hunter, s.hunter) then
        if s.layers then
            handoff.finish(p, s)
        elseif s.comm:call(API.bound) and core.same(s.porter, s.comm:call(API.porter)) then
            cancel_order(s)
        end

        if walking == s and not p.hurt and not p.event then
            idle(s)
        end
    end

    handoff.release(s)
end

function seikret.reset(p)
    press = nil
    stop(p)
    notice.reset()
end

local function start(p, mode)
    local hunter = p.hunter
    local comm = hunter:call(API.comm)
    local porter = comm and comm:call(API.bound) and comm:call(API.porter)
    local context = porter and comm:call(API.context)
    local info = context and context:call(API.info)
    local reserve = hunter:call(API.reserve)
    if not info or not data.take.weapons[reserve] or not data.put_away.weapons[p.weapon]
        or not allowed:call(nil, hunter) or not dkey:call(nil, hunter, false) then
        return nil
    end

    return {
        hunter = hunter,
        weapon = p.weapon,
        weapon_id = hunter:call(API.weapon_id),
        reserve = reserve,
        reserve_id = hunter:call(API.reserve_id),
        comm = comm,
        porter = porter,
        context = context,
        info = info,
        time = 0,
        mode = mode,
    }
end

local function normal(p)
    return p.hunter:call(core.API.hunter_context):call(API.result):get_field("_CommandResultNormal")
end

local function deliver(p, s, held)
    local ground = s.mode == 1 or s.mode == 3

    if held then
        ground = not ground
    end

    if ground then
        active = s
        s.stage = "call"
    end

    normal(p):call(API.set, CHANGE, true)
end

-- PlayerUtil.checkPorterWpChange (0xb18d80). Command 104 in the base game belongs to the item pouch.
function seikret.input(p)
    if not installed or not core.cfg.enabled or p.paused then
        return
    end

    if not p.commands then
        press = nil
        return
    end

    if active and not valid(p, active) then
        stop(p)
    end

    local triggered = p.commands:call(core.API.check_normal, CHANGE) and normal(p):call(API.bit_on, CHANGE)
    if not triggered and not press and not active then
        return
    end

    if active and active.layers then
        handoff.flags(p, active)
    end

    if p.event or p.hurt or p.hunter:call(API.riding) then
        press = nil
        return
    end

    if (triggered or press) and p.hunter:call(core.API.continue_flag, SLIDER) then
        local style = option:call(nil, DKEY)
        if style ~= 1 and style ~= 3 then
            press = nil

            if triggered then
                kit.take_out(p, COMMANDS)
            end

            return
        end
    end

    if triggered and press then
        kit.take_out(p, COMMANDS)
    elseif triggered then
        if active and (active.carrier or active.layers and not active.swapped) then
            kit.take_out(p, COMMANDS)
            return
        end

        local mode = core.cfg.seikret_weapon_switch
        local s = start(p, mode)
        if not s then
            press = nil
            return
        end

        stop(p)
        press = nil

        if mode == 2 then
            return
        end

        if mode == 3 then
            deliver(p, s, false)
            return
        end

        press = s
        kit.take_out(p, COMMANDS)
    end

    local s = press
    if not s then
        return
    end

    local down = kit.key_down(p, KEY)
    if down == nil or not valid(p, s) or not allowed:call(nil, p.hunter) or s.mode ~= core.cfg.seikret_weapon_switch then
        press = nil
        return
    end

    if down then
        s.time = s.time + (p.seconds or p.clock)
        if s.time < data.hold[option:call(nil, LONG_PRESS) + 1] then
            return
        end
    end

    press = nil
    deliver(p, s, down)
end

local function whistling(s)
    local sub = s.hunter:call(core.API.sub_controller):call(core.API.action_object)
    if sub then
        local td = sub:get_type_definition()
        if td:is_a("app.PlayerCommonSubAction.cCallPorter") or td:is_a("app.WpCommonSubAction.cCallPorter") then
            return sub:get_field("_CallType") == 1
        end
    end

    local request = s.info:call(API.request)
    return request and request:call(API.queued, REQUEST)
end

-- PorterAIStateAlone.updateCallRequest (0x7e5710) latches readiness separately from the saddle.
local function approach(s, ai)
    local accessor = ai:call(API.accessor)
    if not accessor or not core.same(s.porter, accessor:call(API.character)) or not s.info:call(API.called)
        or not ordered(s) or not ai:call(API.mountable) or s.porter:call(API.stand) ~= GROUND then
        return
    end

    local a, b = s.porter:call(API.owner_position), core.position(s.porter)
    local x, z = a.x - b.x, a.z - b.z
    if x * x + z * z < data.range_xz * data.range_xz and math.abs(a.y - b.y) < data.range_y then
        s.ready = true
    end
end

local function judge(s, work, result)
    if not core.same(s.hunter, work:call(API.player)) or not ordered(s) then
        return result
    end

    if s.stage ~= "call" then
        return 0
    end

    local called = s.info:call(API.called)
    if called then
        if not s.ready or not work:call(API.bound_work) or s.context:call(API.check_pt, NO_RIDER)
            or s.hunter:call(core.API.continue_flag, NO_RIDE) then
            return 0
        end
    elseif result == 0 then
        return 0
    end

    if not valid(core.player, s) then
        stop(core.player)
        return 0
    end

    if not called or s.porter:call(API.stand) == GROUND then
        handoff.turn(s, called)
    end

    if not called and result == DIRECT then
        local carrier = core.action(s.hunter, 0, 452)
        if not carrier or not handoff.prepare(s, carrier) then
            stop(core.player)
            return 0
        end

        s.stage = "approach"
        return result
    end

    s.stage = "idle"
    return 0
end

local function update_walk(s)
    if s ~= active or not valid(core.player, s) then
        return false
    end

    return handoff.arrived(s)
end

local function walk_tick(s)
    if s == active and s.stage == "walking" then
        local ok, reached = pcall(update_walk, s)
        if not ok then
            core.fail("Seikret approach", reached)
        elseif reached == nil then
            return 0
        elseif reached and idle(s) then
            s.stage = "stand"
            -- The beta ends its own walk action here (cPorterOffWeaponChangeMove.doUpdate, 0x14c9d5d20),
            -- which retail lacks. Ending the borrowed 452 instead goes on to the mount over the idle request,
            -- so it keeps running until the idle takes over.
            return 0
        end

        stop(core.player)
    end

    return 1
end

local function pending(hunter, index)
    local id = hunter:call(core.API.base_controller):call(API.pending)
    return id and id:get_field("_Category") == 0 and id:get_field("_Index") == index
end

local function advance(p, s)
    if not valid(p, s) then
        return false
    end

    if s.stage == "call" then
        return ordered(s) or whistling(s)
    end

    if not s.layers and not ordered(s) then
        return false
    end

    if s.stage == "approach" then
        return pending(p.hunter, 452)
    end

    if s.stage == "walking" then
        return true
    end

    if s.stage == "idle" then
        if not idle(s) then
            return false
        end

        s.stage = "stand"
        return true
    end

    if walking == s then
        return true
    end

    if s.stage == "stand" and (p.category ~= 0 or p.index ~= 1) then
        return pending(p.hunter, 1)
    end

    local sub, index = core.live_action(p.hunter, true)
    if sub ~= 0 or index ~= 1 then
        return false
    end

    if s.stage == "stand" then
        s.turn_action = nil
        cancel_order(s)
        s.stage = "exchange"
        return handoff.begin(p, s)
    end

    local result = handoff.progress(p, s)
    if result == "done" then
        if s.swapped or s.hunter:call(core.API.weapon_type) ~= s.weapon or s.hunter:call(API.weapon_id) ~= s.weapon_id then
            return false
        end

        local result = handoff.swap(p, s)
        core.guard("weapon change", notice.swapped, s.hunter)
        return result
    end

    return result ~= "interrupted"
end

function seikret.late(p)
    if active and not p.paused and not core.guard("Seikret handoff", advance, p, active) then
        stop(p)
    end

    notice.update(p)
end

local function hook(type_name, method, pre, post)
    sdk.hook(sdk.find_type_definition(type_name):get_method(method), pre, post)
end

function seikret.install()
    option = sdk.find_type_definition("app.OptionUtil"):get_method(API.option)
    local util = sdk.find_type_definition("app.PlayerUtil")
    allowed, dkey = util:get_method(API.allowed), util:get_method(API.dkey)

    hook("app.PorterAIStateAlone", API.approach, function(args)
        if active and active.stage == "call" and not active.ready then
            thread.get_hook_storage().approach = sdk.to_managed_object(args[2])
        end
    end, function(ret)

        local ai = thread.get_hook_storage().approach
        if active and ai then
            core.guard("Seikret arrival", approach, active, ai)
        end

        return ret
    end)

    hook("app.btable.PlCommand.cPorterWpChangeStartJudge", API.judge, function(args)
        if active and not active.layers then
            thread.get_hook_storage().switch_work = sdk.to_managed_object(args[3])
        end
    end, function(ret)

        local work = thread.get_hook_storage().switch_work
        if active and work then
            local result = core.guard("Seikret start", judge, active, work, sdk.to_int64(ret) & 0xFFFFFFFF)
            if result then
                return sdk.to_ptr(result)
            end
        end

        return ret
    end)

    hook("app.PorterCommonAction.cMotionSetInfo", API.turn_motion, function(args)
        local s = active
        if s and s.turn_action and core.same(s.turn_action, sdk.to_managed_object(args[3]))
            and core.guard("Seikret turn", handoff.combat_turn, s) then
            thread.get_hook_storage().turned = true
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(ret)

        return thread.get_hook_storage().turned and sdk.to_ptr(1) or ret
    end)

    -- Only the local on-foot approach borrows 452's navigation component. Never advance to STEP or MOUNT.
    local carrier = "app.PlayerCommonAction.cPorterRideStart"
    hook(carrier, API.enter, function(args)
        if active and active.stage == "approach" and core.same(active.carrier, sdk.to_managed_object(args[2])) then
            walking, walk_action = active, active.carrier
            thread.get_hook_storage().enter_walk = true

            if core.guard("Seikret navigation", handoff.walk, active) then
                active.stage = "walking"
            else
                stop(core.player)
            end

            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(ret)

        if thread.get_hook_storage().enter_walk then
            return sdk.to_ptr(0)
        end

        return ret
    end)

    hook(carrier, API.update, function(args)
        if walking and core.same(walk_action, sdk.to_managed_object(args[2])) then
            thread.get_hook_storage().walk_result = walk_tick(walking)
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(ret)

        local result = thread.get_hook_storage().walk_result
        if result then
            return sdk.to_ptr(result)
        end

        return ret
    end)

    hook(carrier, API.exit, function(args)
        if walking and core.same(walk_action, sdk.to_managed_object(args[2])) then
            local s = walking
            walking, walk_action = nil, nil
            handoff.release(s)

            if active == s and s.stage ~= "stand" then
                stop(core.player)
            end

            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    installed = true
    core.guard("weapon change display", notice.install)

    if API.visual then
        hook("app.Weapon.cWeaponMotionSupporter", API.visual, function(args)
            if active and active.layers then
                core.guard("Seikret model", handoff.sub_state, active, args)
            end
        end)
    end
end

return seikret
