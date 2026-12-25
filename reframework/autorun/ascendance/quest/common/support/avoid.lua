local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local slinger = require("ascendance.quest.common.support.slinger")
local states, scopes, hooks = {}, {}, {}
local areaType = "app.mcNpcAttackDetectHolder.cAttackAreaResult"
local conditionType = "app.NpcAITableConditions.cDetectAttackArea"

local api = core.api {
    evaluate = { "app.NpcAITableConditions.cDetectAttackArea", "doEvaluate()" },
    distance = { "app.mcNpcAttackDetectHolder.cAttackAreaResult", "checkDetectDistance(via.vec3, System.Single, System.Single)" },
    access = { "app.cNpcAITableCondition", "get_Access()" },
    param = { "app.NpcAITableConditions.cDetectAttackArea", "get_Param()" },
    core = { "app.NpcAccessor", "get_NpcCore()" },
    detect = { "app.NpcCharacterCore", "get_AttackDetectHolder()" },
    area = { "app.mcNpcAttackDetectHolder", "get_AreaResult()" },
    conditions = { "app.user_data.NpcAITableData", "get_ConditionParams()" },
    value = { "app.user_data.NpcAITableData.cNpcAITableConditionHolder", "get_Param()" },
    avoid = { "app.NpcAITableConditions.cDetectAttackArea_Param", "get_WhereNeedAvoid()" },
    jump = { "app.NpcAITableConditions.cDetectAttackArea_Param", "get_ReactJumpDodge()" },
}

local function begin(args)
    if not next(states) then
        return
    end

    local frame, ctx = thread.get_hook_storage(), sdk.to_int64(args[1])
    frame.ctx, frame.previous = ctx, scopes[ctx]
    scopes[ctx] = frame
    local condition = sdk.to_managed_object(args[2])
    local access = condition:call(api.access)
    local actor = slinger.actor(access)
    local state = actor and states[actor.row]
    local param = state and state[actor.id]
    if not param or not core.same(param, condition:call(api.param)) then
        return
    end

    local npc = access:call(api.core)
    local holder = npc and npc:call(api.detect)
    local area = holder and holder:call(api.area)
    if area and core.same(area:get_field("_Access"), access) then
        frame.actor, frame.access, frame.area = actor, access, area:get_address()
        actor.row.depth = actor.row.depth + 1
    end
end

local function finish(result)
    local frame = thread.get_hook_storage()
    if frame.ctx then
        scopes[frame.ctx] = frame.previous
    end

    if frame.actor then
        local row = frame.actor.row
        row.depth = row.depth - 1
    end

    return result
end

-- Beta 0x7202ff uses -1 for the distance check when OnlyFrameDodge is false.
local function distance(args)
    if not next(scopes) then
        return
    end

    local frame = scopes[sdk.to_int64(args[1])]
    if frame and frame.area == sdk.to_int64(args[2]) and sdk.to_float(args[5]) == 2.0
        and slinger.actor(frame.access) == frame.actor then
        args[5] = sdk.float_to_ptr(-1.0)
    end
end

local function install()
    if not hooks.evaluate then
        assert(api.access and api.param and api.core and api.detect and api.area)
        assert(api.conditions and api.value and api.avoid and api.jump)
        assert(thread.get_hook_storage and sdk.to_float and sdk.float_to_ptr)
        local check = assert(sdk.find_type_definition(areaType):get_method(assert(api.distance)))
        local evaluate = assert(sdk.find_type_definition(conditionType):get_method(assert(api.evaluate)))

        if not hooks.distance then
            sdk.hook(check, function(args) core.guard("Support Hunter distance", distance, args) end, nil)
            hooks.distance = true
        end

        sdk.hook(evaluate, function(args) core.guard("Support Hunter dodge", begin, args) end, finish)
        hooks.evaluate = true
    end

    return true
end

local function profile(id, key, index)
    local handler = { install = install }

    function handler.prepare(row, inputs)
        local entries = assert(inputs[key]):call(api.conditions)
        local item = assert(arrays.length(entries) > index and arrays.entry(entries, index))
        local param = assert(item:call(api.value))
        assert(param:get_type_definition():is_a("app.NpcAITableConditions.cDetectAttackArea_Param"))
        assert(id and param:call(api.avoid) and not param:call(api.jump))
        local state = states[row] or {}
        assert(not state[id])
        state[id] = param
        states[row] = state
        return true
    end

    function handler.cleanup(row)
        local state = states[row]
        if state then
            if row.depth ~= 0 then
                return false
            end

            state[id] = nil

            if not next(state) then
                states[row] = nil
            end
        end

        return true
    end

    return handler
end

return {
    hammer = profile(core.enum("app.NpcDef.ID", "NPC102_00_007"), "cbtwp04_areasway_aitableaction", 0),
    bowgun = profile(core.enum("app.NpcDef.ID", "NPC101_00_030"), "cbtwp12_areadodge_aitableaction", 2),
}
