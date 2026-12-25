local core = require("ascendance.core")
local mode = require("ascendance.player.wpgun.mode")
local rail = require("ascendance.player.wp12.rail")
local boost = require("ascendance.player.common.boost")
local weapon = require("ascendance.player.wpcommon.weapon")
local shell = require("ascendance.player.wpcommon.shell")
local kit = require("ascendance.kit")
local ignition = {}

local API = core.api {
    owner = { "app.cHunterActionBase", "get_Chara()" },
    motion = { "app.cHunterActionBase", "get_CharaMot()" },
    upper = { "app.HunterCharacter.cMotionSupporter", "get_Sub0BasicMotionSeq()" },
    rate = { "app.motion_track.HunterBasic", "get_ActionValue1()" },
    charge = { "app.Wp12Action.cWeakPointSnipeCharge", "doEnter()" },
    charge_tick = { "app.Wp12Action.cWeakPointSnipeCharge", "doUpdate()" },
    ride_shot = { "app.Wp12SubAction.cPorterRideWeakPointSnipeShoot", "onShoot(ace.ShellBase)" },
    mark = { "app.mcShellPlGun", "setMarkedValue(System.Single)" },
    effects = { "app.HunterCharacter", "get_HunterEffect()" },
    loop = { "app.cHunterEffect", "playWpEffectLoop(app.EffectID_Common.ID, System.UInt64, via.GameObject, app.cEffectOverwriteParams)" },
    progress = { "via.effect.script.CreatedEffectContainer", "setExternParameter(System.String, System.Single)" },
    switch = { "via.effect.script.CreatedEffectContainer", "setExternParameter(System.String, System.Boolean)" },
    riding = { "app.HunterCharacter", "get_IsPorterRiding()" },
    level = { "app.cHunterWp12Handling", "setChargeLevel(app.Wp12Def.ENERGY_BULLET_CHARGE_LV)" },
    reserve = { "app.cHunterWp12Handling", "setUsingEnergy(System.Single)" },
    laser = { "app.Wp12SubAction.cShootEnergyLaser", "doEnter()" },
    tick = { "app.Wp12SubAction.cShootEnergyLaser", "doUpdate()" },
    exit = { "app.WpGunSubActions.cShootBase", "doExit()" },
    init = { "app.Wp12SubAction.cAimEnd", ".ctor()" },
    attach = { "app.cHunterActionBase", "setCharacter(app.CharacterBase)" },
    start = { "app.WpCommonSubAction.c2LayerSingleMotionSubActionBase", "doEnter()" },
    update = { "app.WpCommonSubAction.c2LayerSingleMotionSubActionBase", "doUpdate()" },
    sub_info = { "app.HunterCharacter", "get_CurrentSubActionInfo()" },
    guide = { "app.HunterCharacter.cCurSubActionInfo", "set_ActionGuideID(System.Int32)" },
    command = { "app.HunterCharacter", "onHunterBTableCommandFlag(app.HunterDef.BTABLE_COMMAND_FLAG)" },
    result = { "app.cHunterContext", "get_CommandResult()" },
    normal = { "app.cPlayerCommandResult", "checkNormalCommand(System.Int32)" },
    pre = { "app.HunterCharacter", "checkPreCancelMotion(app.ACTION_CANCEL_INDEX)" },
    open = { "app.HunterCharacter", "checkCancelMotion(app.ACTION_CANCEL_INDEX, System.Boolean)" },
    sight = { "app.cHunterActionBase", "calcSightDir(System.Boolean, System.Nullable`1<System.UInt32>, System.Single)" },
    aim = { "app.WpGunSubActions", "useGunnerAimAdjust(app.HunterCharacter, via.vec3)" },
    next = { "ace.cActionController", "get_NextActionID()" },
    phase_check = { "app.btable.PlCommand.cActionPhase",
        "executeNormal(app.cPlayerBTableCommandWork, app.btable.PlCommand.cActionPhaseArg)" },
    phase = { "app.btable.PlCommand.cActionPhaseArg", "get_ActionPhase()" },
    layer = { "app.cPlayerBTableCommandWork", "get_ActionLayer()" },
    gun = { "app.HunterCharacter", "get_Weapon()" },
    object = { "via.Component", "get_GameObject()" },
    take = { "app.Weapon", "moveAccessoryToHunter()" },
    place = { "app.Weapon", "moveAccessoryFromHunter(System.UInt32, System.UInt32)" },
    begin = { "app.cHunterWp12Handling", "beginEnergyMode()" },
    parts = { "app.cHunterWp12Handling", "requestEnergyPartsState(app.Wp12Def.ENERGY_PARTS_STATE, System.Boolean)" },
}

