local core = require("ascendance.core")
local kit = require("ascendance.kit")
local weapon = require("ascendance.player.wpcommon.weapon")
local boost = require("ascendance.player.common.boost")
local motions = require("ascendance.motions")
local common = require("ascendance.data.common")
local kick = require("ascendance.player.wp13.kick")
local shots = require("ascendance.player.wp13.shots")
local bowgun = require("ascendance.player.wpgun")
local data = require("ascendance.data.wp13")
local dash = {}

local API = core.api {
    next = { "ace.cActionController", "get_NextActionID()" },
    reset_time = { "app.Wp13Def.cWeakAmmoInfo", "resetTime()" },
    reloading = { "app.Wp13Def.cWeakAmmoInfo", "set_IsReloding(System.Boolean)" },
    focus_start = { "app.Wp13Sub_Pack_Export", "table_0559464c_c666_4bae_92ed_43b4119ef2e9(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    focus_resume = { "app.Wp13Sub_Pack_Export", "table_6aff8745_7d86_4ba7_a2d5_cb58c84ecbb7(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    owner = { "app.cPlayerBTableCommandWork", "get_Character()" },
    execute = { "app.cPlayerBTableCommandWork", "get_ExecuteMode()" },
    blocked = { "app.btable.PlCommand", "isDisableWpOnDrawOff(app.cPlayerBTableCommandWork)" },
    off = { "app.Wp13Action.cWpOff", "doEnter()" },
    move_off = { "app.Wp13Action.cWpMoveOff", "doEnter()" },
    hunter = { "app.cHunterActionBase", "get_Chara()" },
    end_rapid = { "app.cHunterWp13Handling", "endRapidShotBoost()" },
    stamina = { "app.HunterCharacter", "get_HunterStamina()" },
    left = { "app.cHunterStamina", "get_Stamina()" },
    use = { "app.cHunterStamina", "requestUseStaminaContinuous(System.Single)" },
    turn = { "app.cHunterActionBase", "turnDirectionInputDir(System.Single)" },
    steering = { "app.cHunterActionArg", "get_IsEnableInputWorldDir()" },
    input = { "app.cHunterActionArg", "get_InputWorldDir()" },
    speed = { "app.cHunterWeaponHandlingBase", "get_MoveTurnSpeed()" },
    carry = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    table_flag = { "app.HunterCharacter", "onHunterBTableCommandFlag(app.HunterDef.BTABLE_COMMAND_FLAG)" },
    move_dir = { "app.HunterCharacter", "onMoveDirToInputDir(System.Single)" },
    cog = { "app.HunterCharacter", "useJointEffectorMediator_COG(System.Single, System.Single)" },
    rotate = { "app.mcHunterJointEffectorMediator", "addCogRotation_Offset(via.Quaternion)" },
    params = { "app.cHunterWp13Handling", "get_Wp13Param()" },
    aim_params = { "app.user_data.WpActionParamBase", "get_GunnerAimAdjustParam()" },
    adjust = { "app.HunterCharacter", "onGunnerAimAdjust(via.vec3, app.cGunnerAimAdjustParam, System.Nullable`1<via.vec3>)" },
    option = { "app.OptionUtil", "getOptionValue(app.Option.ID)" },
}

local param = data.param
local no_climb = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_CLIMB_WALL")
local no_sub = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_CHANGE_SUB_ACTION")
local no_ground_turn = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_GROUND_DIR_ADJUST")
local moving = core.enum("app.HunterDef.CONTINUE_FLAG", "MOVING")
local aiming = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "WP_AIM_BASE_ACTION")
local aim_sub = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "WP_AIM_SUB_ACTION")
local camera_shake = core.enum("app.Option.ID", "CAMERA_SHAKE")
local dash_operation = core.enum("app.Option.ID", "DASH_OPERATION")
local option = sdk.find_type_definition("app.OptionUtil"):get_method(API.option)
local move, shoot, finish = "cBoostDashMove", "cBoostDashShoot", "cBoostDashEnd"
local stance = kit.set("cIdle", "cIdleTurn", "cMove", "cMoveTurn", "cMoveStop", "cAimIdle", "cAimIdle_2", "cAimWalk", "cAimWalkStop")
local slides = { [0] = "Front", "Back", "Left", "Right" }
local normal_draw = core.enum("app.btable.PlCommand.cWpStepOnJudge.RESULT", "NORMAL")
local blocked = sdk.find_type_definition("app.btable.PlCommand"):get_method(API.blocked)
local draw = kit.set("cWpOn", "cWpMoveOn", "cWpSpOn", "cWpMoveSpOn", "cWpSlidingOn", "cWpSlidingSpOn", "cWpStepOn")
local sheathe = { cWpOff = "cAimIdle", cWpMoveOff = "cAimWalk" }

