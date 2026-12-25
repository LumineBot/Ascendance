local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local weapon = require("ascendance.player.wpcommon.weapon")
local arrows = require("ascendance.player.wp11.arrows")
local projectiles = require("ascendance.player.wp11.shell")
local ranged = require("ascendance.player.wpcommon.ranged_shells")
local coating = require("ascendance.player.wp11.coating")
local offset = require("ascendance.player.wp11.offset")
local hud = require("ascendance.player.wp11.hud")
local data = require("ascendance.data.wp11")

local API = core.api {
    update = { "app.cHunterWp11Handling", "doUpdate()" },
    charge_master = { "app.cHunterWp11Handling", "isSkill_048_ValidAttack(app.HitInfo, System.Boolean)" },
    combo = { "app.user_data.cActionGuideDataSetting", "get_ActionGuideData_Wp11Cobmo()" },
    flag = { "app.HunterCharacter", "checkHunterBTableCommandFlag(app.HunterDef.BTABLE_COMMAND_FLAG)" },
    tag = { "app.HunterCharacter", "checkWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    arg = { "app.cHunterContext", "get_ActionArg()" },
    aim = { "app.cHunterActionArg", "get_IsAimAttack()" },
    changed = { "ace.cActionController", "get_ActionChangeTrigger()" },
    release = { "app.btable.PlCommand.cNotPlayerCommandCheckToRequestAction",
        "executeNormal(app.cPlayerBTableCommandWork, app.btable.PlCommand.cPlayerCommandAndRequestActionArg)" },
    key = { "app.btable.PlCommand.cPlayerCommandAndRequestActionArg", "get_CheckCommand()" },
}

local shots = { "cGoushaRapidShot", "cGoushaShot" }

local wp = weapon.new(data, {
    type = core.enum("app.WeaponDef.TYPE", "BOW"),
    guide_type = core.enum("app.ACTION_GUIDE_VIEW_PARAM_TYPE", "WP11"),
    owner = "app.cHunterWp11Handling",
    api = API,
    default = shots,
    carriers = {
        cBoostAction = "cJumpSlashLand",
        cWpOnBottleCharge = "cChargeStepEnd",
        cWpMoveOnBottleCharge = "cChargeStepEnd",
        cBoostActionShotToIdleCharge = "cAimIdle",
    },
    clips = {
        cWpOnBottleCharge = 50,
        cWpMoveOnBottleCharge = 51,
        cStickStepShot = 10,
        cStepTwihShot = 20,
        cGoushaRapidAdditionalShot = 40,
        cBoostAction = 30,
        cBoostActionShot = 32,
        cBoostActionShotToIdleCharge = 36,
    },
})

local parts = wp.parts
local ids = data.guide.ids
local item = core.enum("app.PlayerCommand.TYPE", "ITEM")
local aim_sp = core.enum("app.PlayerCommand.TYPE", "KEEP_AIM_SP")
local attack_sp = core.enum("app.PlayerCommand.TYPE", "ATTACK_SP")
local keep_sp = core.enum("app.PlayerCommand.TYPE", "KEEP_ATTACK_SP")
local keep_focus = core.enum("app.PlayerCommand.TYPE", "KEEP_ATTACK_SP_B")
local charge_keys = { attack_sp, keep_sp }
local once = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "WP11_ONCE_SUB_SHOT")
local bottle = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "WP11_BOTTLE_ACTION")
local setting_tracer = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "WP11_TSUGIYA_SET_ACTION")
local aim_sub = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "WP_AIM_SUB_ACTION")
local no_target = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "WP11_MULTILOCKON_NO_TARGET")
local tracer = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP11_TSUGIYA_SHOT")
local normal_shot = core.enum("app.ActionGuideID.WP11_Fixed", "WP11_SHOT")
local tracer_shot = core.enum("app.ActionGuideID.WP11_Fixed", "WP11_TSUGIYA_SHOT")
local fuse_keys = { item, core.enum("app.PlayerCommand.TYPE", "WEAPON_OFF"), core.enum("app.PlayerCommand.TYPE", "WEAPON_MOVE_OFF") }

local flash_keys = { core.enum("app.PlayerCommand.TYPE", "ATTACK_SP_00_01"),
    core.enum("app.PlayerCommand.TYPE", "ATTACK_00_01"), core.enum("app.PlayerCommand.TYPE", "ATTACK_01") }
