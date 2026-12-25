local core = require("ascendance.core")
local gauge = {}

local API = core.api {
    heavy = { "app.GUI020019", "updateHeavyBowgunAmmo(app.cHunterWp12Handling)" },
    energy = { "app.cHunterWp12Handling", "get_EnergyBulletInfo()" },
    current = { "app.Wp12Def.cEnergyBulletInfo", "get_CurrentEnergy()" },
    using = { "app.Wp12Def.cEnergyBulletInfo", "get_UsingEnergy()" },
    value = { "ace.cGUIParamFloat", "getValue()" },
    set_value = { "ace.cGUIParamFloat", "setValue(System.Single)" },
    playing = { "via.gui.Control", "get_PlayState()" },
    play = { "ace.GUIUtil", "setObjectPlayState(via.gui.Control, System.String, System.Boolean)" },
}

local play = sdk.find_type_definition("ace.GUIUtil"):get_method(API.play)
local dimmed = false

local function show(panel, state)
    if panel and panel:call(API.playing) ~= state then
        play:call(nil, panel, state, false)
    end
end

local function clear(panel)
    if panel and panel:call(API.playing) == "DISABLE_DISPLAY" then
        play:call(nil, panel, "DISABLE", false)
    end
end

-- GUI020019.updateHeavyBowgunAmmo (0x81a7ad). The base game refreshes this gauge only in Ignition Mode.
local function energy(screen, gun, active)
    local info = gun:call(API.energy)
    local level = screen:get_field("_EnelgyAmmoGauge")
    local current = info:call(API.current)
    if active and current < 100 then
        return
    end

    local displayed = level:call(API.value)
    if current >= 100 and displayed < 100 and not screen:get_field("isOpen") then
        local full = core.find_control(screen:get_field("_AmmoPanel"), "PNL_Gauge_FullEffects")
        if full and full:call(API.playing) == "DISABLE" then
            play:call(nil, full, "FADE_IN", false)
        end
    end

    if not active then
        if displayed ~= current then
            level:call(API.set_value, current)
        end

        local cost = screen:get_field("_EnelgyAmmoCostGauge")
        local using = info:call(API.using)
        if cost:call(API.value) ~= using then
            cost:call(API.set_value, using)
        end
    end
end

local function update(args, heavy, enabled)
    local screen = sdk.to_managed_object(args[2])
    local gun = sdk.to_managed_object(args[3])
    local p = core.player
    local ignition = screen:get_field("_EnergyAmmoPanel")
    local rapid = screen:get_field("_RapidFireGaugePanel")

    local local_gun = core.cfg.enabled and p and core.same(p.handling, gun)
    local active = screen:get_field(heavy and "isEnergyMode" or "isRapidFireMode")

    if not enabled or not local_gun then
        clear(ignition)
        clear(rapid)
        dimmed = false
    else
        clear(heavy and rapid or ignition)
        show(heavy and ignition or rapid, active and "DEFAULT" or "DISABLE_DISPLAY")
        dimmed = not active
    end

    if heavy and local_gun then
        energy(screen, gun, active)
    end
end

local function refresh(args, heavy)
    local enabled = core.cfg.enabled and core.cfg.gunner_gauge_display == 0
    if enabled or dimmed or heavy and core.cfg.enabled then
        core.guard("Bowgun gauge", update, args, heavy, enabled)
    end
end

function gauge.light(args)
    refresh(args, false)
end

function gauge.install()
    core.shared_pre("app.GUI020019", API.heavy, function(args)
        refresh(args, true)
    end)
end

return gauge
