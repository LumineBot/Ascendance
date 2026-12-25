local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local refs = require("ascendance.enemy.refs")
local slinger = {}

local methods = {
    path = { "via.UserData", "get_Path()" },
    partner = { "app.cNpcContextHolder", "get_Partner()" },
    holder = { "app.NpcAccessor", "get_ContextHolder()" },
    controller = { "app.NpcAccessor", "get_PartnerController()" },
    updater = { "app.NpcPartnerController", "get_SlingerUpdater()" },
    desire = { "app.NpcPartnerController", "get_DesireUpdater()" },
    setup = { "app.mcPartnerSlingerUpdater", "setup(app.user_data.NpcPartnerSlingerTable)" },
    register = { "app.mcNpcDesireUpdater", "registerDesirePack(app.user_data.NpcDesireGroupPackages, app.NPC_DESIRE_SETUP_ARG)" },
    create = { "app.cNpcDesireGroup.cDesire", "setup(app.user_data.NpcDesirePack.cData, app.cNpcDesireCategory, app.NPC_DESIRE_SETUP_ARG)" },
    groups = { "app.user_data.NpcDesireGroupPackages", "get_DataList()" },
    pack = { "app.user_data.NpcDesireGroupPackages.cData", "get_DesirePack()" },
    states = { "app.user_data.NpcDesireGroupPackages.cData", "get_UpdateAiStates()" },
    actions = { "app.user_data.NpcDesirePack", "get_DataList()" },
    param = { "app.user_data.NpcDesirePack.cData", "get_DesireParam()" },
    enabled = { "app.user_data.NpcDesirePack.cData", "get_IsEnable()" },
    action = { "app.user_data.NpcDesirePack.cData", "get_EnumFixedID()" },
    retry = { "app.user_data.NpcDesirePack.cData", "get_RetryCount()" },
    checks = { "app.user_data.NpcDesireParam.cParam", "get_StartConditionParams()" },
    condition = { "app.cNpcDesireConditionHolder", "get_Param()" },
    inverse = { "app.cNpcDesireConditionHolder", "get_Inverse()" },
    hate = { "app.NpcDesireConditions.cCheckInAttackArea_Param", "get_CheckHate()" },
    entries = { "app.user_data.NpcPartnerSlingerTable", "get_DataList()" },
    enum = { "app.user_data.NpcPartnerSlingerTable", "get_SlingerEnum()" },
    resolve = { "ace.user_data.EnumMaker", "getEnumValue(System.Int32)" },
    fixed = { "app.user_data.NpcPartnerSlingerTable.cData", "get_EnumFixedID()" },
    active = { "app.user_data.NpcPartnerSlingerTable.cData", "get_IsEnable()" },
    source = { "app.user_data.NpcPartnerSlingerTable.cData", "get_SetType()" },
    conditions = { "app.user_data.NpcPartnerSlingerTable.cData", "get_ScoreConditionParams()" },
    ammo = { "app.mcPartnerSlingerUpdater.cSlingerScore", "get_AmmoType()" },
}

local API = core.api(methods)
local base = "ascendance/quest/support/"
local common = "gamedesign/npc/partner/commondata/"
local stock = common .. "param/slinger/npcpartnerslingertable.user"
local combat = common .. "desire/pack/partner_combat_wpcmn_desirepack.user"
local source = common .. "desire/param/combat/combat_wpcmn_"
local order = { 2, 3, 6, 9, 18, 23, 24, 25, 26, 27, 28, 35, 36, 37, 38, 43, 44, 45, 46 }

local attacks = {
    { 13, 9, "changedslinger", 2 },
    { 18, 31, "slinger_normal", 5 },
    { 19, 32, "slinger_attr", 6 },
    { 20, 33, "slinger_strong", 5 },
    { 21, 34, "slinger_strongshort", 5 },
    { 23, 37, "slinger_exthorn", 6 },
    { 27, 20, "slinger_crystal", 7 },
}

local actors, scopes, hooks = {}, {}, {}

function slinger.input()
    return { type = "app.user_data.NpcPartnerSlingerTable", path = base .. "slinger.user" }
end

function slinger.combat()
    return { type = "app.user_data.NpcDesirePack", path = base .. "slingercombat.user" }