local maximum = core.enum("app.Wp12Def.ENERGY_BULLET_CHARGE_LV", "LV3")
local minimum = core.enum("app.Wp12Def.ENERGY_BULLET_CHARGE_LV", "LV0")
local ride_charge = core.enum("app.Wp12SubAction.SetID", "PORTER_RIDE_WEAK_POINT_SNIPE_CHARGE")
local glow = core.enum("app.EffectID_Common.ID", "PL_WP12_SNIPE_BULLET_CHARGE_WP")
local aim = sdk.find_type_definition("app.WpGunSubActions"):get_method(API.aim)
local draw = { cWpOn = 60, cWpSpOn = 60, cWpMoveOn = 61, cWpMoveSpOn = 61 }
local idle = core.enum("app.Wp12Def.ENERGY_PARTS_STATE", "IDLE")
local no_guard = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP12_DISABLE_AUTO_GUARD")
local no_guard_start = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "DISABLE_GUARD_START")

local guard_after = kit.set("cGuardReaction_Small", "cGuardReaction_Middle", "cGuardReaction_Large",
    "cWeakPointSnipeEnd", "cRyuugekiShot")
local can_switch = kit.set("cRyuugekiShot", "cBlockFinish", "cStealthAttack", "cStealthJumpAttack")
local switch = core.enum("app.PlayerCommand.TYPE", "ATTACK_01")
local switch_slot = core.enum("app.motion_track.Wp12Cancel.WP12", "SUB_CHANGE_ENERGY_MODE")
local switch_index
local crouch = kit.set("cWeakPointSnipeCharge", "cWeakPointSnipeIdle", "cEnergyGrenadeCharge")
local disable = core.enum("app.WeaponDef.CONTINUE_FLAG", "WPGUN_DISABLE_SHOOT")
local action_id = sdk.find_type_definition("ace.ACTION_ID")
local first_phase = core.enum("app.HunterDef.ACTION_PHASE", "PHASE_1")
local base_layer = core.enum("app.AppActionDef.LAYER", "BASE")
local sub_layer = core.enum("app.AppActionDef.LAYER", "SUB")
local aim_sub = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "WP_AIM_SUB_ACTION")
local ended = core.enum("ace.ActionDef.UPDATE_RESULT", "END")
local bone

local function matches(id, target)
    return id and target and sdk.get_native_field(id, action_id, "_Category") == target:get_field("_Category")
        and sdk.get_native_field(id, action_id, "_Index") == target:get_field("_Index")
end

-- cHunterWp12Handling.checkCrouchToSubShoot (0xbf1032) checks both controller slots.
local function shot(wp, id)
    if id then
        local category = sdk.get_native_field(id, action_id, "_Category")
        local index = sdk.get_native_field(id, action_id, "_Index")
        return wp.crouch_shots[category * 1000 + index]
    end
end

local function shooting(wp, p)
    local controller = p.hunter:call(core.API.sub_controller)
    return wp.dragon or wp.rail_sub and not wp.rail_sub.ending or controller and (shot(wp, controller:call(core.API.current_action))
        or shot(wp, controller:call(API.next)))
end

