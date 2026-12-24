local core = require("ascendance.core")
local data = require("ascendance.data.seikret").air
local wind = require("ascendance.seikret_wind")
local terrain = {}

local API = core.api {
    controller = { "app.mcPorterCommunicator", "get_MasterController()" },
    mode = { "app.cMasterPorterControllerEntity", "getMoveMode()" },
    frames = { "app.cCharacterActionBase", "get_CharaDeltaTime()" },
    seconds = { "app.cCharacterActionBase", "get_CharaElapsedSecond()" },
    basic = { "app.PorterCharacter", "get_BasicMotionSeq()" },
    request = { "app.PorterCharacter", "requestAction(ace.ACTION_ID, System.Boolean)" },
    ground = { "app.CharacterBase", "get_GroundInfo()" },
    distance = { "app.CharacterBase", "get_GroundDetectDist()" },
    offset = { "app.CharacterBase", "get_GroundDetectPositionOffset()" },
    limit = { "app.CharacterBase", "get_GroundSlopeLimit()" },
    cast = { "app.CharacterBase",
        "castRayGround(via.vec3, System.Single, System.Nullable`1<System.Single>, System.Nullable`1<app.RAY_CAST_TYPE>)" },
    copy = { "app.cGroundInfo", "copy(via.physics.CastRayResult)" },
    material = { "app.cGroundInfo", "get_MatInfo()" },
    up = { "via.Transform", "get_AxisY()" },
    voxels = { "app.VoxelManager2", "get_VoxelDataManager()" },
    count = { "System.Collections.Generic.List`1<ace.voxel.cVoxelBufferBase.DATA_INFO>", "get_Count()" },
    item = { "System.Collections.Generic.List`1<ace.voxel.cVoxelBufferBase.DATA_INFO>", "get_Item(System.Int32)" },
    ray = { "ace.voxel.VoxelDataManagerCore`3<app.user_data.AppVoxelData,app.user_data.AppVoxelData.VOXEL_DATA,app.VOXEL_DATA_RW>",
        "getDataInfoListRayY(System.Collections.Generic.List`1<ace.voxel.cVoxelBufferBase.DATA_INFO>, via.vec3, System.Int32, System.Func`2<ace.voxel.cVoxelBufferBase.DATA_INFO,System.Boolean>)" },
    surface = { "app.VoxelDataManager", "isAIMapNPC(ace.voxel.cVoxelBufferBase.DATA_INFO)" },
    set_rate = { "app.PorterCharacter", "set_ActionRootTransRate(via.vec3)" },
    rate = { "app.PorterCharacter", "get_ActionRootTransRate()" },
}

local AUTO = core.enum("app.PorterDef.MOVE_MODE", "AUTO")
local ST103 = core.enum("app.FieldDef.STAGE", "ST103")
local height = sdk.find_type_definition("System.Nullable`1<System.Single>")
local ray_type = sdk.find_type_definition("System.Nullable`1<app.RAY_CAST_TYPE>")

local function inside(p, boxes)
    for _, b in ipairs(boxes) do
        local x, y, z = p.x - b[10], p.y - b[11], p.z - b[12]
        if math.abs(x * b[1] + y * b[2] + z * b[3]) <= b[13]
            and math.abs(x * b[4] + y * b[5] + z * b[6]) <= b[14]
            and math.abs(x * b[7] + y * b[8] + z * b[9]) <= b[15] then
            return true
        end
    end

    return false
end

local function clear_below(voxels, refs, pos, length)
    -- Both arguments are by reference. Bit 63 makes the array own the output list (0x7dfacb4).
    local slot = refs:get_address() + 0x20
    local output = sdk.to_ptr(slot | (1 << 63))
    local predicate = sdk.to_ptr(slot + 8)
    if not voxels:call(API.ray, output, pos, math.floor(length), predicate) then
        return true
    end

    local list = refs:get_element(0)

    for i = 0, list:call(API.count) - 1 do
        if voxels:call(API.surface, list:call(API.item, i)) then
            return false
        end
    end

    return true
end

local function walkable(porter, info)
    local n = info:get_field("Normal")
    if math.deg(math.atan(math.sqrt(n.x * n.x + n.z * n.z), n.y)) > porter:call(API.limit) then
        return false
    end

    return not info:get_field("Contact") or info:call(API.material):get_field("Attribute1") & (1 << 7) == 0
