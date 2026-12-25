local core = require("ascendance.core")
local boost = require("ascendance.player.common.boost")
local shell = require("ascendance.player.wpcommon.shell")
local data = require("ascendance.data.wp02")
local gauge = {}

local API = core.api {
    supply = { "app.cHunterWp02Handling", "get_KijinGauge()" },
    spend = { "app.cHunterWp02Handling", "requestKijinGaugeResume(System.Single, System.Boolean)" },
    enough = { "app.cHunterWp02Handling", "checkKijinGaugeEnough(app.Wp02Def.KIJIN_USE_GAUGE_ACTION_TYPE)" },
    drain = { "app.cHunterWp02Handling", "updateKijinEnhancement(System.Boolean)" },
    value = { "app.cValueHolderF", "get_Value()" },
    set = { "app.cValueHolderF", "set(System.Single, System.Boolean)" },
    dance = { "app.Wp02Action.cRanbu1", "doEnter()" },
    hunter = { "app.cHunterActionBase", "get_Chara()" },
    detector = { "app.mcShellPlMikiri", "onSetup()" },
    settings = { "app.mcShellPlMikiri", "get_ParamMikiri()" },
    shell = { "ace.mcShellBase", "get_Shell()" },
    stamina = { "app.cHunterContext", "get_HunterStamina()" },
    check = { "app.cHunterStamina", "checkStaminaEnough(app.HunterStaminaUseTrigger.TYPE_Fixed)" },
}

local dodge = core.enum("app.HunterStaminaUseTrigger.TYPE_Fixed", "BASIC_DODGE")
local zero = core.enum("app.HunterStaminaUseTrigger.TYPE_Fixed", "ZERO")

local costs = {
    [core.enum("app.Wp02Def.KIJIN_USE_GAUGE_ACTION_TYPE", "RANBU_1")] = "_Ranbu1GaugeReduce",
    [core.enum("app.Wp02Def.KIJIN_USE_GAUGE_ACTION_TYPE", "RANBU_2")] = "_Ranbu2GaugeReduce",
    [core.enum("app.Wp02Def.KIJIN_USE_GAUGE_ACTION_TYPE", "RANBU_3")] = "_Ranbu3GaugeReduce",
    [core.enum("app.Wp02Def.KIJIN_USE_GAUGE_ACTION_TYPE", "CHAIN_1")] = "_KijinChain1GaugeReduce",
    [core.enum("app.Wp02Def.KIJIN_USE_GAUGE_ACTION_TYPE", "CHAIN_2")] = "_KijinChain2GaugeReduce",
}

local ranbu2 = core.enum("app.Wp02Def.KIJIN_USE_GAUGE_ACTION_TYPE", "RANBU_2")
local chain2 = core.enum("app.Wp02Def.KIJIN_USE_GAUGE_ACTION_TYPE", "CHAIN_2")
local rate = data.param.BoostKijinGaugeReduceRate
local just = core.enum("app.cShellminiParamPlMikiri.MIKIRI_TYPE", "WP02_JUST_DODGE")

function gauge.stamina(p, evade)
    local context = p.hunter:call(core.API.hunter_context)
    return context:call(API.stamina):call(API.check, evade and dodge or zero)
end

local function cost(p, field)
    return p.handling:get_field("_ActionParam"):get_field(field)
end

local function value(p)
    return p.handling:call(API.supply):call(API.value)
end

function gauge.guide(p)
    return value(p) >= cost(p, "_Ranbu2GaugeReduce")
end

local function enough(p, kind)
    if boost.active then
        return value(p) >= cost(p, costs[kind]) * rate
    end

    return p.handling:call(API.enough, kind)
end

function gauge.follow(p)
    if p.handling:get_field("_IsKijinOn") then
        if gauge.stamina(p) and enough(p, ranbu2) then
            return "cRanbu2"
        end
    elseif p.handling:get_field("_IsKijinEnhancement") and enough(p, chain2) then
        return "cKijinChain2"
    end
end

local function extend(wp, mini)
    local p = wp.player()
    local setting = mini:call(API.settings)
    if p and core.same(p.hunter, mini:get_field("_Hunter")) and setting and setting:get_field("_MikiriType") == just then
        local object = mini:call(API.shell)
        if object then
            local _, limit = shell.timing(object)
            shell.set_time(object, nil, limit * data.param.BoostJudgeTimeRate)
        end
    end
end

function gauge.hooks(wp)
    local owner = sdk.find_type_definition(wp.owner)

    local function active(args)
        local p = boost.active and wp.player()
        if p and core.same(p.handling, sdk.to_managed_object(args[2])) then
            return p
        end
    end

    sdk.hook(owner:get_method(API.spend), function(args)
        if active(args) then
            args[4] = sdk.float_to_ptr(sdk.to_float(args[4]) * rate)
        end
    end)

    local allowed

    sdk.hook(owner:get_method(API.enough), function(args)
        allowed = false
        local p = active(args)
        local field = p and costs[sdk.to_int64(args[3])]
        if field then
            allowed = core.guard("Demon Gauge check", function()
                return value(p) >= cost(p, field) * rate
            end)
        end
    end, function(retval)

        return allowed and sdk.to_ptr(1) or retval
    end)

    local draining, start

    sdk.hook(owner:get_method(API.drain), function(args)
        draining = active(args)
        start = draining and core.guard("Demon Gauge start", value, draining)
    end, function(retval)

        if start then
            core.guard("Demon Gauge drain", function()
                local remaining = value(draining)
                if remaining < start then
                    draining.handling:call(API.supply):call(API.set, start - (start - remaining) * rate, false)
                end
            end)
        end

        draining, start = nil, nil
        return retval
    end)

    -- The base game's cRanbu1 inlines the spend at 0x38eda17.
    local dancer, remaining

    sdk.hook(sdk.find_type_definition("app.Wp02Action.cRanbu1"):get_method(API.dance), function(args)
        local p = boost.active and wp.player()
        dancer, remaining = nil, nil

        if p and core.same(p.hunter, sdk.to_managed_object(args[2]):call(API.hunter)) then
            core.guard("Blade Dance I", function()
                local before, amount = value(p), cost(p, "_Ranbu1GaugeReduce")
                dancer, remaining = p, math.max(0, before - amount * rate)

                if before < amount and before >= amount * rate then
                    p.handling:call(API.supply):call(API.set, amount, false)
                end
            end)
        end
    end, function(retval)

        if dancer then
            core.guard("Blade Dance cost", function()
                dancer.handling:call(API.supply):call(API.set, remaining, false)
            end)

            dancer, remaining = nil, nil
        end

        return retval
    end)

    -- mcShellPlMikiri.onSetup, beta 0x10a4fd0
    local mini

    sdk.hook(sdk.find_type_definition("app.mcShellPlMikiri"):get_method(API.detector), function(args)
        mini = boost.active and wp.player() and sdk.to_managed_object(args[2])
    end, function(retval)

        if mini then
            core.guard("Perfect Evade", extend, wp, mini)
            mini = nil
        end

        return retval
    end)
end

return gauge
