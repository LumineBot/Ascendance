local arrays = require("ascendance.enemy.arrays")
local refs = require("ascendance.enemy.refs")
local party = {}
local kind = "app.user_data.EmParamDifficulty2"
local group_type = "app.user_data.EmParamDifficulty2.cMultiRateTable"
local species_type = "app.user_data.EmParamDifficulty2.cUniqueRateTable"
local leases, holders, edits = {}, {}, {}
local home

local function guid(value)
    return string.pack("<I4I4I4I4", value:read_dword(0) & 0xffffffff, value:read_dword(4) & 0xffffffff,
        value:read_dword(8) & 0xffffffff, value:read_dword(12) & 0xffffffff)
end

local function size(array)
    return array and arrays.length(array) or 0
end

-- A Skybound Eyrie visit swaps the whole table. The rows stay in the game's own one.
local function global()
    local setting = sdk.get_managed_singleton("app.EnemyManager"):get_field("_Setting")
    if home and home.setting == setting:get_address() then
        return home.data
    end

    return setting:get_field("_Difficulty2"), setting
end

local function settle()
    local data, setting = global()
    if setting then
        if home then
            refs.drop(home.data)
        end

        home = { setting = setting:get_address(), data = refs.hold(data) }
    end
end

local function close()
    for i = #edits, 1, -1 do
        local edit = edits[i]
        local current = edit.owner:get_field(edit.field)

        if current and current:get_address() == edit.after:get_address() then
            edit.owner:set_field(edit.field, edit.before)
        end

        for _, ref in pairs({ edit.owner, edit.after, edit.before }) do
            refs.drop(ref)
        end

        edits[i] = nil
    end
end

local function append(owner, field, element, key)
    local before = owner:get_field(field)
    local count, rows = size(before), {}

    for _, lease in pairs(leases) do
        table.move(lease[key], 1, #lease[key], #rows + 1, rows)
    end

    if #rows == 0 then
        return
    end

    local after = refs.hold(assert(arrays.create(element, count + #rows)))

    for i = 0, count - 1 do
        after:call("Set", i, arrays.entry(before, i))
    end

    for i, row in ipairs(rows) do
        after:call("Set", count + i - 1, row)
    end

    edits[#edits + 1] = { owner = refs.hold(owner), field = field, before = before and refs.hold(before), after = after }
    owner:set_field(field, after)
    local current = owner:get_field(field)
    assert(current and current:get_address() == after:get_address(), "difficulty table unavailable")
end

-- getMultiRate (0x9dbb840) and getUniqueRate (0x9dbba40) search the global tables by ID on every call.
local function sync()
    close()

    if next(leases) then
        local data = global()
        append(data:get_field("_MultiRateTblArray"), "_DataArray", group_type, "groups")
        append(data, "_UniqueRateTblArray", species_type, "species")
    end
end

local function stock(id)
    local rows = global():get_field("_MultiRateTblArray"):get_field("_DataArray")
    local own = {}

    for _, lease in pairs(leases) do
        for _, row in ipairs(lease.groups) do
            own[row:get_address()] = true
        end
    end

    for i = 0, size(rows) - 1 do
        local row = arrays.entry(rows, i)
        if not own[row:get_address()] and guid(row:get_field("_InstanceGuid")) == id then
            return true
        end
    end
end

function party.install()
    return sdk.find_type_definition(kind) ~= nil
end

local function validate(data, multi, fixed, rank, extra)
    assert(data:get_type_definition():is_a(kind), "missing private difficulty data")
    assert(type(multi) == "string" and #multi == 16, "invalid party ID")
    local rows = data:get_field("_MultiRateTblArray"):get_field("_DataArray")
    local group = arrays.length(rows) == 1 and arrays.entry(rows, 0)
    assert(group and group:get_type_definition():is_a(group_type) and guid(group:get_field("_InstanceGuid")) == multi,
        "wrong party table")
    local groups, species = { group }, {}

    if fixed or rank then
        assert(math.type(fixed) == "integer" and type(rank) == "string" and #rank == 16, "invalid species modifier")
        local array = data:get_field("_UniqueRateTblArray")
        local row = arrays.length(array) == 1 and arrays.entry(array, 0)
        local rates = row and row:get_type_definition():is_a(species_type)
            and row:get_field("_EmId") == fixed and row:get_field("_UniqueRateTbl")
        local rate = rates and arrays.length(rates) == 1 and arrays.entry(rates, 0)
        assert(rate and rate:get_type_definition():is_a("app.user_data.EmParamDifficulty2.cUniqueRate")
            and guid(rate:get_field("_DifficultyId"):get_field("Value")) == rank,
            "wrong species modifier")
        species[1] = row
    end

    if extra then
        groups[2], species[#species + 1] = extra.group, extra.species
    end

    for _, row in ipairs(groups) do
        assert(not stock(guid(row:get_field("_InstanceGuid"))), "party ID already in use")
    end

    return { groups = groups, species = species, count = 0 }
end

function party.prepare(ticket, data, multi, fixed, rank, extra)
    if not ticket or leases[ticket] then
        return nil, "difficulty owner unavailable"
    end

    local ok, lease = pcall(validate, data, multi, fixed, rank, extra)
    if not ok then
        return nil, lease
    end

    settle()
    leases[ticket] = lease
    local ready, reason = pcall(sync)
    if not ready then
        leases[ticket] = nil
        sync()
        return nil, reason
    end

    return true
end

function party.bind(ticket, holder)
    local lease = leases[ticket]
    local ptr = holder and holder:get_address()
    if not lease or not ptr or holders[ptr] or not holder:get_type_definition():is_a("app.cEnemyContextHolder") then
        return nil, "party holder unavailable"
    end

    holders[ptr] = lease
    lease.count = lease.count + 1
    return true
end

function party.owns(ticket, holder)
    local lease = leases[ticket]

    if holder then
        return lease ~= nil and holders[holder:get_address()] == lease
    end

    return lease ~= nil
end

function party.unbind(ticket, holder)
    if not holder or not party.owns(ticket, holder) then
        return false
    end

    holders[holder:get_address()] = nil
    leases[ticket].count = leases[ticket].count - 1
    return true
end

function party.cleanup(ticket)
    local lease = leases[ticket]
    if not lease or lease.count ~= 0 then
        return false
    end

    leases[ticket] = nil
    sync()
    return true
end

return party
