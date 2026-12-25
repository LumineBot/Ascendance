local core = require("ascendance.core")
local kit = require("ascendance.kit")
local weapon = require("ascendance.player.wpcommon.weapon")
local boost = require("ascendance.player.common.boost")
local data = require("ascendance.data.wp08")
local driver = {}

local API = core.api {
    character = { "app.cHunterContext", "get_CreateInfo()" },
    fitting = { "app.cHunterContext", "get_FittingCreateInfo()" },
    model = { "app.cHunterCreateInfo", "get_WpModelID()" },
    weapon = { "app.HunterCharacter", "get_Weapon()" },
    support = { "app.Weapon", "get_WeaponMotion()" },
    set = { "app.Weapon.cWeaponMotionSupporter",
        "requestSetMotionSetID(app.WeaponDef.MOTION_SET_USER, System.UInt32, System.Single, System.Int32, System.Boolean)" },
    slash = { "app.cHunterWp08Handling", "addSlashGauge(System.Single, System.Boolean, System.Boolean)" },
    amp = { "app.cHunterWp08Handling", "addSwordAwakeGauge(System.Single)" },
}

local impact = "cBoostAction0Attack"
local driver_action = "cBoostAction"
local action = core.enum("app.WeaponDef.MOTION_SET_USER", "ACTION_UPDATE")
local keep = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP08_KEEP_SWORD_AWAKEN")
local free = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP08_NO_USE_SLASH_GAUGE")
local transform = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP_TRANSFORM_ATTACK")
local finish = { cSwordDischargeSwitchFinish = 500, cSwordDischargeSwitchChargeFinish = 400 }
local below = "attack aim dodge sheathe slinger step walk whetstone"
local timeout = data.param.SwordBoostAction_HitStopNoHitCheckTime

function driver.before_inputs(wp, p)
    local axe = wp.axe(p)
    local first, fail = axe and 0 or 70, axe and 4 or 74
    local clips, cues, upper = wp.gesture_clips, wp.gesture_cues, wp.gesture_upper
    clips.boost_on, clips.boost_failed = first, fail
    cues.boost_on, cues.boost_failed = data.gesture_sounds[first], data.gesture_sounds[fail]
    upper.boost_on, upper.boost_off, upper.boost_failed = first + 1, first + 3, fail + 1
    wp.default = axe and wp.axe_carriers or wp.sword_carriers
end

local directions = { "_NoStickMotionSetID", "_FrontMotionSetID", "_BackMotionSetID", "_LeftMotionSetID", "_RightMotionSetID" }

function driver.prepare(wp, p, s)
    if s.name == driver_action or s.name == impact then
        s.axe = wp.axe(p)
        s.motion = s.axe and 110 or 112

        if s.name == impact then
            s.motion = s.motion + 1
            s.no_hit = timeout
            s.wait_release = true
        end

        -- cSwordMoveSlashBase.doEnter selects the motion again from the input direction.
        if s.class == "cSwordVSlash" or s.class == "cSwordUSlashRight" then
            for _, field in ipairs(directions) do
                wp.replace(s, s.action, field, wp.motion(s.motion))
            end
        end
    end
end

function driver.enter(wp, p, s, old)
    if s.name == driver_action then
        local context = p.hunter:call(core.API.hunter_context)
        local info = context:call(API.fitting) or context:call(API.character)
        local model = info and info:call(API.model)
        s.offset_fx = model == 9 or model == 11 or model == 100
        s.sliding = old and old.class == "cWpSlidingOn"
    elseif not s.name and finish[s.class] then
        wp.replace(s, wp.action(p, s.class), "_FrontStickBorder", 80.0)

        if old and old.name == impact then
            s.from_hit, s.from_axe = true, old.axe
            kit.filter(p, 16, 1)

            if s.from_axe then
                wp.sword(p)
            end
        end
    end
end

local function start(wp, p, s)
    if s.fresh then
        wp.turn(s.action, s.move.TurnTime)

        if s.sliding then
            weapon.jump(p)
        end
    end

    if s.offset_fx then
        kit.filter(p, 17, 1)
    end

    if not s.axe then
        wp.flag(p, keep)
    end

    if wp.fired(p, s, "ActionTrg1") then
        if s.axe then
            p.handling:call(API.slash, s.move.Axe_SlashGaugeAdd, false, false)
        else
            local awake = wp.awake(p)
            p.handling:call(API.amp, s.move.Swd_AwakeGaugeAdd)
            s.free = not awake and wp.awake(p)
        end
    end

    if s.free then
        wp.flag(p, free)
    end
