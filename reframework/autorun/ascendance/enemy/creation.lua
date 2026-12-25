local core = require("ascendance.core")
local extension = require("ascendance.enemy.extension")
local catalog = require("ascendance.enemy.catalog")
local creation = {}
local packType = "app.EnemyDef.INITIALIZE_PACK"

local methods = {
    initialize = { "app.EnemyEntityManager", "setupEntity()" },
    extend = { "app.EnemyEntityManager", "createExtend()" },
    preInitialize = { "app.cEmModuleUnique", "preInitialize(app.EnemyDef.INITIALIZE_PACK)" },
    unique = { "app.cEmModuleUnique", "createContextUnique(app.EnemyDef.INITIALIZE_PACK, System.Type)" },
    destroy = { "app.EnemyEntityManager", "doOnDestroy()" },
    destroyCharacter = { "app.EnemyCharacter", "doOnDestroy()" },
    start = { "app.cEnemyContext", "onInitialize(app.EnemyDef.INITIALIZE_PACK)" },
    dispose = { "app.cEnemyContext", "onDestroy()" },
    id = { "app.cEnemyContext", "get_EmID()" },
    setup = { "app.cEnemyExtendBase", "setup(app.EnemyAccessor)" },
    attach = { "app.cEnemyExtendHolder", "setup(app.cEnemyExtendBase)" },
    awake = { "app.cEnemyExtendBase", "awake()" },
}

local API = core.api(methods)
local installed
local active = {}
local listeners = {}

local function failure(handle, message)
    handle.error = message
    handle.ticket.failure = message
    core.fail("enemy creation", message)
    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function owner(holder)
    local context = holder and holder:get_field("_Em")
    return context and active[context:call(API.id)]
end

local function reserve(handle, holder)
    local key = holder:get_address()
    local slot = handle.byHolder[key]
    if slot then
        assert(not slot.disposed, "enemy context retired")
        return slot
    end

    local behavior = handle.choose and handle.choose(holder, handle.behaviors)

    if not handle.choose and #handle.behaviors == 1 then
        behavior = handle.behaviors[1]
    end

    assert(behavior and handle.owned[behavior] and not handle.claimed[behavior], "missing enemy behavior")
    assert(extension.ready(behavior))
    slot = { key = key, behavior = behavior }
    handle.byHolder[key] = slot
    slot.contextKey = holder:get_field("_Em"):get_address()
    handle.byContext[slot.contextKey] = slot
    handle.claimed[behavior] = slot
    return slot
end

local function bind(handle, holder, entity)
    -- cInitializeContainer.execute (0x72ca8a4) reads the extension even when setupEntity was skipped.
    assert(handle.byHolder[holder:get_address()] or catalog.owns(handle.ticket), "enemy catalog changed")
    local slot = reserve(handle, holder)
    assert(not slot.entity and not slot.character and not slot.retire, "duplicate enemy instance")
    assert(extension.ready(slot.behavior))
    slot.entity = entity:get_address()
    slot.retire = handle.observer and handle.observer.retire
    handle.entities[slot.entity] = slot
    slot.character = entity:get_field("_Character"):get_address()
    handle.characters[slot.character] = slot
end

local function setup(args)
    if not next(active) then
        return
    end

    local entity = sdk.to_managed_object(args[2])
    local holder = entity:get_field("_ContextHolder")
    local h = owner(holder)
    if h then
        local ok, why = pcall(bind, h, holder, entity)
        if not ok then
            return failure(h, why)
        end
    end
end

local function initialize(slot, entity)
    local accessor = assert(entity:get_field("_Accessor"))
    local character = assert(entity:get_field("_Character"))
    local holder = assert(entity:get_field("_ExtendHolder"))
    local actor = assert(extension.create(slot.behavior))

    -- EnemyEntityManager.createExtend at 0x5949e3b and cEnemyExtendBase.setup at 0x4c3f2a0.
    actor:call(API.setup, accessor)
    holder:call(API.attach, actor)
    accessor:set_field("<Extend>k__BackingField", holder)
    character:set_field("<Extend>k__BackingField", holder)
    actor:call(API.awake)
    assert(holder:get_field("<Base>k__BackingField"):get_address() == actor:get_address())
    slot.actor = actor:get_address()
