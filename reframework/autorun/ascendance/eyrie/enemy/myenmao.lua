local core = require("ascendance.core")
local answers = require("ascendance.eyrie.enemy.myenmao_answers")
local refs = require("ascendance.eyrie.refs")
local roosts = require("ascendance.eyrie.data.eyrie").small.roosts
local myenmao = {}

local API = core.api {
    actor = { "app.cEnemyExtendBase", "get_Character()" },
    holder = { "app.cEnemyExtendBase", "get_Context()" },
    enemy = { "app.cEnemyContextHolder", "get_Em()" },
    species = { "app.cEnemyContext", "get_EmID()" },
    stage = { "app.cEmModuleArea", "get_CurrentStageNo()" },
    position = { "app.cGameContextHolder", "get_Pos()" },
    context = { "app.cEnemyManageInfo", "get_Context()" },
    near = { "app.EnemyWorldAnalyzer", "getNearAllEnemyList_EmID(via.vec3, System.Single, app.EnemyDef.ID, System.Boolean)" },
    unique = { "app.cEmModuleUnique", "get_ContextUnique()" },
    roost = { "app.cEm1154_00ContextUnique", "get_RoostState()" },
    flight = { "app.cEm1154_00ContextUnique", "get_FlyState()" },
    leave = { "app.cEm1154_00ContextUnique", "set_IsRoostLeave(System.Boolean)" },
    lock = { "app.cEm1154_00ContextUnique", "set_IsDisableAreaMove(System.Boolean)" },
    settled = { "app.cEm1154_00ContextUnique", "set_IsEnvScheduleReset(System.Boolean)" },
    repop = { "app.cEm1154_00Extend", "onRepop()" },
    slinger = { "app.cEm1154_00Extend", "onDamage_SlingerInteract()" },
    limit = { "app.cEm1154_00Extend", "checkActionDictionaryExtendCondition(System.Int32)" },
    change_flight = { "app.cEm1154_00Extend", "ChangeFlyState(app.cEm1154_00Extend.FLY_STATE)" },
    areas = { "app.cEm1154ParamUniqueInfo.RoostAreaGroup", "GetRoostArea(app.cEm1154ParamUniqueInfo.RoostAreaGroup.ROOST_AREA)" },
    phase = { "app.EnvironmentManager", "getEnvironmentType(app.FieldDef.STAGE, System.UInt32)" },
    controller = { "app.CharacterBase", "get_BaseActionController()" },
    action = { "ace.cActionController", "getAction(System.Int32, System.Int32)" },
    current = { "app.EnemyCharacter", "getCurrentAction()" },
    attach = { "app.CharacterBase", "<buildAction>b__258_0(app.cCharacterActionBase)" },
    components = { "app.AppActionUtil.cActionParamEditableArray`1<app.cCharacterActionComponentBase>", "get_DataArray()" },
    add = { "app.AppActionUtil.cActionParamEditableArray`1<app.cCharacterActionComponentBase>", "add(app.cCharacterActionComponentBase)" },
    init_fly = { "app.EmCommonActionComponent.acFlySetting", ".ctor()" },
    init_follow = { "app.EmCommonActionComponent.acRequestAction", ".ctor()" },
    init_die = { "app.EmCommonActionComponent.acDieEndMotionSetting", ".ctor()" },
    follow = { "app.EmCommonActionComponent.acRequestAction", "setup(ace.ACTION_ID, System.Nullable`1<System.Int32>)" },
    motion = { "app.EmCommonAction.cPlayMotionBase", "get_Mot()" },
    set_motion = { "app.CharacterCommonActionComponent.acPlayMotion", "set_MotionSetID(app.cMotionSetIDBase)" },
    loop = { "app.EmCommonAction.cLoopTimeBase", "get_Loop()" },
    set_start = { "app.EmCommonActionComponent.acLoopTime", "set_StartMotionSetID(app.cMotionSetIDBase)" },
    set_between = { "app.EmCommonActionComponent.acLoopTime", "set_StartToLoopMotionSetID(app.cMotionSetIDBase)" },
    set_loop = { "app.EmCommonActionComponent.acLoopTime", "set_LoopMotionSetID(app.cMotionSetIDBase)" },
    set_end = { "app.EmCommonActionComponent.acLoopTime", "set_EndMotionSetID(app.cMotionSetIDBase)" },
    whole = { "app.CharacterCommonActionComponent.acLoopTimeBase", "set_IsUntilMotEnd(System.Boolean)" },
    single = { "app.cMotionGroupSetID_Single", ".ctor(System.UInt64, System.Boolean, System.Boolean)" },
    double = { "app.cMotionGroupSetID_2Way", ".ctor(System.UInt64, System.Boolean, System.Boolean, System.Boolean)" },
    group = { "app.EmCommonAction.cGroupSingleBase", "get_MotionGroupSetID()" },
    set_group = { "app.cMotionGroupSetID_Single", "set_ID(System.UInt64)" },
    finish = { "app.EmCommonAction.cLoopMultiEnd", "set_EndActionID(ace.ACTION_ID)" },
    turn = { "app.EmCommonAction.cMoveNaviBase", "get_MoveStartComp()" },
    set_turn = { "app.EmCommonActionComponent.acMoveRotMotionController", "set_MotionSetID(app.cMotionSetIDBase)" },
    set_glide = { "app.EmCommonAction.cMoveNaviBase", "set_LoopMotionSetID(app.cMotionSetIDBase)" },
    rise = { "app.EmCommonAction.cLoopConditionBase", "get_Loop()" },
    set_rise_start = { "app.EmCommonActionComponent.acLoopCondition", "set_StartMotion(app.cMotionSetIDBase)" },
    set_rise = { "app.EmCommonActionComponent.acLoopCondition", "set_LoopMotion(app.cMotionSetIDBase)" },
    blend = { "app.cEmMotionGroupSetID_YawBlend_2Way", ".ctor(System.UInt64, System.Single, System.Single, System.Boolean, System.Boolean, System.Boolean, System.Boolean, System.Boolean, ace.AceUtil.DIR2_LR)" },
    sided = { "app.cEmMotionGroupSetID_2Way", ".ctor(System.UInt64, System.Boolean, System.Boolean, System.Boolean, System.Boolean, ace.AceUtil.DIR2_LR)" },
    fly = { "app.EnemyCharacter", "toStateFly(System.Boolean)" },
    health = { "app.EnemyCharacter", "get_HealthMgr()" },
    hp = { "app.cHealthManager", "get_Health()" },
    condition = { "app.EnemyCharacter", "setModelCondition(app.EnemyDef.MCD_RESOURCE_ID, System.Guid, System.Boolean)" },
    default = { "app.EnemyCharacter", "setModelDefaultCondition(app.EnemyDef.MCD_RESOURCE_ID)" },
    effect = { "app.EnemyCharacter", "callSlingerCollectEffect()" },
    burst = { "app.EnemyCharacter", "requestMultiPartsBreakDamage(System.Int32)" },
    part_control = { "app.EnemyCharacter", "get_PartsController()" },
    disable_part = { "app.mcEnemyPartsController", "disableMultiParts(System.Int32)" },
    parts = { "app.cEmModuleParts", "get_DmgMultiParts()" },
    refill = { "app.cEmModuleParts.cDamageParts", "resetVitalCore()" },
    settle = { "app.cEmModuleConditions", "activeToEndAll()" },
    add_filter = { "app.cMotionSequenceFilterManager", "addMotionSequenceFilter(app.MOTION_SEQUENCE_FILTER_ID, System.Boolean, System.Int32)" },
    apply_filter = { "app.cMotionSequenceFilterManager", "applyFilter(System.Int32)" },
    collectable = { "app.cEmModuleCollect", "get_IsCollectable()" },
    collected = { "app.cEmModuleCollect", "get_IsCollected()" },
    enable_collect = { "app.cEmModuleCollect", "enableCollect()" },
    disable_collect = { "app.cEmModuleCollect", "disableCollect()" },
    transition = { "app.cEnemyContext", "get_AITransitionOption()" },
    override = { "app.cEnemyContext", "get_OverwriteAITransitionOption()" },
    continue = { "app.cEnemyContext", "get_ContinueFlag()" },
    on = { "ace.cSafeContinueFlagGroup", "on(System.UInt32)" },
    off = { "ace.cSafeContinueFlagGroup", "off(System.UInt32)" },
    ai = { "app.cEmAIStateManager", "get_CurrentAIStateID()" },
    next_ai = { "app.cEmAIStateManager", "get_NextAIStateID()" },
    interrupt = { "app.cEmAIStateManager", "get_NextAIInterruptID()" },
    ai_state = { "app.cEmAIStateManager", "get_CurrentAIState()" },
    calm_down = { "app.cEmAIStateEscape", "requestFinishByInterrupt()" },
    clear_escape = { "app.cEmModuleEscape.cEnemyEscapeCaseData", "clearData()" },
    flag = { "app.cEnemyContext", "onFlagBit(app.EnemyDef.FLAG_BIT)" },
    exit = { "app.cEmModuleEntrance", "requestExit(app.cEmModuleEntrance.EXIT_CATEGORY)" },
    squad = { "app.EnemyManager", "findSquad(app.cEmModuleGroup)" },
    other_squad = { "app.cEmModuleGroup", "get_GatherSquad()" },
    leader = { "app.cEnemySquadManageInfo", "get_Leader()" },
    check = { "app.btable.Em1154_00BTableCommand.cCheckFlyState", "onExecute(ace.btable.cCommandWork, app.btable.Em1154_00BTableCommand.cCheckFlyStateArg)" },
    work_holder = { "app.cEnemyBTableCommandWork", "get_Context()" },
    work_actor = { "app.cEnemyBTableCommandWork", "get_Character()" },
    work_target = { "app.cEnemyBTableCommandWork", "get_TargetPosition()" },
    set_unique = { "app.cEnemyBTableCommandWork", "setTargetPosition(via.vec3, app.EnemyDef.TARGET_POINT_CATEGORY, app.cEmModuleTarget.TARGET_ORDER, System.Boolean, System.Nullable`1<System.UInt32>)" },
    set_stroll = { "app.cEmModuleTarget", "setTarget(via.vec3, app.EnemyDef.TARGET_POINT_CATEGORY, System.Nullable`1<via.vec3>, System.Boolean, app.cEmModuleTarget.TARGET_ORDER, System.Nullable`1<System.UInt32>, System.Boolean)" },
    target = { "app.cEmModuleTarget", "getTargetPosition(System.Int32, System.Boolean)" },
    voxels = { "app.VoxelManager2", "get_VoxelDataManager()" },
    snap = { "app.VoxelDataManager", "getDataInfoEm(ace.voxel.cVoxelBufferBase.DATA_INFO, app.cEnemyContextHolder, via.vec3, System.Single, System.Single, app.cVoxelCache, System.Func`2<ace.voxel.cVoxelBufferBase.DATA_INFO,System.Boolean>)" },
    ground = { "app.CharacterBase", "get_GroundInfo()" },
    cast = { "app.CharacterBase", "castRayGround(via.vec3, System.Single, System.Nullable`1<System.Single>, System.Nullable`1<app.RAY_CAST_TYPE>)" },
    contacts = { "via.physics.CastRayResult", "get_NumContactPoints()" },
    ray = { "app.AppRaycastManager", "castRayImmediate(app.RAY_CAST_TYPE, via.vec3, via.vec3, System.Action`1<via.physics.CastRayResult>)" },
    copy_ground = { "app.cGroundInfo", "copy(via.physics.CastRayResult)" },
    init_ground = { "app.cGroundInfo", ".ctor()" },
    material = { "app.cGroundInfo", "get_MatInfo()" },
    wet = { "app.EnemyUtil", "checkGroundMaterialWater(via.physics.MaterialInfo)" },
    cell = { "ace.voxel.VoxelDataManagerCore`3<app.user_data.AppVoxelData,app.user_data.AppVoxelData.VOXEL_DATA,app.VOXEL_DATA_RW>", "getDataInfo(ace.voxel.cVoxelBufferBase.DATA_INFO, via.vec3, System.Func`2<ace.voxel.cVoxelBufferBase.DATA_INFO,System.Boolean>)" },
    level = { "ace.voxel.VoxelDataManagerCore`3<app.user_data.AppVoxelData,app.user_data.AppVoxelData.VOXEL_DATA,app.VOXEL_DATA_RW>", "getDataInfoNearY(ace.voxel.cVoxelBufferBase.DATA_INFO, via.vec3, System.Int32, System.Func`2<ace.voxel.cVoxelBufferBase.DATA_INFO,System.Boolean>)" },
    walkable = { "app.VoxelDataManager", "isAIMapEMZako(ace.voxel.cVoxelBufferBase.DATA_INFO)" },
    contact = { "via.physics.CastRayResult", "getContactPoint(System.UInt32)" },
    delta = { "via.Component", "get_DeltaTime()" },
    patience = { "app.EmCommonAction.cLandingBase", "set_LandingInsuranceTime(System.Nullable`1<System.Single>)" },
}

