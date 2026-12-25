local core = require("ascendance.core")
local slinger = require("ascendance.quest.common.support.slinger")
local arrays = require("ascendance.enemy.arrays")
local rush = {}

local bindings = {
    enter = { "app.NpcStreakEffects.cHunterActionBase", "effectEnter()" },
    update = { "app.NpcStreakEffects.cHunterActionBase", "effect()" },
    done = { "app.NpcStreakEffects.cLanceAttack_Rush", "checkIsActionEnd()" },
    clear = { "app.mcNpcStreakUpdater.cNpcStreakEffectUpdater", "clear()" },
    current = { "app.NpcStreakEffects.cHunterActionBase", "getCurActionID(System.Boolean)" },
    ended = { "app.NpcStreakEffects.cHunterActionBase", "isActionEnd(System.Boolean)" },
    param = { "app.NpcStreakEffects.cLanceAttack_Rush", "get_Param()" },
    mode = { "app.NpcStreakEffects.cLanceAttack_Rush_Param", "get_EndConditionType()" },
    action = { "app.user_data.NpcStreakActionData", "get_ActionEffectParam()" },
    value = { "app.user_data.NpcStreakActionData.cNpcStreakEffectHolder", "get_Param()" },
    access = { "app.cNpcStreakEffect", "get_Access()" },
    entity = { "app.cNpcStreakEffect", "get_HunterEntity()" },
    npc = { "app.NpcAccessor", "get_NpcCore()" },
    controller = { "app.NpcAccessor", "get_PartnerController()" },
    streak = { "app.NpcPartnerController", "get_StreakUpdater()" },
    interrupt = { "app.mcNpcStreakUpdater", "get_TerminationRequest()" },
    detect = { "app.NpcCharacterCore", "get_AttackDetectHolder()" },
    result = { "app.mcNpcAttackDetectHolder", "get_AreaResult()" },
    threat = { "app.mcNpcAttackDetectHolder.cAttackAreaResult", "isDetect(System.Boolean, System.Boolean, System.Boolean)" },
    keep = { "app.cNpcEntityExtendHunter", "enableKeepCommand(app.PlayerCommand.TYPE)" },
    cancel = { "app.cNpcEntityExtendHunter", "enableCancelCommand(app.PlayerCommand.TYPE)" },
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    delta = { "via.Component", "get_DeltaTime()" },
}

local api = core.api(bindings)
local hunter = core.enum("app.NpcDef.ID", "NPC112_00_021")
local weapon = core.enum("app.HunterDef.ACTION_CATEGORY", "WEAPON")
local charge = core.enum("app.Wp06Action.ID", "RUSH")
local keep = core.enum("app.PlayerCommand.TYPE", "KEEP_ATTACK_SP")
local cancel = core.enum("app.PlayerCommand.TYPE", "DODGE_NEUTRAL")
local running = core.enum("app.cNpcStreakEffect.EFFECT_STATE", "CONTINUE")
local stopped = core.enum("app.cNpcStreakEffect.EFFECT_STATE", "TERMINATED")
local hooks, active = {}, {}

local function float(value)
    return (string.unpack("<f", string.pack("<f", value)))
end

local tick = float(1 / 60)

local function match(effect)
    if effect and effect:get_type_definition():get_full_name() == bindings.done[1] then
        local param = effect:call(api.param)
        local access = param and effect:call(api.access)
        local actor = slinger.actor(access)
        local state = actor and actor.id == hunter and active[actor.row]
        local spec = state and state.params[param:get_address()]
        if spec and core.same(spec.param, param) then
            return spec, actor, state, access
        end
    end
end

local function ended(effect)
    if effect:call(api.ended, true) then
        return true
    end

    local current = effect:call(api.current, true)
    local start = effect:get_field("_CompareActionID")
    return current:get_field("_Category") ~= start:get_field("_Category")
        or current:get_field("_Index") ~= start:get_field("_Index")
end

-- Beta 0xfd5de0 separates the charge loop from the initial action request.
local function update(effect, access, timer)
    local id = effect:call(api.current, true)
    if not timer or id:get_field("_Category") ~= weapon or id:get_field("_Index") ~= charge then
        return stopped
    end

    local delta = access:call(api.object):call(api.transform):call(api.delta)
    timer.elapsed = float(timer.elapsed + float(delta * tick))
    if timer.elapsed >= 10 then
        return stopped
    end

    local area = access:call(api.npc):call(api.detect):call(api.result)
    if area:call(api.threat, false, false, false) then
        effect:call(api.entity):call(api.keep, keep)
    end

    return running
end

local function before(args, key)
    if not next(active) then
        return
    end

    local effect = sdk.to_managed_object(args[2])

    if key == "clear" then
        local effects = effect:get_field("_EffectUpdater")
        effect = effects and arrays.length(effects) > 0 and arrays.entry(effects, 0)
    end

    local spec, actor, state, access = match(effect)
    if not spec or spec.start ~= (key == "done") then
        return
    end

    local saved = thread.get_hook_storage()
    saved.rush = actor.row
    actor.row.depth = actor.row.depth + 1

    if key == "done" then
        saved.result = ended(effect) and 1 or 0
    elseif key == "enter" then
        state.loops[actor] = { address = effect:get_address(), elapsed = 0 }
    else
        local timer = state.loops[actor]
        if timer and timer.address ~= effect:get_address() then
            timer = nil
        end

        if key == "clear" then
            if timer then
                state.loops[actor] = nil
                local updater = access:call(api.controller):call(api.streak)
                if updater:call(api.interrupt) then
                    effect:call(api.entity):call(api.cancel, cancel)
                end
            end

            return
        end

        saved.result = update(effect, access, timer)
    end

    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function after(value)
    local saved = thread.get_hook_storage()
    if saved.rush then
        saved.rush.depth = saved.rush.depth - 1

        if saved.result ~= nil then
            return sdk.to_ptr(saved.result)
        end
    end

    return value
end

function rush.install()
    assert(hunter and weapon and charge and keep and cancel and running and stopped)

    for key in pairs(bindings) do
        assert(api[key], "Missing Support Hunter charge " .. key)
    end

    for _, key in ipairs({ "done", "enter", "update", "clear" }) do
        if not hooks[key] then
            local method = assert(sdk.find_type_definition(bindings[key][1]):get_method(api[key]))
            sdk.hook(method, function(args) return core.guard("Support Hunter charge", before, args, key) end, after)
            hooks[key] = true
        end
    end

    return true
end

function rush.prepare(row, inputs)
    assert(hooks.clear and not active[row])
    local state = { params = {}, loops = setmetatable({}, { __mode = "k" }) }

    for _, key in ipairs({ "rushstart", "rushing" }) do
        for i, suffix in ipairs({ "", "core" }) do
            local name = "cbtwp06_" .. key .. suffix .. "_streakaction"
            local param = inputs[name]:call(api.action):call(api.value)
            assert(param:get_type_definition():is_a(bindings.mode[1]) and param:call(api.mode) == i - 1, name)
            local address = param:get_address()
            assert(not state.params[address], name)
            state.params[address] = { param = param, start = key == "rushstart" }
        end
    end

    active[row] = state
    return true
end

function rush.cleanup(row)
    if row.depth ~= 0 then
        return false
    end

    active[row] = nil
    return true
end

return rush
