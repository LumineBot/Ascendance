local core = require("ascendance.core")
local identity = require("ascendance.enemy.identity")
local refs = require("ascendance.enemy.refs")
local arrays = require("ascendance.enemy.arrays")
local catalog = require("ascendance.quest.common.catalog")
local badge = require("ascendance.quest.common.badge")
local results = require("ascendance.quest.common.results")
local rewards = require("ascendance.quest.common.rewards")
local plains = require("ascendance.quest.araketa.mission.definition")
local text = require("ascendance.quest.araketa.mission.text")
local mission = {}

local bindings = {
    path = { "via.ResourceHolder", "get_ResourcePath()" },
    prefab = { "via.Prefab", "get_Path()" },
    condition = { "app.user_data.QuestData", "get_ClearCondition()" },
    boss = { "app.user_data.QuestData.cClearCondition", "get_IsBoss()" },
    ids = { "app.user_data.QuestData", "getTargetEmIDs()" },
    extra = { "app.user_data.QuestData.cSubBossInfo", "get_EmID()" },
    layout = { "app.MissionManager", "getBossZakoLayoutData(app.MissionIDList.ID)" },
    create = { "app.MissionManager", "getQuestDataFromMissionId(app.MissionIDList.ID)" },
    director = { "app.MissionManager", "get_QuestDirector()" },
    selected = { "app.MissionManager", "get_ActiveQuestData()" },
    active = { "app.cQuestDirector", "get_QuestData()" },
    live_layout = { "app.cQuestDirector", "getActiveQuestBossZakoLayoutData()" },
    placements = { "app.cQuestDirector", "getActiveQuestMainTargetDataList()" },
    target_ids = { "app.cActiveQuestData", "getTargetEmId()" },
    target_areas = { "app.cActiveQuestData", "getTargetEmSetAreaNo()" },
    target_type = { "app.cActiveQuestData", "getQuestTarget()" },
    lives = { "app.cActiveQuestData", "getQuestLife()" },
    is_boss = { "app.cActiveQuestData", "isTargetBoss()" },
    rush = { "app.cActiveQuestData", "isBossRush()" },
    level = { "app.cActiveQuestData", "getQuestLv()" },
}

local API = core.api(bindings)
local hunt = core.enum("app.QuestDef.QUEST_TYPE_Fixed", "HUNTING")
local objective = core.enum("app.QuestDef.QUEST_TARGET_Fixed", "EM_BOSS_HUNTING")
local goal = core.enum("app.QuestDef.QUEST_TARGET", "EM_BOSS_HUNTING")
local normal = core.enum("app.EnemyDef.ROLE_ID", "NORMAL")
local boss = core.enum("app.EnemyDef.ROLE_ID", "BOSS")
local none = core.enum("app.EnemyDef.LEGENDARY_ID", "NONE")
local spider = core.enum("app.EnemyDef.ID", "EM0070_00_0")
local difficulty = "668ec1ba-9598-4267-94df-5328a3196970"

local types = {
    objective = "app.user_data.ObjectiveListData.cObjectiveData",
    group = "app.user_data.MissionData.EmSetDataListParts",
    entry = "app.user_data.MissionData.EmSetDataParts",
    placement = "app.user_data.EnemyLayoutDataBossZako.cMainTarget",
    target = "app.user_data.QuestData.cClearCondition.cTargetInfo",
}

local current

local function guid(value)
    local a, b = value:read_dword(0) & 0xffffffff, value:read_dword(4) & 0xffffffff
    local tail = string.pack("<I4I4", value:read_dword(8) & 0xffffffff, value:read_dword(12) & 0xffffffff)

    return string.format("%08x-%04x-%04x-%04x-%012x", a, b & 0xffff, b >> 16,
        string.unpack(">I2", tail), (string.unpack(">I6", tail, 3)))
end

local function single(values, expected)
    local value = values and arrays.length(values) == 1 and arrays.entry(values, 0)
    assert(value and value:get_type_definition():is_a(expected), expected)
    return value
end

local function scalar(values, read)
    return values and arrays.length(values) == 1 and read(values, 0)
end

