local arrays = require("ascendance.enemy.arrays")
local components = {}
local arrayType = "app.AppActionUtil.cActionParamEditableArray`1<app.cCharacterActionComponentBase>"
local componentType = "app.cCharacterActionComponentBase"

local allowed = {
    ["app.EmCommonActionComponent.acActionArgumentSetting"] = true,
    ["app.EmCommonActionComponent.acFlySetting"] = true,
    ["app.EmCommonActionComponent.acRequestAction"] = true,
    ["app.EmCommonActionComponent.acPosAdjust"] = true,
    ["app.EmCommonActionComponent.acMoveActionMotionSpeed"] = true,
    ["app.EmCommonActionComponent.acRotAdjust"] = true,
}

local factory = sdk.find_type_definition("System.Activator"):get_method("CreateInstance(System.Type)")
local add = sdk.find_type_definition("app.AppActionUtil.cActionParamEditableArray`1<app.cCharacterActionComponentBase>")
    :get_method("add(app.cCharacterActionComponentBase)")

local function read(array, expected)
    assert(array:get_type_definition():is_a(arrayType), "Unexpected component array")
    local items = array:get_field("_ElementList")
    local count = items:get_field("_size")
    local entries = items:get_field("_items")
    assert(not expected or count == #expected, "Unexpected component count")
    assert(count == 0 or count <= arrays.length(entries), "Invalid component storage")
    local result = {}

    for i = 1, count do
        local entry = arrays.entry(entries, i - 1)
        assert(entry:get_type_definition():is_a("app.AppActionUtil.cActionParamEditableArray`1.cElement<app.cCharacterActionComponentBase>"))
        local value = entry:get_field("Data")
        local td = value:get_type_definition()
        assert(td:is_a(componentType))
        assert(not expected or td:get_full_name() == expected[i], "Unexpected component order")
        result[i] = value
    end

    return result
end

local function create(name)
    local kind = assert(sdk.typeof(name), name)
    local obj = assert(factory:call(nil, kind), name)
    assert(obj:get_type_definition():get_full_name() == name)
    return obj
end

local function align(action, row, template)
    local expected = assert(row.components)
    assert(action:get_type_definition():is_a("app.cCharacterActionBase"))
    assert(not action:get_field("_Character") and not action:get_field("_IsActionComponentSetupEnd"), "Action already bound")

    if row.noParams then
        assert(not template, "Unexpected action parameters")
    else
        assert(template:get_address() ~= action:get_address(), "Cannot edit an action template")
        read(template:get_field("_ActionComponentArray"), expected)
    end

    local original = action:get_field("_ActionComponentArray")
    local current = read(original)
    local available = {}

    for _, item in ipairs(current) do
        local name = item:get_type_definition():get_full_name()
        local bucket = available[name] or {}
        bucket[#bucket + 1] = item
        available[name] = bucket
    end

    local ordered = {}
    local changed = #current ~= #expected

    for i, name in ipairs(expected) do
        local bucket = available[name]
        local item = bucket and table.remove(bucket, 1)
        if not item then
            assert(allowed[name], "Missing component " .. name)
            item = create(name)
        end

        ordered[i] = item
        changed = changed or item ~= current[i]
    end

    if not changed then
        return ordered
    end

    -- setCharacter builds _DataArray from _ElementList at 0x776e758.
    local replacement = create(arrayType)

    for _, item in ipairs(ordered) do
        add:call(replacement, item)
    end

    local checked = read(replacement, expected)
    for i, item in ipairs(checked) do
        assert(item:get_address() == ordered[i]:get_address(), "Action component changed")
    end

    action:set_field("_ActionComponentDict", nil)
    action:set_field("_ActionComponentArray", replacement)
    assert(action:get_field("_ActionComponentArray"):get_address() == replacement:get_address())
    return checked
end

function components.align(action, row, template)
    local ok, result = pcall(align, action, row, template)
    if ok then
        return result
    end

    return nil, result
end

function components.find(list, name, occurrence)
    occurrence = occurrence or 1

    for _, item in ipairs(list) do
        if item:get_type_definition():get_full_name() == name then
            occurrence = occurrence - 1
            if occurrence == 0 then
                return item
            end
        end
    end
end

return components
