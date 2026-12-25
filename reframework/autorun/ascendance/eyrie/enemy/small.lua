local core = require("ascendance.core")
local refs = require("ascendance.eyrie.refs")
local data = require("ascendance.eyrie.data.eyrie").small
local nerscylla = require("ascendance.eyrie.enemy.nerscylla")
local gandron = require("ascendance.eyrie.enemy.gandron")
local herd = require("ascendance.eyrie.enemy.herd")
local prey = require("ascendance.eyrie.enemy.prey")
local myenmao = require("ascendance.eyrie.enemy.myenmao")
local small = {}

local API = core.api {
    current = { "app.MasterFieldManager", "get_CurrentStage()" },
    stage_loaded = { "app.MasterFieldManager", "isLoadedStage(app.FieldDef.STAGE)" },
    ready = { "app.EnemyManager", "isAllStageResidentLoaded(app.FieldDef.STAGE)" },
    flow = { "app.EnemyManager", "get_CurrentLayoutChangeFlow()" },
    queued = { "System.Collections.Generic.List`1<app.EnemyManager.cLayoutChangeRequest>", "get_Count()" },
    request = { "app.EnemyManager", "requestChangeLayout(app.EnemyDef.LAYOUT_CHANGE_TYPE, app.FieldDef.STAGE, app.EnemyDef.LAYOUT_CHANGE_OPTION)" },
    change = { "app.EnemyManager", "changeLayout(app.EnemyManager.cLayoutChangeRequest)" },
    change_stage = { "app.EnemyManager.cLayoutChangeRequest", "get_StageID()" },
    settings = { "app.EnemyManager", "get_Setting()" },
    category_box = { "app.user_data.EnemyCategoryList.cEnemyCategoryData", "get_EnemyCheckBox()" },
    category_items = { "app.InstanceGuidArray`1<app.user_data.EnemyCategoryList.cEnemyCategoryData>", "get_DataArray()" },
    setup_box = { "app.cEnemyCheckBoxBase", "setup()" },
    catalog = { "app.EnemyManager", "get_Catalog()" },
    loading = { "app.EnemyManager", "evStageLoadStart(app.FieldDef.STAGE)" },
    unloading = { "app.EnemyManager", "evStageUnloadBegin(app.FieldDef.STAGE)" },
    register = { "app.EnemyManager", "registerEnemyStageResidentList(app.EnemyDef.ID, app.user_data.EnemyStageResident)" },
    cached = { "app.EnemyManager", "getEnemyStageResident(app.EnemyDef.ID)" },
    splits = { "app.EnemyManager", "get_AreaChildInfo()" },
    children = { "app.EnemyManager.cAreaChildInfo", "getChildID(System.Int32)" },
    parent = { "app.EnemyManager.cAreaChildInfo", "getParentID(System.Int32)" },
    child_position = { "app.EnemyManager.cAreaChildInfo", "getPostion(System.Int32)" },
    child_distance = { "app.EnemyManager.cAreaChildInfo", "getMinMoveDistance(System.Int32)" },
    add_child = { "app.EnemyManager.cAreaChildInfo", "addChildID(System.Int32, System.Int32, via.vec3, System.Single)" },
    child_count = { "System.Collections.Generic.List`1<System.Int32>", "get_Count()" },
    child = { "System.Collections.Generic.List`1<System.Int32>", "get_Item(System.Int32)" },
    drop_child = { "System.Collections.Generic.List`1<System.Int32>", "Remove(System.Int32)" },
    replace = { "System.Collections.Generic.Dictionary`2<System.Int32,app.user_data.EnemyStageResident>", "set_Item(System.Int32, app.user_data.EnemyStageResident)" },
    package_loaded = { "app.EnemyManager", "onLoadPackage(app.EnemyDef.ID)" },
    holders = { "app.EnemyManager", "get_PackageHolders()" },
    loaded_package = { "app.EnemyManager.cPackageHolder", "get_PackageData()" },
    make = { "app.user_data.EnemyPackage", "makeRuntimePrefab()" },
    instantiate = { "app.cContextInstanceController_Enemy", "updateInstantiate()" },
    context_holder = { "app.cContextInstanceController`1<app.cEnemyContextHolder>", "get_ContextHolder()" },
    mesh_scale = { "app.cEnemyContext", "get_MeshScale()" },
    total = { "app.EnemyDef.cMeshScale", "get_Total()" },
    create = { "app.AppInstantiateManager", "delayableInstantiateRequest(via.Prefab, app.SceneDef.INSTANTIATE_FOLDER, app.SceneDef.INSTANTIATE_LAYER, via.vec3, via.Quaternion, via.vec3, via.GameObject, System.Action`1<via.GameObject>, app.AppInstantiateManager.INSTANTIATE_CATEGORY, System.Int32)" },
    uri = { "via.UserData", "get_URI()" },
    stage = { "app.cEnemyCatalogHolder", "getEnemyStageResidentHolderPrefab(app.EnemyDef.ID)" },
    set_stage = { "app.cEnemyCatalogHolder", "setEnemyStageResidentHolderPrefab(app.EnemyDef.ID, via.Prefab)" },
    package = { "app.cEnemyCatalogHolder", "getEnemyPackagePrefab(app.EnemyDef.ID)" },
    set_package = { "app.cEnemyCatalogHolder", "setEnemyPackagePrefab(app.EnemyDef.ID, via.Prefab)" },
    resident = { "app.cEnemyCatalogHolder", "getEnemyResident(app.EnemyDef.ID)" },
    set_resident = { "app.cEnemyCatalogHolder", "setEnemyResident(app.EnemyDef.ID, app.user_data.EnemyResident)" },
    id = { "app.user_data.EnemyPackageList.cData", "get_EmID()" },
    holder = { "app.user_data.EnemyPackageList.cData", "get_StageResidentHolderPrefab()" },
    prefab = { "app.user_data.EnemyPackageList.cData", "get_PackagePrefab()" },
    parts = { "app.user_data.EnemyPackageList.cData", "get_Resident()" },
    context = { "app.ContextLayouter", "createContextEnemy(via.pointgraph.GraphData, System.UInt32, System.Boolean)" },
    layout = { "app.EnemyManager.cLayoutInfo", ".ctor(System.Int32)" },
    tag = { "app.EnemyManager.cLayoutTagInfo", ".ctor(System.Int32)" },
    apply = { "app.EnemyManager.cLayoutTagInfo", "setLayoutTag(System.Int64)" },
    get_tag = { "app.EnemyManager.cLayoutTagInfo", "get_LayoutTag()" },
    get_value = { "app.cEnemyLayoutTag", "get_Value()" },
    get_mode = { "app.EnemyManager.cLayoutInfo", "get_LayoutType()" },
    set_mode = { "app.EnemyManager.cLayoutInfo", "set_LayoutType(app.EnemyDef.LAYOUT_TYPE)" },
    reward = { "app.cRewardController", "createReward_Enemy(app.EnemyDef.ID, app.REWARD_CATEGORY, app.EnemyReward.RewardType, System.Int32)" },
    pick = { "app.cRewardController", "pickReward_Enemy(app.EnemyDef.ID, app.REWARD_CATEGORY, app.EnemyReward.RewardType, app.ItemDef.LOG_TYPE, System.Int32, app.ItemDef.LOG_TYPE, System.Int32)" },
    advisor = { "app.cRewardController", "pickRewardAdvisor_Enemy(app.EnemyDef.ID, app.REWARD_CATEGORY, app.EnemyReward.RewardType, app.ItemDef.LOG_TYPE, System.Int32)" },
    item = { "app.cReceiveItemInfo", "set_ItemId(app.ItemDef.ID)" },
    quantity = { "app.cReceiveItemInfo", "set_Num(System.Int16)" },
    fly_tracks = { "app.cEm1154_00Extend", "setupMotionTrackManager(app.mcMotionTrackManager)" },
    ground_tracks = { "app.cEm1160_00Extend", "setupMotionTrackManager(app.mcMotionTrackManager)" },
    fly_update = { "app.cEm1154_00Extend", "doUpdateEnd()" },
    continue = { "app.cEnemyContext", "get_ContinueFlag()" },
    on = { "ace.cSafeContinueFlagGroup", "on(System.UInt32)" },
    off = { "ace.cSafeContinueFlagGroup", "off(System.UInt32)" },
    ground_repop = { "app.cEm1160_00Extend", "onRepop()" },
    ground_update = { "app.cEm1160_00Extend", "doUpdateBegin()" },
    ground_damage = { "app.cEm1160_00Extend", "onDamage(app.EnemyDef.Damage.cApplyEventParam)" },
    ground_signal = { "app.cEm1160_00Extend", "isReceiveDetector(app.cEnemyNoticeDetectorAttribute)" },
    add = { "app.mcMotionTrackManager", "addController(app.cMotionTrackControllerBase)" },
    caught = { "app.Em1157_00MotionTrackController.cCatchSushiFish", "doTriggered(System.Int32)" },
    trap = { "app.Em1165_00MotionTrackController.cRequestCreateBarrier", "doTriggered(System.Int32)" },
    eat = { "app.Em1157_00MotionTrackController.cPredationSushiFish", "doTriggered(System.Int32)" },
    detach = { "app.Em1157_00MotionTrackController.cDetachSushiFish", "doTriggered(System.Int32)" },
    init_caught = { "app.Em1157_00MotionTrackController.cCatchSushiFish", ".ctor()" },
    init_trap = { "app.Em1165_00MotionTrackController.cRequestCreateBarrier", ".ctor()" },
    init_eat = { "app.Em1157_00MotionTrackController.cPredationSushiFish", ".ctor()" },
    init_detach = { "app.Em1157_00MotionTrackController.cDetachSushiFish", ".ctor()" },
    extend = { "app.EnemyAccessor", "get_Extend()" },
    base = { "app.cEnemyExtendHolder", "get_Base()" },
    actor = { "app.cEnemyExtendBase", "get_Character()" },
    collider = { "app.EnemyCharacter", "get_RequestSetCollider()" },
    ignore = { "via.physics.RequestSetCollider", "addIgnoreTag(System.UInt32)" },
    allow = { "via.physics.RequestSetCollider", "removeIgnoreTag(System.UInt32)" },
    carry = { "app.cEm1160_00Extend", "requestCrabPredationMotion()" },
    drop = { "app.cEm1160_00Extend", "requestDetachCarryCrab()" },
    search = { "app.Em1160_00Action.cCrabEatSearch", "doEnter()" },
    action_extend = { "app.cEnemyActionBase", "get_Extend()" },
    attack = { "app.Em0071_00Action.cBreathSideSixLegLeft", "doEnter()" },
    attacker = { "app.cEnemyActionBase", "get_Chara()" },
    supporter = { "app.cEnemyActionBase", "get_Supporter()" },
    destination = { "app.cCharacterActionSupporter", "get_Destination()" },
    aim = { "app.cCharacterActionDestination", "get_Position()" },
    face = { "app.cCharacterActionSupporter", "setDirLR(ace.AceUtil.DIR2_LR)" },
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    joint = { "via.Transform", "getJointByName(System.String)" },
    joint_pos = { "via.Joint", "get_Position()" },
    up = { "via.Transform", "get_AxisY()" },
    forward = { "via.Transform", "get_AxisZ()" },
    yaw = { "app.AppMath", "diffRad(via.vec3, via.vec3, via.vec3)" },
    blend = { "app.CharacterUtil", "setVariableBlendRate(via.motion.Motion, System.Single, System.Nullable`1<System.UInt32>)" },
    chara_mot = { "app.CharacterBase", "get_Mot()" },
    stance = { "ace.cCharacterMotionSupporter", "setMotionGroup_Stance(System.UInt64, ace.AceUtil.DIR2_LR, System.Int32, System.Int32)" },
    components = { "app.AppActionUtil.cActionParamEditableArray`1<app.cCharacterActionComponentBase>", "get_DataArray()" },
    follow = { "app.EmCommonActionComponent.acRequestAction", "setup(ace.ACTION_ID, System.Nullable`1<System.Int32>)" },
    current_action = { "app.EnemyCharacter", "getCurrentAction()" },
    motion = { "app.CharacterBase", "get_MotionComponent()" },
    layers = { "via.motion.Motion", "get_Layer()" },
    layer = { "via.motion.Motion.WrappedArrayContainer_Layer", "get_Item(System.Int32)" },
    motion_bank = { "via.motion.TreeLayer", "get_MotionBankID()" },
    motion_id = { "via.motion.TreeLayer", "get_MotionID()" },
    frame = { "via.motion.TreeLayer", "get_Frame()" },
    props = { "app.EmPropManager", "get_PackageManager()" },
    container = { "app.cEmPropPackageManager", "getPackageContainer(app.EnemyDef.EM_PROP_ID)" },
    entity = { "app.cEmPropPackageContainer", "get_EntityPrefab()" },
    set_entity = { "app.cEmPropPackageContainer", "set_EntityPrefab(via.Prefab)" },
    references = { "app.cEmPropPackageContainer", "get_ReferenceCount()" },
    prop = { "app.user_data.EmPropPackage", "get_EntityPrefab()" },
    duplicate = { "via.Prefab", "duplicate()" },
    path = { "via.Prefab", "get_Path()" },
    standby = { "via.Prefab", "set_Standby(System.Boolean)" },
    spawn_prey = { "app.cEm1160_00Extend", "generatePreyCrab()" },
    exit_prey = { "app.Em1160_00CarryManager", "setCrabPropExit()" },
    enemy = { "app.cEnemyContextHolder", "get_Em()" },
    species = { "app.cEnemyContext", "get_EmID()" },
    position = { "app.cGameContextHolder", "get_Pos()" },
    stage_no = { "app.cEmModuleArea", "get_CurrentStageNo()" },
    area_no = { "app.cEmModuleArea", "get_CurrentAreaNo()" },
    first_point = { "app.cEmModuleArea", "setFirstPoint(app.cEnemyContextHolder)" },
    next_point = { "app.cEmModuleArea", "updateTargetPointCore(app.cEnemyContextHolder)" },
    schedule = { "app.cEmModuleArea", "get_CurrentAreaMoveSchedule()" },
    attributes = { "app.cEmModuleArea", "getFixedRouteNodeAttr(app.cEnemyContextHolder, System.Int32)" },
    target_area = { "app.cEmModuleArea.cAreaMoveSchedule", "get_AreaNo()" },
    relay_index = { "app.cEmModuleArea.cAreaMoveSchedule", "get_CurrentDestRelayIndex()" },
    fixed_route = { "app.cEmModuleArea.cAreaMoveSchedule", "isInFixedRoute()" },
    route_start = { "app.cEmModuleArea.cAreaMoveSchedule", "get_IsTargetStartPoint()" },
    proceed = { "app.cEmModuleArea.cAreaMoveSchedule", "proceedToNextPoint(app.cEnemyContextHolder)" },
    holder_context = { "app.cEnemyExtendBase", "get_Context()" },
    search_escape = { "app.EnemyUtil.SetDest_Escape", "searchEscapePoint(app.cEnemyContextHolder, app.EnemyUtil.SetDest_Escape.SELECT_TYPE, app.point_graph_data.enemy_target_point.EnemyTargetPoint.cSearchCondition.USE_POINT_OPTION_TYPE, System.Int32, System.Single, System.Single, System.Single, System.Boolean, System.Single)" },
    candidates = { "app.EnemyManager", "searchTargetPointList(app.point_graph_data.enemy_target_point.EnemyTargetPoint.cSearchCondition)" },
    point_count = { "System.Collections.Generic.List`1<app.point_graph_data.enemy_target_point.EnemyTargetPoint>", "get_Count()" },
    point = { "System.Collections.Generic.List`1<app.point_graph_data.enemy_target_point.EnemyTargetPoint>", "get_Item(System.Int32)" },
    remove_point = { "System.Collections.Generic.List`1<app.point_graph_data.enemy_target_point.EnemyTargetPoint>", "RemoveAt(System.Int32)" },
    point_area = { "app.point_graph_data.enemy_target_point.EnemyTargetPoint", "get_AreaNo()" },
    point_position = { "via.pointgraph.PointData", "get_Position()" },
    cause = { "app.cEmModuleEscape", "get_CausePosition()" },
    set_target = { "app.cEmModuleTarget", "setTarget(via.vec3, app.EnemyDef.TARGET_POINT_CATEGORY, System.Nullable`1<via.vec3>, System.Boolean, app.cEmModuleTarget.TARGET_ORDER, System.Nullable`1<System.UInt32>, System.Boolean)" },
    escape = { "app.cEm1161_00Extend", "onEscape()" },
    check_jump = { "app.Em1161_00_Def", "isJumpStartArea(System.Int32, System.Int32)" },
    jump_update = { "app.cEm1161_00Extend", "doUpdateEnd()" },
    convert_feel = { "app.cEm1161_00Extend", "onConvertFeelAction(app.TARGET_ACCESS_KEY, app.EnemyDef.FEEL_ACTION)" },
    delta = { "via.Component", "get_DeltaTime()" },
    navigation = { "app.EnemyCharacter", "get_NaviManager()" },
    avoids = { "app.mcEnemyNavigationController", "get_IsEnableRouteAvoidHighWall()" },
    avoid = { "app.mcEnemyNavigationController", "set_IsEnableRouteAvoidHighWall(System.Boolean)" },
    coordinator = { "app.EnemyManager", "get_AreaMoveCoordinatorManager()" },
    recalc = { "app.mcEnemyAreaMoveCoordinator", "recalcScheule(app.cEnemyContextHolder, app.mcEnemyAreaMoveCoordinator.CALC_SCHEDULE_TYPE, System.Boolean, System.Boolean, System.Boolean)" },
    squad = { "app.EnemyManager", "findSquad(app.cEmModuleGroup)" },
    leader = { "app.cEnemySquadManageInfo", "get_Leader()" },
    member = { "app.cEnemyManageInfo", "get_Context()" },
    moving = { "app.cEmAIStateManager", "get_IsAreaMoveState()" },
    current_ai = { "app.cEmAIStateManager", "get_CurrentAIStateID()" },
    previous_ai = { "app.cEmAIStateManager", "get_PrevAIStateID()" },
    next_ai = { "app.cEmAIStateManager", "get_NextAIStateID()" },
    enabled = { "app.cEmModuleBase", "get_Enable()" },
    target_count = { "System.Collections.Generic.List`1<app.cEmModuleFeel.cTarget>", "get_Count()" },
    target = { "System.Collections.Generic.List`1<app.cEmModuleFeel.cTarget>", "get_Item(System.Int32)" },
    valid = { "app.TARGET_ACCESS_KEY", "get_Valid()" },
    clear_feel = { "app.cEmModuleFeel", "clearFeelValue(app.TARGET_ACCESS_KEY)" },
}

