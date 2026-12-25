local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local data = require("ascendance.data.wp10")
local aim = require("ascendance.player.wp10.aim")
local param = data.param
local orders = {}

local API = core.api {
    judge = { "app.btable.PlCommand.cWp10InsectAttackJudge",
        "judge(app.cPlayerBTableCommandWork, app.btable.PlCommand.cOptionArg)" },
    sub = { "app.Wp10SubAction.cInsectAttack", "doEnter()" },
    fire = { "app.Wp10Action.cInsectAttackPenetrate", "doRequestInsectAction()" },
    attached = { "app.Wp10Insect", "get_IsArmConst()" },
    charging = { "app.cHunterWp10Handling", "get_InsectChargingThisFrame()" },
    set_charging = { "app.cHunterWp10Handling", "set_InsectChargingThisFrame(System.Boolean)" },
    flag = { "app.HunterCharacter", "checkWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    original = { "app.Wp10Insect", "get_NoAdjustTargetPos()" },
    target = { "app.Wp10Insect", "setAttackTargetPos(via.vec3, System.Nullable`1<via.vec3>)" },
    available = { "app.Wp10Action.cWp10BatonAttackBase", "get_EnableInsectFightTogether()" },
    together = { "app.Wp10Action.cWp10BatonAttackBase", "doRequestInsectFightTogether()" },
}

local spin = core.enum("app.Wp10Def.INSECT_FIGHT_TOGETHER_TYPE", "SPIN_OVER")
local enabled = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP10_ENABLE_INSECT_CHARGE_ATK")

local function set_target(insect, pos)
    insect:call(API.target, pos, core.nullable_vec3())
end

local function hovering(insect)
    local controller = insect and insect:get_field("_ActionController")
    local action = controller and controller:call(core.API.action_object)
    return action and action:get_type_definition():is_a("app.Wp10InsectAction.cAirIdle")
        and action:get_field("_IdleTimer") > param.InsectAirIdleChargeMaxSecond
end

-- cAirIdle.doUpdate (0x1015c90) and cWp10InsectAttackJudge.judge (0xe60952).
local function auto_charge(wp, p, args)
    if kit.not_ours(p, args[3]) then
        return
    end

    local judge = sdk.to_managed_object(args[2])
    if not core.same(judge:get_field("_Handling"), p.handling) then
        return
    end

    if wp.auto_charge then
        p.handling:set_field("InsectChargeTimer", 0)
        wp.auto_charge = nil
    end

    if not hovering(wp.insect) or not p.hunter:call(API.flag, enabled) then
        return
    end

    local pre, open = kit.game_window(p, "CancelIndex_InsectOrder", "app.motion_track.Wp10Cancel")
    if not (pre or open) then
        return
    end

    wp.auto_charge = judge:get_field("_LimitTime") + 0.1
    wp.auto_frame = kit.frame
    local released = wp.charging and not core.keep(p, "KEEP_ATTACK_00")

    if core.keep(p, "KEEP_ATTACK_SP") and (released or core.command(p, "ATTACK_SP_00")) then
        judge:set_field("_IsPreKeepInput", true)
        wp.auto_charge = nil
    end
end

local function short(wp, p, action)
    local controller = p.hunter:call(core.API.sub_controller)
    local id = data.actions.sub_cInsectAttack
    if not controller or not core.same(controller:call(core.API.get_action, core.action_id(id[1], id[2])), action) then
        return
    end

    local initial = wp.insect and wp.insect:call(API.original)
    local saved = { action = action, previous = initial and initial:get_field("_HasValue") and initial:get_field("_Value") }
    wp.sub_boost = wp.parts.boost_row()
    if wp.sub_boost then
        saved.id = action:get_field("_InsectAction")
        action:set_field("_InsectAction", core.action_id(0, 3))
        wp.next_flight = "pierce"
    end

    return saved
end

local function after_short(wp, saved)
    local action = saved.action

    if saved.id then
        action:set_field("_InsectAction", saved.id)
    end

    local p, insect = wp.player(), wp.insect
    if not p or not insect or not action:get_field("_IsEnableInsectAction") then
        wp.next_flight = nil
        return
    end

    local pos = aim.harvest(p, insect, wp.sub_boost, saved.previous)
    if pos then
        set_target(insect, pos)
    end
end

function orders.prepare(wp, p, state)
    if state.action:get_type_definition():is_a("app.Wp10Action.cWp10BatonAttackBase") then
        local pass = state.move.pass
        local kind = state.name == "tornado" and spin or pass and pass.kind or 0
        wp.replace(state, state.action, "_InsectFightTogetherType", kind)

        if kind ~= 0 and pass then
            local info = state.action:get_field("_InsectFightTogetherInfo")
            wp.replace(state, info, "_MotSpeed", pass.speed)
            wp.replace(state, info, "_IsMirror", pass.mirror)
        end
    end

    if state.name ~= "charge" then
        return
    end

    local insect = wp.get_insect(p)
    state.motion = insect and insect:call(API.attached) and 15 or 16
    wp.replace(state, state.action:get_field("_SetMotionID"), "_MotionSetID", wp.motion(state.motion))
end

-- cBatonSpinSlashSuperSecond.doUpdate (0x605d26f) reuses the AROUND pass with mirrored motion.
local function around(wp, p, state)
    local action = wp.action(p, "cBatonSpinSlashSuper")
    local pass = state.move.pass

    if not action or not action:call(API.available) then
        return
    end

    local info = action:get_field("_InsectFightTogetherInfo")
    local motion, mirror = action:get_field("_Motion"), info:get_field("_IsMirror")
    local requested = action:get_field("_IsFightTogetherRequested")
    action:set_field("_Motion", wp.motion(state.motion))
    info:set_field("_IsMirror", pass.mirror)
    core.guard("Kinsect pass", function() action:call(API.together) end)
    action:set_field("_IsFightTogetherRequested", requested)
    info:set_field("_IsMirror", mirror)
    action:set_field("_Motion", motion)
end

local function fire(wp, args)
    local state = wp.state
    if not state or (state.name ~= "charge" and state.name ~= "shoot")
        or not core.same(state.action, sdk.to_managed_object(args[2])) then
        return
    end

    if state.name == "charge" then
        state.release = kit.frame + 1
    end

    return true
end

local function shoot(wp, p, state, insect)
    if state.name == "shoot" and not state.pos then
        return
    end

    if state.name == "charge" and state.release and kit.frame >= state.release then
        state.name, state.move = "shoot", data.moves.shoot
        state.fresh = true
        state.action:set_field("_IsSuccess", true)
        kit.filter(p, 5, 1)
        boost.confirm()
        state.pos = aim.drill(p, insect)
    end

    aim.camera(p, state, insect)

    if state.name == "shoot" and not state.fresh then
        set_target(insect, state.pos)
        wp.send_insect(insect, 3, "drill")
        state.pos = nil
    end
end

function orders.enter(wp, p, state)
    if state.name == "charge" then
        wp.release_required = true
    elseif state.name == "spiral" then
        local insect = wp.get_insect(p)
        if insect and not insect:call(API.attached) then
            wp.send_insect(insect, 13)
        end
    end
end

function orders.update(wp, p, state, insect)
    if wp.auto_charge and wp.auto_frame ~= kit.frame then
        wp.auto_charge = nil
        p.handling:set_field("InsectChargeTimer", 0)
    end

    if not core.keep(p, "KEEP_ATTACK_00") then
        wp.release_required = nil
    end

    wp.charging = p.handling:call(API.charging) and not wp.release_required

    if wp.auto_charge or wp.release_required then
        p.handling:set_field("InsectChargeTimer", wp.auto_charge or 0)
        p.handling:call(API.set_charging, false)
    end

    if wp.charging then
        boost.hold(0)
    end

    local category, index = core.live_action(p.hunter, true)
    if category ~= 2 or index ~= 0 then
        wp.sub_boost = nil
    end

    wp.insect_attack, wp.insect_back = nil, nil

    if category == 2 and (index == 0 and wp.sub_boost or index == 1 and boost.active) then
        local sub = p.hunter:call(core.API.sub_controller):call(core.API.action_object)
        if sub and sub:get_field("_IsEnableInsectAction") then
            wp.insect_attack, wp.insect_back = index == 0, index == 1
            kit.filter(p, 4 + index, 0)
            kit.filter(p, 8 + index, 1)
        end
    end

    if (state.name == "combo" or state.name == "inverted") and not state.sent and p.bank == data.bank then
        local id = state.name == "combo" and state.motion or state.motion + 1
        if p.motion_id == id and p.frame >= data.motions[id].trigger.ShootTrg[1] then
            state.sent = true

            if state.name == "combo" then
                wp.send_insect(insect, 30, "combo")
            else
                around(wp, p, state)
            end
        end
    elseif state.name == "charge" or state.name == "shoot" then
        shoot(wp, p, state, insect)
    end
end

function orders.install(wp)
    local function method(owner, name)
        return sdk.find_type_definition(owner):get_method(name)
    end

    if API.judge then
        sdk.hook(method("app.btable.PlCommand.cWp10InsectAttackJudge", API.judge), function(args)
            local p = wp.player()
            if p and wp.ready then
                core.guard("Kinsect charge", auto_charge, wp, p, args)
            end
        end)
    end

    if API.sub then
        local saved

        sdk.hook(method("app.Wp10SubAction.cInsectAttack", API.sub), function(args)
            local p = wp.player()
            saved = p and wp.ready and core.guard("Harvest Extract", short, wp, p, sdk.to_managed_object(args[2]))
        end, function(retval)

            if saved then
                core.guard("Kinsect aim", after_short, wp, saved)
                saved = nil
            end

            return retval
        end)
    end

    if API.fire then
        sdk.hook(method("app.Wp10Action.cInsectAttackPenetrate", API.fire), function(args)
            if wp.player() and core.guard("Kinsect release", fire, wp, args) then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end)
    end
end

return orders
