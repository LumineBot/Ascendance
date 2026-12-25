local core = require("ascendance.core")
local menu = require("ascendance.gui.menu.input")
local order = require("ascendance.facility.pouch_order")
local layout = require("ascendance.data.facility").pouch
local items = {}
local M = menu.API
local find = core.find_control

local API = core.api {
    screen = { "ace.GUIManagerBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "getGUI(app.GUIID.ID)" },
    inventory = { "app.GUI030201", "onOpen()" },
    manage = { "app.GUI030202", "onOpen()" },
    sets = { "app.GUI030203", "onOpen()" },
    supply = { "app.GUI030210", "onOpen()" },
    inventory_parts = { "app.GUI030201", "get__PouchParts()" },
    inventory_mode = { "app.GUI030201", "get_Mode()" },
    manage_parts = { "app.GUI030202", "get__PouchParts()" },
    manage_box = { "app.GUI030202", "get__PartsBox()" },
    manage_switch = { "app.GUI030202", "get__PartsSwitch()" },
    manage_state = { "app.GUI030202", "get_CurrentState()" },
    active = { "app.GUI030202", "get_ActiveItem()" },
    pouch_active = { "app.cGUIPartsPouch", "get_ActiveItem()" },
    last_target = { "app.cGUIPartsPouch", "get__ActiveItemOld()" },
    transfer = { "app.GUI030202", "execute(System.Int16)" },
    box_active = { "app.GUI030202", "setActiveItem(app.ItemDef.ID)" },
    box_id = { "app.GUIPartsItemBox", "getItemId(System.Int32)" },
    box_target = { "app.GUIPartsItemBox", "updateTarget()" },
    grid_item = { "via.gui.FluentScrollGrid", "get_SelectedItem()" },
    detail = { "app.cGUIPartsPouch", "updateItemDetail(via.gui.SelectItem, app.ItemDef.ID)" },
    color = { "app.cGUIPartsPouch", "setBaseColor(System.Boolean)" },
    target_item = { "app.cGUIPartsPouch", "updateTargetItem(app.ItemDef.ID, System.Boolean, System.Boolean, System.Boolean)" },
    insert_focus = { "app.cGUIPartsPouch", "setFocusDispTargetIdx(via.Int2)" },
    column_anim = { "app.cGUIPartsPouch", "getState(via.Int2)" },
    user = { "app.SaveDataManager", "getCurrentUserSaveData()" },
    user_items = { "app.savedata.cUserSaveParam", "get_Item()" },
    order_id = { "app.ItemUtil", "convertItemIdForActiveSkill(app.ItemDef.ID)" },
    item_order = { "app.savedata.cItemParam", "getItemOrder(app.ItemDef.ID)" },
    insert = { "app.cGUIPartsPouchMoveItem", "targetDispStart(System.Collections.Generic.List`1<System.Collections.Generic.List`1<app.savedata.cItemWork>>, app.ItemDef.ID)" },
    end_insert = { "app.cGUIPartsPouchMoveItem", "targetDispEnd()" },
    switch_state = { "app.cGUIActiveWindowSwitch", "setState(System.String, app.GUIFunc.TYPE, System.Guid)" },
    find_input = { "ace.GUIBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "findInputCtrl(via.gui.Control)" },
    sets_mode = { "app.GUI030203", "get_Mode()" },
    sets_parts = { "app.GUI030203", "get__PartsPouch()" },
    sets_saved = { "app.GUI030203", "get__PartsPouchMySet()" },
    sets_list = { "app.GUI030203", "get__PartsListMySet()" },
    sets_input = { "app.GUI030203PartsSetList", "get__CtrlList()" },
    tick = { "app.cGUIPartsPouch", "onVisibleUpdate()" },
    manage_tick = { "app.GUI030202", "guiVisibleUpdate()" },
    sets_tick = { "app.GUI030203", "guiVisibleUpdate()" },
    inventory_close = { "app.GUI030201", "onClose()" },
    manage_close = { "app.GUI030202", "onClose()" },
    sets_close = { "app.GUI030203", "onClose()" },
    supply_close = { "app.GUI030210", "onClose()" },
    pouch_open = { "app.cGUIPartsPouch", "onOpen()" },
    replaced = { "app.cGUIPartsPouch", "endReplace()" },
    opening = { "app.cGUIPartsPouch", "onOpenUpdate()" },
    close = { "app.cGUIPartsPouch", "onClose()" },
    move = { "via.gui.TransformObject", "set_Position(via.vec3)" },
    position = { "via.gui.TransformObject", "get_Position()" },
    anchor = { "via.gui.TransformObject", "get_ResAdjustAnchor()" },
    set_anchor = { "via.gui.TransformObject", "set_ResAdjustAnchor(via.gui.ResolutionAdjustAnchor)" },
    parent = { "via.gui.PlayObject", "get_Parent()" },
    rect_pos = { "via.gui.Rect", "get_GlobalPosition()" },
    object_pos = { "app.GUIUtilApp", "getObjectPositionByGlobalPositon(via.vec3)" },
    set_global = { "app.GUIUtilApp", "setGlobalPosition(via.vec3, via.gui.TransformObject)" },
    rotate = { "via.gui.TransformObject", "set_Rotation(via.vec3)" },
    rotation = { "via.gui.TransformObject", "get_Rotation()" },
    shown = { "via.gui.PlayObject", "get_Visible()" },
    hidden = { "via.gui.PlayObject", "get_ForceInvisible()" },
    hide = { "via.gui.PlayObject", "set_ForceInvisible(System.Boolean)" },
    caption = { "via.gui.Text", "set_Message(System.String)" },
    font = { "via.gui.Text", "get_FontSize()" },
    set_font = { "via.gui.Text", "set_FontSize(via.Size)" },
    scrollbar = { "app.cGUIPartsPouch", "get_ScrollBarMain()" },
    size = { "via.gui.Rect", "set_Size(via.Size)" },
    hit_size = { "via.gui.HitArea", "set_Size(via.Size)" },
    mask_size = { "via.gui.Scale9GridV2", "set_Size(via.Size)" },
    cursor_size = { "via.gui.Material", "set_Size(via.Size)" },
    region = { "via.gui.Text", "set_RegionSize(via.Size)" },
    tab_spacing = { "via.gui.ScrollList", "set_ItemOffset(via.vec3)" },
    buttons = { "via.gui.ItemsControl", "get_Items()" },
    panel = { "app.GUI030202PartsPouch", "set__PanelWindow(via.gui.Panel)" },
    box_panel = { "app.GUI030202PartsBox", "set__PanelWindow(via.gui.Panel)" },
    pouch = { "app.cGUIPartsPouch", "get__CtrlPouch()" },
    filter = { "app.cGUIPartsPouch", "get__FilteringParts()" },
    filter_input = { "app.cGUIFilteringSortPartsCtrl", "get_InputCtrl()" },
    filter_count = { "app.cGUIFilteringSortPartsCtrl", "get_Count()" },
    filter_mask = { "app.cGUIFilteringSortPartsCtrl", "get_ToggleFlag()" },
    filter_toggle = { "app.cGUIFilteringSortPartsCtrl", "switchToggleFlag(System.Boolean)" },
    input_priority = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "get_InputPriority()" },
    set_priority = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "set_InputPriority(System.Int32)" },
    set_enabled = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "setEnableCtrl(System.Boolean)" },
    model = { "app.cGUIPartsPouch", "get_ItemPouchDisp()" },
    saved = { "app.cGUI030203PartsPouchMySet", "get_ItemPouchDisp()" },
    empty_set = { "app.cGUI030203PartsPouchMySet", "get_DispButton()" },
    columns = { "app.cGUIPartsPouch", "getColumnNum()" },
    cursor = { "app.cGUIPartsPouch", "getCurrentItemId()" },
    follow = { "app.cGUIPartsPouch", "followCursor(app.ItemDef.ID)" },
    valid = { "app.cGUIPartsPouch", "setCursorValidGrid(via.Int2, via.Int2)" },
    init = { "app.cGUIPartsPouch", "initCursor()" },
    render = { "app.cGUIPartsPouch", "updateGridDispItems()" },
    refresh = { "app.cGUIPartsPouch", "updateDisp(System.Action)" },
    entry = { "app.cGUIPartsPouch", "updateDispItems(System.Int32, via.gui.SelectItem, System.Int32)" },
    select = { "app.cGUIPartsPouch", "callbackSelect(via.gui.Control, via.gui.SelectItem, System.UInt32, System.Int32)" },
    check = { "app.cGUIPartsPouch", "checkFixItemSetting()" },
    mask = { "app.cGUIPartsPouch", "setMask(System.Boolean)" },
    enable = { "app.cGUIPartsPouch", "setAllItemCanSelect()" },
    at = { "app.cGUIPartsPouch", "getItemId(via.Int2)" },
    submenu = { "app.GUI030201PartsPouch", "setupSubMenu(via.gui.SelectItem, System.Boolean)" },
    supply_menu = { "app.GUI030210PartsPouch", "setupSubMenu(via.gui.SelectItem, System.Boolean)" },
    sets_pick = { "app.cGUI030203PartsPouchMySet", "selectMoveItemNum(via.gui.SelectItem)" },
    other = { "app.cGUIPartsPouch", "callbackOther(ace.GUIDef.BUTTON_SLOT, via.gui.Control, via.gui.SelectItem, System.UInt32)" },
    execute = { "app.cGUIPartsPouch", "executeMoveItem(app.ItemDef.ID, app.savedata.cItemParam.MOVE_TYPE, via.Int2)" },
    active_item = { "app.cGUIPartsPouch", "set_ActiveItem(app.ItemDef.ID)" },
    from = { "app.cGUIPartsPouch", "set__FromIndex(via.Int2)" },
    target = { "app.cGUIPartsPouch", "set__TargetIndex(via.Int2)" },
    request = { "app.cGUIPartsPouch", "set__RequestCursorIndex(via.Int2)" },
    added = { "app.cGUIPartsPouch", "set__NewColumnIndex(System.Int32)" },
    deleted = { "app.cGUIPartsPouch", "set__DeleteColumnIndex(System.Int32)" },
    update_type = { "app.cGUIPartsPouch", "setUpdateType(app.cGUIPartsPouch.UPDATE_TYPE)" },
    refresh_pending = { "app.cGUIPartsPouch", "get_RequestUpdateDisp()" },
    filter_enable = { "app.cGUIPartsPouch", "setFilterInputEnable(System.Boolean)" },
    filtered = { "app.cGUIFilteringSortPartsCtrl", "get_ToggleFlag()" },
    show_all = { "app.cGUIFilteringSortPartsCtrl", "switchToggleFlag(System.Boolean)" },
    inventory_accept = { "app.GUI030201PartsPouch", "callbackDecide(via.gui.Control, via.gui.SelectItem, System.UInt32)" },
    inventory_back = { "app.GUI030201PartsPouch", "callbackCancel(via.gui.Control, via.gui.SelectItem, System.UInt32)" },
    manage_accept = { "app.GUI030202PartsPouch", "callbackDecide(via.gui.Control, via.gui.SelectItem, System.UInt32)" },
    manage_back = { "app.GUI030202PartsPouch", "callbackCancel(via.gui.Control, via.gui.SelectItem, System.UInt32)" },
    supply_back = { "app.GUI030210PartsPouch", "callbackCancelPouchDefault(via.gui.Control, via.gui.SelectItem, System.UInt32)" },
    sets_accept = { "app.cGUI030203PartsPouch", "callbackDecide(via.gui.Control, via.gui.SelectItem, System.UInt32)" },
    sets_back = { "app.cGUI030203PartsPouch", "callbackCancel(via.gui.Control, via.gui.SelectItem, System.UInt32)" },
    saved_accept = { "app.cGUI030203PartsPouchMySet", "callbackDecide(via.gui.Control, via.gui.SelectItem, System.UInt32)" },
    saved_back = { "app.cGUI030203PartsPouchMySet", "callbackCancel(via.gui.Control, via.gui.SelectItem, System.UInt32)" },
    replace = { "app.cGUIPartsPouch", "startReplace()" },
    replace_column = { "app.cGUIPartsPouch", "startReplaceColumn()" },
    mover = { "app.cGUIPartsPouch", "get__ItemMove()" },
    moving = { "app.cGUIPartsPouchMoveItem", "get_IsActive()" },
    move_mode = { "app.cGUIPartsPouchMoveItem", "get__Mode()" },
    work = { "app.cGUIItemPouch", "getItemWorkFromGridListIndex2D(via.Int2)" },
    empty = { "app.cGUIPartsPouch", "get__ParamCount_empty00()" },
    quantity = { "ace.cGUIParamFloat", "getValue()" },
    stacks = { "app.cGUIItemPouch", "get_DispList()" },
    copy = { "app.cGUIItemPouch", "get_PouchItemCopy()" },
    copy_id = { "app.cGUIItemPouch", "getItemInPouchCopy(System.Int32)" },
    selected = { "via.gui.FluentScrollGrid", "get_SelectedIndex1D()" },
    choose = { "via.gui.FluentScrollGrid", "set_SelectedIndex1D(System.UInt32)" },
    grid = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "get_FlsGrid()" },
    size_grid = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "changeItemNumFluentBase(via.gui.FluentScrollGrid, via.Uint2, System.Boolean)" },
    resize = { "ace.cGUIInputCtrl_FluentScrollGrid`2<app.GUIID.ID,app.GUIFunc.TYPE>", "changeItemNumFluent(via.Uint2, System.Boolean)" },
    lock = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "setOtherSlotDisable(ace.GUIDef.BUTTON_SLOT, System.Boolean)" },
    size_box = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "changeItemNumBase(via.gui.ScrollGrid, via.Uint2, via.Uint2, System.Boolean)" },
    box_input = { "app.GUIPartsItemBox", "get__CtrlBox()" },
    page = { "app.GUIPartsItemBox", "get__PageControl()" },
    list = { "app.GUIPartsItemBox", "get__ItemList()" },
    cells = { "app.GUIPartsItemBox", "set__BoxItemParts(app.cGUIItemGridParts[])" },
    prepare = { "app.GUIPartsItemBox", "onOpenBefore()" },
    page_size = { "app.cGUIPageControlNumberSelection", "set_ItemNumOnPage(System.Int32)" },
    first = { "app.cGUIPageControlNumberSelection", "getCurrentPageStartIndex()" },
    offset = { "app.cGUIPageControlNumberSelection", "getCurrentCursorIndexInPage()" },
    pages = { "app.cGUIPageControlNumberSelection", "init(System.Int32, System.Int32)" },
    page_draw = { "app.cGUIPageControlNumberSelection", "updateDisp()" },
    page_cursor = { "app.cGUIPageControlNumberSelection", "initCursorInPage(System.Int32)" },
}

