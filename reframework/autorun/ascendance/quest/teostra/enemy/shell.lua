local core = require("ascendance.core")
local common = require("ascendance.player.wpcommon.shell")
local shell = {}
local HIT = "app.mcShellColHit"
local active, installed, lifetime, none
local getMotionInfo, symmetryMirror, setFilter, castRay
local makeYZ, matrixRotation, zoneAt, vector

shell.pool = {
    path = "ascendance/teostra/enemy/shellpool.user",
    hash = 739003823,
    min = 20,
    max = 30,
    names = {
        762869544, 3741467838, 3352074004, 1809563094, 3160599288, 1868969698, 4237662742, 666099673,
        4024144997, 4075662607, 3188327917, 737488105, 422311751, 3508893895, 2250066781, 1482695474,
        2477180971, 1949940583, 1577565157, 2828393878, 3614183720, 2725131026, 3676171805, 649516461,
        1451881561, 437432838, 523150305, 133444423, 4071810887, 983849342, 4245345937, 3954436771,
        792013147, 1120938126, 555041318, 213210143, 2916198209, 2247343342, 369072804, 1065306839,
        887531686, 2510925342, 3806397097, 2897215241, 1530286010, 1045797538, 1920137211, 2448060498,
        4196340025, 1675827137, 1183667885, 314879773, 544129460, 3269260050, 2296324292, 4131407934,
        717521431, 2875878217, 250817797, 2483601336, 168756379, 1447232076, 1594840036, 2768183785,
        2240072339, 2234713391, 4178187131, 3341648132,
    },
}

local api = core.api {
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    position = { "via.Transform", "get_Position()" },
    move = { "via.Transform", "set_Position(via.vec3)" },
    rotation = { "via.Transform", "get_Rotation()" },
    rotate = { "via.Transform", "set_Rotation(via.Quaternion)" },
    forward = { "via.Transform", "get_AxisZ()" },
    up = { "via.Transform", "get_AxisY()" },
    matrix = { "via.MathEx", "makeMatrixYZ(via.vec3, via.vec3, via.vec3)" },
    matrixRotation = { "via.MathEx", "getRotation(via.mat4)" },
    motion = { "app.CharacterBase", "get_MotionComponent()" },
    layer = { "via.motion.Motion", "getLayer(System.UInt32)" },
    bank = { "via.motion.TreeLayer", "get_MotionBankID()" },
    id = { "via.motion.TreeLayer", "get_MotionID()" },
    motionInfo = { "ace.MotionUtil", "getMotionInfo(via.motion.Motion, System.UInt32, System.UInt32)" },
    symmetry = { "ace.MotionUtil", "isMirrorMotion(via.motion.MotionInfo)" },
    mirror = { "app.cShellShootingInfo", "set_IsMirror(System.Boolean)" },
    start = { "ace.cShellShootingInfoBase", "get_StartPos()" },
    facing = { "ace.cShellShootingInfoBase", "get_StartRot()" },
    setFacing = { "ace.cShellShootingInfoBase", "set_StartRot(System.Nullable`1<via.Quaternion>)" },
    name = { "ace.ShellBase", "get_NameHash()" },
    owner = { "ace.ShellBase", "get_ShellOwner()" },
    hash = { "ace.cShellSetupArgs", "get_NameHash()" },
    instance = { "ace.mcShellBase", "get_Shell()" },
    hit = { "ace.mcShellColHitBase", "get_IsHitTerrain()" },
    hitPoint = { "ace.mcShellColHitBase", "get_HitTerrainPos()" },
    child = { "app.mcShellCallChildShell", "createCustomChildShell(ace.cShellShootingInfoBase, app.AppShellDef.CUSTOM_INDEX)" },
    kill = { "app.mcShellCallEffect", "killLoopCommonEffect(app.AppShellDef.COMMON_EFFECT_TYPE)" },
    setMask = { "via.physics.FilterInfo", "set_MaskBits(System.UInt32)" },
    setLayer = { "via.physics.FilterInfo", "set_Layer(System.UInt32)" },
    setFilter = { "ace.extension.PhysicsExtensions", "setFilterInfo(via.physics.CastRayQuery, via.physics.FilterInfo)" },
    clear = { "via.physics.CastRayQuery", "clearOptions()" },
    grid = { "app.MasterFieldManager", "isLoadedColGridFromPos(via.vec3)" },
    sort = { "via.physics.CastRayQuery", "enableNearSort()" },
    all = { "via.physics.CastRayQuery", "enableAllHits()" },
    back = { "via.physics.CastRayQuery", "enableBackFacingTriangleHits()" },
    ray = { "via.physics.CastRayQuery", "setRay(via.vec3, via.vec3)" },
    cast = { "via.physics.System", "castRay(via.physics.CastRayQuery)" },
    count = { "via.physics.CastRayResult", "get_NumContactPoints()" },
    contact = { "via.physics.CastRayResult", "getContactPoint(System.UInt32)" },
    hitController = { "app.HitInfo", "get_AttackHit()" },
    hitShape = { "app.HitInfo", "get_AttackCollidable()" },
    contactPos = { "app.HitInfo", "get_Position()" },
    shape = { "via.physics.Collidable", "get_TransformedShape()" },
    user = { "via.physics.Collidable", "get_UserData()" },
    center = { "via.physics.SphereShape", "get_Center()" },
    sphere = { "via.physics.ContinuousSphereShape", "get_Sphere()" },
    zone = { "app.CollisionUtil", "getZoneAreaFieldData(via.vec3)" },
    area = { "app.zone_user_data.ZoneAreaField", "get_AreaID()" },
}

