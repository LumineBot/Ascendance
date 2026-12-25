local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local motions = require("ascendance.motions")
local weapon = require("ascendance.player.wpcommon.weapon")
local power = require("ascendance.player.wp06.power")
local rush = {}

local API = core.api {
    raise = { "app.HunterCharacter", "onHunterStatusFlag(app.HunterDef.STATUS_FLAG)" },
    clear = { "app.HunterCharacter", "offHunterBTableCommandFlag(app.HunterDef.BTABLE_COMMAND_FLAG)" },
    add = { "app.cHunterWp06Handling", "rushLevelAdd()" },
    sub = { "app.cHunterWp06Handling", "rushLevelSub()" },
    effect = { "app.cHunterWp06Handling", "callRushAddEffect()" },
    strong = { "app.cHunterWp06Handling", "set_IsStrongRush(System.Boolean)" },
    stop = { "app.cHunterWp06Handling", "requestRushToGuard()" },
    status = { "app.HunterCharacter", "get_HunterStatus()" },
    stamina = { "app.cHunterStatus", "get_Stamina()" },
    remaining = { "app.cHunterStamina", "get_Stamina()" },
    enough = { "app.cHunterStamina", "checkStaminaEnough(app.HunterStaminaUseTrigger.TYPE_Fixed)" },
    slide_angle = { "app.user_data.PlayerGlobalParam", "get_Sliding_CheckAngle()" },
    sliding = { "app.HunterCharacter", "checkSlidingStartAngle(System.Single, System.Nullable`1<via.vec3>)" },
    ground = { "app.CharacterBase", "get_Landed()" },
    slide = { "app.HunterCharacter", "get_SlidingControl()" },
    distance = { "app.mcHunterSlidingControl", "get_SlidingTotalDist()" },
    time = { "app.mcHunterSlidingControl", "get_SlidingTotalTime()" },
    flat_distance = { "app.mcHunterSlidingControl", "get_SlidingFlactuateFlatDist()" },
    flat_time = { "app.mcHunterSlidingControl", "get_SlidingFlactuateFlatTime()" },
    sensor = { "app.HunterCharacter", "get_ClimbSensorHit()" },
    climb = { "app.mcClimbSensorHit", "get_IsEnableClimbing()" },
    param = { "app.cPlayerCatalogHolder", "get_Wp06ActionParam()" },
    speed = { "app.HunterCharacter", "set_ActionMotionSpeed(System.Single)" },
    rate = { "app.HunterCharacter", "set_ActionRootTransRate(via.vec3)" },
    motion = { "app.HunterCharacter", "get_HunterMot()" },
    basic = { "app.HunterCharacter.cMotionSupporter", "get_BaseBasicMotionSeq()" },
    trigger = { "app.motion_track.HunterBasic", "get_ActionTrg1()" },
    wall_enter = { "app.btable.PlCommand.cWp06RushHitWall", "enter(app.cPlayerBTableCommandWork)" },
    wall_check = { "app.btable.PlCommand.cWp06RushHitWall", "executeNormal(app.cPlayerBTableCommandWork)" },
    wall_hit = { "app.btable.PlCommand.cWp06RushHitWall", "success(app.cPlayerBTableCommandWork)" },
}

local sub = core.enum("app.AppActionDef.LAYER", "SUB")
local guard = core.enum("app.HunterDef.STATUS_FLAG", "GUARD")
local damage = core.enum("app.HunterDef.ACTION_ATTR", "DAMAGE")
local moment = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "WP06_RUSH_LEVEL_MAX_MOMENT")
local dodge = core.enum("app.HunterStaminaUseTrigger.TYPE_Fixed", "STEP_DODGE")
local neutral = core.enum("app.PlayerCommand.TYPE", "DODGE_NEUTRAL")
local thrust = kit.set("cStab1", "cStab2", "cStab3", "cStabUp1", "cStabUp2", "cStabUp3", "cWpMoveOn", "cWpStepOn")
local step = kit.set("cRushStepLeft", "cRushStepRight")
local sliding = kit.set("cWpSlidingSpOn", "cSlopeRushStart")
local air = kit.set("cWpFlySpOn", "cRushReadyAir")
local finish = kit.set("cSlidingToStrongStinger", "cSlidingToStinger")
local reset_on_exit = kit.set("cRushJumpStab", "cRushToTurnStab", "cStrongStinger", "cSlidingToStinger", "cSlidingToStrongStinger")

