local core = require("ascendance.core")
local voice = {}

local bindings = {
    angle = { "app.HitController", "checkAngleLimit(app.HitInfo)" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    character = { "app.cEnemyManageInfo", "get_Character()" },
    context = { "app.cEnemyManageInfo", "get_Context()" },
    live = { "app.EnemyCharacter", "get_ValidGameObject()" },
    game_object = { "via.Component", "get_GameObject()" },
    object = { "app.HitInfo", "get_AttackObj()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    hash = { "ace.ShellBase", "get_NameHash()" },
    setting = { "ace.ShellBase", "get_Setting()" },
    id = { "ace.cShellSetupArgs", "get_AttackCollisionID()" },
    owner = { "ace.ShellBase", "get_ShellOwner()" },
    attack = { "app.HitInfo", "get_AttackCollidable()" },
    position = { "app.HitInfo", "get_Position()" },
    shape = { "via.physics.Collidable", "get_TransformedShape()" },
    center = { "via.physics.SphereShape", "get_Center()" },
    zone = { "app.CollisionUtil", "getZoneAreaFieldData(via.vec3)" },
    area = { "app.zone_user_data.ZoneAreaField", "get_AreaID()" },
    query = { "ace.RaycastManager`1<app.RAY_CAST_TYPE>", "createAppQueryInfo(System.Int32)" },
    option = { "ace.RaycastManagerBase.cQueryInfo", "enableOption(ace.RaycastManagerBase.cQueryInfo.OPTION)" },
    cast = { "ace.RaycastManagerBase",
        "castRayImmediate(ace.RaycastManagerBase.cQueryInfo, via.vec3, via.vec3, System.Action`1<via.physics.CastRayResult>)" },
    count = { "via.physics.CastRayResult", "get_NumContactPoints()" },
    point = { "via.physics.CastRayResult", "getContactPoint(System.UInt32)" },
    length = { "via.vector", "length(via.vec3)" },
    square = { "via.vector", "lengthSq(via.vec3)" },
    normalize = { "via.vector", "normalize(via.vec3)" },
    rotation = { "via.quaternion", "makeRotationArc(via.vec3, via.vec3)" },
    rotate = { "via.vector", "transform(via.vec3, via.Quaternion)" },
}

local API = core.api(bindings)
local terrain = core.enum("app.RAY_CAST_TYPE", "TERRAIN_CHARACTER_RAY_THROUGH")
local back_faces = core.enum("ace.RaycastManagerBase.cQueryInfo.OPTION", "ENABLE_BACK_FACING_TRIANGLE_HITS")
local owners, addresses, methods = {}, {}, {}
local shell_type, installed
local epsilon = 9.999999974752427e-7
local bind_voice = 762869544

local function actor(behavior)
    if not behavior.active or not behavior.info or not behavior.holder
        or not core.same(behavior.info:call(API.context), behavior.holder) then
        return
    end

    local em = behavior.holder:call(API.em)
    local basic = em and em:get_field("Basic")
    if basic and basic:get_field("EmID") == behavior.herd.id then
        local character = behavior.info:call(API.character)
        return character and character:call(API.live) and character:call(API.game_object)
    end
end

local function clear(manager, start, stop)
    -- Beta 0x52f8541 adds option 8 to the base game's terrain filter.
    local query = manager:call(API.query, terrain)
    query:call(API.option, back_faces)
    local ray = manager:call(API.cast, query, start, stop, nil)
    local count = ray:call(API.count)
    if count > 0 then
        local distance = methods.length:call(nil, stop - start)

        for index = 0, count - 1 do
            if ray:call(API.point, index):get_field("Distance") < distance then
                return false
            end
        end
    end

    return true
end

-- HitController.checkOcclusion, beta 0xd3620. The second ray goes one rotated unit above the sphere center.
local function visible(hit, center)
    local point = hit:call(API.position)
    local zone = methods.zone:call(nil, point)
    local area = zone and zone:call(API.area) or -1
    local target = methods.zone:call(nil, center)
    if target and target:call(API.area) == area then
        return true
    end

    local manager = sdk.get_managed_singleton("app.AppRaycastManager")
    if clear(manager, point, center) then
        return true
    end

    local delta = center - point
    if methods.square:call(nil, delta) < epsilon then
        return true
    end

    local flat = Vector3f.new(delta.x, 0, delta.z)
    if methods.square:call(nil, flat) < epsilon then
        flat = Vector3f.new(0, 0, 1)
    end

    local arc = methods.rotation:call(nil, methods.normalize:call(nil, flat), methods.normalize:call(nil, delta))
    local offset = methods.rotate:call(nil, Vector3f.new(0, 1, 0), arc)

    return clear(manager, point, center + offset)
end

local function check(pointer)
    local hit = sdk.to_managed_object(pointer)
    local object = hit and hit:call(API.object)
    local shell = object and object:call(API.component, shell_type)
    if not shell or shell:call(API.hash) ~= bind_voice then
        return
    end

    local owner = shell:call(API.owner)
    local behavior = owner and owners[owner:get_address()]
    if not behavior or not core.same(owner, actor(behavior)) then
        return
    end

    local setting = shell:call(API.setting)
    if not setting or setting:call(API.id) ~= 0 then
        return
    end

    local collider = hit:call(API.attack)
    local shape = collider and collider:call(API.shape)
    if shape and shape:get_type_definition():is_a("via.physics.SphereShape") and not visible(hit, shape:call(API.center)) then
        return sdk.to_ptr(0)
    end
end

local function pre(args)
    if next(owners) then
        thread.get_hook_storage().hit = args[3]
    end
end

local function post(result)
    local hit = thread.get_hook_storage().hit
    if hit and sdk.to_int64(result) & 0xff ~= 0 then
        return core.guard("Araketa BindVoice", check, hit) or result
    end

    return result
end

local function install()
    if installed then
        return
    end

    for key, pair in pairs(bindings) do
        assert(API[key], "missing BindVoice binding " .. key)
        methods[key] = sdk.find_type_definition(pair[1]):get_method(API[key])
    end

    shell_type = sdk.typeof("app.AppShell")
    assert(terrain and back_faces and shell_type and thread.get_hook_storage, "missing BindVoice definitions")
    sdk.hook(methods.angle, pre, post)
    installed = true
end

function voice.prepare()
    local ok, err = pcall(install)
    if not ok then
        return nil, err
    end

    return true
end

function voice.bind(behavior)
    local object = installed and actor(behavior)
    if not object then
        return nil, "missing Araketa shell owner"
    end

    local key = object:get_address()
    if (owners[key] and owners[key] ~= behavior) or (addresses[behavior] and addresses[behavior] ~= key) then
        return nil, "Araketa shell owner changed"
    end

    owners[key], addresses[behavior] = behavior, key
    return true
end

function voice.unbind(behavior)
    local key = addresses[behavior]
    if key then
        owners[key], addresses[behavior] = nil, nil
    end

    return true
end

return voice