local hooks = {
    argument = { "app.cAppShellShooter",
        "loadArgmentData(ace.user_data.ShellCreatorInfoDataBase.ShellCreatorInfoArgumentBase, app.cShellShootingInfo, ace.user_data.ShellCreatorInfoDataBase.ShellCreatorInfoBase, app.cAppShellShooter.overWriteOffset)" },
    shoot = { "app.cAppShellShooter", "shootShellWithInfo(System.Int32, System.Boolean, app.cAppShellShooter.overWriteOffset)" },
    dust = { "app.EnemyCharacter", "evShell_PostShoot(app.AppShell)" },
    setup = { "ace.ShellBase", "setup(via.GameObject, ace.cShellSetupArgs)" },
    landing = { "app.mcShellCallChildShell", "onSetup()" },
    ground = { "app.mcShellGroundContact", "apply(via.vec3, System.Boolean)" },
    groundRay = { "app.mcShellGroundContact", "castRayToGround(via.vec3, via.vec3, via.physics.CastRayResult)" },
    axis = { "app.mcShellGroundContact", "onSetup()" },
    hit = { "app.HitController", "checkAngleLimit(app.HitInfo)" },
    update = { "ace.cMiniComponentContainer_Shell", "update(System.Single)" },
    finish = { "ace.ShellBase", "onDestroy()" },
}

-- cEm0027_00Extend.onShell_PostShoot 0xd32c74 selects ShellList rows with mask 0xa802001cb3.
local dust = {
    [523150305] = 28,
    [133444423] = 30,
    [4245345937] = 33,
    [3954436771] = 34,
    [1120938126] = 41,
    [2916198209] = 45,
    [2247343342] = 46,
    [369072804] = 47,
    [314879773] = 65,
    [1447232076] = 79,
    [2768183785] = 81,
    [2234713391] = 83,
}

local kinds = {
    [2477180971] = 18,
    [1577565157] = 20,
    [3614183720] = 22,
    [2725131026] = 85,
}

local height = { [4071810887] = true, [983849342] = true, [4245345937] = true, [3954436771] = true }
local ownerAxis = { [555041318] = true, [4178187131] = true }
local occlusion = { [762869544] = true, [3741467838] = true, [792013147] = true }

local checkGrid = {}

for _, hash in ipairs {
    4237662742, 666099673, 4024144997, 4075662607, 3188327917, 737488105, 2477180971, 1451881561,
    1120938126, 2916198209, 2247343342, 369072804, 1065306839, 887531686, 2510925342, 1530286010,
    314879773, 717521431, 2875878217, 250817797, 2483601336, 168756379, 1447232076, 2768183785,
    2240072339, 2234713391, 4178187131, 3341648132, 4131407934,
} do

    checkGrid[hash] = true
end

local function address(object)
    return object and object:get_address()
end

local function current(state)
    return state.behavior.current(state.behavior)
end

local function mirrored(state)
    local motion = state.character:call(api.motion)
    local layer = motion and motion:call(api.layer, 0)
    if not layer then
        return false
    end

    local bank, id = layer:call(api.bank), layer:call(api.id)
    local info = getMotionInfo:call(nil, motion, id & 0xffffffff == 0xffffffff and 0 or bank, id)
    return info ~= nil and symmetryMirror:call(nil, info) == true
end

