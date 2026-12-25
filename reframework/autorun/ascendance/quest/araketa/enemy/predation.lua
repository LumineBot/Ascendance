local core = require("ascendance.core")
local movement = require("ascendance.quest.araketa.enemy.movement")
local predation = {}

local bindings = {
    context = { "app.cEnemyContextHolder", "get_Em()" },
    master = { "app.cEnemyContextHolder", "get_IsMaster()" },
    prey = { "app.cEmModulePredator", "get_Prey()" },
    pair = { "app.cEmModuleRefEm.cRefInfo", "getPairContext(app.TARGET_ACCESS_KEY)" },
    paired = { "app.cEmModuleRefEm.cRefInfo", "get_Valid()" },
    current = { "app.cEmModuleTarget", "getTarget(System.Boolean, app.cEmModuleTarget.TARGET_ORDER)" },
    clear = { "app.cEmModulePredator", "clearAllPreyDetail()" },
    params = { "app.EnemyCharacter", "get_ParamHolder()" },
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    position = { "via.Transform", "get_Position()" },
    support = { "app.cEnemyActionBase", "get_Supporter()" },
    face = { "app.cEnemyActionSupporter", "makeRotationToTarget(via.mat4)" },
    point = { "app.cCharacterActionDestination", "get_Position()" },
    move = { "app.EmCommonActionComponent.acPosAdjust", "begin(via.vec3, System.Nullable`1<System.Single>)" },
    rotate = { "app.EmCommonActionComponent.acRotAdjust", "begin(via.Quaternion, System.Nullable`1<System.Single>)" },
    begun = { "app.cCharacterActionComponentBase", "get_IsBegun()" },
    updateMove = { "app.EmCommonActionComponent.acPosAdjust", "update()" },
    updateRotate = { "app.EmCommonActionComponent.acRotAdjust", "update()" },
    target = { "app.TargetAccessKeyUtil", "getGameObject(app.TARGET_ACCESS_KEY)" },
    circle = { "app.EmCommonAction.cGimmickDetourBase", "makeAvoidCircle(via.GameObject, via.vec3, System.Single, System.Single)" },
    radian = { "app.EmCommonAction.cGimmickDetourBase", "get_Radian()" },
    setPoint = { "app.cCharacterActionDestination", "set_Position(System.Nullable`1<via.vec3>)" },
    setDestination = { "app.cCharacterActionSupporter", "set_Destination(app.cCharacterActionDestination)" },
    basic = { "app.EnemyParamHolder", "get_Basic()" },
    controller = { "app.CharacterBase", "get_BaseActionController()" },
    previous = { "ace.cActionController", "get_PrevAction()" },
    start = { "app.EmCommonAction.cMoveNaviBase", "get_MoveStartComp()" },
    finish = { "app.EmCommonAction.cMoveNaviBase", "get_MoveFinishComp()" },
    getLoop = { "app.EmCommonAction.cMoveNaviBase", "get_LoopMotionSetID()" },
    setLoop = { "app.EmCommonAction.cMoveNaviBase", "set_LoopMotionSetID(app.cMotionSetIDBase)" },
    getStart = { "app.EmCommonActionComponent.acMoveRotMotionController", "get_MotionSetID()" },
    setStart = { "app.EmCommonActionComponent.acMoveRotMotionController", "set_MotionSetID(app.cMotionSetIDBase)" },
    loop = { "app.EmCommonAction.IHasMoveMotion", "getLoopMotionSetID()" },
    initial = { "app.EmCommonAction.IHasMoveMotion", "getStartMotionSetID()" },
    speed = { "app.EmCommonAction.IHasMoveMotion", "getLoopMoveSpeed()" },
    distance = { "app.EmCommonActionComponent.acMoveFinish", "get_ArrivalDistance()" },
    arrival = { "app.EmCommonActionComponent.acMoveFinish", "overrideArraivalDistance(System.Single)" },
    init = { "System.Collections.Generic.List`1<via.vec3>", ".ctor()" },
    count = { "System.Collections.Generic.List`1<via.vec3>", "get_Count()" },
    item = { "System.Collections.Generic.List`1<via.vec3>", "get_Item(System.Int32)" },
    add = { "System.Collections.Generic.List`1<via.vec3>", "Add(via.vec3)" },
}

