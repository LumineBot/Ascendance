local arrays = require("ascendance.enemy.arrays")
local refs = require("ascendance.enemy.refs")
local catalog = require("ascendance.enemy.catalog")
local size = {}
local owners, shared = {}, nil
local TYPE = "app.user_data.EmParamSize"

local function source(ticket)
    local manager = ticket.manager
    local settings = manager and manager:get_type_definition():is_a("app.EnemyManager") and manager:get_field("_Setting")
    if settings and settings:get_type_definition():is_a("app.user_data.EnemyManagerSetting") then
        return settings:get_field("_Size")
    end
end

-- getSizeData (0x99bb1c0) searches the manager's table by fixed ID on every call.
local function sync(original)
    if shared then
        if not arrays.close(shared) then
            return false
        end

        shared = nil
    end

    local rows = {}

    for _, owner in pairs(owners) do
        rows[#rows + 1] = owner.entry
    end

    if #rows ~= 0 then
        local count = arrays.length(original:get_field("_EnemySizeTbl"))
        shared = arrays.new()
        local list = arrays.grow(shared, original, "_EnemySizeTbl", TYPE .. ".cSizeData", count, count + #rows)

        for i, row in ipairs(rows) do
            list:call("Set", count + i - 1, row)
        end

        arrays.commit(shared)
    end

    return true
end

function size.install()
    return sdk.find_type_definition(TYPE) ~= nil
end

local function prepare(ticket, path)
    assert(ticket and path and catalog.owns(ticket) and not owners[ticket.id], "enemy size owner unavailable")
    local original = assert(source(ticket), "enemy sizes unavailable")
    local stock = assert(original:get_field("_EnemySizeTbl"), "enemy size table unavailable")

    for i = 0, arrays.length(stock) - 1 do
        local row = arrays.entry(stock, i)
        assert(row and row:get_field("_EmId") ~= ticket.fixed, "enemy size entry occupied")
    end

    local private = assert(sdk.create_userdata(TYPE, path), path)
    local list = private:get_field("_EnemySizeTbl")
    local animals = private:get_field("_AnimalSizeTbl")
    assert(list and arrays.length(list) == 1 and (not animals or arrays.length(animals) == 0), "unexpected size rows")
    local entry = arrays.entry(list, 0)
    assert(entry and entry:get_type_definition():is_a("app.user_data.EmParamSize.cSizeData")
        and entry:get_field("_EmId") == ticket.fixed and entry:get_field("_BaseSize") > 0, "wrong enemy size")

    owners[ticket.id] = {
        ticket = ticket,
        source = original,
        entry = entry,
        private = refs.hold(private),
    }

    assert(sync(original), "enemy size table changed")
end

function size.prepare(ticket, path)
    local held = ticket and owners[ticket.id]
    local ok, reason = pcall(prepare, ticket, path)
    if not ok then
        if not held then
            size.cleanup(ticket)
        end

        return nil, reason
    end

    return true
end

function size.owns(ticket)
    local owner = ticket and owners[ticket.id]
    if not owner or owner.ticket ~= ticket or not catalog.owns(ticket) then
        return false
    end

    local original = source(ticket)
    return original ~= nil and original:get_address() == owner.source:get_address() and arrays.owns(shared) and true or false
end

function size.cleanup(ticket)
    local owner = ticket and owners[ticket.id]
    if not owner or owner.ticket ~= ticket then
        return false
    end

    owners[ticket.id] = nil

    if not sync(owner.source) then
        owners[ticket.id] = owner
        return false
    end

    refs.drop(owner.private)
    return true
end

return size