-- EnemyCharacter.fixShellShootingInfo 0x94691f9 passes a reference to the managed shooting info.
local function fix(behavior, args)
    local state = active
    if not state or state.behavior ~= behavior or current(state) ~= 80 then
        return
    end

    local ref = sdk.to_valuetype(args[4], "System.UInt64")
    local info = ref and sdk.to_managed_object(ref:read_qword(0))
    if info and info:get_type_definition():is_a("app.cShellShootingInfo") then
        info:call(api.mirror, mirrored(state))
    end
end

shell.virtuals = {
    {
        method = { "app.cEnemyExtendBase", "fixShellShootingInfo(System.Int32, app.cShellShootingInfo)" },
        pre = fix,
    },
}

local function unit(v)
    local length = math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z)
    return length < 2 ^ -23 and v or v * (1 / length)
end

local function between(a, b)
    local dot = a.x * b.x + a.y * b.y + a.z * b.z
    if dot < -0.9999 then
        local axis

        if math.abs(a.x) < 0.0001 then
            axis = Vector3f.new(0, a.z, -a.y)
        elseif math.abs(a.y) < 0.0001 then
            axis = Vector3f.new(-a.z, 0, a.x)
        else
            axis = Vector3f.new(a.y, -a.x, 0)
        end

        axis = unit(axis)
        return { x = axis.x, y = axis.y, z = axis.z, w = -4.371138828673793e-8 }
    end

    local s = math.sqrt((dot + 1) * 2)

    return {
        x = (a.y * b.z - a.z * b.y) / s,
        y = (a.z * b.x - a.x * b.z) / s,
        z = (a.x * b.y - a.y * b.x) / s,
        w = s * 0.5,
    }
end

local function facing(info, value)
    local rotation = info:call(api.facing)
    rotation:write_byte(0, 1)

    for i, component in ipairs({ value.x, value.y, value.z, value.w }) do
        rotation:write_dword(0x10 + (i - 1) * 4, string.unpack("<I4", string.pack("<f", component)))
    end

    info:call(api.setFacing, rotation)
end

local function shooter(state, pointer)
    local source = sdk.to_managed_object(pointer)
    return source and source:get_type_definition():is_a("app.cAppShellShooter") and address(source:get_field("_Owner")) == state.owner
end

local function argument(state, args)
    if sdk.to_int64(args[3]) ~= 0 or not shooter(state, args[2]) then
        return
    end

    local row = sdk.to_managed_object(args[5])
    if not row or not row:get_type_definition():is_a("ace.user_data.ShellCreatorInfoDataBase.ShellCreatorInfoBase") then
        return
    end

    local id = row:get_field("_UniqueID")
    local info = sdk.to_managed_object(args[4])

    if id == 57 or id == 58 then
        if mirrored(state) then
            local rot = info:call(api.facing)
            if rot:read_byte(0) ~= 0 then
                local q = { x = rot:read_float(16), y = rot:read_float(20), z = rot:read_float(24), w = rot:read_float(28) }
                -- ReverseShell 0xb1f913 uses the quaternion at 0xf7ab1a0.
                facing(info, core.product({ x = 0, y = 0.8939966559410095, z = 0, w = -0.4480736255645752 }, q))
            end
        end
    elseif id >= 77 and id <= 84 then
        if mirrored(state) then
            local offset = info:get_field("Offset")
            offset.x = -offset.x
            info:set_field("Offset", offset)
        end
    elseif id == 235 or id == 245 or id == 246 then
        local start, seq = info:call(api.start), sdk.to_managed_object(args[6])
        if start:read_byte(0) == 0 or not seq or not seq:get_type_definition():is_a("app.cAppShellShooter.overWriteOffset") then
            return
        end

        local offset = seq:get_field("seqOffset")
        local transform = state.object:call(api.transform)
        local origin = transform:call(api.position)
        local dir = Vector3f.new(start:read_float(16) + offset.x - origin.x, 0, start:read_float(24) + offset.z - origin.z)
        facing(info, core.product(transform:call(api.rotation), between(Vector3f.new(0, 0, 1), unit(dir))))
    elseif id == 247 then
        local axis = state.object:call(api.transform):call(api.forward)
        facing(info, between(Vector3f.new(0, 0, 1), unit(axis)))
    end
end

local function owned(state, object)
    return object and address(object:call(api.owner)) == state.owner and object:call(api.object)
end

local function kill(object)
    local effect = common.component(object, "app.mcShellCallEffect")
    if effect then
        effect:call(api.kill, 1)
    end
end

