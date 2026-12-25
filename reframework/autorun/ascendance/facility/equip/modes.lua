local core = require("ascendance.core")
local menu = require("ascendance.gui.menu.input")
local details = require("ascendance.facility.equip.details")
local layout = require("ascendance.data.facility").bracer.box
local modes = {}
local M, find = menu.API, core.find_control
local vec, extent = menu.vec, menu.extent

local API = core.api {
    tick = { "app.GUI080001", "guiVisibleUpdate()" },
    controller = { "app.GUI080001", "get__EquipBoxController()" },
    character = { "app.EquipBoxController", "get_CharacterType()" },
    pet_list = { "app.EquipBoxController", "get__OtEquipInfo()" },
    pet_redraw = { "app.cGUIEquipBoxIcon", "updateListItemOt(System.Int32, via.gui.SelectItem, System.Int32)" },
    list = { "app.EquipBoxController", "get__EquipInfo()" },
    toggle = { "app.EquipBoxController", "changeEquipBoxFlag()" },
    changed = { "app.GUI080001EquipBoxController", "activateCallback()" },
    active = { "app.EquipGUIPartsBase", "get__IsActive()" },
    activate = { "app.EquipGUIPartsBase", "activate()" },
    deactivate = { "app.EquipGUIPartsBase", "deactivate()" },
    leaving = { "app.cGUIEquipBoxBase", "deactivateCallback()" },
    update = { "app.cGUIEquipBoxBase", "updateIcon(System.Int32, System.Boolean)" },
    redraw = { "app.cGUIEquipBoxIcon", "updateListItemPl(System.Int32, via.gui.SelectItem, System.Int32)" },
    current = { "app.cGUIEquipBoxBase", "getCurrentIndexInAll()" },
    resize = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "changeItemNumBase(via.gui.ScrollGrid, via.Uint2, via.Uint2, System.Boolean)" },
    page_size = { "app.cGUIPageControlNumberSelection", "set_ItemNumOnPage(System.Int32)" },
    total = { "app.cGUIPageControlNumberSelection", "get_ItemNumOnPage()" },
    first = { "app.cGUIPageControlNumberSelection", "getCurrentPageStartIndex()" },
    page_draw = { "app.cGUIPageControlNumberSelection", "updateDisp()" },
    page_cursor = { "app.cGUIPageControlNumberSelection", "initCursorInPage(System.Int32)" },
    buttons = { "via.gui.ItemsControl", "get_Items()" },
    offset = { "via.gui.ScrollGrid", "set_ItemOffset(via.vec3)" },
    selected = { "via.gui.ScrollGrid", "get_SelectedItem()" },
    selectable = { "via.gui.SelectItem", "set_CanSelect(System.Boolean)" },
    hit_size = { "via.gui.HitArea", "set_Size(via.Size)" },
    hit_pos = { "via.gui.HitArea", "set_Position(via.vec3)" },
    size = { "via.gui.Material", "set_Size(via.Size)" },
    shader = { "via.gui.Material", "set_VariableVec0(via.Float4)" },
    bottom = { "via.gui.TextureSet", "set_Position(via.vec3)" },
    move = { "via.gui.TransformObject", "set_Position(via.vec3)" },
    position = { "via.gui.TransformObject", "get_Position()" },
    hide = { "via.gui.PlayObject", "set_ForceInvisible(System.Boolean)" },
    caption = { "app.cGUIGridTextParts", ".ctor()" },
    setup = { "app.cGUIGridTextParts", "setup(app.GUIBaseApp, via.gui.Panel)" },
    name = { "app.cGUIGridTextParts", "setText(app.GUIBaseApp, System.Guid)" },
    align = { "app.cGUIGridTextParts", "setPosition(via.vec3, via.gui.SelectItem)" },
}

local CHANGE = core.enum("app.GUIFunc.TYPE", "ENEMYREPORT_CHANGE_LIST_TYPE")
local OT = core.enum("app.ProcessingGUIDef.ProcessingCharacterType", "OT")
local NORMAL = core.enum("app.EquipBoxController.FORCE_TARGET_BOX", "NONE")
local next_mode = { Thumb = "List", List = "Grid", Grid = "Thumb" }
local current

