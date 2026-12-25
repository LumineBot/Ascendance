local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local bracer = require("ascendance.player.common.bracer")
local motions = require("ascendance.motions")
local weapon = require("ascendance.player.wpcommon.weapon")
local power = require("ascendance.player.wp06.power")
local rush = require("ascendance.player.wp06.rush")
local charge = {}

local API = core.api {
    rate = { "app.cHunterWp06Handling", "get_ChargeTimeRate()" },
    give_up = { "app.HunterCharacter", "requestGiveUpRidePorter()" },
    flag = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    status = { "app.HunterCharacter", "onHunterStatusFlag(app.HunterDef.STATUS_FLAG)" },
    enable = { "app.HunterCharacter", "onWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    turn = { "app.Wp06Action.cFinishStingerChargeBase", "checkAimTurnState()" },
    rotate = { "app.HunterCharacter", "rotateAimTurnLook(System.Single)" },
    keep = { "app.cHunterWeaponHandlingBase", "set_IsParryInfoContinue(System.Boolean)" },
    parry = { "app.cHunterWeaponHandlingBase", "get_ParryState()" },
    target = { "app.cHunterWeaponHandlingBase", "get_ParryTarget()" },
    valid = { "via.GameObject", "get_Valid()" },
    next_arg = { "app.cHunterContext", "get_NextActionArg()" },
    mark = { "app.cHunterActionArg", "setMarkedObject(via.GameObject, app.HunterDef.MARKED_OBJECT_TYPE, System.Int32)" },
    face = { "app.cHunterActionBase", "startAngleYRotToTarget(via.vec3, System.Single, app.mcAngleYRotator.SET_TYPE, via.curve.EaseType)" },
    init = { "app.WpCommonActions.cParryCloseMove", ".ctor()" },
    attach = { "app.cHunterActionBase", "setCharacter(app.CharacterBase)" },
    begin = { "app.WpCommonActions.cParryCloseMove", "doEnter()" },
    update = { "app.WpCommonActions.cParryCloseMove", "doUpdate()" },
    finish = { "app.WpCommonActions.cParryCloseMove", "doExit()" },
    carrier = { "app.Wp06Action.cStrongStab", "doUpdate()" },
}

local hit = core.enum("app.HunterDef.PARRY_STATE", "HIT")
local success = core.enum("app.HunterDef.PARRY_STATE", "SUCCESS")
local enemy = core.enum("app.HunterDef.MARKED_OBJECT_TYPE", "ENEMY")
local cubic = core.enum("via.curve.EaseType", "OutCubic")
local no_call = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_PORTER_CALL")
local no_ride = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_PORTER_RIDE")
local no_flow = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_FLOW")
local armor = core.enum("app.HunterDef.STATUS_FLAG", "HYPER_ARMOR")
local dash = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP06_CAN_DIR4_GUARD_DASH")
local before = "attack guard aim dodge sheathe step slinger whetstone walk"
local windup, blow, close, stab = "cBoostAction", "cBoostActionAttack", "cParryCloseMove", "cParryCloseStrongStab"
local dodge = kit.set("cDodge", "cDodgeFront", "cDodgeLeft", "cDodgeRight", "cDodgeBack", "cDodgeBackLong")

local function filters(wp, p, level)
    for i = 1, #wp.data.param.BoostActionChargeTimes do
        wp.filters[10 + i], wp.filters[32 + i] = i == level, i == level
    end

    if level and level > 0 then
        kit.filter(p, 10 + level, 0)
        kit.filter(p, level, 1)
    end
end

-- cBoostActionChargeLvUp.doEnter (0x60f6295), wpEX06_00_mex.
local function prepare(wp, p, s)
    local first = s.level >= 2 and 6 or 8
    if s.upper or s.prepared == first then
        return
    end

    s.prepared = first
    wp.play_upper(p, s, first)
end

-- cBoostAction.checkAimTurnState and cFinishStingerChargeBase.checkAimTurnState share the same yaw test.
local function turn(wp, p, s)
    local action = s.turn_action
    local state = action:call(API.turn)
    if state == 1 or state == 2 then
        wp.replace(s, action, "_TurnState", state)

        if s.motion ~= 12 + state then
            wp.play(p, s, 12 + state)
        end
    elseif state == 4 and math.abs(action:get_field("_AimTurnDiffYawRad")) > math.rad(s.move.AimTurnThresholdDeg) then
        if s.motion == 13 or s.motion == 14 then
            p.hunter:call(API.rotate, 1.0)
        end
    elseif s.motion == 13 or s.motion == 14 or s.motion == 10 and motions.over(p) then
        wp.replace(s, action, "_TurnState", 0)
        wp.play(p, s, 11)
    end
end

local function held(p)
    return core.held("boost_action") or core.held("pad_boost_action") or core.default_action_pad()
        and (core.keep(p, "KEEP_ATTACK_SP_B") or core.keep(p, "KEEP_ATTACK_00") or core.keep(p, "KEEP_ATTACK_01"))
end

-- cBoostAction.doUpdate (0xdc8280), updateBoostActionChargeTimer (0xdc87a0).
local function tick(wp, p, s)
    p.hunter:call(API.flag, no_call)
    p.hunter:call(API.flag, no_ride)
    local param = wp.data.param
    s.time = s.time + (p.seconds or 0)
    local threshold = param.BoostActionChargeTimes[s.level + 1]
    if threshold then
        local left = threshold / p.handling:call(API.rate) - s.time
        if s.level > 0 and left <= param.BoostActionChargeLvUpMotPrePlayTime then
            prepare(wp, p, s)
        end

        if left <= 0 then
            s.level = s.level + 1
            bracer.effect("PL_GAUNTLET_BOOST_TRIGGER")

            if s.level == #param.BoostActionChargeTimes then
                power.add(wp, p, param.PowerGuard_VersusGuardPower_M, true)
            end
        end
    end

    if s.upper and motions.sub_over(p, 0, wp.data.bank, s.upper) then
        wp.end_upper(p, s)
    end

    filters(wp, p, s.level)
    local m = wp.tracks(p)
    if not s.ready and (s.motion ~= 10 or kit.key_at(m and m.phase, p.frame) == "PHASE_2") then
        s.ready = true
        power.add(wp, p, param.PowerGuard_VersusGuardPower_S, true)
    end

    if s.time >= param.BoostActionChargeLimitTime or s.ready and not held(p) then
        s.released = true
    elseif s.ready then
        turn(wp, p, s)
    end
end

local function offset(wp, p, s)
    if not s.parried and p.handling:call(API.parry) == hit then
        s.parried = true
        power.add(wp, p, wp.data.param.PowerGuard_VersusGuardPower_L, true)
    end
end

local function follow(wp, p, s)
    if not s.dash then
        local move = sdk.create_instance("app.WpCommonActions.cParryCloseMove"):add_ref()
        move:call(API.init)
        move:call(API.attach, p.hunter)
        move:set_field("_CameraResetMoveTime", s.move.CameraResetMoveTime)
        move:set_field("_InputTurnSpeed", s.move.InputTurnSpeed)
        move:set_field("_HomingTurnSpeed", s.move.HomingTurnSpeed)
        move:set_field("_FastTurnSpeed", s.move.FastTurnSpeed)
        move:set_field("_InputEnableDiffDeg", s.move.InputEnableDiffDeg)
        move:set_field("_DashMotionSetID", wp.motion(15))
        move:set_field("_StopMotionSetID", wp.motion(16))
        s.dash = move
        move:call(API.begin)
    end

    return s.dash:call(API.update)
end

-- The dash returns CONTINUE when changing to the stop motion (0x9c4aaf5).
function charge.install(wp)
    sdk.hook(sdk.find_type_definition("app.Wp06Action.cStrongStab"):get_method(API.carrier), function(args)
        local p, s = wp.player(), wp.state
        if p and s and s.name == close and core.same(s.action, sdk.to_managed_object(args[2])) then
            local result = core.guard("Lance offset", follow, wp, p, s)
            if result ~= nil then
                thread.get_hook_storage().dash = result
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end
    end, function(retval)

        local result = thread.get_hook_storage().dash
        if result ~= nil then
            return sdk.to_ptr(result)
        end

        return retval
    end)
end

function charge.enter(wp, p, s, old)
    if s.name == windup then
        s.time, s.level = 0, 0
        p.hunter:call(API.give_up)

        if old and old.class == "cWpSlidingOn" then
            weapon.jump(p)
        end

        s.turn_action = wp.action(p, "cFinishStingerCharge01")
        wp.replace(s, s.turn_action, "_TurnState", 0)
        wp.replace(s, s.turn_action, "_AimTurnThresholdDeg", s.move.AimTurnThresholdDeg)
    elseif s.name == blow or s.name == close then
        s.level = old and old.level or 0
        p.handling:call(API.keep, true)
        filters(wp, p, s.level)
    end
end

function charge.step(wp, p, s)
    if s.name == windup then
        kit.armor(p)
        tick(wp, p, s)
    elseif s.name == blow then
        kit.armor(p)
        boost.hold(0)
        offset(wp, p, s)

        if wp.fired(p, s, "ActionTrg1") then
            s.level = 0
        end

        filters(wp, p, s.level)
    elseif s.name == close then
        kit.armor(p)
        p.hunter:call(API.status, armor)

        if p.motion_id == 15 and wp.fired(p, s, "ActionTrg3") then
            power.add(wp, p, wp.data.param.PowerGuard_VersusGuardPower_L, true)
        end
    elseif s.name == stab then
        kit.armor(p)
        boost.hold(0)
        p.hunter:call(API.flag, no_flow)
        p.hunter:call(API.enable, dash)

        if s.fresh and s.options.target then
            local dir = s.options.target - core.position(p.hunter)
            s.action:call(API.face, dir, s.move.StartTurnTime, 0, cubic)
        end
    end
end

local function approach(wp, p, name)
    local target = p.handling:call(API.target)
    local pos = target and target:call(API.valid) and core.position(target)
    if not wp.start(p, name, before, { target = pos }) then
        return false
    end

    if pos then
        kit.mark(p, pos, true)

        if name == close then
            local next_arg = p.hunter:call(core.API.hunter_context):call(API.next_arg)
            next_arg:call(API.mark, target, enemy, 0)
        end
    end

    return true
end

local function finish(wp, p, closing)
    if wp.input(p, "ATTACK_SP_01", "FINISH_STINGER_CHARGE") then
        return wp.parts.ask_for(p, "cFinishStingerChargeSP_01", before)
    elseif wp.input(p, "ATTACK_00_01", "SUPER_STRONG_COUNTER_ATTACK_EX") then
        return rush.counter(wp, p)
    elseif not closing and wp.input(p, "ATTACK_00", "FINISH_STINGER") then
        return wp.parts.ask_for(p, "cFinishStinger", before)
    elseif wp.input(p, "ATTACK_01", "FINISH_STINGER_CHARGE") then
        return wp.parts.ask_for(p, "cFinishStingerCharge01", before)
    end
end

function charge.commands(wp, p, s)
    if s.name == windup then
        if s.released or s.ready and not held(p) then
            s.released = true
            wp.start(p, blow, before)
        end

        return true
    end

    if s.name == blow then
        if p.handling:call(API.parry) == success then
            return approach(wp, p, close)
        end

        if wp.input(p, "ATTACK_SP_00_01", "RUSH") then
            return rush.combo(wp, p)
        elseif wp.input(p, "ATTACK_00_01", "STAB_COMBO") then
            return wp.parts.ask_for(p, "cStrongStab1", before)
        elseif wp.input(p, "ATTACK_00", "STAB_COMBO") then
            return wp.parts.ask_for(p, "cStab1", before)
        elseif wp.input(p, "ATTACK_01", "STAB_COMBO") then
            return wp.parts.ask_for(p, "cStabUp1", before)
        elseif wp.input(p, "ATTACK_00_DELAY", "FINISH_STINGER") then
            return wp.parts.ask_for(p, "cFinishStinger", before)
        elseif wp.input(p, "ATTACK_01_DELAY", "FINISH_STINGER_CHARGE") then
            return wp.parts.ask_for(p, "cFinishStingerCharge01", before)
        end
    elseif s.name == close or s.name == stab then
        if s.name == close and wp.input(p, "ATTACK_00", "PARRY_CLOSE_STRONG_STAB") then
            return approach(wp, p, stab)
        end

        return finish(wp, p, s.name == close)
    end
end

function charge.redirect(wp, p, s, target, category)
    if s.name == windup then
        if dodge[target] then
            return s.time <= wp.data.param.BoostActionDisableDodgeTime
        end

        return category == 2 or target == "cGuard" or target == "cMove" or target == "cIdle"
    end

    if s.name == blow or s.name == close or s.name == stab then
        if s.name == blow and target and target:match("^cGuardDash") then
            return true
        end

        return target == "cStab2" or target == "cStabUp2" or target == "cStab3" or target == "cStabUp3"
            or target == "cFullSwing2" or target == "cFinishStingerChargeSP_01"
            or target == "cSlopeRushStart" or target == "cRush"
    end
end

function charge.exit(wp, p, s, next)
    if s.name == windup then
        wp.end_upper(p, s)

        if not s.ready and next then
            power.add(wp, p, wp.data.param.PowerGuard_VersusGuardPower_S, true)
        end
    elseif s.name == blow or s.name == close then
        if s.name == blow and next then
            offset(wp, p, s)
        end

        if s.dash then
            s.dash:call(API.finish)
        end

        if not next or next.name ~= close then
            p.handling:call(API.keep, false)
        end
    else
        return
    end

    filters(wp, p, 0)
end

return charge