end

local function path(data)
    return data:call(API.path):lower():gsub("\\", "/")
end

function slinger.current(address)
    local actor = actors[address]
    if actor and core.same(actor.holder:call(API.partner), actor.partner) and actor.state.owner() == actor.row then
        return actor
    end
end

function slinger.actor(access)
    if next(actors) and access then
        local holder = access:call(API.holder)
        return holder and slinger.current(holder:get_address())
    end
end

local function match(args, getter)
    local updater = sdk.to_managed_object(args[2])
    local access = updater:get_field("_Access")
    local actor = slinger.actor(access)
    local controller = actor and access:call(API.controller)
    if controller and core.same(controller:call(getter), updater) then
        return actor, updater
    end
end

local function redirect(args)
    if not next(actors) then
        return
    end

    local actor, updater = match(args, API.updater)
    if not actor then
        return
    end

    local original = sdk.to_managed_object(args[3])
    if not original or path(original) ~= stock then
        return
    end

    local saved = thread.get_hook_storage()
    saved.row, saved.updater = actor.row, updater
    saved.row.depth = saved.row.depth + 1
    args[3] = sdk.to_ptr(actor.state.data:get_address())
end

local function verify(saved)
    local updater = saved.updater
    local scores = updater:get_field("_SlingerScoreArray")
    assert(arrays.length(scores) == #order and core.same(updater:get_field("_SlingerTableCommon"), saved.row.slinger.data),
        "Support Hunter slinger setup")

    for i, id in ipairs(order) do
        assert(arrays.entry(scores, i - 1):call(API.ammo) == id, "Support Hunter slinger order")
    end
end

local function valid(data, spec)
    return data and data:call(API.enabled) and data:call(API.action) == spec[2]
        and data:call(API.retry) == (spec[2] == 9 and 2 or 1)
end

-- The actor's own desire category passes through registerDesirePack to cDesire.setup at 0x96fd193.
local function begin(args)
    if not next(actors) and not next(scopes) then
        return
    end

    local saved, ctx = thread.get_hook_storage(), sdk.to_int64(args[1])
    saved.ctx, saved.previous = ctx, scopes[ctx]
    scopes[ctx] = saved

    local actor, updater = match(args, API.desire)
    if not actor then
        return
    end

    local packages = sdk.to_managed_object(args[3])
    local groups = packages and packages:call(API.groups)
    local group = groups and arrays.length(groups) > 1 and arrays.entry(groups, 1)
    local pack = group and group:call(API.pack)
    local states = group and group:call(API.states)
    if not pack or path(pack) ~= combat or arrays.length(states) ~= 1 or arrays.enum(states, 0) ~= 2 then
        return
    end

    local category = updater:get_field("_Category")
    local list = pack:call(API.actions)
    local changes = {}

    for i, spec in ipairs(attacks) do
        local item = arrays.length(list) > spec[1] and arrays.entry(list, spec[1])
        if not valid(item, spec) or path(item:call(API.param)) ~= source .. spec[3] .. "_desireparam.user" then
            return
        end

        changes[item:get_address()] = actor.state.patches[i]
    end

    saved.category, saved.changes, saved.row = category:get_address(), changes, actor.row
    saved.actor, saved.groups = actor, groups
    saved.row.depth = saved.row.depth + 1
end

function slinger.group(args, index)
    local saved = scopes[sdk.to_int64(args[1])]
    if not saved or not saved.actor or saved.category ~= sdk.to_int64(args[3]) or arrays.length(saved.groups) <= index then
        return
    end

    local group = arrays.entry(saved.groups, index)
    local pack = group and group:call(API.pack)
    if not pack or pack:get_address() ~= sdk.to_int64(args[4]) then
        return
    end

    local states = group:call(API.states)
    if states and states:get_address() == sdk.to_int64(args[5]) and slinger.current(saved.actor.holder:get_address()) == saved.actor then
        return saved.actor, pack, states
    end
end

local function substitute(args)
    if not next(scopes) then
        return
    end

    local saved = scopes[sdk.to_int64(args[1])]
    if saved and saved.category and saved.category == sdk.to_int64(args[4]) then
        local patch = saved.changes[sdk.to_int64(args[3])]
        if patch then
            args[3] = sdk.to_ptr(patch:get_address())
        end
    end