local HOST = core.enum("app.FieldDef.STAGE", "ST405")
local EM1154 = core.enum("app.EnemyDef.ID", "EM1154_00_0")
local UNIQUE = core.enum("app.EnemyDef.MCD_RESOURCE_ID", "UNIQUE")
local DIE = core.enum("app.EnemyDef.AI_STATE_ID", "DIE")
local REPOP = core.enum("app.EnemyDef.AI_STATE_ID", "REPOP")
local PREY_READY = core.enum("app.EnemyDef.AI_INTERRUPT_ID", "PREY_READY")
local DAMAGED = core.enum("app.EnemyDef.AI_INTERRUPT_ID", "DAMAGE")
local ROUSED = core.enum("app.EnemyDef.AI_INTERRUPT_ID", "UNIQUE")
local FROM_ROOST = core.enum("app.EnemyDef.INTERRUPT_UNIQUE_ID", "ID_00")
local AT_ONCE = core.enum("app.EnemyDef.FLAG_BIT", "NO_WAIT_UNTIL_BTABLE_END_BY_EXIT")
local TO_REPOP = core.enum("app.cEmModuleEntrance.EXIT_CATEGORY", "TO_REPOP_STATE")
local GATHER = core.enum("app.EnemyDef.BTABLE_ID", "GATHER_LEADER")
local LOUD = core.enum("app.EnemyDef.Damage.ACTION_TYPE", "SOUND_REACT")
local CATCH = core.enum("app.HitDef.DAMAGE_TYPE", "CATCH_SLINGER")
local NO_OVERRIDE = core.enum("app.EnemyDef.AI_TRANSITION_OPTION", "OW_NONE")
local DISABLE_ALL = core.enum("app.EnemyDef.AI_TRANSITION_OPTION", "DISABLE_ALL")
local DISABLE_MOVE = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_AREA_MOVE")
local ABNORMAL = core.enum("app.EnvironmentType.ENVIRONMENT", "ABNORMAL")
local FLY_HIGH = core.enum("app.cEm1154_00Extend.FLY_STATE", "FlyHigh")
local FLY_LOW = core.enum("app.cEm1154_00Extend.FLY_STATE", "FlyLow")
local FLY_ROOST = core.enum("app.cEm1154_00Extend.FLY_STATE", "Roost")
local NO_GRAVITY = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_GRAVITY")
local NO_ADJUST = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_MANUAL_TERRAIN_ADJUSTER")
local LIFE = core.enum("app.EnemyDef.AI_STATE_ID", "LIFE")
local STROLL = core.enum("app.EnemyDef.TARGET_POINT_CATEGORY", "STROLL")
local UNIQUE_POINT = core.enum("app.EnemyDef.TARGET_POINT_CATEGORY", "UNIQUE")
local FIRST = core.enum("app.cEmModuleTarget.TARGET_ORDER", "FIRST")
local GROUND = core.enum("app.CharacterDef.STAND_STATE", "GROUND")
local TERRAIN = core.enum("app.RAY_CAST_TYPE", "SHELL_TO_TERRAIN")
local FLY = "app.cEm1154_00Extend"
local FEATHERS = "Art/Model/Character/ch91/166/0000/ch91_166_0000_unique_mpi.user"

