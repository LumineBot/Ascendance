local core = require("ascendance.core")
local refs = require("ascendance.eyrie.refs")
local herd = {}

local API = core.api {
    actor = { "app.cEnemyExtendBase", "get_Character()" },
    holder = { "app.cEnemyExtendBase", "get_Context()" },
    enemy = { "app.cEnemyContextHolder", "get_Em()" },
    species = { "app.cEnemyContext", "get_EmID()" },
    role = { "app.cEnemyContext", "get_RoleID()" },
    continue = { "app.cEnemyContext", "onContinueFlag(app.EnemyDef.CONTINUE_FLAG)" },
    stage = { "app.cEmModuleArea", "get_CurrentStageNo()" },
    area = { "app.cEmModuleArea", "get_CurrentAreaNo()" },
    ai = { "app.cEmAIStateManager", "get_CurrentAIStateID()" },
    next_ai = { "app.cEmAIStateManager", "get_NextAIStateID()" },
    enabled = { "app.cEmModuleBase", "get_Enable()" },
    clear = { "app.cEmModuleEscape.cEnemyEscapeCaseData", "clearData()" },
    owner = { "app.mcEmModuleUpdaterBase", "get_Context()" },
    squad = { "app.EnemyManager", "findSquad(app.cEmModuleGroup)" },
    leader = { "app.cEnemySquadManageInfo", "get_Leader()" },
    member = { "app.cEnemyManageInfo", "get_Context()" },
    changed = { "app.cEmModuleCombatEm.mcUpdater", "evChangeSquad(app.cEmModuleGroup.cChangeSquadArg)" },
    obstacle = { "app.user_data.EmParamActionDictionary", "getActionID(app.EnemyDef.OBSTACLE_TYPE, app.cEnemyContext, app.cEnemyExtendBase)" },
    work = { "app.cEnemyBTableCommandWork", "get_Context()" },
    center = { "app.btable.EmCommonCommand.cSetDest", "onExecute_GroupCenter(app.cEnemyBTableCommandWork)" },
    unique = { "app.cEm1161_00Extend", "get_ContextUnique()" },
    detect = { "app.cEm1161_00Extend", "isReceiveDetector(app.cEnemyNoticeDetectorAttribute)" },
    kind = { "app.cEnemyNoticeDetectorAttribute", "get_AttributeType()" },
    delta = { "via.Component", "get_DeltaTime()" },
    timed_out = { "ace.cTimer", "get_IsTimeOut()" },
    running = { "ace.cTimer", "get_Enabled()" },
    run = { "ace.cTimer", "set_Enabled(System.Boolean)" },
    tick = { "ace.cTimer", "update(System.Single)" },
    collected = { "app.cEmModuleCollect", "get_IsCollected()" },
    set_collected = { "app.cEmModuleCollect", "set_IsCollected(System.Boolean)" },
    collect = { "app.cEmModuleCollect", "enableCollect()" },
    uncollect = { "app.cEmModuleCollect", "disableCollect()" },
    repop = { "app.cEmModuleRepop", "repop(app.cEnemyContextHolder)" },
    condition = { "app.EnemyCharacter", "setModelCondition(app.EnemyDef.MCD_RESOURCE_ID, System.Guid, System.Boolean)" },
    area_move = { "app.EnemyUtil.SetDest_AreaMove", "set(app.cEnemyContextHolder)" },
    idle = { "app.cEnemyExtendBase", "get_IdleActionNo()" },
    request = { "app.EnemyCharacter", "requestActionCore(ace.ACTION_ID, System.Int32, System.Boolean)" },
    stroll = { "app.btable.EmCommonCommand.cSetDest", "onExecute_Stroll(app.cEnemyBTableCommandWork, app.btable.EmCommonCommand.cSetDestStrollArg)" },
}

local EM1161 = core.enum("app.EnemyDef.ID", "EM1161_00_0")
local HOST = core.enum("app.FieldDef.STAGE", "ST405")
local BOSS = core.enum("app.EnemyDef.ROLE_ID", "BOSS")
local CAUTION = core.enum("app.EnemyDef.AI_STATE_ID", "CAUTION")
local TOGETHER = core.enum("app.cEmModuleGroup.SEPARATION_TYPE", "NONE")
local APART = core.enum("app.cEmModuleGroup.SEPARATION_TYPE", "COMBAT_EM")
local NO_ESCAPE = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_ESCAPE_ACCEPT")

