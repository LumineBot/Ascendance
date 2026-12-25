local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local partner = require("ascendance.enemy.partner_ai")
local effects = require("ascendance.enemy.partner_effect")
local slinger = require("ascendance.quest.common.support.slinger")
local sign = {}

local bindings = {
    evaluate = { "app.NpcAITableConditions.cCheckSign", "doEvaluate()" },
    param = { "app.NpcAITableConditions.cCheckSign", "get_Param()" },
    access = { "app.cNpcAITableCondition", "get_Access()" },
    conditions = { "app.user_data.NpcAITableData", "get_ConditionParams()" },
    condition = { "app.user_data.NpcAITableData.cNpcAITableConditionHolder", "get_Param()" },
    invert = { "app.user_data.NpcAITableData.cNpcAITableConditionHolder", "get_Inverse()" },
    continue = { "app.user_data.NpcAITableData.cNpcAITableConditionHolder", "get_IsContinue()" },
    margin = { "app.NpcAITableConditions.cCheckSign_Param", "get_IsUseMargin()" },
    ex = { "app.NpcAITableConditions.cCheckSign_Param", "get_IsUseEx00()" },
    ignore = { "app.NpcAITableConditions.cCheckSign_Param", "get_IsCheckIgnore()" },
    reaction = { "app.NpcAITableConditions.cCheckSign_Param", "get_IsUseReactionNotify()" },
    self = { "app.NpcAITableConditions.cCheckSign_Param", "get_IsUseReactionNotifySelf()" },
    path = { "via.UserData", "get_Path()" },
    partners = { "app.NpcManager", "get_PartnerManager()" },
    analyzer = { "app.NpcManager", "get_WorldAnalyzer()" },
    partnersAnalyzer = { "app.NpcWorldAnalyzer", "get_PartnerAnalyzer()" },
    combat = { "app.mcNpcPartnerAnalyzer", "get_PlayerCombatEm()" },
    attackChance = { "app.mcNpcPartnerAnalyzer.cMasterPlayerCombatEmDetector", "get_IsAttackChance()" },
    notifications = { "app.cNpcPartnerManager", "get_NotifyHolder()" },
    continuing = { "app.cNpcNotifyHolder.cNotifyControlBase", "get_IsContinue()" },
    random = { "app.cNpcPartnerContext", "get_RandomHolder()" },
    roll = { "app.cNpcPartnerRandomHolder", "getValue(app.cNpcPartnerRandomHolder.RANDOM_TYPE)" },
    signal = { "app.cNpcNotifyHolder", "get_SignNotify()" },
    ignored = { "app.cNpcNotifyHolder", "get_IgnoreSignNotify()" },
    enabled = { "app.cNpcNotifyHolder.cNotifyControlBase", "get_OnNotify()" },
    elapsed = { "app.cNpcNotifyHolder.cNotifyControlBase", "get_ContinueTime()" },
    master = { "app.PlayerManager", "getMasterPlayerInfo()" },
    playerValid = { "app.cPlayerManageInfo", "get_CharacterValid()" },
    hunter = { "app.cPlayerManageInfo", "get_Character()" },
    status = { "app.HunterCharacter", "get_HunterStatus()" },
    death = { "app.cHunterStatus", "get_DieType()" },
    controller = { "app.CharacterBase", "get_BaseActionController()" },
    current = { "ace.cActionController", "get_CurrentAction()" },
    id = { "ace.cActionController", "get_CurrentActionID()" },
    attr = { "app.cHunterActionBase", "isAttr(app.HunterDef.ACTION_ATTR)" },
    contains = { "app.NpcPartnerUtil", "isContainActionID(ace.ACTION_ID, ace.ACTION_ID[])" },
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    position = { "via.Transform", "get_Position()" },
    safe = { "app.NpcPartnerUtil", "inSafetyArea(via.vec3)" },
    partner = { "app.NpcAccessor", "get_PartnerController()" },
    detector = { "app.NpcPartnerController", "get_CombatDetector()" },
    valid = { "app.cEnemyBrowser", "get_IsCharacterValid()" },
    emValid = { "app.cEnemyManageInfo", "get_CharacterValid()" },
    enemy = { "app.cEnemyManageInfo", "get_Character()" },
    manager = { "app.EnemyCharacter", "get_HealthMgr()" },
    health = { "app.cHealthManager", "get_MaxHealth()" },
    watcher = { "app.HunterCharacter", "get_StatusWatcher()" },
    history = { "app.mcHunterStatusWatcher", "get_AttackHistory()" },
    recent = { "app.HunterStatusWatchers.cHitHistory", "getHistoryData(System.Single)" },
    count = { "System.Collections.Generic.List`1<app.HunterStatusWatchers.cHitHistory.HISTORY_DATA>", "get_Count()" },
    item = { "System.Collections.Generic.List`1<app.HunterStatusWatchers.cHitHistory.HISTORY_DATA>", "get_Item(System.Int32)" },
    role = { "app.cNpcPartnerContext", "get_PartnerType()" },
    cache = { "app.cNpcPartnerContext", "get_PartnerCacheHolder()" },
    chance = { "app.cPartnerCacheHolder", "get_CheckAttackChanceCombatEnemy()" },
    value = { "app.cCacheHolderBase.cCacheBase`1<System.Boolean>", "get_Value()" },
    effect = { "app.user_data.NpcStreakActionData", "get_ActionEffectParam()" },
    spec = { "app.user_data.NpcStreakActionData.cNpcStreakEffectHolder", "get_Param()" },
    source = { "app.cNpcStreakEffect", "get_Access()" },
    entity = { "app.cNpcStreakEffect", "get_HunterEntity()" },
    dodge = { "app.NpcStreakEffects.cSetDodge_Action", "get_Param()" },
    mode = { "app.NpcStreakEffects.cSetDodge_ActionParam", "get_DodgeType()" },
    escape = { "app.NpcStreakEffects.cSetDodge_ActionParam", "get_IsEscapeDodge()" },
    long = { "app.NpcStreakEffects.cSetDodge_ActionParam", "get_IsUseLongBack()" },
}