-- cEm1166_00Extend.STATE without the roost and life states.
local CALM, ALARMED, STARTLED, SMOKING, SMOKED, DEAD = 0, 7, 8, 9, 10, 11

-- checkActionDictionaryExtendCondition 0xcde5ee0.
local TO_ROOST, ROOST, FEATHER, SMOKE_TO_ROOST = 23328, 29768, 29701, 29457

-- em1166_00_param_unique: smoke range, then the wait before the move for that range.
local RANGE, WAIT = 15.0, 0.25

-- _LifeActionTimeSec, and the landing limit of cLandingRoost (0x1070930).
local ACT_TIME, LANDING_TIME = 45.0, 20.0

-- The slots of beta actions 5 to 8, 93 to 100 and 87, with the motions and follow-ups of their constructors.
local MOVES = {
    [83] = { loop = 0xf2258ae6799, follow = 87 },
    [84] = { loop = 0x1d2331fbabcb, follow = 88 },
    [85] = { loop = 0xf2258ae6799, follow = 89 },
    [86] = { loop = 0x1d2331fbabcb, follow = 90 },
    [87] = { sided = 0x45b29d81ad4b, follow = 91 },
    [88] = { sided = 0x4ec4cb2dfab7, follow = 92 },
    [89] = { sided = 0x45b29d81ad4b, follow = 93 },
    [90] = { sided = 0x4ec4cb2dfab7, follow = 94 },
    [91] = { sided = 0x4159f2a352b7 },
    [92] = { double = 0x4a5c8cc35cd5 },
    [93] = { double = 0x475548c5ce2d },
    [94] = { double = 0x4a9fab84819d },
    [95] = { first = 0x36493122371c, loop = 0x3e5efec74009, last = 0x3a1cc812f6db },
    -- cRoostDamageMin, cShootDie, cFallDie and cDie lack a component of the beta's.
    [53] = { fly = true },
    [56] = { die = true },
    [60] = { die = true },
    [73] = { die = true },
    -- Actions 20, 21, 29, 34, 51, 52 and 56 to 61.
    [96] = { first = 0x4d3e03e3b2d1, loop = 0x4aa61635b637, finish = 97 },
    [97] = { single = 0x4e0a9d121763 },
    [98] = { takeoff = { 0x32f984f364502, 0x1475ccd38a28, 0x1fcef3671d33 } },
    [99] = { glide = { 0x32764041f007f, 0x1ccf6c46fdbb, 0x1ad65e500790 } },
    [102] = { single = 0x1391d63a95f3, follow = 103 },
    [103] = { rise = 0x182a3e2f8597 },
    [107] = { single = 0x40c00512a09c },
    [108] = { single = 0x445cc102725b },
    [109] = { single = 0x48aafc78cf2e },
    [110] = { single = 0x494f9294381d },
    [111] = { single = 0x456a113ac3bd },
    [112] = { single = 0x4c101ed71538 },
    [42] = { patience = LANDING_TIME },
}

