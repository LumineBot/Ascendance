local core = require("ascendance.core")
local components = require("ascendance.enemy.components")
local damage = require("ascendance.quest.araketa.enemy.damage")
local reaction = {}

local bindings = {
    startLoop = { "app.EmCommonActionComponent.acLoopTime", "get_StartToLoopMotionSetID()" },
    takeoff = { "app.EmCommonActionComponent.acFlySetting", "transitionToFly()" },
    ground = { "app.EmCommonActionComponent.acFlySetting", "transitionGround()" },
    press = { "app.EnemyCharacter", "get_PressCtrl()" },
    ignore = { "app.PressController", "set_IgnoreMove(System.Boolean)" },
    valid = { "via.Component", "get_Valid()" },
    motion = { "app.CharacterBase", "get_MotionComponent()" },
    layer = { "via.motion.Motion", "getLayer(System.UInt32)" },
    frame = { "via.motion.TreeLayer", "get_Frame()" },
    hash = { "via.str", "makeHash(System.String)" },
    blend = { "app.CharacterUtil", "setVariableBlendRate(via.motion.Motion, System.Single, System.Nullable`1<System.UInt32>)" },
    params = { "app.EnemyCharacter", "get_ParamHolder()" },
    basic = { "app.EnemyParamHolder", "get_Basic()" },
    control = { "app.CharacterBase", "get_CharaCtrl()" },
    radius = { "via.physics.CharacterController", "get_Radius()" },
    change = { "app.EnemyCharacter", "activateCharaCtrlChanger(System.Nullable`1<System.Single>, System.Nullable`1<System.Single>, System.Nullable`1<via.vec3>, System.Nullable`1<System.Int32>, System.Single)" },
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    position = { "via.Transform", "get_Position()" },
    move = { "via.Transform", "set_Position(via.vec3)" },
    warp = { "app.EmCommonAction.cDamageTrapFallBase", "warp()" },
    trapPos = { "app.EmCommonActionComponent.acDamageTrap", "get_TrapPos()" },
    trapTime = { "app.EmCommonActionComponent.acDamageTrap", "get_TrapPosComplementTime()" },
    resetController = { "app.EnemyCharacter", "resetCharaCtrlChangerImmediate()" },
    delta = { "via.Component", "get_DeltaTime()" },
    voxels = { "app.VoxelManager2", "get_VoxelDataManager()" },
    near = { "ace.voxel.VoxelDataManagerCore`3<app.user_data.AppVoxelData,app.user_data.AppVoxelData.VOXEL_DATA,app.VOXEL_DATA_RW>",
        "getDataInfoNearY(ace.voxel.cVoxelBufferBase.DATA_INFO, via.vec3, System.Int32, System.Func`2<ace.voxel.cVoxelBufferBase.DATA_INFO,System.Boolean>)" },
    support = { "app.cEnemyActionBase", "get_Supporter()" },
    context = { "app.cEnemyActionSupporter", "get_Context()" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    target = { "app.cEmModuleCatch", "get_Target()" },
    hunter = { "app.TargetAccessKeyUtil", "getHunterCharacter(app.TARGET_ACCESS_KEY)" },
    destination = { "app.cCharacterActionSupporter", "get_Destination()" },
    fallback = { "app.cCharacterActionDestination", "get_Position()" },
    normalize = { "via.vector", "normalize(via.vec3)" },
    pitch = { "app.cEnemyActionSupporter", "calcDiffRadPitch(System.Nullable`1<via.vec3>, app.cCharacterActionSupporter.DIFF_TYPE, System.Nullable`1<via.vec3>)" },
    pitchRate = { "app.cEnemyActionSupporter", "calcBlendRatePitch_UFD(System.Single, System.Single, System.Single, System.Nullable`1<System.Single>)" },
}

local api = core.api(bindings)
local ended = core.enum("ace.ActionDef.UPDATE_RESULT", "END")
local types, native = {}, {}

local hits = {
    [198] = "cDamagePrePointHit",
    [199] = "cDamagePrePointHitFly",
    [201] = "cDamageCriticalHitHead",
    [202] = "cDamageCriticalHitWingLeft",
    [203] = "cDamageCriticalHitWingRight",
    [236] = "cDamageParry",
    [237] = "cDamageParryFly",
    [244] = "cToDamageBlockReturn",
}

local function selected(behavior, row, action)
    local state = assert(behavior.actors[row.id])
    assert(core.same(state.action, action), "Wrong Araketa reaction")
    return state
end

local function hit(behavior, _, row, action)
    selected(behavior, row, action)
    assert(damage.enter(behavior, hits[row.id]), "Missing Araketa damage owner")
end

local function nullable(td, value)
    local data = ValueType.new(td)
    data:set_field("_HasValue", true)
    data:set_field("_Value", value)
    return data
end

local function float(value)
    return (string.unpack("<f", string.pack("<f", value)))
end

local function transform(character)
    return character:call(api.object):call(api.transform)
end

local function reference(value)
    local p = value:address()
    return type(p) == "number" and sdk.to_ptr(p) or p
end

local function offset(raw)
    local data = raw:gsub("%x%x", function(hex) return string.char(tonumber(hex, 16)) end)
    assert(#data == 16, "Invalid block offset")
    local x, y, z = string.unpack("<fff", data)
    return Vector3f.new(x, y, z)
end

-- 0xbd3aa0 raises the origin to the closest higher voxel when needed.
local function origin(character, actor)
    local point = transform(character):call(api.position) + actor._CalcBlendRateCharaOffsetPos
    local manager = sdk.get_managed_singleton("app.VoxelManager2"):call(api.voxels)
    if manager and manager:call(api.valid) then
        local data, slot = ValueType.new(types.info), ValueType.new(types.slot)
        slot:write_qword(0, 0)

        if manager:call(api.near, reference(data), point, 10, reference(slot)) then
            point.y = math.max(point.y, data:get_field("_Pos").y)
        end
    end

    return point
end

local function destination(support)
    local em = support:call(api.context):call(api.em)
    local key = em:get_field("Catch"):call(api.target)
    local hunter = native.hunter:call(nil, key)
    local object = hunter and hunter:call(api.object)
    if object then
        return object:call(api.transform):call(api.position)
    end

    local target = support:call(api.destination):call(api.fallback)
    assert(target:get_field("_HasValue"), "Missing block target")
    return target:get_field("_Value")
end

local function updateBlend(behavior, state, motion)
    local actor = state.actor
    local support = state.action:call(api.support)
    local point = origin(behavior.character, actor)
    local direction = core.nullable_vec3(native.normalize:call(nil, destination(support) - point))
    local pitch = support:call(api.pitch, direction, 0, core.nullable_vec3())
    local rate = support:call(api.pitchRate, -pitch, actor._UpDegMax, actor._DownDegMax, native.zero)
    native.blend:call(nil, motion, rate, native.first)
    behavior.reaction.blend = rate
end

local function adjust(character, radius, height, y, duration)
    local localOffset = core.nullable_vec3(Vector3f.new(0, y, 0))
    character:call(api.change, nullable(types.single, radius), nullable(types.single, height), localOffset, native.mode, duration)
end

local function reset(character)
    adjust(character, character:call(api.control):call(api.radius), 0, 0, 0.01)
end

local function ease(a, b, amount, interpolate)
    if not interpolate then
        return b
    end

    local t = float(amount - 1)
    local rate = float(1 + float(float(t * t) * t))
    return float(a + float(float(b - a) * rate))
end

-- 0xbd41b0 switches duration on the update after the final interpolation frame.
local function updateSize(character, actor, frame)
    if actor._IsJumpUpped then
        return adjust(character, actor._CharaCtrlRadius, actor._CharaCtrlHeight, actor._CharaCtrlHeightOffset, 0.05)
    end

    local elapsed = frame - actor._StartAdjustCharaCtrlFrame
    if elapsed < 0 then
        return adjust(character, actor._FirstCharaCtrlRadius, actor._FirstCharaCtrlHeight, actor._FirstCharaCtrlHeightOffset, 0.1)
    end

    local amount = math.min(1, float(elapsed / (actor._EndAdjustCharaCtrlFrame - actor._StartAdjustCharaCtrlFrame)))
    local radius = ease(actor._FirstCharaCtrlRadius, actor._CharaCtrlRadius, amount, actor._IsInterCharaCtrlRadius)
    local height = ease(actor._FirstCharaCtrlHeight, actor._CharaCtrlHeight, amount, actor._IsInterCharaCtrlHeight)
    local y = ease(actor._FirstCharaCtrlHeightOffset, actor._CharaCtrlHeightOffset, amount, actor._IsInterCharaCtrlOffset)
    actor._IsJumpUpped = amount >= 1
    adjust(character, radius, height, y, 0.1)
end

local function enterBlock(behavior, _, row, action)
    local actor = selected(behavior, row, action).actor
    actor._IsFlyStateChange = false
    local press = behavior.character:call(api.press)
    press:call(api.ignore, true)
    behavior.reaction.press = press
    actor._IsJumpUpped = actor._EndAdjustCharaCtrlFrame == actor._StartAdjustCharaCtrlFrame
        or not (actor._IsInterCharaCtrlHeight or actor._IsInterCharaCtrlOffset)
end

local function updateBlock(behavior, _, row, action)
    local state = selected(behavior, row, action)
    local actor = state.actor
    local motion = behavior.character:call(api.motion)
    local frame = math.modf(motion:call(api.layer, 0):call(api.frame))
    if not actor._IsFlyStateChange and frame >= actor._GroundStateFrame then
        actor._AcFlySetting:call(api.takeoff)
        actor._IsFlyStateChange = true
    end

    updateBlend(behavior, state, motion)
    updateSize(behavior.character, actor, frame)
end

local function afterBlock(behavior, value)
    if sdk.to_int64(value) & 0xffffffff == ended then
        reset(behavior.character)
    end

    return value
end

local function exitBlock(behavior, value)
    reset(behavior.character)
    behavior.character:call(api.press):call(api.ignore, false)
    behavior.reaction.press = nil
    return value
end

local function enterEnd(behavior, _, row, action)
    local actor = selected(behavior, row, action).actor
    local character = behavior.character
    native.blend:call(nil, character:call(api.motion), behavior.reaction.blend, native.first)
    actor._Timer = 0
    actor._FlySetting:set_field("OverrideFlyCharaCtrlOffset", native.zero)
    actor._DefaultHight = character:call(api.params):call(api.basic):get_field("_FlyCharacterControllerOffset")
end

-- 0x60da630 advances a non-repeating, clamped ace.TIMER with transform time.
local function updateEnd(behavior, _, row, action)
    local actor = selected(behavior, row, action).actor
    if actor._DefaultHight then
        local dt = float(transform(behavior.character):call(api.delta) * float(1 / 60))
        local duration = actor._InterpolationTime
        actor._Timer = math.min(duration, float(actor._Timer + dt))
        local progress = actor._Timer <= 2 ^ -23 and 0 or float(actor._Timer / duration)
        actor._FlySetting:set_field("OverrideFlyCharaCtrlOffset", nullable(types.single, float(actor._DefaultHight * progress)))
    end
end

local trapCalls = {}

-- 0x40437db and 0x4043818 make the native owner and replica decisions.
local function warp(args)
    local state = trapCalls[sdk.to_int64(args[2])]
    if state then
        state.warp = true
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function watchTrap(behavior, _, row, action)
    local state = selected(behavior, row, action)
    trapCalls[action:get_address()] = state
end

local function startTrap(behavior, state, action)
    trapCalls[action:get_address()] = nil

    if not state.warp then
        return
    end

    state.warp = nil
    local component = action:get_field("DamageTrap")
    local point = component:call(api.trapPos)
    local root = transform(behavior.character)
    local target = point:get_field("_HasValue") and point:get_field("_Value") or root:call(api.position)
    behavior.character:call(api.resetController)
    state.origin = root:call(api.position)
    state.target = target
    state.duration = component:call(api.trapTime)
    state.elapsed = 0
end

local function enterTrap(behavior, result, row, action)
    local state = selected(behavior, row, action)
    state.target = nil
    startTrap(behavior, state, action)
    return result
end

-- Beta 0xa5a9470 interpolates the transform during the pitfall action.
local function updateTrap(behavior, result, row, action)
    local state = selected(behavior, row, action)
    startTrap(behavior, state, action)

    if state.target then
        local root = transform(behavior.character)
        local dt = float(root:call(api.delta) * float(1 / 60))
        state.elapsed = float(state.elapsed + dt)
        local t = state.duration > 2 ^ -23 and float(state.elapsed / state.duration) or 1

        if t >= 1 then
            root:call(api.move, state.target)
            state.target = nil
        else
            root:call(api.move, state.origin + (state.target - state.origin) * t)
        end
    end

    return result
end

local function beforeMotion(behavior, state, group)
    assert(behavior.actors[state.reactionId] == state and core.same(state.beforeMotionGroup, group))

    if state.reactionId == 213 then
        state.actor._FlySetting:call(api.takeoff)
    elseif state.reactionId == 243 then
        state.actor._IsJumpUpped = true
    else
        state.actor._FlySetting:call(api.ground)
    end
end

local function fly(list)
    return assert(components.find(list, "app.EmCommonActionComponent.acFlySetting"))
end

function reaction.initialize(behavior, action, row, list, state)
    local id = row.id
    assert(id >= 193 and id <= 253 and core.same(action, state.action))
    local actor = state.actor

    if id == 213 then
        local loop = assert(components.find(list, "app.EmCommonActionComponent.acLoopTime"))
        actor._FlySetting = fly(list)
        state.beforeMotionGroup = assert(loop:call(api.startLoop))
    elseif id == 232 then
        -- 0x8a58a40 returns the private fall-down action. Base 0x90048a1 first checks this override.
        assert(action:get_type_definition():is_a("app.EmCommonAction.cCommonFallBase"))
        local nextAction = ValueType.new(types.action)
        nextAction:set_field("_Category", 0)
        nextAction:set_field("_Index", 233)
        action:set_field("OverrideFallAction", nextAction)
        return true
    elseif id == 243 then
        behavior.reaction = { blend = 0 }

        for name, value in pairs(row.params[-1]) do
            actor[name] = value
        end

        actor._CalcBlendRateCharaOffsetPos = offset(actor._CalcBlendRateCharaOffsetPos)
        actor._AcFlySetting = fly(list)
        state.beforeMotionGroup = assert(action:get_field("_LoopMotion"))
    elseif id == 245 then
        assert(actor._InterpolationTime > 0 and core.same(actor._FlySetting, fly(list)))
        state.beforeMotionGroup = assert(actor._EndMotionSetID)
    else
        return true
    end

    state.reactionId = id
    state.beforeMotion = beforeMotion
    return true
end

local force = { method = { "app.cCharacterActionBase", "doEnter()" }, pre = hit }

local pitfall = {
    { method = { "app.EmCommonAction.cDamageTrapFallBase", "doEnter()" }, pre = watchTrap, post = enterTrap },
    { method = { "app.EmCommonAction.cDamageTrapFallBase", "doUpdate()" }, pre = watchTrap, post = updateTrap },
}

local block = {
    { method = { "app.EmCommonAction.cDamageBlockBase", "doEnter()" }, pre = enterBlock },
    { method = { "app.EmCommonAction.cDamageBlockBase", "doUpdate()" }, pre = updateBlock, post = afterBlock },
    { method = { "app.EmCommonAction.cDamageBlockBase", "doExit()" }, post = exitBlock },
}

local finish = {
    { method = { "app.cCharacterActionBase", "doEnter()" }, pre = enterEnd },
    { method = { "app.EmCommonAction.cMotionSequenceBase", "doUpdate()" }, pre = updateEnd },
}

function reaction.virtuals(id)
    if hits[id] then
        return { force }
    elseif id == 212 then
        return pitfall
    elseif id == 243 then
        return block
    elseif id == 245 then
        return finish
    end

    return {}
end

function reaction.retire(behavior)
    local trap = behavior.actors and behavior.actors[212]
    if trap then
        trapCalls[trap.action:get_address()] = nil
    end

    local press = behavior.reaction and behavior.reaction.press
    if press and press:call(api.valid) then
        press:call(api.ignore, false)
    end

    behavior.reaction = nil
end

function reaction.prepare()
    for key in pairs(bindings) do
        if not api[key] then
            return nil, "Missing Araketa reaction binding " .. key
        end
    end

    types.action = sdk.find_type_definition("ace.ACTION_ID")
    types.info = sdk.find_type_definition("ace.voxel.cVoxelBufferBase.DATA_INFO")
    types.slot = sdk.find_type_definition("System.UInt64")
    types.single = sdk.find_type_definition("System.Nullable`1<System.Single>")
    types.int = sdk.find_type_definition("System.Nullable`1<System.Int32>")
    types.uint = sdk.find_type_definition("System.Nullable`1<System.UInt32>")
    if not (ended and types.action and types.info and types.slot and types.single and types.int and types.uint) then
        return nil, "Missing Araketa reaction parameter"
    end

    for _, key in ipairs({ "blend", "hash", "hunter", "normalize" }) do
        native[key] = sdk.find_type_definition(bindings[key][1]):get_method(api[key])
        if not native[key] then
            return nil, "Missing Araketa reaction method " .. key
        end
    end

    if not native.warp then
        local method = sdk.find_type_definition(bindings.warp[1]):get_method(api.warp)
        sdk.hook(method, warp)
        native.warp = method
    end

    native.mode = nullable(types.int, 3)
    native.zero = nullable(types.single, 0)
    native.first = nullable(types.uint, native.hash:call(nil, "Blend"))
    return true
end

return reaction
