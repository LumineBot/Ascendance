local core = require("ascendance.core")
local dynamic = {}
local installed, blend, blendHash, vectorType, hashType
local motions, actions = {}, {}
local reach = "app.cEmMotionGroupSetID_YawLengthBlend_2Way"
local yaw = "app.cEmMotionGroupSetID_YawBlend_2Way"
local shift = 8.140000343322754

local methods = {
    set = { "app.cEmMotionGroupSetID_2Way", "doSetMotion(app.cCharacterActionSupporter, System.Int32)" },
    id = { "app.cMotionGroupSetID_Single", "get_ID()" },
    setID = { "app.cMotionGroupSetID_Single", "set_ID(System.UInt64)" },
    params = { "app.cEmMotionGroupSetID_YawBlend_2Way", "get_BlendParam()" },
    actor = { "app.cEnemyActionBase", "get_Chara()" },
    supporter = { "app.cEnemyActionBase", "get_Supporter()" },
    owner = { "app.cCharacterActionSupporter", "get_Chara()" },
    context = { "app.cEnemyActionSupporter", "get_Context()" },
    enemy = { "app.cEnemyContextHolder", "get_Em()" },
    destination = { "app.cCharacterActionDestination", "get_Position()" },
    move = { "app.cCharacterActionDestination", "set_Position(System.Nullable`1<via.vec3>)" },
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    origin = { "via.Transform", "get_Position()" },
    forward = { "via.Transform", "get_AxisZ()" },
    motion = { "app.CharacterBase", "get_MotionComponent()" },
    blend = { "app.CharacterUtil", "setVariableBlendRate(via.motion.Motion, System.Single, System.Nullable`1<System.UInt32>)" },
    previous = { "app.cEnemyActionSupporter", "setPrevBlendRate()" },
    diff = { "app.cCharacterActionSupporter",
        "calcDiffRadYaw(System.Nullable`1<via.vec3>, System.Nullable`1<via.vec3>, app.cCharacterActionSupporter.DIFF_TYPE, System.Single)" },
}

local api = core.api(methods)

local function same(a, b)
    return a and b and a:get_address() == b:get_address()
end

local function single(n)
    return (string.unpack("<f", string.pack("<f", n)))
end

local function vector(x, y, z)
    local value = ValueType.new(vectorType)
    value:write_byte(0, 1)
    value:write_dword(16, string.unpack("<I4", string.pack("<f", x)))
    value:write_dword(20, string.unpack("<I4", string.pack("<f", y)))
    value:write_dword(24, string.unpack("<I4", string.pack("<f", z)))
    return value
end

local function destination(item)
    local context = item.behavior.holder:call(api.enemy)
    assert(context and context:get_type_definition():is_a("app.cEnemyContext"))
    local arguments = context:get_field("ActionArgument")
    assert(arguments and arguments:get_type_definition():is_a("app.cEmModuleActionArgument"))
    return assert(arguments:get_field("Destination"))
end

local function bite(item, actor, supporter, transform)
    local target = destination(item):call(api.destination)
    if target:read_byte(0) == 0 then
        return
    end

    local origin = transform:call(api.origin)
    local x = single(target:read_float(16) - origin.x)
    local z = single(target:read_float(24) - origin.z)
    local distance = single(single(x * x) + single(z * z))
    local hash = assert(blendHash:get_data(nil))
    assert(hash ~= 0, "Teostra Blend2 unavailable")
    local name = ValueType.new(hashType)
    name:set_field("_HasValue", true)
    name:set_field("_Value", hash)
    blend:call(nil, actor:call(api.motion), distance > 49 and 1 or 0, name)
    supporter:call(api.previous)
end

-- The two chase actions capture the same forward distance at 0x78904d2 and 0x8697052.
local function chase(item, transform)
    local dest = destination(item)
    local pos = dest:call(api.destination)
    if pos:read_byte(0) == 0 then
        return
    end

    local axis = transform:call(api.forward)
    local target = vector(pos:read_float(16) - single(axis.x * shift), pos:read_float(20) - single(axis.y * shift),
        pos:read_float(24) - single(axis.z * shift))
    dest:call(api.move, target)
end

