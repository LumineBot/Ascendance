local core = require("ascendance.core")
local seikret = require("ascendance.data.seikret")
local fx = require("ascendance.fx")
local sound = require("ascendance.sound")
local wind = require("ascendance.seikret_wind")
local data, dash = seikret.moves, seikret.air.effects.dash
local moves = {}

local API = core.api {
    valid = { "via.Component", "get_Valid()" },
    begin = { "app.PorterCharacter", "doUpdateBegin()" },
    master = { "app.PorterCharacter", "get_IsMaster()" },
    context = { "app.PorterCharacter", "get_Context()" },
    param = { "app.PorterCharacter", "get_ParamCommon()" },
    attr = { "app.PorterCharacter", "isOnActionAttrBit(app.PorterDef.ACTION_ATTR_BIT)" },
    basic = { "app.PorterCharacter", "get_BasicMotionSeq()" },
    previous = { "app.PorterCharacter", "get_PosPrev()" },
    rate = { "app.PorterCharacter", "get_ActionRootTransRate()" },
    set_rate = { "app.PorterCharacter", "set_ActionRootTransRate(via.vec3)" },
    gravity = { "app.CharacterBase", "get_GravitySpeedRateV()" },
    set_gravity = { "app.CharacterBase", "set_GravitySpeedRateV(System.Single)" },
    stand = { "app.CharacterBase", "get_StandState()" },
    in_camera = { "app.CharacterBase", "checkInCamera()" },
    animation = { "app.CharacterBase", "get_AnimationLod()" },
    chara_context = { "app.CharacterBase", "get_CharaContext()" },
    area = { "app.cCharacterContext", "get_FieldAreaInfo()" },
    stage = { "app.cFieldAreaInfo", "get_StageID()" },
    mounted = { "app.cPorterContext", "get_IsRiding()" },
    owner = { "app.cPorterContext", "get_IsRideOwnerPlayerUserControl()" },
    npc = { "app.cPorterContext", "get_IsRideOwnerNpc()" },
    rider = { "app.cPorterContext", "get_RideOwner()" },
    flag = { "app.cPorterContext", "checkPtContinueFlag(app.PorterDef.CONTINUE_FLAG)" },
    move = { "app.cPorterContext", "get_MoveInfo()" },
    info = { "app.cPorterContext", "get_CommInfo()" },
    speed = { "app.cPorterMoveInfo", "get_SpeedLv()" },
    navigator = { "app.PorterCharacter", "get_NaviController()" },
    navigating = { "app.mcPorterNavigationController", "get_IsNavigating()" },
    helper = { "app.mcPorterNavigationController", "get_NavHelper()" },
    query = { "ace.navigation.mcNavHelper", "tryQueryPath()" },
    path_exists = { "via.navigation.PathQueryReport", "get_Exist()" },
    path_info = { "via.navigation.PathQueryReport", "get_PathInfo()" },
    nodes = { "via.navigation.map.NodeInfoList", "getNodeCount()" },
    node = { "via.navigation.map.NodeInfoList", "getNode(System.Int32)" },
    node_valid = { "via.navigation.map.NodeInfo", "get_Valid()" },
    node_marks = { "via.navigation.map.NodeInfo", "get_Attribute()" },
    node_pos = { "via.navigation.map.NodeInfo", "get_Pos()" },
    boundary = { "via.navigation.map.NodeInfo", "get_LinkBoundary()" },
    links = { "via.navigation.map.NodeInfo", "queryLinks()" },
    link_count = { "via.navigation.map.LinkInfoList", "getLinkCount()" },
    link = { "via.navigation.map.LinkInfoList", "getLink(System.UInt32)" },
    link_valid = { "via.navigation.map.LinkInfo", "get_Valid()" },
    link_enabled = { "via.navigation.map.LinkInfo", "get_Enabled()" },
    link_marks = { "via.navigation.map.LinkInfo", "get_Attribute()" },
    npc_context = { "app.cNpcContextHolder", "get_Npc()" },
    npc_flag = { "app.cNpcContext", "checkNpcContinueFlag(app.NpcDef.CHARA_CONTINUE_FLAG)" },
    npc_move = { "app.cNpcContext", "get_MoveInfo()" },
    npc_target = { "app.cNpcMoveInfo", "get_Target()" },
    npc_target_pos = { "app.cNpcMoveInfo.cTarget", "get_TargetPos()" },
    npc_stick = { "app.NpcAIMoveEffects.cStickMove", "updateMain()" },
    npc_riding = { "app.NpcAIMoveEffects.cStickMoveBase", "get_IsPorterRiding()" },
    npc_access = { "app.NpcAIMoveEffects.cBase", "get_Access()" },
    npc_character = { "app.NpcAccessor", "get_Character()" },
    npc_entities = { "app.NpcAccessor", "get_HunterEntityHolders()" },
    npc_entity = { "app.cNpcEntityExtendHunterHolder", "get_HunterNpcEntity()" },
    left_stick = { "app.cNpcInputController", "get_LStick()" },
    push = { "app.cNpcInputController.cNpcStick", "setWorldVec(via.vec3, System.Single)" },
    magnitude = { "app.NpcUtil", "getMoveStickMagnitude(app.HunterCharacter, app.NpcDef.SPEED_LV_Fixed)" },
    comm = { "app.HunterCharacter", "get_PorterComm()" },
    glide = { "app.mcPorterCommunicator", "requestGlide()" },
    cancel = { "app.mcPorterCommunicator", "requestCencel()" },
    chara = { "app.cPorterActionBase", "get_Chara()" },
    seconds = { "app.cCharacterActionBase", "get_CharaElapsedSecond()" },
    top = { "app.PorterCommonAction.cDashTopSpeed", "doEnter()" },
    update = { "app.PorterCommonAction.cDashTopSpeed", "doUpdate()" },
    exit = { "app.PorterCommonAction.cDashTopSpeed", "doExit()" },
    old_boost = { "app.PorterCommonAction.cDashTopSpeed", "updatePrebDriftOld()" },
    warp_core = { "app.PorterCharacter", "warpCore(via.vec3, System.Nullable`1<via.Quaternion>, System.Boolean)" },
    scene_start = { "app.cMasterPorterControllerEntity", "onCutSceneBindStart(app.game_message.cMsgCutSceneBindStart)" },
    scene_end = { "app.cMasterPorterControllerEntity",
        "onCutSceneBindEndPorer(app.game_message.cMsgCutSceneBindEndPorter)" },
    fall_high = { "app.PorterCommonAction.cFallJumpDownHighBase", "updateFallLoopMove()" },
    fall = { "app.PorterCommonAction.cFallBase", "updateMoveLastMoveSpeedWhenLoop()" },
    falling = { "app.PorterCommonAction.cFallBase", "doUpdate()" },
    fall_speed = { "app.PorterCommonAction.cFallBase", "updateLastMoveSpeed()" },
    stuck = { "app.cPorterMainActionBase", "checkFallLoopSafeWarp()" },
    descend = { "app.PorterCommonAction.cGlide", "checkGlideToFall()" },
    argument = { "app.PorterCharacter", "get_ActionArgument()" },
    destination = { "app.cCharacterActionDestination", "get_Position()" },
    request_action = { "app.PorterCharacter", "requestAction(ace.ACTION_ID, System.Boolean)" },
    damage = { "app.cPorterStockDamage", "getDamageType(app.HitInfo, app.cPorterDamageInfo)" },
    damage_kind = { "app.cPorterContext", "get_DamageActionType()" },
    attack = { "app.HitInfo", "get_AttackData()" },
    radius = { "app.user_data.PorterParamCommon.cNavigationControl",
        "getAgentDetectRad(app.PorterCharacter, app.cPorterContext)" },
    controller = { "app.mcPorterCommandContoller", "get_Character()" },
    manual = { "app.mcPorterCommandContoller", "updateManualMoveDirection()" },
    access = { "app.PorterAIState", "get_Accessor()" },
    character = { "app.PorterAccessor", "get_Character()" },
    warp = { "app.PorterAIStateAlone", "updateCallRequestSafeWarp()" },
    steering = { "app.PorterAIStateAlone", "isOverwriteMoveDirectionToRideOwner()" },
    arrive = { "app.PorterAIStateAlone", "changeSpeedJustBeforeRiding()" },
    low = { "app.PorterUtil", "isLowSpeedOwner(app.PorterCharacter)" },
    set_move = { "app.cPorterMoveInfo", "setMoveSpeed(app.cPorterMoveInfo.cMoveSpeed)" },
    set_flag = { "app.cPorterContext", "onPtContinueFlag(app.PorterDef.CONTINUE_FLAG)" },
    sub_action = { "app.PorterCharacter", "requestSubAction(ace.ACTION_ID, System.Boolean)" },
    request = { "app.mcPorterPQSController", "requestWarpByPQS()" },
    place = { "app.mcPorterPQSController", "warp()" },
    state = { "app.mcPorterPQSController", "get_State()" },
    clear = { "app.mcNpcPQSUpdater", "clear()" },
    scoring = { "app.mcNpcPQSUpdater", "get_Scoring()" },
    set_scoring = { "app.mcNpcPQSUpdater", "setScoringData(app.user_data.NpcPQSScoringData)" },
    manager = { "app.mcNpcPQSUpdater", "get_PQS()" },
    access_index = { "app.mcNpcPQSUpdater", "get_AccessIdx()" },
    score = { "app.cNpcPQSScoring", "updateAllPoint()" },
    cells = { "app.PQSManager", "getEnvPointsAll(System.Int32)" },
    cell_valid = { "app.cNpcPQSEnv.cQueryInfo", "get_Valid()" },
    marks = { "app.cNpcPQSEnv.cQueryInfo", "get_Attr()" },
    set_marks = { "app.cNpcPQSEnv.cQueryInfo", "set_Attr(System.UInt64)" },
    camera = { "app.CameraManager", "get_PlCameraAccess()" },
    camera_valid = { "app.cPlayerCameraAccessor", "get_IsValid()" },
    eye = { "app.cPlayerCameraAccessor", "get_Eye()" },
    view = { "app.cPlayerCameraAccessor", "get_Forward()" },
    spot = { "app.btable.PorterCommonCommand.cRequestNavigation",
        "calcOwnerPlayerCombatWaitPos(app.PorterCharacter, app.cMasterPorterControllerEntity, app.HunterCharacter, via.vec3)" },
    near = { "app.btable.PorterCommonCommand.cRequestNavigation",
        "isNeedToMoveForCombat(app.PorterCharacter, via.vec3, app.cEnemyManageInfo, "
        .. "System.Collections.Generic.List`1<app.cEnemyManageInfo>, app.EnemyDef.ID)" },
    nearest = { "app.btable.PorterCommonCommand.cRequestNavigation",
        "isNeedToMoveByNearForCombat(app.PorterCharacter, via.vec3, via.vec3, app.cEnemyManageInfo, "
        .. "System.Collections.Generic.List`1<app.cEnemyManageInfo>, app.EnemyDef.ID)" },
    count = { "System.Collections.Generic.List`1<app.cEnemyManageInfo>", "get_Count()" },
    item = { "System.Collections.Generic.List`1<app.cEnemyManageInfo>", "get_Item(System.Int32)" },
    holder = { "app.cEnemyManageInfo", "get_Context()" },
    enemy = { "app.cEnemyContextHolder", "get_Em()" },
    species = { "app.cEnemyContext", "get_EmID()" },
    called = { "app.cPorterCommunicateInfo", "get_CallRequest()" },
    route = { "app.mcPorterNavigationController", "makeAvoidRouteOnlyPorter(System.Collections.Generic.List`1<via.vec3>, "
        .. "System.Single, System.Collections.Generic.List`1<via.vec3>, System.Single, via.vec3, System.Single)" },
    avoid = { "app.PorterUtil", "isAvoidRouteEm0078LastResortFly(app.PorterCharacter)" },
    detour = { "app.PorterUtil", "makeAvoidRouteOnlyPorter(app.PorterCharacter, "
        .. "System.Collections.Generic.List`1<via.vec3>, via.vec3, System.Single, System.Single, "
        .. "System.Collections.Generic.List`1<via.vec3>, System.Single, via.vec3, System.Single, System.Single)" },
    bonfire = { "app.PorterUtil", "isBonfire(app.HunterCharacter)" },
    path = { "via.UserData", "get_Path()" },
    table = { "app.user_data.NpcAITableActionData", "createInstance()" },
    effects = { "app.PorterCharacter", "get_PorterEquipEffectController()" },
    visible = { "app.mcPorterEquipEffectController", "isEnablePlayEffect()" },
    transform = { "via.GameObject", "get_Transform()" },
    forward = { "via.Transform", "get_AxisZ()" },
}

