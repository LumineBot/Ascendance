local core = require("ascendance.core")
local lookup = {}

local METHODS = {
    data = { "app.EnemyDef", "Data(app.EnemyDef.ID)" },
    quest = { "app.EnemyDef", "QuestData(app.EnemyDef.ID)" },
    count_id = { "app.user_data.EnemyCountData.cData", "get_EnemyId()" },
    data_fixed = { "app.user_data.EnemyData.cData", "get_enemyId()" },
    quest_fixed = { "app.user_data.EnemyQuestData.cData", "get_enemyId()" },
}

local api = core.api(METHODS)
local invalid = core.enum("app.EnemyDef.ID", "INVALID")
local installed
local pending
local current = {}

local function redirect(key)
    return function(args)
        if pending then
            pending[key] = nil
        end

        local owner = current[sdk.to_int64(args[2]) & 0xffffffff]
        if owner then
            thread.get_hook_storage().entry = owner.rows[key]
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end
end

local function result(value)
    local row = thread.get_hook_storage().entry
    return row and sdk.to_ptr(row:get_address()) or value
end

function lookup.install()
    if installed ~= nil then
        return installed
    end

    installed = false

    for name in pairs(METHODS) do
        if not api[name] then
            return false
        end
    end

    -- Both getters fall back to row 0 for every ID >= 150 before reading the index.
    local td = sdk.find_type_definition("app.EnemyDef")
    pending = {}

    for _, key in ipairs({ "data", "quest" }) do
        local pre = redirect(key)
        pending[key] = td:get_method(api[key])

        sdk.hook(pending[key], function(args)
            return core.guard("quest enemy data", pre, args)
        end, result)
    end

    installed = true
    return true
end

-- The DLL queues sdk.hook at 0x1b3d4e. Both INVALID lookups are read-only (0xa2bf9d2, 0xa2c0422).
function lookup.prepared()
    if not lookup.install() or invalid ~= -1 then
        return nil, "enemy lookup hooks unavailable"
    end

    if pending then
        for _, method in pairs(pending) do
            method:call(nil, invalid)
        end

        if next(pending) then
            return false
        end

        pending = nil
    end

    return true
end

function lookup.prepare(ticket, rows)
    if not installed or not ticket or not rows or not rows.data or not rows.quest or not rows.count then
        return false
    end

    if math.type(ticket.id) ~= "integer" or ticket.id < 150 or math.type(ticket.fixed) ~= "integer" then
        return false
    end

    if current[ticket.id] then
        local owner = current[ticket.id]
        return owner.ticket == ticket and owner.rows == rows
    end

    if rows.data:call(api.data_fixed) ~= ticket.fixed or rows.quest:call(api.quest_fixed) ~= ticket.fixed then
        return false
    end

    if rows.count:get_field("_EnemyId") ~= ticket.fixed or rows.count:call(api.count_id) ~= ticket.id then
        return false
    end

    current[ticket.id] = { rows = rows, ticket = ticket }
    return true
end

function lookup.cleanup(ticket)
    if current[ticket.id] and current[ticket.id].ticket == ticket then
        current[ticket.id] = nil
    end
end

return lookup