-- isBeforeSmokeAction, then isSmokeAction, isSlingerAction and isDamageAction (0xa53d30 to 0xa54040).
local PHASES = {}

for _, slot in ipairs({ 87, 88, 89, 90 }) do
    PHASES[slot] = STARTLED
end

for _, slot in ipairs({ 91, 92, 93, 94, 77, 95, 68, 69, 71, 48, 49, 50, 52, 54, 55, 58, 72 }) do
    PHASES[slot] = SMOKING
end

-- isRoostDamageAction 0xa54100 and cDamageFly.
local LEAVING = { [54] = true, [68] = true, [71] = true, [93] = true, [94] = true }

-- cTurn, cFlyTurn and cRoostTurn, which a damage reaction can also choose.
local TURNS = { [22] = true, [23] = true, [24] = true }
local WEIGHTLESS = { [53] = true, [71] = true, [85] = true, [89] = true, [93] = true }

local birds, owners, state, hunter = {}, {}, { refs = {} }, nil

local function known(holder)
    local enemy = holder and holder:call(API.enemy)
    local area = enemy and enemy:get_field("Area")
    if not area or area:call(API.stage) ~= HOST or enemy:call(API.species) ~= EM1154 then
        return
    end

    local key = holder:get_address()
    local bird = birds[key]
    if not bird then
        bird = { phase = CALM }
        birds[key] = bird
    end

    return bird, enemy, holder
end

local function local_bird(owner)
    return known(owner:call(API.holder))
end

local function perch(enemy)
    return enemy:get_field("Unique"):call(API.unique)
end

local function smoking(bird)
    return bird.phase >= ALARMED and bird.phase <= SMOKED
end

-- cEm1166_00Extend.STATE 1 ROOST_START, 2 ROOST and 3 ROOST_END.
local function roosting(bird, enemy)
    if bird.phase ~= CALM then
        return 0
    end

    local host = perch(enemy)
    if host:call(API.flight) == FLY_ROOST then
        return bird.landed and enemy:get_field("StandState") == GROUND and 2 or 1
    end

    return host:call(API.roost) ~= 0 and 3 or 0
end

-- STATE 0, neither the roost nor a life act nor smoke.
local function idle(bird, enemy)
    return bird.phase == CALM and not bird.acting and roosting(bird, enemy) == 0
end

local function dying(enemy)
    local ai = enemy:get_field("AIStateManager")
    local now, coming = ai:call(API.ai), ai:call(API.next_ai)
    return now == DIE or now == REPOP or coming == DIE or coming == REPOP
end

local function optional(name, value)
    local slot = ValueType.new(sdk.find_type_definition(name))

    if value then
        slot:set_field("_HasValue", true)
        slot:set_field("_Value", value)
    end

    return slot
end

local function motion(row)
    if row.sided then
        local id = sdk.create_instance("app.cEmMotionGroupSetID_2Way")
        id:call(API.sided, row.sided, false, false, false, true, -1)
        return id
    elseif row.double then
        local id = sdk.create_instance("app.cMotionGroupSetID_2Way")
        id:call(API.double, row.double, false, false, true)
        return id
    end
end

local function group(value)
    if value then
        local id = sdk.create_instance("app.cMotionGroupSetID_Single")
        id:call(API.single, value, false, false)
        return id
    end

    return nil
end

local function blended(value)
    local id = sdk.create_instance("app.cEmMotionGroupSetID_YawBlend_2Way", true)
    id:call(API.blend, value, 180.0, 0.0, false, false, true, false, false, -1)
    return id
end

local function action_id(slot)
    local id = ValueType.new(sdk.find_type_definition("ace.ACTION_ID"))
    id:set_field("_Category", 0)
    id:set_field("_Index", slot)
    return id
end

local function find(action, kind)
    local list = action:get_field("_ActionComponentArray"):call(API.components)

    for i = 0, refs.length(list) - 1 do
        local component = refs.entry(list, i)
        if component:get_type_definition():is_a(kind) then
            return component
        end
    end
end

-- b__258_0 (0x4961a60) binds the added component.
local function add(actor, action, kind, init)
    local component = find(action, kind)
    if component then
        return component
    end

    component = sdk.create_instance(kind)
    component:call(init)
    action:get_field("_ActionComponentArray"):call(API.add, component)
    actor:call(API.attach, action)
    return assert(find(action, kind))
end

local function dress(actor, action, row)
    if row.loop then
        local loop = action:call(API.loop)
        loop:call(API.set_start, group(row.first))
        loop:call(API.set_between, nil)
        loop:call(API.set_loop, group(row.loop))
        loop:call(API.set_end, group(row.last))

        if row.follow then
            loop:call(API.whole, false)
        end
    elseif row.sided or row.double then
        action:call(API.motion):call(API.set_motion, motion(row))
    elseif row.single then
        action:call(API.group):call(API.set_group, row.single)
    elseif row.takeoff then
        assert(action:get_type_definition():is_a("app.EmCommonAction.cTakeOffBase"))
        action:set_field("StartMotionSetID", blended(row.takeoff[1]))
        action:set_field("ToFlyMotionSetID", group(row.takeoff[2]))
        action:set_field("EndMotionSetID", group(row.takeoff[3]))
        action:set_field("_IsKeepToFly", true)
    elseif row.glide then
        assert(action:get_type_definition():is_a("app.EmCommonAction.cMoveNaviFlyBase"))
        action:call(API.turn):call(API.set_turn, blended(row.glide[1]))
        action:call(API.set_glide, group(row.glide[2]))
        action:set_field("FlappingMotionSetIDVer1", group(row.glide[3]))
        action:set_field("FlappingMotionSetIDVer2", group(row.glide[3]))
    elseif row.rise then
        action:call(API.rise):call(API.set_rise_start, nil)
        action:call(API.rise):call(API.set_rise, group(row.rise))
    end

    if row.patience then
        action:call(API.patience, optional("System.Nullable`1<System.Single>", row.patience))
    elseif row.finish then
        action:call(API.finish, action_id(row.finish))
    elseif row.follow then
        add(actor, action, "app.EmCommonActionComponent.acRequestAction", API.init_follow)
            :call(API.follow, action_id(row.follow), optional("System.Nullable`1<System.Int32>"))
    elseif row.fly then
        add(actor, action, "app.EmCommonActionComponent.acFlySetting", API.init_fly)
    elseif row.die then
        add(actor, action, "app.EmCommonActionComponent.acDieEndMotionSetting", API.init_die)
    end
