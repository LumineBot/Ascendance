local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local slinger = require("ascendance.quest.common.support.slinger")
local effectHook = require("ascendance.quest.common.support.effect")
local lance = {}

local methods = {
    desirability = { "app.NpcStreakEvaluators.cCheckAnyCancelSpecified", "calcDesirability()" },
    evaluator = { "app.NpcStreakEvaluators.cCheckAnyCancelSpecified", "get_Param()" },
    source = { "app.cNpcStreakEvaluator", "get_Access()" },
    entity = { "app.cNpcStreakEvaluator", "get_HunterEntity()" },
    hunter = { "app.cNpcEntityExtendHunter", "get_HunterCharacter()" },
    controller = { "app.CharacterBase", "get_BaseActionController()" },
    running = { "ace.cActionController", "get_CurrentActionID()" },
    evaluators = { "app.user_data.NpcStreakActionData", "get_EvaluatorParams()" },
    condition = { "app.user_data.NpcStreakActionData.cNpcStreakEvaluatorHolder", "get_Param()" },
    inverse = { "app.user_data.NpcStreakActionData.cNpcStreakEvaluatorHolder", "get_Inverse()" },
    specified = { "app.NpcStreakEvaluators.cCheckAnyCancelSpecified_Param", "get_ActionSelector()" },
    immediate = { "app.NpcStreakEvaluators.cCheckAnyCancelSpecified_Param", "get_Immediate()" },
    strict = { "app.NpcStreakEvaluators.cCheckAnyCancelSpecified_Param", "get_Strict()" },
    enter = { "app.NpcStreakEffects.cSetHunterActionBase", "doEffectEnter()" },
    create = { "app.NpcStreakEffects.cSetHunterAction_Action", "createHunterAction()" },
    valid = { "app.NpcStreakEffects.cLanceGuardBase", "checkValid(ace.ACTION_ID)" },
    access = { "app.cNpcStreakEffect", "get_Access()" },
    current = { "app.NpcStreakEffects.cHunterActionBase", "getCurActionID(System.Boolean)" },
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    delta = { "via.Component", "get_DeltaTime()" },
    path = { "via.UserData", "get_Path()" },
    holder = { "app.user_data.NpcStreakActionData", "get_ActionEffectParam()" },
    param = { "app.user_data.NpcStreakActionData.cNpcStreakEffectHolder", "get_Param()" },
    selector = { "app.NpcStreakEffects.cSetHunterAction_ActionParam", "get_ActionSelector()" },
    category = { "app.cNpcHunterActionSelector", "get_Category()" },
    action = { "app.cNpcHunterActionSelector", "get_Action()" },
    continue = { "app.NpcStreakEffects.cLanceGuardBase_Param", "get_ContinueType()" },
    input = { "app.NpcStreakEffects.cLanceAttack_FinishStingerCharge_Param", "get_InputType()" },
    charge = { "app.NpcStreakEffects.cLanceAttack_FinishStingerCharge_Param", "get_ChargeType()" },
}

local api = core.api(methods)
local private = "ascendance/quest/support/plans/wp06/"
local hunter = core.enum("app.NpcDef.ID", "NPC112_00_021")
local lanceCategory = core.enum("app.NpcPartnerDef.HUNTER_ACTION_CATEGORY_Fixed", "WP_06")
local base = core.enum("app.AppActionDef.LAYER", "BASE")
local common = core.enum("app.HunterDef.ACTION_CATEGORY", "WEAPON_COMMON")
local weapon = core.enum("app.HunterDef.ACTION_CATEGORY", "WEAPON")
local powerStart = core.enum("app.NpcPartnerDef.WP_06_ACTION_Fixed", "SUPER_GUARD_START")
local charged = core.enum("app.Wp06Action.ID", "FINISH_STINGER_CHARGE_SP_01")
local guard = core.enum("app.WpCommonAction.ID", "GUARD")
local guardEnd = core.enum("app.WpCommonAction.ID", "GUARD_END")
local guardCancel = core.enum("app.Wp06Action.ID", "ATTACK_CENCEL_GUARD")
local guardWalk = core.enum("app.Wp06Action.ID", "GUARD_WALK")
local rushGuard = core.enum("app.Wp06Action.ID", "RUSH_LOOP_TO_GUARD_LOOP")
local power = core.enum("app.Wp06Action.ID", "SUPER_GUARD_LOOP")
local powerAfter = core.enum("app.Wp06Action.ID", "SUPER_GUARD_LOOP_AFTER_REACTION")
local detect = core.enum("app.NpcStreakEffects.cLanceGuardBase_Param.CONTINUE_TYPE", "ATTACK_DETECT")
local check = core.enum("app.NpcStreakEffects.cSetHunterActionBase.ACTION_STATE", "CHECK_COMMAND")
local retry = core.enum("app.NpcStreakEffects.cSetHunterActionBase.ACTION_STATE", "CHECK_CANCEL")
local chargeCancel = core.enum("app.motion_track.Wp06Cancel.WP06", "FINISH_STINGER_CHARGE")
local attack = core.enum("app.PlayerCommand.TYPE", "ATTACK_00")
local invalid = core.enum("app.PlayerCommand.TYPE", "INVALID")
local commandField = "<Command>k__BackingField"
local normalField = "<IsUseNormalCommand>k__BackingField"
local native, hooks, active, scopes = nil, {}, {}, {}

