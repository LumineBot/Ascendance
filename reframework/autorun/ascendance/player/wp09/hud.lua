local core = require("ascendance.core")
local hud = {}

local API = core.api {
    awake = { "app.GUI020034", "weaponGUIHudAwake()" },
    update = { "app.GUI020034", "updateBottleList(app.GUI020034.FLAG, System.Boolean)" },
    destroy = { "app.GUI020034", "guiHudDestroy()" },
    view = { "via.gui.GUI", "get_View()" },
    param = { "ace.GUIBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "getParameterVariable(System.String)" },
    valid = { "via.gui.ParameterVariable", "IsValid()" },
    level = { "via.gui.ParameterVariable", "get_ValueUnsignedInt()" },
    set_level = { "via.gui.ParameterVariable", "set_ValueUnsignedInt(System.UInt32)" },
    set_gauge = { "via.gui.ParameterVariable", "set_ValueFloat(System.Single)" },
    playing = { "via.gui.Control", "get_PlayState()" },
    play = { "ace.GUIUtil", "setObjectPlayState(via.gui.Control, System.String, System.Boolean)" },
}

local play = sdk.find_type_definition("ace.GUIUtil"):get_method(API.play)
local bound

-- weaponGUIHudAwake (0x153e2fb). The base game only sets the list size.
local function setup(screen)
    local count = screen:call(API.param, "Num_Bottle")
    if count and count:call(API.valid) then
        count:call(API.set_gauge, 0)
        count:call(API.set_gauge, 5)
    end
end

local function bind(screen)
    local gui = screen:get_field("_GUI")
    local view = gui and gui:call(API.view)
    local panel = view and core.find_control(view, "RootWindow/PNL_All/PNL_Scale/PNL_Pat00/PNL_AutoCharge")
    local level = screen:call(API.param, "StateP_Level_AutoCharge")
    local gauge = screen:call(API.param, "Gauge_AutoCharge")
    local bottles = screen:get_field("_Bottles")
    if not panel or not level or not level:call(API.valid) or not gauge or not gauge:call(API.valid) or not bottles then
        return
    end

    local icons = {}

    for i = 0, 4 do
        local bottle = bottles:get_element(i)
        local root = bottle and bottle:get_type_definition():is_a("app.GUI020034.cBottle") and bottle:get_field("_Panel")
        local icon = root and core.find_control(root, "PNL_boostCharge")
        if not icon then
            return
        end

        icons[i + 1] = icon:add_ref()
    end

    return {
        owner = screen:get_address(),
        panel = panel:add_ref(),
        level = level:add_ref(),
        gauge = gauge:add_ref(),
        icons = icons,
    }
end

-- GUI020034.getNextStateBoostCharge (0xfd3ff0).
local function next_state(index, current, selected, spent, init)
    if index < selected then
        return (init or current == "DEFAULT") and "DEFAULT" or "FADE_IN"
    elseif index < spent then
        if current == "FADE_IN" or current == "DEFAULT" then
            return init and "HIDDEN" or "DECIDE"
        end

        return current
    elseif current == "DECIDE" then
        return current
    end

    return (init or current == "HIDDEN") and "HIDDEN" or "FADE_OUT"
end

-- updateBottleList (0x8e1840). The timer controls visibility. The fill tracks the next reload threshold.
local function auto_charge(screen, handling, active)
    if not active then
        play:call(nil, bound.panel, "HIDDEN", true)
        bound.gauge:call(API.set_gauge, 0)
        return
    end

    local level = math.min(handling:get_field("_SwordEnergyState"), 2)
    local energy = handling:get_field("_SwordEnergyPoint"):get_field("_Value")
    local small = screen:get_field("_SwordEnergyPointReloadS")
    local large = screen:get_field("_SwordEnergyPointReloadL")
    local fill = 0

    if level == 0 then
        fill = 100 * energy / small
    elseif level == 1 then
        fill = 100 * (energy - small) / (large - small)
    end

    bound.gauge:call(API.set_gauge, fill)
    local changed = bound.level:call(API.level) ~= level
    if changed or bound.panel:call(API.playing) == "HIDDEN" then
        play:call(nil, bound.panel, "FADE_IN", true)
    end

    if changed then
        bound.level:call(API.set_level, level)
    end
end

local function update(wp, screen, init, previous)
    local p = wp.player()
    if not p or not core.same(screen:get_field("_WeaponHandling"), p.handling) then
        return
    end

    if not bound or bound.owner ~= screen:get_address() then
        bound = bind(screen)
        if not bound then
            return
        end

        init = true
    end

    local s = wp.state
    local selected = s and s.name == "cBoostSwordEnergySlashCharge" and s.bins or 0
    local spent = s and s.name == "cBoostSwordEnergySlash" and previous ~= screen:get_field("_LastBottleCount") and s.bins or 0
    if init or selected ~= bound.selected or spent > 0 then
        for i, icon in ipairs(bound.icons) do
            local current = icon:call(API.playing)
            local state = next_state(i - 1, current, selected, spent, init)
            if state ~= current then
                play:call(nil, icon, state, false)
            end
        end

        bound.selected = selected
    end

    local active = wp.enhancement and wp.enhancement.auto > 0 or false
    if init or active or bound.active then
        auto_charge(screen, p.handling, active)
        bound.active = active
    end
end

function hud.reset()
    local old = bound
    bound = nil

    if old and old.gauge:call(API.valid) then
        for _, icon in ipairs(old.icons) do
            play:call(nil, icon, "HIDDEN", true)
        end

        play:call(nil, old.panel, "HIDDEN", true)
        old.gauge:call(API.set_gauge, 0)
    end
end

local function discard(args)
    if bound and bound.owner == sdk.to_int64(args[2]) then
        bound = nil
    end
end

function hud.install(wp)
    local td = sdk.find_type_definition("app.GUI020034")
    sdk.hook(td:get_method(API.awake), function(args)
        discard(args)
        thread.get_hook_storage().screen = sdk.to_managed_object(args[2])
    end, function(result)

        core.guard("Charge Blade phial count", setup, thread.get_hook_storage().screen)
        return result
    end)

    sdk.hook(td:get_method(API.destroy), discard)

    sdk.hook(td:get_method(API.update), function(args)
        if not wp.player() then
            return
        end

        local s = wp.state
        local init = sdk.to_int64(args[4]) & 1 ~= 0
        if bound and not init and bound.selected == 0 and not bound.active
            and not (s and s.name == "cBoostSwordEnergySlashCharge") and not (wp.enhancement and wp.enhancement.auto > 0) then
            return
        end

        local storage = thread.get_hook_storage()
        storage.screen = sdk.to_managed_object(args[2])
        storage.init = init
        storage.previous = storage.screen:get_field("_LastBottleCount")
    end, function(result)

        local storage = thread.get_hook_storage()
        if storage.screen then
            core.guard("Charge Blade HUD", update, wp, storage.screen, storage.init, storage.previous)
        end

        return result
    end)
end

return hud
