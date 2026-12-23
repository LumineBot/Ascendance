local core = require("ascendance.core")
local menu = require("ascendance.menu_input")
local tables = require("ascendance.menu_tables")
local layout = require("ascendance.data.facility").departure
local departure = {}

local API = core.api {
    open = { "app.GUI050001_AcceptList", "onOpen()" },
    update = { "app.GUI050001_AcceptList", "onVisibleUpdate()" },
    input = { "app.GUI050001_AcceptList", "callbackInput(ace.GUIDef.BUTTON_SLOT, via.gui.Control, via.gui.SelectItem, System.UInt32)" },
    close = { "app.GUI050001", "onClose()" },
    points = { "app.GUI050001", "get_CurrentStartPointList()" },
    select = { "app.GUI050001", "setCurrentSelectStartPointIndex(System.Int32)" },
    refresh = { "app.GUI050001_AcceptList", "updateStartPointText()" },
    can_choose = { "app.GUI050001_AcceptList", "get_IsCanSelectStartPoint()" },
    can_use = { "app.GUI050001_AcceptList", "get_IsCanUseTicket()" },
    count = { "app.GUI050001_AcceptList", "get_TicketCount()" },
    toggle = { "app.GUI050001_AcceptList", "setUseTicketToggle(System.Boolean, System.Boolean)" },
    on = { "app.cGUIToggleButton", "get_IsOn()" },
    kind = { "app.cStartPointInfo", "get_Type()" },
    base_camp = { "app.GimmickUtil", "isBaseCampFastTravelGimmick(app.GimmickDef.ID)" },
    temporary = { "app.GimmickUtil", "isTemporarilyCampFastTravelGimmick(app.GimmickDef.ID)" },
    map_icon = { "app.IconUtil", "setIcon(via.gui.Control, app.IconDef.CATEGORY, System.Int32, app.ColorPreset.TYPE, app.IconDef.OBJECT_TYPE, System.Single)" },
    group = { "via.gui.FluentItemsControlLink", "get_SelectedFicIndex()" },
    select_group = { "via.gui.FluentItemsControlLink", "set_SelectedFicIndex(System.Int32)" },
    selectable = { "via.gui.FluentItemsControlLink", "isFicSelectable(System.UInt32)" },
    allow_group = { "via.gui.FluentItemsControlLink", "setFicSelectable(System.UInt32, System.Boolean)" },
    option_index = { "via.gui.FluentScrollGrid", "set_SelectedIndex1D(System.UInt32)" },
    can_focus = { "via.gui.SelectItem", "get_CanSelect()" },
    focusable = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "changeCanSelect(via.gui.SelectItem, System.Boolean)" },
    item = { "via.gui.FluentScrollList", "getItemByGlobalIndex(System.Int32)" },
    length = { "via.gui.FluentScrollList", "set_ItemCount(System.UInt32)" },
    index = { "via.gui.FluentScrollList", "set_SelectedIndex(System.UInt32)" },
    valid = { "via.gui.SelectItem", "get_Enabled()" },
    decide = { "via.gui.SelectItem", "get_CanDecide()" },
    freeze = { "via.gui.Control", "set_Play(System.Boolean)" },
    frame = { "via.gui.Control", "set_PlayFrame(System.Single)" },
    interactive = { "via.gui.Control", "set_Interactive(System.Boolean)" },
    hide = { "via.gui.PlayObject", "set_ForceInvisible(System.Boolean)" },
    hidden = { "via.gui.PlayObject", "get_ForceInvisible()" },
    mouse_hit = { "via.gui.PlayObject", "set_HitVisible(System.Boolean)" },
    has_hit = { "via.gui.PlayObject", "get_HitVisible()" },
    message = { "via.gui.Text", "set_Message(System.String)" },
    label = { "app.GUIBaseApp", "setMessageApp(via.gui.Text, System.Guid, System.Func`2<System.String,System.String>)" },
    row = { "via.gui.SelectItem", "get_ListIndex()" },
    txt_button = { "via.gui.Text", "set_Position(via.vec3)" },
    PNL_cursor = { "via.gui.TransformObject", "set_Position(via.vec3)" },
    hit_area = { "via.gui.HitArea", "set_Position(via.vec3)" },
    rule_position = { "via.gui.Scale9Grid", "set_Position(via.vec3)" },
    rule_size = { "via.gui.Scale9Grid", "set_Size(via.Size)" },
    region = { "via.gui.Text", "set_RegionSize(via.Size)" },
    hit_size = { "via.gui.HitArea", "set_Size(via.Size)" },
    size = { "via.gui.Material", "set_Size(via.Size)" },
    shader = { "via.gui.Material", "set_VariableVec0(via.Float4)" },
    bottom = { "via.gui.TextureSet", "set_Position(via.vec3)" },
}

