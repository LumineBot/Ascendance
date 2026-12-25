local core = require("ascendance.core")
local effects = require("ascendance.quest.araketa.enemy.tracks_fx")
local movement = {}

local bindings = {
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    position = { "via.Transform", "get_Position()" },
    move = { "via.Transform", "set_Position(via.vec3)" },
    forward = { "via.Transform", "get_AxisZ()" },
    rotate = { "via.Transform", "rotateAxis(via.vec3, System.Single)" },
    origin = { "app.cGameContextHolder", "get_Pos()" },
    flag = { "app.CharacterBase", "onContinueFlag(app.CharacterDef.CONTINUE_FLAG)" },
    ground = { "app.CharacterBase", "get_GroundInfo()" },
    control = { "app.CharacterBase", "get_CharaCtrl()" },
    enabled = { "via.physics.CollidableBase", "get_Enabled()" },
    floor = { "via.physics.CharacterController", "get_Ground()" },
    ceiling = { "via.physics.CharacterController", "get_Ceiling()" },
    cast = { "app.AppRaycastManager",
        "castRayImmediate(app.RAY_CAST_TYPE, via.vec3, via.vec3, System.Action`1<via.physics.CastRayResult>)" },
    count = { "via.physics.CastRayResult", "get_NumContactPoints()" },
    point = { "via.physics.CastRayResult", "getContactPoint(System.UInt32)" },
    last = { "via.motion.MotionNodeCtrl", "get_EndFrame()" },
    frame = { "via.motion.MotionNodeCtrl", "get_Frame()" },
    motion = { "via.motion.MotionNodeCtrl", "getMotionInfo(via.motion.MotionInfo)" },
    amount = { "via.motion.MotionInfo",
        "getAnimationTransformLocalAmount(System.UInt32, System.Single, System.Single, via.motion.AnimationTransformData)" },
    translation = { "via.motion.AnimationTransformData", "get_Position()" },
    hash = { "via.str", "makeHash(System.String)" },
    equal = { "via.vec3", "op_Equality(via.vec3, via.vec3)" },
    normalize = { "via.vector", "normalize(via.vec3)" },
    square = { "via.vector", "lengthSq(via.vec3)" },
    turn = { "via.vector", "transform(via.vec3, via.Quaternion)" },
    rotation = { "via.quaternion", "makeRotationArc(via.vec3, via.vec3)" },
    inverse = { "via.quaternion", "inverse(via.Quaternion)" },
    yaw = { "via.MathEx", "diffYaw(via.vec3, via.vec3)" },
    ease = { "via.curve", "ease(via.curve.EaseType, System.Single, System.Single, System.Single)" },
}

local API = core.api(bindings)

local flags = {
    XZ = core.enum("app.CharacterDef.CONTINUE_FLAG", "MOTION_ROOT_TRANS_OFF_XZ"),
    XYZ = core.enum("app.CharacterDef.CONTINUE_FLAG", "MOTION_ROOT_TRANS_OFF"),
}

local curves = {
    Linear = core.enum("via.curve.EaseType", "Linear"),
    InOutSine = core.enum("via.curve.EaseType", "InOutSine"),
}

local terrain = core.enum("app.RAY_CAST_TYPE", "TERRAIN_CHARACTER")
local static = {}
local joint
local POSITION = "PosAdjustTargetAbsoluteArrive"
local ROTATION = "RotAdjustTargetAbsoluteArrive"
local HEIGHT = "HeightAdjustAbsoluteArrive"

local function validate(row)
    if row.kind == POSITION then
        assert(flags[row.mode] and curves[row.curve] and not row.changeUnder and not row.cancel and row.min == 0)
        assert(row.limit == "NONE" or row.limit == "NO_MOVE_TARGET_OPPOSITE_DIRECTION")
    elseif row.kind == ROTATION then
        assert(row.base == "OBJECT_AXIS_Z" and row.direction == "RANGE" and row.refreshDirection and not row.refresh)
        assert(row.limit == -1 and row.turn == "NONE" and not row.off and row.curve == "Linear")
    elseif row.kind == HEIGHT then
        assert(row.dest == "TARGET" or row.dest == "TARGET_GROUND" or row.dest == "GROUND")
        assert((row.ray or 0) == 0 and row.min == 0 and (not row.size or row.max == 0 and row.offset == 0))
    end
