local core = require("ascendance.core")
local weapon = require("ascendance.player.wpcommon.weapon")
local actions = require("ascendance.data.wp07").actions
local attachment = {}

local API = core.api {
    member = { "app.HunterCharacter", "get_CurrentNetworkMemberIndex()" },
    enemy = { "app.cHunterWp08Handling", "get_DischargeConstEmUniqueIndex()" },
    point = { "app.cHunterWp08Handling", "get_DischargeConstPointIndex()" },
    pending = { "app.cHunterContext", "get_NextActionArg()" },
    object = { "app.cHunterActionArg", "setMarkedObject(via.GameObject, app.HunterDef.MARKED_OBJECT_TYPE, System.Int32)" },
    write = { "app.cHunterActionArg", "setMarkedValue(System.Int32, System.Int32)" },
    has = { "app.cHunterActionArg", "hasMarkedValue(System.Int32)" },
    mark = { "app.cHunterActionArg", "getMarkedValue(System.Int32)" },
}

local axe = core.enum("app.WeaponDef.TYPE", "SLASH_AXE")
local gunlance = core.enum("app.WeaponDef.TYPE", "GUN_LANCE")
local monster = core.enum("app.HunterDef.MARKED_OBJECT_TYPE", "ENEMY")

-- doBaseActionEnter copies NextActionArg at 0x87276e0, 0x8727777 and 0x872794e.
function attachment.mark(p, target, starting)
    local context = p.hunter:call(core.API.hunter_context)
    local arg = context:call(starting and API.pending or core.API.action_arg)
    arg:call(API.object, target.object, monster, 0)
    arg:call(API.write, target.enemy, 0)
    arg:call(API.write, target.index, 1)
end

local function same_stake(other, enemy, point)
    local category, index = core.live_action(other)
    local swing, land = actions.cSwing, actions.cJumpFullBurstLand
    if not (category == swing[1] and index == swing[2] or category == land[1] and index == land[2]) then
        return false
    end

    -- cRevolvingSteakConstStart.doEnter (0x8a3ed23) reads the two marks on replicas.
    local context = other:call(core.API.hunter_context)
    local arg = context and context:call(core.API.action_arg)
    return arg and arg:call(API.has, 0) and arg:call(API.has, 1)
        and arg:call(API.mark, 0) == enemy and arg:call(API.mark, 1) == point
end

-- checkOtherPlayerConstSamePos (0x5e21880). The base game handles axe vs. axe at 0x87547a0.
local function same_point(other, p, enemy, point, continuing)
    local kind = other:call(core.API.weapon_type)
    if kind == gunlance then
        if not same_stake(other, enemy, point) then
            return false
        end
    elseif kind == axe and p.weapon == gunlance then
        local handling = other:call(core.API.handling)
        if not handling or not handling:get_type_definition():is_a("app.cHunterWp08Handling")
            or handling:call(API.enemy) ~= enemy or handling:call(API.point) ~= point then
            return false
        end
    else
        return false
    end

    return not continuing or other:call(API.member) <= p.hunter:call(API.member)
end

function attachment.occupied(p, enemy, point, continuing)
    return enemy ~= -1 and weapon.any_other_player(same_point, p, enemy, point, continuing)
end

function attachment.discharge(p, continuing)
    return attachment.occupied(p, p.handling:call(API.enemy), p.handling:call(API.point), continuing)
end

return attachment