local api = core.api(bindings)
local first = core.enum("app.cEmModuleTarget.TARGET_ORDER", "FIRST")
local skip = core.enum("ace.ActionDef.ENTER_RESULT", "SKIP_UPDATE")

local types, native = {}, {}

local function reference(value)
    local address = value:address()
    return type(address) == "number" and sdk.to_ptr(address) or address
end

local function selected(behavior, row, action)
    local state = assert(behavior.actors[row.id])
    assert(core.same(state.action, action), "Wrong Araketa hunt action")
    return state.actor
end

local function partner(behavior, approach)
    local service = behavior.services.myenmao
    if not service then
        return
    end

    local em = behavior.holder:call(api.context)
    local predator = em:get_field("Predator")
    local prey = predator:call(api.prey)
    if prey and prey:call(api.paired) then
        if service.owns(prey:call(api.pair, em:get_field("ThisKey"))) then
            return predator
        end
    elseif approach and service.takeout(em:get_field("Target"):call(api.current, true, first)) then
        return predator
    end
end

local function scalar(value, at)
    return (string.unpack("<f", string.pack("<I4", value:read_dword(at) & 0xffffffff)))
end

local function axis(matrix, at)
    return Vector3f.new(scalar(matrix, at), scalar(matrix, at + 4), scalar(matrix, at + 8))
end

local function position(character)
    return character:call(api.object):call(api.transform):call(api.position)
end

-- 0x5fe74d0 offsets the destination along negative X and Z in the target basis.
local function approach(behavior, _, row, action)
    local actor = selected(behavior, row, action)
    local arg = behavior.holder:call(api.context):get_field("ActionArgument")
    local target = arg:get_field("Destination"):call(api.point)
    if not target:get_field("_HasValue") or not partner(behavior, true) then
        thread.get_hook_storage().skip = true
        return sdk.PreHookResult.SKIP_ORIGINAL
    end

    local matrix = ValueType.new(types.matrix)
    local rotation = action:call(api.support):call(api.face, reference(matrix))
    local point = target:get_field("_Value") - axis(matrix, 0) * 2.31 - axis(matrix, 32) * 18.18
    actor._PosAdjust:call(api.move, point - position(behavior.character), native.one)
    actor._RotAdjust:call(api.rotate, rotation, native.one)
end

local function entered(_, value)
    if thread.get_hook_storage().skip then
        return sdk.to_ptr(skip)
    end

    return value
end

local function advance(behavior, _, row, action)
    local actor = selected(behavior, row, action)
    if actor._PosAdjust:call(api.begun) then
        actor._PosAdjust:call(api.updateMove)
    end

    if actor._RotAdjust:call(api.begun) then
        actor._RotAdjust:call(api.updateRotate)
    end
end

local function hold(behavior, _, row, action)
    selected(behavior, row, action)

    if partner(behavior) then
        behavior.member.IsFinishTakeOutHunt = true
    end
end

local function failed(behavior, _, row, action)
    selected(behavior, row, action)
    local prey = partner(behavior)
    if prey then
        prey:call(api.clear)
    end
end

local function float(value)
    return (string.unpack("<f", string.pack("<f", value)))
end

local function inherit(behavior, action, actor, radius)
    local previous = behavior.character:call(api.controller):call(api.previous)
    local start = action:call(api.start)
    actor._TempTurnSpeed = nil

    if previous and previous:get_type_definition():is_a("app.EmCommonAction.IHasMoveMotion") then
        actor._TempLoopMotion = action:call(api.getLoop)
        actor._TempStartMotion = start:call(api.getStart)
        action:call(api.setLoop, previous:call(api.loop))
        start:call(api.setStart, previous:call(api.initial))
        local speed = previous:call(api.speed)
        if speed:get_field("_HasValue") then
            local time = float(radius * 0.5 * float(math.pi) / speed:get_field("_Value"))
            local turn = action:get_field("_TurnSpeed")
            if float(180 / time) > turn then
                actor._TempTurnSpeed = turn
                action:set_field("_IsOverwriteTurnSpeed", true)
            end
        end
    else
        if actor._TempLoopMotion then
            action:call(api.setLoop, actor._TempLoopMotion)
        end

        if actor._TempStartMotion then
            start:call(api.setStart, actor._TempStartMotion)
        end
    end