local M = menu.API
local BASE = core.enum("app.cStartPointInfo.START_POINT_TYPE", "BASE_CAMP")
local TENT = core.enum("app.cStartPointInfo.START_POINT_TYPE", "TENT")
local TEMP = core.enum("app.cStartPointInfo.START_POINT_TYPE", "TEMPORARY_CAMP")
local MAP = core.enum("app.IconDef.CATEGORY", "MAP")
local LEFT = core.enum("app.GUIFunc.TYPE", "LIST_TRIGGER_L_LEFT")
local RIGHT = core.enum("app.GUIFunc.TYPE", "LIST_TRIGGER_L_RIGHT")
local ARROW_LEFT = core.enum("app.GUIIconPad.ICON", "AR_LEFT")
local ARROW_RIGHT = core.enum("app.GUIIconPad.ICON", "AR_RIGHT")
local TICKET = core.enum("app.GUIFunc.TYPE", "MAP3D_LOCK_TARGET")

local actions = {
    { "_MenuItem_AcceptAndStart", "_MenuText_AcceptAndStart" },
    { "_MenuItem_AcceptAndPreparing", "_MenuText_AcceptAndPreparing" },
    { "_MenuItem_RefuseInviteQuest", "_MenuText_RefuseInviteQuest" },
}

local active

-- cStartPointInfo.getMapIconID 0xc70e520. Base tents have no hunting facility type.
local function map_icon(point)
    local kind = point:call(API.kind)
    if kind == TENT then
        return 1
    end

    if kind == BASE or kind == TEMP then
        local id = point:get_field("GimmickID")
        local util = sdk.find_type_definition("app.GimmickUtil")
        if util:get_method(API.base_camp):call(nil, id) then
            return 0
        end

        if util:get_method(API.temporary):call(nil, id) then
            return 30
        end
    end
end

local function resize(ui, enabled)
    local find = core.find_control
    local spec = enabled and layout.beta or layout.base
    local frame = find(ui.all, "PNL_Group00/PNL_ref_window04")
    local blur = find(frame, "mat_Blur_bg")
    local size = ValueType.new(sdk.find_type_definition("via.Float4"))

    for i, value in ipairs(spec.window) do
        size:write_float((i - 1) * 4, value)
    end

    menu.extent(blur, API.size, spec.window)
    blur:call(API.shader, size)
    menu.extent(find(frame, "mat_Ornament_bg"), API.size, spec.window)
    find(frame, "texset_Ornament_bottom"):call(API.bottom, menu.vec(spec.window))
    find(ui.all, "PNL_Group01"):call(API.PNL_cursor, menu.vec(spec.side))
    find(ui.all, "PNL_Group99"):call(M.visible, enabled)
    ui.link:call(API.PNL_cursor, menu.vec(spec.link))
    ui.original:call(API.PNL_cursor, menu.vec(spec.camp))
    menu.extent(find(ui.camp, "hit_area"), API.hit_size, spec.camp_hit)
    menu.extent(find(ui.camp, "PNL_cursor/mat_cursor00"), API.size, spec.camp_hit)
    -- ItemSize and ItemControlPoint rebuild the rows cached by onSetup (0x8462e3b).
    local origin = menu.vec(spec.actions)
    origin.y = origin.y + spec.item[2] / 2
    ui.actions:call(API.PNL_cursor, origin)

    local rule = find(ui.link, "s9g_ruledLine")
    menu.extent(rule, API.rule_size, { spec.hit[1], 12 })
    rule:call(API.rule_position, Vector3f.new(origin.x, (spec.hit[2] + spec.item[2]) / 2, 0))
    find(ui.link, "s9g_dividLine01"):call(M.visible, enabled)
    find(ui.link, "s9g_dividLine"):call(M.visible, not enabled)

    for _, fields in ipairs(actions) do
        local row = ui.part:get_field(fields[1])
        if row then
            local line = find(row, "s9g_ruledLine")
            if line then
                line:call(M.visible, not enabled)
            end

            local text = ui.part:get_field(fields[2]) or find(row, "txt_button")
            local cursor = find(row, "PNL_cursor")
            local hit = find(row, "hit_area")
            menu.extent(text, API.region, spec.text)
            menu.extent(hit, API.hit_size, spec.hit)
            menu.extent(find(cursor, "mat_cursor00"), API.size, spec.hit)

            if row:call(API.row) == 2 then
                for child, control in pairs({ txt_button = text, PNL_cursor = cursor, hit_area = hit }) do
                    control:call(API[child], menu.vec(spec.settings[child]))
                end
            end
        end
    end
end

