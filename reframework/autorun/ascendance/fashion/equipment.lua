local core = require("ascendance.core")

local API = core.api {
    count = { "System.Collections.Generic.List`1<app.user_data.PlayerArmorList.cData>", "get_Count()" },
    path = { "via.Prefab", "get_Path()" },
    otomo_parts = { "app.user_data.OtomoEquipList.cData", "get_PartsPrefabs()" },
    xy = { "app.user_data.PlayerArmorList", "getMaleData(System.Int32)" },
    xx = { "app.user_data.PlayerArmorList", "getFemaleData(System.Int32)" },
    package = { "app.user_data.PlayerArmorList.cData", "get_ArmorPackage()" },
    part = { "app.cArmorSetPackage", "getPartsPrefab(app.ArmorDef.ARMOR_PARTS)" },
    visual = { "app.cArmorSetPackage", "get_VisualParam()" },
    base = { "app.user_data.PlayerArmorVisualParam", "get_BaseParam()" },
    hash = { "app.characteredit.protagonist.cBaseStyleSeriesPairEdit", "get__PartRegionNameHash()" },
    head_hash = { "app.characteredit.felyne.cHeadEquip", "get__PartRegionNameHash()" },
    body_hash = { "app.characteredit.felyne.cBodyEquip", "get__PartRegionNameHash()" },
    master = { "app.OtomoManager", "getMasterOtomoManagedControl()" },
    info = { "app.OtomoManager.cOtomoManageControl", "get_OtomoManagedInfo()" },
    character = { "app.cOtomoManageInfo", "get_Character()" },
    control = { "app.OtomoCharacter", "get_CharaMakeController()" },
    setup = { "app.HunterDoll", "requirePartsSetup()" },
    editor = { "app.HunterDoll", "get_CharaMakeHunterController()" },
    visible = { "app.mcCharaMakeSceneHunterController", "get_IsArmorVisible()" },
    cat_setup = { "app.OtomoDoll", "requirePartsSetup()" },
    user = { "app.SaveDataManager", "getCurrentUserSaveData()" },
    slot = { "app.SaveDataManager", "getUserSaveData(System.Int32)" },
    system = { "app.SaveDataManager", "get_SystemSaveData()" },
    common = { "app.savedata.cSystemSaveParam", "get_SystemCommon()" },
    equipment = { "app.savedata.cUserSaveParam", "get_Equip()" },
    hunter_visible = { "app.savedata.cEquipParam", "get_EquipVisible()" },
    otomo_visible = { "app.savedata.cEquipParam", "get_OtEquipVisible()" },
    shown = { "app.savedata.cEquipVisible", "isVisibleArmor(app.ArmorDef.ARMOR_PARTS)" },
    bits = { "app.savedata.cOtEquipVisible", "get_VisibleBits()" },
    on = { "ace.Bitset", "isOn(System.Int32)" },
}

local f
local xx = core.enum("app.characteredit.Definition.PHYSIQUE_STYLE", "XX")
local slinger = core.enum("app.ArmorDef.ARMOR_PARTS", "SLINGER")
local arms = core.enum("app.ArmorDef.ARMOR_PARTS", "ARM")
local count = core.enum("app.ArmorDef.ARMOR_PARTS", "MAX")
local high = core.enum("app.ItemDef.RARE", "RARE4")
local full_body = core.enum("app.ArmorDef.FULL_BODY_ARMOR_TYPE", "ID_070")
local switches = {}
local titles = {}
local packages = { xy = {}, xx = {} }
local parts = { hunter = { "Helm", "Chest", "Arms", "Waist", "Legs" }, otomo = { "HeadEquip", "BodyEquip" } }
local fields = { hunter = { "_Helm", "_Chest", "_Arms", "_Waist", "_Legs", "_Slinger" }, otomo = { "_HeadEquip", "_BodyEquip" } }
local rows = { hunter = {}, otomo = {} }

local function selected(kind, choices, part)
    -- ArmorUtil.getArmorSetIDWholeBody (beta 0x98fb0d0) takes the slinger from the arms.
    if kind == "hunter" and part == slinger then
        part = arms
    end

    return choices and rows[kind][choices[parts[kind][part + 1]]]
