local core = require("ascendance.core")
local finish = {}
local active, installed

local bindings = {
    enter = { "app.CameraSubAction.cHuntComplete", "enter()" },
    cut = { "app.CameraSubAction.cHuntComplete", "choiceCut(app.cEnemyBrowser, System.Boolean)" },
    update = { "app.CameraSubAction.cHuntComplete", "update()" },
    exit = { "app.CameraSubAction.cHuntComplete", "exit()" },
    enabled = { "app.PlayerCameraController", "<updateInterruptSubAction>g__isEnableSubAction|196_0(System.Int32, System.Boolean)" },
    ref = { "app.cCameraActionBase", "get_Ref()" },
    camera = { "app.cRefByCameraAction", "get_CameraCtrl()" },
    flag = { "app.PlayerCameraController", "onContinueFlag(app.PlayerCameraController.CONTINUE_FLAG)" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    id = { "app.cEnemyContext", "get_EmID()" },
    motion = { "app.CameraManager", "get_Motion()" },
    play = { "app.cCamSys_Motion", "requestPlay(app.ACT_MOTION_CAMERA_PARAM)" },
    playing = { "app.cCamSys_Motion", "get_IsPlaying()" },
    stop = { "app.MotionCameraController", "requestFinish(System.Boolean)" },
    cancel = { "app.cMotionCameraRequestProcessor", "requestCancel()" },
    transform = { "via.GameObject", "get_Transform()" },
    position = { "via.Transform", "get_Position()" },
    rotation = { "via.Transform", "get_Rotation()" },
    scale = { "via.Transform", "get_Scale()" },
    rotate = { "via.vector", "transform(via.vec3, via.Quaternion)" },
    query = { "ace.RaycastManager`1<app.RAY_CAST_TYPE>", "createAppQueryInfo(System.Int32)" },
    cast = { "ace.RaycastManagerBase", "castSphereImmediate(ace.RaycastManagerBase.cQueryInfo, via.vec3, System.Single, System.Action`1<via.physics.ShapeCastResult>)" },
    count = { "via.physics.ShapeCastResult", "get_NumContactPoints()" },
    enabledView = { "ace.VirtualCamera", "get_Active()" },
    enableView = { "ace.VirtualCamera", "set_Active(System.Boolean)" },
    sync = { "app.MotionCameraController", "syncMotionFrame()" },
    layers = { "via.motion.MotionCamera", "get_Layer()" },
    layer = { "via.motion.MotionCamera.WrappedArrayContainer_Layer", "get_Item(System.Int32)" },
    whole = { "via.motion.TreeLayer", "set_ShowIntFrame(System.Boolean)" },
    effects = { "app.MotionCameraEffector", "updateContainerAfter()" },
    collision = { "app.mcCam_ThirdPersonCollision", "updateMain()" },
    include = { "app.MotionCameraController", "makeIncludeJointCameraParam(ace.cCameraParam, via.Joint, ace.cCameraParam)" },
    apply = { "app.MotionCameraController.cCameraArgument", "applyToCameraParam(ace.cCameraParam)" },
    joint = { "via.Joint", "get_LocalPosition()" },
    orientation = { "ace.CameraUtil", "convertRotation_Deg2ToQuat(via.vec2, System.Single)" },
    add = { "via.vec3", "op_Addition(via.vec3, via.vec3)" },
    multiply = { "via.vec3", "op_Multiply(via.vec3, via.vec3)" },
    eye = { "app.MotionCameraController.cCameraArgument", "set_EyePos(via.vec3)" },
}

local api = core.api(bindings)
local terrain = core.enum("app.RAY_CAST_TYPE", "TERRAIN_CAMERA")
local refresh = core.enum("app.PlayerCameraController.CONTINUE_FLAG", "REFRESH")
local direct = core.enum("app.PlayerCameraController.CONTINUE_FLAG", "DISABLE_INTERPOLATION")
local noCollision = core.enum("app.PlayerCameraController.CONTINUE_FLAG", "DISABLE_COLLISION")
local normal = core.enum("ace.ActionDef.ENTER_RESULT", "NORMAL")
local skip = sdk.PreHookResult.SKIP_ORIGINAL
local request, motion, rotate, add, multiply, orientation

local function method(key)
    return sdk.find_type_definition(bindings[key][1]):get_method(api[key])
end

local function changed(ctrl)
    ctrl:call(api.flag, refresh)
    ctrl:call(api.flag, direct)
end

local function clear(t, owner)
    local tr = owner:call(api.transform)
    local pos, rot = tr:call(api.position), tr:call(api.rotation)
    local manager = sdk.get_managed_singleton("app.AppRaycastManager")

    for _, point in ipairs(t.points) do
        local center = add:call(nil, pos, rotate:call(nil, point, rot))
        local query = manager:call(api.query, terrain)
        local hit = manager:call(api.cast, query, center, t.spec.radius, nil)
        if hit:call(api.count) ~= 0 then
            return false
        end
    end

    return true
end

local function play(sys, param, owner, list)
    param:set_field("Owner", owner)
    param:set_field("MotionList", list)
    sys:call(api.play, param)
end

-- choiceMotionCamera, beta 0x5f2614c–0x5f26345.
local function choose(t, action, browser)
    local owner = action:get_field("_TargetObject")
    local holder = browser:get_field("_Context")
    local em = holder and holder:call(api.em)
    if not owner or not em or em:call(api.id) ~= t.ticket.id or not t.spec.owns(holder, owner) then
        return
    end

    if not clear(t, owner) then
        return
    end

    local player = action:call(api.ref):call(api.camera)
    local sys = sdk.get_managed_singleton("app.CameraManager"):call(api.motion)
    local ctrl = sys:get_field("_MotionCamera")
    local fx = sys:get_field("_Effector")
    local clip = ValueType.new(motion)
    clip:set_field("BankID", t.spec.motion >> 16)
    clip:set_field("MotionID", t.spec.motion & 0xffff)
    clip:set_field("RequestAttr", 0)
    local param = ValueType.new(request)
    param:set_field("OwnerJoint", t.spec.joint)
    param:set_field("Motion", clip)
    param:set_field("InFrame", 0)
    param:set_field("OutFrame", -1)
    param:set_field("IsConstObject", true)

    local shot = {
        key = action:get_address(), player = player, owner = owner:get_address(), system = sys,
        ctrl = ctrl, fx = fx, view = ctrl:get_field("_Camera"), list = t.list, effects = {}, eyes = {},
    }

    local ok, why = pcall(play, sys, param, owner, t.list)
    param:set_field("MotionList", nil)
    param:set_field("Owner", nil)
    assert(ok, why)
    t.shot = shot
    return true
end

local function beforeEnter(args)
    local t = active
    if t and not t.shot then
        local call, ctx = thread.get_hook_storage(), sdk.to_int64(args[1])
        call.enter, call.ctx, call.previous = sdk.to_int64(args[2]), ctx, t.entries[ctx]
        t.entries[ctx] = call.enter
    end
end

local function afterEnter(value)
    local shot = active and active.shot
    local call = thread.get_hook_storage()
    if call.ctx then
        active.entries[call.ctx] = call.previous
    end

    if shot and shot.key == call.enter and not shot.entered then
        shot.entered = true
        core.guard("Hunt camera", changed, shot.player)
        return sdk.to_ptr(normal)
    end

    return value
end

local function beforeCut(args)
    local t = active
    if t and not t.shot and t.entries[sdk.to_int64(args[1])] == sdk.to_int64(args[2]) and sdk.to_int64(args[4]) & 0xff ~= 0 then
        if core.guard("Hunt camera", choose, t, sdk.to_managed_object(args[2]), sdk.to_managed_object(args[3])) then
            thread.get_hook_storage().motion = true
            return skip
        end
    end
end

local function afterCut(value)
    return thread.get_hook_storage().motion and sdk.to_ptr(0) or value
end

local function beforeUpdate(args)
    local shot = active and active.shot
    if shot and shot.key == sdk.to_int64(args[2]) then
        local call = thread.get_hook_storage()
        call.shot = shot
        call.visible = shot.view:call(api.enabledView)
    end
end

local function afterUpdate(value)
    local call = thread.get_hook_storage()
    local shot = call.shot
    if shot then
        if call.visible then
            shot.view:call(api.enableView, true)
        end

        shot.player:call(api.flag, noCollision)
    end

    return value
end

-- Keep the original cancel input check, then use the motion player (beta 0x4feeb4).
local function beforeEnabled(args)
    local shot = active and active.shot
    if shot and sdk.to_int64(args[2]) == shot.player:get_address() and sdk.to_int64(args[3]) & 0xffffffff == 6
        and sdk.to_int64(args[4]) & 0xff ~= 0 then
        thread.get_hook_storage().playback = shot.system
        args[4] = sdk.to_ptr(0)
    end
end

local function afterEnabled(value)
    local player = thread.get_hook_storage().playback
    if player and sdk.to_int64(value) & 0xff ~= 0 and not player:call(api.playing) then
        return sdk.to_ptr(0)
    end

    return value
end

local function ownsMotion(shot, param)
    local owner = param and param:get_field("Owner")
    return owner and owner:get_address() == shot.owner and core.same(shot.list, param:get_field("MotionList"))
end

local function matches(shot)
    local request = shot.ctrl:get_field("_Request")
    return request and ownsMotion(shot, request:get_field("_Current"))
end

local function stopShot(t)
    local shot = t.shot
    local manager = sdk.get_managed_singleton("app.CameraManager")
    local system = manager and manager:call(api.motion)
    if core.same(shot.system, system) and core.same(shot.ctrl, system:get_field("_MotionCamera")) then
        local request = shot.ctrl:get_field("_Request")
        local pending = request and request:get_field("_Request")
        local playing = request and ownsMotion(shot, request:get_field("_Current"))
        -- requestPlay queues the next motion until solveRequests (base 0x6e316b5).
        local queued = pending and pending:get_field("_HasValue") and ownsMotion(shot, pending:get_field("_Value"))
        if queued then
            request:call(api.cancel)
        end

        if playing then
            shot.ctrl:call(api.stop, false)
        end

        if (playing or queued) and core.same(shot.player, manager:get_field("_MasterPlCamera")) then
            changed(shot.player)
        end
    end

    t.shot = nil
end

local function beforeExit(args)
    local t = active
    local shot = t and t.shot
    if shot and shot.key == sdk.to_int64(args[2]) then
        stopShot(t)
        return skip
    end
end

-- ForceIntFrame, beta 0x828571.
local function beforeSync(args)
    local shot = active and active.shot
    if shot and shot.ctrl:get_address() == sdk.to_int64(args[2]) and not shot.ctrl:get_field("_IsRequestFrame")
        and matches(shot) then
        thread.get_hook_storage().ctrl = shot.ctrl
    end
end

local function afterSync(value)
    local ctrl = thread.get_hook_storage().ctrl
    if ctrl then
        local raw = ctrl:get_field("_RawMotion")
        local layers = raw:call(api.layers)
        layers:call(api.layer, 0):call(api.whole, true)
    end

    return value
end

-- DisableCollision skips the target request, while the fade still runs (beta 0x2b31f2).
local function beforeEffects(args)
    local shot = active and active.shot
    if shot and shot.fx:get_address() == sdk.to_int64(args[2]) and matches(shot) then
        local collision = shot.fx:get_field("_Collision")
        local key = sdk.to_int64(args[1])
        local call = thread.get_hook_storage()
        call.owner, call.context, call.previous = shot, key, shot.effects[key]

        shot.effects[key] = {
            object = collision:get_address(), target = collision:get_field("_TargetCameraParam"),
            calculate = collision:get_field("_IsNeedCalcParam"),
        }
    end
end

local function afterEffects(value)
    local call = thread.get_hook_storage()
    if call.owner then
        call.owner.effects[call.context] = call.previous
    end

    return value
end

local function beforeCollision(args)
    local shot = active and active.shot
    local request = shot and shot.effects[sdk.to_int64(args[1])]
    if request and request.object == sdk.to_int64(args[2]) then
        local collision = sdk.to_managed_object(args[2])
        collision:set_field("_TargetCameraParam", request.target)
        collision:set_field("_IsNeedCalcParam", request.calculate)
    end
end

-- The camera joint is local. Scale the rotated offset before adding EyePos (beta 0xd1b9a6).
local function beforeJoint(args)
    local shot = active and active.shot
    if not shot or sdk.to_int64(args[2]) ~= shot.ctrl:get_address() or not matches(shot) then
        return
    end

    local owner = shot.ctrl:get_field("_Request"):get_field("_AttachOwner")
    local base = sdk.to_managed_object(args[3])
    local joint = sdk.to_managed_object(args[4])
    local dest = sdk.to_managed_object(args[5])
    if not owner or not base or not joint or not dest then
        return
    end

    local scale = owner:call(api.transform):call(api.scale)
    local rot = orientation:call(nil, base:get_field("RotationDegree"), base:get_field("RollDegree"))
    local offset = rotate:call(nil, joint:call(api.joint), rot)
    local eye = add:call(nil, base:get_field("EyePos"), multiply:call(nil, offset, scale))
    local key = sdk.to_int64(args[1])
    local call = thread.get_hook_storage()
    call.owner, call.context, call.previous = shot, key, shot.eyes[key]
    shot.eyes[key] = { dest = dest:get_address(), eye = eye }
end

local function afterJoint(value)
    local call = thread.get_hook_storage()
    if call.owner then
        call.owner.eyes[call.context] = call.previous
    end

    return value
end

local function beforeApply(args)
    local shot = active and active.shot
    local pending = shot and shot.eyes[sdk.to_int64(args[1])]
    if pending and sdk.to_int64(args[3]) == pending.dest then
        sdk.to_managed_object(args[2]):call(api.eye, pending.eye)
    end
end

local function install()
    if installed then
        return
    end

    for name, pair in pairs(bindings) do
        assert(api[name], pair[2])
    end

    assert(terrain and refresh and direct and noCollision and normal, "Missing hunt camera flags")
    assert(sdk.find_type_definition("app.cEnemyBrowser"):get_field("_Context"))
    local optional = assert(sdk.find_type_definition("System.Nullable`1<app.ACT_MOTION_CAMERA_PARAM>"))
    assert(optional:get_field("_HasValue") and optional:get_field("_Value"))
    request = assert(sdk.find_type_definition("app.ACT_MOTION_CAMERA_PARAM"))
    motion = assert(sdk.find_type_definition("ace.MOTION_CAMERA_REQUEST"))
    rotate, add, multiply, orientation = method("rotate"), method("add"), method("multiply"), method("orientation")

    local function bind(key, before, after)
        sdk.hook(method(key), function(args)
            if active then
                return core.guard("Hunt camera " .. key, before, args)
            end
        end, after and function(value)

            if active then
                return core.guard("Hunt camera " .. key, after, value) or value
            end

            return value
        end or nil)
    end

    bind("enter", beforeEnter, afterEnter)
    bind("cut", beforeCut, afterCut)
    bind("update", beforeUpdate, afterUpdate)
    bind("exit", beforeExit)
    bind("enabled", beforeEnabled, afterEnabled)
    bind("sync", beforeSync, afterSync)
    bind("effects", beforeEffects, afterEffects)
    bind("collision", beforeCollision)
    bind("include", beforeJoint, afterJoint)
    bind("apply", beforeApply)
    installed = true
end

function finish.install()
    local ok, reason = pcall(install)
    if not ok then
        return nil, reason
    end

    return true
end

local function start(ticket, spec)
    install()
    local h, d = spec.height, spec.distance
    assert(type(spec.owns) == "function" and h and d and spec.joint and spec.motion == 0 and spec.radius > 0)
    local list = assert(core.resource("via.motion.MotionCameraListResource", spec.list), spec.list)

    active = {
        ticket = ticket, list = list, spec = spec, entries = {}, points = {
            Vector3f.new(0, h, d), Vector3f.new(0, h, -d), Vector3f.new(d, h, 0), Vector3f.new(-d, h, 0),
        },
    }
end

function finish.prepare(ticket, spec)
    if active or not ticket or ticket.failure or not ticket.offline() then
        return nil, "Hunt camera unavailable"
    end

    local ok, reason = pcall(start, ticket, spec)
    if not ok then
        return nil, reason
    end

    return true
end

function finish.owns(ticket)
    return active and active.ticket == ticket or false
end

function finish.idle(ticket)
    return finish.owns(ticket) and active.shot == nil and not next(active.entries)
end

function finish.unload(ticket)
    if not finish.owns(ticket) or next(active.entries) then
        return false, "Hunt camera in use"
    end

    if active.shot then
        stopShot(active)
    end

    return true
end

function finish.cleanup(ticket)
    if not finish.idle(ticket) then
        return false, "Hunt camera in use"
    end

    active = nil
    return true
end

return finish
