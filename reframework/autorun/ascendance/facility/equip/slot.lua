local core = require("ascendance.core")
local menu = require("ascendance.gui.menu.input")
local modes = require("ascendance.facility.equip.modes")
local skills = require("ascendance.facility.equip.skills")
local row = require("ascendance.data.facility").bracer
local equipment = {}

local API = core.api {
    before = { "app.GUI080001EquipTypeSelect", "onOpenBefore()" },
    after = { "app.GUI080001EquipTypeSelect", "onOpenAfter()" },
    close = { "app.GUI080001", "onClose()" },
    loadouts = { "app.GUI080001", "setMysetWindow()" },
    parts = { "app.GUI080001", "get__EquipTypeSelect()" },
    preview = { "app.GUI080001EquipTypeSelect", "get_IsExistOtherEquipSets()" },
    slots = { "app.EquipTypeSelectPartsBase", "getCurrentDispEquipList()" },
    contains = { "app.EquipTypeSelectPartsBase", "isContainsEquipIndex(app.EquipDef.EQUIP_INDEX)" },
    cursor = { "app.EquipTypeSelectPartsBase", "get_SelectScrollIndex()" },
    index = { "app.EquipTypeSelectPartsBase", "getEquipIndex(System.Int32)" },
    restore = { "app.EquipTypeSelectPartsBase", "setSelectedEquipType(app.EquipDef.EQUIP_INDEX)" },
    select = { "app.EquipTypeSelectPartsBase", "callbackSelect(via.gui.Control, via.gui.SelectItem, System.UInt32, System.Int32)" },
    decide = { "app.GUI080001EquipTypeSelect", "callbackDecide(via.gui.Control, via.gui.SelectItem, System.UInt32)" },
    other = { "app.GUI080001EquipTypeSelect", "callbackOtherFunc(ace.GUIDef.BUTTON_SLOT, via.gui.Control, via.gui.SelectItem, System.UInt32)" },
    resize = { "ace.cGUIInputCtrl_ItemsControlLink`2<app.GUIID.ID,app.GUIFunc.TYPE>", "changeItemNum(System.Int32, via.Uint2, via.Uint2, System.Boolean)" },
    grid_size = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "changeItemNumBase(via.gui.ScrollGrid, via.Uint2, via.Uint2, System.Boolean)" },
    item = { "ace.cGUIInputCtrl_ItemsControlLink`2<app.GUIID.ID,app.GUIFunc.TYPE>", "getItemFromListIndex(System.Int32, System.Int32)" },
    repeating = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "get_MoveAcrossGridsByRepeatInput()" },
    repeat_grid = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "set_MoveAcrossGridsByRepeatInput(System.Boolean)" },
    enable = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "changeItemEnabled(via.gui.SelectItem, System.Boolean)" },
    focusable = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "changeCanSelect(via.gui.SelectItem, System.Boolean)" },
    confirm = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "changeCanDecide(via.gui.SelectItem, System.Boolean)" },
    disable = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "setOtherSlotDisable(ace.GUIDef.BUTTON_SLOT, System.Boolean)" },
    disabled = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "isDisableOtherSlot(ace.GUIDef.BUTTON_SLOT)" },
    grid = { "via.gui.ItemsControlLink", "getGridIndex(via.gui.ItemsControl)" },
    frame = { "ace.cGUIParamFloat", "setValue(System.Single)" },
    hide = { "via.gui.PlayObject", "set_ForceInvisible(System.Boolean)" },
    show = { "via.gui.PlayObject", "set_Visible(System.Boolean)" },
    move = { "via.gui.TransformObject", "set_Position(via.vec3)" },
    text_position = { "via.gui.Text", "set_Position(via.vec3)" },
    icon = { "app.IconUtil", "setIconMaterial(via.gui.Control, app.IconDef.CATEGORY, System.Int32, app.ColorPreset.TYPE, System.Single)" },
    message = { "app.GUIBaseApp", "setMessageApp(via.gui.Text, System.Guid, System.Func`2<System.String,System.String>)" },
}