function ignition.commands(wp, p, s)
    local class = s.class
    if guard_after[class] then
        if not p.hunter:call(core.API.table_flag, no_guard_start) and wp.input(p, "ATTACK_00_01", "Guard") then
            local below = class == "cRyuugekiShot" and "guard" or "attack aim walk guard"
            return wp.parts.ask_for(p, "cGuard", below)
        end
    elseif crouch[class] then
        if shooting(wp, p) then
            return wp.parts.ask_for(p, "cWeakPointSnipeEnd", "attack guard walk aim dodge")
        end

        if class == "cWeakPointSnipeCharge" then
            local _, cancel = wp.tracks(p)

            if not p.hunter:call(core.API.table_flag, no_guard_start) and (wp.input(p, "ATTACK_01", "Guard")
                or core.keep(p, "KEEP_ATTACK_00") and core.keep(p, "KEEP_ATTACK_01")
                    and wp.parts.open(p, cancel, "Guard")) then
                return wp.parts.ask_for(p, "cGuard", "attack aim walk guard dodge")
            end

            -- WPGUN_SUB_RELOAD ends cWeakPointSnipeCharge.doUpdate immediately (0xf59d6c).
            if wp.sub_reload then
                return wp.parts.ask_for(p, "cWeakPointSnipeEnd", "attack guard walk aim dodge")
            end
        elseif class == "cWeakPointSnipeIdle" and wp.input(p, "ATTACK_01", "Guard") then
            return wp.parts.ask_for(p, "cGuard", "aim walk guard")
        end
    end
end

local function changing_mode(p)
    local sub = p.hunter:call(core.API.sub_controller)
    local toggle = core.enum("app.Wp12SubAction.SetID", "CHANGE_ENERGY_MODE")
    return sub and (matches(sub:call(core.API.current_action), toggle) or matches(sub:call(API.next), toggle)), toggle
end

-- cRyuugekiShot.doUpdate (0x5f8476b) checks Normal against the base motion, even while aiming.
local function switch_mode(p, s)
    local pressed = p.hunter:call(core.API.hunter_context):call(API.result):call(API.normal, switch)
    if not (pressed or s.switch_queued) then
        return
    end

    if not switch_index then
        -- CancelIndex_SubChangeEnergyMode (0x9da5aca) differs from CancelIndex_Shoot only by slot.
        local shoot = sdk.find_type_definition("app.motion_track.Wp12Cancel"):get_field("CancelIndex_Shoot"):get_data(nil)
        local index = ValueType.new(sdk.find_type_definition("app.ACTION_CANCEL_INDEX"))

        for at = 0, 0x14, 4 do
            index:write_dword(at, shoot:read_dword(at))
        end

        index:set_field("_CancelIndex", switch_slot)
        switch_index = index
    end

    if pressed and p.hunter:call(API.pre, switch_index) then
        s.switch_queued = true
    end

    if p.hunter:call(API.open, switch_index, false) then
        local pending, toggle = changing_mode(p)
        if not pending then
            p.hunter:call(core.API.request, sub_layer, toggle, true)
        end

        s.changed = true
    end
end

local function attach(s)
    if s.detached then
        s.gun:call(API.place, 0, 0)
        s.detached = nil
    end
end

local function change(p, s)
    if not s.changed then
        p.handling:call(API.begin)
        s.changed = true
    end

    p.handling:call(API.parts, idle, false)
    attach(s)
end

-- cWpOn.doUpdate, 0x102066a. The accessory transfers at ActionTrg1 and ReloadTrg.
local function update_draw(wp, p, s)
    if changing_mode(p) then
        s.draw = nil
        return
    end

    if s.auto_reload then
        s.auto_reload:set_field("_IsReload", false)
        s.auto_reload = nil
    end

    p.hunter:call(wp.api.flag, no_guard)

    if p.bank == wp.data.bank and p.motion_id == s.draw then
        if wp.fired(p, s, "ActionTrg1") then
            s.gun:call(API.take)
            s.detached = true
        end

        if wp.fired(p, s, "ReloadTrg") then
            change(p, s)
        end
    end

    if not s.changed then
        p.hunter:call(wp.api.flag, disable)
    end
end

function ignition.exit(p, s)
    if s.draw and not changing_mode(p) then
        change(p, s)
    end
end

