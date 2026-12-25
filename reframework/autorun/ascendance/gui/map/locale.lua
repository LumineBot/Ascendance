local core = require("ascendance.core")
local captions = require("ascendance.data.facility").map
local menu_input = require("ascendance.gui.menu.input")
local locale = {}

local API = core.api {
    open = { "app.GUI060000", "onOpen()" },
    update = { "app.GUI060000", "guiVisibleUpdate()" },
    hide = { "via.gui.PlayObject", "set_ForceInvisible(System.Boolean)" },
    leave = { "app.cGUI060000ContensMenu", "moveContentFromMapTop()" },
    back = { "app.cGUI060000ContensMenu", "returnMapTopFromContent()" },
    map = { "app.GUIManager", "get_MAP3D()" },
    draw = { "app.cGUIMapController", "get_DrawParam()" },
    target = { "app.cGUIMapController", "setLastOperateTarget(app.GUIMapDef.LAST_OPERATE_TARGET)" },
    refresh = { "app.cGUI060000OtherInput", "updateInputMask()" },
    close = { "app.cGUI060000OtherInput", "onClose()" },
    input = { "app.cGUI060000OtherInput", "callbackInput(ace.GUIDef.BUTTON_SLOT, via.gui.Control, via.gui.SelectItem, System.UInt32)" },
    world = { "app.cGUI060000OtherInput", "openWorldMap()" },
    summary = { "app.cGUI060000OtherInput", "openSummary()" },
    contents = { "app.GUI060000", "get_ContentsLink()" },
    travel = { "app.cGUI060000ContensMenu", "callback_FastTravel()" },
    filter = { "app.cGUI060000ContensMenu", "callback_IconFilter()" },
    threat = { "app.cGUI060000ContensMenu", "callback_EmDangerArea()" },
    menu_update = { "app.cGUI060101FilterList", "onUpdate()" },
    menu_close = { "app.GUI060101", "onClose()" },
    menu_input = { "app.cGUI060101FilterList", "callbackOtherInput(ace.GUIDef.BUTTON_SLOT, via.gui.Control, via.gui.SelectItem, System.UInt32)" },
    submenu = { "app.cGUI060101FilterList", "openSubMenu()" },
    assign = { "app.GUIBaseApp", "getButtonAssignParam()" },
    add_button = { "ace.cGUIButtonInfo`2<app.GUIID.ID,app.GUIFunc.TYPE>", "addData(ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>, app.GUIFunc.TYPE, System.Guid, ace.cGUISystemModuleButtonAssignDef.ASSIGN_DISP_GROUP, ace.GUIDef.SPECIFIC_ICON_TYPE, System.Collections.Generic.List`1<ace.GUIDef.INPUT_TYPE>)" },
    button_text = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "setButtonOtherText(ace.GUIDef.BUTTON_SLOT, System.Guid)" },
    user = { "app.SaveDataManager", "getCurrentUserSaveData()" },
    read_flag = { "app.savedata.cUserSaveParam", "getFreeFlag(app.FreeFlagId.ID)" },
    screen = { "ace.GUIManagerBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "getGUI(app.GUIID.ID)" },
    mouse_hit = { "via.gui.PlayObject", "set_HitVisible(System.Boolean)" },
    label = { "app.GUIBaseApp", "setMessageApp(via.gui.Text, System.Guid, System.Func`2<System.String,System.String>)" },
    value = { "app.GUIBaseApp", "setMessageApp(via.gui.Text, System.Guid, System.String, System.Func`2<System.String,System.String>)" },
}

for key, method in pairs(menu_input.API) do
    API[key] = method
end

local DETAIL_UI = core.enum("app.GUIID.ID", "UI060000")
local FILTER_UI = core.enum("app.GUIID.ID", "UI060101")
local MAP_VIEW = core.enum("app.GUIMapDef.LAST_OPERATE_TARGET", "MAP_VIEW")
local CONTENT = core.enum("app.GUIMapDef.LAST_OPERATE_TARGET", "CONTENT_PANEL")
local FILTER = core.enum("app.GUI060101.OPEN_MODE", "ICON_FILTER")
local RADAR = core.enum("app.FreeFlagId.ID", "FREE_FLAG_ID_003")
local PAD = core.enum("ace.GUIDef.INPUT_DEVICE", "PAD")
local MINIMAP = core.enum("app.GUIFunc.TYPE", "LIST_TRIGGER_L1")
local THREAT_PAD = core.enum("app.GUIFunc.TYPE", "MAP3D_RESET_POSITION")
local THREAT_KEY = core.enum("app.GUIFunc.TYPE", "LIST_TRIGGER_R1")
local DEFAULT_ICON = core.enum("ace.GUIDef.SPECIFIC_ICON_TYPE", "INVALID")

