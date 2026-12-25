local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local slinger = require("ascendance.quest.common.support.slinger")
local parry = {}

local bindings = {
    effectHolder = { "app.user_data.NpcStreakActionData", "get_ActionEffectParam()" },
    effectParam = { "app.user_data.NpcStreakActionData.cNpcStreakEffectHolder", "get_Param()" },
    effectAccess = { "app.cNpcStreakEffect", "get_Access()" },
    create = { "app.NpcStreakEffects.cHammerSuperCharge", "createHunterAction()" },
    createParam = { "app.NpcStreakEffects.cHammerSuperCharge", "get_Param()" },
    keep = { "app.cNpcEntityExtendHunter", "enableKeepCommand(app.PlayerCommand.TYPE)" },
    request = { "app.cNpcEntityExtendHunter", "requestBaseAction(ace.ACTION_ID, System.Nullable`1<via.vec3>)" },
    params = { "app.user_data.NpcAITableData", "get_ConditionParams()" },
    param = { "app.user_data.NpcAITableData.cNpcAITableConditionHolder", "get_Param()" },
    carrier = { "app.NpcAITableConditions.cCheckWp04SwayUseLimit", "doEvaluate()" },
    carrierParam = { "app.NpcAITableConditions.cCheckWp04SwayUseLimit", "get_Param()" },
    upper = { "app.NpcAITableConditions.cCanWp04ChargeUpperLv2Derived", "doEvaluate()" },
    upperParam = { "app.NpcAITableConditions.cCanWp04ChargeUpperLv2Derived", "get_Param()" },
    reaction = { "app.NpcAITableConditions.cDetectAttackReaction", "doEvaluate()" },
    reactionParam = { "app.NpcAITableConditions.cDetectAttackReaction", "get_Param()" },
    access = { "app.cNpcAITableCondition", "get_Access()" },
    holders = { "app.NpcAccessor", "get_HunterEntityHolders()" },
    base = { "app.cNpcEntityExtendHunterHolder", "get_HunterBase()" },
    npc = { "app.cNpcEntityExtendHunterHolder", "get_HunterNpcEntity()" },
    hunter = { "app.cNpcEntityExtendHunterBase", "get_HunterCharacter()" },
    object = { "via.Component", "get_GameObject()" },
    weapon = { "app.HunterCharacter", "get_WeaponType()" },
    flag = { "app.HunterCharacter", "checkWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    parryState = { "app.cHunterWeaponHandlingBase", "get_ParryState()" },
    reset = { "app.cNpcHunterWp04Handling", "isChargeToBeReset()" },
    level = { "app.cHunterWp04Handling", "get_ChargeLv()" },
    superLevel = { "app.cHunterWp04Handling", "get_SuperChargeLv()" },
    npcCore = { "app.NpcAccessor", "get_NpcCore()" },
    detect = { "app.NpcCharacterCore", "get_AttackDetectHolder()" },
    result = { "app.mcNpcAttackDetectHolder", "get_AreaResult()" },
    exists = { "app.mcNpcAttackDetectHolder.cAttackAreaResult", "isExist(System.Predicate`1<app.AttackAreaResult>)" },
    count = { "System.Collections.Generic.List`1<app.AttackAreaResult>", "get_Count()" },
    item = { "System.Collections.Generic.List`1<app.AttackAreaResult>", "get_Item(System.Int32)" },
    hits = { "app.AttackAreaResult", "get_DetectedDataList()" },
    hitCount = { "System.Collections.Generic.List`1<app.AttackAreaResult.DetectedData>", "get_Count()" },
    hit = { "System.Collections.Generic.List`1<app.AttackAreaResult.DetectedData>", "get_Item(System.Int32)" },
    hitType = { "app.AttackAreaResult.DetectedData", "get_ResultType()" },
    attack = { "app.AttackAreaResult.DetectedData", "get_AttackParam()" },
    shell = { "app.AttackAreaResult.DetectedData", "get_ShellIndex()" },
    remain = { "app.AttackAreaResult.DetectedData", "get_HitStartRemainFrame()" },
    option = { "app.NpcPartnerUtil", "getOptionValue(app.NpcPartnerDef.OPTION_TYPE)" },
}

local api = core.api(bindings)
local hammer = core.enum("app.NpcDef.ID", "NPC102_00_007")
local gun = core.enum("app.NpcDef.ID", "NPC101_00_030")
local wp04 = core.enum("app.WeaponDef.TYPE", "HAMMER")
local wp12 = core.enum("app.WeaponDef.TYPE", "HEAVY_BOWGUN")
local success = core.enum("app.HunterDef.PARRY_STATE", "SUCCESS")
local canCharge = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP04_CAN_SUPER_CHARGE")
local triple = core.enum("app.PlayerCommand.TYPE", "ATTACK_SP_00_01")
local lv2 = core.enum("app.Wp04Def.CHARGE_LV", "LV2")
local lv3 = core.enum("app.Wp04Def.SUPER_CHARGE_LV", "LV3")
local safe = core.enum("app.AttackAreaResult.RESULT_TYPE", "SAFE")
local danger = core.enum("app.AttackAreaResult.RESULT_TYPE", "DANGER")
local grab = core.enum("app.HitDef.DAMAGE_TYPE", "CATCH")
local option = core.enum("app.NpcPartnerDef.OPTION_TYPE", "PARRY")
local off = core.enum("app.Option.ON_OFF", "OFF")

local rows = {
    { "cbtwp04_parry_aitablelayer", 2, "carrier", "success" },
    { "cbtwp04_parrysuccessedcombo_aitableaction", 0, "carrier", "success" },
    { "cbtwp04_parryuppercharge_aitableaction", 0, "upper", 11 },
    { "cbtwp04_parry_charge_to_uppersupercharge_aitableaction", 0, "reaction", 64 },
    { "cbtwp04_parry_charge_to_uppersupercharge_aitableaction", 1, "carrier", "can" },
    { "cbtwp04_parryuppersupercharge_aitableaction", 0, "reaction", 65 },
    { "cbtwp04_parryuppersupercharge_aitableaction", 1, "carrier", "charging" },
    { "cbtwp04_parryuppersupercharge_aitableaction", 2, "carrier", "level" },
    { "cbtwp12_parry_aitableaction", 3, "reaction", 20 },
}

local states, scopes, hooks = {}, {}, {}
local methods, float = {}

local function single(n)
    return (string.unpack("f", string.pack("f", n)))
end

local function areaFor(access)
    local npc = access:call(api.npcCore)
    local holder = npc and npc:call(api.detect)
    local area = holder and holder:call(api.result)
    if area and core.same(area:get_field("_Access"), access) then
        return area
    end
end

-- Beta 88bc20. An earlier dangerous hit or non-parryable attack can veto a match.
local function window(area, startup, duration)
    if not area then
        return false
    end

    local results = area:get_field("_AttackAreaResultList")
    local found = false

    for i = 0, results:call(api.count) - 1 do
        local hits = results:call(api.item, i):call(api.hits)
        for j = 0, hits:call(api.hitCount) - 1 do
            local hit = hits:call(api.hit, j)
            local kind = hit:call(api.hitType)
            if kind ~= safe and not hit:call(api.shell):get_field("_HasValue") then
                local remain = hit:call(api.remain)
                local diff = single(remain - startup)
                if diff < 0 and (startup > 0 or remain > 0) then
                    if kind == danger then
                        return false
                    end
                else
                    if methods.option:call(nil, option) == off then
                        return false
                    end

                    local attack = hit:call(api.attack)
                    if attack and (attack:get_field("_DamageType") == grab or attack:get_field("_IsParryBreak")) then
                        return false
                    end

                    if diff < duration then
                        found = true
                    end
                end
            end
        end
    end

    return found
end

local function hammerCheck(kind, access, npc, hunter)
    if kind == 64 then
        return window(areaFor(access), 69, 8)
    elseif kind == 65 then
        return window(areaFor(access), 15, 8)
    elseif kind == "can" then
        return hunter:call(api.flag, canCharge)
    elseif kind == "charging" then
        local category, index = core.live_action(hunter)
        return category == 2 and (index == 76 or index == 77)
    end

    local npcWeapon = npc:get_field("_WeaponHandling")

    if kind == "success" then
        local weapon = npcWeapon and npcWeapon:get_field("_WeaponHandling")
        if weapon and weapon:call(api.parryState) == success then
            return true
        end

        -- Beta 1030860 uses 2/87..89. The same GUIDs occupy 2/88..90 here.
        local category, index = core.live_action(hunter)
        return category == 2 and index >= 88 and index <= 90
    end

    if not npcWeapon or not npcWeapon:get_type_definition():is_a("app.cNpcHunterWp04Handling") then
        return false
    end

    local weapon = npcWeapon:get_field("_WpHandling")

    if kind == "level" then
        return weapon and weapon:call(api.superLevel) < lv3
    end

    if kind == 11 and weapon and not npcWeapon:call(api.reset) and weapon:call(api.level) == lv2 then
        local area = areaFor(access)
        return area and area:call(api.exists, nil) and window(area, 13, 7)
    end

    return false
end

-- Base 7cab4ea fills the exact cancel offset. Read it while the caller's local is live.
local function capture(args)
    local current = scopes[sdk.to_int64(args[1])]
    if not current or current.checked or (sdk.to_int64(args[3]) & 0xffffffff) ~= 20
        or sdk.to_int64(args[4]) ~= current.npc or sdk.to_int64(args[2]) ~= current.info then
        return
    end

    local output = sdk.to_int64(args[5]) & 0x7fffffffffffffff
    if output ~= 0 then
        local frame = thread.get_hook_storage()
        frame.output, frame.outer = output, current
        current.checked = true
    end
end

local function captured(frame)
    frame.outer.offset = sdk.get_native_field(sdk.to_ptr(frame.output), float, "m_value")
end

local function shouldRun(frame, receiver, entry, args)
    local access = receiver:call(api.access)
    local actor = access and slinger.actor(access)
    local state = actor and states[actor.row]
    local owned = state and state[entry.address]
    if not owned or owned.kind ~= entry.kind or actor.id ~= entry.id or not core.same(owned.param, entry.param) then
        return
    end

    frame.row = actor.row
    frame.row.depth = frame.row.depth + 1
    local holders = access:call(api.holders)
    local npc = holders and holders:call(api.npc)
    local source = npc

    if entry.kind == "success" and holders then
        source = holders:call(api.base)
    end

    local hunter = source and source:call(api.hunter)
    if not npc or not hunter or not hunter:call(api.object) then
        return
    end

    if entry.id == hammer then
        if hunter:call(api.weapon) == wp04 then
            frame.answer = hammerCheck(entry.kind, access, npc, hunter) == true
        end

        return
    end

    local info = receiver:get_field("_ReactInfo")
    if info and hunter:call(api.weapon) == wp12 then
        frame.access, frame.info, frame.npc = access, info:get_address(), npc:get_address()
        frame.ctx = sdk.to_int64(args[1])
        frame.previous = scopes[frame.ctx]
        scopes[frame.ctx] = frame
    end
end

local function begin(args, key)
    if not next(states) then
        return
    end

    local receiver = sdk.to_managed_object(args[2])
    local param = receiver:call(api[key .. "Param"])
    local address = param and param:get_address()

    for _, state in pairs(states) do
        local entry = state[address]
        if entry and entry.key == key and core.same(entry.param, param) then
            local frame = thread.get_hook_storage()
            frame.answer = false
            core.guard("Support Hunter parry", shouldRun, frame, receiver, entry, args)

            if not frame.ctx then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end

            return
        end
    end
end

local function gunCheck(frame)
    local actor = slinger.actor(frame.access)
    return actor and actor.row == frame.row and actor.id == gun and window(areaFor(frame.access), single(120 + frame.offset), 47)
end

local function finish(value)
    local frame = thread.get_hook_storage()
    if frame.ctx then
        scopes[frame.ctx] = frame.previous

        if frame.offset ~= nil then
            frame.answer = core.guard("Support Hunter bowgun parry", gunCheck, frame) == true
        end
    end

    if frame.row then
        frame.row.depth = frame.row.depth - 1
    end

    if frame.answer ~= nil then
        return sdk.to_ptr(frame.answer and 1 or 0)
    end

    return value
end

-- Base 4183c9f passes an NPC_HUNTER_ACTION output, context and effect to slot 11.
local function checkCharge(args)
    if not next(states) then
        return
    end

    local effect = sdk.to_managed_object(args[3])
    local access = effect and effect:call(api.effectAccess)
    local actor = access and slinger.actor(access)
    local state = actor and actor.id == hammer and states[actor.row]
    local param = state and effect:call(api.createParam)
    local entry = param and state[param:get_address()]
    if entry and entry.key == "create" and core.same(entry.param, param) then
        local frame = thread.get_hook_storage()
        frame.out, frame.actor, frame.access = sdk.to_int64(args[1]), actor, access
        actor.row.depth = actor.row.depth + 1
    end
end

-- Beta 5cae81d also requests Super Charge when leaving the wound strike.
local function afterScar(frame, value)
    if frame.out ~= sdk.to_int64(value) or slinger.actor(frame.access) ~= frame.actor then
        return
    end

    local holders = frame.access:call(api.holders)
    local npc = holders and holders:call(api.npc)
    local hunter = npc and npc:call(api.hunter)
    if not hunter or not hunter:call(api.object) or hunter:call(api.weapon) ~= wp04 then
        return
    end

    local category, index = core.live_action(hunter)
    if category == 2 and index == 2 then
        local action, direction = core.action_id(2, 76), core.nullable_vec3()
        npc:call(api.keep, triple)
        npc:call(api.request, action, direction)
    end
end

local function hook(key)
    if not hooks[key] then
        sdk.hook(methods[key], function(args)
            return core.guard("Support Hunter parry lookup", begin, args, key)
        end, finish)

        hooks[key] = true
    end
end

function parry.install()
    if hooks.reaction then
        return true
    end

    assert(hammer and gun and wp04 and wp12 and success and canCharge and lv2 and lv3)
    assert(safe and danger and grab and option and off and triple and thread.get_hook_storage)

    for key, spec in pairs(bindings) do
        methods[key] = assert(sdk.find_type_definition(spec[1]):get_method(assert(api[key])), "Missing Support Hunter parry " .. key)
    end

    float = assert(sdk.find_type_definition("System.Single"))
    assert(float:get_field("m_value"))

    if not hooks.cancel then
        local td = assert(sdk.find_type_definition("app.user_data.NpcPartnerGlobalParam.cReactEnemyAttack"))
        local cancel = assert(td:get_method("checkCancelFrame"))
        sdk.hook(cancel, function(args)
            if next(scopes) then
                core.guard("Support Hunter cancel", capture, args)
            end
        end, function(value)

            local frame = thread.get_hook_storage()
            if frame.outer and (sdk.to_int64(value) & 1) ~= 0 then
                core.guard("Support Hunter cancel offset", captured, frame)
            end

            return value
        end)

        hooks.cancel = true
    end

    if not hooks.create then
        sdk.hook(methods.create, function(args)
            core.guard("Support Hunter Super Charge", checkCharge, args)
        end, function(value)

            local frame = thread.get_hook_storage()
            if frame.actor then
                core.guard("Support Hunter wound strike", afterScar, frame, value)
                frame.actor.row.depth = frame.actor.row.depth - 1
            end

            return value
        end)

        hooks.create = true
    end

    hook("carrier")
    hook("upper")
    hook("reaction")
    return true
end

function parry.prepare(row, inputs)
    assert(row and not states[row] and inputs)
    parry.install()
    local state = {}

    for _, spec in ipairs(rows) do
        local path, index, key, kind = table.unpack(spec)
        local user = assert(inputs[path], "Missing Support Hunter parry input " .. path)
        local all = user:call(api.params)
        assert(index < arrays.length(all), "Missing Support Hunter parry slot " .. path)
        local holder = arrays.entry(all, index)
        local param = holder and holder:call(api.param)
        assert(param and param:get_type_definition():is_a(bindings[key][1] .. "_Param"), "Unexpected Support Hunter parry " .. path)

        if key == "reaction" then
            assert(param:get_type_definition():is_a("app.NpcAITableConditions.cDetectAttackReaction_Param")
                and param:get_field("_ReactType_Fixed") == (kind == 20 and 20 or 10)
                and param:get_field("_CheckCancelDerived") == (kind == 20)
                and param:get_field("_IsNoHit") == false, "Unexpected Support Hunter reaction " .. path)
        end

        local address = param:get_address()
        assert(not state[address], "Duplicate Support Hunter parry " .. path)
        state[address] = { param = param, address = address, id = kind == 20 and gun or hammer, key = key, kind = kind }
    end

    for _, path in ipairs({ "cbtwp04_supercharge_streakaction", "cbtwp04_supercharge_afterscarattack_streakaction" }) do
        local user = assert(inputs[path], "Missing Support Hunter Super Charge " .. path)
        local holder = user:call(api.effectHolder)
        local param = holder and holder:call(api.effectParam)
        assert(param and param:get_type_definition():is_a("app.NpcStreakEffects.cHammerSuperCharge_Param"))
        local address = param:get_address()
        assert(not state[address], "Duplicate Support Hunter Super Charge " .. path)
        state[address] = { param = param, key = "create" }
    end

    states[row] = state
    return true
end

function parry.cleanup(row)
    if states[row] and row.depth ~= 0 then
        return false
    end

    states[row] = nil
    return true
end

return parry
