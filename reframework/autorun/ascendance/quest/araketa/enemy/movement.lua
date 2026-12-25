local core = require("ascendance.core")
local herd = require("ascendance.quest.araketa.enemy.herd")
local movement = {}
local native = {}

local bindings = {
    support = { "app.cEnemyActionBase", "get_Supporter()" },
    group = { "app.EmCommonActionComponent.acMoveRotMotionController", "get_MotionSetID()" },
    axis = { "app.cGameContextHolder", "get_AxisZ()" },
    controller = { "app.CharacterBase", "get_BaseActionController()" },
    prev = { "ace.cActionController", "get_PrevActionID()" },
    yaw = { "app.cCharacterActionSupporter",
        "calcDiffRadYaw(System.Nullable`1<via.vec3>, System.Nullable`1<via.vec3>, app.cCharacterActionSupporter.DIFF_TYPE, System.Single)" },
    yawRate = { "app.cCharacterActionSupporter", "calcBlendRateYaw(System.Single, System.Single, System.Single, ace.AceUtil.DIR2_LR)" },
    pitch = { "app.cEnemyActionSupporter",
        "calcDiffRadPitch(System.Nullable`1<via.vec3>, app.cCharacterActionSupporter.DIFF_TYPE, System.Nullable`1<via.vec3>)" },
    pitchRate = { "app.cEnemyActionSupporter",
        "calcBlendRatePitch_UFD(System.Single, System.Single, System.Single, System.Nullable`1<System.Single>)" },
    force = { "app.cEmMotionGroupSetID_2Way", "set_ForceDirLR(ace.AceUtil.DIR2_LR)" },
    target = { "app.cCharacterActionSupporter", "get_Destination()" },
    destination = { "app.cCharacterActionDestination", "get_Position()" },
    toDest = { "app.cCharacterActionSupporter", "vecToDest(app.cCharacterActionSupporter.VEC_TYPE)" },
    contextPos = { "app.cGameContextHolder", "get_Pos()" },
    set = { "app.cMotionSetIDBase", "setMotion(app.cCharacterActionSupporter, System.Int32)" },
    mot = { "app.CharacterBase", "get_Mot()" },
    over = { "app.EnemyCharacter.cMotionSupporter", "isMotionEnd(System.Int32)" },
    delta = { "via.Component", "get_DeltaTime()" },
    normalize = { "via.vector", "normalize(via.vec3)" },
    square = { "via.vector", "lengthSq(via.vec3)" },
    dot = { "via.vector", "dot(via.vec3, via.vec3)" },
    hash = { "via.str", "makeHash(System.String)" },
    readRate = { "app.CharacterUtil", "getVariableBlendRate(via.motion.Motion, System.Nullable`1<System.UInt32>)" },
    blend = { "app.CharacterUtil", "setVariableBlendRate(via.motion.Motion, System.Single, System.Nullable`1<System.UInt32>)" },
    flags = { "app.cEnemyContext", "get_ContinueFlag()" },
    on = { "ace.cSafeContinueFlagGroup", "on(System.UInt32)" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    master = { "app.cEnemyContextHolder", "get_IsMaster()" },
    role = { "app.cEnemyContext", "get_RoleID()" },
    option = { "app.cEnemyContext", "get_OptionTag()" },
    story = { "app.cEmModuleTarget", "get_IsRouteCategoryStory()" },
    navi = { "app.EnemyCharacter", "get_NaviManager()" },
    stop = { "app.mcEnemyNavigationController", "stop()" },
    params = { "app.EnemyCharacter", "get_ParamHolder()" },
    basic = { "app.EnemyParamHolder", "get_Basic()" },
    control = { "app.CharacterBase", "get_CharaCtrl()" },
    radius = { "via.physics.CharacterController", "get_Radius()" },
    offset = { "via.physics.CharacterController", "get_LocalOffsetPosition()" },
    adjust = { "app.EnemyCharacter",
        "activateCharaCtrlChanger(System.Nullable`1<System.Single>, System.Nullable`1<System.Single>, System.Nullable`1<via.vec3>, System.Nullable`1<System.Int32>, System.Single)" },
    component = { "app.CharacterBase", "get_MotionComponent()" },
    layer = { "via.motion.Motion", "getLayer(System.UInt32)" },
    frame = { "via.motion.TreeLayer", "get_Frame()" },
    start = { "app.EmCommonAction.cMoveNaviBase", "get_MoveStartComp()" },
    speed = { "app.EmCommonAction.cMoveNaviBase", "get_MoveMotSpeedComp()" },
    finish = { "app.EmCommonAction.cMoveNaviBase", "get_MoveFinishComp()" },
    phase = { "app.EmCommonAction.cMoveNaviBase", "get_Phase()" },
    direction = { "app.EmCommonAction.cMoveNaviFlyBase", "getDirectionVector()" },
    turn = { "app.EmCommonAction.cMoveNaviBase", "updateTurnLoopPhase(via.vec3)" },
    arrival = { "app.EmCommonActionComponent.acMoveFinish", "overrideArraivalDistance(System.Single)" },
    life = { "app.EmCommonActionComponent.acMoveActionMotionSpeed", "set_MotionSpeed_Life(System.Single)" },
    combat = { "app.EmCommonActionComponent.acMoveActionMotionSpeed", "set_MotionSpeed_Combat(System.Single)" },
    areaLife = { "app.EmCommonActionComponent.acMoveActionMotionSpeed", "set_MotionSpeed_AreaMoveLife(System.Single)" },
    areaCombat = { "app.EmCommonActionComponent.acMoveActionMotionSpeed", "set_MotionSpeed_AreaMoveCombat(System.Single)" },
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    pos = { "via.Transform", "get_Position()" },
    forward = { "via.Transform", "get_AxisZ()" },
    voxels = { "app.VoxelManager2", "get_VoxelDataManager()" },
    down = { "ace.voxel.VoxelDataManagerCore`3<app.user_data.AppVoxelData,app.user_data.AppVoxelData.VOXEL_DATA,app.VOXEL_DATA_RW>",
        "getDataInfoRayY(ace.voxel.cVoxelBufferBase.DATA_INFO, via.vec3, System.Int32, System.Func`2<ace.voxel.cVoxelBufferBase.DATA_INFO,System.Boolean>)" },
    wall = { "app.VoxelDataManager", "getWallInfoNearVector(app.VoxelDataManager.WALL_INFO, ace.voxel.cVoxelBufferBase.DATA_INFO, via.vec3)" },
}

local api = core.api(bindings)
local boss = core.enum("app.EnemyDef.ROLE_ID", "BOSS")
local ended = core.enum("ace.ActionDef.UPDATE_RESULT", "END")
local fly = core.enum("app.EmCommonAction.cTakeOffBase.STATE", "TO_FLY")
local setup = core.enum("app.EmCommonAction.cMoveNaviBase.PHASE", "NAVI_SETUP")
local start = core.enum("app.EmCommonAction.cMoveNaviBase.PHASE", "START")
local transition = core.enum("app.EmCommonAction.cMoveNaviBase.PHASE", "START_TO_LOOP")
local press = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_PRESS_ONLY_EM")
local normal = core.enum("ace.ActionDef.ENTER_RESULT", "NORMAL")
local ongoing = core.enum("ace.ActionDef.UPDATE_RESULT", "CONTINUE")
local types = {}

local function float(v)
    return (string.unpack("<f", string.pack("<f", v)))
end

local function add(a, b)
    return Vector3f.new(float(a.x + b.x), float(a.y + b.y), float(a.z + b.z))
end

local function subtract(a, b)
    return Vector3f.new(float(a.x - b.x), float(a.y - b.y), float(a.z - b.z))
end

local function reference(value)
    local p = value:address()
    return type(p) == "number" and sdk.to_ptr(p) or p
end

local function nullable(td, value)
    local item = ValueType.new(td)

    if value ~= nil then
        item:set_field("_HasValue", true)
        item:set_field("_Value", value)
    end

    return item
end

local function frame(character)
    return character:call(api.component):call(api.layer, 0):call(api.frame)
end

local function transform(character)
    return character:call(api.object):call(api.transform)
end

local function speed(component, value)
    component:call(api.life, value)
    component:call(api.combat, value)
    component:call(api.areaLife, value)
    component:call(api.areaCombat, value)
end

local function selected(behavior, row, action)
    local state = assert(behavior.movement[row.id])
    assert(state.action:get_address() == action:get_address(), "Wrong Araketa movement action")
    return state
end

local function navigation(behavior, _, row, action)
    local state = selected(behavior, row, action)
    local actor = state.actor
    local data = row.params[row.id == 77 and state.branch or -1]
    local lead = behavior.holder:call(api.em):call(api.role) == boss

    -- 0xbb2766 applies the jet glide limit before the navigation timer starts.
    if actor._MoveSpeedAdjustTimerLimit then
        local timer = action:get_field("_MoveSpeedAdjustTimer")
        timer:set_field("_Limit", actor._MoveSpeedAdjustTimerLimit)
        action:set_field("_MoveSpeedAdjustTimer", timer)
    end

    if row.id == 84 then
        actor._AcSpAttack.IsDisableCharaCtrl = false
    end

    if row.id >= 77 and row.id <= 84 then
        actor._IsCheckFrame = true
        actor._IsCheckWall = data._IsCheckWall
    end

    if row.id >= 69 then
        speed(action:call(api.speed), lead and data._MotionSpeed_Boss or data._MotionSpeed_Mob)
    end

    if not lead then
        action:call(api.finish):call(api.arrival, data._ArrivalDistance_Mob)
    end
end

-- 0xd45a40 and 0x71a1b0. The completed adjustment persists on the action.
local function takeOff(behavior, _, row, action)
    if action:get_field("_State") ~= fly then
        return
    end

    local state = selected(behavior, row, action)
    local character = behavior.character
    local ctrl = character:call(api.control)
    local radius = ctrl:call(api.radius)
    local offset = ctrl:call(api.offset)
    local height = character:call(api.params):call(api.basic):get_field("_FlyCharacterControllerOffset")

    if not state.actor._IsJumpUpped then
        local data = row.params[-1]
        local first = data._StartAdjustCharaCtrlFrame
        local elapsed = math.floor(frame(character)) - first
        if elapsed < 0 then
            height = 0
        else
            local t = math.min(float(elapsed / (data._EndAdjustCharaCtrlFrame - first)), 1)
            local x = float(t - 1)
            height = float(height * float(1 + float(float(x * x) * x)))
            state.actor._IsJumpUpped = t >= 1
        end
    end

    local size = math.min(9, float(2 * radius + math.max(0, float(height - radius))))
    local position = Vector3f.new(offset.x, -height, offset.z)
    character:call(api.adjust, nullable(types.single), nullable(types.single, size), core.nullable_vec3(position),
        nullable(types.int, 3), 0.1)
end

-- 0x1020a20 always uses the directional overload.
local function turn(_, _, _, action)
    action:call(api.turn, action:call(api.direction))
    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function wallAhead(behavior, root, direction, depth, jet)
    local field = behavior.herd
    local manager = sdk.get_managed_singleton("app.VoxelManager2"):call(api.voxels)
    local cell, wall = ValueType.new(field.voxel), ValueType.new(field.wall)
    local callback = ValueType.new(field.output)
    callback:write_qword(0, 0)
    local point = add(root:call(api.pos), root:call(api.forward))
    if not manager:call(api.down, reference(cell), point, depth, reference(callback)) then
        return jet
    end

    if manager:call(api.wall, reference(wall), reference(cell), direction) then
        local data = wall:get_field("_Data")
        local distance = data:get_field("_Dist")
        return distance >= 0 and distance <= 5 and (not jet or data:get_field("_MaskBits") & 0x100 == 0)
    end

    return false
end

-- 0x4bd680. Only jet glide branch 6 enables this probe.
local function frontWall(behavior, actor, action)
    if not actor._IsCheckWall or not behavior.holder:call(api.master) then
        return false
    end

    local phase = action:call(api.phase)
    if phase == setup then
        return false
    end

    if actor._IsCheckFrame and (phase == start or phase == transition) then
        if frame(behavior.character) < 30 then
            return false
        end

        actor._IsCheckFrame = false
    end

    local root = transform(behavior.character)
    return wallAhead(behavior, root, root:call(api.forward), 30, true)
end

local function updateGlide(behavior)
    local em = behavior.holder:call(api.em)
    if em:call(api.option) & 1 ~= 0 and em:get_field("Target"):call(api.story) then
        thread.get_hook_storage().glideEnd = true
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function finishGlide(behavior, result, row, action)
    local done = thread.get_hook_storage().glideEnd or sdk.to_int64(result) & 0xffffffff == ended
    if not done and row.id == 77 then
        done = frontWall(behavior, selected(behavior, row, action).actor, action)
    end

    if not done then
        return result
    end

    if row.id == 73 or row.id == 81 then
        behavior.character:call(api.navi):call(api.stop)
    end

    return sdk.to_ptr(ended)
end

local function destination(support)
    local value = support:call(api.target):call(api.destination)
    assert(value:get_field("_HasValue"), "Missing Araketa glide destination")
    return value:get_field("_Value")
end

local function toward(behavior, support)
    return subtract(destination(support), behavior.holder:call(api.contextPos))
end

local function motionEnd(behavior)
    return behavior.character:call(api.mot):call(api.over, 0)
end

local function result(code)
    thread.get_hook_storage().moveResult = code
    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function after(_, value)
    local code = thread.get_hook_storage().moveResult
    return code and sdk.to_ptr(code) or value
end

-- 0xda5f50 preserves Blend across the transition from the pitch blend to the loop.
local function enterPitch(behavior, _, row, action)
    local actor = selected(behavior, row, action).actor
    local data = row.params[-1]
    actor._State, actor._Timer, actor._OldPos = 0, 0, nil
    actor._IsMoveStop, actor._StartMotBlendRate = false, 0
    local lead = behavior.holder:call(api.em):call(api.role) == boss
    speed(actor._MoveMotSpeedComp, lead and data._MotionSpeed_Boss or data._MotionSpeed_Mob)
    local support = action:call(api.support)
    actor._StartVecNormal = native.normalize:call(nil, toward(behavior, support))
    actor._StartMotSetID:call(api.set, support, 0)
    actor._StartMotBlendRate = native.readRate:call(nil, behavior.character:call(api.component), native.first)
    return result(normal)
end

local function stalled(actor, root, limit)
    if actor._OldPos == nil then
        return false
    end

    local delta = subtract(root:call(api.pos), actor._OldPos)
    if native.square:call(nil, delta) > 0.25 then
        actor._IsMoveStop = false
        return false
    end

    if not actor._IsMoveStop then
        actor._IsMoveStop = true
        actor._Timer = 0
    end

    actor._Timer = float(actor._Timer + float(root:call(api.delta) * float(1 / 60)))
    return actor._Timer >= limit
end

-- 0xa30970 checks wall and lack of progress only in the loop.
local function updatePitch(behavior, _, row, action)
    local actor = selected(behavior, row, action).actor
    local data = row.params[-1]
    local support = action:call(api.support)
    local vector = toward(behavior, support)
    local lead = behavior.holder:call(api.em):call(api.role) == boss
    local radius = lead and data._ArrivalDistance or data._ArrivalDistance_Mob

    if native.dot:call(nil, native.normalize:call(nil, vector), actor._StartVecNormal) < 0
        or native.square:call(nil, vector) <= radius * radius then
        return result(ended)
    end

    local root = transform(behavior.character)

    if actor._State == 0 then
        if motionEnd(behavior) then
            actor._State = 1
            native.blend:call(nil, behavior.character:call(api.component), actor._StartMotBlendRate, native.first)
            actor._LoopMotSetID:call(api.set, support, 0)
        end
    elseif row.id == 79 and wallAhead(behavior, root, native.normalize:call(nil, support:call(api.toDest, 0)), 20, false)
        or stalled(actor, root, data._MoveStopTimeSec) then
        return result(ended)
    end

    actor._OldPos = root:call(api.pos)
    return result(ongoing)
end

local function enterBrake(behavior, _, row, action)
    local actor = selected(behavior, row, action).actor
    actor._State = 0
    local group = actor._BrakeMotionSetID or actor._BrakeMotionSetID_Single
    group:call(api.set, action:call(api.support), 0)
    return result(normal)
end

-- 0x1886550 and 0xafd600 wait for END. The dive checks its order in both phases.
local function updateBrake(behavior, _, row, action)
    local id = row.id
    local actor = selected(behavior, row, action).actor

    if id == 91 then
        behavior.holder:call(api.em):call(api.flags):call(api.on, press)

        if herd.checkSpecialAttackDiveStart(behavior.herd, behavior.info) then
            return result(ended)
        end
    elseif actor._State == 1 then
        if id == 89 and herd.getAssistAttackResult(behavior.herd, behavior.info) ~= 0
            or id == 90 and herd.checkSpecialAttackCirclingTurnStart(behavior.herd, behavior.info) then
            return result(ended)
        end
    end

    if motionEnd(behavior) then
        if actor._State == 1 or id == 86 or id == 87 or id == 88 then
            return result(ended)
        end

        actor._State = 1
        actor._EndMotionSetID:call(api.set, action:call(api.support), 0)
    end

    return result(ongoing)
end

local function point(values)
    return Vector3f.new(values[1], values[2], values[3])
end

local function position(value)
    local pos = value:call(api.destination)
    if pos:get_field("_HasValue") then
        return pos:get_field("_Value")
    end
end

-- 0x5f715a0 and 0x605e370 use the takeoff heading after WaitAreaMoveFly.
local function blendVector(behavior, id)
    local launch = behavior.member.AreaMoveStartPointData

    if id == 76 or id == 88 then
        return launch and point(launch._Direction)
    end

    if launch and (id == 72 or id == 80) then
        local prev = behavior.character:call(api.controller):call(api.prev)
        if prev:get_field("_Category") == 0 and prev:get_field("_Index") == 4 then
            return point(launch._Direction)
        end
    end

    local arg = behavior.holder:call(api.em):get_field("ActionArgument")
    local first = position(arg:get_field("Destination"))
    local origin = behavior.holder:call(api.contextPos)

    if id == 72 or id == 80 then
        return first and subtract(first, origin)
    end

    local second = position(arg:get_field("SecondDestination"))
    if not (first or second) then
        return
    end

    if id == 91 then
        local leader = herd.leader(behavior.herd, behavior.info)
        local _, _, role, holder = herd.context(behavior.herd, leader)
        if role == boss then
            origin = holder:call(api.contextPos)
        end
    elseif id >= 92 and second then
        local circle = id >= 94 and herd.getSpecialAttackCirclingInfo(behavior.herd, behavior.info)
        origin = circle and point(circle.Data._Pos) or first or origin
    end

    return subtract(second or first, origin)
end

local function beforeMotion(behavior, state, group)
    local id = state.movementId
    assert(state.beforeMotionGroup:get_address() == group:get_address() and behavior.movement[id] == state)
    local vector = blendVector(behavior, id)
    if not vector then
        return
    end

    local direction = core.nullable_vec3(native.normalize:call(nil, vector))
    local axis = core.nullable_vec3(behavior.holder:call(api.axis))
    local support = state.action:call(api.support)
    local yaw = support:call(api.yaw, direction, axis, 0, -1)
    local side = yaw <= 0 and 1 or 0
    group:call(api.force, side)
    local rate = support:call(api.yawRate, yaw, 180, 0, side)
    local motion = behavior.character:call(api.component)
    native.blend:call(nil, motion, rate, id == 90 and native.second or native.first)

    if id == 90 then
        local pitch = support:call(api.pitch, direction, 0, core.nullable_vec3())
        rate = support:call(api.pitchRate, pitch, 90, 90, nullable(types.single, 0))
        native.blend:call(nil, motion, rate, native.first)
    end
end

local function bindGroup(state, id, action)
    local group

    if id == 72 or id == 80 then
        group = action:call(api.start):call(api.group)
    elseif id == 76 or id >= 92 and id <= 95 then
        group = state.actor._MotionSetID
    elseif id >= 85 and id <= 91 and id ~= 87 then
        group = state.actor._BrakeMotionSetID
    else
        return
    end

    assert(group and group:get_type_definition():is_a("app.cEmMotionGroupSetID_2Way"), "Invalid Araketa motion group")
    state.beforeMotionGroup = group
    state.beforeMotion = beforeMotion
end

function movement.initialize(behavior, action, row, _, state)
    local id = row.id
    assert(id >= 40 and id <= 100 and state and state.action == action and state.actor, "Missing Araketa motion state")
    behavior.movement = behavior.movement or {}
    assert(not behavior.movement[id], "Duplicate Araketa movement action")

    if id == 79 or id == 83 then
        local actor = state.actor
        assert(actor._StartMotSetID and actor._LoopMotSetID and actor._MoveMotSpeedComp, "Missing Araketa jet glide")
    elseif id >= 85 and id <= 91 then
        local actor = state.actor
        assert((actor._BrakeMotionSetID or actor._BrakeMotionSetID_Single) and actor._EndMotionSetID, "Missing Araketa brake")
    elseif id == 84 then
        assert(state.actor._AcSpAttack, "Missing Araketa dive")
    end

    bindGroup(state, id, action)
    state.movementId = id
    behavior.movement[id] = state
    return true
end

function movement.retire(behavior)
    for _, state in pairs(behavior.movement or {}) do
        state.beforeMotion, state.beforeMotionGroup, state.movementId = nil, nil, nil
    end

    behavior.movement = nil
end

local enterNav = { method = { "app.EmCommonAction.cMoveNaviBase", "doEnter()" }, pre = navigation }
local enterFly = { method = { "app.EmCommonAction.cMoveNaviFlyBase", "doEnter()" }, pre = navigation }
local updateTakeOff = { method = { "app.EmCommonAction.cTakeOffBase", "doUpdate()" }, pre = takeOff }
local turnStart = { method = { "app.EmCommonAction.cMoveNaviBase", "updateTurnStartPhase()" }, pre = turn }
local glide = { method = { "app.EmCommonAction.cMoveNaviFlyBase", "doUpdate()" }, pre = updateGlide, post = finishGlide }
local jet = { method = { "app.EmCommonAction.cMoveNaviFlyBase", "doUpdate()" }, post = finishGlide }
local pitchEnter = { method = { "app.cCharacterActionBase", "doEnter()" }, pre = enterPitch, post = after }
local pitchUpdate = { method = { "app.cCharacterActionBase", "doUpdate()" }, pre = updatePitch, post = after }
local brakeEnter = { method = { "app.cCharacterActionBase", "doEnter()" }, pre = enterBrake, post = after }
local brakeUpdate = { method = { "app.cCharacterActionBase", "doUpdate()" }, pre = updateBrake, post = after }

function movement.virtuals(id)
    if id == 40 or id == 43 or id == 44 or id == 46 or id == 47 then
        return { enterNav }
    elseif id == 60 or id == 61 then
        return { updateTakeOff }
    elseif id == 71 then
        return { enterFly }
    elseif id >= 69 and id <= 73 or id == 100 then
        return { enterFly, glide, turnStart }
    elseif id == 79 or id == 83 then
        return { pitchEnter, pitchUpdate }
    elseif id >= 77 and id <= 84 then
        return { enterFly, jet, turnStart }
    elseif id >= 85 and id <= 91 then
        return { brakeEnter, brakeUpdate }
    end

    return {}
end

function movement.prepare()
    for key in pairs(bindings) do
        if not api[key] then
            return nil, "Missing Araketa movement binding " .. key
        end
    end

    if not (boss and ended and fly and setup and start and transition and press and normal and ongoing) then
        return nil, "Missing Araketa movement enum"
    end

    local timer = sdk.find_type_definition("ace.TIMER")
    if not timer or not timer:get_field("_Limit") then
        return nil, "Missing Araketa movement timer"
    end

    local wall = sdk.find_type_definition("app.VoxelDataManager.WALL_INFO")
    local data = sdk.find_type_definition("app.user_data.AppVoxelData.WALL_DATA")
    if not (wall and wall:get_field("_Data") and data and data:get_field("_Dist") and data:get_field("_MaskBits")) then
        return nil, "Missing Araketa wall data"
    end

    types.single = sdk.find_type_definition("System.Nullable`1<System.Single>")
    types.int = sdk.find_type_definition("System.Nullable`1<System.Int32>")
    types.uint = sdk.find_type_definition("System.Nullable`1<System.UInt32>")
    if not (types.single and types.int and types.uint) then
        return nil, "Missing Araketa movement argument"
    end

    for _, key in ipairs({ "square", "dot", "normalize", "hash", "readRate", "blend" }) do
        local td = sdk.find_type_definition(bindings[key][1])
        native[key] = td and td:get_method(api[key])
        if not native[key] then
            return nil, "Missing Araketa movement method " .. key
        end
    end

    -- Beta 0x63128e0, interned strings 0x1d808 and 0x1d810.
    native.first = nullable(types.uint, native.hash:call(nil, "Blend"))
    native.second = nullable(types.uint, native.hash:call(nil, "Blend_2"))
    return true
end

return movement
