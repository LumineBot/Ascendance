local core = require("ascendance.core")
local spec = require("ascendance.data.facility").tables
local category_type = "app.user_data.FacilityMenuCategoryData.cData"
local tables = {}

local API = core.api {
    setting = { "app.VariousDataManager", "get_Setting()" },
    menu = { "app.user_data.VariousDataManagerSetting", "get_Menu()" },
    facility = { "app.user_data.VariousDataManagerSetting", "get_FacilitySetting()" },
    menus = { "app.user_data.FacilitySetting", "get_FacilityMenuManagerData()" },
    get = { "app.user_data.FacilityMenuManagerData", "getData(app.FacilityMenu.TYPE)" },
    lists = { "app.user_data.FacilityMenuManagerData.cData", "get_Type()" },
    load_menu = { "app.user_data.MenuData.cData", "init()" },
    load_start = { "app.user_data.StartMenuData.Data", "onLoad()" },
    load_shortcut = { "app.user_data.CustomShortcutMenuData.Data", "onLoad()" },
    load_row = { "app.user_data.FacilityMenuData.cData", "onLoad()" },
    index = { "app.user_data.cMenuSetting", "createStartMenuDataTable(app.user_data.VariousDataManagerSetting)" },
    shortcuts = { "app.user_data.CustomShortcutMenuData", "init(app.user_data.VariousDataManagerSetting)" },
}

local active, failed

function tables.enabled()
    return core.cfg.enabled and active ~= nil and active.ready == true
end

function tables.facility(kind)
    local manager = sdk.get_managed_singleton("app.VariousDataManager")
    local setting = manager and manager:call(API.setting)
    local facility = setting and setting:call(API.facility)
    local menus = facility and facility:call(API.menus)
    local row = menus and menus:call(API.get, kind)
    if row and spec.facilities[row:call(API.lists)] then
        return row
    end
end

local function serial(kind, n)
    local value = assert(sdk.create_instance(kind, true), kind)
    value:set_field("_Value", n)
    return value
end

local function menu_row(row, data, original)
    local flags = original:get_element(data.flags)
    row:set_field("_MenuId", data.id)
    row:set_field("_AppVersionFixed", data.version)
    row:set_field("_IgnorePlatform", flags:get_field("_IgnorePlatform"))
    row:set_field("_SpecialVersionVisibleBit", flags:get_field("_SpecialVersionVisibleBit"))
    row:set_field("_StoryPackage", serial("app.StoryPackageFlag.TYPE_Serializable", data.story))
    row:set_field("_MaskPattern", serial("app.GUIMaskContentsDef.MASK_PATTERN_Serializable", data.mask))
    core.write_guid(row, "_Title", data.title)
    core.write_guid(row, "_Guide", data.guide)
    row:call(API.load_menu)
end

local function category(row, data)
    row:set_field("_Category", serial("app.FacilityMenu.CATEGORY_Serializable", data.category))
    row:set_field("_Icon", serial("app.IconDef.FACILITY_Serializable", data.icon))
    core.write_guid(row, "_Name", data.name)
end

local function shortcut(row, data)
    row:set_field("_MenuId", data.id)
    row:set_field("_ItemIconType", data.item)
    row:set_field("_FacilityIconType", data.facility)
    row:set_field("_IconColor", data.color)
    row:call(API.load_shortcut)
end

local function action(row, data)
    row:set_field("_MenuId", data.id)
    row:set_field("_ExecuteType", data.execute)

    if data.debug ~= nil then
        row:set_field("_IsDebugItem", data.debug)
    end
end

