local core = require("ascendance.core")

local API = core.api {
    mode = { "app.GUI080200", "get_Mode()" },
    preview = { "app.GUI080200", "get__EquipPreviewParts()" },
    controller = { "app.cGUIEquipPreviewParts", "get_EquipPreviewController()" },
    hunter = { "app.cEquipPreviewController", "get_HunterDoll()" },
    otomo = { "app.cEquipPreviewController", "get_OtomoDoll()" },
    control = { "app.OtomoDoll", "get_CharaMakeController()" },
    hunter_row = { "app.cGUIArmorSeriesListParts", "getDispInfoIndex(System.Int32)" },
    otomo_row = { "app.OtomoEquipListGUIBase", "getRowIndex(System.Int32)" },
    hunter_set = { "app.cGUIArmorSeriesListParts", "getIsSeriesItem(System.Int32)" },
    otomo_set = { "app.OtomoEquipListGUIBase", "getIsSeriesItem(System.Int32)" },
    hunter_part = { "app.cGUIArmorSeriesListParts", "getParts(System.Int32)" },
    otomo_part = { "app.OtomoEquipListGUIBase", "getColumnType(System.Int32)" },
    index = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "getSelectedIndex()" },
    select = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "requestSelectIndex(System.Int32, System.Int32)" },
    active = { "app.EquipGUIPartsBase", "get__IsActive()" },
    hunter_refresh = { "app.cGUIArmorSeriesListParts", "updateSelectItemAll()" },
    otomo_refresh = { "app.OtomoEquipListGUIBase", "updateItems()" },
    hunter_setup = { "app.cGUIArmorSeriesListParts", "setupArmorSeries()" },
    otomo_setup = { "app.OtomoEquipListGUIBase", "setupRowInfo()" },
}

local normal = core.enum("app.GUI080200.MODE", "DEFAULT")
local helm = core.enum("app.OtEquipDef.EQUIP_TYPE", "HELM")
local empty = core.enum("app.cGUIEquipPreviewParts.PREVIEW_TYPE", "MAX")
local f, eq, menu

local function current(kind, args)
    local list = f.preview and f.preview.lists[kind]
    if list and list.object:get_address() == sdk.to_int64(args[2]) then
        return list
    end
end

local function item(list, index)
    if not list or not index or index < 0 or index >= 0x7fffffff then
        return
    end

    local object, kind = list.object, list.kind
    local number = object:call(API[kind .. "_row"], index)
    local row = list.rows[number]

    if object:call(API[kind .. "_set"], index) then
        return row, nil, number
    end

    local part = object:call(API[kind .. "_part"], index)

    if kind == "otomo" then
        part = part - helm
    end

    return row, part, number
end

local function selected(list)
    local input = list and list.object:get_field("_MainInputControl")
    return item(list, input and input:call(API.index))
end

local function bind(p)
    local view = p.gui:call(API.preview)
    local control = view and view:call(API.controller)
    p.view = view
    p.doll = control and control:call(API.hunter)
    p.cat = control and control:call(API.otomo)
    p.controller = f.doll(p.doll)
    p.cat_controller = p.cat and p.cat:call(API.control)
end

local function preview_row(p, row, part)
    if p.view and (row or p.last) and (row ~= p.last or part ~= p.part) then
        -- setOuterArmor caches the base ID and gender (0x8712bb4).
        p.view:set_field("_CurrentType", empty)
    end

    p.last, p.part = row, part
end

local function restore(kind)
    local p = f.preview
    local profile = p and f.profile(p.slot)

    if p then
        p.trying[kind] = nil
        p[kind] = f.copy(profile and profile[kind])
    end
end

local function open(gui)
    if not gui or gui:call(API.mode) ~= normal then
        return
    end

    local p = f.preview
    if not p or not core.same(p.gui, gui) then
        local slot = f.slot()
        if not slot then
            return
        end

        p = { gui = gui, lists = {}, trying = {}, slot = slot }
        f.preview = p
        restore("hunter")
        restore("otomo")
    end

    bind(p)
    return p