local interrupt = kit.set("cAirStepUp1", "cAirStepUp2", "cAirStepUp3", "cAirStepUpJust", "cDodgeToStepUpEnd",
    "cStepUp0", "cStepUp1", "cStepUp1_2", "cStepUp2", "cStepUp3", "cStepUpWallDashToTop",
    "cDamageEarEnd", "cDamageQuakeEnd", "cDamageWindEnd", "cParryShotStart")

-- checkBoostActionResume (0xaf7a170) waits for BOOST_DASH_SHOOT on landings and steps.
local resume = kit.set("cLandLarge", "cLandSmall", "cJumpAttackLand", "cDodgeToStepUpEnd", "cAirStepUp1", "cAirStepUp2",
    "cAirStepUp3", "cAirStepUpJust", "cStepUp0", "cStepUp1", "cStepUp1_2", "cStepUp2", "cStepUp3", "cStepUpWallDashToTop")

local traverse = kit.set("cFall", "cJump", "cStepUpWallDash", "cDodgeToStepUp1", "cDodgeToStepUp2", "cDodgeToStepUp3",
    "cStepUpCancel", "cStepUpCancel_2", "cStepUpCancelJump")

local sub_layer = core.enum("app.AppActionDef.LAYER", "SUB")
local normal = core.enum("app.HunterDef.BTABLE_EXECUTE_MODE", "NORMAL")
local action_id = sdk.find_type_definition("ace.ACTION_ID")

local commands = {
    core.enum("app.PlayerCommand.TYPE", "ATTACK_SP"),
    core.enum("app.PlayerCommand.TYPE", "ATTACK_SP_SUB"),
    core.enum("app.PlayerCommand.TYPE", "ATTACK_00"),
    core.enum("app.PlayerCommand.TYPE", "ATTACK_01"),
    core.enum("app.PlayerCommand.TYPE", "ATTACK_00_DELAY"),
    core.enum("app.PlayerCommand.TYPE", "ATTACK_01_DELAY"),
    core.enum("app.PlayerCommand.TYPE", "ATTACK_00_01"),
    core.enum("app.PlayerCommand.TYPE", "ATTACK_SP_B"),
    core.enum("app.PlayerCommand.TYPE", "AIM_SP_B"),
    core.enum("app.PlayerCommand.TYPE", "KEEP_AIM_SP_B"),
}

-- cBoostDashMoveBase.doEnter, 0x5eabd2a.
local loops = { F = 10, R = 11, L = 12, RB = 13, LB = 14 }
local turns = { F = 17, R = 18, L = 19, RB = 20, LB = 21 }
local stops = { F = 22, R = 23, L = 24, RB = 25, LB = 26 }

local function layer(p, d)
    local motion = d.upper
    local connect = data.sub_connect or {}

    -- Beta registers 2/40 across the move's root change (0xa433a4).
    if motion == 1 then
        local action = p.hunter:call(core.API.sub_controller):call(core.API.action_object)
        weapon.replace(d, action, "_ContinueWhileRootSubActionChange", true)
    end

    return motions.set_sub(p, 0, data.bank, motion, {
        speed = 1, moving = 1, observe = true, connect = connect[motion],
    }) and motions.set_sub(p, 1, data.bank, motion - 1, {
        speed = 1, moving = 0, observe = true, connect = connect[motion - 1],
    })
end

local function pending(p)
    local id = p.hunter:call(core.API.sub_controller):call(API.next)
    if id then
        local category = sdk.get_native_field(id, action_id, "_Category")
        local index = sdk.get_native_field(id, action_id, "_Index")

        if category >= 0 and index >= 0 then
            return category, index
        end
    end
end

local function empty(category, index)
    return category == 1 and index == 0