local function ignition(behavior, object, destroy)
    local state = active
    if not state or state.behavior ~= behavior or not object or state.dust[address(object)] ~= object then
        return false
    end

    local go = owned(state, object)
    if not go then
        return false
    end

    if destroy then
        state.dust[address(object)] = nil
        kill(object)
        common.destroy(object, none)
    else
        local part = common.component(object, "app.mcShellCallChildShell")
        if part then
            part:call(api.child, common.info(core.position(go)), 0)
        end
    end

    return true
end

local function call(behavior, object, destroy)
    local ok, result = pcall(ignition, behavior, object, destroy)
    if not ok then
        return nil, result
    end

    return result
end

function shell.child(behavior, object)
    return call(behavior, object, false)
end

function shell.destroy(behavior, object)
    return call(behavior, object, true)
end

local function postShoot(state, args)
    if sdk.to_int64(args[2]) ~= address(state.character) then
        return
    end

    local object = sdk.to_managed_object(args[3])
    local id = object and dust[object:call(api.name) & 0xffffffff]
    if id and owned(state, object) then
        state.dust[address(object)] = object
        state.behavior.dust(state.behavior, object, id)
    end
end

local function nova(state, args)
    if sdk.to_int64(args[3]) & 0xffffffff == 206 and shooter(state, args[2]) then
        return state
    end
end

local function overrideLife(state, result)
    local object = sdk.to_managed_object(result)
    if owned(state, object) and kinds[object:call(api.name) & 0xffffffff] == 18 then
        common.set_time(object, nil, 1.5)
    end
end

local function setup(state, args)
    if sdk.to_int64(args[3]) ~= state.owner then
        return
    end

    local setting = sdk.to_managed_object(args[4])
    local name = setting and setting:call(api.hash) & 0xffffffff
    if kinds[name] or occlusion[name] then
        return { object = sdk.to_managed_object(args[2]), id = kinds[name] }
    end
end

local function track(item)
    local state, object = active, item.object
    if not owned(state, object) then
        return
    end

    state.objects[address(object)] = item

    if item.id then
        item.manager = address(object:get_field("_MiniCompUpdator"))
        item.action = current(state)
        state.updates[item.manager] = item
    end
end

local function createQuery(mode)
    local filter = sdk.create_instance("via.physics.FilterInfo", true):add_ref()
    local query = sdk.create_instance("via.physics.CastRayQuery", true):add_ref()
    filter:call(api.setMask, mode and 0x400000 or 0)
    filter:call(api.setLayer, 4)
    setFilter:call(nil, query, filter)
    filter:release()

    if mode == "grid" then
        query:call(api.clear)
    elseif mode == "occlusion" then
        query:call(api.back)
    else
        query:call(api.sort)
        query:call(api.all)
    end

    return query
end

local function groundPart(state, args, names)
    local part = sdk.to_managed_object(args[2])
    local object = part and part:call(api.instance)
    if object and names[object:call(api.name) & 0xffffffff] and owned(state, object) then
        return part
    end
end

local function ground(state, args)
    return groundPart(state, args, height)
end

-- castRayToGround 0xc98282 checks the ray origin on every cast for _IsCheckCharaColAlWays.
local function gridQuery(state, args)
    local part = groundPart(state, args, checkGrid)
    if not part then
        return
    end

    local manager = sdk.get_managed_singleton("app.MasterFieldManager")
    local p = args[3]
    local origin = Vector3f.new(sdk.get_native_field(p, vector, "x"), sdk.get_native_field(p, vector, "y"),
        sdk.get_native_field(p, vector, "z"))
    if not manager or manager:call(api.grid, origin) ~= false then
        return
    end

    local query = part:get_field("_RayQuery")
    if query then
        local frame = thread.get_hook_storage()
        frame.temp = createQuery("grid")
        frame.part, frame.query = part, query:add_ref()
        part:set_field("_RayQuery", frame.temp)
    end
end

local function endGridQuery(frame)
    if address(frame.part:get_field("_RayQuery")) == address(frame.temp) then
        frame.part:set_field("_RayQuery", frame.query)
    end
end

local function groundRay(args)
    if active then
        core.guard("Teostra ground ray", gridQuery, active, args)
    end
end

local function endGroundRay(result)
    local frame = thread.get_hook_storage()
    if frame.query then
        core.guard("Teostra ground ray", endGridQuery, frame)
        frame.query:release()
        frame.temp:release()
    end

    return result
end

