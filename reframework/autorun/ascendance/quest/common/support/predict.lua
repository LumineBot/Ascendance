local core = require("ascendance.core")
local slinger = require("ascendance.quest.common.support.slinger")
local predict = {}

local bindings = {
    follow = { "app.mcNpcTargetController.cScoringContinuePoint", "setup()" },
    followParam = { "app.mcNpcTargetController.cScoringContinuePoint", "get_Param()" },
    followKey = { "app.mcNpcTargetController.cScoringContinuePoint_Param", "get_TargetKey()" },
    setup = { "app.mcNpcTargetController.cScoringPoint", "setup()" },
    param = { "app.mcNpcTargetController.cScoringPoint", "get_Param()" },
    access = { "app.mcNpcTargetController.cTarget", "get_Access()" },
    data = { "app.mcNpcTargetController.cScoringPoint_Param", "get_ScoringData()" },
    target = { "app.mcNpcTargetController.cScoringPoint_Param", "get_TargetKey()" },
    holders = { "app.NpcAccessor", "get_EntityHolders()" },
    master = { "app.cNpcControllerEntityHolders", "get_Master()" },
    updater = { "app.cMasterNpcControllerEntity", "get_PQS()" },
    assign = { "app.mcNpcPQSUpdater", "setTarget(app.PQS_ACCESS_KEY)" },
    clear = { "app.mcNpcPQSUpdater", "clear()" },
    destroy = { "app.mcNpcPQSUpdater", "onDestroy()" },
    adjust = { "app.PQSUtil", "getUniqueAdjustPos(app.PQS_ACCESS_KEY, via.vec3, via.vec3)" },
    info = { "app.TargetAccessKeyUtil", "getEnemyManageInfo(app.TARGET_ACCESS_KEY, System.Boolean)" },
    object = { "app.cEnemyManageInfo", "get_Object()" },
    context = { "app.cEnemyManageInfo", "get_Context()" },
    character = { "app.cEnemyManageInfo", "get_Character()" },
    transform = { "via.GameObject", "get_Transform()" },
    detector = { "app.EnemyCharacter", "get_AttackAreaDetctor()" },
    result = { "app.mcEnemyAttackAreaDetector", "getCurrentAttackAreaResult(app.CharacterBase, System.Nullable`1<System.Single>, System.Nullable`1<System.Single>, System.Nullable`1<via.vec3>)" },
    root = { "app.AttackAreaResult", "get_RootMove()" },
    points = { "System.Collections.Generic.List`1<via.vec3>", "get_Count()" },
    point = { "System.Collections.Generic.List`1<via.vec3>", "get_Item(System.Int32)" },
    rotations = { "System.Collections.Generic.List`1<via.Quaternion>", "get_Count()" },
    rotation = { "System.Collections.Generic.List`1<via.Quaternion>", "get_Item(System.Int32)" },
    joint = { "via.Transform", "getJointByHash(System.UInt32)" },
    world = { "via.Joint", "get_Position()" },
    parent = { "via.Joint", "get_Owner()" },
    pos = { "via.Transform", "get_Position()" },
    base = { "app.AppMotionExtension", "getBaseMatrix(via.Joint)" },
    translation = { "via.matrix", "translationPart(via.mat4)" },
    forward = { "via.MathEx", "multiplyNormal(via.Quaternion, via.vec3)" },
    yaw = { "via.math", "atan2(System.Single, System.Single)" },
    rotate = { "via.MathEx", "rotationAxis(via.vec3, via.vec3, System.Single, via.vec3)" },
}

local api = core.api(bindings)
local npc = core.enum("app.NpcDef.ID", "NPC112_00_021")
local enemy = core.enum("app.TARGET_ACCESS_KEY.CATEGORY", "ENEMY")
local predicted = 2 -- Beta PQSDef.UNIQUE_ADJUST.TYPE_1
local trapType = 4 -- Beta PQSDef.UNIQUE_ADJUST.TYPE_3
local traps
local states, scopes, methods, hooks = {}, {}, {}, {}
local entries = setmetatable({}, { __mode = "k" })
local keyType, vectorType, singleType, offsetType, rootHash

local function current(actor, record)
    return states[actor.row] == record.state and slinger.current(record.holder) == actor
        and actor.partner:get_address() == record.partner
        and (record.trap and traps.active(actor, record.trap) or not record.trap and actor.id == npc)
        and record.state.owner() == actor.row
end