local combo = kit.set("cFinishStinger", "cFinishStingerCharge01", "cFinishStingerChargeSP_01", "cFinishCounterStinger",
    "cRushStop", "cStinger", "cStrongStinger", "cRushToTurnStab", "cSlidingToStinger", "cSlidingToStrongStinger", "cAimAttackHitPush")
local guards = kit.set("cGuard", "cAttackCancelGuard")
local upper = kit.set("cGuardReaction_Small", "cGuardReaction_Tech", "cGuardReaction_TechMiddle")
local before = "attack guard aim dodge sheathe step slinger whetstone walk"
local evade = { [0] = "cRushToJump", "cRushToTurn", "cRushStepLeft", "cRushStepRight" }

local function reset_level(p)
    p.handling:set_field("_RushLevel", 0)
    p.handling:set_field("_RushLevelTimer", 0.0)
end

local function boosted(p, old)
    return old and old.boost_rush or boost.active and p.handling:get_field("_RushLevel") == 1
end

function rush.enter(wp, p, s, old)
    if s.name then
        return
    end

    local class = s.class
    if guards[class] then
        s.rush_start = old and old.rush_start

        if class == "cGuard" then
            reset_level(p)
        end
    elseif class == "cRush" then
        local action = wp.action(p, class)
        if not action or not action:get_type_definition():is_a("app.Wp06Action.cRush") then
            return
        end

        s.rush, s.prev_boost = action, s.boosted

        if old and old.turn then
            s.start = 19
            s.level = p.handling:get_field("_RushLevel")
            s.timer = p.handling:get_field("_RushLevelTimer")
            s.to_guard = p.handling:get_field("_IsRushToGuard")
        elseif s.boosted then
            s.start = 20
        elseif old then
            s.start = old.rush_start
        end
    elseif class == "cRushLoopToGuardLoop" then
        reset_level(p)
        wp.single_motion(p, s, 76)
    elseif class == "cRushToTurn" and boosted(p, old) then
        s.turn = true
        wp.single_motion(p, s, 24)
    elseif class == "cStrongStinger" and boosted(p, old) then
        s.finisher = true
        s.rush_effect = true
        wp.replace(s, wp.action(p, class), "_Motion", wp.motion(21))
    elseif class == "cSlopeRushStart" and s.boosted then
        wp.single_motion(p, s, 22)
    elseif finish[class] and s.boosted then
        s.finisher = true
        wp.single_motion(p, s, 23)
    elseif class == "cRecoil" or class == "cWpSlidingSpOnToGardJump"
        or class and class:match("^cGuardReaction_") and boosted(p, old) then
        reset_level(p)
    end
end

-- cStab3.doUpdate (0xf5900b) picks WP06_STAB_TO_RUSH_R for the three directional thrusts.
local function thrust_start(wp, p, s)
    local motion = wp.tracks(p)
    if not motion or kit.key_at(motion.motion_phase, p.frame) ~= "PHASE_2" then
        return
    end

    if s.rush_start then
        return s.rush_start
    elseif s.class ~= "cStab3" then
        return s.class == "cStabUp3" and 78 or 77
    end

    local action = wp.action(p, "cStab3")
    local id = action and action:get_field("_Motion")
    if id then
        return id >= 0x140d5 and id <= 0x140d7 and 77 or 78
    end
end

-- cRush.doUpdate (0xb87e50). Holding guard changes the running motion without leaving Dash Attack.
local function guard_step(wp, p, s)
    if s.upper and motions.sub_over(p, 0, wp.data.bank, s.upper) then
        wp.end_upper(p, s)
    end

    local held = core.keep(p, "KEEP_ATTACK_SP")
    if s.guarding and not held then
        s.guarding = false
        wp.play_upper(p, s, 63)
        motions.set(p, s.rush:get_field("_LoopMotionID"))
    elseif held then
        p.handling:call(API.stop)
        local _, cancel = wp.tracks(p)
        if not s.guarding and not s.fresh and wp.parts.open(p, cancel, "RUSH_LOOP_TO_GUARD_LOOP") then
            s.guarding = true
            wp.play(p, s, 62)
            wp.play_upper(p, s, 60)
        end

        if s.guarding then
            p.hunter:call(API.raise, guard)
        end
    end
end