end

local function equip(actor)
    local controller = actor:call(API.controller)
    local slots = {}

    for _, rows in ipairs({ MOVES, PHASES }) do
        for slot in pairs(rows) do
            local action = assert(controller:call(API.action, slot, 0), "missing Myenmao action")
            slots[action:get_address()] = slot

            if rows == MOVES then
                dress(actor, action, rows[slot])
            end
        end
    end

    return slots
end

-- breakFeather 0x5de5e10, ch91_166_0000_mcd 0x7a8f920.
local function shed(bird, actor)
    local health = actor and actor:call(API.health)
    if bird.bare or not health or health:call(API.hp) <= 0 then
        return
    end

    if not state.feathers then
        state.feathers = refs.hold(state, sdk.create_userdata("ace.user_data.ModelPartsInfo2", FEATHERS))
        assert(state.feathers:get_type_definition():is_a("ace.user_data.ModelPartsInfo2"))
    end

    local condition = refs.entry(state.feathers:get_field("_Conditions"), 0)
    assert(condition:get_type_definition():is_a("ace.model_parts_manager.cConditionInfo"))
    actor:call(API.condition, UNIQUE, condition:get_field("_ConditionId"), false)
    bird.bare = true
end

-- requestBeforeSmokeAct_Near 0x5bb7a00. The alarm goes one step, and a bird Araketa is about to grab gives none.
local function alarm(enemy, holder, old)
    local ai = enemy:get_field("AIStateManager")
    if old == ALARMED or old == STARTLED or ai:call(API.interrupt) == PREY_READY
        or ai:get_field("_ExistInterruptResult"):read_byte(0x20 + PREY_READY) ~= 0 then
        return
    end

    local world = sdk.get_managed_singleton("app.EnemyWorldAnalyzer")
    local near = world and refs.fresh(world:call(API.near, holder:call(API.position), RANGE, EM1154, false))

    for i = 0, (near and refs.length(near) or 0) - 1 do
        local info = refs.entry(near, i)
        local other = info and info:call(API.context)
        local bird = other and birds[other:get_address()]
        if bird and not core.same(other, holder) and bird.phase < ALARMED then
            bird.alarmed = true
        end
    end
end

-- changeState 0xa541c0. Only a respawn follows the smoke.
local function change(bird, enemy, holder, actor, new)
    local old = bird.phase
    if old == new or old == DEAD or (old == SMOKING or old == SMOKED) and new ~= SMOKING and new ~= SMOKED then
        return
    end

    if (new == ALARMED or new == SMOKING) and roosting(bird, enemy) ~= 0 then
        bird.perched = true
    end

    bird.phase = new

    if new == ALARMED then
        actor:call(API.burst, 1)
    elseif new == SMOKING then
        alarm(enemy, holder, old)

        if not bird.bare then
            enemy:get_field("Conditions"):call(API.settle)
        end
    elseif new == SMOKED then
        shed(bird, actor)
    elseif new == DEAD then
        alarm(enemy, holder, old)
    end
end

local function sequence_id(page, bit)
    local id = ValueType.new(sdk.find_type_definition("app.MOTION_SEQUENCE_FILTER_ID"))
    id:set_field("PageNo", page)
    id:set_field("FilterNo", bit)
    return id
end

-- Em1166_00MotSeqFilter .cctor 0x6d913e0, cEm1166_00Extend.doUpdateBegin 0x28ba60.
-- The masks and the part last from doUpdateEnd to the next updateCore (0x495a912) and updateMain (0x4ce9a80).
local function filters(bird, enemy, actor)
    local manager = actor:get_field("_MotionSequenceFilterManager")
    if not manager then
        return
    end

    if bird.bare or smoking(bird) then
        actor:call(API.part_control):call(API.disable_part, 0)
    else
        state.feather_filter = state.feather_filter or sequence_id(1, 0)
        manager:call(API.add_filter, state.feather_filter, false, 0)
    end

    if dying(enemy) then
        state.die_filter = state.die_filter or sequence_id(0, 1)
        manager:call(API.add_filter, state.die_filter, false, 0)
    end

    manager:call(API.apply_filter, 0)
end

-- cWaitBeforeUseSmokeAct.doEnter 0x5eac2b0. The component has read its loop time by now.
local function shorten(action)
    local loop = action:call(API.loop)
    local timer = loop:get_field("_Timer")
    timer:set_field("_Limit", math.random() * WAIT)
    loop:set_field("_Timer", timer)
end

-- onEnterAction 0xa53a60 and onExitAction 0x1072110.
local function follow(bird, enemy, holder, actor)
    local action = actor:call(API.current)
    local slot = action and bird.slots[action:get_address()]

    if slot ~= bird.slot then
        if PHASES[bird.slot] == SMOKING then
            change(bird, enemy, holder, actor, SMOKED)
        end

        bird.slot = slot

        if PHASES[slot] then
            change(bird, enemy, holder, actor, PHASES[slot])
        elseif slot and slot >= 83 and slot <= 86 then
            shorten(action)
        end

        bird.leaving = LEAVING[slot] or bird.leaving

        if slot == 107 then
            bird.timer, bird.over = 0, false
        elseif slot and slot >= 108 and slot <= 110 and bird.phase == CALM then
            bird.acting = true
        elseif slot == 112 then
            bird.acting, bird.timer = nil, nil
        end
    end

    -- LIFE 83 and 84 set ROOST after cLandingRoost.
    bird.landed = slot == 42 or bird.landed and enemy:get_field("StandState") == GROUND

    -- updateState 0x3b7a10 counts in the states of the life acts, which roosting and smoke end.
    if bird.acting and (bird.phase ~= CALM or perch(enemy):call(API.flight) == FLY_ROOST) then
        bird.acting, bird.timer = nil, nil
    elseif bird.acting and bird.timer then
        bird.timer = bird.timer + actor:call(API.delta) / 60
        bird.over = bird.timer >= ACT_TIME
    end

    if WEIGHTLESS[slot] then
        enemy:call(API.continue):call(API.on, NO_GRAVITY)

        if slot == 71 then
            actor:call(API.fly, false)
        end
    end