local MONSTER = core.enum("app.EnemyDef.AI_STATE_ID", "COMBAT_EM")
local FEEL_FIGHT = core.enum("app.EnemyDef.FEEL_ACTION", "COMBAT_EM")
local FEEL_CAUTION = core.enum("app.EnemyDef.FEEL_ACTION", "CAUTION")
local FEEL_ESCAPE = core.enum("app.EnemyDef.FEEL_ACTION", "ESCAPE")
local ENEMY = core.enum("app.TARGET_ACCESS_KEY.CATEGORY", "ENEMY")
local COMMON = core.enum("app.EnemyDef.MCD_RESOURCE_ID", "COMMON")

local FIGHTS = {
    [core.enum("app.EnemyDef.AI_STATE_ID", "COMBAT")] = true,
    [MONSTER] = true,
}

local MOVES = {
    [core.enum("app.EnemyDef.AI_STATE_ID", "AREA_MOVE_LIFE")] = true,
    [core.enum("app.EnemyDef.AI_STATE_ID", "AREA_MOVE_COMBAT")] = true,
}

-- The answers of isReceiveDetector 0xf90740 that depend on isCombat.
local DETECTORS = {
    [core.enum("app.EnemyDef.DETECTOR_ATTRIBUTE_TYPE", "ESCAPE")] = true,
    [core.enum("app.EnemyDef.DETECTOR_ATTRIBUTE_TYPE", "COMBAT")] = true,
    [core.enum("app.EnemyDef.DETECTOR_ATTRIBUTE_TYPE", "DIE")] = true,
    [core.enum("app.EnemyDef.DETECTOR_ATTRIBUTE_TYPE", "UNIQUE")] = true,
    [core.enum("app.EnemyDef.DETECTOR_ATTRIBUTE_TYPE", "COMBAT_EM_RECRUIT")] = true,
}

-- checkCombatEmSeparateIfNeeded 0x5e353a0.
local AREAS = { [2] = true, [5] = true }

-- EM1161's own dictionary has no action for the WALL steps. The beta gives them those of the L steps.
local STEPS = {
    [core.enum("app.EnemyDef.OBSTACLE_TYPE", "STEP_UP_WALL")] = core.enum("app.EnemyDef.OBSTACLE_TYPE", "STEP_UP_L"),
    [core.enum("app.EnemyDef.OBSTACLE_TYPE", "STEP_DOWN_WALL")] = core.enum("app.EnemyDef.OBSTACLE_TYPE", "STEP_DOWN_L"),
}

-- ace.cTimer._Param._IsTimeOut.
local TIMED_OUT = 0x1e

local INT = sdk.find_type_definition("System.Int32")
local KEY = sdk.find_type_definition("app.TARGET_ACCESS_KEY")
local states, reborn, arrived, state = {}, {}, {}, { refs = {} }

local function resident(enemy)
    local area = enemy and enemy:get_field("Area")
    return area and area:call(API.stage) == HOST and enemy:call(API.species) == EM1161
end

-- onRepop 0x602d7d0. The base game's collection module makes the whole pack collectable again.
local function respawn(owner, enemy)
    local collect = enemy:get_field("Collect")

    if enemy:call(API.role) ~= BOSS then
        collect:call(API.uncollect)
        return
    end

    local look = sdk.find_type_definition("app.modelCondition.EmMCDCommon"):get_field("Boss"):get_data(nil)
    owner:call(API.actor):call(API.condition, COMMON, look, false)
    collect:call(API.collect)
end

