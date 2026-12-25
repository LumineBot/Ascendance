local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local weapon = require("ascendance.player.wpcommon.weapon")
local motions = require("ascendance.motions")
local data = require("ascendance.data.wp08")
local axe = {}

local API = core.api {
    offset = { "app.Wp08Action.cAxeUSlash", "doUpdate()" },
    arg = { "app.cHunterContext", "get_ActionArg()" },
    moving = { "app.cHunterActionArg", "get_IsEnableInputWorldDir()" },
    input = { "app.cHunterActionArg", "get_InputWorldDir()" },
    action_input = { "app.cHunterActionArg", "get_ActionInputWorldDir()" },
    aim = { "app.cHunterContext", "get_IsAim()" },
    aiming = { "app.cHunterActionArg", "get_IsAim()" },
    camera = { "app.cHunterActionArg", "get_CameraLookAtDir()" },
    dir4 = { "ace.AceUtil", "calcDir4_FBLR(via.vec3, via.vec3, System.Single, System.Single)" },
    flag = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    target = { "app.HunterCharacter", "setMotionRootDeltaTarget(via.vec3, System.Boolean)" },
    slash = { "app.cHunterWp08Handling", "addSlashGauge(System.Single, System.Boolean, System.Boolean)" },
    enhanced = { "app.cHunterWp08Handling", "get_IsAxeEnhanced()" },
    status = { "app.HunterCharacter", "get_HunterStatus()" },
    attack = { "app.cHunterStatus", "get_AttackPower()" },
    base = { "app.cHunterAttackPower", "get_WeaponAttackPower()" },
    add = { "app.cHunterWp08Handling", "getOnHitAttackPowerAdd(app.HitInfo)" },
    rate = { "app.cHunterWp08Handling", "getOnHitAttackPowerRate(app.HitInfo)" },
}

local ground = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_GROUND_DIR_ADJUST")
local turn = core.enum("app.HunterDef.ACTION_START_TURN_TYPE", "LV1_NEXTOFF")
local dir4 = sdk.find_type_definition("ace.AceUtil"):get_method(API.dir4)
local attack = core.enum("app.Wp08Action.cAxeUSlash.PHASE", "ATTACK")
local connect = core.enum("app.Wp08Action.cAxeDempseyExSlash.PHASE", "CONNECT")
local charge = data.moves.cAxeUSlashStart
local from_swing = { cAxeDempseyExSlash = true, cAxeDempseyFinish = true }
local side = { [0] = 90, 91, 92, 93 }
local stab = { [1] = 80, 81, 82 }
local forward = { cAxeRecoverySlash = 60, cAxeToSwordDoubleSlash = 40 }
local guide = { cAxeSSlash = 9438, cAxeDashSlash = 16329, cAxeDashStab = 29998 }

local function directional(wp, p, s, old)
    local action = wp.action(p, s.class)
    local slash = s.class == "cAxeSSlash"
    local dash = s.class == "cAxeDashStab"
    if slash or dash then
        wp.replace(s, action:get_field("_StartTurnInfo"), "_StartTurnType", turn)
    end

    -- doBaseActionEnter copies the live input to the start fields after this hook (0x87272ac–0x87274e3).
    local context = p.hunter:call(core.API.hunter_context)
    local arg = context:call(API.arg)
    if not arg or not arg:call(API.moving) then
        return
    end

    local aim = context:call(API.aim)
    if dash and not aim and old and old.class then
        local previous = wp.action(p, old.class)
        local info = previous and previous:get_field("_StartTurnInfo")
        if info and info:get_field("_StartTurnType") == 0 then
            s.turn = action
            return
        end
    end

    local axis = weapon.forward(p)
    local clip = forward[s.class]
    if clip then
        -- cAxeRecoverySlash (0x6020ce5) and cAxeToSwordDoubleSlash (0x7885216) use different stick inputs.
        local recovery = s.class == "cAxeRecoverySlash"
        local dir = arg:call(recovery and API.action_input or API.input)

        if not recovery then
            aim = arg:call(API.aiming)
        end

        if dir4:call(nil, axis, dir, 80.0, 135.0) == 0
            or aim and dir4:call(nil, arg:call(API.camera), arg:call(API.input), 80.0, 135.0) == 0 then
            wp.replace(s, action, "_Motion", wp.motion(clip))
        end

        return
    end

    local dir = arg:call(aim and API.input or API.action_input)
    local direction = dir4:call(nil, axis, dir, 45.0, 135.0)
    s.angle = math.atan(dir.x * axis.z - dir.z * axis.x, dir.x * axis.x + dir.z * axis.z)
    local id = (slash and side or stab)[direction]
    if id then
        wp.replace(s, action, "_Motion", wp.motion(id))
    end
end

function axe.enter(wp, p, s, old)
    if s.name then
        return
    end

    local class = s.class
    if class == "cAxeUSlash" then
        s.offset = wp.action(p, class)
        s.elapsed = 0
    elseif class == "cAxeSSlash" or class == "cAxeDashStab" or forward[class] then
        directional(wp, p, s, old)
    elseif class == "cSwordToAxeSSlash" then
        wp.replace(s, wp.action(p, class), "_Motion", wp.motion(94))
    elseif class == "cAxeDempsey" then
        local action = wp.action(p, class)
        if action and action:get_type_definition():is_a("app.Wp08Action.cAxeDempsey") then
            s.swing = action
        end
    elseif from_swing[class] and old then
        s.enhanced = old.enhanced or old.name == "cBoostAction0Attack" or old.class == "cAxeUSlashHitL"

        if class == "cAxeDempseyExSlash" and old.name == "cBoostAction0Attack" then
            s.heavy = wp.action(p, class)
        end
    end