end

local function release(p, d, complete)
    weapon.restore(d)

    if not d.upper or not p or not core.same(d.handling, p.handling) then
        return
    end

    if not d.waiting and p.motion then
        motions.sub_end(p, 0, data.bank, d.upper)
        motions.sub_end(p, 1, data.bank, d.upper - 1)
    end

    local category, index = pending(p)
    local restore = category and d.waiting and empty(category, index)
        or not category and empty(core.live_action(p.hunter, true))
    d.upper, d.waiting = nil, nil

    if not restore then
        return
    end

    -- cBoostActionSubEnd (0xa421ea) returns to AimRoot even when the body's root is Nothing.
    if complete and d.ending then
        if core.request_sub(p.hunter, "app.WpCommonSubAction.SetID", "AIM_ROOT")
            or not kit.aiming(p) and core.request_sub(p.hunter, "app.WpCommonSubAction.SetID", "AIM_END") then
            return
        end
    end

    local base = p.hunter:call(core.API.base_controller):call(core.API.action_object)
    if base then
        core.request_root(p.hunter, base)
    end
end

function dash.reset(wp, p)
    if wp.dash then
        release(p, wp.dash)
        wp.dash = nil
    end
end

-- checkBoostActionSubInterrupt (0xdb8dc0) also accepts a chord held through the draw.
local function driver_input(wp, p, s, drawing)
    local category, index = core.live_action(p.hunter, true)
    local sub = category == 2 and (index == data.actions.sub_cWeakPointShootChargeStart[2]
        or index == data.actions.sub_cShootNone[2])
    local dragon = wp.dragon
    if dragon and (dragon.riding or dragon.loop) then
        return false
    end

    if drawing or interrupt[s.name or s.class] or sub or dragon then
        local _, cancel = wp.tracks(p)
        local pre = wp.parts.pre_open(p, cancel, "BOOST_ACTION_SUB")
        local open = wp.parts.open(p, cancel, "BOOST_ACTION_SUB") or not s.name and stance[s.class]
        pre, open = wp.shot_window(p, "BOOST_ACTION_SUB", pre, open)
        local single = wp.parts.chord_taken(p, pre, open)
        return single or open and (core.held("boost_action") or wp.pair_held and kit.boost_action_held(p))
    end

    if category and data.boost_sub_rows[category * 1000 + index] then
        return wp.input(p, "BOOST_ACTION_SINGLE", "BOOST_ACTION_SUB", not s.name and stance[s.class])
    end
end

local function charging(category, index)
    return category == 2 and (index == data.actions.sub_cWeakPointShootChargeStart[2]
        or index == data.actions.sub_cWeakPointShootChargeLoop[2])
end

-- Sub 1/0 has no weapon table. The 1/1 table can enter AimRoot during the draw.
local function begin_upper(p, d, motion)
    local category, index = core.live_action(p.hunter, true)
    local queued, target = pending(p)
    if not queued and empty(category, index) then
        d.upper = motion
        return layer(p, d)
    end

    if not p.hunter:call(core.API.request, sub_layer, core.action_id(1, 0), true) then
        return false
    end

    -- The outgoing sub table can replace the queued request before its first update (0x866093e).
    p.hunter:call(API.carry, no_sub)

    -- checkBoostActionSubInterrupt cuts off Focus before its reload trigger (0xdb8d17).
    if charging(category, index) or charging(queued, target) then
        local weak = p.handling:get_field("_WeakAmmoInfo")
        weak:call(API.reset_time)
        weak:call(API.reloading, false)
    end

    d.upper, d.waiting = motion, true
    return true
end

local function begin(wp, p)
    if wp.dragon then
        bowgun.stop_charge(wp, p)
    end

    local d = {
        changes = {},
        handling = p.handling,
        time = param.BoostDashMaxTime,
        ammo = param.BoostBulletInfo.MaxAmmo,
        starting = true,
        disable = 0,
    }

    if not begin_upper(p, d, 1) or not boost.request("ACTION") then
        release(p, d)
        return
    end

    wp.dash = d
    kit.boost_commands_off()
    kit.take_out(p, commands)
    wp.parts.claim("attack dodge sheathe slinger whetstone")
    return true
end