local function show(ui, visible)
    local popup = ui.count > 0 and ui.selectable
    if visible and not popup and ui.link:call(API.group) == 0 then
        ui.link:call(API.select_group, 1)
    end

    if ui.visible == visible then
        return
    end

    -- callbackDecide opens the camp list from group 0, row 0 (0x84642ed).
    if popup then
        if visible then
            ui.original:call(API.option_index, 0)
        end

        ui.ctrl:call(API.focusable, ui.voucher, not visible and ui.voucher_focus)

        for _, item in ipairs(ui.covered) do
            item.node:call(API.hide, visible or item.hidden)
            item.node:call(API.mouse_hit, not visible and item.hit)
        end
    end

    ui.link:call(API.allow_group, 0, ui.selectable and (not visible or popup))
    ui.strip:call(M.visible, visible)
    ui.original:call(API.hide, ui.hidden or visible and not popup)
    ui.original:call(API.mouse_hit, ui.hit and (not visible or popup))
    ui.visible = visible
    resize(ui, visible)
end

local function close()
    local ui = active
    active = nil

    if ui then
        if not ui.arena then
            ui.ctrl:call(M.unbind, 5)
        end

        show(ui, false)
    end
end

local function setup(owner, screen, points, count)
    local find = core.find_control
    local all = find(screen:get_field("_Root"), "RootWindow/PNL_All")
    local group = find(all, "PNL_Group00")
    local link = find(group, "FCL_List00")
    local strip = find(group, "PNL_CampList_Tab")
    local tab = find(strip, "PNL_TabButton")
    local list = find(tab, "FSL_List01")
    local bar = find(strip, "PNL_ref_ticket")
    local panel = find(bar, "PNL_ticket")
    -- get_TicketCount returns -1 for Arena quests at 0x8463686. Zero is an empty bar.
    local vouchers = owner:call(API.count)
    local arena = vouchers == -1

    local ui = {
        part = owner,
        all = all,
        owner = owner:get_address(),
        ctrl = owner:get_field("_InputCtrl"),
        link = link,
        original = find(link, "FSG_List00"),
        camp = owner:get_field("_OptionalDisplayItem_StartPoint"),
        voucher = owner:get_field("_ToggleButtonItem"),
        actions = find(link, "FSG_List01"),
        strip = strip,
        list = list,
        left = find(tab, "PNL_ref_Key_S00_setArrowL"),
        right = find(tab, "PNL_ref_Key_S00_setArrowR"),
        label = find(list, "PNL_ref_itmName/PNL_itmName00/PNL_Alignment/txt_itmName"),
        ticket = panel,
        key = find(panel, "PNL_ref_Key_S00"),
        arena = arena,
        title = find(bar, arena and "txt_unusable" or "PNL_ticket/txt_ticket"),
        toggle = find(panel, "PNL_ref_toggleBtn01/PNL_toggleBtn_slide01"),
        count = count,
        icons = {},
    }

    if not (ui.ctrl and ui.original and ui.camp and ui.voucher and ui.actions and ui.left and ui.right
        and ui.label and ui.key and ui.title and ui.toggle) then
        return
    end

    local icon = sdk.find_type_definition("app.IconUtil"):get_method(API.map_icon)
    ui.selectable = link:call(API.selectable, 0)
    ui.hidden = ui.original:call(API.hidden)
    ui.hit = ui.original:call(API.has_hit)
    ui.voucher_focus = ui.voucher:call(API.can_focus)
    ui.covered = {}

    for _, node in pairs({
        ui.voucher,
        find(ui.camp, "txt_button"),
        find(ui.camp, "PNL_ref_optionDisplay01"),
        find(ui.camp, "PNL_ref_toggleBtn01"),
    }) do

        table.insert(ui.covered, { node = node, hidden = node:call(API.hidden), hit = node:call(API.has_hit) })
    end

    list:call(API.interactive, false)

    if count > 0 then
        list:call(API.length, count)
        tab:call(API.freeze, false)
        tab:call(API.frame, count + 0.0)
    end

    for i = 0, count - 1 do
        local id = map_icon(points:call("get_Item", i))
        if not id then
            ui.count = 0
            break
        end

        local item = list:call(API.item, i)
        local image = find(item, "PNL_ref_icon00")
        local badge = find(item, "PNL_ref_iconAdd")
        if not (image and badge) then
            return
        end

        badge:call(M.visible, false)
        menu.extent(find(item, "hit_area"), API.hit_size, layout.beta.camp_cell)
        icon:call(nil, image, MAP, id, 0, 0, 1.0)
        ui.icons[i] = item
    end

    ui.source_count = count
    strip:call(M.play, ui.count > 0 and "PAT00" or "PAT01")
    bar:call(M.play, arena and "DISABLE" or "DEFAULT")
    local guid = ValueType.new(sdk.find_type_definition("System.Guid"))

    for i, word in ipairs(arena and layout.unusable or layout.title) do
        guid:write_dword((i - 1) * 4, word)
    end

    screen:call(API.label, ui.title, guid, nil)

    if arena then
        return ui
    end

    for i = 0, 4 do
        find(panel, "PNL_tex_ticket0" .. i):call(M.play, i < vouchers and "DEFAULT" or "DISABLE")
    end

    ui.ctrl:call(M.bind, 5, TICKET)
    return ui
