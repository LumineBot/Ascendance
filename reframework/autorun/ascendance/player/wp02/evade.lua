local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local motions = require("ascendance.motions")
local weapon = require("ascendance.player.wpcommon.weapon")
local gauge = require("ascendance.player.wp02.gauge")
local data = require("ascendance.data.wp02")
local evade = {}

local API = core.api {
    input = { "app.cHunterActionBase", "get_ActionArg()" },
    active = { "app.cHunterActionArg", "get_IsEnableStartInputWorldDir()" },
    dir = { "app.cHunterActionArg", "get_StartInputWorldDir()" },
    aim = { "app.cHunterActionArg", "get_IsAimAttack()" },
    fly = { "app.HunterCharacter", "toFly()" },
    mot = { "app.HunterCharacter", "get_HunterMot()" },
    basic = { "app.HunterCharacter.cMotionSupporter", "get_BaseBasicMotionSeq()" },
    speed = { "app.motion_track.HunterBasic", "get_ActionValue1()" },
    enter = { "app.Wp02Action.cJustDodgeBase", "doEnter()" },
    spin_enter = { "app.Wp02Action.cAirSpin", "doEnter()" },
    spin_turn = { "app.Wp02Action.cAirSpin", "startTurn(via.vec3, System.Single, via.vec3)" },
    spin_dir = { "app.cHunterActionArg", "getMarkedVec3(System.Int32)" },
    hunter = { "app.cHunterActionBase", "get_Chara()" },
    turn = { "app.cHunterActionBase",
        "startAngleYRotToTarget(via.vec3, System.Single, app.mcAngleYRotator.SET_TYPE, via.curve.EaseType)" },
    reset = { "app.cHunterWeaponHandlingBase", "resetMikiriCashInfo()" },
    buff = { "app.cHunterWp02Handling", "get_IsMikiriBuff()" },
    clear = { "app.HunterCharacter", "offHunterBTableCommandFlag(app.HunterDef.BTABLE_COMMAND_FLAG)" },
    reset_spin = { "app.cHunterWp02Handling", "resetConstSpinInfo()" },
}

evade.just = kit.set("cJustDodge", "cJustDodgeFront", "cJustDodgeBack", "cJustDodgeLeft", "cJustDodgeRight")
local const_spin = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "WP02_ENABLE_CONST_SPIN")
local jump = "cBoostKijinJustDodge"
local second = "cBoostKijinJustDodge2"
local land = "cBoostKijinJustDodgeLand"
local below = "attack dodge fall sheathe aim slinger step walk"
local landing = { [0] = 31, 34, 33, 32 }

function evade.select(wp, p, class)
    if evade.just[class] and wp.parts.boost_row() then
        return jump
    end
end

function evade.prepare(wp, s)
    if s.name == jump or s.name == second then
        wp.replace(s, s.action, "_DodgeMotion", wp.motion(s.motion))
        s.dive = s.motion
        s.motion = nil
    end
end

local function input_dir(action)
    local arg = action and action:call(API.input)
    if arg and arg:call(API.active) then
        return arg:call(API.dir), arg
    end
end

function evade.enter(wp, p, s, old)
    if s.dive then
        s.motion = s.dive
        s.alternate = old and (old.class == "cKijinTwiceSpinSlash" or old.class == "cRanbu2")
    elseif s.name == land then
        s.dir = s.options.dir
    elseif s.class == "cAirSpin" and old and old.dive then
        s.spin = old.spin_input or "01"
    elseif s.class == "cAirSpinFinish" and old and old.spin then
        s.finish = true
    elseif s.class == "cMove" and old and old.name == land and old.motion >= 31 and old.motion <= 34 then
        local start = old.motion % 2 == 0 and 28 or 29
        s.first_motion = wp.motion(p.handling:get_field("_IsKijinOn") and start + 9 or start)
        s.from = { id = wp.motion(old.motion), frame = old.at or 0 }
    end
end

local function lift(wp, p, s)
    if not s.launched and wp.fired(p, s, "ActionTrg1") then
        s.launched = true
        local param = s.alternate and s.move.JumpParam2 or s.move.JumpParam
        local dir, arg = input_dir(s.action)
        if dir then
            s.action:call(API.turn, dir, 0.0, 0, 8)
            -- jumpInputDir reads the camera at takeoff (0x60f5648, 0x60ff228).
            s.dir = wp.direction(p, arg, dir, arg:call(API.aim), 45.0, 135.0)
            kit.mark_next(p, s.dir)
        end

        weapon.jump(p, param, dir, true)
    elseif s.launched then
        if not weapon.landed(p) then
            s.airborne = true
            p.hunter:call(API.fly)
        end

        if not s.loop and motions.over(p) then
            s.loop = true
            wp.play(p, s, s.name == jump and 39 or 23)
        end
    end
end

function evade.step(wp, p, s)
    if s.dive then
        boost.hold(200)
        lift(wp, p, s)
    elseif s.name == land then
        boost.hold(200)

        if wp.fired(p, s, "ActionTrg1") and p.handling:get_field("_IsKijinOn") then
            wp.play(p, s, (s.dir == 1 or s.dir == 3) and 35 or 36)
        end
    elseif s.spin or s.finish then
        local seq = p.hunter:call(API.mot):call(API.basic)
        local rate = seq and seq:call(API.speed)
        weapon.speed(p, rate and rate > 0 and rate or 1.0)
    end