local TOP = core.enum("app.PorterDef.SPEED_LV", "TOP")
local WALK = core.enum("app.PorterDef.SPEED_LV", "WALK")
local NPC_WALK = core.enum("app.NpcDef.SPEED_LV_Fixed", "WALK")
local GLIDE_POINT = core.enum("app.NpcDef.CHARA_CONTINUE_FLAG", "NAVI_ATTR_NOTIFY_GLIDE_POINT")
local OTHER_NPC = core.enum("app.PorterDef.DAMAGE_ACTION_TYPE", "NPC_OTHER")
local LEFT_BY_NPC = core.enum("app.PorterDef.DAMAGE_ACTION_TYPE", "ALONE_OWNER_NPC_OTHER")
local SMALL = core.enum("app.PorterDef.DAMAGE_TYPE", "SMALL")
local GESTURE = core.enum("app.PorterDef.DAMAGE_TYPE", "GESTURE")
local NO_GESTURE = core.enum("app.PorterDef.CONTINUE_FLAG", "DISABLE_DAMAGE_GESTURE")
local OWN_RADIUS = core.enum("app.PorterDef.CONTINUE_FLAG", "OVERWRITE_NAVIGATION_AGENT_DETECT_RAD")
local DAMAGE = core.enum("app.PorterDef.ACTION_ATTR_BIT", "DAMAGE")
local GLIDE = core.enum("app.PorterDef.ACTION_ATTR_BIT", "GLIDE")
local FALL_JUMP = core.enum("app.PorterDef.ACTION_ATTR_BIT", "FALL_JUMP_DOWN")
local WALL_START = core.enum("app.PorterDef.ACTION_ATTR_BIT", "WALL_RUN_START")
local WALL_END = core.enum("app.PorterDef.ACTION_ATTR_BIT", "WALL_RUN_END")
local READY = core.enum("app.PorterDef.CONTINUE_FLAG", "CALL_RIDE_READY")
local DRAW_OFF = core.enum("app.PorterDef.CONTINUE_FLAG", "DRAW_OFF")
local PLACED = core.enum("app.mcPorterPQSController.STATE", "NONE")
local GROUND = core.enum("app.CharacterDef.STAND_STATE", "GROUND")
local FLY = core.enum("app.CharacterDef.STAND_STATE", "FLY")
local FALL_LOOP = core.enum("app.PorterCommonAction.cFallBase.PHASE", "FALL_LOOP")
local DRIFT_SHORT, DRIFT_LONG, LANDING = 14, 15, 27
local PLAYER = "_AreaPointWaitPointForCombatForPlayerRadiusMax"
local TIME, LIMIT, TIME_OUT = 0, 4, 14 -- ace.TIMER._Timer, _Limit, _IsTimeOut
local GLIDE_LINK = 0x200060 -- mcNpcNavHelper_Porter.checkGlidePoint (beta 0xf95500)
local REAR, REAR_ANGLE = 1 << 26, 2.79253 -- app.cPQSEnvAttr.cAttr_CameraRear (beta 0x5a5700)
local FREEZE = "<DeadStopOnOutOfView>k__BackingField" -- ace.cAnimationLodController
local ONE = Vector3f.new(1, 1, 1)
local SKIP = sdk.PreHookResult.SKIP_ORIGINAL
local BEHIND, OWNER, LOOP = "_CallWarpToRideOwnerBackGroundPosTimer", "_CallWarpToRideOwnerPosTimer",
    "_CallWarpToRideOwnerPosTimerLoop"

