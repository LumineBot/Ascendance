local refs = require("ascendance.enemy.refs")
local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local supplies = {}

local METHODS = {
    setup = { "app.cQuestFlowParam", "setup(app.cActiveQuestData)" },
    clear = { "app.cQuestFlowParam", "clear()" },
    director = { "app.MissionManager", "get_QuestDirector()" },
    param = { "app.cQuestDirector", "get_Param()" },
    active = { "app.cQuestDirector", "get_QuestData()" },
    rows = { "app.user_data.SupplyItemData", "get_Values()" },
    id = { "app.user_data.SupplyItemData.cData", "get_Id()" },
    item = { "app.user_data.SupplyItemData.cData", "get_ItemId()" },
    timing = { "app.user_data.SupplyItemData.cData", "get_Timing()" },
    rule = { "app.FacilitySupplyItems", "getDirect(app.SupplyItemDef.TIMING)" },
    valid = { "app.FacilitySupplyItems.cDirect", "isValid(app.user_data.SupplyItemData.cData, System.Int32)" },
    init = { "app.FacilitySupplyItems.cActiveQuestContext", "init(app.cActiveQuestData)" },
    matches = { "app.FacilitySupplyItems", "checkQuestData(app.user_data.SupplyItemData.cData, app.FacilitySupplyItems.cActiveQuestContext)" },
    schedule = { "app.FacilitySupplyItems", "newSchedule(app.FacilitySupplyItems, app.user_data.SupplyItemData.cData)" },
    add = { "app.FacilitySupplyItems", "addSupplySchedule(app.SupplyItemDef.ID)" },
    direct = { "app.FacilitySupplyItems", "requestSupplyDirectly(app.SupplyItemDef.ID, app.SupplyItemDef.TIMING, System.Int32)" },
}

local API = core.api(METHODS)

local INVALID = core.enum("app.SupplyItemDef.ID", "INVALID")
local MAX = core.enum("app.SupplyItemDef.TIMING", "MAX")
local installed, factory, current
local definitions = {}

local function remove_pending(s, field, scheduled)
    local list = s.facility:get_field(field)
    if not list then
        return
    end

    for i = list:call("get_Count") - 1, 0, -1 do
        local item = list:call("get_Item", i)
        if item and scheduled then
            item = item:get_field("Data")
        end

        if item and s.owned[item:get_address()] then
            list:call("RemoveAt", i)
        end
    end
end

local function finish(s)
    if s == current then
        current = nil
    end

    s.flow = nil

    if s.facility then
        core.guard("pending supplies", remove_pending, s, "_RequestList", false)
        core.guard("timed supplies", remove_pending, s, "_ScheduleList", true)
        s.facility:release()
        s.facility = nil
    end
end

function supplies.cleanup(definition)
    local s = definitions[definition]
    if s then
        definitions[definition] = nil
        finish(s)
        refs.drop(s.data)
    end
end

local function setup(args)
    local active = sdk.to_managed_object(args[3])
    if not active then
        return
    end

    for _, s in pairs(definitions) do
        if s.matches(active) then
            local storage = thread.get_hook_storage()
            storage.owner = s
            storage.param = sdk.to_managed_object(args[2])
            return
        end
    end
end

local function configure(s, param)
    if definitions[s.definition] ~= s then
        return
    end

    if current then
        finish(current)
    end

    -- Flow setup maps an invalid supply ID to the default schedule at 0xa00580f.
    param:set_field("SupplyID", INVALID)

    if param:get_field("SupplyID") == INVALID then
        s.flow = param:get_address()
        current = s
        return true
    end
end

local function accept(result)
    local storage = thread.get_hook_storage()
    if storage.owner and sdk.to_int64(result) & 0xff ~= 0 then
        if not core.guard("quest supply flow", configure, storage.owner, storage.param) then
            return sdk.to_ptr(0)
        end
    end

    return result
end

