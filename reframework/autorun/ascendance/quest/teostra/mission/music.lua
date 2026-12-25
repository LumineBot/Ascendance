local refs = require("ascendance.enemy.refs")
local arrays = require("ascendance.enemy.arrays")
local core = require("ascendance.core")
local music = {}
local ID = core.enum("app.EnemyDef.ID", "EM0027_00_0")
local FIXED = core.enum("app.EnemyDef.ID_Fixed", "EM0027_00_0")
local TYPE = "app.snd_user_data.SoundMusicEmDefineListData"
local PATH = "ascendance/teostra/enemy/music.user"

local API = core.api {
    battle = { "app.SoundMusicManager", "get_BattleMusic()" },
    chase = { "app.SoundMusicManager", "get_Chase()" },
    count = { "app.BattleMusicManager", "get_Count()" },
    unique = { "app.BattleMusicManager", "get_UniqueState()" },
    selected = { "app.BattleMusicManager.UniqueStateManager", "get_EmId()" },
    current = { "app.BattleMusicManager", "getEmDefine(System.Int32)" },
    id = { "app.cEnemyContext", "get_EmID()" },
}

local owner

local function groups(data)
    return data and data:get_type_definition():is_a(TYPE)
        and data:get_field("_UniqueStateGroupId") & 0xffffffff == 3094618683
        and data:get_field("_ChaseUniqueStateGroupId") & 0xffffffff == 570880593
        and data:get_field("_DeadStateGroupId") & 0xffffffff == 4012743689
end

local function definition(row)
    return row and row:get_type_definition():is_a("app.snd_user_data.SoundMusicEmDefine")
        and row:get_field("_EmId") == FIXED and row:get_field("_IsUnique") == true
        and row:get_field("_UniqueStateId") == 847421895 and row:get_field("_ChaseUniqueStateId") == 847421895
        and row:get_field("_Priority") == 1400 and row:get_field("_DeadStateId") == 845091144
        and row:get_field("_ChaseInBattleTimeLimit") == 25 and not row:get_field("_UniqueParamData")
end

local function attached(t)
    local manager = sdk.get_managed_singleton("app.SoundMusicManager")
    return manager and core.same(manager:call(API.battle), t.battle) and core.same(t.battle:call(API.count), t.count)
        and core.same(t.cumulative, t.count:get_field("_EmBattleCountList"))
        and core.same(t.entries, t.battle:get_field("_EmDefineList"))
        and core.same(t.current, t.count:get_field("_CurrentEmBattleList"))
        and core.same(t.previous, t.count:get_field("_PrevEmBattleList"))
end

-- onBattleEnd uses the previous actor and reads the row inline at 0x6e57200.
local function busy(t)
    return arrays.value(t.current, ID) or arrays.value(t.previous, ID)
        or t.battle:call(API.unique):call(API.selected) == ID
end

local function settle(t)
    if not attached(t) then
        return false
    end

    local row = arrays.entry(t.entries, ID)
    if not row and not t.holder then
        t.bound = nil
        return not busy(t)
    end

    if not t.bound then
        return false
    end

    if not core.same(row, t.row) then
        return false
    end

    if not t.holder and not busy(t) then
        t.entries:call("Set", ID, nil)

        if arrays.entry(t.entries, ID) ~= nil then
            return false
        end

        t.bound = nil
    end

    return true
end

local function array(enemy, manager, field)
    local changes = enemy.fields.owners[manager:get_address()]
    local entry = changes and changes[field]
    assert(entry and arrays.length(entry.after) == enemy.size and enemy.size > ID, field)
    return entry.after
end

local function prepare(t)
    local enemy = t.enemy
    local manager = sdk.get_managed_singleton("app.SoundMusicManager")
    local battle, chase = manager:call(API.battle), manager:call(API.chase)
    local count = battle:call(API.count)
    assert(groups(battle:get_field("_EmDefineListData")) and groups(chase:get_field("_EmDefineListData")), "music groups")
    t.battle, t.count = battle, count
    t.entries = array(enemy, battle, "_EmDefineList")
    t.current = array(enemy, count, "_CurrentEmBattleList")
    t.previous = array(enemy, count, "_PrevEmBattleList")
    t.cumulative = array(enemy, count, "_EmBattleCountList")
    assert(settle(t), "Teostra music slot occupied")
    t.data = refs.hold(sdk.create_userdata(TYPE, PATH))
    local list = t.data:get_field("_MusicEmDefineList")
    assert(groups(t.data) and list and arrays.length(list) == 1, "Teostra music data")
    t.row = arrays.entry(list, 0)
    assert(definition(t.row), "Teostra music row")
end

function music.prepare(enemy)
    if owner or not enemy or ID ~= 161 or FIXED ~= 18117 or enemy.id ~= ID or enemy.fixed ~= FIXED
        or not API.current or not API.id then
        return nil, "Teostra music unavailable"
    end

    local t = { enemy = enemy }
    local ok, reason = pcall(prepare, t)
    if not ok then
        if t.data then
            refs.drop(t.data)
        end

        return nil, reason
    end

    owner = t
    return true
end

function music.ready(enemy)
    return owner ~= nil and owner.enemy == enemy and settle(owner) and definition(owner.row)
end

function music.bind(enemy, holder)
    if not music.ready(enemy) or owner.holder or not holder or not holder:get_type_definition():is_a("app.cEnemyContextHolder") then
        return false
    end

    local context = holder:get_field("_Em")
    if not context or context:call(API.id) ~= ID or context:get_field("StoryTargetID") ~= 101 then
        return false
    end

    local t = owner
    if not t.bound then
        t.entries:call("Set", ID, t.row)
        t.bound = true

        if not core.same(t.battle:call(API.current, ID), t.row) then
            return false
        end
    end

    t.holder = holder:get_address()
    return true
end

function music.unbind(enemy, holder)
    if not owner or owner.enemy ~= enemy or not holder or owner.holder ~= holder:get_address() then
        return false
    end

    local key = owner.holder
    owner.holder = nil
    local ok, done = pcall(settle, owner)
    if not ok or not done then
        owner.holder = key
        return false
    end

    return true
end

function music.idle(enemy)
    return owner ~= nil and owner.enemy == enemy and not owner.holder and settle(owner) and not owner.bound
end

function music.cleanup(enemy)
    if not music.idle(enemy) then
        return false
    end

    refs.drop(owner.data)
    owner = nil
    return true
end

return music