local stages, enemies = {}, {}

for name, areas in pairs(data.combat.areas) do
    stages[core.enum("app.FieldDef.STAGE", name)] = areas
end

for name, values in pairs(data.combat.enemies) do
    enemies[core.enum("app.EnemyDef.ID", name)] = values
end

local tuned, params, active = {}, {}, false
local boost, last, spot, detour, rear_spots
local pals, hits, waits, calling, places, rush = {}, {}, {}, {}, {}, {}

local function write(target, values)
    local old = {}

    for name, value in pairs(values) do
        old[name] = target:get_field(name)
        target:set_field(name, value)
    end

    return old
end

-- Read directly: get_size has only one side of the 15x15 spot grid, and an array from a field can get the wrapper of
-- a freed object, without the array methods (see core.new_array).
local function items(array)
    local out = {}

    for i = 1, array:read_dword(0x1C) do
        out[i] = sdk.to_managed_object(array:read_qword(0x18 + 8 * i))
    end

    return out
end

local function clock(target, name, part, value)
    local at = target:get_type_definition():get_field(name):get_offset_from_base() + part
    local old = target:read_float(at)
    target:write_float(at, value)
    return old
end

local function time_out(target, name, value)
    local at = target:get_type_definition():get_field(name):get_offset_from_base() + TIME_OUT
    local old = target:read_byte(at)
    target:write_byte(at, value)
    return old
end

local function tune(target, values)
    local key = target:get_address()
    tuned[key] = tuned[key] or { target = target, values = values, old = write(target, values) }
    return tuned[key]
end

local function enable()
    if active then
        return
    end

    active = true

    for _, t in pairs(tuned) do
        write(t.target, t.values)
    end
end

local function tune_param(porter)
    local param = porter:call(API.param)
    local key = param and param:get_address()
    if not key or params[key] then
        return
    end

    if not rear_spots then
        local spots = sdk.create_userdata("app.user_data.NpcPQSScoringData", data.call.spots)
        rear_spots = spots and spots:add_ref()
    end

    local combat = param:get_field("_CombatPositioning")
    local group = combat:get_field("_AreaPointWaitPointForCombatEnemies")
    tune(param:get_field("_MoveControl"):get_field("_Drift"), { _StartDriftDeg = data.drift.angle })
    tune(param:get_field("_Communicate"):get_field("_Warp"), { _CallWarpThresholdDist = data.call.distance })
    tune(group, data.combat.distance)

    for _, row in ipairs(items(group:get_field("_CombatPositioningAreaPointWaitPointForCombatEnemiesOverwrite"))) do
        for _, camp in ipairs(data.combat.camp) do
            if row:get_field("_UniqueId") == camp.id then
                tune(row, camp.value)
            end
        end
    end

    params[key] = tune(combat:get_field("_AreaPointWaitPointForCombat"), data.combat.spot)