local stances = kit.set("cIdle", "cMove", "cMoveStop", "cMoveTurn", "cAimIdle", "cAimWalk", "cAimWalkStop")
local aimed = kit.set("cQuickShot", "cGoushaShot", "cGoushaRapidShot", "cShotMaxLv", "cMultiLockonWeakHitShot", "cMultiLockonShot")
local dodges = kit.set("cDodge", "cDodgeBack", "cChargeDodgeBack", "cChargeStepFront", "cChargeStepBack", "cChargeStepLeft", "cChargeStepRight")
local locking = kit.set("cMultiLockonStart", "cMultiLockonLoop")

-- The strict comparison at 0xae553d includes the sixth 60 Hz frame.
local function single(value)
    return string.unpack("<f", string.pack("<f", value))
end

local release_delay = single(data.param.MultiLockonReleaseSP_BDelayTime)

local aiming = {
    cBoostAction = ids.WP11_EXP_BOOST_ACTION_AIMING,
    cStepTwihShot = ids.WP11_EXP_BOOST_STEP_TWIN_SHOT_AIMING,
    cQuickShot = ids.WP11_QUICK_SHOT_AIMING,
    cGoushaShot = ids.WP11_GOUSHA_SHOT_AIMING,
    cGoushaRapidShot = ids.WP11_GOUSHA_RAPID_SHOT_AIMING,
    cShotMaxLv = ids.WP11_SHOT_MAX_LV_AIMING,
}

wp.guide_by_id = kit.set(ids.WP11_EXP_TRIGGER_BOOST)
wp.before = "attack dodge aim sheathe step slinger whetstone walk"
wp.gauge = arrows.gauge
wp.charge_master = projectiles.charge_master

function wp.can_trigger(p, s)
    return not s.name and (s.class == "cTwinShot" or s.class == "cGoushaRapidShot")
end

function wp.before_inputs(p)
    coating.setup(wp, p)
end

function wp.prepare(p, s)
    if s.move and s.move.ActionGuideID ~= nil then
        wp.replace(s, s.action, "_ActionGuideID", s.move.ActionGuideID)
    end

    if s.name == "cBoostActionShotToIdleCharge" then
        wp.replace(s, s.action, "_IdleMotion", wp.motion(s.motion))
        s.motion = nil
    end

    arrows.prepare(wp, p, s)
end

function wp.enter(p, s, old)
    offset.enter(wp, p, s, old)
    coating.enter(wp, p, s, old)
    arrows.enter(wp, p, s, old)
end

function wp.exit(p, old)
    arrows.restore_combo(wp, p, old)
    offset.exit(p, old)
end

function wp.step(p, s)
    if not locking[s.class] then
        wp.release_time = nil
    elseif core.keep(p, "KEEP_ATTACK_SP_B") then
        wp.release_time = 0
    elseif not wp.release_time or wp.release_time <= release_delay then
        wp.release_time = single((wp.release_time or 0) + (p.seconds or 0))
    end

    coating.step(wp, p, s)
    arrows.step(wp, p, s)
    offset.step(wp, p, s)

    if s.name == "cStepTwihShot" then
        boost.hold(300)
    elseif s.name == "cGoushaRapidAdditionalShot" or not s.name and (s.class == "cGoushaShot" or s.class == "cGoushaRapidShot") then
        boost.hold(200)
    end
end

local function neutral(p, s)
    return not s.name and stances[s.class] and p.drawn
end