local HOST = core.enum("app.FieldDef.STAGE", "ST405")
local DEFAULT = core.enum("app.ContextLayouter.ENEMY_LAYOUT_TYPE", "DEFAULT")
local SPLIT = HOST << 8 | 3 -- the only area with sub-areas in st106_zone_enemy.cset
local STORY = core.enum("app.EnemyDef.LAYOUT_TYPE", "STORY")
local IDLE = core.enum("app.EnemyManager.LayoutChangeFlow", "IDLE")
local TAKE_OVER = core.enum("app.EnemyDef.LAYOUT_CHANGE_TYPE", "TAKE_OVER")
local IMMEDIATE = core.enum("app.EnemyDef.LAYOUT_CHANGE_OPTION", "IMMEDIATE")
local WAIT_LOAD = core.enum("app.cContextInstanceController_Enemy.PHASE", "WAIT_LOAD")
local VEC3 = sdk.find_type_definition("via.vec3")
local NORMAL = core.enum("app.REWARD_CATEGORY", "NORMAL")
local CARVE = core.enum("app.EnemyReward.RewardType", "RW000")
local ALTERNATE = core.enum("app.EnemyReward.RewardType", "RW008")
local FIRST_AID = core.enum("app.ItemDef.ID", "ITEM_0146")
local SMOKE_BOMB = core.enum("app.ItemDef.ID", "ITEM_0177")
local COLLECT = core.enum("app.EnemyReward.RewardType", "RW009")
local EM1154 = core.enum("app.EnemyDef.ID", "EM1154_00_0")
local EM1160 = core.enum("app.EnemyDef.ID", "EM1160_00_0")
local DISABLE_COMBAT = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_COMBAT_ACCEPT")
local COMBAT_PLAYER = core.enum("app.EnemyDef.AI_STATE_ID", "COMBAT")
local END_PHASE = core.enum("app.Em0071_00Action.cBreathSideSixLegLeft.PHASE", "END")
local diff_rad = sdk.find_type_definition("app.AppMath"):get_method(API.yaw)
local set_blend = sdk.find_type_definition("app.CharacterUtil"):get_method(API.blend)
local EM1161 = core.enum("app.EnemyDef.ID", "EM1161_00_0")
local CALC_ESCAPE = core.enum("app.mcEnemyAreaMoveCoordinator.CALC_SCHEDULE_TYPE", "EM1161_ESCAPE")
local PRIORITIZE_BACK = core.enum("app.EnemyUtil.SetDest_Escape.SELECT_TYPE", "PRIORITIZE_BACK")
local ESCAPE_POINT = core.enum("app.EnemyDef.TARGET_POINT_CATEGORY", "ESCAPE")
local FIRST = core.enum("app.cEmModuleTarget.TARGET_ORDER", "FIRST")
local AI_ESCAPE = core.enum("app.EnemyDef.AI_STATE_ID", "ESCAPE")
local AI_COMBAT = core.enum("app.EnemyDef.AI_STATE_ID", "COMBAT_EM")
local ROLE_BOSS = core.enum("app.EnemyDef.ROLE_ID", "BOSS")
local ESCAPE = core.enum("app.EnemyDef.FEEL_ACTION", "ESCAPE")
local CAUTION = core.enum("app.EnemyDef.FEEL_ACTION", "CAUTION")
local COMBAT = core.enum("app.EnemyDef.FEEL_ACTION", "COMBAT_EM")
local INT = sdk.find_type_definition("System.Int32")
local TRAP_BODY, WALK_BODY = 0xf6e1de39, 0x9e7fb343
local FLY, GROUND = "app.cEm1154_00Extend", "app.cEm1160_00Extend"
local SEARCH = "app.Em1160_00Action.cCrabEatSearch"
local PREY = core.enum("app.EnemyDef.EM_PROP_ID", "EP0100_01")
local PROP = "GameDesign/Enemy/Prop/_Package/EmProp0100_0"