local api = core.api(bindings)
local wp04 = core.enum("app.NpcDef.ID", "NPC102_00_007")
local wp06 = core.enum("app.NpcDef.ID", "NPC112_00_021")
local wp12 = core.enum("app.NpcDef.ID", "NPC101_00_030")
local margin = core.enum("app.cNpcPartnerRandomHolder.RANDOM_TYPE", "SIGN_MARGIN")
local alive = core.enum("app.HunterDef.DIE_TYPE", "NONE")
local dying = core.enum("app.HunterDef.ACTION_ATTR", "DIE")
local advisor = core.enum("app.NpcPartnerDef.PARTNER_TYPE", "ADVISOR")
local avoid = core.enum("app.NpcPartnerModules.cDodgeDirCalculator.DODGE_TYPE", "AVOID_ATTACK")

local escape = {
    minAngle = -90,
    maxAngle = 90,
    escape = { "ESCAPE_DODGE", "ESCAPE_DODGE_LAND", "SLIP_BACK_TO_STAND_UP" },
}

local active = {}
local fastTravel, contains, safe, installed

local function f32(value)
    return (string.unpack("f", string.pack("f", value)))
end

local percent = f32(0.01)

local function owner(access)
    local actor = slinger.actor(access)
    if actor and (actor.id == wp04 or actor.id == wp06 or actor.id == wp12) then
        return actor, active[actor.row]
    end
end

-- Beta 0xa34c4ec uses a percentage of max health and counts only this target.
local function damaged(player, target, info, elapsed)
    local health = info:call(api.enemy):call(api.manager):call(api.health)
    local limit = f32(health * 0.125 * percent)
    local recent = player:call(api.watcher):call(api.history):call(api.recent, elapsed)
    local key = target:get_field("TargetKey"):read_qword(0)
    local total = 0

    for i = 0, recent:call(api.count) - 1 do
        local hit = recent:call(api.item, i)
        if hit:get_field("TargetKey"):read_qword(0) == key then
            total = f32(total + hit:get_field("Attack"))
            if total > limit then
                return true
            end
        end
    end

    return false
end