local MANTLE = core.enum("app.EquipDef.EQUIP_INDEX", "ASKILL")
local HUNTER = core.enum("app.ProcessingGUIDef.ProcessingCharacterType", "PL")
local EQUIP = core.enum("app.IconDef.CATEGORY", "EQUIP")
local NONE = core.enum("app.ColorPreset.TYPE", "I_NONE")
local opening, current

local function before(parts)
    local link = parts:get_field("_ItemControlLink")
    local grids = parts:get_field("_ScrollGrid")
    local grid = grids and grids:get_size() > 1 and grids:get_element(1)
    local slots = parts:call(API.slots)
    local input = parts:get_field("_MainInputControl")
    if not (link and grid and input and slots) then
        return
    end

    local count = slots:call("get_Count")
    local index = link:call(API.grid, grid)
    if index >= 0 then
        opening = {
            owner = parts:get_address(),
            input = input,
            grid = grid,
            index = index,
            count = count,
            offset = parts:call(API.contains, MANTLE) and 1 or 0,
            show = core.cfg.enabled and row.frames[count + 1] and not parts:call(API.preview),
        }
    end
end

local function resize(args)
    local ui = opening
    if not ui or not ui.show or ui.added or sdk.to_int64(args[2]) ~= ui.input:get_address()
        or sdk.to_int64(args[3]) & 0xffffffff ~= ui.index then
        return
    end

    for i = 4, 5 do
        local size = sdk.to_valuetype(args[i], "via.Uint2")
        if size:read_dword(0) ~= 1 or size:read_dword(4) ~= ui.offset then
            return
        end
    end

    local dims = menu.dims(1, ui.offset + 1)
    ui.input:call(API.grid_size, ui.grid, dims, dims, true)
    ui.added = true
    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function layout(ui, parts, count)
    local size = parts:get_field("_EquipMenuDisprayPlayFrame")
    local frame = row.frames[count] or 0
    if size and row.y[frame] then
        size:call(API.frame, frame)
        ui.grid:call(API.move, Vector3f.new(row.x, row.y[frame], 0))
    end
end

local function after(parts)
    local ui = opening
    opening = nil

    if not ui or ui.owner ~= parts:get_address() then
        return
    end

    if ui.added then
        ui.parts = parts
        current = ui
    end

    layout(ui, parts, ui.count + (ui.added and 1 or 0))

    if not ui.added then
        return
    end

    local item = ui.input:call(API.item, ui.offset, ui.index)
    if not item then
        return
    end

    ui.item = item:get_address()
    local owner = parts:get_field("_EquipChangeGUI")
    local icon = core.find_control(item, "PNL_ref_icon00")
    local label = core.find_control(item, "txt_EquipName")
    local part = core.find_control(item, "txt_PartName")
    if not (owner and icon and label and part) then
        return
    end

    local guid = ValueType.new(sdk.find_type_definition("System.Guid"))

    for i, word in ipairs(row.title) do
        guid:write_dword((i - 1) * 4, word)
    end

    owner:call(API.message, label, guid, nil)
    sdk.find_type_definition("app.IconUtil"):get_method(API.icon):call(nil, icon, EQUIP, row.icon, NONE, 1.0)
    part:call(API.show, false)
    label:call(API.text_position, Vector3f.new(row.text_x, row.text_y, 0))
    ui.repeat_before = ui.input:call(API.repeating)
    ui.input:call(API.repeat_grid, true)
    ui.input:call(API.enable, item, true)
    ui.input:call(API.confirm, item, false)
    ui.input:call(API.focusable, item, true)
    -- EquipTypeSelectPartsBase.onOpen sets ForceInvisible on surplus rows at 0x911b266.
    item:call(API.hide, false)
    item:call(API.show, true)
end

local function is_bracer(args, item)
    return current and sdk.to_int64(args[2]) == current.owner
        and (sdk.to_int64(args[item + 1]) & 0xffffffff == current.count or current.item and sdk.to_int64(args[item]) == current.item)
end

