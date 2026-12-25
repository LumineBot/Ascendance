local core = require("ascendance.core")
local refs = require("ascendance.eyrie.refs")
local hunter = require("ascendance.eyrie.enemy.gandron.hunter")
local icon = require("ascendance.eyrie.enemy.gandron.icon")
local data = require("ascendance.eyrie.data.eyrie").gimmick.gandron
local gandron = {}

local API = core.api {
    check = { "app.btable.EmCommonCommand.cCheckLimeStonePoolInArea", "onExecute(ace.btable.cCommandWork)" },
    member = { "app.cEnemyManageInfo", "get_Context()" },
    character = { "app.cEnemyBTableCommandWork", "get_Character()" },
    context = { "app.cEnemyBTableCommandWork", "get_Context()" },
    enemy = { "app.cEnemyContextHolder", "get_Em()" },
    id = { "app.cEnemyContext", "get_EmID()" },
    kind = { "app.cEnemyContext", "get_Category()" },
    continue = { "app.cEnemyContext", "onContinueFlag(app.EnemyDef.CONTINUE_FLAG)" },
    disable = { "app.cEmModuleFeel", "onContinueFlag(app.cEmModuleFeel.CONTINUE_FLAG)" },
    transition = { "app.cEnemyContext", "set_AITransitionOption(app.EnemyDef.AI_TRANSITION_OPTION)" },
    radius = { "app.cEmGridPartition", "getArrayLimitedRadius(via.vec3, System.Single, System.Int32, System.Boolean)" },
    current = { "app.cEmAIStateManager", "get_CurrentAIStateID()" },
    next = { "app.cEmAIStateManager", "get_NextAIStateID()" },
    stage = { "app.cEmModuleArea", "get_CurrentStageNo()" },
    area = { "app.cEmModuleArea", "get_CurrentAreaNo()" },
    pos = { "app.cGameContextHolder", "get_Pos()" },
    valid = { "app.EnemyCharacter", "get_ValidGameObject()" },
    action = { "app.EnemyCharacter", "getCurrentAction()" },
    next_action = { "app.EnemyCharacter", "getNextAction()" },
    actions = { "app.CharacterBase", "get_BaseActionController()" },
    get_action = { "ace.cActionController", "getAction(System.Int32, System.Int32)" },
    action_count = { "ace.cActionController", "getActionNum(System.Int32)" },
    bad_loop = { "app.EmCommonAction.cLoopTimeBadConditionDamageBase", "get_Loop()" },
    loop_time = { "app.EmCommonActionComponent.acBadConditionLoop", "get__LoopTime()" },
    set_start = { "app.EmCommonActionComponent.acLoopTime", "set_StartMotionSetID(app.cMotionSetIDBase)" },
    set_loop = { "app.EmCommonActionComponent.acLoopTime", "set_LoopMotionSetID(app.cMotionSetIDBase)" },
    set_end = { "app.EmCommonActionComponent.acLoopTime", "set_EndMotionSetID(app.cMotionSetIDBase)" },
    set_reaction = { "app.EmCommonActionComponent.acDamageReaction", "setup(ace.ACTION_ID, app.EmCommonActionComponent.acDamageReaction.ATTACKER_TYPE, System.Boolean)" },
    part_damage = { "app.EnemyCharacter", "evDamage_MultiParts(System.Int32, System.Single)" },
    multi_parts = { "app.cEmModuleParts", "get_DmgMultiParts()" },
    part_max = { "app.cValueHolderF_R", "get_MaxValue()" },
    part_reset = { "app.cValueHolderF_R", "reset()" },
    single = { "app.EmCommonAction.cGroupSingleBase", "get_MotionGroupSetID()" },
    double = { "app.EmCommonAction.cGroup2WayBase", "get_MotionGroupSetID()" },
    set_group = { "app.cMotionGroupSetID_Single", "set_ID(System.UInt64)" },
    by_side = { "app.cEmMotionGroupSetID_2Way", "set_IsUseDirInfo(System.Boolean)" },
    net_master = { "app.cEnemyNetMemberInfo", "get_IsMaster()" },
    elder = { "app.EnemyDef", "IDToIsElderDragon(app.EnemyDef.ID)" },
    request_ai = { "app.cEmAIStateManager", "requestChangeState(app.EnemyDef.AI_STATE_ID)" },
    dt = { "via.Component", "get_DeltaTime()" },
    action_context = { "app.cEnemyActionBase", "get_Context()" },
    components = { "app.AppActionUtil.cActionParamEditableArray`1<app.cCharacterActionComponentBase>", "get_DataArray()" },
    begun = { "app.cCharacterActionComponentBase", "set_IsBegun(System.Boolean)" },
    ended = { "app.cCharacterActionComponentBase", "set_IsEnd(System.Boolean)" },
    group = { "app.cMotionGroupSetID_Single", ".ctor(System.UInt64, System.Boolean, System.Boolean)" },
    sided = { "app.cEmMotionGroupSetID_2Way", ".ctor(System.UInt64, System.Boolean, System.Boolean, System.Boolean, System.Boolean, ace.AceUtil.DIR2_LR)" },
    aimed = { "app.cEmMotionGroupSetID_DirectionalDamage", ".ctor()" },
    set_sides = { "app.cEmMotionGroupSetID_DirectionalDamage", "setMotionSetID_DIR4_FBLR(System.UInt64, System.UInt64, System.UInt64, System.UInt64, System.UInt64)" },
    set_motion = { "app.cMotionSetIDBase", "setMotion(app.cCharacterActionSupporter, System.Int32)" },
    motion_end = { "ace.cCharacterMotionSupporter", "isMotionEnd(System.Int32)" },
    actor = { "app.cEnemyActionBase", "get_Chara()" },
    supporter = { "app.cEnemyActionBase", "get_Supporter()" },
    motion = { "app.CharacterBase", "get_Mot()" },
    live = { "via.Component", "get_Valid()" },
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    joint = { "via.Transform", "getJointByName(System.String)" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    pos_world = { "via.Transform", "get_Position()" },
    set_pos = { "via.Transform", "set_Position(via.vec3)" },
    rot = { "via.Transform", "get_Rotation()" },
    set_rot = { "via.Transform", "set_Rotation(via.Quaternion)" },
    up = { "via.Transform", "get_AxisY()" },
    key = { "app.TargetAccessKeyUtil", "makeTargetAccessKey(app.cEnemyContextHolder)" },
    spawn = { "app.GimmickManager", "requestSetGimmick(app.GimmickDef.ID, via.vec3, via.Quaternion, app.TARGET_ACCESS_KEY, System.Action`1<via.GameObject>, System.Int32, System.Boolean, System.Boolean, System.Boolean, System.Byte, app.ItemDef.ID, System.Nullable`1<via.vec3>)" },
    created = { "app.cGimmickInstantiateRequestResult", "get_Gimmick()" },
    cancel_request = { "app.cGimmickInstantiateRequestResult", "requestRemoveContext()" },
    sensor_holder = { "app.GimmickBaseApp", "get_ContextHolder()" },
    sensor_data = { "app.cGimmickContextHolder", "get_Gimmick()" },
    index = { "app.cGimmickInstantiateRequestResult", "get_UniqueIndex()" },
    find = { "app.GimmickManager", "findGimmick_UniqueIndex(System.Int32)" },
    kill = { "ace.GimmickBase`1<app.GimmickDef.ID>", "requestKill()" },
    sensor_mesh = { "ace.GimmickBase`1<app.GimmickDef.ID>", "get_MeshComponent()" },
    mesh_enabled = { "via.render.Mesh", "set_Enabled(System.Boolean)" },
    gimmick_id = { "app.GimmickBaseApp", "get_ID()" },
    state = { "app.GimmickBaseApp", "changeStateApp(ace.GimmickDef.BASE_STATE)" },
    collision = { "app.GimmickBaseApp", "changeCollisionEnable(app.GimmickDef.COLLISION_TYPE, System.Boolean)" },
    updater = { "app.EnemyCharacter", "get_ConstraintUpdater()" },
    setup = { "app.ConstraintUpdater", "setup()" },
    linked = { "app.ConstraintUpdater", "get_isConstrinSetuped()" },
    constraint = { "app.cActivateJointConstraintArg", ".ctor()" },
    target = { "app.cActivateJointConstraintArg", "set_JointDest(via.Joint)" },
    self = { "app.cActivateDirectConstraintArg", "set_JointSelf(via.Joint)" },
    offset = { "app.cActivateDirectConstraintArg", "set_OffsetPosition(via.vec3)" },
    link = { "app.ConstraintUpdater", "activateJointConstrain(app.cActivateJointConstraintArg)" },
    unlink = { "app.ConstraintUpdater", "deactivate(System.Boolean)" },
    speed = { "app.EnemyCharacter", "get_MotionSpeed_Action()" },
    set_speed = { "app.EnemyCharacter", "set_MotionSpeed_Action(System.Single)" },
    controller = { "app.CharacterBase", "get_CharaCtrl()" },
    grounded = { "via.physics.CharacterController", "get_Ground()" },
    wall = { "via.physics.CharacterController", "get_Wall()" },
    enabled = { "via.physics.CollidableBase", "get_Enabled()" },
    layer = { "via.physics.FilterInfo", "set_Layer(System.UInt32)" },
    mask = { "via.physics.FilterInfo", "set_MaskBits(System.UInt32)" },
    filter = { "ace.extension.PhysicsExtensions", "setFilterInfo(via.physics.CastRayQuery, via.physics.FilterInfo)" },
    ray = { "via.physics.CastRayQuery", "setRay(via.vec3, via.vec3)" },
    cast = { "via.physics.System", "castRay(via.physics.CastRayQuery)" },
    count = { "via.physics.CastRayResult", "get_NumContactPoints()" },
    contact = { "via.physics.CastRayResult", "getContactPoint(System.UInt32)" },
    curve = { "app.AppAnimationCurve", ".ctor()" },
    minimum = { "via.AnimationCurve", "set_MinValue(System.Single)" },
    maximum = { "via.AnimationCurve", "set_MaxValue(System.Single)" },
    start_time = { "via.AnimationCurve", "set_LoopStartTime(System.Single)" },
    stop_time = { "via.AnimationCurve", "set_LoopEndTime(System.Single)" },
    wrap = { "via.AnimationCurve", "set_LoopWrapNo(System.Int32)" },
    append = { "via.AnimationCurve", "appendKey(via.KeyFrame)" },
    evaluate = { "via.AnimationCurve", "evaluate(System.Single)" },
    max_time = { "via.AnimationCurve", "get_MaxTime()" },
    interrupt = { "app.cEmAIStateManager", "get_CurrentAIInterruptID()" },
    parts = { "app.EnemyCharacter", "get_PartsController()" },
    parts_on = { "app.mcEnemyPartsController", "enableMultiParts(System.Int32)" },
    parts_off = { "app.mcEnemyPartsController", "disableMultiParts(System.Int32)" },
    attack_move = { "app.EnemyCharacter", "activateCharaCtrlMaskAttackMoveBit()" },
    size = { "app.EnemyCharacter", "activateCharaCtrlChanger(System.Single, System.Single, System.Nullable`1<System.Int32>, System.Single)" },
    hit = { "app.EnemyCharacter", "evHit_AttackPostProcess(app.HitInfo)" },
    incoming = { "app.EnemyCharacter", "evHit_Damage(app.HitInfo)" },
    broken = { "app.EnemyCharacter", "evVitalZero_MultiParts(System.Int32)" },
    attack_data = { "app.HitInfo", "get_AttackData()" },
    damage_data = { "app.HitInfo", "get_DamageData()" },
    damaged = { "app.HitInfo", "get_DamageObj()" },
    calculate = { "app.cEnemyStockDamage", "calcStockDamage(app.cEnemyStockDamage.cCalcDamage, app.cEnemyStockDamage.cPreCalcDamage, app.cEnemyStockDamage.cDamageRate, System.Boolean)" },
    decide = { "app.cEnemyApplyDamageEntity", "decideActionType(ace.Bitset`1<System.Int32>, ace.Bitset`1<System.Int32>, ace.Bitset`1<System.Int32>, ace.Bitset`1<System.Int32>, ace.Bitset`1<System.Int32>, app.cEnemyApplyDamageEntity.cDecideActionArg_Ride, app.EnemyDef.Damage.GIMMICK_REACTION_TYPE)" },
    check_type = { "app.cEnemyApplyDamageEntity", "<decideActionType>g__checkActionType|66_1(app.EnemyDef.Damage.ACTION_TYPE, app.EnemyDef.Damage.ACTION_TYPE, ace.ACTION_ID, app.cEnemyApplyDamageEntity.<>c__DisplayClass66_0)" },
    lookup = { "app.cEnemyApplyDamageEntity", "tryGetDamageAction(app.EnemyDef.Damage.ACTION_TYPE, ace.ACTION_ID)" },
    holder = { "app.EnemyAccessor", "get_ContextHolder()" },
    target_key = { "app.TargetAccessKeyUtil", "makeTargetAccessKey(via.GameObject)" },
    manage = { "app.TargetAccessKeyUtil", "getEnemyManageInfo(app.TARGET_ACCESS_KEY, System.Boolean)" },
    combat = { "app.cEmModuleCombat", "setForceCombat(app.TARGET_ACCESS_KEY, app.cEnemyContextHolder, System.Boolean)" },
    sense = { "app.cEmModuleFeel", "setForce(app.TARGET_ACCESS_KEY)" },
    allow = { "app.cEnemyContext", "offContinueFlag(app.EnemyDef.CONTINUE_FLAG)" },
    health = { "app.EnemyCharacter", "get_HealthMgr()" },
    hp = { "app.cHealthManager", "get_Health()" },
    party = { "app.PlayerManager", "get_QuestPlayerListCount()" },
    ally = { "app.PlayerManager", "findPlayer_StableMemberIndex(System.Int32, app.net_session_manager.SESSION_TYPE)" },
    me = { "app.PlayerManager", "getMasterPlayer()" },
    present = { "app.cPlayerManageInfo", "get_CharacterValid()" },
    body = { "app.cPlayerManageInfo", "get_Object()" },
    hold_limit = { "app.cEnemyActivateValueBase", "requestDisableActivate_StockLimitStop()" },
    accessor = { "app.EnemyAccessor", "get_Character()" },
    damage_parts = { "app.cEmModuleParts", "get_DmgParts()" },
    meat = { "app.cEmModuleParts.cDamageParts", "changeMeat(app.user_data.EmParamParts.MEAT_SLOT)" },
    limit = { "app.cEm1160_00Extend", "checkActionDictionaryExtendCondition(System.Int32)" },
    flee = { "app.cEm1160_00Extend", "isEscape_Unique(app.cEnemyNoticeEscapeDetectorAttribute)" },
    owner = { "app.cEnemyExtendBase", "get_Character()" },
    owner_context = { "app.cEnemyExtendBase", "get_Context()" },
    escape_here = { "app.cEnemyUniqueEscapeResult_TargetPos", ".ctor(via.vec3, System.Boolean, System.Boolean)" },
    warmth = { "app.cFieldAreaInfo", "get_TemperatureType()" },
    set_warmth = { "app.cFieldAreaInfo", "set_TemperatureType(app.FieldDef.TEMPERATURE_TYPE)" },
    enter = { "app.Em1164_50Action.cEmergenceCocoonStart", "doEnter()" },
    update = { "app.Em1164_50Action.cEmergenceCocoonStart", "doUpdate()" },
    exit = { "app.Em1164_50Action.cEmergenceCocoonStart", "doExit()" },
}

local HOST = core.enum("app.FieldDef.STAGE", "ST405")
local SPECIES = core.enum("app.EnemyDef.ID", "EM1160_00_0")
local SENSOR = core.enum("app.GimmickDef.ID", "GM037_000_00")
local DIE = core.enum("app.EnemyDef.AI_STATE_ID", "DIE")
local LIFE = core.enum("app.EnemyDef.AI_STATE_ID", "LIFE")
local CAUTION = core.enum("app.EnemyDef.AI_STATE_ID", "CAUTION")
local ESCAPE = core.enum("app.EnemyDef.AI_STATE_ID", "ESCAPE")
local REPOP = core.enum("app.EnemyDef.AI_STATE_ID", "REPOP")
local OBSTACLE = core.enum("app.EnemyDef.AI_INTERRUPT_ID", "OBSTACLE")
local ANIMAL = core.enum("app.EnemyDef.CATEGORY", "ANIMAL")
local EM1062 = core.enum("app.EnemyDef.ID", "EM1062_00_0")
local EM1166 = core.enum("app.EnemyDef.ID", "EM1154_00_0")
local BOSS = core.enum("app.EnemyDef.CATEGORY", "BOSS")
local ENABLE = core.enum("ace.GimmickDef.BASE_STATE", "ENABLE")
local DISABLE = core.enum("ace.GimmickDef.BASE_STATE", "DISABLE")
local PICKUP = core.enum("app.GimmickDef.COLLISION_TYPE", "SENSOR")
local INVALID = core.enum("app.ItemDef.ID", "INVALID")
local FREEZE = core.enum("app.EnemyDef.AI_TRANSITION_OPTION", "DISABLE_ALL")
local IMPORTANT = core.enum("app.EnemyDef.AI_TRANSITION_OPTION", "DISABLE_ALL_IGNORE_IMPORTANT")
local FREE = core.enum("app.EnemyDef.AI_TRANSITION_OPTION", "NONE")
local FEEL = core.enum("app.cEmModuleFeel.CONTINUE_FLAG", "DISABLE_FEEL_SENSER")
local CONTEXT = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_CONTEXT_MODE")
local CULL = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_CULLING_CONTEXT_MODE")
local SLEEP = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_DEEP_SLEEP")
local GRAVITY = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_GRAVITY")
local DEATH = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_DIE")
local DAMAGE = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_DAMAGE_ACTION")
local PRESS = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_PRESS")
local NAGAMONO = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_NAGAMONO")
local TERRAIN = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_MANUAL_TERRAIN_ADJUSTER")
local FRAME_SKIP = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_FRAME_SKIP")
local SINK = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_SAND_SINK")
local NO_COMBAT = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_COMBAT_ACCEPT")
local QUEST = core.enum("app.net_session_manager.SESSION_TYPE", "QUEST")
local HOT = core.enum("app.FieldDef.TEMPERATURE_TYPE", "HOT")
local MILD = core.enum("app.FieldDef.TEMPERATURE_TYPE", "NORMAL")
local BODY = core.enum("app.user_data.EmParamParts.MEAT_SLOT", "NORMAL")
local CORPSE = core.enum("app.user_data.EmParamParts.MEAT_SLOT", "CUSTOM1")
local FALLEN_RIGHT = core.enum("app.EnemyDef.DOWN_DIR", "RIGHT")
local FALLEN_LEFT = core.enum("app.EnemyDef.DOWN_DIR", "LEFT")
local BLAST = core.enum("app.EnemyDef.Damage.ACTION_TYPE", "BLAST")
local wait, hold, roll, react = data.WaitParam, data.HoldParam, data.RollingParam, data.reaction

-- cEm1167_00Extend.requestStockLimitStopCondition (0xd53c60).
local STOPPED = {
    core.enum("app.EnemyDef.CONDITION", "PARALYSE"),
    core.enum("app.EnemyDef.CONDITION", "PARALYSE_EM"),
    core.enum("app.EnemyDef.CONDITION", "SLEEP"),
    core.enum("app.EnemyDef.CONDITION", "SLEEP_EM"),
    core.enum("app.EnemyDef.CONDITION", "STUN"),
    core.enum("app.EnemyDef.CONDITION", "STUN_EM"),
}

-- Start, loop and end from the constructors 0xf75610, 0xf7ef60 and 0xf88770.
local LOOPS = {
    paralyse = { 0x3d72231645ed, 0x33935d1968bf, 0x4c1658e35fa6 },
    sleep = { 0x35a096a80065, 0x3bde155a02fb },
    flash = { 0x38fbce469ad8, 0x38c032d7dc05, 0x3a1cc812f6db },
}

local CURLED = 0x40d016a2708b
local STARTS = { curl = 0x453eaa0edf04, knocked = 0x3bbeba1fc8a0 }

-- These two always use the left side (0xf88820, 0xf8887d).
local LEFT = { [0x38c032d7dc05] = true, [0x3a1cc812f6db] = true }

-- cEm1167TrapMode.updateTrapWait/Hold/Rolling/Place/End.
local flags = {
    wait = { CONTEXT, CULL, SLEEP },
    hold = { NAGAMONO, CONTEXT, CULL, SLEEP, GRAVITY, DEATH, DAMAGE, PRESS },
    rolling = { CONTEXT, CULL, SLEEP, DEATH, DAMAGE, TERRAIN, FRAME_SKIP },
    place = { CONTEXT, CULL, SLEEP, GRAVITY, DEATH, DAMAGE, PRESS },
    ending = { CONTEXT, CULL, SLEEP, FRAME_SKIP },
}

local function pin(enemy, phase)
    for _, flag in ipairs(flags[phase]) do
        enemy:call(API.continue, flag)
    end

    if phase ~= "ending" then
        enemy:get_field("Feel"):call(API.disable, FEEL)
    end

    enemy:call(API.transition, (phase == "wait" or phase == "ending") and IMPORTANT or FREEZE)
end

local function excluded(pos)
    for _, zone in ipairs(data.zones) do
        local x, z = pos.x - zone.x, pos.z - zone.z
        local y = pos.y - math.max(zone.bottom, math.min(zone.top, pos.y))
        if x * x + y * y + z * z <= zone.radius * zone.radius then
            return true
        end
    end

    return false
end

local active
local actors, sensors, retired, flights, records = {}, {}, {}, {}, {}
local elder = sdk.find_type_definition("app.EnemyDef"):get_method(API.elder)
local target_util = sdk.find_type_definition("app.TargetAccessKeyUtil")
local make_key = target_util:get_method(API.key)
local target_key = target_util:get_method(API.target_key)
local manage = target_util:get_method(API.manage)

local function owned(enemy)
    local net = enemy:get_field("NetInfo")
    return not net or net:call(API.net_master)
end

local function local_context(holder)
    local enemy = holder and holder:call(API.enemy)
    local area = enemy and enemy:get_field("Area")
    if area and area:call(API.stage) == HOST and enemy:call(API.id) == SPECIES then
        return enemy
    end
end

local function route_allowed(enemy)
    local mask = data.areas[enemy:get_field("AreaMoveRouteID") & 0xffffffff]
    local area = enemy:get_field("Area"):call(API.area)
    return mask and mask & (1 << (area & 31)) ~= 0
end

-- cEm1167TrapMode.searchBossEnemy (0x446d30).
local function nearby(pos, entering)
    local analyzer = sdk.get_managed_singleton("app.EnemyWorldAnalyzer")
    local grid = analyzer and analyzer:get_field("_GridPartitionByAllEnemy")
    local radius = entering and wait.SearchBossEnemyRangeToTrap or wait.SearchBossEnemyRangeToFourLegs

    local list = grid and refs.fresh(grid:call(API.radius, pos, radius, -1, false))

    if not list then
        return false
    end

    for i = 0, refs.length(list) - 1 do
        local info = refs.entry(list, i)
        local holder = info and info:call(API.member)
        local enemy = holder and holder:call(API.enemy)
        if enemy and enemy:call(API.kind) == BOSS and (not entering or not elder:call(nil, enemy:call(API.id))) then
            local ai = enemy:get_field("AIStateManager")
            if ai and ai:call(API.current) ~= DIE and ai:call(API.next) ~= DIE then
                return true
            end
        end
    end

    return false
end

local function check(work)
    local holder = work:call(API.context)
    local enemy = local_context(holder)
    if not enemy then
        return
    end

    local actor = work:call(API.character)
    if not actor or not owned(enemy) or not route_allowed(enemy) then
        return 0
    end

    local state = actors[actor:get_address()]
    if state and (state.action or state.cooldown > 0) then
        return 0
    end

    local action = actor:call(API.action)
    if action and action:get_field("_UniqueAttrBit") & 1 ~= 0 then
        return 0
    end

    local pos = holder:call(API.pos)
    return not excluded(pos) and nearby(pos, true) and 1 or 0
end

-- get_GameObject throws on a destroyed component.
local function owner(component)
    return component and component:call(API.live) and component:call(API.object)
end

local function transform(component)
    local object = owner(component)
    return object and object:call(API.transform)
end

local function motion(group)
    if LEFT[group] then
        local sided = sdk.create_instance("app.cEmMotionGroupSetID_2Way"):add_ref()
        sided:call(API.sided, group, false, false, false, true, 0)
        return sided
    end

    local single = sdk.create_instance("app.cMotionGroupSetID_Single"):add_ref()
    single:call(API.group, group, false, false)
    return single
end

local function show(state, id)
    id:call(API.set_motion, state.action:call(API.supporter), 0)
    id:release()
end

local function play(state, phase, group)
    show(state, motion(group))
    state.phase, state.elapsed, state.flinch = phase, 0, nil
end

local function react_to(action, category, index)
    assert(action:get_type_definition():is_a("app.EmCommonAction.cDamageSleepBase"))
    local id = ValueType.new(sdk.find_type_definition("ace.ACTION_ID"))
    id:set_field("_Category", category)
    id:set_field("_Index", index)
    action:get_field("_ReactionComp"):call(API.set_reaction, id, 0, false)
end

local function equip(actor)
    local controller = actor:call(API.actions)
    local list, moves = {}, {}

    for name, index in pairs(react.slots) do
        list[name] = assert(controller:call(API.get_action, index, 0), "missing Gandron action")
        moves[list[name]:get_address()] = name
    end

    moves[controller:call(API.get_action, react.stunned, 0):get_address()] = "stunned"

    for name, groups in pairs(LOOPS) do
        -- awake (0x3b1c270) has already copied the motions into the inner loop.
        local loop = list[name]:call(API.bad_loop):call(API.loop_time)

        for i, method in ipairs({ API.set_start, API.set_loop, API.set_end }) do
            local id = groups[i] and motion(groups[i])
            loop:call(method, id)

            if id then
                id:release()
            end
        end
    end

    -- 0xf9a2de, 0xfa8cfe.
    list.die:call(API.single):call(API.set_group, 0x3266777ecc18)
    local side = list.die_down:call(API.double)
    side:call(API.set_group, 0x3031101ae9b8)
    side:call(API.by_side, true)

    -- 0xf7ef60 has no reaction, 0x1070d70 uses cDamageMin.
    react_to(list.sleep, -1, -1)
    react_to(controller:call(API.get_action, react.asleep, 0), 0, react.small)
    return moves
end

local function gear(actor)
    local key = actor:get_address()
    local record = records[key]
    if not record then
        record = { refs = {}, caution = 0, moves = {} }
        records[key] = record
    end

    -- A new enemy has no actions yet.
    local controller = not record.equipped and actor:call(API.actions)
    if controller and controller:call(API.action_count, 0) > 0 then
        record.equipped = true
        record.moves = core.guard("Gandron moves", equip, actor) or {}
    end

    return record
end

local function stop_limits(enemy)
    local conditions = enemy:get_field("Conditions"):get_field("_Conditions")

    for _, id in ipairs(STOPPED) do
        local condition = refs.entry(conditions, id)
        if condition then
            condition:call(API.hold_limit)
        end
    end
end

-- acDownSetting (0x8441cb0, 0x8441df0).
local function lie(state, rest)
    state.lying, state.fallen, state.rest = true, true, rest
    state.enemy:set_field("DownDirection", math.random(FALLEN_RIGHT, FALLEN_LEFT))
end

local function rise(state)
    if not state.lying then
        return
    end

    state.lying = nil
    local ai = state.enemy:get_field("AIStateManager")
    local now, coming = ai:call(API.current), ai:call(API.next)
    if now ~= DIE and now ~= REPOP and coming ~= DIE and coming ~= REPOP then
        state.enemy:set_field("DownDirection", 0)
    end
end

-- cEm1167TrapMode.getNearPlayer (0x5d9f210).
local function nearest(pos)
    local manager = sdk.get_managed_singleton("app.PlayerManager")
    local alone = not manager or manager:call(API.party) <= 0
    local found, best = nil, wait.ForceCombatPlayerRange

    for i = 0, alone and 0 or 3 do
        local info = manager and (alone and manager:call(API.me) or not alone and manager:call(API.ally, i, QUEST))
        local body = info and info:call(API.present) and info:call(API.body)
        if body then
            local distance = (body:call(API.transform):call(API.pos_world) - pos):length()
            if distance < best then
                found, best = body, distance
            end
        end
    end

    return found
end

-- cEm1167_00Extend.setForceCombatNearPlayer (0x5d9efb0).
local function provoke(state)
    local health = state.actor:call(API.health)
    if not health or health:call(API.hp) <= 0 then
        return
    end

    local enemy = state.enemy
    local target = nearest(transform(state.actor):call(API.pos_world))
    if target then
        enemy:call(API.allow, NO_COMBAT)
        enemy:call(API.transition, FREE)
        enemy:get_field("Combat"):call(API.combat, target_key:call(nil, target), state.holder, false)
    elseif state.guest then
        enemy:get_field("Feel"):call(API.sense, state.guest)

        local ai = enemy:get_field("AIStateManager")
        if ai:call(API.current) ~= CAUTION and ai:call(API.next) ~= CAUTION then
            ai:call(API.request_ai, CAUTION)
        end
    end
end

local function set_enabled(state, enabled)
    local item = state.gimmick
    if owner(item) then
        item:call(API.state, enabled and ENABLE or DISABLE)
        item:call(API.collision, PICKUP, enabled)
    end
end

local function spawn(state)
    local manager = sdk.get_managed_singleton("app.GimmickManager")
    local pos = state.holder:call(API.pos)
    local optional = ValueType.new(sdk.find_type_definition("System.Nullable`1<via.vec3>"))

    local result = manager:call(API.spawn, SENSOR, pos, Quaternion.new(1, 0, 0, 0),
        make_key:call(nil, state.holder), nil, -1, true, true, false, 0, INVALID, optional)
    if result then
        state.request = refs.hold(state, result)
    end
end

local function resolve(state)
    if not state.request or state.gimmick then
        return
    end

    local item = state.request:call(API.created)
    local index = state.request:call(API.index)
    if not item and index ~= -1 then
        local manager = sdk.get_managed_singleton("app.GimmickManager")
        item = manager and manager:call(API.find, index)
    end

    local object = owner(item)
    local holder = object and item:call(API.sensor_holder)
    if holder and holder:call(API.sensor_data) and item:call(API.gimmick_id) == SENSOR then
        state.gimmick = refs.hold(state, item)
        state.item_key = item:get_address()
        state.object_key = object:get_address()
        sensors[state.item_key], sensors[state.object_key] = state, state
        core.guard("Gandron icon", icon.prefetch)
    end
end

local function lookup(obj)
    return obj and sensors[obj:get_address()]
end

local function forget(state)
    resolve(state)
    local item = state.gimmick
    if item then
        retired[state.item_key] = { refs = {}, object_key = state.object_key, handle = state }
        retired[state.item_key].item = refs.hold(retired[state.item_key], item)

        if owner(item) then
            item:call(API.kill)
        end
    elseif state.request then
        state.request:call(API.cancel_request)
    end

    state.gimmick, state.request = nil, nil
end

local function valid(state, player)
    return state and state.drop == nil and state.gimmick and state.player and player and state.player:get_address() == player:get_address()
        and state.actor:call(API.valid) and owner(state.gimmick) and owned(state.enemy) and active()
end

local function claim(state, player)
    if not state or not player or not state.gimmick or state.player or state.standing or state.phase ~= "wait" or not state.actor:call(API.valid)
        or not owner(state.gimmick) or not owned(state.enemy) or not active() then
        return false
    end

    state.player = refs.hold(state, player)
    return true
end

-- mcGimmickConstraint.onInitialize (0x6140416). Even the active check needs _ConstrainObject.
local function ready(updater)
    if not owner(updater) or not updater:get_field("_MiniCompUpdator_LateUpdate") then
        return false
    end

    updater:call(API.setup)
    return updater:get_field("_ConstrainObject") ~= nil
end

local function activate(updater, arg, dest, own, offset)
    arg:call(API.constraint)
    arg:call(API.target, dest)

    if own then
        arg:call(API.self, own)
    end

    if offset then
        arg:call(API.offset, offset)
    end

    updater:call(API.link, arg)
    return updater:call(API.linked)
end

local function constrain(updater, dest, own, offset)
    local arg = sdk.create_instance("app.cActivateJointConstraintArg"):add_ref()
    local linked = core.guard("Gandron joint", activate, updater, arg, dest, own, offset)
    arg:release()

    if not linked then
        updater:call(API.unlink, false)
    end

    return linked
end

-- activeConstGimmick (0xd4a95b0) uses different joint names on the two models.
local function attach(state, player, joint, offset)
    if not joint or not valid(state, player) or state.phase ~= "wait" then
        return false
    end

    local object = state.gimmick:call(API.object)
    local sensor = object:call(API.component, sdk.typeof("app.ConstraintUpdater"))
    local actor = state.actor:call(API.updater)
    local dest = object:call(API.transform):call(API.joint, "Root")
    local own = transform(state.actor):call(API.joint, "root")
    if not (dest and own and ready(sensor) and ready(actor)) then
        return false
    end

    if not constrain(sensor, joint, nil, offset) then
        return false
    end

    if not constrain(actor, dest, own, Vector3f.new(table.unpack(hold.GimmickConstOffset))) then
        sensor:call(API.unlink, false)
        return false
    end

    state.sensor_link = refs.hold(state, sensor)
    state.actor_link = refs.hold(state, actor)
    set_enabled(state, false)
    state.guest = target_key:call(nil, player:call(API.object))
    state.held, state.claims = true, state.claims + 1
    state.phase, state.elapsed = "hold", 0
    pin(state.enemy, "hold")
    return true
end

local function unlink_sensor(state)
    if state.sensor_link then
        if owner(state.gimmick) then
            state.sensor_link:call(API.unlink, false)
        end

        state.sensor_link = nil
    end
end

local function unlink(state)
    if state.actor_link then
        if state.actor:call(API.valid) then
            state.actor_link:call(API.unlink, false)
        end

        state.actor_link = nil
    end

    unlink_sensor(state)
    state.held, state.player, state.drop = false, nil, nil
end

local set_filter = sdk.find_type_definition("ace.extension.PhysicsExtensions"):get_method(API.filter)
local cast_ray = sdk.find_type_definition("via.physics.System"):get_method(API.cast)

local function curve(state, spec)
    local result = refs.hold(state, sdk.create_instance("app.AppAnimationCurve"))
    result:call(API.curve)
    result:call(API.minimum, spec.low)
    result:call(API.maximum, spec.high)

    for _, row in ipairs(spec.keys) do
        local key = ValueType.new(sdk.find_type_definition("via.KeyFrame"))

        for i, word in ipairs(row) do
            key:write_dword((i - 1) * 4, word)
        end

        result:call(API.append, key)
    end

    result:call(API.start_time, spec.start)
    result:call(API.stop_time, spec.stop)
    result:call(API.wrap, spec.wrap)
    return result
end

local function sample(query, pos, rotation, offset, length)
    local delta = core.turned(rotation, Vector3f.new(table.unpack(offset)))
    local start = Vector3f.new(pos.x + delta.x, pos.y + delta.y, pos.z + delta.z)
    query:call(API.ray, start, Vector3f.new(start.x, start.y - length, start.z))
    local result = cast_ray:call(nil, query)
    if result and result:call(API.count) > 0 then
        local contact = result:call(API.contact, 0)
        return contact:get_field("Position").y, contact:get_field("Normal").y
    end
end

-- cEm1167TrapMode.setRollingSpeedCurve, setRollingRotCurve.
local function make_ray(state)
    local filter = refs.hold(state, sdk.create_instance("via.physics.FilterInfo"))
    local query = refs.hold(state, sdk.create_instance("via.physics.CastRayQuery"))
    filter:call(API.layer, 4)
    filter:call(API.mask, 0)
    set_filter:call(nil, query, filter)
    return query
end

local function terrain(state, target)
    local pos, rotation = target:call(API.pos_world), target:call(API.rot)
    local query = make_ray(state)

    local start, previous
    local slope = 0

    for _, row in ipairs(roll.RayParamFrontArray) do
        local height, up = sample(query, pos, rotation, row.RayStartPos, row.RayLength)
        if height then
            if not start then
                if math.deg(math.acos(math.max(-1, math.min(1, up)))) >= roll.RollingSpeedChangeNormal then
                    start, previous = height, height
                end
            else
                if math.abs(start - height) > roll.RollingSpeedRateChangeDiffHeight then
                    slope = slope + (height < previous and 1 or height > previous and -1 or 0)
                end

                previous = height
            end
        end
    end

    local side = 0

    for _, row in ipairs(roll.RayParamSideArray) do
        local left = sample(query, pos, rotation, row.RayStartPosLeft, row.RayLength)
        local right = sample(query, pos, rotation, row.RayStartPosRight, row.RayLength)
        if left and right and math.abs(left - right) >= 3 then
            side = side + (right > left and 1 or -1)
        end
    end

    state.slow = slope < 0

    state.speed = curve(state, slope > 0 and roll.RollingSpeedCurveFast
        or state.slow and roll.RollingSpeedCurveSlow or roll.RollingSpeedCurveNormal)
    state.turn = side ~= 0 and curve(state, roll.RollingRotCurve)
    state.sign, state.degrees = side > 0 and 1 or -1, 0
end

local function stop_roll(state)
    flights[state] = nil

    if state.previous_speed ~= nil then
        if state.actor:call(API.valid) then
            state.actor:call(API.set_speed, state.previous_speed)
        end

        state.previous_speed = nil
    end
end

local function down(state, hit)
    stop_roll(state)
    lie(state, roll.DownLoopSec)
    play(state, "down", hit and 0x4e79e1f389a7 or 0x4df98539efdb)
end

local function rolling(state, frames)
    local target = transform(state.actor)
    state.progress = state.progress + frames
    state.actor:call(API.set_speed, state.speed:call(API.evaluate, state.progress))

    if state.turn then
        local degrees = state.turn:call(API.evaluate, state.progress)
        local angle = math.rad(degrees - state.degrees) * state.sign / 2
        local q = core.product(Quaternion.new(math.cos(angle), 0, math.sin(angle), 0), target:call(API.rot))
        target:call(API.set_rot, Quaternion.new(q.w, q.x, q.y, q.z))
        state.degrees = degrees
    end

    local pos = target:call(API.pos_world)
    pos.y = pos.y + roll.RollingGravity
    target:call(API.set_pos, pos)
    local ctrl = state.actor:call(API.controller)
    if ctrl:call(API.enabled) and not ctrl:call(API.grounded) then
        return
    end

    state.elapsed = state.elapsed + frames / 60

    local delta = pos - state.origin
    if delta:length() >= roll.RollingDistance * 0.5 then
        down(state, false)
    elseif state.hit or ctrl:call(API.wall) then
        down(state, true)
    elseif state.slow and state.progress >= state.speed:call(API.max_time) or state.elapsed >= roll.RollingLoopSec then
        down(state, false)
    end
end

-- What the ending does on exit: provoke 0x5d9ef70, escape 0xadb4f40, or only leave the mode.
local function begin_exit(state, phase, group, finish)
    forget(state)
    state.finish = finish
    play(state, phase, group)
end

local function release(state, player, kind)
    if not valid(state, player) or not state.held then
        return false
    end

    state.held, state.drop = false, kind
    return true
end

-- deactiveConstGimmick (0xd4a7649) copies the hunter's rotation, then levels the local Y axis.
local function detach(state, source)
    unlink(state)
    local target = transform(state.actor)

    if source then
        target:call(API.set_rot, source:call(API.rot))
    end

    local up = target:call(API.up)
    local level

    if up.y >= -0.9998999834060669 then
        local scale = math.sqrt(2 * (1 + up.y))
        level = Quaternion.new(scale * 0.5, -up.z / scale, 0, up.x / scale)
    else
        local x, y, z = up.y, -up.x, 0

        if math.abs(up.x) < 0.00009999999747378752 then
            x, y, z = 0, up.z, -up.y
        end

        local length = math.sqrt(x * x + y * y + z * z)
        level = Quaternion.new(0, x / length, y / length, z / length)
    end

    local q = core.product(level, target:call(API.rot))
    target:call(API.set_rot, Quaternion.new(q.w, q.x, q.y, q.z))
    return target
end

local function drop(state, kind)
    local player = state.player
    local source = transform(player)
    local target = detach(state, source)

    if source and kind == data.hunter.thrown then
        forget(state)
        terrain(state, target)
        state.thrower = refs.hold(state, player:call(API.object))
        flights[state] = true
        play(state, "throw", 0x49a7ac404c04)
    elseif source and kind == data.hunter.placed and not excluded(target:call(API.pos_world)) then
        local spent = state.claims >= hold.HoldCountLimit
        if spent or not route_allowed(state.enemy) then
            begin_exit(state, "ending", 0x4d7deb939b3c, spent and "provoke" or "leave")
        else
            local pos = target:call(API.pos_world)
            local height = sample(make_ray(state), pos, target:call(API.rot), data.PlaceParam.RayOffset, data.PlaceParam.RayLength)
            if height then
                target:call(API.set_pos, Vector3f.new(pos.x, height, pos.z))
            end

            play(state, "place", CURLED)
        end
    else
        begin_exit(state, "escape", 0x4242ce3e536a, "provoke")
    end
end

local function cancel(state, player)
    if not state or state.drop ~= nil or not player or not state.player or state.player:get_address() ~= player:get_address() then
        return
    end

    if state.held and state.actor:call(API.valid) and active() then
        drop(state)
    else
        unlink(state)

        if state.phase == "wait" then
            set_enabled(state, true)
        end
    end
end

local function hit(state, info)
    local obj = info:call(API.damaged)
    local member = obj and manage:call(nil, target_key:call(nil, obj), false)
    local holder = member and member:call(API.member)
    local enemy = holder and holder:call(API.enemy)
    if not enemy or enemy:call(API.kind) == ANIMAL then
        return
    end

    local id = enemy:call(API.id)
    if id == EM1062 or id == EM1166 then
        return
    end

    if state.thrower then
        enemy:get_field("Combat"):call(API.combat, target_key:call(nil, state.thrower), holder, false)
    end

    state.hit = enemy:call(API.kind) == BOSS
end

local pointer = sdk.find_type_definition("System.UInt64")

local function dereference(arg)
    local ref = sdk.to_int64(arg) & 0x7fffffffffffffff
    if ref ~= 0 then
        return sdk.to_managed_object(sdk.to_ptr(sdk.get_native_field(sdk.to_ptr(ref), pointer, "m_value")))
    end
end

local function airborne(key)
    for state in pairs(flights) do
        local source = state.enemy:get_field("ThisKey")
        if key:get_field("Category") == source:get_field("Category")
            and key:get_field("UniqueIndex") == source:get_field("UniqueIndex") and owned(state.enemy) then
            return true
        end
    end
end

local integer = sdk.find_type_definition("System.Int32")
local action_id = sdk.find_type_definition("ace.ACTION_ID")
local buildup, deciding = {}, {}

-- Beta condition EM1167_REACTION, filled in 0x5f654f0.
local function accumulate(stock, enemy)
    local id = enemy:call(API.id)
    local rule = data.impact.reactions[id]
    if not rule then
        return
    end

    local key, index = stock:get_address(), enemy:get_field("ThisKey"):get_field("UniqueIndex")
    local entry = buildup[key]

    if not entry or entry.index ~= index then
        entry = { rule = rule, index = index, value = 0, limit = rule.limit }
        buildup[key] = entry
    end

    entry.value = math.min(entry.value + data.impact.stock, entry.limit)
end

-- Beta 0x896a40 applies the target preset after the multipliers at base 0x5ffc82d.
local function impact(args)
    local pre = dereference(args[4])
    if not pre or not pre:get_type_definition():is_a("app.cEnemyStockDamage.cPreCalcDamage")
        or pre:get_field("Attack") ~= 0 or pre:get_field("FixAttack") ~= 0 then
        return
    end

    local common = pre:get_field("Common")
    if not common or not common:get_type_definition():is_a("app.cEnemyStockDamage.cCalcDamageCommon")
        or not airborne(common:get_field("Attacker")) then
        return
    end

    local stock = sdk.to_managed_object(args[2])
    local holder = stock:get_field("_Accessor"):call(API.holder)
    local enemy = holder and holder:call(API.enemy)
    local power = enemy and data.impact.power[enemy:call(API.id)]
    local conditions = power and enemy:get_field("Conditions")
    if not conditions or not conditions:get_field("_Enable") then
        return
    end

    accumulate(stock, enemy)
    local rate = dereference(args[5])
    if not rate or not rate:get_type_definition():is_a("app.cEnemyStockDamage.cDamageRate") then
        return
    end

    local multiplier = rate:get_field("Sleep") * rate:get_field("Difficulity") * rate:get_field("Hide")
        * rate:get_field("FromEmPost") * rate:get_field("ForAnimal") * rate:get_field("RidingOther") * rate:get_field("PorterRidingShell")
    if multiplier > 0 then
        thread.get_hook_storage().impact = pre
        pre:set_field("FixAttack", power / multiplier - common:get_field("SkillAdditionalDamge"))
    end
end

local function address(arg)
    return sdk.to_int64(arg) & 0x7fffffffffffffff
end

local function begin_reaction(args)
    local entity = sdk.to_managed_object(args[3])
    local entry = buildup[entity:get_field("_Stock"):get_address()]
    if entry and entry.value >= entry.limit then
        local key = entity:get_address()
        deciding[key] = { entity = entity, entry = entry }
        thread.get_hook_storage().deciding = key
    end
end

local function curled(state)
    return state and (state.phase == "wait" or state.phase == "curl")
end

-- cEm1167_00Extend.checkActionDictionaryExtendCondition (0xd45d1b0). EM1160 answers the rest.
local function limited(id, actor, enemy)
    local limits, state = react.limits, actors[actor:get_address()]
    if id == limits.wait then
        return curled(state) and 1 or 0
    elseif id == limits.ready then
        return not (state and state.action) and route_allowed(enemy) and 1 or 0
    elseif id == limits.ending then
        return state and state.action and (state.finish or state.fallen) and 1 or 0
    end
end

local function ready_for(move, entity)
    if not move.when then
        return true
    end

    local accessor = entity:get_field("_Stock"):get_field("_Accessor")
    return limited(move.when, accessor:call(API.accessor), accessor:call(API.holder):call(API.enemy)) == 1
end

-- The beta checks EM1167_DAMAGE right before BLAST (0x90f4cb). The base game has no such type, so BLAST carries it.
local function choose_reaction(args)
    local frame = deciding[address(args[2])]
    if not frame or sdk.to_int64(args[3]) & 0xffffffff ~= BLAST then
        return
    end

    local id = ValueType.new(action_id)

    for _, move in ipairs(frame.entry.rule.moves) do
        if ready_for(move, frame.entity) and frame.entity:call(API.lookup, move.type, id)
            and (not move.action or id:get_field("_Index") == move.action) then
            local target = sdk.to_ptr(address(args[5]))
            sdk.set_native_field(target, action_id, "_Category", id:get_field("_Category"))
            sdk.set_native_field(target, action_id, "_Index", id:get_field("_Index"))
            sdk.set_native_field(sdk.to_ptr(address(args[4])), integer, "m_value", BLAST)
            frame.chosen = true
            return 1
        end
    end
end

local function finish_reaction(key, result)
    local frame = deciding[key]
    deciding[key] = nil
    local entry = frame.entry

    if frame.chosen and sdk.get_native_field(sdk.to_ptr(address(result)), integer, "m_value") == BLAST then
        entry.value, entry.limit = 0, math.min(entry.limit + entry.rule.add, entry.rule.max)
    else
        -- cEnemyActivateValueBase.toLimitStop: the next hit fills it again.
        entry.value = entry.limit - 1
    end
end

-- EM1167.adjustDamageParam (0x5e354d0) runs before stock damage.
local function scale_attack(info)
    local damage = info:call(API.damage_data)
    local attack = info:call(API.attack_data)

    if not damage or not damage:get_type_definition():is_a("app.cDamageParamEm") or damage:get_field("IsArrowFlipCollision")
        or not attack or not attack:get_type_definition():is_a("app.cAttackParamBase") then
        return
    end

    local kind = attack:get_type_definition():get_full_name()
    local rate = kind == "app.cAttackParamPl" and wait.DamageRate_Player
        or kind == "app.cAttackParamEm" and wait.DamageRate_Enemy or wait.DamageRate_Other

    local values = {
        _Attack = attack:get_field("_Attack"),
        _FixAttack = attack:get_field("_FixAttack"),
        _AttrValue = attack:get_field("_AttrValue"),
    }

    local storage = thread.get_hook_storage()
    storage.attack, storage.values = attack, values

    for field, value in pairs(values) do
        attack:set_field(field, value * rate)
    end
end

local function waiting(state, dt)
    resolve(state)
    local sensor = transform(state.gimmick)
    if sensor then
        sensor:call(API.set_pos, transform(state.actor):call(API.pos_world))
    end

    state.wait = state.wait + dt
    if state.player or state.wait < wait.WaitTime then
        return
    end

    if not state.standing then
        state.search = state.search - dt
        if state.search > 0 then
            return
        end

        state.search = wait.SearchBossEnemyTime

        if nearby(state.holder:call(API.pos), false) then
            return
        end

        state.standing = 0
        set_enabled(state, false)
    end

    state.standing = state.standing + dt
    if state.standing >= wait.WaitEndTime then
        begin_exit(state, "ending", 0x4cd8a97f7417, "provoke")
    end
end

local function carry(state)
    if not state.player or not transform(state.player) or excluded(state.holder:call(API.pos)) then
        drop(state)
    elseif state.phase == "hold" and state.elapsed >= hold.HoldTime then
        play(state, "warning", 0x4667612caa17)
    elseif state.phase == "warning" and state.elapsed >= hold.HoldEscapeSignTime then
        drop(state)
    end
end

local function launch(state, frames, finished)
    local phase = state.phase
    local ctrl = state.actor:call(API.controller)

    if phase == "rolling" then
        rolling(state, frames)
    elseif state.hit or ctrl:call(API.wall) then
        down(state, true)
    elseif phase == "throw" and finished then
        if ctrl:call(API.grounded) then
            play(state, "land", 0x460d8f1ffec5)
        else
            play(state, "air", 0x45f4195e9aac)
        end
    elseif phase == "air" and ctrl:call(API.grounded) then
        play(state, "land", 0x460d8f1ffec5)
    elseif phase == "land" and finished then
        state.origin = transform(state.actor):call(API.pos_world)
        state.progress = 0
        state.previous_speed = state.actor:call(API.speed)
        play(state, "rolling", 0x42e25103f982)
    end
end

local function fallen(state, finished)
    local phase = state.phase
    if phase == "escape" and finished then
        play(state, "fall", 0x46b61a1977bc)
    elseif phase == "fall" and state.actor:call(API.controller):call(API.grounded) then
        play(state, "ending", 0x4b22c5aa3458)
    elseif phase == "down" and finished then
        play(state, "down_loop", 0x38c032d7dc05)
    elseif phase == "down_loop" and state.elapsed >= state.rest then
        if not state.finish then
            rise(state)
            state.finish = state.hit and "escape" or "provoke"
        end

        play(state, "ending", 0x3a1cc812f6db)
    end
end

local function update(state)
    local actor = state.actor
    if not owned(state.enemy) or not actor:call(API.valid) then
        return 1
    end

    local frames = actor:call(API.dt)
    local dt = frames / 60
    local phase = state.phase
    if phase ~= "rolling" then
        state.elapsed = state.elapsed + dt
    end

    local finished = actor:call(API.motion):call(API.motion_end, 0)

    if state.lying then
        state.enemy:call(API.continue, SINK)
    end

    if state.fallen then
        stop_limits(state.enemy)
    end

    if state.flinch and finished then
        state.flinch = nil
        show(state, motion(CURLED))
    end

    if state.drop ~= nil and not state.sensor_link then
        pin(state.enemy, state.drop == data.hunter.thrown and "rolling" or "place")
        drop(state, state.drop)
    elseif phase == "curl" then
        pin(state.enemy, "wait")
        state.wait = state.wait + dt

        if finished then
            play(state, "wait", CURLED)
            spawn(state)
        end
    elseif phase == "wait" then
        pin(state.enemy, "wait")
        waiting(state, dt)
    elseif phase == "place" then
        pin(state.enemy, "place")

        if state.elapsed >= wait.PlaceTime then
            set_enabled(state, true)
            state.phase, state.elapsed = "wait", 0
        end
    elseif phase == "hold" or phase == "warning" then
        pin(state.enemy, "hold")
        carry(state)
    elseif phase == "throw" or phase == "air" or phase == "land" or phase == "rolling" then
        pin(state.enemy, "rolling")
        actor:call(API.attack_move)
        actor:call(API.size, 0.5, 1, state.layer, 0.01)
        launch(state, frames, finished)
    else
        pin(state.enemy, "ending")

        if phase == "ending" and finished then
            return 1
        end

        fallen(state, finished)
    end

    return 0
end

local function clear(key)
    local state = actors[key]
    actors[key] = nil

    if state and state.action then
        unlink(state)
        forget(state)
        stop_roll(state)
        rise(state)
        refs.release(state)
    end
end

-- reset (0xe0ced0) empties both timers, which start full on a new Gandron.
local function rest(actor)
    gear(actor).used = true
    actors[actor:get_address()] = { cooldown = wait.TrapModeCoolTime }
end

local function finish(actor)
    local key = actor:get_address()
    local state = actors[key]
    if state and state.finish == "provoke" then
        core.guard("Gandron provoke", provoke, state)
    elseif state and state.finish == "escape" then
        gear(actor).flee = true
    end

    clear(key)
    rest(actor)
end

-- A trap move keeps the mode for the next one (0x9073fbb).
local function leave(actor)
    local key = actor:get_address()
    local state = actors[key]
    local coming = actor:call(API.next_action)
    local kind = coming and gear(actor).moves[coming:get_address()]

    if not state or not state.action or state.finish or not kind or kind == "stunned" or kind == "curl" or kind == "knocked" then
        finish(actor)
    elseif LOOPS[kind] then
        -- cToTrapModeDamageParalyse, Sleep and Flash doEnter (0x6d30140, 0x7095880).
        unlink(state)
        forget(state)
        state.action = refs.hold(state, coming)
        state.phase, state.finish = kind, "provoke"
    elseif kind == "die" or kind == "die_down" then
        clear(key)

        if kind == "die" then
            state.enemy:set_field("DownDirection", FALLEN_RIGHT)
        end
    end
end

-- cToTrapModeDamageMinDir4 (0x6002150). Front, back, left, right.
local function flinch(state)
    if state.phase ~= "wait" then
        state.phase, state.elapsed = "wait", 0

        if not state.request then
            spawn(state)
        end
    end

    local id = sdk.create_instance("app.cEmMotionGroupSetID_DirectionalDamage"):add_ref()
    id:call(API.aimed)
    id:call(API.set_sides, 0x3798ad80bd10, 0x321d2a7db4e4, 0x30c44a761138, 0x3d0d42be2499, -1)
    show(state, id)
    state.flinch = true
end

local function enter(action, actor, holder, enemy)
    -- The cocoon's follow-up requests action 73 outside Gandron's table (0x9f22ec7).
    local components = action:get_field("_ActionComponentArray"):call(API.components)

    for i = 1, 2 do
        local component = refs.entry(components, i)
        component:call(API.begun, true)
        component:call(API.ended, true)
    end

    local key = actor:get_address()

    if not owned(enemy) then
        clear(key)
        return 1
    end

    local kind = gear(actor).moves[action:get_address()]

    if actors[key] and LOOPS[actors[key].phase] then
        finish(actor)
    end

    local state = actors[key]
    if (kind == "flinch" or kind == "down") and state and state.action and not state.finish then
        if not core.same(state.action, action) then
            state.action = refs.hold(state, action)
        end
    else
        clear(key)
        state = { refs = {}, claims = 0, search = 0, wait = 0, damage_cooldown = gear(actor).used and wait.TrapDamageMinCoolTime }
        state.actor = refs.hold(state, actor)
        state.action = refs.hold(state, action)
        state.enemy = refs.hold(state, enemy)
        state.holder = refs.hold(state, holder)
        state.layer = ValueType.new(sdk.find_type_definition("System.Nullable`1<System.Int32>"))
        state.layer:set_field("_HasValue", true)
        state.layer:set_field("_Value", 4)
        actors[key] = state
    end

    if kind == "flinch" then
        pin(enemy, "wait")
        flinch(state)
        return 0
    elseif kind == "down" then
        -- cToTrapModeDamageDown (0x602ad50).
        unlink(state)
        lie(state, react.rest)
        pin(enemy, "ending")
        begin_exit(state, "down", 0x38fbce469ad8, "provoke")
        return 0
    end

    local ai = enemy:get_field("AIStateManager")
    if ai:call(API.current) ~= LIFE and ai:call(API.next) ~= LIFE then
        ai:call(API.request_ai, LIFE)
    end

    pin(enemy, "wait")
    play(state, "curl", STARTS[kind] or STARTS.curl)
    return 0
end

local function action_hook(action, method)
    local holder = action:call(API.action_context)
    local enemy = local_context(holder)
    if not enemy then
        return
    end

    local actor = action:call(API.actor)

    if method == "enter" then
        return core.guard("Gandron curl", enter, action, actor, holder, enemy) or 1
    end

    local key = actor:get_address()
    local state = actors[key]

    if method == "update" then
        if not state or not state.action then
            return 1
        end

        return core.guard("Gandron trap", update, state) or 1
    end

    if owned(enemy) then
        core.guard("Gandron exit", leave, actor)
    else
        clear(key)
    end

    return 0
end

function gandron.in_trap(actor)
    local state = actor and actors[actor:get_address()]
    return state and state.action ~= nil
end

-- 0xd45d060 and 0xd45cff0.
local function set_meat(enemy, slot)
    local parts = enemy:get_field("Parts"):call(API.damage_parts)

    for i = 0, 2 do
        refs.entry(parts, i):call(API.meat, slot)
    end
end

-- cEm1167_00Extend.updateCaution (0x445ec0) and onEnterAIState (0xd45d060).
local function watch(record, enemy, dt)
    local current = enemy:get_field("AIStateManager"):call(API.current)
    record.caution = current == CAUTION and record.caution + dt or 0

    if record.caution >= react.caution then
        record.flee = true
    elseif current == ESCAPE then
        record.flee = nil
    elseif current == DIE and not record.dead then
        record.dead = true
        set_meat(enemy, CORPSE)
    end
end

-- Small hits do not add up to a flinch.
local function shrug(enemy, damage)
    local part = refs.entry(enemy:get_field("Parts"):call(API.multi_parts), 1)
    local max = part:call(API.part_max)
    if max:get_field("_HasValue") and max:get_field("_Value") > damage then
        part:call(API.part_reset)
    end
end

function gandron.tick(actor, enemy)
    if not actor or not owned(enemy) then
        return
    end

    local key = actor:get_address()
    local record = gear(actor)
    watch(record, enemy, actor:call(API.dt) / 60)

    local state = actors[key]
    local now = actor:call(API.action)
    if now and record.moves[now:get_address()] == "stunned" then
        stop_limits(enemy)
    elseif state and LOOPS[state.phase] then
        if now and core.same(now, state.action) then
            pin(enemy, "ending")

            if state.phase == "flash" then
                stop_limits(enemy)
            end
        else
            finish(actor)
            state = actors[key]
        end
    end

    if state and state.cooldown then
        state.cooldown = state.cooldown - actor:call(API.dt) / 60
        if state.cooldown <= 0 then
            actors[key], state = nil, nil
        end
    end

    local parts = actor:call(API.parts)
    if not parts then
        return
    end

    local waiting_now = curled(state)
    parts:call(waiting_now and API.parts_on or API.parts_off, 0)

    if waiting_now and state.gimmick then
        if state.damage_cooldown then
            state.damage_cooldown = state.damage_cooldown - actor:call(API.dt) / 60
        end

        if not state.damage_cooldown or state.damage_cooldown <= 0 then
            parts:call(API.parts_on, 1)
        end
    end

    local vulnerable = not state and route_allowed(enemy)
        and enemy:get_field("AIStateManager"):call(API.interrupt) ~= OBSTACLE
        and not excluded(transform(actor):call(API.pos_world))
    parts:call(vulnerable and API.parts_on or API.parts_off, 2)
end

function gandron.repop(actor, enemy)
    if actor then
        clear(actor:get_address())
    end

    if not actor or not enemy then
        return
    end

    local record = gear(actor)
    record.caution, record.flee = 0, nil
    rest(actor)

    if record.dead then
        record.dead = nil
        set_meat(enemy, BODY)
    end
end

function gandron.forget(actor)
    local key = actor and actor:get_address()
    if records[key] then
        refs.release(records[key])
        records[key] = nil
    end
end

local function untrack(key, entry)
    if sensors[key] == entry.handle then
        sensors[key] = nil
    end

    if sensors[entry.object_key] == entry.handle then
        sensors[entry.object_key] = nil
    end

    refs.release(entry)
    retired[key] = nil
end

-- Gm043.doUpdateHide (0xf6c690) keeps the pickup's Root joint but never draws its mesh.
local function hide_sensor_mesh(item)
    local mesh = item:call(API.sensor_mesh)
    if mesh then
        mesh:call(API.mesh_enabled, false)
    end
end

function gandron.update()
    hunter.update()

    -- Gm043.doLateUpdateEnd (0x74d806) releases the sensor before Gandron detaches on its next update.
    for _, state in pairs(actors) do
        if state.drop ~= nil then
            unlink_sensor(state)
        end

        resolve(state)

        if owner(state.gimmick) then
            hide_sensor_mesh(state.gimmick)
        end
    end

    for key, entry in pairs(retired) do
        if owner(entry.item) then
            hide_sensor_mesh(entry.item)
        else
            untrack(key, entry)
        end
    end
end

function gandron.reset()
    hunter.reset()
    icon.reset()
    buildup, deciding = {}, {}

    for key in pairs(actors) do
        clear(key)
    end

    for key, record in pairs(records) do
        refs.release(record)
        records[key] = nil
    end

    for key, entry in pairs(retired) do
        untrack(key, entry)
    end
end

-- EM1160 flees from hot areas and ignores calls during a scheduled move (0x96c42e0). EM1167 does neither (0x10858a0).
local function flee(owner)
    local holder = owner:call(API.owner_context)
    local enemy = local_context(holder)
    if not enemy then
        return
    end

    local record = gear(owner:call(API.owner))
    if record.flee then
        refs.release(record)
        local here = refs.hold(record, sdk.create_instance("app.cEnemyUniqueEscapeResult_TargetPos", true))
        here:call(API.escape_here, holder:call(API.pos), false, false)
        return here:get_address()
    end

    local area = enemy:get_field("Area")
    local info = area:get_field("<FieldAreaInfo>k__BackingField")
    local swap = { area = area, info = info, planned = area:get_field("_ScheduledAreaNo"), warmth = info:call(API.warmth) }
    thread.get_hook_storage().area = swap
    area:set_field("_ScheduledAreaNo", area:call(API.area))

    if swap.warmth == HOT then
        info:call(API.set_warmth, MILD)
    end
end

local function settle(swap)
    swap.area:set_field("_ScheduledAreaNo", swap.planned)

    if swap.warmth == HOT then
        swap.info:call(API.set_warmth, HOT)
    end
end

local function limit(owner, id)
    local enemy = local_context(owner:call(API.owner_context))
    local actor = enemy and owner:call(API.owner)
    if actor then
        return limited(id, actor, enemy)
    end
end

local function skip(value)
    if value ~= nil then
        thread.get_hook_storage().trap = value
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function post(ret)
    local value = thread.get_hook_storage().trap
    if value ~= nil then
        return sdk.to_ptr(value)
    end

    return ret
end

function gandron.install(is_active)
    active = is_active
    icon.install(active)

    hunter.install({
        has_target = function() return next(sensors) ~= nil end,
        lookup = lookup,
        claim = claim,
        valid = valid,
        attach = attach,
        release = release,
        cancel = cancel,
    })

    local command = sdk.find_type_definition("app.btable.EmCommonCommand.cCheckLimeStonePoolInArea")
    sdk.hook(command:get_method(API.check), function(args)
        if active() then
            return skip(core.guard("Gandron check", check, sdk.to_managed_object(args[3])))
        end
    end, post)

    local carrier = sdk.find_type_definition("app.Em1164_50Action.cEmergenceCocoonStart")

    for _, name in ipairs({ "enter", "update", "exit" }) do
        sdk.hook(carrier:get_method(API[name]), function(args)
            if active() then
                return skip(core.guard("Gandron action", action_hook, sdk.to_managed_object(args[2]), name))
            end
        end, post)
    end

    local species = sdk.find_type_definition("app.cEm1160_00Extend")

    sdk.hook(species:get_method(API.limit), function(args)
        if active() then
            return skip(core.guard("Gandron condition", limit, sdk.to_managed_object(args[2]), sdk.to_int64(args[3]) & 0xffffffff))
        end
    end, post)

    sdk.hook(species:get_method(API.flee), function(args)
        if active() then
            return skip(core.guard("Gandron escape", flee, sdk.to_managed_object(args[2])))
        end
    end, function(ret)

        local swap = thread.get_hook_storage().area
        if swap then
            core.guard("Gandron escape", settle, swap)
        end

        return post(ret)
    end)

    local character = sdk.find_type_definition("app.EnemyCharacter")
    sdk.hook(character:get_method(API.broken), function(args)
        local state = active() and actors[sdk.to_int64(args[2])]
        if state and state.action and sdk.to_int64(args[3]) == 1 then
            state.damage_cooldown = wait.TrapDamageMinCoolTime
        end
    end)

    -- 0x5cdf710
    sdk.hook(character:get_method(API.part_damage), function(args)
        local state = active() and actors[sdk.to_int64(args[2])]
        if state and state.action then
            core.guard("Gandron weak hit", shrug, state.enemy, sdk.to_float(args[4]))
        end
    end)

    sdk.hook(character:get_method(API.incoming), function(args)
        if active() and curled(actors[sdk.to_int64(args[2])]) then
            core.guard("Gandron shell", scale_attack, sdk.to_managed_object(args[3]))
        end
    end, function(ret)

        local storage = thread.get_hook_storage()
        if storage.attack then
            for field, value in pairs(storage.values) do
                storage.attack:set_field(field, value)
            end
        end

        return ret
    end)

    sdk.hook(character:get_method(API.hit), function(args)
        local state = active() and actors[sdk.to_int64(args[2])]
        if state and state.thrower and not state.hit
            and (state.phase == "throw" or state.phase == "air" or state.phase == "land" or state.phase == "rolling") then
            core.guard("Gandron hit", hit, state, sdk.to_managed_object(args[3]))
        end
    end)

    sdk.hook(sdk.find_type_definition("app.cEnemyStockDamage"):get_method(API.calculate), function(args)
        if next(flights) and active() then
            core.guard("Gandron impact", impact, args)
        end
    end, function(ret)

        local pre = thread.get_hook_storage().impact
        if pre then
            pre:set_field("FixAttack", 0)
        end

        return ret
    end)

    local entity = sdk.find_type_definition("app.cEnemyApplyDamageEntity")

    sdk.hook(entity:get_method(API.check_type), function(args)
        if next(deciding) then
            return skip(core.guard("Gandron reaction", choose_reaction, args))
        end
    end, post)

    sdk.hook(entity:get_method(API.decide), function(args)
        if next(buildup) and active() then
            core.guard("Gandron reaction", begin_reaction, args)
        end
    end, function(ret)

        local key = thread.get_hook_storage().deciding
        if key then
            core.guard("Gandron reaction", finish_reaction, key, ret)
        end

        return ret
    end)
end

return gandron