end

local function seconds(porter)
    local action = porter:call(core.API.base_controller):call(core.API.action_object)
    return action and action:call(API.seconds) or 0
end

local function forward(porter)
    return porter:call(core.API.character_object):call(core.API.object_transform):call(API.forward)
end

-- Whether the base layer plays a motion of the table, inside its frames.
local function within(porter, windows)
    local layer = porter:call(core.API.motion_component):call(core.API.layer, 0)
    local motions = windows[layer:call(core.API.layer_bank)]
    local frames = motions and motions[layer:call(core.API.layer_motion)]
    local frame = frames and layer:call(core.API.layer_frame)
    return frames and frame >= frames[1] and frame < frames[2]
end

local function boost_rate(time)
    local a = data.drift.curve[1]

    for _, b in ipairs(data.drift.curve) do
        if time < b[1] then
            local t = (time - a[1]) / (b[1] - a[1])
            return a[2] + (b[2] - a[2]) * t * t * (3 - 2 * t)
        end

        a = b
    end
end

local function settle(keep_rate)
    if boost and boost.gravity and boost.porter:call(API.valid) then
        if not keep_rate then
            boost.porter:call(API.set_rate, ONE)
        end

        boost.porter:call(API.set_gravity, boost.gravity)
    end

    if boost then
        boost.gravity = nil
    end
end

local function finish(keep_rate)
    settle(keep_rate)
    fx.stop(boost and boost.effect)
    boost = nil
end

-- updateDriftLongTopSpeed leaves the rate of a turn that loses top speed until the turn ends.
local function release()
    if last and last.turned and last.turned:call(API.valid) then
        last.turned:call(API.set_rate, ONE)
    end

    last = nil
end

local function trail()
    if boost.time >= data.drift.effect then
        fx.stop(boost.effect)
        return
    end

    if boost.effect or boost.time * 60 < dash.delay then
        return
    end

    local controller = boost.porter:call(API.effects)
    local body = controller and controller:call(API.visible) and controller:get_field("_EquipBody")
    boost.effect = body and fx.play { path = dash.path, parent = body:call(API.transform), joint = dash.joint, creator = body }
    if boost.effect then
        boost.effect.loop = true
        sound.loop(boost.porter, dash.sound)
    end
end

-- cPorterMainActionBase.doEnter (beta 0x80ed90) keeps the boost in these actions only.
local function keeps(index)
    return index == 6 or index >= 8 and index <= 10 or index >= DRIFT_SHORT and index <= LANDING
end

local function drift(porter, ctx)
    local category, index = core.live_action(porter)
    index = category == 0 and index

    last = {
        porter = porter:get_address(),
        turned = last and last.turned,
        ready = (index == DRIFT_SHORT or index == DRIFT_LONG) and within(porter, data.drift.window),
    }

    if not boost then
        return
    end

    if not core.same(boost.porter, porter) or not index or not keeps(index) then
        finish()
        return
    end

    if ctx:call(API.move):call(API.speed) ~= TOP then
        last.turned = (index == 9 or index == 10) and boost.gravity and porter
        finish(last.turned)
        return
    end

    boost.time = boost.time + seconds(porter)
    if boost_rate(boost.time) then
        trail()
    else
        finish()
    end
end

local function start(action)
    local key = action:call(API.chara):get_address()
    if last and last.porter == key and last.ready then
        finish()
        boost = { porter = action:call(API.chara), time = 0 }
    end
end

local function boosted(action)
    return boost and core.same(action:call(API.chara), boost.porter)
end

-- updateDriftLongTopSpeed (beta 0x61fdb0). The running actions write their own rate each frame, the turns do not.
local function apply(action, turning)
    local rate = boosted(action) and boost_rate(boost.time)
    local porter = rate and boost.porter
    if not rate or porter:call(API.context):call(API.move):call(API.speed) ~= TOP then
        return
    end

    porter:call(API.set_rate, (turning and ONE or porter:call(API.rate)) * rate)
    boost.gravity = boost.gravity or porter:call(API.gravity)
    porter:call(API.set_gravity, data.drift.gravity)
end

local function turn(action)
    apply(action, true)
end

local function leave(action)
    if boosted(action) then
        settle()
    elseif last and last.turned and core.same(last.turned, action:call(API.chara)) then
        release()
    end
end

-- The beta also ends it on a warp and at both ends of a cutscene.
local function warped(args)
    if boost and sdk.to_int64(args[2]) == boost.porter:get_address() and sdk.to_int64(args[5]) & 1 ~= 0 then
        finish()
    end
end

local function cutscene()
    if boost then
        finish()
    end
end

-- PorterUtil.checkLandByGlideToFallAction (beta 0x8fe3f0): a fall from here would reach the target.
local function reaches(pos, target)
    local drop = pos.y - target.y
    local root = (drop - 0.4762) * 13.00879955 + 111.0536672
    if drop <= 0 or root < 0 then
        return false
    end

    local time = (math.sqrt(root) - 10.5382) / 6.504399777
    local x, z = target.x - pos.x, target.z - pos.z
    return time > 0 and math.sqrt(x * x + z * z) <= (11.1185 - 0.9484 * time) * time + 0.8246
end

local function glide_link(node)
    if node:call(API.node_marks) & GLIDE_LINK ~= 0 then
        return true
    end

    local list = node:call(API.links)

    for i = 0, (list and list:call(API.link_count) or 0) - 1 do
        local link = list:call(API.link, i)
        if link and link:call(API.link_valid) and link:call(API.link_enabled) and link:call(API.link_marks) & GLIDE_LINK ~= 0 then
            return true
        end
    end
end

-- mcAppNavHelper.searchPathAttribute (beta 0x2980a0) and getExtraLinkTerminateNode (0x8fe5e0) look at the first nodes
-- of the path, getAutoGlideDirection (0x5589b0) at all of them. A link has a node at each end, the glide goes to the second.
local function path_ahead(porter)
    local helper = porter:call(API.navigator):call(API.helper)
    local report = helper and helper:call(API.query)
    local ahead = { ends = 0 }

    if not report or not report:call(API.path_exists) then
        return ahead
    end

    local path = report:call(API.path_info)

    for i = 0, path:call(API.nodes) - 1 do
        local close = i < data.links
        if not close and ahead.ends == 2 then
            break
        end

        local node = path:call(API.node, i)
        if node and node:call(API.node_valid) then
            ahead.marked = ahead.marked or close and glide_link(node)

            if ahead.ends < 2 and node:call(API.boundary) then
                ahead.ends = ahead.ends + 1
                ahead.far = node:call(API.node_pos)
                ahead.near = close and ahead.far or ahead.near
            end
        end
    end

    return ahead