end

local function adjust(p, angle)
    local axis = weapon.forward(p)
    local pos = core.position(p.hunter)
    local cos, sin = math.cos(angle), math.sin(angle)
    local x = pos.x + axis.x * cos + axis.z * sin
    local z = pos.z + axis.z * cos - axis.x * sin
    p.hunter:call(API.flag, ground)
    p.hunter:call(API.target, Vector3f.new(x, pos.y + axis.y, z), false)
end

function axe.step(wp, p, s)
    if s.name then
        return
    end

    if s.class == "cAxeToSwordDoubleSlash" and p.bank == data.bank and p.motion_id == 145 then
        -- Both links use FRAME_FROM_END (0x543d7c5) and start the double slash at frame 7.
        local cut = p.layer:call(core.API.layer_end) - 35
        if p.frame >= cut then
            local target = wp.action(p, "cAxeToSwordDoubleSlash"):get_field("_Motion")
            motions.set(p, target, 7 + p.frame - cut)
        end
    end

    if s.angle then
        local _, _, flags = wp.tracks(p)
        if kit.in_window(flags, "ActionFlag1", p.frame) then
            adjust(p, s.angle)
        end
    elseif s.turn and s.fresh then
        wp.turn(s.turn, 0.3)
    elseif s.swing then
        local enough = s.swing:get_field("_DempseyCount") >= 3
        if not enough then
            boost.hold(100)
        end

        s.enhanced = enough or boost.active
    elseif s.heavy and s.fresh then
        s.heavy:set_field("_Phase", connect)
        wp.play(p, s, 114)
    elseif s.class == "cAxeDempseyFinish" then
        boost.hold(300)
    elseif s.class == "cAxeUSlash" and not s.offset then
        kit.armor(p)
    elseif s.class == "cReload" and p.bank == data.main_bank and p.motion_id == 370 and wp.fired(p, s, "ActionTrg1") then
        p.handling:call(API.slash, data.param.Reload_Pre_GaugeValue, true, false)
    end

    if s.enhanced then
        kit.filter(p, 5, 0)
        kit.filter(p, 15, 1)
    end
end

function axe.guide(s)
    if s.offset then
        return charge.ActionGuideID
    end

    if not s.name then
        return guide[s.class]
    end
end

-- cAxeUSlashStart shares the base game's cAxeUSlash until the attack phase.
local function offset(wp, p, s)
    local now = core.look(p)
    -- wp08_00_mct links Full Release Slash to 373 through 306, which has its own PHASE_1.
    local id = now.motion_id
    if now.bank ~= data.main_bank or id ~= 306 and id ~= 373 and id ~= 374 then
        s.offset = nil
        return
    end

    s.elapsed = s.elapsed + (p.seconds or 0)
    local motion = wp.tracks(now)
    local ready = id == 374 or kit.key_at(motion and motion.phase, now.frame) == "PHASE_1"
    local held = core.keep(p, "KEEP_ATTACK_00") or core.keep(p, "KEEP_ATTACK_01")
    if ready and (not held or s.elapsed >= charge.MaxChargeTime) then
        s.offset:set_field("_Phase", attack)
        wp.play(now, s, data.main_bank << 12 | 375)
        s.offset = nil
    elseif id == 373 and motions.over(now) then
        wp.play(now, s, data.main_bank << 12 | 374)
    end

    return true
end

local function power(p, rate)
    if p.handling:get_field("_Mode") ~= 0 or not p.handling:call(API.enhanced) then
        return
    end

    local raw = p.hunter:call(API.status):call(API.attack):call(API.base)
    if raw * (data.param.AxeEnhancedAttackRate - 1) > data.param.AxeEnhancedAttackAdd then
        return rate and data.param.AxeEnhancedAttackRate or 0
    end
end

function axe.hooks(wp)
    local owner = sdk.find_type_definition(wp.owner)

    sdk.hook(sdk.find_type_definition("app.Wp08Action.cAxeUSlash"):get_method(API.offset), function(args)
        local p, s = wp.player(), wp.state
        if p and s and s.offset and core.same(s.offset, sdk.to_managed_object(args[2]))
            and core.guard("Offset Rising Slash", offset, wp, p, s) then
            thread.get_hook_storage().offset = true
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(result)

        return thread.get_hook_storage().offset and sdk.to_ptr(0) or result
    end)

    sdk.hook(owner:get_method(API.slash), function(args)
        local p, s = wp.player(), wp.state
        if p and s and s.class == "cReload" and sdk.to_float(args[3]) == data.param.Reload_Fly_GaugeValue
            and core.same(p.handling, sdk.to_managed_object(args[2])) then
            args[3] = sdk.float_to_ptr(data.param.Reload_GaugeValue)
        end
    end)

    local function bind(method, rate)
        sdk.hook(owner:get_method(method), function(args)
            local p = wp.player()
            if p and core.same(p.handling, sdk.to_managed_object(args[2])) then
                thread.get_hook_storage().power = core.guard("Power Axe", power, p, rate)
            end
        end, function(result)

            local value = thread.get_hook_storage().power
            return value and sdk.float_to_ptr(value) or result
        end)
    end

    bind(API.add, false)
    bind(API.rate, true)
end

return axe
