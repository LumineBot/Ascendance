local core = require("ascendance.core")
local refs = require("ascendance.eyrie.refs")
local myenmao = require("ascendance.eyrie.enemy.myenmao")
local prey = {}

local API = core.api {
    actor = { "app.cEnemyExtendBase", "get_Character()" },
    holder = { "app.cEnemyExtendBase", "get_Context()" },
    context = { "app.cEnemyContextHolder", "get_Em()" },
    unique = { "app.cEmModuleUnique", "get_ContextUnique()" },
    roost = { "app.cEm1154_00ContextUnique", "get_RoostState()" },
    controller = { "app.CharacterBase", "get_BaseActionController()" },
    action = { "ace.cActionController", "getAction(System.Int32, System.Int32)" },
    current = { "app.EnemyCharacter", "getCurrentAction()" },
    attach = { "app.CharacterBase", "<buildAction>b__258_0(app.cCharacterActionBase)" },
    components = { "app.AppActionUtil.cActionParamEditableArray`1<app.cCharacterActionComponentBase>", "get_DataArray()" },
    add_component = { "app.AppActionUtil.cActionParamEditableArray`1<app.cCharacterActionComponentBase>", "add(app.cCharacterActionComponentBase)" },
    init_fly = { "app.EmCommonActionComponent.acFlySetting", ".ctor()" },
    group = { "app.EmCommonAction.cGroupSingleBase", "get_MotionGroupSetID()" },
    set_group = { "app.cMotionGroupSetID_Single", "set_ID(System.UInt64)" },
    init_group = { "app.cMotionGroupSetID_Single", ".ctor(System.UInt64, System.Boolean, System.Boolean)" },
    init_set = { "app.cMotionSetID_Single", ".ctor(System.UInt32)" },
    end_motion = { "app.EmCommonAction.IHasDieEndMotion", "get_EndMot()" },
    set_motion = { "app.CharacterCommonActionComponent.acPlayMotion", "set_MotionSetID(app.cMotionSetIDBase)" },
    known = { "System.Collections.Generic.Dictionary`2<System.Int32,System.Collections.Generic.List`1<System.UInt64>>", "ContainsKey(System.Int32)" },
    add_motion = { "app.EmCommonActionComponent.acSyncClientParamHolder", "addMotion(app.EnemyDef.ID, System.Collections.Generic.List`1<System.UInt64>)" },
    init_list = { "System.Collections.Generic.List`1<System.UInt64>", ".ctor()" },
    add = { "System.Collections.Generic.List`1<System.UInt64>", "Add(System.UInt64)" },
    loop = { "app.EmCommonAction.cLoopTimeBase", "get_Loop()" },
    loop_end = { "app.EmCommonActionComponent.acLoopTime", "set_EndMotionSetID(app.cMotionSetIDBase)" },
    stop_timer = { "app.CharacterCommonActionComponent.acLoopTimeBase", "requestTimerStop()" },
    predators = { "app.cEmModulePredator", "get_PredatorList()" },
    count = { "System.Collections.Generic.List`1<app.cEmModuleRefEm.cRefInfo>", "get_Count()" },
    item = { "System.Collections.Generic.List`1<app.cEmModuleRefEm.cRefInfo>", "get_Item(System.Int32)" },
    valid = { "app.cEmModuleRefEm.cRefInfo", "get_Valid()" },
    motion = { "app.EmCommonAction.cPlayMotionBase", "get_Mot()" },
    ended = { "app.cCharacterActionComponentBase", "get_IsEnd()" },
    finish = { "app.cCharacterActionComponentBase", "set_IsEnd(System.Boolean)" },
    object = { "via.Component", "get_GameObject()" },
    delta = { "via.Component", "get_DeltaTime()" },
    transform = { "via.GameObject", "get_Transform()" },
    position = { "via.Transform", "get_Position()" },
    place = { "via.Transform", "set_Position(via.vec3)" },
    voxels = { "app.VoxelManager2", "get_VoxelDataManager()" },
    ground = { "app.VoxelDataManager", "getDataInfoEmAuto(ace.voxel.cVoxelBufferBase.DATA_INFO, app.cEnemyContextHolder, via.vec3, System.Boolean, System.Func`2<ace.voxel.cVoxelBufferBase.DATA_INFO,System.Boolean>, System.Nullable`1<System.Single>, System.Nullable`1<System.Single>)" },
}