end

-- Cmn_GlidePoint and Cmn_Glide, two layers of the companions' action table that only the beta has.
local function companion(porter, ctx)
    local rider = ctx:call(API.rider)
    local npc = rider:get_field("_ContextHolder"):call(API.npc_context)
    local key, gliding = rider:get_address(), porter:call(API.attr, GLIDE)
    local near = pals[key] and pals[key].near
    local ahead = (near or gliding) and path_ahead(porter)
    near = npc:call(API.npc_flag, GLIDE_POINT) or near and ahead.marked
    pals[key] = (near or gliding) and { near = near, gliding = gliding, landing = gliding and ahead.far }

    if gliding then
        local target = ahead.near
        if not target then
            local pos = npc:call(API.npc_move):call(API.npc_target):call(API.npc_target_pos)
            target = pos:get_field("_HasValue") and pos:get_field("_Value")
        end

        if target and reaches(core.position(porter), target) then
            rider:call(API.comm):call(API.cancel)
        end
    elseif near and porter:call(API.stand) == FLY and porter:call(API.attr, FALL_JUMP)
        and not porter:call(API.basic):get_field("_LandDisable") then
        rider:call(API.comm):call(API.glide)
    end
end

-- AdjustGlidePoint walks up to the edge, GlideMove steers straight at the landing point.
local function lead(args)
    local effect = sdk.to_managed_object(args[2])
    if not effect:call(API.npc_riding) then
        return
    end

    local access = effect:call(API.npc_access)
    local rider = access:call(API.npc_character)
    local pal = pals[rider:get_address()]
    if not pal then
        return
    end

    local old = not pal.gliding and write(effect, {
        _StickMagnitude = sdk.find_type_definition("app.NpcUtil"):get_method(API.magnitude):call(nil, rider, NPC_WALK),
        _IsNeedDashButton = false,
    })

    return function()
        if old then
            write(effect, old)
        elseif pal.landing then
            local dir = pal.landing - core.position(rider)
            local length = math.sqrt(dir.x * dir.x + dir.z * dir.z)
            if length > 0 then
                local entity = access:call(API.npc_entities):call(API.npc_entity)
                entity:get_field("_InputController"):call(API.left_stick)
                    :call(API.push, Vector3f.new(dir.x / length, 0, dir.z / length), effect:get_field("_StickMagnitude"))
            end
        end
    end
end

-- PorterCharacter.checkInCamera (beta 0x2bf670): ridden, called or within 20 m of the rider counts as in view.
local function near_rider(porter, ctx)
    local rider = ctx:call(API.rider)
    return ctx:call(API.mounted) or ctx:call(API.info):call(API.called)
        or rider and rider:call(API.valid) and (core.position(porter) - core.position(rider)):length() < 20
end

local function animate(args)
    local porter = sdk.to_managed_object(args[2])
    local ctx, animation = porter:call(API.context), porter:call(API.animation)
    local key = porter:get_address()
    hits[key] = hits[key] and hits[key] + seconds(porter)

    if ctx and animation then
        animation:set_field(FREEZE, not (core.cfg.enabled and near_rider(porter, ctx)))
    end
end

-- cPorterStockDamage.getDamageType: the beta answers a player's hit on a Seikret that stands around with FF_SMALL, a
-- gesture at most every two seconds. The base game flinches each time.
local function flinch(args)
    local stock, hit = sdk.to_managed_object(args[2]), sdk.to_managed_object(args[3])

    return function(ret)
        local attack = sdk.to_int64(ret) & 0xFFFFFFFF == SMALL and hit:call(API.attack)
        if not attack or attack:get_type_definition():get_full_name() ~= "app.cAttackParamPl"
            or attack:get_field("_FriendDamageType") & 0xFFFFFFFF == 0xFFFFFFFF or attack:get_field("_NoDamageReaction") then
            return
        end

        local porter = stock:get_field("_Chara")
        local ctx = porter:call(API.context)
        local kind = ctx:call(API.damage_kind)
        if ctx:call(API.mounted) or kind == OTHER_NPC or kind == LEFT_BY_NPC or porter:call(API.stand) ~= GROUND
            or ctx:call(API.move):call(API.speed) > WALK then
            return
        end

        local key = porter:get_address()
        if ctx:call(API.flag, NO_GESTURE) or hits[key] and hits[key] < data.flinch then
            return sdk.to_ptr(0xFFFFFFFF)
        end

        hits[key] = 0
        return sdk.to_ptr(GESTURE)
    end
end

local function begin(args)
    local porter = sdk.to_managed_object(args[2])
    local ctx = porter:call(API.master) and porter:call(API.context)
    if not ctx then
        return
    end

    enable()
    tune_param(porter)

    local mounted = ctx:call(API.mounted)
    if mounted and ctx:call(API.owner) then
        drift(porter, ctx)
        return
    end

    if boost and core.same(boost.porter, porter) then
        finish()
    end

    if last and last.porter == porter:get_address() then
        release()
    end

    if mounted and ctx:call(API.npc) then
        companion(porter, ctx)
    end
end

-- mcPorterCommandContoller.updateManualMoveDirection: the beta multiplies both times by 5 in GLIDE actions.
local function manual(args)
    local porter = sdk.to_managed_object(args[2]):call(API.controller)
    if not porter or not porter:call(API.attr, GLIDE) then
        return
    end

    local control = porter:call(API.param):get_field("_MoveControl")
    local old = write(control, {
        _ManualTransitionValToMaxSec = control:get_field("_ManualTransitionValToMaxSec") * 5,
        _ManualTransitionValToMaxSec_AutoDirAgainst = control:get_field("_ManualTransitionValToMaxSec_AutoDirAgainst") * 5,
    })

    return function()
        write(control, old)
    end
end

-- cFallBase._IsUseFallSpeedUpByFallSpeedUpZone (beta 0x60e63f0)
local function zone_rate(action)
    return action:get_type_definition():is_a("app.PorterCommonAction.cGlideToFall") and action:call(API.chara):call(API.rate) or ONE
