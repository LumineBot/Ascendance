local core = require("ascendance.core")
local kit = require("ascendance.kit")
local custom = {}

local API = core.api {
    forced = { "app.EquipUtil", "isForceHunterCurrentEquip()" },
    index = { "app.EquipUtil", "getEquipIndex(app.EquipDef.EQUIP_INDEX, System.Int32)" },
    weapon = { "app.EquipUtil", "getEquipWork(System.Int32, System.Int32)" },
    id = { "app.HunterCharacter", "get_WeaponID()" },
    info = { "app.cHunterWp12Handling", "get_EnergyBulletInfo()" },
    power = { "app.Wp12Def.cEnergyBulletInfo", "get_PowerEnergyShellType()" },
    set_power = { "app.Wp12Def.cEnergyBulletInfo", "set_PowerEnergyShellType(app.BowgunEnergyShellType.POWER)" },
    current = { "app.GUI080106", "get_CurrentSet()" },
    explain = { "app.GUI080106", "get_Explain()" },
    preview = { "app.GUI080106", "get_Preview()" },
    work_info = { "app.EquipDef.EquipSet", "get_WorkInfo()" },
    box = { "app.EquipDef.EquipWorkInfo", "get_BoxIndex()" },
    work = { "app.EquipDef.EquipWorkInfo", "get_Work()" },
    slot = { "app.GUI080106PartsList", "get__CurrentCustomizeType()" },
    populate = { "app.GUI080106PartsList", "setCustomizeData(System.Collections.Generic.List`1<app.GUI080106.CustomizeSelectItemData>)" },
    select = { "app.GUI080106PartsList", "callbackSelect(via.gui.Control, via.gui.SelectItem, System.UInt32, System.Int32)" },
    decide = { "app.GUI080106PartsList", "callbackDecide(via.gui.Control, via.gui.SelectItem, System.UInt32)" },
    cancel = { "app.GUI080106PartsList", "callbackCancel(via.gui.Control, via.gui.SelectItem, System.UInt32)" },
    check = { "app.GUI080106PartsList", "getCheckBoxPanel(via.gui.SelectItem)" },
    allow = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "changeCanDecide(via.gui.SelectItem, System.Boolean)" },
    display = { "app.GUI080106CustomizePreview", "setWeapon()" },
    create = { "System.Collections.Generic.List`1<app.GUI080106.CustomizeSelectItemData>", ".ctor()" },
    count = { "System.Collections.Generic.List`1<app.GUI080106.CustomizeSelectItemData>", "get_Count()" },
    entry = { "System.Collections.Generic.List`1<app.GUI080106.CustomizeSelectItemData>", "get_Item(System.Int32)" },
    add = { "System.Collections.Generic.List`1<app.GUI080106.CustomizeSelectItemData>", "Add(app.GUI080106.CustomizeSelectItemData)" },
    init = { "app.GUI080106.CustomizeSelectItemData", ".ctor(System.Boolean, app.CustomizeItemID.ID)" },
    selected = { "app.GUI080106.CustomizeSelectItemData", "get_IsSelect()" },
    part = { "app.GUI080106.CustomizeSelectItemData", "get_Id()" },
    set_part = { "app.GUI080106.CustomizeSelectItemData", "set_Id(app.CustomizeItemID.ID)" },
    items = { "via.gui.FluentScrollList", "get_ItemInstTbl()" },
    grid = { "via.gui.FluentScrollGrid", "get_ItemInstTbl()" },
    checkbox = { "app.cGUICheckBoxParts", "setCheckBoxListSingle(via.gui.Control, System.Boolean, System.Boolean, System.Boolean)" },
    text = { "via.gui.Text", "set_Message(System.String)" },
    fit = { "via.gui.Text", "get_AutoRegionFit()" },
    set_fit = { "via.gui.Text", "set_AutoRegionFit(via.gui.RegionFitType)" },
    fit_icons = { "via.gui.Text", "get_IconFontAutoRegionFitEnable()" },
    set_fit_icons = { "via.gui.Text", "set_IconFontAutoRegionFitEnable(System.Boolean)" },
    message = { "app.GUIBaseApp", "setMessageApp(via.gui.Text, System.Guid, System.Func`2<System.String,System.String>)" },
}