local function begin(args, follow)
    if not next(states) then
        return
    end

    local saved, ctx = thread.get_hook_storage(), sdk.to_int64(args[1])
    saved.ctx, saved.previous, scopes[ctx] = ctx, scopes[ctx], nil
    local point = sdk.to_managed_object(args[2])
    local param = point:call(follow and api.followParam or api.param)
    local access = param and point:call(api.access)
    local actor = access and slinger.actor(access)
    local state = actor and states[actor.row]
    if not state or state.owner() ~= actor.row then
        return
    end

    local key = param:call(follow and api.followKey or api.target)
    local step = not follow and actor.id == npc and core.same(state.data, param:call(api.data))
    if key:get_field("UniqueIndex") < 0 or key:get_field("Category") < 0 or step and key:get_field("Category") ~= enemy then
        return
    end

    local token = not step and traps and traps.select(actor, access)
    if not step and not token then
        return
    end

    local holders = access:call(api.holders)
    local master = holders and holders:call(api.master)
    local updater = master and master:call(api.updater)
    if updater then
        local record = {
            state = state,
            trap = token,
            holder = actor.holder:get_address(),
            partner = actor.partner:get_address(),
            updater = updater:get_address(),
            target = key:read_qword(0),
        }

        actor.row.depth = actor.row.depth + 1
        saved.row = actor.row
        scopes[ctx] = { actor = actor, record = record }
    end
end

local function finish(value)
    local saved = thread.get_hook_storage()
    if saved.ctx then
        scopes[saved.ctx] = saved.previous
    end

    if saved.row then
        saved.row.depth = saved.row.depth - 1
    end

    return value
end

local function clear(args)
    if next(entries) then
        local address = sdk.to_int64(args[2])

        for actor, record in pairs(entries) do
            if record.updater == address then
                entries[actor] = nil
            end
        end
    end
end

-- Base 0x6e25d09 ignores the three padding bytes in Nullable<UInt32>.
local function jointBits(key)
    local bits = key:read_qword(8)
    return (bits & 0xffffffff00000000) | (bits & 0xff == 0 and 0 or 1)
end

-- Base 0x8b0a216 supplies a 24-byte key. The cache compares UniqueAdjust at 0x6e25d36.
local function assign(args)
    clear(args)
    local scope = scopes[sdk.to_int64(args[1])]
    if not scope or scope.used or scope.record.updater ~= sdk.to_int64(args[2]) then
        return
    end

    local actor, record = scope.actor, scope.record
    local address = args[3] and sdk.to_int64(args[3]) & 0x7fffffffffffffff or 0
    if address == 0 then
        return
    end

    local key = sdk.to_valuetype(sdk.to_ptr(address), "app.PQS_ACCESS_KEY")
    if key:get_field("UniqueAdjust") ~= 0 or key:read_qword(16) ~= record.target or not current(actor, record) then
        return
    end

    if not record.trap then
        local info = methods.info:call(nil, key:get_field("TargetKey"), false)
        local object = info and info:call(api.object)
        local transform = object and object:call(api.transform)
        local context = transform and info:call(api.context)
        if not context then
            return
        end

        record.context = context:get_address()
    end

    local adjust = record.trap and trapType or predicted
    local copy = ValueType.new(keyType)
    copy:write_qword(0, key:read_qword(0))
    copy:write_qword(8, key:read_qword(8))
    copy:write_qword(16, record.target)
    copy:set_field("UniqueAdjust", adjust)
    record.layer, record.joint = copy:read_qword(0), jointBits(copy)

    assert(copy:get_field("UniqueAdjust") == adjust and copy:get_field("EnvLayer") == key:get_field("EnvLayer")
        and copy:read_qword(16) == record.target and copy:read_qword(8) == key:read_qword(8), "Support Hunter PQS key")
    scope.used = true
    thread.get_hook_storage().copy = copy
    entries[actor] = record
    args[3] = sdk.to_ptr(copy:get_address())
end

local function float(v)
    return (string.unpack("<f", string.pack("<f", v)))
end

local function distance(v)
    return float(float(v.x * v.x) + float(v.z * v.z))
end

