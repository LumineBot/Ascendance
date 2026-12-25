local refs = require("ascendance.enemy.refs")
local core = require("ascendance.core")
local party = require("ascendance.enemy.party")
local mission = require("ascendance.quest.teostra.mission")
local arrays = require("ascendance.enemy.arrays")
local stats = {}

local API = core.api({
    rate = { "app.cEnemyContext", "get_DifficultyRate()" },
    unique = { "app.EnemyUtil", "getDifficultyRateUnique(app.cEnemyContextHolder)" },
})

local normal = core.enum("app.EnemyDef.ROLE_ID", "NORMAL")
local none = core.enum("app.EnemyDef.LEGENDARY_ID", "NONE")
local invalid = core.enum("app.QuestDef.EM_REWARD_RANK_Fixed", "INVALID")
local rank = string.pack("<I4I4I4I4", 0x4937f962, 0x47f3fe53, 0x7059cd84, 0xc381a3ea)
local multi = string.pack("<I4I4I4I4", 0x6c7b11bc, 0x491b39a6, 0x5f351a88, 0x27c5a064)
local path = "ascendance/teostra/mission810001/_quest/difficulty.user"
local kind = "app.user_data.EmParamDifficulty2"
local current

local function guid(value)
    return string.pack("<I4I4I4I4", value:read_dword(0) & 0xffffffff, value:read_dword(4) & 0xffffffff,
        value:read_dword(8) & 0xffffffff, value:read_dword(12) & 0xffffffff)
end

local function single(value)
    return (string.unpack("<f", string.pack("<f", value)))
end

local function prepare(state)
    local s = state.quest
    assert(API.rate and API.unique and normal and none and invalid, "missing difficulty bindings")

    assert(s.enemy.id == 161 and s.enemy.fixed == 18117
        and guid(s.target:get_field("_DifficultyRankId"):get_field("Value")) == rank, "wrong monster difficulty")
    local resident = arrays.entry(s.enemy.residents, s.enemy.id)
    assert(resident:get_type_definition():is_a("app.user_data.EnemyResident")
        and resident:get_field("_Parts"):get_field("_BaseHealth") == 5300, "wrong Teostra parts")
    assert(sdk.find_type_definition("app.EnemyDef.INITIALIZE_PACK"):get_valuetype_size() == 32, "invalid enemy pack")
    state.resident = resident
    state.unique = assert(sdk.find_type_definition("app.EnemyUtil"):get_method(API.unique))
    state.data = refs.hold(assert(sdk.create_userdata(kind, path)))
    local rows = state.data:get_field("_DifficultyRateArray"):get_field("_DataArray")
    local rate = arrays.length(rows) == 1 and arrays.entry(rows, 0)
    assert(rate and guid(rate:get_field("_InstanceGuid")) == rank and guid(rate:get_field("_MultiTableId"):get_field("Value")) == multi
        and rate:get_field("_RewardRank"):get_field("_Value") == invalid and rate:get_field("_Health") == single(9.57)
        and rate:get_field("_Attack") == 6.25 and rate:get_field("_PartsVital") == single(8.93), "invalid Teostra rank")
    state.rate = rate
    local group = arrays.entry(state.data:get_field("_UniqueRateTblArray"), 0)
    assert(group:get_type_definition():is_a("app.user_data.EmParamDifficulty2.cUniqueRateTable"))
    local list = group:get_field("_UniqueRateTbl")
    state.modifier = arrays.entry(list, 0)
    assert(state.modifier:get_field("_Attack") == single(0.985), "wrong Teostra attack modifier")
    assert(party.prepare(s.ticket, state.data, multi, s.enemy.fixed, rank))
end

function stats.prepare(s)
    if current or not s or not s.ticket then
        return nil, "difficulty owner unavailable"
    end

    local state = { quest = s }
    local ok, reason = pcall(prepare, state)
    if not ok then
        if state.data then
            refs.drop(state.data)
        end

        return nil, reason
    end

    current = state
    return true
end

function stats.owns(s)
    return current ~= nil and current.quest == s and party.owns(s.ticket)
end

local function identify(s, holder)
    local em = holder and holder:get_type_definition():is_a("app.cEnemyContextHolder") and holder:get_field("_Em")
    local basic = em and em:get_field("Basic")
    if not basic or basic:get_field("EmID") ~= s.enemy.id or em:get_field("StoryTargetID") ~= 101 then
        return
    end

    assert(basic:get_field("RoleID") == normal and basic:get_field("LegendaryID") == none
        and guid(em:get_field("_DifficultyRankId")) == rank and mission.target(s, em), "wrong Teostra placement")
    return em
end

-- onInitialize applies health at 0x5cd4c63. The base game reads the cached difficulty first at 0x5cd31b9.
local function before(s, holder, pack, args)
    local em = identify(s, holder)
    if not em then
        return false
    end

    assert(not current.actor and sdk.to_int64(args[2]) == em:get_address() and core.same(pack:get_field("Context"), holder)
        and core.same(pack:get_field("Resident"), current.resident), "wrong Teostra initialization pack")
    assert(party.bind(s.ticket, holder))
    current.actor = { holder = holder, em = em }
    em:set_field("_DifficultyRate", current.rate)
    assert(core.same(em:get_field("_DifficultyRate"), current.rate), "Teostra difficulty cache unavailable")
    return true, nil, current.actor
end

function stats.before(s, holder, pack, args)
    if not stats.owns(s) then
        return false
    end

    local ok, result, reason, actor = pcall(before, s, holder, pack, args)
    if not ok then
        return nil, result
    end

    return result, reason, actor
end

function stats.after(s, holder, actor)
    if not stats.owns(s) or current.actor ~= actor or not actor or not core.same(actor.holder, holder)
        or not party.owns(s.ticket, holder) or not core.same(identify(s, holder), actor.em)
        or not core.same(actor.em:call(API.rate), current.rate)
        or not core.same(current.unique:call(nil, holder), current.modifier) then
        return nil, "Teostra difficulty mismatch"
    end

    return true
end

function stats.unbind(s, holder)
    if not stats.owns(s) then
        return false
    end

    if not current.actor or not core.same(current.actor.holder, holder) then
        return true
    end

    local ok, reason = party.unbind(s.ticket, holder)
    if ok then
        current.actor = nil
    end

    return ok, reason
end

function stats.cleanup(s)
    if not stats.owns(s) or current.actor or not party.cleanup(s.ticket) then
        return false
    end

    refs.drop(current.data)
    current = nil
    return true
end

return stats