end

local function visit(kind, part, callback)
    for i, key in ipairs(eq.parts[kind]) do
        if not part or i - 1 == part then
            callback(key)
        end
    end
end

local function equipped(kind, row, part)
    local profile = f.profile(f.preview.slot)
    local old = profile and profile[kind]
    local match = true

    visit(kind, part, function(key)
        match = match and old and old[key] == row.id
    end)

    return match
end

local function change(kind, part, row, covered)
    local p = f.preview
    if not p or not f.active() or p.slot ~= f.slot() then
        return
    end

    local profile = f.profile(p.slot)
    local old = profile and profile[kind]
    local choices = f.copy(old)
    local id = row and row.id

    if row and equipped(kind, row, part) then
        id = nil
    end

    local changed = false

    visit(kind, part, function(key)
        if (not covered or covered[key]) and choices[key] ~= id then
            choices[key] = id
            changed = true
        end
    end)

    if changed then
        f.save(p.slot, kind, choices)
        f.queue_layers(kind, old, choices)
    elseif not p.last then
        return
    end

    p.trying[kind] = nil
    p[kind] = choices

    if (row or covered or p.last) and (not id or p.last ~= row or p.part ~= part) then
        preview_row(p)
        menu.display.preview()
    end

    local list = p.lists[kind]
    if changed and (row or covered) and list then
        list.object:call(API[kind .. "_refresh"])
        menu.display.refresh(kind)
    end
end

local function decide(kind, args, pos)
    local list = current(kind, args)
    local row, part, number = item(list, sdk.to_int64(args[pos]) & 0xffffffff)
    local covered = not row and list and menu.display.underlying(list, number, part)
    if row or covered then
        core.guard("layered armor choice", change, kind, row and part, row, covered)
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function preview(kind, args, state)
    local list = current(kind, args)
    if not list then
        return
    end

    local row, part = selected(list)
    local p = f.preview
    restore(kind)

    if not row then
        preview_row(p)

        if list.object:get_field("_IsPreviewAllowed") then
            visit(kind, part, function(key)
                p[kind][key] = nil
            end)
        end

        state.menu = p
        return
    end

    if list.object:call(API.active) and f.active() then
        core.guard("layered armor preview", function()
            bind(p)
            local allowed = list.object:get_field("_IsPreviewAllowed")
            preview_row(p, allowed and row, part)

            if allowed then
                p.trying[kind] = part

                visit(kind, part, function(key)
                    p[kind][key] = row.id
                end)
            end

            menu.display.preview(list, row, part, allowed)
            bind(p)
        end)
    end

    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function after_preview(state)
    if state.menu and state.menu == f.preview then
        bind(state.menu)
    end
end

local function checked(kind, args)
    if selected(current(kind, args)) then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function activate(kind, args)
    local list = current(kind, args)
    if list and list.stale then
        list.object:call(API[kind .. "_setup"])
    end
end

local function rebuild()
    local p = f.preview
    if not p then
        return
    end

    if p.last and not f.active() then
        menu.display.preview()
    end

    preview_row(p)

    for kind, list in pairs(p.lists) do
        restore(kind)
        menu.display.refresh(kind)

        if list.object:call(API.active) then
            local input = list.object:get_field("_MainInputControl")
            if input and selected(list) then
                input:call(API.select, 0, -1)
            end

            list.object:call(API[kind .. "_setup"])
        else
            list.stale = true
        end
    end
end