end

function evade.exit(p, old)
    if old.dive then
        p.handling:call(API.reset)
    end
end

local function can_dodge(p)
    return boost.active and p.handling:call(API.buff) and gauge.stamina(p, true)
        and (p.handling:get_field("_IsKijinOn") or p.handling:get_field("_IsKijinEnhancement"))
end

function evade.commands(wp, p, s)
    local parts = wp.parts

    -- WP02_FORCE_DISABLE_CONST_SPIN (beta 0x6045d80) precedes cAirSpin's landing and attack checks.
    if s.spin == "00" and p.hunter:call(core.API.table_flag, const_spin) then
        p.hunter:call(API.clear, const_spin)
        p.handling:call(API.reset_spin)
    end

    if s.triggered and evade.just[s.class] and not s.dive then
        return wp.start(p, jump, below)
    end

    local _, cancel = wp.tracks(p)
    if wp.row(p, second) and cancel and cancel.BOOST_KIJIN_JUST_DODGE_2 and can_dodge(p)
        and wp.input(p, "DODGE", "BOOST_KIJIN_JUST_DODGE_2") then
        return wp.start(p, second, below)
    end

    if s.dive then
        local chord = wp.input(p, "BOOST_ACTION_SINGLE", "AIR_ATTACK")
        local both = wp.input(p, "ATTACK_00_01", "AIR_ATTACK")
        local first = wp.input(p, "ATTACK_00", "AIR_ATTACK")
        local other = wp.input(p, "ATTACK_01", "AIR_ATTACK")
        if chord or both or first or other then
            if s.name == second and (chord or first or both) then
                return parts.ask_for(p, "cAirSpinFinish", below)
            end

            s.spin_input = (chord or first or both) and "00" or "01"
            return parts.ask_for(p, "cAirSpin", below)
        end

        if s.launched and weapon.landed(p) and (s.airborne or s.loop) then
            return wp.start(p, land, below, { dir = s.dir, motion = landing[s.dir] or 31 })
        end

        return true
    end

    if s.name == land and wp.input(p, "ATTACK_00", "ATTACK_00_COMBO") then
        return parts.ask_for(p, "cJustDodgeAttack", below)
    end
end

function evade.redirect(wp, p, s, target, category)
    if s.dive then
        return category == 2 or target == "cIdle" or target == "cFall" or target == "cMove"
    end

    if s.spin == "00" and target == "cConstSpin" then
        return true
    end

    if s.finish and target == "cAirSpinFinishLand" then
        return wp.parts.ask_for(p, "cJustDodgeAttack", below)
    end
end

-- cAirSpin.doEnter, beta 0x5fe1bba and 0x5fe1f58. Only Circle calls startTurn.
local function spin_enter(p, action, spin)
    if not core.same(p.hunter, action:call(API.hunter)) then
        return
    end

    local dir = weapon.forward(p)

    if spin == "01" then
        local limit = p.handling:get_field("_ActionParam"):get_field("_AirSpinLeverDeg_Step")
        action:call(API.spin_turn, dir, limit, Vector3f.new(0, 0, 0))
        dir = action:call(API.input):call(API.spin_dir, 0)
    end

    weapon.speed(p, 1.0)
    weapon.jump(p, data.param["AirSpinJumpParam_BoostJustDodge" .. spin], dir)
    motions.set(p, data.main_bank << 12 | 300)
    action:set_field("_Phase", 0)
    return true
end

-- cJustDodgeBase.doEnter uses the buff branch while boosted (beta 0x5e48755).
function evade.hooks(wp)
    local spinning

    sdk.hook(sdk.find_type_definition("app.Wp02Action.cAirSpin"):get_method(API.spin_enter), function(args)
        local s = wp.state
        local p = s and s.spin and wp.player()
        spinning = p and core.guard("Swift Evade spin", spin_enter, p, sdk.to_managed_object(args[2]), s.spin)
        if spinning then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(retval)

        return spinning and sdk.to_ptr(0) or retval
    end)

    local entering, restore

    sdk.hook(sdk.find_type_definition("app.Wp02Action.cJustDodgeBase"):get_method(API.enter), function(args)
        local p = boost.active and wp.player()
        local action = p and sdk.to_managed_object(args[2])
        if action and core.same(p.hunter, action:call(API.hunter)) then
            entering = action
        end
    end, function(retval)

        if restore then
            restore:set_field("_IsFromBuff", false)
        end

        entering, restore = nil, nil
        return retval
    end)

    -- Base 0x98c8a17 calls doMikiriSuccess just before testing _IsFromBuff.
    sdk.hook(sdk.find_type_definition(wp.owner):get_method(wp.api.empower), function(args)
        local p = entering and wp.player()
        if p and core.same(p.handling, sdk.to_managed_object(args[2])) and entering:get_field("_IsFromBuff") == false then
            restore = entering
            entering:set_field("_IsFromBuff", true)
        end
    end)
end

return evade
