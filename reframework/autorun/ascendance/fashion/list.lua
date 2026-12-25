local core = require("ascendance.core")

local API = core.api {
    hunter_count = { "System.Collections.Generic.List`1<app.cGUIArmorSeriesListParts.ListDispInfo>", "get_Count()" },
    hunter_add = { "System.Collections.Generic.List`1<app.cGUIArmorSeriesListParts.ListDispInfo>", "Add(app.cGUIArmorSeriesListParts.ListDispInfo)" },
    otomo_count = { "System.Collections.Generic.List`1<app.OtEquipDef.EQUIP_DATA_ID>", "get_Count()" },
    otomo_add = { "System.Collections.Generic.List`1<app.OtEquipDef.EQUIP_DATA_ID>", "Add(app.OtEquipDef.EQUIP_DATA_ID)" },
    hunter_row = { "System.Collections.Generic.List`1<app.cGUIArmorSeriesListParts.ListDispInfo>", "get_Item(System.Int32)" },
    otomo_row = { "System.Collections.Generic.List`1<app.OtEquipDef.EQUIP_DATA_ID>", "get_Item(System.Int32)" },
    series = { "app.cGUIArmorSeriesListParts.ListDispInfo", "get_Series()" },
    gender = { "app.cGUIArmorSeriesListParts.ListDispInfo", "get_Gender()" },
    init = { "app.cGUIArmorSeriesListParts.ListDispInfo", ".ctor(app.ArmorDef.SERIES, app.CharacterDef.GENDER, System.Boolean)" },
    layout = { "app.cGUIArmorSeriesListParts.ListDispInfo", "set_Type(app.cGUIArmorSeriesListParts.ListRowDispType)" },
    index = { "via.gui.SelectItem", "get_ListIndex()" },
    message = { "via.gui.Text", "set_Message(System.String)" },
    visible = { "via.gui.PlayObject", "set_Visible(System.Boolean)" },
    enable = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "changeItemEnabled(via.gui.SelectItem, System.Boolean)" },
    decide = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "changeCanDecide(via.gui.SelectItem, System.Boolean)" },
    select = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "changeCanSelect(via.gui.SelectItem, System.Boolean)" },
    hunter_data = { "app.ArmorDef", "OuterArmorData(app.ArmorDef.ARMOR_PARTS, app.ArmorDef.SERIES)" },
    otomo_data = { "app.OtEquipDef", "OuterArmorData(app.OtEquipDef.EQUIP_TYPE, app.OtEquipDef.EQUIP_DATA_ID)" },
    preview = { "app.GUI080200", "setEnableEquipPreview(System.Boolean)" },
    armor = { "app.cGUIEquipPreviewParts", "setOuterArmor(app.user_data.OuterArmorData.cData, app.CharacterDef.GENDER, System.Boolean)" },
    cat = { "app.cGUIEquipPreviewParts", "setOtomoOuterArmor(app.user_data.OtomoOuterArmorData.cData, System.Boolean)" },
    hunter_overview = { "app.GUI080200", "get__HunterOverview()" },
    otomo_overview = { "app.GUI080200", "get__OtomoOverview()" },
    hunter_slot = { "app.EquipAppearanceHunterOverviewPartsBase", "getItem(app.EquipAppearanceHunterOverviewPartsBase.EQUIP_TYPE, app.EquipAppearanceHunterOverviewPartsBase.COLUMN_TYPE)" },
    otomo_slot = { "app.EquipAppearanceOtomoOverviewPartsBase", "getItem(app.EquipAppearanceOtomoOverviewPartsBase.EQUIP_TYPE, app.EquipAppearanceOtomoOverviewPartsBase.COLUMN_TYPE)" },
    hunter_display = { "app.EquipAppearanceHunterOverviewPartsBase", "updateValues(System.Boolean)" },
    otomo_display = { "app.EquipAppearanceOtomoOverviewPartsBase", "updateValues(System.Boolean)" },
    rare = { "app.ItemUtil", "getRareColorPresetType(app.ItemDef.RARE)" },
    color = { "app.IconUtil", "setColor(via.gui.Control, app.ColorPreset.TYPE, app.IconDef.OBJECT_TYPE)" },
    hunter_glyph = { "app.IconUtil", "setOuterArmorIcon(via.gui.Panel, via.gui.Panel, app.user_data.OuterArmorData.cData, app.IconDef.OBJECT_TYPE)" },
    otomo_glyph = { "app.IconUtil", "setOtomoArmorIcon(via.gui.Panel, via.gui.Panel, app.user_data.OtomoOuterArmorData.cData, app.IconDef.OBJECT_TYPE, System.Boolean)" },
    clear = { "app.IconUtil", "clearIconAdd(via.gui.Panel)" },
    add = { "app.IconUtil", "setAddPartsType(via.gui.Panel, app.IconDef.AddIcon)" },
    hunter_outer = { "app.savedata.cEquipParam", "get_OuterArmorCurrent()" },
    otomo_outer = { "app.savedata.cEquipParam", "get_OtOuterArmorCurrent()" },
    hunter_current = { "app.savedata.cOuterArmorSet", "getPart(app.ArmorDef.ARMOR_PARTS)" },
    otomo_current = { "app.savedata.cOtOuterArmorSet", "getPart(app.OtEquipDef.EQUIP_TYPE)" },
    match = { "app.savedata.cOuterArmorParam", "isMatch(app.ArmorDef.SERIES, app.CharacterDef.GENDER)" },
    hunter_owned = { "app.EquipUtil", "isHaveOuterArmor(app.ArmorDef.SERIES, app.ArmorDef.ARMOR_PARTS, app.CharacterDef.GENDER, System.Int32)" },
    otomo_owned = { "app.EquipUtil_Otomo", "isHaveOuterArmor(app.OtEquipDef.EQUIP_TYPE, app.OtEquipDef.EQUIP_DATA_ID, System.Int32)" },
    weapon_owned = { "app.EquipUtil_Otomo", "isHaveOuterWeapon(app.OtEquipDef.EQUIP_DATA_ID, System.Int32)" },
    weapon_current = { "app.EquipUtil_Otomo", "getCurrentOuterWeapon(System.Int32)" },
    hunter_set = { "app.ArmorDef", "IsOneSet(app.ArmorDef.SERIES)" },
    otomo_set = { "app.OtEquipDef", "IsOneSet(app.OtEquipDef.EQUIP_DATA_ID)" },
}