local function ended(actor, access, elapsed)
    local master = sdk.get_managed_singleton("app.PlayerManager"):call(api.master)
    local player = master and master:call(api.playerValid) and master:call(api.hunter)
    if not player or player:call(api.status):call(api.death) ~= alive then
        return true
    end

    local controller = player:call(api.controller)
    local action = controller:call(api.current)
    if action and action:get_type_definition():is_a("app.cHunterActionBase") and action:call(api.attr, dying) then
        return true
    end

    if contains:call(nil, controller:call(api.id), assert(fastTravel:get_data(nil))) then
        return true
    elseif actor.partner:call(api.role) == advisor then
        return false
    end

    local position = player:call(api.object):call(api.transform):call(api.position)
    if safe:call(nil, position) then
        return true
    end

    local detector = access:call(api.partner):call(api.detector)
    local target = detector:get_field("_TargetState")
    local browser = target:get_field("EmBrowser")
    local info = target:get_field("EmInfo")
    if not browser or not browser:call(api.valid) or not info or not info:call(api.emValid)
        or damaged(player, target, info, elapsed) then
        return true
    end

    local cache = actor.partner:call(api.cache)
    return cache and cache:call(api.chance):call(api.value)
end

local function decide(actor, access, state, param)
    local manager = sdk.get_managed_singleton("app.NpcManager")
    local holder = manager:call(api.partners):call(api.notifications)
    local signal = holder:call(api.signal)
    if not signal:call(api.enabled) then
        return false
    end

    -- Beta 0x408986 clears IGNORE_SIGN when the last attack chance ends.
    local ignored = holder:call(api.ignored):call(api.enabled)
    if ignored then
        local world = manager:call(api.analyzer)
        local analyzer = world and world:call(api.partnersAnalyzer)
        local combat = analyzer and analyzer:call(api.combat)
        if not combat or combat:call(api.attackChance) then
            return false
        end
    end

    -- Only retire this signal for the private roster. activeNotify increments Count.
    local key, count = signal:get_address(), signal:get_field("Count")
    if state.signal == key and state.count == count then
        return false
    end

    local elapsed = signal:call(api.elapsed)
    if elapsed < 3 then
        return true
    elseif ended(actor, access, elapsed) then
        state.signal, state.count = key, count
        return false
    end

    -- Beta 0x1691af7 reads the cached roll on a fresh signal, even after three seconds.
    if param:call(api.margin) then
        local continuing = signal:call(api.continuing)
        local fresh = continuing and state.signal == key and state.count + 1 == count
        if fresh or (ignored and not continuing) then
            local roll = actor.partner:call(api.random):call(api.roll, margin)
            return elapsed > f32(0.5 + 1.5 * roll)
        end
    end

    if ignored then
        return true
    end
end

local function selectSign(args)
    if not next(active) then
        return
    end

    local instance = sdk.to_managed_object(args[2])
    local access = instance:call(api.access)
    local actor, state = owner(access)
    local param = state and instance:call(api.param)
    if not param or not core.same(param, state.checks[param:get_address()]) then
        return
    end

    local frame = thread.get_hook_storage()
    frame.row = actor.row
    frame.row.depth = frame.row.depth + 1
    frame.allow = decide(actor, access, state, param)
    if frame.allow ~= nil then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function selected(value)
    local frame = thread.get_hook_storage()
    if frame.row then
        frame.row.depth = frame.row.depth - 1

        if frame.allow ~= nil then
            return sdk.to_ptr(frame.allow and 1 or 0)
        end
    end

    return value
end

local function beginJump(args)
    if not next(active) then
        return
    end

    local instance = sdk.to_managed_object(args[3])
    local access = instance:call(api.source)
    local actor, state = owner(access)
    if not state or not core.same(instance:call(api.dodge), state.dodge) then
        return
    end

    local slot = {
        actor = actor,
        state = state,
        key = access:get_address(),
        instance = instance,
        output = args[1],
    }

    actor.row.depth = actor.row.depth + 1
    return slot
end