-- checkWpOffBoostActionSubInterrupt (0xe55a30) reads the held pair even when R1 started the sheathe.
local function start(wp, p, s)
    if p.hurt or wp.gesture or not boost.available("ACTION") then
        return
    end

    local aim = not s.name and sheathe[s.class]
    if aim then
        local _, cancel = wp.tracks(p)

        if wp.pair_held and wp.pair_held < common.key_lag.sheathe_hold and kit.boost_action_held(p)
            and wp.parts.open(p, cancel, "BoostAction") and wp.parts.ask_for(p, aim, wp.below) then
            s.driver = aim
            kit.take_out(p, commands)
            return true
        end

        return
    end

    local drawing = not s.name and draw[s.class]
    if not (p.drawn or drawing) or p.handling:call(wp.api.catch) then
        return
    end

    if not driver_input(wp, p, s, drawing) then
        if wp.latched then
            local _, cancel = wp.tracks(p)
            return wp.parts.chord_first(p, cancel)
        end

        return
    end

    if p.hunter:call(API.stamina):call(API.left) > 0 then
        return begin(wp, p)
    end
end

-- The base game ends Rapid Fire on entry, including the inline cleanup at 0x58a211a.
function dash.install(wp)
    -- WP13_BOOST_DASH blocks both Focus entry and resume at 0xa426ae and 0xa43a8e.
    local function focus_row(p, args)
        local work = sdk.to_managed_object(args[3])
        return work:call(API.execute) == normal and core.same(work:call(API.owner), p.hunter)
    end

    local function block_focus(args)
        local p = wp.dash and wp.player()
        if p and core.guard("Driver focus", focus_row, p, args) then
            thread.get_hook_storage().blocked = true
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end

    local function result(value)
        return thread.get_hook_storage().blocked and sdk.to_ptr(0) or value
    end

    local tables = sdk.find_type_definition("app.Wp13Sub_Pack_Export")
    sdk.hook(tables:get_method(API.focus_start), block_focus, result)
    sdk.hook(tables:get_method(API.focus_resume), block_focus, result)

    local function retain(args)
        local p, s = wp.player(), wp.state
        if p and s and sheathe[s.class] and p.handling:call(wp.api.rapid)
            and core.same(p.hunter, sdk.to_managed_object(args[2]):call(API.hunter)) then
            thread.get_hook_storage().gun = p.handling
            s.keep_rapid = true
            p.handling:set_field("_IsRapidShotBoost", false)
        end
    end

    local function before(args)
        core.guard("Rapid Fire sheathe", retain, args)
    end

    local function after(retval)
        local gun = thread.get_hook_storage().gun
        if gun then
            core.guard("Rapid Fire restore", gun.set_field, gun, "_IsRapidShotBoost", true)
        end

        return retval
    end

    sdk.hook(sdk.find_type_definition("app.Wp13Action.cWpOff"):get_method(API.off), before, after)
    sdk.hook(sdk.find_type_definition("app.Wp13Action.cWpMoveOff"):get_method(API.move_off), before, after)

    -- cWpStepOnJudge (0xf710b0) pairs the normal step draw with the dash sub-action.
    function wp.parts.step_draw(p, work, drawing)
        if wp.state and (kit.press("BOOST_ACTION_SINGLE").reported or core.pressed("boost_action"))
            and boost.available("ACTION") and (drawing or not blocked:call(nil, sdk.to_managed_object(work))) then
            wp.state.driver = "cWpStepOn"
            return normal_draw
        end
    end
end

-- cWpOff.doExit and cWpMoveOff.doExit (0x8d59e61, 0x5e01261).
function dash.exit(p, s, next)
    if not s.keep_rapid or next and s.driver and next.class == s.driver then
        return
    end

    if not next or not p.hunter:call(core.API.weapon_on) then
        p.handling:call(API.end_rapid)
    end
end