local function commands(ui, focus)
    if focus then
        if not ui.previous then
            ui.previous = { ui.input:call(API.disabled, 0), ui.input:call(API.disabled, 1) }
        end

        ui.input:call(API.disable, 0, true)
        ui.input:call(API.disable, 1, true)
    elseif ui.previous then
        ui.input:call(API.disable, 0, ui.previous[1])
        ui.input:call(API.disable, 1, ui.previous[2])
        ui.previous = nil
    end
end

local function loadouts(screen)
    local ui = current
    if not ui or screen:get_field("_EquipChangeType") ~= HUNTER then
        return
    end

    local parts = screen:call(API.parts)
    if not parts or parts:get_address() ~= ui.owner or parts:call(API.cursor) ~= ui.count then
        return
    end

    -- The loadout close callback indexes _CurrentDispEquipIndex with this cursor (0x6df3873).
    local index = screen:get_field("_SelectEquipIndex")
    if not index or not parts:call(API.contains, index) then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end

    parts:call(API.restore, index)
    commands(ui, false)
end

local function remove_row(ui)
    local parts = ui.parts
    local screen = parts:get_field("_EquipChangeGUI")
    local active = screen and screen:call(API.parts)
    if not active or active:get_address() ~= ui.owner then
        return
    end

    if parts:call(API.cursor) == ui.count then
        local index = screen:get_field("_SelectEquipIndex")
        if not index or not parts:call(API.contains, index) then
            index = parts:call(API.index, ui.count - 1)
        end

        parts:call(API.restore, index)
    end

    local item = ui.input:call(API.item, ui.offset, ui.index)
    if item and item:get_address() == ui.item then
        ui.input:call(API.focusable, item, false)
        item:call(API.hide, true)
    end

    local dims = menu.dims(1, ui.offset)
    ui.input:call(API.resize, ui.index, dims, dims, true)
    layout(ui, parts, ui.count)
end

local function clear()
    local ui = current
    opening, current = nil, nil

    if ui then
        commands(ui, false)

        if ui.repeat_before ~= nil then
            ui.input:call(API.repeat_grid, ui.repeat_before)
        end
    end
end

function equipment.install()
    modes.install()
    skills.install()
    local parts = sdk.find_type_definition("app.GUI080001EquipTypeSelect")
    local base = sdk.find_type_definition("app.EquipTypeSelectPartsBase")
    local input = sdk.find_type_definition("ace.cGUIInputCtrl_ItemsControlLink`2<app.GUIID.ID,app.GUIFunc.TYPE>")

    -- The extra row has no entry in the base game's _CurrentDispEquipIndex.
    sdk.hook(base:get_method(API.select), function(args)
        if current and sdk.to_int64(args[2]) == current.owner then
            local focus = is_bracer(args, 4)
            core.guard("equipment buttons", commands, current, focus)

            if focus then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end
    end)

    for method, item in pairs({ [API.decide] = 4, [API.other] = 5 }) do
        sdk.hook(parts:get_method(method), function(args)
            if is_bracer(args, item) then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end)
    end

    local screen = sdk.find_type_definition("app.GUI080001")
    sdk.hook(screen:get_method(API.loadouts), function(args)
        return core.guard("equipment loadouts", loadouts, sdk.to_managed_object(args[2]))
    end)

    sdk.hook(screen:get_method(API.close), function()
        skills.close()
        core.guard("equipment buttons", clear)
        core.guard("equipment close", modes.close)
    end)

    sdk.hook(parts:get_method(API.before), function(args)
        core.guard("equipment buttons", clear)
        thread.get_hook_storage().parts = sdk.to_managed_object(args[2])
    end, function(ret)

        core.guard("equipment grid", before, thread.get_hook_storage().parts)
        return ret
    end)

    sdk.hook(input:get_method(API.resize), function(args)
        if opening then
            return core.guard("equipment rows", resize, args)
        end
    end)

    sdk.hook(parts:get_method(API.after), function(args)
        thread.get_hook_storage().parts = sdk.to_managed_object(args[2])
    end, function(ret)

        core.guard("Boost Bracer slot", after, thread.get_hook_storage().parts)
        return ret
    end)

    re.on_script_reset(function()
        if current then
            core.guard("Bracer row", remove_row, current)
            core.guard("equipment buttons", clear)
        end
    end)
end

return equipment
