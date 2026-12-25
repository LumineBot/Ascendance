local core = require("ascendance.core")
local data = require("ascendance.quest.teostra.data.effects")
local arrays = require("ascendance.enemy.arrays")
local refs = require("ascendance.enemy.refs")
local effects = {}
local actors = {}

local methods = {
    object = { "via.Component", "get_GameObject()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    controller = { "app.EnemyCharacter", "get_EffectController()" },
    context = { "app.cEnemyContextHolder", "get_Em()" },
    add = { "System.Collections.Generic.List`1<System.UInt32>", "Add(System.UInt32)" },
    remove = { "System.Collections.Generic.List`1<System.UInt32>", "RemoveAt(System.Int32)" },
    play = { "app.cEffectController", "playEffect(app.EffectID_Common.ID, via.GameObject, app.cEffectOverwriteParams)" },
}

local api = core.api(methods)

local types = {
    Common = "app.EPVExpertCommon",
    Damage = "app.EPVExpertDamage",
}

local function item(list, i)
    assert(i >= 0 and i < list:get_field("_size"))
    return arrays.entry(list:get_field("_items"), i)
end

local function mask(list, i)
    return i < list:get_field("_size") and arrays.value(list:get_field("_items"), i)
end

local function guid(element, words)
    local value = element:get_field("GUID")

    for i, word in ipairs(words) do
        if value:read_dword((i - 1) * 4) & 0xffffffff ~= word then
            return false
        end
    end

    return true
end

local function expert(actor, controller, kind)
    local object = actor:call(api.object)
    assert(core.same(controller:get_field("_Owner"), object), "Teostra effect owner mismatch")
    local key = "_" .. kind .. "Effect"
    local provider = controller:get_field(key) or object:call(api.component, sdk.typeof(types[kind]))
    assert(provider and provider:get_type_definition():is_a(types[kind]) and core.same(provider:call(api.object), object),
        "Teostra effect provider unavailable")
    return assert(provider:get_field("DataList"))
end

local function find(list, spec)
    local selected

    for i = 0, list:get_field("_size") - 1 do
        local group = item(list, i)
        if group:get_type_definition():is_a(types[spec.expert] .. "Data")
            and group:get_field("TypeID_Fixed") == spec.kind and group:get_field("CategoryID_Fixed") == spec.category
            and (spec.expert ~= "Common" or group:get_field("TagNameHash") & 0xffffffff == spec.tag)
            and group:get_field("Elements"):get_field("_size") == spec.length then
            assert(not selected, "Duplicate Teostra effect group")
            selected = group
        end
    end

    return assert(selected, "Missing Teostra effect group " .. spec.category)
end

local function queue(state, obj, field, id)
    local previous = obj:get_field(field)
    assert(previous == 0 or previous == id, "Teostra effect slot occupied")

    if previous ~= id then
        state.entries[#state.entries + 1] = { object = obj, field = field, previous = previous, id = id }
    end
end

-- Both getPlayElements paths match decoded IDs on the actor's own providers.
local function resolve(state, list, spec)
    local group = find(list, spec)
    assert(group:get_field("_TypeID") == spec.typeId)

    if spec.private then
        queue(state, group, "_CategoryID", spec.categoryId)
    else
        assert(group:get_field("_CategoryID") == spec.categoryId)
    end

    local elements = group:get_field("Elements")
    local found = {}

    for i = 0, spec.length - 1 do
        local element = item(elements, i)
        local fixed = element:get_field("ElementID_Fixed")
        local row = spec.rows[fixed]
        if row then
            assert(not found[fixed] and guid(element, row.guid), "Teostra effect identity mismatch")
            queue(state, element, "_ElementID", row.id)
            found[fixed] = true
        end
    end

    for key in pairs(spec.rows) do
        assert(found[key], "Missing Teostra effect element")
    end
end

local function prepare(state, b, character)
    assert(core.same(character:get_field("_Context"), b.holder))
    local controller = character:call(api.controller)

    local objects = {
        Common = expert(character, controller, "Common"),
        Damage = expert(character, controller, "Damage"),
    }

    for _, group in ipairs(data.groups) do
        resolve(state, objects[group.expert], group)
    end

    for _, entry in ipairs(state.entries) do
        entry.object = refs.hold(entry.object)
        entry.held = true
        entry.object:set_field(entry.field, entry.id)
        assert(entry.object:get_field(entry.field) == entry.id)
    end

    local ctx = b.holder:call(api.context)
    local list = refs.hold(assert(ctx:get_field("MeshConstraintMaskMaterialHashList")))
    state.list = list

    for _, value in ipairs(data.materials) do
        local i = list:get_field("_size")
        state.masks[#state.masks + 1] = { i, value }
        list:call(api.add, value)
        assert(mask(list, i) == value, "Teostra material mask mismatch")
    end
end

function effects.install()
    for name in pairs(methods) do
        if not api[name] then
            return nil, "Teostra effect binding missing " .. name
        end
    end

    assert(sdk.find_type_definition("app.EPVExpertCommonData"):get_field("_CategoryID"))
    assert(sdk.find_type_definition("app.EPVExpertDamageData"):get_field("_CategoryID"))
    assert(sdk.find_type_definition("app.EPVExpertCommonData.Element"):get_field("_ElementID"))
    assert(sdk.find_type_definition("app.EPVExpertDamageData.Element"):get_field("_ElementID"))
    return true
end

function effects.id(name)
    return assert(data.ids[name], name)
end

function effects.cancel(b)
    assert(actors[b])
    b.character:call(api.controller):call(api.play, effects.id("EM_STATE_EELDERSEAL_CANCELLATION"), nil, nil)
end

function effects.unbind(b)
    local state = actors[b]
    if not state then
        return true
    end

    if state.list then
        for i = #state.masks, 1, -1 do
            local index, value = table.unpack(state.masks[i])
            if mask(state.list, index) == value then
                state.list:call(api.remove, index)
            end

            state.masks[i] = nil
        end

        refs.drop(state.list)
        state.list = nil
    end

    for _, entry in ipairs(state.entries) do
        if entry.held then
            local obj = entry.object
            if obj:get_field(entry.field) == entry.id then
                obj:set_field(entry.field, entry.previous)
            end

            refs.drop(obj)
            entry.held = nil
        end
    end

    actors[b] = nil
    return true
end

function effects.bind(b, character)
    if actors[b] then
        return nil, "Teostra effects already bound"
    end

    local state = { entries = {}, masks = {} }
    actors[b] = state
    local ok, why = pcall(prepare, state, b, character)
    if not ok then
        effects.unbind(b)
        return nil, why
    end

    return true
end

return effects
