local core = require("ascendance.core")
local menu_input = require("ascendance.gui.menu.input")
local tables = require("ascendance.gui.menu.tables")
local spec = require("ascendance.data.facility")
local facility = {}

local API = core.api {
    categories = { "app.GUI090001", "setupCategoryData(app.user_data.FacilityMenuManagerData.cData)" },
    layout = { "app.GUI090001", "setupLayout()" },
    position_all = { "app.GUI090001", "setupPositionAll()" },
    buttons = { "app.GUI090001", "setupButton()" },
    main_ctrl = { "app.GUI090001", "get__CtrlMain()" },
    sub_ctrl = { "app.GUI090001", "get__CtrlSub()" },
    cancel_sub = { "app.GUI090001", "callback_SubCancel(via.gui.Control, via.gui.SelectItem, System.UInt32)" },
    camps = { "app.GUI090303", "initList()" },
    camp_close = { "app.GUI090303", "onClose()" },
    page_rows = { "app.cGUIPageControlNumberSelection", "get_ItemNumOnPage()" },
    set_rows = { "app.cGUIPageControlNumberSelection", "set_ItemNumOnPage(System.Int32)" },
    resize = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "changeItemNumFluent(System.UInt32, System.Boolean)" },
    setup = { "app.GUI090001", "setupCategory(System.Int32)" },
    build_rows = { "app.GUI090001", "setupMenu(System.Collections.Generic.IReadOnlyList`1<app.user_data.FacilityMenuData.cBaseData>, System.Boolean, System.Int32)" },
    facility_tick = { "app.GUI090001", "guiVisibleUpdate()" },
    select = { "app.GUI090001", "callback_TabSelect(via.gui.Control, via.gui.SelectItem, System.UInt32, System.Int32)" },
    stored = { "app.GUI030214PartsSetListShortcut", "onOpenBefore()" },
    equipped = { "app.GUI030214PartsShortcut", "onOpenBefore()" },
    frame = { "app.GUI030214PartsFrame", "get__PanelItemAll()" },
    start_open = { "app.GUI030000", "onOpen()" },
    start_rows = { "app.GUI030000", "updateMainMenu(System.Int32)" },
    start_tick = { "app.GUI030000", "guiLateUpdate()" },
    start_select = { "app.GUI030000", "selectTab(System.Int32)" },
    start_change = { "app.GUI030000", "callbackSelectTab(via.gui.Control, via.gui.SelectItem, System.UInt32, System.Int32)" },
    name = { "app.GUI030000", "get__TextTabName()" },
    tabs = { "app.GUI030000", "get__SCGCategoryIcon()" },
    current = { "via.gui.ScrollGrid", "get_SelectedItem()" },
    text = { "via.gui.Text", "get_Message()" },
    set_text = { "via.gui.Text", "set_Message(System.String)" },
    rows = { "app.cGUIFacilityMenuCategory", "get_VisibleItems()" },
    menu = { "app.user_data.FacilityMenuData.cBaseData", "get_MenuId()" },
    children = { "app.cGUIFacilityMenuCategory", "get_VisibleSubItems()" },
    selected = { "via.gui.ScrollList", "get_SelectedItem()" },
    index = { "via.gui.SelectItem", "get_ListIndex()" },
    size = { "via.gui.View", "get_ScreenSize()" },
    move = { "via.gui.TransformObject", "set_Position(via.vec3)" },
    play = { "via.gui.Control", "set_PlayState(System.String)" },
    show = { "via.gui.PlayObject", "set_Visible(System.Boolean)" },
    items = { "via.gui.ItemsControl", "get_Items()" },
    pattern = { "via.gui.Control", "set_StatePattern(System.UInt32)" },
}