local function same(a, b)
    return a and b and a:get_address() == b:get_address()
end

local function material(node, size)
    local v = ValueType.new(sdk.find_type_definition("via.Float4"))

    for i, n in ipairs(size) do
        v:write_float((i - 1) * 4, n)
    end

    extent(node, API.size, size)
    node:call(API.shader, v)
end

local function window(ui, spec)
    local panel = ui.grid.panel
    local frame = find(panel, "PNL_ref_window01")
    material(find(frame, "mat_Blur_bg"), spec.window)
    extent(find(frame, "mat_Ornament_bg"), API.size, spec.window)
    find(frame, "texset_Ornament_bottom"):call(API.bottom, vec(spec.window))
    find(panel, "PNL_ref_Page00"):call(API.move, vec(spec.page))
    find(panel, "PNL_ref_sort"):call(API.move, vec(spec.sort))
    ui.grid.button:call(API.move, vec(spec.mode))
end

local function rows(ui)
    local panel = ui.grid.panel

    for i = 0, layout.detail.rows - 1 do
        local row = details.new(find(panel, "PNL_FluentSize" .. i))
        ui.rows[i + 1] = row
        row.cursor = find(panel, "PNL_cursor" .. i)
        row.frame = find(panel, "PNL_Detail00_window" .. i)
        material(find(row.cursor, "mat_cursor00"), layout.detail.cursor)
        material(find(row.cursor, "mat_cursor01"), layout.detail.cursor)
    end
end

local function resize(ui, detailed)
    local spec = detailed and layout.detail or layout.grid
    local grid = ui.grid

    if ui.detailed then
        local buttons = grid.control:call(API.buttons)

        for i, row in ipairs(ui.rows) do
            if row.empty then
                local cell = buttons:get_element(i - 1)
                cell:call(API.selectable, true)
                cell:call(API.hide, false)
                row.empty = nil
            end
        end
    end

    local dims = menu.dims(spec.cols, spec.rows)
    local count = spec.cols * spec.rows
    ui.detailed = detailed
    grid.input:call(API.resize, grid.control, dims, dims, true)
    grid.page:call(API.page_size, count)
    grid.control:call(API.offset, vec(spec.step))
    grid.control:call(API.move, vec(spec.pos))
    local buttons = grid.control:call(API.buttons)
    if not buttons or buttons:get_size() < count then
        error("equipment grid size")
    end

    for i = 0, count - 1 do
        local cell = buttons:get_element(i)
        local area = find(cell, "hit_area")
        extent(area, API.hit_size, spec.area)
        area:call(API.hit_pos, vec(spec.hit))
        find(cell, "PNL_cursor"):call(API.hide, detailed)
    end

    window(ui, spec)

    if detailed and #ui.rows == 0 then
        rows(ui)
    end

    for _, row in ipairs(ui.rows) do
        row.panel:call(M.visible, false)
        row.cursor:call(M.visible, false)
        row.frame:call(M.visible, false)
        row.selected = nil
    end
end

local function release(box)
    box.button:call(M.visible, false)
    box.caption:call(M.visible, false)

    if box.text then
        box.text:release()
        box.text = nil
    end
end

function modes.close()
    local ui = current
    current = nil

    if ui then
        release(ui.grid)
        release(ui.thumb)

        for _, row in ipairs(ui.rows) do
            details.release(row)
        end

        if ui.detailed then
            resize(ui, false)
        end
    end
end

local function box(root, owner, path, grid)
    if not owner then
        return
    end

    local panel = find(root, path)
    local scroll = owner:get_field("_ScrGrid")
    local input = owner:get_field("_MainInputControl")
    local page = owner:get_field("_PageControl")
    local button = find(panel, "PNL_ref_ListModeChange00")
    local caption = find(panel, grid .. "/PNL_ref_itmName")
    if scroll and input and page and button and caption and same(scroll, find(panel, grid)) then
        return { owner = owner, panel = panel, control = scroll, input = input, page = page, button = button, caption = caption }
    end
