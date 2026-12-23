local core = require("ascendance.core")
local menu = require("ascendance.data.settings")
local settings = {}

local API = core.api {
    open = { "app.GUI030100", "onOpen()" },
    close = { "app.GUI030100", "onClose()" },
    draw = { "app.GUI030100", "updateOptionItem(via.gui.SelectItem, app.GUI030100.DispData, System.Int32)" },
    page = { "app.GUI030100", "updateOptionPageItems(ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>, via.gui.SelectItem[], " ..
        "System.Collections.Generic.List`1<app.GUI030100.DispData>, System.Int32, app.user_data.OptionAccessibilityData.cOption[])" },
    color = { "via.gui.Scale9Grid", "set_ColorPreset(System.Guid)" },
    visible = { "via.gui.PlayObject", "set_Visible(System.Boolean)" },
    tab = { "app.GUI030100", "updateTabDispDataList(System.Int32)" },
    filter = { "app.GUI030100", "getSelectedFilter()" },
    find = { "app.GUI030100", "getDispData(app.Option.ID)" },
    refresh = { "app.GUI030100", "updateOptionSetting(app.Option.ID)" },
    reset = { "app.GUI030100", "resetOptionValue(app.GUI030100.DispData)" },
    reset_tab = { "app.GUI030100", "resetTabAllOptionValues()" },
    reset_all = { "app.GUI030100", "resetAllOptionValues()" },
    count = { "System.Collections.Generic.List`1<app.GUI030100.DispData>", "get_Count()" },
    get = { "System.Collections.Generic.List`1<app.GUI030100.DispData>", "get_Item(System.Int32)" },
    put = { "System.Collections.Generic.List`1<app.GUI030100.DispData>", "set_Item(System.Int32, app.GUI030100.DispData)" },
    insert = { "System.Collections.Generic.List`1<app.GUI030100.DispData>", "Insert(System.Int32, app.GUI030100.DispData)" },
    new_items = { "System.Collections.Generic.List`1<app.user_data.OptionData.Item>", ".ctor()" },
    add = { "System.Collections.Generic.List`1<app.user_data.OptionData.Item>", "Add(app.user_data.OptionData.Item)" },
    new_row = { "app.GUI030100.DispData", ".ctor(app.user_data.OptionData.Data)" },
    setup = { "app.GUI030100.DispData", "setup(System.Boolean)" },
    id = { "app.GUI030100.DispData", "get_OptionId()" },
    category = { "app.GUI030100.DispData", "get_Category()" },
    length = { "app.GUI030100.DispData", "get_ItemCount()" },
    flags = { "app.GUI030100.DispData", "getFlags()" },
    item_flags = { "app.GUI030100.DispData", "getItemFlags(System.Int32)" },
    value = { "app.GUI030100.DispData", "convertOptionValueToItemIndex(System.Int32)" },
    help = { "app.GUI030100.DispData", "setHelp(app.GUIBaseApp, via.gui.Text)" },
    set_option = { "app.GUI030100PartsDetail", "setOption(app.GUI030100.IDispData, app.GUIOptionDef.MODE, System.Int32)" },
    late = { "app.GUI030100PartsDetail", "onLateUpdate()" },
    active = { "app.GUI030100PartsDetail", "isActive()" },
    highlight = { "via.gui.FluentScrollList", "get_SelectedIndex()" },
    lines = { "via.gui.Text", "get_LineCount()" },
    frame = { "via.gui.Control", "get_PlayFrame()" },
    finish = { "via.gui.Control", "get_StateFinishFrame()" },
    layout = { "via.gui.Control", "set_PlayFrame(System.Single)" },
    decide = { "app.GUI030100PartsDetail", "callbackDecide(via.gui.Control, via.gui.SelectItem, System.UInt32)" },
    index = { "via.gui.SelectItem", "get_ListIndex()" },
}

-- FREE_399 has no OptionData entry. Never register one in the game's option or save tables.
local FREE = core.enum("app.Option.ID", "FREE_399")
local CHOICE = core.enum("app.Option.TYPE", "CHOICE")
local LOCK = core.enum("app.GUI030100.DISP_DATA_FLAG", "UNDECIDABLE")
local KEYBOARD = core.enum("app.Option.FILTER", "COMMON_KEYBOARD")
local NO_PICTURE = core.enum("app.OptionPicture.ID", "INVALID")
local available = {}
local views = {}
local by_address = {}
local seen, marks, opening = {}, {}, {}
local selected, warning

local function read(row)
    local n = row.key and core.cfg and core.cfg[row.key]
    if type(n) == "number" and n % 1 == 0 and n >= 0 and n < #row.items then
        return n
    end

    return row.default