-- cAimDiagonalBoostDash.updateCogTurn (0xf8ee30). Turn the hips and aim from the rotated forward axis.
local function align(p, s, d, look, target)
    local current = d.cog or 0
    local step = s.move.CogTurnMoveSpeed * p.seconds
    d.cog = math.max(current - step, math.min(current + step, target))

    p.hunter:call(API.move_dir, 1.0)
    p.hunter:call(API.carry, no_ground_turn)
    local cog = p.hunter:call(API.cog, 0.1, 0.0)
    local yaw = math.rad(d.cog)

    if cog then
        cog:call(API.rotate, Quaternion.new(math.cos(yaw / 2), 0, math.sin(yaw / 2), 0))
    end

    local axis = weapon.forward(p)
    local c, sn = math.cos(yaw), math.sin(yaw)
    local forward = Vector3f.new(axis.x * c + axis.z * sn, axis.y, axis.z * c - axis.x * sn)
    d.adjust = d.adjust or p.handling:call(API.params):call(API.aim_params)
    p.hunter:call(API.adjust, look, d.adjust, core.nullable_vec3(forward))
end

-- Direction thresholds at 0xe5bba6. A positive cross product selects the left loop.
local function diagonal(m, previous, right, angle)
    local back = previous == "LB" or previous == "RB"
    local front_limit, back_limit

    if right then
        front_limit = (back or previous == "R") and m.BorderRightToFront or m.BorderFrontToRight
        back_limit = (back or previous == "L") and m.BorderBackToRight or m.BorderRightToBack
    else
        front_limit = (back or previous == "L") and m.BorderLeftToFront or m.BorderFrontToLeft
        back_limit = (back or previous == "R") and m.BorderBackToLeft or m.BorderLeftToBack
    end

    if angle <= front_limit then
        return "F", angle
    elseif angle >= back_limit then
        return right and "RB" or "LB", angle - 180
    end

    return right and "R" or "L", angle - 90
end

-- cAimDiagonalBoostDash.checkSwitch (0xed0260).
local opposite = { L = "R", R = "L", LB = "F", RB = "F" }

local function switch(previous, next, fast, right)
    if not previous or option:call(nil, camera_shake) == 1 then
        return
    end

    if previous == "LB" and right then
        return 16
    elseif previous == "RB" and not right then
        return 15
    elseif fast or opposite[previous] == next or previous == "F" and (next == "LB" or next == "RB") then
        return turns[next]
    end
end

local function steer(wp, p, s, d, arg, aim)
    if aim then
        s.front_turn_time = param.BoostDashEnableMoveFrontTurnRateTime
    else
        s.front_turn_time = math.max(0, (s.front_turn_time or 0) - p.seconds)
    end

    if not arg:call(API.steering) then
        d.angle = nil
        return
    end

    if not aim then
        local speed = p.handling:call(API.speed)

        if s.motion == loops.F and s.front_turn_time == 0 then
            -- DISABLE_MOT_TURN_RATE (0xe5b141) cancels the forward loop's 2x turn rate.
            speed = speed / 2
        end

        s.action:call(API.turn, speed)
        d.angle = nil
        return "F"
    end

    local previous = d.dir
    local dir = arg:call(API.input)
    local look = arg:call(wp.api.camera)
    local cross = look.z * dir.x - look.x * dir.z
    local angle = math.deg(math.atan(math.abs(cross), look.z * dir.z + look.x * dir.x))
    local next, offset = diagonal(s.move, previous, cross < 0, angle)
    align(p, s, d, look, cross < 0 and -offset or offset)

    local heading = math.deg(math.atan(dir.x, dir.z))
    local change = d.angle and math.abs((heading - d.angle + 180) % 360 - 180) or 0
    d.angle = heading

    if next ~= previous then
        return next, switch(previous, next, change > s.move.QuickTurnStickSpeed * p.seconds, cross < 0)
    end

    return next
end

local function movement(wp, p, s, d)
    -- 0xe5aea8 checks the current motion before selecting the next one.
    if s.motion >= 10 and s.motion <= 21 then
        p.hunter:call(API.stamina):call(API.use, param.BoostStamina)
    end

    local arg = wp.arg(p)
    local aim = arg:call(wp.api.aim)
    if aim then
        p.hunter:call(API.table_flag, aiming)
        p.hunter:call(API.carry, moving)
        p.hunter:call(wp.api.turn, 1.0)
    elseif s.name == shoot then
        wp.adjust(p, shots.direction(p, d.recoil))
    end

    local prev = d.dir
    local next, turn = steer(wp, p, s, d, arg, aim)
    local motion = s.motion

    if next ~= prev then
        if not next then
            motion = stops[prev]
        else
            motion = turn or loops[next]
        end

        d.dir = next
    elseif next then
        if s.motion ~= loops[next] and (s.fresh or motions.over(p)) then
            motion = loops[next]
        end
    elseif s.fresh or motions.over(p) then
        motion = s.name == shoot and 40 or 4
    end

    if motion and motion ~= s.motion then
        wp.play(p, s, motion)
    end

