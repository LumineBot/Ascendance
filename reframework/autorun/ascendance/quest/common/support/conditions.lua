local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local slinger = require("ascendance.quest.common.support.slinger")
local conditions = {}

local bindings = {
    conditionParams = { "app.user_data.NpcAITableData", "get_ConditionParams()" },
    condition = { "app.user_data.NpcAITableData.cNpcAITableConditionHolder", "get_Param()" },
    evaluatorParams = { "app.user_data.NpcStreakActionData", "get_EvaluatorParams()" },
    evaluator = { "app.user_data.NpcStreakActionData.cNpcStreakEvaluatorHolder", "get_Param()" },
    check = { "app.NpcAITableConditions.cDetectAttackAreaForFrame", "doEvaluate()" },
    power = { "app.NpcAITableConditions.cCheckWp06ActionPowerGuard", "doEvaluate()" },
    score = { "app.NpcStreakEvaluators.cDetectAttackAreaForFrame", "calcDesirability()" },
    checkParam = { "app.NpcAITableConditions.cDetectAttackAreaForFrame", "get_Param()" },
    powerParam = { "app.NpcAITableConditions.cCheckWp06ActionPowerGuard", "get_Param()" },
    scoreParam = { "app.NpcStreakEvaluators.cDetectAttackAreaForFrame", "get_Param()" },
    access = { "app.cNpcAITableCondition", "get_Access()" },
    streakAccess = { "app.cNpcStreakEvaluator", "get_Access()" },
    hitRange = { "app.NpcAITableConditions.cDetectAttackAreaForFrame_Param", "get_HitRemainFrameRange()" },
    scoreRange = { "app.NpcStreakEvaluators.cDetectAttackAreaForFrame_Param", "get_HitRemainFrameRange()" },
    disabling = { "app.NpcAITableConditions.cDetectAttackAreaForFrame_Param", "get_IgnoreDisabling()" },
    scoreDisabling = { "app.NpcStreakEvaluators.cDetectAttackAreaForFrame_Param", "get_IgnoreDisabling()" },
    effect = { "app.NpcAITableConditions.cDetectAttackAreaForFrame_Param", "get_IgnoreEffect()" },
    scoreEffect = { "app.NpcStreakEvaluators.cDetectAttackAreaForFrame_Param", "get_IgnoreEffect()" },
    holders = { "app.NpcAccessor", "get_HunterEntityHolders()" },
    base = { "app.cNpcEntityExtendHunterHolder", "get_HunterBase()" },
    npc = { "app.cNpcEntityExtendHunterHolder", "get_HunterNpcEntity()" },
    hunter = { "app.cNpcEntityExtendHunterBase", "get_HunterCharacter()" },
    object = { "via.Component", "get_GameObject()" },
    weapon = { "app.NpcPartnerUtil", "isWeaponOn(app.HunterCharacter)" },
    reaction = { "app.NpcPartnerUtil.Wp06", "isPowerGuardReaction(app.HunterCharacter)" },
    npcCore = { "app.NpcAccessor", "get_NpcCore()" },
    detect = { "app.NpcCharacterCore", "get_AttackDetectHolder()" },
    result = { "app.mcNpcAttackDetectHolder", "get_AreaResult()" },
    all = { "app.mcNpcAttackDetectHolder.cAttackAreaResult", "isDetectDetailAllArea(via.Range, System.Boolean, System.Boolean, System.Boolean)" },
    danger = { "app.mcNpcAttackDetectHolder.cAttackAreaResult", "isInDenger(app.HunterCharacter, System.Collections.Generic.List`1<app.AttackAreaResult.DetectedData>, via.Range, System.Boolean, System.Boolean, System.Boolean)" },
    count = { "System.Collections.Generic.List`1<app.AttackAreaResult>", "get_Count()" },
    item = { "System.Collections.Generic.List`1<app.AttackAreaResult>", "get_Item(System.Int32)" },
    type = { "app.AttackAreaResult", "get_ResultType()" },
    hits = { "app.AttackAreaResult", "get_DetectedDataList()" },
    hitCount = { "System.Collections.Generic.List`1<app.AttackAreaResult.DetectedData>", "get_Count()" },
    hit = { "System.Collections.Generic.List`1<app.AttackAreaResult.DetectedData>", "get_Item(System.Int32)" },
    hitType = { "app.AttackAreaResult.DetectedData", "get_ResultType()" },
    attack = { "app.AttackAreaResult.DetectedData", "get_AttackParam()" },
    shell = { "app.AttackAreaResult.DetectedData", "get_ShellIndex()" },
    skill = { "app.HunterCharacter", "get_HunterSkill()" },
    level = { "app.cHunterSkill", "getSkillLevel(app.HunterDef.Skill, System.Boolean, System.Boolean)" },
    option = { "app.NpcPartnerUtil", "getOptionValue(app.NpcPartnerDef.OPTION_TYPE)" },
    partner = { "app.NpcAccessor", "get_PartnerController()" },
    detector = { "app.NpcPartnerController", "get_CombatDetector()" },
    valid = { "app.cEnemyBrowser", "get_IsCharacterValid()" },
    context = { "app.cEnemyManageInfo", "get_Context()" },
    enemy = { "app.cEnemyContextHolder", "get_Em()" },
    ai = { "app.cEmAIStateManager", "get_CurrentAIStateID()" },
    grapple = { "app.cEmModuleGrapple", "get_State()" },
}

