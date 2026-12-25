local core = require("ascendance.core")
local slinger = require("ascendance.quest.common.support.slinger")
local arrays = require("ascendance.enemy.arrays")
local refs = require("ascendance.enemy.refs")
local hammer = {}

local bindings = {
    wake = { "app.NpcAITableConditions.cCheckDamageEnd", "doEvaluate()" },
    timer = { "app.NpcAITableConditions.cCheckTargetActionTimer", "doEvaluate()" },
    linear = { "app.NpcStreakEvaluators.cCanMoveToHeadOnLinear", "calcDesirability()" },
    running = { "app.NpcStreakEvaluators.cCheckRunningWpAction", "calcDesirability()" },
    target = { "app.NpcStreakEffects.cSetTargetParts_LStick", "getNaviTargetPos()" },
    joint = { "app.NpcStreakEffects.cSetTargetParts_LStick", "getJointBasePosition(via.Joint, via.vec3, via.vec3)" },
    dodge = { "app.NpcStreakEffects.cHammerSwingMove", "createHunterAction()" },
    valid = { "app.NpcStreakEffects.cHammerSwingMove", "checkValid(ace.ACTION_ID)" },
    error = { "app.NpcStreakEffects.cHammerSwingMove", "checkErrorStreak(ace.ACTION_ID)" },
    condition = { "app.cNpcAITableCondition", "get_Access()" },
    evaluator = { "app.cNpcStreakEvaluator", "get_Access()" },
    effect = { "app.cNpcStreakEffect", "get_Access()" },
    wakeParam = { "app.NpcAITableConditions.cCheckDamageEnd", "get_Param()" },
    timerParam = { "app.NpcAITableConditions.cCheckTargetActionTimer", "get_Param()" },
    linearParam = { "app.NpcStreakEvaluators.cCanMoveToHeadOnLinear", "get_Param()" },
    runningParam = { "app.NpcStreakEvaluators.cCheckRunningWpAction", "get_Param()" },
    targetParam = { "app.NpcStreakEffects.cSetTargetParts_LStick", "get_Param()" },
    dodgeParam = { "app.NpcStreakEffects.cHammerSwingMove", "get_Param()" },
    conditions = { "app.user_data.NpcAITableData", "get_ConditionParams()" },
    value = { "app.user_data.NpcAITableData.cNpcAITableConditionHolder", "get_Param()" },
    inverse = { "app.user_data.NpcAITableData.cNpcAITableConditionHolder", "get_Inverse()" },
    ongoing = { "app.user_data.NpcAITableData.cNpcAITableConditionHolder", "get_IsContinue()" },
    evaluators = { "app.user_data.NpcStreakActionData", "get_EvaluatorParams()" },
    scoreParam = { "app.user_data.NpcStreakActionData.cNpcStreakEvaluatorHolder", "get_Param()" },
    invert = { "app.user_data.NpcStreakActionData.cNpcStreakEvaluatorHolder", "get_Inverse()" },
    lStick = { "app.user_data.NpcStreakActionData", "get_LStickEffectParam()" },
    action = { "app.user_data.NpcStreakActionData", "get_ActionEffectParam()" },
    command = { "app.user_data.NpcStreakActionData.cNpcStreakEffectHolder", "get_Param()" },
    targetType = { "app.NpcStreakEffects.cSetTargetParts_LStickParam", "get_TargetType()" },
    dodgeType = { "app.NpcStreakEffects.cHammerSwingMove_Param", "get_DodgeType()" },
    move = { "app.NpcStreakEffects.cHammerSwingMove_Param", "get_ToMove()" },
    stop = { "app.NpcStreakEffects.cHammerSwingMove_Param", "get_ActionEnd()" },
    elapsed = { "app.NpcAITableConditions.cCheckTargetActionTimer_Param", "get_ElapsedTimeSec()" },
    compare = { "app.NpcAITableConditions.cCheckTargetActionTimer_Param", "get_CompareType()" },
    holders = { "app.NpcAccessor", "get_HunterEntityHolders()" },
    npc = { "app.cNpcEntityExtendHunterHolder", "get_HunterNpcEntity()" },
    base = { "app.cNpcEntityExtendHunterHolder", "get_HunterBase()" },
    hunter = { "app.cNpcEntityExtendHunterBase", "get_HunterCharacter()" },
    controller = { "app.CharacterBase", "get_BaseActionController()" },
    current = { "ace.cActionController", "get_CurrentActionID()" },
    partner = { "app.NpcAccessor", "get_PartnerController()" },
    detector = { "app.NpcPartnerController", "get_CombatDetector()" },
    live = { "app.cEnemyBrowser", "get_IsCharacterValid()" },
    enemyObject = { "app.cEnemyBrowser", "get_GameObject()" },
    character = { "app.NpcPartnerUtil.Cache", "getTargetEnemyCharacter(app.NpcAccessor, System.Boolean)" },
    enemyAction = { "app.EnemyCharacter", "getCurrentAction()" },
    changed = { "ace.cActionController", "get_ActionChangeTrigger()" },
    object = { "app.NpcAccessor", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    position = { "via.Transform", "get_Position()" },
    hash = { "app.NpcPartnerUtil", "getTargetJointHash(app.NpcAccessor, app.TARGET_ACCESS_KEY, app.NpcPartnerDef.STREAK_TARGET_PARTS_TYPE_Fixed)" },
    find = { "via.Transform", "getJointByHash(System.UInt32)" },
    point = { "via.Joint", "get_Position()" },
    yaw = { "via.MathEx", "diffYaw(via.vec3, via.vec3)" },
    direction = { "ace.AceUtil", "calcDir4Rad_FBLR(System.Single, System.Single, System.Single)" },
    request = { "app.cNpcEntityExtendHunter", "requestBaseAction(ace.ACTION_ID, System.Nullable`1<via.vec3>)" },
    weapon = { "app.NpcPartnerUtil", "isWeaponOn(app.HunterCharacter)" },
    stand = { "app.CharacterBase", "get_StandState()" },
    flag = { "app.HunterCharacter", "checkHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    storage = { "ace.GAElement`1<app.HunterActionDataStorage>", "get_Instance()" },
    cancelIndex = { "app.HunterActionDataStorage", "actionToCancelIndex(app.AppActionDef.LAYER, app.HunterDef.ACTION_CATEGORY, System.Int32, app.WeaponDef.TYPE)" },
    charge = { "app.cHunterWp04Handling", "get_ChargeLv()" },
    reset = { "app.cNpcHunterWp04Handling", "isChargeToBeReset()" },
    cancel = { "app.cNpcEntityExtendHunter", "enableCancelCommand(app.PlayerCommand.TYPE)" },
    normal = { "app.cNpcEntityExtendHunter", "enableNormalCommand(app.PlayerCommand.TYPE)" },
}

local api = core.api(bindings)
local id = core.enum("app.NpcDef.ID", "NPC102_00_007")
local parts = core.enum("app.NpcPartnerDef.STREAK_TARGET_PARTS_TYPE_Fixed", "DOWN_PARTS")
local forward = core.enum("ace.AceUtil.DIR4_FBLR", "F")
local current = core.enum("app.NpcStreakEffects.cSetTargetParts_LStickParam.TARGET_TYPE", "CURRENT")
local near = core.enum("app.NpcPartnerModules.cDodgeDirCalculator.DODGE_TYPE", "TARGET_NEAR")
local le = core.enum("app.AppUtil.COMPARE_TYPE", "LESS_OR_EQUAL")
local fly = core.enum("app.CharacterDef.STAND_STATE", "FLY")
local moving = core.enum("app.HunterDef.CONTINUE_FLAG", "MOVING")
local layer = core.enum("app.AppActionDef.LAYER", "BASE")
local weapon = core.enum("app.WeaponDef.TYPE", "HAMMER")
local keep = core.enum("app.PlayerCommand.TYPE", "KEEP_ATTACK_SP")
local commandPhase = core.enum("app.NPC_HUNTER_ACTION.KEEP_OPTION", "CHECK_COMMAND")
local dodge = core.enum("app.PlayerCommand.TYPE", "DODGE")
local charge = core.enum("app.PlayerCommand.TYPE", "ATTACK_SP_00")
local draw = core.enum("app.PlayerCommand.TYPE", "WEAPON_SP_ON")
local run = core.enum("app.PlayerCommand.TYPE", "WEAPON_MOVE_SP_ON")
local hooks, states, targets, methods = {}, {}, {}, {}
local vector, action, number, bits, optionOffset

local wake = {
    ["app.WpCommonAction.SetID"] = {
        "DOWN_FACE_DOWN_STAND_UP", "DOWN_FACE_UP_STAND_UP", "DOWN_FACE_DOWN_TO_MOVE", "DOWN_FACE_UP_TO_MOVE",
        "SMASH_MIDDLE_FACE_DOWN_SLIDE_MOVE", "SMASH_MIDDLE_FACE_UP_SLIDE_MOVE", "SMASH_MIDDLE_BACK_TO_STAND_UP",
        "SMASH_MIDDLE_FRONT_TO_STAND_UP", "SMASH_MIDDLE_LEFT_TO_STAND_UP", "SMASH_MIDDLE_RIGHT_TO_STAND_UP",
    },
    ["app.PlayerCommonAction.SetID"] = {
        "LAND_SMASH_FRONT", "LAND_SMASH_BACK", "LAND_SMASH_LEFT", "LAND_SMASH_RIGHT", "LAND_SMASH_HYPER",
        "LAND_SMASH_SLAM", "LAND_SMASH_UPPER", "LAND_SMASH_UPPER_REVERSE",
    },
}

local function static(name, key)
    return assert(sdk.find_type_definition(name):get_field(key):get_data(nil))
end

local function actionKey(v)
    return (v:get_field("_Category") << 32) | (v:get_field("_Index") & 0xffffffff)
end

local function target(access)
    local detector = access:call(api.partner):call(api.detector)
    local state = detector and detector:get_type_definition():is_a("app.mcNpcCombatDetector")
        and detector:get_field("_TargetState")
    local browser = state and state:get_field("EmBrowser")
    if browser and browser:call(api.live) then
        return browser, state
    end
end

-- Beta 0xfb0424 uses the downed part instead of the monster's forward vector.
local function linear(access)
    local browser, state = target(access)
    local object = browser and browser:call(api.enemyObject)
    local transform = object and object:call(api.transform)
    if not transform then
        return false
    end

    local key = state:get_field("TargetKey")
    local hash = methods.hash:call(nil, access, key, parts)
    local value = hash:get_field("_HasValue") and hash:get_field("_Value") or static("app.EnemyDef.JointHash", "Root")
    local joint = transform:call(api.find, value)
    if not joint then
        return false
    end

    local origin = transform:call(api.position)
    local from = access:call(api.object):call(api.transform):call(api.position) - origin
    local toward = joint:call(api.point) - origin
    local yaw = methods.yaw:call(nil, Vector3f.new(from.x, 0, from.z), Vector3f.new(toward.x, 0, toward.z))
    return methods.direction:call(nil, yaw, math.rad(60), math.rad(120)) == forward
end

local function switched(access)
    local enemy = target(access) and methods.character:call(nil, access, true)
    return enemy and enemy:call(api.enemyAction) and enemy:call(api.controller):call(api.changed)
end

local function suite(holders, hunter)
    local base = holders:call(api.base)
    local source = base and base:call(api.hunter)
    if source and methods.weapon:call(nil, source) then
        return static("app.Wp04Action.SetID", "CHARGE_START"), charge
    end

    if hunter:call(api.stand) == fly then
        return static("app.WpCommonAction.SetID", "WP_FLY_SP_ON"), draw
    end

    if hunter:call(api.flag, moving) then
        return static("app.WpCommonAction.SetID", "WP_MOVE_SP_ON"), run
    end

    return static("app.WpCommonAction.SetID", "WP_SP_ON"), draw
end

-- Beta 0x5e46590 requests a dodge and retains the follow-up charge in the same action.
local function start(saved, access, state)
    local holders = access:call(api.holders)
    local entity = holders:call(api.npc)
    local hunter = entity:call(api.hunter)
    local storage = assert(methods.storage:call(nil))
    entity:call(api.request, static("app.Wp04Action.SetID", "Dodge"), core.nullable_vec3())
    local nextID, command = suite(holders, hunter)
    saved.cancel = assert(storage:call(api.cancelIndex, layer, nextID:get_field("_Category"), nextID:get_field("_Index"), weapon))
    saved.command, saved.state = command, state
end

local function valid(access)
    local entity = access:call(api.holders):call(api.npc)
    if not entity:get_type_definition():is_a("app.cNpcEntityExtendHunter") then
        return false
    end

    local npc = entity:get_field("_WeaponHandling")
    if not npc or not npc:get_type_definition():is_a("app.cNpcHunterWp04Handling") then
        return false
    end

    local tool = npc:get_field("_WpHandling")
    if not tool or not tool:get_type_definition():is_a("app.cHunterWp04Handling") then
        return false
    end

    if not npc:call(api.reset) and tool:call(api.charge) > 0 then
        entity:call(api.cancel, dodge)
        entity:call(api.normal, dodge)
    end

    return npc:call(api.reset) or tool:call(api.charge) == 0
end

local function match(key, effect)
    local kind = (key == "valid" or key == "error") and "dodge" or key
    local param = effect and effect:call(api[kind .. "Param"])
    if not param then
        return
    end

    local owner = (kind == "wake" or kind == "timer") and api.condition
        or (kind == "linear" or kind == "running") and api.evaluator or api.effect
    local access = effect:call(owner)
    local actor = access and slinger.actor(access)
    local state = actor and actor.id == id and states[actor.row]
    local slot = state and state.params[param:get_address()]
    if slot and slot.kind == kind and core.same(param, slot.param) and actor == slinger.current(actor.holder:get_address()) then
        return state, actor, access
    end
end

local function begin(saved, actor)
    saved.actor = actor
    actor.row.depth = actor.row.depth + 1
end

local function before(args, key)
    if not next(states) then
        return
    end

    local saved = thread.get_hook_storage()

    if key == "joint" then
        local slot = targets[sdk.to_int64(args[2])]
        if slot and slot.actor and slot.actor == slinger.current(slot.actor.holder:get_address()) then
            saved.output = args[1]
            saved.point = sdk.to_managed_object(args[4]):call(api.point)
        end

        return
    end

    local output = key == "target" or key == "dodge"
    local effect = sdk.to_managed_object(args[output and 3 or 2])
    local state, actor, access = match(key, effect)

    if key == "target" then
        local context = sdk.to_int64(args[2])
        if actor or targets[context] then
            saved.context, saved.previous = context, targets[context]
            targets[context] = saved
        end
    end

    if not actor then
        return
    end

    begin(saved, actor)

    if key == "target" then
        return
    elseif key == "dodge" then
        saved.output = args[1]
        start(saved, access, state)
        return
    elseif key == "timer" then
        if not switched(access) then
            return
        end

        saved.result = sdk.to_ptr(1)
    elseif key == "linear" then
        saved.result = sdk.float_to_ptr(linear(access) and 1 or 0)
    elseif key == "valid" or key == "error" then
        saved.result = sdk.to_ptr(key == "valid" and valid(access) and 1 or 0)
    else
        local hunter = access:call(api.holders):call(api.npc):call(api.hunter)
        local k = actionKey(hunter:call(api.controller):call(api.current))

        if key == "running" then
            saved.result = sdk.float_to_ptr(k == state.scar and 1 or 0)
        else
            saved.result = sdk.to_ptr(state.wake[k] and 1 or 0)
        end
    end

    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function read(slot)
    return sdk.to_valuetype(slot, "System.UInt64"):read_qword(0)
end

local function keepOption(slot)
    return sdk.to_valuetype(slot, "ace.BIT_FLAG8"):read_byte(0)
end

local function replace(saved, result)
    assert(sdk.to_int64(saved.output) == sdk.to_int64(result), "Hammer action output changed")

    if saved.point then
        sdk.set_native_field(result, vector, "x", saved.point.x)
        sdk.set_native_field(result, vector, "y", saved.point.y)
        sdk.set_native_field(result, vector, "z", saved.point.z)
    elseif saved.command then
        local destination = sdk.to_int64(result)
        assert(destination > 0 and destination & 7 == 0, "Hammer action output")
        local commands = sdk.to_ptr(destination + 0x10)
        local ids = sdk.to_ptr(destination + 0x18)
        local expected = static("app.NpcStreakEffects.cHammerSwingMove", "ValidActionTable")
        assert(read(commands) == 0 and read(ids) == expected:get_address(), "Unexpected Hammer action tables")
        -- Beta 0xb69997 enables this command during the check phase.
        local options = sdk.to_ptr(destination + optionOffset)
        local mask = keepOption(options) | (1 << commandPhase)
        sdk.set_native_field(options, bits, "_Value", mask)
        assert(keepOption(options) == mask, "Hammer keep option mismatch")
        sdk.set_native_field(result, action, "<CancelIndex>k__BackingField", saved.cancel)
        sdk.set_native_field(result, action, "<Command>k__BackingField", saved.command)
        sdk.set_native_field(result, action, "<KeepTime>k__BackingField", 999.0)
        -- This is the temporary at 0x4183cae. The caller owns both references after 0xb546880.
        local follow, held = saved.state.ids:get_address(), saved.state.keep:get_address()
        sdk.set_native_field(ids, number, "m_value", follow)
        sdk.set_native_field(commands, number, "m_value", held)
        assert(read(ids) == follow and read(commands) == held, "Hammer action table mismatch")
    end
end

local function after(result)
    local saved = thread.get_hook_storage()
    if saved.context then
        targets[saved.context] = saved.previous
    end

    if saved.point or saved.command then
        core.guard("Support Hunter hammer result", replace, saved, result)
    end

    if saved.actor then
        saved.actor.row.depth = saved.actor.row.depth - 1
    end

    return saved.result or result
end

function hammer.install()
    assert(id and parts and forward and current and near and le and fly and moving and layer and weapon and keep and dodge and charge and draw and run)
    assert(commandPhase == 0)
    vector = assert(sdk.find_type_definition("via.vec3"))
    action = assert(sdk.find_type_definition("app.NPC_HUNTER_ACTION"))
    number = assert(sdk.find_type_definition("System.UInt64"))
    bits = assert(sdk.find_type_definition("ace.BIT_FLAG8"))
    optionOffset = action:get_field("_KeepOption"):get_offset_from_fieldptr()
    assert(optionOffset == 0x4d and bits:get_field("_Value"):get_offset_from_fieldptr() == 0)
    assert(action:get_field("<KeepCommands>k__BackingField"):get_offset_from_fieldptr() == 0x10)
    assert(action:get_field("<ActionID>k__BackingField"):get_offset_from_fieldptr() == 0x18)
    assert(action:get_field("<CancelIndex>k__BackingField"):get_offset_from_fieldptr() == 0x28)

    for key, binding in pairs(bindings) do
        methods[key] = assert(sdk.find_type_definition(binding[1]):get_method(assert(api[key], key)))
    end

    for _, key in ipairs({ "wake", "timer", "linear", "running", "target", "joint", "dodge", "valid", "error" }) do
        if not hooks[key] then
            sdk.hook(methods[key], function(args) return core.guard("Support Hunter hammer", before, args, key) end, after)
            hooks[key] = true
        end
    end

    return true
end

local function add(state, kind, param, name)
    assert(param and param:get_type_definition():get_full_name() == name, kind)
    local address = param:get_address()
    assert(not state.params[address], "Shared Hammer parameter")
    state.params[address] = { kind = kind, param = param }
    return param
end

local function score(state, data, kind, name, invert)
    local array = data:call(api.evaluators)
    assert(arrays.length(array) == 1)
    local holder = arrays.entry(array, 0)
    assert(holder:call(api.invert) == invert)
    return add(state, kind, holder:call(api.scoreParam), name)
end

function hammer.prepare(row, inputs)
    assert(hooks.error and not states[row])
    local state = { params = {}, wake = {} }
    local conditions = inputs.cbtwp04_combocontinue_aitableaction:call(api.conditions)
    local check = arrays.entry(conditions, 5)
    assert(check:call(api.inverse) and not check:call(api.ongoing))
    local first = add(state, "wake", check:call(api.value), "app.NpcAITableConditions.cCheckDamageEnd_Param")
    assert(not core.same(first, arrays.entry(conditions, 6):call(api.value)))
    local holder = arrays.entry(inputs.cbtwp04_targetdown_aitablelayer:call(api.conditions), 1)
    assert(holder:call(api.inverse) and holder:call(api.ongoing))
    local timer = add(state, "timer", holder:call(api.value), "app.NpcAITableConditions.cCheckTargetActionTimer_Param")
    assert(timer:call(api.compare) == le and timer:call(api.elapsed) == string.unpack("<f", string.pack("<f", 0.1)))

    local scar = inputs.cbtwp04_supercharge_afterscarattack_streakaction
    score(state, scar, "running", "app.NpcStreakEvaluators.cCheckRunningWpAction_Param", false)

    for i, name in ipairs({ "downmove", "downmovefront" }) do
        local data = assert(inputs["cbtwp04_" .. name .. "_streakaction"])
        local param = score(state, data, "linear", "app.NpcStreakEvaluators.cCanMoveToHeadOnLinear_Param", i == 2)
        assert(param:get_type_definition():is_a("app.NpcStreakEvaluators.cCanMoveToHeadOnLinear_Param")
            and param:get_field("_IsCustomize") == false)
    end

    for _, name in ipairs({ "downmove", "bouncecharge", "supercharge", "supercharge_afterscarattack" }) do
        local data = inputs["cbtwp04_" .. name .. "_streakaction"]
        local param = add(state, "target", data:call(api.lStick):call(api.command), "app.NpcStreakEffects.cSetTargetParts_LStickParam")
        assert(param:call(api.targetType) == current)
    end

    local effect = inputs.cbtwp04_dodgefromchargecancel_streakaction:call(api.action)
    local param = add(state, "dodge", effect:call(api.command), "app.NpcStreakEffects.cHammerSwingMove_Param")
    assert(param:call(api.dodgeType) == near and not param:call(api.move) and not param:call(api.stop))

    for name, fields in pairs(wake) do
        for _, field in ipairs(fields) do
            local k = actionKey(static(name, field))
            assert(not state.wake[k], field)
            state.wake[k] = true
        end
    end

    state.scar = actionKey(static("app.Wp04Action.SetID", "AIM_HIT_SLASH_AROUND"))
    state.ids = static("app.NpcStreakEffects.cHammerCharge", "CHARGE_ACTIONS")
    assert(arrays.length(state.ids) == 19)
    local commands = assert(arrays.create("app.PlayerCommand.TYPE", 1))
    commands[0] = keep
    assert(arrays.enum(commands, 0) == keep)
    state.ids = refs.hold(state.ids)
    local ok, held = pcall(refs.hold, commands)
    if not ok then
        refs.drop(state.ids)
        error(held)
    end

    state.keep = held
    states[row] = state
    return true
end

function hammer.cleanup(row)
    local state = states[row]

    if row.depth ~= 0 then
        return false
    end

    if state then
        if state.keep then
            refs.drop(state.keep)
            state.keep = nil
        end

        refs.drop(state.ids)
        states[row] = nil
    end

    return true
end

return hammer
