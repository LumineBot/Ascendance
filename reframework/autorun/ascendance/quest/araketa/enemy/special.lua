local core = require("ascendance.core")
local herd = require("ascendance.quest.araketa.enemy.herd")
local tracks = require("ascendance.quest.araketa.enemy.tracks")
local dives = require("ascendance.quest.araketa.enemy.tracks_dive")
local special = {}
local owners, native, types = {}, {}, {}
local installed

local bindings = {
    support = { "app.cEnemyActionBase", "get_Supporter()" },
    axis = { "app.cGameContextHolder", "get_AxisZ()" },
    yaw = { "app.cCharacterActionSupporter",
        "calcDiffRadYaw(System.Nullable`1<via.vec3>, System.Nullable`1<via.vec3>, app.cCharacterActionSupporter.DIFF_TYPE, System.Single)" },
    yawRate = { "app.cCharacterActionSupporter", "calcBlendRateYaw(System.Single, System.Single, System.Single, ace.AceUtil.DIR2_LR)" },
    force = { "app.cEmMotionGroupSetID_2Way", "set_ForceDirLR(ace.AceUtil.DIR2_LR)" },
    group = { "app.cMotionGroupSetID_Single", "set_ID(System.UInt64)" },
    target = { "app.cCharacterActionSupporter", "get_Destination()" },
    destination = { "app.cCharacterActionDestination", "get_Position()" },
    contextPos = { "app.cGameContextHolder", "get_Pos()" },
    normalize = { "via.vector", "normalize(via.vec3)" },
    square = { "via.vector", "lengthSq(via.vec3)" },
    dot = { "via.vector", "dot(via.vec3, via.vec3)" },
    hash = { "via.str", "makeHash(System.String)" },
    blend = { "app.CharacterUtil", "setVariableBlendRate(via.motion.Motion, System.Single, System.Nullable`1<System.UInt32>)" },
    flags = { "app.cEnemyContext", "get_ContinueFlag()" },
    on = { "ace.cSafeContinueFlagGroup", "on(System.UInt32)" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    role = { "app.cEnemyContext", "get_RoleID()" },
    control = { "app.CharacterBase", "get_CharaCtrl()" },
    radius = { "via.physics.CharacterController", "get_Radius()" },
    component = { "app.CharacterBase", "get_MotionComponent()" },
    layer = { "via.motion.Motion", "getLayer(System.UInt32)" },
    frame = { "via.motion.TreeLayer", "get_Frame()" },
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    pos = { "via.Transform", "get_Position()" },
    forward = { "via.Transform", "get_AxisZ()" },
    voxels = { "app.VoxelManager2", "get_VoxelDataManager()" },
    down = { "ace.voxel.VoxelDataManagerCore`3<app.user_data.AppVoxelData,app.user_data.AppVoxelData.VOXEL_DATA,app.VOXEL_DATA_RW>",
        "getDataInfoRayY(ace.voxel.cVoxelBufferBase.DATA_INFO, via.vec3, System.Int32, System.Func`2<ace.voxel.cVoxelBufferBase.DATA_INFO,System.Boolean>)" },
    resize = { "app.EnemyCharacter",
        "activateCharaCtrlChanger(System.Nullable`1<System.Single>, System.Nullable`1<System.Single>, System.Nullable`1<via.vec3>, System.Nullable`1<System.Int32>, System.Single)" },
    query = { "ace.RaycastManager`1<app.RAY_CAST_TYPE>", "createAppQueryInfo(System.Int32)" },
    cast = { "ace.RaycastManagerBase",
        "castRayImmediate(ace.RaycastManagerBase.cQueryInfo, via.vec3, via.vec3, System.Action`1<via.physics.CastRayResult>)" },
    count = { "via.physics.CastRayResult", "get_NumContactPoints()" },
    contact = { "via.physics.CastRayResult", "getContactPoint(System.UInt32)" },
    curve = { "app.AppAnimationCurve", ".ctor()" },
    append = { "via.AnimationCurve", "appendKey(via.KeyFrame)" },
    minimum_value = { "via.AnimationCurve", "set_MinValue(System.Single)" },
    maximum_value = { "via.AnimationCurve", "set_MaxValue(System.Single)" },
    loop_start = { "via.AnimationCurve", "set_LoopStartTime(System.Single)" },
    loop_end = { "via.AnimationCurve", "set_LoopEndTime(System.Single)" },
    loop_count = { "via.AnimationCurve", "set_LoopCount(System.UInt32)" },
    loop_wrap = { "via.AnimationCurve", "set_LoopWrapNo(System.Int32)" },
    delta = { "via.Component", "get_DeltaTime()" },
    up = { "ace.voxel.VoxelDataManagerCore`3<app.user_data.AppVoxelData,app.user_data.AppVoxelData.VOXEL_DATA,app.VOXEL_DATA_RW>",
        "getDataInfoUpY(ace.voxel.cVoxelBufferBase.DATA_INFO, via.vec3, System.Int32, System.Func`2<ace.voxel.cVoxelBufferBase.DATA_INFO,System.Boolean>)" },
    common = { "app.EmCommonAction.cCommonFallBase", "get_CommonFallComp()" },
    state = { "app.EmCommonActionComponent.acCommonFall", "get_State()" },
    owner = { "app.EmCommonActionComponent.acCommonFall", "get_Em()" },
    landed = { "app.EmCommonActionComponent.acCommonFall", "isLanded()" },
    height = { "via.physics.CharacterController", "get_Height()" },
    wall = { "via.physics.CharacterController", "get_Wall()" },
    walls = { "via.physics.CharacterController", "get_NumWallContactPoints()" },
    point = { "via.physics.CharacterController", "getWallContactPoint(System.Int32)" },
    root = { "app.CharacterBase", "onContinueFlag(app.CharacterDef.CONTINUE_FLAG)" },
    move = { "via.Transform", "set_Position(via.vec3)" },
    rotate = { "via.Transform", "rotateAxis(via.vec3, System.Single)" },
    rotation = { "app.cGameContextHolder", "get_Rot()" },
    evaluate = { "via.AnimationCurve", "evaluate(System.Single)" },
    direction = { "app.cEnemyActionSupporter", "makeRotationToTarget(via.mat4)" },
    begin = { "app.EmCommonActionComponent.acPosAdjust", "begin(via.vec3, System.Nullable`1<System.Single>)" },
    begun = { "app.cCharacterActionComponentBase", "get_IsBegun()" },
    adjust = { "app.EmCommonActionComponent.acPosAdjust", "update()" },
    fps = { "via.Application", "get_BaseFps()" },
}

local api = core.api(bindings)
local boss = core.enum("app.EnemyDef.ROLE_ID", "BOSS")
local manual = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_MANUAL_TERRAIN_ADJUSTER")
local gravity = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_GRAVITY")
local terrain = core.enum("app.RAY_CAST_TYPE", "TERRAIN_CHARACTER_RAY_THROUGH")
local noTurn = core.enum("app.CharacterDef.CONTINUE_FLAG", "MOTION_ROOT_ROTATION_OFF")
local noMove = core.enum("app.CharacterDef.CONTINUE_FLAG", "MOTION_ROOT_TRANS_OFF")
local noHeight = core.enum("app.CharacterDef.CONTINUE_FLAG", "MOTION_ROOT_TRANS_OFF_Y")
local setup = core.enum("app.EmCommonActionComponent.acCommonFall.STATE", "SETUP")
local start = core.enum("app.EmCommonActionComponent.acCommonFall.STATE", "START")
local transition = core.enum("app.EmCommonActionComponent.acCommonFall.STATE", "START_TO_LOOP")
local loop = core.enum("app.EmCommonActionComponent.acCommonFall.STATE", "LOOP")
local finish = core.enum("app.EmCommonActionComponent.acCommonFall.STATE", "END")
local done = core.enum("ace.ActionDef.UPDATE_RESULT", "END")
local quiet = "<IsNotChangeCharactrlOffset>k__BackingField"

local function float(value)
    return (string.unpack("<f", string.pack("<f", value)))
end

local function add(a, b)
    return Vector3f.new(float(a.x + b.x), float(a.y + b.y), float(a.z + b.z))
end

local function subtract(a, b)
    return Vector3f.new(float(a.x - b.x), float(a.y - b.y), float(a.z - b.z))
end

local function scale(point, factor)
    return Vector3f.new(float(point.x * factor), float(point.y * factor), float(point.z * factor))
end

local function raised(point, dy)
    return Vector3f.new(point.x, float(point.y + dy), point.z)
end

local function horizontal(point)
    return native.normalize:call(nil, Vector3f.new(point.x, 0, point.z))
end

local function optional(td, value)
    local item = ValueType.new(td)

    if value ~= nil then
        item:set_field("_HasValue", true)
        item:set_field("_Value", value)
    end

    return item
end

local function reference(value)
    local p = value:address()
    return type(p) == "number" and sdk.to_ptr(p) or p
end

local function destination(source)
    local pos = source:call(api.destination)
    if pos:get_field("_HasValue") then
        return pos:get_field("_Value")
    end
end

local function point(value)
    return Vector3f.new(value[1], value[2], value[3])
end

local function selected(behavior, row, action)
    local state = assert(behavior.special[row.id])
    assert(core.same(state.action, action), "Wrong Araketa special action")
    return state
end

local function root(character)
    return character:call(api.object):call(api.transform)
end

local function resize(character, radius, height, y)
    character:call(api.resize, optional(types.single, radius), optional(types.single, height),
        core.nullable_vec3(Vector3f.new(0, y, 0)), optional(types.int, 3), 0.01)
end

local function clear(character)
    resize(character, character:call(api.control):call(api.radius), 0, 0)
end

local function voxel(behavior, method, source, length)
    local manager = sdk.get_managed_singleton("app.VoxelManager2"):call(api.voxels)
    local cell = ValueType.new(behavior.herd.voxel)
    local callback = ValueType.new(behavior.herd.output)
    callback:write_qword(0, 0)

    if manager:call(method, reference(cell), source, length, reference(callback)) then
        return cell:get_field("_Pos")
    end
end

local function ground(position, distance)
    local rays = sdk.get_managed_singleton("app.AppRaycastManager")
    local hit = rays:call(api.cast, rays:call(api.query, terrain), raised(position, 2), raised(position, -distance), nil)
    if hit:call(api.count) > 0 then
        return hit:call(api.contact, 0):get_field("Position").y
    end
end

-- 0x1645430 and 0x18334a0 return nullable booleans to acCommonFall.isLanded.
local function override(entry)
    local state = entry.state
    if not core.same(state.fall:call(api.owner), entry.behavior.character) then
        return
    end

    local phase = state.fall:call(api.state)

    if state.specialId >= 184 then
        if phase == start or phase == transition then
            return false
        end
    elseif state.actor._IsForceEnd and (phase == transition or phase == loop) then
        return true
    end
end

local function landing(args)
    local entry = next(owners) and owners[sdk.to_int64(args[2])]
    if entry then
        local value = override(entry)
        if value ~= nil then
            thread.get_hook_storage().landing = value and 1 or 0
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end
end

local function landed(value)
    local result = thread.get_hook_storage().landing
    if result ~= nil then
        return sdk.to_ptr(result)
    end

    return value
end

-- 0x94319a8 copies the flag after doEnter. updateDive then makes the request of 0x5d430af.
local function enterDive(behavior, _, row, action)
    local state = selected(behavior, row, action)
    local setting = state.actor._AcSpAttack
    setting.IsDisableCharaCtrl, setting.IsDisableOther = false, true
    state.fall:set_field(quiet, true)
    assert(tracks.requestDiveShadow(behavior))
end

-- 0x1014c30, phase table 0xf760a00.
local function updateDive(behavior, _, row, action)
    local state = selected(behavior, row, action)
    local character = behavior.character
    local phase = state.fall:call(api.state)
    local control = character:call(api.control)
    local size, offset, time = dives.shape(character, state.fall, control:call(api.radius))

    if size then
        character:call(api.resize, optional(types.single), optional(types.single, size),
            core.nullable_vec3(offset), optional(types.int, 3), time)
    end

    if phase == setup then
        resize(character, control:call(api.radius), 0, control:call(api.height))
    elseif phase == start or phase == transition then
        local transform = root(character)
        local floor = voxel(behavior, api.down, transform:call(api.pos), 200)
        if floor then
            local height = 2 * math.abs(float(transform:call(api.pos).y - floor.y))
            resize(character, control:call(api.radius), height, float(10 - height * 0.5))
        end
    elseif phase == loop or phase == finish then
        clear(character)

        if phase == finish then
            tracks.endDiveShadow(behavior)
            state.actor._AcSpAttack.IsDisableOther = false
        end
    end
end

local function afterUpdate(behavior, value)
    if sdk.to_int64(value) & 0xffffffff == done then
        clear(behavior.character)
    end

    return value
end

local function afterExit(behavior, value)
    clear(behavior.character)
    return value
end

local function afterDive(behavior, value, row, action)
    selected(behavior, row, action).fall:set_field(quiet, false)
    return afterExit(behavior, value)
end

local function afterDiveLaunch(behavior, value)
    herd.startSpecialAttackDiveAttack(behavior.herd, behavior.info)
    return value
end

local function enterLaunch(behavior, _, row, action)
    herd.startSpecialAttackCirclingTurn(behavior.herd, behavior.info)
    selected(behavior, row, action).actor._DirLR = 0
end

local function blend(behavior, rate)
    native.blend:call(nil, behavior.character:call(api.component), rate, native.hashKey)
end

local function heading(action, direction, axis, group)
    local supporter = action:call(api.support)
    local yaw = supporter:call(api.yaw, core.nullable_vec3(direction), core.nullable_vec3(axis), 0, -1)
    local side = yaw <= 0 and 1 or 0
    group:call(api.force, side)
    return side, yaw
end

-- 0x60d0ec0 and 0x60d1110. The second blend faces back toward the takeoff point.
local function launchBlend(behavior, state, group)
    local holder = behavior.holder
    local arg = holder:call(api.em):get_field("ActionArgument")
    local first = destination(arg:get_field("Destination"))
    local origin = holder:call(api.contextPos)
    local vector, angle

    if core.same(group, state.refs.new0) then
        if not first then
            return
        end

        vector, angle = subtract(first, origin), 180
    else
        assert(core.same(group, state.refs.new1))
        group:call(api.group, state.actor._DirLR == 1 and 0x329553eca16d7 or 0x320fdd0f677e1)
        local second = destination(arg:get_field("SecondDestination"))
        if not (first or second) then
            return
        end

        vector, angle = subtract(first and second and first or origin, second or first), 90
    end

    local side, yaw = heading(state.action, horizontal(vector), holder:call(api.axis), group)
    blend(behavior, state.action:call(api.support):call(api.yawRate, yaw, angle, 0, side))

    if angle == 180 then
        state.actor._DirLR = side
    end
end

local function circleHeading(behavior, state, group, circle)
    if state.specialId ~= 177 then
        group:call(api.force, circle.DirLR)
        return
    end

    local arg = behavior.holder:call(api.em):get_field("ActionArgument")
    local target = destination(arg:get_field("Destination"))
    if target then
        local origin = point(circle.Data._Pos)
        local axis = native.normalize:call(nil, subtract(point(circle.Data._AreaCenterPos), origin))
        local direction = native.normalize:call(nil, subtract(target, origin))
        circle.DirLR = heading(state.action, direction, axis, group)
        herd.startSpecialAttackCirclingAttack(behavior.herd, behavior.info)
    end
end

local function curve(state, data)
    local settings = data._RateCurve
    local existing = state.curves[settings]
    if existing then
        return existing
    end

    local result = assert(sdk.create_instance("app.AppAnimationCurve")):add_ref()
    state.curves[settings] = result
    result:call(api.curve)
    result:call(api.minimum_value, settings.MinValue)
    result:call(api.maximum_value, settings.MaxValue)

    for _, bytes in ipairs(settings.Keys) do
        local key = ValueType.new(types.key)
        local raw = bytes:gsub("..", function(pair) return string.char(tonumber(pair, 16)) end)

        for offset = 0, 12, 4 do
            local value = string.unpack("<I4", raw, offset + 1)
            key:write_dword(offset, value)
        end

        result:call(api.append, key)
    end

    result:call(api.loop_start, settings.LoopStartTime)
    result:call(api.loop_end, settings.LoopEndTime)
    result:call(api.loop_count, settings.LoopCount)
    result:call(api.loop_wrap, settings.LoopWrapNo)
    return result
end

local function pitch(v)
    if v.x == 0 and v.y == 0 and v.z == 0 then
        return float(math.pi * 0.5)
    end

    local distance = float(math.sqrt(float(float(v.x * v.x) + float(v.z * v.z))))
    return float(-math.atan(v.y, distance))
end

-- 0x52f9c60 compares the pitch of the horizontal and full target vectors.
local function pitchDifference(v)
    local flat = horizontal(v)
    local full = native.normalize:call(nil, v)

    if flat.x == 0 and flat.z == 0 then
        local angle = pitch(flat)
        return flat.y < full.y and -angle or angle
    end

    return float(pitch(full) - pitch(flat))
end

local function radians(angle)
    return float(float(angle * float(1 / 180)) * float(math.pi))
end

local function circleRate(behavior, state, circle)
    local data = state.specialRow.params[state.branch]
    local holder = behavior.holder
    local source = state.action:call(api.support):call(api.target)
    local target = assert(destination(source), "Missing Araketa circling destination")
    local origin = holder:call(api.contextPos)

    if holder:call(api.em):call(api.role) ~= boss then
        local offset = point(behavior.herd.locale.unique._SpeciesInfo._SpecialAttackCirclingBlendOffset)

        if circle.DirLR == 1 then
            offset.x = -offset.x
        end

        local rotated = behavior.herd.rotate:call(nil, offset, holder:call(api.rotation))
        origin = add(point(circle.Data._Pos), rotated)
    end

    local angle = pitchDifference(subtract(target, origin))
    local low, high = radians(data._MinAngle), radians(data._MaxAngle)
    local clamped = math.abs(math.max(low, math.min(high, angle)))
    local fraction = float((clamped - low) / (high - low))
    local rate = float(1 - math.max(0, math.min(1, fraction)))
    return curve(state, data):call(api.evaluate, rate)
end

local function circleBlend(behavior, state, group)
    assert(behavior.special[state.specialId] == state)

    if core.same(group, state.refs.new2) then
        blend(behavior, state.actor._BlendRate)
        return
    end

    local circle = herd.getSpecialAttackCirclingInfo(behavior.herd, behavior.info)
    if not circle then
        return
    end

    if core.same(group, state.refs.new0) then
        circleHeading(behavior, state, group, circle)
    else
        assert(core.same(group, state.refs.new1))
        local rate = circleRate(behavior, state, circle)
        blend(behavior, rate)
        state.actor._BlendRate = rate
    end
end

local function enterCircle(behavior, _, row, action)
    local actor = selected(behavior, row, action).actor
    actor._AcSpAttack.IsDisableCharaCtrl, actor._AcSpAttack.IsDisableOther = true, true
    actor._PosAdjustState, actor._RotAdjustState = 0, 0
    actor._AfterAdjustMoveVec, actor._AdjustTargetPos = nil, nil
    actor._RotAdjustTimer, actor._RotAdjustLimit = 0, 0
    actor._IsHighestPos, actor._IsCheckExistVoxelUp = false, true
    actor._IsForceEnd, actor._IsPassTarget = false, false
    actor._BlendRate = 0

    if row.id == 177 then
        local circle = herd.getSpecialAttackCirclingInfo(behavior.herd, behavior.info)
        if circle then
            circle.StartAxisZ = root(behavior.character):call(api.forward)
        end
    end
end

local function frame(character)
    return math.floor(character:call(api.component):call(api.layer, 0):call(api.frame))
end

local function seconds(startPos, target, speed)
    return float(float(math.sqrt(native.square:call(nil, subtract(target, startPos)))) / speed)
end

-- 0x5c141c0 probes twice the offset before placing the final point.
local function adjustmentTarget(behavior, target, matrix, z)
    local axis = Vector3f.new(matrix:get_field("m20"), matrix:get_field("m21"), matrix:get_field("m22"))
    local offset = scale(axis, z)
    local probe = raised(add(target, scale(offset, 2)), 2)
    local floor = voxel(behavior, api.down, probe, 12)
    if not floor then
        return target
    end

    local candidate = add(target, offset)
    candidate.y = floor.y
    candidate.y = ground(candidate, 4) or floor.y
    return candidate
end

local function beginAdjust(behavior, state, destinationPos, move, turn, simultaneous)
    local actor = state.actor
    local data = state.specialRow.params[state.branch]
    local transform = root(behavior.character)
    local direction = ValueType.new(types.matrix)
    state.action:call(api.support):call(api.direction, direction)

    local target = destinationPos

    if move then
        target = adjustmentTarget(behavior, destinationPos, direction, data._PosAdjusOffsetZ)
        local delta = subtract(target, transform:call(api.pos))
        local duration = float(float(math.sqrt(native.square:call(nil, delta))) / data._PosAdjustSpeed)
        actor._PosAdjust:call(api.begin, delta, optional(types.single, duration))
        actor._PosAdjustState = 1
    end

    if turn then
        local limit = seconds(transform:call(api.pos), target, data._PosAdjustSpeed)

        if not simultaneous and actor._RotAdjustState == 0 then
            local delay = float(data._PosAdjustStartFrame - data._RotAdjustStartFrame)
            if delay > 0 then
                limit = float(limit + delay / native.fps:call(nil))
            end
        end

        actor._RotAdjustTimer = 0
        actor._RotAdjustLimit = float(limit * float(0.8))
        actor._RotAdjustState = 1
    end

    actor._AdjustTargetPos = destinationPos
end

local function checkHeight(behavior, state, target, data)
    if state.actor._PosAdjustState ~= 0 or not target then
        return
    end

    local position = root(behavior.character):call(api.pos)
    if position.y - target.y <= data._PosAdjustStartHeightDiff then
        local delta = subtract(target, position)
        local distance = float(float(delta.x * delta.x) + float(delta.z * delta.z))
        if distance <= data._PosAdjustStartDistance * data._PosAdjustStartDistance then
            beginAdjust(behavior, state, target, true, true, true)
        end
    end
end

local function rotate(behavior, actor, transform)
    behavior.character:call(api.root, noTurn)
    local elapsed = float(transform:call(api.delta) * float(1 / 60))
    local timer = float(actor._RotAdjustTimer + elapsed)
    local limit = actor._RotAdjustLimit
    actor._RotAdjustTimer = timer
    local axis = horizontal(transform:call(api.forward))
    local direction = horizontal(subtract(actor._AdjustTargetPos, transform:call(api.pos)))
    local dot = math.max(-1, math.min(1, native.dot:call(nil, axis, direction)))
    local angle = float(math.acos(dot))
    if angle ~= 0 then
        if float(direction.x * axis.z) < float(direction.z * axis.x) then
            angle = -angle
        end

        local epsilon = 1.1920928955078125e-7
        local rate = timer <= epsilon and 0 or limit <= epsilon and 1 or float(timer / limit)
        transform:call(api.rotate, Vector3f.new(0, 1, 0), float(angle * math.max(0, math.min(1, rate))))
    end

    if timer >= limit then
        actor._RotAdjustState = 2
    end
end

-- 0xcbf4c0 follows a moving destination until it passes behind the actor.
local function updateAdjust(behavior, state, phase, target, data)
    local actor = state.actor
    if actor._IsPassTarget then
        return
    end

    local character = behavior.character
    local transform = root(character)

    if actor._AdjustTargetPos then
        local direction = horizontal(subtract(actor._AdjustTargetPos, transform:call(api.pos)))
        if native.dot:call(nil, transform:call(api.forward), direction) <= -0.5 then
            actor._IsPassTarget = true
            return
        end
    end

    local previous = transform:call(api.pos)

    if target then
        if actor._RotAdjustState == 0 and (frame(character) >= data._RotAdjustStartFrame or phase == loop) then
            beginAdjust(behavior, state, target, false, true, false)
        end

        if actor._PosAdjustState == 0 and (frame(character) >= data._PosAdjustStartFrame or phase == loop) then
            beginAdjust(behavior, state, target, true, false, false)
        end

        local current = actor._AdjustTargetPos
        if current and native.square:call(nil, subtract(target, current)) >= float(0.001) then
            beginAdjust(behavior, state, target, actor._PosAdjustState ~= 0, actor._RotAdjustState ~= 0, false)
        end
    end

    if actor._RotAdjustState == 1 and actor._AdjustTargetPos then
        rotate(behavior, actor, transform)
    end

    if actor._PosAdjustState == 1 and actor._PosAdjust:call(api.begun) then
        local complete = actor._PosAdjust:call(api.adjust)
        character:call(api.root, noMove)

        if complete then
            actor._PosAdjustState = 2
        else
            local delta = subtract(transform:call(api.pos), previous)
            if delta.y >= 0 or float(math.sqrt(native.square:call(nil, delta))) < 1 then
                actor._AfterAdjustMoveVec = Vector3f.new(delta.x, -1, delta.z)
            end
        end
    elseif actor._PosAdjustState == 2 and actor._AfterAdjustMoveVec then
        transform:call(api.move, add(transform:call(api.pos), actor._AfterAdjustMoveVec))
        character:call(api.root, noMove)
    end
end

local function checkCeiling(behavior, actor, last)
    if not actor._IsCheckExistVoxelUp then
        return false
    end

    local transform = root(behavior.character)
    local cell = voxel(behavior, api.up, transform:call(api.pos), 20)
    if not cell then
        return false
    end

    local pos = transform:call(api.pos)
    local y = ground(Vector3f.new(pos.x, cell.y, pos.z), 0)
    if not y then
        return false
    end

    transform:call(api.move, Vector3f.new(pos.x, y, pos.z))

    if last then
        actor._IsCheckExistVoxelUp = false
    end

    behavior.character:call(api.root, noHeight)
    return true
end

local function checkWall(behavior, group)
    local control = behavior.character:call(api.control)
    if control:call(api.wall) then
        assert(control:call(api.walls) > 0, "Missing Araketa contact point")
        local contact = control:call(api.point, 0):get_field("Position")
        local vector = subtract(contact, root(behavior.character):call(api.pos))
        if native.dot:call(nil, behavior.holder:call(api.axis), native.normalize:call(nil, vector)) >= 0 then
            return
        end
    end

    group:call(api.on, gravity)
end

local function checkFloor(behavior, setting)
    if setting.IsDisableCharaCtrl then
        local probe = raised(behavior.holder:call(api.contextPos), 10)
        if voxel(behavior, api.down, probe, 50) then
            setting.IsDisableCharaCtrl = false
        end
    end
end

local function updateCircle(behavior, _, row, action)
    local state = selected(behavior, row, action)
    local phase = state.fall:call(api.state)
    local actor = state.actor
    local setting = actor._AcSpAttack
    local em = behavior.holder:call(api.em)
    local group = em:call(api.flags)

    if phase == setup or phase == start then
        setting.IsDisableCharaCtrl = true
        return
    elseif phase == transition or phase == loop then
        local data = row.params[state.branch]
        if not actor._IsHighestPos and (frame(behavior.character) >= data._HighestPosFrame or phase == loop) then
            actor._IsHighestPos = true
        end

        if actor._IsHighestPos then
            local target = destination(em:get_field("ActionArgument"):get_field("Destination"))
            checkHeight(behavior, state, target, data)
            updateAdjust(behavior, state, phase, target, data)
            checkFloor(behavior, setting)

            if checkCeiling(behavior, actor, false) then
                actor._IsForceEnd, setting.IsDisableCharaCtrl = true, false
            end
        end

        if setting.IsDisableCharaCtrl then
            group:call(api.on, gravity)
        else
            resize(behavior.character, nil, 0, 0)

            if actor._PosAdjustState ~= 2 then
                checkWall(behavior, group)
            end
        end
    elseif phase == finish then
        checkFloor(behavior, setting)

        if checkCeiling(behavior, actor, true) then
            setting.IsDisableCharaCtrl = false
        end

        if not setting.IsDisableCharaCtrl then
            resize(behavior.character, nil, 0, 0)
        end

        setting.IsDisableOther = false
    else
        return
    end

    group:call(api.on, manual)
end

local launch = { method = { "app.EmCommonAction.cTakeOffBase", "doEnter()" }, pre = enterLaunch }
local launchDive = { method = { "app.cCharacterActionBase", "doExit()" }, post = afterDiveLaunch }
local circle = { method = { "app.EmCommonAction.cCommonFallBase", "doEnter()" }, pre = enterCircle }
local dive = { method = { "app.EmCommonAction.cCommonFallBase", "doEnter()" }, pre = enterDive }
local circling = { method = { "app.EmCommonAction.cCommonFallBase", "doUpdate()" }, pre = updateCircle, post = afterUpdate }
local diving = { method = { "app.EmCommonAction.cCommonFallBase", "doUpdate()" }, pre = updateDive, post = afterUpdate }
local exit = { method = { "app.EmCommonAction.cCommonFallBase", "doExit()" }, post = afterExit }
local exitDive = { method = { "app.EmCommonAction.cCommonFallBase", "doExit()" }, post = afterDive }

function special.virtuals(id)
    if id == 175 then
        return {launch}
    elseif id >= 177 and id <= 181 then
        return {circle, circling, exit}
    elseif id == 182 then
        return {launchDive}
    elseif id >= 184 and id <= 188 then
        return {dive, diving, exitDive}
    end

    return {}
end

function special.initialize(behavior, action, row, _, state)
    local id = row.id
    assert(installed and id >= 175 and id <= 188 and state and core.same(state.action, action)
        and state.actor._AcSpAttack, "Missing Araketa special state")
    behavior.special = behavior.special or {}
    assert(not behavior.special[id], "Duplicate Araketa special action")
    behavior.special[id] = state
    state.specialId, state.specialRow = id, row

    if id == 175 then
        state.beforeMotionGroups = {assert(state.refs.new0), assert(state.refs.new1)}
        state.beforeMotion = launchBlend
    elseif id >= 177 and id <= 181 or id >= 184 then
        state.fall = assert(action:call(api.common))
        local key = state.fall:get_address()
        assert(not owners[key], "Araketa fall component is already bound")
        state.fallKey = key
        owners[key] = { state = state, behavior = behavior }

        if id < 184 then
            assert(state.actor._PosAdjust, "Missing Araketa position adjustment")
            state.curves = {}
            state.beforeMotionGroups = {assert(state.refs.new0), assert(state.refs.new1), assert(state.refs.new2)}
            state.beforeMotion = circleBlend
        else
            assert(row.flightJoint == "Spine0", "Invalid Araketa dive joint")
        end
    end

    return true
end

function special.retire(behavior)
    for _, state in pairs(behavior.special or {}) do
        local entry = owners[state.fallKey]
        if entry and entry.behavior == behavior and entry.state == state then
            owners[state.fallKey] = nil
        end

        for _, item in pairs(state.curves or {}) do
            item:release()
        end

        state.beforeMotionGroups, state.beforeMotion = nil, nil
        state.specialId, state.specialRow, state.curves = nil, nil, nil
        state.fallKey, state.fall = nil, nil
    end

    behavior.special = nil
end

function special.prepare()
    if installed then
        return true
    end

    for key in pairs(bindings) do
        if not api[key] then
            return nil, "Missing Araketa special binding " .. key
        end
    end

    if not (boss and manual and gravity and terrain and noTurn and noMove and noHeight
        and setup and start and transition and loop and finish and done) then
        return nil, "Missing Araketa special enum"
    end

    types.int = sdk.find_type_definition("System.Nullable`1<System.Int32>")
    types.single = sdk.find_type_definition("System.Nullable`1<System.Single>")
    types.uint = sdk.find_type_definition("System.Nullable`1<System.UInt32>")
    types.matrix = sdk.find_type_definition("via.mat4")
    types.key = sdk.find_type_definition("via.KeyFrame")
    local cell = sdk.find_type_definition("ace.voxel.cVoxelBufferBase.DATA_INFO")
    if not (cell and cell:get_field("_Pos")) then
        return nil, "Missing Araketa special voxel"
    end

    if not (types.int and types.single and types.uint and types.matrix and types.key and thread.get_hook_storage) then
        return nil, "Missing Araketa special types"
    end

    for _, key in ipairs({ "square", "dot", "normalize", "hash", "blend", "fps", "landed" }) do
        local td = sdk.find_type_definition(bindings[key][1])
        native[key] = td and td:get_method(api[key])
        if not native[key] then
            return nil, "Missing Araketa special method " .. key
        end
    end

    native.hashKey = optional(types.uint, native.hash:call(nil, "Blend"))

    sdk.hook(native.landed, function(args)
        return core.guard("Araketa special landing", landing, args)
    end, landed)

    installed = true
    return true
end

return special
