local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.boost")
local weapon = require("ascendance.weapon")
local shield = require("ascendance.shield")
local assault = require("ascendance.wp07_assault")
local effects = require("ascendance.wp07_effects")
local stake = require("ascendance.wp07_stake")
local charge = require("ascendance.wp07_charge")
local shells = require("ascendance.wp07_shells")
local data = require("ascendance.data.wp07")

local API = core.api {
    update = { "app.cHunterWp07Handling", "doUpdate()" },
    combo = { "app.user_data.cActionGuideDataSetting", "get_ActionGuideData_Wp07Cobmo()" },
    loaded = { "app.cHunterWp07Handling", "get_IsLoadedAmmo()" },
    pile = { "app.cHunterWp07Handling", "get_IsPileLoaded()" },
    dull = { "app.cHunterWp07Handling", "get_IsNoKireajiToShot()" },
    ready = { "app.cHunterWp07Handling", "get_CanRyuugekiShoot()" },
    reload = { "app.cHunterWp07Handling", "reloadShell(System.Boolean)" },
    gauge = { "app.cHunterWp07Handling", "requestRyuugekiAdd(System.Single, System.Boolean)" },
    status = { "app.HunterCharacter", "onHunterStatusFlag(app.HunterDef.STATUS_FLAG)" },
    flag = { "app.HunterCharacter", "onWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    hunter_flag = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    fly = { "app.HunterCharacter", "toFly()" },
}

local wp = weapon.new(data, {
    type = core.enum("app.WeaponDef.TYPE", "GUN_LANCE"),
    guide_type = core.enum("app.ACTION_GUIDE_VIEW_PARAM_TYPE", "WP07"),
    owner = "app.cHunterWp07Handling",
    api = API,
    default = { "cSwing", "cJumpFullBurstLand" },
    carriers = {
        cGuardReloadAttack = { "cSlidingStop", "cSlidingToWalk" },
        cBoostDoubleSwing = "cSwing",
    },
    clips = {
        cBoostAction = 10,
        cBoostActionFinishStop = 11,
        cBoostActionFinishStab = 12,
        cBoostActionFinishParryJumpStart = 14,
        cBoostActionFinishParryJump = 15,
        cBoostActionFinishParryJumpAttack = 16,
        cRevolvingSteakStart = 20,
        cRevolvingSteakShoot = 21,
        cRevolvingSteakEnd = 22,
        cRevolvingSteakFullReloadAttack = 23,
        cRevolvingSteakConstStart = 24,
        cRevolvingSteakConstShoot = 26,
        cGuardReloadAttack = 44,
        cBoostDoubleSwing = 60,
    },
    shield = { start = 50, loop = 51, ending = 52, arm = 53, hold = 54, finish = 90 },
})

local ids = data.guide.ids
local parts = wp.parts
local guard = core.enum("app.HunterDef.STATUS_FLAG", "GUARD")
local short = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP07_SHORT_RYUUGEKI")
local no_aim_turn = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_AIM_TURN")
local perfect = kit.set("cGuardReaction_Tech", "cGuardReaction_TechMiddle")
local forward = core.enum("app.PlayerCommand.TYPE", "ATTACK_00_FRONT")
local moving = core.enum("app.PlayerCommand.TYPE", "ATTACK_00_LSTICK")
local keep = kit.set("cVerticalSlash", "cStab2", "cGuardStab1", "cGuardStab2", "cFullBurst", "cJumpSlash", "cJumpSlashLand")
local burst = kit.set("cBulletFire", "cBulletFireReload")

local boosted = {
    cBulletFire = ids.WP07_EXP_BOOST_BULLET_FIRE,
    cBulletFireReload = ids.WP07_EXP_BOOST_BULLET_FIRE_RELOAD,
    cGuard = ids.WP07_EXP_BOOST_GUARD,
    cGuardReaction_Tech = ids.WP07_EXP_BOOST_GUARD_REACTION,
    cGuardReaction_TechMiddle = ids.WP07_EXP_BOOST_GUARD_REACTION,
}

wp.guide_by_id = kit.set(ids.WP07_EXP_TRIGGER_BOOST)
wp.priority = "attack aim dodge fall guard sheathe slinger step walk whetstone"

function wp.can_trigger(p, s)
    return not s.name and burst[s.class]
end

function wp.guard(p)
    local _, _, flags = wp.tracks(p)
    if kit.in_window(flags, "ActionFlag1", p.frame, wp.filters) then
        p.hunter:call(API.status, guard)
        return true
    end
end

function wp.short(p)
    p.hunter:call(API.flag, short)
end

function wp.reload(p)
    if parts.boost_row() then
        return wp.start(p, "cGuardReloadAttack", wp.priority)
    end

    return parts.ask_for(p, "cReload", wp.priority)
end

function wp.ryuugeki(p)
    if wp.input(p, "ATTACK_SP_00_01", "RYUUGEKI") then
        return parts.ask_for(p, p.handling:call(API.ready) and "cRyuugekiStart" or "cNoAmmo", wp.priority)
    end
end

function wp.prepare(p, s)
    if s.move and s.move.ActionGuideID ~= -1 then
        wp.replace(s, s.action, "_ActionGuideID", s.move.ActionGuideID)
    end

    assault.prepare(wp, p, s)
end

function wp.enter(p, s, old, starting)
    shield.enter(wp, p, s)
    s.perfect = perfect[s.class]
    if s.perfect and boost.active then
        p.handling:call(API.gauge, data.param.BoostGuardRyuugekiAdd, false)
    end

    assault.enter(wp, p, s, old)
    stake.enter(wp, p, s, starting)
    charge.enter(wp, p, s, old)
    effects.enter(wp, s)
end

function wp.exit(p, old, s)
    -- cBlockFinish.doExit (0xa5a1a96), including the guard timer in doBaseActionEnter.
    if old.class == "cBlockFinish" and not old.name and s and not s.name
        and (s.class == "cRyuugekiStart" or s.class == "cGuard" or s.class == "cGuardWalk") then
        wp.short(p)
    end

    if old.reload and not old.reloaded then
        p.handling:call(API.reload, false)
    end

    stake.exit(wp, p, old, s)
end

function wp.step(p, s)
    if not s.name and keep[s.class] then
        boost.hold(0)
    elseif not s.name and s.class == "cBulletFireReload" then
        s.no_guard_reaction = boost.active
    elseif not s.name and s.class == "cRyuugekiIdle" then
        p.hunter:call(API.hunter_flag, no_aim_turn)
    end

    shells.step(wp, p)

    if s.reload and not s.reloaded and wp.fired(p, s, "ReloadTrg") then
        p.handling:call(API.reload, false)
        s.reloaded = true
    end

    assault.step(wp, p, s)
    stake.step(wp, p, s)
    charge.step(wp, p, s)
    effects.update(wp, p, s)
end

function wp.handling(p, s)
    shield.update(wp, p, s)
end

function wp.after(p)
    if wp.shell_glow and wp.shell_glow.frame ~= kit.frame then
        effects.stop_shell(wp, p)
    end
end

function wp.dash(p, front)
    local _, cancel = wp.tracks(p)
    if p.commands and parts.open(p, cancel, "DASH_SLASH") and p.commands:call(core.API.check_normal, front and forward or moving) then
        return parts.ask_for(p, "cDashSlash", wp.priority)
    end
end

local function follow(p, s)
    local reload = s.name == "cGuardReloadAttack"
    local stop = s.name == "cBoostActionFinishStop"

    if not stop and wp.dash(p, not reload) then
        return true
    elseif not stop and wp.ryuugeki(p) then
        return true
    elseif wp.input(p, "ATTACK_00_01", "SLASH_COMBO") then
        return parts.ask_for(p, reload and "cVerticalSlash" or "cUpperSlash", wp.priority)
    elseif not stop and wp.input(p, "ATTACK_SP_00", "STAB_COMBO") then
        return parts.ask_for(p, "cGuardStab1", wp.priority)
    elseif wp.input(p, "ATTACK_00", "STAB_COMBO") then
        return parts.ask_for(p, "cStab1", wp.priority)
    elseif not reload and not stop and wp.input(p, "ATTACK_SP_01", "RELOAD") then
        return wp.reload(p)
    end
end

function wp.commands(p, s)
    if assault.commands(wp, p, s) or stake.commands(wp, p, s) or charge.commands(wp, p, s) then
        return
    end

    if wp.boost_action(p) or stake.evade(wp, p, s) or shield.command(wp, p, s) then
        return
    end

    if s.perfect then
        if wp.ryuugeki(p) then
            return true
        end

        if wp.input(p, "ATTACK_00_01", "SLASH_COMBO") then
            if parts.boost_row() then
                return wp.start(p, "cBoostDoubleSwing", wp.priority)
            end

            return parts.ask_for(p, "cVerticalSlash", wp.priority)
        end
    elseif s.name == "cGuardReloadAttack" or s.name == "cBoostActionFinishStop" or s.name == "cRyuugekiToMove" then
        return follow(p, s)
    end
end

function wp.redirect(p, s, target, category, index)
    if assault.redirect(wp, p, s, target, category) or stake.redirect(wp, p, s, target, category)
        or charge.redirect(wp, p, s, target, category, index) then
        return true
    end

    if s.name == "cGuardReloadAttack" then
        if target == "cSlidingSlash" or target == "cUpperSlash" or target == "cReload" then
            return true
        end
    elseif s.name == "cBoostActionFinishStop" or s.name == "cBoostActionFinishParryJumpAttack" then
        if target == "cGuardStab1" or target == "cPileStab" or target == "cBulletFire" or target == "cQuickReload" then
            return true
        end
    end

    if parts.boost_row() then
        if target == "cSwing" and wp.row(p, "cBoostDoubleSwing") then
            return wp.start(p, "cBoostDoubleSwing", wp.priority)
        end

        if category == 2 and index >= 40 and index <= 48 and wp.row(p, "cGuardReloadAttack") then
            return wp.reload(p)
        end
    end
end

function wp.guide(p, s)
    if s.stake then
        return stake.guide(wp, p, s)
    elseif s.charging and s.aim then
        return data.moves.cShootChargeAim.ActionGuideID
    elseif not s.name and s.category == 2 and s.index >= 3 and s.index <= 5 then
        return ids.WP07_EXP_MOVE_SWING
    elseif not s.name and boost.active and boosted[s.class] then
        return weapon.program(p, boosted[s.class])
    end
end

function wp.hooks()
    shield.reactions(wp)
    assault.hooks(wp)
    shells.hooks(wp)
    stake.hooks(wp)
    charge.hooks(wp)
    effects.hooks(wp)
end

function wp.reset(p)
    shield.reset(wp, p)
    shells.reset(wp)
    stake.reset(wp)
end

return wp