end

-- cMasterPorterControllerEntity.checkGroundRayLengthForAutoGlide (0x5bcfef0).
local function drop(porter, pos, length)
    local ground = porter:call(API.ground)
    if ground:get_field("Contact") then
        return not walkable(porter, ground) or math.abs(pos.y - ground:get_field("Pos").y) >= length
    end

    if porter:call(API.distance) > length then
        return true
    end

    local up = porter:call(core.API.character_object):call(core.API.object_transform):call(API.up)
    local from = pos + up * porter:call(API.offset).y
    local hit = porter:call(API.cast, from, length, ValueType.new(height), ValueType.new(ray_type))
    if not hit then
        return true
    end

    local result = sdk.create_instance("app.cGroundInfo", true):add_ref()
    result:call(API.copy, hit)
    local clear = not walkable(porter, result)
    result:release()
    return clear
end

local function auto(s, pos, sky)
    local controller = s.comm:call(API.controller)
    if not controller or controller:call(API.mode) == AUTO then
        return false
    end

    local fields = sdk.get_managed_singleton("app.MasterFieldManager")
    local stage = fields and fields:call(core.API.stage)
    if not stage then
        return false
    end

    local boxes = sky and data.auto.exclude[106] or stage == ST103 and data.auto.exclude[103]
    if boxes and inside(pos, boxes) then
        return false
    end

    local manager = sdk.get_managed_singleton("app.VoxelManager2")
    local voxels = manager and manager:call(API.voxels)
    if not voxels then
        return false
    end

    local length = sky and data.auto.st106 or data.auto.length
    local refs = core.new_array("System.Object", 2):add_ref()
    local clear = core.guard("Seikret terrain", clear_below, voxels, refs, pos, length)
    refs:release()
    return clear and drop(s.porter, pos, length)
end

local function fall_rate(s, action, pos)
    local fall = s.fall
    local layer = fall.layer
    local start = data.fall.start[layer:call(core.API.layer_bank)]
    local frame = start and start[layer:call(core.API.layer_motion)]
    local dt = action:call(API.seconds)

    if frame and layer:call(core.API.layer_frame) >= frame and inside(pos, data.fall.boxes) then
        fall.time = math.min(1, fall.time + dt / data.fall.rise)
        fall.rate = fall.time
    elseif fall.rate > 0 then
        fall.time = 0
        fall.rate = math.max(0, fall.rate - dt / data.fall.decay)
    else
        return
    end

    fall.normal = fall.normal or s.porter:call(API.rate)
    local xz = 1 + (data.fall.xz - 1) * fall.rate
    s.porter:call(API.set_rate, Vector3f.new(xz, 1 + (data.fall.y - 1) * fall.rate, xz))
end

function terrain.clear(s)
    if s.fall and s.fall.normal then
        s.porter:call(API.set_rate, s.fall.normal)
    end

    s.fall = nil
end

function terrain.enter(s, p, action)
    terrain.clear(s)
    local category, idx = core.live_action(s.porter)
    if category ~= 0 or not data.auto.frame[idx] and idx ~= 33 and idx ~= 40 then
        return
    end

    local fall = { index = idx, action = action, frame = 0, time = 0, rate = 0, sky = wind.active() }
    if fall.sky and idx ~= 18 then
        fall.layer = s.porter:call(core.API.motion_component):call(core.API.layer, 0)
    end

    s.fall = fall
end

function terrain.update(s, p, action)
    if not s.fall or not core.same(s.fall.action, action) then
        terrain.enter(s, p, action)
    end

    local fall = s.fall
    if not fall then
        return
    end

    local pos = fall.sky and core.position(s.porter)

    if fall.layer then
        fall_rate(s, action, pos)
    end

    if fall.sky and fall.index ~= 33 and wind.fall(s, pos) then
        return
    end

    local frame = data.auto.frame[fall.index]
    if not frame or fall.done then
        return
    end

    fall.frame = fall.frame + action:call(API.frames)
    if fall.frame >= frame then
        fall.done = true

        if core.cfg.terrain_auto_glide == 0 and not s.porter:call(API.basic):get_field("_RequestGlideActionDisable")
            and auto(s, pos or core.position(s.porter), fall.sky) then
            s.porter:call(API.request, core.action_id(0, 38), true)
        end
    end
end

return terrain