-- GroundContact.apply 0xc97537 adds _GroundPosHeightOffset along WORLD_Y on these four moving dust shells.
local function lift(part)
    if not part:get_type_definition():is_a("app.mcShellGroundContact") then
        return
    end

    local result = part:get_field("_RayResult")
    if result and result:call(api.count) > 0 then
        local transform = part:call(api.instance):call(api.object):call(api.transform)
        local pos = transform:call(api.position)
        transform:call(api.move, pos + Vector3f.new(0, 1, 0))
    end
end

local function axis(state, args)
    return groundPart(state, args, ownerAxis)
end

local function followOwner(part)
    local object = part:call(api.instance)
    local transform = object:call(api.object):call(api.transform)
    local up = transform:call(api.up)
    local forward = active.object:call(api.transform):call(api.forward)
    local matrix = makeYZ:call(nil, up, forward, Vector3f.new(0, 0, 0))
    transform:call(api.rotate, matrixRotation:call(nil, matrix))
end

-- UnderBreathBurst 0x5f9b8a0. The extra normal samples only run on stage 11.
local function landing(state, args)
    local part = sdk.to_managed_object(args[2])
    local object = part and part:call(api.instance)
    local item = object and state.objects[address(object)]
    if not item then
        return
    end

    if not item.id then
        local hit = common.component(object, HIT)
        item.controller = hit and address(hit:get_field("_HitController"))
        if item.controller then
            state.hits[item.controller] = item
        end

        return
    end

    if item.id ~= 22 and item.id ~= 85 then
        return
    end

    local transform = object:call(api.object):call(api.transform)
    local position = transform:call(api.position)
    local dy = Vector3f.new(0, 5, 0)
    state.query = state.query or createQuery()
    state.query:call(api.ray, position + dy, position - dy)
    local result = castRay:call(nil, state.query)
    if result and result:call(api.count) > 0 then
        local point = result:call(api.contact, 0)
        local normal = point:get_field("Normal")
        local rotation = between(transform:call(api.up), normal)
        local q = core.product(rotation, transform:call(api.rotation))
        local length = math.sqrt(q.x * q.x + q.y * q.y + q.z * q.z + q.w * q.w)
        transform:call(api.rotate, Quaternion.new(q.w / length, q.x / length, q.y / length, q.z / length))
    end
end

-- HitController.checkOcclusion 0x53f45e0 runs after contact adjustment on the three sphere attacks.
local function contact(state, args)
    if not next(state.hits) then
        return
    end

    local hit = sdk.to_managed_object(args[3])
    local controller = hit and hit:call(api.hitController)
    local item = controller and state.hits[address(controller)]
    if item and owned(state, item.object) then
        return hit
    end
end

local function clear(state, from, to)
    state.ray = state.ray or createQuery("occlusion")
    state.ray:call(api.ray, from, to)
    local result = castRay:call(nil, state.ray)
    local delta = from - to
    local distance = math.sqrt(delta.x * delta.x + delta.y * delta.y + delta.z * delta.z)

    for i = 0, result:call(api.count) - 1 do
        if result:call(api.contact, i):get_field("Distance") < distance then
            return false
        end
    end

    return true
end

local function checkContact(hit, result)
    if sdk.to_int64(result) & 1 == 0 then
        return
    end

    local collider = hit:call(api.hitShape)
    local data = collider and collider:call(api.user)
    if not data or not data:get_type_definition():is_a("app.col_user_data.ShapeParamBase") then
        return
    end

    local shape = collider:call(api.shape)
    local origin

    if shape and shape:get_type_definition():is_a("via.physics.ContinuousSphereShape") then
        local sphere = shape:call(api.sphere)
        origin = Vector3f.new(sphere:read_float(0), sphere:read_float(4), sphere:read_float(8))
    elseif shape and shape:get_type_definition():is_a("via.physics.SphereShape") then
        origin = shape:call(api.center)
    else
        return
    end

    local point = hit:call(api.contactPos)
    local targetZone = zoneAt:call(nil, point)
    local sourceZone = zoneAt:call(nil, origin)
    if sourceZone and sourceZone:call(api.area) == (targetZone and targetZone:call(api.area) or -1) then
        return
    end

    if clear(active, point, origin) then
        return
    end

    local delta = origin - point
    local flat = delta.x * delta.x + delta.z * delta.z
    if flat + delta.y * delta.y < 1e-6 then
        return
    end

    local horizontal = flat < 1e-6 and Vector3f.new(0, 0, 1) or unit(Vector3f.new(delta.x, 0, delta.z))
    local offset = core.turned(between(horizontal, unit(delta)), Vector3f.new(0, 1, 0))
    if not clear(active, point, origin + offset) then
        return sdk.to_ptr(0)
    end
