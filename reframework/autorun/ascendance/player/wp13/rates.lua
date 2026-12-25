local core = require("ascendance.core")
local weapon = require("ascendance.player.wpcommon.weapon")
local bowgun = require("ascendance.player.wpgun")
local param = require("ascendance.data.wp13").param
local rates = {}
local dragon = core.enum("app.WeaponGunDef.SHELL_TYPE", "DRAGON")
local charged = param.RapidBoostDragonChargeAmmoInfo

local API = core.api {
    catalog = { "app.PlayerManager", "get_Catalog()" },
    params = { "app.cPlayerCatalogHolder", "get_Wp13ActionParam()" },
    rapid = { "app.user_data.Wp13ActionParam", "get_RapidBoostAmmoInfo()" },
    weak = { "app.user_data.Wp13ActionParam", "get_WeakPointInfo()" },
    energy = { "app.user_data.Wp13ActionParam", "get_WeakPointBlastHitAddEnergy()" },
    bomb = { "app.user_data.Wp13ActionParam", "get_SetBombAttackRate()" },
    hunter = { "app.cHunterActionBase", "get_Chara()" },
    variable = { "app.cHunterWp13Handling", "get_VariableShellType()" },
    mark = { "app.cHunterActionArg", "setMarkedValue(System.Int32, System.Int32)" },
    shot = { "app.Wp13SubAction.cShootBase", "doEnter()" },
    rapid_shot = { "app.Wp13SubAction.cShootRapidBase", "doEnter()" },
    step = { "app.Wp13Action.cShootStepDodgeBase", "doEnter()" },
    step_exit = { "app.Wp13Action.cShootStepDodgeBase", "doExit()" },
    chaser = { "app.Wp13Action.cShootNormalVariableBase", "doEnter()" },
    rapid_chaser = { "app.Wp13Action.cShootRapidVariableBase", "doEnter()" },
    burst = { "app.Wp13Action.cShootRapidVariableBase", "doUpdate()" },
    last = { "app.Wp13Action.cShootRapidVariableEnd", "doUpdate()" },
    cost = { "app.user_data.Wp13ActionParam.cRapidBoostAmmoInfos", "getSubEnergy(System.Int32)" },
}

local fields = {
    "MaxShootCount",
    "MaxVariableExShootCount",
    "MaxRapidVariableExShootCount",
    "RapidVariableShootInterval",
    "RapidShootInterval",
    "RapidShootEndInterval",
    "SubEnergy",
}