local heavy = core.enum("app.WeaponDef.TYPE", "HEAVY_BOWGUN")
local light = core.enum("app.WeaponDef.TYPE", "LIGHT_BOWGUN")
local equipped = core.enum("app.EquipDef.EQUIP_INDEX", "WEAPON")
local grenade = core.enum("app.BowgunEnergyShellType.POWER", "ESP_001")
local first = core.enum("app.GUI080106CustomizePreview.CUSTOMIZE_TYPE", "SHELL_CHANGE_1")
local second = core.enum("app.GUI080106CustomizePreview.CUSTOMIZE_TYPE", "SHELL_CHANGE_2")
local group = core.enum("app.GUI080106CustomizePreview.GRID_TYPE", "SHELL_CHANGE")
local fit_both = core.enum("via.gui.RegionFitType", "Both")

local rail = {
    key = "rail",
    name = { 630454481, 1120856238, 1174012834, 44269965 },
    help = { 875480988, 1201621582, 2540941236, 4151922660 },
}

local adhesive = { key = "adhesive", name = { 2775414447, 1102205913, 1339252141, 4105397493 } }

local counter = {
    key = "counter",
    name = { 949895433, 1312259291, 1057488305, 3296795453 },
    help = { 2797622083, 1095673857, 2856337815, 3899631447 },
}

local entries = {
    [heavy] = { [first] = rail, [second] = adhesive },
    [light] = { [first] = counter },
}

local util = sdk.find_type_definition("app.EquipUtil")
local forced = util:get_method(API.forced)
local index = util:get_method(API.index)
local weapon = util:get_method(API.weapon)
local checkbox = sdk.find_type_definition("app.cGUICheckBoxParts"):get_method(API.checkbox)
local cached, override, menu

local function character()
    local manager = sdk.get_managed_singleton("app.SaveDataManager")
    local user = manager and manager:get_field("CurrentUserDataIndex")
    return user and user >= 0 and user
end

local function identity(user, box, work)
    if not user or not box or box < 0 or not work then
        return
    end

    local kind, id = work:get_field("FreeVal0"), work:get_field("FreeVal1")
    if entries[kind] then
        return string.format("%d:%d:%d:%d", user, box, kind, id), kind, id
    end
end

local function active(p)
    local map = core.cfg.bowgun_ammo
    if not map or not core.cfg.enabled or not p or not p.handling then
        return
    end

    if not cached or cached.frame ~= kit.frame or not core.same(cached.handling, p.handling) then
        cached = { frame = kit.frame, handling = p.handling }
        local user = character()
        if user and not forced:call(nil) then
            local box = index:call(nil, equipped, user)
            local key, kind, id = identity(user, box, weapon:call(nil, box, user))
            if key and kind == p.weapon and id == p.hunter:call(API.id) then
                cached.options = map[key]
            end
        end
    end

    return cached.options
end

function custom.rail(p)
    local opts = active(p)
    return opts and opts.rail == true
end

function custom.adhesive(p)
    local opts = active(p)
    return opts and opts.adhesive == true
end

function custom.counter(p)
    local opts = active(p)
    return opts and opts.counter == true
end

local function counter_prompt(p, _, _, view)
    if custom.counter(p) then
        core.write_guid(view, "ActionName", counter.name)
    end
end

local function power_prompt(p, _, _, view)
    if custom.adhesive(p) then
        core.write_guid(view, "ActionName", adhesive.name)
    end
end

-- getTransitionActions_HEAVY_BOWGUN (0x74c38)
local function rail_prompt(wp, p, view)
    if not custom.rail(p) or not view:get_type_definition():is_a("app.ACTION_GUIDE_VIEW_PARAM") then
        return
    end

    core.write_guid(view, "ActionName", rail.name)
    local charging = wp.rail and wp.rail.charging
    local pad = view:get_field("PadKeyInputTypes")
    if pad and pad:get_size() > 0 then
        pad:write_dword(0x20, charging and 2 or 1)
    end

    local mkb = view:get_field("MkbKeyInputTypes")
    if charging and mkb and mkb:get_size() > 0 and mkb:read_dword(0x20) == 1 then
        mkb:write_dword(0x20, 2)
    end
end