end

local function held(p)
    return core.keep(p, "KEEP_ATTACK_00") or core.keep(p, "KEEP_ATTACK_01") or core.keep(p, "KEEP_ATTACK_SP_B")
        or kit.boost_action_held(p)
end

local function extra_hits(wp, p, s)
    if not s.axe then
        wp.flag(p, keep)
    end

    if p.bank ~= data.bank or p.motion_id ~= s.motion then
        return
    end

    local motion, cancel = wp.tracks(p)
    local phase = kit.key_at(motion and motion.motion_phase, p.frame)

    if not s.released then
        if phase == "PHASE_2" then
            s.no_hit = wp.hit(p) and timeout or s.no_hit - (p.seconds or 0)
            if not held(p) or s.no_hit <= 0 then
                s.released = true
                -- wp08_mct self-transitions resume 111 at 78 and 113 at 44.
                wp.play(p, s, s.motion)
                p.hunter:call(API.weapon):call(API.support):call(API.set, action, s.axe and 731 or 733, 0.0, 0, false)
            end
        elseif phase == "PHASE_1" then
            s.released = true
        end

        if not s.released then
            kit.filter(p, 10, 0)
        end
    end

    if phase == "PHASE_1" and not (core.keep(p, "KEEP_ATTACK_00") and core.keep(p, "KEEP_ATTACK_01")
        and core.keep(p, "KEEP_ATTACK_SP_B")) then
        s.wait_release = false
    end

    if not s.wait_release and wp.parts.pre_open(p, cancel, "SWORD_DISCHARGE_STAB")
        and core.keep(p, "KEEP_ATTACK_00") and core.keep(p, "KEEP_ATTACK_01") and core.keep(p, "KEEP_ATTACK_SP") then
        s.discharge = true
    end

    if wp.fired(p, s, "ActionTrg1") then
        wp.blast(p)
    end
end

function driver.step(wp, p, s)
    if s.name == driver_action then
        start(wp, p, s)
    elseif s.name == impact then
        extra_hits(wp, p, s)
    elseif not s.name and finish[s.class] then
        boost.hold(finish[s.class])

        if s.from_hit then
            kit.filter(p, 16, 1)
        end

        if s.from_axe then
            wp.flag(p, transform)
            wp.morph_speed(p)
        end
    end
end

function driver.exit(wp, p, s, next)
    if s.name == impact or s.name == driver_action and next.name ~= impact then
        wp.blast(p)
    end
end

local function release(wp, p)
    return wp.parts.ask_for(p, wp.awake(p) and "cSwordDischargeSwitchChargeFinish" or "cSwordDischargeSwitchFinish", below)
end

function driver.commands(wp, p, s)
    if s.name ~= driver_action and s.name ~= impact then
        return false
    end

    local motion, cancel = wp.tracks(p)
    local phase = kit.key_at(motion and motion.phase, p.frame)

    if s.name == driver_action then
        if phase == "PHASE_2" and (s.hit or wp.hit(p)) then
            local carrier = s.axe and wp.axe_carriers or "cSwordUSlashRight"
            return wp.start(p, impact, below, { carrier = carrier })
        end
    elseif s.discharge then
        if phase == "PHASE_1" then
            return release(wp, p)
        end

        wp.parts.claim(below)
        return true
    elseif core.command(p, "ATTACK_SP_00_01") and wp.parts.open(p, cancel, "SWORD_DISCHARGE_STAB") then
        return release(wp, p)
    end

    return false
end

function driver.redirect(wp, p, s, target)
    if s.name ~= driver_action and s.name ~= impact then
        return
    end

    if s.axe then
        if target == "cAxeSSlash" or target == "cAxeRecoverySlash" then
            return wp.parts.ask_for(p, "cAxeDempseyExSlash", below)
        elseif s.name == impact and (target == "cAxeToSwordVSlash" or target == "cAxeToSwordVSlashMove") then
            return wp.parts.ask_for(p, "cAxeToSwordDoubleSlash", below)
        end
    elseif s.name == driver_action and target == "cSwordUSlashRight" then
        return wp.parts.ask_for(p, "cSwordVSlash", below)
    elseif s.name == impact then
        if target == "cSwordDoubleSlash" then
            return wp.parts.ask_for(p, "cSwordSpinSlash", below)
        elseif target == "cSwordDischargeSwitchFinishStart" then
            return release(wp, p)
        end
    end
end

return driver