-- cWeakPointSnipeCharge.doUpdate (0xf5989b). doExit carries the level to the shot.
local function howl(p, action, active)
    local level = active and maximum or minimum
    action:set_field("_ChargeLv", level)

    if not active then
        action:set_field("_ChargeTimer", 0.0)
    end

    p.handling:call(API.level, level)
    p.handling:call(API.reserve, 0.0)
end

-- The mounted loop samples Charge after advancing its timer (0xb628923).
local function charge_effect(wp, p, timer, mounted)
    local duration = wp.data.param.WeakPointSnipe_BoostChargeEffectTime
    local next_time = math.min(duration, timer + (p.seconds or 0))
    local effects = p.hunter:call(API.effects)
    local gun = p.hunter:call(API.gun)
    local target = gun and gun:call(API.object)
    local handle = target and effects and effects:call(API.loop, glow, 0, target, nil)
    if handle then
        handle:call(API.progress, "Charge", math.min(1.0, (mounted and next_time or timer) / duration))
        handle:call(API.switch, "NoPartsInitBuff", mounted or not p.handling:call(wp.api.energy))
    end

    return next_time
end

function ignition.enter(wp, p, s, old)
    rail.enter(wp, p, s, old)

    if s.class == "cAimWalkStop" and not s.name then
        s.from_boost_recovery = old and old.name == "cBoostActionEndToMove"
    elseif draw[s.class] and mode.drawing(p) then
        local action = wp.action(p, s.class)
        local motion = draw[s.class]
        local class = action:get_type_definition()
        if class:is_a("app.Wp12Action.cWpOn") then
            wp.replace(s, action, "_WpOnMotion", wp.motion(motion))
            s.auto_reload = action
        elseif class:is_a("app.WpCommonActions.cWpSpOn") then
            wp.replace(s, action, "_WpOnSp_StartMotionID", wp.motion(motion))
        else
            return
        end

        s.draw, s.gun = motion, p.hunter:call(API.gun)
    end
end

local function mark(projectile)
    local gun = shell.component(projectile, "app.mcShellPlGun")
    if gun then
        gun:call(API.mark, maximum + 0.0)
    end
end

local function pending(hunter)
    local controller = hunter:call(core.API.sub_controller)
    local id = controller and controller:call(API.next)
    if id and sdk.get_native_field(id, action_id, "_Category") >= 0
        and sdk.get_native_field(id, action_id, "_Index") >= 0 then
        return id
    end
end

local function current(laser, p)
    local controller = p and core.same(laser.hunter, p.hunter) and p.hunter:call(core.API.sub_controller)
    return controller and core.same(laser.action, controller:call(core.API.action_object))
end

local function finish(wp, p)
    local laser = wp.laser
    wp.laser = nil
    weapon.restore(laser)

    if laser and laser.windup and p and core.same(laser.hunter, p.hunter) then
        weapon.speed(p, 1.0)
        p.hunter:call(API.sub_info):call(API.guide, laser.action:get_field("_ActionGuideID"))
    end
end

-- cShootEnergyLaserStart (0x611c760) uses the same two-layer player as cAimEnd.
local function start(wp, p, action)
    local previous = wp.laser
    local fire = previous and previous.requested and core.same(previous.action, action)
    finish(wp, p)

    local laser = { action = action, hunter = p.hunter, changes = {} }
    wp.laser = laser
    wp.replace(laser, action, "_ContinueWhileRootSubActionChange", fire or false)

    if fire then
        -- cShootEnergyLaser (0x5c63fe0). TURN can start these groups after doEnter.
        wp.replace(laser, action, "_ShootUpperMotionGrpSetID", 0x214d0d1653609a)
        wp.replace(laser, action, "_ShootBodyMotionGrpSetID", 0x2147aeebd91a54)
        wp.replace(laser, action, "_StopCameraUntilShoot", false)
        return laser
    end

    local windup = sdk.create_instance("app.Wp12SubAction.cAimEnd"):add_ref()
    windup:call(API.init)
    windup:call(API.attach, p.hunter)
    windup:set_field("_UpperMotionGrpSetID", 0x21423713d50e23)
    windup:set_field("_BodyMotionGrpSetID", 0x214ea6f0dba09a)
    windup:set_field("_UpperMovingBlendRate", 1.0)
    windup:set_field("_BodyMovingBlendRate", 0.0)
    windup:set_field("_BlendRateMoveSpeedRate", 1.0)
    windup:set_field("_UpperBlendRateForceSet1", false)
    windup:call(API.start)
    laser.windup = windup
    p.hunter:call(API.sub_info):call(API.guide, -1)
    return laser
