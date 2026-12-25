local core = require("ascendance.core")

local API = core.api {
    point = { "app.cHunterSightController", "checkCastForPointAttack(via.vec3, System.Single)" },
    cast = { "app.cHunterSightController", "checkCast(via.vec3, System.Single, System.Single, app.HunterCharacter, System.Boolean)" },
    update = { "app.cMasterPlayerControllerEntity", "updateSightTarget()" },
    sight = { "app.HunterCharacter", "get_SightController()" },
    aim = { "app.cHunterContext", "get_AimType()" },
    target = { "app.cHunterSightController", "get_TargetType()" },
    distance = { "app.cHunterSightController", "get_CamCheckToTargetDist()" },
    range = { "app.user_data.PlayerGlobalParam", "get_Slinger_Range()" },
    ray = { "app.user_data.PlayerGlobalParam", "get_Slinger_SightRayRange()" },
    state = { "app.cHunterContext", "set_AimTargetState(app.HunterDef.AIM_TARGET_STATE)" },
}

local focus = core.enum("app.HunterDef.AIM_TYPE", "POINT_ATTACK")
local weak = core.enum("app.HunterDef.AIM_TARGET_TYPE", "DAMAGE_WEAK_POINT")
local body = core.enum("app.HunterDef.AIM_TARGET_TYPE", "DAMAGE")
local inside = core.enum("app.HunterDef.AIM_TARGET_STATE", "IN_RANGE")
local outside = core.enum("app.HunterDef.AIM_TARGET_STATE", "OUT_OF_RANGE")

local function active(wp)
    local s = wp.state
    if s and s.name == "cBoostAim" and s.aim_range then
        return wp.player()
    end
end

local function settings(p, sight)
    if not core.same(p.hunter:call(API.sight), sight) then
        return
    end

    local context = p.hunter:call(core.API.hunter_context)
    if context:call(API.aim) == focus then
        local players = sdk.get_managed_singleton("app.PlayerManager")
        return players:call(core.API.catalog):call(core.API.global_param), context
    end
end

-- cHunterSightController.updateSight (0x4d8f85).
local function cast(p, args)
    local global = settings(p, sdk.to_managed_object(args[2]))
    if global then
        args[4] = sdk.float_to_ptr(global:call(API.ray))
    end
end

-- cMasterPlayerControllerEntity.updateSightTarget (0x12bb28).
local function target(p, entity)
    local sight = entity:get_field("_SightController")
    local global, context = settings(p, sight)
    if not global then
        return
    end

    local hit = sight:call(API.target)
    if hit == weak or hit == body then
        local valid = hit == weak and sight:call(API.distance) <= global:call(API.range)
        context:call(API.state, valid and inside or outside)
    end
end

return function(wp)
    local controller = sdk.find_type_definition("app.cHunterSightController")

    local function ray(args)
        local p = active(wp)
        if p then
            core.guard("Hook Slinger sight", cast, p, args)
        end
    end

    sdk.hook(controller:get_method(API.point), ray)
    sdk.hook(controller:get_method(API.cast), ray)

    sdk.hook(sdk.find_type_definition("app.cMasterPlayerControllerEntity"):get_method(API.update), function(args)
        if active(wp) then
            thread.get_hook_storage().aim = sdk.to_managed_object(args[2])
        end
    end, function(retval)

        local p = active(wp)
        if p then
            local entity = thread.get_hook_storage().aim
            if entity then
                core.guard("Hook Slinger reticle", target, p, entity)
            end
        end

        return retval
    end)
end