end

local function finish(value)
    local saved = thread.get_hook_storage()
    if saved.ctx then
        scopes[saved.ctx] = saved.previous
    end

    if saved.row then
        if saved.updater then
            core.guard("Support Hunter score order", verify, saved)
        end

        saved.row.depth = saved.row.depth - 1
    end

    return value
end

local function hook(key, before, after)
    if not hooks[key] then
        local method = assert(sdk.find_type_definition(methods[key][1]):get_method(API[key]))
        sdk.hook(method, function(args) core.guard("Support Hunter slinger " .. key, before, args) end, after)
        hooks[key] = true
    end
end

local function validate_table(data)
    assert(path(data) == slinger.input().path)
    local entries = data:call(API.entries)
    local enum = data:call(API.enum)
    assert(arrays.length(entries) == #order and path(enum) == base .. "slingerammo.user")

    for i, id in ipairs(order) do
        local info = arrays.entry(entries, i - 1)
        local fixed = info:call(API.fixed)
        assert(info:call(API.active) and enum:call(API.resolve, fixed) == id, "Support Hunter ammo table")

        if id == 23 then
            assert(fixed == 1248304512 and info:call(API.source) == 1 and arrays.length(info:call(API.conditions)) == 2)
        elseif id == 46 then
            -- This ID is only compared in the score list. Set type 4 falls through at 0x9d88733.
            assert(fixed == 977 and info:call(API.source) == 4 and arrays.length(info:call(API.conditions)) == 0)
        end
    end
end

local function validate_combat(data)
    assert(path(data) == slinger.combat().path)
    local entries = data:call(API.actions)
    assert(arrays.length(entries) == #attacks)
    local patches = {}

    for i, spec in ipairs(attacks) do
        local item = arrays.entry(entries, i - 1)
        assert(valid(item, spec), "Support Hunter slinger action")
        local param = item:call(API.param)
        assert(path(param) == base .. "slinger/" .. spec[2] .. ".user"
            and param:get_type_definition():is_a("app.user_data.NpcDesireParam"))
        local checks = param:get_field("_DefaultParam"):call(API.checks)
        assert(arrays.length(checks) == spec[4])
        local last = arrays.entry(checks, spec[4] - 1)
        local condition = last:call(API.condition)
        assert(last:call(API.inverse) and condition:get_type_definition():is_a("app.NpcDesireConditions.cCheckInAttackArea_Param")
            and condition:call(API.hate) == false, "Support Hunter slinger safety check")
        patches[i] = item
    end

    return patches
end

function slinger.install()
    hook("setup", redirect, finish)
    hook("register", begin, finish)
    hook("create", substitute, function(value) return value end)
    return true
end

function slinger.prepare(row, data, owner, desires)
    assert(not row.slinger and type(owner) == "function" and thread.get_hook_storage)

    for key in pairs(methods) do
        assert(API[key], "Missing Support Hunter slinger binding " .. key)
    end

    validate_table(data)
    local patches = validate_combat(desires)
    slinger.install()
    row.slinger = { data = data, owner = owner, patches = patches }
    return true
end

function slinger.bind(row, holder, id)
    local state = assert(row.slinger)
    local partner = assert(holder:call(API.partner))
    local address = holder:get_address()
    local previous = actors[address]
    if previous then
        assert(previous.state == state, "Conflicting Support Hunter holder")

        if previous.id == id and core.same(previous.partner, partner) then
            return true
        end
    end

    actors[address] = { state = state, row = row, id = id, holder = refs.hold(holder), partner = refs.hold(partner) }

    if previous then
        refs.drop(previous.partner)
        refs.drop(previous.holder)
    end

    return true
end

function slinger.retire(row)
    if not row.slinger then
        return true
    end

    if row.depth ~= 0 then
        return false
    end

    for address, actor in pairs(actors) do
        if actor.state == row.slinger then
            actors[address] = nil
            refs.drop(actor.partner)
            refs.drop(actor.holder)
        end
    end

    return true
end

function slinger.cleanup(row)
    if not slinger.retire(row) then
        return false
    end

    row.slinger = nil
    return true
end

return slinger