local TRACKS = {
    caught = "app.Em1157_00MotionTrackController.cCatchSushiFish",
    trap = "app.Em1165_00MotionTrackController.cRequestCreateBarrier",
    eat = "app.Em1157_00MotionTrackController.cPredationSushiFish",
    detach = "app.Em1157_00MotionTrackController.cDetachSushiFish",
}

local ROOT = "Ascendance/Skybound/Enemy/"
local travel, visit

local hold = refs.hold

local function swap(state, id, get, set, value)
    local old = state.catalog:call(get, id)
    if old then
        hold(state, old)
    end

    state.entries[#state.entries + 1] = { id = id, get = get, set = set, old = old, new = hold(state, value) }
    state.catalog:call(set, id, value)
    assert(core.same(state.catalog:call(get, id), value))
end

local function matches(value, path)
    local uri = value and value:call(API.uri)
    return uri and uri:lower():gsub("\\", "/"):find(path, 1, true)
end

-- registerEnemyStageResidentList skips occupied keys. onLoadPackage reads this dictionary directly.
local function resident_cache(state, id, pair, enter)
    local old = state.manager:call(API.cached, id)
    local change = state.residents[id]

    if not old or (enter and not matches(old, pair.original))
        or (not enter and not (change and core.same(old, change.new)) and not matches(old, pair.stage)) then
        return
    end

    local new = not enter and change and change.old
    if not new then
        new = hold(state, sdk.create_userdata("app.user_data.EnemyStageResident", enter and pair.stage or pair.original))
    end

    if enter then
        state.residents[id] = { old = hold(state, old), new = new }
    end

    state.manager:get_field("_StageResidentDict"):call(API.replace, id, new)
    assert(core.same(state.manager:call(API.cached, id), new))
end

-- Keep the holder and its live instance counters (0xa0178fd, 0x5903118).
local function package_cache(state, id, pair, enter)
    if not pair.package then
        return
    end

    local holders = state.manager:call(API.holders)
    local holder = holders and refs.entry(holders, id)
    local old = holder and holder:call(API.loaded_package)
    local change = state.packages[id]

    if not old or (enter and not matches(old, pair.stock))
        or (not enter and not (change and core.same(old, change.new)) and not matches(old, pair.package)) then
        return
    end

    local new = not enter and change and change.old
    if not new then
        new = hold(state, sdk.create_userdata("app.user_data.EnemyPackage", enter and pair.package or pair.stock))
        if not new:get_field("_RuntimePrefab") then
            new:call(API.make)
        end

        assert(new:get_field("_RuntimePrefab"))
    end

    if enter then
        state.packages[id] = { old = hold(state, old), new = new }
    end

    holder:set_field("_PackageData", new)
    assert(core.same(holder:call(API.loaded_package), new))
end

local function begin_cache(state)
    state.entered = true

    for id, pair in pairs(data.cache) do
        resident_cache(state, id, pair, true)
        package_cache(state, id, pair, true)
    end
end

local function prepare()
    local state = {
        refs = {}, entries = {}, ids = {}, bodies = {},
        walls = {}, timers = {}, residents = {}, packages = {}, prey = {}, searches = {},
    }

    visit = state
    state.manager = hold(state, sdk.get_managed_singleton("app.EnemyManager"))
    state.catalog = hold(state, state.manager:call(API.catalog))
    state.settings = hold(state, state.manager:call(API.settings))
    state.original = hold(state, state.settings:get_field("_StageResident"))
    state.appearance = hold(state, sdk.create_userdata("app.user_data.EnemyAppearanceStageData", ROOT .. "appearance.user"))
    state.original_categories = hold(state, state.settings:get_field("_EnemyCategoryList"))
    state.categories = hold(state, sdk.create_userdata("app.user_data.EnemyCategoryList", ROOT .. "categories.user"))
    local categories = state.categories:get_field("_EnemyCategoryDataArray"):call(API.category_items)
    for i = 0, refs.length(categories) - 1 do
        refs.entry(categories, i):call(API.category_box):call(API.setup_box)
    end

    local packages = hold(state, sdk.create_userdata("app.user_data.EnemyPackageList", ROOT .. "catalog.user"))
    local rows = packages:get_field("_DataList")
    assert(refs.length(rows) == #data.slots)

    for index, slot in ipairs(data.slots) do
        local row = refs.entry(rows, index - 1)
        assert(row:call(API.id) == slot.fixed)
        state.ids[slot.id] = not slot.animal
        swap(state, slot.id, API.stage, API.set_stage, row:call(API.holder))

        if slot.package then
            swap(state, slot.id, API.package, API.set_package, row:call(API.prefab))
            swap(state, slot.id, API.resident, API.set_resident, row:call(API.parts))
        end
    end

    state.settings:set_field("_StageResident", state.appearance)
    assert(core.same(state.settings:get_field("_StageResident"), state.appearance))
    state.settings:set_field("_EnemyCategoryList", state.categories)
    assert(core.same(state.settings:get_field("_EnemyCategoryList"), state.categories))

    local fields = sdk.get_managed_singleton("app.MasterFieldManager")
    if fields and fields:call(API.current) == HOST then
        begin_cache(state)
    end

    return true
end

local function apply_tag(state, key, value)
    local info = state.layout
    local current = info:get_field(key)
    local entry = state[key]
    if not entry or not core.same(current, entry.tag) then
        local tag = hold(state, sdk.create_instance("app.EnemyManager.cLayoutTagInfo"))
        tag:call(API.tag, HOST)
        entry = { tag = tag, old = hold(state, current) }
        state[key] = entry
        info:set_field(key, tag)
    end

    if entry.tag:call(API.get_tag):call(API.get_value) ~= value then
        entry.tag:call(API.apply, value)
    end
end

local function ensure_layout(state)
    local array = state.manager:get_field("_LayoutInfoArray")
    local info = refs.entry(array, HOST)

    if not state.layout or not core.same(info, state.layout) then
        state.inserted = not info

        if not info then
            info = hold(state, sdk.create_instance("app.EnemyManager.cLayoutInfo"))
            info:call(API.layout, HOST)
        else
            hold(state, info)
        end

        state.mode = info:call(API.get_mode)
        state.layout = info
    end

    if info:call(API.get_mode) ~= STORY then
        info:call(API.set_mode, STORY)
    end

    if state.inserted and not refs.entry(array, HOST) then
        array:call("Set", HOST, info)
    end
end

-- createContextEnemy 0x7f276c8 and isCreatablePoint 0x7f2a613 check newly set bits.
local function layout(state, layouter)
    if layouter:get_field("_StageNo") ~= HOST or layouter:get_field("_LayoutTypeEm") ~= DEFAULT then
        return
    end

    if state.manager:get_field("CurrentLayoutChangeStage") == HOST then
        state.need_layout = nil
    end

    ensure_layout(state)
    apply_tag(state, "TagInfoZako", data.tag)
    apply_tag(state, "TagInfoAnimal", data.animal_tag)
end

-- setTargetAreaChidl_CurrentAreaChild looks up the bare sub-area number (base 0x3acfefe).
-- The beta repeats that with the stage on ST106 (0x5cfca6f).
local function split(state)
    local info = state.manager:call(API.splits)
    local list = info:call(API.children, SPLIT)
    if not list then
        return
    end

    for i = 0, list:call(API.child_count) - 1 do
        local key = list:call(API.child, i)
        local id = key & 0xff
        if info:call(API.parent, id) ~= SPLIT then
            info:call(API.add_child, SPLIT, id, info:call(API.child_position, key), info:call(API.child_distance, key))
            list:call(API.drop_child, id)
        end
    end

    return true
end

-- onStageLoadEnd can skip free roam. TAKE_OVER preserves the other stages' layout tables (0xa021433).
function small.update()
    local state = visit
    if state and travel.active() then
        core.guard("Gandron carry", gandron.update)

        if not state.split then
            state.split = core.guard("Eyrie sub-areas", split, state)
        end
    end

    if not state or not state.need_layout or not travel.active() or travel.busy() then
        return
    end

    local fields = sdk.get_managed_singleton("app.MasterFieldManager")
    if not fields or fields:call(API.current) ~= HOST or not fields:call(API.stage_loaded, HOST) then
        return
    end

    local manager = state.manager
    local queue = manager:get_field("_LayoutChangeRequestList")
    if queue and queue:call(API.queued) == 0 and manager:call(API.flow) == IDLE and manager:call(API.ready, HOST) then
        ensure_layout(state)
        state.need_layout = nil
        manager:call(API.request, TAKE_OVER, HOST, IMMEDIATE)
    end
end

local function restore_layout(state)
    if state.layout then
        local array = state.manager:get_field("_LayoutInfoArray")
        local info = refs.entry(array, HOST)
        if core.same(info, state.layout) then
            for _, key in ipairs({ "TagInfoZako", "TagInfoAnimal" }) do
                local entry = state[key]
                if entry and core.same(info:get_field(key), entry.tag) then
                    info:set_field(key, entry.old)
                end
            end

            if info:call(API.get_mode) == STORY then
                info:call(API.set_mode, state.mode)
            end

            if state.inserted then
                array:call("Set", HOST, nil)
            end
        end
    end
end

local function restore_appearance(state)
    if state.original and core.same(state.settings:get_field("_StageResident"), state.appearance) then
        state.settings:set_field("_StageResident", state.original)
    end

    if state.original_categories and core.same(state.settings:get_field("_EnemyCategoryList"), state.categories) then
        state.settings:set_field("_EnemyCategoryList", state.original_categories)
    end
end

local function restore_slot(state, entry)
    if core.same(state.catalog:call(entry.get, entry.id), entry.new) then
        state.catalog:call(entry.set, entry.id, entry.old)
    end
end

local function prey_entity(state, id)
    local package = hold(state, sdk.create_userdata("app.user_data.EmPropPackage", PROP .. id .. "_Package.user"))
    return hold(state, package:call(API.prop):call(API.duplicate))
end

-- onPackageGameObjectInstantiated keeps a cached entity prefab between loads (0x7efe029).
local function reserve_prey(state)
    local slot = state.prop
    if slot then
        return core.same(slot.container:call(API.entity), slot.new)
    end

    local props = sdk.get_managed_singleton("app.EmPropManager")
    local manager = props and props:call(API.props)
    local container = manager and manager:call(API.container, PREY)
    if not container or container:call(API.references) ~= 0 then
        return false
    end

    local old = container:call(API.entity)
    if old and not old:call(API.path):lower():find("emprop0100_01_entity.pfb", 1, true) then
        return false
    end

    local new = prey_entity(state, 2)
    state.prop = { container = hold(state, container), old = old and hold(state, old), new = new }
    container:call(API.set_entity, new)
    return core.same(container:call(API.entity), new)
end

local function release_prey(state)
    local slot = state.prop
    if slot then
        if core.same(slot.container:call(API.entity), slot.new) then
            local old = slot.old

            if slot.container:call(API.references) > 0 then
                old = old or prey_entity(state, 1)
                old:call(API.standby, true)
            end

            slot.container:call(API.set_entity, old)
        end

        slot.new:call(API.standby, false)
    end
end

function small.reset()
    local state = visit
    visit = nil

    if state then
        prey.reset()
        core.guard("Myenmao reset", myenmao.reset)
        core.guard("Pack reset", herd.reset)
        core.guard("Gandron reset", gandron.reset)
        core.guard("Eyrie enemy layout release", restore_layout, state)
        core.guard("Eyrie enemy appearance release", restore_appearance, state)
        core.guard("Eyrie prey release", release_prey, state)

        for _, nav in pairs(state.walls) do
            core.guard("Eyrie route release", function()
                nav:call(API.avoid, true)
            end)
        end

        for i = #state.entries, 1, -1 do
            core.guard("Eyrie enemy catalog release", restore_slot, state, state.entries[i])
        end

        if state.entered then
            for id, pair in pairs(data.cache) do
                core.guard("Eyrie resident release", resident_cache, state, id, pair, false)
                core.guard("Eyrie package release", package_cache, state, id, pair, false)
            end
        end

        refs.release(state)
    end
end

function small.prepare(enabled)
    if not enabled then
        small.reset()
        return true
    end

    if visit or core.guard("Eyrie enemy packages", prepare) then
        return true
    end

    small.reset()
    return false
end

-- mcInteract.doUpdateMain and createReward prepare both normal carve tables (0x96daa30, 0x96db58b).
local function reward(args)
    local id = sdk.to_int64(args[3]) & 0xffffffff
    local kind = sdk.to_int64(args[5]) & 0xffffffff
    local feather = id == EM1154 and kind == COLLECT
    if not visit.ids[id] or sdk.to_int64(args[4]) & 0xffffffff ~= NORMAL or (not feather and kind ~= CARVE and kind ~= ALTERNATE) then
        return
    end

    local fields = sdk.get_managed_singleton("app.MasterFieldManager")
    if fields and fields:call(API.current) == HOST then
        local storage = thread.get_hook_storage()
        storage.controller = sdk.to_managed_object(args[2])
        storage.kind = kind
        storage.item = feather and SMOKE_BOMB or FIRST_AID
        return storage
    end
end

local function replace(storage)
    local bank = refs.entry(storage.controller:get_field("_RewardBanks"), NORMAL)
    local container = bank and bank:get_type_definition():is_a("app.cRewardBank")
        and refs.entry(bank:get_field("_Containers"), storage.kind)
    local items = container and container:get_type_definition():is_a("app.cRewardContainer")
        and container:get_field("_Items")
    if items then
        for i = 0, refs.length(items) - 1 do
            local item = refs.entry(items, i)
            if item then
                item:call(API.item, storage.item)
                item:call(API.quantity, 1)
            end
        end
    end
end

-- The game dispatches the original filtered triggers. Their base controllers ignore other species.
local function register(manager, event)
    local controller = sdk.create_instance(TRACKS[event]):add_ref()

    local ok, err = pcall(function()
        controller:call(API["init_" .. event])
        manager:call(API.add, controller)
    end)

    controller:release()
    assert(ok, err)
end

local function local_enemy(owner, species)
    local holder = owner:call(API.holder_context)
    local enemy = holder and holder:call(API.enemy)
    local area = enemy and enemy:get_field("Area")
    if area and area:call(API.stage_no) == HOST and (not species or enemy:call(API.species) == species) then
        return enemy
    end
end

local function setup(state, owner, manager, flying)
    if not flying and not local_enemy(owner, EM1160) then
        return
    end

    local key = owner:get_address()
    register(manager, "caught")

    if flying then
        prey.forget(owner)
        myenmao.forget(owner)
    else
        register(manager, "trap")
        register(manager, "eat")
        register(manager, "detach")
        state.bodies[key] = nil
        state.prey[key] = nil
        gandron.forget(owner:call(API.actor))
        -- 0xcea840 omits EM1160's Extra2 tracks at 30/757. Pallbug uses Game at 34/469.
        return true
    end
end

local function hunted(owner)
    if prey.wanted() and travel.active() and local_enemy(owner, EM1154) then
        prey.update(owner)
    end
end

-- EM1167 uses mutually exclusive body tags (0x445e26, 0x5ccf0f0, 0x5ccf1c0).
local function body(state, owner, trap)
    local key = owner:get_address()
    local actor = owner:call(API.actor)
    local collider = actor and actor:call(API.collider)
    if collider then
        collider:call(API.ignore, trap and WALK_BODY or TRAP_BODY)
        collider:call(API.allow, trap and TRAP_BODY or WALK_BODY)
        state.bodies[key] = trap
    end
end

local function triggered(state, controller, event)
    local accessor = controller:get_field("_Accessor")
    local holder = accessor and accessor:call(API.extend)
    local owner = holder and holder:call(API.base)
    if not owner then
        return
    end

    local kind = owner:get_type_definition()
    if kind:is_a(FLY) and event == "caught" then
        myenmao.feather(owner)
    elseif kind:is_a(GROUND) then
        if event == "caught" or event == "trap" then
            body(state, owner, event == "trap")
        else
            -- Both clients use Target0 and motion 34 (0xd45d9a0, 0x96c4d90).
            owner:call(event == "eat" and API.carry or API.drop)
            state.prey[owner:get_address()] = nil
        end
    end
end

-- EM1167 waits for frame 290 in cEatSearch (0xbaf6e9e). EM1160 spawns on entry.
local function start_search(state, action)
    local owner = action:call(API.action_extend):call(API.base)
    if owner and local_enemy(owner, EM1160) then
        state.prey[owner:get_address()] = false
        return true
    end
end

local function update_search(state, owner, key)
    local actor = owner:call(API.actor)
    local action = actor and actor:call(API.current_action)
    local kind = action and action:get_type_definition()
    if kind and kind:is_a(SEARCH) then
        if not state.prey[key] then
            local layer = actor:call(API.motion):call(API.layers):call(API.layer, 0)
            if layer:call(API.motion_bank) == 4 and layer:call(API.motion_id) == 1 and layer:call(API.frame) >= 290
                and reserve_prey(state) then
                owner:call(API.spawn_prey)
                state.prey[key] = true
            end
        end
    elseif not kind or not kind:is_a("app.Em1160_00Action.cPredationCrab") then
        if state.prey[key] then
            local carry = owner:get_field("_CarryManager")
            if carry then
                carry:call(API.exit_prey)
            end
        end

        state.prey[key] = nil
    end
end

-- EM1167.onDamage 0x611fa60. EM1160 requests an exit on a surviving hit.
local function ground_damage(owner)
    local enemy = local_enemy(owner, EM1160)
    if enemy then
        if not gandron.in_trap(owner:call(API.actor)) then
            enemy:call(API.continue):call(API.off, DISABLE_COMBAT)
        end

        return true
    end
end

-- 0xb245130 and 0xbaf7060 aim from root_2. Phase END waits for motion end (0x8c90f78).
local function ground_attack(action)
    local rule = data.attacks[action:get_type_definition():get_full_name()]
    if not rule then
        return
    end

    local owner = action:call(API.action_extend):call(API.base)
    if not owner or not local_enemy(owner, EM1160) then
        return
    end

    local actor = action:call(API.attacker)
    local transform = actor:call(API.object):call(API.transform)
    local root = transform:call(API.joint, "root_2"):call(API.joint_pos)
    local supporter = action:call(API.supporter)
    local target = supporter:call(API.destination):call(API.aim)
    local point = target:get_field("_HasValue") and target:get_field("_Value") or Vector3f.new(0, 0, 0)
    local x, y, z = point.x - root.x, point.y - root.y, point.z - root.z
    local length = math.sqrt(x * x + y * y + z * z)
    if length >= 2 ^ -23 then
        x, y, z = x / length, y / length, z / length
    end

    local angle = diff_rad:call(nil, transform:call(API.forward), Vector3f.new(x, y, z), transform:call(API.up))
    local dir = angle > 0 and 0 or 1
    local blend = math.min(1, math.abs(angle) / math.rad(rule.angle))
    local next_action = ValueType.new(sdk.find_type_definition("ace.ACTION_ID"))
    next_action:set_field("_Category", 0)
    next_action:set_field("_Index", rule.follow)
    local component = refs.entry(action:get_field("_ActionComponentArray"):call(API.components), 1)
    assert(component:get_type_definition():is_a("app.EmCommonActionComponent.acRequestAction"))
    component:call(API.follow, next_action, ValueType.new(sdk.find_type_definition("System.Nullable`1<System.Int32>")))
    action:set_field("_Phase", END_PHASE)
    set_blend:call(nil, actor:call(API.motion), blend, ValueType.new(sdk.find_type_definition("System.Nullable`1<System.UInt32>")))
    actor:call(API.chara_mot):call(API.stance, rule.group, dir, 0, -1)
    supporter:call(API.face, dir)
    return true
end

local function ground_update(state, owner)
    local enemy = local_enemy(owner, EM1160)
    if not enemy then
        return
    end

    gandron.tick(owner:call(API.actor), enemy)

    -- 0x445def checks the current and previous states.
    local ai = enemy:get_field("AIStateManager")
    if ai:call(API.current_ai) ~= COMBAT_PLAYER and ai:call(API.previous_ai) ~= COMBAT_PLAYER then
        enemy:call(API.continue):call(API.on, DISABLE_COMBAT)
    end

    local key = owner:get_address()
    if state.bodies[key] == nil then
        body(state, owner, false)
    end

    if state.prey[key] ~= nil then
        update_search(state, owner, key)
    end
end

local function install_tracks()
    for event, name in pairs(TRACKS) do
        sdk.hook(sdk.find_type_definition(name):get_method(API[event]), function(args)
            if visit and travel.active() then
                core.guard("Eyrie enemy motion", triggered, visit, sdk.to_managed_object(args[2]), event)
            end
        end)
    end

    for name, method in pairs({ [FLY] = API.fly_tracks, [GROUND] = API.ground_tracks }) do
        sdk.hook(sdk.find_type_definition(name):get_method(method), function(args)
            if visit and travel.active() and core.guard("Eyrie enemy tracks", setup, visit,
                sdk.to_managed_object(args[2]), sdk.to_managed_object(args[3]), name == FLY) then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end)
    end

    sdk.hook(sdk.find_type_definition(FLY):get_method(API.fly_update), function(args)
        if visit and travel.active() then
            local owner = sdk.to_managed_object(args[2])
            thread.get_hook_storage().bird = owner
            core.guard("Myenmao", myenmao.update, owner)
            core.guard("Eyrie Myenmao", hunted, owner)
        end
    end, function(ret)

        local owner = visit and thread.get_hook_storage().bird
        if owner then
            core.guard("Myenmao", myenmao.after, owner)
        end

        return ret
    end)

    local ground = sdk.find_type_definition(GROUND)
    sdk.hook(ground:get_method(API.ground_repop), function(args)
        if visit and travel.active() then
            local owner = sdk.to_managed_object(args[2])
            local key = owner:get_address()
            core.guard("Gandron repop", gandron.repop, owner:call(API.actor), local_enemy(owner, EM1160))
            visit.bodies[key] = nil
            visit.prey[key] = nil
        end
    end)

    sdk.hook(sdk.find_type_definition(SEARCH):get_method(API.search), function(args)
        if visit and travel.active() and core.guard("Eyrie prey", start_search, visit, sdk.to_managed_object(args[2])) then
            thread.get_hook_storage().search = true
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(ret)

        if thread.get_hook_storage().search then
            return sdk.to_ptr(0)
        end

        return ret
    end)

    sdk.hook(ground:get_method(API.ground_damage), function(args)
        if visit and travel.active() and core.guard("Eyrie hit", ground_damage, sdk.to_managed_object(args[2])) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    -- EM1167 keeps the shared rule (0x7fe0), which accepts no signal.
    sdk.hook(ground:get_method(API.ground_signal), function(args)
        if visit and travel.active() and core.guard("Gandron signal", local_enemy, sdk.to_managed_object(args[2]), EM1160) then
            thread.get_hook_storage().ignored = true
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(ret)

        if thread.get_hook_storage().ignored then
            return sdk.to_ptr(0)
        end

        return ret
    end)

    -- Both EM0071 entries share doEnter at 0x8676c60.
    sdk.hook(sdk.find_type_definition("app.Em0071_00Action.cBreathSideSixLegLeft"):get_method(API.attack), function(args)
        if visit and travel.active() and core.guard("Eyrie attack", ground_attack, sdk.to_managed_object(args[2])) then
            thread.get_hook_storage().attacking = true
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(ret)

        if thread.get_hook_storage().attacking then
            return sdk.to_ptr(0)
        end

        return ret
    end)

    sdk.hook(ground:get_method(API.ground_update), function(args)
        if visit and travel.active() then
            core.guard("Eyrie ground monster", ground_update, visit, sdk.to_managed_object(args[2]))
        end
    end)
end

-- ZoneEmUniqueEm1161, 0x5d057d0.
local function in_box(box, pos)
    local x, y, z = pos.x - box.center[1], pos.y - box.center[2], pos.z - box.center[3]

    for i, axis in ipairs(box.axes) do
        if math.abs(x * axis[1] + y * axis[2] + z * axis[3]) > box.half[i] then
            return false
        end
    end

    return true
end

-- isSkippableFixedRoute 0xe3e0a4 and skipFixedRoute 0x5ca3a5d.
local function skip_jump(area, holder)
    if area:call(API.stage_no) ~= HOST or holder:call(API.enemy):call(API.species) ~= EM1161 then
        return
    end

    local schedule = area:call(API.schedule)
    if not schedule or schedule:call(API.relay_index) ~= 0 or not schedule:call(API.route_start)
        or not schedule:call(API.fixed_route) then
        return
    end

    local box = data.jump.boxes[schedule:call(API.target_area)]
    if box and box.source == area:call(API.area_no)
        and area:call(API.attributes, holder, 0) & data.jump.mask ~= 0 and in_box(box, holder:call(API.position)) then
        schedule:set_field("_IsFixedRoute", false)
        schedule:call(API.proceed, holder)
        schedule:call(API.proceed, holder)
    end
end

local function jump_owner(owner)
    local holder = owner:call(API.holder_context)
    local enemy = holder and holder:call(API.enemy)
    local area = enemy and enemy:get_field("Area")
    if area and area:call(API.stage_no) == HOST then
        return holder, enemy, area
    end
end

-- clearFeel 0x83caf0 snapshots both lists before removing targets.
local function clear_feel(enemy, action)
    local feel = enemy:get_field("Feel")
    local lists = feel:call(API.enabled) and feel:get_field("_TargetListByFeelAction")
    local sorted = lists and refs.entry(lists, action)
    if not sorted then
        return
    end

    local keys = {}

    for _, name in ipairs({ "List_IsMax", "List_Other" }) do
        local list = sorted:get_field(name)
        for i = 0, list:call(API.target_count) - 1 do
            local key = list:call(API.target, i):get_field("Target")
            if key:call(API.valid) then
                keys[#keys + 1] = key
            end
        end
    end

    for _, key in ipairs(keys) do
        feel:call(API.clear_feel, key)
    end
end

-- onEscape 0x83cf70. Only the leader asks the coordinator to pick a destination.
local function escape(state, owner)
    local holder, enemy, area = jump_owner(owner)
    local source = area and area:call(API.area_no)
    if not data.jump.escape[source] then
        return
    end

    local group = enemy:get_field("Group")
    if group:get_field("IsLeader") then
        local coordinator = state.manager:call(API.coordinator)
        state.recalc = source

        local ok, err = pcall(function()
            coordinator:call(API.recalc, holder, CALC_ESCAPE, false, false, false)
        end)

        state.recalc = nil
        assert(ok, err)
    else
        local squad = state.manager:call(API.squad, group)
        local leader = squad and squad:call(API.leader)
        local context = leader and leader:call(API.member)
        local ai = context and context:call(API.enemy):get_field("AIStateManager")
        if not ai or not ai:call(API.moving) then
            return
        end
    end

    enemy:get_field("Escape"):set_field("IsForcedTermination", true)
    clear_feel(enemy, ESCAPE)
    state.timers[holder:get_address()] = 0
end

-- updateEnableRouteAvoidHighWall 0x7963400, updateEscapeDetectorIgnoreTimer 0x4a6b40.
local function update_jump(state, owner, storage)
    local holder, enemy = jump_owner(owner)
    if not holder then
        return
    end

    local actor = owner:call(API.actor)
    local nav = actor:call(API.navigation)
    if nav and nav:call(API.avoids) then
        local key = nav:get_address()
        state.walls[key] = state.walls[key] or hold(state, nav)
        nav:call(API.avoid, false)
    end

    local key = holder:get_address()
    local elapsed = state.timers[key]
    if elapsed then
        elapsed = elapsed + actor:call(API.delta) / 60
        state.timers[key] = elapsed < data.jump.ignore and elapsed or nil
    end

    storage.enemy = enemy
    storage.key = key
end

local function caution(state, storage)
    if state.timers[storage.key] or storage.enemy:get_field("AIStateManager"):call(API.current_ai) == AI_ESCAPE then
        clear_feel(storage.enemy, CAUTION)
    end
end

local function int_reference(ptr)
    return sdk.to_ptr(sdk.to_int64(ptr) & 0x7fffffffffffffff)
end

-- onConvertFeelAction 0xef4b50 leaves these inputs unchanged during escape.
local function keep_feel(state, args)
    local action = sdk.get_native_field(int_reference(args[4]), INT, "m_value")
    if action ~= CAUTION and action ~= COMBAT then
        return
    end

    local holder, enemy = jump_owner(sdk.to_managed_object(args[2]))
    if not holder then
        return
    end

    local ai = enemy:get_field("AIStateManager")
    local current = ai:call(API.current_ai)
    return current == AI_ESCAPE or state.timers[holder:get_address()] or ai:call(API.moving)
        or (enemy:get_field("Basic"):get_field("RoleID") == ROLE_BOSS
            and (current == AI_COMBAT or ai:call(API.next_ai) == AI_COMBAT))
end

local function escape_search(args)
    local holder = sdk.to_managed_object(args[2])
    local enemy = holder and holder:call(API.enemy)
    local modes = enemy and data.escape[enemy:call(API.species)]
    if not modes then
        return
    end

    local mode = sdk.to_int64(args[3]) & 0xffffffff
    local rule = modes[mode]
    if not rule or sdk.to_float(args[6]) ~= rule.distance or sdk.to_float(args[7]) ~= rule.limit or sdk.to_float(args[8]) ~= rule.angle then
        return
    end

    local area = enemy:get_field("Area")
    if area and area:call(API.stage_no) == HOST then
        return { area = area:call(API.area_no), holder = holder, enemy = enemy, mode = mode, rule = rule }
    end
end

-- getEvaluatePoint chooses the first current-area point when no back candidate qualifies (0xadf461).
local function can_evaluate(search, points, count)
    local cause = search.enemy:get_field("Escape"):call(API.cause)
    if not cause or not cause:get_field("_HasValue") then
        return false
    end

    local origin = search.holder:call(API.position)
    local minimum = search.rule.distance

    for i = 0, count - 1 do
        local p = points:call(API.point, i):call(API.point_position)
        local x, y, z = p.x - origin.x, p.y - origin.y, p.z - origin.z
        if x * x + y * y + z * z > minimum * minimum then
            return true
        end
    end

    return false
end

-- searchEscapePoint filters the temporary list before evaluating angles and distances (0xade483).
local function local_points(search, points)
    for i = points:call(API.point_count) - 1, 0, -1 do
        if points:call(API.point, i):call(API.point_area) ~= search.area then
            points:call(API.remove_point, i)
        end
    end

    local count = points:call(API.point_count)
    if count == 0 and search.rule.fallback then
        local target = search.enemy:get_field("Target")
        local slot = ValueType.new(sdk.find_type_definition("System.Nullable`1<System.UInt32>"))
        target:call(API.set_target, search.holder:call(API.position), ESCAPE_POINT, core.nullable_vec3(), false, FIRST, slot, false)
    elseif count > 1 and search.mode == PRIORITIZE_BACK and not can_evaluate(search, points, count) then
        for i = count - 1, 1, -1 do
            points:call(API.remove_point, i)
        end
    end
end

local function install_escape()
    sdk.hook(sdk.find_type_definition("app.EnemyUtil.SetDest_Escape"):get_method(API.search_escape), function(args)
        if visit and travel.active() then
            local search = core.guard("Eyrie escape query", escape_search, args)
            if search then
                local key = sdk.to_int64(args[1])
                thread.get_hook_storage().key = key
                visit.searches[key] = search
            end
        end
    end, function(ret)

        local key = visit and thread.get_hook_storage().key
        if key then
            visit.searches[key] = nil
        end

        return ret
    end)

    sdk.hook(sdk.find_type_definition("app.EnemyManager"):get_method(API.candidates), function(args)
        if visit then
            local key = sdk.to_int64(args[1])
            if visit.searches[key] then
                thread.get_hook_storage().search = visit.searches[key]
                visit.searches[key] = nil
            end
        end
    end, function(ret)

        local search = visit and thread.get_hook_storage().search
        if search then
            core.guard("Eyrie escape points", local_points, search, sdk.to_managed_object(ret))
        end

        return ret
    end)

    local extend = sdk.find_type_definition("app.cEm1161_00Extend")
    sdk.hook(extend:get_method(API.escape), function(args)
        if visit and travel.active() then
            core.guard("Eyrie escape", escape, visit, sdk.to_managed_object(args[2]))
        end
    end)

    -- requestRecalcScheduleDetached 0x973d21e expects the end area by reference.
    sdk.hook(sdk.find_type_definition("app.Em1161_00_Def"):get_method(API.check_jump), function(args)
        if visit and visit.recalc and sdk.to_int64(args[2]) & 0xffffffff == visit.recalc then
            local storage = thread.get_hook_storage()
            storage.output = int_reference(args[3])
            storage.target = data.jump.escape[visit.recalc]
        end
    end, function(ret)

        local storage = thread.get_hook_storage()
        if storage.target then
            sdk.set_native_field(storage.output, INT, "m_value", storage.target)
            return sdk.to_ptr(1)
        end

        return ret
    end)

    sdk.hook(extend:get_method(API.jump_update), function(args)
        if visit and travel.active() then
            local owner, storage = sdk.to_managed_object(args[2]), thread.get_hook_storage()
            core.guard("Eyrie escape timer", update_jump, visit, owner, storage)
            core.guard("Pack", herd.update, owner)
            storage.boss = core.guard("Pack boss", herd.before, owner)
        end
    end, function(ret)

        local storage = thread.get_hook_storage()
        if storage.boss then
            core.guard("Pack boss", herd.after, storage.boss)
        end

        if visit and storage.enemy then
            core.guard("Eyrie caution", caution, visit, storage)
        end

        return ret
    end)

    sdk.hook(extend:get_method(API.convert_feel), function(args)
        if visit and travel.active() and (core.guard("Eyrie escape detection", keep_feel, visit, args)
            or core.guard("Pack feel", herd.stand, args)) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)
end

local function install_routes()
    local module = sdk.find_type_definition("app.cEmModuleArea")

    for _, method in ipairs({ API.first_point, API.next_point }) do
        sdk.hook(module:get_method(method), function(args)
            if visit and travel.active() then
                local storage = thread.get_hook_storage()
                storage.area = sdk.to_managed_object(args[2])
                storage.holder = sdk.to_managed_object(args[3])
            end
        end, function(ret)

            local storage = visit and thread.get_hook_storage()
            if storage and storage.area and (method == API.first_point or sdk.to_int64(ret) & 0xff ~= 0) then
                core.guard("Eyrie jump route", skip_jump, storage.area, storage.holder)
            end

            return ret
        end)
    end
end

-- updateInstantiate writes Base and passes the product to delayableInstantiateRequest (0x59027ed, 0x5902a97).
local function scale_request(controller)
    if controller:get_field("_Phase") ~= WAIT_LOAD then
        return
    end

    local holder = controller:call(API.context_holder)
    local enemy = holder and holder:call(API.enemy)
    local scale = enemy and data.scales[enemy:call(API.species)]
    local area = scale and enemy:get_field("Area")
    if area and area:call(API.stage_no) == HOST then
        return { enemy = enemy, scale = scale }
    end
end

local function resize(request, args)
    local prefab = sdk.to_managed_object(args[3])
    local path = prefab and prefab:call(API.path)
    if not path or not path:lower():gsub("\\", "/"):find(request.scale.prefab, 1, true) then
        return
    end

    local mesh = request.enemy:call(API.mesh_scale)
    local old = mesh:call(API.total)
    local vec = args[8]
    if sdk.get_native_field(vec, VEC3, "x") ~= old or sdk.get_native_field(vec, VEC3, "y") ~= old
        or sdk.get_native_field(vec, VEC3, "z") ~= old then
        return
    end

    mesh:set_field("Base", request.scale.base)
    local total = mesh:call(API.total)

    for _, axis in ipairs({ "x", "y", "z" }) do
        sdk.set_native_field(vec, VEC3, axis, total)
    end
end

local function install_scale()
    sdk.hook(sdk.find_type_definition("app.cContextInstanceController_Enemy"):get_method(API.instantiate), function(args)
        if visit and visit.entered and travel.active() then
            local storage = thread.get_hook_storage()
            storage.scope = visit
            storage.previous = visit.creating
            visit.creating = core.guard("Eyrie size", scale_request, sdk.to_managed_object(args[2]))
        end
    end, function(ret)

        local storage = thread.get_hook_storage()
        if storage.scope then
            storage.scope.creating = storage.previous
        end

        return ret
    end)

    sdk.hook(sdk.find_type_definition("app.AppInstantiateManager"):get_method(API.create), function(args)
        if visit and visit.creating then
            core.guard("Eyrie model size", resize, visit.creating, args)
        end
    end)
end

local function install_cache()
    local enemy = sdk.find_type_definition("app.EnemyManager")
    sdk.hook(enemy:get_method(API.loading), function(args)
        if travel.active() and sdk.to_int64(args[3]) & 0xffffffff == HOST and small.prepare(true) then
            visit.need_layout = true
            core.guard("Eyrie enemy cache", begin_cache, visit)
            core.guard("Eyrie layout entry", ensure_layout, visit)
            core.guard("Eyrie Nerscylla entry", nerscylla.loading)
        end
    end)

    sdk.hook(enemy:get_method(API.change), function(args)
        if visit and visit.need_layout and sdk.to_managed_object(args[3]):call(API.change_stage) == HOST then
            visit.need_layout = nil
        end
    end)

    sdk.hook(enemy:get_method(API.register), function(args)
        if visit and visit.entered then
            thread.get_hook_storage().registered = sdk.to_int64(args[3]) & 0xffffffff
        end
    end, function(ret)

        local id = visit and thread.get_hook_storage().registered
        if id and data.cache[id] then
            core.guard("Eyrie resident", resident_cache, visit, id, data.cache[id], true)
        end

        return ret
    end)

    sdk.hook(enemy:get_method(API.package_loaded), function(args)
        if visit and visit.entered then
            local id = sdk.to_int64(args[3]) & 0xffffffff
            if data.cache[id] then
                core.guard("Eyrie package", package_cache, visit, id, data.cache[id], true)
            end
        end
    end)
end

function small.present()
    return visit and travel.active()
end

function small.myenmao(predator)
    return prey.provide(predator, function() return visit ~= nil and travel.active() end)
end

function small.install(callbacks)
    if travel then
        return
    end

    travel = callbacks
    gandron.install(function() return visit and travel.active() end)
    myenmao.install(function() return visit and travel.active() end)
    herd.install(function() return visit and travel.active() end)
    install_cache()
    install_scale()
    install_tracks()
    install_routes()
    install_escape()

    sdk.hook(sdk.find_type_definition("app.ContextLayouter"):get_method(API.context), function(args)
        if visit and travel.active() then
            core.guard("Eyrie enemy layout", layout, visit, sdk.to_managed_object(args[2]))
        end
    end)

    local controller = sdk.find_type_definition("app.cRewardController")
    sdk.hook(controller:get_method(API.reward), function(args)
        if visit and travel.active() then
            core.guard("Eyrie carve", reward, args)
        end
    end, function(ret)

        local storage = thread.get_hook_storage()
        if storage.controller then
            core.guard("Eyrie carve reward", replace, storage)
        end

        return ret
    end)

    -- Collect can roll its reward during setup, before the current stage changes (0x66844c6).
    for _, method in ipairs({ API.pick, API.advisor }) do
        sdk.hook(controller:get_method(method), function(args)
            if visit and travel.active() then
                local storage = core.guard("Eyrie reward", reward, args)
                if storage then
                    core.guard("Eyrie pickup", replace, storage)
                end
            end
        end)
    end

    sdk.hook(sdk.find_type_definition("app.EnemyManager"):get_method(API.unloading), function(args)
        if visit and sdk.to_int64(args[3]) & 0xffffffff == HOST then
            core.guard("Eyrie Nerscylla exit", nerscylla.unloading)
            thread.get_hook_storage().leaving = true
        end
    end, function(ret)

        if thread.get_hook_storage().leaving then
            small.reset()
        end

        return ret
    end)
end

return small