end

-- The base game falls along the direction of the jump, the beta along the way the Seikret faces and with the rate of the
-- fall zones (0xaf72a0, 0xd6cfe0).
local function steer(args, field)
    local action = sdk.to_managed_object(args[2])
    local porter = action:call(API.chara)
    local at = action:get_field(field)
    local speed = math.sqrt(at.x * at.x + at.z * at.z)
    local dir = forward(porter)
    local rate = field == "_FallStartLastMoveVec" and porter:call(API.rate) or zone_rate(action)
    action:set_field(field, Vector3f.new(dir.x * speed * rate.x, at.y * rate.y, dir.z * speed * rate.z))

    return function()
        action:set_field(field, at)
    end
end

-- cPorterMainActionBase.checkFallLoopSafeWarp (beta 0xaf6cd0): being slow counts only while the Seikret rises.
local function stuck(args)
    local action = sdk.to_managed_object(args[2])
    local porter = action:call(API.chara)
    local category, index = core.live_action(porter)
    local limit = category == 0 and data.fall[index]
    local timer = limit and clock(action, "_FallLoopMaxTimer", LIMIT, limit)
    local slow = core.position(porter).y <= porter:call(API.previous).y
        and write(action, { _FallLoopSafeWarpMinSpeed = -1.0 })

    return function()
        if timer then
            clock(action, "_FallLoopMaxTimer", LIMIT, timer)
        end

        if slow then
            write(action, slow)
        end
    end
end

-- cFallBase.doUpdate (beta 0xd6cb80) runs the check above, the base game only does in the other falls.
local function falling(args)
    local action = sdk.to_managed_object(args[2])
    local looping = action:get_field("_Phase") == FALL_LOOP

    return function()
        if looping or within(action:call(API.chara), data.check) then
            local old = write(action, { _IsUseFallLoopSafeWarp = true })
            action:call(API.stuck)
            write(action, old)
        end
    end
end

-- cFallBase.updateLastMoveSpeed (beta 0x5c3fd20) goes on with the speed of the motion, without zones and gravity.
local function launch(action)
    local porter = action:call(API.chara)
    local layer = porter:call(core.API.motion_component):call(core.API.layer, 0)
    local speeds = data.speed[layer:call(core.API.layer_bank)]
    local speed = speeds and speeds[layer:call(core.API.layer_motion)]
    local at, rate = action:get_field("_StartLastMoveVec"), zone_rate(action)

    if speed then
        action:set_field("_StartLastMoveSpeed", speed)
    end

    if rate.y > 1 then
        at = Vector3f.new(at.x / rate.x, at.y / rate.y, at.z / rate.z)
        action:set_field("_StartLastMoveVec", at * (1 / math.max(at:length(), 1e-6)))
    end
end

-- cGlide.checkAuotGlideToFall (beta 0x8fafd0) ends any glide from where a fall reaches the destination.
local function descend(args)
    local action = sdk.to_managed_object(args[2])

    return function(ret)
        local porter = action:call(API.chara)
        if sdk.to_int64(ret) & 1 ~= 0 or not porter:call(API.master) then
            return
        end

        local target = porter:call(API.argument):get_field("Destination"):call(API.destination)
        if not target:get_field("_HasValue") or wind.sealed[porter:get_address()]
            or porter:call(API.context):call(API.mounted) and not porter:call(API.navigator):call(API.navigating)
            or not reaches(core.position(porter), target:get_field("_Value")) then
            return
        end

        porter:call(API.request_action, core.action_id(0, 40), true)
        return sdk.to_ptr(1)
    end
end

-- cNavigationControl.getAgentDetectRad (beta 0x36dc70). The base game has the wider search only on a wall.
local function radius(args)
    local porter = sdk.to_managed_object(args[3])
    local ctx = sdk.to_managed_object(args[4])
    if not porter or not ctx then
        return
    end

    local value = (porter:call(API.attr, WALL_START) or porter:call(API.attr, WALL_END)) and data.radius.WallRun
        or porter:call(API.attr, GLIDE) and data.radius.Glide
    if not value then
        return
    end

    local control = sdk.to_managed_object(args[2])
    local old = write(control, { _AgentDetectRadOverwrite = value })
    ctx:call(API.set_flag, OWN_RADIUS)

    return function()
        write(control, old)
    end
end

local function alone(args)
    return sdk.to_managed_object(args[2]):call(API.access):call(API.character)
end

-- PorterAIStateAlone.updateCallRequestSafeWarp (beta 0x7e5f00)
local function call_warp(args)
    local porter = alone(args)
    local ctx = porter:call(API.context)
    local owner, info = ctx:call(API.rider), ctx:call(API.info)
    if not owner or owner:call(API.stand) ~= GROUND then
        return SKIP
    end

    local key, rules = porter:get_address(), data.call
    local first = info:get_field(BEHIND)
    local behind = first:get_field("_Enabled")
    if behind and first:get_field("_Timer") == 0 then
        waits[key] = 0
    end

    local mine, hurt = ctx:call(API.owner), porter:call(API.attr, DAMAGE)
    local away = mine and not hurt and (core.position(porter) - core.position(owner)):length() > rules.away
        and not porter:call(API.in_camera)
    waits[key] = away and (waits[key] or 0) + seconds(porter) or 0

    -- Left out: the beta's warp at once for a jump or climb in combat (0x7e6450).
    if behind and waits[key] >= rules.wait then
        clock(info, BEHIND, TIME, rules.behind)
        time_out(info, BEHIND, 1)
    end

    -- No timer runs in a damage action, but a warp that is already due still happens.
    local old = {}

    for name, limit in pairs({ [BEHIND] = rules.behind, [OWNER] = rules.owner, [LOOP] = rules.loop }) do
        local timer = info:get_field(name)
        local still = hurt and not timer:get_field("_IsTimeOut")
        old[name] = { time = timer:get_field("_Timer"), limit = clock(info, name, LIMIT, still and math.huge or limit) }
    end

    local warp = porter:call(API.param):get_field("_Communicate"):get_field("_Warp")
    -- The beta's own rate and speeds for a called Seikret take one that still speeds up for a stuck one.
    local rate = ctx:call(API.flag, READY) and write(warp, { _CallWarpRateWhenNotMovingWalkMoveLoop = 1.0 }) or {}
    calling[key] = old

    return function()
        calling[key] = nil
        write(warp, rate)

        for name, timer in pairs(old) do
            clock(info, name, LIMIT, timer.limit)

            if hurt then
                clock(info, name, TIME, math.min(timer.time, info:get_field(name):get_field("_Timer")))
            end
        end
    end
