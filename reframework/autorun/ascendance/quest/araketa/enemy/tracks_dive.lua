local core = require("ascendance.core")
local dive = {}

local bindings = {
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    position = { "via.Transform", "get_Position()" },
    rotation = { "via.Transform", "get_Rotation()" },
    joint = { "via.Transform", "getJointByName(System.String)" },
    valid = { "via.Joint", "get_Valid()" },
    location = { "via.Joint", "get_Position()" },
    inverse = { "via.quaternion", "inverse(via.Quaternion)" },
    rotate = { "via.vector", "transform(via.vec3, via.Quaternion)" },
    collider = { "app.CharacterBase", "get_CharaCtrl()" },
    offset = { "via.physics.CharacterController", "get_LocalOffsetPosition()" },
}

local API = core.api(bindings)
local inverse, rotate

local function float(value)
    return (string.unpack("<f", string.pack("<f", value)))
end

local function local_position(actor)
    local root = actor:call(API.object):call(API.transform)
    local joint = root:call(API.joint, "Spine0")
    if joint and joint:call(API.valid) then
        local delta = joint:call(API.location) - root:call(API.position)
        return rotate:call(nil, delta, inverse:call(nil, root:call(API.rotation)))
    end

    return actor:call(API.collider):call(API.offset)
end

-- Height from 0x5d430f0. 0x44c575 subtracts the same height offset from the joint.
function dive.shape(actor, fall, radius)
    local setting = fall:get_field("_FallComp")
    if not setting:get_field("_IsEnableCharactrlOffsetChange") then
        return
    end

    local lift = setting:get_field("OverrideFlyCharaCtrlOffset")
    assert(lift:get_field("_HasValue"), "Araketa dive height unavailable")
    lift = lift:get_field("_Value")
    local height = math.min(9, float(2 * radius + math.max(0, float(lift - radius))))
    local point = local_position(actor)
    return height, Vector3f.new(point.x, float(point.y - lift), point.z),
        setting:get_field("<CharaCtrlChangeTime>k__BackingField")
end

function dive.prepare()
    for key in pairs(bindings) do
        assert(API[key], "missing dive binding " .. key)
    end

    assert(sdk.find_type_definition("app.EmCommonActionComponent.acCommonFall"):get_field("_FallComp"))
    assert(sdk.find_type_definition("app.EmCommonActionComponent.acFallSetting"):get_field("OverrideFlyCharaCtrlOffset"))
    inverse = assert(sdk.find_type_definition("via.quaternion"):get_method(API.inverse))
    rotate = assert(sdk.find_type_definition("via.vector"):get_method(API.rotate))
end

return dive
