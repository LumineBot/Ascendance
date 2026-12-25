local core = require("ascendance.core")
local refs = require("ascendance.enemy.refs")
local arrays = require("ascendance.enemy.arrays")
local components = require("ascendance.enemy.components")
local moves = require("ascendance.enemy.moves")
local data = require("ascendance.quest.araketa.data.actions")
local attack = require("ascendance.quest.araketa.enemy.attack_flags")
local destination = require("ascendance.quest.araketa.enemy.destination")
local speed = require("ascendance.quest.araketa.enemy.speed")
local actor = {}
local groups = {}
local spec, roster
local moving = core.enum("app.EnemyDef.ACT_ATTR", "MOVING")
local lead = core.enum("app.EnemyDef.AI_INTERRUPT_ID", "LEAD")
local chase = core.enum("app.EnemyDef.AI_INTERRUPT_ID", "LEAD_CHASE")
local escape = core.enum("app.EnemyDef.AI_STATE_ID", "ESCAPE")

local bindings = {
    em = { "app.cEnemyContextHolder", "get_Em()" },
    area = { "app.cEmAIStateManager", "get_IsAreaMoveState()" },
    interrupt = { "app.cEmAIStateManager", "isExistInterrupt(app.EnemyDef.AI_INTERRUPT_ID, System.Boolean)" },
    current = { "app.cEmAIStateManager", "get_CurrentAIStateID()" },
    next = { "app.cEmAIStateManager", "get_NextAIStateID()" },
    finish = { "app.EmCommonAction.cMoveNaviBase", "get_MoveFinishComp()" },
    height = { "app.EmCommonActionComponent.acMoveFinish", "set_IsCheckArrivalXZWithY(System.Boolean)" },
    motion = { "app.cMotionSetIDBase", "setMotion(app.cCharacterActionSupporter, System.Int32)" },
    controller = { "app.CharacterBase", "get_BaseActionController()" },
    attribute = { "app.cEnemyActionBase", "onAttr(app.EnemyDef.ACT_ATTR)" },
    check = { "app.cEnemyActionBase", "isAttr(app.EnemyDef.ACT_ATTR)" },
}

local api = core.api(bindings)

local function items(list, index)
    assert(list and index >= 0 and index < list:get_field("_size"), "Missing Araketa branch index")
    return list:get_field("_items")
end

-- 0x74804e8 records the index before enter runs any components at 0x776e387.
local function enter(behavior, _, row, action)
    local state = behavior.actors[row.id]
    local controller = action:get_field("_Character"):call(api.controller)
    local categories = controller:get_field("_LatestBranchedParamIndex")
    local branches = arrays.entry(items(categories, row.category), row.category)
    local index = arrays.value(items(branches, row.id), row.id)
    assert(index >= -1 and index < row.branchCount, "Invalid Araketa action branch")
    state.branch = index
end

local branch = { method = { "app.cCharacterActionBase", "enter()" }, pre = enter }

local function beforeMotion(args)
    local entry = next(groups) and groups[sdk.to_int64(args[2])]
    if not entry then
        return
    end

    local state, behavior = entry.state, entry.behavior
    local ok, why = pcall(state.beforeMotion, behavior, state, entry.group)
    if not ok then
        behavior.services.ai.fail(behavior, why)
    end
end

local function register(behavior, state, group)
    local address = group:get_address()
    assert(not groups[address] and state.beforeMotion, "Invalid Araketa motion owner")
    local entry = { state = state, behavior = behavior, group = group }
    groups[address] = entry
    behavior.motionGroups[address] = entry
end