-- Beta 0x4391ce queries the monster itself, then uses the last root samples and the longer XZ offset.
local function position(key, record)
    local info = methods.info:call(nil, key:get_field("TargetKey"), false)
    local context = info and info:call(api.context)
    if not context or context:get_address() ~= record.context then
        return
    end

    local object = info:call(api.object)
    local transform = object and object:call(api.transform)
    local character = transform and info:call(api.character)
    local detector = character and character:call(api.detector)
    local result = detector and detector:call(api.result, character, ValueType.new(singleType), ValueType.new(singleType), ValueType.new(offsetType))
    local root = result and result:call(api.root)
    local pos, rot = root and root:get_field("_PosList"), root and root:get_field("_RotList")
    local n, m = pos and pos:call(api.points), rot and rot:call(api.rotations)
    if not n or not m or n == 0 or m == 0 then
        return
    end

    local hash = record.joint & 0xff ~= 0 and record.joint >> 32 or rootHash:get_data(nil)
    local joint = transform:call(api.joint, hash)
    local parent = joint and joint:call(api.parent)
    if not parent then
        return
    end

    local last = pos:call(api.point, n - 1)
    local q = rot:call(api.rotation, m - 1)
    local origin = parent:call(api.pos)
    local offset = joint:call(api.world) - origin
    local bind = methods.translation:call(nil, methods.base:call(nil, joint))
    local direction = methods.forward:call(nil, q, Vector3f.new(0, 0, 1))
    local yaw = methods.yaw:call(nil, direction.x, direction.z)
    local rotated = methods.rotate:call(nil, bind, Vector3f.new(0, 1, 0), yaw, Vector3f.new(0, 0, 0))
    return origin + (distance(offset) > distance(rotated) and offset or rotated) + (last - origin)
end

local function capture(args)
    if not next(entries) then
        return
    end

    local key = sdk.to_valuetype(args[2], "app.PQS_ACCESS_KEY")
    local adjust = key:get_field("UniqueAdjust")
    if adjust ~= predicted and adjust ~= trapType then
        return
    end

    for actor, record in pairs(entries) do
        if record.layer == key:read_qword(0) and record.joint == jointBits(key) and record.target == key:read_qword(16) then
            if current(actor, record) then
                local address = sdk.to_int64(args[4]) & 0x7fffffffffffffff
                if address ~= 0 then
                    local saved = thread.get_hook_storage()
                    actor.row.depth = actor.row.depth + 1
                    saved.row, saved.actor, saved.record = actor.row, actor, record
                    saved.output, saved.key = sdk.to_ptr(address), key
                end

                return
            elseif record.trap then
                entries[actor] = nil
            end
        end
    end
end

local function write(saved)
    local actor, record = saved.actor, saved.record
    if entries[actor] ~= record or not current(actor, record) then
        return
    end

    local p

    if record.trap then
        p = traps.position(actor)
    else
        p = position(saved.key, record)
    end

    if p and entries[actor] == record and current(actor, record) then
        sdk.set_native_field(saved.output, vectorType, "x", p.x)
        sdk.set_native_field(saved.output, vectorType, "y", p.y)
        sdk.set_native_field(saved.output, vectorType, "z", p.z)
        return sdk.to_ptr(1)
    end
end

local function adjusted(value)
    local saved = thread.get_hook_storage()
    if saved.row and value ~= nil and sdk.to_int64(value) & 0xff == 0 then
        value = core.guard("Support Hunter prediction", write, saved) or value
    end

    return finish(value)
end

local function hook(key, before, after)
    if not hooks[key] then
        sdk.hook(methods[key], function(args) core.guard("Support Hunter prediction " .. key, before, args) end, after)
        hooks[key] = true
    end
end

local function follow(args)
    begin(args, true)
end

function predict.install(provider)
    if provider then
        assert(not traps or traps == provider)
        traps = provider
    end

    if hooks.adjust then
        if traps then
            hook("follow", follow, finish)
        end

        return true
    end

    for key, spec in pairs(bindings) do
        methods[key] = assert(sdk.find_type_definition(spec[1]):get_method(assert(api[key])), "Missing Support Hunter prediction " .. key)
    end

    keyType = assert(sdk.find_type_definition("app.PQS_ACCESS_KEY"))
    vectorType = assert(sdk.find_type_definition("via.vec3"))
    singleType = assert(sdk.find_type_definition("System.Nullable`1<System.Single>"))
    offsetType = assert(sdk.find_type_definition("System.Nullable`1<via.vec3>"))
    rootHash = assert(sdk.find_type_definition("app.HunterDef.JointHash"):get_field("Root"))
    assert(npc and enemy and sdk.set_native_field and thread.get_hook_storage)
    hook("setup", begin, finish)
    hook("assign", assign, finish)
    hook("clear", clear)
    hook("destroy", clear)

    if traps then
        hook("follow", follow, finish)
    end

    hook("adjust", capture, adjusted)
    return true
end

function predict.prepare(row, scoringData, owner)
    assert(row and not states[row] and scoringData and type(owner) == "function")
    predict.install()
    states[row] = { data = scoringData, owner = owner }
    return true
end

function predict.cleanup(row)
    if row.depth ~= 0 then
        return false
    end

    for actor in pairs(entries) do
        if actor.row == row then
            entries[actor] = nil
        end
    end

    states[row] = nil
    return true
end

return predict