-- An empty submenu falls through to execute in GUI090001.callback_MainDecide.
local function prune(screen)
    local tabs = screen:get_field("_Categories")

    for i = tabs:call("get_Count") - 1, 0, -1 do
        local tab = tabs:call("get_Item", i)
        local rows = tab:call(API.rows)
        local children = tab:call(API.children)

        for j = rows:call("get_Count") - 1, 0, -1 do
            local id = rows:call("get_Item", j):call(API.menu)

            if spec.groups[id] then
                local sub = children:call("get_Item", j)

                if not sub or sub:call("get_Count") == 0 then
                    rows:call("RemoveAt", j)
                    children:call("RemoveAt", j)
                end
            end
        end

        if rows:call("get_Count") == 0 then
            tabs:call("RemoveAt", i)
        end
    end
end

local function align(view, label, selected, layout)
    local x = layout.x + layout.step * selected:call(API.index)
    local width = view:call(API.size).w
    local state = x < layout.left and "LEFT" or x > width - layout.right and "RIGHT" or "CENTER"
    label:call(API.move, Vector3f.new(x, layout.y or 0, 0))
    label:call(API.play, state)
end

local function start(screen, selected)
    local view = screen:get_field("_Root")
    local panel = core.find_control(view, "RootWindow/PNL_All/PNL_Group00/PNL_TabName")
    local label = core.find_control(panel, "txt_Menu")
    local title = screen:call(API.name)
    if not (label and title) then
        return
    end

    local grid = screen:call(API.tabs)
    selected = selected or (grid and grid:call(API.current))
    local text = title:call(API.text)
    local show = core.cfg.enabled and selected ~= nil and text ~= nil and text ~= ""
    if show then
        label:call(API.set_text, text)
        align(view, panel, selected, spec.start)
    end

    panel:call(API.show, show)
    title:call(API.show, not show)
end

local function position(screen, selected)
    local view = screen:get_field("_Root")
    local tab = core.find_control(view, "RootWindow/PNL_All/PNL_Tab00")
    local label = tab and tab:call(core.API.gui_child, "PNL_TabName")
    if not label then
        return
    end

    if not selected then
        local list = core.find_control(tab, "PNL_TabIcons/SCL_Tab00")
        selected = list and list:call(API.selected)
    end

    if selected then
        align(view, label, selected, spec.tab)
    end
end

local built

-- onOpen builds the visible categories separately from the data tables (0x3e72568).
local function reload(screen)
    local kind = screen:get_field("_CurrentMenu")
    if not kind or screen:get_field("_Closed") then
        return
    end

    local row = tables.facility(kind)
    if not row then
        built = tables.enabled()
        return
    end

    local sub = screen:call(API.sub_ctrl)
    if sub and sub:call(menu_input.API.enabled) then
        screen:call(API.cancel_sub, nil, nil, 0)
    else
        local main = screen:call(API.main_ctrl)
        if not (main and main:call(menu_input.API.enabled)) then
            return
        end
    end

    screen:call(API.categories, row)
    local categories = screen:get_field("_Categories")
    if categories:call("get_Count") == 0 then
        return
    end

    screen:call(API.layout)
    screen:call(API.position_all)
    screen:call(API.setup, 0)
    screen:call(API.build_rows, categories:call("get_Item", 0):call(API.rows), true, 0)
    screen:call(API.buttons)
    built = tables.enabled()
end

local function markers(kind, rebuild, tick, path, name)
    local enabled

    local function refresh(screen)
        local list = core.find_control(screen:get_field("_Root"), path)
        local items = list and list:call(API.items)
        if not items or items:get_size() == 0 then
            enabled = nil
            return
        end

        for i = 0, items:get_size() - 1 do
            local marker = core.find_control(items:get_element(i), name)
            if marker then
                marker:call(API.pattern, core.cfg.enabled and 0 or 1)
            end
        end

        enabled = core.cfg.enabled
    end

    menu_input.after(kind, rebuild, refresh)

    sdk.hook(sdk.find_type_definition(kind):get_method(tick), function(args)
        if tick == API.facility_tick and built ~= nil and built ~= tables.enabled() then
            core.guard("reload facility", reload, sdk.to_managed_object(args[2]))
        end

        if enabled ~= core.cfg.enabled then
            core.guard("submenu markers", refresh, sdk.to_managed_object(args[2]))
        end
    end)