end

local function update(state, args)
    local item = state.updates[sdk.to_int64(args[2])]
    if not item or item.cancelled then
        return
    end

    if item.id == 20 then
        return item
    end

    local action = current(state)

    if item.id == 18 then
        if item.action == action then
            return
        end
    elseif action == 99 or action == 100 or action == 101 then
        return
    end

    item.cancelled = true
    common.destroy(item.object, lifetime)
end

local function chase(item)
    local state = active
    if item.fired or state.updates[item.manager] ~= item then
        return
    end

    local hit = common.component(item.object, HIT)
    if not hit or not hit:call(api.hit) then
        return
    end

    local child = common.component(item.object, "app.mcShellCallChildShell")
    if child then
        local action = current(state)
        local index = (action == 100 or action == 101) and 1 or 0
        child:call(api.child, common.info(hit:call(api.hitPoint)), index)
        item.fired = true
    end
end

local function finish(state, args)
    local key = sdk.to_int64(args[2])
    state.dust[key] = nil
    local item = state.objects[key]
    if item then
        if item.manager then
            state.updates[item.manager] = nil
        end

        if item.controller and state.hits[item.controller] == item then
            state.hits[item.controller] = nil
        end

        state.objects[key] = nil

        if item.id == 18 and not item.cancelled then
            kill(item.object)
        end
    end
end

local function hook(method, before, after)
    sdk.hook(method, function(args)
        if active then
            local data = core.guard("Teostra shell", before, active, args)
            if data and after then
                local frame = thread.get_hook_storage()
                frame.state, frame.data = active, data
            end
        end
    end, function(result)

        if active and after then
            local frame = thread.get_hook_storage()
            if frame.state == active then
                return core.guard("Teostra shell", after, frame.data, result) or result
            end
        end

        return result
    end)
end

function shell.install()
    if installed then
        return true
    end

    local methods = {}

    for key, pair in pairs(hooks) do
        local td = sdk.find_type_definition(pair[1])
        methods[key] = td and td:get_method(pair[2])
        if not methods[key] then
            return nil, "Missing Teostra shell callback " .. key
        end
    end

    lifetime = core.enum("ace.ShellDef.ShellDestroyRequestType", "LIFESPAN")
    none = core.enum("ace.ShellDef.ShellDestroyRequestType", "NONE")
    getMotionInfo = sdk.find_type_definition("ace.MotionUtil"):get_method(api.motionInfo)
    symmetryMirror = sdk.find_type_definition("ace.MotionUtil"):get_method(api.symmetry)
    setFilter = sdk.find_type_definition("ace.extension.PhysicsExtensions"):get_method(api.setFilter)
    castRay = sdk.find_type_definition("via.physics.System"):get_method(api.cast)
    makeYZ = sdk.find_type_definition("via.MathEx"):get_method(api.matrix)
    matrixRotation = sdk.find_type_definition("via.MathEx"):get_method(api.matrixRotation)
    zoneAt = sdk.find_type_definition("app.CollisionUtil"):get_method(api.zone)
    vector = sdk.find_type_definition("via.vec3")
    if not (lifetime and none and getMotionInfo and symmetryMirror and setFilter and castRay and makeYZ and matrixRotation and zoneAt and vector) then
        return nil, "Teostra shell bindings unavailable"
    end

    hook(methods.argument, argument)
    hook(methods.shoot, nova, overrideLife)
    hook(methods.dust, postShoot)
    hook(methods.setup, setup, track)
    hook(methods.landing, landing)
    hook(methods.ground, ground, lift)
    sdk.hook(methods.groundRay, groundRay, endGroundRay)
    hook(methods.axis, axis, followOwner)
    hook(methods.hit, contact, checkContact)
    hook(methods.update, update, chase)
    hook(methods.finish, finish)
    installed = true
    return true
end

function shell.bind(behavior, character)
    if not installed or active or not behavior or not behavior.current or not behavior.dust or not character then
        return nil, "Teostra shell owner unavailable"
    end

    local object = character:call(api.object)
    if not object then
        return nil, "Teostra shell owner has no game object"
    end

    active = {
        behavior = behavior,
        character = character,
        object = object,
        owner = address(object),
        dust = {},
        objects = {},
        updates = {},
        hits = {},
    }

    return true
end

function shell.unbind(behavior)
    if not active or active.behavior ~= behavior then
        return false
    end

    active = nil
    return true
end

return shell
