local core = require("ascendance.core")
local boost = require("ascendance.player.common.boost")
local kit = require("ascendance.kit")
local ids = require("ascendance.data.wp13").guide.ids
local guide = {}

local API = core.api {
    base = { "app.cHunterBaseActionBase", "get_ActionGuideID()" },
    aim = { "app.cGUIActionGuideController", "get_IsPlayerAim()" },
    selected = { "app.cHunterWpGunHandling", "get_ShellType()" },
    extra = { "app.cHunterWpGunHandling", "get_Skill218AdditionalShellNum()" },
    ammo = { "app.cHunterWp13Handling", "getAmmo(System.Int32)" },
    loaded = { "app.cAmmo", "get_LoadedAmmo()" },
    rapid = { "app.cHunterWp13Handling", "get_IsRapidShotBoost()" },
}

local shoot = core.enum("app.ActionGuideID.WP13_Fixed", "WP13_SHOOT")
local reload = core.enum("app.ActionGuideID.WP13_Fixed", "WP13_RELOAD")
local spread = core.enum("app.WeaponGunDef.SHELL_TYPE", "SHOT_GUN")
local power = core.enum("app.ActionGuideID.WP13_Fixed", "WP13_POWER_SHOOT")
local chasers = kit.set(power,
    core.enum("app.ActionGuideID.WP13_Fixed", "WP13_POWER_SHOOT_EN"),
    core.enum("app.ActionGuideID.WP13_Fixed", "WP13_POWER_SHOOT_RECOIL"))

local blink = {
    ids.WP13_EXP_BOOST_POWER_SHOOT_1,
    ids.WP13_EXP_BOOST_POWER_SHOOT_2,
}

-- checkCurrentAmmoToShoot_Light (0x82570). The handling's shoot check also starts a reload.
local function has_ammo(gun)
    local kind = gun:call(API.selected)
    if kind >= 0 and kind <= spread and gun:call(API.extra) > 0 then
        return true
    end

    local ammo = gun:get_field("_UseUIShellType") and gun:call(API.ammo, kind)
    return ammo and ammo:call(API.loaded) > 0
end

-- getTransitionActions_LIGHT_BOWGUN (0x819c4, 0x81f67, 0x820bf).
local function next_blink(p, source, controller)
    if not boost.active then
        return 0
    end

    if source == shoot then
        if not controller:call(API.aim) then
            return 0
        end

        if not has_ammo(p.handling) then
            if p.handling:call(API.rapid) then
                return 0
            end

            return 1, reload
        end
    elseif source == blink[1] or source == ids.WP13_EXP_STEP_SHOOT and p.handling:call(API.rapid) then
        if not has_ammo(p.handling) then
            return 0
        end
    end
end

guide.views = {
    [ids.WP13_EXP_BOOST_POWER_SHOOT_DODGE] = next_blink,
    [blink[2]] = next_blink,
}

-- cHunterWp13Handling.doUpdateActionGuide (0xaeaac0).
function guide.action(wp, p, s)
    if wp.dash and wp.dash.starting then
        return ids.WP13_EXP_BOOST_ACTION_SUB
    elseif s.name == "cBoostKickUpLanding" then
        return s.move.ActionGuideID, ids.WP13_EXP_LAND_LARGE
    elseif s.name == "cBoostKickUpShootLanding" then
        return s.move.ActionGuideID, wp.dash and ids.WP13_EXP_LAND_LARGE_BOOST_ACTION or s.move.ActionGuideID
    elseif s.name == "cBoostKickUpShootEnd" or s.name == "cBoostDashEnd" then
        return -1
    end

    local call = boost.active and blink[wp.blinks]
    if call and (not s.name or s.sub_shot) then
        local category, index = core.live_action(p.hunter, true)
        if category == 2 and index >= 22 and index <= 25 then
            return power, call
        end
    end

    if s.name then
        return
    end

    if s.class == "cLandLarge" then
        return ids.WP13_EXP_LAND_LARGE, wp.dash and ids.WP13_EXP_LAND_LARGE_BOOST_ACTION
    elseif s.class == "cShootRapidVariableJustReload" then
        return ids.WP13_EXP_RAPID_VARIABLE_JUST_RELOAD
    elseif s.burst then
        return s.index <= 24 and ids.WP13_EXP_STEP_SHOOT or ids.WP13_EXP_STEP_RELOAD
    end

    if call and s.variable then
        local action = p.hunter:call(core.API.base_controller):call(core.API.action_object)
        local id = action and action:call(API.base)

        if chasers[id] then
            return id, call
        end
    end
end

return guide
