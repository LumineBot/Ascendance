local core = require("ascendance.core")
local guards = {}

local METHODS = {
    carve = { "app.EnemyLostParts", "setHagitori()" },
    reward = { "app.EnemyRewardUtil", "getRewardItemData(app.EnemyDef.ID, app.EnemyReward.RewardType, System.Int32, System.Int32)" },
    extra = { "app.EnemyRewardUtil", "getAddRewardItemData(app.EnemyDef.ID, app.EnemyReward.RewardType, System.Int32)" },
}

local api = core.api(METHODS)
local owners = {}
local installed

local function blocked(id)
    local owner = owners[id]
    return owner and owner.matches()
end

local function carve(args)
    local part = sdk.to_managed_object(args[2])

    -- The native skip flag returns here before applying meal and hunter bonuses.
    if part and blocked(part:get_field("_EmID")) then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function reward(args)
    if blocked(sdk.to_int64(args[2]) & 0xffffffff) then
        thread.get_hook_storage().empty = true
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function result(value)
    if thread.get_hook_storage().empty then
        return sdk.to_ptr(0)
    end

    return value
end

function guards.install()
    if installed ~= nil then
        return installed
    end

    installed = false

    for name in pairs(METHODS) do
        if not api[name] then
            return false
        end
    end

    core.shared_pre("app.EnemyLostParts", api.carve, carve)
    local td = sdk.find_type_definition("app.EnemyRewardUtil")

    for _, method in ipairs({ api.reward, api.extra }) do
        sdk.hook(td:get_method(method), function(args)
            return core.guard("quest enemy drops", reward, args)
        end, result)
    end

    installed = true
    return true
end

function guards.prepare(definition, matches)
    if not installed or not definition or type(matches) ~= "function" then
        return false
    end

    local id = definition.enemy
    if type(id) ~= "number" or id < 0 or math.type(id) ~= "integer" then
        return false
    end

    if owners[id] then
        return owners[id].definition == definition and owners[id].matches == matches
    end

    owners[id] = { definition = definition, matches = matches }
    return true
end

function guards.cleanup(definition)
    local owner = owners[definition.enemy]
    if owner and owner.definition == definition then
        owners[definition.enemy] = nil
    end
end

return guards