local SWAP = core.enum("app.GUIFunc.TYPE", "AUTO_CRAFT_SWITCH")
local DECIDE = core.enum("app.GUIFunc.TYPE", "DECIDE")
local MASK = core.enum("app.GUIFunc.TYPE", "ITEMBOX_MASK")
local FILTER = core.enum("app.GUIFunc.TYPE", "LIST_TRIGGER_L1")
local VERTICAL = core.enum("app.GUIFunc.TYPE", "ITEMBOX_SWITCH")
local HORIZONTAL = core.enum("app.GUIFunc.TYPE", "ITEMBOX_SWITCH_LR")
local KEYBOARD = core.enum("ace.GUIDef.INPUT_DEVICE", "KEYBOARD")
local MOUSE = core.enum("ace.GUIDef.INPUT_DEVICE", "MOUSE")
local VIEW = core.enum("app.GUI030201.MODE", "VIEW")
local LEFT_TOP = core.enum("via.gui.ResolutionAdjustAnchor", "LeftTop")
local CENTER = core.enum("via.gui.ResolutionAdjustAnchor", "CenterCenter")
local SETS = core.enum("app.GUI030203.MODE", "DEFAULT")
local IDLE = core.enum("app.cGUIPartsPouchMoveItem.MODE", "NONE")
local POUCH = core.enum("app.GUI030202.State", "DefaultPouch")
local BOX = core.enum("app.GUI030202.State", "DefaultBox")
local NONE = core.enum("app.ItemDef.ID", "NONE")
local MAX = core.enum("app.ItemDef.ID", "MAX")
local NO_UPDATE = core.enum("app.cGUIPartsPouch.UPDATE_TYPE", "NONE")
local INSERT = core.enum("app.savedata.cItemParam.MOVE_TYPE", "HORIZONTAL")
local SPLIT = core.enum("app.savedata.cItemParam.MOVE_TYPE", "VERTICAL")
local CAPACITY = layout.cols * layout.rows
local SKIP = sdk.PreHookResult.SKIP_ORIGINAL
local screens, parts, inputs, movers = {}, {}, {}, {}
local switches, closing_roots = {}, {}
local reading = {}