local function start(wp, p, s)
    if s.start == 19 then
        -- cRush.doEnter skips the reset after EX24 (0x5d9146e).
        p.handling:set_field("_RushLevel", s.level)
        p.handling:set_field("_RushLevelTimer", s.timer)
        p.handling:set_field("_IsRushToGuard", s.to_guard)
    end

    if s.start and s.rush:get_field("_Phase") == 0 and not s.rush:get_field("_IsSkipStartMotion") then
        -- Base cRush.doUpdate gates start steering on 0x140f5 or 0x140f8 (0x68a362c).
        wp.replace(s, s.rush, "_StartMotionID", s.start == 19 and 0x140f5 or wp.motion(s.start))

        if s.start == 20 then
            -- The base cRush reads ActionTrg2 only on its strong start.
            wp.replace(s, s.rush, "_TurnSpeed", wp.data.param.TurnSpeedBoost)
            p.handling:call(API.strong, true)
            s.boost_rush = true
        end

        wp.play(p, s, s.start)
    end
end

-- cRush.doUpdate (0xb889e0) uses the loop's rates while turning into EX19.
local function turn_speed(p, s)
    local level = p.handling:get_field("_RushLevel")
    if s.speed_level ~= level then
        local catalog = sdk.get_managed_singleton("app.PlayerManager"):call(core.API.catalog)
        local param = catalog:call(API.param)
        s.speed = param:get_field("_RushSpeedMotRate"):get_element(level)
        s.rate = param:get_field("_RushSpeedRate"):get_element(level)
        s.speed_level = level
    end

    p.hunter:call(API.speed, s.speed)
    p.hunter:call(API.rate, Vector3f.new(1, 1, s.rate))
end

function rush.step(wp, p, s)
    if s.name then
        return
    end

    if s.rush then
        if wp.buff and not wp.buff.spent and s.rush:get_field("_Phase") == 1 and not s.rush:get_field("_IsSkipStartMotion") then
            wp.buff.spent = true
        end

        if s.fresh then
            start(wp, p, s)
        elseif s.boost_rush and (p.bank ~= wp.data.bank or p.motion_id ~= 20) then
            s.boost_rush = false
            p.handling:call(API.strong, false)
        end

        if not s.prev_boost and boost.active and p.handling:get_field("_RushLevel") ~= 1 then
            p.handling:call(API.add)
        end

        s.prev_boost = boost.active

        if s.start == 19 and s.rush:get_field("_Phase") == 0 and (s.fresh or p.bank == wp.data.bank and p.motion_id == 19) then
            turn_speed(p, s)
        end

        if boost.active and s.boost_rush and p.handling:get_field("<IsStrongMotion>k__BackingField") then
            kit.filter(p, 14, 0)
        end

        boost.hold(300)
        guard_step(wp, p, s)
    elseif thrust[s.class] then
        s.rush_start = thrust_start(wp, p, s)
    elseif s.rush_effect and p.bank == wp.data.bank and p.motion_id == 21 and wp.fired(p, s, "ActionTrg1") then
        s.rush_effect = false
    elseif boost.active and (sliding[s.class] or air[s.class] or s.class == "cLandingToRush")
        and p.handling:get_field("_RushLevel") ~= 1 then
        if p.drawn and (sliding[s.class] or air[s.class]) then
            p.handling:call(API.add)
        elseif s.class == "cLandingToRush" and p.hunter:call(API.motion):call(API.basic):call(API.trigger) then
            p.handling:call(API.add)
        end
    end

    -- cHunterWp06Handling.doUpdate clears the rush on damage before updating effects (0x2e203c).
    if p.bank == wp.data.bank and p.motion_id == 20 or boost.active and p.handling:get_field("_RushLevel") == 1 then
        local action = p.hunter:call(core.API.base_controller):call(core.API.action_object)
        if action and action:get_type_definition():is_a("app.cHunterActionBase") and action:call(core.API.is_attr, damage) then
            reset_level(p)
        end
    end
end

-- cSlidingToGround (0x11d3d20), executeCheck (0xb275d0), PlayerGlobalParam._Sliding_EndDist/Time.
local function slide_ended(p)
    local slide = p.hunter:call(API.slide)
    return slide:call(API.distance) > 2.0 and slide:call(API.time) > 0.1
        and slide:call(API.flat_distance) > 2.7 and slide:call(API.flat_time) > 0.15
        or p.hunter:call(API.sensor):call(API.climb)
end

local function request_pair(wp, p, class, second)
    if not wp.parts.ask_for(p, class, before) then
        return false
    end

    p.hunter:call(core.API.request, sub, core.action_id(second[1], second[2]), false)
    return true
end

-- cWpSliding.executeNormal (0xf62f30) skips the slope check in Focus Mode.
local function slope(p)
    if kit.aiming(p) then
        return false
    end

    local catalog = sdk.get_managed_singleton("app.PlayerManager"):call(core.API.catalog)
    local angle = catalog:call(core.API.global_param):call(API.slide_angle)
    return p.hunter:call(API.sliding, angle, core.nullable_vec3())