local function fuse(p, s)
    if not wp.row(p, "cStickStepShot") or not p.commands or arrows.gauge(p) < data.param.StepTsugiyaUseGauge then
        s.fuse = nil
        return false
    end

    local _, cancel = wp.tracks(p)
    local open = neutral(p, s) or parts.open(p, cancel, "STICK_STEP_SHOT")
    local pre = not open and parts.pre_open(p, cancel, "STICK_STEP_SHOT")
    local category, index = core.live_action(p.hunter, true)
    if category == 2 and index >= data.actions.sub_cIdleCharge[2] and index <= data.actions.sub_cChargeLoop[2] then
        s.fuse = nil
        return false
    elseif category == 2 and index == data.actions.sub_cShot[2] then
        pre, open = wp.shot_window(p, "STICK_STEP_SHOT", pre, open)
    end

    if not open and not pre then
        s.fuse = nil
        return false
    end

    -- ATTACK_ITEM uses the base game's ITEM key in both command lists.
    local press = p.commands:call(core.API.check_normal, item) or kit.accepted(p, item)
    if not press and not (s.fuse and open) then
        return false
    end

    -- cPlayerCommandNoRegister reads the normal command even during a cancel (0x52d7de9).
    local aim

    if aimed[s.name or s.class] then
        aim = p.commands:call(core.API.check_normal, aim_sp)
    else
        aim = core.command(p, "AIM") and (core.command(p, "KEEP_ATTACK_SP") or kit.accepted(p, attack_sp))
    end

    if press and aim then
        s.fuse = true
        kit.take_out(p, fuse_keys)
    end

    if s.fuse and open then
        s.fuse = nil
        return aim and wp.start(p, "cStickStepShot", wp.before)
    end

    return false
end

local function flash(p, s)
    if not boost.active or s.name == "cStepTwihShot" or s.class == "cTwinShot" or not wp.row(p, "cStepTwihShot") then
        return false
    end

    if wp.input(p, "ATTACK_SP_00_01", "SHOOT", neutral(p, s)) then
        kit.take_out(p, flash_keys)

        if arrows.stamina(p, data.param.StepTwinStamina, false) then
            return wp.start(p, "cStepTwihShot", wp.before)
        end

        return true
    end

    return false
end

local function phoenix(p, s)
    if boost.active and wp.row(p, "cGoushaRapidAdditionalShot") then
        local key = not s.name and s.class == "cGoushaShot" and "ATTACK_SP_01" or "ATTACK_01"
        if wp.input(p, key, "SHOOT") then
            return wp.start(p, "cGoushaRapidAdditionalShot", wp.before)
        end
    end

    return false
end

local function follow(p, s)
    if s.name == "cStepTwihShot" or s.name == "cStickStepShot" or not s.name and s.class == "cTwinShot" then
        if wp.input(p, "ATTACK_01", "SHOOT") then
            return parts.ask_for(p, "cGoushaShot", wp.before)
        end
    elseif s.name == "cBoostActionShot" then
        local motion, cancel = wp.tracks(p)
        -- cWp11ChargeStepJumpShot._IsJumpPreInput (0x1062f0e) keeps both buttons through recoil.
        local jump = parts.open(p, cancel, "STEP_JUMP_SHOT")
        if jump or parts.pre_open(p, cancel, "STEP_JUMP_SHOT") then
            s.jump = s.jump or core.command(p, "AIM") and core.command(p, "ATTACK_00")
            if jump and s.jump then
                s.jump = nil
                return parts.ask_for(p, "cStepJumpShot", wp.before)
            end
        else
            s.jump = nil
        end

        if parts.open(p, cancel, "CHARGE") and kit.accepted(p, keep_sp, attack_sp)
            and not p.hunter:call(API.flag, aim_sub) and not p.hunter:call(API.flag, bottle)
            and not p.hunter:call(API.flag, setting_tracer) then
            local late = kit.key_at(motion and motion.motion_phase, p.frame) == "PHASE_3"
            if wp.start(p, "cBoostActionShotToIdleCharge", "aim walk", { late = late }) then
                -- The carrier's cWp11FullBodyActionToQuickCharge also requests the sub action (0xa39b255).
                kit.take_out(p, charge_keys)
                return true
            end
        end
    elseif s.name == "cBoostActionShotToIdleCharge" and not core.keep(p, "KEEP_ATTACK_SP") then
        return parts.ask_for(p, "cShotMaxLv", wp.before)
    end

    return false
end

function wp.commands(p, s)
    if offset.commands(wp, p, s) then
        return
    end

    if s.triggered and not s.name and s.class == "cTwinShot" then
        return wp.start(p, "cStepTwihShot", wp.before)
    end

    if not s.name and s.class == "cMultiLockonShot" and not p.hunter:call(API.flag, no_target) then
        return
    end

    if fuse(p, s) then
        return
    end

    local available = not p.hunter:call(API.flag, once)
    if available and phoenix(p, s) or wp.boost_action(p) or coating.draw(wp, p, s) then
        return
    end

    if available and not flash(p, s) then
        follow(p, s)
    end