end

function dash.enter(wp, p, s, old)
    if old and old.driver and old.driver == s.class then
        s.driver_start = true
    end

    local d = wp.dash
    if not d then
        return
    end

    if old and old.name == shoot then
        d.disable = param.BoostBullet_ShootEnableTime
    end

    if s.name == move or s.name == shoot then
        s.running = true

        if not old or not old.running then
            d.cog = 0
        end

        d.starting = false
        d.shoot = param.BoostBullet_ShootInterval
        d.recoil = 0
    elseif s.name == finish then
        release(p, d)
        d.ending = true
    elseif s.slide or s.just or s.kick then
        d.dir, d.angle = nil, nil
    elseif not s.name and (stance[s.class] or not d.ending and (traverse[s.class] or resume[s.class])) then
        s.traversing = not d.ending
        d.dir, d.angle, d.pressed = nil, nil, nil
    elseif not d.starting then
        dash.reset(wp, p)
    end
end

local function upper(wp, p, d)
    local motion = d.upper
    if not motion then
        return
    end

    if d.waiting then
        local category, index = pending(p)
        if empty(category, index) then
            return
        end

        if category or not empty(core.live_action(p.hunter, true)) then
            dash.reset(wp, p)
            return
        end

        d.waiting = nil

        if not layer(p, d) then
            dash.reset(wp, p)
            return
        end
    end

    local sub = motions.sub_layer(p, 0)
    local playing = sub and sub:call(core.API.layer_bank) == data.bank and sub:call(core.API.layer_motion) == motion
    if playing then
        p.hunter:call(API.table_flag, aim_sub)

        if motion == 1 and kit.aiming(p) then
            p.hunter:call(wp.api.turn, 1.0)
        end
    end

    if playing and d.starting then
        local tick = data.motions[motion].trigger.ActionTrg1[1]
        d.ready = sub:call(core.API.layer_frame) >= tick
    end

    if not playing or motions.sub_over(p, 0, data.bank, motion) then
        release(p, d, playing)

        if d.ending or d.starting and not d.ready then
            dash.reset(wp, p)
        end
    end
end

function dash.step(wp, p, s)
    if s.driver_start then
        s.driver_start = nil

        if not wp.dash and not p.hurt and boost.available("ACTION") then
            begin(wp, p)
        end
    end

    local d = wp.dash
    if s.name == finish or d and d.upper then
        boost.hold(0)
    end

    if not d then
        return
    end

    if p.hurt or not (p.drawn or d.starting and not s.name and draw[s.class]) or not core.same(p.handling, d.handling) then
        dash.reset(wp, p)
        return
    end

    -- Request the end sub after the body has changed its root (0x5f19f35).
    if d.ending and not d.upper and not begin_upper(p, d, 3) then
        dash.reset(wp, p)
        return
    end

    upper(wp, p, d)

    if not wp.dash or d.ending then
        return
    end

    p.hunter:call(API.carry, no_climb)

    if not d.waiting then
        d.time = math.max(0, d.time - p.seconds)
    end

    d.disable = math.max(0, d.disable - p.seconds)

    if not s.running then
        return
    end

    movement(wp, p, s, d)

    if s.name == shoot then
        local aim = wp.arg(p):call(wp.api.aim)
        d.recoil = aim and 0 or math.max(0, d.recoil - s.move.NoAimRecoil_ReturnDeg * p.seconds)
        d.shoot = d.shoot - p.seconds
        if d.shoot <= 0 and d.time > 0 and d.ammo > 0 and core.keep(p, "KEEP_ATTACK_SP") then
            shots.fire(wp, p, s, d)
            d.shoot = d.shoot + param.BoostBullet_ShootInterval

            if not aim then
                d.recoil = math.min(s.move.NoAimRecoil_MaxDeg, d.recoil + s.move.NoAimRecoil_DegPerShoot)
            end
        end
    end
end