end

function rush.combo(wp, p)
    if slope(p) then
        return wp.parts.ask_for(p, "cSlopeRushStart", before)
    end

    return request_pair(wp, p, "cRush", wp.data.actions.sub_cNothing_2)
end

-- cSuperStrongCounterAttack_Ex.doEnter (0xa176044) requests Rush before motion 234 when boosted.
function rush.counter(wp, p)
    return wp.parts.ask_for(p, boost.active and "cRush" or "cSuperStrongCounterAttack_Ex", before)
end

local guard_dodge = { [-1] = "cDodge", [0] = "cDodgeFront", "cDodgeBackLong", "cDodgeLeft", "cDodgeRight" }

local function guard_commands(wp, p)
    local _, cancel = wp.tracks(p)
    if wp.parts.open(p, cancel, "Guard") and core.keep(p, "KEEP_ATTACK_SP") then
        return request_pair(wp, p, "cGuard", wp.data.actions.sub_cGuardStart)
    end

    if wp.parts.taken(p, "DODGE", kit.in_window(cancel, "PreDodge", p.frame), wp.parts.open(p, cancel, "Dodge")) then
        local stamina = p.hunter:call(API.status):call(API.stamina)
        if stamina:call(API.enough, dodge) then
            local dir = weapon.direction(p)
            local target = kit.aiming(p) and guard_dodge[dir] or dir == -1 and "cDodge" or "cDodgeAllDir"
            return wp.parts.ask_for(p, target, before)
        end
    end

    if wp.parts.open(p, cancel, "Move") and core.stick(p) then
        return wp.parts.ask_for(p, "cMove", before)
    end
end

local function wall_hit(p, s)
    local work = p.handling:get_field("_RushLevelTimer") > 0 and weapon.command_work(p)
    if not work then
        return false
    end

    if not s.wall then
        s.wall = sdk.create_instance("app.btable.PlCommand.cWp06RushHitWall"):add_ref()
        s.wall:call(API.wall_enter, work)
    end

    if s.wall:call(API.wall_check, work) == 1 then
        s.wall:call(API.wall_hit, work)
        return true
    end
end

local function dodge_target(p, s)
    local dir = weapon.direction(p)
    if s.guarding and dir ~= 1 then
        return "cRushLoopToGuardLoop"
    elseif dir == -1 then
        return "cRushStop"
    end

    local stamina = p.hunter:call(API.status):call(API.stamina)
    if dir == 1 or stamina:call(API.enough, dodge) then
        return evade[dir]
    end
end

function rush.commands(wp, p, s)
    if s.name then
        return
    end

    if combo[s.class] and wp.input(p, "ATTACK_SP_00_01", "RUSH") then
        return rush.combo(wp, p)
    elseif s.class == "cFinishCounterStinger" and wp.input(p, "ATTACK_SP_01", "FINISH_STINGER_CHARGE") then
        return wp.parts.ask_for(p, "cFinishStingerChargeSP_01", before)
    elseif s.class == "cRushLoopToGuardLoop" then
        return guard_commands(wp, p)
    elseif s.class == "cWpSlidingSpOn" and p.hunter:call(API.ground) and slide_ended(p) then
        return wp.parts.ask_for(p, "cRush", before)
    end

    if s.rush then
        if boost.active or s.guarding then
            p.hunter:call(API.clear, moment)
        end

        if s.guarding and (p.commands and p.commands:call(core.API.check_normal, neutral)
            or core.command(p, "DODGE") and weapon.direction(p) ~= 1) then
            return wp.parts.ask_for(p, "cRushLoopToGuardLoop", before)
        end

        return
    end

    if not boost.active or not (step[s.class] or s.class == "cRushToTurn") or not p.hunter:call(API.ground) or motions.over(p) then
        return
    end

    if p.hunter:call(API.status):call(API.stamina):call(API.remaining) <= 0 then
        return wp.parts.ask_for(p, "cRushStop", before)
    elseif wall_hit(p, s) then
        return wp.parts.ask_for(p, "cRushRecoil", before)
    end

    local _, cancel = wp.tracks(p)
    if wp.parts.open(p, cancel, "STINGER") and (core.command(p, "ATTACK_00") or core.command(p, "ATTACK_01")) then
        local turn = core.command(p, "ATTACK_00") and weapon.direction(p) == 1
        local strong = p.handling:get_field("_RushLevel") == 1
        return wp.parts.ask_for(p, turn and "cRushToTurnStab" or strong and "cStrongStinger" or "cStinger", before)
    end

    if p.commands and p.commands:call(core.API.check_normal, neutral) and wp.parts.open(p, cancel, "RUSH_STOP") then
        return wp.parts.ask_for(p, "cRushStop", before)
    elseif core.command(p, "DODGE") then
        local target = dodge_target(p, s)
        if target and wp.parts.open(p, cancel, target == "cRushStop" and "RUSH_STOP" or "RUSH_TO_JUMP") then
            return wp.parts.ask_for(p, target, before)
        end
    end

    if p.handling:get_field("<IsCanRushSliding>k__BackingField") and slope(p) then
        return wp.parts.ask_for(p, "cRushToSliding", before)
    end
