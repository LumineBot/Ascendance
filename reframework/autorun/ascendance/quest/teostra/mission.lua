local refs = require("ascendance.enemy.refs")
local arrays = require("ascendance.enemy.arrays")
local packs = require("ascendance.quest.common.messages")
local core = require("ascendance.core")
local mission = {}
local root = "ascendance/teostra/mission810001/"

mission.assets = {
    data = root .. "_quest/enemydata.user",
    quest = root .. "_quest/enemyquestdata.user",
    count = root .. "_quest/enemycountdata.user",
}

local METHODS = {
    resource = { "via.ResourceHolder", "get_ResourcePath()" },
    prefab = { "via.Prefab", "get_Path()" },
    exists = { "via.gui.message", "isExistGuid(System.Guid)" },
    named = { "via.gui.message", "getGuidByName(System.String)" },
    external = { "via.gui.message", "isExistName(System.String)" },
    targets = { "app.user_data.QuestData", "getTargetEmIDs()" },
    boss = { "app.user_data.QuestData.cClearCondition", "get_IsBoss()" },
    layout = { "app.MissionManager", "getBossZakoLayoutData(app.MissionIDList.ID)" },
    create = { "app.MissionManager", "getQuestDataFromMissionId(app.MissionIDList.ID)" },
    current = { "app.MissionManager", "get_ActiveQuestData()" },
    director = { "app.MissionManager", "get_QuestDirector()" },
    accepted = { "app.cQuestDirector", "get_QuestData()" },
    live_layout = { "app.cQuestDirector", "getActiveQuestBossZakoLayoutData()" },
    placement = { "app.cQuestDirector", "getActiveQuestMainTargetDataList()" },
    flow = { "app.cQuestDirector", "get_Param()" },
    condition = { "app.cQuestFlowParam", "get_QuestTargetType()" },
    species = { "app.cQuestFlowParam.cTargetEnemyInfo", "get_EmID()" },
    role = { "app.cQuestFlowParam.cTargetEnemyInfo", "get_RoleID()" },
    legendary = { "app.cQuestFlowParam.cTargetEnemyInfo", "get_LegendaryID()" },
    is_target = { "app.user_data.QuestData", "isQuestTarget(app.cEnemyContext)" },
    context_id = { "app.cEnemyContext", "get_EmID()" },
    active_ids = { "app.cActiveQuestData", "getTargetEmId()" },
    active_type = { "app.cActiveQuestData", "getQuestTarget()" },
    lives = { "app.cActiveQuestData", "getQuestLife()" },
    is_boss = { "app.cActiveQuestData", "isTargetBoss()" },
    rush = { "app.cActiveQuestData", "isBossRush()" },
    areas = { "app.cActiveQuestData", "getTargetEmSetAreaNo()" },
    level = { "app.cActiveQuestData", "getQuestLv()" },
}

local API = core.api(METHODS)
local SLOT = core.enum("app.MissionIDList.ID", "MISSION_5_29")
local FIXED = core.enum("app.MissionIDList.ID_Fixed", "MISSION_5_29")
local INVALID = core.enum("app.MissionIDList.ID_Fixed", "INVALID")
local NO_EVENT = core.enum("app.net.LimitedEventID.ID_Fixed", "NONE")
local ENEMY = core.enum("app.EnemyDef.ID", "EM0027_00_0")
local ENEMY_FIXED = core.enum("app.EnemyDef.ID_Fixed", "EM0027_00_0")
local AREA = core.enum("app.FieldDef.STAGE_Fixed", "ST103")
local FALLOW = core.enum("app.EnvironmentType.ENVIRONMENT_Fixed", "RUIN")
local KILL = core.enum("app.QuestDef.QUEST_TYPE_Fixed", "KILL")
local TARGET = core.enum("app.QuestDef.QUEST_TARGET_Fixed", "EM_BOSS_KILL")
local LIVE_TARGET = core.enum("app.QuestDef.QUEST_TARGET", "EM_BOSS_KILL")
local NORMAL = core.enum("app.EnemyDef.ROLE_ID", "NORMAL")
local NONE = core.enum("app.EnemyDef.LEGENDARY_ID", "NONE")
local SUPPLY = core.enum("app.SupplyItemDef.ID_Fixed", "INVALID")
local EMPTY = "00000000-0000-0000-0000-000000000000"
local SUBBOSS = "507341d8-01a4-4136-a8f6-50bdf89e088c"
local RATE = "4937f962-fe53-47f3-84cd-5970eaa381c3"
local ROUTE = "5b8a8063-cb89-4010-9ef3-6576f2fd1c1c"
local MARKER = "f4892ebc-7dfd-4e6c-a1e3-523687932fff"
mission.level = 15
local OBJECTIVES = "app.user_data.ObjectiveListData"