end

-- cShootEnergyLaserStart.doUpdate, 0xd3da500
local function aim_laser(wp, p, laser)
    p.hunter:call(API.command, aim_sub)

    if wp.arg(p):call(wp.api.aim) then
        bone = bone or ValueType.new(sdk.find_type_definition("System.Nullable`1<System.UInt32>"))
        aim:call(nil, p.hunter, laser.action:call(API.sight, false, bone, 1.0))
        p.hunter:call(wp.api.turn, 2.0) -- WpGunCommonParam._AimTurnRate
    end

    local track = laser.action:call(API.motion):call(API.upper)
    local rate = track:call(API.rate)
    if rate > 0 then
        weapon.speed(p, rate)
        wp.scale(p, rate)
    end

    -- Re-enter on the next update so doSubActionEnter samples the current aim and target.
    if laser.windup:call(API.update) == ended and not pending(p.hunter) then
        local id = core.enum("app.Wp12SubAction.SetID", "SHOOT_ENERGY_LASER")
        if p.hunter:call(core.API.request, sub_layer, id, true) then
            laser.requested = id
        end
    end

    return 0
end

local function exit_laser(wp, p, laser)
    local pass = laser.requested and matches(pending(laser.hunter), laser.requested)
    finish(wp, p)

    if pass then
        laser.windup = nil
        wp.laser = laser
    end
end

function ignition.step(wp, p, s)
    rail.step(wp, p, s)

    -- WP12_FROM_BOOST_END_TO_MOVE skips the same Move/Idle branch at 0x6185bd.
    if s.from_boost_recovery then
        p.hunter:call(API.command, aim_sub)
    elseif s.draw then
        update_draw(wp, p, s)
    elseif not s.changed and not s.name and can_switch[s.class] then
        switch_mode(p, s)
    end

    local sub = (boost.active or wp.ride_charge) and p.hunter:call(API.riding) and p.hunter:call(core.API.sub_controller)
    if sub and matches(sub:call(core.API.current_action), ride_charge) then
        if boost.active then
            wp.ride_charge = charge_effect(wp, p, wp.ride_charge or 0.0, true)
        end
    else
        wp.ride_charge = nil
    end

    if wp.laser and not current(wp.laser, p) then
        finish(wp)
    end
end