end

local function open(screen, ctrl, target, pet)
    local root = find(screen:get_field("_Root"), "RootWindow/PNL_All")
    local grid = box(root, ctrl:get_field("BoxIcon"), "PNL_Group01/PNL_windowAll01", "SCG_List01")
    local thumb = box(root, ctrl:get_field("BoxThumbnail"), "PNL_Group02/PNL_windowAll00", "SCG_List00")
    if not grid or not thumb or not find(grid.panel, "PNL_FluentSize0") then
        return
    end

    local is_grid = same(target, grid.owner)

    current = {
        screen = screen,
        ctrl = ctrl,
        pet = pet,
        grid = grid,
        thumb = thumb,
        box = is_grid and grid or thumb,
        mode = is_grid and "Grid" or "Thumb",
        rows = {},
        dirty = true,
        initial = true,
    }

    return current
end

local function redraw(box, index)
    box.owner:call(API.update, index, false)
    box.page:call(API.page_draw)
    box.page:call(API.page_cursor, index % box.page:call(API.total))
end

local function change(ui, mode, count)
    local previous = ui.box
    local index = math.max(0, math.min(count - 1, previous.owner:call(API.current)))
    local target = mode == "Thumb" and ui.thumb or ui.grid
    local detail = mode == "List"
    previous.button:call(M.visible, false)
    previous.caption:call(M.visible, false)

    if detail ~= (ui.detailed == true) then
        resize(ui, detail)
    end

    if target ~= previous then
        -- changeEquipBoxFlag also writes a FreeFlag in the base game.
        ui.swapping = true
        ui.ctrl:set_field("_IsBoxViewChange", true)
        target.owner:call(API.activate)
        ui.ctrl:set_field("TargetBox", target.owner)
        previous.owner:call(API.deactivate)
        ui.ctrl:call(API.changed)
        ui.ctrl:set_field("_IsBoxViewChange", false)
        ui.swapping = false
    end

    ui.box, ui.mode = target, mode
    ui.dirty, ui.device = true, nil
    redraw(target, index)
end

local function reset(count)
    if current and current.detailed and (count or current.count) then
        core.guard("equipment page", change, current, "Grid", count or current.count)
    end

    modes.close()
end

local function prompt(ui)
    local button = ui.box.button
    local manager = sdk.get_managed_singleton("app.GUIManager")
    local device = manager:call(M.device)
    if ui.device ~= device then
        button:call(M.visible, true)
        menu.key_icon(manager, device, find(button, "PNL_ref_Key_S00"), CHANGE)

        for mode in pairs(next_mode) do
            find(button, "PNL_ListModeChange_" .. mode):call(M.play, mode == ui.mode and "SELECT" or "DEFAULT")
        end

        ui.device = device
    end
end

local function caption(ui, info)
    local box = ui.box
    local selected = box.control:call(API.selected)
    local guid = selected and info and details.name(info, ui.pet)
    box.caption:call(M.visible, not not guid)

    if not guid then
        return
    end

    if not box.text then
        box.text = sdk.create_instance("app.cGUIGridTextParts", true):add_ref()
        box.text:call(API.caption)
        box.text:call(API.setup, ui.screen, box.caption)
    end

    box.text:call(API.align, selected:call(API.position), selected)
    box.text:call(API.name, ui.screen, guid)
end

local function draw(ui, list, count)
    local index = ui.box.owner:call(API.current)
    local start = ui.box.page:call(API.first)
    local dirty = ui.dirty or ui.first ~= start or ui.count ~= count
    if not dirty and index == ui.index then
        return
    end

    if ui.detailed then
        local buttons = dirty and ui.grid.control:call(API.buttons)

        if index >= count and start >= 0 and start < count then
            index = count - 1
            ui.grid.page:call(API.page_cursor, index - start)
        end

        for i, row in ipairs(ui.rows) do
            local offset = start + i - 1

            if dirty then
                local info = offset >= 0 and offset < count and list:call("get_Item", offset)
                local cell = buttons:get_element(i - 1)

                if not info or row.empty then
                    cell:call(API.selectable, not not info)
                    cell:call(API.hide, not info)
                    row.empty = not info
                end

                local visible = not not (info and details.draw(ui.screen, row, info, ui.pet))
                row.panel:call(M.visible, visible)
                row.frame:call(M.visible, visible)
                row.cursor:call(M.visible, visible)
            end

            local selected = offset == index
            if row.selected ~= selected then
                row.cursor:call(M.play, selected and "SELECT" or "DEFAULT")
                row.selected = selected
            end
        end
    else
        caption(ui, index >= 0 and index < count and list:call("get_Item", index))
    end

    ui.first, ui.index, ui.count, ui.dirty = start, index, count, false