local ROW = {
    objective = "app.user_data.ObjectiveListData.cObjectiveData",
    environment = "app.StoryUtil.EnvironmentDataParts",
    set = "app.user_data.MissionData.EmSetDataListParts",
    entry = "app.user_data.MissionData.EmSetDataParts",
    placement = "app.user_data.EnemyLayoutDataBossZako.cMainTarget",
    target = "app.user_data.QuestData.cClearCondition.cTargetInfo",
}

local current, waiting

local function guid(value)
    local words = {}

    for i = 0, 3 do
        words[i + 1] = value:read_dword(i * 4) & 0xffffffff
    end

    local tail = string.pack("<I4I4", words[3], words[4])

    return string.format("%08x-%04x-%04x-%04x-%012x", words[1], words[2] & 0xffff, words[2] >> 16,
        string.unpack(">I2", tail), (string.unpack(">I6", tail, 3)))
end

local function single(values, expected)
    assert(values and arrays.length(values) == 1, "expected one entry")

    if type(expected) == "function" then
        return expected(values, 0)
    end

    local row = assert(arrays.entry(values, 0), "empty entry")
    assert(row:get_type_definition():is_a(expected), expected)

    return row
end

local function zero(values)
    return not values or arrays.length(values) == 0
end

local function path_is(actual, relative)
    if type(actual) ~= "string" then
        return false
    end

    local path = actual:lower():gsub("\\", "/"):gsub("^natives/stm/", ""):gsub("%.%d+$", "")
    return path == root .. relative
end

