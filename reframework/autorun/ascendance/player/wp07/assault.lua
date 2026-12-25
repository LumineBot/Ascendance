local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local weapon = require("ascendance.player.wpcommon.weapon")
local motions = require("ascendance.motions")
local shells = require("ascendance.player.wp07.shell")

local assault = {}
local rush = "cBoostAction"
local stop = "cBoostActionFinishStop"
local stab = "cBoostActionFinishStab"
local windup = "cBoostActionFinishParryJumpStart"
local jump = "cBoostActionFinishParryJump"
local dive = "cBoostActionFinishParryJumpAttack"
local reload = "cGuardReloadAttack"
local sweep = "cBoostDoubleSwing"

local API = core.api {
    swing = { "app.cWpAttackActionBase", "doUpdate()" },
    landing = { "app.PlayerCommonAction.cHunterActionSingleMotionBase", "doUpdate()" },
    motion = { "app.HunterCharacter", "get_HunterMot()" },
    basic = { "app.HunterCharacter.cMotionSupporter", "get_BaseBasicMotionSeq()" },
    trigger = { "app.motion_track.HunterBasic", "get_ActionTrg1()" },
    turn = { "app.HunterCharacter",
        "startAngleYRotator(System.Single, System.Single, app.mcAngleYRotator.SET_TYPE, via.curve.EaseType, System.Boolean)" },
    aim = { "app.cHunterActionArg", "get_IsAim()" },
    moving = { "app.cHunterActionArg", "get_IsEnableStartInputWorldDir()" },
    input = { "app.cHunterActionArg", "get_StartInputWorldDir()" },
    parry = { "app.cHunterWeaponHandlingBase", "get_ParryState()" },
    rate = { "app.HunterCharacter", "set_ActionRootTransRate(via.vec3)" },
    flag = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    reload = { "app.cHunterSkill", "getSkillReloadUpMotionSpeed()" },
    step_init = { "app.btable.PlCommand.cWpAirStepUpJudge", ".ctor()" },
    step = { "app.btable.PlCommand.cWpAirStepUpJudge", "judge(app.cPlayerBTableCommandWork, app.btable.PlCommand.cOptionArg)" },
}

local step_up = {
    [core.enum("app.btable.PlCommand.cWpAirStepUpJudge.RESULT", "UP_1")] = "cAirStepUpJust",
    [core.enum("app.btable.PlCommand.cWpAirStepUpJudge.RESULT", "UP_1_2")] = "cAirStepUp1",
    [core.enum("app.btable.PlCommand.cWpAirStepUpJudge.RESULT", "UP_2")] = "cAirStepUp2",
    [core.enum("app.btable.PlCommand.cWpAirStepUpJudge.RESULT", "UP_3")] = "cAirStepUp3",
}

local step_judge
local flying = { "fly_off" }
local air_below = "aim dodge fall guard sheathe slinger step walk whetstone"
local shots = kit.set("cShoot", "cShootCharge_2", "cNoAmmoReload", "cNoAmmo")

local disable_press = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_PRESS")
local parry_none = core.enum("app.HunterDef.PARRY_STATE", "NONE")
local cubic = core.enum("via.curve.EaseType", "OutCubic")
local finished = core.enum("ace.ActionDef.UPDATE_RESULT", "END")
local ongoing = core.enum("ace.ActionDef.UPDATE_RESULT", "CONTINUE")

local reload_motion = { [0] = 40, 43, 41, 42 }

function assault.prepare(wp, p, s)
    if s.name == reload then
        s.motion = reload_motion[weapon.direction(p)] or 44
    end
end

function assault.enter(wp, p, s, old)
    local name = s.name
    if name == rush then
        wp.heat = 0

        if old and old.class == "cWpSlidingOn" then
            weapon.jump(p)
        end
    elseif name == reload then
        if old and old.class == "cGuard" then
            p.hunter:call(API.turn, 0.0, 0.0, 0, cubic, false)
        end

        s.reload = true
    elseif name == jump then
        s.parried = old and old.parried
    end
end

local function parry(wp, p, s)
    if not s.parried and p.handling:call(API.parry) ~= parry_none then
        s.parried = true
        shells.heat(wp, p, 4)
    end