local function f32(x)
    return (string.unpack("f", string.pack("f", x)))
end

local frame = f32(1 / 60)

local specs = {
    {
        key = "rushtoturnstab",
        effect = "app.NpcStreakEffects.cLanceAttack_RushStinger",
        param = "app.NpcStreakEffects.cLanceAttack_RushStinger_Param",
        selector = core.enum("app.NpcPartnerDef.WP_06_ACTION_Fixed", "RUSH_TO_TURN_STAB"),
        command = invalid,
    },
    {
        key = "counterattack",
        effect = "app.NpcStreakEffects.cSetHunterAction_Action",
        param = "app.NpcStreakEffects.cSetHunterAction_ActionParam",
        selector = core.enum("app.NpcPartnerDef.WP_06_ACTION_Fixed", "COUNTER_ATTACK"),
        command = attack,
    },
    {
        key = "guardnormal",
        effect = "app.NpcStreakEffects.cLanceGuard",
        param = "app.NpcStreakEffects.cLanceGuard_Param",
        delay = f32(0.2),
    },
    {
        key = "guardpower",
        effect = "app.NpcStreakEffects.cLancePowerGuard",
        param = "app.NpcStreakEffects.cLancePowerGuard_Param",
        delay = f32(0.3),
        power = true,
    },
    {
        key = "guardpowerresume",
        effect = "app.NpcStreakEffects.cLancePowerGuard",
        param = "app.NpcStreakEffects.cLancePowerGuard_Param",
        delay = f32(0.3),
        power = true,
    },
    {
        key = "stabfinishcharge",
        effect = "app.NpcStreakEffects.cLanceAttack_FinishStingerCharge",
        param = "app.NpcStreakEffects.cLanceAttack_FinishStingerCharge_Param",
        input = core.enum("app.NpcStreakEffects.cLanceAttack_FinishStingerCharge_Param.INPUT_TYPE", "CHARGE_01"),
        charge = core.enum("app.NpcStreakEffects.cLanceAttack_FinishStingerCharge_Param.CHARGE_TYPE", "CHARGE_COUNTER"),
        command = core.enum("app.PlayerCommand.TYPE", "ATTACK_01"),
    },
    {
        key = "stabfinishchargesp",
        effect = "app.NpcStreakEffects.cLanceAttack_FinishStingerCharge",
        param = "app.NpcStreakEffects.cLanceAttack_FinishStingerCharge_Param",
        input = core.enum("app.NpcStreakEffects.cLanceAttack_FinishStingerCharge_Param.INPUT_TYPE", "CHARGE_SP_01"),
        charge = core.enum("app.NpcStreakEffects.cLanceAttack_FinishStingerCharge_Param.CHARGE_TYPE", "CHARGE_ATTACK_DETECT"),
        command = core.enum("app.PlayerCommand.TYPE", "ATTACK_SP_01"),
    },
}

local classes = {}

for _, spec in ipairs(specs) do
    spec.key = "cbtwp06_" .. spec.key .. "_streakaction"
    classes[spec.effect] = true
end

local function match(args)
    if not next(active) then
        return
    end

    local effect = sdk.to_managed_object(args[2])
    local name = effect:get_type_definition():get_full_name()
    if not classes[name] then
        return
    end

    local access = effect:call(api.access)
    local actor = slinger.actor(access)
    local state = actor and actor.id == hunter and active[actor.row]
    if state then
        local param = effect:get_field("<Param>k__BackingField")
        local spec = param and state.params[param:get_address()]
        if spec and name == spec.effect then
            return spec, effect, actor, access
        end
    end
end