function ignition.install(wp)
    rail.install(wp)
    wp.crouch_shots = {}

    for name, pair in pairs(wp.data.actions) do
        if name:match("^sub_cShoot") then
            wp.crouch_shots[pair[1] * 1000 + pair[2]] = true
        end
    end

    -- cWeakPointSnipeEnd takes its PHASE_1 branch on WP12_CROUCH_TO_SUB_SHOOT (0x61a5bf).
    sdk.hook(sdk.find_type_definition("app.btable.PlCommand.cActionPhase"):get_method(API.phase_check), function(args)
        local p = wp.state and wp.state.class == "cWeakPointSnipeEnd" and wp.player()
        if p and not kit.not_ours(p, args[3]) and sdk.to_managed_object(args[3]):call(API.layer) == base_layer
            and sdk.to_managed_object(args[4]):call(API.phase) == first_phase then
            thread.get_hook_storage().shooting = core.guard("Wyvern Howl exit", shooting, wp, p)
        end
    end, function(retval)

        return wp.state and wp.state.class == "cWeakPointSnipeEnd" and thread.get_hook_storage().shooting and sdk.to_ptr(1) or retval
    end)

    local charge = sdk.find_type_definition("app.Wp12Action.cWeakPointSnipeCharge")
    local shot = sdk.find_type_definition("app.Wp12SubAction.cPorterRideWeakPointSnipeShoot")
    local laser = sdk.find_type_definition("app.Wp12SubAction.cShootEnergyLaser")

    local function before(args)
        local p = wp.player()
        if p then
            local action = sdk.to_managed_object(args[2])
            if core.same(action:call(API.owner), p.hunter) then
                thread.get_hook_storage().action = action
            end
        end
    end

    sdk.hook(charge:get_method(API.charge), before, function(retval)
        local action, p = thread.get_hook_storage().action, wp.player()
        if action and p and boost.active then
            core.guard("Wyvern Howl", howl, p, action, true)
        end

        return retval
    end)

    sdk.hook(charge:get_method(API.charge_tick), function(args)
        before(args)
        local storage = thread.get_hook_storage()
        local action, s = storage.action, wp.state
        if action and s and s.class == "cWeakPointSnipeCharge" then
            if s.boosted ~= boost.active then
                s.boosted = boost.active
                core.guard("Wyvern Howl", howl, wp.player(), action, s.boosted)
            end

            if s.boosted then
                storage.timer = action:get_field("_ChargeTimer")
            end
        end
    end, function(retval)

        local storage, p = thread.get_hook_storage(), wp.player()
        if storage.timer and p then
            local timer = core.guard("Wyvern Howl charge", charge_effect, wp, p, storage.timer, false)
            if timer then
                storage.action:set_field("_ChargeTimer", timer)
            end
        end

        return retval
    end)

    -- cPorterRideWeakPointSnipeShoot.onShoot (0xbe5a37c) marks the projectile directly.
    sdk.hook(shot:get_method(API.ride_shot), function(args)
        local p = boost.active and wp.player()
        if p and core.same(sdk.to_managed_object(args[2]):call(API.owner), p.hunter) then
            thread.get_hook_storage().projectile = sdk.to_managed_object(args[3])
        end
    end, function(retval)

        local projectile = thread.get_hook_storage().projectile
        if projectile then
            core.guard("Mounted Wyvern Howl", mark, projectile)
        end

        return retval
    end)

    sdk.hook(laser:get_method(API.laser), function(args)
        before(args)
        local storage = thread.get_hook_storage()
        local p = wp.player()
        if storage.action and p and wp.ready then
            local state = core.guard("Wyvernpiercer", start, wp, p, storage.action)
            if not state then
                finish(wp, p)
            elseif state.windup then
                storage.windup = true
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end
    end, function(retval)

        local storage = thread.get_hook_storage()
        if storage.windup then
            return sdk.to_ptr(0)
        elseif wp.laser and core.same(wp.laser.action, storage.action) then
            storage.action:set_field("_StopCameraUntilShoot", false)
        end

        return retval
    end)

    sdk.hook(laser:get_method(API.tick), function(args)
        local state = wp.laser
        local p = state and state.windup and wp.player()
        if p and core.same(state.action, sdk.to_managed_object(args[2])) then
            thread.get_hook_storage().result = core.guard("Wyvernpiercer aim", aim_laser, wp, p, state) or ended
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(retval)

        local result = thread.get_hook_storage().result
        return result and sdk.to_ptr(result) or retval
    end)

    sdk.hook(sdk.find_type_definition("app.WpGunSubActions.cShootBase"):get_method(API.exit), function(args)
        local state = wp.laser
        if state and core.same(state.action, sdk.to_managed_object(args[2])) then
            local windup = state.windup
            core.guard("Wyvernpiercer exit", exit_laser, wp, wp.player(), state)

            if windup then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end
    end)
end

function ignition.reset(wp, p)
    rail.reset(wp, p)
    wp.ride_charge = nil

    if wp.state then
        attach(wp.state)
    end

    local laser = wp.laser
    if laser and laser.windup and current(laser, p) then
        local next_id = pending(p.hunter)
        if not next_id or matches(next_id, laser.requested) then
            local base = p.hunter:call(core.API.base_controller):call(core.API.action_object)
            if base then
                core.request_root(p.hunter, base)
            end
        end

        finish(wp, p)
    else
        finish(wp)
    end
end

return ignition