end

-- cBoostActionFinishStab 0x5fe67e6, cBoostActionFinishParryJumpAttack 0x78845f6.
local function turn(p, limit, seconds)
    local arg = p.hunter:call(core.API.hunter_context):call(core.API.action_arg)
    if not arg:call(API.aim) and arg:call(API.moving) then
        local angle = kit.angle_to(p, arg:call(API.input))
        p.hunter:call(API.turn, math.max(-limit, math.min(limit, angle)), seconds, 0, cubic, false)
    end
end

local function auger(wp, p, s)
    if s.fresh then
        turn(p, 60.0, 0.66)
    end

    wp.short(p)
    local _, _, flags = wp.tracks(p)
    local hit = s.hitting and kit.in_window(flags, "ActionFlag1", p.frame, wp.filters)
    p.hunter:call(API.rate, Vector3f.new(1, 1, hit and s.move.HittingMotionTransRate or 1))

    if kit.in_window(flags, "ActionFlag2", p.frame, wp.filters) then
        p.hunter:call(API.flag, disable_press)
    end
end

local function offset(wp, p, s)
    if s.fresh then
        weapon.jump(p, s.move.JumpParam)
    end

    if s.motion == 15 then
        if not s.burst and wp.fired(p, s, "ShootTrg") then
            s.burst = true
            shells.burst(wp, p, s)
        end

        parry(wp, p, s)
        p.hunter:call(wp.api.fly)

        if motions.over(p) then
            wp.play(p, s, wp.data.main_bank << 12 | 92)
        end
    end
end

-- cBoostActionFinishParryJumpAttack.doUpdate (0x7884850) checks for landing before motion end.
local function diving(wp, p, s, ended)
    if s.fresh then
        weapon.jump(p, s.move.FloatJumpParam)
        turn(p, 91.0, 0.5)
    end

    if weapon.landed(p) then
        wp.play(p, s, 18)
    else
        if s.motion == 16 and p.hunter:call(API.motion):call(API.basic):call(API.trigger) then
            weapon.jump(p, s.move.DiveJumpParam)
        end

        p.hunter:call(wp.api.fly)

        if s.motion == 16 and ended then
            wp.play(p, s, 17)
        end
    end

    return true
end

-- cBoostDoubleSwing.doUpdate (0xa90f719) starts the second swing before execAction records END.
local function second_swing(wp, p, s)
    wp.play(p, s, wp.data.main_bank << 12 | 281)
    return true
end

function assault.hooks(wp)
    local function before(args)
        local s = wp.state
        if s and (s.name == sweep and s.motion == 60 or s.name == dive and s.motion ~= 18)
            and core.same(s.action, sdk.to_managed_object(args[2])) then
            thread.get_hook_storage().assault = s
        end
    end

    local function after(result)
        local s = wp.state
        if s and thread.get_hook_storage().assault == s then
            local p = wp.player()
            local ended = sdk.to_int64(result) == finished
            if p and s.name == dive and s.motion ~= 18 and core.guard("Assault Dive", diving, wp, p, s, ended) then
                return sdk.to_ptr(ongoing)
            elseif p and s.name == sweep and ended and core.guard("Double Wide Sweep", second_swing, wp, p, s) then
                return sdk.to_ptr(ongoing)
            end
        end

        return result
    end

    sdk.hook(sdk.find_type_definition("app.cWpAttackActionBase"):get_method(API.swing), before, after)
    sdk.hook(sdk.find_type_definition("app.PlayerCommonAction.cHunterActionSingleMotionBase"):get_method(API.landing), before, after)
end