end

-- updateCollectSlinger 0x1b4d900.
local function collect(bird, enemy)
    local module = enemy:get_field("Collect")
    if not module or enemy:get_field("AIStateManager"):call(API.ai) == DIE then
        return
    end

    local mode = enemy:call(API.override)
    if mode == NO_OVERRIDE then
        mode = enemy:call(API.transition)
    end

    local enabled = not bird.bare and not smoking(bird) and mode ~= DISABLE_ALL and not module:call(API.collected)
    if enabled ~= module:call(API.collectable) then
        module:call(enabled and API.enable_collect or API.disable_collect)
    end
end

-- doUpdateEnd keeps the roost flags for host states 2 to 4 (base 0x49270a0). updateRoostContinueFlag 0xcde6950 has one more.
local function near_perch(enemy)
    local roost = perch(enemy):call(API.roost)
    return roost >= 2 and roost <= 4
end

local function reference(value)
    local address = value:address()
    return type(address) == "number" and sdk.to_ptr(address) or address
end

-- The filter is passed by reference (0x8e801e7).
local function voxels()
    local manager = sdk.get_managed_singleton("app.VoxelManager2")
    local filter = ValueType.new(sdk.find_type_definition("System.UInt64"))
    filter:write_qword(0, 0)
    return manager and manager:call(API.voxels), ValueType.new(sdk.find_type_definition("ace.voxel.cVoxelBufferBase.DATA_INFO")), filter
end

-- isDisableGatherLeader 0x1072290, for a flock over the void.
local function adrift(enemy)
    local group = enemy:get_field("Group")
    local squad

    if group:get_field("_GatherReadGroupUniqueIndex") == -1 then
        squad = sdk.get_managed_singleton("app.EnemyManager"):call(API.squad, group)
    else
        squad = group:call(API.other_squad)
    end

    if not squad then
        return false
    end

    local manager, cell, filter = voxels()

    local function reachable(position)
        return manager:call(API.level, reference(cell), position, 20, reference(filter))
            and manager:call(API.walkable, reference(cell))
    end

    if not manager or not reachable(squad:get_field("_LeaderAroundCenterPos")) then
        return true
    end

    local leader = squad:call(API.leader)
    return leader ~= nil and not reachable(leader:call(API.context):call(API.position))
end

-- The base game only asks whether the table exists (0x6081b0f). The flock's place can be half a second old.
local function regroup(bird, enemy)
    local wanted = idle(bird, enemy)
    if wanted then
        bird.wait = (bird.wait or 0) - 1

        if bird.wait <= 0 then
            bird.wait = 30
            bird.adrift = adrift(enemy)
        end

        wanted = not bird.adrift
    end

    local tables = enemy:get_field("BTable"):get_field("_ExistBTableArray")
    if (tables:read_byte(0x20 + GATHER) ~= 0) ~= wanted then
        tables:write_byte(0x20 + GATHER, wanted and 1 or 0)
    end
end

-- onEnterAIInterrupt 0xf0ec20.
local function entered(bird, enemy, id)
    if id == PREY_READY then
        enemy:get_field("Escape"):get_field("_RequestCauseData"):call(API.clear_escape)
        local current = enemy:get_field("AIStateManager"):call(API.ai_state)

        if current and current:get_type_definition():is_a("app.cEmAIStateEscape") then
            current:call(API.calm_down)
        end

        enemy:get_field("Group"):set_field("_IsIsolation", true)
    elseif id == ROUSED and bird.leaving and enemy:get_field("RequestInterruptUniqueID") == FROM_ROOST then
        bird.leaving, bird.roused = nil, true
        perch(enemy):call(API.leave, false)
    end
end

-- onExitAIInterrupt 0x1b4d680 and requestExit 0x1b4d960. The host lifts its area lock first (0x4926549).
local function ended(bird, enemy, id)
    if id == DAMAGED then
        local action = enemy:get_field("ActionArgument"):get_field("ID")
        if bird.leaving or action:get_field("_Category") == 0 and TURNS[action:get_field("_Index")] then
            return
        end
    elseif id == ROUSED then
        if bird.leaving or not bird.roused or enemy:get_field("RequestInterruptUniqueID") ~= FROM_ROOST then
            return
        end
    elseif id ~= PREY_READY or dying(enemy) then
        return
    end

    perch(enemy):call(API.lock, false)
    enemy:call(API.continue):call(API.off, DISABLE_MOVE)
    enemy:call(API.flag, AT_ONCE)
    enemy:get_field("Entrance"):call(API.exit, TO_REPOP)
end

function myenmao.update(owner)
    local bird, enemy, holder = local_bird(owner)
    local actor = bird and owner:call(API.actor)
    if not actor then
        return
    end

    -- The host recalculates its area schedule once in Inclement (0x492635a).
    perch(enemy):call(API.settled, true)

    bird.owner = owner:get_address()
    core.guard("Myenmao answers", answers.attach, owner)

    if not bird.slots then
        bird.retry = (bird.retry or 0) - 1

        if bird.retry <= 0 then
            bird.retry = 30
            bird.slots = core.guard("Myenmao actions", equip, actor)
        end

        if not bird.slots then
            return
        end
    end

    filters(bird, enemy, actor)

    if bird.alarmed then
        bird.alarmed = nil
        change(bird, enemy, holder, actor, ALARMED)
    end

    follow(bird, enemy, holder, actor)

    if enemy:get_field("AIStateManager"):call(API.ai) == DIE then
        change(bird, enemy, holder, actor, DEAD)
    end

    if bird.phase ~= DEAD and near_perch(enemy) then
        enemy:call(API.continue):call(API.on, NO_ADJUST)
    end

    collect(bird, enemy)
    regroup(bird, enemy)
    bird.still = smoking(bird) or roosting(bird, enemy) ~= 0
    owners[bird.owner] = bird
end

-- The host clears the request to leave the perch at the end of its update.
function myenmao.after(owner)
    local bird, enemy = local_bird(owner)
    if not bird or not bird.leaving then
        return
    end

    if near_perch(enemy) then
        perch(enemy):call(API.leave, true)
    else
        bird.leaving = nil
    end
end

-- EM1166 keeps the normal collection effect without EM1154's requestExit (0xcde5f80).
local function hooked(owner)
    local bird, enemy = local_bird(owner)
    if not bird then
        return
    end

    if not smoking(bird) and not bird.bare then
        owner:call(API.actor):call(API.effect)
        enemy:call(API.continue):call(API.off, DISABLE_MOVE)
    end

    return true