end

function movement.prepare(data)
    for key in pairs(bindings) do
        assert(API[key], "missing arrival binding " .. key)
    end

    for _, key in ipairs({ "hash", "equal", "normalize", "square", "turn", "rotation", "inverse", "yaw", "ease" }) do
        static[key] = sdk.find_type_definition(bindings[key][1]):get_method(API[key])
    end

    joint = static.hash:call(nil, "root")
    assert(joint and terrain)

    for _, bank in pairs(data.banks) do
        for _, entries in pairs(bank) do
            for _, row in ipairs(entries) do
                validate(row)
            end
        end
    end
end

local function horizontal(v)
    return Vector3f.new(v.x, 0, v.z)
end

local function unit(v)
    return static.normalize:call(nil, v)
end

local function square(v)
    return static.square:call(nil, v)
end

local function arc(v)
    return static.rotation:call(nil, Vector3f.new(0, 0, 1), unit(v))
end

local function turn(v, rotation)
    return static.turn:call(nil, v, rotation)
end

-- Beta 0xb8b090 saves the full vector before the directional limit for the distance test.
local function travel(row, transform, target)
    local direction = row.mode == "XZ" and horizontal(target) or target
    if square(direction) < 1.4210854715202004e-14 then
        direction = transform:call(API.forward) * 0.001
    end

    local raw = target + turn(Vector3f.new(row.x, row.y, row.z), arc(direction))
    local limited, opposite = raw, false

    if row.limit == "NO_MOVE_TARGET_OPPOSITE_DIRECTION" then
        local flat = horizontal(target)
        if square(flat) > 0 then
            local rotation = arc(flat)
            local relative = turn(raw, static.inverse:call(nil, rotation))
            if relative.z < 0 then
                limited = turn(Vector3f.new(relative.x, relative.y, 0), rotation)
            end

            opposite = raw.x * flat.x + raw.z * flat.z < 0
        end
    end

    if row.max > 0 and square(raw) > row.max * row.max then
        return unit(raw) * (opposite and -row.max or row.max)
    end

    return limited
end

local function position(move, actor, root, target, rate, changed)
    local here = root:call(API.position)
    local row = move.row

    if changed then
        move.start = here
        move.travel = travel(row, root, target - here)
    end

    local step = move.start + move.travel * rate - here

    if row.mode == "XZ" then
        step = horizontal(step)
    end

    actor:call(API.flag, flags[row.mode])
    root:call(API.move, here + step)
end

-- Beta 0xca9c7b uses the context position and the current transform axis.
local function rotation(move, actor, root, target, rate)
    local from = unit(horizontal(root:call(API.forward)))
    local to = unit(horizontal(target - move.owner.holder:call(API.origin)))
    local delta = static.yaw:call(nil, from, to)
    if delta ~= 0 then
        root:call(API.rotate, Vector3f.new(0, 1, 0), delta * rate)
    end
end

local function ground(actor, root, row, state)
    if row.dest == "TARGET" then
        return effects.destination(state)
    end

    local origin, fallback
    local up = Vector3f.new(0, 1, 0)

    if row.dest == "GROUND" then
        local info = actor:call(API.ground)
        if info:get_field("Contact") then
            return info:get_field("Pos")
        end

        origin = root:call(API.position)
    else
        fallback = effects.destination(state)
        if not fallback then
            return
        end

        origin = fallback + up * 2
    end

    local voxel = effects.voxel(origin, 100)
    if not voxel then
        return
    end

    local manager = sdk.get_managed_singleton("app.AppRaycastManager")
    local ray = manager:call(API.cast, terrain, voxel + up, voxel - up, nil)
    if ray and ray:call(API.count) > 0 then
        return ray:call(API.point, 0):get_field("Position")
    end

    return fallback
end