local function path_is(path, relative)
    return path and path:lower():gsub("\\", "/"):gsub("^natives/stm/", ""):gsub("%.%d+$", "") == plains.root .. relative
end

local function retain(s, value)
    assert(value, "missing quest resource")
    s.refs[#s.refs + 1] = refs.hold(value)
    return value
end

local function assets(s)
    local function load(kind, relative)
        local resource = retain(s, sdk.create_resource(kind, plains.root .. relative))
        local holder = retain(s, resource:create_holder(kind .. "Holder"))
        assert(path_is(holder:call(API.path), relative), relative)
    end

    load("via.PrefabResource", "ms810000.pfb")
    load("via.PrefabResource", "objective00/ms810000_ob00.pfb")
    load("via.behaviortree.FSMv2TreeResource", "_fsm/ms810000_restorefsm.fsmv2")
    load("via.behaviortree.FSMv2TreeResource", "objective00/_fsm/ms810000_ob00_fsm00.fsmv2")
    load("via.behaviortree.FSMv2TreeResource", "objective00/_fsm/ms810000_ob00_restorefsm.fsmv2")
    load("via.physics.ColliderSetResource", "objective00/_zone/ms810000_ob00_col.cset")
    local data = retain(s, sdk.create_userdata("app.user_data.ObjectiveListData", plains.root .. "ms810000_obdata.user"))
    assert(data:get_type_definition():is_a("app.user_data.ObjectiveListData"))
    local row = single(data:get_field("_DataList"), types.objective)
    assert(row:get_field("_ObjectiveID") == 0 and path_is(row:get_field("_ObjectivePrefab"):call(API.prefab),
        "objective00/ms810000_ob00.pfb"), "mission objective unavailable")

    for _, key in ipairs({ "_PreClearObjectiveIDList", "_SkipConditionObjectiveIDList", "_EventListData", "_ManualEventListData", "_RewindStoryFlagList" }) do
        local entries = row:get_field(key)
        assert(not entries or arrays.length(entries) == 0, key)
    end
end

local function placement(s, data, quest)
    local group = single(data:get_field("_EnemySetDataList"), types.group)
    local entry = single(group:get_field("_EmSetDataList"), types.entry)
    local layout = entry:get_field("_EmSet_BossZako")
    assert(data:get_field("_QuestUseIndex") == 0 and layout and layout:get_type_definition():is_a("app.user_data.EnemyLayoutDataBossZako")
        and entry:get_field("_Stage"):get_field("_Value") == quest:get_field("_Stage"):get_field("_Value"), "quest layout")
    local row = single(layout:get_field("_MainTargetDataList"), types.placement)
    assert(row:get_field("_EmID") == s.enemy.fixed and row:get_field("_StoryTargetID") == 101
        and row:get_field("_GroupID") == 0 and row:get_field("_RoleID") == boss and row:get_field("_LegendaryID") == none
        and row:get_field("_SetAreaNo") == plains.area and row:get_field("_FixedSize") == 122
        and row:get_field("_IsUseRandomSize") == false, "alpha placement")

    assert(guid(layout:get_field("_SubBossLayoutID"):get_field("_ID")) == plains.subboss
        and guid(row:get_field("_RouteID"):get_field("_Value")) == plains.route
        and guid(row:get_field("_DifficultyRankId"):get_field("Value")) == difficulty, "Field layout or difficulty")
    local subs = quest:get_field("_SubBossInfoArray")

    for i = 0, 2 do
        local sub = arrays.entry(subs, i)
        assert(sub:get_field("_EmTargetID") == i and sub:get_field("_RoleID") == normal
            and sub:get_field("_LegendaryID") == none and sub:call(API.extra) == (i < 2 and s.enemy.id or spider),
            "subboss placement")
    end

    s.layout, s.placement = layout, row
end

local function validate(s, data, quest)
    assert(data:get_type_definition():is_a("app.user_data.MissionData") and quest:get_type_definition():is_a("app.user_data.QuestData"))
    assert(plains.validate(data, quest))
    assert(text.validate(s.enemy, quest))

    assert(path_is(data:get_field("_MissionPrefab"):call(API.prefab), "ms810000.pfb")
        and data:get_field("_QuestStartObjectiveID") == 0 and data:get_field("_QuestEndObjectiveID") == 0
        and scalar(data:get_field("_ClearMissionObjectiveList"), arrays.value) == 0, "mission content")

    assert(arrays.length(data:get_field("_StoryFlagIDList")) == 0 and arrays.length(data:get_field("_OpenFlagMissionList")) == 0
        and arrays.length(data:get_field("_ClearMissionIDList")) == 0 and data:get_field("_WhileClearObjectiveID") == -1
        and data:get_field("_WhileClearObjectiveMissionID"):get_field("_Value") == 0
        and data:get_field("_IsSetStageExMissionQuestClear") == false, "unexpected mission progression")

    assert(data:get_field("_IsSetWorldTimeQuest") and data:get_field("_WorldTimeHourQuest") == 8
        and data:get_field("_WorldTimeMinuteQuest") == 0 and data:get_field("_IsFixWorldTimeQuest") == false, "quest start time")
    local order = quest:get_field("_OrderCondition")
    assert(order:get_field("_OrderHR") == 1 and order:get_field("_MaxPlayerNum") == 4
        and order:get_field("_PremiseMission"):get_field("_Value") == 0, "quest conditions")

    assert(quest:get_field("_QuestType") == hunt and quest:get_field("_QuestLv") == plains.level
        and quest:get_field("_TimeLimit") == 30 and quest:get_field("_QuestLife") == 3, "hunt conditions")
    local clear = quest:call(API.condition)
    local target = single(clear:get_field("_TargetInfoArray"), types.target)

    assert(clear:call(API.boss) and clear:get_field("_TargetType") == objective
        and target:get_field("_EmTargetID") == 101 and target:get_field("_RoleID") == boss
        and target:get_field("_LegendaryID") == none and target:get_field("_TargetValue") == 1
        and scalar(quest:call(API.ids), arrays.enum) == s.enemy.id, "hunt one Alpha Araketa")
    placement(s, data, quest)
    return true
end

function mission.matches(s, active)
    return s ~= nil and s == current and s.open == true and catalog.accepted(s.ticket, active) and catalog.matches(s.ticket, active)
end

function mission.playing(s, active, full, manager)
    return s ~= nil and s == current and s.open == true and catalog.playing(s.ticket, active, full, manager)
end

function mission.busy(s)
    return s ~= nil and s == current and s.ticket ~= nil and catalog.busy(s.ticket)
end

function mission.can_release(s)
    return s ~= nil and s == current and catalog.can_release(s.ticket)
        and (s.ticket.visit == true or core.guard("Araketa quest teardown", s.spec.idle, s) == true
        and (not s.rewards or rewards.can_cleanup(s.rewards)))
end

function mission.release(s)
    if not mission.can_release(s) then
        return false, "Araketa quest still in use"
    end

    return catalog.release(s.ticket)
end

function mission.ready(s)
    return s ~= nil and s == current and s.open == true and text.ready(s.enemy)
        and catalog.registered(s.ticket) and s.spec.ready(s) == true
end

function mission.visible(s)
    if not mission.ready(s) then
        return false
    end

    local manager = sdk.get_managed_singleton("app.MissionManager")
    local director = manager and manager:call(API.director)
    if not director then
        return false
    end

    local active = manager:call(API.selected)
    local selected = director:call(API.active)
    return not active and not selected or core.same(active, selected) and catalog.accepted(s.ticket, active)
end

local function roster(s, active)
    local manager = sdk.get_managed_singleton("app.MissionManager")
    return catalog.matches(s.ticket, active) and plains.conditions(active) and active:call(API.level) == plains.level and active:call(API.lives) == 3
        and active:call(API.target_type) == goal and active:call(API.is_boss) == true and active:call(API.rush) == false
        and core.same(manager:call(API.layout, s.ticket.id), s.layout)
        and scalar(active:call(API.target_ids), arrays.enum) == s.enemy.id
        and scalar(active:call(API.target_areas), arrays.value) == plains.area
end

local function layout(s)
    if not s or s ~= current or not s.open then
        return false
    end

    local manager = sdk.get_managed_singleton("app.MissionManager")
    local director = manager and manager:call(API.director)
    local active = director and director:call(API.active)
    if not mission.matches(s, active) or not core.same(director:call(API.live_layout), s.layout) then
        return false
    end

    local placements = director:call(API.placements)
    if placements and arrays.length(placements) == 1 and core.same(arrays.entry(placements, 0), s.placement) then
        return director
    end
end

function mission.layout(s)
    return not not layout(s)
end

local function start(s)
    for key in pairs(bindings) do
        assert(API[key], "missing quest binding " .. key)
    end

    local spec = s.spec
    assert(s.enemy and s.enemy.fixed == identity.fixed and text.ready(s.enemy), "Araketa messages unavailable")

    for _, key in ipairs({ "ready", "admit", "reject", "idle" }) do
        assert(type(spec[key]) == "function", "missing mission callback " .. key)
    end

    assets(s)
    s.matches = function(active) return mission.matches(s, active) end
    assert(spec.supplies.install() and spec.supplies.prepare(plains.supplies, s.matches), "private supplies unavailable")
    s.supplies = true
    s.badge = function(active) return s.open == true and catalog.display(s.ticket, active) end
    assert(badge.prepare(s.badge))

    local ticket, reason, pending = catalog.register({
        id = plains.id,
        fixed = plains.fixed,
        resident = plains.resident,
        visible = function() return mission.visible(s) end,
        retry = function(owner) return owner == s.ticket and s == current and s.open and spec.ready(s) == true end,
        validate = function(data, quest) return validate(s, data, quest) end,
        admit = function(owner, active, arg)
            return owner == s.ticket and mission.ready(s) and roster(s, active)
                and text.validate(s.enemy, owner.quest) and spec.admit(s, active, arg) == true
        end,
        reject = function(owner, active)
            if owner == s.ticket then
                return spec.reject(s, active)
            end
        end,
    })

    s.ticket = ticket or pending
    assert(ticket, reason)
    assert(rewards.prepare(ticket, spec.prebind))
    s.rewards = ticket
    local level = ticket.quest:get_field("_QuestLv")

    assert(spec.rank.prepare(ticket, {
        level = level,
        nativeLevel = level,
        results = results,
        initial = badge.initial,
        sequence = 0,
        pattern = 0,
        texture = badge.atlas(),
    }))

    s.presentation = ticket
    local manager = sdk.get_managed_singleton("app.MissionManager")
    assert(roster(s, manager:call(API.create, ticket.id)), "private roster unavailable")
    s.open = true
end

local function close(s)
    if s.ticket then
        assert(not s.open or (not mission.busy(s) and s.spec.idle(s) == true), "quest assets still in use")

        if s.rewards then
            assert(rewards.can_cleanup(s.rewards))
        end

        assert(catalog.unregister(s.ticket))
        s.ticket = nil
    end

    s.open = false

    if s.presentation then
        assert(s.spec.rank.cleanup(s.presentation))
        s.presentation = nil
    end

    if s.rewards then
        assert(rewards.cleanup(s.rewards))
        s.rewards = nil
    end

    if s.badge then
        badge.cleanup(s.badge)
        s.badge = nil
    end

    if s.supplies then
        s.spec.supplies.cleanup(plains.supplies)
        s.supplies = nil
    end

    for i = #s.refs, 1, -1 do
        refs.drop(s.refs[i])
        s.refs[i] = nil
    end

    current = nil
    return true
end

function mission.cleanup(s)
    if s and current == s then
        return pcall(close, s)
    end

    return false, "unknown Araketa mission"
end

function mission.prepare(spec)
    if current or not spec then
        return nil, "Araketa mission unavailable"
    end

    local s = { spec = spec, enemy = spec.enemy, refs = {} }
    current = s
    local ok, reason = pcall(start, s)
    if not ok then
        local closed, problem = mission.cleanup(s)
        if not closed then
            return nil, tostring(reason) .. " (" .. tostring(problem) .. ")", s
        end

        return nil, reason
    end

    return s
end

return mission
