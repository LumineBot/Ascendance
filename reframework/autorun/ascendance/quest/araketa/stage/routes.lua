local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local refs = require("ascendance.enemy.refs")
local routes = {}
local active, hooks, registering = {}, {}, {}

local bindings = {
    resident = { "app.EnemyManager", "getEnemyStageResident(app.EnemyDef.ID)" },
    area = { "app.user_data.EnemyStageResident", "get_AreaMove()" },
    data = { "ace.cInstanceGuidArray`1<app.user_data.EmParamAreaMove.cPatternData>", "get_DataArray()" },
    guid = { "app.user_data.EmParamAreaMove.cPatternData", "get_InstanceGuid()" },
    pattern = { "app.user_data.EmParamAreaMove", "getPatternData(System.Int32)" },
    register = { "app.mcEnemyAreaMoveCoordinator", "registerEnemy(app.cEnemyContextHolder, app.user_data.EnemyStageResident)" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    id = { "app.cEnemyContext", "get_EmID()" },
}

local api = core.api(bindings)

-- 0x8c3e560 is used by both the layout and the schedule constructor.
local function identity(pattern)
    local value = pattern:call(api.guid)
    local a,b = value:read_dword(0) & 0xffffffff, value:read_dword(4) & 0xffffffff
    local c,d = value:read_dword(8) & 0xffffffff, value:read_dword(12) & 0xffffffff
    local tail = string.pack("<I4I4", c, d)

    return a ~ b ~ c ~ d, string.format("%08x-%04x-%04x-%04x-%012x", a, b & 0xffff, b >> 16,
        string.unpack(">I2", tail), (string.unpack(">I6", tail, 3)))
end

local function patterns(area)
    local list = assert(area:get_field("_PatternDataList"), "Missing area patterns")
    return assert(list:call(api.data), "Missing area pattern array")
end

local function original(entry)
    local resident = entry.owner.manager:call(api.resident, entry.id)
    return resident and resident:call(api.area)
end

local function check(entry, area)
    if area and not core.same(area, entry.route) then
        local data = patterns(area)
        for i = 0, arrays.length(data) - 1 do
            local hash = identity(arrays.entry(data, i))
            assert(hash ~= entry.hash, "Araketa route hash already registered")
        end
    end
end

local function checkOrFail(entry, area)
    local ok, reason = pcall(check, entry, area)
    if not ok then
        entry.owner.error = reason
        error(reason)
    end
end

local function lookup(args)
    if not next(active) or registering[sdk.to_int64(args[1])] then
        return
    end

    local entry = active[sdk.to_int64(args[3]) & 0xffffffff]
    if not entry or entry.owner.error then
        return
    end

    local area = original(entry)
    if area and area:get_address() == sdk.to_int64(args[2]) then
        checkOrFail(entry, area)
        args[2] = sdk.to_ptr(entry.route:get_address())
    end
end

-- 0x67203c3 hashes the USER path, then 0x4705900 scans the pattern array inline.
local function begin(args, saved)
    local holder = sdk.to_managed_object(args[3])
    local em = holder and holder:call(api.em)
    local entry = em and active[em:get_field("AreaMoveRouteID") & 0xffffffff]
    if not entry or entry.owner.error or em:call(api.id) ~= entry.id then
        return
    end

    local resident = entry.owner.manager:call(api.resident, entry.id)
    if resident and resident:get_address() == sdk.to_int64(args[4]) then
        checkOrFail(entry, resident:call(api.area))
        saved.owner = entry.owner
        saved.owner.depth = saved.owner.depth + 1
        args[4] = sdk.to_ptr(entry.resident:get_address())
    end
end

local function register(args)
    if next(active) then
        local saved, ctx = thread.get_hook_storage(), sdk.to_int64(args[1])
        saved.ctx, saved.previous = ctx, registering[ctx]
        registering[ctx] = true
        core.guard("Araketa route registration", begin, args, saved)
    end
end

local function registered(value)
    local saved = thread.get_hook_storage()
    if saved.ctx then
        registering[saved.ctx] = saved.previous

        if saved.owner then
            saved.owner.depth = saved.owner.depth - 1
        end
    end

    return value
end

function routes.install()
    for key in pairs(bindings) do
        assert(api[key], "Missing route method " .. key)
    end

    if not hooks.register then
        local method = sdk.find_type_definition(bindings.register[1]):get_method(api.register)
        sdk.hook(method, register, registered)
        hooks.register = true
    end

    if not hooks.pattern then
        core.shared_pre(bindings.pattern[1], api.pattern, lookup)
        hooks.pattern = true
    end

    return true
end

local function load(ticket, specs)
    routes.install()
    assert(ticket.manager and #specs > 0, "Missing Araketa routes")

    for _, spec in ipairs(specs) do
        assert(math.type(spec.id) == "integer" and spec.path and spec.guid, "Invalid route descriptor")
        local path = spec.resident:gsub("%.user%.3$", ".user")
        local resident = refs.hold(assert(sdk.create_userdata(bindings.area[1], path), path))
        local entry = {owner = ticket, id = spec.id, resident = resident}
        ticket.entries[#ticket.entries + 1] = entry
        local route = assert(resident:call(api.area), "Missing private area data")
        entry.route = route
        local data = patterns(route)
        assert(arrays.length(data) == 1, "Expected one private route")
        local pattern = arrays.entry(data, 0)
        local hash, guid = identity(pattern)
        assert(guid == spec.guid and hash ~= 0 and not active[hash] and not ticket.reserved[hash], "Araketa route identity mismatch")
        entry.hash, ticket.reserved[hash] = hash, true
        local signed = hash < 0x80000000 and hash or hash - 0x100000000
        assert(core.same(route:call(api.pattern, signed), pattern), "Araketa route not found")
        check(entry, original(entry))
    end
end

function routes.prepare(manager, specs)
    local ticket = {manager = manager, entries = {}, reserved = {}, depth = 0}
    local ok, reason = pcall(load, ticket, specs)
    if not ok then
        routes.release(ticket)
        return nil, reason
    end

    return ticket
end

function routes.ready(ticket)
    if not ticket or ticket.closed or ticket.error then
        return false, ticket and ticket.error
    end

    for _, entry in ipairs(ticket.entries) do
        if active[entry.hash] ~= (ticket.live and entry or nil) then
            return false, "Araketa route already in use"
        end
    end

    return true
end

function routes.activate(ticket)
    local ok, reason = routes.ready(ticket)
    if not ok or ticket.live then
        return nil, reason or "Invalid route activation"
    end

    for _, entry in ipairs(ticket.entries) do
        local valid, err = pcall(function() check(entry, original(entry)) end)
        if not valid then
            return nil, err
        end
    end

    for _, entry in ipairs(ticket.entries) do
        active[entry.hash] = entry
    end

    ticket.live = true
    return true
end

function routes.release(ticket)
    if ticket and ticket.depth ~= 0 then
        return false
    end

    if ticket and not ticket.closed then
        ticket.closed = true
        ticket.live = false

        for _, entry in ipairs(ticket.entries) do
            if entry.hash and active[entry.hash] == entry then
                active[entry.hash] = nil
            end

            refs.drop(entry.resident)
        end

        ticket.entries, ticket.manager = nil, nil
    end

    return true
end

return routes
