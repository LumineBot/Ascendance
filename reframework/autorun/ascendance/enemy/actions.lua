local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local refs = require("ascendance.enemy.refs")
local probe = require("ascendance.enemy.probe")
local actions = {}
local active, installed
local pools = {}
local class_data = "ace.user_data.ActionID.cClassData"
local pack_type = "System.ValueTuple`2<ace.ACTION_ID,ace.cActionBase>"

local methods = {
    classes = { "ace.cActionIDHolder", "getClassTable()" },
    build = { "app.CharacterBase", "buildAction(System.Int32, System.Int32, System.Collections.Generic.IReadOnlyList`1<ace.user_data.ActionID.cClassData>)" },
    attach = { "app.CharacterBase", "<buildAction>b__258_0(app.cCharacterActionBase)" },
    controller = { "app.CharacterBase", "get_BaseActionController()" },
    holder = { "app.CharacterBase", "get_CharaParamHolder()" },
    ids = { "app.CharacterParamHolder", "getActionID(System.Int32, System.Int32)" },
    params = { "app.CharacterParamHolder", "getActionParam(System.Int32, System.Int32)" },
    apply = { "ace.cActionController", "applyActionParam(System.Int32, ace.user_data.ActionParam)" },
    count = { "ace.cActionController", "getActionNum(System.Int32)" },
    action = { "ace.cActionController", "getAction(System.Int32, System.Int32)" },
    create = { "System.Activator", "CreateInstance(System.Type)" },
    set_main = { "System.Collections.Generic.List`1<ace.cActionBase>", "set_Item(System.Int32, ace.cActionBase)" },
    remove = { "System.Collections.Generic.List`1<ace.user_data.ActionParam.cBranchedParam>", "RemoveAt(System.Int32)" },
}

local API = core.api(methods)
local defs = {}

local function guid(value)
    return string.pack("<I4I4I4I4", value:read_dword(0) & 0xffffffff, value:read_dword(4) & 0xffffffff,
        value:read_dword(8) & 0xffffffff, value:read_dword(12) & 0xffffffff)
end

local function key(value)
    if type(value) ~= "string" then
        return
    end

    if #value == 16 then
        return value
    end

    local a, b, c, d, e = value:match("^(%x+)%-(%x+)%-(%x+)%-(%x+)%-(%x+)$")
    if a and #a == 8 and #b == 4 and #c == 4 and #d == 4 and #e == 12 then
        local tail = (d .. e):gsub("%x%x", function(hex) return string.char(tonumber(hex, 16)) end)
        return string.pack("<I4I2I2", tonumber(a, 16), tonumber(b, 16), tonumber(c, 16)) .. tail
    end
end

