local core = require("ascendance.core")
local data = require("ascendance.eyrie.data.eyrie")
local refs = require("ascendance.eyrie.refs")
local zones = data.fall
local M = {}

local API = core.api {
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    pos = { "via.Transform", "get_Position()" },
    rot = { "via.Transform", "get_Rotation()" },
    delta = { "via.Component", "get_DeltaTime()" },
    stand = { "app.CharacterBase", "get_StandState()" },
    ground = { "app.CharacterBase", "get_GroundInfo()" },
    landed = { "app.CharacterBase", "get_Landed()" },
    continue_flag = { "app.CharacterBase", "onContinueFlag(app.CharacterDef.CONTINUE_FLAG)" },
    extend = { "app.HunterCharacter", "get_HunterExtend()" },
    late = { "app.HunterCharacter.cHunterExtendPlayer", "lateUpdate()" },
    dismount = { "app.HunterCharacter", "checkAfterWarpNoRide(app.WarpDef.SITUATION_TYPE)" },
    mounted = { "app.HunterCharacter", "get_IsPorterRiding()" },
    comm = { "app.HunterCharacter", "get_PorterComm()" },
    porter = { "app.cPorterManageInfo", "get_Character()" },
    rider = { "app.HunterCharacter", "get_RiderMotionCtrl()" },
    posture = { "app.mcPorterRiderMotionControl", "checkContinueFlag(app.PorterRideDef.POSTURE_STATE)" },
    cast = { "app.AppRaycastManager", "castRayImmediate(app.RAY_CAST_TYPE, via.vec3, via.vec3, System.Action`1<via.physics.CastRayResult>)" },
    count = { "via.physics.CastRayResult", "get_NumContactPoints()" },
    contact = { "via.physics.CastRayResult", "getContactPoint(System.UInt32)" },
    collider = { "via.physics.CastRayResult", "getContactCollidable(System.UInt32)" },
    shape = { "via.physics.Collidable", "get_Shape()" },
    material = { "via.physics.Shape", "getMaterialInfo(via.physics.ShapeKey)" },
    key = { "app.TargetAccessKeyUtil", "makeTargetAccessKey(app.CharacterBase)" },
    new_arg = { "app.WarpLocationOptimizer.cArg", ".ctor()" },
    find_set = { "app.user_data.WarpLocationSetPack", "findSet(app.WarpDef.SITUATION_TYPE)" },
    reserve = { "app.WarpLocationOptimizer.cArg", "reserve(app.WarpDef.CHARACTER_TYPE, via.vec3[])" },
    optimize = { "app.WarpLocationOptimizer", "searchWarpLocation(app.WarpDef.SITUATION_TYPE, app.TARGET_ACCESS_KEY, via.vec3, via.Quaternion, app.WarpLocationOptimizer.cArg)" },
    locations = { "app.WarpLocationOptimizer.cResult", "getLocations(app.WarpDef.CHARACTER_TYPE)" },
    position = { "app.WarpLocationOptimizer.cResult.cLocationData", "get_Position()" },
    close = { "app.GUIManager", "shutdownGUIWithType(app.GUIDefApp.SHUTDOWN_TYPE, ace.GUIDef.SHUTDOWN_MODE)" },
    flag = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    command = { "app.HunterCharacter", "get_RiderCommand()" },
    accel = { "app.mcPorterRideCommand", "disableAccelCommand()" },
    stop = { "app.mcPorterCommunicator", "requestMoveSpeedStop(System.Boolean)" },
    fast = { "app.GameMiniEventManager", "get_FastTravel()" },
    fade_out = { "app.FadeManager", "get_IsFadeOutApp()" },
    visible = { "app.FadeManager", "get_IsVisibleStateApp()" },
    nearest = { "app.GimmickManager", "getNearestRespawnGimmick(System.Nullable`1<via.vec3>, System.Boolean)" },
    respawn = { "app.Gm800", "getRespawnStartPointInfo(app.GimmickDef.RESPAWN_POINT_TYPE)" },
    point = { "app.cCampPointInfo", "get_Position()" },
    direction = { "app.cCampPointInfo", "get_Direction()" },
    fallback = { "app.HunterCharacter", "warp(via.vec3, System.Nullable`1<via.Quaternion>, System.Boolean)" },
}