return function(fashion)
    f, eq = fashion, fashion.equipment
    menu = { item = item, current = current, open = open, equipped = equipped }
    menu.display = require("ascendance.fashion.list")(f, menu)
    f.restore_layers = rebuild

    f.hook({ "app.GUI080200", "onOpen()" }, function(args, state)
        state.gui = sdk.to_managed_object(args[2])
        if f.active() and state.gui:call(API.mode) == normal then
            f.load("PlayerArmorList")
            f.load("OtomoEquipList")
        end
    end, function(state)

        if open(state.gui) and f.profile() then
            for kind in pairs(eq.parts) do
                local choices = eq.choices(kind)
                if choices and next(choices) then
                    menu.display.refresh(kind)
                end
            end
        end
    end)

    f.hook({ "app.GUI080200", "onCloseApp()" }, function(args)
        if f.preview and f.preview.gui:get_address() == sdk.to_int64(args[2]) then
            f.preview = nil
        end
    end)

    f.hook({ "app.cEquipPreviewController", "<start>b__48_0(via.GameObject)" }, function(args, state)
        local p = f.preview
        local control = p and p.view and p.view:call(API.controller)
        if control and control:get_address() == sdk.to_int64(args[2]) then
            state.menu = p
        end
    end, after_preview)

    f.hook({ "app.GUI080200HunterOuterEquipList", "updatePreview()" }, function(args, state)
        return preview("hunter", args, state)
    end, after_preview)

    f.hook({ "app.GUI080200OtomoOuterEquipList", "updatePreview()" }, function(args, state)
        return preview("otomo", args, state)
    end, after_preview)

    f.hook({ "app.GUI080200HunterOuterEquipList", "updateCheckedOuterArmor()" }, function(args)
        return checked("hunter", args)
    end)

    f.hook({ "app.GUI080200OtomoOuterEquipList", "updateCheckedOtomoOuterArmor()" }, function(args)
        return checked("otomo", args)
    end)

    f.hook({ "app.GUI080200HunterOuterEquipList", "callbackDecide(via.gui.Control, via.gui.SelectItem, System.UInt32)" }, function(args)
        return decide("hunter", args, 5)
    end)

    f.hook({ "app.GUI080200OtomoOuterEquipList", "callbackDecide(via.gui.Control, via.gui.SelectItem, System.UInt32)" }, function(args)
        return decide("otomo", args, 5)
    end)

    f.hook({ "app.GUI080200HunterOuterEquipList", "decide(System.Int32)" }, function(args)
        return decide("hunter", args, 3)
    end)

    f.hook({ "app.GUI080200OtomoOuterEquipList", "decide(System.Int32)" }, function(args)
        return decide("otomo", args, 3)
    end)

    f.hook({ "app.GUI080200HunterOuterEquipList", "activateCallback()" }, function(args)
        activate("hunter", args)
    end)

    f.hook({ "app.GUI080200OtomoOuterEquipList", "activateCallback()" }, function(args)
        activate("otomo", args)
    end)

    f.hook({ "app.GUI080200HunterOuterEquipList", "deactivateCallback()" }, function()
        restore("hunter")

        if f.preview then
            preview_row(f.preview)
        end
    end)

    f.hook({ "app.GUI080200OtomoOuterEquipList", "deactivateCallback()" }, function()
        restore("otomo")

        if f.preview then
            preview_row(f.preview)
        end
    end)

    f.hook({
        "app.GUI080200HunterOverview.<>c__DisplayClass12_0",
        "<callbackDecide>b__0(app.ArmorDef.ARMOR_PARTS, app.ArmorDef.SERIES, app.CharacterDef.GENDER)"
    }, function(args)

        change("hunter", sdk.to_int64(args[3]) & 0xffffffff)
    end)

    f.hook({ "app.GUI080200OtomoOverview", "<callbackDecide>b__11_0(app.OtEquipDef.EQUIP_TYPE, app.OtEquipDef.EQUIP_DATA_ID)" }, function(args)
        change("otomo", (sdk.to_int64(args[3]) & 0xffffffff) - helm)
    end)

    f.hook({ "app.GUI080200.<>c", "<resetHunterOuterEquip>b__91_0(System.Object, ace.GUIBaseCore)" }, function(args)
        if f.preview and f.preview.gui:get_address() == sdk.to_int64(args[4]) then
            change("hunter")
        end
    end)

    f.hook({ "app.GUI080200OtomoOuterEquipList", "<requestSubMenu>b__19_0()" }, function(args)
        if current("otomo", args) then
            change("otomo")
        end
    end)
end