local function height_target(state, actor, root, row)
    local point = ground(actor, root, row, state)
    if point then
        return Vector3f.new(point.x, point.y + row.offset, point.z)
    end
end

local function translation(move, frame)
    local data = sdk.create_instance("via.motion.AnimationTransformData")
    if move.motion:call(API.amount, joint, move.row.start, frame, data) then
        return data:call(API.translation).y
    end
end

-- 0xc5b1c0 accounts for the clip's own root motion before applying the height correction.
local function height(move, actor, root, target, rate, changed, frame)
    local row = move.row

    if changed then
        local distance = target.y - move.start

        if row.max > 0 then
            distance = math.min(row.max, math.max(-row.max, distance))
        end

        local total = translation(move, move.last)
        move.travel = total and distance - total or 0
    end

    local here = root:call(API.position)
    local step = move.travel * rate - move.current
    local y = here.y + step
    move.current = move.current + step

    if frame > row.start then
        local delta = translation(move, frame)
        if delta then
            y = y + (delta + move.current - (y - move.start))
        end
    end

    move.height = move.start > target.y and math.max(target.y, y) or math.min(target.y, y)
    root:call(API.move, Vector3f.new(here.x, move.height, here.z))
end

local function transform(actor)
    return actor:call(API.object):call(API.transform)
end

local function resolve(state, actor, root, row)
    if row.kind == HEIGHT then
        return height_target(state, actor, root, row)
    end

    return effects.destination(state)
end

local function step(state, move, actor, node, final)
    local row = move.row
    local frame = node:call(API.frame)
    local rate = final and 1 or math.min(1, (frame - row.start) / (row.stop - row.start + 1))

    if row.curve and not final then
        rate = static.ease:call(nil, curves[row.curve], 0, 1, rate)
    end

    local root = transform(actor)
    local target = move.target

    if row.refresh and not final then
        target = resolve(state, actor, root, row)
        if not target then
            move.done = true
            return
        end
    end

    local changed = not move.previous or not static.equal:call(nil, move.previous, target)
    move.calculate(move, actor, root, target, rate, changed, frame)
    move.previous, move.target = target, target
    move.done = rate >= 1
end

local handlers = {
    [POSITION] = position,
    [ROTATION] = rotation,
    [HEIGHT] = height,
}

function movement.enter(state, actor, node, row, frame)
    local calculate = handlers[row.kind]
    if not calculate then
        return
    end

    local root = transform(actor)
    local target = resolve(state, actor, root, row)
    if not target then
        return
    end

    local move = { owner = state.owner, row = row, calculate = calculate, target = target }

    if row.kind == HEIGHT then
        local info = sdk.create_instance("via.motion.MotionInfo")
        assert(node:call(API.motion, info), "Araketa height clip unavailable")
        move.start = root:call(API.position).y
        move.last = math.min(node:call(API.last), row.stop + 1)
        move.current = 0
        move.motion = info:add_ref()
    end

    state.moves[#state.moves + 1] = move

    if frame > row.start then
        step(state, move, actor, node, false)
    end
end

local function discard(move)
    if move.motion then
        move.motion:release()
        move.motion = nil
    end
end

function movement.exit(state, actor, node, row)
    for i, move in ipairs(state.moves) do
        if move.row == row then
            if not move.done then
                step(state, move, actor, node, true)
            end

            discard(move)
            table.remove(state.moves, i)
            return
        end
    end
end

function movement.clear(state)
    for _, move in ipairs(state.moves) do
        discard(move)
    end

    state.moves = {}
end

function movement.update(state, actor, node)
    for _, move in ipairs(state.moves) do
        if not move.done then
            step(state, move, actor, node, false)
        end
    end
end

function movement.late(state, actor)
    for _, move in ipairs(state.moves) do
        if move.height and not move.done then
            local ctrl = actor:call(API.control)
            local contact = move.start > move.target.y and API.floor or API.ceiling
            if not ctrl:call(API.enabled) or not ctrl:call(contact) then
                local root = transform(actor)
                local pos = root:call(API.position)
                root:call(API.move, Vector3f.new(pos.x, move.height, pos.z))
            end
        end
    end
end

return movement
