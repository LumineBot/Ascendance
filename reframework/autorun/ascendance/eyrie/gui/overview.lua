local core = require("ascendance.core")
local light = require("ascendance.eyrie.stage.light")
local map = require("ascendance.eyrie.gui.map")
local overview = {}

local API = core.api {
    init_summary = { "app.GUI060102PartsSummary", "initEventList()" },
    init_forecast = { "app.GUI060102PartsForcastSummary", "initEventList(app.cExFieldScheduleExportData, ace.cLimitedArray`1<System.Int32>)" },
    schedule = { "app.cExFieldScheduleExportData", ".ctor()" },
    events = { "app.cExFieldScheduleExportData", "get_EventList()" },
    append = { "System.Collections.Generic.List`1<app.cExFieldScheduleExportData.cEventData>", "Add(app.cExFieldScheduleExportData.cEventData)" },
    attach = { "app.cGUIPartsGUI060102PageSummaryBase", "set_EventFieldExportData(app.cExFieldScheduleExportData)" },
    export = { "app.cExFieldEventBase", "exportData()" },
    stay = { "app.cExFieldEvent_PopEnemy", "setQuestTargetStayMinute_ForSummary()" },
    population = { "app.cExFieldEvent_PopEnemy", "set_PopEmType(app.ExDef.POP_EM_TYPE_Fixed)" },
    environment = { "app.cExFieldEvent_PopEnemy", "set_EnvType(app.EnvironmentType.ENVIRONMENT)" },
    difficulty_hash = { "app.cExFieldEvent_PopEnemy", "set_DifficultyHash(System.Int32)" },
    read_only = { "app.cGUIPartsGUI060102PageSummaryBase", "isQuestDetail()" },
    two_lines = { "app.cGUIPartsGUI060102PageSummaryBase", "isSummaryMultiLine(System.Int32, app.cGUISummaryViewItem, System.Boolean)" },
    init_event = { "app.cExFieldEvent_PopEnemy", ".ctor()" },
    set_id = { "app.cExFieldEvent_PopEnemy", "set_EmID(app.EnemyDef.ID)" },
    set_role = { "app.cExFieldEvent_PopEnemy", "set_RoleID(app.EnemyDef.ROLE_ID)" },
    set_stage = { "app.cExFieldEvent_PopEnemy", "set_StageType(app.FieldDef.STAGE)" },
    set_area = { "app.cExFieldEvent_PopEnemy", "set_AreaNo(System.Byte)" },
    set_rate = { "app.cExFieldEvent_PopEnemy", "set_DifficultyRate(app.user_data.EmParamDifficulty2.cDifficultyRate)" },
    reward0 = { "app.cExFieldEvent_PopEnemy", "set_RewardEventUniqueIdx0(System.Int32)" },
    reward1 = { "app.cExFieldEvent_PopEnemy", "set_RewardEventUniqueIdx1(System.Int32)" },
    keep = { "app.cExFieldEvent_PopEnemy", "set_KeepQuestIndex(System.Byte)" },
    no_quest = { "app.cExFieldEvent_PopEnemy", "turnOffAllQuestTarget()" },
    summary = { "app.GUI060102PartsSummary", "getSummaryList(app.cExFieldScheduleExportData)" },
    count = { "System.Collections.Generic.List`1<app.cGUISummaryViewItem>", "get_Count()" },
    item = { "System.Collections.Generic.List`1<app.cGUISummaryViewItem>", "get_Item(System.Int32)" },
    pop = { "app.cGUISummaryViewItemEnemy", "get_PopEm()" },
    index = { "app.cExEvent", "get_UniqueIndex()" },
    add = { "System.Collections.Generic.List`1<app.cGUISummaryViewItem>", "Add(app.cGUISummaryViewItem)" },
    duration = { "app.cExFieldEvent_PopEnemy", "set_StayMinute_Real(System.Byte)" },
}

local HOST = core.enum("app.FieldDef.STAGE", "ST405")
local NORMAL = core.enum("app.ExDef.POP_EM_TYPE_Fixed", "NORMAL")
local sources = {}

local function overview_page(args)
    if not core.cfg.enabled then
        return
    end

    local page = sdk.to_managed_object(args[2])
    if map.is_overview(page) then
        return page
    end
