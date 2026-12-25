local core = require("ascendance.core")
local kit = require("ascendance.kit")
local param = require("ascendance.data.wp10").param
local aim = {}

local API = core.api {
    attached = { "app.Wp10Insect", "get_IsArmConst()" },
    muzzle = { "app.cHunterWp10Handling", "getInsectShootStartPos(System.Nullable`1<via.vec3>)" },
    sight = { "app.HunterCharacter", "get_SightController()" },
    distance = { "app.cHunterSightController", "get_RayHitDistance()" },
    position = { "app.cHunterSightController", "get_SightPos()" },
    current = { "app.cHunterActionArg", "get_SightPos()" },
    camera = { "app.cHunterActionArg", "get_CameraLookAtDir()" },
    locked = { "app.cHunterActionArg", "get_DisableChange()" },
    controlled = { "app.cHunterContext", "get_IsUserControl()" },
    request = { "app.CameraManager", "get_PlCameraRequest()" },
    limit = { "app.cPlayerCameraGlobalRequest", "requestRotLimitPosition(app.CameraDef.LIMIT_PRIORITY, via.vec3, "
        .. "System.Single, System.Single, System.Single)" },
    turn = { "app.HunterCharacter", "startAngleYRotator(System.Single, System.Single, "
        .. "app.mcAngleYRotator.SET_TYPE, via.curve.EaseType, System.Boolean)" },
    sub = { "app.cHunterContext", "get_SubActionArg()" },
    sub_start = { "app.cHunterSubActionArg", "get_StartSightPos()" },
    sub_camera = { "app.cHunterSubActionArg", "get_StartCameraLookAtDir()" },
    forward = { "via.Transform", "get_AxisZ()" },
    object = { "via.Component", "get_GameObject()" },
    cast = { "app.AppRaycastManager",
        "castRayImmediate(app.RAY_CAST_TYPE, via.vec3, via.vec3, System.Action`1<via.physics.CastRayResult>)" },
    points = { "via.physics.CastRayResult", "get_NumContactPoints()" },
    first = { "via.physics.CastRayResult", "getContactPoint(System.UInt32)" },
}

local terrain = core.enum("app.RAY_CAST_TYPE", "SHELL_TO_TERRAIN")
local priority = core.enum("app.CameraDef.LIMIT_PRIORITY", "PLAYER")

local function value(arg)
    if arg and arg:get_field("_HasValue") then
        return arg:get_field("_Value")
    end
end

-- cBoostInsectAttackPenetrate.doUpdate (0x15ef455) and its Shoot action (0x15a3aae).
function aim.camera(p, state, insect)
    local ctx = p.hunter:call(core.API.hunter_context)

    if state.fresh then
        state.camera_target = nil
        local distance = p.hunter:call(API.sight):call(API.distance)
        if distance <= 0 or distance >= 3 then
            state.camera_target = state.pos or ctx:call(core.API.action_arg):call(API.current)
        end
    end

    if not state.camera_target or not ctx:call(API.controlled) or state.name == "shoot" and not insect:call(API.attached) then
        return
    end

    local manager = sdk.get_managed_singleton("app.CameraManager")
    local request = manager and manager:call(API.request)
    if request then
        local angles = state.move.camera or param.CameraLimit
        request:call(API.limit, priority, state.camera_target, angles[1], angles[2], param.CameraLimit[3])
    end
end

local function start_pos(p, insect, camera)
    if insect:call(API.attached) then
        return p.handling:call(API.muzzle, camera), true
    end

    return core.position(insect:call(API.object)), false
end

local function direction(p, attached, start, target)
    if attached then
        local at = core.position(p.hunter)
        return target - Vector3f.new(at.x, start.y, at.z)
    end

    return target - start
end

local function clip(start, dir, distance, fallback)
    local manager = sdk.get_managed_singleton("app.AppRaycastManager")
    local target = start + dir * distance
    local ray = manager and manager:call(API.cast, terrain, start - dir * 0.5, target, nil)
    if ray and ray:call(API.points) > 0 then
        local hit = ray:call(API.first, 0)
        return hit:get_field("Position") + dir * param.InsectAttackOverMoveDistMax
    end

    return fallback or target
end

-- cBoostInsectAttackPenetrateShoot.calTargePos (0x5fe2cd0).
function aim.drill(p, insect)
    local arg = p.hunter:call(core.API.hunter_context):call(core.API.action_arg)
    -- doBaseActionEnter samples the sight and camera again for Shoot (0x85d960, 0x85da39).
    local look = arg:call(API.camera)
    local angle = kit.angle_to(p, look)
    if angle then
        p.hunter:call(API.turn, angle, 0.2, 0, 8, false)
    end

    local start, attached = start_pos(p, insect, core.nullable_vec3(look))
    local sight = p.hunter:call(API.sight)
    local distance = sight:call(API.distance)
    local target = arg:call(API.current)

    if distance > 0 and distance < 3 then
        target = target + look * 5
    end

    local dir = direction(p, attached, start, target)
    if dir:length() == 0 then
        return start
    end

    local pos = clip(start, dir:normalized(), math.max(dir:length(), param.InsectTornadoAttackDistanceMax))

    if not arg:call(API.locked) then
        kit.mark(p, pos)
    end

    return pos
end

-- cInsectAttack.doEnter (0x5fa2b0c, 0x5fa2d80). Only the terrain ray uses the full boosted distance.
function aim.harvest(p, insect, boosted, previous)
    local arg = p.hunter:call(core.API.hunter_context):call(API.sub)
    local start, attached = start_pos(p, insect, arg:call(API.sub_camera))
    local sight = p.hunter:call(API.sight)
    local distance = sight:call(API.distance)
    local close = attached and distance > 0 and distance < 3

    if not boosted and not close then
        return
    end

    local limit = boosted and param.InsectTornadoAttackDistanceMax or param.InsectAttackDistanceMax
    local target = close and sight:call(API.position) or value(arg:call(API.sub_start))
    local category, index = core.live_action(p.hunter)
    local dir, range

    if category == 1 and (index == 2 or index == 3) or not target then
        dir = p.hunter:call(core.API.character_object):call(core.API.object_transform):call(API.forward)
        range = limit
    else
        dir = direction(p, attached, start, target)
        if dir:length() == 0 then
            return start
        end

        dir = dir:normalized()
        local d = (target - start):length()
        local over = previous and (previous - (start + dir * d)):length() or d
        range = math.min(limit, d + math.min(param.InsectAttackOverMoveDistMax, over * param.InsectAttackOverMoveDistRate))
    end

    local pos = start + dir * range
    return boosted and clip(start, dir, limit, pos) or pos
end

return aim
