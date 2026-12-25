local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local catalog = require("ascendance.enemy.catalog")
local weakness = {}
local active
local stock = core.enum("app.EnemyDef", "MaxID")
local attributes = core.enum("app.HitDef.ATTR", "MAX")
local user = "app.user_data.EmParamWeakAttr"
local field = "_RuntimeDataArray"

local methods = {
    init = { "app.user_data.EmParamWeakAttr", ".ctor()" },
    weak = { "app.user_data.EmParamWeakAttr", "isWeakAttr(app.EnemyDef.ID, app.HitDef.ATTR)" },
    rank = { "System.Array", "get_Rank()" },
    total = { "System.Array", "get_Length()" },
    length = { "System.Array", "GetLength(System.Int32)" },
}

local api = core.api(methods)

local function source(t)
    local settings = t.manager:get_field("_Setting")
    assert(settings:get_type_definition():is_a("app.user_data.EnemyManagerSetting"))
    return settings:get_field("_WeakAttr")
end

local function shape(a, n)
    local count = n * attributes
    assert(a:call(api.total) == count and a:read_dword(0x1c) == count, "Enemy attribute capacity")
    assert(a:call(api.rank) == 2 and a:read_dword(0x18) == 2, "Enemy attribute rank")
    assert(a:read_dword(0x20 + count) == n and a:read_dword(0x24 + count) == attributes, "Enemy attribute stride")
    assert(a:call(api.length, 0) == n and a:call(api.length, 1) == attributes, "Enemy attribute dimensions")
end

-- SystemArray.get_size calls GetLength(0). The native lookup at 0x4a4b474 uses the full Boolean matrix.
local function cell(matrix, index)
    local byte = matrix:read_byte(0x20 + index)
    assert(byte == 0 or byte == 1, "Invalid weakness flag")
    return byte == 1
end

local function set(matrix, index, value)
    matrix:write_byte(0x20 + index, value and 1 or 0)
    assert(cell(matrix, index) == value, "Enemy weakness write failed")
end

local function verify(owner, matrix, id)
    for k = 0, attributes - 1 do
        assert(owner:call(api.weak, id, k) == cell(matrix, id * attributes + k), "Enemy attribute mismatch")
    end
end

local function release(s)
    for i = #s.refs, 1, -1 do
        s.refs[i]:release()
        s.refs[i] = nil
    end
end

local function hold(s, object)
    s.refs[#s.refs + 1] = assert(object):add_ref()
    return object
end

local function allocate(s, t)
    assert(stock == 150 and attributes == 6 and t.size > t.id)

    for name, pair in pairs(methods) do
        assert(api[name], pair[2])
    end

    local owner = hold(s, source(t))
    local original = hold(s, owner:get_field(field))
    shape(original, stock)
    local count = t.size * attributes
    local matrix = hold(s, arrays.create("System.Boolean", count + 8))
    assert(arrays.length(matrix) == count + 8 and matrix:read_dword(0x1c) == count + 8)
    assert(matrix:call(api.rank) == 1 and matrix:read_dword(0x18) == 1)
    assert(matrix:read_dword(0x10) == original:read_dword(0x10) and matrix:read_dword(0x14) == original:read_dword(0x14))

    for i = 0, stock * attributes - 1 do
        set(matrix, i, cell(original, i))
    end

    -- 0xb03513e reserves two Int32 dimensions after the Boolean cells. Only reshape the new buffer.
    matrix:write_dword(0x20 + count, t.size)
    matrix:write_dword(0x24 + count, attributes)
    matrix:write_dword(0x1c, count)
    matrix:write_dword(0x18, 2)
    shape(matrix, t.size)

    for i = 0, stock * attributes - 1 do
        assert(cell(matrix, i) == cell(original, i))
    end

    local probe = hold(s, sdk.create_instance(user))
    if not probe:get_field(field) then
        probe:call(api.init)
    end

    assert(not core.same(probe, owner) and not core.same(probe:get_field(field), original))
    probe:set_field(field, matrix)
    assert(core.same(probe:get_field(field), matrix))
    verify(probe, matrix, 0)
    verify(probe, matrix, stock - 1)

    for k = 0, attributes - 1 do
        local index = count - attributes + k
        assert(not cell(matrix, index))
        set(matrix, index, true)
        verify(probe, matrix, t.size - 1)
        set(matrix, index, false)
    end

    s.owner, s.original, s.matrix, s.probe, s.size = owner, original, matrix, probe, t.size
end

local function write(s, id, values)
    for k = 0, attributes - 1 do
        local index = id * attributes + k
        set(s.matrix, index, values[k] == true)
    end

    verify(s.probe, s.matrix, id)
end

local function same(s, t)
    return s.size == t.size and core.same(source(t), s.owner) and core.same(s.owner:get_field(field), s.matrix)
end

local function prepare(s, t, list)
    if active then
        assert(same(s, t), "Enemy attribute data changed")
    else
        allocate(s, t)
    end

    local values = {}

    for _, key in ipairs(list) do
        assert(math.type(key) == "integer" and key > 0 and key < attributes and not values[key])
        values[key] = true
    end

    for k = 0, attributes - 1 do
        assert(not cell(s.matrix, t.id * attributes + k), "Enemy weakness already set")
    end

    s.pending = t
    write(s, t.id, values)

    if not active then
        assert(core.same(s.owner:get_field(field), s.original))
        s.owner:set_field(field, s.matrix)
    end

    assert(same(s, t))
    verify(s.owner, s.matrix, t.id)
    s.tickets[t.id] = { owner = t, values = values }
    s.pending = nil
    active = s
end

function weakness.prepare(t, list)
    if not t or not catalog.owns(t) or not list or active and active.tickets[t.id] then
        return nil, "Enemy weakness unavailable"
    end

    local s = active or { refs = {}, tickets = {} }
    local ok, why = pcall(prepare, s, t, list)
    if not ok then
        if not active then
            if s.owner and core.same(s.owner:get_field(field), s.matrix) then
                s.owner:set_field(field, s.original)
            end

            release(s)
        elseif s.pending == t then
            write(s, t.id, {})
            s.pending = nil
        end

        return nil, why
    end

    return true
end

function weakness.owns(t)
    local slot = active and t and active.tickets[t.id]
    if not slot or slot.owner ~= t or not catalog.owns(t) or not same(active, t) then
        return false
    end

    for k = 0, attributes - 1 do
        if cell(active.matrix, t.id * attributes + k) ~= (slot.values[k] == true) then
            return false
        end
    end

    return true
end

function weakness.cleanup(t)
    local s = active
    local slot = s and t and s.tickets[t.id]
    if not slot or slot.owner ~= t or not same(s, t) then
        return false
    end

    write(s, t.id, {})
    s.tickets[t.id] = nil

    if not next(s.tickets) then
        s.owner:set_field(field, s.original)
        assert(core.same(s.owner:get_field(field), s.original))
        release(s)
        active = nil
    end

    return true
end

return weakness