local function enter(args)
    local spec, effect, actor = match(args)
    if spec and spec.delay then
        local timers = active[actor.row].timers
        timers[actor] = timers[actor] or {}
        timers[actor][effect:get_address()] = { elapsed = 0 }
    end
end

local function id(value)
    return value:get_field("_Category"), value:get_field("_Index")
end

-- Beta 0x5d0b950 retries a changed guard in CHECK_COMMAND, then rechecks the cancel at 0x4ccad0.
local function retry_charge(effect, spec)
    if effect:get_field("_ActionState") ~= check then
        return
    end

    local action = effect:get_field("_HunterAction")
    local cancel = action:get_field("<CancelIndex>k__BackingField")
    if action:get_field(commandField) ~= spec.command or cancel:get_field("_ActionLayer") ~= base
        or cancel:get_field("_CancelIndex") ~= chargeCancel then
        return
    end

    local cat, index = id(effect:call(api.current, true))
    if (cat == common and index == guardEnd)
        or (cat == weapon and (index == guardCancel or index == guardWalk or index == rushGuard)) then
        local last, previous = id(effect:get_field("_CompareActionID"))
        if cat ~= last or index ~= previous then
            effect:set_field("_ActionState", retry)
        end
    end
end

local function begin(args)
    local spec, effect, actor, access = match(args)
    if not spec then
        return
    end

    local ctx, saved = sdk.to_int64(args[1]), thread.get_hook_storage()
    saved.ctx, saved.previous, saved.row = ctx, scopes[ctx], actor.row
    saved.address, saved.spec, saved.actor, saved.access = effect:get_address(), spec, actor, access
    saved.row.depth = saved.row.depth + 1
    scopes[ctx] = saved

    if spec.charge then
        retry_charge(effect, spec)
    end
end

local function finish(result)
    local saved = thread.get_hook_storage()
    if saved.ctx then
        scopes[saved.ctx] = saved.previous
        saved.row.depth = saved.row.depth - 1
    end

    return result
end

-- createHunterAction returns the caller's NPC_HUNTER_ACTION buffer in RAX at 0x444364a.
local function create(args)
    if not next(scopes) then
        return
    end

    local scope = scopes[sdk.to_int64(args[2])]
    if scope and scope.spec.selector and scope.address == sdk.to_int64(args[3]) then
        local saved = thread.get_hook_storage()
        saved.output, saved.spec = sdk.to_int64(args[1]), scope.spec
    end
end

local function mark(saved, ptr)
    assert(saved.output ~= 0 and saved.output == sdk.to_int64(ptr), "Lance command buffer")
    local command = sdk.get_native_field(ptr, native, commandField)
    assert(command == saved.spec.command and sdk.get_native_field(ptr, native, normalField) == false, "Lance command changed")

    if command == invalid then
        sdk.set_native_field(ptr, native, commandField, attack)
    else
        sdk.set_native_field(ptr, native, normalField, true)
    end
end

local function created(result)
    local saved = thread.get_hook_storage()
    if saved.output then
        core.guard("Support Hunter Lance command", mark, saved, result)
    end

    return result
end

local function valid(args)
    if not next(scopes) then
        return
    end

    local scope = scopes[sdk.to_int64(args[1])]
    if not scope or not scope.spec.delay or scope.address ~= sdk.to_int64(args[2]) then
        return
    end

    local cat, index = id(sdk.to_valuetype(args[3], "ace.ACTION_ID"))

    if scope.spec.power then
        if cat ~= weapon or (index ~= power and index ~= powerAfter) then
            return
        end
    elseif not ((cat == common and index == guard) or (cat == weapon and index == guardCancel)) then
        return
    end

    local timers = active[scope.row].timers[scope.actor]
    local timer = timers and timers[scope.address]
    if timer then
        local saved = thread.get_hook_storage()
        saved.scope, saved.timer = scope, timer
    end
end

-- Beta 0xfe05f2 clears this timer on detection. Only Keep actions advance it.
local function release(saved, result)
    if sdk.to_int64(result) & 0xff == 0 then
        saved.timer.elapsed = 0
        return result
    end

    local delta = saved.scope.access:call(api.object):call(api.transform):call(api.delta)
    local total = f32(saved.timer.elapsed + f32(delta * frame))
    saved.timer.elapsed = total

    if total < saved.scope.spec.delay then
        return sdk.to_ptr(0)
    end

    return result
end

local function guarded(result)
    local saved = thread.get_hook_storage()
    if saved.timer then
        return core.guard("Support Hunter guard delay", release, saved, result) or result
    end

    return result
end