local function rush(item, supporter, transform)
    local param = item.motion:call(api.params)
    assert(param and param:get_type_definition():is_a("app.cCharacterActionSupporter.cYawBlendParam"))
    local axis = transform:call(api.forward)
    local delta = supporter:call(api.diff, param:get_field("TargetDir"), vector(axis.x, axis.y, axis.z),
        param:get_field("DiffType"), param:get_field("DiffDegLimit"))
    local id

    if item.id == 113 then
        id = delta > 0 and 0x327f92c1112a1 or 0x32cc27fe0eace
    else
        id = delta > 0 and 0x32582594225ce or 0x3204d12b53b1d
    end

    item.motion:call(api.setID, id)
end

local function dispatch(item, caller, post)
    if motions[item.address] ~= item or (item.id == 81) ~= post then
        return
    end

    local supporter = item.action:call(api.supporter)
    if not supporter or supporter:get_address() ~= caller or not same(item.behavior.holder, supporter:call(api.context)) then
        return
    end

    local actor = item.action:call(api.actor)
    if not same(actor, supporter:call(api.owner)) then
        return
    end

    local object = actor:call(api.object)
    local transform = object and object:call(api.transform)
    if not transform then
        return
    end

    if post then
        bite(item, actor, supporter, transform)
    elseif item.id == 105 or item.id == 108 then
        chase(item, transform)
    else
        rush(item, supporter, transform)
    end
end

local function before(args)
    local item = motions[sdk.to_int64(args[2])]
    if not item then
        return
    end

    local caller = sdk.to_int64(args[3])

    if item.id == 81 then
        local frame = thread.get_hook_storage()
        frame.bite, frame.supporter = item, caller
    else
        core.guard("Teostra motion", dispatch, item, caller, false)
    end
end

local function after(result)
    if next(motions) then
        local frame = thread.get_hook_storage()
        if frame.bite then
            core.guard("Teostra bite", dispatch, frame.bite, frame.supporter, true)
        end
    end

    return result
end

function dynamic.install()
    if installed then
        return true
    end

    for k in pairs(methods) do
        if not api[k] then
            return nil, "Missing Teostra motion binding " .. k
        end
    end

    local td = sdk.find_type_definition("app.EnemyDef.VariableHash.Motion")
    blendHash = td and td:get_field("Blend2")
    blend = sdk.find_type_definition("app.CharacterUtil"):get_method(api.blend)
    vectorType = sdk.find_type_definition("System.Nullable`1<via.vec3>")
    hashType = sdk.find_type_definition("System.Nullable`1<System.UInt32>")
    local method = sdk.find_type_definition(methods.set[1]):get_method(api.set)
    if not (blendHash and blend and vectorType and hashType and method) then
        return nil, "Teostra dynamic motion unavailable"
    end

    -- setMotion 0x191c50 only calls 0x45e3f10 here, because none of the five groups has a motion event.
    sdk.hook(method, before, after)
    installed = true
    return true
end

function dynamic.setup(behavior, action, row, state)
    local id = row.id
    if id ~= 81 and id ~= 105 and id ~= 108 and id ~= 113 and id ~= 116 then
        if row.dynamic then
            return nil, "Unexpected Teostra dynamic action " .. id
        end

        return true
    end

    local motion = state.dynamic
    if not installed or not behavior or not same(action, state.action) or not motion or not row.dynamic then
        return nil, "Missing Teostra dynamic action " .. id
    end

    if action:get_type_definition():get_full_name() ~= row.class
        or motion:get_type_definition():get_full_name() ~= (id == 81 and reach or yaw)
        or motion:call(api.id) ~= row.motion[row.dynamic][2] then
        return nil, "Mismatched Teostra dynamic motion " .. id
    end

    local address = motion:get_address()
    local key = action:get_address()
    if motions[address] or actions[key] then
        return nil, "Teostra dynamic motion already registered"
    end

    local item = {
        id = id,
        behavior = behavior,
        action = action,
        motion = motion,
        address = address,
    }

    motions[address], actions[key] = item, item
    return true
end

function dynamic.teardown(behavior, action, row)
    local key = action:get_address()
    local item = actions[key]
    if not item or item.behavior ~= behavior or item.id ~= row.id then
        return false
    end

    actions[key], motions[item.address] = nil, nil
    return true
end

return dynamic
