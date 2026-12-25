local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local motions = require("ascendance.motions")
local weapon = require("ascendance.player.wpcommon.weapon")
local shell = require("ascendance.player.wpcommon.shell")
local arrows = require("ascendance.player.wp11.arrows")
local fx = require("ascendance.fx")
local sound = require("ascendance.sound")
local offset = {}

local API = core.api {
    land = { "app.Wp11Action.cJumpSlashLand", "doUpdate()" },
    shot = { "app.Wp11Action.cGoushaShot", "doUpdate()" },
    motion = { "app.HunterCharacter", "get_HunterMot()" },
    basic = { "app.HunterCharacter.cMotionSupporter", "get_BaseBasicMotionSeq()" },
    trigger = { "app.motion_track.HunterBasic", "get_ActionTrg2()" },
    charge = { "app.cHunterWp11Handling", "updateCharge(System.Boolean)" },
    current = { "app.cHunterWp11Handling", "get_ChargeLv()" },
    reset = { "app.cHunterWp11Handling", "resetCharge()" },
    maximum = { "app.cHunterWp11Handling", "get_MaxChargeLv()" },
    level = { "app.cHunterWp11Handling", "set_ChargeLv(app.Wp11Def.CHARGE_LV)" },
    minimum = { "app.user_data.Wp11ActionParam", "getMinChargeTime(app.Wp11Def.CHARGE_LV)" },
    sync = { "app.Wp11Action", "chargeLvSync(app.HunterCharacter)" },
    stamina = { "app.HunterCharacter", "get_HunterStamina()" },
    recovery = { "app.cHunterStamina", "set_StaminaRecoveryRate(System.Single)" },
    reward = { "app.cHunterStamina", "requestAddStamina(System.Single)" },
    enough = { "app.cHunterStamina", "checkStaminaEnough(app.HunterStaminaUseTrigger.TYPE_Fixed)" },
    aim = { "app.HunterCharacter", "rotateAimTurnLook(System.Single)" },
    arg = { "app.cHunterContext", "get_ActionArg()" },
    camera = { "app.cHunterActionArg", "get_CameraLookAtDir()" },
    rotation = { "via.Transform", "get_Rotation()" },
    set_rotation = { "via.Transform", "set_Rotation(via.Quaternion)" },
    flag = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    armor = { "app.HunterCharacter", "onHunterStatusFlag(app.HunterDef.STATUS_FLAG)" },
    weapon_flag = { "app.HunterCharacter", "onWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    state = { "app.cHunterWeaponHandlingBase", "get_ParryState()" },
    success = { "app.cHunterWp11Handling", "get_IsMikiriDodgeSuccessed()" },
    clear = { "app.cHunterWp11Handling", "resetMikiriCashInfo()" },
    reset_success = { "app.cHunterWp11Handling", "set_IsMikiriDodgeSuccessed(System.Boolean)" },
    reset_super = { "app.cHunterWp11Handling", "set_IsMikiriSuper(System.Boolean)" },
    reset_skill = { "app.cHunterWp11Handling", "set_IsMikiriASkill004(System.Boolean)" },
    valid = { "via.Component", "get_Valid()" },
}

local proceed = core.enum("ace.ActionDef.UPDATE_RESULT", "CONTINUE")
local done = core.enum("ace.ActionDef.UPDATE_RESULT", "END")
local zero = core.enum("app.HunterStaminaUseTrigger.TYPE_Fixed", "ZERO")
local no_hit = core.enum("app.HunterDef.CONTINUE_FLAG", "NO_HIT")
local hyper = core.enum("app.HunterDef.STATUS_FLAG", "HYPER_ARMOR")
local skill = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP11_KEEP_SKILL_WP_ON")
local hit = core.enum("app.HunterDef.PARRY_STATE", "HIT")
local sync = sdk.find_type_definition("app.Wp11Action"):get_method(API.sync)
local charge = "cBoostAction"
local release = "cBoostActionShot"
local recover = "cBoostActionShotToIdleCharge"
local glows = { "ADD_PARRY_SHELL_CHARGE_1", "ADD_PARRY_SHELL_CHARGE_2", "ADD_PARRY_SHELL_CHARGE_3" }

local steps = kit.set("cChargeStep", "cChargeStepFront", "cChargeStepBack", "cChargeStepLeft", "cChargeStepRight")

local shots = kit.set("cQuickShot", "cGoushaShot", "cGoushaRapidShot", "cKyokushaShot", "cShotMaxLv", "cSpecialShot",
    "cJumpShot", "cStepJumpShot", "cStepJumpShot_2", "cMultiLockonWeakHitShot", "cGoushaRapidAdditionalShot")

-- forceMaxCharge (0x5d8bfb0) preserves PrevShotChargeLv.
local function force_max(p)
    local level = p.handling:call(API.maximum)
    p.handling:call(API.level, level)

    if level > 1 then
        p.handling:set_field("_ChargeTimer", p.handling:get_field("_ActionParam"):call(API.minimum, level))
    end
end

local function turn(p, degrees)
    local transform = p.hunter:call(core.API.character_object):call(core.API.object_transform)
    local angle = math.rad(degrees) * 0.5
    local q = core.product(transform:call(API.rotation), { w = math.cos(angle), x = 0, y = math.sin(angle), z = 0 })
    transform:call(API.set_rotation, Quaternion.new(q.w, q.x, q.y, q.z))
end

-- acAimTurn.preUpdate (0x5d8e420) and checkAimTurnState (0x5d8ebd8), no turn loops.
local function aim(wp, p, s)
    local aimed = kit.aiming(p)
    local turning = s.motion ~= 31
    local ended = turning and motions.over(p)

    if turning then
        if aimed then
            p.hunter:call(API.aim, 1.0)
        end

        local row = wp.tracks(p)
        if not ended and kit.key_at(row and row.motion_phase, p.frame) ~= "PHASE_2" then
            return
        end
    end

    local arg = aimed and p.hunter:call(core.API.hunter_context):call(API.arg)
    local yaw = arg and kit.angle_to(p, arg:call(API.camera))
    if yaw and math.abs(yaw) > p.handling:get_field("_ActionParam"):get_field("_AimTurnCancelTurnBeginDeg") then
        wp.play(p, s, yaw > 0 and 34 or 33)
    elseif turning and (ended or not yaw or (s.motion == 34 and yaw <= 0) or (s.motion == 33 and yaw >= 0)) then
        wp.play(p, s, 31)
    end

    if aimed and not turning then
        p.hunter:call(API.aim, 1.0)
    end
end

local function stop_glow(p, s)
    fx.stop(s.glow)

    if p and s.glow_entry and s.glow_entry.stop then
        sound.trigger(p.hunter, s.glow_entry.stop)
    end

    s.glow, s.glow_entry = nil, nil
end

-- callChargeEffect, WP11_PARRY_CHARGE (0xbb30cc). Levels 3 and 4 share Group_2.
local function charge_glow(wp, p, s)
    local level = math.min(p.handling:call(API.current), #glows)
    local entry = not p.mute_body and wp.data.effects[glows[level]]
    if s.glow_entry and entry ~= s.glow_entry then
        stop_glow(p, s)
    end

    if not entry or fx.alive(s.glow) then
        return
    end

    local parent = p.hunter:call(core.API.character_object):call(core.API.object_transform)
    s.glow = fx.play { path = entry.path, parent = parent, joint = entry.joint, group = entry.group, filter_group = true }
    if s.glow then
        s.glow.loop = true

        if not s.glow_entry and entry.sound then
            sound.trigger(p.hunter, entry.sound)
        end

        s.glow_entry = entry
    end
end

local function charge_step(wp, p, s)
    boost.hold(0)
    p.hunter:call(API.stamina):call(API.recovery, wp.data.param.Boost_ShottingStaminaRecoverSpeedRate)
    p.hunter:call(API.weapon_flag, skill)

    if s.motion == 30 then
        if s.ended or motions.over(p) then
            wp.play(p, s, 31)
            s.loop = true
        end
    else
        s.time = s.time + (p.seconds or 0)
        p.handling:call(API.charge, false)
        charge_glow(wp, p, s)
        aim(wp, p, s)
    end
end

-- cBoostActionShot consumes ActionTrg2 before cShotBase reads ShootTrg (0x60f6b19).
local function dodge(wp, p, s)
    local seq = p.hunter:call(API.motion):call(API.basic)
    if not seq:call(API.trigger) then
        return
    end

    local transform = p.hunter:call(core.API.character_object):call(core.API.object_transform)
    local row = wp.data.shell_index[boost.active and 84 or 43]
    s.mikiri = shell.create(p, row, transform:call(core.API.transform_position), transform:call(API.rotation))
    p.hunter:call(API.flag, no_hit)
end

-- cBoostActionShot.doUpdate, 0x60f6950
local function fire(wp, p, s)
    boost.hold(0)
    kit.armor(p)
    local param = wp.data.param

    local state = p.handling:call(API.state)
    if state < hit then
        s.clear = true
    elseif s.clear then
        p.hunter:call(API.armor, hyper)
        weapon.speed(p, param.ParryHitMotSpeedRate)
    end

    if s.clear and (state >= hit or s.parry_recoil) then
        if not s.rewarded and not p.handling:call(API.success)
            and (not s.mikiri or not s.mikiri:call(API.valid)) then
            p.hunter:call(API.stamina):call(API.reward, param.SuperMikiriSuccessStaminaRecover)
            s.rewarded = true
        end
    end

    if s.side then
        if not s.turned and arrows.fired(s) then
            turn(p, s.side * param.ParryHitRotDir)
            s.turned = true
        end

        local _, _, flags = wp.tracks(p)
        local left = s.side < 0
        if kit.in_window(flags, left and "ActionFlag1" or "ActionFlag2", p.frame) then
            local speed = left and param.ParryHitAfterLeftRotSpeed or param.ParryHitAfterRightRotSpeed
            turn(p, -s.side * speed * (p.seconds or 0))
        end
    end
end

function offset.enter(wp, p, s, old)
    if s.name == charge then
        s.time = 0
        p.handling:call(API.reset)
        sync:call(nil, p.hunter)
    elseif s.name == release then
        local dir = arrows.direction(p, s, old)
        s.side = dir == 2 and -1 or dir == 3 and 1 or nil
        s.clear = p.handling:call(API.state) < hit
    elseif s.name == recover then
        force_max(p)
        sync:call(nil, p.hunter)
    elseif old and (old.name == release or old.class == "cMultiLockonWeakHitShot" or old.pass_max) then
        local name = s.name or s.class
        if name == "cStepTwihShot" or name == "cTwinShot" then
            s.pass_max = true
        elseif steps[name] or shots[name] then
            s.max_step = steps[name]
            force_max(p)
        end
    end
end

function offset.step(wp, p, s)
    if s.name == charge then
        charge_step(wp, p, s)
    elseif s.name == release then
        fire(wp, p, s)
    elseif s.max_step and core.keep(p, "KEEP_ATTACK_SP") then
        force_max(p)
    elseif s.name == recover then
        local category, index = core.live_action(p.hunter, true)
        if category == 2 and (index == 2 or index == 3 or index == 4 or index == 5) then
            wp.entered(p, s.category, s.index)
        else
            p.handling:call(API.charge, false)

            if s.options.late or motions.over(p) then
                core.request_sub(p.hunter, "app.Wp11SubAction.SetID", "QUICK_CHARGE")
            end
        end
    end
end

function offset.commands(wp, p, s)
    if s.name ~= charge then
        return false
    end

    if s.loop and (not kit.boost_action_held(p) or s.time > wp.data.param.Boost_DelayMaxTime
        or not p.hunter:call(API.stamina):call(API.enough, zero)) then
        wp.start(p, release, wp.before)
    end

    return true
end

function offset.hooks(wp)
    sdk.hook(sdk.find_type_definition("app.Wp11Action.cGoushaShot"):get_method(API.shot), function(args)
        local s = wp.state
        if s and s.name == release and core.same(s.action, sdk.to_managed_object(args[2])) then
            local p = wp.player()
            if p then
                core.guard("Offset Evade Shot", dodge, wp, p, s)
            end
        end
    end)

    sdk.hook(sdk.find_type_definition("app.Wp11Action.cJumpSlashLand"):get_method(API.land), function(args)
        local s = wp.state
        if s and s.name == charge and wp.player() and core.same(s.action, sdk.to_managed_object(args[2])) then
            thread.get_hook_storage().offset = s
        end
    end, function(retval)

        local s = thread.get_hook_storage().offset
        if s and sdk.to_int64(retval) & 0xffffffff == done then
            s.ended = true
            return sdk.to_ptr(proceed)
        end

        return retval
    end)
end

function offset.exit(p, s)
    if s and s.name == charge then
        stop_glow(p, s)
    elseif s and s.name == release then
        if s.mikiri and s.mikiri:call(API.valid) then
            shell.destroy(s.mikiri)
        end

        if p and p.handling then
            p.handling:call(API.clear)
            p.handling:call(API.reset_success, false)
            p.handling:call(API.reset_super, false)
            p.handling:call(API.reset_skill, false)
        end
    end
end

return offset