end

function wp.redirect(p, s, target, category)
    if s.class == "cChargeStepEnd" and (target == "cDodge" or target == "cDodgeBack") then
        local aiming = p.hunter:call(API.flag, aim_sub) or p.hunter:call(API.flag, bottle) and core.command(p, "AIM")
        return coating.dodge(wp, p, s, aiming)
    end

    if s.name == "cBoostAction" then
        if dodges[target] then
            return not s.loop
        end

        return category == 2 or stances[target] or target == "cWpOff" or target == "cWpMoveOff"
    end

    if target == "cTwinShot" and boost.active then
        if s.name == "cStepTwihShot" or not wp.row(p, "cStepTwihShot") or not arrows.stamina(p, data.param.StepTwinStamina, false) then
            return true
        end

        return wp.start(p, "cStepTwihShot", wp.before)
    end

    if s.shot and target == "cGoushaRapidShot" then
        if s.name == "cStickStepShot" or s.name == "cStepTwihShot" then
            return parts.ask_for(p, "cGoushaShot", wp.before)
        end

        return true
    end

    if s.name == "cGoushaRapidAdditionalShot" and target == "cTwinShot" then
        return true
    end
end

-- HUD exception: show the training-only Fuse Arrow prompt while aiming.
wp.guide_views = {
    [ids.WP11_STICK_STEP_SHOT] = function(p)
        local ready = arrows.gauge(p) >= data.param.StepTsugiyaUseGauge
        return ready and 1 or 0, nil, ready
    end,
}

function wp.guide(p, s)
    if not s.name and (s.class == "cWpSpOn" or s.class == "cWpMoveSpOn")
        and p.hunter:call(core.API.base_controller):call(API.changed)
        and core.command(p, "KEEP_ATTACK_00") and coating.selected(wp, p) then
        return weapon.program(p, ids.WP11_EXP_WP_ON_BOTTLE_CHANGE)
    end

    local arg = p.hunter:call(core.API.hunter_context):call(API.arg)
    if not arg or not arg:call(API.aim) then
        return
    end

    local id = aiming[s.name or s.class]
    if s.name and id then
        return s.move.ActionGuideID, id
    end

    if not s.name then
        if s.class == "cShotMaxLv" and p.hunter:call(API.tag, tracer) then
            id = ids.WP11_TSUGIYA_SHOT_AIMING
        elseif not id then
            local category, index = core.live_action(p.hunter, true)
            if category == 2 and index == 5 then
                if p.hunter:call(API.tag, tracer) then
                    return tracer_shot, ids.WP11_TSUGIYA_SHOT_AIMING
                end

                return normal_shot, ids.WP11_SHOT_AIMING
            end
        end

        return weapon.program(p, id)
    end
end

function wp.reset(p)
    wp.release_time = nil

    if p and p.handling and p.handling:get_type_definition():is_a(wp.owner) then
        wp.exit(p, wp.state)
    else
        offset.exit(nil, wp.state)
    end

    arrows.reset()
    projectiles.reset()
    ranged.reset(wp)
    coating.reset()
end

-- cHunterWp11Handling.doUpdate (0xae54c7), Wp11_Pack.table_8baea5d7.
local function delayed(p, args)
    return not kit.not_ours(p, args[3]) and sdk.to_managed_object(args[4]):call(API.key) == keep_focus
        and (core.command(p, "KEEP_ATTACK_00") or core.command(p, "KEEP_ATTACK_01"))
end

function wp.hooks()
    sdk.hook(sdk.find_type_definition("app.btable.PlCommand.cNotPlayerCommandCheckToRequestAction"):get_method(API.release),
        function(args)
            if wp.release_time and wp.release_time <= release_delay
                and wp.state and locking[wp.state.class] then
                local p = wp.player()
                if p and core.guard("Hailstorm", delayed, p, args) then
                    thread.get_hook_storage().delay = true
                end
            end
        end, function(retval)

            return thread.get_hook_storage().delay and sdk.to_ptr(0) or retval
        end)

    arrows.hooks(wp)
    ranged.hooks(wp)
    projectiles.hooks(wp)
    offset.hooks(wp)
    hud.install(wp)
end

return wp
