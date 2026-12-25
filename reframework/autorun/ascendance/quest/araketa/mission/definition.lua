local core = require("ascendance.core")
local identity = require("ascendance.enemy.identity")
local arrays = require("ascendance.enemy.arrays")

-- The route and enemy data keep the plains folder.
local plains = {
    shared = "ascendance/araketa/quest/plains/",
    level = 12,
    route = "c8aa5482-497e-5470-8c69-12b0ce7a849c",
    id = core.enum("app.MissionIDList.ID", "MISSION_4_19"),
    fixed = core.enum("app.MissionIDList.ID_Fixed", "MISSION_4_19"),
    root = "ascendance/araketa/quest/eyrie/",
    area = 3,
    subboss = "d6983c52-a572-5a26-abae-05c1f7aa30f0",
    stage = core.enum("app.FieldDef.STAGE", "ST405"),
    serial = core.enum("app.FieldDef.STAGE_Fixed", "ST405"),
    resident = "ascendance/araketa/quest/eyrie/resident.user",
    supplies = { path = "ascendance/araketa/quest/eyrie/_quest/supplyitemdata.user", count = 14 },
}

local bindings = {
    data = { "app.user_data.MissionData", "get_QuestData()" },
    fixed = { "app.StoryUtil.EnvironmentDataParts", "get_IsFixEnv()" },
    stage = { "app.cActiveQuestData", "getStage()" },
    weather = { "app.cActiveQuestData", "getEnvironmentType()" },
    start = { "app.cActiveQuestData", "getWorldTime()" },
    limit = { "app.cActiveQuestData", "getTimeLimit()" },
    condition = { "app.user_data.QuestData", "get_ClearCondition()" },
    targets = { "app.user_data.QuestData.cClearCondition", "get_TargetInfoArray()" },
    species = { "app.user_data.QuestData.cClearCondition.cTargetInfo", "get_EmID()" },
    extra = { "app.user_data.QuestData.cSubBossInfo", "get_EmID()" },
    supply = { "app.user_data.QuestData", "get_SupplyID()" },
    order = { "app.user_data.QuestData", "get_OrderCondition()" },
    mr = { "app.user_data.QuestData.cOrderCondition", "get_OrderMR()" },
}

local API = core.api(bindings)
local plenty = core.enum("app.EnvironmentType.ENVIRONMENT_Fixed", "FERTILITY")
local fertility = core.enum("app.EnvironmentType.ENVIRONMENT", "FERTILITY")
local nerscylla = core.enum("app.EnemyDef.ID", "EM0070_00_0")
local no_supply = core.enum("app.SupplyItemDef.ID", "INVALID")

function plains.conditions(active)
    -- The clock counts 100 units per hour (base 0x90e6bd0).
    return plains.stage and fertility and active:call(API.stage) == plains.stage and active:call(API.weather) == fertility
        and active:call(API.start) == 800 and active:call(API.limit) == 30
end

function plains.validate(mission, quest)
    for key in pairs(bindings) do
        if not API[key] then
            return nil, "missing quest binding " .. key
        end
    end

    local stage = plains.serial
    if not core.same(mission:call(API.data), quest) or quest:get_field("_Stage"):get_field("_Value") ~= stage then
        return nil, "unexpected quest field"
    end

    for key, count in pairs({ _QuestEnvironmentData = 1, _SetEnvironmentDataList = 0 }) do
        local weather = mission:get_field(key)
        if not weather or arrays.length(weather) ~= count then
            return nil, "fixed Plenty missing"
        end

        local env = count == 1 and arrays.entry(weather, 0)
        if env and (env:get_field("_StageType"):get_field("_Value") ~= stage
            or env:get_field("_EnvType"):get_field("_Value") ~= plenty or env:call(API.fixed) ~= true
            or env:get_field("_IsTransitionEnv") ~= false) then
            return nil, "fixed Plenty missing"
        end
    end

    if quest:call(API.order):call(API.mr) ~= 0 or quest:get_field("_RemMoney") ~= 0 or quest:get_field("_HRPoint") ~= 0
        or quest:get_field("_AddPoint") ~= 0 or mission:get_field("_HunterRankPoint") ~= 0
        or arrays.length(mission:get_field("_SubMissionRewardDataList")) ~= 0 then
        return nil, "unexpected rank requirement or quest rewards"
    end

    if quest:get_field("_IsSettingSupply") ~= true or quest:call(API.supply) ~= no_supply then
        return nil, "unexpected supply schedule"
    end

    local targets = quest:call(API.condition):call(API.targets)
    local target = targets and arrays.length(targets) == 1 and arrays.entry(targets, 0)
    local species = target and target:call(API.species)

    -- Mission810000 uses the serialized ID for both the alpha and the two followers.
    if not species or species < 0 or target:get_field("_TargetIDValue") ~= identity.fixed then
        return nil, "Araketa is unavailable"
    end

    local extras = quest:get_field("_SubBossInfoArray")
    if not extras or arrays.length(extras) ~= 3 or arrays.entry(extras, 0):call(API.extra) ~= species
        or arrays.entry(extras, 1):call(API.extra) ~= species or arrays.entry(extras, 2):call(API.extra) ~= nerscylla then
        return nil, "unexpected subbosses"
    end

    return true
end

return plains