end

-- The base game stops steering the Seikret to the player once the first warp was due (0x509cb00, beta 0x7e6d70).
local function steering(args)
    local info = alone(args):call(API.context):call(API.info)
    local old = time_out(info, BEHIND, 0)

    return function()
        time_out(info, BEHIND, old)
    end
end

local function user_of(controller)
    return controller:get_field("_Accessor"):call(API.character)
end

-- mcPorterPQSController.requestWarpByPQS (beta 0x5b78b20) picks from other spots for a Seikret left behind.
local function request(args)
    local controller = sdk.to_managed_object(args[2])
    local porter = user_of(controller)
    local ctx = porter:call(API.context)
    local info = ctx:call(API.info)
    local key = porter:get_address()
    local rear = rear_spots and ctx:call(API.owner) and info:call(API.called)
        and (waits[key] or 0) >= data.call.wait

    return function()
        if rear then
            controller:get_field("_PQSUpdater"):call(API.set_scoring, rear_spots)
        end

        places[controller:get_address()] = { wait = true, rear = rear }

        if calling[key] and info:get_field(OWNER):get_field("_Enabled") then
            calling[key][OWNER].time = data.call.behind
            clock(info, OWNER, TIME, data.call.behind)
            time_out(info, OWNER, 0)
        end
    end
end

-- The base game has no mark for spots behind the camera, but it scores any mark that the spot data uses.
local function mark_rear(updater)
    local camera = sdk.get_managed_singleton("app.CameraManager"):call(API.camera)
    local cells = updater:call(API.manager):call(API.cells, updater:call(API.access_index))
    local marked = {}

    if not cells or not camera:call(API.camera_valid) then
        return marked
    end

    local eye, view = camera:call(API.eye), camera:call(API.view)
    local limit = math.cos(REAR_ANGLE) * math.sqrt(view.x * view.x + view.z * view.z)

    for _, cell in ipairs(items(cells)) do
        if cell:call(API.cell_valid) then
            local at = cell:get_type_definition():get_field("_VoxelData"):get_offset_from_base() + 16
            local x, z = cell:read_float(at) - eye.x, cell:read_float(at + 8) - eye.z
            if x * view.x + z * view.z < limit * math.sqrt(x * x + z * z) then
                marked[cell] = cell:call(API.marks)
                cell:call(API.set_marks, marked[cell] | REAR)
            end
        end
    end

    return marked
end

-- mcPorterPQSController.warp (beta 0xe61dd0) stays hidden for one more frame. The marks for spots in view take two.
local function place(args)
    local controller = sdk.to_managed_object(args[2])
    local key = controller:get_address()
    local entry = places[key]
    if not entry then
        return
    end

    local porter = user_of(controller)
    local called = porter:call(API.context):call(API.info):call(API.called)

    -- Both games go on looking for a spot after the call has ended, and warp the Seikret then.
    if entry.called and not called then
        places[key] = nil
        write(controller, { _State = PLACED, _RequestType = 0 })
        controller:get_field("_PQSUpdater"):call(API.clear)
        return SKIP
    end

    entry.called = called

    if entry.wait then
        entry.wait = nil
        porter:call(API.context):call(API.set_flag, DRAW_OFF)
        return SKIP
    end

    local updater = controller:get_field("_PQSUpdater")
    local marked = entry.rear and mark_rear(updater) or {}
    updater:call(API.scoring):call(API.score)

    for cell, marks in pairs(marked) do
        cell:call(API.set_marks, marks)
    end

    return function()
        if controller:call(API.state) == PLACED then
            places[key] = nil
            rush[porter:get_address()] = entry.rear or nil
            porter:call(API.sub_action, core.action_id(0, 0), true)
        end
    end
end

-- changeSpeedJustBeforeRiding (beta 0x7e67a0) also slows a Seikret down that was just placed behind the camera.
local function arrive(args)
    local porter = alone(args)
    local key = porter:get_address()
    if not rush[key] then
        return
    end

    rush[key] = nil
    local low = sdk.find_type_definition("app.PorterUtil"):get_method(API.low):call(nil, porter)
    local speeds = porter:call(API.param):get_field("_Communicate"):get_field("_CallParam")
    local speed = speeds:get_field(low and "_RidingReadyMoveSpeed_Low" or "_RidingReadyMoveSpeed")
    porter:call(API.context):call(API.move):call(API.set_move, speed)
    return SKIP
end

-- The base game picks by monster only. The beta looks for the area first, and has the leave length in both lists.
local function rule(id)
    return spot.area or enemies[id] or data.combat.spot
end

local function use(values)
    write(spot.target, values)

    for i, row in ipairs(spot.rows) do
        for name, value in pairs(values) do
            if name ~= "_AreaPointWaitPointForCombatLeaveLength" then
                spot.old[i] = spot.old[i] or {}
                spot.old[i][name] = spot.old[i][name] or row:get_field(name)
                row:set_field(name, value)
            end
        end
    end
end

local function wait_spot(args)
    local porter = sdk.to_managed_object(args[3])
    local entry = params[porter:call(API.param):get_address()]
    if not entry then
        return
    end

    local area = porter:call(API.chara_context):call(API.area)
    local bits = area:get_field("_MergedHitAreaBit_CommonAreaNum"):get_field("_Value")
    local rows = items(entry.target:get_field("_CombatPositioningAreaPointWaitPointForCombatOverwrite"))
    local mine = { target = entry.target, rows = rows, old = {}, outer = spot }
    spot = mine

    for _, number in ipairs(stages[area:call(API.stage)] or {}) do
        if bits & (1 << number) ~= 0 then
            mine.area = data.combat.area
        end
    end

    if mine.area then
        use(mine.area)
    end

    -- The shared spot can be replaced or cleared before this call returns, so it undoes its own rows.
    return function()
        write(entry.target, entry.values)

        for i, old in pairs(mine.old) do
            write(rows[i], old)
        end

        mine.done = true

        while spot and spot.done do
            spot = spot.outer
        end
    end
end