local language = sdk.find_type_definition("via.gui.GUISystem"):get_method("get_MessageLanguage()")
local check = core.enum("app.IconDef.AddIcon", "CHECK")
local header = core.enum("app.cGUIArmorSeriesListParts.ListRowDispType", "EquipWithSeriesName")
local next_row = core.enum("app.cGUIArmorSeriesListParts.ListRowDispType", "Equip")
local all = core.enum("app.GUI080200HunterOuterEquipList.FilterType", "ALL")
local type1 = core.enum("app.GUI080200HunterOuterEquipList.FilterType", "TYPE1")
local type2 = core.enum("app.GUI080200HunterOuterEquipList.FilterType", "TYPE2")
local beta = core.enum("app.GUI080200HunterOuterEquipList.AlphaBetaFilterType", "BETA")
local helm = core.enum("app.OtEquipDef.EQUIP_TYPE", "HELM")
local weapon = core.enum("app.OtEquipDef.EQUIP_TYPE", "WEAPON")
local material = core.enum("app.IconDef.OBJECT_TYPE", "MATERIAL")

local begin = {
    hunter = core.enum("app.EquipAppearanceHunterOverviewPartsBase.EQUIP_TYPE", "HELM"),
    otomo = core.enum("app.EquipAppearanceOtomoOverviewPartsBase.EQUIP_TYPE", "HEAD"),
}

local column = {
    hunter = core.enum("app.EquipAppearanceHunterOverviewPartsBase.COLUMN_TYPE", "ICON"),
    otomo = core.enum("app.EquipAppearanceOtomoOverviewPartsBase.COLUMN_TYPE", "ICON"),
}

local utility = sdk.find_type_definition("app.IconUtil")
local rare = sdk.find_type_definition("app.ItemUtil"):get_method(API.rare)
local color = utility:get_method(API.color)
local hunter_glyph = utility:get_method(API.hunter_glyph)
local otomo_glyph = utility:get_method(API.otomo_glyph)
local clear = utility:get_method(API.clear)
local mark = utility:get_method(API.add)

