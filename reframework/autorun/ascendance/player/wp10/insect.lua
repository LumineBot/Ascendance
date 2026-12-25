local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local fx = require("ascendance.fx")
local sound = require("ascendance.sound")
local orders = require("ascendance.player.wp10.insect_orders")
local data = require("ascendance.data.wp10")
local param = data.param
local attack = data.insect_attack
local kinsect = { prepare = orders.prepare, enter = orders.enter }

local API = core.api {
    insect = { "app.cHunterWp10Handling", "get_Insect()" },
    owner = { "app.cWp10InsectActionBase", "get_Insect()" },
    enter = { "app.cWp10InsectActionBase", "enter()" },
    change = { "app.Wp10Insect", "requestChangeAction(ace.ACTION_ID, System.Boolean)" },
    pass = { "app.Wp10InsectAction.cPassBase", "doEnter()" },
    pierce = { "app.Wp10InsectAction.cAttackPenetrate", "doEnter()" },
    fly = { "app.Wp10InsectAction.cAttackPenetrate", "doUpdate()" },
    motion = { "app.Wp10Insect", "get_InsectMotion()" },
    set = { "app.Wp10Insect.cWp10InsectMotionSupporter", "setMotion(System.Int32, System.UInt32)" },
    over = { "app.Wp10Insect.cWp10InsectMotionSupporter", "isMotionEnd()" },
    stock = { "app.Wp10Insect", "addExtraStockNum()" },
    clear = { "app.Wp10Insect", "clearHoverTimer()" },
    auto = { "app.Wp10InsectAction.cAutoAttack", "doUpdate()" },
    hit = { "app.Wp10InsectAction.cHit", "doUpdate()" },
    marked = { "app.cHunterWp10Handling", "isMarkingShellEnable()" },
    reset = { "app.Wp10Insect", "resetHitID(app.Wp10InsectDef.INSECT_ATK_TYPE)" },
    collide = { "app.Wp10Insect", "requestActiveAttackCol(app.Wp10InsectDef.INSECT_ATK_TYPE)" },
    flag = { "app.Wp10Insect", "onInsectActionFlag(app.Wp10InsectDef.INSECT_ACTION_FLAG)" },
    pos = { "app.Wp10Insect", "get_TargetPos()" },
    speed = { "app.Wp10Insect", "getGrowParam_Speed()" },
    move = { "app.Wp10Insect", "moveToPos(via.vec3, System.Single, System.Boolean)" },
    velocity = { "app.Wp10Insect", "setMovedVelocity()" },
    terrain = { "app.Wp10Insect", "enableCheckHitTerrain(System.Boolean)" },
    wall = { "app.Wp10Insect", "get_IsHittedTerrain()" },
    object = { "via.Component", "get_GameObject()" },
    value = { "app.cValueHolderF", "get_Value()" },
}

local penetrate = core.enum("app.Wp10InsectDef.INSECT_ACTION_FLAG", "HIT_PENETRATE")
local multi = core.enum("app.Wp10InsectDef.INSECT_ACTION_FLAG", "MULTI_HIT_ACTION")

local function get_insect(p)
    return p.handling:call(API.insect)
end

local function send(wp, insect, index, name)
    wp.next_flight = name
    insect:call(API.change, core.action_id(0, index), false)
end

local function stop_effect(wp)
    if wp.insect_effect then
        fx.stop(wp.insect_effect)
        wp.insect_effect = nil
    end
end

local function flight(wp, action)
    local insect = action:call(API.owner)
    if not core.same(wp.insect, insect) then
        return
    end

    local td = action:get_type_definition()
    local next = wp.next_flight
    local previous = wp.flight
    local name

    if td:is_a("app.Wp10InsectAction.cAttackPenetrate") then
        name = next
    elseif td:is_a("app.Wp10InsectAction.cPassSpinOver") then
        if next == "combo" then
            name = next
        elseif wp.state and wp.state.name == "tornado" then
            name = "tornado"
        end
    elseif td:is_a("app.Wp10InsectAction.cDiveAttack") and boost.active then
        name = "dive"
        insect:call(API.stock)
    elseif td:is_a("app.Wp10InsectAction.cAutoAttack") then
        name = "auto"
    elseif td:is_a("app.Wp10InsectAction.cHit") then
        if previous == "auto" or previous == "dive" then
            name = previous .. "_hit"
        end
    elseif td:is_a("app.Wp10InsectAction.cAirIdle") then
        if previous == "dive" or previous == "dive_hit" then
            name = "dive_end"
            wp.finishing = action
        elseif wp.drill and wp.drill.phase == 2 then
            wp.finishing = action
        end
    end

    stop_effect(wp)
    wp.flight, wp.next_flight, wp.drill = name, nil, nil