local function retain(s, object)
    assert(object, "private asset missing")
    s.refs[#s.refs + 1] = refs.hold(object)
    return object
end

local function resource(s, kind, relative)
    local raw = retain(s, sdk.create_resource(kind, root .. relative))
    local holder = retain(s, raw:create_holder(kind .. "Holder"))
    assert(path_is(holder:call(API.resource), relative), relative)
    return holder
end

local function release(s)
    assert(packs.cleanup(s))

    for i = #s.refs, 1, -1 do
        refs.drop(s.refs[i])
        s.refs[i] = nil
    end
end

local function preload(s)
    local active, reason = packs.prepare(s, root)
    assert(active ~= nil, reason)

    if not active then
        return false, reason or "Waiting for Teostra messages"
    end

    if not s.message then
        s.message = resource(s, "via.gui.MessageResource", "mission810001_mr.msg")
        s.rank = resource(s, "via.uvsequence.UVSequenceResource", "ui/rank.uvs")
        resource(s, "via.render.TextureResource", "ui/rank.tex")
    end

    return true
end

function mission.cancel()
    if waiting then
        release(waiting)
        waiting = nil
    end

    return true
end

local messageNames = {
    "Mission810001_MR_100", "Mission810001_MR_101", "Mission810001_MR_102",
    "Mission810001_MR_122", "Mission810001_MR_132",
    "EnemyText_MR_NAME_EM0027_00_0", "EnemyText_MR_JP_NAME_EM0027_00_0", "EnemyText_MR_EXP_EM0027_00_0",
    "Gimmick_MR_NAME_m129", "Gimmick_MR_EXP_m129", "Gimmick_MR_NAME_m130",
    "Gimmick_MR_EXP_m130", "Gimmick_MR_NAME_m131", "Gimmick_MR_EXP_m131",
    "RefGeneral_MR_0000_011",
}

local function loaded(s)
    local active, reason = preload(s)
    if not active then
        return false, reason
    end

    local td = assert(sdk.find_type_definition("via.gui.message"))
    local named = assert(td:get_method(assert(API.named)))
    local exists = assert(td:get_method(assert(API.exists)))
    local available = assert(td:get_method(assert(API.external)))

    -- Message registration can finish after the resource holder is created.
    for _, name in ipairs(messageNames) do
        if not available:call(nil, name) then
            return false, "Waiting for message name\n" .. name
        end

        local id = assert(named:call(nil, name), name)

        if name == "RefGeneral_MR_0000_011" then
            assert(guid(id) == MARKER, "wrong rank label")
        end

        if not exists:call(nil, id) then
            return false, "Waiting for message ID\n" .. name .. "\n" .. guid(id)
        end
    end

    return true
end

function mission.prepared()
    if current then
        return nil, "Teostra mission in use"
    end

    waiting = waiting or { refs = {} }
    local ok, ready, pending = pcall(loaded, waiting)
    if not ok then
        mission.cancel()
        return nil, ready
    end

    waiting.ready = ready
    return ready, pending
end

local function assets(s)
    assert(preload(s))

    resource(s, "via.PrefabResource", "ms810001.pfb")
    resource(s, "via.PrefabResource", "objective00/ms810001_ob00.pfb")
    resource(s, "via.behaviortree.FSMv2TreeResource", "_fsm/ms810001_restorefsm.fsmv2")
    resource(s, "via.behaviortree.FSMv2TreeResource", "objective00/_fsm/ms810001_ob00_fsm00.fsmv2")
    resource(s, "via.behaviortree.FSMv2TreeResource", "objective00/_fsm/ms810001_ob00_restorefsm.fsmv2")
    resource(s, "via.physics.ColliderSetResource", "objective00/_zone/ms810001_ob00_col.cset")
    s.objectives = retain(s, sdk.create_userdata(OBJECTIVES, root .. "ms810001_obdata.user"))
    local objective = single(s.objectives:get_field("_DataList"), ROW.objective)
    assert(objective:get_field("_ObjectiveID") == 0 and zero(objective:get_field("_PreClearObjectiveIDList"))
        and zero(objective:get_field("_SkipConditionObjectiveIDList")) and zero(objective:get_field("_EventListData"))
        and zero(objective:get_field("_ManualEventListData")) and zero(objective:get_field("_RewindStoryFlagList")),
        "unexpected objective")

    assert(path_is(objective:get_field("_ObjectivePrefab"):call(API.prefab), "objective00/ms810001_ob00.pfb"),
        "unexpected objective prefab")
end

local function messages(s, quest)
    local td = sdk.find_type_definition("via.gui.message")
    local exists = td:get_method(API.exists)
    local named = td:get_method(API.named)
    local texts = quest:get_field("_QuestMsg")

    for key, suffix in pairs({ _TitleMsg = "100", _ClientNameMsg = "101", _DetailMsg = "102" }) do
        local id = texts:get_field(key)
        assert(exists:call(nil, id) and guid(named:call(nil, "Mission810001_MR_" .. suffix)) == guid(id), key)
    end

    assert(td:get_method(API.external):call(nil, "Mission_Quest4100"), "quest client")
    s.marker = named:call(nil, "RefGeneral_MR_0000_011")
    assert(guid(s.marker) == MARKER and exists:call(nil, s.marker), "rank label")
end

local function placement(s, data)
    assert(data:get_field("_QuestUseIndex") == 0 and data:get_field("_IsSetWorldTimeQuest") == true
        and data:get_field("_WorldTimeHourQuest") == 8 and data:get_field("_WorldTimeMinuteQuest") == 0
        and data:get_field("_IsFixWorldTimeQuest") == false, "quest layout or start time")

    for _, key in ipairs({ "_QuestEnvironmentData", "_SetEnvironmentDataList" }) do
        local env = single(data:get_field(key), ROW.environment)
        assert(env:get_field("_StageType"):get_field("_Value") == AREA
            and env:get_field("_EnvType"):get_field("_Value") == FALLOW
            and env:get_field("_IsFixEnv") == true and env:get_field("_IsTransitionEnv") == false, key)
    end

    local set = single(data:get_field("_EnemySetDataList"), ROW.set)
    local entry = single(set:get_field("_EmSetDataList"), ROW.entry)
    local layout = entry:get_field("_EmSet_BossZako")
    assert(entry:get_field("_Stage"):get_field("_Value") == AREA and layout, "Oilwell Basin placement")
    local target = single(layout:get_field("_MainTargetDataList"), ROW.placement)
    assert(target:get_field("_EmID") == ENEMY_FIXED and target:get_field("_StoryTargetID") == 101
        and target:get_field("_SetAreaNo") == 8 and target:get_field("_RoleID") == NORMAL
        and target:get_field("_LegendaryID") == NONE, "Teostra placement")
    assert(target:get_field("_FixedSize") == 100 and target:get_field("_IsUseRandomSize") == false, "Teostra size")

    assert(guid(target:get_field("_DifficultyRankId"):get_field("Value")) == RATE
        and guid(target:get_field("_RouteID"):get_field("_Value")) == ROUTE, "Teostra route or difficulty")

    assert(guid(layout:get_field("_SubBossLayoutID"):get_field("_ID")) == SUBBOSS
        and guid(layout:get_field("_ZakoLayoutID"):get_field("_ID")) == EMPTY
        and guid(layout:get_field("_AnimalLayoutID"):get_field("_ID")) == EMPTY, "unexpected additional layout")
    s.layout, s.target = layout, target
end

local function objective(data, quest)
    assert(quest:get_field("_QuestType") == KILL and quest:get_field("_TimeLimit") == 30
        and quest:get_field("_QuestLife") == 3 and quest:get_field("_QuestLv") == mission.level
        and quest:get_field("_BattleBGM") == 0 and quest:get_field("_ClearBGM") == 0
        and quest:get_field("_Stage"):get_field("_Value") == AREA and zero(quest:get_field("_SubBossInfoArray")), "hunt conditions")

    assert(quest:get_field("_SupplyID"):get_field("_Value") == SUPPLY
        and quest:get_field("_IsSettingSupply") == true, "supply settings")
    local order = quest:get_field("_OrderCondition")
    assert(order:get_field("_OrderMR") == 0 and order:get_field("_OrderHR") == 1
        and order:get_field("_MaxPlayerNum") == 4 and order:get_field("_PremiseMission"):get_field("_Value") == INVALID,
        "order conditions")
    local clear = quest:get_field("_ClearCondition")
    local target = single(clear:get_field("_TargetInfoArray"), ROW.target)

    assert(clear:call(API.boss) and clear:get_field("_TargetType") == TARGET
        and target:get_field("_EmTargetID") == 101 and target:get_field("_TargetValue") == 1
        and target:get_field("_TargetIDValue") == ENEMY_FIXED and single(quest:call(API.targets), arrays.enum) == ENEMY,
        "slay one Teostra")

    assert(data:get_field("_QuestStartObjectiveID") == 0 and data:get_field("_QuestEndObjectiveID") == 0
        and single(data:get_field("_ClearMissionObjectiveList"), arrays.value) == 0, "mission objective")

    assert(data:get_field("_WhileClearObjectiveMissionID"):get_field("_Value") == INVALID
        and data:get_field("_WhileClearObjectiveID") == -1 and data:get_field("_OpenFlagLimitedEvent") == NO_EVENT
        and data:get_field("_OpenFlagHunterRank") == -1 and data:get_field("_IsSetStageExMissionQuestClear") == false
        and zero(data:get_field("_StoryFlagIDList")) and zero(data:get_field("_OpenFlagMissionList"))
        and zero(data:get_field("_ClearMissionIDList")), "unexpected mission progression")

    assert(quest:get_field("_RemMoney") == 0 and quest:get_field("_HRPoint") == 0 and quest:get_field("_AddPoint") == 0
        and data:get_field("_HunterRankPoint") == 0 and zero(data:get_field("_SubMissionRewardDataList")), "quest rewards")
end

local function dependencies(s)
    local spec, enemy = s.spec, s.enemy
    return spec.enemy_catalog.owns(enemy) and enemy.id == ENEMY and enemy.fixed == ENEMY_FIXED
        and enemy.blocks_record == spec.rewards.blocks_record and spec.size.owns(enemy)
        and spec.labels.ready(enemy) and spec.presentation.owns(enemy) and spec.ready(s) == true
end

local function validate(s, data, quest)
    assert(data:get_type_definition():is_a("app.user_data.MissionData") and core.same(data:get_field("_QuestData"), quest)
        and path_is(data:get_field("_MissionPrefab"):call(API.prefab), "ms810001.pfb"), "mission identity")
    placement(s, data)
    objective(data, quest)
    messages(s, quest)
    assert(dependencies(s), "Teostra dependencies unavailable")
    return true
end

function mission.matches(s, active)
    return s ~= nil and current == s and s.ticket ~= nil and active ~= nil and s.spec.catalog.matches(s.ticket, active)
end

function mission.busy(s)
    if not s or current ~= s or not s.ticket then
        return false
    end

    if s.spec.catalog.busy(s.ticket) then
        return true
    end

    s.admitted = nil
    return false
end

function mission.ready(s)
    if s and s.admitted then
        mission.busy(s)
    end

    return s ~= nil and current == s and s.open and not s.closing and s.rewards == s.ticket
        and s.spec.catalog.ticket_ready(s.ticket) == true and dependencies(s) and s.spec.catalog.registered(s.ticket)
end

local function visible(s)
    local manager = sdk.get_managed_singleton("app.MissionManager")
    if not manager or not manager:call(API.director) then
        return false
    end

    -- OrderHost failure changes the current quest's join limit at 0x7f5d83b.
    local active = manager:call(API.current)
    if active then
        return s.admitted == active:get_address() and s.spec.catalog.claimed(s.ticket) and mission.matches(s, active)
    end

    return (not s.spec.visible or s.spec.visible(s)) and mission.ready(s)
end

local function roster(s, active)
    local manager = sdk.get_managed_singleton("app.MissionManager")
    return mission.matches(s, active) and active:call(API.level) == mission.level
        and active:call(API.active_type) == LIVE_TARGET and active:call(API.lives) == 3
        and active:call(API.is_boss) == true and active:call(API.rush) == false
        and core.same(manager:call(API.layout, SLOT), s.layout)
        and single(active:call(API.active_ids), arrays.enum) == ENEMY and single(active:call(API.areas), arrays.value) == 8
end

local function admit(s, ticket, active, arg)
    if s.ticket == ticket and s.spec.catalog.claimed(ticket) and mission.ready(s)
        and arg ~= nil and arg:get_type_definition():is_a("app.cQuestAcceptArg")
        and arg:get_field("IsJoinRescue") == false
        and roster(s, active) and s.spec.admit(s, active, arg) == true then
        s.admitted = active:get_address()
        return true
    end

    return false
end

local function reject(s, ticket, active)
    if s.ticket == ticket and active and (not s.admitted or active:get_address() == s.admitted) then
        s.admitted = nil
        return s.spec.reject ~= nil and s.spec.reject(s, active) == true
    end

    return false
end

-- cQuestDirector.acceptQuest keeps the admitted instance after setup (base 0x603a698, 0x603a6c1).
function mission.active(s)
    if not (s and current == s and s.open and s.ticket and s.admitted and s.spec.catalog.claimed(s.ticket)) then
        return false
    end

    local manager = sdk.get_managed_singleton("app.MissionManager")
    local director = manager and manager:call(API.director)
    local active = director and manager:call(API.current)
    if not active or active:get_address() ~= s.admitted or not core.same(director:call(API.accepted), active)
        or not mission.matches(s, active) or not core.same(director:call(API.live_layout), s.layout) then
        return false
    end

    local placements = director:call(API.placement)
    local flow = director:call(API.flow)
    if not (flow and flow:get_field("IsSetup") == true and flow:call(API.condition) == LIVE_TARGET
        and placements and arrays.length(placements) == 1
        and core.same(arrays.entry(placements, 0), s.target)) then
        return false
    end

    local targets = flow:get_field("TargetEmInfos")
    if not targets or arrays.length(targets) ~= 1 then
        return false
    end

    local target = arrays.entry(targets, 0)
    local counters = flow:get_field("TargetEmCounters")
    local keys = flow:get_field("TargetEmAccessKeys")
    return target ~= nil and target:call(API.species) == ENEMY and target:call(API.role) == NORMAL
        and target:call(API.legendary) == NONE and counters ~= nil and arrays.length(counters) == 1
        and arrays.entry(counters, 0) ~= nil and keys ~= nil and arrays.length(keys) == 1
end

function mission.target(s, context)
    return context ~= nil and mission.active(s) and context:get_type_definition():is_a("app.cEnemyContext")
        and context:get_field("StoryTargetID") == 101
        and s.ticket.quest:call(API.is_target, context) == true
end

-- onSetupContext assigns both IDs before the story save lookup (0x590137e, 0x5901502, 0x5901ea6).
local function prebind(s, ticket, holder)
    if current ~= s or not ticket or s.ticket ~= ticket or not holder
        or not holder:get_type_definition():is_a("app.cEnemyContextHolder") then
        return false
    end

    local context = holder:get_field("_Em")
    return context ~= nil and context:call(API.context_id) == ENEMY and context:get_field("StoryTargetID") == 101
end

local function start(s)
    local spec = s.spec

    for key in pairs(METHODS) do
        assert(API[key], key)
    end

    assert(SLOT == 731 and FIXED == 11670 and ENEMY == 161 and ENEMY_FIXED == 18117, "unexpected enum layout")

    assert(type(spec.admit) == "function" and type(spec.idle) == "function" and type(spec.ready) == "function",
        "missing quest controls")
    assert(spec.enemy_catalog.owns(s.enemy) and s.enemy.id == ENEMY and s.enemy.fixed == ENEMY_FIXED, "enemy ownership")
    assert(type(spec.rewards.blocks_record) == "function" and s.enemy.blocks_record == nil, "enemy record owner in use")
    s.record = spec.rewards.blocks_record
    s.enemy.blocks_record = s.record
    assert(spec.lookup.install() and spec.labels.install() and spec.supplies.install() and spec.loot.install(), "quest hooks")
    assets(s)
    assert(spec.lookup.prepare(s.enemy, s.enemy.rows), "enemy lookups")
    s.lookup = true
    local ok, why = spec.size.prepare(s.enemy, root .. "_quest/emcommonsize.user")
    assert(ok, why or "enemy size")
    s.size = true
    ok, why = spec.labels.prepare(s.enemy, s.enemy.rows, 47)
    assert(ok, why or "enemy labels")
    s.labels = true
    ok, why = spec.presentation.prepare(s.enemy, root .. "ui/")
    assert(ok, why or "enemy images")
    s.images = true

    s.matches = function(active)
        return current == s and s.open == true and spec.catalog.display(s.ticket, active)
    end

    assert(spec.supplies.prepare(s.definition, function(active)
        return s.ticket ~= nil and spec.catalog.accepted(s.ticket, active) and mission.matches(s, active)
    end), "private supplies")

    s.supplies = true

    assert(spec.loot.prepare(s.definition, function()
        return s.ticket ~= nil and spec.catalog.claimed(s.ticket)
    end), "enemy loot")

    s.loot = true
    ok, why = spec.badge.prepare(s.matches, mission.level)
    assert(ok, why or "quest list badge")
    s.badge = true

    local ticket, reason, pending = spec.catalog.register({
        id = SLOT,
        fixed = FIXED,
        resident = root .. "missionresident.user",
        visible = function() return visible(s) end,
        validate = function(data, quest) return validate(s, data, quest) end,
        admit = function(...) return admit(s, ...) end,
        retry = function(ticket)
            return current == s and s.open and not s.closing and ticket == s.ticket and s.admitted ~= nil
                and spec.catalog.claimed(ticket) and (not spec.visible or spec.visible(s)) and spec.ready(s) == true
        end,
        reject = function(...) return reject(s, ...) end,
    })

    s.ticket = ticket or pending
    assert(ticket, reason)
    ok, why = spec.rewards.prepare(ticket, function(owner, holder) return prebind(s, owner, holder) end)
    assert(ok, why or "quest reward policy")
    s.rewards = ticket

    ok, why = spec.rank.prepare(ticket, {
        level = mission.level,
        nativeLevel = ticket.quest:get_field("_QuestLv"),
        results = spec.results,
        marker = s.marker,
        texture = s.rank,
    })

    assert(ok, why or "quest rank")
    s.rank_owner = ticket
    local manager = sdk.get_managed_singleton("app.MissionManager")
    assert(roster(s, manager:call(API.create, SLOT)), "private roster unavailable")
    assert(dependencies(s) and spec.catalog.registered(ticket), "private quest unavailable")
    s.open = true
end

local function close(s)
    local spec = s.spec
    s.closing = true

    if s.ticket then
        local manager = sdk.get_managed_singleton("app.MissionManager")
        local active = manager and manager:call(API.director) and manager:call(API.current)
        assert(not mission.matches(s, active), "private quest still active")
        assert(not spec.catalog.claimed(s.ticket), "private quest runtime still claimed")
        assert(not s.open or spec.idle(s) == true, "private quest still in use")

        if s.rewards then
            assert(spec.rewards.can_cleanup(s.rewards))
        end

        assert(spec.catalog.unregister(s.ticket))
        s.admitted = nil
        s.ticket = nil
    end

    if s.rank_owner then
        assert(spec.rank.cleanup(s.rank_owner))
        s.rank_owner = nil
    end

    if s.rewards then
        assert(spec.rewards.cleanup(s.rewards))
        s.rewards = nil
    end

    if s.record and s.enemy.blocks_record == s.record then
        s.enemy.blocks_record = nil
        s.record = nil
    end

    if s.badge then
        spec.badge.cleanup(s.matches)
        s.badge = nil
    end

    if s.loot then
        spec.loot.cleanup(s.definition)
        s.loot = nil
    end

    if s.supplies then
        spec.supplies.cleanup(s.definition)
        s.supplies = nil
    end

    if s.images then
        assert(spec.presentation.cleanup(s.enemy), "enemy image owner changed")
        s.images = nil
    end

    if s.labels then
        spec.labels.cleanup(s.enemy)
        s.labels = nil
    end

    if s.size then
        assert(spec.size.cleanup(s.enemy), "enemy size owner changed")
        s.size = nil
    end

    if s.lookup then
        spec.lookup.cleanup(s.enemy)
        s.lookup = nil
    end

    release(s)
    current = nil
    return true
end

function mission.cleanup(s)
    if not s or s ~= current then
        return false, "unknown private mission"
    end

    return pcall(close, s)
end

function mission.prepare(spec)
    if current or not spec or waiting and not waiting.ready then
        return nil, "private mission unavailable"
    end

    local s = waiting or { refs = {} }
    s.spec, s.enemy = spec, spec.enemy
    s.definition = { enemy = ENEMY, path = root .. "_quest/supplyitemdata.user", count = 14 }
    current, waiting = s, nil
    local ok, reason = pcall(start, s)
    if not ok then
        local closed, problem = mission.cleanup(s)
        if not closed then
            return nil, problem, s
        end

        return nil, reason
    end

    return s
end

return mission