end

local function display_event(row)
    local timing = row.timing

    if not row.area or row.area < 0 or row.area > 0xff then
        return
    end

    -- This index belongs to the detached schedule only.
    local event = sdk.create_instance("app.cExFieldEvent_PopEnemy")
    event:call(API.init_event)
    event:set_field("_UniqueIndex", row.index)
    event:call(API.set_id, row.id)

    if row.role then
        event:call(API.set_role, row.role)
    end

    event:call(API.set_stage, HOST)
    event:call(API.set_area, row.area)
    event:call(API.population, NORMAL)
    event:call(API.environment, light.map_phase())
    event:call(API.difficulty_hash, -1)

    event:call(API.reward0, -1)
    event:call(API.reward1, -1)
    event:call(API.keep, 0xff)
    event:call(API.no_quest)

    if timing then
        -- ExecMinute is relative to now in game minutes. StayMinute is in real minutes.
        event:set_field("_ExecMinute", timing.start_game)
        event:call(API.duration, timing.stay_real)

    else
        -- addQuestDataSubBoss (beta 0x8af5430) covers the whole forecast.
        event:call(API.stay)
    end

    return event
end

local function snapshot(rows)
    local schedule
    local preview = rows and map.preview()

    local function add(row)
        local event = display_event(row)
        if event then
            if not schedule then
                schedule = sdk.create_instance("app.cExFieldScheduleExportData")
                schedule:call(API.schedule)
            end

            if rows then
                rows[row.index] = row
            end

            schedule:call(API.events):call(API.append, event:call(API.export))
        end
    end

    for _, source in ipairs(sources) do
        source(add, preview)
    end

    return schedule
end

local function populate(page)
    local rows = {}
    local schedule = snapshot(rows)
    if not schedule then
        return
    end

    -- getSummaryList filters the schedule and constructs each enemy item (0xa04c0c4).
    local list = page:call(API.summary, schedule)
    local count = list:call(API.count)
    local displayed = page:get_field("_EventList")

    for i = 0, count - 1 do
        local item = list:call(API.item, i)
        local event = item:call(API.pop)
        local row = rows[event:call(API.index)]
        event:set_field("_UniqueIndex", -1)

        if row and row.rate then
            event:call(API.set_rate, row.rate)
        end

        displayed:call(API.add, item)
    end
end

local function populate_forecast(args)
    local page = overview_page(args)
    if not page then
        return
    end

    local schedule = snapshot()
    if schedule then
        page:call(API.attach, schedule)
        args[3] = sdk.to_ptr(schedule:get_address())
    end
end

local function answer(method, value)
    local base = sdk.find_type_definition("app.cGUIPartsGUI060102PageSummaryBase")
    sdk.hook(base:get_method(method), function(args)
        if map.has_overview() then
            thread.get_hook_storage().page = core.guard("Eyrie summary page", overview_page, args)
        end
    end, function(result)

        return map.has_overview() and thread.get_hook_storage().page and sdk.to_ptr(value) or result
    end)
end

local function install()
    -- onActive rebuilds _EventList for each tab before reading its length (0xa04af0f).
    local parts = sdk.find_type_definition("app.GUI060102PartsSummary")
    sdk.hook(parts:get_method(API.init_summary), function(args)
        if map.has_overview() then
            thread.get_hook_storage().page = core.guard("Eyrie summary", overview_page, args)
        end
    end, function(result)

        local page = map.has_overview() and thread.get_hook_storage().page
        if page then
            core.guard("Eyrie monster rows", populate, page)
        end

        return result
    end)

    local forecast = sdk.find_type_definition("app.GUI060102PartsForcastSummary")
    sdk.hook(forecast:get_method(API.init_forecast), function(args)
        if map.has_overview() then
            core.guard("Eyrie monster forecast", populate_forecast, args)
        end
    end)

    -- The read-only branch disables selection and rejects confirm on both page types.
    answer(API.read_only, 1)

    -- The second line holds the star and strength (0xa053b32). The forecast skips the star at rank 0 (0x87a1f49).
    answer(API.two_lines, 0)
end

function overview.register(source)
    if #sources == 0 then
        install()
    end

    sources[#sources + 1] = source
end

return overview
