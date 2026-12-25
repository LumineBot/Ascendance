local core = require("ascendance.core")
local probe = require("ascendance.enemy.probe")
local extension = {}
local pools, contexts = {}, {}
local observing_scale = false

-- Common boss constructor 0xb532910. All seven virtual overrides are private to each new instance.
local methods = {
    setup = { "app.cEm1022_00Extend", "onExtensionSetup()" },
    context = { "app.cEm1022_00Extend", "get_ContextUniqueType()" },
    awake = { "app.cEm1022_00Extend", "doAwake()" },
    idle = { "app.cEm1022_00Extend", "get_IdleActionNo()" },
    turn = { "app.cEm1022_00Extend", "get_ArrivalAdjustTurnActionID()" },
    condition = { "app.cEm1022_00Extend", "checkActionDictionaryExtendCondition(System.Int32)" },
    detector = { "app.cEm1022_00Extend", "isReceiveDetector(app.cEnemyNoticeDetectorAttribute)" },
}

local API = core.api {
    fall = { "app.cEnemyExtendBase", "get_FallDamageEndActionIDs()" },
    ctor = { "app.cEm1022_00Extend", ".ctor()" },
    scale = { "app.cEm1022_00ContextUnique", "getMeshScaleBase()" },
    checkTurn = { "app.EmCommonAction.cMoveNaviBase", "setArrivalAdjustRotRequestAction()" },
}

local function skip()
    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function keep(value)
    return value
end

local function method(pair)
    local td = sdk.find_type_definition(pair[1])
    return td and td:get_method(pair[2])
end

function extension.contextType()
    return sdk.typeof("app.cEm1022_00ContextUnique")
end

local function observe_scale()
    if observing_scale then
        return true
    end

    local td = sdk.find_type_definition("app.cEm1022_00ContextUnique")
    local getter = td and API.scale and td:get_method(API.scale)
    if not getter then
        return false
    end

    sdk.hook(getter, function(args)
        local behavior = contexts[sdk.to_int64(args[2])]
        if behavior then
            thread.get_hook_storage().scale = behavior.meshScale
        end
    end, function(value)

        local scale = thread.get_hook_storage().scale
        return scale and sdk.float_to_ptr(scale) or value
    end)

    observing_scale = true
    return true
end

function extension.bindContext(context, behavior)
    if not context or context:get_type_definition():get_full_name() ~= "app.cEm1022_00ContextUnique" then
        return nil, "Unexpected enemy context"
    end

    local id = context:get_address()
    if not (behavior.pending or behavior.active) or behavior.context or contexts[id] then
        return nil, "Enemy context unavailable"
    end

    contexts[id] = behavior
    behavior.context = context

    if context:call(API.scale) ~= behavior.meshScale then
        behavior.context = nil
        contexts[id] = nil
        return nil, "Mesh scale hook failed"
    end

    return true
end

local function failure(slot, reason)
    slot.error = tostring(reason)

    if slot.owner then
        slot.owner.failure = slot.error
    end

    core.fail("Enemy extension", slot.error)
end

local function dispatch(slot, key, ...)
    local behavior = slot.owner
    if not behavior then
        return nil
    end

    local ok, value = pcall(behavior[key], slot.actor, ...)
    if not ok then
        failure(slot, value)
        return nil
    end

    return value
end

local function hook_action(slot, actor, getter, key)
    local action = sdk.find_type_definition("ace.ACTION_ID")
    local addr = actor:get_address()

    sdk.hook_vtable(actor, getter, function(args)
        -- The two action getters return ace.ACTION_ID through the first argument.
        if sdk.to_int64(args[3]) == addr then
            thread.get_hook_storage().output = args[1]
        end
    end, function(result)

        local output = thread.get_hook_storage().output
        if not output or sdk.to_int64(output) ~= sdk.to_int64(result) then
            failure(slot, "Unexpected action return buffer")
            return result
        end

        local id = slot.probing and slot.probe or dispatch(slot, key)
        if id and math.type(id.category) == "integer" and math.type(id.index) == "integer" then
            sdk.set_native_field(result, action, "_Category", id.category)
            sdk.set_native_field(result, action, "_Index", id.index)
            slot[key] = true
        else
            failure(slot, "Missing " .. key .. " action")
        end

        return result
    end)
end

