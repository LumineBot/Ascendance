local core = require("ascendance.core")
local identity = require("ascendance.enemy.identity")
local arrays = require("ascendance.enemy.arrays")
local refs = require("ascendance.enemy.refs")
local catalog = require("ascendance.quest.common.catalog")
local plains = require("ascendance.quest.araketa.mission.definition")
local party = require("ascendance.enemy.party")
local stats = {}

local bindings = {
    active = { "app.MissionManager", "get_ActiveQuestData()" },
    condition = { "app.user_data.QuestData", "get_ClearCondition()" },
    targets = { "app.user_data.QuestData.cClearCondition", "get_TargetInfoArray()" },
    species = { "app.user_data.QuestData.cClearCondition.cTargetInfo", "get_EmID()" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    group = { "app.EnemyManager", "getArgGroupID(app.EnemyDef.ID, System.Int32)" },
    rate = { "app.cEnemyContext", "get_DifficultyRate()" },
    health = { "app.EnemyUtil", "getMaxHealth_Difficulty(app.cEnemyContextHolder, System.Boolean)" },
    package = { "app.EnemyParamHolder", "setPackage(app.user_data.EnemyPackage, app.cEnemyContextHolder)" },
}

local API = core.api(bindings)
local nerscylla = core.enum("app.EnemyDef.ID", "EM0070_00_0")
local nerscylla_fixed = core.enum("app.EnemyDef.ID_Fixed", "EM0070_00_0")
local normal = core.enum("app.EnemyDef.ROLE_ID", "NORMAL")
local boss = core.enum("app.EnemyDef.ROLE_ID", "BOSS")
local none = core.enum("app.EnemyDef.LEGENDARY_ID", "NONE")
local invalid = core.enum("app.QuestDef.EM_REWARD_RANK_Fixed", "INVALID")
local count = core.enum("app.EnemyDef", "MaxID")
local unused = core.enum("app.EnemyDef.ID", "MAX")
local rank = string.pack("<I4I4I4I4", 0x668ec1ba, 0x42679598, 0x2853df94, 0x706919a3)
local multi = string.pack("<I4I4I4I4", 0x6c7b11bc, 0x491b39a6, 0x5f351a88, 0x27c5a064)
local directory = "ascendance/araketa/quest/plains/enemy/"
local difficulty = "app.user_data.EmParamDifficulty2"
local species_type = "app.user_data.EmParamDifficulty2.cUniqueRateTable"
local stock_health = 4400
local pack_type = "app.EnemyDef.INITIALIZE_PACK"
local hooks = {}
local current

local function guid(value)
    if value then
        return string.pack("<I4I4I4I4", value:read_dword(0) & 0xffffffff, value:read_dword(4) & 0xffffffff,
            value:read_dword(8) & 0xffffffff, value:read_dword(12) & 0xffffffff)
    end
end

local function single(value)
    return (string.unpack("<f", string.pack("<f", value)))
end

local function row(data)
    local rows = data:get_field("_DataArray")
    assert(arrays.length(rows) == 1, "unexpected rank table")
    return arrays.entry(rows, 0)
end

local function create(state, name)
    local object = refs.hold(assert(sdk.create_instance(name, true)))
    state.held[#state.held + 1] = object
    return object
end

local function clone(state, source)
    local td = source:get_type_definition()
    local copy = create(state, td:get_full_name())

    for _, field in ipairs(td:get_fields()) do
        if not field:is_static() then
            copy:set_field(field:get_name(), source:get_field(field:get_name()))
        end
    end

    return copy
end

local function reference(state, name)
    local id = create(state, "app.cEmParamGuid_Difficulty2_" .. name)
    id:set_field("Value", state.rate:get_field("_InstanceGuid"))
    assert(guid(id:get_field("Value")) == rank, "difficulty ID unavailable")
    return id
end

local function array(state, element, values)
    local result = refs.hold(assert(arrays.create(difficulty .. element, #values)))
    state.held[#state.held + 1] = result

    for i, value in ipairs(values) do
        result:call("Set", i - 1, value)
    end

    return result
end

-- getMaxHealth_Difficulty reads 4400 from the global species resident at 0x56375ee. The beta's value is 4000.
-- It rounds only the final product to single, so a species rate and one party rate give the exact beta health.
local function health_rates(state)
    local parts = state.resident:get_field("_Parts")
    assert(parts:get_type_definition():is_a("app.user_data.EmParamParts"), "invalid Nerscylla parts")
    local base = parts:get_field("_BaseHealth")
    local health = state.rate:get_field("_Health")
    assert(base == 4000 and health == single(10.57), "unexpected health data")

    local rates = row(state.data:get_field("_MultiRateTblArray"))
    assert(rates:get_type_definition():is_a("app.user_data.EmParamDifficulty2.cMultiRateTable"), "invalid party table")
    local values = rates:get_field("_MultiRateTbl")
    assert(guid(rates:get_field("_InstanceGuid")) == multi and arrays.length(values) == 4, "unexpected party table")
    local factor = single(base / stock_health)
    state.health = {}

    local function solve(value)
        local goal = single(base * health * value)
        assert(not state.health[goal], "duplicate party health")
        state.health[goal] = true

        for _, step in ipairs({ 0, -1, 1 }) do
            local near = string.unpack("<f", string.pack("<I4", string.unpack("<I4", string.pack("<f", value)) + step))
            if single(stock_health * health * near * factor) == goal then
                return near
            end
        end

        error("no exact party health")
    end

    local td = sdk.find_type_definition(difficulty)
    local solo = td:get_field("DefaultRateMulti"):get_data(nil):get_field("_Health")
    assert(solve(solo) == solo, "no exact solo health")
    local entries = {}

    for index = 0, arrays.length(values) - 1 do
        local entry = arrays.entry(values, index)
        assert(entry:get_field("_Count") == index + 2, "unexpected party size")
        entries[index + 1] = clone(state, entry)
        entries[index + 1]:set_field("_Health", solve(entry:get_field("_Health")))
    end

    local group = clone(state, rates)
    group:set_field("_InstanceGuid", state.rate:get_field("_InstanceGuid"))
    group:set_field("_MultiRateTbl", array(state, ".cMultiRate", entries))

    local unique = clone(state, td:get_field("DefaultRateUnique"):get_data(nil))
    unique:set_field("_DifficultyId", reference(state, "DifficultyRate"))
    unique:set_field("_Health", factor)

    local species = create(state, species_type)
    species:set_field("_EmId", nerscylla_fixed)
    species:set_field("_UniqueRateTbl", array(state, ".cUniqueRate", { unique }))

    state.spider = clone(state, state.rate)
    state.spider:set_field("_MultiTableId", reference(state, "MultiRateTbl"))

    assert(guid(group:get_field("_InstanceGuid")) == rank and guid(state.spider:get_field("_InstanceGuid")) == rank
        and state.spider:get_field("_Attack") == state.rate:get_field("_Attack"), "incomplete Nerscylla rates")
    state.extra = { group = group, species = species }
end

local function load(state)
    state.data = refs.hold(assert(sdk.create_userdata(difficulty, directory .. "difficulty.user")))
    state.rate = row(state.data:get_field("_DifficultyRateArray"))
    local rate = state.rate
    assert(guid(rate:get_field("_InstanceGuid")) == rank and guid(rate:get_field("_MultiTableId"):get_field("Value")) == multi
        and rate:get_field("_RewardRank"):get_field("_Value") == invalid, "unexpected Field rank")

    local path = directory .. "em0070/em0070_00_0_"
    state.resident = refs.hold(assert(sdk.create_userdata("app.user_data.EnemyResident", path .. "resident.user")))
    state.package = refs.hold(assert(sdk.create_userdata("app.user_data.EnemyPackage", path .. "pkg.user")))
    local params = state.package:get_field("_ParamPack")
    assert(params:get_type_definition():is_a("app.user_data.EnemyParamPack"), "invalid Nerscylla package")
    local angry, stamina = params:get_field("_Angry"), params:get_field("_Stamina")
    assert(angry:get_type_definition():is_a("app.user_data.EmParamAngry") and angry:get_field("_DataLvUpper"):get_field("_Limit") == 4000
        and stamina:get_type_definition():is_a("app.user_data.EmParamStamina")
        and stamina:get_field("_DataLvUpper"):get_field("_DefaultStamina") == 1400,
        "missing Nerscylla parameters")
    state.areas = params:get_field("_AttackAreaParam")
    assert(state.areas and state.areas:get_type_definition():is_a("app.user_data.AttackAreaParam"), "missing Nerscylla attack areas")
    health_rates(state)
end

local function release(state)
    for _, key in ipairs({ "package", "resident", "data" }) do
        if state[key] then
            refs.drop(state[key])
        end
    end

    for _, object in ipairs(state.held) do
        refs.drop(object)
    end
end

-- getGroupID (0x9fea760) maps layout group 0 to a corps slot, or 30 when groups are disabled.
local function original_group(em, id)
    local group = em:get_field("GroupID")

    if id == nerscylla then
        return group == 30
    end

    local manager = sdk.get_managed_singleton("app.EnemyManager")
    local indices = manager and manager:get_field("_CorpsCategoryIndexList")
    local groups = manager and manager:get_field("_ArgGroupIDArray")
    if group < 0 or group >= 30 or not indices or id >= arrays.length(indices) or not groups then
        return false
    end

    local category = indices:read_dword(0x20 + id * 4)
    return category >= 0 and category * 30 + group < arrays.length(groups) and manager:call(API.group, id, group) == 0
end

local function identify(state, holder)
    local em = holder and holder:call(API.em)
    local basic = em and em:get_field("Basic")
    if not basic or basic:get_field("LegendaryID") ~= none then
        return
    end

    local id = basic:get_field("EmID")
    local story = em:get_field("StoryTargetID")
    local role = basic:get_field("RoleID")
    local sub = id == nerscylla and story == 2 and role == normal
    local herd = id == state.species and (story == 101 and role == boss or (story == 0 or story == 1) and role == normal)
    if not (sub or herd) or guid(em:get_field("_DifficultyRankId")) ~= rank or not original_group(em, id) then
        return
    end

    local manager = sdk.get_managed_singleton("app.MissionManager")
    if state.ticket.visit or manager and catalog.matches(state.ticket, manager:call(API.active)) then
        return em, story
    end
end

function stats.rate(ticket)
    return current and current.ticket == ticket and current.rate or nil
end

function stats.match(ticket, holder)
    return current ~= nil and current.ticket == ticket and identify(current, holder) ~= nil
end

local function hook(key, before, after)
    if not hooks[key] then
        local method = sdk.find_type_definition(bindings[key][1]):get_method(API[key])
        sdk.hook(method, before, after)
        hooks[key] = true
    end
end

local function set_package(args)
    local actor = current and current.actors[sdk.to_int64(args[4])]
    if actor and actor.story == 2 and sdk.to_int64(args[3]) ~= 0 then
        args[3] = sdk.to_ptr(current.package:get_address())
    end
end

local function pack_pointer(copy)
    local ptr = copy:address()
    return type(ptr) == "number" and sdk.to_ptr(ptr) or ptr
end

-- INITIALIZE_PACK is passed by value. Keep this private copy alive through the matching post hook.
local function copy_pack(state, pack)
    local value = ValueType.new(state.pack)
    value:write_qword(0, state.resident:get_address())
    value:write_qword(8, pack:read_qword(8))
    value:write_qword(16, state.package:get_address())
    value:write_qword(24, pack:read_qword(24))
    local ptr = pack_pointer(value)
    local check = sdk.to_valuetype(ptr, pack_type)
    assert(check:read_qword(0) == state.resident:get_address() and check:read_qword(8) == pack:read_qword(8)
        and check:read_qword(16) == state.package:get_address() and check:read_qword(24) == pack:read_qword(24),
        "incompatible initialization pack")
    return value, ptr
end

function stats.install()
    hook("package", set_package)
    return true
end

local function prepare(state)
    for key in pairs(bindings) do
        assert(API[key], "missing difficulty binding " .. key)
    end

    local ticket = state.ticket

    assert(count and unused and nerscylla and nerscylla_fixed and normal and boss and none and invalid and thread.get_hook_storage,
        "missing encounter definitions")
    assert(ticket.id == plains.id and ticket.fixed == plains.fixed and catalog.registered(ticket), "inactive Field quest")
    local targets = ticket.quest:call(API.condition):call(API.targets)
    local target = targets and arrays.length(targets) == 1 and arrays.entry(targets, 0)
    assert(target and target:get_field("_TargetIDValue") == identity.fixed and target:call(API.species) == state.species
        and math.type(state.species) == "integer" and state.species > count and state.species ~= unused,
        "missing private Araketa species")

    state.pack = assert(sdk.find_type_definition(pack_type))
    assert(state.pack:get_valuetype_size() == 32, "incompatible initialization pack size")
    load(state)
    copy_pack(state, ValueType.new(state.pack))
    stats.install()
    assert(party.prepare(ticket, state.data, multi, nil, nil, state.extra))
end

function stats.prepare(ticket, species)
    if current or not ticket then
        return nil, "difficulty owner unavailable"
    end

    local state = { ticket = ticket, species = species, actors = {}, stories = {}, held = {} }
    local ok, reason = pcall(prepare, state)
    if not ok then
        release(state)
        return nil, reason
    end

    current = state
    return true
end

local function bind(state, holder, pack, args)
    local em, story = identify(state, holder)
    if not em then
        return false
    end

    local ptr = holder:get_address()
    assert(pack:read_qword(24) == ptr and sdk.to_int64(args[2]) == em:get_address(), "wrong context in initialization pack")
    assert(not state.actors[ptr] and not state.stories[story], "duplicate encounter actor")
    local actor = { ptr = ptr, em = em:get_address(), story = story }
    local replacement

    if story == 2 then
        local resident = pack:get_field("Resident")
        assert(resident and resident:get_field("_Parts"):get_field("_BaseHealth") == stock_health and pack:get_field("Package"),
            "unexpected Nerscylla package")
        actor.areas = state.areas
        actor.pack, replacement = copy_pack(state, pack)
    end

    actor.rate = story == 2 and state.spider or state.rate
    local previous = em:get_field("_DifficultyRate")
    em:set_field("_DifficultyRate", actor.rate)

    if not core.same(em:get_field("_DifficultyRate"), actor.rate) then
        em:set_field("_DifficultyRate", previous)
        error("difficulty cache unavailable")
    end

    local ok, reason = party.bind(state.ticket, holder)
    if not ok then
        em:set_field("_DifficultyRate", previous)
        error(reason)
    end

    state.actors[ptr], state.stories[story] = actor, actor

    if replacement then
        args[3] = replacement
    end

    return true, nil, actor
end

function stats.before(ticket, holder, pack, args)
    if not current or current.ticket ~= ticket then
        return false
    end

    local ok, owned, reason, payload = pcall(bind, current, holder, pack, args)
    if not ok then
        return nil, owned
    end

    return owned, reason, payload
end

function stats.after(ticket, holder, payload)
    local actor = current and current.ticket == ticket and holder and current.actors[holder:get_address()]
    if not actor then
        return false
    end

    actor.pack = nil
    local em, story = identify(current, holder)
    if actor ~= payload or not party.owns(ticket, holder) or not em or actor.em ~= em:get_address() or story ~= actor.story
        or not core.same(em:call(API.rate), actor.rate) then
        return nil, "private monster initialization incomplete"
    end

    if story == 2 then
        local health = sdk.find_type_definition(bindings.health[1]):get_method(API.health)
        if not current.health[health:call(nil, holder, false)] then
            return nil, "unexpected Nerscylla health multiplier"
        end
    end

    return true
end

function stats.unbind(ticket, holder)
    local ptr = holder and holder:get_address()
    local actor = current and current.ticket == ticket and current.actors[ptr]
    if not actor then
        return false
    end

    local ok, reason = party.unbind(ticket, holder)
    if not ok then
        return false, reason
    end

    current.actors[ptr], current.stories[actor.story] = nil, nil
    return true
end

function stats.cleanup(ticket)
    if not current or current.ticket ~= ticket then
        return false
    end

    if next(current.actors) or not party.cleanup(ticket) then
        return false, "quest monsters still bound"
    end

    local state = current
    current = nil
    release(state)
    return true
end

return stats