-- isNeedToMoveForCombat (beta 0x3213c0) takes the widest radius of all monsters. The base game takes the first
-- monster's and doubles it for three or more (0x7927e28).
local function wait_enemy(args)
    if not spot then
        return
    end

    local list = sdk.to_managed_object(args[6])
    local own = rule(sdk.to_int64(args[7]) & 0xFFFFFFFF)
    local count, widest = list:call(API.count), own[PLAYER]

    for i = 0, count - 1 do
        local id = list:call(API.item, i):call(API.holder):call(API.enemy):call(API.species)
        widest = math.max(widest, rule(id)[PLAYER])
    end

    use(own)
    use({ [PLAYER] = count >= 3 and widest / 2 or widest })
    spot.own = own

    return function()
        use(own)
    end
end

-- The test inside it goes by the monster's own radius again.
local function wait_near()
    if spot and spot.own then
        use(spot.own)
    end
end

-- makeAvoidRouteOnlyPorter (beta 0x1436510) also leads around the player at a bonfire. The base game has the same
-- detour for one monster (0x9173d17), so that one gets the player's position and the bonfire's radius.
local function route()
    local hunter = core.player and core.player.hunter
    if not hunter or not sdk.find_type_definition("app.PorterUtil"):get_method(API.bonfire):call(nil, hunter) then
        return
    end

    detour = { pos = core.position(hunter) }

    return function()
        if detour.target then
            write(detour.target, detour.old)
        end

        detour = nil
    end
end

local function avoid(args)
    local porter = detour and sdk.to_managed_object(args[2])

    return porter and function()
        detour.target = porter:call(API.param):get_field("_NavigationControl"):get_field("_AvoidRouteDataList")
            :get_field("_AvoidRouteEm0078LastResortFlyApplyTerm")
        detour.old = write(detour.target, data.bonfire)
        return sdk.to_ptr(1)
    end
end

local function center(args)
    if detour and detour.target then
        detour.at = ValueType.new(sdk.find_type_definition("via.vec3"))
        detour.at:write_float(0, detour.pos.x)
        detour.at:write_float(4, detour.pos.y)
        detour.at:write_float(8, detour.pos.z)
        args[4] = sdk.to_ptr(detour.at:address())
    end
end

-- Follow_RideDash: the companions' Seikrets run at top speed to catch up.
local function follow(args)
    local source = sdk.to_managed_object(args[2])
    local path = source:call(API.path)
    if path and path:lower():find("follow_ridedash_aitableaction", 1, true) then
        enable()
        local effect = source:get_field("_Param"):get_field("_Param"):get_field("_EffectHolder")
        tune(effect:get_field("_Param"), { _SpeedLv = data.follow })
    end
end

function moves.reset()
    if boost then
        finish()
    end

    release()

    if active then
        active, spot = false, nil
        pals, hits, waits, calling, places, rush = {}, {}, {}, {}, {}, {}

        for _, t in pairs(tuned) do
            write(t.target, t.old)
        end
    end
end

-- `before` returns SKIP, or a function that runs after the game's method and can replace its result.
local function around(owner, method, before, extra)
    local label = "Seikret " .. method

    sdk.hook(sdk.find_type_definition(owner):get_method(method), function(args)
        local undo = core.cfg.enabled and core.guard(label, before, args, extra)
        if undo == SKIP then
            return SKIP
        end

        thread.get_hook_storage().undo = undo
    end, function(ret)

        local undo = thread.get_hook_storage().undo
        local result = undo and core.guard(label, undo, ret)
        return result or ret
    end)
end

function moves.install()
    -- Identical overrides can share one compiled function, so the hook checks the action's type.
    local function after(name, method, fn)
        local owner = "app.PorterCommonAction." .. name

        around(owner, method, function(args)
            local action = sdk.to_managed_object(args[2])

            return action:get_type_definition():is_a(owner) and function()
                fn(action)
            end
        end)
    end

    -- Also runs with the mod off, to give the game's own value back.
    sdk.hook(sdk.find_type_definition("app.PorterCharacter"):get_method(API.begin), function(args)
        core.guard("Seikret animation", animate, args)
    end)

    around("app.PorterCharacter", API.begin, begin)
    after("cDashTopSpeed", API.top, start)
    after("cDashTopSpeed", API.update, apply)
    after("cJumpLanding", API.update, apply)
    after("cMovingTurnCommon", API.update, turn)

    for _, name in ipairs({ "cDashTopSpeed", "cJumpLanding", "cMovingTurn90", "cMovingTurn180" }) do
        after(name, API.exit, leave)
    end

    around("app.PorterCommonAction.cDashTopSpeed", API.old_boost, function()
        return SKIP
    end)

    around("app.PorterCharacter", API.warp_core, warped)
    around("app.cMasterPorterControllerEntity", API.scene_start, cutscene)
    around("app.cMasterPorterControllerEntity", API.scene_end, cutscene)
    around("app.mcPorterCommandContoller", API.manual, manual)
    around("app.PorterCommonAction.cFallJumpDownHighBase", API.fall_high, steer, "_FallStartLastMoveVec")
    around("app.PorterCommonAction.cFallBase", API.fall, steer, "_StartLastMoveVec")
    around("app.PorterCommonAction.cFallBase", API.falling, falling)
    after("cFallBase", API.fall_speed, launch)
    around("app.cPorterMainActionBase", API.stuck, stuck)
    around("app.PorterCommonAction.cGlide", API.descend, descend)
    around("app.user_data.PorterParamCommon.cNavigationControl", API.radius, radius)
    around("app.cPorterStockDamage", API.damage, flinch)
    around("app.NpcAIMoveEffects.cStickMove", API.npc_stick, lead)
    around("app.PorterAIStateAlone", API.warp, call_warp)
    around("app.PorterAIStateAlone", API.steering, steering)
    around("app.PorterAIStateAlone", API.arrive, arrive)
    around("app.mcPorterPQSController", API.request, request)
    around("app.mcPorterPQSController", API.place, place)
    around("app.btable.PorterCommonCommand.cRequestNavigation", API.spot, wait_spot)
    around("app.btable.PorterCommonCommand.cRequestNavigation", API.near, wait_enemy)
    around("app.btable.PorterCommonCommand.cRequestNavigation", API.nearest, wait_near)
    around("app.mcPorterNavigationController", API.route, route)
    around("app.PorterUtil", API.avoid, avoid)
    around("app.PorterUtil", API.detour, center)
    around("app.user_data.NpcAITableActionData", API.table, follow)
end

return moves