local screen_ids = {
    inventory = core.enum("app.GUIID.ID", "UI030201"),
    manage = core.enum("app.GUIID.ID", "UI030202"),
    supply = core.enum("app.GUIID.ID", "UI030210"),
}

local vec, dims, extent = menu.vec, menu.dims, menu.extent

local function mark(ui, node, point, angle)
    if not node then
        return
    end

    local cache = angle and ui.rotations or ui.positions
    local key = node:get_address()
    local saved = cache[key]
    local setter = angle and API.rotate or API.move

    if ui.compact then
        if not saved then
            cache[key] = node:call(angle and API.rotation or API.position)
        end

        node:call(setter, vec(point))
    elseif saved then
        node:call(setter, saved)
        cache[key] = nil
    end
end

local function caption(from, target)
    local value = from and from:call(M.text)
    if value and target and value ~= target:call(M.text) then
        target:call(API.caption, value)
    end
end

local function mask(ui, node)
    local id = node:get_address()

    if ui.compact then
        if ui.hidden[id] == nil then
            ui.hidden[id] = node:call(API.hidden)
        end

        node:call(API.hide, true)
    elseif ui.hidden[id] ~= nil then
        node:call(API.hide, ui.hidden[id])
        ui.hidden[id] = nil
    end
end

local function window_layout(ui, original, compact)
    mask(ui, original)
    compact:call(M.visible, ui.compact)

    if ui.compact then
        local title = find(original, "txt_index")
        local copy = find(compact, "txt_index")
        if title and copy then
            caption(title, copy)
            copy:call(API.set_font, title:call(API.font))
        end
    end
end

local function resize_box(ui)
    local tall = ui.compact
    local spec = tall and layout.manage.tall or layout.manage.wide
    local bg = ui.box_bg
    local tab = ui.tabs
    local box = ui.box
    local page = box:call(API.page)
    local list = box:call(API.list)
    local count = list:call("get_Count")
    local index = page:call(API.first) + math.max(page:call(API.offset), 0)
    index = math.max(0, math.min(count - 1, index))

    local window = find(bg, "PNL_ref_window03")
    local grid_window = find(bg, "PNL_GridWindow")
    window_layout(ui, window, grid_window)
    box:call(API.box_panel, tall and grid_window or window)
    find(bg, "PNL_ref_Page00"):call(API.move, vec(spec.page))
    mask(ui, find(tab, "PNL_ref_TabBg"))
    find(tab, "PNL_GridTabBg"):call(M.visible, tall)
    find(tab, "PNL_ref_Key_S00_setArrowR"):call(API.move, vec(spec.right))
    local strip = find(tab, "SCL_List00")
    strip:call(API.move, vec(spec.tabs))
    strip:call(API.tab_spacing, vec(spec.spacing))

    local head = find(bg, "PNL_ref_Heading00/PNL_Heading")
    extent(find(head, "PNL_Text/txt_HeadingText"), API.region, spec.title)
    extent(find(head, "PNL_BG/s9g_ShapeMask"), API.mask_size, spec.mask)
    extent(find(head, "PNL_BG/tex_Pattern"), API.size, spec.pattern)
    local buttons = strip:call(API.buttons)
    for i = 0, buttons:get_size() - 1 do
        local item = buttons:get_element(i)
        extent(find(item, "hit_area"), API.hit_size, spec.hit)
        extent(find(item, "mat_cursor_Top00"), API.cursor_size, spec.cursor)
        extent(find(item, "PNL_FrameType/s9g_Frame"), API.mask_size, spec.frame)
    end

    -- GUIPartsItemBox.onOpenBefore binds one grid part per cell.
    local total = spec.cols * spec.rows
    local cells = core.new_array("app.cGUIItemGridParts", total):add_ref()
    local size = dims(spec.cols, spec.rows)
    ui.box_input:call(API.size_box, ui.box_grid, size, size, true)
    local actual = ui.box_grid:call(API.buttons)
    if not actual or actual:get_size() < total then
        cells:release()
        error("Item Box grid size")
    end

    box:call(API.cells, cells)
    cells:release()
    box:call(API.prepare)
    page:call(API.page_size, total)
    page:call(API.pages, count, index)
    page:call(API.page_draw)
    page:call(API.page_cursor, index % total)
    ui.box_input:call(M.bind, 0, tall and HORIZONTAL or VERTICAL)
end

local gui_util = sdk.find_type_definition("app.GUIUtilApp")

-- GUI030212 supplies separate pouch and detail rectangles for View Loadouts (beta 0xbfc0e96).
local function loadout_preview(ui, rect)
    local parent = rect:call(API.parent)
    local grid = find(parent, "rect_pos_itemPauch_Grid")
    local target = find(parent, "rect_pos_itemDetail02")
    local detail = ui.screen:get_field("_PanelItemDetail")
    if not (grid and target and detail) then
        return
    end

    local pos = gui_util:get_method(API.object_pos):call(nil, grid:call(API.rect_pos))

    return {
        pouch = { pos.x, pos.y, pos.z },
        target = target:call(API.rect_pos),
        detail = detail,
        stack = detail:call(API.position),
    }
end

local function update_layout(ui)
    local spec = layout[ui.kind]
    local group = ui.root

    if ui.preview then
        local preview = ui.preview

        if ui.compact then
            gui_util:get_method(API.set_global):call(nil, preview.target, preview.detail)
        else
            preview.detail:call(API.move, preview.stack)
        end
    elseif ui.kind == "inventory" then
        local detail = find(group, "PNL_Group10/PNL_ItemDetail")
        mark(ui, find(detail, "PNL_ref_ItemDetail"), spec.detail)
        mark(ui, find(detail, "PNL_ref_ItemDetail_01"), spec.second)
        mark(ui, find(detail, "PNL_Arrow"), spec.arrow)
    elseif ui.kind == "sets" then
        local current = find(group, "PNL_Group01")
        local arrow = find(current, "PNL_arrow")
        mark(ui, find(group, "PNL_Group00/PNL_pouch/PNL_ref_highlight00"), spec.register)
        mark(ui, current, spec.parent)
        mark(ui, arrow, spec.arrow)
        mark(ui, arrow, spec.angle, true)
    else
        local manage = ui.kind == "manage"
        local switch = find(group, manage and "PNL_Group05" or "PNL_Group03")
        local icons = find(switch, "PNL_ref_ActiveWindowSwitch/PNL_ActiveWinSwitch/PNL_icon_BP")
        mark(ui, find(group, "PNL_Group00"), spec.box)
        mark(ui, find(group, manage and "PNL_Group03" or "PNL_Group02"), spec.detail)
        mark(ui, switch, spec.switch)
        mark(ui, find(icons, "PNL_arr_box"), { 0, 0, spec.box_rotation or spec.rotation }, true)
        mark(ui, find(icons, "PNL_arr_pouch"), { 0, 0, spec.rotation }, true)

        if manage then
            resize_box(ui)
        elseif ui.switch_input then
            ui.switch_input:call(M.bind, 0, ui.compact and HORIZONTAL or VERTICAL)
        end
    end