local EM1154 = core.enum("app.EnemyDef.ID", "EM1154_00_0")
local FLY_SETTING = "app.EmCommonActionComponent.acFlySetting"
local RISE, EATEN = 75, 81

-- The rows are beta actions 62 to 69 plus 13. Motions from the Em1166_00Action constructors,
-- 0xab2e70, 0xf9a020, 0xfa88c0, 0xfb5210, 0xfbe410, 0xfc6f60 and 0xfd0540. Id -1 plays nothing (0x20d310).
local HOVER = 0x1d2331fbabcb
local LIFT, CARRY = 0x54b9e217a3cc, 0x5797a9973834
local EATEN_END = 0x5d98c288204d

local HELD = {
    [76] = {
        motions = { 0x54b4914b12fd, 0x54b4914b12fd },
        finish = -1,
        fly = true,
    },
    [77] = {
        motions = { 0x5db679899329, 0x5db679899329 },
        finish = -1,
        fly = true,
    },
    [78] = {
        motions = { LIFT, LIFT },
        finish = 0x3e5efec74009,
    },
    [79] = {
        motions = { LIFT, LIFT, CARRY, LIFT, LIFT, CARRY },
        finish = CARRY,
    },
    [80] = {
        motions = { CARRY, CARRY },
        finish = CARRY,
    },
    [EATEN] = {
        motions = { 0x550751ec85cd, 0x581259ca6486, 0x550751ec85cd, 0x581259ca6486 },
        single = 0x5007,
        loop = EATEN_END,
    },
    [82] = {
        motions = { EATEN_END, EATEN_END },
        single = 0x5007,
    },
}

local birds, hunter = {}, nil

local function reference(value)
    local address = value:address()
    return type(address) == "number" and sdk.to_ptr(address) or address
end

local function motion_group(id)
    local group = sdk.create_instance("app.cMotionGroupSetID_Single")
    group:call(API.init_group, id, false, false)
    return group
end

local function motion_set(id)
    local single = sdk.create_instance("app.cMotionSetID_Single")
    single:call(API.init_set, id)
    return single
end

local function has_fly(action)
    local list = action:get_field("_ActionComponentArray"):call(API.components)

    for i = 0, refs.length(list) - 1 do
        if refs.entry(list, i):get_type_definition():is_a(FLY_SETTING) then
            return true
        end
    end

    return false
end

-- The base actions lack acFlySetting in both catch rows. b__258_0 (0x4961a60) binds the added component.
local function add_fly(actor, action)
    if has_fly(action) then
        return
    end

    local component = sdk.create_instance(FLY_SETTING)
    component:call(API.init_fly)
    action:get_field("_ActionComponentArray"):call(API.add_component, component)
    actor:call(API.attach, action)
    assert(has_fly(action))
end

local function equip(actor)
    local controller = actor:call(API.controller)
    local actions = {}

    for index = RISE, 82 do
        actions[index] = assert(controller:call(API.action, index, 0), "missing Myenmao action")
    end

    for index, row in pairs(HELD) do
        local action = actions[index]
        local sync = action:get_field("_AcSyncParam")

        -- addMotion throws on a second entry (0x5944850). A script reset keeps the actions.
        if not sync:get_field("_MotionDict"):call(API.known, hunter) then
            local list = sdk.create_instance("System.Collections.Generic.List`1<System.UInt64>")
            list:call(API.init_list)

            for _, id in ipairs(row.motions) do
                list:call(API.add, id)
            end

            sync:call(API.add_motion, hunter, list)
        end

        sync:set_field("_DefaultClientEmID", hunter)
        action:call(API.end_motion):call(API.set_motion, row.single and motion_set(row.single) or motion_group(row.finish))

        if row.loop then
            action:call(API.loop):call(API.loop_end, motion_group(row.loop))
        end

        if row.fly then
            add_fly(actor, action)
        end
    end

    actions[RISE]:call(API.group):call(API.set_group, HOVER)
    return { rise = actions[RISE]:get_address(), eaten = actions[EATEN]:get_address() }
end