end

-- cAutoAttack (0x60d473a) checks the mark before collision, cAutoAttackHit (0x60ca1cd) at motion end.
local function check_mark(wp, insect)
    if wp.flight == "auto" or wp.flight == "auto_hit" and insect:call(API.motion):call(API.over) then
        if not wp.player().handling:call(API.marked) then
            send(wp, insect, 4)
            return 1
        end
    end
end

-- cDiveAttackBoost.doEnter (0xc9dc3e6).
local function dive_motion(wp, args)
    if not wp.insect or not core.same(wp.insect:call(API.motion), sdk.to_managed_object(args[2]))
        or sdk.to_int64(args[3]) & 0xffffffff ~= 0 then
        return
    end

    local motion = sdk.to_int64(args[4]) & 0xffffffff
    if motion == 0 and wp.finishing then
        wp.finishing:set_field("_IsOtherMotPlaying", true)
        return true
    elseif wp.flight == "dive" and (motion == 7 or motion == 8) then
        args[4] = sdk.to_ptr(motion == 7 and 111 or 112)
    end
end

-- cBoostBatonSpinSlashSuper (0x6004b80) and cExNeutralTriAttack (0x78bfa00).
local function pass(wp, insect, action)
    if wp.flight == "tornado" then
        action:set_field("_MotionSetID", 114)
        action:set_field("_AttackType", attack.BOOST_BUTON_SPIN_SLASH_SUPER)
        action:set_field("_MoveDistZ", 5.32)
    elseif wp.flight == "combo" then
        action:set_field("_MotionSetID", 116)
        action:set_field("_AttackType", attack.NEUTRAL_TRI_ATTACK)
        action:set_field("_MoveDistZ", 3)
        insect:call(API.stock)
    end
end

local function start_drill(wp, insect)
    if wp.flight ~= "drill" then
        return
    end

    wp.drill = { phase = 0, hits = 0, delay = 0 }
    insect:call(API.motion):call(API.set, 0, 110)
    insect:call(API.reset, attack.TORNADO)
    insect:call(API.stock)
    return 0
end

-- cAttackTornado.doUpdate (0x6019bb0).
local function drill(wp, insect)
    local state = wp.drill
    if not state then
        return
    end

    if insect:get_field("Stamina"):call(API.value) <= 0 then
        send(wp, insect, 4)
        return 1
    end

    insect:call(API.flag, penetrate)
    insect:call(API.collide, attack.TORNADO)
    local target = insect:call(API.pos)
    if not target:get_field("_HasValue") then
        return 0
    end

    local pos = target:get_field("_Value")
    insect:call(API.move, pos, insect:call(API.speed), state.phase ~= 0)
    insect:call(API.terrain, true)

    if insect:call(API.wall) then
        insect:call(API.clear)
        send(wp, insect, 8)
        return 1
    end

    local distance = (pos - core.position(insect:call(API.object))):length()
    local motion = insect:call(API.motion)

    if distance < param.InsectAttackEndMotDist and state.phase ~= 2 then
        state.phase = 2
        motion:call(API.set, 0, 112)
    end

    if distance < param.InsectMoveArriveDist then
        insect:call(API.clear)
        insect:call(API.velocity)
        send(wp, insect, 7)
        return 1
    elseif state.phase == 0 and motion:call(API.over) then
        state.phase = 1
        motion:call(API.set, 0, 111)
    end

    return 0
end