end

local function header(p)
    local ui = p.ui
    local on = ui.compact
    local spec = ui.preview or layout[ui.kind]

    if ui.kind == "inventory" then
        p.panel:call(API.set_anchor, on and (ui.preview and LEFT_TOP or CENTER) or ui.anchor)
    end

    mark(ui, p.panel, p.saved and layout.sets.saved or spec.pouch)
    mark(ui, p.frame, layout.grid)
    mark(ui, p.filter, layout.filter)
    mark(ui, p.button, layout.button)
    window_layout(ui, p.window, p.grid_window)
    p.grid_count:call(M.visible, on and p.count:call(API.shown))
    mark(ui, p.count, p.count_pos)
    mark(ui, p.quantity, p.quantity_pos)
    mask(ui, p.label)
    mask(ui, p.count_bg)
    mask(ui, p.scrollbar)
    p.empty:call(M.visible, on)

    for _, control in ipairs(p.extras) do
        mask(ui, control)
    end

    if ui.kind == "manage" then
        p.owner:call(API.panel, on and p.grid_window or p.window)
        p.input:call(M.bind, 0, on and HORIZONTAL or VERTICAL)
    end

    find(p.button, "PNL_ListModeChange_GridExpand"):call(M.play, on and "DEFAULT" or "SELECT")
    find(p.button, "PNL_ListModeChange_Grid"):call(M.play, on and "SELECT" or "DEFAULT")
end


local function source(p)
    local model = p.owner:call(p.saved and API.saved or API.model)
    local copy = model and model:call(API.copy)
    local stacks = model and model:call(API.stacks)
    if copy and stacks then
        return model, copy, stacks
    end
end

