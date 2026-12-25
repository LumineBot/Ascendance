local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local prey = {}

local bindings = {
    context = { "app.cEnemyManageInfo", "get_Context()" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    id = { "app.cEnemyContext", "get_EmID()" },
    boss = { "app.cEnemyContext", "get_IsBoss()" },
    ready = { "app.cEnemyContext", "checkFlagBit(app.EnemyDef.FLAG_BIT)" },
    area = { "app.cEmModuleArea", "get_CurrentAreaNo()" },
    target = { "app.cEmModuleTarget", "getTarget(System.Boolean, app.cEmModuleTarget.TARGET_ORDER)" },
    resolve = { "app.TargetAccessKeyUtil", "getEnemyManageInfo(app.TARGET_ACCESS_KEY, System.Boolean)" },
    squad = { "app.EnemyManager", "findSquad(app.cEmModuleGroup)" },
    controller = { "app.CharacterBase", "get_BaseActionController()" },
    current = { "ace.cActionController", "get_CurrentActionID()" },
    sender = { "app.cEnemyNoticeDetectorAttribute", "get_OwnerKey()" },
    signal = { "app.cEnemyNoticeDetectorAttribute", "get_AttributeType()" },
    own = { "app.cEnemyExtendBase", "get_Context()" },
    hungry = { "app.cEmModulePredator", "isHungry()" },
    prey = { "app.cEmModulePredator", "get_Prey()" },
    preys = { "app.cEmModulePredator", "get_Preys()" },
    step = { "app.cEmModulePredator", "get_State()" },
    pairKey = { "app.cEmModuleRefEm.cRefInfo", "getPairKey(app.TARGET_ACCESS_KEY)" },
    count = { "System.Collections.Generic.List`1<app.cEmModulePredator.cPreyInfo>", "get_Count()" },
    item = { "System.Collections.Generic.List`1<app.cEmModulePredator.cPreyInfo>", "get_Item(System.Int32)" },
    held = { "app.cEmModulePredator.mcPredatorUpdater", "isConsting()" },
    list = { "System.Collections.Generic.HashSet`1<app.EnemyDef.ID>", "Add(app.EnemyDef.ID)" },
    listed = { "System.Collections.Generic.HashSet`1<app.EnemyDef.ID>", "Contains(app.EnemyDef.ID)" },
    unlist = { "System.Collections.Generic.HashSet`1<app.EnemyDef.ID>", "Remove(app.EnemyDef.ID)" },
    stage = { "app.cEmModuleArea", "get_CurrentStageNo()" },
    schedule = { "app.cEmModuleArea", "get_CurrentAreaMoveSchedule()" },
    candidates = { "System.Collections.Generic.List`1<app.mcEnemyAreaMoveCoordinator.cCandidateAreaInfo>", "get_Count()" },
    candidate = { "System.Collections.Generic.List`1<app.mcEnemyAreaMoveCoordinator.cCandidateAreaInfo>", "get_Item(System.Int32)" },
    cut = { "System.Collections.Generic.List`1<app.mcEnemyAreaMoveCoordinator.cCandidateAreaInfo>", "RemoveAt(System.Int32)" },
    left = { "System.Collections.Generic.List`1<System.Int32>", "get_Count()" },
    drop = { "System.Collections.Generic.List`1<System.Int32>", "Remove(System.Int32)" },
    state = { "app.cEmAIBasicState", "get_Context()" },
    interrupted = { "app.cEmAIStateManager", "isHigherInterruptAcceptChangeState(app.EnemyDef.INTERRUPT_ACCEPT_CHANGE_STATE, System.Boolean)" },
    flags = { "app.cEnemyContext", "get_ContinueFlag()" },
    on = { "ace.cSafeContinueFlagGroup", "on(System.UInt32)" },
    stop = { "ace.minicomponent.cMiniComponentContainer_Ordered", "deactivateComponent(System.Int32)" },
    accessed = { "app.EnemyAccessor", "get_ContextHolder()" },
    browser = { "app.cEnemyContext", "get_Browser()" },
    flagged = { "app.cEnemyBrowser", "checkContinueFlag(app.EnemyDef.CONTINUE_FLAG)" },
    gimmick = { "app.cEnemyContext", "get_GroundGimmickObject()" },
    valid = { "via.Component", "get_Valid()" },
    param = { "app.GimmickBaseApp", "get_CommonParam()" },
    climb = { "app.user_data.GimmickCommonParam", "get_CanClimbGimmick()" },
    character = { "app.cEnemyManageInfo", "get_Character()" },
    stand = { "app.CharacterBase", "get_StandState()" },
    extra = { "app.EnemyCharacter", "get_ExtraState()" },
    position = { "app.cGameContextHolder", "get_Pos()" },
    voxels = { "app.VoxelManager2", "get_VoxelDataManager()" },
    ground = { "app.VoxelDataManager", "getDataInfoEmNav(ace.voxel.cVoxelBufferBase.DATA_INFO, app.cEnemyContextHolder, via.vec3, System.Single, System.Single, System.Single, System.Func`2<ace.voxel.cVoxelBufferBase.DATA_INFO,System.Boolean>)" },
    blocked = { "app.cEmModuleObstacle", "get_HasObstacleAction()" },
    clear = { "app.cEmModuleObstacle", "clear()" },
    -- Hooked in prepare.
    setPrey = { "app.cEmModulePredator.mcAccept", "isCanSetPrey(app.TARGET_ACCESS_KEY)" },
    hunt = { "app.cEmAIStatePredator", "canHunt()" },
    search = { "app.mcEnemyAreaMoveCoordinator.cEmScheduleInfo", "findPredatorAreaID(System.Single, System.Int32, System.UInt32)" },
    relays = { "app.mcEnemyAreaMoveCoordinator", "getRelayAreaNumInfoList(System.Collections.Generic.List`1<System.Int32>, System.Int32, System.Int32, app.mcEnemyAreaMoveCoordinator.cRuntimeHomeRange.cHomeRange, app.EnemyDef.ID, System.UInt32)" },
    huntUpdate = { "app.cEmAIStatePredator", "onUpdate()" },
    huntChange = { "app.cEmAIStatePredator", "updateChangeState()" },
    moveEnter = { "app.cEmAIStateAreaMove", "onEnter()" },
    moveRestart = { "app.cEmAIStateAreaMove", "onRestart(System.Boolean, System.Boolean)" },
    moveUpdate = { "app.cEmAIStateAreaMove", "onUpdate()" },
    moveChange = { "app.cEmAIStateAreaMove", "updateChangeState()" },
    moveFinish = { "app.cEmAIStateAreaMove", "tryFinishAreaMove(app.EnemyDef.AI_STATE_ID, System.Nullable`1<app.EnemyDef.AI_TRANSITION_TIMING>)" },
}

local api = core.api(bindings)
local ready = core.enum("app.EnemyDef.FLAG_BIT", "DONE_CONTEXT_SETUP_END")
local exit = core.enum("app.EnemyDef.AI_INTERRUPT_ID", "EXIT")
local life = core.enum("app.EnemyDef.AI_STATE_ID", "AREA_MOVE_LIFE")
local combat = core.enum("app.EnemyDef.AI_STATE_ID", "AREA_MOVE_COMBAT")
local child = core.enum("app.EnemyDef.AI_STATE_ID", "AREA_MOVE_CHILD")
local first = core.enum("app.cEmModuleTarget.TARGET_ORDER", "FIRST")
local PREY_READY = core.enum("app.EnemyDef.AI_INTERRUPT_ID", "PREY_READY")
local FORCE_ONLY = core.enum("app.EnemyDef.INTERRUPT_ACCEPT_CHANGE_STATE", "ACCEPT_FORCE_ONLY")
local COMBAT = core.enum("app.EnemyDef.AI_STATE_ID", "COMBAT")
local COMBAT_EM = core.enum("app.EnemyDef.AI_STATE_ID", "COMBAT_EM")
local ENEMY = core.enum("app.TARGET_ACCESS_KEY.CATEGORY", "ENEMY")
local NOBODY = core.enum("app.TARGET_ACCESS_KEY.CATEGORY", "INVALID")
local TAKE_OUT = core.enum("app.cEmModulePredator.STATE", "TAKE_OUT")
local APPROACH = core.enum("app.cEmModulePredator.STATE", "TAKE_OUT_APPROACH")
local HOME = core.enum("app.EnemyDef.AREAMOVE_OBJECTIVE_TYPE", "PREDATOR_RETURN_HOME")
local HOMEWARD = core.enum("app.mcEnemyAreaMoveCoordinator.CALC_SCHEDULE_TYPE", "PREDATOR_RETURN_HOME")
local UNHURT = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_DAMAGE_ACTION")
local DEATHLESS = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_DIE")
local BY_DAMAGE = core.enum("app.EnemyDef.MINI_COMPONENT_CTRL_UPDATE", "COMBAT_ACCEPT_BY_DAMAGE")
local LIFE = core.enum("app.EnemyDef.AI_STATE_ID", "LIFE")
local UNSENSED = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_SENSED_FROM_OTHER")
local LIVE = core.enum("app.EnemyDef.PREY_CONDITION", "LIVE")
local DEAD = core.enum("app.EnemyDef.PREY_CONDITION", "DEAD")
local EITHER = core.enum("app.EnemyDef.PREY_CONDITION", "LIVE_DEAD")
local CHICK = core.enum("app.EnemyDef.ROLE_ID", "CHILED")
local EATEN = core.enum("app.cEmModuleEraseDie.STATE", "EATEN")
local WALL = core.enum("app.CharacterDef.STAND_STATE", "WALL")
local CEILING = core.enum("app.EnemyDef.EXTRA_STATE", "CEILING")
local COLUMN = core.enum("app.EnemyDef.EXTRA_STATE", "COLUMN")
local KEY = "app.TARGET_ACCESS_KEY"

local function named(kind, names)
    local out = {}

    for _, name in ipairs(names) do
        out[core.enum(kind, name)] = true
    end

    return out
end

local signals = named("app.EnemyDef.DETECTOR_ATTRIBUTE_TYPE", { "HUNT", "HOLD", "PREDATOR_READY" })
local corpse = named("app.EnemyDef.AI_STATE_ID", { "DIE", "REPOP" })

local states = named("app.EnemyDef.AI_STATE_ID",
    { "DIE", "LIFE", "COMBAT", "COMBAT_EM", "CAUTION", "ESCAPE", "AREA_MOVE_LIFE", "REPOP" })

local pauses = named("app.EnemyDef.AI_INTERRUPT_ID",
    { "INVALID", "PREY_READY", "DETOUR", "PETIT_CAUTION", "RETURN_CENTER", "GATHER_LEADER" })

local resolve, service, installed
local hunters = {}

-- By address of Araketa's context holder and of its area move state.
local agreed, flights = {}, {}

-- Open calls by script thread.
local searches, loose = {}, {}

local function reference(value)
    local address = value:address()
    return type(address) == "number" and sdk.to_ptr(address) or address
end

local function context(key)
    local info = resolve:call(nil, key, false)
    return info and info:call(api.context), info
end

local function target(key)
    local holder, info = context(key)
    local em = holder and holder:call(api.em)
    if em and em:call(api.ready, ready) then
        return holder, em, info
    end
end

local function moving(id)
    return id == life or id == combat or id == child
end

local function interrupt(ai, id)
    return ai:get_field("_NextAIInterruptID") == id or arrays.value(ai:get_field("_ExistInterruptResult"), id)
end

local function inArea(row)
    local em = row.holder:call(api.em)
    local squad = row.herd.manager:call(api.squad, em:get_field("Group"))
    local leader = squad and context(squad:get_field("_LeaderKey"))
    return not leader or leader:call(api.em):get_field("Area"):call(api.area) == em:get_field("Area"):call(api.area)
end

-- Em0167_00Extend.isEnableHunt at 0x7ab3f1 after the common area check.
local function canHunt(provider, row, holder)
    local ai = holder:call(api.em):get_field("AIStateManager")
    if interrupt(ai, exit) or moving(ai:get_field("_NextAIStateID")) or moving(ai:get_field("_CurrentAIStateID")) then
        return false
    end

    if provider.roosting(holder) then
        return false
    end

    if row.member.IsHuntSuccess then
        return true
    end

    if row.member.IsFinishTakeOutHunt then
        return false
    end

    local action = row.character:call(api.controller):call(api.current)
    if action:get_field("_Category") == 0 and action:get_field("_Index") == 104 then
        return false
    end

    return inArea(row)
end

-- Beta 0x1072200. The host refuses every signal (0x3ee50).
local function receives(args)
    local attribute = sdk.to_managed_object(args[3])
    return target(attribute:call(api.sender)) ~= nil and signals[attribute:call(api.signal)] == true
end

-- Beta 0xe17e10. The host flees from everything (0x4d6c0).
local function flees(args)
    local holder = sdk.to_managed_object(args[2]):call(api.own)
    local em = holder:call(api.em)
    if interrupt(em:get_field("AIStateManager"), PREY_READY) or service.busy(holder) then
        return false
    end

    local key = sdk.to_valuetype(args[3], KEY)
    if key:get_field("Category") ~= ENEMY then
        return true
    end

    local _, hunter = target(key)
    if not hunter or hunter:call(api.id) ~= service.predator then
        return true
    end

    local module = hunter:get_field("Predator")
    if module:call(api.hungry) then
        return false
    end

    local _, other = target(module:call(api.prey):call(api.pairKey, key))
    return not other or other:get_field("Basic"):get_field("UniqueIndex") ~= em:get_field("Basic"):get_field("UniqueIndex")
end

local function mine(holder)
    return holder ~= nil and holder:call(api.em):call(api.id) == service.predator
end

local function hook(key, pre, post)
    local method = assert(sdk.find_type_definition(bindings[key][1]):get_method(api[key]))

    sdk.hook(method, function(args)
        if service then
            return core.guard("Araketa " .. key, pre, args, thread.get_hook_storage())
        end
    end, post and function(value)

        return core.guard("Araketa " .. key, post, thread.get_hook_storage(), value) or value
    end)
end

local function open(scope, arg, saved, value)
    local id = sdk.to_int64(arg)
    scope[id] = value
    saved.close = function() scope[id] = nil end
end

local function close(saved)
    if saved.close then
        saved.close()
    end
end

local function climbing(em)
    local gimmick = em:call(api.gimmick)
    return gimmick ~= nil and gimmick:call(api.valid) and gimmick:call(api.param):call(api.climb)
end

-- The checks isCanSetPrey 0x1f0f30 and canHunt 0x7ef9940 share, the ground last. The base game looks 5 m down for
-- every prey, the beta 30 m for a Myenmao (0x73a866, 0x82407e).
local function within(hunter, key)
    local holder, em, info = target(key)
    if not em or em:call(api.browser):call(api.flagged, UNSENSED) or climbing(em)
        or em:get_field("Area"):call(api.area) ~= hunter:call(api.em):get_field("Area"):call(api.area) then
        return false
    end

    local character = info:call(api.character)
    if not character or not character:call(api.valid) or character:call(api.stand) == WALL then
        return false
    end

    local extra = character:call(api.extra)
    if extra == CEILING or extra == COLUMN then
        return false
    end

    local cell = ValueType.new(sdk.find_type_definition("ace.voxel.cVoxelBufferBase.DATA_INFO"))
    local filter = ValueType.new(sdk.find_type_definition("System.UInt64"))
    filter:write_qword(0, 0)

    return sdk.get_managed_singleton("app.VoxelManager2"):call(api.voxels):call(api.ground, reference(cell), hunter,
        holder:call(api.position), service.owns(holder) and 30 or 5, 5, 5, reference(filter))
end

-- What isCanSetPrey asks besides, once isEnablePredatorTarget has agreed (0x4c40060 for the prey condition).
local function catchable(hunter, key)
    local _, em = target(key)
    if not em or climbing(hunter:call(api.em)) then
        return false
    end

    local ai, erase = em:get_field("AIStateManager"), em:get_field("EraseDie")
    local now, later = ai:get_field("_CurrentAIStateID"), ai:get_field("_NextAIStateID")
    local dead = corpse[now] or corpse[later]
    local wanted = hunter:call(api.em):get_field("Predator"):get_field("PreyCondition")

    return (wanted == EITHER or wanted == (dead and DEAD or LIVE))
        and (states[now] or states[later]) and pauses[ai:get_field("_CurrentAIInterruptID")]
        and em:get_field("Basic"):get_field("RoleID") ~= CHICK and erase:get_field("_State") ~= EATEN
        and erase:get_field("_ModelRotten") < 1 and erase:get_field("_ModelCrystal") < 1
end

local function reach()
    hook("setPrey", function(args, saved)
        local key = sdk.to_valuetype(args[3], KEY)
        if service.owns((target(key))) then
            local hunter = sdk.to_managed_object(args[2]):get_field("_Accessor"):call(api.accessed)
            if mine(hunter) then
                saved.hunter, saved.key = hunter, key
                agreed[hunter:get_address()] = nil
            end
        end
    end, function(saved, value)

        local hunter = saved.hunter
        if hunter and sdk.to_int64(value) & 1 == 0 and agreed[hunter:get_address()]
            and catchable(hunter, saved.key) and within(hunter, saved.key) then
            return sdk.to_ptr(1)
        end
    end)

    hook("hunt", function(args, saved)
        local holder = sdk.to_managed_object(args[2]):call(api.state)
        saved.hunter = mine(holder) and holder
    end, function(saved, value)

        local row = saved.hunter and hunters[saved.hunter:get_address()]
        if not row then
            return
        end

        local canHunt = require("ascendance.quest.araketa.enemy.behavior").canHunt
        local found = sdk.to_int64(value) & 1 == 1
        local em = saved.hunter:call(api.em)
        local list, own = em:get_field("Predator"):call(api.preys), em:get_field("ThisKey")

        for i = 0, list:call(api.count) - 1 do
            local key = list:call(api.item, i):get_field("RefInfo"):call(api.pairKey, own)

            -- Beta 0x824107 also asks isEnableHunt for every prey.
            if not canHunt(row, (target(key))) or not (found or within(saved.hunter, key)) then
                return sdk.to_ptr(0)
            end
        end

        return sdk.to_ptr(1)
    end)
end

-- Beta 0x5c1fe68 leaves out the area Araketa is fighting in. The base game only ignores the previous target area.
local function search()
    local function fighting(id)
        return id == COMBAT or id == COMBAT_EM
    end

    -- The result pointer comes first.
    hook("search", function(args, saved)
        local holder = sdk.to_managed_object(args[3]):get_field("OwnerContext")
        if mine(holder) then
            local em = holder:call(api.em)
            local ai, area = em:get_field("AIStateManager"), em:get_field("Area")
            if fighting(ai:get_field("_NextAIStateID")) or fighting(ai:get_field("_CurrentAIStateID")) then
                open(searches, args[2], saved, area:call(api.stage) << 8 | area:call(api.area))
            end
        end
    end, close)

    hook("relays", function(args, saved)
        saved.area = searches[sdk.to_int64(args[1])]
    end, function(saved, value)

        if saved.area then
            local list = sdk.to_managed_object(value)

            for i = list:call(api.candidates) - 1, 0, -1 do
                local areas = list:call(api.candidate, i):get_field("AreaIDList")
                if areas:call(api.drop, saved.area) and areas:call(api.left) == 0 then
                    list:call(api.cut, i)
                end
            end
        end
    end)
end

local function owned(args)
    local holder = sdk.to_managed_object(args[2]):call(api.state)
    if mine(holder) then
        return holder:call(api.em)
    end
end

local function held(em)
    local updater = em:get_field("Predator"):get_field("_PredatorUpdater")
    return updater ~= nil and updater:call(api.held)
end

local function homeward(em)
    return em:get_field("Area"):call(api.schedule):get_field("_CalcType") == HOMEWARD
end

local function shield(em)
    local flags = em:call(api.flags)
    flags:call(api.on, UNHURT)
    flags:call(api.on, DEATHLESS)
end

-- The base game gives these rules to ids 1 and 23 only. The beta adds EM0167.
local function carry()
    -- Beta 0x902ac3.
    hook("huntUpdate", function(args)
        local em = owned(args)
        local step = em and em:get_field("Predator"):call(api.step)
        if (step == TAKE_OUT or step == APPROACH)
            and not em:get_field("AIStateManager"):call(api.interrupted, FORCE_ONLY, true) then
            shield(em)
        end
    end)

    -- Beta 0x823c58 never turns to another monster here.
    hook("huntChange", function(args, saved)
        local em = owned(args)
        local step = em and em:get_field("Predator"):call(api.step)
        local rival = em and em:get_field("CombatEm")
        if (step == TAKE_OUT or step == APPROACH) and rival:get_field("_IsValidRequest") then
            rival:set_field("_IsValidRequest", false)
            saved.close = function() rival:set_field("_IsValidRequest", true) end
        end
    end, close)

    -- Beta 0xe3d449 leaves the damage check off.
    for _, key in ipairs({ "moveEnter", "moveRestart" }) do
        hook(key, function(args, saved)
            saved.em = owned(args)
            flights[sdk.to_int64(args[2])] = saved.em and true
        end, function(saved)

            local em = saved.em
            if em and homeward(em) and held(em) then
                em:get_field("AIStateManager"):get_field("MiniCompUpdator_CtrlUpdate"):call(api.stop, BY_DAMAGE)
            end
        end)
    end

    local function flying(args)
        return flights[sdk.to_int64(args[2])] and owned(args)
    end

    -- Beta 0x69fad1.
    hook("moveUpdate", function(args)
        local em = flying(args)
        if em and em:get_field("Area"):call(api.schedule):get_field("_Objective") == HOME then
            shield(em)
        end
    end)

    -- Beta 0xd98467 ignores the attacker while the prey hangs, and 0xd98074 flies on without it.
    hook("moveChange", function(args, saved)
        local em = flying(args)
        if not em or not homeward(em) then
            return
        end

        if not held(em) then
            open(loose, args[1], saved, em)
            return
        end

        local hit = em:get_field("Hit")
        local attacker = hit:get_field("AttackerNow")
        if attacker:get_field("Category") ~= NOBODY then
            hit:set_field("AttackerNow", sdk.find_type_definition(KEY):get_field("INVALID"):get_data(nil))
            saved.close = function() hit:set_field("AttackerNow", attacker) end
        end
    end, close)

    -- Beta 0xd980c5 ends the flight without the prey at an obstacle only, and returns whatever the answer is.
    hook("moveFinish", function(args, saved)
        local em = loose[sdk.to_int64(args[1])]
        if not em or sdk.to_int64(args[3]) & 0xffffffff ~= COMBAT then
            return
        end

        saved.stay = true
        local obstacle = em:get_field("Obstacle")
        if not obstacle:call(api.blocked) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end

        obstacle:call(api.clear)

        -- Nullable AI_TRANSITION_TIMING, present and NOW.
        saved.now = ValueType.new(sdk.find_type_definition("System.UInt64"))
        saved.now:write_qword(0, 1)
        args[3], args[4] = sdk.to_ptr(LIFE), reference(saved.now)
    end, function(saved)

        return saved.stay and sdk.to_ptr(1)
    end)
end

-- cEmModuleHold.onInitialize 0x4fff8a0 skips every other id and leaves _Detector empty, and setCurrentPrey (0x55c26ba)
-- crashes on that. The id must be in before Araketa is created. The beta's list has both monsters (0x114d59b).
local function holding(key, id)
    return sdk.find_type_definition("app.EnemyDef"):get_field("UseHoldEmHashSet"):get_data(nil):call(api[key], id)
end

local function finish()
    if service and service.listed then
        core.guard("Araketa hold list", holding, "unlist", service.predator)
    end

    service, hunters = nil, {}
end

function prey.prepare()
    if not (ready and exit and life and combat and child and first) then
        return nil, "Araketa target states unavailable"
    end

    for name in pairs(bindings) do
        if not api[name] then
            return nil, "Araketa target binding " .. name
        end
    end

    resolve = sdk.find_type_definition(bindings.resolve[1]):get_method(api.resolve)

    if not installed then
        installed = true
        reach()
        search()
        carry()
        re.on_script_reset(finish)
    end

    return resolve ~= nil
end

function prey.myenmao(provider)
    if not provider then
        return nil
    end

    assert(type(provider.id) == "number" and type(provider.predator) == "number")
    assert(provider.owns and provider.roosting and provider.busy and provider.close)

    local function matches(holder)
        return holder:call(api.em):call(api.id) == provider.id
    end

    local function owns(holder)
        return holder ~= nil and matches(holder) and provider.owns(holder) == true
    end

    finish()

    service = {
        matches = matches,
        owns = owns,
        takeout = function(key) return owns(target(key)) end,
        canHunt = function(row, holder)
            local hunter = row.holder:get_address()
            local ready = row.holder:call(api.em):get_field("Hold"):get_field("_Detector") ~= nil
            hunters[hunter] = row
            agreed[hunter] = ready and owns(holder) and canHunt(provider, row, holder)
            return agreed[hunter]
        end,
        predator = provider.predator,
        busy = provider.busy,
        listed = holding("list", provider.predator),
    }

    assert(holding("listed", provider.predator), "Araketa hold list")

    local own, shut = service, provider.close

    -- Eyrie asks for each of its birds.
    provider.receive = function(args)
        if service == own then
            return receives(args)
        end
    end

    provider.flee = function(args)
        if service == own then
            return flees(args)
        end
    end

    provider.close = function()
        shut()

        if service == own then
            finish()
        end
    end

    return own
end

function prey.check(row, arg)
    local em = row.holder:call(api.em)
    local holder, other = target(em:get_field("Target"):call(api.target, true, first))
    if not other then
        return false
    end

    if arg._EditCategory == 10 then
        return other:call(api.boss)
    end

    assert(arg._EditCategory == 1 and arg.Enemy._EditArg == 18959)
    local species = row.services.myenmao
    return species ~= nil and species.owns(holder)
end

return prey