local function flight_hook(wp, owner, method, fn)
    if not method then
        return
    end

    local result

    sdk.hook(sdk.find_type_definition(owner):get_method(method), function(args)
        result = nil

        if not wp.insect or not wp.player() then
            return
        end

        local action = sdk.to_managed_object(args[2])
        if core.same(action:call(API.owner), wp.insect) then
            result = core.guard("Kinsect flight", fn, wp, wp.insect, action)
            if result then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end
    end, function(retval)

        if result then
            return sdk.to_ptr(result)
        end

        return retval
    end)
end

local function collision(wp, method, active)
    if not method then
        return
    end

    sdk.hook(sdk.find_type_definition("app.Wp10Insect"):get_method(method), function(args)
        if not wp.flight or not wp.player() or not core.same(wp.insect, sdk.to_managed_object(args[2])) then
            return
        end

        local kind = sdk.to_int64(args[3]) & 0xffffffff
        if wp.flight == "auto" and kind == 0 then
            kind = attack.AUTO_ATTACK
        elseif wp.flight == "pierce" and kind == 1 then
            kind = attack.TORNADO_SUB
        elseif wp.flight == "dive" and kind == 2 then
            kind = attack.BOOST_DIVE
        end

        if kind >= 100 then
            args[3] = sdk.to_ptr(kind)

            if active and kind ~= attack.AUTO_ATTACK then
                wp.insect:call(API.flag, multi)
            end
        end
    end)
end

local function effect(wp, p, insect)
    if wp.flight ~= "dive" and wp.flight ~= "drill" or fx.alive(wp.insect_effect) then
        return
    end

    local entry = data.effects.kinsect
    local parent = insect:call(API.object):call(core.API.object_transform)
    wp.insect_effect = fx.play { path = entry.path, parent = parent, joint = entry.joint, kind = "weapon" }
    if wp.insect_effect then
        sound.trigger(p.hunter, entry.sound)
    end
end

function kinsect.update(wp, p, state)
    local insect = get_insect(p)
    if not core.same(insect, wp.insect) then
        kinsect.leave(wp)
        wp.insect = insect
    end

    if not insect then
        return
    end

    orders.update(wp, p, state, insect)

    if wp.drill then
        wp.drill.delay = wp.drill.delay - p.seconds
    elseif wp.flight == "dive_end" then
        local action = insect:get_field("_ActionController"):call(core.API.action_object)
        if action and action:get_field("_IdleTimer") > param.InsectAutoBackTimeBoostDiveAttack then
            send(wp, insect, 4)
        end
    end

    effect(wp, p, insect)
end

function kinsect.leave(wp)
    stop_effect(wp)
    wp.insect, wp.flight, wp.drill, wp.next_flight, wp.finishing = nil, nil, nil, nil, nil
    wp.sub_boost, wp.insect_attack, wp.insect_back = nil, nil, nil
    wp.charging, wp.auto_charge, wp.auto_frame, wp.release_required = nil, nil, nil, nil
end

function kinsect.install(wp)
    wp.get_insect = get_insect
    wp.send_insect = function(insect, index, name) send(wp, insect, index, name) end
    orders.install(wp)

    if API.enter then
        sdk.hook(sdk.find_type_definition("app.cWp10InsectActionBase"):get_method(API.enter), function(args)
            if wp.insect and wp.player() then
                core.guard("Kinsect action", flight, wp, sdk.to_managed_object(args[2]))
            end
        end, function(retval)

            wp.finishing = nil
            return retval
        end)
    end

    if API.set then
        sdk.hook(sdk.find_type_definition("app.Wp10Insect.cWp10InsectMotionSupporter"):get_method(API.set), function(args)
            if (wp.flight == "dive" or wp.finishing) and wp.player() and core.guard("Kinsect dive", dive_motion, wp, args) then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end)
    end

    flight_hook(wp, "app.Wp10InsectAction.cAutoAttack", API.auto, check_mark)
    flight_hook(wp, "app.Wp10InsectAction.cHit", API.hit, check_mark)
    flight_hook(wp, "app.Wp10InsectAction.cPassBase", API.pass, pass)
    flight_hook(wp, "app.Wp10InsectAction.cAttackPenetrate", API.pierce, start_drill)
    flight_hook(wp, "app.Wp10InsectAction.cAttackPenetrate", API.fly, drill)
    collision(wp, API.reset, false)
    collision(wp, API.collide, true)
end

return kinsect
