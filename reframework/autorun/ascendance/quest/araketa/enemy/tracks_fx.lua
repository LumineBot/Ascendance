local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local effects = {}

local bindings = {
    controller = { "app.EnemyCharacter", "get_EffectController()" },
    play = { "app.cEffectController", "playEffect(app.EffectID_Common.ID, via.GameObject, app.cEffectOverwriteParams)" },
    finish = { "via.effect.script.CreatedEffectContainer", "finishAll()" },
    finished = { "via.effect.script.CreatedEffectContainer", "get_isFinished()" },
    lock = { "via.effect.script.CreatedEffectContainer", "setExternParameter(System.String, System.Boolean)" },
    players = { "via.effect.script.CreatedEffectContainer", "getEffectPlayerGameObject()" },
    size = { "System.Collections.Generic.List`1<via.GameObject[]>", "get_Count()" },
    item = { "System.Collections.Generic.List`1<via.GameObject[]>", "get_Item(System.Int32)" },
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    position = { "via.Transform", "get_Position()" },
    move = { "via.Transform", "set_Position(via.vec3)" },
    rotate = { "via.Transform", "set_Rotation(via.Quaternion)" },
    joint = { "via.Transform", "getJointByName(System.String)" },
    location = { "via.Joint", "get_Position()" },
    enemy = { "app.cEnemyContextHolder", "get_Em()" },
    target = { "app.cCharacterActionDestination", "get_Position()" },
    voxels = { "app.VoxelManager2", "get_VoxelDataManager()" },
    data = { "ace.voxel.VoxelDataManagerCore`3<app.user_data.AppVoxelData,app.user_data.AppVoxelData.VOXEL_DATA,app.VOXEL_DATA_RW>",
        "getDataInfo(ace.voxel.cVoxelBufferBase.DATA_INFO, via.vec3, System.Func`2<ace.voxel.cVoxelBufferBase.DATA_INFO,System.Boolean>)" },
    ray = { "ace.voxel.VoxelDataManagerCore`3<app.user_data.AppVoxelData,app.user_data.AppVoxelData.VOXEL_DATA,app.VOXEL_DATA_RW>",
        "getDataInfoRayY(ace.voxel.cVoxelBufferBase.DATA_INFO, via.vec3, System.Int32, System.Func`2<ace.voxel.cVoxelBufferBase.DATA_INFO,System.Boolean>)" },
    ground = { "app.CharacterBase",
        "castRayGround(via.vec3, System.Single, System.Nullable`1<System.Single>, System.Nullable`1<app.RAY_CAST_TYPE>)" },
    count = { "via.physics.CastRayResult", "get_NumContactPoints()" },
    point = { "via.physics.CastRayResult", "getContactPoint(System.UInt32)" },
    rotation = { "via.quaternion", "makeRotationArc(via.vec3, via.vec3)" },
    length = { "via.vector", "length(via.vec3)" },
    normalize = { "via.vector", "normalize(via.vec3)" },
}

local API = core.api(bindings)
local phase = core.enum("app.EffectID_Common.ID", "EM_PHASE_PHASE_01")
local terrain = core.enum("app.RAY_CAST_TYPE", "EFFECT_CHARACTER")
local info = sdk.find_type_definition("ace.voxel.cVoxelBufferBase.DATA_INFO")
local slot = sdk.find_type_definition("System.UInt64")
local float = sdk.find_type_definition("System.Nullable`1<System.Single>")
local cast_type = sdk.find_type_definition("System.Nullable`1<app.RAY_CAST_TYPE>")
local rotation, length, normalize

local function method(key)
    return sdk.find_type_definition(bindings[key][1]):get_method(API[key])
end

function effects.prepare()
    for key in pairs(bindings) do
        assert(API[key], "missing Araketa effect binding " .. key)
    end

    assert(phase and terrain and info and slot and float and cast_type and ValueType.new)
    rotation, length, normalize = method("rotation"), method("length"), method("normalize")
end

function effects.play(actor, id, object, overwrite)
    local controller = actor:call(API.controller)
    if controller then
        return controller:call(API.play, id, object, overwrite)
    end
end

function effects.finish(handle)
    if handle then
        handle:call(API.finish)
    end
end

function effects.request(state, actor)
    if not state.shadow then
        local handle = effects.play(actor, phase)
        state.shadow = handle and handle:add_ref()
    end

    return true
end

function effects.stop(state)
    if state.shadow then
        local handle = state.shadow
        state.shadow = nil
        effects.finish(handle)
        handle:release()
    end

    return true
end

local function pointer(buffer)
    local address = buffer:address()
    return type(address) == "number" and sdk.to_ptr(address) or address
end

-- Both DATA_INFO and the callback slot are passed by reference. The base game dereferences the slot at 0x7df95f3.
function effects.voxel(origin, depth)
    local manager = sdk.get_managed_singleton("app.VoxelManager2")
    local voxels = manager:call(API.voxels)
    local result, callback = ValueType.new(info), ValueType.new(slot)
    callback:write_qword(0, 0)
    local hit

    if depth then
        hit = voxels:call(API.ray, pointer(result), origin, depth, pointer(callback))
    else
        hit = voxels:call(API.data, pointer(result), origin, pointer(callback))
    end

    assert(callback:read_qword(0) == 0)

    if hit then
        return result:get_field("_Pos")
    end
end

local function nullable(td, value)
    local arg = ValueType.new(td)
    arg:set_field("_HasValue", true)
    arg:set_field("_Value", value)
    return arg
end

function effects.ground(actor, pos, distance, offset, filter)
    local ray = actor:call(API.ground, pos, distance, nullable(float, offset), nullable(cast_type, filter))
    if ray and ray:call(API.count) > 0 then
        local point = ray:call(API.point, 0)
        return point:get_field("Position"), point:get_field("Normal")
    end
end

function effects.destination(state)
    local em = state.owner.holder:call(API.enemy)
    local dest = em:get_field("ActionArgument"):get_field("Destination"):call(API.target)
    if dest:get_field("_HasValue") then
        return dest:get_field("_Value")
    end
end

local function origin(state, actor, mode)
    local root = actor:call(API.object):call(API.transform)

    if mode == "MESH" then
        local joint = root:call(API.joint, "Hip")
        if joint then
            return joint:call(API.location)
        end
    else
        return effects.destination(state) or root:call(API.position)
    end

    return root:call(API.position)
end

-- Beta 0xd374e0 interpolates from each live effect player on every update.
function effects.update(state, actor, row, rate)
    local handle = state.shadow
    if not handle or handle:call(API.finished) then
        return
    end

    if rate >= 1 then
        handle:call(API.lock, "Lock", true)
    end

    local up = Vector3f.new(0, 1, 0)
    local voxel = effects.voxel(origin(state, actor, row.position) + up, 200)
    if not voxel then
        return
    end

    local pos, normal = effects.ground(actor, voxel, 5, 1, terrain)
    local destination = pos or voxel
    local pose = rotation:call(nil, up, normal or up)
    local players = handle:call(API.players)
    for i = 0, players:call(API.size) - 1 do
        local objects = players:call(API.item, i)
        for j = 0, arrays.length(objects) - 1 do
            local root = arrays.entry(objects, j):call(API.transform)
            local current = root:call(API.position)
            local delta = destination - current
            local step = normalize:call(nil, delta) * length:call(nil, delta) * rate
            root:call(API.move, current + step)
            root:call(API.rotate, pose)
        end
    end
end

return effects