end

local function choices(kind, preview)
    if not f.active() then
        return
    end

    if preview and f.preview then
        return f.preview[kind]
    end

    local profile = f.profile()
    return profile and profile[kind]
end

local function equip()
    local manager = sdk.get_managed_singleton("app.SaveDataManager")
    local user = manager and manager:call(API.user)
    return user and user:call(API.equipment)
end

local function worn(kind, chosen, part, preview, equipment)
    local row = selected(kind, chosen, part)

    if kind == "hunter" and part == slinger then
        part = arms
    end

    if not row or preview and f.preview.trying[kind] == part then
        return row
    end

    local current = equipment or equip()
    local visible = current and current:call(API[kind .. "_visible"])
    if not visible then
        return row
    end

    if kind == "hunter" then
        return visible:call(API.shown, part) and row or nil
    end

    local bits = visible:call(API.bits)
    return (not bits or bits:call(API.on, part)) and row or nil
end

local function valid(file)
    local path = file and file:call(API.path)
    return path and path ~= ""
end

local function armor(row, female)
    local key = female and "xx" or "xy"
    local cache = packages[key]
    if not row or cache[row] then
        return cache[row]
    end

    -- getMaleData dereferences _DataList before checking the index (0x53d848a).
    local catalog = f.load("PlayerArmorList")
    local records = catalog and catalog:get_field(female and "_FemaleDataList" or "_DataList")
    if not records or records:call(API.count) < row.ordinal then
        return
    end

    local entry = catalog:call(API[key], row.ordinal - 1)
    if not entry or entry:get_field("_ArmorID") ~= row.model or entry:get_field("_ArmorSubID") ~= row.sub then
        return
    end

    local package = entry:call(API.package)
    local files = package and package:get_field("_PartsPrefabs")
    if not files or files:get_size() ~= count then
        return
    end

    for part = 0, count - 1 do
        if not valid(files:get_element(part)) then
            return
        end
    end

    cache[row] = package
    return package
end

local function prefab(kind, row, part, female)
    if not row then
        return
    end

    if kind == "hunter" then
        local package = armor(row, female)
        return package and package:call(API.part, part)
    end

    local catalog = f.load("OtomoEquipList")
    local items = catalog and catalog:get_field("_DataList")
    local entry = items and items:get_size() >= row.ordinal and items:get_element(row.ordinal - 1)
    local files = entry and entry:get_field("_SeriesID") == row.model and entry:call(API.otomo_parts)
    local file = files and files:get_size() > part + 1 and files:get_element(part + 1)
    return valid(file) and file or nil
end

local function otomo()
    local manager = sdk.get_managed_singleton("app.OtomoManager")
    local control = manager and manager:call(API.master)
    local info = control and control:call(API.info)
    return control, info and info:call(API.character)
end

local function selection_profile(view)
    local index = view.scene and view.scene:get_field("_DisplaySaveIndex") or view.index
    local slot = index and index >= 0 and f.slot(index)
    if slot then
        return f.profile(slot), index
    end
end

local function displayed(kind, preview, view)
    if not view then
        return f.equipment.displayed(kind, preview)
    end

    local profile, index = selection_profile(view)
    local choices = profile and profile[kind]
    if not f.active() or not choices or not next(choices) then
        return
    end

    local manager = sdk.get_managed_singleton("app.SaveDataManager")
    local user = manager and manager:call(API.slot, index)
    local equipment = user and user:get_field("Active") ~= 0 and user:call(API.equipment)
    if equipment then
        return choices, equipment
    end
end

local function title_layers(actor)
    local key = actor:get_address()

    if not actor:get_field("_TitleMode") or not core.cfg.fashion then
        titles[key] = nil
        return
    end

    -- setupModelPartsPlayer uses LastUserIndex before a save is selected (0x352383).
    local manager = sdk.get_managed_singleton("app.SaveDataManager")
    local system = manager and manager:call(API.system)
    local common = system and system:call(API.common)
    local view = titles[key] or {}
    view.index = common and common:get_field("LastUserIndex")
    view.controller = actor:get_field("_CharaMakeController")
    titles[key] = view
    local chosen, equipment = displayed("hunter", false, view)
    return chosen, equipment, view
