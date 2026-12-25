local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local motions = require("ascendance.motions")
local fx = require("ascendance.fx")
local weapon = require("ascendance.player.wpcommon.weapon")
local bang = require("ascendance.player.wp04.bang")
local charge = require("ascendance.player.wp04.charge")
local data = require("ascendance.data.wp04")

local API = core.api {
    update = { "app.cHunterWp04Handling", "doUpdate()" },
    combo = { "app.user_data.cActionGuideDataSetting", "get_ActionGuideData_Wp04Cobmo()" },
    flag = { "app.HunterCharacter", "checkWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    weapon = { "app.HunterCharacter", "get_Weapon()" },
    object = { "via.Component", "get_GameObject()" },
    fly = { "app.HunterCharacter", "toFly()" },
    stand = { "app.CharacterBase", "get_StandState()" },
    move = { "app.HunterCharacter", "get_AdjustedMoveVec()" },
    input = { "app.cHunterActionBase", "get_ActionArg()" },
    aiming = { "app.cHunterActionArg", "get_IsAim()" },
    active = { "app.cHunterActionArg", "get_IsEnableStartInputWorldDir()" },
    direction = { "app.cHunterActionArg", "get_StartActionInputWorldDir()" },
    rotate = { "app.HunterCharacter", "startAngleYRotator(System.Single, System.Single, "
        .. "app.mcAngleYRotator.SET_TYPE, via.curve.EaseType, System.Boolean)" },
    inherit = { "app.cHunterWp04Handling", "requestChargeContinue()" },
    keep_fx = { "app.cHunterWp04Handling", "requestChargeContinueEffect()" },
    dodge_time = { "app.cHunterSkill", "getDodgeNoHitTime(app.HunterDef.DODGE_TYPE)" },
    dodge_level = { "app.cHunterSkill", "getSkillDodgeNoHitLv()" },
    damage_pre = { "app.HunterCharacter", "doHit_DamagePreProcess(app.HitInfo, System.Boolean)" },
    layer = { "app.HitInfo", "get_CollisionLayer()" },
    counter = { "app.HitInfo", "get_DamageAttackData()" },
}

local wp = weapon.new(data, {
    type = core.enum("app.WeaponDef.TYPE", "HAMMER"),
    guide_type = core.enum("app.ACTION_GUIDE_VIEW_PARAM_TYPE", "WP04"),
    owner = "app.cHunterWp04Handling",
    api = API,
    default = { "cSSwing", "cVSwing1" },
    carriers = { cBoostRocketStamp = { "cDodgeFront", "cDodgeBack" } },
    clips = {
        cBoostAction = 25,
        cBoostActionStampLand = 28,
        cBoostChargeSlidingSlash = 30,
        cBoostChargeSlidingSlashLand = 32,
        cBoostRocketStamp = 40,
        cBoostAddStamp = 60,
    },
})

local ids = data.guide.ids
local parts = wp.parts
local hit_enemy = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP_ATTACK_HIT_ENEMY")
local ground = core.enum("app.CharacterDef.STAND_STATE", "GROUND")
local landing = "attack fall dodge aim sheathe slinger step walk"
local action = "cBoostAction"
local spin = "cBoostChargeSlidingSlash"
local rocket = "cBoostRocketStamp"
local rocket_dodge = core.enum("app.HunterDef.DODGE_TYPE", "MAX")
local stamp = "cBoostAddStamp"

local special_armor = kit.set("cCharge2Swing", "cBuffCharge2Swing", "cCharge3SpinFinish", "cFullSwing",
    "cParryFinishSmash", "cParrySuccess", "cParryCloseMove", "cSuperChargeAttackUpper", stamp)
local parry = core.enum("app.CollisionFilter.LAYER", "ATTACK_PARRY_GET")
local success = core.enum("app.Hit.RESULT", "SUCCESS")

local dodge_guide = {
    [0] = ids.WP04_EXP_BOOST_CHARGE_DODGE,
    ids.WP04_EXP_BOOST_CHARGE_DODGE,
    ids.WP04_EXP_BOOST_CHARGE_DODGE_TWO,
    ids.WP04_EXP_BOOST_CHARGE_DODGE_THREE,
}

wp.guide_by_id = kit.set(ids.WP04_EXP_BOOST_TRIGGER)

function wp.before_inputs(p)
    charge.inputs(wp, p)
end

function wp.can_trigger(p, s)
    return s.strike ~= nil or s.recoil ~= nil
end

function wp.prepare(p, s)
    if s.name == rocket then
        -- cBoostRocketStamp (0x603c673). MAX skips the base game's Bubble Dance table.
        wp.replace(s, s.action, "_DodgeMotion", wp.motion(s.motion))
        wp.replace(s, s.action, "_DodgeType", rocket_dodge)
        wp.replace(s, s.action, "_IsCreateSkill004Shell", false)
        s.motion = nil
    end
end

function wp.enter(p, s, old)
    charge.enter(p, s, old)
    bang.enter(wp, p, s, old)

    if s.name == action and old and old.class == "cWpSlidingOn" then
        weapon.jump(p)
    elseif s.name == rocket then
        s.motion = 40
        boost.confirm()
    elseif s.name == spin then
        p.handling:call(API.inherit)
        p.handling:call(API.keep_fx)
    elseif s.name == "cBoostActionStampLand" then
        s.hit = old and old.hit
    end

    if s.class == "cFullSwingCharge" then
        s.from_spin = old and (old.class == "cCharge3Spin" or old.class == "cJumpChargeSwingLv3Land" or old.name == rocket)
        s.spin_finish = s.from_spin or old and old.class == "cCharge3SpinFinish"
    elseif s.class == "cCharge3SpinFinish" then
        s.charged = old and old.class == "cFullSwingCharge"
    end
end

function wp.exit(p, old, s)
    if old.name == rocket or old.name == stamp then
        charge.reset(p)
    elseif old.upswing then
        charge.halt(p)
    elseif old.finish then
        boost.broken = true
    end

    if old.effect then
        if s.name == "cBoostActionStampLand" then
            s.effect = old.effect
        else
            fx.stop(old.effect)
        end
    end
end

local function impact(p, s)
    local _, _, flags = wp.tracks(p)
    if not s.hit and kit.in_window(flags, "ActionFlag1", p.frame) and p.hunter:call(API.flag, hit_enemy) then
        s.hit = true
        local e = data.effects.BOOST_HIT
        local parent = p.hunter:call(API.weapon):call(API.object):call(core.API.object_transform)
        s.effect = fx.play { path = e.path, group = e.group, joint = e.joint, kind = "weapon", parent = parent, externs = e.externs }
    end
end

local function soaring(p, s)
    impact(p, s)

    if s.motion == 25 then
        if motions.over(p) then
            wp.play(p, s, 26)
            weapon.jump(p, s.move.JumpParam, nil, true)
            s.launched = true
        else
            p.hunter:call(API.fly)
        end

        return
    end

    if not weapon.landed(p) then
        p.hunter:call(API.fly)
    end

    if not s.falling and wp.fired(p, s, "ActionTrg1") then
        weapon.jump(p, s.move.JumpParam_Fall)
        s.falling = true
    end

    if s.motion == 26 and motions.over(p) then
        wp.play(p, s, 27)
        s.falling = true
    end
end

local function spinning(p, s)
    if s.fresh then
        local dir = p.hunter:call(API.move)
        dir = Vector3f.new(dir.x, 0, dir.z)
        weapon.jump(p, data.param.BoostRollingJumpParam, dir:length() >= 0.001 and dir or nil, true)

        -- cBoostChargeSlidingSlash.doEnter (0x605cc9a), doEnterInputTurn (0x5d68e10).
        local arg = s.action:call(API.input)
        if arg and arg:call(API.active) and not arg:call(API.aiming) then
            local angle = kit.angle_to(p, arg:call(API.direction))
            if angle then
                p.hunter:call(API.rotate, math.max(-40, math.min(40, angle)), 1 / 6, 0, 8, false)
            end
        end

        s.launched = true
        return
    end

    if not weapon.landed(p) then
        p.hunter:call(API.fly)
    end

    if s.motion == 30 and motions.over(p) then
        wp.play(p, s, 31)
        s.falling = true
    elseif s.motion == 31 and motions.over(p) then
        wp.play(p, s, data.main_bank << 12 | 400)
    end
end

function wp.step(p, s)
    charge.step(wp, p, s)

    if special_armor[s.name or s.class] then
        kit.armor(p)
    end

    if s.count then
        bang.step(wp, p, s)
    elseif s.name == action then
        soaring(p, s)
    elseif s.name == spin then
        spinning(p, s)
    elseif s.name == "cBoostChargeSlidingSlashLand" then
        if wp.fired(p, s, "ActionTrg1") then
            charge.reset(p)
        end
    elseif s.name == rocket or s.name == stamp then
        if s.name == rocket then
            if s.fresh then
                weapon.turn(s.action, data.param.BoostRocketStamp_RotateTime)
            end
        end

        impact(p, s)

        if wp.fired(p, s, "ActionTrg1") then
            charge.clear_effect(p)
        end
    end
end

function wp.handling(p, s)
    local level = charge.level(p)
    local filters = wp.filters

    for i = 1, 3 do
        filters[13 + i] = level == i

        if level == i then
            kit.filter(p, 13 + i, 0)
        end
    end

    local hit = s.name ~= nil and s.hit == true
    filters[18], filters[50] = hit, hit

    if hit then
        kit.filter(p, 18)
    end
end

local function air_commands(p, s)
    if s.name == action and wp.input(p, "ATTACK_01", "BOOST_CHARGE_SLIDING_SLASH") then
        return wp.start(p, spin, landing)
    end

    local on_ground = p.hunter:call(API.stand) == ground
    if not on_ground then
        s.airborne = true
    end

    if (s.airborne or s.falling) and (on_ground or weapon.landed(p)) then
        return wp.start(p, s.name == action and "cBoostActionStampLand" or "cBoostChargeSlidingSlashLand", landing)
    end
end

local function follow(p, s)
    if s.name == "cBoostActionStampLand" and wp.input(p, "ATTACK_00_01", "CHARGE_3_SPIN") then
        return parts.ask_for(p, "cCharge3Spin", "attack aim walk")
    end

    if s.name == "cBoostChargeSlidingSlashLand" then
        if wp.input(p, "ATTACK_00", "V_SWING_2") then
            return parts.ask_for(p, "cVSwing2", "attack aim walk")
        end
    elseif core.stick(p) and wp.input(p, "ATTACK_00", "S_SWING") then
        return parts.ask_for(p, "cSSwing", "attack aim walk")
    elseif wp.input(p, s.class == "cAimHitSlashAround" and "ATTACK_00_DELAY" or "ATTACK_00", "V_SWING_1") then
        return parts.ask_for(p, "cVSwing1", "attack aim walk")
    end

    if wp.input(p, "ATTACK_01", "BOUNCE_ATTACK") then
        return parts.ask_for(p, "cBounceAttack1", "attack aim walk")
    end

    local _, cancel = wp.tracks(p)
    if s.name and core.keep(p, "KEEP_ATTACK_SP") and parts.open(p, cancel, "CHARGE_START") then
        return parts.ask_for(p, core.stick(p) and "cChargeStartRun" or "cChargeStart", "attack aim walk")
    end
end

function wp.commands(p, s)
    if s.launched or s.name == spin then
        return air_commands(p, s)
    end

    if charge.commands(wp, p, s) or bang.commands(wp, p, s) then
        return
    end

    if s.name and s.name ~= action or s.class == "cAimHitSlashAround" then
        return follow(p, s)
    elseif s.class == "cChargeSlidingSlashLand" and wp.input(p, "ATTACK_01", "BOUNCE_ATTACK") then
        return parts.ask_for(p, "cBounceAttack1", "attack aim")
    end
end

function wp.redirect(p, s, target, category)
    if s.launched or s.name == spin then
        return category == 2 or target == "cIdle" or target == "cFall" or target == "cMove"
    end

    if s.name == action and (target == "cIdle" or target == "cFall") then
        return true
    end

    -- Wp04_Pack.table_1063f8f4 (0x8b50af) also checks R1 when the gauge is empty.
    if target == "cSuperChargeStartToLoop" and s.class ~= "cSuperChargeMove" and kit.boost_action_held(p) then
        return true
    end

    if s.spin_finish and target == "cFullSwing" then
        return parts.ask_for(p, "cCharge3SpinFinish", "attack")
    end

    if s.class == "cAimHitSlashAround" and target == "cVSwing2" then
        return parts.ask_for(p, "cVSwing1", "attack aim walk")
    end
end

function wp.guide(p, s)
    if s.count then
        return bang.guide(p, s)
    elseif s.name then
        return
    elseif s.class == "cChargeDodgeToCharge" and boost.active then
        return weapon.program(p, dodge_guide[charge.level(p)])
    elseif s.class == "cFullSwingCharge" then
        return ids.WP04_EXP_FULL_SWING_CHARGE, s.from_spin and ids.WP04_EXP_SPIN_SWING_CHARGE or nil
    elseif s.class == "cSSwing" then
        return ids.WP04_EXP_S_SWING
    end
end

function wp.reset(p)
    wp.press, wp.released = nil, nil

    if wp.state and wp.state.upswing and p and p.weapon == wp.type and p.handling then
        charge.reset(p)
        p.handling:set_field("_ChargeContinue", false)
        p.handling:set_field("_ChargeContinueWpGimmickType", false)
    end

    if wp.state and wp.state.effect then
        fx.stop(wp.state.effect)
    end
end

-- cBoostAddStamp sets PARRY_LIMIT_ACTIVATE (0xfb4270). PARRY_IMMDIATE takes priority (0xa40292).
local function limit_parry(hit)
    if hit:call(API.layer) ~= parry then
        return
    end

    local attack = hit:call(API.counter)
    if attack and attack:get_type_definition():is_a("app.cAttackParamPl") and not attack:get_field("_ParryImmdiate") then
        attack:set_field("_IsLimitParry", true)
    end
end

function wp.hooks()
    charge.hooks(wp)

    -- beginDodgeNoHit (base 0x867deaa) uses this duration for both the hunter and the skill shell.
    sdk.hook(sdk.find_type_definition("app.cHunterSkill"):get_method(API.dodge_time), function(args)
        if wp.state and wp.state.name == rocket and sdk.to_int64(args[3]) & 0xFFFFFFFF == rocket_dodge then
            local p = wp.player()
            local skill = p and p.hunter:call(core.API.skill)
            if skill and core.same(skill, sdk.to_managed_object(args[2])) then
                thread.get_hook_storage().rocket = wp.data.param.RocketDodgeFrames[skill:call(API.dodge_level) + 1] / 60
            end
        end
    end, function(retval)

        local seconds = thread.get_hook_storage().rocket
        return seconds and sdk.float_to_ptr(seconds) or retval
    end)

    sdk.hook(sdk.find_type_definition("app.HunterCharacter"):get_method(API.damage_pre), function(args)
        local p = wp.player()
        if p and wp.state and wp.state.name == stamp and core.same(p.hunter, sdk.to_managed_object(args[2])) then
            thread.get_hook_storage().pulverize = sdk.to_managed_object(args[3])
        end
    end, function(retval)

        local hit = thread.get_hook_storage().pulverize
        if hit and sdk.to_int64(retval) == success then
            core.guard("Pulverize offset", limit_parry, hit)
        end

        return retval
    end)
end

return wp