end

local function limited(owner, id)
    local bird, enemy = local_bird(owner)
    if not bird then
        return
    end

    local roost = roosting(bird, enemy)
    local result

    if id == FEATHER then
        result = not bird.bare and not smoking(bird)
    elseif id == SMOKE_TO_ROOST then
        result = bird.perched
    elseif id == ROOST then
        result = roost == 2
    elseif id == TO_ROOST then
        result = roost == 1 or roost == 3 or bird.phase == SMOKED and near_perch(enemy)
    else
        return
    end

    return result and 1 or 0
end

local function living(enemy)
    local ai = enemy:get_field("AIStateManager")
    return ai:call(API.ai) == LIFE or ai:call(API.next_ai) == LIFE
end

-- checkToRoostStart 0x1072500 needs Inclement. The host cycles through its states on a timer, EM1166 has no FlyLow.
-- updateState 0x3b7c9f ends the roost only after the landing.
local function grounded(owner, wanted)
    local bird, enemy = local_bird(owner)
    if not bird then
        return
    elseif wanted == FLY_HIGH then
        return roosting(bird, enemy) == 1 and living(enemy) and "keep" or nil
    elseif wanted == FLY_LOW then
        return "keep"
    end

    local world = sdk.get_managed_singleton("app.EnvironmentManager")
    if bird.phase ~= SMOKING and bird.phase ~= SMOKED and world:call(API.phase, HOST, 0x88) == ABNORMAL then
        return
    end

    return perch(enemy):call(API.flight) == FLY_HIGH and "keep" or "high"
end

-- _RoostAreaGroup_st106. The array is new on every call.
local function rehome(group, result)
    local list = sdk.to_managed_object(result)

    for i = 0, 3 do
        list:write_dword(0x20 + 4 * i, roosts[group][i + 1] or 0)
    end
end

-- onRepop 0x5ee12f0.
local function repop(owner)
    local bird, enemy, holder = local_bird(owner)
    if not bird then
        return
    end

    if bird.bare then
        owner:call(API.actor):call(API.default, UNIQUE)
    end

    birds[holder:get_address()] = { phase = CALM, slots = bird.slots, owner = bird.owner }
    local parts = enemy:get_field("Parts"):call(API.parts)

    for i = 0, 1 do
        local part = refs.entry(parts, i)
        part:set_field("_Count", 0)
        part:call(API.refill)
    end
end

local function touched(hit)
    return hit and hit:call(API.contacts) > 0 and hit or nil
end

-- cCheckFlyGroundOffset 0xd3d370.
local function altitude(actor, holder)
    local position = holder:call(API.position)
    local info = actor:call(API.ground)
    if info:get_field("Contact") then
        return position.y - info:get_field("Pos").y
    end

    local height, kind = optional("System.Nullable`1<System.Single>"), optional("System.Nullable`1<app.RAY_CAST_TYPE>")
    local hit = touched(actor:call(API.cast, position, 30.0, height, kind))
        or touched(actor:call(API.cast, position, 60.0, height, kind))
    return hit and position.y - hit:call(API.contact, 0):get_field("Position").y
end

-- cCheckUnderGroundMaterial 0x5d78190.
local function above_water(holder)
    local rays = sdk.get_managed_singleton("app.AppRaycastManager")
    local position = holder:call(API.position)
    local hit = rays and touched(rays:call(API.ray, TERRAIN, Vector3f.new(position.x, position.y + 1, position.z),
        Vector3f.new(position.x, position.y - 15, position.z), nil))
    if not hit then
        return false
    end

    local info = sdk.create_instance("app.cGroundInfo")
    info:call(API.init_ground)
    info:call(API.copy_ground, hit)
    return sdk.find_type_definition("app.EnemyUtil"):get_method(API.wet):call(nil, info:call(API.material))
end

local function footing(work)
    local manager, cell, filter = voxels()
    return manager ~= nil and manager:call(API.cell, reference(cell), work:call(API.work_target), reference(filter))
        and manager:call(API.walkable, reference(cell))
end

-- cSetDestRandomOffset 0xd468e0. The height counts from the ground below the present target.
local function aim(work, enemy, holder, low, high, near, far)
    local target = enemy:get_field("Target")
    local goal = target:call(API.target, 0, true)
    local point = goal and goal:get_field("_HasValue") and goal:get_field("_Value") or holder:call(API.position)
    local manager, cell, filter = voxels()

    if manager and manager:call(API.snap, reference(cell), holder, point, 30.0, 5.0, nil, reference(filter)) then
        point = cell:get_field("_Pos")
    else
        point = work:call(API.work_target)
    end

    local angle, distance = math.random() * 2 * math.pi, near + math.random() * (far - near)
    local place = Vector3f.new(point.x + math.sin(angle) * distance, point.y + low + math.random() * (high - low),
        point.z + math.cos(angle) * distance)
    local slot = optional("System.Nullable`1<System.UInt32>")

    if living(enemy) then
        refs.entry(target:get_field("_Targets"), 0):set_field("CurrentTargetPosSubCategory", 0)
        target:call(API.set_stroll, place, STROLL, core.nullable_vec3(), false, FIRST, slot, false)
    else
        work:call(API.set_unique, place, UNIQUE_POINT, FIRST, false, slot)
    end

    return true
end

-- The commands of EM1166 the base game lacks, by the codes of tools/sky_myenmao.py.
local ANSWERS = {
    [101] = function(bird, enemy)
        return roosting(bird, enemy) == 1
    end,
    [102] = function(bird, enemy)
        return roosting(bird, enemy) == 2
    end,
    [103] = function(bird, enemy)
        return roosting(bird, enemy) == 3
    end,
    [109] = function(bird)
        return bird.phase == SMOKING
    end,
    [110] = function(bird)
        return bird.phase == SMOKED
    end,
    [120] = function(_, _, holder, work)
        return (altitude(work:call(API.work_actor), holder) or 0) > 4
    end,
    [121] = function(_, _, holder, work)
        return (altitude(work:call(API.work_actor), holder) or 8) < 8
    end,
    [122] = function(_, _, holder)
        return above_water(holder)
    end,
    [123] = function(bird)
        return bird.over == true
    end,
    [124] = function(_, _, _, work)
        return footing(work)
    end,
    [130] = function(_, enemy, holder, work)
        return aim(work, enemy, holder, 0, 0, 0, 0)
    end,
    [131] = function(_, enemy, holder, work)
        return aim(work, enemy, holder, 10, 20, 0, 0)
    end,
    [132] = function(_, enemy, holder, work)
        return aim(work, enemy, holder, 4, 6, 0, 0)
    end,
    [133] = function(_, enemy, holder, work)
        return aim(work, enemy, holder, 0, 0, 1, 3)
    end,
    [140] = function(bird)
        return (bird.meals or 0) < 5
    end,
    [141] = function(bird)
        bird.meals = (bird.meals or 0) + 1
        return true
    end,
    [142] = function(bird)
        bird.meals = 0
        return true
    end,
}

