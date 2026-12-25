local core = require("ascendance.core")
local identity = require("ascendance.enemy.identity")
local groups = require("ascendance.quest.araketa.enemy.corps")
local arrays = require("ascendance.enemy.arrays")
local refs = require("ascendance.enemy.refs")
local probe = require("ascendance.enemy.probe")
local flight = require("ascendance.quest.araketa.enemy.flight")
local herd = {}
local spare, active = {}, {}
local installed
local schedules = {}

local common = {
    create = { "app.cEnemySquadManageInfo", "createExtend(app.EnemyDef.ID)" },
    leader = { "app.cEnemySquadManageInfo", "get_Leader()" },
    count = { "app.cEnemySquadManageInfo", "get_MemberCount()" },
    members = { "app.cEnemySquadManageInfo", "get_MemberArray()" },
    request = { "app.cEnemySquadManageInfo", "requestUpdateLeader()" },
    unique = { "app.cEnemySquadManageInfo", "get_UniqueIndex()" },
    ctor = { "app.cEnemyGroupExtendBase", ".ctor()" },
    awake = { "app.cEnemyGroupExtendBase", "awake()" },
    setup = { "app.cEnemyGroupExtendBase", "setup(app.cEnemySquadManageInfo)" },
    assigned = { "app.cEnemyGroupExtendBase", "get_SquadUniqueIndex()" },
    lead = { "app.cEnemyCorpsManageInfo", "get_LeadSquad()" },
    squad = { "app.EnemyManager", "findSquad(app.cEmModuleGroup)" },
    corps = { "app.EnemyManager", "findCorps(app.cEmModuleGroup)" },
    resolve = { "app.TargetAccessKeyUtil", "getEnemyManageInfo(app.TARGET_ACCESS_KEY, System.Boolean)" },
    leads = { "app.EnemyUtil", "isLeadLeader(app.cEnemyContextHolder)" },
    character = { "app.cEnemyManageInfo", "get_Character()" },
    extend = { "app.cEnemyManageInfo", "get_Extend()" },
    base = { "app.cEnemyExtendHolder", "get_Base()" },
    valid = { "app.cEnemyManageInfo", "get_CharacterValid()" },
    live = { "app.EnemyCharacter", "get_ValidGameObject()" },
    context = { "app.cEnemyManageInfo", "get_Context()" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    id = { "app.cEnemyContext", "get_EmID()" },
    role = { "app.cEnemyContext", "get_RoleID()" },
    inside = { "via.collision", "intersect(via.OBB, via.vec3)" },
    fieldManager = { "app.EnemyManager", "get_FieldInfoManager()" },
    movePos = { "app.cEnemyFieldInfoManager", "getAreaMovePos(System.Int32, System.Int32)" },
    getActor = { "app.TargetAccessKeyUtil", "getCharacter(app.TARGET_ACCESS_KEY)" },
    lost = { "app.cEmModuleCombat", "isStateTarget(app.TARGET_ACCESS_KEY, app.EnemyDef.AI_TARGET_STATE)" },
    targetPoint = { "app.cEmModuleTarget", "getTargetPoint(app.EnemyDef.TARGET_POINT_CATEGORY, System.Boolean, app.cEmModuleTarget.TARGET_ORDER)" },
    forward = { "via.Transform", "get_AxisZ()" },
    wallNear = { "app.VoxelDataManager", "getWallInfoNearVector(app.VoxelDataManager.WALL_INFO, ace.voxel.cVoxelBufferBase.DATA_INFO, via.vec3)" },
    nearY = { "ace.voxel.VoxelDataManagerCore`3<app.user_data.AppVoxelData,app.user_data.AppVoxelData.VOXEL_DATA,app.VOXEL_DATA_RW>",
        "getDataInfoNearY(ace.voxel.cVoxelBufferBase.DATA_INFO, via.vec3, System.Int32, System.Func`2<ace.voxel.cVoxelBufferBase.DATA_INFO,System.Boolean>)" },
    gameObject = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    world = { "via.Transform", "get_Position()" },
    rot = { "via.Transform", "get_Rotation()" },
    axisZ = { "app.cGameContextHolder", "get_AxisZ()" },
    moveTarget = { "app.cEmModuleArea", "get_CurrentTargetPos()" },
    areaNumbers = { "app.EnemyManager", "getHitAreaNoArray(via.vec3)" },
    query = { "ace.RaycastManager`1<app.RAY_CAST_TYPE>", "createAppQueryInfo(System.Int32)" },
    option = { "ace.RaycastManagerBase.cQueryInfo", "enableOption(ace.RaycastManagerBase.cQueryInfo.OPTION)" },
    cast = { "ace.RaycastManagerBase",
        "castRayImmediate(ace.RaycastManagerBase.cQueryInfo, via.vec3, via.vec3, System.Action`1<via.physics.CastRayResult>)" },
    contacts = { "via.physics.CastRayResult", "get_NumContactPoints()" },
    contact = { "via.physics.CastRayResult", "getContactPoint(System.UInt32)" },
    voxels = { "app.VoxelManager2", "get_VoxelDataManager()" },
    down = { "ace.voxel.VoxelDataManagerCore`3<app.user_data.AppVoxelData,app.user_data.AppVoxelData.VOXEL_DATA,app.VOXEL_DATA_RW>",
        "getDataInfoRayY(ace.voxel.cVoxelBufferBase.DATA_INFO, via.vec3, System.Int32, System.Func`2<ace.voxel.cVoxelBufferBase.DATA_INFO,System.Boolean>)" },
    voxel = { "app.VoxelDataManager", "getGroundAttr(ace.voxel.cVoxelBufferBase.DATA_INFO)" },
    dynamic = { "app.VoxelDataManager", "checkRWAttr(ace.voxel.cVoxelBufferBase.DATA_INFO, app.VOXEL_DATA_RW.RW_ATTR)" },
    wall = { "app.VoxelDataManager", "getWallInfoNearest(app.VoxelDataManager.WALL_INFO, ace.voxel.cVoxelBufferBase.DATA_INFO)" },
    ceiling = { "app.VoxelDataManager", "getCeilingDist(ace.voxel.cVoxelBufferBase.DATA_INFO)" },
    destinationPos = { "app.cCharacterActionDestination", "get_Position()" },
    register = { "app.cEmModuleDetector", "register(System.String, via.vec3, app.cEnemyNoticeDetectorAttribute)" },
    friendAttribute = { "app.cEnemyNoticeFriendCallDetectorAttribute",
        ".ctor(app.cEnemyContextHolder, app.TARGET_ACCESS_KEY[], app.cEnemyNoticeFriendCallDetectorAttribute.TYPE, app.EnemyDef.ID, System.Single, System.Int32)" },
    legend = { "app.cEnemyContext", "get_LegendaryID()" },
    hasDamage = { "app.cEmModuleHit", "get_HasDamageAction()" },
    damageInterrupt = { "app.cEmAIStateManager", "isExistInterrupt(app.EnemyDef.AI_INTERRUPT_ID, System.Boolean)" },
    targetPos = { "app.cEmModuleTarget", "getTargetPosition(System.Int32, System.Boolean)" },
    rotation = { "app.cGameContextHolder", "get_Rot()" },
    arc = { "via.quaternion", "makeRotationArc(via.vec3, via.vec3)" },
    rotate = { "via.vector", "transform(via.vec3, via.Quaternion)" },
    current = { "app.cEmAIStateManager", "get_CurrentAIStateID()" },
    interrupted = { "app.cEmAIStateManager", "get_CurrentAIInterruptID()" },
    anyInterrupt = { "app.cEmAIStateManager", "isAnyInterrupt(System.Boolean)" },
    master = { "app.cEnemyContextHolder", "get_IsMaster()" },
    ready = { "app.cEnemyContext", "checkFlagBit(app.EnemyDef.FLAG_BIT)" },
    flag = { "app.cEnemyContext", "onContinueFlag(app.EnemyDef.CONTINUE_FLAG)" },
    owner = { "app.cEnemyNoticeDetectorAttribute", "get_OwnerKey()" },
    attribute = { "app.cEnemyNoticeDetectorAttribute", "get_AttributeType()" },
    corpsId = { "app.cEmModuleGroup", "get_CorpsIndex()" },
    areaStage = { "app.cEmModuleArea", "get_CurrentStageNo()" },
    startArea = { "app.cEmModuleArea", "get_CurrentAreaID()" },
    previousArea = { "app.cEmModuleArea", "get_PrevTargetAreaID()" },
    forceEnd = { "app.cEmModuleArea", "forceEndCurrentSchedule(app.cEnemyContextHolder, System.Boolean, System.Boolean)" },
    activeRoute = { "app.EnemyManager", "getAreaMoveScheduleCurrent(app.cEnemyContextHolder, System.Boolean)" },
    sameCategory = { "app.EnemyManager", "recalcAreaMoveScheduleSameCategory(app.cEnemyContextHolder, System.Boolean, System.Boolean, System.Boolean)" },
    disabledAreas = { "app.EnemyUtil", "getStoryDisableAreaNoBit(app.FieldDef.STAGE)" },
    env = { "app.cEmModuleArea", "getAreaMoveEnvTypeApplyOffsetSec(app.FieldDef.STAGE, app.mcEnemyAreaMoveCoordinator.cObjectiveManager)" },
    startScheduled = { "app.mcEnemyAreaMoveCoordinator", "checkUseScheduledAreaAsStartArea(app.cEnemyContextHolder, app.mcEnemyAreaMoveCoordinator.CALC_SCHEDULE_TYPE)" },
    homeCount = { "app.mcEnemyAreaMoveCoordinator.cRuntimeHomeRange.cHomeRange", "getHomeRangeCount(System.Int32)" },
    makeRoute = { "app.mcEnemyAreaMoveCoordinator", "makeAreaMoveRoute(app.mcEnemyAreaMoveCoordinator.cScheduleCalcArg, app.cEnemyContextHolder, app.mcEnemyAreaMoveCoordinator.cSchedule)" },
    buildArg = { "app.mcEnemyAreaMoveCoordinator.cScheduleCalcArg", ".ctor()" },
    setStart = { "app.mcEnemyAreaMoveCoordinator.cScheduleCalcArg", "set_StartAreaID(System.Int32)" },
    setTarget = { "app.mcEnemyAreaMoveCoordinator.cScheduleCalcArg", "set_TargetAreaID(System.Int32)" },
    ignore = { "app.mcEnemyAreaMoveCoordinator.cScheduleCalcArg", "addIgnoreAreaID(System.Int32)" },
    detached = { "app.mcEnemyAreaMoveCoordinator.cEmScheduleInfo", "requestRecalcScheduleDetached(app.mcEnemyAreaMoveCoordinator.CALC_SCHEDULE_TYPE, System.Boolean, app.EnemyDef.AREAMOVE_OBJECTIVE_TYPE, System.Boolean, System.Boolean, System.Boolean, System.Boolean)" },
    eligible = { "app.mcEnemyAreaMoveCoordinator.cEmScheduleInfo", "isEnableRecalc(app.mcEnemyAreaMoveCoordinator.CALC_SCHEDULE_TYPE, System.Boolean, System.Boolean, System.Boolean)" },
    switchCombat = { "app.mcEnemyAreaMoveCoordinator.cEmScheduleInfo", "changeCombatSchedule(System.Boolean)" },
    onRecalc = { "app.mcEnemyAreaMoveCoordinator.cEmScheduleInfo", "onRecalcDetached(app.mcEnemyAreaMoveCoordinator.cSchedule, System.Boolean)" },
    clearSchedule = { "app.mcEnemyAreaMoveCoordinator.cScheduleList", "clear()" },
    queued = { "app.mcEnemyAreaMoveCoordinator.cScheduleList", "get_ReservedSchedule()" },
    running = { "app.mcEnemyAreaMoveCoordinator.cScheduleList", "get_CurrentSchedule()" },
    setCalcType = { "app.mcEnemyAreaMoveCoordinator.cSchedule", "set_CalcType(app.mcEnemyAreaMoveCoordinator.CALC_SCHEDULE_TYPE)" },
    goal = { "app.cEmModuleArea.mcAreaMoveScheduleChecker", "overwriteAreaGoalPosition(app.cEnemyContextHolder, app.mcEnemyAreaMoveCoordinator.cSchedule, System.Nullable`1<via.vec3>)" },
    overrideGoal = { "app.cEmModuleArea.cAreaMoveSchedule.cAreaMoveCondition", "get_OverrideGoalPos()" },
    goalPos = { "app.cEmModuleArea.cAreaMoveSchedule", "overwriteGoalPos(via.vec3)" },
    cancel = { "app.cEmModuleArea", "checkCancelAcceptType(app.cEnemyContextHolder, System.Boolean)" },
    caution = { "app.cEmAIStateAreaMoveCombat", "checkTryTransitionCaution()" },
    aiContext = { "app.cEmAIBasicState", "get_Context()" },
    calcType = { "app.mcEnemyAreaMoveCoordinator.cSchedule", "get_CalcType()" },
    routeList = { "app.mcEnemyAreaMoveCoordinator.cSchedule", "get_RelayInfoList()" },
    area = { "app.cEmModuleArea", "get_CurrentAreaNo()" },
    child = { "app.cEmModuleArea", "get_CurrentAreaChildNo()" },
    childTarget = { "app.cEmModuleArea", "get_TargetAreaChildNo()" },
    destination = { "app.cEmModuleArea", "get_ScheduledAreaNo()" },
    calc = { "app.cEmModuleArea", "get_CurrentCalcType()" },
    schedule = { "app.cEmModuleArea", "get_CurrentAreaMoveSchedule()" },
    field = { "app.cEmModuleArea", "get_FieldAreaInfo()" },
    overlap = { "app.cFieldAreaInfo", "checkInSameArea(app.cFieldAreaInfo)" },
    find = { "app.EnemyManager", "findEnemy_SystemIndex(System.Int32)" },
    system = { "app.cEnemyContext", "get_SystemIndex()" },
    position = { "app.cGameContextHolder", "get_Pos()" },
    routeDetail = { "app.mcEnemyAreaMoveCoordinator", "makeAreaMoveRouteDetail(System.Int32, System.Single, System.Single, app.EnemyDef.ID, System.UInt32, System.Collections.Generic.List`1<System.Int32>, app.cEnemyContextHolder, System.Collections.Generic.List`1<app.mcEnemyAreaMoveCoordinator.cSchedule.cRelayInfo>)" },
    findRoute = { "app.cEnemyRouteManager.cAreaRouteInfo.cCategoryRouteInfo", "getRoute(System.Int32, app.EnemyDef.ID, System.UInt32)" },
    routeStart = { "app.cEnemyRouteManager.cRoute", "get_StartPoint()" },
    routeShared = { "app.cEnemyRouteManager.cRoute", "get_SharedData()" },
    routeOwner = { "app.point_graph_data.EnemyRouteBase.cSharedDataBase", "get_OwnerEnemyInfo()" },
    enable = { "app.cEnemyCheckBox", "isEnable(app.EnemyDef.ID)" },
    routeBits = { "via.pointgraph.PointData", "get_Attributes()" },
    routePos = { "via.pointgraph.PointData", "get_Position()" },
    route = { "app.cEmModuleArea.cAreaMoveSchedule", "get_IsFixedRoute()" },
    relays = { "app.cEmModuleArea.cAreaMoveSchedule", "get_RelayInfoList()" },
    relay = { "app.cEmModuleArea.cAreaMoveSchedule", "get_CurrentDestRelayIndex()" },
    launch = { "app.mcEnemyAreaMoveCoordinator.cSchedule.cRelayInfoFixedRoute", "get_StartPos()" },
    koyasi = { "app.cEmModuleConditions", "get_Koyasi()" },
    affected = { "app.cEnemyActivateValueBase", "get_IsActive()" },
    timeout = { "app.cEnemyActivateValueBase", "timeout()" },
    condition = { "app.cEmModuleConditions", "getCondition(app.EnemyDef.CONDITION)" },
    disable = { "app.cEnemyActivateValueBase", "requestDisableActivate_StockLimitStop()" },
    joint = { "ace.cDetectorTargetJoint", "get_Attribute()" },
    hash = { "app.cAppDetectorAttributeBase", "get_Hash()" },
    addHash = { "app.cEmModuleDetector", "addHashArray(System.Int32, System.UInt32)" },
    over = { "app.cEnemyNoticeDetectorAttribute", "checkLimitOver()" },
    decrement = { "app.cEnemyNoticeDetectorAttribute", "decrementLimitCount()" },
    recalc = { "app.EnemyManager", "recalcAreaMoveSchedule(app.cEnemyContextHolder, app.mcEnemyAreaMoveCoordinator.CALC_SCHEDULE_TYPE, System.Boolean, System.Boolean, System.Boolean)" },
    selfMove = { "app.cEmModuleArea", "requestForceSelfSchedule()" },
    transition = { "app.cEmModuleArea", "getIsTransitionAreaMoveFlag()" },
    forceIsolation = { "app.cEmModuleGroup", "onForceIsolation()" },
    isolated = { "app.cEmModuleGroup", "get_IsForceIsolation()" },
    makeKey = { "app.TargetAccessKeyUtil", "makeTargetAccessKey(app.CharacterBase)" },
    hate = { "app.cEmModuleCombat", "fetchEnableHateTargetList(app.cEmModuleCombat.cFetchHateTargetOption)" },
    combat = { "app.cEmModuleCombat", "setForceCombat(app.TARGET_ACCESS_KEY, app.cEnemyContextHolder, System.Boolean)" },
    next = { "app.cEmAIStateManager", "get_NextAIStateID()" },
    corpsIndex = { "app.cEmModuleGroup", "get_CorpsMemberIndex()" },
    squadIndex = { "app.cEmModuleGroup", "get_SquadMemberIndex()" },
    squadId = { "app.cEmModuleGroup", "get_SquadUniqueIndex()" },
    target = { "app.cEmModuleTarget", "getTarget(System.Boolean, app.cEmModuleTarget.TARGET_ORDER)" },
    set = { "app.cEmModuleTarget", "setTarget(app.TARGET_ACCESS_KEY, app.cHorizontalUDDirection, app.cEmModuleTarget.TARGET_ORDER, System.Nullable`1<System.UInt32>)" },
    point = { "app.cEmModuleTarget", "setTarget(via.vec3, app.EnemyDef.TARGET_POINT_CATEGORY, System.Nullable`1<via.vec3>, System.Boolean, app.cEmModuleTarget.TARGET_ORDER, System.Nullable`1<System.UInt32>, System.Boolean)" },
    clear = { "app.cEmModuleTarget", "clearTarget(app.cEmModuleTarget.TARGET_ORDER)" },
}

local virtual = {
    update = { "app.cEnemyGroupExtendBase", "update()" },
    add = { "app.cEnemyGroupExtendBase", "onAddMember(app.cEnemyManageInfo)" },
    remove = { "app.cEnemyGroupExtendBase", "onRemoveMember(app.cEnemyManageInfo)" },
    leader = { "app.cEnemyGroupExtendBase", "updateLeader()" },
    lead = { "app.cEnemyGroupExtendBase", "updateLeadGroup(app.cEnemySquadManageInfo[])" },
    gather = { "app.cEnemyGroupExtendBase", "getGatherSquad()" },
    stay = { "app.cEnemyGroupExtendBase", "overrideCheckAttackStay(app.cEnemyContextHolder, System.Boolean)" },
    maximum = { "app.cEnemyGroupExtendBase", "overideAttackableMax(app.cEnemyContextHolder, System.Int32)" },
}

local api = core.api(common)
local BOSS = core.enum("app.EnemyDef.ROLE_ID", "BOSS")
local NORMAL = core.enum("app.EnemyDef.ROLE_ID", "NORMAL")
local PREDATOR = core.enum("app.EnemyDef.AI_STATE_ID", "PREDATOR")
local COMBAT = core.enum("app.EnemyDef.AI_STATE_ID", "COMBAT")
local COMBAT_EM = core.enum("app.EnemyDef.AI_STATE_ID", "COMBAT_EM")
local MOVE_LIFE = core.enum("app.EnemyDef.AI_STATE_ID", "AREA_MOVE_LIFE")
local MOVE_COMBAT = core.enum("app.EnemyDef.AI_STATE_ID", "AREA_MOVE_COMBAT")
local MOVE_CHILD = core.enum("app.EnemyDef.AI_STATE_ID", "AREA_MOVE_CHILD")
local FIRST = core.enum("app.cEmModuleTarget.TARGET_ORDER", "FIRST")
local SECOND = core.enum("app.cEmModuleTarget.TARGET_ORDER", "SECOND")
local UNIQUE = core.enum("app.EnemyDef.TARGET_POINT_CATEGORY", "UNIQUE")
local ASSIST, CIRCLING, DIVE, INDEPENDENT_END = 1, 2, 3, 4
local PLAYER = core.enum("app.TARGET_ACCESS_KEY.CATEGORY", "PLAYER")
local LOST = core.enum("app.EnemyDef.AI_TARGET_STATE", "LOST")
local TERRAIN = core.enum("app.RAY_CAST_TYPE", "TERRAIN_CHARACTER_RAY_THROUGH")
local BACK_FACE = core.enum("ace.RaycastManagerBase.cQueryInfo.OPTION", "ENABLE_BACK_FACING_TRIANGLE_HITS")
local FRIEND_NONE = core.enum("app.cEnemyNoticeFriendCallDetectorAttribute.TYPE", "NONE")
local LEGEND = core.enum("app.EnemyDef.LEGENDARY_ID", "NORMAL")
local DAMAGE = core.enum("app.EnemyDef.AI_INTERRUPT_ID", "DAMAGE")
local DISABLE_DAMAGE = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_DAMAGE_ACTION")
local DISABLE_DIE = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_DIE")
local DISABLE_CONST = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_CONST_CHARACTER")
local AI_UNIQUE = core.enum("app.EnemyDef.AI_INTERRUPT_ID", "UNIQUE")
local AI_STORY = core.enum("app.EnemyDef.AI_INTERRUPT_ID", "STORY")
local OBSTACLE = core.enum("app.EnemyDef.AI_INTERRUPT_ID", "OBSTACLE")
local INTERRUPT_00 = core.enum("app.EnemyDef.INTERRUPT_UNIQUE_ID", "ID_00")
local INTERRUPT_01 = core.enum("app.EnemyDef.INTERRUPT_UNIQUE_ID", "ID_01")
local CONTEXT_READY = core.enum("app.EnemyDef.FLAG_BIT", "DONE_CONTEXT_SETUP_END")
local RETURN_HOME = core.enum("app.mcEnemyAreaMoveCoordinator.CALC_SCHEDULE_TYPE", "PREDATOR_RETURN_HOME")
local ACCEPT_EM = core.enum("app.cEmModuleArea.CANCEL_ACCEPT_TYPE", "ACCEPT_EM")
local ACCEPT_BOTH = core.enum("app.cEmModuleArea.CANCEL_ACCEPT_TYPE", "ACCEPT_PL_EM")
local DETACHED_ROUTE = core.enum("app.mcEnemyAreaMoveCoordinator.CALC_SCHEDULE_TYPE", "ADJACENT")
local FRIEND_ROUTE = core.enum("app.mcEnemyAreaMoveCoordinator.CALC_SCHEDULE_TYPE", "FRIEND_CALL")
local SOMEHOW = core.enum("app.EnemyDef.AREAMOVE_OBJECTIVE_TYPE", "SOMEHOW")
local COMBAT_ROUTE = core.enum("app.mcEnemyAreaMoveCoordinator.AREA_MOVE_CATEGORY", "COMBAT")
local LEAVE_SQUAD, HOME, LEAVE_HOME, BOSS_CHASE = 36, 37, 38, 39
local LIFE = core.enum("app.EnemyDef.AI_STATE_ID", "LIFE")
local BLOCK = core.enum("app.EnemyDef.CONDITION", "BLOCK")
local BLOCK_NPC = core.enum("app.EnemyDef.CONDITION", "BLOCK_NPC")
local RIDE = core.enum("app.EnemyDef.CONDITION", "RIDE")
local DISABLE_MOVE = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_AREA_MOVE")
local DISABLE_STAY = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_ATTACK_STAY")
local DEAD = core.enum("app.EnemyDef.AI_STATE_ID", "DIE")
local CAPTURE = core.enum("app.EnemyDef.AI_STATE_ID", "CAPTURE")
local REPOP = core.enum("app.EnemyDef.AI_STATE_ID", "REPOP")
local FORCE_COMBAT = core.enum("app.EnemyDef.CONTINUE_FLAG", "FORCE_COMBAT_IN_SIGHT")
local ENEMY = core.enum("app.TARGET_ACCESS_KEY.CATEGORY", "ENEMY")
local CATEGORY = core.enum("app.EnemyDef.CATEGORY", "BOSS")
local FIXED = identity.fixed

-- Em0167_00ParamUniqueInfo and getCorpsMemberIndex_MemberOnly at 0xeae110.
local lanes = { { 0.5, 0.5 }, { 0.5, -0.5 }, { 1, 1 }, { 1, -1 } }
local reverse = { [0] = 1, 0, 3, 2 }
local gatherDelay = { 150, 300 }
local cooperateDelay, departureDelay = 40, 0.5
local FORCE_GATHER, HP_TIMER, CHASE, DIE, HP_ZERO, ABNORMAL = 1, 2, 3, 4, 5, 6
local independentDelay, hpDelay = 40, 1170

local function assistInfo()
    return {
        IsEnabled = false,
        PointType = 4,
        AttackType = 0,
        WaitTimeSec = 0,
        TargetOffsetX = 0,
        TargetOffsetZ = 0,
        BossPos = Vector3f.new(0, 0, 0),
    }
end

local function circlingInfo()
    local positions = {}

    for i = 1, 4 do
        positions[i] = Vector3f.new(0, 0, 0)
    end

    return {
        Result = 0,
        AreaNo = 0,
        DataIndex = 0,
        DirLR = 0,
        IsStartTurn = false,
        IsEnable = false,
        MobPosArray = positions,
    }
end

function herd.member()
    return {
        SpecialAttackCirclingFailInsuranceOffsetPos = Vector3f.new(0, 10, 0),
        IsHuntSuccess = false,
        IsCheckFormation = true,
        IsFinishTakeOutHunt = false,
        CurrentUniqueInterruptType = 0,
        RequestUniqueInterruptType = 0,
        UniqueInterruptLateJoinState = 0,
        Boss = {
            IsStartAreaMove = false,
            IsEndAreaMoveFormation = false,
            ForceGatherCallNum = 4,
            ForceGatherReady = false,
            AssistAttackResult = 0,
            IsRecievedCombatDetector = false,
            RequestAssistAttackInfoList = {},
            SpecialAttackCirclingInfo = circlingInfo(),
            SpecialAttackDiveInfo = { Result = 0 },
        },
        Mob = {
            AreaMoveType = 0,
            RequestAreaMoveFlag = 0,
            IsBossChaseChildAreaMove = false,
            IsBossDieOrCapture = false,
            IsTransitionAreaMove = false,
            IsProhibitScheduleAreaMove = false,
            IsForceAreaMove_AbnormalEnvironment = false,
            IsAbnormalEnvironment = false,
            AssistAttackInfo = assistInfo(),
            IndependentActionInfo = { IsEnabled = false },
        },
    }
end

local function method(pair)
    local td = sdk.find_type_definition(pair[1])
    return td and td:get_method(pair[2])
end

local function same(a, b)
    return a and b and a:get_address() == b:get_address()
end

local function member(state, info)
    if not info or not herd.owns(state) then
        return
    end

    local row = state.lookup(info)
    if not row then
        return
    end

    local holder = info:call(api.context)
    local em = holder and holder:call(api.em)
    if not em or not em:get_field("Basic") or em:call(api.id) ~= state.id then
        return
    end

    local role = em:call(api.role)
    if role == BOSS or role == NORMAL then
        if not row.actor then
            row.actor, row.owner, row.role = info:get_address(), state.token, role
            row.IsHuntSuccess = role == BOSS
        elseif row.actor ~= info:get_address() or row.owner ~= state.token or row.role ~= role then
            return
        end

        return row, em, role, holder
    end
end

function herd.context(state, info)
    return member(state, info)
end

local function alive(slot)
    return slot and slot.owner and slot.owner.live and not slot.owner.error and slot.squad
        and slot.unique == slot.squad:call(api.unique) and same(slot.host, slot.squad:get_field("_Extend"))
end

local function squadFor(state, em)
    local group = em and em:get_field("Group")
    local slot = group and state.slots[group:call(api.squadId)]
    if alive(slot) and same(slot.squad, state.manager:call(api.squad, group)) then
        return slot
    end
end

local function instance(state, info)
    local row, em, role = member(state, info)
    local slot = squadFor(state, em)
    if slot then
        return slot, row, em, role
    end
end

local function isBoss(state, info)
    local _, _, role = member(state, info)
    return role == BOSS
end

local function localMember(slot, info)
    local row, em, role = member(slot.owner, info)
    local group = em and em:get_field("Group")
    if group and slot.unique == group:call(api.squadId) then
        return row, em, role
    end
end

local function states(em)
    local ai = em:get_field("AIStateManager")
    return ai:call(api.current), ai:call(api.next)
end

local function accessKey(state, boxed)
    local key = ValueType.new(state.targetKey)
    key:set_field("Category", boxed:get_field("Category"))
    key:set_field("UniqueIndex", boxed:get_field("UniqueIndex"))
    return key
end

local function each(slot, fn)
    local keys = slot.squad:call(api.members)
    for i = 0, arrays.length(keys) - 1 do
        local info = slot.owner.resolve:call(nil, accessKey(slot.owner, arrays.entry(keys, i)), false)
        local row, em, role = localMember(slot, info)
        if row and fn(info, row, em, role) then
            return info
        end
    end
end

local handlers = {}

function handlers.leader(slot)
    return each(slot, function(_, _, _, role) return role == BOSS end)
end

function handlers.lead(slot, squads)
    -- 0x43a66ff passes a raw array through the virtual hook.
    for i = 0, squads:read_dword(0x1c) - 1 do
        local squad = squads:call("Get", i)
        local other = squad and slot.owner.slots[squad:call(api.unique)]
        if alive(other) and same(other.squad, squad) and isBoss(slot.owner, squad:call(api.leader)) then
            return squad
        end
    end

    return slot.squad
end

function handlers.add(slot, info)
    local _, _, role = localMember(slot, info)
    if role == BOSS then
        slot.squad:call(api.request)
    end
end

-- 0x5d2bc9c and 0x5d2bd1a require both extensions during removal.
local function bound(state, info)
    local _, actor = state.lookup(info)
    local holder = actor and info:call(api.extend)
    return holder and same(holder:call(api.base), actor)
end

-- Both clients notify the group before removing the member key.
function handlers.remove(slot, info)
    local row, _, role = localMember(slot, info)
    if not row then
        return
    end

    local remaining = slot.squad:call(api.count) - 1
    if remaining == 0 then
        slot.empty = true
    end

    if not slot.boss or role ~= NORMAL or not bound(slot.owner, info) then
        return
    end

    local leadInfo = slot.squad:call(api.leader)
    local leader, _, leadRole = localMember(slot, leadInfo)
    if leadRole ~= BOSS or not bound(slot.owner, leadInfo) then
        return
    end

    local boss = leader.Boss

    if row.Mob.AreaMoveType == HP_ZERO then
        boss.CooperateTime = 0
    end

    local delay = gatherDelay[remaining]
    if delay then
        boss.GatherTime = 0
        boss.GatherDelay = delay
        boss.ForceGatherReady = false
    end
end

function handlers.gather(slot)
    -- 0xca74e35 returns null for the Araketa leader. Mixed groups are outside this quest.
    local leader = slot.squad:call(api.leader)
    if leader and not member(slot.owner, leader) then
        error("Unexpected leader in Araketa squad")
    end
end

function herd.hasBoss(state, info)
    local slot = instance(state, info)
    return slot ~= nil and slot.boss == true
end

function herd.startCheckHuntSuccess(state, info)
    local slot = instance(state, info)
    if not slot then
        return false
    end

    slot.hunt = true
    return true
end

-- 0x590b40 chooses the squad leader among predators, otherwise the first eligible member.
local function checkHunt(slot)
    if not slot.hunt then
        return
    end

    slot.hunt = false
    local selected

    each(slot, function(info, row, em)
        if info:call(api.valid) then
            local cur, pending = states(em)
            if cur == PREDATOR or pending == PREDATOR then
                row.IsHuntSuccess = false

                if not selected or em:get_field("Group"):get_field("IsLeader") then
                    selected = row
                end
            end
        end
    end)

    if selected then
        selected.IsHuntSuccess = true
    end
end

function handlers.update(slot)
    local state = slot.owner
    local leader = slot.squad:call(api.leader)
    local _, em, role, holder = member(state, leader)
    slot.boss = role == BOSS
    checkHunt(slot)

    if slot.corps or not em or not state.leads:call(nil, holder) or not leader:call(api.valid) then
        return
    end

    local actor = leader:call(api.character)
    if not actor or not actor:call(api.live) then
        return
    end

    local corps = state.manager:call(api.corps, em:get_field("Group"))
    if corps then
        local key = corps:get_address()
        state.corps[key] = state.corps[key] or {}
        slot.corps = state.corps[key]
    end
end

local function fail(state, reason)
    state.error = tostring(reason)
    core.fail("Araketa herd", state.error)
end

local function dispatch(slot, key, args)
    if key == "lead" or key == "add" or key == "remove" then
        return handlers[key](slot, sdk.to_managed_object(args[3]))
    end

    if key == "stay" or key == "maximum" then
        if not slot.boss then
            return
        end

        local holder = sdk.to_managed_object(args[3])
        if not holder or not each(slot, function(info)
            return same(info:call(api.context), holder)
        end) then

            return
        end

        if key == "stay" then
            return true
        end

        -- 0xca74ea0. The normal attack-stay path ends at the preceding override.
        local ptr = sdk.to_int64(args[4]) & 0x7fffffffffffffff
        if ptr ~= 0 then
            sdk.set_native_field(sdk.to_ptr(ptr), slot.owner.int, "m_value", 5)
        end

        return
    end

    return handlers[key](slot)
end

local function bind(slot, key, def)
    local host = slot.host
    local address = host:get_address()

    sdk.hook_vtable(host, def, function(args)
        if sdk.to_int64(args[2]) ~= address then
            return
        end

        if not alive(slot) or slot.busy[key] or not herd.owns(slot.owner) then
            return
        end

        local state, storage = slot.owner, thread.get_hook_storage()
        slot.busy[key] = true
        state.depth = state.depth + 1
        local ok, value = pcall(dispatch, slot, key, args)
        slot.busy[key] = nil
        state.depth = state.depth - 1

        if not ok then
            fail(state, value)
            return
        end

        if key == "stay" then
            -- Base 0x3c69de0 clears the out flag just like beta 0x1b33fa0.
            storage.stay = value
            return
        end

        if key == "leader" or key == "lead" or key == "gather" then
            storage.answer = value and value:get_address() or 0
        end

        return sdk.PreHookResult.SKIP_ORIGINAL
    end, function(value)

        local storage = thread.get_hook_storage()
        if storage.stay then
            return sdk.to_ptr(1)
        end

        if storage.answer then
            return sdk.to_ptr(storage.answer)
        end

        return value
    end)
end

local function detach(slot)
    if not slot.squad then
        return
    end

    if same(slot.host, slot.squad:get_field("_Extend")) then
        slot.squad:set_field("_Extend", slot.initial)
    end

    if slot.initial then
        refs.drop(slot.initial)
        slot.initial = nil
    end

    slot.owner.slots[slot.unique] = nil
    slot.squad:release()
    slot.squad, slot.unique, slot.corps = nil, nil, nil
    slot.boss, slot.hunt, slot.empty = false, false, false
end

local function attach(state, squad)
    if not herd.owns(state) then
        return false
    end

    local leader = squad:call(api.leader)

    -- The first member joins at 0x5cd4b8f, before DONE_CONTEXT_SETUP_END.
    if not leader and squad:call(api.count) == 1 then
        leader = state.resolve:call(nil, squad:get_field("_LeaderKey"), true)
    end

    local row, em = member(state, leader)
    if not row then
        return false
    end

    state.attaching = true
    local key = squad:call(api.unique)
    local group = em:get_field("Group")
    assert(group and group:call(api.squadId) == key and key ~= -1, "Missing Araketa squad index")
    local current = state.slots[key]
    if current and same(current.squad, squad) and alive(current) and not current.empty then
        return true
    end

    for _, slot in ipairs(state.pool) do
        local old = slot.squad
        if old and not next(slot.busy) and (not alive(slot) or slot.empty or old:call(api.count) == 0) then
            detach(slot)
        end
    end

    -- addSquadList sets the default extension's index at 0x40ceffc before the first member joins.
    local initial = squad:get_field("_Extend")
    if initial then
        assert(initial:get_type_definition():get_full_name() == "app.cEnemyGroupExtendBase", "Araketa squad already claimed")
        local assigned = initial:call(api.assigned)
        assert(assigned == -1 or assigned == key and squad:call(api.count) == 1, "Araketa squad already claimed")
    end

    assert(not state.slots[key], "Duplicate Araketa squad index")

    for _, slot in ipairs(state.pool) do
        if not slot.squad then
            slot.squad, slot.unique = squad:add_ref(), key
            state.slots[key] = slot
            slot.initial = initial and refs.hold(initial)
            local host = slot.host
            host:call(api.ctor)
            squad:set_field("_Extend", host)
            assert(same(host, squad:get_field("_Extend")), "Failed to bind Araketa squad")
            host:call(api.setup, squad)
            host:call(api.awake)
            return true
        end
    end

    error("No prepared Araketa squad")
end

local function create(args)
    -- 0x40cf265 passes the leader's corps category.
    local category = sdk.to_int64(args[3]) & 0xffffffff
    local state = category == groups.category and active[groups.id]

    if not state or state.error or state.attaching then
        return
    end

    local ok, reason = pcall(attach, state, sdk.to_managed_object(args[2]))
    local owned = state.attaching
    state.attaching = nil

    if not ok then
        fail(state, reason)
    end

    if owned then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function catalog(state)
    local manager, id = state.manager, state.id
    if not groups.mapped(manager, id) then
        return false
    end

    local setting = manager:get_field("_Setting")
    local data = setting and setting:get_field("_CommonData")
    local rows = data and data:get_field("_RuntimeData")
    local param = rows and arrays.length(rows) > id and arrays.entry(rows, id)
    return param and param:get_type_definition():is_a("app.user_data.EnemyIndividualCommonData.cCommonParam")
        and param:get_field("EnumValue") == FIXED and param:get_field("_Category") == CATEGORY
end

function herd.owns(state)
    if not state or not state.live or active[state.id] ~= state or state.error then
        return false
    end

    local now = os.clock()
    if state.checked and now >= state.checked and now - state.checked < 0.1 then
        return true
    end

    local owned = catalog(state)
    state.checked = owned and now or nil
    return owned
end

function herd.release(state)
    if not state or state.closed or state.attaching or state.depth ~= 0 then
        return false
    end

    if active[state.id] == state then
        active[state.id] = nil
    end

    state.live = false

    for _, slot in ipairs(state.pool) do
        detach(slot)
        slot.owner = nil
        spare[#spare + 1] = slot
    end

    for mob, list in pairs(state.calls) do
        refs.drop(list)
        mob.FriendCallCombatTargetList, mob.FriendCallSender = nil, nil
    end

    state.calls = nil
    schedules.release(state)
    state.closed = true
    state.locale, state.boxes = nil, nil
    state.pool, state.corps, state.manager, state.lookup = nil, nil, nil, nil
    return true
end

local routeFrames = {}

local function float(v)
    return (string.unpack("<f", string.pack("<f", v)))
end

local function square(a, b)
    local d = float(float(a) - float(b))
    return float(d * d)
end

local function routeOrigin(state, holder)
    local em = holder and holder:call(api.em)
    if not em or not em:get_field("Basic") or em:call(api.id) ~= state.id then
        return
    end

    local info = state.manager:call(api.find, em:call(api.system))
    local _, _, role, owner = member(state, info)
    if not same(owner, holder) then
        return
    end

    if role ~= BOSS then
        local _, _, leader, other = member(state, herd.leader(state, info))
        if leader == BOSS then
            holder = other
        end
    end

    return holder:call(api.position)
end

-- Beta 0x665b50 filters by owner and attributes, then 0xfe4ad0 chooses the closest start.
local function selectRoute(frame, args)
    local routes = sdk.to_managed_object(args[2]):get_field("_StartPointDict")
    local target = sdk.to_int64(args[3]) & 0xffffffff

    if not routes:call("ContainsKey", target) then
        return
    end

    local list = routes:call("get_Item", target)
    local count = list:call("get_Count")
    if count < 2 then
        return
    end

    local bit = sdk.to_int64(args[5]) & 0xffffffff
    local pos, best, nearest = frame.pos, math.huge

    for i = 0, count - 1 do
        local route = list:call("get_Item", i)
        local owner = route:call(api.routeShared):call(api.routeOwner)
        if owner:call(api.enable, frame.state.id) then
            local start = route:call(api.routeStart)
            if start:call(api.routeBits) & bit ~= 0 then
                local point = start:call(api.routePos)
                local xy = float(square(point.x, pos.x) + square(point.y, pos.y))
                local dist = float(xy + square(point.z, pos.z))
                if dist < best then
                    best, nearest = dist, route
                end
            end
        end
    end

    return nearest and nearest:get_address()
end

-- Base 0x6727027 drops the holder before calling getRoute. Keep it scoped to this native invocation.
local function hookRoutes()
    sdk.hook(method(common.routeDetail), function(args)
        local state = active[sdk.to_int64(args[5]) & 0xffffffff]
        local ctx = sdk.to_int64(args[1])
        if not state and not routeFrames[ctx] then
            return
        end

        local saved = thread.get_hook_storage()
        saved.ctx, saved.previous = ctx, routeFrames[ctx]
        routeFrames[ctx] = saved

        if state and herd.owns(state) then
            state.depth = state.depth + 1
            saved.state = state

            local ok, pos = pcall(routeOrigin, state, sdk.to_managed_object(args[8]))
            if ok then
                saved.pos = pos
            else
                fail(state, pos)
            end
        end
    end, function(value)

        local saved = thread.get_hook_storage()
        if saved.ctx then
            routeFrames[saved.ctx] = saved.previous
        end

        if saved.state then
            saved.state.depth = saved.state.depth - 1
        end

        return value
    end)

    sdk.hook(method(common.findRoute), function(args)
        local scope = routeFrames[sdk.to_int64(args[1])]
        if not scope or not scope.pos or scope.state.id ~= sdk.to_int64(args[4]) & 0xffffffff
            or not herd.owns(scope.state) then
            return
        end

        local ok, answer = pcall(selectRoute, scope, args)
        if not ok then
            fail(scope.state, answer)
            return
        end

        if answer then
            thread.get_hook_storage().route = answer
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(value)

        local selected = thread.get_hook_storage().route
        return selected and sdk.to_ptr(selected) or value
    end)
end

function herd.prime()
    if installed then
        return true
    end

    local defs = {}

    for key, pair in pairs(virtual) do
        defs[key] = method(pair)
        if not defs[key] then
            return nil, "Missing Araketa squad override " .. key
        end
    end

    -- MS810000 has one boss and two followers. Each can occupy a separate squad.
    for i = #spare + 1, 3 do
        local host = sdk.create_instance("app.cEnemyGroupExtendBase", true)
        if not host then
            return nil, "Could not create squad extension"
        end

        local slot = { host = host:add_ref(), busy = {}, fresh = true }

        local original = probe.capture(host)

        for key, def in pairs(defs) do
            bind(slot, key, def)
        end

        slot.ready = probe.attach(host, original, virtual)
        spare[i] = slot
    end

    core.shared_pre(common.create[1], api.create, create)
    hookRoutes()
    schedules.hook()
    installed = true
    return true
end

function herd.prepare(manager, id, lookup, locale)
    if not manager or id ~= identity.id or active[id] or type(lookup) ~= "function" then
        return nil, "Missing private Araketa catalog or roster"
    end

    if not (sdk.hook and sdk.to_valuetype and probe.available() and sdk.set_native_field and thread.get_hook_storage and CATEGORY and BOSS and NORMAL
        and PREDATOR and COMBAT and COMBAT_EM and MOVE_LIFE and MOVE_COMBAT and MOVE_CHILD and FIRST and SECOND and UNIQUE
        and AI_UNIQUE and AI_STORY and OBSTACLE and INTERRUPT_00 and INTERRUPT_01 and CONTEXT_READY and RETURN_HOME
        and FORCE_COMBAT and ENEMY and DEAD and CAPTURE and REPOP and LIFE and BLOCK and BLOCK_NPC and RIDE
        and DISABLE_MOVE and DISABLE_STAY and FRIEND_ROUTE and SOMEHOW and COMBAT_ROUTE
        and PLAYER and LOST and TERRAIN and BACK_FACE
        and FRIEND_NONE and LEGEND and DAMAGE and DISABLE_DAMAGE and DISABLE_DIE and DISABLE_CONST
        and ACCEPT_EM and ACCEPT_BOTH and DETACHED_ROUTE) then
        return nil, "Missing Araketa squad bindings"
    end

    for key in pairs(common) do
        if not api[key] then
            return nil, "Missing Araketa squad method " .. key
        end
    end

    local output = sdk.find_type_definition("System.UInt64")
    local int = sdk.find_type_definition("System.Int32")
    local nullable = sdk.find_type_definition("System.Nullable`1<System.UInt32>")
    local targetKey = sdk.find_type_definition("app.TARGET_ACCESS_KEY")

    if not (output and int and int:get_field("m_value") and nullable and targetKey
        and targetKey:get_field("Category") and targetKey:get_field("UniqueIndex")) then
        return nil, "Missing squad value types"
    end

    local obb = sdk.find_type_definition("via.OBB")
    local voxel = sdk.find_type_definition("ace.voxel.cVoxelBufferBase.DATA_INFO")
    local wall = sdk.find_type_definition("app.VoxelDataManager.WALL_INFO")
    local wallData = sdk.find_type_definition("app.user_data.AppVoxelData.WALL_DATA")
    if not (obb and voxel and wall and wallData and wallData:get_field("_Dist")) then
        return nil, "Missing Araketa terrain types"
    end

    local state = {
        manager = manager,
        id = id,
        lookup = lookup,
        locale = locale,
        token = {},
        calls = {},
        schedules = {},
        output = output,
        obb = obb,
        inside = method(common.inside),
        getActor = method(common.getActor),
        boxes = {},
        voxel = voxel,
        wall = wall,
        arc = method(common.arc),
        rotate = method(common.rotate),
        disabled = method(common.disabledAreas),
        env = method(common.env),
        scheduled = method(common.startScheduled),
        routeBuilder = method(common.makeRoute),
        resolve = method(common.resolve),
        targetKey = targetKey,
        makeKey = method(common.makeKey),
        leads = method(common.leads),
        int = int,
        nullable = nullable,
        live = false,
        depth = 0,
        pool = {},
        slots = {},
        corps = {},
    }

    local ok, why = herd.prime()
    if not ok then
        return nil, why
    end

    if #spare ~= 3 then
        return nil, "Araketa squad extensions are in use"
    end

    for _, slot in ipairs(spare) do
        if slot.fresh then
            slot.host:call(api.ctor)
            slot.fresh = nil
        end
    end

    for i = 1, 3 do
        local slot = table.remove(spare)
        slot.owner = state
        state.pool[i] = slot
    end

    return state
end

function herd.ready(state)
    if not state or state.closed or state.live then
        return nil, "No pending Araketa herd"
    end

    if state.error then
        return nil, state.error
    end

    for _, slot in ipairs(state.pool) do
        local ok, ready = pcall(slot.ready)
        if not ok then
            state.error = ready
            return nil, ready
        end

        if not ready then
            return nil, "Waiting for Araketa squad hooks", true
        end
    end

    return true
end

function herd.activate(state)
    local ready, why = herd.ready(state)
    if not ready then
        return nil, why
    end

    if active[state.id] or not catalog(state) then
        return nil, "Private Araketa catalog unavailable"
    end

    active[state.id] = state
    state.live = true
    return true
end

local function leaderFor(state, slot, em, leadSquad)
    if not slot then
        return
    end

    local squad = slot.squad

    if leadSquad then
        local corps = state.manager:call(api.corps, em:get_field("Group"))
        squad = corps and corps:call(api.lead)
        local other = squad and state.slots[squad:call(api.unique)]
        if not alive(other) or not same(squad, other.squad) then
            return
        end

        slot = other
    end

    local leader = squad:call(api.leader)
    local row, lead, role = localMember(slot, leader)
    if row then
        return leader, lead, role
    end
end

function herd.leader(state, info, leadSquad)
    local slot, _, em = instance(state, info)
    local leader = leaderFor(state, slot, em, leadSquad)
    return leader
end

function herd.memberIndex(state, info, squadOnly, mirror)
    local slot, _, em, role = instance(state, info)
    if role ~= NORMAL then
        return -1
    end

    local _, lead, leadRole = leaderFor(state, slot, em, not squadOnly)
    if not lead or (squadOnly and leadRole ~= BOSS) then
        return -1
    end

    local index = squadOnly and api.squadIndex or api.corpsIndex
    local mine = em:get_field("Group"):call(index)
    local first = lead:get_field("Group"):call(index)
    if mine < 0 or first < 0 then
        return -1
    end

    if not squadOnly then
        mine, first = mine % 5, first % 5
    end

    if mine > first then
        mine = mine - 1
    end

    return mirror and reverse[mine] or mine
end

local function species(state)
    local unique = state.locale and state.locale.unique
    return unique and unique._SpeciesInfo
end

function herd.getOffsetPointType(state, info)
    return herd.memberIndex(state, info, false, false)
end

function herd.getOffsetData(state, info, kind)
    if kind == 9 or not member(state, info) then
        return
    end

    local params = species(state)
    local rows = params and params._OffsetDataArray
    return rows and rows[kind + 1]
end

-- 0xe28660 uses the corps index unless ASSIST already has an assigned point.
function herd.getOffsetPos(state, info, kind, point, mirror, insurance)
    local row, _, role = member(state, info)
    if not row or kind == 9 then
        return
    end

    if point == nil then
        if role == BOSS and kind ~= 1 then
            if kind == 3 or kind == 5 then
                return Vector3f.new(0, 0, 0)
            elseif kind == 6 then
                local params = species(state)
                local pos = params and params._BossAreaMoveStartOffsetPos
                if pos then
                    return Vector3f.new(pos[1], pos[2], pos[3])
                end
            end

            return
        end

        local order = row.Mob.AssistAttackInfo
        if kind == 1 and order.IsEnabled then
            point = order.PointType
        else
            point = herd.memberIndex(state, info, false, mirror)
        end
    end

    if point < 0 or point >= 4 then
        return
    end

    local data = herd.getOffsetData(state, info, kind)
    local entry = data and data._OffsetPointDataArray[point + 1]
    if entry then
        local pos = entry[insurance and "_InsuranceOffsetPos" or "_OffsetPos"]
        return Vector3f.new(mirror and -pos[1] or pos[1], pos[2], pos[3])
    end
end

function herd.routeOffset(state, info)
    local _, em, role = member(state, info)
    if not em then
        return false
    end

    local h, w = 0, 0

    if role == NORMAL then
        local lane = lanes[herd.memberIndex(state, info, false, false) + 1]
        if not lane then
            return false
        end

        h, w = lane[1], lane[2]
    end

    em:set_field("FixedRouteRandomOffsetH", h)
    em:set_field("FixedRouteRandomOffsetW", w)
    return true
end

-- 0xdc6a30 consumes the request even when a member has no launch point.
function herd.formation(state, info)
    local row = member(state, info)
    if not row or not row.IsCheckFormation then
        return false
    end

    row.IsCheckFormation = false

    if not row.AreaMoveStartPointData then
        return false
    end

    local lead, em, role = member(state, herd.leader(state, info))
    if role ~= BOSS or lead.Boss.IsStartAreaMove then
        return false
    end

    local cur, pending = states(em)
    return cur ~= MOVE_CHILD and pending ~= MOVE_CHILD and
        (cur == MOVE_LIFE or cur == MOVE_COMBAT or pending == MOVE_LIFE or pending == MOVE_COMBAT)
end

local function boss(state, info)
    local row, _, role = member(state, info)
    if role == BOSS then
        return row.Boss
    end
end

function herd.setForceGatherCallNum(state, info, count)
    local leader = boss(state, info)
    if leader then
        leader.ForceGatherCallNum = count
        return true
    end

    return false
end

function herd.endAreaMoveFormation(state, info)
    local lead = boss(state, info)
    if not lead then
        return false
    end

    lead.IsEndAreaMoveFormation = true
    lead.DepartureTime = 0
    return true
end

local function tick(time, limit, delta)
    if time then
        local elapsed = float(time + delta)
        if elapsed < limit then
            return elapsed
        end
    end
end

local seconds = float(1 / 60)

local function updateBoss(row, dt)
    local lead = row.Boss
    if lead.DepartureTime then
        lead.DepartureTime = tick(lead.DepartureTime, departureDelay, dt)
        if not lead.DepartureTime then
            lead.IsStartAreaMove = true
        end
    end

    if lead.GatherTime then
        lead.GatherTime = tick(lead.GatherTime, lead.GatherDelay, dt)
        if not lead.GatherTime then
            lead.ForceGatherReady = true
        end
    end

    lead.CooperateTime = tick(lead.CooperateTime, cooperateDelay, dt)
    return true
end

function herd.canCooperate(state, info)
    local lead = boss(state, info)
    return lead ~= nil and lead.CooperateTime == nil
end

function herd.canForceGather(state, info)
    local slot, row, em, role = instance(state, info)
    if role ~= BOSS or not row.Boss.ForceGatherReady then
        return false
    end

    local cur, pending = states(em)
    return (cur == COMBAT or cur == COMBAT_EM or pending == COMBAT or pending == COMBAT_EM)
        and slot.squad:call(api.count) <= #gatherDelay
end

-- 0xe28930 only changes the follower's SECOND target.
local useFirst = { [0] = true, [1] = true, [4] = true, [7] = true, [8] = true }

function herd.secondTarget(state, info, kind, leader, circle)
    local _, em, role = member(state, info)
    if role ~= NORMAL or not same(leader, herd.leader(state, info)) then
        return false
    end

    if not useFirst[kind] and kind ~= 2 then
        return false
    end

    local _, source = member(state, leader)
    local target = em:get_field("Target")
    local other = source and source:get_field("Target")
    if not target or not other then
        return false
    end

    local order = FIRST
    local empty = ValueType.new(state.nullable)

    if kind == 2 then
        if type(circle) ~= "function" then
            return nil, "Missing circling target resolver"
        end

        local valid, point = circle(info, SECOND)
        if valid == true and point then
            target:call(api.clear, SECOND)
            target:call(api.point, point, UNIQUE, core.nullable_vec3(nil), false, SECOND, empty, false)
            return true
        end

        if valid ~= false then
            return nil, "Missing circling target result"
        end

        order = SECOND
    end

    local key = other:call(api.target, false, order)
    if not key then
        return false
    end

    target:call(api.set, key, nil, SECOND, empty)
    return true
end


local function combatState(em)
    local cur, pending = states(em)
    return cur == COMBAT or cur == COMBAT_EM or pending == COMBAT or pending == COMBAT_EM
end

local function moves(id)
    return id == MOVE_LIFE or id == MOVE_COMBAT
end

local function areaMove(em)
    local cur, pending = states(em)
    return moves(cur) or moves(pending) or cur == MOVE_CHILD or pending == MOVE_CHILD
end

local function detectorOwner(state, key)
    if not key then
        return
    end

    local owner = state.resolve:call(nil, key, false)
    local holder = owner and owner:call(api.context)
    local em = holder and holder:call(api.em)
    if em and em:call(api.ready, CONTEXT_READY) then
        return em, owner
    end
end

-- 0x158ed90 uses the detector jump table at 0xf708244.
local receive = {
    [core.enum("app.EnemyDef.DETECTOR_ATTRIBUTE_TYPE", "CAUTION")] = true,
    [core.enum("app.EnemyDef.DETECTOR_ATTRIBUTE_TYPE", "HUNT")] = true,
    [core.enum("app.EnemyDef.DETECTOR_ATTRIBUTE_TYPE", "LEAD")] = true,
    [core.enum("app.EnemyDef.DETECTOR_ATTRIBUTE_TYPE", "HOLD")] = true,
    [core.enum("app.EnemyDef.DETECTOR_ATTRIBUTE_TYPE", "GROUP_LIFE")] = true,
}

local TAKEOUT = core.enum("app.EnemyDef.DETECTOR_ATTRIBUTE_TYPE", "TAKEOUT")
local NOTICE_COMBAT = core.enum("app.EnemyDef.DETECTOR_ATTRIBUTE_TYPE", "COMBAT")
local STROLL = core.enum("app.EnemyDef.DETECTOR_ATTRIBUTE_TYPE", "STROLL")
local FRIEND_CALL = core.enum("app.EnemyDef.DETECTOR_ATTRIBUTE_TYPE", "FRIEND_CALL")

function herd.receiveDetector(state, info, attribute)
    local row, em, role = member(state, info)
    if not row or not attribute then
        return false
    end

    local source, sender = detectorOwner(state, attribute:call(api.owner))
    if not source then
        return false
    end

    local kind = attribute:call(api.attribute)
    if kind == TAKEOUT then
        return not areaMove(em) and schedules.applied(state, row, em) ~= HOME
    end

    if kind == NOTICE_COMBAT then
        if combatState(em) then
            return false
        end

        local squad = em:get_field("Group"):call(api.squadId)
        local accept = squad ~= -1 and source:get_field("Group"):call(api.squadId) == squad

        if role == BOSS then
            row.Boss.IsRecievedCombatDetector = accept
        end

        return accept
    end

    if kind == STROLL then
        return source:get_field("AreaMoveRouteID") == em:get_field("AreaMoveRouteID")
    end

    if kind == FRIEND_CALL then
        return member(state, sender) ~= nil
            and source:get_field("Group"):call(api.corpsId) == em:get_field("Group"):call(api.corpsId)
            and not em:get_field("IsMainTarget")
    end

    return receive[kind] == true
end

local function stopIndependent(row)
    local action = row.Mob.IndependentActionInfo
    action.IsEnabled, action.Time = false, nil
end

-- 0x158ed20, 0xf6f92cc. ID_01 is shared by the two special attacks.
local transitions = { 1, 0, 0, 1, 1, 2, 1 }

function herd.transitionInterrupt(state, info, id)
    local row, _, role = member(state, info)
    if not row then
        return 0
    end

    local request = row.RequestUniqueInterruptType

    if id == INTERRUPT_01 then
        return (request == CIRCLING or request == DIVE) and 1 or 0
    end

    if id == INTERRUPT_00 and role == NORMAL then
        return transitions[request] or 0
    end

    return 0
end

function herd.completeInterrupt(state, info, id)
    if id ~= INTERRUPT_00 and id ~= INTERRUPT_01 then
        return false
    end

    local _, em = member(state, info)
    if not em then
        return false
    end

    return not combatState(em) or em:get_field("AIStateManager"):call(api.interrupted) ~= OBSTACLE
end

function herd.enterInterrupt(state, info, id)
    local row, _, _, holder = member(state, info)
    if not row then
        return false
    end

    if id == AI_UNIQUE then
        if holder:call(api.master) then
            row.CurrentUniqueInterruptType = row.RequestUniqueInterruptType
        end

        row.RequestUniqueInterruptType = 0
    elseif id == AI_STORY then
        return nil, "Missing Araketa story fixed route"
    end

    return true
end

function herd.exitInterrupt(state, info, id)
    local row, _, role = member(state, info)
    if not row then
        return false
    end

    if id == AI_UNIQUE then
        local current = row.CurrentUniqueInterruptType
        if current == ASSIST and role == NORMAL then
            local leader = boss(state, herd.leader(state, info))
            local action = row.Mob.IndependentActionInfo
            if leader and leader.AssistAttackResult == 1 and not action.IsEnabled then
                action.IsEnabled, action.Time = true, 0
            end

            row.Mob.AssistAttackInfo.IsEnabled = false
        elseif current == CIRCLING or current == DIVE then
            if role == NORMAL then
                stopIndependent(row)
            elseif current == CIRCLING then
                local attack = row.Boss.SpecialAttackCirclingInfo
                attack.CallActionStartTargetPos = nil
                attack.TakeOffActionStartTargetPos = nil
                attack.StartAxisZ = nil
            else
                row.Boss.SpecialAttackDiveInfo.Result = 0
            end
        end

        if row.RequestUniqueInterruptType == current then
            row.RequestUniqueInterruptType = 0
        end

        row.CurrentUniqueInterruptType = 0
    end

    row.UniqueInterruptLateJoinState = 0
    return true
end

-- 0x5d32490 and 0x5d32590 use the nearest launch point on this fixed route.
local function launchPoint(state, area)
    local schedule = area and area:call(api.schedule)
    if not schedule or not schedule:call(api.route) or area:call(api.calc) == RETURN_HOME then
        return
    end

    local relays = schedule:call(api.relays)
    local i = schedule:call(api.relay)
    if not relays or i < 0 or i >= relays:call("get_Count") then
        return
    end

    local relay = relays:call("get_Item", i)
    if not relay or not relay:get_type_definition():is_a("app.mcEnemyAreaMoveCoordinator.cSchedule.cRelayInfoFixedRoute") then
        return
    end

    local data = state.locale and state.locale.action_anchors
    if not data or not data._AreaMoveStartDataArray then
        return nil, "Missing Araketa launch points"
    end

    local current, dest = area:call(api.area), area:call(api.destination)

    for _, path in ipairs(data._AreaMoveStartDataArray) do
        if current == path._CurrentAreaNo and dest == path._TargetAreaNo then
            local pos = relay:call(api.launch)
            local best, nearest = math.huge

            for _, point in ipairs(path._AreaMoveStartPointDataArray) do
                local xyz = point._Pos
                local xy = float(square(xyz[1], pos.x) + square(xyz[2], pos.y))
                local dist = float(math.sqrt(float(xy + square(xyz[3], pos.z))))
                if dist < best then
                    best, nearest = dist, point
                end
            end

            return nearest
        end
    end
end

local function nest(state)
    local areas = state.locale and state.locale.areas
    return areas and areas[4]
end

function herd.inNest(state, info)
    local _, em = member(state, info)
    local area = nest(state)
    return em ~= nil and area ~= nil and em:get_field("Area"):call(api.area) == area
end

local function friendMove(kind)
    return kind == FORCE_GATHER or kind == HP_TIMER
end

local function releaseCall(state, mob)
    local list = state.calls[mob]
    if list then
        refs.drop(list)
        state.calls[mob] = nil
    end

    mob.FriendCallSender, mob.FriendCallCombatTargetList = nil, nil
end

local function changeMove(state, row, kind)
    local mob = row.Mob
    if mob.AreaMoveType == kind then
        return
    end

    if friendMove(mob.AreaMoveType) then
        releaseCall(state, mob)
    end

    mob.AreaMoveType = kind

    if friendMove(kind) or kind == HP_ZERO or kind == ABNORMAL then
        mob.RequestAreaMoveFlag = mob.RequestAreaMoveFlag & ~0x37
    elseif kind == DIE then
        mob.RequestAreaMoveFlag = 0
    end

    stopIndependent(row)
end

function herd.enterState(state, info, id)
    local row, em, role, holder = member(state, info)
    if not row then
        return false
    end

    if id == PREDATOR then
        return herd.startCheckHuntSuccess(state, info)
    end

    if moves(id) then
        local point, reason = launchPoint(state, em:get_field("Area"))
        if reason then
            return nil, reason
        end

        row.AreaMoveStartPointData = point
        row.IsFinishTakeOutHunt = false

        if role == NORMAL then
            local mob = row.Mob
            if friendMove(mob.AreaMoveType) then
                local condition = em:get_field("Conditions"):call(api.koyasi)
                if condition and condition:call(api.affected) then
                    condition:call(api.timeout)
                end
            elseif mob.AreaMoveType == HP_ZERO then
                mob.ForceGatherTime, mob.ForceGatherLimit = 0, hpDelay
            end
        end
    end

    if role == NORMAL and (moves(id) or id == MOVE_CHILD) then
        if holder:call(api.master) then
            row.Mob.IsBossChaseChildAreaMove = false
        end

        stopIndependent(row)
    end

    return true
end

local function leadBoss(state, slot, source)
    local leader, em, role = leaderFor(state, slot, source, true)
    if role == BOSS then
        return em, leader
    end
end

local function requestMove(mob, kind)
    mob.RequestAreaMoveFlag = mob.RequestAreaMoveFlag | (1 << (kind - 1))
end

function herd.exitState(state, info, id)
    local row, em, role, holder = member(state, info)
    if not row then
        return false
    end

    if not moves(id) and id ~= MOVE_CHILD then
        return true
    end

    row.AreaMoveStartPointData = nil
    row.IsCheckFormation = true

    if role == BOSS then
        row.Boss.IsStartAreaMove, row.Boss.IsEndAreaMoveFormation = false, false
        return true
    end

    local mob = row.Mob
    local previous = mob.AreaMoveType

    if holder:call(api.master) then
        changeMove(state, row, 0)
    end

    local area = em:get_field("Area")

    if friendMove(previous) then
        local lead = leadBoss(state, squadFor(state, em), em)
        if not lead then
            return true
        end

        local dest = lead:get_field("Area")
        local cur, pending = states(lead)
        if area:call(api.area) ~= dest:call(api.area) or moves(cur) or moves(pending) then
            requestMove(mob, CHASE)
        elseif holder:call(api.master) and
            (cur == MOVE_CHILD or pending == MOVE_CHILD or area:call(api.child) ~= dest:call(api.childTarget)) then
            mob.IsBossChaseChildAreaMove = true
        end
    elseif previous == HP_ZERO then
        local home = nest(state)
        if not home then
            return nil, "Missing Araketa nest area"
        end

        if area:call(api.area) == home then
            mob.IsProhibitScheduleAreaMove = true
        end
    end

    return true
end

local function sameArea(em, other)
    local a = em:get_field("Area"):call(api.field)
    local b = other:get_field("Area"):call(api.field)
    return a and b and a:call(api.overlap, b)
end

local function checkFall(mob, lead)
    if not lead then
        return
    end

    local cur, pending = states(lead)
    local fallen = cur == DEAD or cur == CAPTURE or cur == REPOP
        or pending == DEAD or pending == CAPTURE or pending == REPOP
    if fallen and not mob.IsBossDieOrCapture then
        requestMove(mob, DIE)
    end

    mob.IsBossDieOrCapture = fallen
end

-- 0x4862c0 tests requests in enum order. Failed requests are consumed.
local function decideMove(state, row, em, lead)
    local mob = row.Mob
    if mob.AreaMoveType ~= 0 or mob.RequestAreaMoveFlag == 0 or areaMove(em) then
        return
    end

    local area = em:get_field("Area")

    for kind = FORCE_GATHER, ABNORMAL do
        local mask = 1 << (kind - 1)
        if mob.RequestAreaMoveFlag & mask ~= 0 then
            mob.RequestAreaMoveFlag = mob.RequestAreaMoveFlag & ~mask
            local enable

            if friendMove(kind) then
                enable = not lead or not sameArea(em, lead)
                if enable then
                    mob.ForceGatherTime = nil
                end
            elseif kind == CHASE then
                local target = lead and lead:get_field("Area")
                enable = not target or target:call(api.destination) ~= area:call(api.area)
                    or target:call(api.child) ~= area:call(api.child)
            elseif kind == ABNORMAL then
                local home = nest(state)
                if not home then
                    return nil, "Missing Araketa nest area"
                end

                enable = area:call(api.area) ~= home
            else
                enable = lead and sameArea(em, lead)
            end

            if enable then
                changeMove(state, row, kind)
                mob.IsProhibitScheduleAreaMove = false
                break
            end
        end
    end
end

local function queueCall(state, mob, key, list, kind)
    local source, sender = detectorOwner(state, key)
    if not source or not member(state, sender) then
        return false
    end

    if list then
        list = refs.hold(list)
    end

    releaseCall(state, mob)
    mob.FriendCallSender = key
    mob.FriendCallCombatTargetList = list
    state.calls[mob] = list
    requestMove(mob, kind)
    return true
end

local function consume(state, row, em, holder, attr, kind)
    if kind == FRIEND_CALL then
        queueCall(state, row.Mob, attr:call(api.owner), attr:get_field("CombatTargetList"), FORCE_GATHER)
        em:call(api.flag, FORCE_COMBAT)
        return true
    end

    if areaMove(em) then
        return false
    end

    em:get_field("Group"):set_field("FollowTargetKey", attr:call(api.owner))
    state.manager:call(api.recalc, holder, RETURN_HOME, false, true, false)
    em:get_field("Area"):call(api.selfMove)
    row.RequestUniqueInterruptType = 6
    return true
end

-- 0x46e910 and 0x4867f0 consume queued results after isReceiveDetector.
local function detections(state, row, em, holder, kind)
    local detector = em:get_field("Detector")
    local last = detector:get_field("_ResultJointIndex")
    if last < 0 then
        return
    end

    local joints = detector:get_field("_ResultJoints")
    local index = em:get_field("Basic"):get_field("SystemIndex")
    local expired = {}

    for i = 0, math.min(last, arrays.length(joints) - 1) do
        local joint = arrays.entry(joints, i)
        if not joint then
            break
        end

        local attr = joint:call(api.joint)
        local td = attr and attr:get_type_definition()
        if td and ((kind == FRIEND_CALL and td:is_a("app.cEnemyNoticeFriendCallDetectorAttribute"))
            or (kind == TAKEOUT and td:is_a("app.cEnemyNoticeTakeoutDetectorAttribute"))) then
            local executed = attr:get_field("IsExecutedEnemyArray")
            assert(index >= 0 and index < arrays.length(executed), "Missing Araketa detector index")

            if attr:call(api.over) then
                executed[index] = true
                expired[#expired + 1] = i
            elseif consume(state, row, em, holder, attr, kind) then
                executed[index] = true
                local hash = attr:call(api.hash)
                if hash and hash:get_field("_HasValue") then
                    detector:call(api.addHash, kind, hash:get_field("_Value"))
                end
            else
                attr:call(api.decrement)
            end
        end
    end

    for _, i in ipairs(expired) do
        joints:call("Set", i, nil)
    end
end

local function updateFriendCall(state, mob, em, holder)
    local key = mob.FriendCallSender
    if not key or not friendMove(mob.AreaMoveType) or not areaMove(em) then
        return
    end

    local source, sender = detectorOwner(state, key)
    if not source or not member(state, sender) or not sameArea(em, source) then
        return
    end

    local targets = mob.FriendCallCombatTargetList
    local combat = em:get_field("Combat")

    for i = 0, targets and arrays.length(targets) - 1 or -1 do
        local target = arrays.entry(targets, i)
        local category = target:get_field("Category")
        if target:get_field("UniqueIndex") >= 0 and category ~= -1 and category ~= ENEMY then
            combat:call(api.combat, accessKey(state, target), holder, false)
        end
    end

    releaseCall(state, mob)
end

local function hateList(lead)
    local opt = sdk.create_instance("app.cEmModuleCombat.cFetchHateTargetOption")
    opt:set_field("IsIgnoreEm", true)
    opt:set_field("IsReadOnly", true)
    local targets = lead:get_field("Combat"):call(api.hate, opt)
    return targets or arrays.create("app.TARGET_ACCESS_KEY", 0)
end

local function expireGather(state, mob, em, lead, leader)
    if areaMove(em) then
        return
    end

    if lead then
        local actor = leader:call(api.character)
        if not actor or not actor:call(api.live) then
            return
        end

        local key = state.makeKey:call(nil, actor)
        if not queueCall(state, mob, key, hateList(lead), HP_TIMER) then
            return
        end
    end

    mob.ForceGatherTime = nil
end

local function updateTransition(row, em, slot)
    local mob = row.Mob
    if not (slot and slot.boss) and (mob.AreaMoveType < FORCE_GATHER or mob.AreaMoveType > CHASE) then
        return
    end

    local transition = em:get_field("Area"):call(api.transition)
    if transition == mob.IsTransitionAreaMove then
        return
    end

    mob.IsTransitionAreaMove = transition

    if not transition or row.RequestUniqueInterruptType ~= 0 or row.CurrentUniqueInterruptType ~= 0
        or areaMove(em) or em:get_field("AIStateManager"):call(api.anyInterrupt, true) then
        return
    end

    local cur, pending = states(em)

    if combatState(em) then
        row.RequestUniqueInterruptType = 6
    elseif cur == LIFE or pending == LIFE then
        row.RequestUniqueInterruptType = 7
    end
end

-- 0x486a80 maps the movement request to a beta schedule.
local function scheduleType(state, mob, em)
    local kind = mob.AreaMoveType
    if friendMove(kind) then
        return FRIEND_ROUTE
    end

    if kind == CHASE then
        return BOSS_CHASE
    end

    if kind == DIE then
        return LEAVE_SQUAD
    end

    if kind == HP_ZERO then
        local home = nest(state)
        if not home then
            return nil, "Missing Araketa nest area"
        end

        return em:get_field("Area"):call(api.area) == home and LEAVE_HOME or HOME
    end

    if kind == ABNORMAL then
        return HOME
    end
end

local pending = {}

local function scheduleOwner(row, state)
    local data = state.schedules[row]
    if not data then
        data = {}
        state.schedules[row] = data
    end

    return data
end

local function releaseSchedule(data)
    if data.arg then
        data.arg:release()
    end

    if data.route then
        data.route:release()
    end

    if data.active then
        data.active:release()
    end
end

function herd.removeMember(state, row)
    if not state or state.closed or not row or row.owner ~= state.token then
        return false
    end

    releaseCall(state, row.Mob)
    local data = state.schedules[row]
    if data then
        releaseSchedule(data)
        state.schedules[row] = nil
    end

    row.owner = nil
    return true
end

function schedules.release(state)
    for _, data in pairs(state.schedules) do
        releaseSchedule(data)
    end

    state.schedules = nil
end

-- Base 0x494000f copies the assigned schedule's relay list into the active area move.
function schedules.applied(state, row, em)
    local area = em:get_field("Area")
    local kind = area:call(api.calc)
    local data = state.schedules[row]
    if (kind ~= FRIEND_ROUTE and kind ~= DETACHED_ROUTE) or not data then
        return kind
    end

    local move = area:call(api.schedule)
    local relays = move and move:call(api.relays)
    if data.route and same(relays, data.route:call(api.routeList)) then
        return data.routeKind
    end

    if same(relays, data.active) then
        return data.activeKind
    end

    return kind
end

local function rememberSchedule(plan, list)
    local data = plan.data
    local move = plan.area:call(api.schedule)
    local relays = move and move:call(api.relays)

    if data.route then
        if same(relays, data.route:call(api.routeList)) then
            if data.active then
                data.active:release()
            end

            data.active, data.activeKind = relays:add_ref(), data.routeKind
        end

        data.route:release()
        data.route = nil
    end

    local route = list:call(api.queued) or list:call(api.running)
    local marker = plan.kind == FRIEND_ROUTE and FRIEND_ROUTE or DETACHED_ROUTE
    if route and route:call(api.calcType) == marker then
        data.route, data.routeKind = route:add_ref(), plan.kind
    end
end

local function calcType(plan, schedule)
    local kind = schedule and schedule:call(api.calcType)
    if (kind == FRIEND_ROUTE or kind == DETACHED_ROUTE) and same(schedule, plan.data.route) then
        return plan.data.routeKind
    end

    return kind
end

local function destination(plan)
    local state, area, kind = plan.state, plan.area, plan.kind
    local stage = area:call(api.areaStage)

    if kind == LEAVE_SQUAD then
        return true
    end

    if kind == FRIEND_ROUTE then
        local source, sender = detectorOwner(state, plan.row.Mob.FriendCallSender)
        if source and member(state, sender) then
            local other = source:get_field("Area")
            return true, other:call(api.areaStage), other:call(api.area)
        end

        return false
    end

    if kind == BOSS_CHASE then
        local _, em = member(state, herd.leader(state, plan.info, true))
        if em then
            return true, stage, em:get_field("Area"):call(api.destination)
        end

        return false
    end

    if kind == HOME then
        return true, stage, assert(nest(state), "Missing Araketa nest")
    end

    local anchors = state.locale and state.locale.action_anchors
    return true, stage, assert(anchors and anchors._MobOnlyHpLeaveHomeAreaNo, "Missing Araketa departure area")
end

-- 0x6619e0 checks the requested environment before looking at the other home ranges.
local function homeRange(plan, info, stage)
    local env = plan.state.env:call(nil, stage, info:get_field("_ObjectiveManager"))
    local ranges = info:get_field("_RefHomeRange"):get_field("_HomeRangeArray")

    if env == -1 then
        env = 0
    end

    assert(env >= 0 and env < arrays.length(ranges), "Unknown Araketa home range")
    local home = arrays.entry(ranges, env)
    local count = home:call(api.homeCount, stage)
    if count <= 0 then
        for i = 0, 2 do
            local other = arrays.entry(ranges, i)
            local n = other:call(api.homeCount, stage)
            if n > count then
                env, home, count = i, other, n
            end
        end
    end

    return env, home
end

local function routeArgs(plan, info, stage, target)
    local state, area = plan.state, plan.area
    local arg = sdk.create_instance("app.mcEnemyAreaMoveCoordinator.cScheduleCalcArg")
    arg:call(api.buildArg)

    local category = info:get_field("Category")
    local speed = category == COMBAT_ROUTE and "_MoveSpeedCombat" or "_MoveSpeedLife"
    arg:set_field("CalcType", FRIEND_ROUTE)
    arg:set_field("EmID", state.id)
    arg:set_field("MoveCategory", category)
    arg:set_field("UseFixedRouteBit", info:get_field("_CommonData"):get_field("_UseFixedRouteBit"))
    arg:set_field("MoveSpeed", info:get_field(speed))
    arg:set_field("Objective", SOMEHOW)
    arg:set_field("IsCanAreaMove", true)
    arg:set_field("StopMoveRangeAreaCombatNum", -1)
    arg:set_field("IsRestartObjectiveValueAfterRecalc", false)
    arg:set_field("PatternData", info:get_field("_PatternData"))

    local field = area:call(api.areaStage)
    local useScheduled = state.scheduled:call(nil, plan.holder, FRIEND_ROUTE)
    arg:call(api.setStart, useScheduled and (field << 8 | area:call(api.destination)) or area:call(api.startArea))
    arg:set_field("UseScheduledAreaAsStartArea", useScheduled)
    local env, home = homeRange(plan, info, field)
    arg:set_field("EnvType", env)
    arg:set_field("HomeRange", home)
    arg:call(api.ignore, area:call(api.previousArea))

    if target then
        arg:call(api.setTarget, stage << 8 | target)

        if target >= 0 and target < 32 then
            local disabled = state.disabled:call(nil, field)
            assert(disabled & (1 << target) == 0, "Araketa target blocked by story")
        end
    end

    return arg
end

local function reference(value)
    local ptr = value:address()
    return type(ptr) == "number" and sdk.to_ptr(ptr) or ptr
end

local function buildRoute(plan, arg)
    local state = plan.state
    local out = ValueType.new(state.output)
    out:write_qword(0, 0)
    local ptr = reference(out)

    assert(sdk.to_valuetype(ptr, "System.UInt64"):read_qword(0) == 0, "Araketa schedule output unavailable")

    if not state.routeBuilder:call(nil, arg, plan.holder, ptr) then
        return
    end

    local address = out:read_qword(0)
    local route = address ~= 0 and sdk.to_managed_object(sdk.to_ptr(address))
    assert(route and route:get_type_definition():is_a("app.mcEnemyAreaMoveCoordinator.cSchedule"), "Invalid Araketa route")
    return route
end

-- 0x973c710 indexes a 35-entry priority array. All five beta modes use priority 3.
local function detached(plan, info)
    local data = plan.data
    local arg = info:get_field("RecalcArg")
    local changed = arg and arg:get_field("CalcType") == FRIEND_ROUTE
        and (same(data.arg, arg) and data.kind or FRIEND_ROUTE) ~= plan.kind
    if not info:call(api.eligible, FRIEND_ROUTE, false, changed == true, false) then
        return false
    end

    if plan.kind == LEAVE_SQUAD then
        info:call(api.switchCombat, true)
    end

    local available, stage, target = destination(plan)
    if not available then
        return false
    end

    local nextArg = routeArgs(plan, info, stage, target)
    info:set_field("RecalcArg", nextArg)

    if data.arg then
        data.arg:release()
    end

    data.arg, data.kind = nextArg:add_ref(), plan.kind
    local route = buildRoute(plan, nextArg)
    if not route then
        return false
    end

    -- Only mark the completed route. 0x4671c5d applies a friend-only transition on arrival.
    if plan.kind ~= FRIEND_ROUTE then
        route:call(api.setCalcType, DETACHED_ROUTE)
    end

    local list = info:get_field("ScheduleList")
    list:call(api.clearSchedule)
    info:call(api.onRecalc, route, false)
    rememberSchedule(plan, list)
    return true
end

local function matchRequest(args)
    if not next(pending) or sdk.to_int64(args[3]) & 0xffffffff ~= FRIEND_ROUTE then
        return
    end

    local info = sdk.to_managed_object(args[2])
    local holder = info and info:get_field("OwnerContext")
    local plan = holder and pending[holder:get_address()]
    if not plan or plan.seen or not herd.owns(plan.state) or not same(holder, plan.holder)
        or info:get_field("_EmID") ~= plan.state.id then
        return
    end

    plan.seen = true
    local ok, success = pcall(detached, plan, info)
    if not ok then
        plan.reason = success
    end

    thread.get_hook_storage().result = ok and success and 1 or 0
    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function routeActor(holder)
    if not holder or not next(active) then
        return
    end

    local em = holder:call(api.em)
    local state = em and em:get_field("Basic") and active[em:call(api.id)]
    if state and herd.owns(state) then
        local info = state.manager:call(api.find, em:call(api.system))
        local row, _, _, actor = member(state, info)
        if same(actor, holder) then
            return state, row, em
        end
    end
end

local function leaving(holder)
    local state, row, em = routeActor(holder)
    return row and schedules.applied(state, row, em) == LEAVE_SQUAD
end

-- Beta 0x471df5 gets the caller through a virtual. Base 0x5cca97e only admits Em0002.
local function friendGoal(args)
    if not next(active) then
        return
    end

    local state, row, em = routeActor(sdk.to_managed_object(args[2]))
    local data = row and state.schedules[row]
    if not data or data.routeKind ~= FRIEND_ROUTE or not same(data.route, sdk.to_managed_object(args[3])) then
        return
    end

    local supplied = sdk.to_valuetype(args[4], "System.Nullable`1<via.vec3>")
    if not supplied or supplied:get_field("_HasValue") then
        return
    end

    local area = em:get_field("Area")
    local previous = area:get_field("_PrevMoveCondition")
    if previous and previous:call(api.overrideGoal):get_field("_HasValue") then
        return
    end

    local source, sender = detectorOwner(state, row.Mob.FriendCallSender)
    local _, _, _, actor = member(state, sender)
    if source and actor then
        area:call(api.schedule):call(api.goalPos, actor:call(api.position))
    end

    return sdk.PreHookResult.SKIP_ORIGINAL
end

function schedules.hook()
    flight.install(active, routeActor, fail)

    sdk.hook(method(common.detached), matchRequest, function(value)
        local result = thread.get_hook_storage().result
        return result and sdk.to_ptr(result) or value
    end)

    core.shared_pre(common.goal[1], api.goal, friendGoal)

    sdk.hook(method(common.cancel), function(args)
        if next(active) and leaving(sdk.to_managed_object(args[2])) then
            thread.get_hook_storage().leaving = true
        end
    end, function(value)

        if thread.get_hook_storage().leaving and sdk.to_int64(value) & 0xffffffff == ACCEPT_BOTH then
            return sdk.to_ptr(ACCEPT_EM)
        end

        return value
    end)

    sdk.hook(method(common.caution), function(args)
        if next(active) then
            local actor = sdk.to_managed_object(args[2])
            if actor and leaving(actor:call(api.aiContext)) then
                thread.get_hook_storage().leaving = true
            end
        end
    end, function(value)

        return thread.get_hook_storage().leaving and sdk.to_ptr(1) or value
    end)
end

local function recalculate(state, info, kind, row, em, holder)
    local area, manager = em:get_field("Area"), state.manager
    local current = manager:call(api.activeRoute, holder, false)
    if not current then
        area:call(api.forceEnd, holder, true, false)
        return true
    end

    local plan = {
        state = state,
        info = info,
        kind = kind,
        row = row,
        area = area,
        holder = holder,
        data = scheduleOwner(row, state),
    }

    local key = holder:get_address()
    if pending[key] or calcType(plan, current) == kind then
        return true
    end

    pending[key] = plan
    state.depth = state.depth + 1
    local ok, applied = pcall(manager.call, manager, api.recalc, holder, FRIEND_ROUTE, false, false, false)
    state.depth = state.depth - 1
    pending[key] = nil

    if not ok then
        return nil, applied
    end

    if plan.reason or not plan.seen then
        return nil, plan.reason or "Missing Araketa detached schedule hook"
    end

    if not applied and calcType(plan, manager:call(api.activeRoute, holder, true)) == kind then
        manager:call(api.sameCategory, holder, false, true, true)
    end

    return true
end

local function updateMove(state, info, row, em, holder, slot)
    local mob = row.Mob
    if mob.AreaMoveType == 0 or not holder:call(api.master) then
        return true
    end

    if mob.AreaMoveType == DIE then
        em:call(api.flag, DISABLE_STAY)
    end

    local cur, pending = states(em)
    if cur == MOVE_COMBAT or cur == MOVE_CHILD or pending == MOVE_COMBAT or pending == MOVE_CHILD then
        return true
    end

    local kind, reason = scheduleType(state, mob, em)
    if not kind then
        return nil, reason
    end

    local group = em:get_field("Group")
    if not group:call(api.isolated) then
        group:call(api.forceIsolation)
        return true
    end

    if slot and slot.squad:call(api.count) > 1 then
        return true
    end

    return recalculate(state, info, kind, row, em, holder)
end

function herd.updateBegin(state, info, deltaFrames)
    local row, em, role, holder = member(state, info)
    if not row or type(deltaFrames) ~= "number" or not (deltaFrames >= 0 and deltaFrames < math.huge) then
        return false
    end

    local dt = float(float(deltaFrames) * seconds)

    if role == BOSS then
        return updateBoss(row, dt)
    end

    local mob = row.Mob

    if em:get_field("IsMainTarget") then
        em:get_field("Group"):call(api.forceIsolation)
        stopIndependent(row)
        mob.ForceGatherTime = nil
        return true
    end

    local slot = squadFor(state, em)
    updateTransition(row, em, slot)
    detections(state, row, em, holder, TAKEOUT)
    detections(state, row, em, holder, FRIEND_CALL)
    updateFriendCall(state, mob, em, holder)
    local lead, leader = leadBoss(state, slot, em)
    checkFall(mob, lead)
    local action = mob.IndependentActionInfo
    if action.IsEnabled and action.Time then
        action.Time = tick(action.Time, independentDelay, dt)
        if not action.Time then
            stopIndependent(row)

            if not em:get_field("AIStateManager"):call(api.anyInterrupt, true) then
                row.RequestUniqueInterruptType = INDEPENDENT_END
            end
        end
    end

    if mob.ForceGatherTime then
        mob.ForceGatherTime = float(mob.ForceGatherTime + dt)
        if mob.ForceGatherTime >= mob.ForceGatherLimit then
            expireGather(state, mob, em, lead, leader)
        end
    end

    if row.CurrentUniqueInterruptType == ASSIST then
        local conditions = em:get_field("Conditions")

        for _, id in ipairs({BLOCK, BLOCK_NPC, RIDE}) do
            conditions:call(api.condition, id):call(api.disable)
        end
    end

    if holder:call(api.master) then
        local _, reason = decideMove(state, row, em, lead)
        if reason then
            return nil, reason
        end
    end

    local ok, reason = updateMove(state, info, row, em, holder, slot)

    if mob.IsProhibitScheduleAreaMove then
        em:call(api.flag, DISABLE_MOVE)
    end

    return ok, reason
end

local orders = {}

local function optional(v)
    if v and v:get_field("_HasValue") then
        return v:get_field("_Value")
    end
end

local function addVector(a, b)
    return Vector3f.new(float(a.x + b.x), float(a.y + b.y), float(a.z + b.z))
end

local function subtractVector(a, b)
    return Vector3f.new(float(a.x - b.x), float(a.y - b.y), float(a.z - b.z))
end

local function pointDistance(a, b)
    return float(float(square(a.x, b.x) + square(a.y, b.y)) + square(a.z, b.z))
end

local function horizontal(v)
    local length = float(math.sqrt(float(square(v.x, 0) + square(v.z, 0))))
    local factor = length < 1.1920928955078125e-7 and 1 or float(1 / length)
    return Vector3f.new(float(v.x * factor), 0, float(v.z * factor))
end

local function facing(state, a, b)
    return state.arc:call(nil, Vector3f.new(0, 0, 1), horizontal(subtractVector(b, a)))
end

function herd.squadMobs(state, info, bossOnly)
    local slot, _, _, role = instance(state, info)
    if not slot or (bossOnly and role ~= BOSS) then
        return
    end

    local followers = {}

    each(slot, function(actor, row, em, actorRole)
        if actorRole == NORMAL and actor:call(api.valid) and not em:get_field("IsMainTarget") then
            followers[#followers + 1] = { info = actor, row = row, em = em, holder = actor:call(api.context) }
        end
    end)

    return followers
end

function orders.followers(state, info)
    return herd.squadMobs(state, info, true)
end

-- 0x5c959d0 tests area moves after selecting the nearest member.
function herd.mobNear(state, info, eligible)
    local members = herd.squadMobs(state, info)
    if not members then
        return
    end

    local origin = info:call(api.context):call(api.position)
    local nearest, best = nil, 3.4028234663852886e38

    for _, candidate in ipairs(members) do
        if eligible(candidate.em, candidate.info:call(api.character)) then
            local distance = pointDistance(origin, candidate.holder:call(api.position))
            if distance < best then
                nearest, best = candidate.info, distance
            end
        end
    end

    return nearest
end

-- 0x5d37c40, 0x5d37e10 and 0x5d38080 include the pending AI state.
function orders.ready(state, follower, pos, kind)
    local row, em = follower.row, follower.em
    local ai = em:get_field("AIStateManager")
    if not combatState(em) or ai:call(api.damageInterrupt, DAMAGE, true) or ai:call(api.anyInterrupt, true)
        or ai:call(api.interrupted) == AI_UNIQUE or row.RequestUniqueInterruptType == kind
        or row.CurrentUniqueInterruptType == kind then
        return false
    end

    if kind == ASSIST and (row.CurrentUniqueInterruptType == INDEPENDENT_END or row.Mob.IndependentActionInfo.IsEnabled) then
        return false
    end

    local params = species(state)
    local xz = kind == ASSIST and params._MobAssistAttackEnableRangeXZ or params._SpecialAttackEnableRangeXZ
    local y = kind == ASSIST and params._MobAssistAttackEnableRangeY or params._SpecialAttackEnableRangeY
    local other = follower.holder:call(api.position)
    return float(square(pos.x, other.x) + square(pos.z, other.z)) <= xz * xz and math.abs(float(pos.y - other.y)) <= y
end

function orders.leader(state, info)
    if isBoss(state, info) then
        return boss(state, info)
    end

    return boss(state, herd.leader(state, info))
end

function herd.getAssistAttackResult(state, info)
    local lead = orders.leader(state, info)
    return lead and lead.AssistAttackResult or 0
end

function herd.getSpecialAttackCirclingResult(state, info)
    local lead = orders.leader(state, info)
    return lead and lead.SpecialAttackCirclingInfo.Result or 0
end

function herd.getSpecialAttackDiveResult(state, info)
    local lead = orders.leader(state, info)
    return lead and lead.SpecialAttackDiveInfo.Result or 0
end

function herd.getSpecialAttackCirclingInfo(state, info)
    local lead = orders.leader(state, info)
    local circle = lead and lead.SpecialAttackCirclingInfo
    if circle and circle.IsEnable then
        return circle
    end
end

function herd.getSpecialAttackDiveInfo(state, info)
    local lead = orders.leader(state, info)
    return lead and lead.SpecialAttackDiveInfo
end

function herd.checkSpecialAttackCirclingTurnStart(state, info)
    local _, _, _, holder = member(state, info)
    if not holder or not holder:call(api.master) then
        return false
    end

    local circle = herd.getSpecialAttackCirclingInfo(state, info)
    return not circle or circle.IsStartTurn or circle.Result == 2
end

function herd.checkSpecialAttackDiveStart(state, info)
    local _, _, _, holder = member(state, info)
    if not holder or not holder:call(api.master) then
        return false
    end

    local dive = herd.getSpecialAttackDiveInfo(state, info)
    return dive ~= nil and (dive.Result == 1 or dive.Result == 2)
end

function herd.startSpecialAttackCirclingTurn(state, info)
    local row, em, role = member(state, info)
    if role ~= BOSS then
        return false
    end

    local circle = row.Boss.SpecialAttackCirclingInfo
    local dest = em:get_field("ActionArgument"):get_field("SecondDestination")
    circle.IsStartTurn = true
    circle.TakeOffActionStartTargetPos = optional(dest:call(api.destinationPos))
    return true
end

function herd.startSpecialAttackCirclingAttack(state, info)
    local lead = boss(state, info)
    if lead then
        lead.SpecialAttackCirclingInfo.Result = 1
        return true
    end

    return false
end

function herd.startSpecialAttackDiveAttack(state, info)
    local lead = boss(state, info)
    if lead then
        lead.SpecialAttackDiveInfo.Result = 1
        return true
    end

    return false
end

function herd.addRequestAssistAttackInfo(state, info, point, attack, wait, x, z)
    local lead = boss(state, info)
    if not lead then
        return false
    end

    local order = assistInfo()
    order.PointType, order.AttackType = point, attack
    order.WaitTimeSec, order.TargetOffsetX, order.TargetOffsetZ = wait, x, z
    local list = lead.RequestAssistAttackInfoList
    list[#list + 1] = order
    return true
end

function herd.isEnableAssistAttack(state, info)
    local squad = orders.followers(state, info)
    if not squad then
        return false
    end

    local pos = info:call(api.context):call(api.position)

    for _, follower in ipairs(squad) do
        if orders.ready(state, follower, pos, ASSIST) then
            local ok, result = herd.calcOffsetTarget(state, follower.info, 1, Vector3f.new(0, 0, 0), false)
            if ok == nil then
                return nil, result
            end

            if ok then
                return true
            end
        end
    end

    return false
end

function herd.convertAssistAttackTargetPos(state, info, point)
    local row = member(state, info)
    if not row then
        return
    end

    local order = row.Mob.AssistAttackInfo
    if row.CurrentUniqueInterruptType ~= ASSIST or not order.IsEnabled then
        return point
    end

    local rot = facing(state, order.BossPos, point)
    local offset = Vector3f.new(order.TargetOffsetX, 0, order.TargetOffsetZ)
    return addVector(point, state.rotate:call(nil, offset, rot))
end

function orders.assign(follower, pos, order)
    order.BossPos = Vector3f.new(pos.x, pos.y, pos.z)
    order.IsEnabled = true
    follower.row.Mob.AssistAttackInfo = order
    follower.row.RequestUniqueInterruptType = ASSIST
end

function orders.match(state, squad, pos, list, independent)
    for i = #list, 1, -1 do
        local order = list[i]

        for _, follower in ipairs(squad) do
            local matches

            if independent then
                matches = follower.row.CurrentUniqueInterruptType == INDEPENDENT_END
                    or follower.row.Mob.IndependentActionInfo.IsEnabled
            else
                matches = herd.getOffsetPointType(state, follower.info) == order.PointType
            end

            if matches and orders.ready(state, follower, pos, ASSIST) then
                orders.assign(follower, pos, order)
                table.remove(list, i)
                break
            end
        end
    end
end

-- 0x5d38510 uses the rotated assist point, then takes the first minimum in squad order.
function orders.nearest(state, info, em, holder, squad, pos, list)
    local target = optional(em:get_field("Target"):call(api.targetPos, FIRST, false))

    for i = #list, 1, -1 do
        local order = list[i]
        local offset = herd.getOffsetPos(state, info, 1, order.PointType, false, false)
        if offset then
            local rot = target and facing(state, pos, target) or holder:call(api.rotation)
            local point = addVector(pos, state.rotate:call(nil, offset, rot))
            local nearest, best = nil, 3.4028234663852886e38

            for _, follower in ipairs(squad) do
                if orders.ready(state, follower, pos, ASSIST) then
                    local dist = pointDistance(point, follower.holder:call(api.position))
                    if dist < best then
                        nearest, best = follower, dist
                    end
                end
            end

            if nearest then
                orders.assign(nearest, pos, order)
            end
        end
    end
end

function herd.requestAssistAttack(state, info)
    local squad = orders.followers(state, info)
    if not squad then
        return false
    end

    local row, em, _, holder = member(state, info)
    local list = row.Boss.RequestAssistAttackInfoList
    local pos = holder:call(api.position)

    if em:call(api.legend) == LEGEND then
        orders.match(state, squad, pos, list, true)
    end

    orders.match(state, squad, pos, list, false)
    orders.nearest(state, info, em, holder, squad, pos, list)

    for i = #list, 1, -1 do
        list[i] = nil
    end

    return true
end

function orders.dispatch(state, info, holder, kind)
    local squad = orders.followers(state, info)
    if not squad then
        return false
    end

    local pos = holder:call(api.position)

    for _, follower in ipairs(squad) do
        if orders.ready(state, follower, pos, kind) then
            follower.row.RequestUniqueInterruptType = kind
        end
    end

    return true
end

-- 0x5d3832d and base 0x43dfa39 use the same interned joint name.
function orders.sendFriendCall(state, info, count)
    local _, em, _, holder = member(state, info)
    if not holder:call(api.master) then
        return true
    end

    local attr = sdk.create_instance("app.cEnemyNoticeFriendCallDetectorAttribute", true)
    attr:call(api.friendAttribute, holder, hateList(em), FRIEND_NONE, state.id, 0, count)
    em:get_field("Detector"):call(api.register, "root", Vector3f.new(0, 0, 0), attr)
    return true
end

-- 0x5d37400 uses CALL_TYPE. FORCE_GATHER occupies slot 3 and SPECIAL_DIVE occupies slot 4.
function herd.requestCall(state, info, kind, flag)
    local row, em, role, holder = member(state, info)
    if role ~= BOSS then
        return false
    end

    local lead = row.Boss

    if kind == 1 then
        if not flag then
            lead.AssistAttackResult = 0
            return herd.requestAssistAttack(state, info)
        end

        return false
    end

    local ok = not em:get_field("Hit"):call(api.hasDamage)
        and not em:get_field("AIStateManager"):call(api.damageInterrupt, DAMAGE, true) and combatState(em)

    if kind == 3 then
        if not flag or not ok then
            return false
        end

        orders.sendFriendCall(state, info, lead.ForceGatherCallNum)
    elseif kind == 2 or kind == 4 then
        local attack = kind == 2 and lead.SpecialAttackCirclingInfo or lead.SpecialAttackDiveInfo

        if not ok then
            attack.Result = 2
            return false
        end

        local request = kind == 2 and CIRCLING or DIVE

        if not flag then
            attack.Result = 0

            if request == CIRCLING then
                attack.IsEnable, attack.IsStartTurn, attack.Data = false, false, nil
                attack.CallActionStartTargetPos, attack.TakeOffActionStartTargetPos, attack.StartAxisZ = nil, nil, nil

                local done, reason = orders.setupCircling(state, info, attack)
                if not done then
                    return done, reason
                end
            end

            return orders.dispatch(state, info, holder, request)
        end

        row.RequestUniqueInterruptType = request
    else
        return false
    end

    em:call(api.flag, DISABLE_DAMAGE)
    em:call(api.flag, DISABLE_DIE)
    em:call(api.flag, DISABLE_CONST)
    em:call(api.flag, DISABLE_MOVE)
    return true
end

local terrain = {}

function terrain.position(values)
    return Vector3f.new(values[1], values[2], values[3])
end

-- getOverwriteNavSafePos uses the lead squad's raw circle data at 0x158f03a.
function herd.navCircleCenter(state, info)
    local row, _, role = member(state, info)
    if not row then
        return
    end

    local leader = role == BOSS and row.Boss or boss(state, herd.leader(state, info, true))
    local circle = leader and leader.SpecialAttackCirclingInfo
    local data = circle and circle.Data
    if data then
        return terrain.position(data._AreaCenterPos)
    end
end

function terrain.ray(start, stop, back)
    local manager = sdk.get_managed_singleton("app.AppRaycastManager")
    local query = manager:call(api.query, TERRAIN)

    if back then
        query:call(api.option, BACK_FACE)
    end

    local hits = manager:call(api.cast, query, start, stop, nil)
    if hits and hits:call(api.contacts) > 0 then
        return hits
    end
end

function terrain.wall(state, manager, cell, point, range, distance)
    local wall = ValueType.new(state.wall)
    if not manager:call(api.wall, reference(wall), reference(cell)) then
        return point, false
    end

    local dist = wall:get_field("_Data"):get_field("_Dist")
    if dist >= 0 and dist <= range then
        local direction = wall:get_field("_RayDir")
        local amount = float(distance - dist)
        point = subtractVector(point, Vector3f.new(float(direction.x * amount), float(direction.y * amount), float(direction.z * amount)))
    end

    return point, true
end

function terrain.probe(state, manager, cell, point, depth)
    local callback = ValueType.new(state.output)
    callback:write_qword(0, 0)
    return manager:call(api.down, reference(cell), point, depth, reference(callback))
end

-- 0x94f3f10 starts the downward probe two units above the requested offset.
function terrain.down(state, manager, cell, point, depth)
    local origin = Vector3f.new(point.x, float(point.y + 2), point.z)
    if not terrain.probe(state, manager, cell, origin, depth) then
        return false
    end

    return manager:call(api.dynamic, reference(cell), 4) == false
end

function terrain.check(state, data, point, height)
    local manager = sdk.get_managed_singleton("app.VoxelManager2"):call(api.voxels)
    local cell = ValueType.new(state.voxel)
    if not terrain.down(state, manager, cell, point, 30) then
        return
    end

    if data._IsCheckWall then
        local found
        point, found = terrain.wall(state, manager, cell, point, 5, 5)
        if found and not terrain.down(state, manager, cell, point, 30) then
            return
        end
    end

    if manager:call(api.voxel, reference(cell)) & 2 == 0 then
        return
    end

    local pos = cell:get_field("_Pos")

    if data._IsChangeHeightFromGround then
        point = Vector3f.new(point.x, float(pos.y + height), point.z)
    end

    if data._IsCheckCeiling then
        local ceiling = manager:call(api.ceiling, reference(cell))
        local max = float(pos.y + ceiling)
        if ceiling >= 0 and point.y > max then
            point = Vector3f.new(point.x, float(max - 2), point.z)
        end
    end

    return point
end

-- 0xe28ed0 anchors most offsets to the leader's live transform.
function terrain.offset(state, info, row, role, leader, kind, delta)
    local transform = terrain.activeTransform(leader)
    if not transform then
        return nil, "Missing Araketa leader transform"
    end

    local pos = transform:call(api.world)
    local holder = leader:call(api.context)
    local em = holder:call(api.em)
    local rot

    if kind == 2 then
        local circle = herd.getSpecialAttackCirclingInfo(state, info)
        if not circle then
            return delta
        end

        local point, reason = herd.getSpecialAttackCirclingTargetPos(state, info, false, SECOND)
        if not point then
            return nil, reason
        end

        pos = terrain.position(circle.Data._Pos)
        rot = facing(state, pos, point)
    elseif kind == 6 then
        local start = row.AreaMoveStartPointData
        if start then
            pos = terrain.position(start._Pos)

            if role == NORMAL then
                rot = state.arc:call(nil, Vector3f.new(0, 0, 1), terrain.position(start._Direction))
            end
        elseif role == NORMAL then
            rot = facing(state, pos, em:get_field("Area"):call(api.moveTarget))
        end
    else
        local target = optional(em:get_field("Target"):call(api.targetPos, FIRST, false))
        rot = target and facing(state, pos, target) or transform:call(api.rot)
    end

    return addVector(pos, rot and state.rotate:call(nil, delta, rot) or delta)
end

function terrain.resolve(state, info, row, role, leader, kind, data, insurance)
    local offset = herd.getOffsetPos(state, info, kind, nil, false, insurance)
    if not offset then
        return
    end

    local point, reason = terrain.offset(state, info, row, role, leader, kind, offset)
    if not point then
        return nil, reason
    end

    if data._IsCheckVoxel then
        point = terrain.check(state, data, point, offset.y)
        if not point then
            return
        end
    end

    if data._IsCheckRay and terrain.ray(info:call(api.context):call(api.position), point, true) then
        return
    end

    -- _IsCheckTornade: beta 0xe283f3 and 0xe2845d query ST106 search categories 43 and 46. GM901 and GM902 are not ported.
    return point
end

function terrain.circle(state, info, order)
    local point, _, valid = herd.getSpecialAttackCirclingTargetPos(state, info, false, order)
    return valid, point
end

function herd.calcOffsetTarget(state, info, kind, _, setTarget)
    local row, em, role = member(state, info)
    local zero = Vector3f.new(0, 0, 0)

    if not row or kind == 3 or kind == 5 or kind == 9 then
        return false, zero
    end

    local leader = herd.leader(state, info)
    if not isBoss(state, leader) then
        return false, zero
    end

    local data = herd.getOffsetData(state, info, kind)
    if not data then
        return nil, "Missing Araketa offset data"
    end

    local pos, reason = terrain.resolve(state, info, row, role, leader, kind, data, false)
    if not pos and not reason and data._IsUseInsuranceOffsetPos then
        pos, reason = terrain.resolve(state, info, row, role, leader, kind, data, true)
    end

    if reason then
        return nil, reason
    end

    if not pos then
        return false, zero
    end

    if setTarget then
        local _, err = herd.secondTarget(state, info, kind, leader, function(actor, order)
            return terrain.circle(state, actor, order)
        end)

        if err then
            return nil, err
        end

        local target = em:get_field("Target")
        target:call(api.point, pos, UNIQUE, core.nullable_vec3(nil), false, FIRST, ValueType.new(state.nullable), false)
    end

    return true, pos
end

local function specialData(state, areaNo)
    local anchors = state.locale and state.locale.action_anchors
    local zones = anchors and anchors._SpecialAttackAreaDataArray
    if not zones then
        return nil, "Missing Araketa circling zones"
    end

    for _, zone in ipairs(zones) do
        if zone._AreaNo == areaNo then
            return zone._EnableAreaDataArray
        end
    end
end

function terrain.findCircle(state, area, point)
    local zones, reason = specialData(state, area)
    if not zones then
        return nil, reason
    end

    for i, data in ipairs(zones) do
        local hex = data._Area
        local box = state.boxes[hex]
        if not box then
            if type(hex) ~= "string" or #hex ~= 160 or hex:find("[^%x]") then
                return nil, "Invalid Araketa circling volume"
            end

            box = ValueType.new(state.obb)

            for j = 1, 160, 8 do
                local bytes = hex:sub(j, j + 7):gsub("..", function(byte) return string.char(tonumber(byte, 16)) end)
                box:write_dword((j - 1) // 2, (string.unpack("<I4", bytes)))
            end

            state.boxes[hex] = box
        end

        if state.inside:call(nil, box, point) then
            return data, nil, i - 1
        end
    end
end

function terrain.inArea(state, point, area)
    local areas = state.manager:call(api.areaNumbers, point)
    for i = 0, arrays.length(areas) - 1 do
        if arrays.value(areas, i) == area then
            return true
        end
    end

    return false
end

function orders.specialReady(state, info, circling)
    local _, em, role, holder = member(state, info)
    local squad = role == BOSS and orders.followers(state, info)
    if not squad then
        return false
    end

    for _, follower in ipairs(squad) do
        if areaMove(follower.em) then
            return false
        end
    end

    local target = optional(em:get_field("Target"):call(api.targetPos, FIRST, false))
    local area = em:get_field("Area"):call(api.area)
    if not target or not terrain.inArea(state, target, area) then
        return false
    end

    if circling then
        local data, reason = terrain.findCircle(state, area, holder:call(api.position))
        if reason then
            return nil, reason
        end

        return data ~= nil
    end

    return true
end

function herd.isEnableSpecialAttackCircling(state, info)
    return orders.specialReady(state, info, true)
end

function herd.isEnableSpecialAttackDive(state, info)
    return orders.specialReady(state, info, false)
end

-- 0x5d38e40 uses offset row 2 and allocates all four positions even for smaller squads.
function orders.setupCircling(state, info, attack)
    local _, em, _, holder = member(state, info)
    local area = em:get_field("Area"):call(api.area)
    local data, reason, index = terrain.findCircle(state, area, holder:call(api.position))
    if reason then
        return nil, reason
    end

    if not data then
        return true
    end

    local offset = herd.getOffsetData(state, info, 2)
    if not offset or not offset._OffsetPointDataArray then
        return nil, "Missing Araketa circle offsets"
    end

    attack.IsEnable, attack.Data = true, data
    attack.AreaNo, attack.DataIndex = area, index
    local rot = state.arc:call(nil, Vector3f.new(0, 0, 1), terrain.position(data._Direction))
    local pos = terrain.position(data._Pos)

    for i = 1, 4 do
        local delta = terrain.position(offset._OffsetPointDataArray[i]._OffsetPos)
        attack.MobPosArray[i] = addVector(pos, state.rotate:call(nil, delta, rot))
    end

    local destination = em:get_field("ActionArgument"):get_field("Destination")
    local point = optional(destination:call(api.destinationPos))
    if point and terrain.inArea(state, point, area) then
        local voxels = sdk.get_managed_singleton("app.VoxelManager2"):call(api.voxels)
        if terrain.probe(state, voxels, ValueType.new(state.voxel), point, 100) then
            attack.CallActionStartTargetPos = point
        end
    end

    return true
end

function terrain.insurance(circle, point)
    if circle.CallActionStartTargetPos then
        return circle.CallActionStartTargetPos
    end

    local best = terrain.position(circle.Data._AreaCenterPos)
    local distance = pointDistance(best, point)

    for _, values in ipairs(circle.Data._InsurancePosArray or {}) do
        local candidate = terrain.position(values)
        local score = pointDistance(candidate, point)
        if score < distance then
            best, distance = candidate, score
        end
    end

    return best
end

function terrain.areaMovePos(state, em, areaNo)
    local area = em:get_field("Area")
    local stage = area:call(api.areaStage)
    local field = state.manager:call(api.fieldManager)
    return field:call(api.movePos, stage, areaNo or area:call(api.destination))
end

function terrain.actorPoint(state, source, order)
    local key = source:get_field("Target"):call(api.target, false, order)
    if not key or key:get_field("Category") == -1 or key:get_field("UniqueIndex") < 0 then
        return nil, false
    end

    local actor = state.getActor:call(nil, key)
    local object = actor and actor:call(api.gameObject)
    local transform = object and object:call(api.transform)
    if not transform then
        return nil, true
    end

    local lost = key:get_field("Category") == PLAYER and source:get_field("Combat"):call(api.lost, key, LOST)
    return transform:call(api.world), true, lost
end

-- 0xe29e00 returns a fallback flag by reference. A valid live target clears it.
function herd.getSpecialAttackCirclingTargetPos(state, info, _, order)
    local _, em = member(state, info)
    if not em then
        return nil, "Missing Araketa circling member"
    end

    local leader = herd.leader(state, info)
    local _, source, role = member(state, leader)
    local circle = role == BOSS and herd.getSpecialAttackCirclingInfo(state, info)
    if not circle then
        return terrain.areaMovePos(state, em), nil, true
    end

    local target = source:get_field("Target")
    local point, hasKey, lost = terrain.actorPoint(state, source, order)
    if not hasKey then
        local pos = optional(target:call(api.targetPoint, UNIQUE, false, order))
        return pos or terrain.areaMovePos(state, em, circle.AreaNo), nil, true
    end

    if not point then
        return terrain.areaMovePos(state, em, circle.AreaNo), nil, true
    end

    if lost or not terrain.inArea(state, point, circle.AreaNo) then
        return terrain.insurance(circle, point), nil, true
    end

    local pos = optional(target:call(api.targetPos, order == FIRST and FIRST or SECOND, false))
    return pos or terrain.areaMovePos(state, em), nil, false
end

function herd.getSpecialAttackDiveTargetPos(state, info, leader, _)
    local _, em = member(state, info)
    local _, source, role, holder = member(state, leader)
    if not em or role ~= BOSS or not same(leader, herd.leader(state, info)) then
        return nil, "Missing Araketa dive leader"
    end

    local pos = holder:call(api.position)
    local point, hasKey, lost = terrain.actorPoint(state, source, FIRST)
    if hasKey and (not point or lost or not terrain.inArea(state, point, em:get_field("Area"):call(api.area))) then
        return pos, nil, true
    end

    return optional(source:get_field("Target"):call(api.targetPos, FIRST, false)) or pos, nil, false
end

function terrain.activeTransform(info)
    local actor = info:call(api.character)
    if actor and actor:call(api.live) then
        return actor:call(api.gameObject):call(api.transform)
    end
end

function terrain.clearance(state, circle, point)
    local params = species(state)
    local cell = ValueType.new(state.voxel)
    local manager = sdk.get_managed_singleton("app.VoxelManager2"):call(api.voxels)
    local raised = Vector3f.new(point.x, float(point.y + 2), point.z)
    if not terrain.probe(state, manager, cell, raised, 12) then
        return
    end

    point = Vector3f.new(point.x, cell:get_field("_Pos").y, point.z)
    local wall = ValueType.new(state.wall)
    local dir = circle.Data._Direction
    local back = Vector3f.new(-dir[1], -dir[2], -dir[3])
    if manager:call(api.wallNear, reference(wall), reference(cell), back) then
        local dist = wall:get_field("_Data"):get_field("_Dist")
        if dist >= 0 and dist <= params._SpecialAttackWallCheckRange then
            local axis = wall:get_field("_RayDir")
            local step = float(params._SpecialAttackWallMoveLen - dist)
            point = subtractVector(point, Vector3f.new(float(step * axis.x), float(step * axis.y), float(step * axis.z)))
            local callback = ValueType.new(state.output)
            callback:write_qword(0, 0)

            if manager:call(api.nearY, reference(cell), point, 10, reference(callback)) then
                point.y = cell:get_field("_Pos").y
            end
        end
    end

    local start = Vector3f.new(point.x, float(point.y + 2), point.z)
    local stop = Vector3f.new(point.x, float(point.y - 4), point.z)
    local hits = terrain.ray(start, stop, false)
    if hits then
        point.y = hits:call(api.contact, 0):get_field("Position").y
    end

    return point
end

function terrain.dot(a, b)
    local xy = float(float(a.x * b.x) + float(a.y * b.y))
    return math.max(-1, math.min(1, float(xy + float(a.z * b.z))))
end

-- 0x5d84c90 has distinct out flags for area, direction and distance.
function herd.convertSpecialAttackCirclingTargetPos(state, info, point)
    local circle = herd.getSpecialAttackCirclingInfo(state, info)
    if not circle then
        return false, point, false, false, false
    end

    if not terrain.inArea(state, point, circle.AreaNo) then
        return false, point, true, false, false
    end

    local params = species(state)

    if circle.StartAxisZ then
        local direction = horizontal(subtractVector(point, terrain.position(circle.Data._Pos)))
        if terrain.dot(circle.StartAxisZ, direction) <= params._SpecialAttackCirclingCheckDot_Start then
            return false, point, false, true, false
        end
    end

    local transform = terrain.activeTransform(info)
    if not transform then
        return nil, "Missing circling actor transform"
    end

    local axis, pos = transform:call(api.forward), transform:call(api.world)
    if terrain.dot(axis, horizontal(subtractVector(point, pos))) < params._SpecialAttackCirclingCheckDot_Current then
        return false, point, false, true, false
    end

    local distance = params._SpecialAttackCirclingCheckDistance
    if pointDistance(point, pos) < distance * distance then
        return false, point, false, false, true
    end

    local offset = herd.getOffsetPos(state, info, 3, nil, circle.DirLR == 1, false)
    local candidate

    if offset then
        local rotation = state.arc:call(nil, Vector3f.new(0, 0, 1), terrain.position(circle.Data._Direction))
        candidate = terrain.clearance(state, circle, addVector(point, state.rotate:call(nil, offset, rotation)))
    end

    candidate = candidate or terrain.clearance(state, circle, point) or terrain.insurance(circle, point)
    return true, candidate, false, false, false
end

function herd.convertSpecialAttackCirclingTargetPos_Insurance(state, info)
    local _, em = member(state, info)
    if not em then
        return nil, "Missing circling actor"
    end

    local circle = herd.getSpecialAttackCirclingInfo(state, info)
    if not circle or not circle.TakeOffActionStartTargetPos then
        return false, terrain.areaMovePos(state, em), false, false, false
    end

    return herd.convertSpecialAttackCirclingTargetPos(state, info, circle.TakeOffActionStartTargetPos)
end

function herd.getSpecialAttackCirclingInsurancePos(state, info, point)
    local _, em = member(state, info)
    if not em then
        return nil, "Missing circling actor"
    end

    local circle = herd.getSpecialAttackCirclingInfo(state, info)
    if circle then
        return terrain.insurance(circle, point)
    end

    return terrain.areaMovePos(state, em)
end

function herd.getSpecialAttackCirclingFailInsurancePos(state, info)
    local row, em = member(state, info)
    if not em then
        return nil, "Missing circling actor"
    end

    local circle = herd.getSpecialAttackCirclingInfo(state, info)
    local pos

    if circle then
        pos = terrain.position(circle.Data._AreaCenterPos)
        local delta = herd.getOffsetPos(state, info, 7, nil, false, false)
        if delta then
            local candidate = addVector(pos, delta)
            local manager = sdk.get_managed_singleton("app.VoxelManager2"):call(api.voxels)
            if terrain.probe(state, manager, ValueType.new(state.voxel), candidate, 30) then
                return candidate
            end
        end
    else
        local leader = herd.leader(state, info, true)
        if isBoss(state, leader) then
            pos = leader:call(api.context):call(api.position)
        else
            pos = terrain.areaMovePos(state, em)
        end
    end

    return addVector(pos, row.SpecialAttackCirclingFailInsuranceOffsetPos)
end

function herd.convertSpecialAttackDiveTargetPos(state, info, point)
    local _, em, role = member(state, info)
    local delta = herd.getOffsetPos(state, info, 5, nil, false, false)
    if not delta or not terrain.inArea(state, point, em:get_field("Area"):call(api.area)) then
        return false, point
    end

    if role == BOSS then
        return true, point
    end

    local transform = terrain.activeTransform(info)
    if not transform then
        return nil, "Missing dive actor transform"
    end

    return true, addVector(point, state.rotate:call(nil, delta, transform:call(api.rot)))
end

return herd