local function rates_array(saved, array, values)
    for i, value in ipairs(values) do
        local old = array:get_element(i - 1)
        if old ~= value then
            local offset = 0x20 + (i - 1) * 4
            saved[#saved + 1] = { array, offset, old }
            array:write_float(offset, value)
        end
    end
end

function rates.apply(wp)
    if wp.rates then
        return
    end

    local manager = sdk.get_managed_singleton("app.PlayerManager")
    local catalog = manager and manager:call(API.catalog)
    local params = catalog and catalog:call(API.params)
    if not params then
        return
    end

    wp.rates = { changes = {} }
    local rows = params:call(API.rapid):get_field("_RapidBoostAmmoInfos")

    for i, row in ipairs(param.RapidBoostAmmoInfo.RapidBoostAmmoInfos) do
        local obj = rows:get_element(i - 1)

        for _, key in ipairs(fields) do
            wp.replace(wp.rates, obj, "_" .. key, row[key])
        end
    end

    wp.replace(wp.rates, params:call(API.weak), "_ReloadAmmoTime", param.WeakPointInfo.ReloadAmmoTime)
    rates_array(wp.rates, params:call(API.energy), param.WeakPointBlastHitAddEnergy)
    rates_array(wp.rates, params:call(API.bomb), param.SetBombAttackRate)
end

-- setVariableShellType (0x5ca09ac). Both base game sub actions inline this assignment.
local function assign(wp, p, action)
    local shot = wp.dragon_fired
    local class = action:get_type_definition()
    local full = shot and not shot.assigned and not shot.airborne and p.handling:call(wp.api.selected) == dragon
        and (shot.id == wp.data.actions.sub_cShootHigh[2] and class:is_a("app.Wp13SubAction.cShootHigh")
            or shot.id == wp.data.actions.sub_cShootRapidHigh[2] and class:is_a("app.Wp13SubAction.cShootRapidHigh"))
    wp.charged_chaser = full and p.handling:get_address() or nil

    if full then
        shot.assigned = true
    else
        wp.dragon_fired = nil
    end

    return full
end

function rates.chaser(wp, p)
    return wp.charged_chaser and wp.charged_chaser == p.handling:get_address() and p.handling:call(API.variable) == dragon
        and p.handling:call(wp.api.selected) == dragon
end

-- cShootStepDodgeBase saves the charge for Chaser Shot and clears it on exit (0x6046f9a, 0x5f1ce31).
local function step(wp, p)
    local d = wp.dragon
    local full = d and d.full and not d.riding and core.same(d.handling, p.handling)
        and p.handling:call(wp.api.selected) == dragon
    bowgun.stop_charge(wp, p)
    wp.dragon_fired = nil
    wp.charged_step = full
    wp.charged_chaser = full and p.handling:get_address() or nil
    return full
end

local function step_exit(wp)
    wp.charged_step = nil
end

local function intervals(_, action)
    action:set_field("_MaxIntervalTime", charged.RapidShootInterval)
    action:set_field("_MaxIntervalEndTime", charged.RapidShootEndInterval)
end

-- Both doEnter methods also put _MaxShootCount in marked value 1 (0xa2065ef and 0x45d2e62).
local function volley(p, action)
    local rapid = action:get_type_definition():is_a("app.Wp13Action.cShootRapidVariableBase")
    local count = rapid and charged.MaxRapidVariableExShootCount or charged.MaxVariableExShootCount
    action:set_field("_MaxShootCount", count)

    if rapid then
        action:set_field("_MaxIntervalTime", charged.RapidVariableShootInterval)
    end

    p.hunter:call(core.API.hunter_context):call(core.API.action_arg):call(API.mark, count, 1)
end

function rates.install(wp)
    local costs = {}

    function wp.step_recoil(context)
        return costs[sdk.to_int64(context)] == step
    end

    local function hook(class, method, check, apply)
        sdk.hook(sdk.find_type_definition(class):get_method(method), function(args)
            if not (wp.dragon_fired or wp.charged_chaser or wp.charged_step or check == step and wp.dragon or next(costs)) then
                return
            end

            local p = wp.player()
            local action = p and sdk.to_managed_object(args[2])
            local local_charge = action and core.same(action:call(API.hunter), p.hunter)
                and core.guard("Dragon Ammo", check, wp, p, action)
            local context, scope = sdk.to_int64(args[1]), thread.get_hook_storage()
            scope.context, scope.previous = context, costs[context]
            costs[context] = local_charge and check or nil

            if local_charge and apply then
                scope.player, scope.action = p, action
            end
        end, function(result)

            local scope = thread.get_hook_storage()
            if scope.context then
                costs[scope.context] = scope.previous
            end

            if scope.action then
                core.guard("Dragon Ammo", apply, scope.player, scope.action)
            end

            return result
        end)
    end

    hook("app.Wp13SubAction.cShootBase", API.shot, assign)
    hook("app.Wp13SubAction.cShootRapidBase", API.rapid_shot, assign, intervals)
    hook("app.Wp13Action.cShootStepDodgeBase", API.step, step)
    hook("app.Wp13Action.cShootStepDodgeBase", API.step_exit, step_exit)
    hook("app.Wp13Action.cShootNormalVariableBase", API.chaser, rates.chaser, volley)
    hook("app.Wp13Action.cShootRapidVariableBase", API.rapid_chaser, rates.chaser, volley)
    hook("app.Wp13Action.cShootRapidVariableBase", API.burst, rates.chaser)
    hook("app.Wp13Action.cShootRapidVariableEnd", API.last, rates.chaser)

    -- Only the firing action's VM context uses the charged cost (0x9f075a2, 0x45d3454, 0x92fcd1b).
    sdk.hook(sdk.find_type_definition("app.user_data.Wp13ActionParam.cRapidBoostAmmoInfos"):get_method(API.cost), function(args)
        if costs[sdk.to_int64(args[1])] and sdk.to_int64(args[3]) & 0xffffffff == dragon then
            thread.get_hook_storage().charged = true
        end
    end, function(result)

        return thread.get_hook_storage().charged and sdk.float_to_ptr(charged.SubEnergy) or result
    end)
end

function rates.reset(wp)
    if wp.rates then
        for _, saved in ipairs(wp.rates) do
            saved[1]:write_float(saved[2], saved[3])
        end

        weapon.restore(wp.rates)
        wp.rates = nil
    end
end

return rates