local function decide(work, code)
    local bird, enemy, holder = known(work:call(API.work_holder))
    return bird and ANSWERS[code](bird, enemy, holder, work) and 1 or 0
end

function myenmao.feather(owner)
    local bird = local_bird(owner)
    if bird then
        shed(bird, owner:call(API.actor))
    end
end

-- Araketa's side answers which signals the bird takes and what it flees from.
function myenmao.hunted(provider)
    hunter = provider
end

function myenmao.busy(holder)
    local bird = birds[holder:get_address()]
    return bird ~= nil and bird.phase ~= CALM or perch(holder:call(API.enemy)):call(API.roost) ~= 0
end

function myenmao.forget(owner)
    local holder = owner:call(API.holder)
    local bird = holder and birds[holder:get_address()]

    -- A remade bird keeps its holder and gets another owner.
    if bird then
        birds[holder:get_address()] = nil

        if bird.owner then
            owners[bird.owner] = nil
            answers.detach(bird.owner)
        end
    end
end

function myenmao.reset()
    birds, owners = {}, {}
    answers.reset()
    refs.release(state)
    state = { refs = {} }
end

local function hunting(key)
    return function(args)
        local ask = hunter and hunter[key]
        local answer = ask and ask(args)
        if type(answer) == "boolean" then
            return answer and 1 or 0
        end
    end
end

local function own(run)
    return function(args)
        local bird, enemy = local_bird(sdk.to_managed_object(args[2]))
        if bird then
            return run(bird, enemy, args)
        end
    end
end

local function number(arg)
    return sdk.to_int64(arg) & 0xffffffff
end

function myenmao.install(active)
    local species = sdk.find_type_definition(FLY)

    core.guard("Myenmao answers", answers.install, {
        receive = hunting("receive"),
        flee = hunting("flee"),
        entered = own(function(bird, enemy, args)
            entered(bird, enemy, number(args[3]))
        end),
        ended = own(function(bird, enemy, args)
            ended(bird, enemy, number(args[3]))
        end),
        -- 0xd987a0.
        gather = own(function(bird, enemy)
            return idle(bird, enemy) and 1 or 0
        end),
        -- 0x1b4d8e0. Without it a bird with nothing below keeps its last health (0x563f8e0).
        safe = own(function(bird, enemy)
            return (bird.phase == ALARMED or roosting(bird, enemy) ~= 0) and 1 or 0
        end),
        -- 0xcde58b0.
        react = own(function(bird, enemy, args)
            return number(args[3]) == LOUD and bird.phase == SMOKED and near_perch(enemy) and 0 or nil
        end),
        -- 0x1b4d8b0. The game asks for every monster and hunter around (0x728ba3c).
        feel = function(args)
            local bird = owners[sdk.to_int64(args[2])]
            return bird and bird.still and 0.0 or nil
        end,
        -- 0xcde5f60.
        damage = own(function(_, _, args)
            return number(args[3]) == CATCH and number(args[5]) == 0 and 0.0 or nil
        end),
    })

    sdk.hook(species:get_method(API.repop), function(args)
        if active() then
            core.guard("Myenmao repop", repop, sdk.to_managed_object(args[2]))
        end
    end)

    sdk.hook(species:get_method(API.slinger), function(args)
        if active() and core.guard("Myenmao slinger", hooked, sdk.to_managed_object(args[2])) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    sdk.hook(species:get_method(API.change_flight), function(args)
        local choice = active() and core.guard("Myenmao roost", grounded, sdk.to_managed_object(args[2]), sdk.to_int64(args[3]) & 0xffffffff)
        if choice == "keep" then
            return sdk.PreHookResult.SKIP_ORIGINAL
        elseif choice then
            args[3] = sdk.to_ptr(FLY_HIGH)
        end
    end)

    local group = sdk.find_type_definition("app.cEm1154ParamUniqueInfo.RoostAreaGroup")
    sdk.hook(group:get_method(API.areas), function(args)
        thread.get_hook_storage().group = active() and sdk.to_int64(args[3]) & 0xffffffff
    end, function(ret)

        local index = thread.get_hook_storage().group
        if index and roosts[index] then
            core.guard("Myenmao roost areas", rehome, index, ret)
        end

        return ret
    end)

    -- A misspelt field reads as nil and writes nothing.
    assert(sdk.find_type_definition("app.cEmModuleTarget.cTarget"):get_field("CurrentTargetPosSubCategory"))
    assert(sdk.find_type_definition("app.btable.Em1154_00BTableCommand.cCheckFlyStateArg"):get_field("_EditCheckFlyState"))

    local command = sdk.find_type_definition("app.btable.Em1154_00BTableCommand.cCheckFlyState")
    sdk.hook(command:get_method(API.check), function(args)
        if active() then
            local code = sdk.to_managed_object(args[4]):get_field("_EditCheckFlyState"):get_field("_Value")
            if ANSWERS[code] then
                thread.get_hook_storage().answer = core.guard("Myenmao check", decide, sdk.to_managed_object(args[3]), code) or 0
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end
    end, function(ret)

        local answer = thread.get_hook_storage().answer
        if answer then
            return sdk.to_ptr(answer)
        end

        return ret
    end)

    sdk.hook(species:get_method(API.limit), function(args)
        if active() then
            local result = core.guard("Myenmao condition", limited, sdk.to_managed_object(args[2]), sdk.to_int64(args[3]) & 0xffffffff)
            if result ~= nil then
                thread.get_hook_storage().limited = result
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end
    end, function(ret)

        local result = thread.get_hook_storage().limited
        if result ~= nil then
            return sdk.to_ptr(result)
        end

        return ret
    end)
end

return myenmao