end

local function extend(args)
    if not next(active) then
        return
    end

    local entity = sdk.to_managed_object(args[2])
    local h = owner(entity:get_field("_ContextHolder"))
    if not h then
        return
    end

    local slot = h.entities[entity:get_address()]
    if not slot then
        return failure(h, "unprepared enemy entity")
    end

    local ok, why = pcall(initialize, slot, entity)
    if not ok then
        return failure(h, why)
    end

    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function get_holder(args)
    local ptr = sdk.to_ptr(sdk.to_int64(args[3]) & 0x7fffffffffffffff)
    local pack = sdk.to_valuetype(ptr, packType)
    return pack:get_field("Context"), pack
end

local function start_one(h, args, key, holder, pack)
    if not h.observer or h.bound[key] or h.starting[key] then
        return
    end

    local s = thread.get_hook_storage()
    h.starting[key] = true

    if h.observer.before then
        local original = args[3]
        local ok, owned, reason, payload = pcall(h.observer.before, h.ticket, holder, pack, args)
        if not ok or owned ~= true then
            -- updateDispersion registers the holder before onInitialize at 0xa0203bf.
            args[3] = original

            if ok and owned == false then
                h.starting[key] = nil
                return
            end

            s.fault = reason or owned or "enemy preparation failed"
        else
            s.payload = payload
        end
    end

    s.owner, s.holder, s.key = h, holder, key
    return true
end

local function start(args)
    if not next(active) then
        return
    end

    local key = sdk.to_int64(args[2])
    local holder, pack = get_holder(args)
    if not holder or holder:get_field("_Em"):get_address() ~= key then
        return
    end

    for _, h in pairs(active) do
        if h.bound[key] or h.starting[key] then
            return
        end
    end

    for _, h in pairs(active) do
        if start_one(h, args, key, holder, pack) then
            return
        end
    end
end

local function after_start(result)
    local s = thread.get_hook_storage()
    local h, holder, key = s.owner, s.holder, s.key
    if not h or h ~= active[h.id] then
        return result
    end

    local callback = h.observer.after or h.observer.bind

    if s.fault then
        callback = h.observer.failed
    end

    local ok, bound, reason = true, false

    if callback then
        ok, bound, reason = pcall(callback, h.ticket, holder, s.fault or s.payload)
    end

    local fault = s.fault
    if not fault and (not ok or (bound ~= false and bound ~= true)) then
        fault = reason or bound or "enemy observer unavailable"

        if h.observer.failed then
            local handled, problem = pcall(h.observer.failed, h.ticket, holder, fault)
            if not handled then
                fault = tostring(fault) .. " / " .. tostring(problem)
            end
        end
    end

    if not ok or bound ~= false then
        h.bound[key] = holder:add_ref()
    end

    h.starting[key] = nil

    if fault then
        failure(h, fault)
    end

    return result
end

local function unique(args)
    if not next(active) or sdk.to_int64(args[4]) ~= 0 then
        return
    end

    local holder = get_holder(args)
    local h = owner(holder)
    if not h then
        return
    end

    -- applyDifficulty dereferences the context at 0x93e3994 even when the mod cannot bind it.
    args[4] = sdk.to_ptr(h.contextType:get_address())

    if not catalog.owns(h.ticket) then
        failure(h, "inactive enemy context")
        return
    end

    local ok, slot = pcall(reserve, h, holder)
    if not ok then
        failure(h, slot)
        return
    end

    local storage = thread.get_hook_storage()
    storage.owner, storage.slot = h, slot
    storage.module = sdk.to_managed_object(args[2])
end

local function bind_context(slot, module)
    local context = module:get_field("_ContextUnique")

    if not slot.context then
        assert(extension.bindContext(context, slot.behavior))
        slot.context = context:add_ref()
    else
        assert(context and slot.context:get_address() == context:get_address(), "unexpected enemy context replacement")
    end
