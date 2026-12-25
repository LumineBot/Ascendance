local refs = require("ascendance.enemy.refs")
local core = require("ascendance.core")
local catalog = require("ascendance.enemy.catalog")
local arrays = require("ascendance.enemy.arrays")
local statuses = {}
local active, installed = {}, nil
local guests, scopes = {}, {}
local settings_type = "app.user_data.EmParamBadCondition2"
local preset_type = "app.user_data.EmParamBadConditionPreset"
local boss = core.enum("app.EnemyDef.CATEGORY", "BOSS")

local groups = {
    { "PoisonPriset", "_Poison" },
    { "BlastPreset", "_Blast" },
    { "StaminaPreset", "_Stamina" },
    { "FlashPriset", "_Flash" },
}

local api = core.api {
    initialize = { "app.cEmModuleConditions", "onInitialize(app.EnemyDef.INITIALIZE_PACK)" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    id = { "app.cEnemyContext", "get_EmID()" },
    row = { "app.user_data.EmParamBadCondition2", "getBadConditionPriset(app.EnemyDef.ID, app.EnemyDef.CATEGORY)" },
    preset = { "app.user_data.EmParamBadConditionPreset.cPoison", "getPrisetData(System.Guid)" },
    flash = { "app.user_data.EmParamBadConditionPreset.cFlash", "getPrisetData(System.Guid)" },
}

local function row(args)
    local lease = active[sdk.to_int64(args[3]) & 0xffffffff]
    if lease and sdk.to_int64(args[2]) == lease.source
        and sdk.to_int64(args[4]) & 0xffffffff == boss and catalog.owns(lease.ticket) then
        thread.get_hook_storage().lease = lease
    end
end

local function after_row(result)
    local lease = thread.get_hook_storage().lease
    if lease and lease == active[lease.ticket.id] then
        if sdk.to_int64(result) == 0 then
            return sdk.to_ptr(lease.row:get_address())
        end

        lease.ticket.failure = "Enemy condition row occupied"
        core.fail("Enemy conditions", lease.ticket.failure)
    end

    return result
end

-- 0x4944a0e reads the holder before the calls to conditionInitialize at 0x4944b02.
local function begin(args)
    if not next(guests) and not next(scopes) then
        return
    end

    local saved, ctx = thread.get_hook_storage(), sdk.to_int64(args[1])
    saved.ctx, saved.previous = ctx, scopes[ctx]
    scopes[ctx] = nil

    local address = sdk.to_int64(args[3]) & 0x7fffffffffffffff
    local pack = address ~= 0 and sdk.to_valuetype(sdk.to_ptr(address), "app.EnemyDef.INITIALIZE_PACK")
    local actor = pack and guests[pack:read_qword(24)]
    if not actor then
        return
    end

    local holder = sdk.to_managed_object(sdk.to_ptr(actor.ptr))
    local em = holder and holder:call(api.em)
    local conditions = em and em:get_field("Conditions")
    if conditions and conditions:get_address() == sdk.to_int64(args[2]) and em:get_address() == actor.em
        and em:call(api.id) == actor.id then
        scopes[ctx] = actor
    end
end

local function finish(result)
    local saved = thread.get_hook_storage()
    if saved.ctx then
        scopes[saved.ctx] = saved.previous
    end

    return result
end

-- 0x6691200, 0x99c358a, 0x84014da and 0x4c620fd pass the private wrapper's Value by reference.
local function preset(args)
    local owner = sdk.to_int64(args[2])
    local key = sdk.to_int64(args[3]) & 0x7fffffffffffffff

    local actor = scopes[sdk.to_int64(args[1])]
    local group = actor and actor.groups[owner]
    if group and group.value == key and guests[actor.ptr] == actor and catalog.owns(actor.lease.ticket) then
        group.used = true
        thread.get_hook_storage().data = group.data
        return sdk.PreHookResult.SKIP_ORIGINAL
    end

    for _, lease in pairs(active) do
        local source = lease.groups[owner]
        if source and key == source.value and catalog.owns(lease.ticket) then
            thread.get_hook_storage().data = source.data
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end
end

local function after_preset(result)
    local data = thread.get_hook_storage().data
    return data and sdk.to_ptr(data:get_address()) or result
end

function statuses.install()
    if installed then
        return true
    end

    if not (boss and api.row and api.preset and api.flash and thread.get_hook_storage) then
        return nil, "Enemy condition bindings unavailable"
    end

    local settings = sdk.find_type_definition("app.user_data.EnemyManagerSetting")
    local guid = sdk.find_type_definition("app.cEmParamGuidBase")

    if not settings or not settings:get_field("_BadCondition2") or not settings:get_field("_BadConditionPriset")
        or not guid or not guid:get_field("Value") then
        return nil, "Enemy condition layout unavailable"
    end

    sdk.hook(sdk.find_type_definition(settings_type):get_method(api.row), row, after_row)
    -- Poison, blast and stamina share 0x4778be0.
    sdk.hook(sdk.find_type_definition(preset_type .. ".cPoison"):get_method(api.preset), preset, after_preset)
    sdk.hook(sdk.find_type_definition(preset_type .. ".cFlash"):get_method(api.flash), preset, after_preset)

    if api.initialize and api.em and api.id and sdk.to_valuetype then
        sdk.hook(sdk.find_type_definition("app.cEmModuleConditions"):get_method(api.initialize),
            function(args) core.guard("enemy condition owner", begin, args) end, finish)
    end

    installed = true
    return true
end

local function linked(lease, origin, wrapper, group)
    local guid = wrapper:get_field("Value")
    local data = group and group:get_field("_PresetArray"):get_field("_DataArray")
    local entry = data and arrays.length(data) == 1 and arrays.entry(data, 0)
    local key = entry and entry:get_field("_InstanceGuid")
    local any = false

    for i = 0, 12, 4 do
        local word = guid:read_dword(i)
        assert((key and key:read_dword(i) or 0) == word, "Missing enemy condition preset")
        any = any or word ~= 0
    end

    if any then
        assert(origin and not lease.groups[origin:get_address()], "Missing condition group")
        lease.groups[origin:get_address()] = { data = entry, value = wrapper:get_address() + 16 }
    else
        assert(not group, "Unexpected condition group")
    end
end

local function prepare(ticket, spec)
    local config = ticket.manager:get_field("_Setting")
    local stock = config:get_field("_BadCondition2")
    local presets = config:get_field("_BadConditionPriset")
    assert(not stock:call(api.row, ticket.id, boss), "Enemy condition ID occupied")
    local rows = stock:get_field("_BossSettingList")
    for i = 0, arrays.length(rows) - 1 do
        assert(arrays.entry(rows, i):get_field("_EmId") ~= ticket.fixed, "Enemy condition fixed ID occupied")
    end

    local settings = assert(sdk.create_userdata(settings_type, spec.settings), spec.settings)
    local preset_data = assert(sdk.create_userdata(preset_type, spec.preset), spec.preset)
    local list = settings:get_field("_BossSettingList")
    local others = settings:get_field("_ZakoSettingList")
    local entry = list and arrays.length(list) == 1 and arrays.entry(list, 0)
    assert(entry and entry:get_field("_EmId") == ticket.fixed and (not others or arrays.length(others) == 0),
        "Invalid enemy condition settings")

    local lease = {
        ticket = ticket,
        source = stock:get_address(),
        row = entry,
        groups = {},
        guests = 0,
    }

    for _, pair in ipairs(groups) do
        linked(lease, presets:get_field(pair[2]), entry:get_field(pair[1]), preset_data:get_field(pair[2]))
    end

    for _, other in pairs(active) do
        for key, source in pairs(lease.groups) do
            local previous = other.groups[key]
            assert(not previous or source.value ~= previous.value, "Ambiguous enemy condition preset")
        end
    end

    lease.settings = refs.hold(settings)
    lease.presets = refs.hold(preset_data)
    return lease
end

function statuses.activate(ticket, spec)
    if not installed or not ticket or active[ticket.id] or not spec or not catalog.owns(ticket) then
        return nil, "Enemy conditions unavailable"
    end

    local ok, lease = pcall(prepare, ticket, spec)
    if not ok then
        return nil, lease
    end

    active[ticket.id] = lease
    return true
end

function statuses.owns(ticket)
    local lease = ticket and active[ticket.id]
    return lease and lease.ticket == ticket and catalog.owns(ticket)
end

local function bind(lease, holder, id)
    local ptr = holder:get_address()
    local em = holder:call(api.em)
    assert(em and em:call(api.id) == id and id ~= lease.ticket.id and not guests[ptr], "Enemy condition holder unavailable")

    local config = lease.ticket.manager:get_field("_Setting")
    local stock = config:get_field("_BadCondition2")
    local presets = config:get_field("_BadConditionPriset")
    local entry = assert(stock:get_address() == lease.source and stock:call(api.row, id, boss), "Enemy condition row unavailable")
    local actor = { lease = lease, ptr = ptr, em = em:get_address(), id = id, groups = {} }

    for _, pair in ipairs(groups) do
        linked(actor, presets:get_field(pair[2]), entry:get_field(pair[1]), lease.presets:get_field(pair[2]))
    end

    guests[ptr] = actor
    lease.guests = lease.guests + 1
end

function statuses.bind(ticket, holder, id)
    if not (api.initialize and api.em and api.id and sdk.to_valuetype and statuses.owns(ticket)) then
        return nil, "Enemy condition owner unavailable"
    end

    local ok, reason = pcall(bind, active[ticket.id], holder, id)
    if not ok then
        return nil, reason
    end

    return true
end

function statuses.bound(ticket, holder)
    local actor = holder and guests[holder:get_address()]
    if not actor or actor.lease.ticket ~= ticket or not statuses.owns(ticket) then
        return false
    end

    for _, group in pairs(actor.groups) do
        if not group.used then
            return false
        end
    end

    return true
end

function statuses.unbind(ticket, holder)
    local actor = holder and guests[holder:get_address()]
    if not actor or actor.lease.ticket ~= ticket then
        return false
    end

    guests[actor.ptr] = nil
    actor.lease.guests = actor.lease.guests - 1
    return true
end

function statuses.cleanup(ticket)
    local lease = ticket and active[ticket.id]
    if not lease or lease.ticket ~= ticket or lease.guests ~= 0 then
        return false
    end

    active[ticket.id] = nil
    refs.drop(lease.presets)
    refs.drop(lease.settings)
    return true
end

return statuses