end

local function pressed(ui)
    local screen = ui.screen
    local input = ui.box.input
    if not input:call(M.enabled) or not screen:call(M.can_input, false) then
        return false
    end

    local other = screen:get_field("_OtherInputCtrl")
    if other and not other:call(M.disabled, 2) then
        return false
    end

    local point = menu.clicked(screen)
    return screen:call(M.trigger, CHANGE) or (point and find(ui.box.button, "hit_area"):call(M.hit, point))
end

local function update(screen)
    local ctrl = (core.cfg.enabled or current) and screen:call(API.controller)
    local target = ctrl and ctrl:get_field("TargetBox")
    if not target or not target:call(API.active)
        or ctrl:get_field("_ForceTargetBox") ~= NORMAL then
        modes.close()
        return
    end

    local pet = ctrl:call(API.character) == OT
    if current and (current.pet ~= pet or not same(current.ctrl, ctrl) or not same(current.box.owner, target)) then
        modes.close()
    end

    local list = ctrl:call(pet and API.pet_list or API.list)
    local count = list and list:call("get_Count")
    if not count or count < 1 then
        modes.close()
        return
    end

    if not core.cfg.enabled then
        reset(count)
        return
    end

    local ui = current or open(screen, ctrl, target, pet)
    if not ui then
        return
    end

    local wanted = core.cfg.equipment_view or "List"
    local toggle = ui.toggle or not ui.initial and pressed(ui)
    if toggle then
        wanted = next_mode[ui.mode]
    end

    ui.toggle, ui.initial = nil, false

    if next_mode[wanted] and wanted ~= ui.mode then
        change(ui, wanted, count)

        if toggle then
            core.cfg.equipment_view = wanted
            core.save_config()
        end
    end

    prompt(ui)
    draw(ui, list, count)
end

local function tick(screen)
    local ok, err = pcall(update, screen)
    if not ok then
        if current and current.swapping then
            current.ctrl:set_field("_IsBoxViewChange", false)
        end

        modes.close()
        core.fail("equipment view", err)
    end
end

function modes.install()
    sdk.hook(sdk.find_type_definition("app.GUI080001"):get_method(API.tick), function(args)
        thread.get_hook_storage().screen = sdk.to_managed_object(args[2])
    end, function(ret)

        core.guard("equipment box", tick, thread.get_hook_storage().screen)
        return ret
    end)

    sdk.hook(sdk.find_type_definition("app.EquipBoxController"):get_method(API.toggle), function(args)
        if current and sdk.to_int64(args[2]) == current.ctrl:get_address() and core.cfg.enabled then
            current.toggle = true
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    sdk.hook(sdk.find_type_definition("app.cGUIEquipBoxBase"):get_method(API.leaving), function(args)
        if current and not current.swapping and sdk.to_int64(args[2]) == current.box.owner:get_address() then
            core.guard("equipment exit", modes.close)
        end
    end)

    local function dirty(args)
        if current and sdk.to_int64(args[2]) == current.box.owner:get_address() then
            current.dirty = true
        end
    end

    for _, name in ipairs({ "app.cGUIEquipBoxIcon", "app.cGUIEquipBoxThumbnail" }) do
        local box = sdk.find_type_definition(name)
        sdk.hook(box:get_method(API.redraw), dirty)
        sdk.hook(box:get_method(API.pet_redraw), dirty)
    end

    re.on_script_reset(function()
        core.guard("equipment reset", reset)
    end)
end

return modes