function custom.guides(wp)
    local rules = wp.guide_views or {}

    if wp.type == light then
        rules[core.enum("app.ActionGuideID.WP13_Fixed", "WP13_SPECIAL_WP")] = counter_prompt
    else
        rules[core.enum("app.ActionGuideID.WP12_Fixed", "WP12_SHOOT_GATLING")] = function(p, _, _, view)
            rail_prompt(wp, p, view)
        end

        rules[core.enum("app.ActionGuideID.WP12_Fixed", "WP12_PARRY_BULLET")] = power_prompt
        rules[core.enum("app.ActionGuideID.WP12_Fixed", "WP12_ENERGY_GRENADE_SHOOT_DISPLAY")] = power_prompt
    end

    wp.guide_views = rules
end

local function restore()
    if override and override.info:call(API.power) == grenade then
        override.info:call(API.set_power, override.old)
    end

    override = nil
end

function custom.update(p)
    local info = custom.adhesive(p) and p.handling:call(API.info)
    if override and (not info or not core.same(info, override.info)) then
        restore()
    end

    if info and info:call(API.power) ~= grenade then
        override = { info = info, old = info:call(API.power) }
        info:call(API.set_power, grenade)
    end
end

local function restore_help()
    local saved = menu and menu.layout
    if saved then
        menu.layout = nil
        saved.text:call(API.set_fit, saved.fit)
        saved.text:call(API.set_fit_icons, saved.icons)
    end
end

function custom.reset()
    restore()
    restore_help()
    cached = nil
end

local function current(owner)
    local set = owner:call(API.current)
    local info = set and set:call(API.work_info)
    if info then
        return identity(character(), info:call(API.box), info:call(API.work))
    end
end

local function message(owner, text, words)
    if not text then
        return
    end

    local guid = ValueType.new(sdk.find_type_definition("System.Guid"))

    for i, value in ipairs(words) do
        guid:write_dword((i - 1) * 4, value)
    end

    owner:call(API.message, text, guid, nil)
end

local function paint(preview)
    local owner = preview:get_field("_BowgunCustomize")
    local key, kind = current(owner)
    local opts = key and core.cfg.bowgun_ammo and core.cfg.bowgun_ammo[key]
    if not opts then
        return
    end

    local grid = preview:get_field("_ScrollGrids"):get_element(group)
    local items = grid and grid:call(API.grid)

    for slot, ammo in pairs(entries[kind]) do
        if items and opts[ammo.key] and items:get_size() > slot - first then
            local item = items:get_element(slot - first)
            message(owner, core.find_control(item, "PNL_Info/txt_String"), ammo.name)
        end
    end
end

local function append(list, selected, id)
    local row = sdk.create_instance("app.GUI080106.CustomizeSelectItemData", true):add_ref()
    row:call(API.init, selected, id)
    list:call(API.add, row)
end

local function populate(args)
    menu = nil
    local parts = sdk.to_managed_object(args[2])
    local slot = parts:call(API.slot)
    if slot ~= first and slot ~= second then
        return
    end

    local owner = parts:get_field("_BowgunCustomize")
    local key, kind = current(owner)
    local ammo = key and entries[kind][slot]
    if not ammo then
        return
    end

    local source = sdk.to_managed_object(args[3])
    local count = source:call(API.count)
    local opts = core.cfg.bowgun_ammo and core.cfg.bowgun_ammo[key]
    local selected = opts and opts[ammo.key] == true or false
    local list = sdk.create_instance("System.Collections.Generic.List`1<app.GUI080106.CustomizeSelectItemData>"):add_ref()
    list:call(API.create)

    local base

    for i = 0, count - 1 do
        local row = source:call(API.entry, i)
        local checked = row:call(API.selected)
        local id = row:call(API.part)

        if checked then
            base = id
        end

        append(list, checked and not selected, id)
    end

    if not base then
        return
    end

    -- Preview uses the real attachment. The extra row never reaches setWeaponData.
    append(list, selected, base)
    local storage = thread.get_hook_storage()
    storage.list, storage.parts, storage.selected = list, parts, selected
    menu = { address = parts:get_address(), slot = slot, key = key, ammo = ammo, extra = count }
    args[3] = sdk.to_ptr(list:get_address())
end

local function label(parts)
    local items = parts:get_field("_List"):call(API.items)
    local item = items:get_element(menu.extra)
    message(parts:get_field("_BowgunCustomize"), core.find_control(item, "PNL_Info/txt_String"), menu.ammo.name)