local function hook_boolean(slot, actor, getter, key, convert)
    sdk.hook_vtable(actor, getter, function(args)
        local value = dispatch(slot, key, convert(args[3]))
        thread.get_hook_storage().answer = value == true
        return skip()
    end, function()

        return sdk.to_ptr(thread.get_hook_storage().answer and 1 or 0)
    end)
end

local function virtual_methods(list)
    if list == nil then
        return {}
    end

    if type(list) ~= "table" then
        return nil
    end

    local signatures, defs = {}, {}

    for _, pair in pairs(methods) do
        signatures[pair[2]] = true
    end

    signatures["GetHashCode()"] = true

    for i, spec in ipairs(list) do
        local pair = type(spec) == "table" and spec.method
        if type(pair) ~= "table" or type(pair[1]) ~= "string" or type(pair[2]) ~= "string"
            or signatures[pair[2]] or not (spec.pre or spec.post)
            or spec.pre and type(spec.pre) ~= "function" or spec.post and type(spec.post) ~= "function" then
            return nil
        end

        local def = method(pair)
        if not def then
            return nil
        end

        signatures[pair[2]] = true
        defs[i] = { method = def, pre = spec.pre, post = spec.post }
    end

    return defs
end

local function hook_virtual(slot, spec)
    sdk.hook_vtable(slot.actor, spec.method, function(args)
        if not (slot.owner and spec.pre) then
            return
        end

        local ok, result = pcall(spec.pre, slot.owner, args)
        if not ok then
            failure(slot, result)
            return
        end

        return result
    end, function(value)

        if not (slot.owner and spec.post) then
            return value
        end

        local ok, result = pcall(spec.post, slot.owner, value)
        if not ok then
            failure(slot, result)
            return value
        end

        return result or value
    end)
end

local function bind(slot, defs, context, virtuals, list)
    local actor = slot.actor
    local original = probe.capture(actor)

    for _, key in ipairs({ "setup", "awake" }) do
        sdk.hook_vtable(actor, defs[key], function()
            dispatch(slot, key)
            return skip()
        end, keep)
    end

    sdk.hook_vtable(actor, defs.context, skip, function()
        slot.context = true
        return sdk.to_ptr(context:get_address())
    end)

    hook_action(slot, actor, defs.idle, "idle")
    hook_action(slot, actor, defs.turn, "turn")
    hook_boolean(slot, actor, defs.condition, "condition", sdk.to_int64)
    hook_boolean(slot, actor, defs.detector, "detector", sdk.to_managed_object)

    for _, spec in ipairs(virtuals) do
        hook_virtual(slot, spec)
    end

    slot.ready = probe.attach(actor, original, methods, list)
end

