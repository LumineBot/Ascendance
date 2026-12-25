local core = require("ascendance.core")
local boost = require("ascendance.player.common.boost")
local rates = require("ascendance.player.wp13.rates")
local kit = require("ascendance.kit")
local fx = require("ascendance.fx")
local sound = require("ascendance.sound")
local weapon = require("ascendance.player.wpcommon.weapon")
local bowgun = require("ascendance.player.wpgun")
local dragon = require("ascendance.player.wp13.dragon")
local custom = require("ascendance.player.wpgun.custom")
local counter = require("ascendance.player.wp13.counter")
local ranged = require("ascendance.player.wpcommon.ranged_shells")
local shots = require("ascendance.player.wp13.shots")
local dodge = require("ascendance.player.wp13.dodge")
local dash = require("ascendance.player.wp13.dash")
local hud = require("ascendance.player.wp13.hud")
local kick = require("ascendance.player.wp13.kick")
local chaser = require("ascendance.player.wp13.chaser")
local guide = require("ascendance.player.wp13.guide")
local data = require("ascendance.data.wp13")

local API = core.api {
    update = { "app.cHunterWp13Handling", "doUpdate()" },
    combo = { "app.user_data.cActionGuideDataSetting", "get_ActionGuideData_Wp13Cobmo()" },
    arg = { "app.cHunterContext", "get_ActionArg()" },
    aim = { "app.cHunterActionArg", "get_IsAim()" },
    camera = { "app.cHunterActionArg", "get_CameraLookAtDir()" },
    target = { "app.cHunterActionArg", "get_ShootTargetPos()" },
    flag = { "app.HunterCharacter", "onWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    adjust = { "app.Wp13Action", "useGunnerAimAdjust(app.HunterCharacter, via.vec3)" },
    turn = { "app.HunterCharacter", "rotateAimTurnLook(System.Single)" },
    selected = { "app.cHunterWpGunHandling", "get_ShellType()" },
    rapid = { "app.cHunterWp13Handling", "get_IsRapidShotBoost()" },
    catch = { "app.cHunterWp13Handling", "get_IsCatchReloading()" },
    gauge = { "app.cHunterWp13Handling", "get_RapidShotBoostInfo()" },
    add = { "app.Wp13Def.cRapidShotBoostInfo", "addEnergy(System.Single)" },
    level = { "app.cHunterSkill", "getSkillLevel(app.HunterDef.Skill, System.Boolean, System.Boolean)" },
    info = { "app.cHunterSkill", "getSkillInfo(app.HunterDef.Skill)" },
    rows = { "app.EquipDef.EquipSkillData", "get_SkillLevelData()" },
    count = { "System.Collections.Generic.List`1<app.user_data.SkillData.cData>", "get_Count()" },
    row = { "System.Collections.Generic.List`1<app.user_data.SkillData.cData>", "get_Item(System.Int32)" },
    values = { "app.user_data.SkillData.cData", "get_value()" },
}

local wp = weapon.new(data, {
    type = core.enum("app.WeaponDef.TYPE", "LIGHT_BOWGUN"),
    guide_type = core.enum("app.ACTION_GUIDE_VIEW_PARAM_TYPE", "WP13"),
    owner = "app.cHunterWp13Handling",
    api = API,
    default = { "cAddShootEnd", "cStrike" },
    below = "attack dodge sheathe slinger whetstone aim walk",
    carriers = {
        cBoostDashSlidingFront = "cSlideDodgeFront",
        cBoostDashSlidingBack = "cSlideDodgeBack",
        cBoostDashSlidingLeft = "cSlideDodgeLeft",
        cBoostDashSlidingRight = "cSlideDodgeRight",
    },
    clips = {
        cBoostDashMove = 4,
        cBoostDashShoot = 40,
        cBoostDashSlidingFront = 6,
        cBoostDashSlidingBack = 7,
        cBoostDashSlidingLeft = 8,
        cBoostDashSlidingRight = 9,
        cJustDodgeFront = 30,
        cJustDodgeBack = 31,
        cJustDodgeLeft = 32,
        cJustDodgeRight = 33,
        cBoostKickUpStart = 100,
        cBoostKickUpLanding = 103,
        cBoostKickUpHitJump = 104,
        cBoostKickUpShootEnd = 110,
        cBoostKickUpShootLanding = 112,
    },
})

local adjust = sdk.find_type_definition("app.Wp13Action"):get_method(API.adjust)
local range = core.enum("app.WeaponDef.CONTINUE_FLAG", "WPGUN_KEEP_AIM_RANGE")
local focus = core.enum("app.HunterDef.Skill", "HunterSkill_022")
local vibrations = {}

wp.guide_by_id = kit.set(data.guide.ids.WP13_EXP_BOOST_KICKUP_START, data.guide.ids.WP13_EXP_BOOST_POWER_SHOOT_DODGE)
wp.guide_views = guide.views
custom.guides(wp)

function wp.r1(p)
    return not wp.parts.chord() and (wp.parts.trigger_input() or kit.press("BOOST_TRIGGER").pushed
        or core.command(p, "ATTACK_SP_B"))
end

function wp.arg(p)
    return p.hunter:call(core.API.hunter_context):call(API.arg)
end

function wp.adjust(p, dir)
    adjust:call(nil, p.hunter, dir)
end

function wp.aim(p, shooting, rate)
    local arg = wp.arg(p)

    if shooting then
        p.hunter:call(API.flag, range)
    end

    if shooting or arg:call(API.aim) then
        wp.adjust(p, arg:call(API.camera))
    end

    p.hunter:call(API.turn, rate)
end

function wp.effect(p, name)
    local effect = data.effects[name]
    local object = p.hunter:call(core.API.character_object)
    if not effect or not object then
        return
    end

    if effect.sound then
        sound.trigger(p.hunter, effect.sound)
    end

    return fx.play {
        parent = object:call(core.API.object_transform),
        kind = "body",
        path = effect.path,
        joint = effect.joint,
        group = effect.group,
        externs = effect.externs,
    }
end

function wp.vibrate(words)
    local id = vibrations[words]
    if not id then
        id = ValueType.new(sdk.find_type_definition("System.Guid"))

        for i, word in ipairs(words) do
            id:write_dword((i - 1) * 4, word)
        end

        vibrations[words] = id
    end

    core.vibrate(id)
end

-- doJustDodgeOnce (0xaf7a011), doOnHit_AttackPre (0x1022a70).
function wp.energy(p, amount)
    local skill = p.hunter:call(core.API.skill)
    local level = skill:call(API.level, focus, false, false)
    if level > 0 then
        local info = skill:call(API.info, focus)
        local rows = info and info:call(API.rows)
        local count = rows and rows:call(API.count) or 0
        if count > 0 then
            local row = rows:call(API.row, math.min(level, count) - 1)
            amount = amount * row:call(API.values):get_element(0) * 0.01
        end
    end

    p.handling:call(API.gauge):call(API.add, amount)
end

wp.counter_enabled = custom.counter

function wp.select(p, class, old)
    return counter.select(wp, p, class, old)
end

function wp.prepare(p, s)
    if s.move then
        wp.replace(s, s.action, "_SubMotionInfluence", s.move.SubMotionInfluence)
        wp.replace(s, s.action, "_MoveLevel", s.move.MoveLevel)
    end

    dodge.prepare(wp, s)
end

function wp.enter(p, s, old)
    rates.apply(wp)
    counter.enter(wp, p, s, old)
    dodge.enter(wp, p, s, old)
    chaser.enter(wp, p, s, old)
    kick.enter(wp, p, s, old)
    dash.enter(wp, p, s, old)
end

function wp.exit(p, s, next)
    dash.exit(p, s, next)
    counter.exit(wp, p, s, next)
    chaser.exit(wp, p, s, next)
    dodge.exit(wp, p, s)
end

function wp.step(p, s)
    bowgun.step(wp, p, s)
    counter.step(wp, p, s)
    dodge.step(wp, p, s)
    dash.step(wp, p, s)
    kick.step(wp, p, s)
    chaser.step(wp, p, s)
end

function wp.commands(p, s)
    dragon.poll(wp, p)

    if not (dodge.commands(wp, p, s) or kick.commands(wp, p, s) or dash.commands(wp, p, s)
        or counter.commands(wp, p, s) or chaser.commands(wp, p, s)) then
        bowgun.commands(wp, p, s)
    end
end

function wp.redirect(p, s, target, category)
    return kick.redirect(wp, p, s, target, category) or dash.redirect(wp, p, s, target, category)
        or chaser.redirect(wp, p, s, target, category)
end

function wp.after(p)
    if wp.dragon then
        weapon.watch_charge_master()
    end

    if wp.dash and not wp.dash.ending then
        boost.motion_rate = 0
    end
end

function wp.guide(p, s)
    return guide.action(wp, p, s)
end

wp.kick_hit = kick.hit
wp.charged_attribute = shots.charged_attribute

function wp.hooks()
    ranged.hooks(wp)
    bowgun.install(wp)
    dragon.install(wp)
    dash.install(wp)
    chaser.install(wp)
    rates.install(wp)
    shots.install(wp)
    counter.install(wp)
    hud(wp)
    custom.install()
end

function wp.reset_die(p)
    counter.reset(wp, p)
    dash.reset(wp, p)
    chaser.reset(wp)
    shots.reset(wp)
    bowgun.reset(wp, p)
end

function wp.reset(p)
    custom.reset()
    ranged.reset(wp)
    rates.reset(wp)

    if p and p.handling and p.handling:get_type_definition():is_a(wp.owner) and wp.state then
        wp.exit(p, wp.state)
    end

    wp.reset_die(p)
end

return wp