end

local function describe(parts)
    local owner = parts:get_field("_BowgunCustomize")
    local explain = owner:call(API.explain)
    message(owner, explain:get_field("_Name"), menu.ammo.name)
    local text = explain:get_field("_Explain")

    -- The Wyvernrail tutorial exceeds the nine lines in GUI080106.
    if menu.ammo == rail then
        if not menu.layout or not core.same(menu.layout.text, text) then
            menu.layout = { text = text, fit = text:call(API.fit), icons = text:call(API.fit_icons) }
        end

        text:call(API.set_fit, fit_both)
        text:call(API.set_fit_icons, true)
    end

    if menu.ammo.help then
        message(owner, text, menu.ammo.help)
    else
        text:call(API.text, "")
    end
end

local function change(parts, item, selected)
    checkbox:call(nil, parts:call(API.check, item), selected, true, true)
    parts:get_field("_MainInputControl"):call(API.allow, item, not selected)
end

local function decide(parts, item, choice)
    local owner = parts:get_field("_BowgunCustomize")
    if current(owner) ~= menu.key or parts:call(API.slot) ~= menu.slot then
        return
    end

    local map = core.cfg.bowgun_ammo or {}
    local opts = map[menu.key] or {}
    local name = menu.ammo.key
    local extra = choice == menu.extra
    if not extra then
        local list = parts:get_field("_CustomizeDataList")
        local row = list:call(API.entry, choice)
        list:call(API.entry, menu.extra):call(API.set_part, row:call(API.part))

        if not opts[name] then
            return
        end
    end

    opts[name] = extra or nil
    map[menu.key] = next(opts) and opts or nil
    core.cfg.bowgun_ammo = next(map) and map or nil
    cached = nil
    core.save_config()

    if extra then
        local checked = parts:get_field("_CheckedItem")
        if checked then
            change(parts, checked, false)
        end

        change(parts, item, true)
        parts:set_field("_CheckedItem", item)
        paint(owner:call(API.preview))
        describe(parts)
    end
end

local installed = false

function custom.install()
    if installed then
        return
    end

    installed = true
    local parts = sdk.find_type_definition("app.GUI080106PartsList")
    local preview = sdk.find_type_definition("app.GUI080106CustomizePreview")

    sdk.hook(parts:get_method(API.populate), function(args)
        core.guard("ammo layout", restore_help)

        if core.cfg.enabled then
            core.guard("ammo choices", populate, args)
        else
            menu = nil
        end
    end, function(ret)

        local saved = thread.get_hook_storage()
        local list = saved.parts
        if list and menu then
            core.guard("ammo label", label, list)

            if saved.selected then
                core.guard("ammo details", describe, list)
            end
        end

        return ret
    end)

    sdk.hook(parts:get_method(API.select), function(args)
        if menu and menu.address == sdk.to_int64(args[2]) then
            if core.cfg.enabled and sdk.to_int64(args[5]) & 0xffffffff == menu.extra then
                thread.get_hook_storage().parts = sdk.to_managed_object(args[2])
            else
                core.guard("ammo layout", restore_help)
            end
        end
    end, function(ret)

        local list = thread.get_hook_storage().parts
        if list and menu then
            core.guard("ammo details", describe, list)
        end

        return ret
    end)

    sdk.hook(parts:get_method(API.cancel), function(args)
        if menu and menu.address == sdk.to_int64(args[2]) then
            core.guard("ammo layout", restore_help)
        end
    end)

    sdk.hook(parts:get_method(API.decide), function(args)
        if menu and menu.address == sdk.to_int64(args[2]) then
            local choice = sdk.to_int64(args[5]) & 0xffffffff

            if core.cfg.enabled then
                core.guard("ammo choice", decide, sdk.to_managed_object(args[2]), sdk.to_managed_object(args[4]), choice)
            end

            if choice == menu.extra then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end
    end)

    sdk.hook(preview:get_method(API.display), function(args)
        if core.cfg.enabled and core.cfg.bowgun_ammo then
            thread.get_hook_storage().preview = sdk.to_managed_object(args[2])
        end
    end, function(ret)

        local view = thread.get_hook_storage().preview
        if view then
            core.guard("ammo preview", paint, view)
        end

        return ret
    end)
end

return custom