function extension.prime(list, count)
    assert(probe.available() and observe_scale(), "Enemy extension hooks unavailable")
    local defs = {}

    for key, pair in pairs(methods) do
        defs[key] = assert(method(pair), key)
    end

    local context = assert(extension.contextType())
    local virtuals = assert(virtual_methods(list))
    local family = list or methods
    local pool = pools[family] or {}
    pools[family] = pool
    assert(not pool.capacity or pool.capacity == count, "Enemy extension count changed")

    for i = (pool.capacity or #pool) + 1, count do
        local actor = assert(sdk.create_instance("app.cEm1022_00Extend", true))
        local slot = { actor = actor:add_ref(), pool = pool, probe = { category = -1, index = -1 } }
        bind(slot, defs, context, virtuals, list)
        pool[i] = slot
    end

    pool.capacity = count
    return true
end

function extension.prepare(behavior)
    if not (thread.get_hook_storage and API.fall and API.ctor and API.checkTurn and probe.available()) then
        return nil, "Enemy extension bindings unavailable"
    end

    if not behavior or behavior.pending or behavior.active then
        return nil, "Missing or already prepared enemy behavior"
    end

    local scale = behavior.meshScale
    if type(scale) ~= "number" or not (scale > 0 and scale < math.huge) then
        return nil, "Missing mesh scale"
    end

    local context = extension.contextType()
    local defs = {}

    for key, pair in pairs(methods) do
        defs[key] = method(pair)
        if not defs[key] or (key ~= "context" and type(behavior[key]) ~= "function") then
            return nil, "Missing enemy extension method " .. key
        end
    end

    local action = sdk.find_type_definition("ace.ACTION_ID")
    if not context or not action or not action:get_field("_Category") or not action:get_field("_Index") then
        return nil, "Missing enemy context or action bindings"
    end

    if not observe_scale() then
        return nil, "Enemy scale binding unavailable"
    end

    local virtuals = virtual_methods(behavior.virtuals)
    if not virtuals then
        return nil, "Invalid enemy virtual method"
    end

    local family = behavior.virtuals or methods
    local available = pools[family] or {}
    pools[family] = available
    local reused = available[#available]
    if reused then
        local ok, why = pcall(function()
            reused.actor:call(API.ctor)
            assert(reused.actor:call(API.fall), "Uninitialized enemy extension")
        end)

        if not ok then
            return nil, why
        end

        table.remove(available)
        reused.owner = behavior
        reused.error = nil
        behavior.pending = reused
        return true
    elseif available.capacity then
        return nil, "No free enemy extension"
    end

    local actor = sdk.create_instance("app.cEm1022_00Extend")
    if not actor then
        return nil, "Failed to create enemy extension"
    end

    actor:add_ref()

    if not actor:call(API.fall) then
        actor:call(API.ctor)
    end

    if not actor:call(API.fall) then
        actor:release()
        return nil, "Uninitialized enemy extension"
    end

    local slot = { actor = actor, owner = behavior, pool = available, probe = { category = -1, index = -1 } }
    bind(slot, defs, context, virtuals, behavior.virtuals)
    behavior.pending = slot
    return true
end

-- setArrivalAdjustRotRequestAction at 0x38fdee0 calls slot 6 with a hidden ACTION_ID output.
local function checkTurn(slot)
    local walk = sdk.create_instance("app.Em0002_00Action.cWalk")
    local holder = sdk.create_instance("app.cEnemyExtendHolder")
    local request = sdk.create_instance("app.EmCommonActionComponent.acArraivalAdjustRotRequestAction")
    if not (walk and holder and request) then
        return false
    end

    holder:set_field("<Base>k__BackingField", slot.actor)
    walk:set_field("<Extend>k__BackingField", holder)
    walk:set_field("_ArrivalAdjustRotRequestAction", request)

    if not (core.same(holder:get_field("<Base>k__BackingField"), slot.actor)
        and core.same(walk:get_field("<Extend>k__BackingField"), holder)
        and core.same(walk:get_field("_ArrivalAdjustRotRequestAction"), request)) then
        return false
    end

    slot.turn, slot.probing = false, true
    walk:call(API.checkTurn)
    slot.probing = false
    holder:set_field("<Base>k__BackingField", nil)
    local id = request:get_field("_ActionID")
    return slot.turn and id and id:get_field("_Category") == slot.probe.category and id:get_field("_Index") == slot.probe.index
end

local function verify(slot)
    if not slot.ready() then
        return false
    end

    local context = slot.actor:call(methods.context[2])
    assert(context and context:get_address() == extension.contextType():get_address(), "Enemy context hook failed")
    assert(checkTurn(slot), "Enemy action hook failed")
    return true
end

function extension.ready(behavior)
    local slot = behavior and behavior.pending
    if not slot or slot.error then
        return nil, slot and slot.error or "No prepared enemy extension"
    end

    if not slot.verified then
        local ok, result = pcall(verify, slot)
        slot.probing = nil

        if not ok then
            slot.error = result
            return nil, result
        end

        if not result then
            return nil, "Waiting for enemy extension hooks", true
        end

        slot.verified = true
    end

    return not slot.error, slot.error
end

function extension.create(behavior)
    local ready, reason = extension.ready(behavior)
    if not ready then
        return nil, reason
    end

    local slot = behavior.pending
    behavior.pending = nil
    behavior.active = slot
    return slot.actor
end

-- Only after native destruction. Keep the hooked shells for the next departure.
function extension.teardown(behavior)
    local slot = behavior and (behavior.pending or behavior.active)
    if not slot or slot.owner ~= behavior then
        return false
    end

    local context = behavior.context
    if context then
        contexts[context:get_address()] = nil
        behavior.context = nil
    end

    if behavior.active then
        slot.actor:set_field("_Accessor", nil)
        slot.actor:set_field("_VariableStorage", nil)
    end

    slot.owner = nil
    behavior.pending, behavior.active = nil, nil
    slot.pool[#slot.pool + 1] = slot
    return true
end

return extension
