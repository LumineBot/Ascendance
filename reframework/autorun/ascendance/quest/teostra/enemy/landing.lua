local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local landing = {}
local flights = {}

local bindings = {
    controller = { "app.CharacterBase", "get_BaseActionController()" },
    elapsed = { "app.cCharacterActionBase", "get_CharaElapsedSecond()" },
    state = { "app.EmCommonActionComponent.acCommonFall", "get_State()" },
    context = { "app.cEnemyActionSupporter", "get_Context()" },
    destination = { "app.cCharacterActionSupporter", "get_Destination()" },
    position = { "app.cCharacterActionDestination", "get_Position()" },
    target = { "app.cCharacterActionDestination", "set_Position(System.Nullable`1<via.vec3>)" },
    transform = { "via.GameObject", "get_Transform()" },
    world = { "via.Transform", "get_Position()" },
    move = { "via.Transform", "set_Position(via.vec3)" },
    initialize = { "ace.cEaseProgress", ".ctor()" },
    curve = { "ace.cEaseProgress", "set_EaseType(via.curve.EaseType)" },
    start = { "ace.cEaseProgress", "start(System.Single)" },
    tick = { "ace.cEaseProgress", "update(System.Single)" },
    progress = { "ace.cEaseProgress", "get_CurrentProgress()" },
}

local api = core.api(bindings)
local startToLoop = core.enum("app.EmCommonActionComponent.acCommonFall.STATE", "START_TO_LOOP")
local loop = core.enum("app.EmCommonActionComponent.acCommonFall.STATE", "LOOP")
local outSine = core.enum("via.curve.EaseType", "OutSine")

local function single(value)
    return (string.unpack("f", string.pack("f", value)))
end

local function squared(x, y, z)
    return single(single(single(x * x) + single(y * y)) + single(z * z))
end

local function direction(x, y, z)
    local length = single(math.sqrt(squared(x, y, z)))
    local inverse = length < 2 ^ -23 and 1 or single(1 / length)
    return Vector3f.new(x * inverse, y * inverse, z * inverse), length
end

local function offset(position, dir, distance)
    return Vector3f.new(position.x + single(dir.x * distance), position.y + single(dir.y * distance),
        position.z + single(dir.z * distance))
end

-- acFlyMove.setup 0x5dec3f0 uses the original distance for the speed choice.
local function destination(origin, target, params)
    local x, y, z = single(target.x - origin.x), single(target.y - origin.y), single(target.z - origin.z)
    local axis = direction(x, y, z)
    local goal = Vector3f.new(target.x + single(axis.x * params._TargetOffset), target.y,
        target.z + single(axis.z * params._TargetOffset))
    x, z = single(goal.x - origin.x), single(goal.z - origin.z)
    local base, dir, distance

    if goal.y > origin.y then
        base = origin
        distance = squared(x, y, z)
        local length
        dir, length = direction(x, single(single(origin.y - 20) - origin.y), z)
        goal = offset(base, dir, length)
    else
        base = Vector3f.new(origin.x, goal.y, origin.z)
        distance = squared(x, 0, z)
        dir = direction(x, 0, z)
    end

    if distance <= params.minMoveDistance ^ 2 then
        goal = offset(base, dir, params.minMoveDistance)
    elseif distance > params.maxMoveDistance ^ 2 then
        goal = offset(base, dir, params.maxMoveDistance)
    end

    local speed = distance > params.changeMoveSpeedRange ^ 2 and params.longRangeMoveSpeed or params.shortRangeMoveSpeed
    return goal, speed
end

local function items(list, index)
    assert(index >= 0 and index < list:get_field("_size"))
    return list:get_field("_items")
end

local function flight(behavior, row, action)
    local work = assert(flights[behavior])
    assert(work.action == action and work.row == row)
    return work
end

