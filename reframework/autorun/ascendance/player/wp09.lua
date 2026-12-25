local core = require("ascendance.core")
local kit = require("ascendance.kit")
local weapon = require("ascendance.player.wpcommon.weapon")
local boost = require("ascendance.player.common.boost")
local guard = require("ascendance.player.wp09.guard")
local guide = require("ascendance.player.wp09.guide")
local driver = require("ascendance.player.wp09.driver")
local sword = require("ascendance.player.wp09.sword")
local axe = require("ascendance.player.wp09.axe")
local shell = require("ascendance.player.wp09.shell")
local hud = require("ascendance.player.wp09.hud")
local data = require("ascendance.data.wp09")

local API = core.api {
    update = { "app.cHunterWp09Handling", "doUpdate()" },
    charge_master = { "app.cHunterWp09Handling", "isSkill_048_ValidAttack(app.HitInfo, System.Boolean)" },
    combo = { "app.user_data.cActionGuideDataSetting", "get_ActionGuideData_Wp09Cobmo()" },
    shield = { "app.cHunterWp09Handling", "get_IsShieldEnhanced()" },
    change = { "app.cHunterWp09Handling", "changeMode(app.Wp09Def.MODE)" },
    add = { "app.cHunterWp09Handling", "addSwordEnergyPoint(System.Single)" },
    consume = { "app.cHunterWp09Handling", "consumeBin(System.Int32)" },
    over = { "app.cHunterWp09Handling", "isOverChargeReload()" },
    reload = { "app.cHunterWp09Handling", "reloadBin()" },
    flag = { "app.HunterCharacter", "onWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    has = { "app.HunterCharacter", "checkWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    status = { "app.HunterCharacter", "onHunterStatusFlag(app.HunterDef.STATUS_FLAG)" },
    weapon = { "app.HunterCharacter", "get_Weapon()" },
    object = { "via.Component", "get_GameObject()" },
}

local axes = { "cAxeVSlash", "cAxeUSlash" }
local swords = { "cSwordSlash2", "cSwordSlash1" }

local wp = weapon.new(data, {
    type = core.enum("app.WeaponDef.TYPE", "CHARGE_AXE"),
    guide_type = core.enum("app.ACTION_GUIDE_VIEW_PARAM_TYPE", "WP09"),
    owner = "app.cHunterWp09Handling",
    api = API,
    default = axes,
    carriers = {
        cBoostSwordEnergySlashCharge = { "cSwordSlash1", "cAxeVSlash" },
        cBoostSwordEnergySlash = swords,
        cBoostSwordEnergySlashNoCharge = swords,
        -- Stationary Full Release keeps this action through the morph back to sword.
        cBoostSuperDischargeSlash = swords,
        cAxeSuperDischargeEnd = swords,
    },
    clips = {
        cBoostAction = 40,
        cBoostAxeActionGuardSuccess = 41,
        cAxeDischargeSlash2Start = 44,
        cAxeSuperDischargeQuickReload = 48,
        cBoostSuperDischargeSlash = 50,
        cBoostSuperDischargeSlashMove = 51,
        cBoostSwordEnergySlashCharge = 70,
        cBoostSwordEnergySlash = 72,
        cBoostSwordEnergySlashNoCharge = 73,
    },
    shield = { start = 140, loop = 141, ending = 142, arm = 143, hold = 144, finish = 90 },
    sword = core.enum("app.Wp09Def.MODE", "SWORD"),
    axe = core.enum("app.Wp09Def.MODE", "AXE"),
    transform = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP_TRANSFORM_ATTACK"),
    force = core.enum("app.WeaponDef.CONTINUE_FLAG", "FORCE_TRANFORM_PARTS"),
    overcharge = kit.find_filter("app.Wp09_MotSeqFilter", "Over_Charge"),
    before_all = "attack fall guard dodge sheathe slinger whetstone aim step walk",
    guard = guard,
    shell = shell,
})

wp.guide_by_id = kit.set(data.guide.ids.WP09_EXP_TRIGGER_BOOST)

local keep = {
    cSwordEnergyCharge = 500,
    cSwordEnergyChargeFail = 500,
    cBoostSwordEnergySlashCharge = 0,
    cBoostSwordEnergySlash = 0,
    cBoostSwordEnergySlashNoCharge = 0,
    cBoostAxeActionGuardSuccess = 0,
    cAxeAttributeSlash1 = 100,
    cAxeAttributeSlash1Front = 100,
    cAxeAttributeSlash2 = 200,
    cAxeDischargeStart = 300,
    cAxeDischargeStart_2 = 300,
    cAxeDischargeSlash = 300,
    cAxeDischargeSlash2Start = 400,
    cAxeDischargeSlash2 = 400,
    cAxeSuperDischargeQuickReload = 400,
    cBoostSuperDischargeSlash = 400,
    cBoostSuperDischargeSlashMove = 400,
    cAxeFinishDischargeSlash = 0,
    cAxeSuperDischargeSlash = 0,
}

function wp.ask(p, name)
    return wp.parts.ask_for(p, name, wp.before_all)
end

function wp.begin(p, name, options)
    return wp.start(p, name, wp.before_all, options)
end

function wp.charge(p)
    if wp.parts.boost_row() then
        return wp.begin(p, "cBoostSwordEnergySlashCharge")
    end

    return wp.ask(p, "cSwordEnergySlashCharge")
end

function wp.reload(p, s)
    if s.over and wp.overcharge then
        kit.filter(p, wp.overcharge.number, wp.overcharge.page)
    end

    if not s.reloaded and wp.fired(p, s, "ReloadTrg") then
        s.reloaded = true

        if p.handling:get_field("_SwordEnergyState") ~= 0 then
            p.handling:call(API.reload)
        end
    end
end

function wp.before_inputs(p)
    sword.select(wp, p)
    local sword_mode = p.handling:get_field("_Mode") == wp.sword
    local on = sword_mode and 6 or 0
    wp.gesture_clips.boost_on = on
    wp.gesture_clips.boost_failed = on + 4
    wp.gesture_cues.boost_on = data.gesture_sounds[on]
    wp.gesture_cues.boost_failed = data.gesture_sounds[on + 4]
    wp.gesture_upper.boost_on = on + 1
    wp.gesture_upper.boost_off = on + 3
    wp.gesture_upper.boost_failed = on + 5
    wp.carriers.cBoostAction = sword_mode and swords or axes
    wp.clips.cBoostAction = sword_mode and 60 or 40
end

function wp.can_trigger(p, s)
    return s.class == "cSwordEnergySlashCharge" or s.name == "cAxeSuperDischargeQuickReload"
end

function wp.enter(p, s, old)
    guard.enter(wp, p, s, old)
    driver.enter(wp, p, s, old)
    sword.enter(wp, p, s, old)
    axe.enter(wp, p, s, old)
end

function wp.exit(p, s, next)
    driver.exit(wp, p, s)
    sword.exit(wp, p, s, next)
    axe.exit(wp, p, s)
end

function wp.step(p, s)
    if not s.name and (s.class == "cSwordAimSlash" or s.class == "cAxeAimSlash") then
        weapon.aim_armor(p)
    end

    local name = s.name
    axe.recover(wp, p, s)
    local priority = keep[name or s.name or s.class]
    if priority then
        boost.hold(priority)
    end

    if s.name then
        local m = wp.tracks(p)
        if m and kit.key_at(m.motion_phase, p.frame) == "PHASE_2" then
            p.hunter:call(API.flag, wp.force)
        end
    end

    driver.step(wp, p, s)
    sword.step(wp, p, s)
    axe.step(wp, p, s)
end

function wp.handling(p, s)
    guard.update(wp, p, s)
    sword.update(wp, p, s)
    shell.update(wp, p)
end

function wp.commands(p, s)
    if not s.name and s.category == 1 and s.class == "cUseItemToishi" then
        return guard.sharpen(wp, p, s)
    end

    if driver.commands(wp, p, s) or axe.commands(wp, p, s) then
        return
    end

    local below = s.name and data.below_boost_action[s.name]
    if wp.boost_action(p, nil, below) or guard.commands(wp, p, s) then
        return
    end

    sword.commands(wp, p, s)
end

function wp.redirect(p, s, target, category, index, arg)
    return driver.redirect(wp, p, s, target, category, arg)
        or axe.redirect(wp, p, s, target, category)
        or sword.redirect(wp, p, s, target, category)
        or guard.redirect(wp, p, s, target)
end

function wp.guide(p, s)
    return guide(wp, p, s)
end

-- 0xdcee18 branches to the phial check before the sword action checks.
function wp.charge_master(s, args)
    if s and s.name == "cBoostSwordEnergySlash" and sdk.to_int64(args[4]) & 1 == 0 then
        return 1
    end
end

function wp.hooks()
    axe.install(wp)
    driver.install(wp)
    shell.install(wp)
    hud.install(wp)
end

function wp.reset(p)
    guard.reset(wp, p)
    sword.reset(wp, p)
    axe.reset(wp, p)
    shell.reset(wp, p)
    hud.reset()
end

return wp
