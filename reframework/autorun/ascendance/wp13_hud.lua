local core = require("ascendance.core")
local gauge = require("ascendance.wp_gun_gauge")
local capacity = require("ascendance.data.wp13").param.BoostBulletInfo.MaxAmmo

local API = core.api {
    setup = { "app.GUI020007PartsEnergyGauge", "setup(app.GUI020007)" },
    load = { "app.GUI020007PartsEnergyGauge", "setupWp13(app.cHunterWp13Handling)" },
    icon = { "app.GUI020007PartsEnergyGauge", "get_ParamState_SPAmmoIcon()" },
    reload = { "app.GUI020007PartsEnergyGauge", "get_ParamGauge_SPAmmo2()" },
    mode = { "ace.cGUIParamState", "getValue()" },
    set_mode = { "ace.cGUIParamState", "setValue(System.String)" },
    rate = { "app.cHunterWp13Handling", "get_SpecialAmmoGaugeRate()" },
    loaded = { "app.cHunterWp13Handling", "get_SpecialAmmoLoadedAmmo()" },
    limit = { "app.cHunterWp13Handling", "get_SpecialAmmoLimitAmmo()" },
    aim = { "app.cHunterWpGunHandling", "get_AimUIType()" },
    catch = { "app.cHunterWp13Handling", "get_IsCatchReloading()" },
    change = { "app.GUI020007PartsEnergyGauge", "setWeapon(app.WeaponDef.TYPE)" },
    update = { "app.GUI020007PartsEnergyGauge", "onVisibleUpdateWp13(app.cHunterWp13Handling)" },
    owner = { "app.GUI020007PartsEnergyGauge", "get__MyOwner()" },
    weapon = { "app.GUI020007", "get_PlayerWeaponType()" },
    light = { "app.GUI020019", "updateLightBowgunAmmo(app.cHunterWp13Handling)" },
    heavy = { "app.GUI020019", "updateHeavyBowgunAmmo(app.cHunterWp12Handling)" },
    category = { "app.GUI020019", "aimCategoryUpdate()" },
    empty = { "app.GUI020019", "updateEmpty(System.Boolean)" },
    ammo = { "app.GUI020019", "currentAmmoListUpdate(System.Int32, System.Int32)" },
    special = { "app.GUI020019", "currentSpAmmoListUpdate(System.Int32, System.Int32)" },
    value = { "ace.cGUIParamFloat", "getValue()" },
    set_value = { "ace.cGUIParamFloat", "setValue(System.Single)" },
    playing = { "via.gui.Control", "get_PlayState()" },
    play = { "ace.GUIUtil", "setObjectPlayState(via.gui.Control, System.String, System.Boolean)" },
    param = { "ace.GUIBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "getParameterVariable(System.String)" },
    valid = { "via.gui.ParameterVariable", "IsValid()" },
    state = { "via.gui.ParameterVariable", "get_ValueState()" },
    set = { "via.gui.ParameterVariable", "set_ValueState(System.String)" },
    gauge = { "via.gui.ParameterVariable", "set_ValueFloat(System.Single)" },
}

local play = sdk.find_type_definition("ace.GUIUtil"):get_method(API.play)
local weak = core.enum("app.GunnerAim.TYPE", "WEAK")
local visible, ring = false, false
local previous, owner
local shown, reading

local function pass(result)
    return result
end

local function fill(screen, name, ammo)
    local gauge = screen:call(API.param, name)
    if gauge and gauge:call(API.valid) then
        gauge:call(API.gauge, capacity > 0 and ammo * 100 / capacity or 0)
    end
end

-- GUI020007PartsEnergyGauge.setup (0x915e96c) and updateBoostDash (0x875b80).
local function update(screen, dash, setup)
    local state = screen and screen:call(API.param, "State_Dash")
    if not state or not state:call(API.valid) then
        return
    end

    visible = dash ~= nil

    if setup then
        state:call(API.set, "HIDDEN")
        return
    end

    local current = state:call(API.state)

    if not dash then
        if current ~= "HIDDEN" and current ~= "FADE_OUT" then
            state:call(API.set, "FADE_OUT")
        end
    else
        if current ~= "DEFAULT" and current ~= "FADE_IN" then
            state:call(API.set, "FADE_IN")
        end

        fill(screen, "Gauge_Dash", dash.ammo)
    end
end

local function reset(args)
    update(sdk.to_managed_object(args[2]):call(API.owner), nil, true)
end

local function current_counter(wp, p, handling)
    local counter = wp.counter
    if counter and p and core.same(p.handling, handling) and core.same(counter.handling, handling) and wp.counter_enabled(p) then
        return counter
    end
end

-- setupWp13 and onVisibleUpdateWp13 use these getters for the FIRE and RELOAD transitions.
local function ammo_getter(method, value)
    sdk.hook(method, function(args)
        if reading and core.same(reading.handling, sdk.to_managed_object(args[2])) then
            thread.get_hook_storage().ammo = value(reading.stock)
        end
    end, function(result)

        return reading and thread.get_hook_storage().ammo or result
    end, true) -- get_SpecialAmmoGaugeRate switches receivers at 0x592956c.
end

local function counter_gauge(wp, parts, handling)
    reading = current_counter(wp, wp.player(), handling)
    local icon = parts:call(API.icon)
    if shown ~= reading or reading and icon:call(API.mode) ~= "Ammo2" then
        parts:call(API.load, handling)
        shown = reading
    end

    if reading then
        local hud = thread.get_hook_storage()
        hud.icon = icon
        hud.reload = parts:call(API.reload)
    end
end

-- Switching to Ammo2 (beta 0x87572c) resets both PNL_ammo11Gauge frames (base game 0xa57cbdc).
local function counter_icon(hud)
    hud.icon:call(API.set_mode, "Ammo2")
    hud.reload:call(API.set_value, hud.reload:call(API.value))
end

local function refresh(wp, args)
    local parts = sdk.to_managed_object(args[2])
    local screen = parts:call(API.owner)
    if not screen or screen:call(API.weapon) ~= wp.type then
        return
    end

    local handling = sdk.to_managed_object(args[3])
    if not handling then
        return
    end

    if wp.counter or shown then
        counter_gauge(wp, parts, handling)
    end

    local dash = wp.dash
    if (visible or dash) and (not dash or core.same(dash.handling, handling)) then
        update(screen, dash and not dash.ending and wp.player() and dash or nil)
    end
end

-- GUI020019.updateLightBowgunAmmo (0xb1d09b, 0xb1d68e). Both actions set WP13_PARRY_SHOOT.
local function counter_reticle(wp, p, screen)
    local name = wp.state and wp.state.name
    if name ~= "cParryShotStart" and name ~= "cParryShot" then
        return
    end

    local counter = current_counter(wp, p, screen:get_field("_GunHandling"))
    if not counter or p.handling:call(API.aim) == weak or p.handling:call(API.catch) then
        return
    end

    local rapid = screen:get_field("isRapidFireMode")
    local panel = screen:get_field("_RapidFireGaugePanel")
    local state = panel:call(API.playing)
    if rapid and (state == "DISABLE" or state == "DISABLE_DISPLAY") then
        play:call(nil, panel, "DEFAULT", false)
    elseif not rapid and state == "DEFAULT" then
        play:call(nil, panel, core.cfg.gunner_gauge_display == 0 and "DISABLE_DISPLAY" or "DISABLE", false)
    end

    local reload = screen:get_field("_ReloadPanel")
    if not rapid and reload:call(API.playing) == "RAPID_FIRE" then
        play:call(nil, reload, "DEFAULT", false)
    elseif rapid and not screen:get_field("isRapidFireModeOld") and not screen:get_field("isOpen") and reload:call(API.playing) == "DEFAULT" then
        play:call(nil, reload, "RAPID_FIRE", false)
    end

    local energy = screen:get_field("_EnergyAmmoPanel")
    local mode = energy:call(API.playing)
    if mode == "DEFAULT" or mode == "DISABLE_DISPLAY" then
        play:call(nil, energy, "DISABLE", false)
    end

    screen:call(API.empty, false)
    screen:call(API.ammo, 0, 0)

    if not screen:get_field("_IsSpecialAmmoOld") then
        play:call(nil, screen:get_field("_ChangeAmmoEffectPanel"), "SPECIAL_AMMO", false)
    end

    play:call(nil, screen:get_field("_SpecialAmmoPanel"), "TYPE02", false)
    screen:call(API.special, counter.stock.max, counter.stock.ammo)
    screen:set_field("_IsSpecialAmmoOld", true)
    return true
end

-- GUI020019.guiHudVisibleUpdate (0x137b942). The base game writes the timer at 0x9d4942c.
local function light(wp, p, args)
    if not p or not core.same(p.handling, sdk.to_managed_object(args[3])) then
        previous, owner = nil, nil
        return
    end

    local screen = sdk.to_managed_object(args[2])

    if wp.dash or ring then
        thread.get_hook_storage().dash_screen = screen
    end

    if wp.dash and not wp.dash.ending and core.same(wp.dash.handling, p.handling) then
        screen:set_field("isRapidFireMode", false)
    end

    local value = screen:get_field("_RapidModeTimer"):call(API.value)
    if owner == screen:get_address() and previous < 100 and value >= 100 and not screen:get_field("isOpen") then
        local panel = core.find_control(screen:get_field("_RapidFireGaugePanel"), "PNL_Gauge_FullEffects")
        if panel and panel:call(API.playing) == "DISABLE" then
            play:call(nil, panel, "FADE_IN", false)
        end
    end

    previous, owner = value, screen:get_address()
    return counter_reticle(wp, p, screen)
end

local function active_dash(wp, screen)
    local dash = wp.dash
    return dash and not dash.ending and wp.player() and core.same(dash.handling, screen:get_field("_GunHandling")) and dash
end

-- GUI020019.updateLightBowgunAmmo also runs when the HUD opens (0x1379905).
local function dash_gauge(wp, screen)
    local dash = active_dash(wp, screen)
    if not dash and not ring then
        return
    end

    if dash then
        screen:call(API.empty, false)
        screen:call(API.ammo, 0, 0)
        screen:call(API.special, 0, 0)
        screen:set_field("_IsSpecialAmmoOld", false)
    end

    local panel = core.find_control(screen:get_field("_AmmoPanel"), "PNL_DashGauge")
    if not panel then
        return
    end

    local current = panel:call(API.playing)

    if not dash then
        if current == "DEFAULT" then
            local gun = screen:get_field("_GunHandling")
            local hide = screen:get_field("isOpen") or gun and gun:get_type_definition():is_a("app.cHunterWp12Handling")
            play:call(nil, panel, hide and "DISABLE" or "FADE_OUT", false)
        end

        ring = current == "FADE_IN"
        fill(screen, "Dash_Gauge", 0)
        return
    end

    ring = true

    if current == "DISABLE" then
        play:call(nil, panel, "FADE_IN", false)
    end

    fill(screen, "Dash_Gauge", dash.ammo)
end

-- GUI020019.aimCategoryUpdate (0xf94696).
local function reticle(wp, screen)
    if not active_dash(wp, screen) then
        if ring then
            dash_gauge(wp, screen)
        end

        return
    end

    local category = screen:get_field("_AmmoCategoryPanel")
    if category and category:call(API.playing) == "SHOT" then
        play:call(nil, category, "SHOT_FADE_OUT", false)
    end

    local mode = screen:get_field("_RaticleModePanel")
    if mode and mode:call(API.playing) ~= "MODE02" then
        play:call(nil, mode, "MODE02", false)
    end

    return true
end

return function(wp)
    local td = sdk.find_type_definition("app.GUI020007PartsEnergyGauge")
    local gun = sdk.find_type_definition("app.cHunterWp13Handling")
    ammo_getter(gun:get_method(API.loaded), function(counter)
        return sdk.to_ptr(counter.ammo)
    end)

    ammo_getter(gun:get_method(API.limit), function(counter)
        return sdk.to_ptr(counter.max)
    end)

    ammo_getter(gun:get_method(API.rate), function(counter)
        return sdk.float_to_ptr(counter.reload > 0 and counter.time / counter.reload or 0)
    end)

    sdk.hook(td:get_method(API.setup), function(args)
        shown = nil
        core.guard("dash setup", update, sdk.to_managed_object(args[3]), nil, true)
    end, pass)

    sdk.hook(td:get_method(API.change), function(args)
        if sdk.to_int64(args[3]) & 0xffffffff ~= wp.type then
            previous, owner, shown = nil, nil, nil

            if visible then
                core.guard("dash reset", reset, args)
            end
        end
    end, pass)

    sdk.hook(td:get_method(API.update), function(args)
        if visible or wp.dash or wp.counter or shown then
            core.guard("light bowgun gauge", refresh, wp, args)
        end
    end, function(result)

        if reading then
            reading = nil
            core.guard("Countershot gauge", counter_icon, thread.get_hook_storage())
        end

        return result
    end)

    local sight = sdk.find_type_definition("app.GUI020019")
    sdk.hook(sight:get_method(API.light), function(args)
        local special = core.guard("light bowgun reticle", light, wp, wp.player(), args)
        gauge.light(args)

        if special then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(result)

        local screen = thread.get_hook_storage().dash_screen
        if screen then
            core.guard("Driver ammo", dash_gauge, wp, screen)
        end

        return result
    end)

    -- updateHeavyBowgunAmmo also disables the Driver ring on HUD open (0x81a49d).
    sdk.hook(sight:get_method(API.heavy), function(args)
        if ring then
            core.guard("Driver ammo", dash_gauge, wp, sdk.to_managed_object(args[2]))
        end
    end, pass)

    sdk.hook(sight:get_method(API.category), function(args)
        if (wp.dash or ring) and core.guard("dash reticle", reticle, wp, sdk.to_managed_object(args[2])) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, pass)
end