end

function rush.redirect(wp, p, s, target)
    if target == "cSuperStrongCounterAttack_Ex" and boost.active then
        return rush.counter(wp, p)
    elseif (target == "cSlopeRushStart" or target == "cRushToSliding") and kit.aiming(p) then
        return target == "cRushToSliding" or request_pair(wp, p, "cRush", wp.data.actions.sub_cNothing_2)
    elseif s.class == "cLandingToRush" and target == "cRushLoopToGuardLoop" then
        return true
    elseif s.class == "cWpSlidingSpOn" and target == "cWpSlidingSpOnToGardLoop" then
        return true
    elseif s.class == "cSlidingRushToGuardSliding" and target == "cWpSlidingSpOnToGardLoop" then
        return wp.parts.ask_for(p, "cRush", before)
    end

    if s.rush then
        -- checkGuard (0xc40d0c) suppresses S, TECHNICAL and TECHNICAL_M during Rush Guard.
        if s.guarding and upper[target] then
            local category, index = core.live_action(p.hunter, true)
            local idle = wp.data.actions.sub_cNothing_2
            if not s.upper and category == idle[1] and index == idle[2] then
                wp.play_upper(p, s, 65)
            end

            return true
        end

        if target == "cRushLoopToGuardLoop" then
            return true
        end

        if s.boost_rush and target == "cRecoil" then
            return true
        end

        if s.guarding and (target == "cRushToJump" or step[target]) then
            return wp.parts.ask_for(p, "cRushLoopToGuardLoop", before)
        end
    end
end

function rush.exit(wp, p, s, next)
    if reset_on_exit[s.class] or s.rush and next and next.name == "cBoostAction" then
        reset_level(p)
    end

    if s.rush then
        wp.end_upper(p, s)

        if s.boost_rush then
            p.handling:call(API.strong, false)
        end
    end
end

function rush.guide(wp, p, s)
    local ids = wp.data.guide.ids
    local class = s.class
    if class == "cRushToTurn" then
        return ids.WP06_EXP_RUSH_TO_TURN
    elseif class == "cRushStepLeft" or class == "cRushStepRight" then
        return class == "cRushStepLeft" and ids.WP06_EXP_RUSH_STEP_LEFT or ids.WP06_EXP_RUSH_STEP_RIGHT
    elseif s.finisher then
        return ids.WP06_EXP_BOOST_STINGER
    elseif boost.active then
        if s.rush or class == "cLandingToRush" or class == "cRushReadyAir" then
            return ids.WP06_EXP_BOOST_RUSH
        elseif class == "cRushLoopToGuardLoop" then
            return ids.WP06_EXP_BOOST_RUSH_LOOP_TO_GUARD_LOOP
        elseif class == "cRushJumpStab" then
            return ids.WP06_EXP_BOOST_RUSH_JUMP_STAB
        elseif sliding[class] or class == "cRushToSliding" or class == "cGuardSlidingToSlidingRush" then
            return ids.WP06_EXP_BOOST_SLIDING_RUSH
        end
    end
end

-- callRushAddEffect (0x2e2a86) and cStrongStinger (0x1064e48) renew the same loop.
local function effect(wp, p, s)
    local active = boost.active and p.handling:get_field("_RushLevel") == 1
    power.rush(wp, p, s.rush_effect or active and not reset_on_exit[s.class])

    if active then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

function rush.install(wp)
    local handling = sdk.find_type_definition(wp.owner)
    sdk.hook(handling:get_method(API.effect), function(args)
        local p, s = wp.player(), wp.state
        if p and wp.ready and s and core.same(p.handling, sdk.to_managed_object(args[2])) then
            return core.guard("Lance rush effect", effect, wp, p, s)
        end
    end)

    sdk.hook(handling:get_method(API.sub), function(args)
        local p, s = wp.player(), wp.state
        if p and s and step[s.class] and core.same(p.handling, sdk.to_managed_object(args[2])) and boosted(p, s) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)
end

return rush