function assault.step(wp, p, s)
    local name = s.name
    if name == reload then
        wp.guard(p)
        boost.hold(100)

        if s.fresh then
            weapon.multiply(p, p.hunter:call(core.API.skill):call(API.reload))
        end

        if s.reloaded and not s.confirmed then
            -- WP07_RELOAD has no consumption row (getConsumptionParam, 0x55050e0).
            boost.confirm()
            s.confirmed = true
        end
    elseif name == rush then
        s.no_guard_reaction = wp.guard(p)

        if not s.reloaded and wp.fired(p, s, "ReloadTrg") then
            p.handling:call(wp.api.reload, false)
            s.reloaded = true
        end
    elseif name == stop then
        boost.hold(0)
        s.no_guard_reaction = wp.guard(p)
    elseif name == stab then
        boost.hold(0)
        auger(wp, p, s)
    elseif name == windup then
        boost.hold(0)
        kit.armor(p)
        parry(wp, p, s)
    elseif name == jump then
        boost.hold(0)
        kit.armor(p)
        offset(wp, p, s)
    elseif name == dive then
        boost.hold(0)
        kit.armor(p)
        wp.short(p)
        p.hunter:call(API.flag, disable_press)
    end
end

local function finisher(wp, p, s)
    if wp.ryuugeki(p) then
        return true
    elseif wp.input(p, "ATTACK_00_01", "SLASH_COMBO") then
        return wp.parts.ask_for(p, "cUpperSlash", wp.priority)
    end

    local thrust = s.name == stab
    if wp.input(p, "ATTACK_00", thrust and "BOOST_RUSH_STAB_PILE_SHOOT" or "BOOST_RUSH_PJ_PILE_SHOOT") then
        return wp.start(p, "cPileShoot", wp.priority, { motion = thrust and 61 or 62 })
    end

    if thrust and wp.input(p, "ATTACK_01", "BOOST_RUSH_STAB_REVOLVING_STEAK") then
        return wp.start(p, "cRevolvingSteakStart", wp.priority, { motion = 63 })
    end
end

local function loop(wp, p)
    return p.bank == wp.data.main_bank and p.motion_id == 92
end

-- Wp07.table_3fe9e324. Both carriers run the same ShootJudge before the landing rows.
local function jump_commands(wp, p, s)
    if wp.input(p, "ATTACK_00", "BOOST_RUSH_PARRY_JUMP_ATTACK")
        or wp.input(p, "ATTACK_01", "BOOST_RUSH_PARRY_JUMP_ATTACK") then
        return wp.start(p, dive, wp.priority)
    end

    if s.fresh or weapon.land(wp, p, air_below)
        or loop(wp, p) and wp.parts.late_rows(p, flying, false, air_below) then
        return true
    end

    local work = weapon.command_work(p)
    if work then
        if not step_judge then
            step_judge = sdk.create_instance("app.btable.PlCommand.cWpAirStepUpJudge"):add_ref()
            step_judge:call(API.step_init)
        end

        local target = step_up[step_judge:call(API.step, work, nil)]
        if target then
            wp.parts.ask_for(p, target, air_below)
        end
    end

    return true
end

function assault.commands(wp, p, s)
    local name = s.name
    if name == rush or name == stop then
        if name == rush and not s.fresh and motions.over(p) then
            return wp.start(p, stop, wp.priority)
        elseif wp.input(p, "ATTACK_00", "BOOST_RUSH_STAB") then
            return wp.start(p, stab, wp.priority)
        elseif wp.input(p, "ATTACK_01", "BOOST_RUSH_PARRY_JUMP_START") then
            return wp.start(p, windup, wp.priority)
        end

        return name == rush
    elseif name == windup then
        if not s.fresh and motions.over(p) then
            parry(wp, p, s)
            return wp.start(p, jump, wp.priority)
        end

        return true
    elseif name == jump then
        return jump_commands(wp, p, s)
    elseif name == stab or name == dive then
        return name == dive and s.motion ~= 18 or finisher(wp, p, s)
    end
end

function assault.redirect(wp, p, s, target, category)
    local name = s.name
    if name == jump and loop(wp, p) and shots[target] then
        return false
    elseif name == rush or name == windup or name == jump or name == dive and s.motion ~= 18 then
        return category == 2 or target == "cFall" or target == "cIdle" or target == "cMove"
    elseif name == dive and target == "cPileStab" then
        local _, cancel = wp.tracks(p)
        if wp.parts.open(p, cancel, "BOOST_RUSH_PJ_PILE_SHOOT") then
            return wp.start(p, "cPileShoot", wp.priority, { motion = 62 })
        end
    elseif name == stab then
        return category == 2
    end
end

return assault