end

local function lifted(behavior, action, route)
    local actor = behavior.character
    local height = actor:call(api.params):call(api.basic):get_field("_FlyCharacterControllerOffset")
    local amount = float(height + action:get_field("_FlyHeightOffset"))
    local current = position(actor).y
    local result = sdk.create_instance(bindings.init[1])
    result:call(api.init)

    for i = 0, route:call(api.count) - 1 do
        local pt = route:call(api.item, i)
        result:call(api.add, Vector3f.new(pt.x, current > pt.y and current or float(pt.y + amount), pt.z))
    end

    return result
end

-- The master branch at 0xda9d848 shares #123's obstacle data and circle check.
local function detour(behavior, _, row, action)
    local actor = selected(behavior, row, action)
    local em = behavior.holder:call(api.context)
    local arguments = em:get_field("ActionArgument")
    local target = arguments:get_field("SecondDestination"):call(api.point)
    if not target:get_field("_HasValue") then
        return
    end

    assert(behavior.holder:call(api.master), "Araketa fly detour requires the local owner")
    local obstacle = em:get_field("Obstacle")
    local object = native.target:call(nil, obstacle:get_field("GimmickDetourKey"))
    if not object or not object:call(api.transform) then
        return
    end

    local ground = behavior.actors[123].action
    assert(ground:call(api.radian) == actor["<Radian>k__BackingField"])
    local center, radius, radian = ValueType.new(types.vector), ValueType.new(types.single), ValueType.new(types.single)
    if not ground:call(api.circle, object, reference(center), reference(radius), reference(radian)) then
        return
    end

    local destination = arguments:get_field("Destination")
    destination:call(api.setPoint, target)
    action:call(api.support):call(api.setDestination, destination)
    action:set_field("DetourRoutePosList", lifted(behavior, action, obstacle:get_field("GimmickDetourRoute")))
    inherit(behavior, action, actor, scalar(radius, 0))
    local finish = action:call(api.finish)
    finish:call(api.arrival, finish:call(api.distance) * 0.5)
end

local enter = { "app.cCharacterActionBase", "doEnter()" }

local overrides = {
    [102] = {
        { method = enter, pre = approach, post = entered },
        { method = { "app.EmCommonAction.cMotionSequenceBase", "doUpdate()" }, pre = advance },
    },
    [103] = { { method = enter, pre = hold } },
    [104] = {
        { method = enter, pre = hold },
        { method = { "app.cCharacterActionBase", "doExit()" }, pre = failed },
    },
    [124] = { { method = { "app.EmCommonAction.cMoveNaviFlyBase", "doEnter()" }, pre = detour } },
}

function predation.virtuals(id)
    if id == 100 then
        return movement.virtuals(id)
    end

    return overrides[id] or {}
end

function predation.initialize(behavior, action, row, list, state)
    assert(row.id >= 100 and row.id <= 124)

    if row.id == 100 then
        return movement.initialize(behavior, action, row, list, state)
    end

    if row.id == 102 then
        assert(state.actor._PosAdjust and state.actor._RotAdjust)
    elseif row.id == 124 then
        assert(state.actor["<Radian>k__BackingField"] and state.actor._IsMakeRouteOnlyReplica)
    end

    return true
end

function predation.prepare()
    for key in pairs(bindings) do
        if not api[key] then
            return nil, "Missing Araketa predation binding " .. key
        end
    end

    types.single = sdk.find_type_definition("System.Single")
    types.vector = sdk.find_type_definition("via.vec3")
    types.matrix = sdk.find_type_definition("via.mat4")
    local optional = sdk.find_type_definition("System.Nullable`1<System.Single>")
    if not (types.single and types.vector and types.matrix and optional and first and skip) then
        return nil, "Missing Araketa predation parameter"
    end

    native.target = sdk.find_type_definition(bindings.target[1]):get_method(api.target)
    if not native.target then
        return nil, "Missing Araketa predation method target"
    end

    native.one = ValueType.new(optional)
    native.one:set_field("_HasValue", true)
    native.one:set_field("_Value", 1)
    return true
end

return predation