local api = core.api(bindings)
local methods, hooks, states = {}, {}, {}

local hunters = {
    cbtwp04 = core.enum("app.NpcDef.ID", "NPC102_00_007"),
    cbtwp06 = core.enum("app.NpcDef.ID", "NPC112_00_021"),
    cbtwp12 = core.enum("app.NpcDef.ID", "NPC101_00_030"),
}

local danger = core.enum("app.AttackAreaResult.RESULT_TYPE", "DANGER")
local grab = core.enum("app.HitDef.DAMAGE_TYPE", "CATCH")
local unblockable = core.enum("app.Hit.GUARD_TYPE", "UNABLE_GUARD")
local needsSkill = core.enum("app.Hit.GUARD_TYPE", "SKILL_GUARD")
local needsSkillAll = core.enum("app.Hit.GUARD_TYPE", "SKILL_GUARD_ALL_RANGE")
local guardUp = core.enum("app.HunterDef.Skill", "HunterSkill_027")
local parryOption = core.enum("app.NpcPartnerDef.OPTION_TYPE", "PARRY")
local off = core.enum("app.Option.ON_OFF", "OFF")
local combat = core.enum("app.EnemyDef.AI_STATE_ID", "COMBAT_EM")
local grapple = core.enum("app.cEmModuleGrapple.STATE", "GRAPPLE")
local rangeType

local function character(access, getter)
    local holders = access:call(api.holders)
    local source = holders and holders:call(getter)
    return source and source:call(api.hunter)
end

-- Beta 78a2e0 checks every dangerous hit before applying the frame range.
local function canGuard(results, hunter)
    local found = false

    for i = 0, results:call(api.count) - 1 do
        local result = results:call(api.item, i)
        if result:call(api.type) == danger then
            local hits = result:call(api.hits)
            for j = 0, hits:call(api.hitCount) - 1 do
                local hit = hits:call(api.hit, j)
                local attack = hit:call(api.hitType) == danger and hit:call(api.attack)
                if attack then
                    local guard = attack:get_field("_GuardType")
                    if attack:get_field("_DamageType") == grab or guard == unblockable then
                        return false
                    end

                    if guard == needsSkill or guard == needsSkillAll then
                        local skills = hunter:call(api.skill)
                        if not skills or skills:call(api.level, guardUp, true, true) == 0 then
                            return false
                        end
                    end

                    found = true
                end
            end
        end
    end

    return found
end

local function blocked(access)
    if methods.option:call(nil, parryOption) == off then
        return true
    end

    local partner = access:call(api.partner)
    local detector = partner and partner:call(api.detector)
    local target = detector and detector:get_type_definition():is_a("app.mcNpcCombatDetector")
        and detector:get_field("_TargetState")
    local browser = target and target:get_field("EmBrowser")
    local info = browser and browser:call(api.valid) and target:get_field("EmInfo")
    local holder = info and info:call(api.context)
    local enemy = holder and holder:call(api.enemy)
    if not enemy then
        return false
    end

    local ai = enemy:get_field("AIStateManager")
    local state = enemy:get_field("Grapple")
    return ai and ai:call(api.ai) == combat or state and state:call(api.grapple) == grapple
end

-- Beta 78a7c0 excludes shells and does not filter on the outer area type.
local function canParry(results, access)
    if blocked(access) then
        return false
    end

    local found = false

    for i = 0, results:call(api.count) - 1 do
        local hits = results:call(api.item, i):call(api.hits)
        for j = 0, hits:call(api.hitCount) - 1 do
            local hit = hits:call(api.hit, j)
            if hit:call(api.hitType) == danger and not hit:call(api.shell):get_field("_HasValue") then
                local attack = hit:call(api.attack)
                if attack and (attack:get_field("_DamageType") == grab or attack:get_field("_IsParryBreak")) then
                    return false
                end

                found = true
            end
        end
    end

    return found
end

local function detect(entry, access)
    local npc = access:call(api.npcCore)
    local holder = npc and npc:call(api.detect)
    local area = holder and holder:call(api.result)
    local hunter = character(access, api.base)
    if not hunter or not hunter:call(api.object) or not area or not core.same(area:get_field("_Access"), access) then
        return false
    end

    local results = area:get_field("_AttackAreaResultList")
    local field = entry.field
    if field.guard and not canGuard(results, hunter) or field.parry and not canParry(results, access) then
        return false
    end

    local span = entry.range

    if entry.offRange and not methods.weapon:call(nil, hunter) then
        span = entry.offRange
    end

    if field.ignoreArea then
        return area:call(api.all, span, false, entry.disabling, entry.effect)
    end

    -- Beta 78a274 calls the timed overload with both immunity filters.
    for i = 0, results:call(api.count) - 1 do
        local result = results:call(api.item, i)
        if result:call(api.type) == danger and methods.danger:call(nil, hunter, result:call(api.hits),
            span, false, entry.disabling, entry.effect) then
            return true
        end
    end

    return false