end

local function owner(controller, dolls_only)
    local editor = f.editor
    if editor and core.same(controller, editor.controller) then
        -- updateEquipment (0x81f5ea5) uses the saved outfit only when both flags are on.
        local scene = editor.doll:call(API.editor)
        if not scene or not scene:get_field("_ReflectSaveEquipment") or not scene:call(API.visible) then
            return
        end

        local index = scene:get_field("EquipReflectSaveIndex")
        if index and index >= 0 and f.slot(index) == editor.slot then
            return "hunter", false, { index = index }
        end

        return index == -1 and f.slot() == editor.slot and "hunter" or nil
    end

    local preview = f.preview
    if preview and core.same(controller, preview.controller) then
        return "hunter", true
    end

    if preview and core.same(controller, preview.cat_controller) then
        return "otomo", true
    end

    local view = f.selection
    if view and core.same(controller, view.controller) then
        return "hunter", false, view
    end

    if view and core.same(controller, view.cat_controller) then
        return "otomo", false, view
    end

    for _, title in pairs(titles) do
        if core.same(controller, title.controller) then
            return "hunter", false, title
        end
    end

    if dolls_only then
        return
    end

    if core.same(controller, f.controller(f.hunter())) then
        return "hunter"
    end

    local _, cat = otomo()
    if cat and core.same(controller, cat:call(API.control)) then
        return "otomo"
    end
end

local function begin_apply(args, state)
    if not next(switches) and (not f.active() or not (f.preview or core.cfg.fashion)) then
        return
    end

    local id = f.thread_id()
    state.id, state.old = id, switches[id]
    switches[id] = nil
    local controller = sdk.to_managed_object(args[2])
    local kind, preview, view = owner(controller)
    if not kind then
        return
    end

    local chosen, equipment = displayed(kind, preview, view)
    local context = chosen and controller:get_field("_Context")
    local appearance = context and controller:get_field("_Appearance")
    if not appearance or not next(chosen) then
        return
    end

    if kind == "hunter" and context:get_field("FullBodyArmorType") == full_body then
        return
    end

    local female = context:get_field("_PhysiqueStyle") == xx
    local files = {}

    for i, field in ipairs(fields[kind]) do
        local part = i - 1
        local row = worn(kind, chosen, part, preview, equipment)
        if row then
            local edit = appearance:get_field(field)
            local method = kind == "hunter" and API.hash or part == 0 and API.head_hash or API.body_hash
            local hash = edit and edit:call(method)
            if hash then
                files[hash & 0xffffffff] = prefab(kind, row, part, female)
            end
        end
    end

    switches[id] = files
end

local function end_apply(state)
    if state.id then
        switches[state.id] = state.old
    end
end

local function change(args)
    if next(switches) then
        local files = switches[f.thread_id()]
        local file = files and files[sdk.to_int64(args[3]) & 0xffffffff]
        if file then
            -- PartsSwitch.change duplicates the template at 0x7cb3409.
            args[4] = sdk.to_ptr(file:get_address())
        end
    end
end

local function visual(args, state, live, value)
    if not f.active() or not (f.preview or core.cfg.fashion) then
        return
    end

    local item = sdk.to_managed_object(args[2])
    local controller, preview, view

    if live then
        local hunter = item:get_field("_Chara")
        if not core.same(hunter, f.hunter()) then
            return
        end

        controller = f.controller(hunter)
    else
        local kind
        controller = item:get_field("_CharaMakeController")
        kind, preview, view = owner(controller, true)
        if kind ~= "hunter" then
            return
        end
    end

    local context = controller and controller:get_field("_Context")
    local part = sdk.to_int64(args[3]) & 0xffffffff
    local chosen, equipment = displayed("hunter", preview, view)
    local row = worn("hunter", chosen, part, preview, equipment)
    if not row or not context or context:get_field("FullBodyArmorType") == full_body then
        return
    end

    if value == "color" then
        state.result = sdk.to_ptr(row.color)
    elseif value == "low" then
        -- mcHunterArmorControl.getIsLowArmor, beta 0x7a2666b
        state.result = sdk.to_ptr(row.rare < high and 1 or 0)
    else
        local package = armor(row, context:get_field("_PhysiqueStyle") == xx)
        local param = package and package:call(API.visual)
        if param then
            param = param:call(API.base) or param
            state.result = sdk.to_ptr(param:get_address())
        end
    end