local HOST = core.enum("app.FieldDef.STAGE", "ST405")
local GROUND = core.enum("app.CharacterDef.STAND_STATE", "GROUND")
local TERRAIN = core.enum("app.RAY_CAST_TYPE", "TERRAIN_PLAYER")
local SLOPE = core.enum("app.CollisionMaterial.ATTR", "Attribute_WallForceSlope")
local PLAYER = core.enum("app.WarpDef.CHARACTER_TYPE", "PLAYER")
local PLAYER_1 = core.enum("app.GimmickDef.RESPAWN_POINT_TYPE", "PLAYER_1")
local ZERO_GRAVITY = core.enum("app.CharacterDef.CONTINUE_FLAG", "ZERO_GRAVITY")
local SOLO = core.enum("app.WarpDef.SITUATION_TYPE", "PLAYER_ONLY")
local PARTY = core.enum("app.WarpDef.SITUATION_TYPE", "DEFAULT")
local CLOSE = core.enum("app.GUIDefApp.SHUTDOWN_TYPE", "SCENE_JUMP_AND_FAST_TRAVEL")
local NORMAL = core.enum("ace.GUIDef.SHUTDOWN_MODE", "NORMAL")
local NO_MAP = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_MAP_OPEN_GUI")

local UNSTABLE = {
    core.enum("app.PorterRideDef.POSTURE_STATE", "ON_THE_WALL"),
    core.enum("app.PorterRideDef.POSTURE_STATE", "IN_THE_AIR"),
    core.enum("app.PorterRideDef.POSTURE_STATE", "LINKED_JUMP"),
}

local owner, last, rotation, rescue, recovery_set

local function inside(p, box)
    local x, y, z = p.x - box.center[1], p.y - box.center[2], p.z - box.center[3]

    for i, axis in ipairs(box.axes) do
        if math.abs(x * axis[1] + y * axis[2] + z * axis[3]) > box.half[i] then
            return false
        end
    end

    return true
end