local function bind(behavior, action, row, state)
    local values = {}
    state.actor, state.branch = values, -1

    for key, value in pairs(row.initial or {}) do
        if type(value) == "table" then
            values[key] = Vector3f.new(value.x, value.y, value.z)
        else
            values[key] = value
        end
    end

    for key, name in pairs(row.bind or {}) do
        values[key] = assert(components.find(state.list, name), key)
    end

    for key, name in pairs(row.refs or {}) do
        local object = assert(state.refs[name], key)
        behavior.motionRefs[#behavior.motionRefs + 1] = refs.hold(object)
        values[key] = object
    end

    if row.moving then
        action:call(api.attribute, moving)
        assert(action:call(api.check, moving))
    end

    if row.escapeDash then
        behavior.dashActions[action:get_address()] = true
    end

    if row.bindSingle then
        local play = action:get_field("<Mot>k__BackingField")
        local group = assert(action:get_field("<MotionGroupSetID>k__BackingField"))
        play:set_field("<MotionSetID>k__BackingField", group)
        assert(core.same(play:get_field("<MotionSetID>k__BackingField"), group))
    end

    if row.clearTurn then
        assert(action:get_type_definition():is_a("app.EmCommonAction.cMoveNaviBase"))
        local turn = action:get_field("_MoveStartComp")
        assert(turn:get_type_definition():is_a("app.EmCommonActionComponent.acMoveRotMotionController"))
        turn:call(state.api.turn, nil)
        assert(not turn:get_field("_MotionSetID"))
    end

    if row.special ~= nil then
        attack.initialize(behavior, row, state)
    end

    if row.argumentOffset then
        destination.initialize(behavior, row, state)
    end
end

local function setup(behavior, action, row, state)
    if not behavior.actors then
        behavior.actors, behavior.motionGroups, behavior.motionRefs, behavior.dashActions = {}, {}, {}, {}
    end

    assert(not behavior.actors[row.id], "Duplicate Araketa action")
    behavior.actors[row.id] = state

    bind(behavior, action, row, state)
    local module = roster.byId[row.id]
    if module and module.initialize then
        assert(module.initialize(behavior, action, row, state.list, state))
    end

    if state.beforeMotionGroup then
        register(behavior, state, state.beforeMotionGroup)
    end

    for _, group in ipairs(state.beforeMotionGroups or {}) do
        register(behavior, state, group)
    end

    return true
end

local function empty(name)
    return ValueType.new(sdk.find_type_definition(name))
end

-- Pooled actions run .ctor() in place. Interrupted exits can leave 0x206, 0x218 and 0x310 set.
local function recycle(action)
    local td = action:get_type_definition()
    action:set_field("_UniqueAttrBit", 0)

    if td:is_a("app.EmCommonAction.cMoveNaviBase") then
        action:set_field("<IsStrictArrival>k__BackingField", false)
        action:set_field("<IsStrictArrivalChanged>k__BackingField", false)
        action:set_field("_IsInterruption_GroupLife", false)
        action:set_field("_FinishStartRot", false)
        action:set_field("_TinyNagamono", nil)
        action:set_field("_RetryFixedRouteStartNodeTemp", empty("System.Nullable`1<System.Int32>"))

        if td:is_a("app.EmCommonAction.cMoveNaviFlyBase") then
            action:set_field("_FlyNagamono", nil)
            action:set_field("_GroundPos", empty("System.Nullable`1<via.vec3>"))
            action:set_field("_convertDirection", empty("System.Nullable`1<via.vec3>"))
            action:set_field("<IsForceEnableAvoidAdjuster>k__BackingField", empty("System.Nullable`1<System.Boolean>"))

            if td:is_a("app.EmCommonAction.cMoveNaviFlyDyingBase") then
                action:set_field("_IsPlaingDyingVariation", false)
            end
        end
    elseif td:is_a("app.EmCommonAction.cCommonFallBase") then
        action:set_field("_StopConditions", nil)
        action:set_field("<OverwriteDamageStartPos>k__BackingField", empty("System.Nullable`1<via.vec3>"))
        action:set_field("<BranchedParamIndex>k__BackingField", empty("System.Nullable`1<System.Int32>"))
    elseif td:is_a("app.EmCommonAction.cLandingBase") then
        action:set_field("_State", 0)
    end
end

local function teardown(behavior, action, row)
    if row.virtuals and #row.virtuals > 0 then
        recycle(action)
    end

    if not behavior.actors then
        return
    end

    for address, entry in pairs(behavior.motionGroups) do
        if groups[address] == entry then
            groups[address] = nil
        end
    end

    local failure

    for _, module in ipairs(roster.modules) do
        if module.retire then
            local ok, why = pcall(module.retire, behavior)
            if not ok then
                failure = failure or why
            end
        end
    end

    destination.retire(behavior)
    attack.retire(behavior)

    for i = #behavior.motionRefs, 1, -1 do
        refs.drop(behavior.motionRefs[i])
    end

    behavior.actors, behavior.motionGroups, behavior.motionRefs, behavior.dashActions = nil, nil, nil, nil

    if failure then
        error(failure)
    end
end

local function escapeDash(behavior, action)
    local dash = behavior.dashActions
    return dash and dash[action:get_address()] == true
end

function actor.attach(behavior)
    assert(spec and not behavior.onMoveSetup and not behavior.actors)
    behavior.onMoveSetup, behavior.onMoveTeardown = setup, teardown
    behavior.escapeDash = escapeDash
    return behavior
end

function actor.resolve(behavior, id, guid)
    local row = data.rows[id + 1]
    if row and row.id == id and guid == row.guid and not row.unavailable and behavior.actors and behavior.actors[id] then
        return { category = row.category, index = row.id }
    end
end

-- 0xbb2087 clears the 15-unit height check for the rest of this action's lifetime.
local function arrival(behavior, _, _, action)
    local ai = behavior.holder:call(api.em):get_field("AIStateManager")

    if not ai:call(api.area) and not ai:call(api.interrupt, lead, true) and not ai:call(api.interrupt, chase, true)
        and ai:call(api.next) ~= escape and ai:call(api.current) ~= escape then
        action:call(api.finish):call(api.height, false)
    end
end

local function navigation(hooks)
    for i, hook in ipairs(hooks) do
        if hook.method[2] == "doEnter()" then
            hooks[i] = {
                method = hook.method,
                pre = function(...)
                    local result = hook.pre and hook.pre(...)

                    if not result then
                        arrival(...)
                    end

                    return result
                end,
                post = hook.post,
            }

            return
        end
    end

    hooks[#hooks + 1] = { method = { "app.EmCommonAction.cMoveNaviBase", "doEnter()" }, pre = arrival }
end

local function callbacks(row, module)
    local hooks = {}

    if row.branchCount and row.branchCount > 0 then
        hooks[#hooks + 1] = branch
    end

    if row.scaleAdjustedMotion == false then
        hooks[#hooks + 1] = speed.virtual
    end

    if row.special ~= nil then
        hooks[#hooks + 1] = attack.virtual
    end

    if module.virtuals then
        for _, hook in ipairs(module.virtuals(row.id)) do
            hooks[#hooks + 1] = hook
        end
    end

    for _, name in ipairs(row.components) do
        if name == "app.EmCommonActionComponent.acMoveNaviFinish" then
            navigation(hooks)
            break
        end
    end

    return hooks
end

local function prepare(id, ranges)
    for key in pairs(bindings) do
        assert(api[key], "Missing Araketa action binding " .. key)
    end

    assert(lead and chase and escape and moving and sdk.find_type_definition("ace.cActionController"):get_field("_LatestBranchedParamIndex"))
    assert(#data.rows == 254 and attack.prepare())
    assert(speed.prepare())
    assert(destination.prepare())
    local map, overrides, modules, ready = {}, {}, {}, {}

    for _, range in ipairs(ranges) do
        local first, last, module = table.unpack(range)
        assert(module and first >= 0 and first <= last and last < #data.rows)

        if not ready[module] then
            if module.prepare then
                assert(module.prepare())
            end

            modules[#modules + 1] = module
            ready[module] = true
        end

        for index = first, last do
            assert(not map[index])
            map[index] = module
        end
    end

    for i, row in ipairs(data.rows) do
        assert(row.id == i - 1 and map[row.id], "Missing Araketa action " .. row.id)
        overrides[row.id] = callbacks(row, map[row.id])
    end

    local prepared = moves.spec(id, overrides, data)
    core.shared_pre(bindings.motion[1], api.motion, beforeMotion)
    roster = { byId = map, modules = modules }
    spec = prepared
    return spec
end

function actor.prepare(id, ranges)
    if spec then
        if spec.id ~= id then
            return nil, "Araketa action identity changed"
        end

        return spec
    end

    local ok, result = pcall(prepare, id, ranges)
    if not ok then
        return nil, result
    end

    return result
end

return actor