local function retain(h, object)
    object = refs.hold(assert(object, "Missing action resource"))
    h.refs[#h.refs + 1] = object
    return object
end

local function items(list, size)
    assert(list and list:get_field("_size") == size, "Invalid action count")
    local array = list:get_field("_items")
    assert(array and arrays.length(array) >= size, "Missing action entries")
    return array
end

local function same(a, b)
    return a and b and a:get_address() == b:get_address()
end

local function matches(h, holder)
    return holder and same(holder:get_field("_ActionID"), h.ids) and guid(holder:get_field("_ExportGuid")) == h.export
end

local function components(action, expected)
    if not expected then
        return
    end

    local container = action:get_field("_ActionComponentArray")
    local list = container and container:get_field("_ElementList")
    local elements = items(list, #expected)

    for index, name in ipairs(expected) do
        local item = arrays.entry(elements, index - 1)
        local component = item and item:get_type_definition():is_a(
            "app.AppActionUtil.cActionParamEditableArray`1.cElement<app.cCharacterActionComponentBase>") and item:get_field("Data")
        assert(component and component:get_type_definition():get_full_name() == name, "Enemy component mismatch " .. name)
    end
end

-- ActionParam.onLoad reshapes main entries at 0x51f5146. The private last branch retains the original order.
local function template(h, row, position, info, current, pending)
    if row.buffered then
        local lists = h.params:get_field("_BranchedParamsList")
        local branches = arrays.entry(items(lists, lists:get_field("_size")), position)
        assert(branches:get_type_definition():is_a("ace.user_data.ActionParam.cBranchedParams"))
        local list = branches:get_field("_Params")
        local count = list:get_field("_size")

        if current:get_type_definition():get_full_name() == "ace.cActionBase" then
            assert(count == row.branchCount + 1, "Missing private action template")
            local extra = arrays.entry(items(list, count), count - 1)
            assert(extra:get_type_definition():is_a("ace.user_data.ActionParam.cBranchedParam")
                and guid(extra:get_field("_Guid")) == guid(info:get_field("_Guid")), "Unexpected private action template")
            current = assert(extra:get_field("_ActionClass"))
            pending[#pending + 1] = { index = position, value = current, list = list, count = count - 1 }
        else
            assert(count == row.branchCount, "Enemy action branch count")
        end
    end

    assert(current:get_type_definition():get_full_name() == row.class, "Enemy parameter class mismatch")
    components(current, row.components)
    return current
end

local function assign(array, index, entry)
    array[index] = entry
end

-- Array.Set retains references independently of the temporary value.
local function store(array, index, entry, field)
    local ok, why = pcall(assign, array, index, entry)
    entry:set_field(field, nil)
    assert(ok, why)
end

local function class_table(h, spec)
    local count = #spec.rows
    h.params = retain(h, sdk.create_userdata("ace.user_data.ActionParam", spec.params))
    h.ids = retain(h, sdk.create_userdata("ace.user_data.ActionID", spec.ids))
    local holder = h.params:get_field("_ActionIDHolder")
    h.export = guid(holder:get_field("_ExportGuid"))
    assert(matches(h, holder), "Enemy action ID mismatch")
    assert(h.ids:get_type_definition():is_a("ace.user_data.ActionID"))
    local data = h.ids:get_field("_ActionIDArray"):get_field("_DataArray")
    assert(arrays.length(data) == count, "Enemy action ID count")
    local info_list = h.params:get_field("_ActionInfoList")
    local length = info_list:get_field("_size")
    local infos = items(info_list, length)
    local params = items(h.params:get_field("_ActionClassList"), length)
    local indices = {}

    -- applyParam looks up the GUID at 0x106c7e. Parameter order can differ from the action IDs.
    for i = 0, length - 1 do
        local info = arrays.entry(infos, i)
        assert(info:get_type_definition():is_a("ace.user_data.ActionParam.cInfo"))
        local id = guid(info:get_field("_ActionGuid"))
        assert(not indices[id], "Duplicate enemy action parameter")
        indices[id] = i
    end

    local td = assert(sdk.find_type_definition(class_data))
    h.classes = retain(h, arrays.create(class_data, count))
    local seen, pending = {}, {}

    for i, row in ipairs(spec.rows) do
        local index = i - 1
        assert(row.id == index and row.category == 0, "Invalid enemy action slot")
        local id = arrays.entry(data, index)
        assert(id:get_type_definition():is_a("ace.user_data.ActionID.cID"), "Invalid enemy action metadata")
        local raw = id:get_field("_InstanceGuid")
        local value = guid(raw)
        assert(not seen[value] and value ~= string.rep("\0", 16) and value == key(row.guid), "Enemy action GUID mismatch")
        seen[value] = true
        local position = indices[value]
        assert((position == nil) == (row.noParams == true), "Enemy action parameter mismatch")
        local param = position and template(h, row, position, arrays.entry(infos, position), arrays.entry(params, position), pending)
        local def = assert(sdk.find_type_definition(row.class))
        assert(def:is_a("app.cEnemyActionBase"), "Invalid enemy action class")
        local class = assert(sdk.typeof(row.class))
        local entry = ValueType.new(td)
        entry:set_field("<ActionIndex>k__BackingField", index)
        entry:set_field("<Guid>k__BackingField", raw)
        entry:set_field("<ClassType>k__BackingField", class)
        store(h.classes, index, entry, "<ClassType>k__BackingField")
        local check = arrays.entry(h.classes, index)
        assert(check:get_field("<ActionIndex>k__BackingField") == index
            and guid(check:get_field("<Guid>k__BackingField")) == value
            and same(check:get_field("<ClassType>k__BackingField"), class), "Action table readback failed")
        h.rows[i] = { class = class, guid = raw, row = row, template = param }
    end

    local list = h.params:get_field("_ActionClassList")

    for _, entry in ipairs(pending) do
        list:call(API.set_main, entry.index, entry.value)
        assert(same(arrays.entry(params, entry.index), entry.value), "Enemy template assignment failed")
        entry.list:call(API.remove, entry.count)
        assert(entry.list:get_field("_size") == entry.count, "Enemy template branch removal failed")
    end
end

local function fail(h, why)
    h.error = tostring(why)

    if h.ticket then
        h.ticket.failure = h.error
    end

    core.fail("Enemy actions", h.error)
end

local function classes(args)
    local h = active
    if h and matches(h, sdk.to_managed_object(args[2])) then
        thread.get_hook_storage().classes = h.classes
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function result(value)
    local array = thread.get_hook_storage().classes
    return array and sdk.to_ptr(array:get_address()) or value
end

local function bind(h, character)
    local behavior = h.lookup(character)
    local set = h.owned[behavior]
    assert(set and not set.character and not h.ticket.failure and h.ticket.offline(), "Unowned action controller")
    local holder = character:call(API.holder)
    assert(matches(h, holder:call(API.ids, 0, 0)) and same(holder:call(API.params, 0, 0), h.params),
        "Action parameter owner changed")
    local controller = assert(character:call(API.controller))
    set.character = character:get_address()

    -- CharacterBase.buildAction 0x495afe0. Its setup delegate initializes each enemy before parameter application.
    for i, slot in ipairs(set.slots) do
        local desc = h.rows[i]
        local action = slot.action
        action:set_field("<Guid>k__BackingField", desc.guid)

        if desc.row.initialize then
            assert(desc.row.initialize(behavior, action, desc.row, desc.template))
        end

        components(action, desc.row.components)
        defs.attach:call(character, action)
        assert(same(action:get_field("_Character"), character), "Enemy character binding failed")
    end

    defs.register:call(controller, 0, #h.rows, set.packs)
    assert(controller:call(API.count, 0) == #h.rows, "Enemy action count mismatch")

    for i, slot in ipairs(set.slots) do
        assert(same(controller:call(API.action, i - 1, 0), slot.action), "Enemy action registration failed")
    end

    -- 0x747ff70 applies branch -1, then runs afterActionParamApply on the full category.
    controller:call(API.apply, 0, h.params)
end

local function build(args)
    local h = active
    if not h or sdk.to_int64(args[5]) ~= h.classes:get_address() then
        return
    end

    if sdk.to_int64(args[3]) & 0xffffffff ~= 0 or sdk.to_int64(args[4]) & 0xffffffff ~= 0 then
        fail(h, "Unexpected enemy action category")
    else
        local ok, why = pcall(bind, h, sdk.to_managed_object(args[2]))
        if not ok then
            fail(h, why)
        end
    end

    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function install()
    if installed then
        return true
    end

    if not (sdk.create_managed_array and thread.get_hook_storage and probe.available()) then
        return false
    end

    for name, pair in pairs(methods) do
        local td = sdk.find_type_definition(pair[1])
        defs[name] = td and API[name] and td:get_method(API[name])
        if not defs[name] then
            return false
        end
    end

    sdk.hook(defs.classes, function(args) return core.guard("Enemy action classes", classes, args) end, result)
    sdk.hook(defs.build, build)
    installed = true
    return true
end

local function dispatch(slot, callback, value, fallback)
    if not (slot.set and slot.set.character and not slot.set.clearing and callback) then
        return fallback
    end

    local ok, out = pcall(callback, slot.set.behavior, value, slot.row, slot.action)
    if not ok then
        fail(slot.set.owner, out)
        return fallback
    end

    return out or fallback
end

local function hook(slot, callbacks)
    local original = probe.capture(slot.action)
    local seen = {}

    for _, cb in ipairs(callbacks) do
        local pair = cb.method
        local td = sdk.find_type_definition(pair[1])
        local method = td and td:get_method(pair[2])
        assert(method and slot.action:get_type_definition():is_a(pair[1]) and not seen[pair[2]]
            and (cb.pre or cb.post) and (not cb.pre or type(cb.pre) == "function")
            and (not cb.post or type(cb.post) == "function"), "Invalid action override")
        seen[pair[2]] = true

        sdk.hook_vtable(slot.action, method, function(args)
            return dispatch(slot, cb.pre, args)
        end, function(value)

            return dispatch(slot, cb.post, value, value)
        end)
    end

    slot.ready = probe.attach(slot.action, original, callbacks)
end

local function create(desc)
    local action = assert(defs.create:call(nil, desc.class), "Enemy action creation failed")
    assert(action:get_type_definition():get_full_name() == desc.row.class, "Enemy action class mismatch")
    return action
end

local function hooked(row, pool, action)
    local slot = { row = row, action = action:add_ref(), pool = pool }
    hook(slot, row.virtuals)
    return slot
end

-- Queue the private hooks at script startup. Construct the actions when the quest data is ready.
function actions.prime(spec, count)
    assert(install(), "Enemy action hooks unavailable")

    for _, row in ipairs(spec.rows) do
        if row.virtuals and #row.virtuals > 0 then
            local pool = pools[row] or {}
            pools[row] = pool
            local def = assert(sdk.find_type_definition(row.class))
            assert(def:is_a("app.cEnemyActionBase") and def:get_method(".ctor()"), row.class)
            assert(not pool.capacity or pool.capacity == count, "Enemy action count changed")

            for i = (pool.capacity or #pool) + 1, count do
                local action = assert(sdk.create_instance(row.class, true), row.class)
                assert(action:get_type_definition():get_full_name() == row.class)
                local slot = hooked(row, pool, action)
                slot.fresh = true
                pool[i] = slot
            end

            pool.capacity = count
        end
    end

    return true
end

local function pack(set, index, action)
    local pair = ValueType.new(set.packType)
    pair:set_field("Item1", core.action_id(0, index))
    pair:set_field("Item2", action)
    store(set.packs, index, pair, "Item2")
    local check = arrays.entry(set.packs, index)
    local id = check:get_field("Item1")
    assert(id:get_field("_Category") == 0 and id:get_field("_Index") == index
        and same(check:get_field("Item2"), action), "Enemy action pack mismatch")
end

-- Unnamed tuple arrays can have assembly-qualified names. The List overload uses a different layout.
local function registration(packs)
    local array = assert(packs:get_type_definition():get_runtime_type())
    local controller = assert(sdk.find_type_definition("ace.cActionController"))
    local found

    for _, method in ipairs(controller:get_methods()) do
        if method:get_name() == "registerAction" then
            local params = method:get_param_types()
            if #params == 3 and params[1]:get_full_name() == "System.Int32"
                and params[2]:get_full_name() == "System.Int32" and params[3]:is_array()
                and same(params[3]:get_runtime_type(), array) then
                assert(not found, "Ambiguous enemy action registration")
                found = method
            end
        end
    end

    return assert(found, "Missing enemy action registration")
end

local function prepare_set(h, behavior)
    assert(type(behavior) == "table" and not h.owned[behavior], "Invalid enemy behavior")
    local set = { owner = h, behavior = behavior, slots = {} }
    h.owned[behavior] = set
    set.packType = assert(sdk.find_type_definition("System.ValueTuple`2<ace.ACTION_ID,ace.cActionBase>"))
    set.packs = retain(h, arrays.create(pack_type, #h.rows))
    defs.register = defs.register or registration(set.packs)

    for i, desc in ipairs(h.rows) do
        local row = desc.row
        local pool

        if row.virtuals and #row.virtuals > 0 then
            pool = pools[row] or {}
            pools[row] = pool
        end

        local slot = pool and pool[#pool]
        if slot then
            if slot.fresh then
                slot.action:call(".ctor()")
                slot.fresh = nil
            end

            table.remove(pool)
        else
            assert(not pool or not pool.capacity, "No free enemy action for " .. row.class)
            local action = create(desc)

            if pool then
                slot = hooked(row, pool, action)
            else
                retain(h, action)
                slot = { row = row, action = action, ref = #h.refs }
            end
        end

        slot.set = set
        set.slots[i] = slot
        pack(set, i - 1, slot.action)
    end
end

function actions.prepare(spec, behaviors)
    if not spec or math.type(spec.id) ~= "integer" or not spec.ids or not spec.params or not spec.rows
        or #spec.rows == 0 or not behaviors or #behaviors == 0 or not install() then
        return nil, "Enemy actions unavailable"
    end

    local h = { id = spec.id, refs = {}, rows = {}, owned = {} }

    local ok, why = pcall(function()
        class_table(h, spec)

        for _, behavior in ipairs(behaviors) do
            prepare_set(h, behavior)
        end
    end)

    if not ok then
        actions.cleanup(h)
        return nil, why
    end

    return h
end

function actions.ready(h)
    if not h or h.closed or h.error or h.ticket then
        return false, h and h.error or "Enemy action handle unavailable"
    end

    for _, set in pairs(h.owned) do
        for _, slot in ipairs(set.slots) do
            if slot.pool and not slot.verified then
                local ok, ready = pcall(slot.ready)
                if not ok then
                    h.error = ready
                    return false, ready
                end

                if not ready then
                    return false, "Waiting for enemy action hooks", true
                end

                slot.verified = true
            end
        end
    end

    return true
end

function actions.activate(h, ticket, lookup)
    if active or not ticket or not actions.ready(h) or h.id ~= ticket.id or ticket.failure or not ticket.offline()
        or type(lookup) ~= "function" then
        return false
    end

    h.ticket, h.lookup = ticket, lookup
    active = h
    return true
end

function actions.owns(h, ticket)
    return h ~= nil and active == h and ticket ~= nil and h.ticket == ticket and not h.closed
end

function actions.deactivate(h)
    if not h or active ~= h then
        return false
    end

    for _, set in pairs(h.owned) do
        if set.character then
            return false
        end
    end

    active, h.ticket, h.lookup = nil, nil, nil
    return true
end

local references = {
    "_SelfObject", "_Character", "_ActionComponentDict", "_ActionComponentArray",
    "<Chara>k__BackingField", "<ParamHolder>k__BackingField", "<Extend>k__BackingField", "_MotionSequenceFilters",
    "_AttrBit", "_Supporter", "_SequenceFilterSetting",
}

local function replace(set, i, slot)
    local h = set.owner
    local previous = slot.action
    assert(same(h.refs[slot.ref], previous), "Enemy action reference changed")
    local fresh = create(h.rows[i])
    assert(not same(fresh, previous), "Reused enemy action")
    refs.hold(fresh)

    local ok, why = pcall(pack, set, i - 1, fresh)
    if not ok then
        refs.drop(fresh)
        error(why)
    end

    slot.action, h.refs[slot.ref] = fresh, fresh
    refs.drop(previous)
end

local function clear(set)
    set.clearing = set.clearing or 1

    for i = set.clearing, #set.slots do
        local slot = set.slots[i]
        local action = slot.action

        if not set.detached and slot.row.teardown then
            slot.row.teardown(set.behavior, action, slot.row)
            set.detached = true
        end

        for _, name in ipairs(references) do
            action:set_field(name, nil)
        end

        action:set_field("_RequestActionDataList", ValueType.new(sdk.find_type_definition(
            "ace.DYNAMIC_ARRAY`1<app.EmCommonActionComponent.acRequestActionBase.cRequestData>")))

        if slot.pool then
            action:set_field("_IsActionComponentSetupEnd", false)
            action:set_field("_RawTotalElapsedSecond", 0)
            action:set_field("<IsImmediateUpdate>k__BackingField", false)
            action:call(".ctor()")
        else
            replace(set, i, slot)
        end

        set.clearing, set.detached = i + 1, nil
    end

    set.character, set.clearing = nil, nil
end

-- Called after native actor destruction, including a streamed-out member whose context survives.
function actions.retire(h, behavior)
    local set = h and active == h and h.owned[behavior]
    if not set then
        return false
    end

    if set.character then
        local ok, why = pcall(clear, set)
        if not ok then
            fail(h, why)
            return false
        end
    end

    return true
end

function actions.cleanup(h)
    if not h or h.closed then
        return false
    end

    for _, set in pairs(h.owned) do
        if set.character then
            return false
        end
    end

    if active == h then
        active = nil
    end

    for _, set in pairs(h.owned) do
        for _, slot in ipairs(set.slots) do
            slot.set = nil

            if slot.pool then
                slot.pool[#slot.pool + 1] = slot
            end
        end
    end

    for i = #h.refs, 1, -1 do
        refs.drop(h.refs[i])
    end

    h.refs, h.owned, h.rows, h.classes, h.ids, h.params, h.ticket, h.lookup = nil, nil, nil, nil, nil, nil, nil, nil
    h.closed = true
    return true
end

return actions
