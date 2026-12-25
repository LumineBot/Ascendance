local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local slinger = require("ascendance.quest.common.support.slinger")
local gates = {}

local bindings = {
    conditions = { "app.user_data.NpcAITableData", "get_ConditionParams()" },
    param = { "app.user_data.NpcAITableData.cNpcAITableConditionHolder", "get_Param()" },
    bullet = { "app.NpcAITableConditions.cCheckBulletTypeApplied", "doEvaluate()" },
    gauge = { "app.NpcAITableConditions.cCheckEnergyGauge", "doEvaluate()" },
    bulletParam = { "app.NpcAITableConditions.cCheckBulletTypeApplied", "get_Param()" },
    gaugeParam = { "app.NpcAITableConditions.cCheckEnergyGauge", "get_Param()" },
    type = { "app.NpcAITableConditions.cCheckBulletTypeApplied_Param", "get_BulletType()" },
    compare = { "app.NpcAITableConditions.cCheckEnergyGauge_Param", "get_Compare()" },
    value = { "app.NpcAITableConditions.cCheckEnergyGauge_Param", "get_CompareValue()" },
    access = { "app.cNpcAITableCondition", "get_Access()" },
    entity = { "app.cNpcAITableCondition", "get_HunterEntity()" },
    hunter = { "app.cNpcEntityExtendHunterBase", "get_HunterCharacter()" },
    applied = { "app.cNpcHunterWp12Handling", "checkWp12EnergyBulletApplied(app.NpcStreakEffects.cShootEnergy_Action.BULLET_TYPE)" },
    enough = { "app.cNpcHunterWp12Handling", "checkEnoughEnergy(app.Wp12Def.ENERGY_BULLET_TYPE)" },
    minimum = { "app.cNpcHunterWp12Handling", "getWp12EnergyMinUsing(app.Wp12Def.ENERGY_BULLET_TYPE)" },
    amount = { "app.cNpcHunterWp12Handling", "checkEnoughEnergy(System.Single)" },
    settings = { "app.VariousDataManager", "get_Setting()" },
    resident = { "app.user_data.VariousDataManagerSetting", "get_NpcResident()" },
    weapons = { "app.user_data.NpcResident", "get_PartnerGlobalParam_Weapon()" },
    wp12 = { "app.user_data.NpcPartnerGlobalParam_Weapon", "get_Wp12()" },
    floor = { "app.user_data.NpcPartnerGlobalParam_Wp12", "getLowestUseGaugeESN_000()" },
}

local api = core.api(bindings)
local rosso = core.enum("app.NpcDef.ID", "NPC101_00_030")
local hbg = core.enum("app.WeaponDef.TYPE", "HEAVY_BOWGUN")
local normal = core.enum("app.Wp12Def.ENERGY_BULLET_TYPE", "STANDARD")
local gatling = core.enum("app.NpcStreakEffects.cShootEnergy_Action.BULLET_TYPE", "ESN_000")
local other = core.enum("app.NpcStreakEffects.cShootEnergy_Action.BULLET_TYPE", "ESN_001")
local atLeast = core.enum("app.NpcAITableConditions.cCheckEnergyGauge_Param.COMPARE", "OR_OVER")
local slots, hooks = {}, {}

local function evaluate(condition, key)
    local entity = condition:call(api.entity)
    local hunter = entity and entity:call(api.hunter)
    if not hunter or hunter:call(core.API.is_user) ~= false or hunter:call(core.API.weapon_type) ~= hbg then
        return false
    end

    local handling = entity:get_field("_WeaponHandling")
    if not handling or handling:get_type_definition():get_full_name() ~= bindings.applied[1] then
        return false
    end

    local first = handling:call(api.applied, gatling)

    if key == "bullet" then
        return first or handling:call(api.applied, other)
    end

    if not handling:call(api.enough, normal) then
        return false
    end

    local limit = handling:call(api.minimum, normal)

    if first then
        local manager = sdk.get_managed_singleton("app.VariousDataManager")
        local wp12 = manager:call(api.settings):call(api.resident):call(api.weapons):call(api.wp12)
        limit = math.max(limit, wp12:call(api.floor))
    end

    return handling:call(api.amount, limit)
end

local function before(key, args)
    if not next(slots) then
        return
    end

    local condition = sdk.to_managed_object(args[2])
    if condition:get_type_definition():get_full_name() ~= bindings[key][1] then
        return
    end

    local actor = slinger.actor(condition:call(api.access))
    local owned = actor and actor.id == rosso and slots[actor.row]
    if not owned then
        return
    end

    local param = condition:call(api[key .. "Param"])
    if not param or owned[param:get_address()] ~= key then
        return
    end

    local saved = thread.get_hook_storage()
    saved.row = actor.row
    saved.row.depth = saved.row.depth + 1
    saved.answer = core.guard("Rosso energy check", evaluate, condition, key) == true
    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function after(value)
    local saved = thread.get_hook_storage()
    if saved.row then
        saved.row.depth = saved.row.depth - 1
        return sdk.to_ptr(saved.answer and 1 or 0)
    end

    return value
end

function gates.install()
    assert(rosso and hbg and normal and gatling and other and atLeast)

    for key in pairs(bindings) do
        assert(api[key], key)
    end

    for _, key in ipairs({ "bullet", "gauge" }) do
        if not hooks[key] then
            local method = assert(sdk.find_type_definition(bindings[key][1]):get_method(api[key]))
            sdk.hook(method, function(args) return core.guard("Rosso energy check", before, key, args) end, after)
            hooks[key] = true
        end
    end

    return true
end

local function param(list, index, key)
    local item = arrays.entry(list, index):call(api.param)
    assert(item:get_type_definition():is_a(bindings[key][1] .. "_Param"))
    return item
end

function gates.prepare(row, inputs)
    assert(hooks.gauge and not slots[row] and row.depth == 0)
    local combo = inputs.cbtwp12_comboen_aitableaction:call(api.conditions)
    local down = inputs.cbtwp12_targetdownen_aitableaction:call(api.conditions)
    assert(arrays.length(combo) == 9 and arrays.length(down) == 3)
    local state = {}

    for _, item in ipairs({ param(combo, 7, "bullet"), param(down, 2, "bullet") }) do
        assert(item:call(api.type) == gatling and not state[item:get_address()])
        state[item:get_address()] = "bullet"
    end

    local gauge = param(combo, 8, "gauge")
    assert(gauge:call(api.compare) == atLeast and gauge:call(api.value) == 20)
    state[gauge:get_address()] = "gauge"
    slots[row] = state
    return true
end

function gates.cleanup(row)
    if row.depth ~= 0 then
        return false
    end

    slots[row] = nil
    return true
end

return gates