end

local function finish_unique(result)
    local s = thread.get_hook_storage()
    if s.owner and s.owner == active[s.owner.id] then
        local ok, why = pcall(bind_context, s.slot, s.module)
        if not ok then
            failure(s.owner, why)
        end
    end

    return result
end

local function create_context(h, holder, pack, args)
    local module = sdk.to_managed_object(args[2])
    module:call(API.unique, pack, h.contextType)
    assert(catalog.owns(h.ticket), "inactive enemy context")
    assert(not module:get_field("_UniquePermanentType"), "unexpected permanent enemy component")
    bind_context(reserve(h, holder), module)
end

local function pre_initialize(args)
    -- Araketa supplies its own context instead of the reserved slot type.
    local h = active[183]
    if not h then
        return
    end

    local holder, pack = get_holder(args)
    if owner(holder) ~= h then
        return
    end

    local ok, why = pcall(create_context, h, holder, pack, args)
    if not ok then
        return failure(h, why)
    end

    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function retire(h, slot)
    local behavior = slot.behavior

    -- EnemyCharacter.doOnDestroy still uses the actions at 0x9439b24 after the entity can be gone.
    if slot.entity or slot.character then
        return
    end

    if slot.retire then
        assert(slot.retire(h.ticket, behavior), "enemy action cleanup failed")
        slot.retire = nil
    end

    if behavior.active or behavior.pending then
        assert(extension.teardown(behavior), "enemy extension cleanup failed")
    end

    if slot.disposed then
        if slot.context then
            slot.context:release()
            slot.context = nil
        end

        h.byHolder[slot.key] = nil
        h.byContext[slot.contextKey] = nil
        h.claimed[behavior] = nil
        assert(extension.prepare(behavior))
        return
    end

    assert(extension.prepare(behavior))

    if slot.context then
        assert(extension.bindContext(slot.context, behavior))
    end
end

local function end_instance(args, kind)
    local key = sdk.to_int64(args[2])

    for _, h in pairs(active) do
        local slot = h[kind][key]
        if slot or kind == "byContext" and h.bound[key] then
            local s = thread.get_hook_storage()
            s.owner, s.slot, s.kind = h, slot, kind
            s.key = key
            return
        end
    end
end

local function unbind(h, key)
    local holder = h.bound[key]
    local ok, done, why = pcall(h.observer.unbind, h.ticket, holder)
    if not ok or done == false or done == nil and why ~= nil then
        if not h.releasing[key] then
            h.releasing[key] = true
            failure(h, not ok and done or why or "enemy observer cleanup failed")
        end

        return false
    end

    h.releasing[key], h.bound[key] = nil, nil
    holder:release()
    return true
end

local function destroyed(result)
    local s = thread.get_hook_storage()
    local h, slot = s.owner, s.slot
    if not h or active[h.id] ~= h then
        return result
    end

    if s.kind == "byContext" and h.bound[s.key] then
        unbind(h, s.key)
    end

    if slot and h[s.kind][s.key] == slot then
        if s.kind == "entities" then
            h.entities[s.key] = nil
            slot.entity, slot.actor = nil, nil
        elseif s.kind == "characters" then
            h.characters[s.key] = nil
            slot.character = nil
        else
            slot.disposed = true
        end

        local ok, why = pcall(retire, h, slot)
        if not ok then
            slot.retry = true
            failure(h, why)
        end
    end

    return result
end