local function in_area(p, area)
    if p.y < area.bottom or p.y > area.top then
        return false
    end

    local prev = area.corners[#area.corners]

    for _, point in ipairs(area.corners) do
        if (point[1] - prev[1]) * (p.z - prev[2]) < (point[2] - prev[2]) * (p.x - prev[1]) then
            return false
        end

        prev = point
    end

    return true
end

local function fallen(p)
    for _, box in ipairs(zones.boxes) do
        if inside(p, box) then
            return true
        end
    end

    for _, area in ipairs(zones.areas) do
        if in_area(p, area) then
            return true
        end
    end

    return false
end

local function porter(hunter)
    local comm = hunter:call(API.comm)
    local info = comm and comm:get_field("_ManageInfo")
    return info and info:call(API.porter)
end

local function stable(hunter)
    if hunter:call(API.stand) ~= GROUND then
        return false
    end

    local ground = hunter:call(API.ground)
    if not ground or not ground:get_field("Contact") then
        return false
    end

    if hunter:call(API.mounted) then
        local rider = hunter:call(API.rider)
        if not rider or not porter(hunter) then
            return false
        end

        for _, posture in ipairs(UNSTABLE) do
            if rider:call(API.posture, posture) then
                return false
            end
        end
    end

    return true
end

-- cPlayerFallRecovery.updateRecoveryCandidatePosition (0xf91fd0).
local function floor(p)
    local rays = sdk.get_managed_singleton("app.AppRaycastManager")
    local hit = rays and rays:call(API.cast, TERRAIN, Vector3f.new(p.x, p.y + 4, p.z), Vector3f.new(p.x, p.y - 8, p.z), nil)
    if not hit or hit:call(API.count) == 0 then
        return
    end

    local point = hit:call(API.contact, 0)
    local obj = hit:call(API.collider, 0)
    local shape = obj and obj:call(API.shape)
    local mat = shape and shape:call(API.material, point:get_field("ShapeKeyB"))
    if mat and mat:get_field("Attribute1") & (1 << SLOPE) == 0 then
        return point:get_field("Position")
    end
end

local function make_set(manager)
    local pack = manager:get_field("_WarpLocationSetPack")
    local player = pack:call(API.find_set, SOLO):get_field("_Elements")
    local party = pack:call(API.find_set, PARTY):get_field("_Elements")
    local rows = refs.array("app.user_data.WarpLocationSetPack.cSet.cElement", #zones.order + 1)
    rows:call("Set", 0, refs.entry(player, 0))

    for i, index in ipairs(zones.order) do
        rows:call("Set", i, refs.entry(party, index))
    end

    local set = sdk.create_instance("app.user_data.WarpLocationSetPack.cSet")
    set:set_field("_SituationType", zones.fixed)
    set:set_field("_Elements", rows)
    return set:add_ref()
end

local function optimize(hunter)
    if not last then
        return
    end

    local manager = sdk.get_managed_singleton("app.WarpLocationOptimizer")
    if not manager then
        return
    end

    recovery_set = recovery_set or make_set(manager)
    local arg = sdk.create_instance("app.WarpLocationOptimizer.cArg")
    arg:call(API.new_arg)
    local positions = refs.array("via.vec3", 1)
    positions[0] = last
    arg:call(API.reserve, PLAYER, positions)
    local key = sdk.find_type_definition("app.TargetAccessKeyUtil"):get_method(API.key):call(nil, hunter)
    local result = manager:call(API.optimize, zones.situation, key, last, rotation, arg)
    local locations = result and result:call(API.locations, PLAYER)
    local first = locations and refs.entry(locations, 0)
    return first and first:call(API.position)
end

local function return_to_camp(hunter)
    last, rotation, rescue = nil, nil, nil
    -- updateFallError passes an empty Nullable<Quaternion> at 0x84d8dc.
    local facing = ValueType.new(sdk.find_type_definition("System.Nullable`1<via.Quaternion>"))
    hunter:call(API.fallback, Vector3f.new(table.unpack(data.spawn)), facing, true)
end

local function stop(hunter)
    local command, comm = hunter:call(API.command), hunter:call(API.comm)
    if command then
        command:call(API.accel)
    end

    if comm then
        comm:call(API.stop, true)
    end
end

local function landed(hunter)
    if hunter:call(API.landed) then
        return true
    end

    local mount = hunter:call(API.mounted) and porter(hunter)
    return mount and mount:call(API.landed)
end

-- updateFallError (0x84ce18) checks the landing during the fast travel fade.
local function follow(extend)
    local hunter = extend:get_field("_Character")
    local events = sdk.get_managed_singleton("app.GameMiniEventManager")
    local fast = events and events:call(API.fast)
    if not hunter or hunter:get_address() ~= owner or not fast then
        return M.reset()
    end

    local state = fast:get_field("_UpdateState")
    if state == 1 or state == 2 then
        local info = fast:get_field("_WarpInfo")
        if not info or info:get_address() ~= rescue.info or fast:get_field("_TargetStage") ~= HOST then
            return M.reset()
        end
    end

    if rescue.info then
        stop(hunter)

        if rescue.warped and not rescue.landed then
            rescue.landed = landed(hunter)
        end
    end
end

-- getCampPointInfo (0xdb6cc6e) is used only if the first warp fails to land.
local function nearest(p)
    local manager = sdk.get_managed_singleton("app.GimmickManager")
    local origin = ValueType.new(sdk.find_type_definition("System.Nullable`1<via.vec3>"))
    origin:set_field("_HasValue", true)
    origin:set_field("_Value", p)
    local gm = manager and manager:call(API.nearest, origin, true)
    if gm and gm:get_type_definition():is_a("app.Gm800") then
        return gm:call(API.respawn, PLAYER_1)
    end
end

local function recover(hunter, fast, warp, failed_at)
    local target, facing

    if failed_at then
        local point = not rescue.camp and core.guard("Eyrie respawn", nearest, failed_at)
        if point then
            target = point:call(API.point)
            -- Rotation from via.vec3.AxisZ (0x84d3cb).
            local dir = point:call(API.direction)
            local scale = math.sqrt(2 * (1 + dir.z))
            facing = dir.z > -0.9999 and Quaternion.new(scale * 0.5, -dir.y / scale, dir.x / scale, 0)
                or Quaternion.new(0, 0, 1, 0)
        end
    else
        target = core.guard("Eyrie recovery position", optimize, hunter)
        facing = rotation
    end

    if not target then
        return return_to_camp(hunter)
    end

    -- Both warps use the default fast travel fade (0x84d021, 0x84d2fb).
    local option = ValueType.new(sdk.find_type_definition("app.HunterDef.WARP_OPTION"))
    option:set_field("_WithCamera", true)

    if not warp(fast, hunter, { stage = HOST, pos = target, rot = facing, situation = zones.situation, option = option }) then
        return M.reset()
    end

    rescue.waiting = nil
    rescue.info = fast:get_field("_WarpInfo"):get_address()
    rescue.warped = false
    rescue.camp = failed_at ~= nil
    last, rotation = nil, nil
    stop(hunter)
end

function M.update(hunter, fast, warp)
    if not hunter or not fast then
        return
    end

    if owner ~= hunter:get_address() then
        M.reset()
        owner = hunter:get_address()
    end

    if rescue and rescue.waiting then
        hunter:call(API.flag, NO_MAP)
        rescue.waiting = rescue.waiting + hunter:call(API.delta)
        if rescue.waiting >= zones.wait_frames then
            return recover(hunter, fast, warp)
        end

        return
    end

    local transform = hunter:call(API.object):call(API.transform)
    local p = transform:call(API.pos)

    if rescue then
        if not rescue.landed and not landed(hunter) then
            if fallen(p) then
                return recover(hunter, fast, warp, p)
            end

            return
        end

        -- updateFallError waits on FadeManager bits 5 and 15 (0x84cdb4).
        local fade = sdk.get_managed_singleton("app.FadeManager")
        if fade and (fade:call(API.fade_out) or fade:call(API.visible)) then
            rescue.landed = true
            return
        end

        rescue = nil
    end

    if fallen(p) then
        local extend = hunter:call(API.extend)
        if not extend then
            return
        end

        -- updateFallError (0x84d19f).
        hunter:call(API.continue_flag, ZERO_GRAVITY)
        local timer = extend:get_field("_SafeFallTimer")
        timer:set_field("_Timer", 0)
        timer:set_field("_IsTimeOut", false)
        extend:set_field("_SafeFallTimer", timer)

        if not core.guard("Eyrie recovery position", optimize, hunter) then
            return return_to_camp(hunter)
        end

        rescue = { extend = extend:get_address(), waiting = 0 }
        local gui = sdk.get_managed_singleton("app.GUIManager")
        if gui then
            gui:call(API.close, CLOSE, NORMAL)
        end
    elseif stable(hunter) then
        local point = floor(p)
        if point and not fallen(point) then
            last, rotation = point, transform:call(API.rot)
        end
    end
end

function M.reset()
    owner, last, rotation, rescue = nil, nil, nil, nil

    if recovery_set then
        recovery_set:release()
        recovery_set = nil
    end
end

-- TryCalculateRecoveryPosition and doWarpOther both look up FALL_OUTSIDE_STAGE.
function M.install()
    sdk.hook(sdk.find_type_definition("app.HunterCharacter.cHunterExtendPlayer"):get_method(API.late), function(args)
        if rescue and sdk.to_int64(args[2]) == rescue.extend then
            core.guard("Eyrie landing", follow, sdk.to_managed_object(args[2]))
        end
    end)

    -- checkAfterWarpNoRide keeps the rider mounted for FALL_OUTSIDE_STAGE (0x5f280d2).
    sdk.hook(sdk.find_type_definition("app.HunterCharacter"):get_method(API.dismount), function(args)
        if rescue and rescue.info and sdk.to_int64(args[2]) == owner and sdk.to_int64(args[3]) & 0xffffffff == zones.situation then
            rescue.warped = true
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    sdk.hook(sdk.find_type_definition("app.user_data.WarpLocationSetPack"):get_method(API.find_set), function(args)
        if recovery_set and sdk.to_int64(args[3]) & 0xffffffff == zones.situation then
            thread.get_hook_storage().fall_set = recovery_set
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(ret)

        local set = thread.get_hook_storage().fall_set
        return set and sdk.to_ptr(set:get_address()) or ret
    end)
end

return M
