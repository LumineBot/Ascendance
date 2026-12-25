local arrays = require("ascendance.enemy.arrays")
local refs = require("ascendance.enemy.refs")
local core = require("ascendance.core")
local components = require("ascendance.enemy.components")
local moves = {}
local motionSequence = "app.EmCommonActionComponent.acMotionSequence"
local componentSequence = "app.CharacterCommonActionComponent.acComponentSequence"
local playType = "app.CharacterCommonActionComponent.acPlayMotion"

local function same(left, right)
    return left and right and left:get_address() == right:get_address()
end

local function allocate(state, key)
    local name = state.bindings[key][1]
    local raw = name == "app.cEmMotionGroupSetID_YawBlend_2Way" or name == "app.cEmMotionGroupSetID_YawLengthBlend_2Way"
    local object = refs.hold(assert(sdk.create_instance(name, raw), name))
    state.held[#state.held + 1] = object
    assert(object:get_type_definition():get_full_name() == name)
    return object
end

local function motion(state, spec)
    local key = spec[1]
    local object = allocate(state, key)

    if key == "two" then
        assert(state.bindings.direction[1] == state.bindings[key][1])
        object:call(state.api.direction)
        object:call(state.api.two, table.unpack(spec, 2))
        local groups = assert(object:get_field("_MotGrpID_Dir8"))
        assert(object:get_field("_IsSetMotionID") and arrays.length(groups) == 8)

        for i = 0, 7 do
            assert(arrays.value(groups, i) == spec[2], "Directional group mismatch")
        end

        return object
    elseif key == "custom" then
        local param = allocate(state, "yawParam")
        param:call(state.api.yawParam)
        param:set_field("BlendDegMax", spec[3].max)
        param:set_field("BlendDegMin", spec[3].min)
        param:set_field("BaseDirType", spec[3].base)
        object:call(state.api.custom, spec[2], param, table.unpack(spec, 4))
    else
        object:call(state.api[key], table.unpack(spec, 2))
    end

    if key == "pitch" then
        -- Without a half angle the beta blends linearly between the two limits (0xe8e24a). The base game reads
        -- PitchHalfDeg.Value untested (0x9cdc793), which raises an exception. The midpoint gives the same blend.
        local param = object:get_field("<BlendParam>k__BackingField")
        local half = ValueType.new(sdk.find_type_definition("System.Nullable`1<System.Single>"))
        half:set_field("_HasValue", true)
        half:set_field("_Value", (param:get_field("PitchDownDegMax") - param:get_field("PitchUpDegMax")) / 2)
        param:set_field("PitchHalfDeg", half)
    end

    assert(object:get_field("<ID>k__BackingField") == spec[2], "Motion ID mismatch")
    return object
end

local function elements(sequence, length)
    assert(sequence:get_type_definition():is_a(componentSequence))
    local list = sequence:get_field("_Elements")
    assert(list:get_field("_size") == length, "Unexpected sequence length")
    local items = list:get_field("_items")
    local result = {}

    for i = 1, length do
        result[i] = assert(arrays.entry(items, i - 1):get_field("_Component"))
    end

    return result
end

local function sequence(state, component, names)
    assert(component:get_type_definition():is_a(motionSequence))
    local previous = assert(component:get_field("_Sequence"))
    assert(not previous:get_field("_SetUpEnd"))
    component:set_field("_LastComponent", nil)
    component:set_field("<IsLoop>k__BackingField", false)
    component:set_field("<Layer>k__BackingField", 0)
    component:set_field("<BlendMode>k__BackingField", 0)
    component:call(state.api.clear)
    local fresh = component:get_field("_Sequence")
    assert(fresh and not same(previous, fresh))

    for i, key in ipairs(names) do
        local entry = component:call(state.api.add, assert(state.refs[key]))
        assert(entry and entry:get_type_definition():is_a(playType), "Missing motion component")
        state.refs["play" .. i] = entry
    end

    for i, entry in ipairs(elements(fresh, #names)) do
        assert(same(entry, state.refs["play" .. i]))
        assert(same(entry:get_field("<MotionSetID>k__BackingField"), state.refs[names[i]]))
    end
end

local function resolve(state, path, last)
    local value = state.action

    for i = 1, last do
        local key = path[i]
        local prefix = key:sub(1, 1)
        if i == 1 and prefix == "@" then
            value = components.find(state.list, key:sub(2))
        elseif i == 1 and prefix == "#" then
            value = state.nested[tonumber(key:sub(2))]
        else
            value = value:get_field(key)
        end

        assert(value, "Missing action member " .. key)
    end

    return value
end

local function write(state, entry)
    local path, kind, value, param = table.unpack(entry)
    local owner = resolve(state, path, #path - 1)
    local key = path[#path]
    local target = value

    if kind == "ref" then
        target = assert(state.refs[value])
    elseif kind == "clear" then
        target = nil
    elseif kind == "action" or kind == "invalid" then
        target = core.action_id(kind == "action" and 0 or -1, value)
    elseif kind == "optional" or kind == "none" then
        target = ValueType.new(assert(sdk.find_type_definition(value)))
        target:set_field("_HasValue", kind == "optional")

        if kind == "optional" then
            target:set_field("_Value", param)
        end
    else
        assert(kind == "set", "Unknown action setting")
    end

    owner:set_field(key, target)
    local actual = owner:get_field(key)

    if kind == "ref" then
        assert(same(actual, target), key)
    elseif kind == "action" or kind == "invalid" then
        local category = kind == "action" and 0 or -1
        assert(actual:get_field("_Category") == category and actual:get_field("_Index") == value, key)
    elseif kind == "optional" then
        assert(actual:get_field("_HasValue") and actual:get_field("_Value") == param, key)
    elseif kind == "none" then
        assert(not actual:get_field("_HasValue"), key)
    else
        assert(actual == target, key)
    end
end

local function initialize(state, behavior, row, template)
    local action = state.action
    assert(action:get_type_definition():get_full_name() == row.class, row.class)
    state.list = assert(components.align(action, row, template))

    for name, spec in pairs(row.motion or {}) do
        state.refs[name] = motion(state, spec)
    end

    if row.sequence then
        local component = action:get_field("<MotSeq>k__BackingField")
        assert(same(component, components.find(state.list, motionSequence)))
        sequence(state, component, row.sequence)
    elseif row.bump or row.singleLoop then
        local component = action:get_field("<Sequence>k__BackingField")
        assert(same(component, components.find(state.list, componentSequence)))
        state.nested = elements(component, 2)
        assert(state.nested[2]:get_type_definition():is_a("app.EmCommonActionComponent.acLoopTime"))

        if row.bump then
            local attrs = action:get_field("_AttrBit"):get_field("_Value")
            assert(arrays.value(attrs, 0) & 0x400 ~= 0, "Missing RIDE_BUMP")
            sequence(state, state.nested[1], row.bump)
        else
            assert(state.nested[1]:get_type_definition():is_a(playType))
        end
    end

    for _, entry in ipairs(row.writes or {}) do
        write(state, entry)
    end

    for _, entry in ipairs(row.direct or {}) do
        local key, path, spec = table.unpack(entry)
        local component = resolve(state, path, #path)
        assert(component:get_type_definition():is_a(state.bindings[key][1]))

        if key == "turn" then
            component:call(state.api.turn, motion(state, spec))
        else
            component:call(state.api[key], table.unpack(spec))
            assert(component:get_field("_IsSetMotionID"))
        end
    end

    if row.dynamic then
        state.dynamic = assert(state.refs[row.dynamic])
    end

    if behavior.onMoveSetup then
        assert(behavior.onMoveSetup(behavior, action, row, state))
    end

    return true
end

local function prepare(bindings, api, behavior, action, row, template)
    local state = { held = {}, refs = {}, action = action, bindings = bindings, api = api }
    local ok, why = pcall(initialize, state, behavior, row, template)

    for i = #state.held, 1, -1 do
        refs.drop(state.held[i])
    end

    if not ok then
        error("Enemy action " .. row.id .. " " .. tostring(why))
    end

    return true
end

local function teardown(behavior, action, row)
    if behavior.onMoveTeardown then
        behavior.onMoveTeardown(behavior, action, row)
    end
end

function moves.spec(id, overrides, data)
    assert(sdk.find_type_definition("app.cEnemyActionBase"):get_field("_AttrBit"))
    assert(sdk.find_type_definition("app.cCharacterActionSupporter.cYawBlendParam"):get_field("BlendDegMax"))
    assert(sdk.find_type_definition("app.cEnemyActionSupporter.cYawPitchBlendParam_UFD"):get_field("PitchHalfDeg"))
    assert(sdk.find_type_definition("app.CharacterCommonActionComponent.acComponentSequence.cElement"):get_field("_Component"))
    assert(sdk.find_type_definition("app.cEmMotionGroupSetID_DirectionalDamage"):get_field("_IsSetMotionID"))
    assert(sdk.find_type_definition("System.Nullable`1<System.Int32>"):get_field("_HasValue"))
    local api = core.api(data.bindings)

    for key in pairs(data.bindings) do
        assert(api[key], "Missing enemy motion binding " .. key)
    end

    local function setup(...)
        return prepare(data.bindings, api, ...)
    end

    for _, row in ipairs(data.rows) do
        row.initialize = setup
        row.teardown = teardown
        local hooks = overrides[row.id]
        assert(not row.virtuals or row.virtuals == hooks, "Enemy action hook changed")
        row.virtuals = hooks
    end

    return { id = id, ids = data.ids, params = data.params, rows = data.rows }
end

return moves