local rows = {
    { name = "world", slot = 0, key = core.enum("app.GUIFunc.TYPE", "MAP3D_OPEN_WORLD_MAP") },
    { name = "summary", slot = 9, key = core.enum("app.GUIFunc.TYPE", "MAP3D_OPEN_SUMMARY") },
    { name = "travel", slot = 8, key = core.enum("app.GUIFunc.TYPE", "MAP3D_ICONFILTER_NEXT_TARGET") },
    { name = "filter", slot = 7, key = core.enum("app.GUIFunc.TYPE", "MAP3D_ICONFILTER_PREV_TARGET") },
}

local function guid(name)
    local id = ValueType.new(sdk.find_type_definition("System.Guid"))

    for i, word in ipairs(captions[name]) do
        id:write_dword((i - 1) * 4, word)
    end

    return id
end

local function controls(screen)
    local root = screen:get_field("_Root")
    local all = core.find_control(root, "RootWindow/PNL_All")
    local list = core.find_control(all, "PNL_Shortcuts")
    local old = core.find_control(all, "PNL_ContentsList")
    local label = core.find_control(all, "PNL_filterText")

    if not (list and old) then
        return
    end

    local ui = { root = root:get_address(), list = list, old = old, label = label }

    for i, row in ipairs(rows) do
        local panel = core.find_control(list, "PNL_ContentsList0" .. (4 - i))
        local key = core.find_control(panel, "PNL_ref_Key_S00")
        local name = core.find_control(panel, "txt_Name")
        if not (key and name) then
            return
        end

        panel:call(API.mouse_hit, true)
        key:call(API.mouse_hit, true)
        name:call(API.mouse_hit, true)
        ui[row.name] = { panel = panel, key = key, text = name }
    end

    return ui
end

local active, closed

local function restore(fading)
    local ui = active
    active = nil

    if ui then
        ui.list:call(API.visible, false)
        ui.old:call(API.hide, fading or not ui.link:get_field("_Enable"))

        if ui.label then
            ui.label:call(API.hide, fading == true)
        end
    end
end

local function available(ui, row)
    local ctrl = row.name == "world" and ui.second or ui.ctrl
    return not ui.away and ctrl and not ui.link:get_field("_IsMaskContentsLinkInput")
        and ctrl:call(API.enabled) and not ctrl:call(API.disabled, row.slot)
end

local function activate(ui, row)
    if not ui.link:get_field("_Enable") or not available(ui, row) then
        return
    end

    local part = (row.name == "world" or row.name == "summary") and ui.input or ui.link
    part:call(API[row.name])
end

local function clear_closed(screen)
    local input = screen and screen:get_field("_OtherInput")
    local root = screen and screen:get_field("_Root")
    if not input or input:get_address() ~= closed.owner or not root or root:get_address() ~= closed.root then
        return
    end

    local link = screen:call(API.contents)
    local all = core.find_control(root, "RootWindow/PNL_All")
    local list = core.find_control(all, "PNL_ContentsList")
    local label = core.find_control(all, "PNL_filterText")

    if list and link then
        list:call(API.hide, not link:get_field("_Enable"))
    end

    if label then
        label:call(API.hide, false)
    end
end