end

local function allowed(item)
    return item:call(API.valid) and item:call(API.decide)
end

local function toggle(ui, owner)
    if ui.ctrl:call(M.enabled) and not ui.ctrl:call(M.disabled, 5)
        and allowed(owner:get_field("_ToggleButtonItem")) and owner:call(API.can_use) then
        owner:call(API.toggle, not owner:get_field("_ToggleButton_UseTicket"):call(API.on), false)
    end
end

local function clicked(ui, owner, screen, cursor, index)
    if not ui.arena and ui.ticket:call(M.hit, cursor) then
        return toggle(ui, owner)
    end

    if ui.count == 0 or not allowed(owner:get_field("_OptionalDisplayItem_StartPoint")) then
        return
    end

    local next_index

    if ui.left:call(M.hit, cursor) then
        next_index = (index - 1) % ui.count
    elseif ui.right:call(M.hit, cursor) then
        next_index = (index + 1) % ui.count
    else
        for i, item in pairs(ui.icons) do
            if item:call(M.hit, cursor) then
                next_index = i
                break
            end
        end
    end

    if next_index and next_index ~= index then
        screen:call(API.select, next_index)
        owner:call(API.refresh)
    end
end

local function update(owner, opening)
    if not tables.enabled() then
        return close()
    end

    local screen = owner:get_field("_QuestAcceptUI")
    local points = screen:call(API.points)
    local count = points and owner:call(API.can_choose) and points:call("get_Count") or 0
    local index = screen:get_field("CurrentSelectStartPointIndex")
    if index < 0 or index >= count then
        count = 0
    end

    if not active or active.owner ~= owner:get_address() or active.source_count ~= count then
        close()
        active = setup(owner, screen, points, count)
    end

    local ui = active
    if not ui then
        return
    end

    local manager = sdk.get_managed_singleton("app.GUIManager")
    local device = manager:call(M.device)
    if device ~= ui.device then
        if ui.count > 0 then
            -- SelectStartPoint.onSetup 0x63bfaa6 uses each direction's own glyph.
            menu.key_icon(manager, device, ui.left, LEFT, ARROW_LEFT)
            menu.key_icon(manager, device, ui.right, RIGHT, ARROW_RIGHT)
        end

        if not ui.arena then
            menu.key_icon(manager, device, ui.key, TICKET)
        end

        ui.device = device
    end

    if ui.count > 0 and index ~= ui.index then
        ui.list:call(API.index, index)
        ui.label:call(API.message, owner:get_field("_OptionalDisplayText_StartPoint"):call(M.text))
        ui.index = index
    end

    local on = owner:get_field("_ToggleButton_UseTicket"):call(API.on)
    if not ui.arena and on ~= ui.on then
        ui.toggle:call(M.play, on and "ON" or "OFF")
        ui.ticket:call(M.play, on and "FADE_IN" or "FADE_OUT")
        ui.on = on
    end

    show(ui, true)
    local cursor = not opening and menu.clicked(screen)
    if cursor and ui.ctrl:call(M.enabled) then
        clicked(ui, owner, screen, cursor, index)
    end
end

local function input(args)
    if active and active.visible and tables.enabled() then
        local owner = sdk.to_managed_object(args[2])
        if active.owner == owner:get_address() then
            local slot = sdk.to_int64(args[3]) & 0xffffffff
            if slot == 5 and not active.arena then
                toggle(active, owner)
                return sdk.PreHookResult.SKIP_ORIGINAL
            elseif slot < 4 and active.count == 0 then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end
    end
end

function departure.install()
    menu.watch("app.GUI050001_AcceptList", API.update, update, API.input, input)

    sdk.hook(sdk.find_type_definition("app.GUI050001_AcceptList"):get_method(API.open), function(args)
        thread.get_hook_storage().owner = sdk.to_managed_object(args[2])

        if active and active.owner == sdk.to_int64(args[2]) then
            core.guard("quest confirmation", close)
        end
    end, function(ret)

        core.guard("quest action layout", update, thread.get_hook_storage().owner, true)
        return ret
    end)

    sdk.hook(sdk.find_type_definition("app.GUI050001"):get_method(API.close), function()
        core.guard("quest confirmation", close)
    end)

    re.on_script_reset(function()
        core.guard("quest confirmation reset", close)
    end)
end

return departure