-- onEnterAIState 0xeef660, onExitAIState 0x136dfe0.
function herd.update(owner)
    local holder = owner:call(API.holder)
    local enemy = holder and holder:call(API.enemy)
    if not resident(enemy) then
        return
    end

    local key, now = holder:get_address(), enemy:get_field("AIStateManager"):call(API.ai)
    local before = states[key]
    states[key] = now

    if reborn[key] then
        reborn[key] = nil
        respawn(owner, enemy)
    end

    -- AREA_MOVE table 0xdd8ed0: cSysIdle when there is nowhere left to go.
    if arrived[key] then
        arrived[key] = nil

        if MOVES[now] then
            owner:call(API.actor):call(API.request, owner:call(API.idle), -1, false)
        end
    end

    local group = enemy:get_field("Group")
    if now == before or enemy:call(API.role) ~= BOSS or not group:call(API.enabled) then
        return
    end

    if FIGHTS[before] then
        group:set_field("_ForceSeparationType", TOGETHER)
    end

    if FIGHTS[now] and AREAS[enemy:get_field("Area"):call(API.area)] and group:get_field("_ForceSeparationType") == TOGETHER then
        group:set_field("_ForceSeparationType", APART)
        enemy:get_field("Escape"):get_field("_RequestCauseData"):call(API.clear)
        enemy:call(API.continue, NO_ESCAPE)
    end
end

-- isContinueCombatEmSeparateGroup 0x602d8a0. Without it the pack stops fighting when the boss leaves the squad.
local function separated(updater)
    local holder = updater:call(API.owner)
    local enemy = holder and holder:call(API.enemy)
    if not resident(enemy) or not enemy:get_field("Group"):call(API.enabled) then
        return
    end

    local squad = sdk.get_managed_singleton("app.EnemyManager"):call(API.squad, enemy:get_field("Group"))
    local leader = squad and squad:call(API.leader)
    local boss = leader and leader:call(API.member):call(API.enemy)
    if not boss or boss:call(API.role) ~= BOSS then
        return
    end

    local group = boss:get_field("Group")
    return group:call(API.enabled) and group:get_field("_ForceSeparationType") ~= TOGETHER
end

-- CAUTION table 0x5edad90, arguments 5 to 10. A leader without the boss role would walk to itself.
local function wander(work)
    local holder = work:call(API.work)
    local enemy = holder and holder:call(API.enemy)
    if not resident(enemy) or enemy:get_field("AIStateManager"):call(API.ai) ~= CAUTION
        or enemy:call(API.role) == BOSS or not enemy:get_field("Group"):get_field("IsLeader") then
        return
    end

    if not state.stroll then
        local arg = refs.hold(state, sdk.create_instance("app.btable.EmCommonCommand.cSetDestStrollArg"))
        local option = sdk.create_instance("ace.btable.cEditFieldEnum`1<app.btable.EmCommonCommand.cSetDestStrollArg.OPTION_TYPE>")
        local member = sdk.create_instance("ace.btable.cEditFieldEnum`1<app.btable.EmCommonCommand.cSetDestDesireArg.MEMBER_TARGET_TYPE>")
        arg:set_field("_EditOptionType", refs.hold(state, option))
        arg:set_field("_MemberPointType", refs.hold(state, member))
        state.command = refs.hold(state, sdk.create_instance("app.btable.EmCommonCommand.cSetDest"))
        state.stroll = arg
    end

    return state.command:call(API.stroll, work, state.stroll) and 1 or 0
end

-- isCombat 0x5e5a6d0. The base game's boss leaves a fight with a monster after 60 seconds or once it was collected from.
local function fighting(owner)
    local holder = owner:call(API.holder)
    local enemy = holder and holder:call(API.enemy)
    if not resident(enemy) or enemy:call(API.role) ~= BOSS then
        return
    end

    local ai = enemy:get_field("AIStateManager")
    return (ai:call(API.ai) == MONSTER or ai:call(API.next_ai) == MONSTER) and enemy or nil
end

-- doUpdateEnd reads both reasons to leave inline, so they are hidden while it runs.
function herd.before(owner)
    local enemy = fighting(owner)
    if not enemy then
        return
    end

    local collect, timer = enemy:get_field("Collect"), owner:call(API.unique):get_field("_Timer")
    local kept = { owner = owner, timer = timer, collect = collect:call(API.collected) and collect }

    if timer then
        kept.running, kept.over = timer:call(API.running), timer:call(API.timed_out)
        timer:call(API.run, false)
        timer:write_byte(TIMED_OUT, 0)
    end

    if kept.collect then
        collect:call(API.set_collected, false)
    end

    return kept