-- The first complete rows in the base game's two OuterArmorData tables supply the native part icons and preview poses.
local hunter_id = core.enum("app.ArmorDef.SERIES", "ID_037")
local otomo_id = core.enum("app.OtEquipDef.EQUIP_DATA_ID", "ID_022")
local hunter_data = sdk.find_type_definition("app.ArmorDef"):get_method(API.hunter_data)
local otomo_data = sdk.find_type_definition("app.OtEquipDef"):get_method(API.otomo_data)
local hunter_set = sdk.find_type_definition("app.ArmorDef"):get_method(API.hunter_set)
local otomo_set = sdk.find_type_definition("app.OtEquipDef"):get_method(API.otomo_set)
local hunter_owned = sdk.find_type_definition("app.EquipUtil"):get_method(API.hunter_owned)
local cat = sdk.find_type_definition("app.EquipUtil_Otomo")
local otomo_owned = cat:get_method(API.otomo_owned)
local weapon_owned = cat:get_method(API.weapon_owned)
local weapon_current = cat:get_method(API.weapon_current)
local f, menu

local function entry(kind, part)
    if kind == "hunter" then
        return hunter_data:call(nil, part, hunter_id)
    end

    return otomo_data:call(nil, part + helm, otomo_id)
end

local function label(object, name)
    if object and name then
        object:call(API.message, name[language:call(nil)] or name[1])
    end
end

local function add(kind, state)
    local object = state.object
    local p = menu.open(object:get_field("_EquipAppearance"))
    if not p then
        return
    end

    local list = { kind = kind, object = object, rows = {}, ids = {}, positions = {} }
    p.lists[kind] = list
    local hunter = kind == "hunter"
    local items = object:get_field(hunter and "_DispInfoList" or "_RowSeries")
    list.first = items:call(API[kind .. "_count"])

    if not f.active() or hunter and object:get_field("_CurrentFilterAlphaBetaType") == beta then
        return
    end

    local filter = hunter and object:get_field("_CurrentFilterType")
    local previous

    for _, row in ipairs(f.data[kind]) do
        local visible = not hunter or filter == all or filter == (row.variant == 0 and type1 or type2)
        if visible then
            local index = items:call(API[kind .. "_count"])

            if hunter then
                local info = sdk.create_instance("app.cGUIArmorSeriesListParts.ListDispInfo", true):add_ref()
                info:call(API.init, hunter_id, row.variant, false)
                info:call(API.layout, previous == row.series and next_row or header)
                list.ids[info:get_address()] = row
                items:call(API.hunter_add, info)
                info:release()
                previous = row.series
            else
                items:call(API.otomo_add, otomo_id)
            end

            list.rows[index] = row
            list.positions[row] = index
        end
    end
end

local function base_cursor(list, row)
    local hunter = list.kind == "hunter"
    local items = list.object:get_field(hunter and "_DispInfoList" or "_RowSeries")

    for i = list.first - 1, 0, -1 do
        local item = items:call(API[list.kind .. "_row"], i)

        if hunter then
            if item:call(API.series) == hunter_id and item:call(API.gender) == row.variant then
                return i
            end
        elseif item == otomo_id then
            return i
        end
    end

    return hunter and 0xffffffff or 0
end

