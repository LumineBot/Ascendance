local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local motions = require("ascendance.motions")
local weapon = require("ascendance.player.wpcommon.weapon")
local shield = require("ascendance.player.wpcommon.shield")
local air = require("ascendance.player.wp01.air")
local item = require("ascendance.player.wp01.item")
local aim = require("ascendance.player.wp01.aim")
local data = require("ascendance.data.wp01")

local API = core.api {
    update = { "app.cHunterWp01Handling", "doUpdate()" },
    chop = { "app.Wp01Action.cFinishSlash", "doUpdate()" },
    charge_master = { "app.cHunterWp01Handling", "isSkill_048_ValidAttack(app.HitInfo, System.Boolean)" },
    combo = { "app.user_data.cActionGuideDataSetting", "get_ActionGuideData_Wp01Cobmo()" },
    hit = { "app.cHunterWeaponHandlingBase", "get_IsHitAttackToEnemy()" },
    weapon = { "app.HunterCharacter", "get_Weapon()" },
    shell = { "app.Weapon", "createShell(System.Int32, app.cShellShootingInfo, System.Action`1<ace.ShellBase>)" },
    status = { "app.HunterCharacter", "onHunterStatusFlag(app.HunterDef.STATUS_FLAG)" },
    flag = { "app.HunterCharacter", "onWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    finish_hit = { "app.cHunterWp01Handling", "get_IsHitFinishAttack()" },
    input = { "app.cHunterActionBase", "get_ActionArg()" },
    active = { "app.cHunterActionArg", "get_IsEnableStartInputWorldDir()" },
    direction = { "app.cHunterActionArg", "get_StartInputWorldDir()" },
    turn = { "app.cHunterActionBase", "startAngleYRotToTarget(via.vec3, System.Single, app.mcAngleYRotator.SET_TYPE, via.curve.EaseType)" },
    rotate = { "app.HunterCharacter", "startAngleYRotator(System.Single, System.Single, "
        .. "app.mcAngleYRotator.SET_TYPE, via.curve.EaseType, System.Boolean)" },
}

local wp = weapon.new(data, {
    type = core.enum("app.WeaponDef.TYPE", "SHORT_SWORD"),
    guide_type = core.enum("app.ACTION_GUIDE_VIEW_PARAM_TYPE", "WP01"),
    owner = "app.cHunterWp01Handling",
    api = API,
    default = { "cSlash2", "cSlash3" },
    carriers = { cBoostSpinSlash2 = { "cSpinSlash2", "cSlash3" }, cBoostFinishSlash = { "cFinishSlashHit", "cFinishSlashAttack" } },
    clips = {
        cBoostAction = 10,
        cBoostAction2Land = 11,
        cBoostAction2Air = 12,
        cJumpSlashUp = 40,
        cBoostSpinSlash2 = 65,
        cBoostFinishSlash = 66,
        cBoostItemAttack = 30,
        cBoostAim = 50,
        cBoostAimRopeHookThrow = 52,
        cBoostAimMove = 53,
        cBoostAimFail = 56,
    },
    shield = { start = 20, loop = 21, ending = 22, arm = 23, hold = 24, finish = 90 },
})

wp.guide_by_id = kit.set(data.guide.ids.WP01_EXP_TRIGGER_BOOST)
local parts = wp.parts
local guard = core.enum("app.HunterDef.STATUS_FLAG", "GUARD")
local hold_rush = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP01_HOLD_RUSH_FINISH_INFO")
local hold_const = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP01_HOLD_CONST_INFO")
local rush = kit.set("cJustRushCombo0", "cJustRushCombo1", "cJustRushCombo2")
local after_guard = kit.set("cGuardReaction_Tech", "cGuardReaction_TechMiddle", "cJustGuardSlash", "cTechnicalGuardMove")
local chop = kit.set("cFinishSlashAttack", "cFinishSlashHit")

local keep = kit.set("cAimComboFinishBash", "cAimComboOldScar", "cAimComboOldScarFly", "cEmStepJumpSlash",
    "cEmStepJumpSlashEnd", "cJustRushStart", "cShieldBash3", "cSpinSlash2", "cSpinUpperSlash")
local before_all = "attack fall guard dodge sheathe slinger whetstone aim step walk"
local ids = data.guide.ids

local boosted_rush = {
    cJustRushCombo0 = ids.WP01_EXP_BOOST_JUST_RUSH_1,
    cJustRushCombo1 = ids.WP01_EXP_BOOST_JUST_RUSH_2,
    cJustRushCombo2 = ids.WP01_EXP_BOOST_JUST_RUSH_3,
}

function wp.can_trigger(p, s)
    return not s.name and (s.class == "cSpinSlash2" or s.class == "cFallBash" or chop[s.class])
end

function wp.prepare(p, s)
    if s.name:match("^cBoostAim") then
        wp.replace(s, s.action, "_ActionGuideID", s.move.ActionGuideID)
    elseif s.class == "cSpinSlash2" then
        wp.replace(s, s.action, "_TurnTime", s.move.TurnTime)
    end
end

function wp.enter(p, s, old, starting)
    if s.class == "cFinishSlash_2" and old and old.name == "cBoostSpinSlash2" then
        s.spin_finish = wp.action(p, s.class)
    end

    s.perfect = after_guard[s.class] or s.class == "cFinishSlash" and old and old.perfect

    if s.name == "cBoostAction" then
        s.no_guard_reaction = true
        p.hunter:call(API.status, guard)
    elseif s.name == "cBoostSpinSlash2" or s.name == "cBoostFinishSlash" then
        boost.confirm()
    end

    shield.enter(wp, p, s)
    air.enter(wp, p, s, starting)
    aim.enter(wp, p, s)
    item.enter(wp, p, s)
end

function wp.exit(p, old, s)
    aim.exit(wp, p, old, s)
    item.exit(wp, p, old, s)
end

local function lunge(p, s)
    if s.fresh and s.from.class == "cWpSlidingOn" then
        weapon.jump(p)
    end

    p.hunter:call(API.status, guard)

    -- cBoostAction.doUpdate (0x60c4790). The hit opens both follow-ups before ActionTrg1.
    if wp.fired(p, s, "ActionTrg1") then
        s.combo, s.high = true, true
    elseif wp.fired(p, s, "ActionTrg2") and weapon.direction(p) == 1 then
        wp.play(p, s, 17)
    end

    if p.handling:call(API.hit) then
        s.combo = true
    end
end

local function finish(p, s)
    boost.hold(0)
    p.hunter:call(API.flag, hold_const)
    p.hunter:call(API.flag, hold_rush)

    if s.fresh and (s.action:get_type_definition():is_a("app.Wp01Action.cFinishSlashAttack")
        or s.action:get_type_definition():is_a("app.Wp01Action.cFinishSlashHit")) then
        s.action:set_field("_IsComboLast", s.options.combo_last)
    end

    s.hit = s.hit or p.handling:call(API.finish_hit)
    if s.hit then
        kit.filter(p, 2)
    end
end

local function whirlwind(p, s)
    if s.normal then
        return false
    end

    local _, _, flags = wp.tracks(p)
    if boost.active and kit.in_window(flags, "Basic02_BoostTriggerTiming", p.frame) then
        -- checkFinishSlashBoostTrigger (0xdfb270) clears flag 23 if both buttons are held.
        s.normal = core.keep(p, "KEEP_ATTACK_00") and core.keep(p, "KEEP_ATTACK_01")
        return not s.normal
    end

    return s.triggered or s.whirlwind
end

local function start_turn(p, s)
    local arg = s.action:call(API.input)
    if not arg or not arg:call(API.active) then
        return
    end

    local direction = arg:call(API.direction)
    local limit = s.move.MaxTurnDeg
    if limit then
        -- cBoostFinishSlash.doEnter (0x609a7ac).
        local angle = kit.angle_to(p, direction)
        if angle then
            p.hunter:call(API.rotate, math.max(-limit, math.min(limit, angle)), s.move.TurnTime, 0, 8, false)
        end
    else
        s.action:call(API.turn, direction, s.move.TurnTime, 0, 8)
    end
end

local function keep_boost(p, s)
    if keep[s.class] or rush[s.class] or chop[s.class] or s.spin_finish then
        return true
    end

    if s.class == "cFinishSlash" then
        local action = wp.action(p, s.class)
        return action and action:get_type_definition():is_a("app.Wp01Action.cFinishSlash") and action:get_field("_Phase") == 0
    elseif s.class == "cShoRyuSlashLand" then
        local action = wp.action(p, s.class)
        return action and action:get_type_definition():is_a("app.Wp01Action.cShoRyuSlashLand") and action:get_field("_IsFromAimScar")
    end

    local category, index = core.live_action(p.hunter, true)
    local slash = data.actions.sub_cSlash4
    return category == slash[1] and index == slash[2]
end

function wp.step(p, s)
    if s.fresh and s.move and s.move.TurnTime and s.class ~= "cSpinSlash2" then
        start_turn(p, s)
    end

    if s.name == "cBoostAction" then
        lunge(p, s)
    elseif s.name == "cBoostAction2Land" or s.name == "cBoostSpinSlash2" then
        boost.hold(0)
    elseif s.name == "cBoostFinishSlash" then
        finish(p, s)
    elseif not s.name then
        if boost.active and keep_boost(p, s) then
            boost.hold(0)
        end

        if rush[s.class] and s.boosted and s.fresh then
            weapon.multiply(p, data.param.BoostJustRushSpeedRate)
        elseif chop[s.class] then
            s.whirlwind = whirlwind(p, s)
        end
    end

    if s.triggered or s.whirlwind or not s.name and s.class == "cSpinSlash2" and boost.active then
        kit.filter(p, 25) -- doBoostPassiveSuccess (0x8fd2c0)
    end

    air.step(wp, p, s)
    aim.step(wp, p, s)
    item.step(wp, p, s)
end

function wp.handling(p, s)
    shield.update(wp, p, s)
    item.update(wp, p, s)
end

local function follow_lunge(p, s)
    if s.combo then
        if wp.input(p, "ATTACK_00", "BOOST_ACTION2_COMBO_LAND") then
            return wp.start(p, "cBoostAction2Land", before_all)
        end

        if wp.input(p, "ATTACK_01", "BOOST_ACTION2_COMBO_AIR") then
            return wp.start(p, "cBoostAction2Air", before_all, { motion = s.high and 14 or 12 })
        end
    end

    return false
end

function wp.commands(p, s)
    if air.commands(wp, p, s) or aim.commands(wp, p, s) then
        return
    end

    if s.name == "cBoostAction" then
        if follow_lunge(p, s) then
            return
        end
    elseif s.name == "cBoostAction2Land" and wp.input(p, "ATTACK_00_01", "JUST_RUSH_COMBO_0") then
        if parts.ask_for(p, "cJustRushCombo0", before_all) then
            kit.mark_next(p, 56)
            return
        end
    elseif s.name == "cBoostSpinSlash2" then
        if wp.input(p, "ATTACK_00_DELAY", "ATTACK_00_COMBO") then
            return parts.ask_for(p, "cSlash1", before_all)
        elseif wp.input(p, "ATTACK_00_01", "FINISH_SLASH") then
            return parts.ask_for(p, "cFinishSlash_2", before_all)
        end
    elseif s.whirlwind then
        local action = wp.action(p, s.class)
        local last = action and action:get_field("_IsComboLast") == true
        return wp.start(p, "cBoostFinishSlash", before_all, { combo_last = last })
    elseif not s.name and s.class == "cSpinSlash2" and (s.triggered or boost.active) then
        return wp.start(p, "cBoostSpinSlash2", before_all)
    end

    if wp.boost_action(p) or shield.command(wp, p, s) then
        return
    end

    if item.commands(wp, p, s) then
        return
    end

    aim.input(wp, p, s)
end

function wp.redirect(p, s, target, category, index)
    if s.name == "cBoostAction" and category == 2 then
        return true
    end

    if s.name == "cBoostAction2Land" and (target == "cSlash3" or target == "cSlash2") then
        return parts.ask_for(p, "cSlash1", before_all)
    end

    -- Both Charged Chop rows after boosted Spinning Reaper use {2,8} (0x5bf32a6, 0xbd9e8a).
    if s.name == "cBoostSpinSlash2" and (target == "cFinishSlash" or target == "cSpinSlash") then
        return parts.ask_for(p, "cFinishSlash_2", before_all)
    end

    -- Wp01_Pack.table_0dfa98a7 checks the held finisher before Spinning Reaper.
    local landing = s.class == "cFallBashLand"
    if landing and target == "cFinishSlash" and parts.boost_row() then
        return parts.ask_for(p, "cFinishSlashComboLast", before_all)
    end

    if target == "cSpinSlash2" or target == "cSpinSlash" and (s.perfect or landing) then
        if parts.boost_row() and wp.row(p, "cBoostSpinSlash2") then
            return wp.start(p, "cBoostSpinSlash2", before_all)
        end
    end

    return air.redirect(wp, p, s, target, category) or aim.redirect(wp, p, s, target, category)
end

function wp.guide(p, s)
    local active = item.guide(wp)
    if active then
        return active
    end

    if s.name == "cBoostAimFail" then
        return s.move.ActionGuideID
    elseif s.name then
        return
    end

    local call

    if s.bash then
        call = ids.WP01_EXP_BOOST_FALL_BASH
    elseif boost.active and s.class == "cGuard" then
        call = ids.WP01_EXP_BOOST_GUARD
    elseif s.whirlwind then
        call = ids.WP01_EXP_BOOST_FINISH_SLAH
    elseif boost.active and s.class == "cSpinSlash2" then
        call = ids.WP01_EXP_BOOST_SPIN_SLASH2
    elseif boost.active and boosted_rush[s.class] then
        call = boosted_rush[s.class]
    else
        call = aim.guide(wp, p, s)
    end

    return weapon.program(p, call)
end

-- 0x10874a8 checks cFinishSlashHit and cFinishSlashAttack, the two carriers for EX66.
function wp.charge_master(s)
    if s and s.name == "cBoostFinishSlash" then
        return 0
    end
end

function wp.hooks()
    shield.reactions(wp)

    -- cFinishSlash.doEnter (0x5f7ee47) marks the finisher after cBoostSpinSlash2.
    sdk.hook(sdk.find_type_definition("app.Wp01Action.cFinishSlash"):get_method(API.chop), function(args)
        local s = wp.state
        if s and s.spin_finish and s.fresh and wp.player() and core.same(s.spin_finish, sdk.to_managed_object(args[2])) then
            core.guard("Charged Chop", wp.replace, s, s.spin_finish, "_IsComboLast", true)
        end
    end)

    -- cHunterWp01Handling.createFinishSlashShell (0x5fb8700).
    core.shared_pre("app.Weapon", API.shell, function(args)
        local p = wp.player()
        if p and boost.active and sdk.to_int64(args[3]) == 1 and wp.state and chop[wp.state.class]
            and core.same(p.hunter:call(API.weapon), sdk.to_managed_object(args[2])) then
            args[3] = sdk.to_ptr(7)
        end
    end)

    aim.install(wp)
    item.install(wp)
end

function wp.reset(p)
    shield.reset(wp, p)
    aim.reset(wp, p)
    item.reset(wp, p)
end

return wp
