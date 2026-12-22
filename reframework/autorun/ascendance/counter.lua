local core = require("ascendance.core")
local tables = require("ascendance.menu_tables")
local spec = require("ascendance.data.facility").quest
local counter = {}

local API = core.api {
    execute = { "app.cGUICommonMenu", "executeWithoutEnableCheck(app.Menu.ID, app.MenuDef.ExecuteFrom, System.Object, ace.IGUIFlowHandle, app.cGUICommonMenuItemExecuteOptionBase)" },
    new = { "app.GUIFlowQuestCounter.cContext", ".ctor()" },
    finish = { "app.GUIFlowQuestCounter.cContext", "onEndFlow()" },
    view = { "app.cGUI050000ViewFlow.cContext", "setup(app.GUIFlowQuestCounter.cContext)" },
    ready = { "app.GUI050000CategoryParts", "onSetup()" },
    tick = { "app.GUI050000CategoryParts", "onUpdate()" },
    sign = { "app.GUI050000.<>c", "<onOpen>b__37_0(System.Object, ace.GUIBaseCore)" },
    sign_tick = { "app.GUI090000", "guiVisibleUpdate()" },
    sign_id = { "app.GUI090000", "get_SubTextId()" },
    subtitle = { "app.GUI090000", "setSubTitle(System.Guid)" },
    active = { "app.GUI050000CategoryParts", "setActiveCategoryList(System.Boolean)" },
    init = { "app.GUI050000CategoryParts", "initList()" },
    screen = { "app.GUI050000PartsBase", "get_QuestCounterUI()" },
    get = { "app.GUI050000", "get_CategoryDispDatas()" },
    set = { "app.GUI050000", "set_CategoryDispDatas(app.GUI050000.CategoryDispData[])" },
    copy = { "System.Array", "Copy(System.Array, System.Int32, System.Array, System.Int32, System.Int32)" },
}

local COMMON = core.enum("app.MenuDef.ExecuteFrom", "CommonMenu")
local MAX = core.enum("app.GUI050000.CATEGORY", "MAX")
local modes = {}
local request, current, applied

local function select_mode(args)
    if not tables.enabled() then
        return
    end

    local id = sdk.to_int64(args[3]) & 0xffffffff
    if (id ~= spec.join and id ~= spec.post) or sdk.to_int64(args[4]) & 0xffffffff ~= COMMON then
        return
    end

    if id == spec.join then
        args[3] = sdk.to_ptr(spec.post)
    end

    thread.get_hook_storage().counter = true
    request = id
end

local function begin_view(address)
    local id = modes[address]
    current = id and {
        address = address,
        order = id == spec.join and spec.guest or spec.host,
        title = id == spec.join and spec.join_title or spec.post_title,
    }
end

local function set_title(sign, opening)
    if not (sign and current) then
        return
    end

    local id = sign:call(API.sign_id)

    if opening then
        current.sign = sign:get_address()
        current.original = id
    else
        local previous = current.label

        for offset = 0, 12, 4 do
            if id:read_dword(offset) ~= previous:read_dword(offset) then
                current.sign = nil
                return
            end
        end
    end

    local guid = current.original

    if tables.enabled() then
        guid = ValueType.new(sdk.find_type_definition("System.Guid"))

        for i, word in ipairs(current.title) do
            guid:write_dword((i - 1) * 4, word)
        end
    end

    sign:call(API.subtitle, guid)
    current.label = guid
    current.custom = tables.enabled()
end

local function activate(parts)
    local screen = parts:call(API.screen)
    local mode = tables.enabled() and current

    if current then
        current.enabled = tables.enabled()
    end

    local visible = parts:get_field("_ActualViewCategory")
    if not visible then
        return
    end

    if applied and applied.list == visible:get_address() then
        if applied.mode == mode then
            return
        end

        if not mode then
            parts:call(API.init)
            applied = nil
        end
    end

    if not mode or not screen then
        return
    end

    local original = screen:call(API.get):add_ref()
    local rows = sdk.create_managed_array("app.GUI050000.CategoryDispData", MAX):add_ref()
    local copy = sdk.find_type_definition("System.Array"):get_method(API.copy)

    for i, category in ipairs(mode.order) do
        copy:call(nil, original, category, rows, i - 1, 1)
    end

    -- initList builds the visible rows. Other callers index the original array by category.
    screen:call(API.set, rows)

    local ok, err = pcall(function()
        parts:call(API.init)
    end)

    screen:call(API.set, original)
    rows:release()
    original:release()

    local list = parts:get_field("_ActualViewCategory")
    if not ok or not list then
        parts:call(API.init)
        applied = nil

        if not ok then
            error(err)
        end

        return
    end

    applied = { mode = mode, list = list:get_address() }
end

function counter.install()
    local menu = sdk.find_type_definition("app.cGUICommonMenu")
    local flow = sdk.find_type_definition("app.GUIFlowQuestCounter.cContext")
    local category = sdk.find_type_definition("app.GUI050000CategoryParts")

    sdk.hook(menu:get_method(API.execute), function(args)
        core.guard("quest menu", select_mode, args)
    end, function(ret)

        if thread.get_hook_storage().counter then
            request = nil
        end

        return ret
    end)

    sdk.hook(flow:get_method(API.new), function(args)
        modes[sdk.to_int64(args[2])] = request
    end)

    -- Returning from camp selection starts a new board view with the same parent (0x8dafa25).
    sdk.hook(sdk.find_type_definition("app.cGUI050000ViewFlow.cContext"):get_method(API.view), function(args)
        begin_view(sdk.to_int64(args[3]))
    end)

    sdk.hook(flow:get_method(API.finish), function(args)
        local address = sdk.to_int64(args[2])
        modes[address] = nil

        if current and current.address == address then
            current = nil
        end
    end)

    sdk.hook(sdk.find_type_definition("app.GUI050000.<>c"):get_method(API.sign), function(args)
        if current then
            thread.get_hook_storage().sign = sdk.to_managed_object(args[4])
        end
    end, function(ret)

        core.guard("quest title", set_title, thread.get_hook_storage().sign, true)
        return ret
    end)

    sdk.hook(sdk.find_type_definition("app.GUI090000"):get_method(API.sign_tick), function(args)
        if current and current.custom ~= tables.enabled() and current.sign == sdk.to_int64(args[2]) then
            core.guard("quest title", set_title, sdk.to_managed_object(args[2]))
        end
    end)

    require("ascendance.menu_input").after("app.GUI050000CategoryParts", API.ready, activate)

    sdk.hook(category:get_method(API.tick), function(args)
        if current and current.enabled ~= nil and current.enabled ~= tables.enabled() then
            core.guard("quest categories", activate, sdk.to_managed_object(args[2]))
        end
    end)

    sdk.hook(category:get_method(API.active), function(args)
        if (current or applied) and sdk.to_int64(args[3]) & 1 == 1 then
            core.guard("quest categories", activate, sdk.to_managed_object(args[2]))
        end
    end, function(ret)

        return ret
    end)
end

return counter