local function update(screen, opening)
    local link = screen and screen:call(API.contents)
    local input = screen and screen:get_field("_OtherInput")

    if opening then
        if closed and not core.cfg.enabled then
            clear_closed(screen)
        end

        closed = nil
    elseif closed then
        return
    end

    -- GUI060000.onOpen enables the menu on both Detail and Porter maps.
    if not (core.cfg.enabled and input and link and link:get_field("_Enable")) then
        return restore(core.cfg.enabled)
    end

    if opening or not active or active.owner ~= input:get_address() then
        restore()
        local ui = controls(screen)
        if not ui then
            return core.fail("locale map", "missing UI060000 shortcut controls")
        end

        ui.owner = input:get_address()
        ui.input, ui.link = input, link
        ui.ctrl = input:get_field("_InputCtrl")
        ui.second = input:get_field("_InputCtrl_OtherSecond")
        ui.filter_text = screen:get_field("_FilterText")

        active = ui
    end

    local ui = active
    ui.old:call(API.hide, true)

    if ui.label then
        ui.label:call(API.hide, true)
    end

    ui.list:call(API.visible, not ui.away)

    if ui.away then
        return
    end

    local manager = sdk.get_managed_singleton("app.GUIManager")
    local device = manager:call(API.device)
    local pointer = not opening and menu_input.clicked(screen)

    for _, row in ipairs(rows) do
        local item = ui[row.name]

        if device ~= ui.device then
            menu_input.key_icon(manager, device, item.key, row.key)
            screen:call(API.label, item.text, guid(row.name), nil)
        end

        local enabled = available(ui, row)
        if enabled ~= item.enabled then
            item.panel:call(API.play, enabled and "DEFAULT" or "DISABLE")
            item.enabled = enabled
        end

        if pointer and (item.key:call(API.hit, pointer) or item.panel:call(API.hit, pointer)) then
            activate(ui, row)
            pointer = nil
        end
    end

    local text = ui.filter_text and ui.filter_text:get_field("_FilteringTypeNameTxt")
    local value = text and ui.filter_text:get_field("_DispActive") and text:call(API.text)
    if device ~= ui.device or value ~= ui.value then
        if value and value ~= "" then
            screen:call(API.value, ui.filter.text, guid("filter_value"), value, nil)
        else
            screen:call(API.label, ui.filter.text, guid("filter"), nil)
        end

        ui.value = value
    end

    ui.device = device
end

local function subpage(link, away)
    if active and active.link:get_address() == link:get_address() then
        active.away = away
        active.list:call(API.visible, not away)

        -- The base game's return callback gives the hidden contents strip focus (0x72ea6f4).
        if not away and core.cfg.enabled and link:get_field("_Enable") then
            local map = sdk.get_managed_singleton("app.GUIManager"):call(API.map)
            local draw = map and map:call(API.draw)
            if draw and draw:get_field("LastOperate") == CONTENT then
                map:call(API.target, MAP_VIEW)
                active.input:call(API.refresh)
            end
        end
    end
end

local function direct(args)
    if not active or not core.cfg.enabled then
        return
    end

    local slot = sdk.to_int64(args[3]) & 0xffffffff
    if (slot == 7 or slot == 8) and active.owner == sdk.to_managed_object(args[2]):get_address() then
        activate(active, slot == 7 and rows[4] or rows[3])
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local menu

local function clear_threat(ui)
    if ui.prompt then
        ui.ctrl:call(API.button_text, 7, ValueType.new(sdk.find_type_definition("System.Guid")))
        ui.buttons:call("Remove", ui.prompt)
        ui.prompt = nil
    end

    ui.ctrl:call(API.unbind, 7)
end

local function bind_threat(ui, screen, key)
    if ui.threat_key == key then
        return
    end

    if ui.threat_key then
        clear_threat(ui)
    end

    ui.ctrl:call(API.bind, 7, key)
    ui.threat_key = key

    -- setupButtonAssignData (0x44e39dd) only registers slots already bound at startup.
    local assign = screen:call(API.assign)
    local info = assign and assign:get_field("_ButtonAssignInfo")
    if info then
        local group = assign:get_field("_ButtonAssignDispGroupInfo"):get_field("_SlotAssignDispGroupTypes"):get_element(7)
        if type(group) ~= "number" then
            group = group:get_field("value__")
        end

        local text = guid("threat")
        ui.buttons = info:get_field("_Datas")
        local index = ui.buttons:call("get_Count")
        info:call(API.add_button, ui.ctrl, key, text, group, DEFAULT_ICON, nil)
        ui.prompt = ui.buttons:call("get_Item", index)
        ui.ctrl:call(API.button_text, 7, text)
    end
end

local function unbind()
    local ui = menu
    menu = nil

    if ui then
        ui.toggle:call(API.visible, false)
        ui.ctrl:call(API.unbind, 6)
        clear_threat(ui)
    end
end