local function install()
    if installed ~= nil then
        return installed
    end

    installed = false

    if not sdk.to_valuetype or not thread.get_hook_storage then
        return false
    end

    local bindings = {}

    for name, pair in pairs(methods) do
        local def = sdk.find_type_definition(pair[1])
        bindings[name] = def and API[name] and def:get_method(API[name])
        if not bindings[name] then
            return false
        end
    end

    core.shared_pre("app.EnemyEntityManager", API.initialize, setup)
    sdk.hook(bindings.start, function(args) core.guard("enemy initialization", start, args) end, after_start)
    sdk.hook(bindings.extend, function(args) return core.guard("enemy extend", extend, args) end)
    sdk.hook(bindings.preInitialize, function(args) return core.guard("enemy context", pre_initialize, args) end)
    sdk.hook(bindings.unique, function(args) return core.guard("enemy context", unique, args) end, finish_unique)
    sdk.hook(bindings.destroy, function(args) end_instance(args, "entities") end, destroyed)

    sdk.hook(bindings.destroyCharacter, function(args)
        end_instance(args, "characters")

        for listener in pairs(listeners) do
            core.guard("enemy character destruction", listener, args)
        end
    end, destroyed)

    sdk.hook(bindings.dispose, function(args) end_instance(args, "byContext") end, destroyed)
    installed = true
    return true
end

function creation.beforeDestroy(listener)
    assert(install())
    listeners[listener] = true
end

function creation.prime(virtuals, count)
    assert(install(), "Enemy creation hooks unavailable")
    return extension.prime(virtuals, count)
end

function creation.prepare(id, behaviors, choose)
    if not install() or not behaviors or #behaviors == 0 or #behaviors > 1 and type(choose) ~= "function" then
        return nil, "enemy behaviors unavailable"
    end

    local h = {
        id = id,
        behaviors = behaviors,
        contextType = extension.contextType(),
        choose = choose,
        owned = {},
        claimed = {},
        byHolder = {},
        byContext = {},
        starting = {},
        bound = {},
        releasing = {},
        entities = {},
        characters = {},
    }

    if not h.contextType then
        return nil, "enemy context type unavailable"
    end

    for _, behavior in ipairs(behaviors) do
        if h.owned[behavior] then
            creation.cleanup(h)
            return nil, "duplicate enemy behavior"
        end

        local ok, reason = extension.prepare(behavior)
        if not ok then
            creation.cleanup(h)
            return nil, reason
        end

        h.owned[behavior] = true
    end

    return h
end

function creation.ready(h)
    if not h or h.closed or h.error or h.ticket then
        return false
    end

    for _, behavior in ipairs(h.behaviors) do
        local ok, reason, waiting = extension.ready(behavior)
        if not ok then
            return false, reason, waiting
        end
    end

    return true
end

function creation.activate(h, ticket, observer)
    if not creation.ready(h) or active[h.id] or not catalog.owns(ticket) or h.id ~= ticket.id then
        return false
    end

    if observer and (type(observer.after or observer.bind) ~= "function" or type(observer.unbind) ~= "function"
        or (observer.before ~= nil and type(observer.before) ~= "function")
        or (observer.failed ~= nil and type(observer.failed) ~= "function")
        or (observer.retire ~= nil and type(observer.retire) ~= "function")) then
        return false
    end

    for _, other in pairs(active) do
        if observer and not observer.before or other.observer and not other.observer.before then
            return false
        end
    end

    h.ticket, h.observer = ticket, observer
    active[h.id] = h
    return true
end

function creation.behavior(h, holder)
    local slot = h and active[h.id] == h and holder and h.byHolder[holder:get_address()]
    return slot and not slot.disposed and slot.behavior or nil
end

function creation.character(h, character)
    local slot = h and active[h.id] == h and character and h.characters[character:get_address()]
    return slot and slot.entity and slot.behavior or nil
end

function creation.idle(h)
    if not h or next(h.entities) or next(h.characters) or next(h.starting) then
        return false
    end

    if h.error then
        for key in pairs(h.releasing) do
            unbind(h, key)
        end

        for _, slot in pairs(h.byHolder) do
            if slot.disposed and slot.retry and not pcall(retire, h, slot) then
                return false
            end
        end
    end

    return not next(h.byHolder) and not next(h.bound)
end

function creation.cleanup(h)
    if not creation.idle(h) or h.closed then
        return false
    end

    for behavior in pairs(h.owned) do
        if behavior.active or behavior.pending then
            local ok, done = pcall(extension.teardown, behavior)
            if not ok or not done then
                return false
            end
        end
    end

    if active[h.id] == h then
        active[h.id] = nil
    end

    h.closed = true
    return true
end

return creation