end

local function accepts(entry, id)
    if entry.sign then
        return id == hunters.cbtwp04 or id == hunters.cbtwp06 or id == hunters.cbtwp12
    end

    return entry.id == id
end

local function begin(args, key)
    if not next(states) then
        return
    end

    local receiver = sdk.to_managed_object(args[2])
    local param = receiver:call(api[key .. "Param"])
    local access = param and receiver:call(key == "score" and api.streakAccess or api.access)
    local actor = access and slinger.actor(access)
    local state = actor and states[actor.row]
    local entry = state and state[param:get_address()]
    if not entry or entry.key ~= key or not accepts(entry, actor.id) or not core.same(entry.param, param) then
        return
    end

    local frame = thread.get_hook_storage()
    frame.row = actor.row
    frame.row.depth = frame.row.depth + 1

    if key == "power" then
        frame.access = access
        return
    end

    frame.answer = detect(entry, access)
    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function answer(value, key, frame)
    if key == "power" then
        if (sdk.to_int64(value) & 1) ~= 0 then
            return value
        end

        local hunter = frame.access and character(frame.access, api.npc)
        if hunter and methods.reaction:call(nil, hunter) then
            return sdk.to_ptr(1)
        end
    elseif frame.answer ~= nil then
        if key == "score" then
            return sdk.float_to_ptr(frame.answer and 1.0 or 0.0)
        end

        return sdk.to_ptr(frame.answer and 1 or 0)
    end

    return value
end

local function hook(key)
    if hooks[key] then
        return
    end

    local label = "Support Hunter " .. key

    sdk.hook(methods[key], function(args)
        return core.guard(label, begin, args, key)
    end, function(value)

        local frame = thread.get_hook_storage()
        if frame.row then
            value = core.guard(label, answer, value, key, frame) or value
            frame.row.depth = frame.row.depth - 1
        end

        return value
    end)

    hooks[key] = true
end

function conditions.install()
    if hooks.score then
        return true
    end

    for key, spec in pairs(bindings) do
        methods[key] = assert(sdk.find_type_definition(spec[1]):get_method(assert(api[key])), "Missing Support Hunter condition " .. key)
    end

    rangeType = assert(sdk.find_type_definition("via.Range"))
    assert(hunters.cbtwp04 and hunters.cbtwp06 and hunters.cbtwp12)
    assert(danger and grab and unblockable and needsSkill and needsSkillAll and guardUp)
    assert(parryOption and off and combat and grapple and sdk.float_to_ptr and thread.get_hook_storage)
    hook("check")
    hook("power")
    hook("score")
    return true
end

local function add(state, key, user, field)
    local sign = key == "hntsign_dive_aitableaction"
    local id = hunters[key:match("^(cbtwp%d%d)_")]
    assert(sign or id, "Unknown Support Hunter " .. key)

    local streak = field.streak
    local all = user:call(streak and api.evaluatorParams or api.conditionParams)
    assert(field.index >= 0 and field.index < arrays.length(all), "Missing Support Hunter slot " .. key)
    local holder = arrays.entry(all, field.index)
    local param = holder and holder:call(streak and api.evaluator or api.condition)
    local kind = streak and "score" or field.reaction and "power" or "check"
    assert(param and param:get_type_definition():is_a(bindings[kind][1] .. "_Param"), "Unexpected Support Hunter condition " .. key)
    local entry = { param = param, field = field, key = kind, id = id, sign = sign }

    if kind == "power" then
        assert(id == hunters.cbtwp06)
    else
        entry.range = param:call(streak and api.scoreRange or api.hitRange)
        assert(entry.range:get_field("s") == field.range[1] and entry.range:get_field("r") == field.range[2],
            "Unexpected Support Hunter range " .. key)
        entry.disabling = param:call(streak and api.scoreDisabling or api.disabling)
        entry.effect = param:call(streak and api.scoreEffect or api.effect)

        if field.weaponOff then
            entry.offRange = ValueType.new(rangeType)
            entry.offRange:set_field("s", field.offRange[1])
            entry.offRange:set_field("r", field.offRange[2])
        end
    end

    if sign then
        assert(kind == "check" and entry.effect and entry.disabling and field.index == 0
            and not field.guard and not field.parry and not field.weaponOff and not field.ignoreArea
            and field.range[1] == 0 and field.range[2] == 20, "Support Hunter sign dive")
    end

    local address = param:get_address()
    assert(not state[address], "Duplicate Support Hunter condition " .. key)
    state[address] = entry
end

function conditions.prepare(row, inputs, fields)
    assert(row and not states[row] and inputs and fields)
    conditions.install()
    local state = {}

    for key, entries in pairs(fields) do
        local user = assert(inputs[key], "Missing Support Hunter input " .. key)

        for _, field in ipairs(entries) do
            add(state, key, user, field)
        end
    end

    states[row] = state
    return true
end

function conditions.cleanup(row)
    if states[row] and row.depth ~= 0 then
        return false
    end

    states[row] = nil
    return true
end

return conditions