end

local function after_visual(state)
    return state.result
end

local function property(live, value)
    return function(args, state)
        visual(args, state, live, value)
    end
end

local function redraw_view(kind, p)
    if not p then
        return
    end

    if kind == "hunter" and p.doll then
        p.doll:call(API.setup)
        f.apply(p.controller)
    elseif kind == "otomo" and p.cat then
        p.cat:call(API.cat_setup)
        f.apply(p.cat_controller)
    end
end

local function redraw(kind)
    redraw_view(kind, f.preview)
    local profile = f.selection and selection_profile(f.selection)
    if profile and profile[kind] and next(profile[kind]) then
        redraw_view(kind, f.selection)
    end
end

local function display_save(args)
    -- The scene sets _DisplaySaveIndex before setAppearance and keeps the dolls for lobby selection.
    local scene = sdk.to_managed_object(args[2])
    local doll = scene:get_field("_HunterController")
    local cat = scene:get_field("_OtomoController")

    f.selection = {
        scene = scene,
        doll = doll,
        controller = f.doll(doll),
        cat = cat,
        cat_controller = cat and cat:call(API.control),
    }
end

return function(fashion)
    f = fashion
    f.equipment = {
        equip = equip,
        parts = parts,
        selected = selected,
        worn = worn,
        choices = choices,
        prefab = prefab,
        armor = armor,
        otomo = otomo,
        redraw = redraw,
        title_layers = title_layers,
    }

    for kind in pairs(parts) do
        for index, row in ipairs(f.data[kind]) do
            row.ordinal = index
            row.id = kind == "hunter" and row.model .. "/" .. row.sub or tostring(row.model)
            rows[kind][row.id] = row
        end
    end

    f.slinger = function()
        local row = worn("hunter", f.equipment.displayed("hunter"), slinger)
        local controller = row and f.controller(f.hunter())
        local context = controller and controller:get_field("_Context")
        if not context or context:get_field("FullBodyArmorType") ~= full_body then
            return row
        end
    end

    f.hook({ "app.mcCharaMakeController", "applyAppearance()" }, begin_apply, end_apply)
    f.hook({ "app.PartsSwitch", "change(System.UInt32, via.Prefab)" }, change)

    f.hook({ "app.SaveSelectSceneController", "displaySaveCharacter(System.UInt32, System.Boolean)" }, display_save)

    f.hook({ "app.EventModelSetupper", "doOnDestroy()" }, function(args)
        titles[sdk.to_int64(args[2])] = nil
    end)

    f.hook({ "app.SaveSelectSceneController", "doOnDestroy()" }, function(args)
        if f.selection and f.selection.scene:get_address() == sdk.to_int64(args[2]) then
            f.selection = nil
        end
    end)

    f.hook({ "app.mcHunterArmorControl", "getArmorVisualParam(app.ArmorDef.ARMOR_PARTS)" }, property(true), after_visual)
    f.hook({ "app.mcHunterArmorControl", "getArmorColorType(app.ArmorDef.ARMOR_PARTS)" }, property(true, "color"), after_visual)
    f.hook({ "app.mcHunterArmorControl", "getIsLowArmor(app.ArmorDef.ARMOR_PARTS)" }, property(true, "low"), after_visual)
    f.hook({ "app.mcPreviewHunterVisualController", "getArmorVisualParam(app.ArmorDef.ARMOR_PARTS)" }, property(false), after_visual)
    f.hook({ "app.mcPreviewHunterVisualController", "getArmorColorType(app.ArmorDef.ARMOR_PARTS)" }, property(false, "color"), after_visual)
    f.hook({ "app.mcPreviewHunterVisualController", "getIsLowArmor(app.ArmorDef.ARMOR_PARTS)" }, property(false, "low"), after_visual)
end
