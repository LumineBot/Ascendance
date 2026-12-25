local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local weapon = require("ascendance.player.wpcommon.weapon")
local shield = require("ascendance.player.wpcommon.shield")
local bowgun = require("ascendance.player.wpgun")
local custom = require("ascendance.player.wpgun.custom")
local gauge = require("ascendance.player.wpgun.gauge")
local ranged = require("ascendance.player.wpcommon.ranged_shells")
local ammo = require("ascendance.player.wp12.ammo")
local spread = require("ascendance.player.wpgun.spread")
local cannon = require("ascendance.player.wp12.cannon")
local ignition = require("ascendance.player.wp12.ignition")
local guide = require("ascendance.player.wp12.guide")
local data = require("ascendance.data.wp12")

local API = core.api {
    update = { "app.cHunterWp12Handling", "doUpdate()" },
    combo = { "app.user_data.cActionGuideDataSetting", "get_ActionGuideData_Wp12Cobmo()" },
    arg = { "app.cHunterContext", "get_ActionArg()" },
    aim = { "app.cHunterActionArg", "get_IsAim()" },
    camera = { "app.cHunterActionArg", "get_CameraLookAtDir()" },
    target = { "app.cHunterActionArg", "get_ShootTargetPos()" },
    carry = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    flag = { "app.HunterCharacter", "onWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    energy = { "app.cHunterWp12Handling", "get_IsEnergyMode()" },
    adjust = { "app.WpGunActions", "useGunnerAimAdjust(app.HunterCharacter, via.vec3)" },
    turn = { "app.HunterCharacter", "rotateAimTurnLook(System.Single)" },
    root = { "app.HunterCharacter", "get_ActionRootTransRate()" },
    set_root = { "app.HunterCharacter", "set_ActionRootTransRate(via.vec3)" },
}

local wp = weapon.new(data, {
    type = core.enum("app.WeaponDef.TYPE", "HEAVY_BOWGUN"),
    guide_type = core.enum("app.ACTION_GUIDE_VIEW_PARAM_TYPE", "WP12"),
    owner = "app.cHunterWp12Handling",
    api = API,
    default = { "cLackOfEnergy", "cEnergyGrenadeEnd" },
    carriers = {
        cBoostActionEndToMove = "cShootHighToMove",
        cShootExtraHeavy = "cShootHigh",
    },
    clips = {
        cBoostAction = 50,
        cBoostActionShot = 51,
        cCompressReload = 0,
        cCompressReloadContinuous = 1,
        cCompressReloadEnd = 2,
    },
    shield = { finish = 90 },
})

local steps = {
    cStepDodgeFront = 5,
    cStepDodgeFront_2 = 5,
    cStepDodgeBack = 6,
    cStepDodgeRight = 7,
    cStepDodgeLeft = 8,
}

local adjust = sdk.find_type_definition("app.WpGunActions"):get_method(API.adjust)
local aim_range = core.enum("app.WeaponDef.CONTINUE_FLAG", "WPGUN_KEEP_AIM_RANGE")
wp.guide_by_id = kit.set(data.guide.ids.WP12_EXP_TRIGGER_BOOST)

function wp.arg(p)
    return p.hunter:call(core.API.hunter_context):call(API.arg)
end

function wp.scale(p, rate)
    local v = p.hunter:call(API.root)
    p.hunter:call(API.set_root, Vector3f.new(v.x * rate, v.y * rate, v.z * rate))
end

function wp.aim(p, firing, rate)
    local arg = wp.arg(p)

    if firing then
        p.hunter:call(API.flag, aim_range)
    end

    if firing or arg:call(API.aim) then
        adjust:call(nil, p.hunter, arg:call(API.camera))
    end

    p.hunter:call(API.turn, rate)
end

function wp.can_trigger(p, s)
    return not s.name and s.class == "cGuard"
end

function wp.select(p, class, old)
    return ammo.select(wp, p, class, old)
end

function wp.prepare(p, s)
    cannon.prepare(wp, p, s)
    ammo.prepare(wp, p, s)
end

function wp.enter(p, s, old)
    if steps[s.class] and boost.active then
        local action = core.action(p.hunter, s.category, s.index)
        wp.replace(s, action, "_DodgeMotion", wp.motion(steps[s.class]))
    end

    shield.enter(wp, p, s)
    cannon.enter(wp, p, s)
    ammo.enter(wp, p, s, old)
    ignition.enter(wp, p, s, old)
end

function wp.exit(p, old, s)
    ammo.exit(wp, p, old, s)
    cannon.exit(wp, p, old, s)
    ignition.exit(p, old)
end

function wp.step(p, s)
    if not s.name and s.class == "cParryShot" then
        kit.armor(p)
    end

    bowgun.step(wp, p, s)
    cannon.step(wp, p, s)
    ammo.step(wp, p, s)
    ignition.step(wp, p, s)
end

function wp.handling(p, s)
    shield.update(wp, p, s)
end

function wp.before_inputs(p, s)
    custom.update(p)
    bowgun.update_shot(wp, p)
    core.guard("Compression ammo", ammo.update, wp, p, s)
end

function wp.commands(p, s)
    if cannon.commands(wp, p, s) or ammo.transitions(wp, p, s) or cannon.recover(wp, p, s) then
        return
    end

    if wp.boost_action(p) or shield.command(wp, p, s) then
        return
    end

    return ignition.commands(wp, p, s) or bowgun.commands(wp, p, s) or ammo.commands(wp, p, s)
end

function wp.redirect(p, s, target, category)
    if s.class == "cWeakPointSnipeCharge" and wp.sub_reload and target == "cWeakPointSnipeShot" then
        return true
    end

    return cannon.redirect(wp, p, s, target, category) or ammo.redirect(wp, p, s, target, category)
end

function wp.guide(p, s)
    return guide.action(wp, p, s)
end

wp.rail_enabled = custom.rail
wp.adhesive_enabled = custom.adhesive
custom.guides(wp)

function wp.hooks()
    ranged.hooks(wp)
    bowgun.install(wp)
    ammo.install(wp)
    cannon.install(wp)
    spread.install(wp)
    ignition.install(wp)
    gauge.install()
    custom.install()
end

function wp.reset(p)
    custom.reset()
    ranged.reset(wp)
    local old = wp.state or {}

    if p and p.handling and p.handling:get_type_definition():is_a(wp.owner) then
        ammo.exit(wp, p, old, nil)
    end

    cannon.exit(wp, p, old, nil)
    ammo.reset(wp)
    ignition.reset(wp, p)
    bowgun.reset(wp, p)
    shield.reset(wp, p)
end

return wp