local function off_or_kick(wp, p, s, d)
    if s.name ~= move then
        return
    end

    local _, cancel = wp.tracks(p)
    local leap = wp.parts.open(p, cancel, "BOOST_KICKUP_START")
    local off = wp.parts.open(p, cancel, "WpOff")
    if not leap and not off then
        return
    end

    local press = d.pressed
    if not press or press.frame ~= kit.frame - 1 then
        press = { time = 0 }
        d.pressed = press
    end

    press.frame = kit.frame
    local held = core.keep(p, "KEEP_ATTACK_SP_B") and not (core.keep(p, "KEEP_ATTACK_00") and core.keep(p, "KEEP_ATTACK_01"))
    if held and not kit.aiming(p) and option:call(nil, dash_operation) ~= 0 then
        -- Both rows advance the same timer. LONG_WP_OFF checks after SHORT_KICKUP (0x5bb3f58, 0x5bb3f87).
        press.time = press.time + p.clock

        if press.time > param.BoostDashWpOffSpBPressTime then
            return off and wp.parts.ask_for(p, kit.steering(p) and "cWpMoveOff" or "cWpOff", wp.below)
        end

        press.time = press.time + p.clock
    else
        press.time = 0

        if leap and press.short then
            return kick.start(wp, p)
        end
    end

    press.short = press.short or wp.r1(p)
end

function dash.commands(wp, p, s)
    local d = wp.dash
    if not d and s.name == finish then
        local walk = kit.aiming(p) and "cAimWalk" or "cMove"
        return wp.parts.ask_for(p, kit.steering(p) and walk or "cAimIdle", wp.below)
    elseif not d then
        return start(wp, p, s)
    end

    if d.ending then
        return
    end

    if d.starting then
        kit.take_out(p, commands)

        if d.ready then
            wp.start(p, move, wp.below)
        end

        return true
    end

    local enabled = boost.active and d.time > 0 and d.ammo > 0 and p.hunter:call(API.stamina):call(API.left) > 0

    if s.running then
        local trigger = core.keep(p, "KEEP_ATTACK_SP")

        if s.name == shoot then
            if not enabled or not trigger then
                return wp.start(p, move, wp.below, { motion = loops[d.dir] or 4 })
            end
        elseif not enabled then
            return wp.start(p, finish, wp.below, { motion = stops[d.dir] or 4 })
        elseif off_or_kick(wp, p, s, d) then
            return true
        elseif wp.input(p, "DODGE", "Dodge", true) then
            local suffix = slides[weapon.direction(p)] or "Front"
            return wp.start(p, "cBoostDashSliding" .. suffix, wp.below)
        elseif trigger and d.disable <= 0 then
            return wp.start(p, shoot, wp.below, { motion = loops[d.dir] or 40 })
        end
    elseif s.traversing then
        local _, cancel = wp.tracks(p)

        if not enabled then
            dash.reset(wp, p)
            return
        elseif stance[s.class] or resume[s.class] and wp.parts.open(p, cancel, "BOOST_DASH_SHOOT") then
            return wp.start(p, move, wp.below)
        end
    elseif s.slide or s.just or s.kick then
        local _, cancel = wp.tracks(p)

        if not enabled then
            dash.reset(wp, p)
            return
        elseif not s.kick and off_or_kick(wp, p, s, d) then
            return true
        elseif wp.parts.open(p, cancel, "BOOST_DASH_SHOOT") or motions.over(p) then
            return wp.start(p, move, wp.below)
        end
    else
        dash.reset(wp, p)
        return
    end

    kit.take_out(p, commands)
    return true
end

function dash.redirect(wp, p, s, target, category)
    local d = wp.dash
    if not d or d.ending then
        return
    end

    if d.starting and not s.running and category == 1 and stance[target] then
        return false
    end

    if traverse[target] or resume[target] then
        return false
    end

    if s.traversing then
        return category == 2 and not stance[target] or target and (target:match("^cWp.*Off") or target:match("^cDodge"))
    end

    if s.running or d.starting or s.slide or s.just or s.kick then
        return category == 2 or target and (stance[target] or target:match("^cWpOff") or target:match("^cWpMoveOff")
            or target:match("^cDodge") or target:match("^cUseItem"))
    end
end

return dash