local function enter(behavior, _, row, action)
    local work = flight(behavior, row, action)
    local character = assert(action:get_field("<Chara>k__BackingField"))
    local controller = assert(character:call(api.controller))
    -- EnemyCharacter.doBaseActionEnter applies the branch at 0x944a00d, before doEnter.
    local applied = assert(controller:get_field("_LatestBranchedParamIndex"))
    local branches = arrays.entry(items(applied, row.category), row.category)
    local index = arrays.value(items(branches, row.id), row.id)
    work.params = assert(row.params[index], "Unknown landing branch")
    work.direction = nil
end

local function begin(work, action, transform)
    local supporter = assert(action:get_field("_Supporter"))
    local position = supporter:call(api.destination):call(api.position)
    assert(position:get_field("_HasValue"), "Missing landing destination")
    local target = Vector3f.new(position:read_float(16), position:read_float(20), position:read_float(24))
    local goal, speed = destination(transform:call(api.world), target, work.params)
    local context = supporter:call(api.context)
    local character = action:get_field("<Chara>k__BackingField")
    assert(character:get_type_definition():is_a("app.EnemyCharacter"))
    assert(character:get_field("_Context"):get_address() == context:get_address())
    local args = context:get_field("_Em"):get_field("ActionArgument")
    assert(args:get_type_definition():is_a("app.cEmModuleActionArgument"))
    args:get_field("Destination"):call(api.target, core.nullable_vec3(goal))

    -- 0x5dec594 starts the ease at zero. The MoveParam start speed is never read.
    work.ease:call(api.curve, outSine)
    work.ease:call(api.start, 0.4)
    work.speed = speed
    local origin = transform:call(api.world)
    work.direction = direction(single(goal.x - origin.x), single(goal.y - origin.y), single(goal.z - origin.z))
end

local function update(behavior, _, row, action)
    local work = flight(behavior, row, action)
    local state = work.fall:call(api.state)
    if state ~= startToLoop and state ~= loop then
        return
    end

    local transform = action:get_field("_SelfObject"):call(api.transform)

    if not work.direction then
        begin(work, action, transform)
        return
    end

    work.ease:call(api.tick, action:call(api.elapsed))
    local speed = single(work.speed * work.ease:call(api.progress))
    local origin = transform:call(api.world)
    local dt = action:call(api.elapsed)
    local dir = work.direction
    local velocity = Vector3f.new(dir.x * speed, dir.y * speed, dir.z * speed)
    transform:call(api.move, offset(origin, velocity, dt))
end

local function exit(behavior, value, row, action)
    local work = flight(behavior, row, action)
    work.direction, work.speed, work.params = nil, nil, nil
    return value
end

landing.virtuals = {
    { method = { "app.EmCommonAction.cCommonFallBase", "doEnter()" }, pre = enter },
    { method = { "app.EmCommonAction.cCommonFallBase", "doUpdate()" }, pre = update },
    { method = { "app.EmCommonAction.cCommonFallBase", "doExit()" }, post = exit },
}

function landing.setup(behavior, action, row, state)
    assert(not flights[behavior] and state.action == action)
    assert(row.id == 75 and row.category == 0 and row.guid == "ed7ab1db-6156-437a-bcb6-0857e271f38c")
    assert(row.params[-1].acFlyMove and row.params[0].acFlyMove)
    assert(action:get_type_definition():is_a("app.EmCommonAction.cCommonFallBase"))
    assert(startToLoop and loop and outSine)

    for key in pairs(bindings) do
        assert(api[key], "Missing landing method " .. key)
    end

    local fall = assert(action:get_field("<CommonFallComp>k__BackingField"))
    local ease = assert(sdk.create_instance("ace.cEaseProgress"))
    ease:call(api.initialize)
    flights[behavior] = { action = action, row = row, fall = fall, ease = ease:add_ref() }
    return true
end

function landing.teardown(behavior, action, row)
    if flights[behavior] then
        local work = flight(behavior, row, action)
        flights[behavior] = nil
        work.ease:release()
    end
end

return landing