end

local equipment = require("ascendance.facility.equip.slot")
local item_modes = require("ascendance.facility.item_modes")

local function camp_rows(screen, open)
    local page = screen:get_field("_PageCtrl")
    local input = screen:get_field("_CampListInputCtrl")
    if not (page and input) then
        return
    end

    -- callbackDecide and callbackSelect multiply the page index by the base game's constant.
    local n = sdk.find_type_definition("app.GUI090303"):get_field("MAX_ITEM_NUM_ON_PAGE"):get_data(nil)

    if open and core.cfg.enabled then
        local sites = screen:get_field("_CurrentViewCampDataList")
        if sites and sites:call("get_Count") <= spec.camp_rows then
            n = spec.camp_rows
        end
    end

    if n and n > 0 and page:call(API.page_rows) ~= n then
        input:call(API.resize, n, true)
        page:call(API.set_rows, n)
    end
end

-- Both preview grids bind 12 items in one row (0x60a3d99, 0x638fbbf).
local function preview(parts)
    local frames = parts:get_field("_Frames")
    if not frames or frames:get_size() ~= #spec.shortcut_frames then
        return
    end

    for i, offset in ipairs(spec.shortcut_frames) do
        local frame = frames:get_element(i - 1)
        local panel = frame and frame:call(API.frame)
        if panel then
            panel:call(API.move, Vector3f.new(offset[1], offset[2], 0))
        end
    end
end

function facility.install()
    tables.install()

    core.guard("outdoor equipment", function()
        require("ascendance.facility.box_equipment").install()
    end)

    markers("app.GUI090001", API.build_rows, API.facility_tick, "RootWindow/PNL_All/PNL_Group00/SCL_List00", "PNL_Hierarchy")
    markers("app.GUI030000", API.start_rows, API.start_tick, "RootWindow/PNL_All/PNL_Group01/SCL_list_Main", "PNL_hierarchy")

    for name, method in pairs({
        ["app.GUI030214PartsSetListShortcut"] = API.stored,
        ["app.GUI030214PartsShortcut"] = API.equipped,
    }) do

        sdk.hook(sdk.find_type_definition(name):get_method(method), function(args)
            thread.get_hook_storage().parts = sdk.to_managed_object(args[2])
        end, function(ret)

            core.guard("shortcut preview", preview, thread.get_hook_storage().parts)
            return ret
        end)
    end

    local camps = sdk.find_type_definition("app.GUI090303")

    for _, method in ipairs({ API.camps, API.camp_close }) do
        sdk.hook(camps:get_method(method), function(args)
            core.guard("camp list", camp_rows, sdk.to_managed_object(args[2]), method == API.camps)
        end)
    end

    local menu = sdk.find_type_definition("app.GUI030000")

    for _, method in ipairs({ API.start_open, API.start_select, API.start_change }) do
        sdk.hook(menu:get_method(method), function(args)
            local h = thread.get_hook_storage()
            h.screen = sdk.to_managed_object(args[2])

            if method == API.start_change then
                h.item = sdk.to_managed_object(args[4])
            end
        end, function(ret)

            local h = thread.get_hook_storage()
            core.guard("start menu", start, h.screen, h.item)
            return ret
        end)
    end

    local gui = sdk.find_type_definition("app.GUI090001")

    for _, method in ipairs({ API.categories, API.setup, API.select }) do
        sdk.hook(gui:get_method(method), function(args)
            if method == API.categories then
                built = tables.enabled()
            end

            if core.cfg.enabled then
                local h = thread.get_hook_storage()
                h.screen = sdk.to_managed_object(args[2])

                if method == API.select then
                    h.item = sdk.to_managed_object(args[4])
                end
            end
        end, function(ret)

            local h = thread.get_hook_storage()
            if h.screen then
                core.guard("facility menu", method == API.categories and prune or position, h.screen, h.item)
            end

            return ret
        end)
    end

    equipment.install()
    item_modes.install()
    require("ascendance.facility.radial").install()
end

return facility