local function filter(parts)
    local screen = parts:get_field("_MapMenuUI")
    if not (core.cfg.enabled and screen and screen:get_field("OpenMode") == FILTER) then
        return unbind()
    end

    local manager = sdk.get_managed_singleton("app.GUIManager")

    if not menu or menu.owner ~= parts:get_address() then
        unbind()
        local root = screen:get_field("_Root")
        local toggle = core.find_control(root, "RootWindow/PNL_All/PNL_Group01/PNL_ref_change00")
        local row = core.find_control(toggle, "PNL_noicon")
        local slider = core.find_control(row, "PNL_ref_toggleBtn01/PNL_toggleBtn_slide01")
        local key = core.find_control(row, "PNL_ref_Key_S00")
        local title = core.find_control(row, "txt_noicon")
        local ctrl = parts:get_field("_InputCtrl")
        if not (ctrl and key and title and slider) then
            return
        end

        screen:call(API.label, title, guid("minimap"), nil)
        menu = { owner = parts:get_address(), root = root:get_address(), ctrl = ctrl, key = key, slider = slider, toggle = toggle }
        ctrl:call(API.bind, 6, MINIMAP)
    end

    local ui = menu
    local device = manager:call(API.device)
    if ui.device ~= device then
        menu_input.key_icon(manager, device, ui.key, MINIMAP)
        bind_threat(ui, screen, device == PAD and THREAT_PAD or THREAT_KEY)
        ui.device = device
    end

    local saves = sdk.get_managed_singleton("app.SaveDataManager")
    local user = saves and saves:call(API.user)
    if user then
        local state = user:call(API.read_flag, RADAR)
        if state ~= ui.state then
            ui.slider:call(API.play, state and "ON" or "OFF")
            ui.state = state
        end

        ui.toggle:call(API.visible, true)
    end

    local cursor = menu_input.clicked(screen)
    if cursor and ui.ctrl:call(API.enabled) and not ui.ctrl:call(API.disabled, 0)
        and (ui.key:call(API.hit, cursor) or ui.slider:call(API.hit, cursor)) then
        parts:call(API.submenu)
    end
end

local function filter_input(args)
    if not menu or not core.cfg.enabled then
        return
    end

    local slot = sdk.to_int64(args[3]) & 0xffffffff
    local parts = sdk.to_managed_object(args[2])
    if (slot ~= 6 and slot ~= 7) or parts:get_address() ~= menu.owner then
        return
    end

    if not menu.ctrl:call(API.enabled) or menu.ctrl:call(API.disabled, slot) then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end

    if slot == 6 then
        -- Only the base game's confirmation menu changes the saved minimap flag.
        if not menu.ctrl:call(API.disabled, 0) then
            parts:call(API.submenu)
        end
    else
        local manager = sdk.get_managed_singleton("app.GUIManager")
        local screen = manager:call(API.screen, DETAIL_UI)
        local link = screen and screen:call(API.contents)
        if link then
            link:call(API.threat)
        end
    end

    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function live(ui, id, field)
    local manager = sdk.get_managed_singleton("app.GUIManager")
    local screen = manager and manager:call(API.screen, id)
    local part = screen and screen:get_field(field)
    local root = screen and screen:get_field("_Root")
    if not part or part:get_address() ~= ui.owner or not root or root:get_address() ~= ui.root then
        return false
    end

    if ui.link then
        local link = screen:call(API.contents)
        return link and link:get_address() == ui.link:get_address()
    end

    local ctrl = part:get_field("_InputCtrl")
    return ctrl and ctrl:get_address() == ui.ctrl:get_address()
end

function locale.install()
    menu_input.after("app.GUI060000", API.open, function(screen)
        update(screen, true)
    end)

    menu_input.after("app.GUI060000", API.update, update)

    menu_input.after("app.cGUI060000ContensMenu", API.leave, function(link)
        subpage(link, true)
    end)

    menu_input.after("app.cGUI060000ContensMenu", API.back, function(link)
        subpage(link, false)
    end)

    sdk.hook(sdk.find_type_definition("app.cGUI060000OtherInput"):get_method(API.input), function(args)
        return core.guard("map input", direct, args)
    end)

    menu_input.watch("app.cGUI060101FilterList", API.menu_update, filter, API.menu_input, filter_input)

    sdk.hook(sdk.find_type_definition("app.cGUI060000OtherInput"):get_method(API.close), function(args)
        if active and active.owner == sdk.to_int64(args[2]) then
            closed = { owner = active.owner, root = active.root }
            core.guard("map close", restore, true)
        end
    end)

    sdk.hook(sdk.find_type_definition("app.GUI060101"):get_method(API.menu_close), function()
        core.guard("filter close", unbind)
    end)

    re.on_script_reset(function()
        if menu and core.guard("filter owner", live, menu, FILTER_UI, "_FilterList") then
            core.guard("filter reset", unbind)
        end

        if active and core.guard("map owner", live, active, DETAIL_UI, "_OtherInput") then
            core.guard("map reset", restore, false)
        elseif closed then
            core.guard("closed map reset", function()
                local manager = sdk.get_managed_singleton("app.GUIManager")
                clear_closed(manager and manager:call(API.screen, DETAIL_UI))
            end)
        end

        menu, active, closed = nil, nil, nil
    end)
end

return locale
