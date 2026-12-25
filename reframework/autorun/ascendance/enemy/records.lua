local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local records = {}
local installed, active, marker
local count = core.enum("app.EnemyDef", "MaxID")
local invalid = core.enum("app.EnemyDef.ID", "MAX")

local writers = {
    { "app.cFirstDiscoverySaveHelper", "on(app.EnemyDef.ID)" },
    { "app.EnemyReportUtil", "setReleaseTriggerEvent(app.EnemyDef.ID, app.EnemyReportDef.RELEASE_TYPE)" },
    { "app.EnemyReportUtil", "setReleaseTrigger(app.EnemyDef.ID, app.EnemyReportUtil.RELEASE_TRIGGER_TYPE, app.EnemyReportUtil.HUNT_TARGET_TYPE)" },
    { "app.EnemyReportUtil", "setReleaseTriggerCommon(app.EnemyDef.ID, app.EnemyReportDef.RELEASE_TYPE, System.Boolean)" },
    { "app.EnemyReportUtil", "setEnemyReportState(app.EnemyDef.ID, app.EnemyReportState.STATE, System.Boolean)" },
    { "app.EnemyReportUtil", "setWriteRecord(app.EnemyDef.ID, app.EnemyReportUtil.HUNT_RECORD_TYPE, System.Int32, System.Int32)" },
    { "app.EnemyReportUtil", "setEnemyReportPageState(app.EnemyDef.ID, System.UInt32, app.EnemyReportUtil.PAGE_STATE_VALUE)" },
    { "app.EnemyReportUtil", "setEnemyReportEnemyUnreadState(app.EnemyDef.ID)" },
}

local reload = { "app.cFirstDiscoverySaveHelper", "onAfterLoad()" }

local API = core.api {
    discovery = { "app.CameraManager", "get_Discovery()" },
}

local function index_table()
    local manager = sdk.get_managed_singleton("app.CameraManager")
    local op = manager and manager:call(API.discovery)
    local helper = op and op:get_field("_Save")
    return helper and helper:get_field("_IndexTable"), helper
end

local function owns(ticket)
    local list = index_table()
    return list and ticket.discoveryIndex and list:get_address() == ticket.discoveryIndex:get_address()
end

local function fail(ticket, reason)
    ticket.failure = reason
    core.fail("Enemy discovery", reason)
end

-- Only the added entry of the temporary index. The native writer reaches the save at 0x5cfcb6b.
local function discover(ticket, ptr)
    local list, helper = index_table()
    if list and helper:get_address() == sdk.to_int64(ptr) and list:get_address() == ticket.discoveryIndex:get_address() then
        local value = arrays.value(list, ticket.id)
        if value == -1 then
            local length = helper:get_field("_Length")
            if length < 0 then
                return fail(ticket, "Invalid discovery length")
            end

            list[ticket.id] = length

            if arrays.value(list, ticket.id) ~= length then
                return fail(ticket, "First discovery marker rejected")
            end

            marker = { id = ticket.id, value = length, helper = helper:get_address(), index = list:get_address() }
        elseif not marker or value ~= marker.value then
            fail(ticket, "First discovery marker changed")
        end
    else
        fail(ticket, "First discovery index changed")
    end
end

local function current_index()
    local list, helper = index_table()
    if list and helper:get_address() == marker.helper and list:get_address() == marker.index
        and active.id == marker.id and active.discoveryIndex and active.discoveryIndex:get_address() == marker.index then
        return list
    end
end

-- Fast travel rebuilds the native index at 0x5cfcbe2, including the extra slot.
local function before_load(ptr)
    if marker and marker.helper == sdk.to_int64(ptr) then
        local list = current_index()
        if list and arrays.value(list, active.id) == marker.value then
            thread.get_hook_storage().discovery = marker
        end
    end
end

local function after_load()
    if marker and thread.get_hook_storage().discovery == marker then
        local list = current_index()
        if list and arrays.value(list, active.id) == -1 then
            list[active.id] = marker.value

            if arrays.value(list, active.id) ~= marker.value then
                fail(active, "First discovery marker rejected")
            end
        end
    end
end

local function guard(signature)
    local discovery = signature == "on(app.EnemyDef.ID)"
    local trigger = signature:match("^setReleaseTrigger%(")
    local report = trigger or signature:match("^setWriteRecord%(")
    local slot = discovery and 3 or 2

    return function(args)
        local ticket = active
        if not ticket then
            return
        end

        local id = sdk.to_int64(args[slot]) & 0xffffffff
        local release = trigger and (sdk.to_int64(args[3]) & 0xffffffff)
        if id == ticket.id or report and ticket.blocks_record and ticket.blocks_record(sdk.to_int64(args[1]), id, release) then
            thread.get_hook_storage().private = true

            if discovery then
                core.guard("Enemy discovery", discover, ticket, args[2])
            end

            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end
end

local function post(value)
    if thread.get_hook_storage().private then
        return sdk.to_ptr(0)
    end

    return value
end

function records.install()
    if installed then
        return true
    end

    if not (count and invalid and API.discovery) then
        return nil, "Enemy record bindings unavailable"
    end

    local methods = {}

    for i, pair in ipairs(writers) do
        local td = sdk.find_type_definition(pair[1])
        local method = td and td:get_method(pair[2])
        if not method then
            return nil, pair[2]
        end

        methods[i] = method
    end

    local loaded = sdk.find_type_definition(reload[1]):get_method(reload[2])
    if not loaded then
        return nil, reload[2]
    end

    for i, method in ipairs(methods) do
        sdk.hook(method, guard(writers[i][2]), post)
    end

    sdk.hook(loaded, function(args)
        core.guard("Enemy discovery load", before_load, args[2])
    end, function(value)

        core.guard("Enemy discovery load", after_load)
        return value
    end)

    installed = true
    return true
end

function records.activate(ticket)
    if active or not installed or not ticket or not ticket.offline() or ticket.failure then
        return nil, "Enemy records unavailable"
    end

    local id, list = ticket.id, ticket.discoveryIndex
    if math.type(id) ~= "integer" or id <= count or id == invalid or not list or arrays.length(list) <= id
        or not owns(ticket) or arrays.value(list, id) ~= -1 then
        return nil, "Missing private discovery index"
    end

    active = ticket
    return true
end

function records.owns(ticket)
    return ticket and active == ticket and not ticket.failure and ticket.offline() and owns(ticket)
end

function records.cleanup(ticket)
    if not ticket or active ~= ticket then
        return false
    end

    if not owns(ticket) then
        return false, "First discovery index changed"
    end

    local id, list = ticket.id, ticket.discoveryIndex
    local value = arrays.value(list, id)
    if value ~= -1 then
        if not marker or marker.value ~= value then
            return false, "First discovery marker changed"
        end

        list[id] = -1

        if arrays.value(list, id) ~= -1 then
            return false, "First discovery marker still in use"
        end
    end

    active, marker = nil, nil
    return true
end

return records
