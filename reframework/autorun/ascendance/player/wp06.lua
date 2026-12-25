local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local weapon = require("ascendance.player.wpcommon.weapon")
local motions = require("ascendance.motions")
local shield = require("ascendance.player.wpcommon.shield")
local charge = require("ascendance.player.wp06.charge")
local power = require("ascendance.player.wp06.power")
local counter = require("ascendance.player.wp06.counter")
local rush = require("ascendance.player.wp06.rush")
local shell = require("ascendance.player.wp06.shell")
local data = require("ascendance.data.wp06")

local API = core.api {
    update = { "app.cHunterWp06Handling", "doUpdate()" },
    charge_master = { "app.cHunterWp06Handling", "isSkill_048_ValidAttack(app.HitInfo, System.Boolean)" },
    guard = { "app.WpCommonActions.cGuard", "doEnter()" },
    combo = { "app.user_data.cActionGuideDataSetting", "get_ActionGuideData_Wp06Cobmo()" },
    flag = { "app.HunterCharacter", "checkWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    turn_info = { "app.cHunterBaseActionBase", "get_StartTurnInfo()" },
}

local wp = weapon.new(data, {
    type = core.enum("app.WeaponDef.TYPE", "LANCE"),
    guide_type = core.enum("app.ACTION_GUIDE_VIEW_PARAM_TYPE", "WP06"),
    owner = "app.cHunterWp06Handling",
    api = API,
    default = { "cShieldBash", "cStrongStab1" },
    carriers = {
        cBoostActionAttack = "cFullSwing2",
        cParryCloseMove = "cStrongStab1",
        cParryCloseStrongStab = "cFullSwing2",
    },
    clips = {
        cBoostAction = 10,
        cBoostActionAttack = 12,
        cParryCloseMove = 15,
        cParryCloseStrongStab = 17,
    },
    shield = { start = 50, loop = 51, ending = 52, arm = 53, hold = 54, finish = 90 },
})

local dash = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP06_DO_GUARD_DASH")
local ids = data.guide.ids
wp.guide_by_id = kit.set(ids.WP06_EXP_TRIGGER_BOOST)

local boosted = {
    cGuard = ids.WP06_EXP_BOOST_GUARD,
    cStab1 = ids.WP06_EXP_BOOST_STAB_1,
    cStab2 = ids.WP06_EXP_BOOST_STAB_2,
    cStab3 = ids.WP06_EXP_BOOST_STAB_3,
    cStabUp1 = ids.WP06_EXP_BOOST_STAB_UP_1,
    cStabUp2 = ids.WP06_EXP_BOOST_STAB_UP_2,
    cStabUp3 = ids.WP06_EXP_BOOST_STAB_UP_3,
    cFullSwing2 = ids.WP06_EXP_BOOST_FULL_SWING_2,
    cFullSwing3 = ids.WP06_EXP_BOOST_FULL_SWING_3,
    cStrongStab1 = ids.WP06_EXP_BOOST_STRONG_STAB_1,
}

local shield_follow = kit.set("cStab1", "cStabUp1", "cStrongStab1")
local before = "attack guard aim dodge sheathe step slinger whetstone walk"

function wp.end_upper(p, s)
    if s.upper then
        motions.sub_end(p, 0, data.bank, s.upper)
        motions.sub_end(p, 1, data.bank, s.upper + 1, true)
        s.upper = nil
    end
end

-- wpEX06 marks the center-of-gravity clips Add (startLinkedMotion_HunterSubActionCore, 0xb22a08).
function wp.play_upper(p, s, first)
    wp.end_upper(p, s)
    s.upper = first

    for slot = 0, 1 do
        local id = first + slot
        motions.set_sub(p, slot, data.bank, id, {
            add = slot == 1,
            moving = 1.0,
            speed = 1.0,
            observe = true,
            connect = data.sub_connect[id],
        })
    end
end

function wp.single_motion(p, s, id)
    local action = wp.action(p, s.class)
    if action and action:get_type_definition():is_a("app.PlayerCommonAction.cHunterActionSingleMotionBase") then
        wp.replace(s, action:get_field("_SetMotionID"), "_MotionSetID", wp.motion(id))
    end
end

function wp.can_trigger(p, s)
    return not s.name and counter.can_trigger(p, s)
end

function wp.prepare(p, s)
    if s.name == "cParryCloseStrongStab" then
        local turn = s.action:call(API.turn_info)
        local combo = turn:get_field("_TurnParam"):get_field("_ComboTurnParam")
        local source = s.move.StartTurnInfo
        wp.replace(s, turn, "_UseCustomTurnParam", source.UseCustomTurnParam)
        wp.replace(s, combo, "_TurnMaxDeg", source.TurnParam.ComboTurnParam.TurnMaxDeg)
    end
end

function wp.enter(p, s, old)
    s.shield_combo = not s.name and s.class == "cShieldBash" and p.hunter:call(API.flag, dash)
    s.guard_variant = s.class == "cAttackCancelGuard"
    if s.class ~= "cGuard" and not s.guard_variant then
        shield.enter(wp, p, s)
    end

    power.enter(wp, p, s, old)
    counter.enter(wp, p, s, old)
    rush.enter(wp, p, s, old)
    charge.enter(wp, p, s, old)
end

function wp.exit(p, old, s)
    charge.exit(wp, p, old, s)
    rush.exit(wp, p, old, s)
end

function wp.step(p, s)
    if not s.name and s.class == "cAimAttackHitPush" then
        kit.armor(p)
    end

    power.step(wp, p, s)
    charge.step(wp, p, s)
    counter.step(wp, p, s)
    rush.step(wp, p, s)
    shell.update(wp, p, s)
end

function wp.handling(p, s)
    shield.update(wp, p, s)
    power.update(wp, p, s)
end

function wp.after(p)
    local b = wp.buff
    if b and (b.hidden or b.quiet or b.sound_version) then
        core.guard("Lance sound", power.sound, wp, p)
    end
end

function wp.commands(p, s)
    if charge.commands(wp, p, s) or counter.commands(wp, p, s) or rush.commands(wp, p, s) then
        return
    end

    if wp.boost_action(p) or shield.command(wp, p, s) then
        return
    end

    if s.shield_combo and not (core.command(p, "ATTACK_SP_00_01") or core.command(p, "ATTACK_SP_01")) then
        if wp.input(p, "ATTACK_00_01_DELAY", "STAB_COMBO") then
            return wp.parts.ask_for(p, "cStrongStab1", before)
        elseif wp.input(p, "ATTACK_00_DELAY", "STAB_COMBO") then
            return wp.parts.ask_for(p, "cStab2", before)
        elseif wp.input(p, "ATTACK_01_DELAY", "STAB_COMBO") then
            return wp.parts.ask_for(p, "cStabUp2", before)
        end
    end
end

function wp.redirect(p, s, target, category)
    if s.shield_combo and shield_follow[target] then
        return true
    end

    return charge.redirect(wp, p, s, target, category) or rush.redirect(wp, p, s, target)
end

function wp.guide(p, s)
    if s.name then
        return
    elseif s.class and s.class:match("^cGuardDash") then
        return ids.WP06_EXP_GUARD_DASH
    end

    local id = counter.guide(wp, p, s) or rush.guide(wp, p, s) or boost.active and boosted[s.class]

    if s.class == "cRushToTurn" or s.class == "cRushStepLeft" or s.class == "cRushStepRight" then
        return id
    end

    return weapon.program(p, id)
end

-- cHunterWp06Handling.isSkill_048_ValidAttack (0x1018a97).
function wp.charge_master(s)
    if s and s.name == "cBoostActionAttack" and s.level > 0 then
        return 1
    end
end

function wp.hooks()
    -- cGuard.setStartMotion writes the normal motion just before the common guard reads it (0x5b85586).
    sdk.hook(sdk.find_type_definition("app.WpCommonActions.cGuard"):get_method(API.guard), function(args)
        local p, s = wp.player(), wp.state
        if p and s and (s.class == "cGuard" or s.guard_variant)
            and core.same(wp.action(p, s.class), sdk.to_managed_object(args[2])) then
            core.guard("Lance guard", shield.enter, wp, p, s)
        end
    end)

    charge.install(wp)
    power.install(wp)
    counter.install(wp)
    rush.install(wp)
    shell.install(wp)
end

function wp.reset(p)
    if wp.state and p and p.handling and p.handling:get_type_definition():is_a(wp.owner) then
        wp.exit(p, wp.state, nil)
    end

    power.reset(wp, p)
    shield.reset(wp, p)
    wp.bursts = nil
end

return wp
