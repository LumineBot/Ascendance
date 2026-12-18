local core = require("ascendance.core")
local stock_hud = {}

local API = core.api {
    update = { "app.GUI020030", "updateMusicStockInfo()" },
    reset = { "app.GUI020030", "resetHudInfo(System.Boolean)" },
    param = { "ace.GUIBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "getParameterVariable(System.String)" },
    valid = { "via.gui.ParameterVariable", "IsValid()" },
    state = { "via.gui.ParameterVariable", "set_ValueState(System.String)" },
    init = { "app.cGUIPartsQuantityCore", ".ctor()" },
    setup = { "app.cGUIPartsQuantityCore", "setup(app.GUIBaseApp, via.gui.Control)" },
    quantity = { "app.cGUIPartsQuantityCore", "setQuantity(app.GUIBaseApp, System.Int32, System.Action`1<via.gui.Text>)" },
    max = { "app.cGUIPartsQuantityCore", "setMax(app.GUIBaseApp, System.Int32)" },
    layout = { "app.cGUIPartsQuantityCore", "updateLayout()" },
    color = { "app.GUIUtilApp", "setTextColor(via.gui.Text, System.Func`1<System.Boolean>, System.Func`1<System.Boolean>, "
        .. "System.Func`1<app.GUIUtilApp.ComparisonResultType>, app.ColorPreset.TYPE)" },
}

local parry = core.enum("app.Wp05Def.WP05_MUSIC_SKILL_TYPE", "SP_PARRY_SOUND_ATTACK")
local normal = core.enum("app.ColorPreset.TYPE", "MAX")
local full = core.enum("app.ColorPreset.TYPE", "TXT_Max")
local empty = core.enum("app.ColorPreset.TYPE", "TXT_Sub")
local color = sdk.find_type_definition("app.GUIUtilApp"):get_method(API.color)
local hud

local function bind(screen)
    local panels = screen:get_field("_StateSMelodyPanel")
    local slot = panels and panels:get_element(0)
    local panel = slot and core.find_control(slot, "PNL_SMelodyAnim/PNL_SPMelody_Stock/PNL_ref_RTLS1_00")
    local state = screen:call(API.param, "State_MelodyStock00")
    if not panel or not state or not state:call(API.valid) then
        return
    end

    local part = sdk.create_instance("app.cGUIPartsQuantityCore"):add_ref()
    part:call(API.init)
    part:call(API.setup, screen, panel)
    return { owner = screen:get_address(), state = state:add_ref(), part = part }
end

function stock_hud.reset()
    local old = hud
    hud = nil

    if old and old.state:call(API.valid) then
        old.state:call(API.state, "HIDDEN")
    end
end

-- GUI020030.setAutoMelodyStockState (0x5b5fcf0), text color at 0xce4ece0.
local function update(screen, p, count)
    if not screen or not core.same(screen:get_field("_WeaponHandling"), p.handling) then
        return
    end

    if hud and hud.owner ~= screen:get_address() then
        stock_hud.reset()
    end

    if screen:get_field("_UISpMusicStockBuffer") ~= parry then
        if hud and hud.value then
            hud.state:call(API.state, "HIDDEN")
            hud.value = nil
        end

        return
    end

    hud = hud or bind(screen)
    if not hud then
        return
    end

    local value = count(p)
    if value ~= hud.value then
        hud.part:call(API.quantity, screen, value, nil)
        local text = hud.part:get_field("_Texts"):get_element(0)
        color:call(nil, text, nil, nil, nil, value == 0 and empty or value >= 2 and full or normal)
        hud.part:call(API.max, screen, 2)
        hud.state:call(API.state, "DEFAULT")
        hud.value = value
    end

    hud.part:call(API.layout)
end

function stock_hud.hooks(wp, count)
    local td = sdk.find_type_definition("app.GUI020030")
    sdk.hook(td:get_method(API.update), function(args)
        local p = wp.player()
        if p then
            core.guard("Offset Melody HUD", update, sdk.to_managed_object(args[2]), p, count)
        end
    end)

    sdk.hook(td:get_method(API.reset), function(args)
        if hud and hud.owner == sdk.to_int64(args[2]) then
            core.guard("Offset Melody HUD", stock_hud.reset)
        end
    end)
end

return stock_hud