-- cSetDestPreyEm0167.onExecute 0x5e037d0, height 4.0 from the PREY_READY table.
local function above(holder, position)
    local manager = sdk.get_managed_singleton("app.VoxelManager2")
    manager = manager and manager:call(API.voxels)
    local height = position.y

    if manager then
        local cell = ValueType.new(sdk.find_type_definition("ace.voxel.cVoxelBufferBase.DATA_INFO"))
        local filter = ValueType.new(sdk.find_type_definition("System.UInt64"))
        local none = ValueType.new(sdk.find_type_definition("System.Nullable`1<System.Single>"))
        filter:write_qword(0, 0)

        if not manager:call(API.ground, reference(cell), holder, position, true, reference(filter), none, none) then
            return
        end

        height = cell:get_field("_Pos").y
    end

    return Vector3f.new(position.x, height + 4, position.z)
end

local function stop(bird)
    if bird.motion then
        bird.motion:call(API.finish, true)
    end

    bird.motion, bird.target, bird.way = nil, nil, nil
end

-- cPreyBeforeMove.doUpdate 0xfb4bb0. Speed 3 and arrival 0.1 from em1166_00_actionparam.
local function rise(bird, holder, actor, action)
    local motion = action:call(API.motion)
    if motion:call(API.ended) then
        return
    end

    bird.motion = motion

    local transform = actor:call(API.object):call(API.transform)
    local position = transform:call(API.position)
    local target = bird.target or above(holder, position)
    if not target then
        stop(bird)
        return
    end

    local x, y, z = target.x - position.x, target.y - position.y, target.z - position.z
    local distance = math.sqrt(x * x + y * y + z * z)
    if distance >= 2 ^ -23 then
        x, y, z = x / distance, y / distance, z / distance
    end

    local way = bird.way or { x, y, z }
    if distance <= 0.1 or x * way[1] + y * way[2] + z * way[3] < 0 then
        stop(bird)
        return
    end

    bird.target, bird.way = target, way
    local step = 3 * actor:call(API.delta) / 60
    transform:call(API.place, Vector3f.new(position.x + x * step, position.y + y * step, position.z + z * step))
end

-- cPreyEaten.doUpdate 0xfc6ef0 loops until its predator lets go.
local function eaten(holder, action)
    local list = holder:call(API.context):get_field("Predator"):call(API.predators)

    for i = 0, list:call(API.count) - 1 do
        if list:call(API.item, i):call(API.valid) then
            action:call(API.loop):call(API.stop_timer)
            return
        end
    end
end

function prey.forget(owner)
    local holder = owner:call(API.holder)
    if holder then
        birds[holder:get_address()] = nil
    end
end

-- The rise loops without its script.
local function release()
    for _, bird in pairs(birds) do
        if bird then
            core.guard("Eyrie Myenmao release", stop, bird)
        end
    end
end

function prey.reset()
    release()
    birds = {}
end

function prey.wanted()
    return hunter ~= nil
end

function prey.update(owner)
    local holder = owner:call(API.holder)
    local actor = owner:call(API.actor)
    if not holder or not actor then
        return
    end

    local key = holder:get_address()
    local bird = birds[key]
    if bird == nil then
        bird = core.guard("Eyrie Myenmao actions", equip, actor) or false
        birds[key] = bird
    end

    if not bird then
        return
    end

    local action = actor:call(API.current)
    local id = action and action:get_address()
    if id == bird.rise then
        rise(bird, holder, actor, action)
        return
    end

    bird.motion, bird.target, bird.way = nil, nil, nil

    if id == bird.eaten then
        eaten(holder, action)
    end
end

-- Host roost states 1 to 5 cover ROOST_START, ROOST and ROOST_END, which the beta refuses at 0x7ab453.
function prey.provide(predator, active)
    hunter = predator

    local provider = {
        id = EM1154,
        predator = predator,
        busy = myenmao.busy,
        owns = function(holder)
            local bird = birds[holder:get_address()]
            return bird ~= nil and bird ~= false and active()
        end,
        roosting = function(holder)
            return holder:call(API.context):get_field("Unique"):call(API.unique):call(API.roost) ~= 0
        end,
        release = release,
        close = function()
            release()
            myenmao.hunted(nil)
            hunter = nil
        end,
    }

    myenmao.hunted(provider)
    return provider
end

return prey
