local core = require("ascendance.core")
local menu = require("ascendance.menu_input")
local radial = {}

local API = core.api {
    init = { "app.GUI020008PartsPallet", "onOpen()" },
    open = { "app.GUI020008PartsPallet", "open()" },
    close = { "app.GUI020008PartsPallet", "close()" },
    owner = { "app.GUI020008PartsPallet", "get__MyOwner()" },
    controller = { "app.GUI020008PartsPallet", "get__CtrlPallet()" },
    device = { "app.GUI020008PartsPallet", "setLastInputDevice(ace.GUIDef.INPUT_DEVICE)" },
    buttons = { "app.GUI020008PartsPallet", "setButtonIcons()" },
    current = { "app.GUI020008PartsPallet", "<checkControl>g__checkFromCurrent|103_0()" },
    center = { "app.GUI020008PartsPallet", "<checkControl>g__checkFromCenter|103_1()" },
    pressed = { "app.GUI020008PartsPallet", "<checkControl>g__isSuccess|103_2(app.GUIFunc.TYPE)" },
    change = { "app.GUI020008PartsPallet", "callbackSelectICL(via.gui.Control, via.gui.SelectItem, System.UInt32, System.Int32, System.UInt32, System.Int32)" },
    link = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "get_ItemLink()" },
    select = { "via.gui.ItemsControlLink", "setSelectedGridIndex(System.Int32, System.Boolean)" },
    index = { "via.gui.ItemsControlLink", "get_SelectedGridIndex()" },
    palette = { "app.CustomShortcutUtil", "getShortcutPallet(System.Int32)" },
    name = { "app.CustomShortcutUtil", "setShortcutName(app.ItemDef.PALLET_TYPE, app.GUIBaseApp, via.gui.Text, System.Int32)" },
    symbol = { "app.savedata.cCustomShortcutParam", "get_Symbol()" },
    last = { "app.savedata.cCustomShortcutParam", "getItemIndexMax()" },
    icon = { "app.cGUISymbolIconParts", "setupSymbolIcon(app.GUIBaseApp, via.gui.Panel, via.gui.Text, app.savedata.cSymbolIconParam, System.Int32, System.Boolean)" },
    param = { "ace.GUIBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "getParameterVariable(System.String)" },
    valid = { "via.gui.ParameterVariable", "IsValid()" },
    pattern = { "via.gui.ParameterVariable", "set_ValueUnsignedInt(System.UInt32)" },
    value = { "via.gui.ParameterVariable", "get_ValueFloat()" },
    control = { "via.gui.ParameterVariable", "set_ValueFloat(System.Single)" },
    opening = { "ace.GUIBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "get_IsHasOpenReq()" },
    shown = { "ace.GUIBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "get_IsOpenVisibleState()" },
    editor = { "app.GUI030200PartsPallet", "get__MyOwner()" },
    edit_open = { "app.GUI030200PartsPallet", "onOpen()" },
    edit_close = { "app.GUI030200PartsPallet", "onClose()" },
    edit_tick = { "app.GUI030200PartsPallet", "onVisibleUpdate()" },
    shortcut = { "app.GUI030200PartsShortcut", "setupItems()" },
    mode = { "app.GUI030200", "get_Mode()" },
    selected = { "app.GUI030200", "getSelectedPalletIndex()" },
    set_icon = { "app.cGUISymbolIconParts", "setSymbolIcon(via.gui.Panel, app.savedata.cSymbolIconParam)" },
    hide = { "via.gui.PlayObject", "set_ForceInvisible(System.Boolean)" },
}

local PAD = core.enum("ace.GUIDef.INPUT_DEVICE", "PAD")
local PALLET = core.enum("app.ItemDef.PALLET_TYPE", "PAD")
local DEFAULT = core.enum("app.GUI030200.MODE", "DEFAULT")

-- GUI020008PartsPallet._CrossIndexTable uses the nine-grid link, including the center gap.
local directions = {
    { key = core.enum("app.GUIFunc.TYPE", "PALLET_UP"), 1, 0 },
    { key = core.enum("app.GUIFunc.TYPE", "PALLET_DOWN"), 7, 8 },
    { key = core.enum("app.GUIFunc.TYPE", "PALLET_LEFT"), 3, 6 },
    { key = core.enum("app.GUIFunc.TYPE", "PALLET_RIGHT"), 5, 2 },
}

local grids = { 0, 1, 2, 3, 5, 6, 7, 8 }
local panels = { 1, 2, 3, 5, 4, 6, 7, 8 }
local part_type = "app.GUI020008PartsPallet"
local active, last_owner, direction, side
local pressed, palette, icon, name, set_icon

local function shortcut(index)
    local slot = palette:call(nil, index)
    local param = slot and slot:call(API.symbol)
    return param, param and (param:get_field("IconCategory") ~= -1 or slot:call(API.last) ~= -1)
end

local function device()
    return sdk.get_managed_singleton("app.GUIManager"):call(menu.API.device)
end

local function highlight(ui)
    local index = ui.link:call(API.index)
    if index == ui.selected then
        return
    end

    local old = ui.items[ui.selected]
    if old then
        old:call(menu.API.play, "UNFOCUS")
    end

    local current = ui.items[index]
    if current then
        current:call(menu.API.play, "FOCUS")
    end

    ui.selected = index
end

local function layout(ui, device)
    local show = core.cfg.enabled and core.cfg.radial_cross and device == PAD
    if show and not ui.cross then
        ui.previous = ui.control:call(API.value)
    end

    if show then
        ui.control:call(API.control, 0)
    elseif ui.cross then
        ui.control:call(API.control, ui.previous)
    end

    ui.pattern:call(API.pattern, show and 1 or 0)
    ui.cross = show

    if show then
        highlight(ui)
    end
end

local function bind(part)
    local owner = part:call(API.owner)
    local ctrl = part:call(API.controller)
    local link = ctrl and ctrl:call(API.link)
    local pattern = owner and owner:call(API.param, "StateP_PalletCross")
    local control = owner and owner:call(API.param, "num_ControlPalletSelect")
    if not (link and pattern and pattern:call(API.valid) and control and control:call(API.valid)) then
        return
    end

    local root = core.find_control(owner:get_field("_Root"), "RootWindow/PNL_All/PNL_Scale/PNL_PalletInOut/PNL_Pallet/PNL_PalletCross")
    local ui = { id = part:get_address(), owner = owner, link = link, pattern = pattern, control = control, items = {}, enabled = {} }

    for i, grid in ipairs(grids) do
        local panel = core.find_control(root, "PNL_PalletItem" .. panels[i])
        local symbol = core.find_control(panel, "PNL_ref_icon00")
        local title = core.find_control(panel, "PNL_txtName/txt_palletName")
        if not (panel and symbol and title) then
            return
        end

        local param, valid = shortcut(i - 1)
        ui.enabled[grid] = valid
        ui.items[grid] = panel

        if param then
            icon:call(nil, owner, symbol, nil, param, i - 1, valid)
            name:call(nil, PALLET, owner, title, i - 1)
        else
            symbol:call(menu.API.visible, false)
            title:call(menu.API.visible, false)
        end
    end

    if last_owner ~= ui.id then
        last_owner, direction, side = ui.id, directions[1], 1
    end

    layout(ui, device())
    active = ui
end

local function choose(ui, row)
    local index = direction == row and 3 - side or 1
    if not ui.enabled[row[index]] then
        index = 3 - index
    end

    local grid = row[index]
    if ui.enabled[grid] then
        direction, side = row, index

        if ui.owner:call(API.opening) or ui.owner:call(API.shown) then
            ui.link:call(API.select, grid, true)
            highlight(ui)
        end
    end
end

local function handle(ui)
    for _, row in ipairs(directions) do
        if pressed:call(nil, row.key) then
            choose(ui, row)
            break
        end
    end

    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function check(args)
    local ui = active
    if not ui or sdk.to_int64(args[2]) ~= ui.id then
        return
    end

    if not (core.cfg.enabled and core.cfg.radial_cross) then
        if ui.cross then
            layout(ui)
        end

        return
    end

    return handle(ui)
end

local function refresh(part)
    if active and part:get_address() == active.id then
        layout(active, device())
    end
end

local editor

local function draw_editor(part)
    local ui = editor
    if not ui or part:get_address() ~= ui.id then
        return
    end

    local enabled = core.cfg.enabled
    local cross = enabled and core.cfg.radial_cross and device() == PAD

    if ui.enabled ~= enabled then
        ui.guide:call(menu.API.visible, enabled)
        ui.key:call(API.hide, enabled)
        ui.enabled = enabled
        ui.dirty = true
    end

    if not enabled then
        return
    end

    if ui.cross ~= cross then
        ui.pattern:call(API.pattern, cross and 1 or 0)
        ui.cross = cross
    end

    if ui.dirty then
        for i, panel in ipairs(ui.symbols) do
            local param, valid = shortcut(i - 1)
            panel:call(menu.API.visible, not not valid)

            if valid then
                set_icon:call(nil, panel, param)
            end
        end

        ui.dirty = false
    end

    local selected = ui.screen:call(API.mode) == DEFAULT and ui.screen:call(API.selected) or -1
    if ui.selected ~= selected then
        local old = ui.selected and ui.focus[ui.selected + 1]
        if old then
            old:call(menu.API.play, "UNFOCUS")
        end

        local panel = ui.focus[selected + 1]
        if panel then
            panel:call(menu.API.play, "FOCUS")
        end

        ui.selected = selected
    end
end

local function open_editor(part)
    editor = nil
    local screen = part:call(API.editor)
    local pattern = screen and screen:call(API.param, "StatePattern_CustomShortcut")
    if not (pattern and pattern:call(API.valid)) then
        return
    end

    local group = core.find_control(screen:get_field("_Root"), "RootWindow/PNL_All/PNL_Group00")
    local key = core.find_control(group, "PNL_ref_Key_L00")
    local guide = core.find_control(group, "PNL_PalletGuide")
    local items = core.find_control(guide, "PNL_Pallet/PNL_Pallet")
    if not (items and key) then
        return
    end

    local symbols, focus = {}, {}

    for i = 1, #grids do
        local item = core.find_control(items, "PNL_Item0" .. i)
        symbols[i] = core.find_control(item, "PNL_ref_icon00")
        focus[i] = core.find_control(item, "PNL_Select")
        if not (symbols[i] and focus[i]) then
            return
        end
    end

    editor = {
        id = part:get_address(),
        screen = screen,
        guide = guide,
        key = key,
        pattern = pattern,
        symbols = symbols,
        focus = focus,
    }

    draw_editor(part)
end

local function install_editor()
    local part = "app.GUI030200PartsPallet"
    menu.after(part, API.edit_open, open_editor)
    menu.after(part, API.edit_tick, draw_editor)

    sdk.hook(sdk.find_type_definition("app.GUI030200PartsShortcut"):get_method(API.shortcut), function()
        if editor then
            editor.dirty = true
        end
    end)

    sdk.hook(sdk.find_type_definition(part):get_method(API.edit_close), function(args)
        if editor and sdk.to_int64(args[2]) == editor.id then
            editor = nil
        end
    end)
end

function radial.install()
    local td = sdk.find_type_definition(part_type)
    local util = sdk.find_type_definition("app.CustomShortcutUtil")
    pressed = td:get_method(API.pressed)
    palette = util:get_method(API.palette)
    name = util:get_method(API.name)
    local icons = sdk.find_type_definition("app.cGUISymbolIconParts")
    icon = icons:get_method(API.icon)
    set_icon = icons:get_method(API.set_icon)

    menu.after(part_type, API.init, bind)

    menu.after(part_type, API.open, function(part)
        if not active or active.id ~= part:get_address() then
            bind(part)
        else
            refresh(part)
        end
    end)

    menu.after(part_type, API.buttons, refresh)

    menu.after(part_type, API.change, function(part)
        if active and active.cross and part:get_address() == active.id then
            highlight(active)
        end
    end)

    sdk.hook(td:get_method(API.device), function(args)
        if active and sdk.to_int64(args[2]) == active.id then
            thread.get_hook_storage().device = sdk.to_int64(args[3]) & 0xffffffff
        end
    end, function(ret)

        local device = thread.get_hook_storage().device
        if device and active then
            core.guard("radial device", layout, active, device)
        end

        return ret
    end)

    -- Both native paths enter here after the HUD input gate (0x60962b4).
    for _, method in ipairs({ API.current, API.center }) do
        sdk.hook(td:get_method(method), function(args)
            return core.guard("radial input", check, args)
        end)
    end

    sdk.hook(td:get_method(API.close), function(args)
        if active and sdk.to_int64(args[2]) == active.id then
            core.guard("radial close", layout, active)
            active = nil
        end
    end)

    install_editor()
end

return radial
