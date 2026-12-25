local arrays = require("ascendance.enemy.arrays")
local roster = {}
local rows = "ace.user_data.ExcelUserData.cData"

local tableTypes = {
    { "EnemyData", "data", "_enemyId", 0 },
    { "EnemyQuestData", "quest", "_enemyId", 0 },
    { "EnemyCountData", "count", "_EnemyId", -1 },
}

local function same(a, b)
    return a == b or (a and b and type(a) ~= "number" and a:get_address() == b:get_address())
end

local function read(item)
    if type(item.key) == "number" then
        if type(item.before) == "number" then
            return arrays.value(item.owner, item.key)
        end

        return arrays.entry(item.owner, item.key)
    end

    return item.owner:get_field(item.key)
end

local function write(item, value)
    if type(item.key) == "number" then
        arrays.set(item.owner, item.key, value)
    else
        item.owner:set_field(item.key, value)
    end

    assert(same(read(item), value), "Enemy roster write failed")
end

local function change(plan, owner, key, before, after)
    local edit = { owner = owner, key = key, before = before, after = after }
    assert(same(read(edit), before), "Enemy roster changed " .. key)

    if not same(before, after) then
        plan[#plan + 1] = edit
    end
end

local function sheet(s, owner, field, element)
    local base = arrays.retain(s.fields, owner:get_field(field))
    return { owner = owner, field = field, base = base, count = arrays.length(base), element = element }
end

function roster.init(s, settings, count)
    s.sheets = { sheet(s, s.manager, "_ValidEmIds", "app.EnemyDef.ID") }

    for _, spec in ipairs(tableTypes) do
        local name, key, id, missing = table.unpack(spec)
        local field = "_" .. name
        local list = sheet(s, settings:get_field(field), "_Values", rows)
        list.key, list.name, list.id, list.missing = key, name, id, missing
        list.map = arrays.grow(s.fields, settings, name .. "Index", "System.Int32", count, s.size)

        for i = count, s.size - 1 do
            list.map[i] = missing
        end

        s.sheets[#s.sheets + 1] = list
    end

    s.order, s.byID = {}, {}
end

local function row_at(list, values, index)
    if not list.key then
        return arrays.enum(values, index)
    end

    return arrays.entry(values, index)
end

function roster.read(s, t, spec)
    t.rows = {}

    for _, list in ipairs(s.sheets) do
        if list.key then
            local path = assert(spec[list.key])
            local data = arrays.retain(t.assets, sdk.create_userdata("app.user_data." .. list.name, path))
            assert(data:get_type_definition():is_a("ace.user_data.ExcelUserData"), path)
            local entries = data:get_field("_Values")
            assert(entries and arrays.length(entries) == 1, path)
            local row = arrays.entry(entries, 0)
            assert(row and row:get_field(list.id) == t.fixed and row:get_field("_Index") == 0, path)
            t.rows[list.key] = row
        end

        for i = 0, list.count - 1 do
            local value = row_at(list, list.base, i)

            if list.key then
                assert(not value or value:get_field(list.id) ~= t.fixed, list.name)
            else
                assert(value ~= t.id, "enemy already registered")
            end
        end
    end
end

local function position(list, index)
    return index and list.count + index - 1
end

local function entry(list, t)
    return list.key and t.rows[list.key] or t.id
end

local function resize(s, plan, list)
    local previous = s.live and s.live[list] or list.base
    local values = list.base

    if #plan.order > 0 then
        values = arrays.allocate(plan.memory, list.element, list.count + #plan.order)
    end

    for i = 0, list.count - 1 do
        local value = row_at(list, list.base, i)
        assert(same(value, row_at(list, previous, i)), "Stock enemy roster changed")

        if values ~= list.base then
            arrays.set(values, i, value)
        end
    end

    for i, t in ipairs(s.order) do
        assert(same(row_at(list, previous, position(list, i)), entry(list, t)), "Enemy row replaced")
    end

    for i, t in ipairs(plan.order) do
        local k = position(list, i)
        arrays.set(values, k, entry(list, t))
        assert(same(row_at(list, values, k), entry(list, t)), "Enemy roster allocation failed")
    end

    if list.key then
        for t, index in pairs(plan.indices) do
            local before, after = position(list, index.before), position(list, index.after)
            change(plan, entry(list, t), "_Index", before or 0, after or 0)
            change(plan, list.map, t.id, before or list.missing, after or list.missing)
        end
    end

    plan[list] = values
    change(plan, list.owner, list.field, previous, values)
end

local function arrange(s, plan, ticket, add)
    for i, t in ipairs(s.order) do
        plan.indices[t] = { before = i }

        if t ~= ticket then
            plan.order[#plan.order + 1] = t
            plan.indices[t].after = #plan.order
        end
    end

    if add then
        assert(not plan.indices[ticket])
        plan.order[#plan.order + 1] = ticket
        plan.indices[ticket] = { after = #plan.order }
    else
        assert(plan.indices[ticket])
    end

    for _, cell in ipairs(ticket.cells) do
        if add then
            change(plan, cell.array, ticket.id, cell.empty, cell.value)
        else
            change(plan, cell.array, ticket.id, cell.value, cell.empty)
        end
    end

    for _, list in ipairs(s.sheets) do
        resize(s, plan, list)
    end

    for i, item in ipairs(plan) do
        plan.written = i
        write(item, item.after)
    end
end

local function undo(plan)
    for i = plan.written, 1, -1 do
        local item = plan[i]
        local current = read(item)
        if same(current, item.after) then
            write(item, item.before)
        else
            assert(same(current, item.before), "Enemy roster ownership lost")
        end
    end

    assert(arrays.close(plan.memory))
end

function roster.recover(s)
    if s.pending then
        undo(s.pending)
        s.pending = nil
    end
end

function roster.publish(s, t, add)
    assert(not s.pending and (s.byID[t.id] == nil) == add)
    local plan = { memory = arrays.new(), order = {}, indices = {}, written = 0 }
    s.pending = plan
    local ok, why = pcall(arrange, s, plan, t, add)
    if not ok then
        roster.recover(s)
        error(why)
    end

    if s.live then
        assert(arrays.close(s.live.memory))
    end

    s.order = plan.order
    s.byID[t.id] = add and t or nil
    s.live = { memory = plan.memory }

    for _, list in ipairs(s.sheets) do
        s.live[list] = plan[list]
    end

    s.pending = nil
end

function roster.owns(s, t)
    if s.pending or s.byID[t.id] ~= t or not s.live then
        return false
    end

    for _, list in ipairs(s.sheets) do
        if not same(list.owner:get_field(list.field), s.live[list]) then
            return false
        end
    end

    return true
end

return roster