end

function herd.after(kept)
    if kept.collect then
        kept.collect:call(API.set_collected, true)
    end

    local timer = kept.timer
    if timer then
        timer:write_byte(TIMED_OUT, kept.over and 1 or 0)
        timer:call(API.run, kept.running)

        if not kept.over then
            timer:call(API.tick, kept.owner:call(API.actor):call(API.delta) / 60)
        end
    end
end

local function misjudged(owner, attribute)
    local enemy = fighting(owner)
    if not enemy or not DETECTORS[attribute:call(API.kind)] then
        return
    end

    local timer = owner:call(API.unique):get_field("_Timer")
    return enemy:get_field("Collect"):call(API.collected) or timer and timer:call(API.timed_out)
end

local function pointer(arg)
    return sdk.to_ptr(sdk.to_int64(arg) & 0x7fffffffffffffff)
end

-- onConvertFeelAction 0xef4b50.
function herd.stand(args)
    local action = pointer(args[4])
    if sdk.get_native_field(action, INT, "m_value") ~= FEEL_ESCAPE or not fighting(sdk.to_managed_object(args[2])) then
        return
    end

    local monster = sdk.get_native_field(pointer(args[3]), KEY, "Category") == ENEMY
    sdk.set_native_field(action, INT, "m_value", monster and FEEL_FIGHT or FEEL_CAUTION)
    return true
end

local function mark(list, holder)
    if resident(holder and holder:call(API.enemy)) then
        list[holder:get_address()] = true
    end
end

function herd.reset()
    states, reborn, arrived = {}, {}, {}
    refs.release(state)
    state = { refs = {} }
end

function herd.install(active)
    sdk.hook(sdk.find_type_definition("app.cEmModuleCombatEm.mcUpdater"):get_method(API.changed), function(args)
        if active() and core.guard("Pack fight", separated, sdk.to_managed_object(args[2])) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    sdk.hook(sdk.find_type_definition("app.cEm1161_00Extend"):get_method(API.detect), function(args)
        if active() then
            thread.get_hook_storage().wrong = core.guard("Pack notice", misjudged, sdk.to_managed_object(args[2]), sdk.to_managed_object(args[3]))
        end
    end, function(ret)

        if thread.get_hook_storage().wrong then
            return sdk.to_ptr(1 - (sdk.to_int64(ret) & 1))
        end

        return ret
    end)

    sdk.hook(sdk.find_type_definition("app.cEmModuleRepop"):get_method(API.repop), function(args)
        if active() then
            core.guard("Pack repop", mark, reborn, sdk.to_managed_object(args[3]))
        end
    end)

    sdk.hook(sdk.find_type_definition("app.EnemyUtil.SetDest_AreaMove"):get_method(API.area_move), function(args)
        thread.get_hook_storage().holder = active() and args[2]
    end, function(ret)

        local holder = thread.get_hook_storage().holder
        if holder and sdk.to_int64(ret) & 1 == 0 then
            core.guard("Pack arrival", mark, arrived, sdk.to_managed_object(holder))
        end

        return ret
    end)

    -- 0x824ede0 returns the action through args[1], so the type is in args[4] and the monster in args[5].
    sdk.hook(sdk.find_type_definition("app.user_data.EmParamActionDictionary"):get_method(API.obstacle), function(args)
        local step = active() and STEPS[sdk.to_int64(args[4]) & 0xffffffff]
        if step and core.guard("Pack wall", resident, sdk.to_managed_object(args[5])) then
            args[4] = sdk.to_ptr(step)
        end
    end)

    -- 0x7627950 is reached by a tail jump without the command in args[2].
    sdk.hook(sdk.find_type_definition("app.btable.EmCommonCommand.cSetDest"):get_method(API.center), function(args)
        local result = active() and core.guard("Pack alarm", wander, sdk.to_managed_object(args[3]))
        if result then
            thread.get_hook_storage().result = result
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(ret)

        local result = thread.get_hook_storage().result
        if result then
            return sdk.to_ptr(result)
        end

        return ret
    end)
end

return herd