local function matches(s)
    local manager = sdk.get_managed_singleton("app.MissionManager")
    local director = manager and manager:call(API.director)
    local param = director and director:call(API.param)

    if param and param:get_address() == s.flow and param:get_field("SupplyID") == INVALID then
        local active = director:call(API.active)
        if active and s.matches(active) then
            return active
        end
    end
end

local function deliver(args, scheduled)
    local s = current
    if not s or not s.flow or sdk.to_int64(args[3]) & 0xffffffff ~= INVALID & 0xffffffff then
        return
    end

    local active = matches(s)
    local facility = active and sdk.to_managed_object(args[2])

    if not facility or s.facility and s.facility:get_address() ~= facility:get_address() then
        return
    end

    local context = sdk.create_instance("app.FacilitySupplyItems.cActiveQuestContext")
    context:call(API.init, active)
    local ready = {}
    local first = scheduled and 0 or sdk.to_int64(args[4]) & 0xffffffff
    local value = not scheduled and sdk.to_int64(args[5]) & 0xffffffff

    for timing = first, scheduled and MAX - 1 or first do
        local group = s.rows[timing]
        local rule = group and facility:call(API.rule, timing)

        if group and (rule == nil) == scheduled then
            for _, row in ipairs(group) do
                if (not rule or rule:call(API.valid, row, value)) and facility:call(API.matches, row, context) then
                    ready[#ready + 1] = scheduled and assert(factory:call(nil, facility, row)) or row
                end
            end
        end
    end

    s.facility = s.facility or facility:add_ref()
    local list = facility:get_field(scheduled and "_ScheduleList" or "_RequestList")

    for _, item in ipairs(ready) do
        list:call("Add", item)
    end
end

local function clear(args)
    if current and current.flow == sdk.to_int64(args[2]) then
        finish(current)
    end
end

function supplies.install()
    if installed ~= nil then
        return installed
    end

    installed = false
    local flow = sdk.find_type_definition("app.cQuestFlowParam")
    local facility = sdk.find_type_definition("app.FacilitySupplyItems")

    for name in pairs(METHODS) do
        if not API[name] then
            return false
        end
    end

    if not (flow and facility and INVALID and MAX) then
        return false
    end

    factory = facility:get_method(API.schedule)

    sdk.hook(facility:get_method(API.direct), function(args)
        core.guard("direct quest supplies", deliver, args, false)
    end)

    sdk.hook(facility:get_method(API.add), function(args)
        core.guard("quest supply schedule", deliver, args, true)
    end)

    sdk.hook(flow:get_method(API.clear), function(args)
        core.guard("quest supply cleanup", clear, args)
    end)

    sdk.hook(flow:get_method(API.setup), function(args)
        core.guard("quest supply setup", setup, args)
    end, accept)

    installed = true
    return true
end

function supplies.prepare(definition, matches_quest)
    if not installed or not definition or type(matches_quest) ~= "function" then
        return false
    end

    if definitions[definition] then
        return definitions[definition].matches == matches_quest
    end

    local data = sdk.create_userdata("app.user_data.SupplyItemData", definition.path)
    local rows = data and data:call(API.rows)
    if not rows or arrays.length(rows) ~= definition.count or definition.count <= 0 then
        return false
    end

    local s = {
        definition = definition,
        matches = matches_quest,
        owned = {},
        rows = {},
    }

    for index = 0, arrays.length(rows) - 1 do
        local row = arrays.entry(rows, index)
        if not row or row:call(API.id) ~= INVALID or row:call(API.item) < 0 then
            return false
        end

        s.owned[row:get_address()] = true
        local timing = row:call(API.timing)
        if timing < 0 or timing >= MAX then
            return false
        end

        s.rows[timing] = s.rows[timing] or {}
        table.insert(s.rows[timing], row)
    end

    s.data = refs.hold(data)
    definitions[definition] = s
    return true
end

return supplies
