local refs = require("ascendance.enemy.refs")
local arrays = {}
local copy, length, value

-- REFramework caches wrappers by address, so an array can come with the one of a freed object, without the array
-- methods. release() makes it forget that wrapper and to_managed_object builds a new one.
function arrays.create(element, count)
    local array = assert(sdk.create_managed_array(element, count))
    if array.get_size then
        return array
    end

    local address = array:get_address()
    array:release()
    return sdk.to_managed_object(address)
end

-- Methods and nested fields can expose a managed array without SystemArray accessors.
function arrays.length(array)
    local size = array.get_size
    if size then
        return size(array)
    end

    length = length or sdk.find_type_definition("System.Array"):get_method("get_Length()")
    return length:call(array)
end

function arrays.entry(array, i)
    local element = array.get_element
    if element then
        return element(array, i)
    end

    value = value or sdk.find_type_definition("System.Array"):get_method("GetValue(System.Int32)")
    return value:call(array, i)
end

-- array[i] = object counts references on top of the native Set (0x6bf8680), which frees the old object early.
function arrays.set(array, i, value)
    if type(value) == "number" then
        array[i] = value
    else
        array:call("Set", i, value)
    end
end

local function scalar(value, field)
    if value == nil or type(value) == "number" or type(value) == "boolean" then
        return value
    end

    return value:get_field(field)
end

function arrays.value(array, index)
    return scalar(arrays.entry(array, index), "m_value")
end

function arrays.enum(array, index)
    return scalar(arrays.entry(array, index), "value__")
end

local function same(a, b)
    if a == b then
        return true
    end

    return a and b and a:get_address() == b:get_address()
end

local function hold(t, object)
    local ref = refs.hold(assert(object))
    t.refs[#t.refs + 1] = ref
    return ref
end

local function release(t)
    for i = #t.refs, 1, -1 do
        refs.drop(t.refs[i])
        t.refs[i] = nil
    end
end

function arrays.new()
    copy = copy or sdk.find_type_definition("System.Array"):get_method("Copy(System.Array, System.Array, System.Int32)")
    assert(copy, "System.Array.Copy unavailable")
    return { refs = {}, fields = {}, owners = {} }
end

function arrays.retain(t, object)
    return hold(t, object)
end

function arrays.allocate(t, element, count)
    local array = hold(t, arrays.create(element, count))
    assert(array:get_size() == count, element)
    return array
end

local function add(t, owner, field, before, after, count, bits)
    local address = owner:get_address()
    local changes = t.owners[address]
    if not changes then
        changes = {}
        t.owners[address] = changes
        hold(t, owner)
    end

    assert(not changes[field], field)

    local edit = {
        owner = owner,
        field = field,
        before = before,
        after = after,
        count = count,
        bits = bits,
    }

    changes[field] = edit
    t.fields[#t.fields + 1] = edit
    return after
end

function arrays.grow(t, owner, field, element, count, size, bits)
    local from = owner:get_field(field)
    assert(from and arrays.length(from) == count and size >= count, field)
    local to = arrays.allocate(t, element, size)
    copy:call(nil, from, to, count)
    return add(t, owner, field, hold(t, from), to, count, bits)
end

function arrays.follow(t, owner, field, names)
    local before = owner:get_field(field)
    local after
    local targets = {}

    for _, name in ipairs(names) do
        local edit = t.owners[owner:get_address()][name]
        targets[#targets + 1] = edit

        if same(before, edit.before) then
            after = edit.after
        end
    end

    assert(not before or after, field)
    add(t, owner, field, before, after)
    t.fields[#t.fields].targets = targets
end

function arrays.bits(t, owner, count, size)
    assert(owner:get_type_definition():is_a("ace.Bitset`1<app.EnemyDef.ID>"), "enemy bitset type")
    local value = owner:get_field("_Value")
    assert(owner:get_field("_MaxElement") == count and size > count, "enemy bitset")
    local words = (count + 31) // 32
    local extra = (size + 31) // 32
    assert(value and arrays.length(value) == words, "enemy bitset length")
    local start = count % 32
    if start ~= 0 then
        assert(arrays.value(value, words - 1) >> start == 0, "occupied enemy bits")
    end

    arrays.grow(t, owner, "_Value", "System.UInt32", words, extra, start)
    add(t, owner, "_MaxElement", count, size)
end

function arrays.test_bit(owner, id)
    assert(id >= 0 and id < owner:get_field("_MaxElement"), "enemy bitset index")
    local words = owner:get_field("_Value")
    return arrays.value(words, id // 32) & (1 << (id % 32)) ~= 0
end

local function matches(edit, expected)
    local current = edit.owner:get_field(edit.field)

    if type(expected) == "number" then
        return current == expected
    end

    return same(current, expected)
end

function arrays.owns(t)
    if not t.committed then
        return false
    end

    for _, edit in ipairs(t.fields) do
        if edit.targets then
            local current = edit.owner:get_field(edit.field)

            for _, target in ipairs(edit.targets) do
                if same(current, target.after) then
                    edit.before = target.before
                    edit.after = target.after
                    break
                end
            end
        end

        if not matches(edit, edit.after) then
            return false, edit.field
        end
    end

    return true
end

local function undo(edit)
    if edit.count then
        -- Preserve native updates to the original slots while a private entry was active.
        copy:call(nil, edit.after, edit.before, edit.count)

        if edit.bits and edit.bits ~= 0 then
            local index = edit.count - 1
            edit.before[index] = arrays.value(edit.before, index) & ((1 << edit.bits) - 1)
        end
    end

    edit.owner:set_field(edit.field, edit.before)
    assert(matches(edit, edit.before), edit.field)
end

function arrays.close(t)
    if t.committed then
        local ok, field = arrays.owns(t)
        if not ok then
            return nil, field
        end

        t.committed = false
    end

    for i = #t.fields, 1, -1 do
        local edit = t.fields[i]
        if edit.written then
            if matches(edit, edit.after) then
                undo(edit)
            elseif not matches(edit, edit.before) then
                return nil, edit.field
            end

            edit.written = nil
        end
    end

    release(t)
    t.closed = true
    return true
end

function arrays.commit(t)
    assert(not t.committed and not t.closed)

    for _, edit in ipairs(t.fields) do
        assert(matches(edit, edit.before), edit.field)
    end

    for _, edit in ipairs(t.fields) do
        edit.written = true

        if not matches(edit, edit.after) then
            edit.owner:set_field(edit.field, edit.after)
        end

        assert(matches(edit, edit.after), edit.field)
    end

    t.committed = true
end

return arrays