local function evaluate(args)
    if not next(active) then
        return
    end

    local evaluator = sdk.to_managed_object(args[2])
    local actor = slinger.actor(evaluator:call(api.source))
    local state = actor and actor.id == hunter and active[actor.row]
    if state and evaluator:call(api.evaluator):get_address() == state.condition then
        local saved = thread.get_hook_storage()
        saved.evaluator, saved.row = evaluator, actor.row
        saved.row.depth = saved.row.depth + 1
    end
end

-- Beta 0x10615f8 tests selector 60 on the base layer after the selector 48 cancel succeeds.
local function running(evaluator)
    local character = evaluator:call(api.entity):call(api.hunter)
    local cat, index = id(character:call(api.controller):call(api.running))
    return cat == weapon and index == charged
end

local function scored(result)
    local saved = thread.get_hook_storage()
    if saved.evaluator then
        if sdk.to_float(result) > 0 and not core.guard("Support Hunter power guard", running, saved.evaluator) then
            result = sdk.float_to_ptr(0)
        end

        saved.row.depth = saved.row.depth - 1
    end

    return result
end

local function hook(key, before, after)
    if not hooks[key] then
        local method = assert(sdk.find_type_definition(methods[key][1]):get_method(api[key]))
        sdk.hook(method, function(args) core.guard("Support Hunter Lance " .. key, before, args) end, after)
        hooks[key] = true
    end
end

function lance.install()
    assert(sdk.get_native_field and sdk.set_native_field and sdk.to_valuetype and thread.get_hook_storage)
    assert(sdk.to_float and sdk.float_to_ptr and powerStart and charged)

    assert(hunter and lanceCategory and base and common and weapon and guard and guardEnd and guardCancel
        and guardWalk and rushGuard and power and powerAfter and detect and check and retry and chargeCancel and attack and invalid)

    for key in pairs(methods) do
        assert(api[key], "Missing Lance binding " .. key)
    end

    local index = assert(sdk.find_type_definition("app.ACTION_CANCEL_INDEX"))
    assert(index:get_field("_ActionLayer") and index:get_field("_CancelIndex"))
    native = assert(sdk.find_type_definition("app.NPC_HUNTER_ACTION"))
    assert(native:get_field(commandField) and native:get_field(normalField))
    hook("enter", enter, function(result) return result end)

    if not hooks.effect then
        hooks.effect = assert(effectHook.register(classes, active, begin, finish))
    end

    hook("create", create, created)
    hook("valid", valid, guarded)
    hook("desirability", evaluate, scored)
    return true
end

local function validate(spec, data)
    assert(data and data:get_type_definition():is_a("app.user_data.NpcStreakActionData")
        and data:call(api.path):lower():gsub("\\", "/") == private .. spec.key .. ".user", spec.key)
    local param = data:call(api.holder):call(api.param)
    assert(param:get_type_definition():get_full_name() == spec.param, spec.key)

    if spec.selector then
        local selector = param:call(api.selector)
        assert(spec.command and selector:call(api.category) == lanceCategory and selector:call(api.action) == spec.selector, spec.key)
    elseif spec.delay then
        assert(param:call(api.continue) == detect, spec.key)
    else
        assert(spec.input and spec.charge and spec.command and param:call(api.input) == spec.input
            and param:call(api.charge) == spec.charge, spec.key)
    end

    return param
end

local function condition(data)
    local checks = data:call(api.evaluators)
    assert(arrays.length(checks) == 1, "Lance power guard checks")
    local holder = arrays.entry(checks, 0)
    local param = holder:call(api.condition)

    assert(holder:call(api.inverse) == false
        and param:get_type_definition():is_a("app.NpcStreakEvaluators.cCheckAnyCancelSpecified_Param")
        and param:call(api.immediate) and param:call(api.strict) == false, "Lance power guard cancel")
    local selector = param:call(api.specified)
    assert(selector:call(api.category) == lanceCategory and selector:call(api.action) == powerStart)
    return param:get_address()
end

function lance.prepare(row, inputs)
    assert(not active[row] and hooks.desirability)
    local state = { params = {}, timers = setmetatable({}, { __mode = "k" }) }

    for _, spec in ipairs(specs) do
        local param = validate(spec, inputs[spec.key])
        local address = param:get_address()
        assert(not state.params[address], spec.key)
        state.params[address] = spec
    end

    state.condition = condition(inputs.cbtwp06_guardpower_streakaction)
    active[row] = state
    return true
end

function lance.cleanup(row)
    if active[row] and row.depth ~= 0 then
        return false
    end

    active[row] = nil
    return true
end

return lance