end

local function change(row, n)
    if row.key and core.cfg and core.cfg.enabled and row.items[n + 1] and read(row) ~= n then
        core.cfg[row.key] = n
        return true
    end
end

local function create_row(row)
    local data = sdk.create_instance("app.user_data.OptionData.Data", true):add_ref()
    local id = row.native or FREE
    data:set_field("_OptionID", menu.replace[id] or FREE)
    data:set_field("<OptionID>k__BackingField", id)
    data:set_field("<ParentOptionID>k__BackingField", -1)
    data:set_field("<OptionType>k__BackingField", CHOICE)
    data:set_field("<Category>k__BackingField", row.category)
    data:set_field("<Scene>k__BackingField", row.scene)
    data:set_field("<Device>k__BackingField", row.device)
    data:set_field("<PictureId>k__BackingField", NO_PICTURE)
    data:set_field("_DefaultValue", row.default)
    core.write_guid(data, "_MsgTitle", row.title)
    core.write_guid(data, "_MsgHelp", row.help)

    local items = sdk.create_instance("System.Collections.Generic.List`1<app.user_data.OptionData.Item>"):add_ref()
    items:call(API.new_items)

    for _, pair in ipairs(row.items) do
        local item = sdk.create_instance("app.user_data.OptionData.Item", true):add_ref()
        item:set_field("<PictureId>k__BackingField", NO_PICTURE)
        core.write_guid(item, "_MsgTitle", pair[1])
        core.write_guid(item, "_MsgHelp", pair[2])
        items:call(API.add, item)
    end

    data:set_field("_Items", items)

    -- DispData has no parameterless constructor.
    local display = assert(sdk.create_instance("app.GUI030100.DispData", true), "cannot allocate settings row"):add_ref()
    display:call(API.new_row, data)
    display:call(API.setup, false)
    assert(display:call(API.id) == id and display:call(API.length) == #row.items, "invalid settings row")
    by_address[display:get_address()] = row
    views[row] = display
    return display
end

local function view(row)
    return views[row] or create_row(row)
end

local function source(gui, tab)
    local tabs = gui:get_field("_TabDispDataLists")
    if tabs and tab >= 0 and tab < tabs:get_size() then
        return tabs:get_element(tab)
    end
end

-- The page count is taken from this filtered list after updateTabDispDataList returns (0x7c544a3).
local function update_tab(gui, tab)
    local scene = gui:get_field("_Scene")
    if scene ~= 1 and scene ~= 2 or gui:call(API.find, FREE) then
        return
    end

    local all = source(gui, tab)
    if not all or all:call(API.count) == 0 or all:call(API.get, 0):call(API.category) > 2 then
        return
    end

    local list = gui:get_field("_CurrentTabDispDataList")
    local filter = gui:call(API.filter)
    local count = list:call(API.count)
    local cur, edits = 0, {}

    for i = 0, all:call(API.count) - 1 do
        local original = all:call(API.get, i)
        local id = original:call(API.id)
        local replacement = menu.rows[menu.replace[id]]

        if cur < count and list:call(API.get, cur):get_address() == original:get_address() then
            if replacement then
                edits[#edits + 1] = { API.put, cur, view(replacement) }
            end

            cur = cur + 1
        elseif replacement and not replacement.extra and not replacement.override and filter == KEYBOARD then
            edits[#edits + 1] = { API.insert, cur, view(replacement) }
        end

        local additions = menu.after[id]
        if additions then
            for _, number in ipairs(additions) do
                local row = menu.rows[number]
                if row.scene == scene and (filter == 0 or row.device == 0 or row.device == filter) then
                    edits[#edits + 1] = { API.insert, cur, view(row) }
                end
            end
        end
    end

    if cur == count then
        for i = #edits, 1, -1 do
            local edit = edits[i]
            list:call(edit[1], edit[2], edit[3])
        end
    end
end

local function mark_locked(args, item)
    local row = by_address[sdk.to_int64(args[2])]
    if row and (not row.native and not row.key or item and row.extra == (sdk.to_int64(args[3]) & 0xFFFFFFFF)) then
        thread.get_hook_storage().locked = true
    end
end

local function lock_flags(retval)
    if thread.get_hook_storage().locked then
        return sdk.to_ptr(sdk.to_int64(retval) | LOCK)
    end

    return retval
end

local function reset_menu()
    seen, marks, opening = {}, {}, {}
    selected, warning = nil, nil
end

local function open_menu()
    reset_menu()

    for _, row in pairs(menu.rows) do
        if row.override then
            opening[row] = core.cfg[row.override]
        elseif row.key then
            opening[row] = read(row)
        end
    end
end

-- updateOptionPageItems compares against the game's fixed-ID backup (0x7c57f1d).
local function update_backgrounds(page)
    local count = page.rows:call(API.count)

    for i = 0, page.items:read_dword(0x1c) - 1 do
        local item = page.items:call("Get", i)
        local index = page.offset + item:call(API.index)
        local display = index >= 0 and index < count and page.rows:call(API.get, index)
        local row = display and by_address[display:get_address()]

        if row and (not row.native or row.override and core.cfg[row.override] ~= opening[row]) then
            local window = core.find_control(item, "PNL_ref_optionContents/s9g_window")
            if window then
                local changed = row.override ~= nil or opening[row] ~= nil and opening[row] ~= read(row)
                window:call(API.color, page.gui:get_field(changed and "_HighlightColorPreset" or "_DefaultColorPreset"))
            end
        end
    end
end

local function update_mark(item, row)
    local slot = item:get_address()
    local panel = core.find_control(item, "PNL_ref_newMark")
    marks[slot] = nil

    if panel then
        local show = row ~= nil and not seen[row] and core.cfg.enabled == true
        panel:call(API.visible, show)

        if show then
            marks[slot] = { row = row, panel = panel }
        end
    end
end

-- The beta clears the previous row on a change of selection (setOption, 0x9164801).
local function set_option(incoming)
    warning = nil
    local row = selected
    selected = by_address[incoming]
    if not row or row == selected then
        return
    end

    seen[row] = true

    for slot, mark in pairs(marks) do
        if mark.row == row then
            marks[slot] = nil
            mark.panel:call(API.visible, false)
        end
    end
end

local function update_warning(detail, display, row, text)
    local list = core.cfg.enabled and detail:call(API.active) and detail:get_field("_FluentScrollList")
    local locked = list and list:call(API.highlight) == row.extra or false
    if locked == (warning == row) then
        return
    end

    local owner = detail:get_field("_MyOwner")
    local data = display:get_field("_Data")

    if locked then
        core.write_guid(data, "_MsgHelp", row.locked_help)
    end

    local ok, err = pcall(display.call, display, API.help, owner, text)

    if locked then
        core.write_guid(data, "_MsgHelp", row.help)
    end

    assert(ok, err)
    warning = locked and row or nil
end

local function update_help(detail)
    local display = detail:get_field("_DispData")
    local row = display and by_address[display:get_address()]
    if not row then
        return
    end

    local text = detail:get_field("_TextOptionDescription")

    if row.extra then
        update_warning(detail, display, row, text)
    end

    -- Frames 6 and 7 extend the normal layout for four and five lines of help.
    local panel = detail:get_field("_PanelRgihtLayout")
    if not panel or panel:call(API.finish) ~= 7 then
        return
    end

    local current = panel:call(API.frame)
    local lines = text:call(API.lines)
    local frame = lines >= 5 and 7.0 or lines == 4 and 6.0 or 0.0

    if current ~= frame and (current == 0 or current == 6 or current == 7) then
        panel:call(API.layout, frame)
    end
end

local locale_installed = false

-- getOptionValue runs for every option, including camera and input settings.
function settings.apply_locale_effects()
    if core.cfg.enabled and core.cfg.locale_effects and not locale_installed then
        locale_installed = true

        core.guard("locale effects", function()
            require("ascendance.settings_effects").install_locale()
        end)
    end
end

local function override(row, enabled, batch)
    if row.override and core.cfg.enabled and core.cfg[row.override] ~= enabled then
        core.cfg[row.override] = enabled
        settings.apply_locale_effects()

        if not batch then
            core.save_config()
        end

        return true
    end
end

local function decide(detail, row, item)
    local index = item:call(API.index)

    if row.native then
        if row.override and row.items[index + 1] then
            if override(row, index == 2) then
                detail:get_field("_MyOwner"):call(API.refresh, row.native)
            end

            return index < 2
        end

        return row.items[index + 1] and index ~= row.extra
    end

    if change(row, index) then
        core.save_config()
        detail:get_field("_MyOwner"):call(API.refresh, FREE)
    end
end

local function reset_group(gui, only_tab)
    local scene = gui:get_field("_Scene")
    local category

    if only_tab then
        local all = source(gui, gui:get_field("_TabIndex"))
        if not all or all:call(API.count) == 0 then
            return
        end

        category = all:call(API.get, 0):call(API.category)
    end

    local changed = false

    for _, row in pairs(menu.rows) do
        if row.scene == scene and (not category or category == row.category) then
            if override(row, row.default == 2, true) or change(row, row.default) then
                changed = true
            end
        end
    end

    if changed then
        core.save_config()
    end
end

function settings.install()
    local gui = sdk.find_type_definition("app.GUI030100")
    local detail = sdk.find_type_definition("app.GUI030100PartsDetail")
    local display = sdk.find_type_definition("app.GUI030100.DispData")
    assert(FREE and CHOICE and LOCK and KEYBOARD and NO_PICTURE, "settings enums missing")

    for _, name in ipairs({
        "tab", "filter", "find", "refresh", "reset", "reset_tab", "reset_all", "count", "get", "put", "insert",
        "new_items", "add", "new_row", "setup", "id", "category", "length", "flags", "item_flags", "value",
        "help", "set_option", "late", "active", "highlight", "decide", "index", "open", "close", "draw", "visible", "page", "color",
        "lines", "frame", "finish", "layout",
    }) do

        assert(API[name], "settings binding missing: " .. name)
    end

    core.guard("settings effects", function()
        require("ascendance.settings_effects").install(available)
    end)

    settings.apply_locale_effects()

    core.guard("settings controls", function()
        require("ascendance.settings_controls").install()
    end)

    for id, row in pairs(menu.rows) do
        if row.override and core.cfg[row.override] == nil then
            core.cfg[row.override] = row.default == 2
        end

        if row.key and core.defaults[row.key] == nil and not available[id] then
            row.key = nil
            row.help = row.locked_help
        end
    end

    sdk.hook(detail:get_method(API.decide), function(args)
        local owner = sdk.to_managed_object(args[2])
        local active = owner:get_field("_DispData")
        local row = active and by_address[active:get_address()]
        if row and not core.guard("settings choice", decide, owner, row, sdk.to_managed_object(args[4])) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    sdk.hook(gui:get_method(API.reset), function(args)
        local row = by_address[sdk.to_int64(args[3])]
        if row and row.override then
            core.guard("settings reset", override, row, row.default == 2)
        end

        if row and not row.native then
            if change(row, row.default) then
                core.guard("settings reset", core.save_config)
            end

            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    sdk.hook(gui:get_method(API.reset_tab), function(args)
        core.guard("settings defaults", reset_group, sdk.to_managed_object(args[2]), true)
    end)

    sdk.hook(gui:get_method(API.reset_all), function(args)
        core.guard("settings defaults", reset_group, sdk.to_managed_object(args[2]), false)
    end)

    sdk.hook(display:get_method(API.flags), function(args) mark_locked(args, false) end, lock_flags)
    sdk.hook(display:get_method(API.item_flags), function(args) mark_locked(args, true) end, lock_flags)

    sdk.hook(display:get_method(API.value), function(args)
        local row = by_address[sdk.to_int64(args[2])]
        if row and row.override and core.cfg.enabled and core.cfg[row.override] then
            args[3] = sdk.to_ptr(2)
        elseif row and not row.native then
            args[3] = sdk.to_ptr(read(row))
        end
    end)

    sdk.hook(gui:get_method(API.open), open_menu)
    sdk.hook(gui:get_method(API.close), reset_menu)

    sdk.hook(gui:get_method(API.page), function(args)
        if core.cfg.enabled and sdk.to_int64(args[7]) == 0 then
            local page = thread.get_hook_storage()
            page.gui = sdk.to_managed_object(args[2])
            page.items = sdk.to_managed_object(args[4])
            page.rows = sdk.to_managed_object(args[5])
            page.offset = sdk.to_int64(args[6]) & 0xFFFFFFFF
        end
    end, function(retval)

        local page = thread.get_hook_storage()
        if page.gui then
            core.guard("settings background", update_backgrounds, page)
        end

        return retval
    end)

    sdk.hook(gui:get_method(API.draw), function(args)
        core.guard("settings badge", update_mark, sdk.to_managed_object(args[3]), by_address[sdk.to_int64(args[4])])
    end)

    sdk.hook(detail:get_method(API.set_option), function(args)
        core.guard("settings row", set_option, sdk.to_int64(args[3]))
    end)

    sdk.hook(detail:get_method(API.late), function(args)
        core.guard("settings help", update_help, sdk.to_managed_object(args[2]))
    end)

    sdk.hook(gui:get_method(API.tab), function(args)
        if core.cfg and core.cfg.enabled then
            local store = thread.get_hook_storage()
            store.gui = sdk.to_managed_object(args[2])
            store.tab = sdk.to_int64(args[3]) & 0xFFFFFFFF
        end
    end, function(retval)

        local store = thread.get_hook_storage()
        if store.gui then
            core.guard("settings list", update_tab, store.gui, store.tab)
        end

        return retval
    end)
end

return settings