-- The beta's box view indexes the display copy (0x63b2db4).
local function project(p)
    local model, copy, stacks = source(p)
    local entries, lookup, grouped = {}, {}, {}

    if not model then
        return false
    end

    p.columns = stacks:call("get_Count")
    for i = 0, p.columns - 1 do
        local stack = { x = p.columns - i - 1 }
        local group = stacks:call("get_Item", i)
        local count = group:call("get_Count")
        for j = 0, count - 1 do
            local work = group:call("get_Item", j)
            if work then
                local state = order.marker(j == 0, j == count - 1)
                local entry = { work = work, state = state, stack = stack, row = j + 1 }
                stack[j + 1] = entry
                grouped[work:get_address()] = entry
            end
        end
    end

    for i = 0, copy:get_size() - 1 do
        local work = copy:get_element(i)
        local id = work and model:call(API.copy_id, i)
        if id and id > NONE and id < MAX then
            lookup[id] = #entries
            local entry = grouped[work:get_address()] or { work = work }
            entry.id = id
            entries[#entries + 1] = entry
        end
    end

    p.model, p.entries, p.lookup = model, entries, lookup
    return #entries <= CAPACITY
end

-- copyNormalPouch's comparator (0x763ece0) reads existing order entries.
local order_id = sdk.find_type_definition("app.ItemUtil"):get_method(API.order_id)

local function item_order(data, id)
    local pair = data:call(API.item_order, order_id:call(nil, id))
    return pair:read_dword(0), pair:read_dword(4)
end

local function box_selection(ui)
    local slot = ui.box:call(API.page):call(API.offset)
    if slot >= 0 then
        return ui.box:call(API.box_id, slot)
    end
end

-- getTargetItemIndex1D and targetDispStart (beta 0x6a4deb0, 0xb3bddc0).
local function insertion(p)
    local id = p.insert_id
    if not id or id <= NONE or id >= MAX then
        return
    end

    local ui = p.ui
    if ui.kind == "manage" and (ui.screen:call(API.manage_state) ~= BOX or box_selection(ui) ~= id) then
        return
    end

    local amount = p.owner:call(API.empty)
    if not amount or amount:call(API.quantity) <= 0 or p.lookup[id] or #p.entries == 0 then
        return
    end

    local saves = sdk.get_managed_singleton("app.SaveDataManager")
    local user = saves and saves:call(API.user)
    local data = user and user:call(API.user_items)
    if not data then
        return
    end

    local x, y = item_order(data, id)

    for i, entry in ipairs(p.entries) do
        local a, b = item_order(data, entry.id)
        if x < a or x == a and y < b then
            return i, i % layout.cols == 0 and "NEXT" or "PREV"
        end
    end

    return #p.entries, "NEXT"
end

local function show_insert(p)
    local i, state = insertion(p)
    if p.insert_at == i and p.insert_state == state then
        return
    end

    local node = p.insert

    if i then
        node:call(API.move, p.markers[i].mark:call(API.position))
        node:call(M.play, state)
    end

    node:call(API.hide, i == nil)
    node:call(M.visible, i ~= nil)
    p.insert_at, p.insert_state = i, state
end

local function markers(p)
    local amount = p.owner:call(API.empty)
    local count = amount and amount:call(API.quantity) or 0

    for i = 1, CAPACITY do
        local entry = p.entries[i]
        local state = p.drag and p.drag.plan.states[i] or entry and entry.state or "HIDDEN"
        local cell = p.markers[i]
        if not cell then
            cell = { mark = find(p.empty, "PNL_Grouping" .. (i - 1)), slot = find(p.empty, "tex_empty" .. (i - 1)) }
            p.markers[i] = cell
        end

        if cell.state ~= state then
            cell.state = state
            cell.mark:call(M.play, state)
            cell.mark:call(API.hide, state == "HIDDEN")
            cell.mark:call(M.visible, state ~= "HIDDEN")
        end

        local empty = i > #p.entries and i <= #p.entries + count
        if cell.empty ~= empty then
            cell.empty = empty
            cell.slot:call(API.hide, not empty)
            cell.slot:call(M.visible, empty)
        end
    end

    show_insert(p)
end

local function focus(p, id, index)
    local last = math.max(#p.entries - 1, 0)
    local at = p.lookup[id] or index or p.grid:call(API.selected)
    p.grid:call(API.choose, math.max(0, math.min(at, last)))
end

local function int2(x, y)
    local v = ValueType.new(sdk.find_type_definition("via.Int2"))
    v:write_dword(0, x & 0xffffffff)
    v:write_dword(4, y & 0xffffffff)
    return v
end

local function preview(p)
    local drag = p.drag
    local at = p.grid:call(API.selected) + 1
    if at == drag.at then
        return
    end

    if at < 1 or at > #drag.original then
        p.grid:call(API.choose, (drag.at or drag.source) - 1)
        return
    end

    drag.at = at
    p.entries, drag.plan = order.preview(drag.original, drag.source, at, layout.stack_rows)
    p.owner:call(API.render)
end

local function begin_move(p)
    local source = p.grid:call(API.selected) + 1
    local entry = p.entries[source]
    if p.drag or p.pending or not entry or not entry.stack then
        return
    end

    local ctrl = p.owner:call(API.filter)
    if ctrl and ctrl:call(API.filtered) then
        p.pending = { id = entry.id, start = true }
        ctrl:call(API.show_all, false)
        return
    end

    local drag = { source = source, original = p.entries, input = {} }
    p.drag = drag

    -- Supply has Decide only on the separate stack mover (0x5681040, 0x7f1885a).
    if p.ui.kind == "supply" then
        drag.decide_slot = 5
        p.input:call(M.bind, drag.decide_slot, DECIDE)
    end

    for _, slot in ipairs({ 0, 3, 4, 5 }) do
        drag.input[slot] = p.input:call(M.disabled, slot)
        p.input:call(API.lock, slot, slot ~= drag.decide_slot)
    end

    if p.filter_input and p.filter_input:call(M.enabled) then
        drag.filter = true
        p.owner:call(API.filter_enable, false)
    end

    preview(p)
end

local function release_move(p)
    local drag = p.drag
    p.drag = nil
    p.entries = drag.original

    if drag.decide_slot then
        p.input:call(M.unbind, drag.decide_slot)
    end

    for slot, state in pairs(drag.input) do
        p.input:call(API.lock, slot, state)
    end

    if drag.filter then
        p.owner:call(API.filter_enable, true)
    end
end

-- Only the menu's confirm callback issues a move. The grid owns the cursor and animation.
local function confirm(p, drag, item)
    local plan = drag.plan

    local function place(value, after, kind)
        local x = after and after.stack.x or p.columns
        local y = kind == INSERT and layout.stack_rows - after.row or layout.stack_rows - 1
        p.owner:call(API.active_item, value.id)
        p.owner:call(API.execute, after and after.id or NONE, kind, int2(x, y))
    end

    if plan.overflow then
        place(plan.overflow, plan.overflow.stack[1], SPLIT)
    end

    place(item, plan.previous, plan.join and INSERT or SPLIT)
    local invalid = int2(-1, -1)
    p.owner:call(API.from, invalid)
    p.owner:call(API.target, invalid)
    p.owner:call(API.request, invalid)
    p.owner:call(API.added, -1)
    p.owner:call(API.deleted, -1)
    p.owner:call(API.update_type, NO_UPDATE)
    p.pending = { id = item.id }
end

local function finish_move(p, accept)
    local drag = p.drag

    if accept then
        preview(p)
    end

    release_move(p)
    local item = drag.original[drag.source]

    if accept and drag.at and drag.at ~= drag.source and core.cfg.enabled and not p.owner:call(API.refresh_pending) then
        confirm(p, drag, item)
    else
        focus(p, item.id, drag.source - 1)
        p.owner:call(API.render)
    end
end

local function move_tick(p)
    if p.pending and not p.owner:call(API.refresh_pending) then
        local pending = p.pending
        p.pending = nil
        p.owner:call(API.render)
        focus(p, pending.id)

        if pending.start and p.lookup[pending.id] and p.input:call(M.enabled) then
            begin_move(p)
        end
    end

    if p.drag then
        if p.owner:call(API.refresh_pending) or not p.input:call(M.enabled) then
            finish_move(p, false)
        elseif p.drag.decided then
            finish_move(p, true)
        else
            preview(p)
        end
    end
end

local function arrange(p, id)
    local compact = p.ui.compact
    header(p)

    -- callbackSelect gives both pickup slots the same disabled state (0x6011ee4, 0x6011ef9).
    p.input:call(API.lock, 2, compact or p.input:call(M.disabled, 1))

    if p.waiting then
        return
    end

    local cols = compact and layout.cols or p.owner:call(API.columns)
    local rows = compact and layout.rows or layout.stack_rows

    if cols > 0 then
        p.input:call(API.size_grid, p.grid, dims(cols, rows), false)
        p.owner:call(API.render)

        if compact then
            focus(p, id, 0)
        elseif id and id > NONE and id < MAX then
            p.owner:call(API.follow, id)
        else
            p.owner:call(API.init)
        end
    end
end

local function bind_pouch(p, ready)
    parts[p.owner:get_address()] = ready and p or nil
    inputs[p.input:get_address()] = ready and p or nil

    if p.mover then
        movers[p.mover:get_address()] = ready and p or nil
    end

    p.waiting = not ready
end

local function switch(ui, compact)
    if ui.compact == compact then
        return true
    end

    local ids = {}

    for i, p in ipairs(ui.pouches) do
        if compact then
            if project(p) then
                ids[i] = p.owner:call(API.cursor)
            elseif p.saved then
                bind_pouch(p, false)
            else
                return false
            end
        elseif not p.waiting then
            local entry = p.entries[p.grid:call(API.selected) + 1]
            ids[i] = entry and entry.id
        end
    end

    ui.compact = compact
    ui.device = nil
    ui.side = nil
    update_layout(ui)

    for i, p in ipairs(ui.pouches) do
        p.insert_id = nil
        show_insert(p)

        if compact and p.mover then
            p.owner:set_field("_RequestDispStartApplyIndex", false)
            p.mover:set_field("_IsRequestOnVisible", false)
            p.mover:call(API.end_insert)
        end

        if not (compact and p.waiting) then
            arrange(p, ids[i])
        end

        if not compact and p.waiting then
            bind_pouch(p, true)
        end
    end

    if not compact and not ui.closing and ui.kind == "manage" and ui.screen:call(API.manage_state) == BOX then
        local id = box_selection(ui)
        if id then
            ui.pouches[1].owner:call(API.target_item, id, true, false, false)
        end
    end

    return true
end

local function change(ui, compact)
    local ok, result = pcall(switch, ui, compact)
    if ok and result then
        return true
    end

    ui.failed = true

    if not ok then
        core.fail("item layout", result)
    end

    if ui.compact then
        core.guard("restore pouch", switch, ui, false)
    end

    return false
end

local function move(p, slot)
    local count = #p.entries
    if count == 0 then
        return
    end

    local cols = layout.cols
    local here = math.min(p.grid:call(API.selected), count - 1)
    local row, col = here // cols, here % cols

    if slot < 8 then
        local width = math.min(cols, count - row * cols)
        col = (col + (slot == 6 and -1 or 1)) % width
    else
        local height = 1 + (count - 1 - col) // cols
        row = (row + (slot == 8 and -1 or 1)) % height
    end

    p.grid:call(API.choose, row * cols + col)
end

local function bind_filter(p, manager, device, key)
    if p.filter_input then
        -- callbackOther checks the function in the button slot against _Type (0x7294b85).
        p.filter_ctrl:set_field("_Type", key)
        p.filter_input:call(M.bind, 0, key)
        menu.key_icon(manager, device, p.filter_key, key)
    end
end

-- Both filters follow list focus and share a mask (beta 0x8475e05, 0x7259150, 0x8476140).
local function loadout_filters(ui)
    local list = ui.list
    local mask = ui.mask

    for _, p in ipairs(ui.pouches) do
        local ctrl = p.filter_input
        local focused = p.input:call(M.enabled)
        local priority = (focused and p.input or list):call(API.input_priority)
        if p.priority ~= priority then
            p.priority = priority
            ctrl:call(API.set_priority, priority)
            ui.device = nil
        end

        local empty = p.saved and (p.waiting or p.owner:call(API.empty_set) or not p.owner:call(API.saved))
        if empty then
            if ctrl:call(M.enabled) then
                ctrl:call(API.set_enabled, false)
            end

            p.last_mask = nil
        else
            if not focused and list:call(M.enabled) and not ctrl:call(M.enabled) then
                ctrl:call(API.set_enabled, true)
            end

            local value = p.filter_ctrl:call(API.filter_mask)
            if p.last_mask ~= nil and value ~= p.last_mask then
                mask = value
            end

            p.last_mask = value
        end
    end

    for _, p in ipairs(ui.pouches) do
        local filter = p.filter_ctrl
        if p.last_mask ~= nil and p.last_mask ~= mask and filter:call(API.filter_count) == 2 then
            filter:call(API.filter_toggle, mask)
            p.last_mask = mask
        end
    end

    ui.mask = mask
end

local function key_icons(ui)
    local manager = sdk.get_managed_singleton("app.GUIManager")
    local device = manager:call(M.device)
    if ui.device == device then
        return
    end

    local filter = (device == KEYBOARD or device == MOUSE) and MASK or FILTER

    for _, p in ipairs(ui.pouches) do
        bind_filter(p, manager, device, filter)
        menu.key_icon(manager, device, p.key, SWAP)
    end

    if ui.switch_key then
        menu.key_icon(manager, device, ui.switch_key, ui.compact and HORIZONTAL or VERTICAL)
    end

    ui.device = device
end

local function cleanup(ui)
    screens[ui.screen:get_address()] = nil

    if ui.switch then
        switches[ui.switch:get_address()] = nil
    end

    for _, p in ipairs(ui.pouches) do
        bind_pouch(p, false)
    end
end

local function unmask_open(ui)
    if ui.loading then
        ui.root:call(API.hide, false)
        ui.loading = nil
    end
end

local function reset(ui)
    for _, p in ipairs(ui.pouches) do
        if p.drag then
            release_move(p)
        end

        p.pending = nil
    end

    switch(ui, false)
    local manager = sdk.get_managed_singleton("app.GUIManager")
    local device = manager:call(M.device)

    if ui.switch_key then
        menu.key_icon(manager, device, ui.switch_key, VERTICAL)
    end

    for _, p in ipairs(ui.pouches) do
        p.button:call(M.visible, false)

        if p.priority ~= nil then
            p.filter_input:call(API.set_priority, p.original_priority)

            if not p.input:call(M.enabled) then
                p.filter_input:call(API.set_enabled, false)
            end
        end

        bind_filter(p, manager, device, MASK)
    end
end

local function close(ui, leaving)
    if ui and not ui.closing then
        ui.closing = true

        if leaving and ui.kind ~= "sets" and (ui.loading or ui.compact and not ui.root:call(API.hidden)) then
            closing_roots[ui.kind] = ui.root:get_address()
            ui.root:call(API.hide, true)
        else
            unmask_open(ui)
        end

        core.guard("close item layout", reset, ui)
        cleanup(ui)
    end
end

local function reset_screens()
    for _, ui in pairs(screens) do
        core.guard("reset item layout", close, ui)
    end

    if not next(closing_roots) then
        return
    end

    -- A closed screen can reuse the masked root on its next open.
    local manager = sdk.get_managed_singleton("app.GUIManager")

    for kind, address in pairs(closing_roots) do
        local screen = manager and manager:call(API.screen, screen_ids[kind])
        local root = screen and find(screen:get_field("_Root"), "RootWindow/PNL_All")
        if root and root:get_address() == address then
            root:call(API.hide, false)
        end
    end
end

local function pouch(ui, path, owner, saved)
    local panel = find(ui.root, path)
    local dark = find(panel, "PNL_Blackout")
    local frame = find(panel, "PNL_Grid")
    local button = find(dark, "PNL_ref_ListModeChange")
    local input = owner and owner:call(API.pouch)
    local grid = input and input:call(API.grid)
    if not (grid and button and frame and find(panel, "PNL_Grid_Empty/tex_empty0")) then
        return false
    end

    local filter = find(dark, "PNL_ref_filtering")
    local ctrl = owner:call(API.filter)

    local p = {
        ui = ui,
        panel = panel,
        owner = owner,
        saved = saved,
        input = input,
        frame = frame,
        grid = grid,
        button = button,
        hit = find(button, "hit_area"),
        key = find(button, "PNL_ref_Key_S00"),
        filter = filter,
        filter_key = find(filter, "PNL_filtering/PNL_ref_Key_S00"),
        filter_ctrl = ctrl,
        filter_input = ctrl and ctrl:call(API.filter_input),
        scrollbar = owner:call(API.scrollbar) or find(frame, "FSG_List00/FSB_ref_horizontal"),
        window = find(dark, "PNL_ref_window06"),
        grid_window = find(dark, "PNL_GridWindow"),
        count = find(dark, "PNL_num"),
        grid_count = find(dark, "PNL_GridCount"),
        empty = find(panel, "PNL_Grid_Empty"),
        insert = find(frame, "PNL_Insert"),
        insert_at = false,
        mover = owner:call(API.mover),
        markers = {},
        extras = {},
    }

    if not (p.insert and p.hit and p.grid_count and p.grid_window and p.window and p.count and p.scrollbar) then
        return false
    end

    p.label = find(p.count, "txt_setNum")
    p.grid_label = find(p.grid_count, "txt_setNum")

    if saved then
        p.title = find(p.window, "txt_index")
        p.grid_title = find(p.grid_window, "txt_index")
    end

    p.count_bg = find(p.count, "PNL_Bg1")
    p.quantity = find(p.count, "PNL_ref_RTLS1_00")
    local count = p.grid_count:call(API.position)
    local quantity = find(p.grid_count, "PNL_ref_RTLS1_00"):call(API.position)
    p.count_pos = { count.x, count.y, count.z }
    p.quantity_pos = { quantity.x, quantity.y, quantity.z }

    for i = 0, layout.stack_rows - 1 do
        p.extras[#p.extras + 1] = find(frame, "s9g_GridBg0" .. i)
    end

    for _, name in ipairs({ "FSG_List00/PNL_empty", "FSG_List01" }) do
        p.extras[#p.extras + 1] = find(frame, name)
    end

    ui.pouches[#ui.pouches + 1] = p
    ui.controllers[#ui.controllers + 1] = input
    return true
end

local function prepare(screen, kind)
    close(screens[screen:get_address()])

    if kind == "sets" then
        return
    end

    local root = find(screen:get_field("_Root"), "RootWindow/PNL_All")
    if not root then
        return
    end

    local held = closing_roots[kind] == root:get_address()
    closing_roots[kind] = nil

    if core.cfg.enabled and core.cfg.item_grid ~= false and (held or not root:call(API.hidden)) then
        root:call(API.hide, true)
        return root
    elseif held then
        root:call(API.hide, false)
    end
end

local function open(screen, kind)
    if not core.cfg.enabled or kind == "sets" and screen:call(API.sets_mode) ~= SETS then
        return
    end

    local root = find(screen:get_field("_Root"), "RootWindow/PNL_All")

    local ui = {
        kind = kind,
        screen = screen,
        root = root,
        controllers = {},
        pouches = {},
        positions = {},
        rotations = {},
        hidden = {},
        compact = false,
        initial = true,
    }

    if kind == "inventory" then
        if not pouch(ui, "PNL_Group00", screen:call(API.inventory_parts)) then
            return
        end

        ui.anchor = ui.pouches[1].panel:call(API.anchor)
        local rect = screen:get_field("_PosRect")
        if rect then
            ui.preview = loadout_preview(ui, rect)
            if not ui.preview then
                return
            end
        end
    elseif kind == "sets" then
        local list = screen:call(API.sets_list)
        if not list or not pouch(ui, "PNL_Group01/PNL_Group00", screen:call(API.sets_parts))
            or not pouch(ui, "PNL_Group00/PNL_pouch/PNL_Group00", screen:call(API.sets_saved), true) then
            return
        end

        ui.list = list:call(API.sets_input)

        for _, p in ipairs(ui.pouches) do
            if not ui.list or not p.filter_input then
                return
            end

            p.original_priority = p.filter_input:call(API.input_priority)
        end

        ui.mask = ui.pouches[1].filter_ctrl:call(API.filter_mask)
        ui.controllers[#ui.controllers + 1] = ui.list
    else
        if kind == "manage" then
            if not pouch(ui, "PNL_Group04", screen:call(API.manage_parts)) then
                return
            end

            ui.box = screen:call(API.manage_box)
            ui.box_bg = find(root, "PNL_Group00/PNL_Blackout/PNL_BG")
            ui.tabs = find(root, "PNL_Group00/PNL_Blackout/PNL_Tab00")
            ui.box_grid = find(root, "PNL_Group00/SCG_icon00")
            ui.switch = screen:call(API.manage_switch)

            if not (ui.box_grid and ui.tabs and ui.box_bg and find(ui.box_bg, "PNL_GridWindow")) then
                return
            end
        else
            if not pouch(ui, "PNL_Group01", screen:get_field("_PartsPouch")) then
                return
            end

            ui.box = screen:get_field("_PartsBox")
            ui.switch = screen:get_field("_PartsSwitch")
            ui.switch_input = screen:call(API.find_input, nil)
        end

        local holder = kind == "manage" and "PNL_Group05" or "PNL_Group03"
        ui.switch_key = find(root, holder .. "/PNL_ref_ActiveWindowSwitch/PNL_ActiveWinSwitch/PNL_ref_Key_S00")
        ui.box_input = ui.box:call(API.box_input)
        ui.controllers[#ui.controllers + 1] = ui.box_input
    end

    screens[screen:get_address()] = ui

    if ui.switch then
        switches[ui.switch:get_address()] = ui
    end

    for _, p in ipairs(ui.pouches) do
        bind_pouch(p, true)
    end

    return ui
end

local function update_selection(ui)
    local p = ui.pouches[1]
    local side = ui.screen:call(API.manage_state)
    if p.insert_id and side ~= BOX then
        p.insert_id = nil
        show_insert(p)
    end

    if side == ui.side or p.owner:call(API.refresh_pending) then
        return
    end

    -- setState selects the new side first. Transfers and layout changes clear ui.side.
    local active = ui.side ~= nil and ui.screen:call(API.active)

    if side == POUCH and p.input:call(M.enabled) then
        p.owner:call(API.color, false)
        p.owner:call(API.render)
        local entry = p.entries[p.grid:call(API.selected) + 1]
        if not entry then
            focus(p)
            entry = p.entries[p.grid:call(API.selected) + 1]
        end

        if entry and (active ~= entry.id or p.owner:call(API.pouch_active) ~= entry.id) then
            local item = p.grid:call(API.grid_item)
            if item then
                p.owner:call(API.detail, item, entry.id)
            end
        end

        ui.box:call(API.box_target)
    elseif side == BOX and ui.box_input:call(M.enabled) then
        local id = box_selection(ui)
        if not id then
            return
        end

        p.owner:call(API.color, true)

        if active ~= id then
            ui.screen:call(API.box_active, id)
        end

        if active ~= id or p.owner:call(API.last_target) ~= id then
            p.owner:call(API.target_item, id, true, false, false)
            p.owner:call(API.render)
        end
    else
        return
    end

    ui.side = side
end

local function tick(ui, opening)
    if ui.closing then
        return
    end

    if not core.cfg.enabled or ui.failed then
        close(ui)
        return
    end

    local wanted = core.cfg.item_grid ~= false
    local view_only = ui.kind == "inventory" and ui.screen:call(API.inventory_mode) == VIEW
    local active, moving = false, false

    for _, c in ipairs(ui.controllers) do
        if c:call(M.enabled) then
            active = true
        end
    end

    for _, p in ipairs(ui.pouches) do
        if p.drag or p.pending then
            move_tick(p)
            moving = true
        elseif p.mover and p.mover:call(API.moving) and (not ui.list or p.mover:call(API.move_mode) ~= IDLE) then
            moving = true
        end
    end

    local can_display = (active or view_only or ui.list ~= nil) and not moving

    if ui.initial then
        local ready = can_display
        if ready and wanted then
            for _, p in ipairs(ui.pouches) do
                if not p.saved and not source(p) then
                    ready = false
                    break
                end
            end
        end

        if not ready then
            if wanted and ui.kind ~= "sets" and (ui.loading or not ui.root:call(API.hidden)) then
                ui.root:call(API.hide, true)
                ui.loading = true
            end

            return
        end

        ui.initial = nil

        for _, p in ipairs(ui.pouches) do
            header(p)
            p.button:call(M.visible, true)
        end
    end

    local toggle = false
    local can_switch = active and not opening and not view_only and not moving
    local click = can_switch and menu.clicked(ui.screen)

    for _, p in ipairs(ui.pouches) do
        if ui.view_only ~= view_only then
            p.button:call(M.play, view_only and "DISABLE" or "DEFAULT")
        end

        if click and p.button:call(API.shown) and p.hit:call(M.hit, click) then
            toggle = true
        end
    end

    ui.view_only = view_only

    if can_display then
        if toggle or can_switch and ui.screen:call(M.can_input, false) and ui.screen:call(M.trigger, SWAP) then
            if change(ui, not ui.compact) then
                core.cfg.item_grid = ui.compact
                core.save_config()
            end
        elseif ui.compact ~= wanted then
            change(ui, wanted)
        end
    end

    if ui.compact then
        if ui.kind == "manage" and not moving and not opening then
            update_selection(ui)
        end

        for _, p in ipairs(ui.pouches) do
            -- An empty loadout skips dispMySet's model refresh (0x5d5f039).
            if p.waiting and project(p) then
                local id = p.owner:call(API.cursor)
                bind_pouch(p, true)
                arrange(p, id)
            end

            caption(p.label, p.grid_label)

            if p.saved then
                caption(p.title, p.grid_title)
            end

            if not p.waiting and not p.scrollbar:call(API.hidden) then
                mask(ui, p.scrollbar)
            end

            if not p.waiting and not p.input:call(M.disabled, 2) then
                p.input:call(API.lock, 2, true)
            end
        end
    end

    if ui.list and not moving then
        loadout_filters(ui)
    end

    key_icons(ui)
    unmask_open(ui)
end

local function update(ui, opening)
    local ok, err = pcall(tick, ui, opening)
    if not ok then
        core.fail("item layout", err)
        close(ui)
    end
end

local function supply_decide(p)
    if not p.entries[p.grid:call(API.selected) + 1] then
        return
    end

    -- DECIDE also matches mouse clicks outside the grid (0x5d4a359).
    if p.ui.screen:call(M.click) then
        local item = p.grid:call(API.grid_item)
        local point = menu.clicked(p.ui.screen)
        if not item or not point or not item:call(M.hit, point) then
            return
        end
    end

    -- Native dispatch reads the bound function again at 0x8e414d0.
    p.drag.decided = true
end

local function other(args)
    local p = parts[sdk.to_int64(args[2])]
    if p and p.ui.compact then
        local slot = sdk.to_int64(args[3]) & 0xffffffff
        if p.drag and slot == 1 then
            core.guard("confirm rearrange", finish_move, p, true)
            return SKIP
        end

        if p.drag and slot == p.drag.decide_slot then
            core.guard("supply rearrange", supply_decide, p)
            return SKIP
        end

        if slot == 2 or p.pending or p.drag and slot < 6 then
            return SKIP
        end

        if slot >= 6 and slot <= 9 then
            core.guard("grid cursor", move, p, slot)
            return SKIP
        end
    end
end

local function sync(p)
    if not p.drag and not project(p) then
        if p.saved then
            p.empty:call(M.visible, false)
            bind_pouch(p, false)
        else
            p.ui.failed = true
        end

        return
    end

    markers(p)
end

local function read_cell(p, pointer)
    local pos = sdk.to_valuetype(pointer, "via.Int2")
    local x, y = pos:read_dword(0), pos:read_dword(4)
    if x < layout.cols and y < layout.rows then
        local e = p.entries[1 + x + layout.cols * y]
        if e then
            return e.work:get_address()
        end
    end

    return 0
end

local function refresh_preview(p)
    -- updateDisp queues FSG_List01 for the next frame (0x6014446, 0x600ee4f).
    if p.owner:get_field("_RequestDispStartApplyIndex") then
        p.owner:set_field("_RequestDispStartApplyIndex", false)
    end

    if p.insert_id then
        p.owner:call(API.render)
    end
end

local function project_read(method, refresh)
    sdk.hook(method, function(args)
        local h = thread.get_hook_storage()
        local p = parts[sdk.to_int64(args[2])]
        local tid = sdk.to_int64(args[1])
        h.tid, h.previous = tid, reading[tid]
        reading[tid] = p and p.ui.compact and p or nil

        if refresh then
            h.insert = reading[tid]
        end
    end, function(ret)

        local h = thread.get_hook_storage()
        reading[h.tid] = h.previous

        if h.insert and h.insert.ui.compact then
            core.guard("insert preview", refresh_preview, h.insert)
        end

        return ret
    end)
end

local function install_transfers(base)
    -- setAnimationAndItem already handles the removed item before asking for a column state.
    local still

    sdk.hook(base:get_method(API.column_anim), function(args)
        local p = parts[sdk.to_int64(args[2])]
        if p and p.ui.compact then
            still = still or sdk.create_managed_string(""):add_ref()
            thread.get_hook_storage().still = still
            return SKIP
        end
    end, function(ret)

        local value = thread.get_hook_storage().still
        return value and sdk.to_ptr(value:get_address()) or ret
    end)

    re.on_script_reset(function()
        core.guard("reset item screens", reset_screens)

        if still then
            still:release()
            still = nil
        end
    end)

    local function insert(p, id)
        p.insert_id = id
        local i = insertion(p)
        if i then
            p.owner:call(API.insert_focus, int2(i % layout.cols, i // layout.cols))
        else
            p.insert_id = nil
            show_insert(p)
        end
    end

    local mover = sdk.find_type_definition("app.cGUIPartsPouchMoveItem")
    sdk.hook(mover:get_method(API.insert), function(args)
        local p = movers[sdk.to_int64(args[2])]
        if p and p.ui.compact then
            core.guard("insert position", insert, p, sdk.to_int64(args[4]) & 0xffffffff)
            return SKIP
        end
    end)

    sdk.hook(mover:get_method(API.end_insert), function(args)
        local p = movers[sdk.to_int64(args[2])]
        if p and p.insert_id then
            p.insert_id = nil
            core.guard("end insert preview", show_insert, p)
        end
    end)

    menu.after("app.GUI030202", API.transfer, function(screen)
        local ui = screens[screen:get_address()]
        if ui and ui.compact then
            ui.side = nil
        end
    end)
end

local function install_projection(base)
    -- Keep other screens using the same ItemPouchDisp on their native stack coordinates.
    for _, method in ipairs({ API.entry, API.cursor, API.at, API.refresh, API.select, API.check, API.mask }) do
        project_read(base:get_method(method), method == API.refresh)
    end

    project_read(sdk.find_type_definition("app.GUI030201PartsPouch"):get_method(API.submenu))
    project_read(sdk.find_type_definition("app.GUI030210PartsPouch"):get_method(API.supply_menu))
    project_read(sdk.find_type_definition("app.cGUI030203PartsPouchMySet"):get_method(API.sets_pick))

    sdk.hook(sdk.find_type_definition("app.cGUIItemPouch"):get_method(API.work), function(args)
        local p = reading[sdk.to_int64(args[1])]
        if p and p.model and p.model:get_address() == sdk.to_int64(args[2]) then
            thread.get_hook_storage().result = core.guard("item grid", read_cell, p, args[3]) or 0
            return SKIP
        end
    end, function(ret)

        local result = thread.get_hook_storage().result
        if result ~= nil then
            return sdk.to_ptr(result)
        end

        return ret
    end)

    local ctrl = sdk.find_type_definition("ace.cGUIInputCtrl_FluentScrollGrid`2<app.GUIID.ID,app.GUIFunc.TYPE>")
    sdk.hook(ctrl:get_method(API.resize), function(args)
        local p = inputs[sdk.to_int64(args[2])]
        if p and p.ui.compact then
            return SKIP
        end
    end)

    for _, method in ipairs({ API.enable, API.render }) do
        sdk.hook(base:get_method(method), function(args)
            local p = parts[sdk.to_int64(args[2])]
            if p and p.ui.compact then
                if method == API.enable then
                    -- setAllItemCanSelect iterates the original column count (0x601468d).
                    core.guard("refresh grid", function() p.owner:call(API.render) end)
                    return SKIP
                end

                core.guard("pouch order", sync, p)
            end
        end)
    end

    for _, method in ipairs({ API.follow, API.valid, API.init }) do
        sdk.hook(base:get_method(method), function(args)
            local p = parts[sdk.to_int64(args[2])]
            if p and p.ui.compact then
                local id = method == API.follow and sdk.to_int64(args[3]) & 0xffffffff
                core.guard("pouch focus", focus, p, id, method == API.init and 0 or nil)
                return SKIP
            end
        end)
    end

    sdk.hook(base:get_method(API.replace_column), function(args)
        local p = parts[sdk.to_int64(args[2])]
        if p and p.ui.compact then
            return SKIP
        end
    end)

    sdk.hook(base:get_method(API.replace), function(args)
        local p = parts[sdk.to_int64(args[2])]
        if p and p.ui.compact then
            core.guard("rearrange item", begin_move, p)
            return SKIP
        end
    end)

    for kind, name in pairs({
        inventory = "app.GUI030201PartsPouch",
        manage = "app.GUI030202PartsPouch",
        supply = "app.GUI030210PartsPouch",
        sets = "app.cGUI030203PartsPouch",
        saved = "app.cGUI030203PartsPouchMySet",
    }) do

        local td = sdk.find_type_definition(name)

        for _, event in ipairs({ "_back", "_accept" }) do
            local method = API[kind .. event]
            if method then
                sdk.hook(td:get_method(method), function(args)
                    local p = parts[sdk.to_int64(args[2])]
                    if p and p.drag then
                        core.guard("finish rearrange", finish_move, p, event == "_accept")
                        return SKIP
                    end
                end)
            end
        end
    end
end

function items.install()
    local base = sdk.find_type_definition("app.cGUIPartsPouch")
    install_projection(base)
    install_transfers(base)

    sdk.hook(base:get_method(API.other), other)

    sdk.hook(sdk.find_type_definition("app.cGUIActiveWindowSwitch"):get_method(API.switch_state), function(args)
        local ui = switches[sdk.to_int64(args[2])]
        if ui and ui.compact and sdk.to_int64(args[4]) & 0xffffffff == VERTICAL then
            args[4] = sdk.to_ptr(HORIZONTAL)
        end
    end)

    sdk.hook(base:get_method(API.close), function(args)
        local p = parts[sdk.to_int64(args[2])]
        if p and p.ui.kind ~= "sets" then
            close(p.ui, true)
        end
    end)

    -- Both paths show the bar after the header is set (0x600e990, 0x600f328).
    for _, method in ipairs({ API.pouch_open, API.replaced }) do
        menu.after("app.cGUIPartsPouch", method, function(owner)
            local p = parts[owner:get_address()]
            if p and p.ui.compact then
                mask(p.ui, p.scrollbar)
            end
        end)
    end

    menu.after("app.cGUIPartsPouch", API.opening, function(owner)
        local p = parts[owner:get_address()]
        if p then
            update(p.ui, true)
        end
    end)

    sdk.hook(base:get_method(API.tick), function(args)
        local p = parts[sdk.to_int64(args[2])]
        if p and (p.ui.kind == "inventory" or p.ui.kind == "supply") then
            thread.get_hook_storage().ui = p.ui
        end
    end, function(ret)

        local ui = thread.get_hook_storage().ui
        if ui then
            update(ui)
        end

        return ret
    end)

    for kind, name in pairs({
        inventory = "app.GUI030201",
        manage = "app.GUI030202",
        sets = "app.GUI030203",
        supply = "app.GUI030210",
    }) do

        local td = sdk.find_type_definition(name)
        sdk.hook(td:get_method(API[kind]), function(args)
            local h = thread.get_hook_storage()
            h.screen = sdk.to_managed_object(args[2])
            h.loading = core.guard("prepare item layout", prepare, h.screen, kind)
        end, function(ret)

            local h = thread.get_hook_storage()
            local ui = core.guard("open item layout", open, h.screen, kind)
            if ui then
                ui.loading = h.loading ~= nil
                update(ui, true)
            elseif h.loading then
                h.loading:call(API.hide, false)
            end

            return ret
        end)

        local visible = API[kind .. "_tick"]
        if visible then
            sdk.hook(td:get_method(visible), function(args)
                thread.get_hook_storage().ui = screens[sdk.to_int64(args[2])]
            end, function(ret)

                local ui = thread.get_hook_storage().ui
                if ui then
                    update(ui)
                end

                return ret
            end)
        end

        local finish = API[kind .. "_close"]
        if finish then
            sdk.hook(td:get_method(finish), function(args)
                close(screens[sdk.to_int64(args[2])], true)
            end)
        end
    end
end

return items