local function applyJump(slot, value)
    local instance = slot.instance
    local access = instance:call(api.source)
    local actor, state = owner(access)
    if actor ~= slot.actor or state ~= slot.state or access:get_address() ~= slot.key
        or not core.same(instance:call(api.dodge), state.dodge) or not instance:call(api.entity):get_field("_WeaponHandling") then
        return
    end

    assert(sdk.to_int64(value) == sdk.to_int64(slot.output))
    local action = sdk.to_valuetype(sdk.to_ptr(sdk.to_int64(value) & 0x7fffffffffffffff), "app.NPC_HUNTER_ACTION")

    local runtime = effects.new({
        data = escape,
        enums = state.enums,
        canJump = effects.canJump,
        lookup = function(_, key)
            if key == slot.key and active[actor.row] == state and slinger.actor(access) == actor then
                return slot
            end
        end,
    })

    runtime:jump(slot, instance, action:get_field("<StickInputWorldVec>k__BackingField"))
end

local function endJump(slot, value)
    core.guard("Support Hunter sign dive", applyJump, slot, value)
    slot.actor.row.depth = slot.actor.row.depth - 1
end

local function method(key)
    return assert(sdk.find_type_definition(bindings[key][1]):get_method(api[key]))
end

function sign.install()
    if not installed then
        for key in pairs(bindings) do
            assert(api[key], "Missing sign binding " .. key)
        end

        assert(wp04 and wp06 and wp12 and margin and alive and dying and advisor and avoid)
        fastTravel = assert(sdk.find_type_definition("app.NpcPartnerDef"):get_field("ActionTable_FastTravel"))
        contains, safe = method("contains"), method("safe")
        assert(partner.watchJump(beginJump, endJump))

        sdk.hook(method("evaluate"), function(args)
            return core.guard("Support Hunter sign", selectSign, args)
        end, selected)

        installed = true
    end

    return true
end

local function private(inputs, name)
    local item = assert(inputs[name])
    assert(item:call(api.path):lower():gsub("\\", "/") == "ascendance/quest/support/plans/sign/" .. name .. ".user", name)
    return item
end

function sign.prepare(row, inputs)
    assert(installed and not active[row])
    local layer = private(inputs, "hntsign_active_aitablelayer")
    local escapeData = private(inputs, "cbtcmn_dodgeescape_streakaction")
    local rules = layer:call(api.conditions)
    assert(arrays.length(rules) == 2)
    local holder = arrays.entry(rules, 0)
    local check = holder:call(api.condition)
    local dodge = escapeData:call(api.effect):call(api.spec)

    assert(holder:call(api.invert) == false and holder:call(api.continue)
        and check:get_type_definition():is_a("app.NpcAITableConditions.cCheckSign_Param")
        and check:call(api.ex) == false and check:call(api.ignore) and check:call(api.margin)
        and check:call(api.reaction) == false and check:call(api.self))

    assert(dodge:get_type_definition():is_a("app.NpcStreakEffects.cSetDodge_ActionParam")
        and dodge:call(api.mode) == avoid and dodge:call(api.escape) and dodge:call(api.long) == false)

    local checks = { [check:get_address()] = check }

    for _, key in ipairs({ "cbtcmn_rideoffporterwpon", "cbtcmn_rideoffporter", "cbtcmn_ridewaitporter" }) do
        local action = private(inputs, key .. "_aitableaction")
        local rule = arrays.entry(action:call(api.conditions), 0)
        local inverse = rule:call(api.condition)

        assert(rule:call(api.invert) and rule:call(api.continue) == false
            and inverse:get_type_definition():is_a("app.NpcAITableConditions.cCheckSign_Param")
            and inverse:call(api.ex) == false and inverse:call(api.ignore) and inverse:call(api.margin) == false
            and inverse:call(api.reaction) == false and inverse:call(api.self) == false)
        checks[inverse:get_address()] = inverse
    end

    active[row] = { checks = checks, dodge = dodge, enums = effects.prepare(escape) }
    return true
end

function sign.retire(row)
    local state = active[row]
    if state and row.depth ~= 0 then
        return false
    end

    if state then
        state.signal, state.count = nil, nil
    end

    return true
end

function sign.cleanup(row)
    if active[row] and row.depth ~= 0 then
        return false
    end

    active[row] = nil
    return true
end

return sign
