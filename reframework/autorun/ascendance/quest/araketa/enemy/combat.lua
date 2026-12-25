local core = require("ascendance.core")
local identity = require("ascendance.enemy.identity")
local refs = require("ascendance.enemy.refs")
local catalog = require("ascendance.enemy.catalog")
local arrays = require("ascendance.enemy.arrays")
local combat = {}

local preset = "app.user_data.EmParamCombatEmConditionPreset"
local asset = "ascendance/araketa/enemy/combat.user"
local friend = core.enum("app.user_data.EmParamCombatEmConditionPreset.ATTACK_HIT_TYPE", "FRIEND")
local invalid = core.enum("app.EnemyDef.CATEGORY", "INVALID")

local methods = {
    initialize = { "app.cEmModuleCombatEm", "onInitialize(app.EnemyDef.INITIALIZE_PACK)" },
    related = { "app.cEmModuleCombatEm", "getRelatedCombatEmPair(ace.cInstanceGuidArray`1<app.user_data.EmParamCombatEmConditionPreset.cPairData>, app.EnemyDef.ID, System.Boolean)" },
    source = { "app.user_data.EnemyManagerSetting", "get_CombatEmConditionPreset()" },
    pairs = { "app.user_data.EmParamCombatEmConditionPreset", "get_PairArray()" },
    get = { "app.user_data.EmParamCombatEmConditionPreset", "getCombatEmPresetData(app.EnemyDef.ID)" },
    count = { "System.Collections.Generic.List`1<app.cEmModuleCombatEm.RUNTIME_COMBAT_EM_PAIR>", "get_Count()" },
    item = { "System.Collections.Generic.List`1<app.cEmModuleCombatEm.RUNTIME_COMBAT_EM_PAIR>", "get_Item(System.Int32)" },
    add = { "System.Collections.Generic.Dictionary`2<System.Int32,System.Collections.Generic.List`1<app.cEmModuleCombatEm.RUNTIME_COMBAT_EM_PAIR>>",
        "TryAdd(System.Int32, System.Collections.Generic.List`1<app.cEmModuleCombatEm.RUNTIME_COMBAT_EM_PAIR>)" },
    remove = { "System.Collections.Generic.Dictionary`2<System.Int32,System.Collections.Generic.List`1<app.cEmModuleCombatEm.RUNTIME_COMBAT_EM_PAIR>>",
        "Remove(System.Int32)" },
}

local api = core.api(methods)
local owner, installed

local function validate(entry, id)
    assert(entry:get_field("FirstEmID") == id and entry:get_field("SecondEmID") == id
        and entry:get_field("AttackHitType") == friend and entry:get_field("DisableCombatEmCategory") == invalid
        and entry:get_field("IsDisableCombatEm") == false, "Araketa combat pair mismatch")
end

local function before(args)
    if owner then
        local saved = thread.get_hook_storage()
        saved.owner, saved.module = owner, args[2]
    end
end

local function bind(state, ptr, result)
    local module = sdk.to_managed_object(ptr)
    if core.same(module:get_field("_CombatEmPairData"), state.rows) then
        assert(sdk.to_int64(result) & 0xff ~= 0 and core.same(module:get_field("_CombatEmParamConditionPreset"), state.source),
            "Missing Araketa combat module")
        module:set_field("_CombatEmParamConditionPreset", state.private)
        assert(core.same(module:get_field("_CombatEmParamConditionPreset"), state.private), "Missing Araketa combat presets")
    end
end

local function after(result)
    local saved = thread.get_hook_storage()
    if owner and saved.owner == owner then
        local ok, reason = pcall(bind, owner, saved.module, result)
        if not ok then
            owner.ticket.failure = reason
            core.fail("Araketa combat", reason)
        end
    end

    return result
end

local function retain(state, object)
    local ref = refs.hold(assert(object))
    state.refs[#state.refs + 1] = ref
    return ref
end

local function release(state)
    for _, object in ipairs(state.refs) do
        refs.drop(object)
    end
end

function combat.install()
    if not installed then
        local td = sdk.find_type_definition("app.cEmModuleCombatEm")
        sdk.hook(td:get_method(api.initialize), before, after)
        installed = true
    end

    return true
end

local function prepare(state)
    local ticket = state.ticket
    assert(friend and invalid and thread.get_hook_storage and ticket.fixed == identity.fixed and catalog.owns(ticket), "Missing Araketa catalog")

    for key in pairs(methods) do
        assert(api[key], "Missing Araketa combat binding " .. key)
    end

    local settings = ticket.manager:get_field("_Setting")
    state.source = retain(state, settings:call(api.source))
    assert(not state.source:call(api.get, ticket.id), "Occupied combat pair")
    state.dict = retain(state, state.source:get_field("_CombatEmPresetDict"))
    state.private = retain(state, sdk.create_userdata(preset, asset))
    local pair = state.private:call(api.pairs)
    local rows = pair:get_field("_DataArray")
    assert(arrays.length(rows) == 1, "Missing Araketa combat pair")
    validate(arrays.entry(rows, 0), ticket.fixed)

    -- 0xa2def90 resolves the two fixed IDs and writes the enabled flag by reference.
    local flag = ValueType.new(sdk.find_type_definition("System.Int32"))
    local ptr = flag:address()
    local builder = sdk.create_instance("app.cEmModuleCombatEm")
    state.rows = retain(state, builder:call(api.related, pair, ticket.id, type(ptr) == "number" and sdk.to_ptr(ptr) or ptr))
    assert(flag:read_dword(0) == 1 and state.rows:call(api.count) == 1, "Missing Araketa combat ID")
    validate(state.rows:call(api.item, 0), ticket.id)

    combat.install()

    -- Native initialization returns early at 0xa2d8640 when the dictionary has no row.
    state.added = state.dict:call(api.add, ticket.id, state.rows)
    assert(state.added and core.same(state.source:call(api.get, ticket.id), state.rows), "Araketa combat registration failed")
end

function combat.prepare(ticket)
    if owner or not ticket then
        return nil, "Araketa combat unavailable"
    end

    local state = { ticket = ticket, refs = {} }
    local ok, reason = pcall(prepare, state)
    if not ok then
        if state.added then
            owner = state
            local closed, failure = combat.cleanup(ticket)
            if not closed then
                return nil, failure, ticket
            end
        else
            release(state)
        end

        return nil, reason
    end

    owner = state
    return true
end

function combat.owns(ticket)
    return owner ~= nil and owner.ticket == ticket and catalog.owns(ticket)
        and core.same(ticket.manager:get_field("_Setting"):call(api.source), owner.source)
        and core.same(owner.source:call(api.get, ticket.id), owner.rows)
end

function combat.cleanup(ticket)
    if not owner or owner.ticket ~= ticket or not core.same(owner.source:get_field("_CombatEmPresetDict"), owner.dict)
        or not core.same(owner.source:call(api.get, ticket.id), owner.rows) then
        return nil, "Unowned Araketa combat pair"
    end

    if not owner.dict:call(api.remove, ticket.id) then
        return nil, "Araketa combat pair in use"
    end

    release(owner)
    owner = nil
    return true
end

return combat