local function rows(kind, data, write, original)
    local values = assert(sdk.create_managed_array(kind, #data), kind .. "[]")

    for i, entry in ipairs(data) do
        if type(entry) == "number" then
            values[i - 1] = assert(original:get_element(entry))
        else
            local row = assert(sdk.create_instance(kind, true), kind)
            write(row, entry, original)
            values[i - 1] = row
        end
    end

    return values
end

local function start(row, data)
    action(row, data)
    row:set_field("_Category", serial("app.StartMenu.CATEGORY_Serializable", data.category))
    row:set_field("_SubItems", rows("app.user_data.StartMenuData.ItemBase", data.children, action))
    row:call(API.load_start)
end

local function facility_row(row, data)
    action(row, data)
    row:set_field("_Category", serial("app.FacilityMenu.CATEGORY_Serializable", data.category))
    row:set_field("_SubMenus", rows("app.user_data.FacilityMenuData.cBaseData", data.children, action))
    row:call(API.load_row)
end

local function restore()
    failed = nil

    if not active then
        return
    end

    active.ready = false

    for i = #active, 1, -1 do
        local entry = active[i]
        local current = entry.owner:get_field(entry.field)
        if not entry.data or current and current:get_address() == entry.data:get_address() then
            entry.owner:set_field(entry.field, entry.original)
        end

        if entry.data then
            entry.data:release()
        end

        if entry.original then
            entry.original:release()
        end

        entry.owner:release()
        active[i] = nil
    end

    active = nil
end

local function remember(owner, field)
    local original = owner:get_field(field)
    local entry = { owner = owner:add_ref(), field = field, original = original and original:add_ref() }
    active[#active + 1] = entry
    return entry
end

local function prepare()
    local manager = sdk.get_managed_singleton("app.VariousDataManager")
    local setting = manager and manager:call(API.setting)
    local menu = setting and setting:call(API.menu)
    local facility = setting and setting:call(API.facility)
    local menus = facility and facility:call(API.menus)
    local list = menus and menus:get_field("Values")
    if not (list and menu and menu:get_field("StartMenuDataTable")) then
        return
    end

    local changes = {}

    local function add(owner, data, kind, write)
        local original = owner and owner:get_field("Values")
        if not original then
            return false
        end

        assert(original:get_size() == data.count, kind .. " row count")
        changes[#changes + 1] = { owner = owner, data = data, kind = kind, write = write, original = original }
        return true
    end

    local shortcuts = menu:get_field("_CustomShortcutMenuData")

    if not add(menu:get_field("_MenuData"), spec.menu, "app.user_data.MenuData.cData", menu_row)
        or not add(menu:get_field("_StartMenuData"), spec.start, "app.user_data.StartMenuData.Data", start)
        or not add(shortcuts, spec.shortcuts, "app.user_data.CustomShortcutMenuData.Data", shortcut)
        or not add(facility:get_field("_FacilityMenuCategoryData"), spec.categories, category_type, category) then
        return
    end

    local found = {}

    for i = 0, list:get_size() - 1 do
        local row = list:get_element(i)
        local key = row and row:call(API.lists)
        local data = spec.facilities[key]
        if data then
            if not add(row:get_field("_MenuSetting"), data, "app.user_data.FacilityMenuData.cData", facility_row) then
                return
            end

            found[key] = true
        end
    end

    for key in pairs(spec.facilities) do
        if not found[key] then
            return
        end
    end

    active = {}

    for _, entry in ipairs(changes) do
        local swap = remember(entry.owner, "Values")
        swap.data = rows(entry.kind, entry.data.rows, entry.write, entry.original):add_ref()
    end

    for _, swap in ipairs(active) do
        swap.owner:set_field(swap.field, swap.data)
        assert(swap.owner:get_field(swap.field):get_address() == swap.data:get_address(), "menu rows")
    end

    -- doAwake indexes the start menu and the available shortcuts separately (0x9dbaf60, 0x6adb870).
    local index = remember(menu, "StartMenuDataTable")
    menu:call(API.index, setting)
    index.data = assert(menu:get_field(index.field)):add_ref()
    local filtered = remember(shortcuts, "UseValues")
    shortcuts:call(API.shortcuts, setting)
    filtered.data = assert(shortcuts:get_field(filtered.field)):add_ref()
    active.ready = true
end

local function update()
    if not core.cfg.enabled then
        if active or failed then
            core.guard("restore menus", restore)
        end
    elseif not active and not failed then
        local ok, err = pcall(prepare)
        if not ok then
            core.guard("restore menus", restore)
            failed = true
            core.fail("menu data", err)
        end
    end
end

function tables.install()
    re.on_pre_application_entry("UpdateBehavior", update)

    re.on_script_reset(function()
        core.guard("restore menus", restore)
    end)
end

return tables
