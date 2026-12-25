local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local weapon = require("ascendance.player.wpcommon.weapon")
local data = require("ascendance.data.wp04")

local charge = {}
local param = data.param

local API = core.api {
    level = { "app.cHunterWp04Handling", "get_ChargeLv()" },
    effect = { "app.cHunterWp04Handling", "set_ChargeLvEffect(app.Wp04Def.CHARGE_LV)" },
    reset = { "app.cHunterWp04Handling", "resetCharge()" },
    start = { "app.cHunterWp04Handling", "startCharge()" },
    place = { "app.cHunterWp04Handling", "set_ChargePlace(app.Wp04Def.CHARGE_PLACE)" },
    update = { "app.cHunterWp04Handling", "updateCharge()" },
    tick = { "app.cHunterWp04Handling", "updateChargeForce()" },
    seconds = { "app.cHunterWeaponHandlingBase", "get_ElapsedSecond()" },
    rate = { "app.cHunterWp04Handling", "get_ChargeTimeRate()" },
    stand = { "app.CharacterBase", "get_StandState()" },
    enable = { "app.HunterCharacter", "onWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    flag = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
}

local fly = core.enum("app.CharacterDef.STAND_STATE", "FLY")
local ground = core.enum("app.Wp04Def.CHARGE_PLACE", "GRAUND")
local super = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP04_CAN_SUPER_CHARGE")
local no_call = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_PORTER_CALL")
local no_ride = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_PORTER_RIDE")
local draw = kit.set("cWpSpOn", "cWpMoveSpOn", "cWpMoveSlopeSpOn")
local before = "attack fall dodge aim sheathe slinger step walk"
local start = kit.set("cChargeStart", "cChargeStartRun", "cChargeAimIdleSubimChargeStart", "cChargeAimWalkSubimChargeStart")

local delay = kit.set("cCharge3Lash", "cBuffCharge3Lash", "cSuperChargeAttackUpper", "cSuperChargeAttackSmash",
    "cBoostRocketStamp", "cBoostActionStampLand")

local mighty = kit.set("cCharge3Lash", "cBuffCharge3Lash", "cBounceAttack4", "cBounceFinish", "cJumpChargeSwingLv3Land",
    "cBoostActionStampLand", "cBoostChargeSlidingSlashLand", "cBoostRocketStamp", "cBoostAddStamp")

local below_mighty = {
    core.enum("app.PlayerCommand.TYPE", "ATTACK_00_01"),
    core.enum("app.PlayerCommand.TYPE", "ATTACK_00_LSTICK"),
    core.enum("app.PlayerCommand.TYPE", "ATTACK_00"),
    core.enum("app.PlayerCommand.TYPE", "ATTACK_01"),
    core.enum("app.PlayerCommand.TYPE", "ATTACK_SP"),
}

local chord = kit.set("cWpSpOn", "cWpMoveSpOn", "cWpStepSpOn", "cChargeStart", "cChargeLoop", "cChargeRun",
    "cChargeStartRun", "cChargeRunStop", "cDodgeToChargeMove", "cDodgeTurn180ToChargeMove", "cChargeAimIdle",
    "cChargeAimIdleSubimChargeStart", "cChargeAimIdleSubAimChargeLoop", "cChargeAimWalk", "cChargeAimWalkSubimChargeStart",
    "cChargeAimWalkStop", "cChargeAimWalkStopToWalk", "cDamageEx00ChargeMoveStop")

local hold = {
    cChargeStart = 100, cChargeStartRun = 100, cChargeLoop = 100, cChargeRun = 100, cChargeRunStop = 100,
    cChargeAimIdle = 100, cChargeAimIdleSubimChargeStart = 100, cChargeAimIdleSubAimChargeLoop = 100,
    cChargeAimWalk = 100, cChargeAimWalkStop = 100,
    cChargeAimWalkStopToWalk = 100, cChargeAimWalkSubimChargeStart = 100, cChargeJump = 100,
    cChargeStepUp1 = 100, cChargeStepUp2 = 100, cChargeStepUp3 = 100, cChargeStepUpWallDash = 100,
    cDodgeToChargeMove = 100, cDodgeTurn180ToChargeMove = 100,
    cCharge1Swing1 = 200, cCharge1Swing2 = 200, cCharge2Swing = 200, cCharge3Lash = 200,
    cBuffCharge2Swing = 200, cBoostActionStampLand = 200,
    cSuperChargeStartToLoop = 300, cSuperChargeMove = 300, cSuperChargeAttackUpper = 400,
    cSuperChargeAttackSmash = 400, cBoostRocketStamp = 500, cBoostAddStamp = 500,
}

function charge.clear_effect(p)
    p.handling:call(API.effect, 0)
end

function charge.reset(p)
    p.handling:call(API.reset)
    charge.clear_effect(p)
end

function charge.level(p)
    return p.handling:call(API.level)
end

-- cFullSwingCharge.doEnter runs after doBaseActionEnter clears the previous charge flags.
local function upswing(wp, p, s)
    local h = p.handling

    if not s.upswing then
        s.upswing = wp.action(p, "cFullSwingCharge")
        if not s.upswing then
            return
        end

        h:call(wp.api.inherit)
        h:call(wp.api.keep_fx)

        if charge.level(p) == 0 then
            h:call(API.start)
        end

        h:call(API.place, ground)
    end

    if s.upswing:get_field("_FullSwingChargeTimer") < s.upswing:get_field("_FullSwingChargeTime") then
        h:call(API.update)
    end
end

function charge.halt(p)
    p.handling:set_field("_IsRequestStartCharge", false)
    p.handling:set_field("_StartChargeFrameTimer", 0)
end

function charge.enter(p, s, old)
    if old and start[s.class] and delay[old.name or old.class] and boost.active then
        s.delay = 0
    end

    if s.name == "cBoostAction" then
        charge.reset(p)
    elseif s.name == "cBoostRocketStamp" then
        -- The base game's cDodge.doEnter clears the hammer's charge (0x625dad7).
        local h = p.handling
        s.charge = {}

        if h:get_field("_ChargeContinue") then
            s.charge["<ChargeLv>k__BackingField"] = h:get_field("<ChargeLv>k__BackingField")
            s.charge._ChargeTimer = h:get_field("_ChargeTimer")
            s.charge._StartChargeFrameTimer = h:get_field("_StartChargeFrameTimer")
            s.charge._IsRequestStartCharge = h:get_field("_IsRequestStartCharge")
        end

        if h:get_field("_ChargeContinueWpGimmickType") then
            s.charge["<ChargeLvEffect>k__BackingField"] = h:get_field("<ChargeLvEffect>k__BackingField")
        end

        -- cBoostRocketStamp.doEnter, 0x603c4e8, FinishSpinCount.Min.
        p.handling:set_field("SpinCount", 4)
    elseif s.class == "cChargeSlidingSlash" and old and old.class == "cCharge3Spin" then
        s.leap = true
    elseif s.class == "cChargeSlidingSlashLand" and old and old.leap then
        s.leap = true
        kit.filter(p, 8, 0)
    end
end

function charge.step(wp, p, s)
    local class = s.name or s.class

    if draw[class] then
        p.hunter:call(API.flag, no_call)
        p.hunter:call(API.flag, no_ride)
    end

    if s.charge then
        for name, value in pairs(s.charge) do
            p.handling:set_field(name, value)
        end

        s.charge = nil
    end

    if hold[class] then
        boost.hold(hold[class])
    end

    if mighty[class] then
        p.hunter:call(API.enable, super)
    end

    if s.delay then
        s.delay = s.delay + p.seconds
        if s.delay >= param.ChargeDelay_InputTime or not boost.active then
            s.delay = nil
        end
    end

    if class == "cChargeDodgeToCharge" and p.bank == data.main_bank and p.motion_id == 75 and boost.active then
        weapon.speed(p, kit.speed_at(param.ChargeStepSpeed, p.frame))
    end

    if s.leap then
        if s.fresh and class == "cChargeSlidingSlash" then
            wp.replace(s, wp.action(p, s.class), "_MotSpeed", param.LeapSpinSlashMotSpeedLv1)
        end

        kit.filter(p, 8, 0)
    end

    if class == "cFullSwingCharge" then
        upswing(wp, p, s)
    elseif class == "cFullSwing" and wp.fired(p, s, "ActionTrg1") then
        charge.clear_effect(p)
    elseif class == "cCharge3SpinFinish" and not s.charged then
        local _, _, flags = wp.tracks(p)
        s.swing = kit.in_window(flags, "ActionFlag1", p.frame) and (s.swing or 0) or nil
    end
end

function charge.inputs(wp, p)
    if wp.press then
        wp.press = wp.press + p.seconds
    elseif core.command(p, "WEAPON_SP_ON") then
        wp.press = 0
    end

    wp.released = core.command(p, "ATTACK_SP_RELEASE") and wp.press or nil
    if wp.released then
        wp.press = nil
    end
end

local function charged(wp, p, class, cancel)
    local pressed = wp.input(p, "ATTACK_SP_00_01", "SUPER_CHARGE_START_TO_LOOP")

    -- Spinning Bludgeon opens before Mighty Charge on motion 231 (beta updateCommand, 0x54cc9ac).
    if pressed or wp.kept.ATTACK_SP_00_01 then
        kit.hide_set(p, below_mighty)
    end

    local held = core.keep(p, "KEEP_ATTACK_SP")
    if class == "cBounceAttack4" and (not held or kit.boost_action_held(p)) then
        return false
    end

    return pressed or held and core.keep(p, "KEEP_ATTACK_00") and core.keep(p, "KEEP_ATTACK_01")
        and wp.parts.open(p, cancel, "SUPER_CHARGE_START_TO_LOOP")
end

function charge.commands(wp, p, s)
    local _, cancel = wp.tracks(p)
    local parts = wp.parts
    local class = s.name or s.class

    if mighty[class] and charged(wp, p, class, cancel) then
        return parts.ask_for(p, "cSuperChargeStartToLoop", before)
    end

    if boost.active and wp.row(p, "cBoostAddStamp") then
        if class == "cBoostRocketStamp" then
            if wp.input(p, "ATTACK_SP", "BOOST_ADD_STAMP") then
                return wp.start(p, "cBoostAddStamp", "attack aim walk")
            end
        elseif wp.released and wp.released < param.ChargeDelay_InputTime
            and (s.delay or (delay[class] or class == "cBoostChargeSlidingSlashLand")
                and parts.open(p, cancel, "BOOST_ADD_STAMP")) then
            return wp.start(p, "cBoostAddStamp", before)
        end
    end

    -- cWp04ChargeCommand also checks the chord before the BoostAction cancel window.
    if chord[class] and boost.available("ACTION") and (parts.chord_taken(p, false, true)
        or core.default_action_pad() and core.keep(p, "KEEP_ATTACK_SP_B")
            and core.keep(p, "KEEP_ATTACK_00") and core.keep(p, "KEEP_ATTACK_01")) then
        return wp.start(p, "cBoostAction", before)
    end

    if wp.boost_action(p) then
        return true
    end

    if boost.active and wp.row(p, "cBoostRocketStamp") and boost.available("WP04_ROCKET_STAMP")
        and core.keep(p, "KEEP_ATTACK_SP") and not core.keep(p, "KEEP_ATTACK_01")
        and wp.input(p, "ATTACK_00", "BOOST_ROCKET_STAMP") then
        return wp.start(p, "cBoostRocketStamp", "attack aim walk")
    end

    if class == "cBoostRocketStamp" and parts.pre_open(p, cancel, "SPIN_ATTACK") then
        if core.keep(p, "KEEP_ATTACK_00") then
            s.upper = (s.upper or 0) + p.seconds
            if s.upper >= p.handling:get_field("_ActionParam"):get_field("_ChargeUpperHoldTime") then
                return parts.ask_for(p, "cFullSwingCharge", "attack aim walk")
            end
        elseif s.upper and parts.open(p, cancel, "SPIN_ATTACK") then
            return parts.ask_for(p, "cCharge3SpinFinish", "attack aim walk")
        end
    end

    if class == "cCharge3Spin" and p.handling:get_field("SpinCount") <= 1
        and parts.pre_open(p, cancel, "SPIN_ATTACK") and core.keep(p, "KEEP_ATTACK_01")
        and not core.keep(p, "KEEP_ATTACK_00") then
        return parts.ask_for(p, "cChargeSlidingSlash", before)
    end

    if s.swing then
        if core.keep(p, "KEEP_ATTACK_00") then
            s.swing = s.swing + p.seconds
        end

        if s.swing >= param.ChargeUpperHoldTimeShort and parts.open(p, cancel, "SPIN_ATTACK") then
            return parts.ask_for(p, "cFullSwingCharge", "attack")
        end
    end
end

-- updateChargeForce, beta 0xaa7281. The timer stays in ground charge units.
local function airborne(p)
    local h = p.handling

    if p.hunter:call(API.stand) ~= fly then
        return
    end

    local level = charge.level(p)
    if level == 1 or level == 2 then
        local factor = level == 1 and param.ChargeTimeLv2 / param.AirChargeTimeLv2
            or param.ChargeTimeLv3 / param.AirChargeTimeLv3
        local dt = h:call(API.seconds) * h:call(API.rate)
        h:set_field("_ChargeTimer", h:get_field("_ChargeTimer") + dt * (factor - 1))
    end
end

function charge.hooks(wp)
    local handler = sdk.find_type_definition(wp.owner)
    sdk.hook(handler:get_method(API.tick), function(args)
        local p = wp.player()
        if p and core.same(p.handling, sdk.to_managed_object(args[2])) then
            core.guard("air charge", airborne, p)
        end
    end)
end

return charge