local function underlying(list, number, part)
    local kind = list.kind
    local choices = f.equipment.choices(kind)
    if not choices or not next(choices) then
        return
    end

    local hunter = kind == "hunter"

    if not number or number < 0 or not list.first or number >= list.first then
        return
    end

    if part and (part < 0 or part >= #f.equipment.parts[kind]) then
        return
    end

    local items = list.object:get_field(hunter and "_DispInfoList" or "_RowSeries")
    local item = items:call(API[kind .. "_row"], number)
    local equip = f.equipment.equip()
    local outer = equip and equip:call(API[kind .. "_outer"])
    if not item or not outer then
        return
    end

    local series = hunter and item:call(API.series) or item
    local gender = hunter and item:call(API.gender)
    local whole = not part or (hunter and hunter_set or otomo_set):call(nil, series)

    if not hunter and not part and otomo_data:call(nil, weapon, series) and weapon_owned:call(nil, series, -1)
        and weapon_current:call(nil, -1) ~= series then
        return
    end

    -- decide toggles the owned pieces when all of them match (0x46ed83d, 0x7c7c0a8).
    local covered = {}
    local parts = f.equipment.parts[kind]
    for i = whole and 0 or part, whole and #parts - 1 or part do
        local eligible = not whole

        if whole and hunter then
            eligible = hunter_data:call(nil, i, series) and hunter_owned:call(nil, series, i, gender, -1)
        elseif whole then
            eligible = otomo_data:call(nil, i + helm, series) and otomo_owned:call(nil, i + helm, series, -1)
        end

        if eligible then
            local current = outer:call(API[kind .. "_current"], hunter and i or i + helm)
            if hunter and (not current or not current:call(API.match, series, gender)) or not hunter and current ~= series then
                return
            end

            if f.equipment.selected(kind, choices, i) then
                covered[parts[i + 1]] = true
            end
        end
    end

    return next(covered) and covered or nil
end

local function cursor(kind, state)
    local list = f.preview and f.preview.lists[kind]
    local indexes = list and core.same(list.object, state.object) and list.object:get_field("_CursorRowIndexes")
    if not indexes or not next(list.rows) then
        return
    end

    -- Both menus keep the last matching row, including rows sharing a base icon.
    local choices = f.equipment.choices(kind)

    for i = 0, indexes:get_size() - 1 do
        local part = kind == "hunter" and i or i - helm
        local key = f.equipment.parts[kind][part + 1]
        local selected = key and f.equipment.selected(kind, choices, part)
        local offset = 0x20 + i * 4
        local row = list.rows[indexes:read_dword(offset)]

        if list.positions[selected] then
            indexes:write_dword(offset, list.positions[selected])
        elseif row then
            indexes:write_dword(offset, base_cursor(list, row))
        end
    end
end

local function start(args, state)
    state.object = sdk.to_managed_object(args[2])
end

local function visible(args, state)
    local list = menu.current("hunter", args)
    if list and list.ids[sdk.to_int64(args[3])] then
        state.visible = true
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function set_visible(parent, path, value)
    local control = core.find_control(parent, path)
    if control then
        control:call(API.visible, value)
    end
end

local function glyph(kind, row, part, main, extra)
    local data = entry(kind, part)
    if not main or not data then
        return
    end

    if kind == "hunter" then
        hunter_glyph:call(nil, main, extra, data, material)
    else
        otomo_glyph:call(nil, main, extra, data, material, false)
    end

    color:call(nil, main, rare:call(nil, row.rare), material)

    if extra then
        clear:call(nil, extra)

        if menu.equipped(kind, row, part) then
            mark:call(nil, extra, check)
        end
    end
end

local function icon(list, row, part, grid)
    local main = core.find_control(grid, "PNL_item00/PNL_ref_icon00")
    local extra = core.find_control(grid, "PNL_item00/PNL_ref_iconAdd")
    glyph(list.kind, row, part, main, extra)
    set_visible(grid, "PNL_ref_newMark", true)

    if list.kind == "hunter" then
        set_visible(grid, "PNL_ref_FavoriteIcon", false)
    end
end

local function render(state)
    if state.covered then
        local extra = core.find_control(state.item, "PNL_FluentSize/PNL_Grid00/PNL_item00/PNL_ref_iconAdd")
        if extra then
            clear:call(nil, extra)
        end

        return
    end

    local list = state.list
    if not list then
        return
    end

    local item, row, part = state.item, state.row, state.part
    local input = list.object:get_field("_MainInputControl")
    local valid = not part or row.parts[part + 1] ~= nil

    if input then
        input:call(API.enable, item, valid)
        input:call(API.select, item, valid)
        input:call(API.decide, item, valid and f.active())
    end

    local cell = core.find_control(item, "PNL_FluentSize")

    if not valid then
        set_visible(cell, "PNL_Grid00/PNL_item00", false)
        set_visible(cell, "PNL_Grid00/PNL_ref_newMark", false)
        return
    end

    if list.kind == "hunter" then
        label(core.find_control(cell, "PNL_EquipNameHead00/txt_EquipNameHead"), row.name)
    else
        label(core.find_control(cell, "PNL_Grid01/txt_eSeries"), row.name)
    end

    if part and row.parts[part + 1] then
        icon(list, row, part, core.find_control(cell, "PNL_Grid00"))
    end
end

local function before_item(kind, args, state)
    local list = menu.current(kind, args)
    if list then
        local item = sdk.to_managed_object(args[3])
        local row, part = menu.item(list, item and item:call(API.index))
        if row then
            state.list, state.item, state.row, state.part = list, item, row, part
        elseif part and f.equipment.parts[kind][part + 1] and f.equipment.selected(kind, f.equipment.choices(kind), part) then
            state.covered, state.item = true, item
        end
    end
end

local function preview(list, row, part, allowed)
    local p = f.preview
    local data = allowed and part and row.parts[part + 1] and entry(list.kind, part)
    p.gui:call(API.preview, data ~= nil and data ~= false)

    if not data or not p.view then
        return
    end

    if list.kind == "hunter" then
        p.view:call(API.armor, data, row.variant, true)
    else
        p.view:call(API.cat, data, true)
    end

    label(p.view:get_field("_EquipNameText"), row.parts[part + 1])
end

local function overview(kind)
    return f.preview and f.preview.gui:call(API[kind .. "_overview"])
end

local function display(kind, panel)
    local chosen = f.equipment.choices(kind)
    if not panel or not chosen or not next(chosen) or not panel:get_field("_ItemGrid") then
        return
    end

    for part = 0, #f.equipment.parts[kind] - 1 do
        local row = f.equipment.selected(kind, chosen, part)
        if row then
            local item = panel:call(API[kind .. "_slot"], begin[kind] + part, column[kind])
            local text = core.find_control(item, "PNL_txt/txt_EquipName")
            label(text, row.parts[part + 1])
            glyph(kind, row, part, core.find_control(item, "PNL_ref_icon00"))
        end
    end
end

local function refresh(kind)
    local panel = overview(kind)
    if panel and panel:get_field("_ItemGrid") then
        panel:call(API[kind .. "_display"], false)
    end
end

local function after_display(state)
    if state.panel then
        display(state.kind, state.panel)
    end
end

local function before_display(kind, args, state)
    local panel = overview(kind)
    if panel and panel:get_address() == sdk.to_int64(args[2]) then
        state.panel, state.kind = panel, kind
    end
end

return function(fashion, armor)
    f, menu = fashion, armor
    f.hook({ "app.GUI080200HunterOuterEquipList", "setupArmorSeriesCore()" }, start, function(state)
        add("hunter", state)
    end)

    f.hook({ "app.GUI080200OtomoOuterEquipList", "setupRowInfoCore()" }, start, function(state)
        add("otomo", state)
    end)

    f.hook({ "app.GUI080200HunterOuterEquipList", "setupCursorStartRowIndexes()" }, start, function(state)
        cursor("hunter", state)
    end)

    f.hook({ "app.GUI080200OtomoOuterEquipList", "setupCursorStartRowIndexes()" }, start, function(state)
        cursor("otomo", state)
    end)

    f.hook({ "app.GUI080200HunterOuterEquipList", "isVisibleItem(app.cGUIArmorSeriesListParts.ListDispInfo, app.ArmorDef.ARMOR_PARTS)" }, visible, function(state)
        if state.visible then
            return sdk.to_ptr(1)
        end
    end)

    f.hook({ "app.cGUIArmorSeriesListParts", "selectItemSetup(via.gui.SelectItem)" }, function(args, state)
        before_item("hunter", args, state)
    end, render)

    f.hook({ "app.OtomoEquipListGUIBase", "updateItem(via.gui.SelectItem)" }, function(args, state)
        before_item("otomo", args, state)
    end, render)

    f.hook({ "app.EquipAppearanceHunterOverviewPartsBase", "updateValues(System.Boolean)" }, function(args, state)
        before_display("hunter", args, state)
    end, after_display)

    f.hook({ "app.EquipAppearanceOtomoOverviewPartsBase", "updateValues(System.Boolean)" }, function(args, state)
        before_display("otomo", args, state)
    end, after_display)

    return { preview = preview, refresh = refresh, underlying = underlying }
end
