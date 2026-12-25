local core = require("ascendance.core")
local mode = require("ascendance.player.wpgun.mode")
local kit = require("ascendance.kit")
local bracer = require("ascendance.player.common.bracer")
local boost = require("ascendance.player.common.boost")
local weapon = require("ascendance.player.wpcommon.weapon")
local motions = require("ascendance.motions")
local rates = require("ascendance.player.wp13.rates")
local kick = require("ascendance.player.wp13.kick")
local data = require("ascendance.data.wp13")
local chaser = {}

local API = core.api {
    enter = { "app.PlayerCommonAction.cHunterActionSingleMotionBase", "doEnter()" },
    update = { "app.Wp13Action.cAddShootStart", "doUpdate()" },
    variable_update = { "app.Wp13SubAction.cShootVariableBase", "doUpdate()" },
    switch = { "app.btable.PlCommand.cWp13CheckRapidShotBoostFullBodyShoot", "executeNormal(app.cPlayerBTableCommandWork)" },
    detect = { "app.btable.PlCommand.cWp13CheckAttack01",
        "executeNormal(app.cPlayerBTableCommandWork, app.btable.PlCommand.cWp13Attack01Arg)" },
    branch = { "app.btable.PlCommand.cWp13Attack01Arg", "get_Type()" },
    add_shot = { "app.btable.PlCommand.cWp13CheckAddShoot", "executeNormal(app.cPlayerBTableCommandWork)" },
    rapid_shot = { "app.btable.PlCommand.cWp13CheckRapidAddShoot", "executeNormal(app.cPlayerBTableCommandWork)" },
    layer = { "app.cPlayerBTableCommandWork", "get_ActionLayer()" },
    previous = { "ace.cActionController", "get_PrevActionID()" },
    owner = { "app.cPlayerBTableCommandWork", "get_Character()" },
    execute = { "app.cPlayerBTableCommandWork", "get_ExecuteMode()" },
    commands = { "app.cPlayerBTableCommandWork", "get_CommandResult()" },
    normal = { "app.cPlayerCommandResult", "checkNormalCommand(System.Int32)" },
    result = { "app.cHunterContext", "get_CommandResult()" },
    stick = { "app.cPlayerCommandResult", "get_IsEnableLStick()" },
    moving = { "app.cHunterActionArg", "get_IsEnableInputWorldDir()" },
    input = { "app.cHunterActionArg", "get_InputWorldDir()" },
    direction = { "app.HunterUtil", "calcDir4(via.vec3, via.vec3)" },
    ammo = { "app.cHunterWp13Handling", "getAmmo(System.Int32)" },
    ammo_type = { "app.cWeaponGunAmmo", "get_AmmoType()" },
    set = { "app.cHunterWp13Handling", "setVariableAmmo(app.cWeaponGunAmmo)" },
    kind = { "app.cHunterWp13Handling", "setVariableShellType(System.Int32)" },
    variable = { "app.cHunterWp13Handling", "get_VariableShellType()" },
    type = { "app.cHunterWp13Handling", "getShootActType(System.Int32)" },
    loaded = { "app.cAmmo", "get_LoadedAmmo()" },
    backup = { "app.cAmmo", "get_HasBackupAmmo()" },
    extra = { "app.cHunterWpGunHandling", "get_Skill218AdditionalShellNum()" },
    reload = { "app.cWeaponGunAmmo", "get_IsCanReload()" },
    full = { "app.cAmmo", "get_IsFullAmmo()" },
    allowed = { "app.cHunterWp13Handling", "get_IsRapidShotBoostGauge()" },
    begin = { "app.cHunterWp13Handling", "beginRapidShotBoost()" },
    parts = { "app.cHunterWp13Handling", "requestEnergyPartsState(app.Wp13Def.ENERGY_PARTS_STATE, System.Boolean)" },
    gun = { "app.HunterCharacter", "get_Weapon()" },
    take = { "app.Weapon", "moveAccessoryToHunter()" },
    attach = { "app.Weapon", "moveAccessoryFromHunter(System.UInt32, System.UInt32)" },
    check = { "app.HunterCharacter", "checkWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
}

local param = data.param
local spread = core.enum("app.WeaponGunDef.SHELL_TYPE", "SHOT_GUN")
local normal_ammo = core.enum("app.cWeaponGunAmmo.AMMO_TYPE", "NORMAL")
local blink = "cBoostVariableDodge"
local landing = "cBoostKickUpShootLanding"
local idle = core.enum("app.Wp13Def.ENERGY_PARTS_STATE", "IDLE")
local attaching = core.enum("app.Wp13Def.ENERGY_PARTS_STATE", "BEGIN_ATTACH")
local disable = core.enum("app.WeaponDef.CONTINUE_FLAG", "WPGUN_DISABLE_SHOOT")
local step = core.enum("app.WeaponDef.CONTINUE_FLAG", "WPGUN_CAN_STEP_DODGE")
local normal_mode = core.enum("app.HunterDef.BTABLE_EXECUTE_MODE", "NORMAL")
local base_layer = core.enum("app.AppActionDef.LAYER", "BASE")
local normal_shot = core.enum("app.btable.PlCommand.cWp13CheckAttack01.TYPE", "VARIABLE_SHOOT")
local rapid_shot = core.enum("app.btable.PlCommand.cWp13CheckAttack01.TYPE", "RAPID_VARIABLE_SHOOT")
local after_shoot = core.enum("app.Wp13Action.cShootNormalVariableBase.PHASE", "AFTER_SHOOT")
local after_turn = core.enum("app.Wp13SubAction.cShootVariableBase.PHASE", "AFTER_TURN")
local before_shoot = core.enum("app.Wp13SubAction.cShootVariableBase.PHASE", "BEFORE_SHOOT")
local aim = core.enum("app.PlayerCommand.TYPE", "AIM")
local removing = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "WP_GUN_WAIT_EN_PARTS_REMOVE")
local add = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP13_CAN_ADD_SHOOT")
local adding = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP13_ADD_SHOOT")
local entered = core.enum("ace.ActionDef.ENTER_RESULT", "NORMAL")
local ended = core.enum("ace.ActionDef.UPDATE_RESULT", "END")

local circle = {
    core.enum("app.PlayerCommand.TYPE", "ATTACK_01"),
    core.enum("app.PlayerCommand.TYPE", "ATTACK_01_DELAY"),
}

local delay = {
    core.enum("app.PlayerCommand.TYPE", "ATTACK_SP_B"),
    core.enum("app.PlayerCommand.TYPE", "AIM_SP_B"),
    core.enum("app.PlayerCommand.TYPE", "KEEP_AIM_SP_B"),
    core.enum("app.PlayerCommand.TYPE", "WEAPON_OFF"),
    core.enum("app.PlayerCommand.TYPE", "WEAPON_MOVE_OFF"),
}

local light = kit.set(core.enum("app.WeaponGunDef.SHOOT_ACT_TYPE", "BUST"),
    core.enum("app.WeaponGunDef.SHOOT_ACT_TYPE", "BUST_RAPID_LIGHT"))

local blocked = kit.set(core.enum("app.WeaponGunDef.SHOOT_ACT_TYPE", "MORTAR"),
    core.enum("app.WeaponGunDef.SHOOT_ACT_TYPE", "MORTAR_HIGH"), core.enum("app.WeaponGunDef.SHOOT_ACT_TYPE", "MORTAR_MIDDLE"),
    core.enum("app.WeaponGunDef.SHOOT_ACT_TYPE", "FAILURE"))
local draw = { cWpOn = 80, cWpSpOn = 80, cWpMoveOn = 81, cWpMoveSpOn = 81, cWpStepOn = 81 }
local keep = kit.set("cAddShootStart", "cAddShootEnd", "cAddShootEndRun", "cShootHighToMove", "cShootRapidVariableEnd")
local directions = { [0] = 50, 51, 52, 53 }
local direction = sdk.find_type_definition("app.HunterUtil"):get_method(API.direction)

local function attach(s)
    if s.detached then
        s.gun:call(API.attach, 0, 0)
        s.detached = false
    end
end

local function activate(p, s, exiting)
    if not s.switched then
        p.handling:call(API.begin)
        s.switched = true
    end

    p.handling:call(API.parts, exiting and idle or attaching, false)
    attach(s)
end

-- checkEnWpOn (0xad9def0) and cWpOn.doUpdate (0xfa83b0).
local function equip(wp, p, s)
    if p.handling:call(wp.api.rapid) or not p.handling:call(API.allowed) or not mode.drawing(p) then
        return
    end

    local action = wp.action(p, s.class)
    if not action then
        return
    end

    local type = action:get_type_definition()
    local motion = wp.motion(draw[s.class])

    if type:is_a("app.Wp13Action.cWpOn") then
        wp.replace(s, action, "_WpOnMotion", motion)
        s.auto_reload = action
    elseif type:is_a("app.WpCommonActions.cWpSpOn") then
        wp.replace(s, action, "_WpOnSp_StartMotionID", motion)
    else
        return
    end

    s.draw = draw[s.class]
    s.gun = p.hunter:call(API.gun)
end

local function drawing(wp, p, s)
    if wp.dash then
        s.draw = nil
        attach(s)
        return
    end

    if s.auto_reload then
        p.hunter:call(wp.api.flag, step)

        if s.fresh then
            s.auto_reload:set_field("_IsReload", false)
        end
    end

    if s.fresh and p.bank == data.main_bank and p.motion_id ~= s.draw then
        wp.play(p, s, s.draw)
        p = core.look(p)
    end

    if p.bank == data.bank and p.motion_id == s.draw then
        if wp.fired(p, s, "ActionTrg1") and s.gun then
            s.gun:call(API.take)
            s.detached = true
        end

        if wp.fired(p, s, "ReloadTrg") then
            activate(p, s)
        end
    end

    if not s.switched then
        p.hunter:call(wp.api.flag, disable)
    end
end

local function selected(wp, p)
    local kind = p.handling:call(API.variable)
    if kind < 0 then
        kind = p.handling:call(wp.api.selected)
    end

    return kind, p.handling:call(API.ammo, kind)
end

local function set_ammo(p, kind)
    local ammo = p.handling:call(API.ammo, kind)
    if ammo then
        p.handling:call(API.set, ammo)
        p.handling:call(API.kind, kind)
    end

    return ammo
end

function chaser.reset(wp)
    wp.chain, wp.blinks = 0, 0
    wp.upper, wp.variable, wp.burst, wp.upper_chaser = nil, nil, nil, nil
    wp.charged_chaser, wp.charged_step = nil, nil
    wp.blink_input = nil
end

local action_id = sdk.find_type_definition("ace.ACTION_ID")

local function previous(p)
    local id = p.hunter:call(core.API.base_controller):call(API.previous)
    if id and sdk.get_native_field(id, action_id, "_Category") == 2 then
        return sdk.get_native_field(id, action_id, "_Index")
    end
end

-- checkVariableToCommand sets WP13_VARIABLE_TO_BOOST_COMMAND at 0x5ecbbfb.
local function variable_command(wp, p, s)
    if wp.upper_chaser and wp.upper ~= 26 then
        return true
    end

    if s.just then
        return not wp.dash
    elseif s.name then
        return s.name == landing and not s.dash and boost.active
    elseif s.class == "cAddShootEndRun" then
        return s.previous and s.previous >= 9 and s.previous <= 11
    elseif s.class == "cShootHighToMove" then
        return s.previous == 15
    elseif s.variable then
        return true
    elseif s.burst and s.index <= 24 and not s.success then
        local action = core.action(p.hunter, s.category, s.index)
        if not action or not action:get_type_definition():is_a("app.Wp13Action.cShootStepDodgeBase") then
            return false
        end

        local ammo = action:get_field("_ShotAmmo")
        return ammo and ammo:call(API.loaded) > 0
    end
end

chaser.variable_command = variable_command

-- cWp13CheckRapidShotBoostFullBodyShoot (0xfbbff7, 0xfbc011)
local function block_switch(wp, p, s, work)
    if not core.same(work:call(API.owner), p.hunter) or work:call(API.execute) ~= normal_mode then
        return false
    end

    if s.just and work:call(API.commands):call(API.normal, aim) then
        return true
    end

    return variable_command(wp, p, s) and not p.hunter:call(core.API.table_flag, removing)
end

local function start(wp, p, kind)
    if wp.start(p, blink, wp.below, { kind = kind }) then
        wp.blink_input = nil
        kit.take_out(p, circle)
        return true
    end
end

-- cBoostVariableDodge.doEnter (0xd7669ac). The base game copies these fields to StartInputWorldDir after this hook.
local function blink_motion(wp, p)
    local arg = wp.arg(p)
    if arg:call(API.moving) and p.hunter:call(core.API.hunter_context):call(API.result):call(API.stick) then
        return directions[direction:call(nil, weapon.forward(p), arg:call(API.input))] or 54
    end

    return 54
end

local function local_table(wp, args)
    local p = boost.active and wp.player()
    if p and wp.state then
        local work = sdk.to_managed_object(args[3])
        if work:call(API.execute) == normal_mode and core.same(work:call(API.owner), p.hunter) then
            return p, work
        end
    end
end

-- cWp13CheckAttack01 (0xa26174) tries Blink before either ordinary Chaser.
local function detect(wp, args)
    local p, work = local_table(wp, args)
    if not p or wp.dash or wp.pending or work:call(API.layer) ~= base_layer then
        return
    end

    local branch = sdk.to_managed_object(args[4]):call(API.branch)
    if branch == normal_shot or branch == rapid_shot then
        thread.get_hook_storage().shot = p
    end
end

local function first_blink(wp, p)
    if not p.drawn or p.hurt or wp.state.blink or (wp.blinks or 0) >= param.BoostVariableMaxNum then
        return
    end

    local kind, ammo = selected(wp, p)
    if not ammo or blocked[p.handling:call(API.type, kind)] then
        return
    end

    -- checkRapidVariableShoot (0xa26897) applies the normal ammo check in Boost.
    if ammo:call(API.loaded) > 0 or kind <= spread and p.handling:call(API.extra) > 0 then
        start(wp, p, kind)
    end
end

local function reserve(wp, args)
    if local_table(wp, args) then
        thread.get_hook_storage().command = sdk.to_managed_object(args[2])
    end
end

-- 0xa918303 skips both startup motions after Blink. Keep the per-frame work before the switch at 0x4040a07.
local function after_turn_update(wp, args)
    local p = wp.player()
    local action = sdk.to_managed_object(args[2])
    if not p or action:get_field("_Phase") ~= after_turn or action:get_field("_IsOneShotType") then
        return
    end

    local controller = p.hunter:call(core.API.sub_controller)
    if controller and core.same(controller:call(core.API.action_object), action) then
        thread.get_hook_storage().blink = action
        action:set_field("_Phase", -1)
    end
end

function chaser.install(wp)
    -- After Blink, cAddShootStart skips motion 298 and ends on its first update (0x6660247, 0x66602f2).
    local function after_blink(owner, method, result)
        sdk.hook(sdk.find_type_definition(owner):get_method(method), function(args)
            local s = wp.state
            local p = s and s.from_blink and wp.player()
            if p and core.same(s.action, sdk.to_managed_object(args[2])) then
                if result == ended then
                    core.guard("Blink follow-up", p.hunter.call, p.hunter, wp.api.flag, adding)
                end

                thread.get_hook_storage().result = result
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end, function(retval)

            local value = thread.get_hook_storage().result
            return value and sdk.to_ptr(value) or retval
        end)
    end

    after_blink("app.PlayerCommonAction.cHunterActionSingleMotionBase", API.enter, entered)
    after_blink("app.Wp13Action.cAddShootStart", API.update, ended)

    sdk.hook(sdk.find_type_definition("app.Wp13SubAction.cShootVariableBase"):get_method(API.variable_update), function(args)
        local s = wp.state
        if s and (s.blink and s.sub_shot or s.blink_sub) then
            core.guard("Blink volley", after_turn_update, wp, args)
        end
    end, function(retval)

        local action = thread.get_hook_storage().blink
        if action then
            action:set_field("_Phase", before_shoot)
        end

        return retval
    end)

    local check = sdk.find_type_definition("app.btable.PlCommand.cWp13CheckAttack01")
    sdk.hook(check:get_method(API.detect), function(args)
        core.guard("Chaser input", detect, wp, args)
    end, function(retval)

        local p = thread.get_hook_storage().shot
        if p and sdk.to_int64(retval) & 0xffffffff == 1 then
            core.guard("Blink Chaser Shot", first_blink, wp, p)
            return sdk.to_ptr(0)
        end

        return retval
    end)

    -- cWp13CheckAddShoot (0x101e614) and checkRapidAddShoot (0x18d376c) clear the ordinary shot in Boost.
    local function suppress(owner, method)
        sdk.hook(sdk.find_type_definition(owner):get_method(method), function(args)
            core.guard("Chaser command", reserve, wp, args)
        end, function(retval)

            local command = thread.get_hook_storage().command
            if command then
                command:set_field("_ReserveRet", 0)
                return sdk.to_ptr(0)
            end

            return retval
        end)
    end

    suppress("app.btable.PlCommand.cWp13CheckAddShoot", API.add_shot)
    suppress("app.btable.PlCommand.cWp13CheckRapidAddShoot", API.rapid_shot)

    local td = sdk.find_type_definition("app.btable.PlCommand.cWp13CheckRapidShotBoostFullBodyShoot")
    sdk.hook(td:get_method(API.switch), function(args)
        local p = wp.player()
        if p and wp.state and core.guard("Rapid Fire switch", block_switch, wp, p, wp.state, sdk.to_managed_object(args[3])) then
            thread.get_hook_storage().chaser = true
        end
    end, function(retval)

        if thread.get_hook_storage().chaser then
            return sdk.to_ptr(0)
        end

        return retval
    end)
end

function chaser.enter(wp, p, s, old)
    if old and (old.blink and old.sub_shot or old.blink_sub) then
        local category, index = core.live_action(p.hunter, true)
        s.blink_sub = category == 2 and index == data.actions.sub_cShootNormalVariableLight[2]
    end

    if not s.name and (s.class == "cAddShootEndRun" or s.class == "cShootHighToMove") then
        s.previous = previous(p)
    end

    if draw[s.class] then
        equip(wp, p, s)
    elseif s.class == "cJumpAttack" or s.class == "cJumpAttackLand" or s.class == "cStealthAttack" then
        wp.replace(s, wp.action(p, s.class), "_RootSubActionId", s.class == "cJumpAttack" and 1012 or 1001)
    end

    if s.name == blink then
        s.motion = blink_motion(wp, p)

        if s.action:get_type_definition():is_a("app.Wp13Action.cAddShootEnd") then
            wp.replace(s, s.action:get_field("_SetMotionID"), "_MotionSetID", wp.motion(s.motion))
        else
            wp.replace(s, s.action, "_Motion", wp.motion(s.motion))
        end

        wp.blink_input = nil
        wp.variable = s.options.kind
        set_ammo(p, wp.variable)
        s.blink = true
    elseif not s.name and s.category == 2 and s.index >= 9 and s.index <= 14 then
        s.variable = true
        wp.chain = (wp.chain or 0) + 1
    elseif not s.name and s.category == 2 and s.index >= 21 and s.index <= 28 then
        s.burst = true
        wp.chain, wp.blinks = s.index <= 24 and 1 or 0, 0
    elseif not s.name and keep[s.class] then
        s.variable = s.class ~= "cAddShootStart"
        s.press = s.variable and old and old.press
        s.from_blink = not s.variable and old and old.blink
        if s.from_blink then
            s.action = wp.action(p, s.class)
            wp.blinks = (wp.blinks or 0) + 1
        end
    elseif not wp.upper_chaser then
        wp.chain, wp.blinks, wp.variable = 0, 0, nil
    end

    if not wp.charged_step and (s.just or s.burst or s.dodge or s.name and not s.blink) then
        wp.charged_chaser = nil
    end
end

function chaser.exit(wp, p, s, next)
    if s.draw and next and not wp.dash then
        activate(p, s, true)
    else
        attach(s)
    end
end

local function shooting(index)
    return index and (index >= 16 and index <= 21 or index >= 27 and index <= 29)
end

-- cHunterWp13Handling.isVariableChainAction, 0x5f1d040.
local function update_upper(wp, p, s)
    local category, index = core.live_action(p.hunter, true)
    local sub = category == 2 and index or nil
    if sub == wp.upper then
        return
    end

    wp.upper = sub

    if sub ~= 22 then
        s.blink_sub = nil
    end

    wp.upper_chaser = sub and sub >= 22 and sub <= 26
    wp.burst = shooting(sub)
    if wp.burst then
        wp.chain, wp.blinks, wp.variable = 0, 0, nil
    elseif wp.upper_chaser and sub ~= 26 then
        s.press = nil

        if sub == 22 or sub == 23 then
            wp.chain = (wp.chain or 0) + 1

            if s.sub_shot then
                wp.blinks = (wp.blinks or 0) + 1
            end
        end
    end
end

local function window(wp, p, flag)
    local _, cancel = wp.tracks(p)
    local pre, open = wp.parts.pre_open(p, cancel, flag), wp.parts.open(p, cancel, flag)

    if wp.burst or wp.upper_chaser then
        return wp.shot_window(p, flag, pre, open)
    end

    return pre, open
end

-- isBoostTriggerTiming (0x8fd000) checks the main motion and both sub layers.
local function trigger_timing(wp, p)
    local _, _, flags = wp.tracks(p)
    if kit.in_window(flags, "Basic02_BoostTriggerTiming", p.frame, wp.filters) then
        return true
    end

    if wp.upper_chaser or wp.burst then
        for slot = 0, 1 do
            local layer = motions.sub_layer(p, slot)
            if layer and layer:call(core.API.layer_bank) == data.main_bank then
                local entry = data.base_windows[layer:call(core.API.layer_motion)]
                if entry and kit.in_window(entry.flags, "Basic02_BoostTriggerTiming", layer:call(core.API.layer_frame), wp.filters) then
                    return true
                end
            end
        end
    end

    return false
end

function chaser.step(wp, p, s)
    update_upper(wp, p, s)

    if wp.blink_input and (not boost.active or p.hurt or not p.drawn or not variable_command(wp, p, s)) then
        wp.blink_input = nil
    end

    if s.from_blink or s.variable and s.class ~= "cShootHighToMove" or wp.upper_chaser and wp.upper ~= 26 then
        boost.hold(0)
    end

    if wp.charged_chaser and (p.hurt or not p.drawn or not rates.chaser(wp, p)
        or not (wp.charged_step or s.blink or s.variable or s.class == "cAddShootStart"
            or wp.dragon_fired and wp.upper == wp.dragon_fired.id)) then
        wp.charged_chaser = nil
    end

    if wp.upper == data.actions.sub_cRapidShotBoost[2] then
        p.hunter:call(wp.api.flag, step)
    end

    if s.draw then
        drawing(wp, p, s)
    elseif s.blink and s.fresh then
        set_ammo(p, wp.variable)
    end

    if (s.variable or wp.upper_chaser or s.just or s.name == landing or s.burst) and not boost.active
        and boost.available("BOOST_TRIGGER") and trigger_timing(wp, p) then
        wp.trigger_row, wp.window = true, true
    end
end

local function press(wp, p, key, flag)
    local pre, open = window(wp, p, flag)
    return wp.parts.taken(p, key, pre, open)
end

local function shoot(wp, p, s, kind, ammo)
    if not ammo then
        return
    end

    -- cBoostVariableDodge.doUpdate (0xd766d5e) and cWp13CheckAddShoot (0x101e411).
    if ammo:call(API.loaded) <= 0 then
        if s.blink and ammo:call(API.backup) then
            local _, ready = window(wp, p, "SHOOT_RAPID_VARIABLE_JUST_RELOAD")
            return ready and wp.parts.ask_for(p, "cShootRapidVariableJustReload", wp.below)
        end

        if kind > spread or p.handling:call(API.extra) <= 0 then
            return
        end
    end

    local type = p.handling:call(API.type, kind)
    if blocked[type] then
        return
    end

    -- cWp13CheckRapidAddShoot (0x18d3530, 0x18d35d2) checks the gauge and the round after the dodge.
    local rapid = p.handling:call(wp.api.rapid)

    if s.blink and (p.hunter:call(API.check, disable)
        or rapid and (not p.handling:call(API.allowed) or ammo:call(API.ammo_type) == normal_ammo)) then
        return
    end

    set_ammo(p, kind)

    if not rapid and light[type] then
        -- cWp13VariableShootJudgeCase sends BUST and BUST_RAPID_LIGHT to sub 2:22.
        s.sub_shot = core.request_sub(p.hunter, "app.Wp13SubAction.SetID", "SHOOT_VARIABLE_RAPID_EX_LIGHT")
        return s.sub_shot
    end

    return wp.parts.ask_for(p, "cAddShootStart", wp.below)
end

local function blink_press(wp, p)
    local pre, open = window(wp, p, "BOOST_VARIABLE_DODGE")
    if (pre or open) and core.keep(p, "AIM") and p.commands:call(core.API.check_normal, circle[2]) then
        wp.blink_input = "buffered"
        kit.take_out(p, circle)
    end

    if open and wp.blink_input then
        wp.blink_input = "ready"
    end
end

local function follow(wp, p, s)
    if not s.sub_shot then
        local kind = s.options.kind
        local key = p.handling:call(wp.api.rapid) and "RAPID_VARIABLE_SHOOT" or "VARIABLE_SHOOT_EX"
        local _, open = window(wp, p, key)
        if open and shoot(wp, p, s, kind, p.handling:call(API.ammo, kind)) then
            return true
        end
    end

    if motions.over(p) then
        if s.sub_shot and wp.upper == 22 and boost.active and wp.blinks < param.BoostVariableMaxNum then
            blink_press(wp, p)
        end

        return wp.parts.ask_for(p, "cAimIdle", wp.below)
    end

    return not (s.sub_shot and wp.upper_chaser)
end

-- checkVariableToCommand (0x5ecbb70).
local function trigger(wp, p, s)
    local pre, open = window(wp, p, "BOOST_KICKUP_START")

    if not boost.available(boost.active and "WP13_KICKUP_SHOOT" or "BOOST_TRIGGER") then
        s.press = nil
        return
    end

    if not s.press then
        if not (pre or open) or not wp.r1(p) or not (boost.active or trigger_timing(wp, p)) then
            return
        end

        s.press = 0
    end

    local held = core.keep(p, "KEEP_ATTACK_SP_B")
    if open and not held then
        s.press = "ready"
    elseif held and s.press > param.BoostVariableWeakSpBPressTime then
        local aim = kit.aiming(p)
        local _, ready = window(wp, p, aim and "WEAK_POINT_SHOOT_CHARGE_START" or "WpOff")
        if ready then
            if aim then
                if wp.parts.ask_for(p, "cAimWalk", wp.below) then
                    core.request_sub(p.hunter, "app.Wp13SubAction.SetID", "WEAK_POINT_SHOOT_CHARGE_START")
                    return true
                end
            else
                return wp.parts.ask_for(p, kit.steering(p) and "cWpMoveOff" or "cWpOff", wp.below)
            end
        end
    elseif held then
        s.press = s.press + p.seconds
    elseif not pre then
        s.press = nil
        return
    end

    kit.take_out(p, delay)
    return true
end

-- cWp13CanReloadEmpty (0x91e71d0) tests the selected ammo and excludes both shooting sub-actions.
local function reload_empty(wp, p)
    if not p.handling:get_field("_UseUIShellType") then
        return false
    end

    local category, index = core.live_action(p.hunter, true)
    if category == 2 and shooting(index) then
        return false
    end

    local ammo = p.handling:call(API.ammo, p.handling:call(wp.api.selected))
    return ammo and ammo:call(API.backup) and ammo:call(API.loaded) == 0
end

-- cShootNormalVariableBase and cShootRapidVariableBase defer the request until the last shot.
local function volley_done(p, s)
    if s.name or s.category ~= 2 or s.index < 9 or s.index > 14 then
        return true
    end

    local action = core.action(p.hunter, s.category, s.index)
    if not action or action:get_field("_Phase") ~= after_shoot then
        return false
    end

    local count, max = action:get_field("_ShootCount"), action:get_field("_MaxShootCount")

    if s.index <= 11 then
        return max == 1 or count >= max - 1
    end

    return count == max - 1
end

-- checkVariableToCommand (0x5ecbfc2) buffers ATTACK_01_DELAY across motion changes.
local function chain_blink(wp, p, s, kind)
    if not variable_command(wp, p, s) or (wp.blinks or 0) >= param.BoostVariableMaxNum then
        return
    end

    if wp.blink_input == "ready" then
        if volley_done(p, s) then
            return start(wp, p, kind)
        end

        return true
    end

    blink_press(wp, p)
    return wp.blink_input ~= nil
end

function chaser.commands(wp, p, s)
    if s.blink and follow(wp, p, s) then
        return true
    end

    local variable = s.variable or wp.upper_chaser
    local special = s.just or s.name == landing
    local source = variable or special or s.burst or wp.burst or p.handling and p.hunter:call(API.check, add)
    if not source or not p.drawn or p.hurt or wp.dash or p.hunter:call(core.API.table_flag, removing) then
        return
    end

    if not wp.blink_input and variable_command(wp, p, s) and s.name ~= landing then
        -- checkVariableToCommand queues the leap at 0x5ecc1df and releases it on a later update at 0x5ecc10d.
        if s.press == "ready" then
            if not volley_done(p, s) then
                kit.take_out(p, delay)
                return true
            end

            s.press = nil

            if kick.start(wp, p) then
                if not boost.active then
                    boost.request("BOOST_TRIGGER")
                    bracer.effect("PL_GAUNTLET_BOOST_TRIGGER")
                end

                return true
            end
        elseif trigger(wp, p, s) then
            return true
        end
    end

    local kind, ammo = selected(wp, p)
    if not ammo then
        return
    end

    local empty = ammo:call(API.loaded) == 0

    if not s.blink and (special or variable or s.burst) and not ammo:call(API.full) and ammo:call(API.reload) then
        local reload = "SHOOT_RAPID_VARIABLE_JUST_RELOAD"
        if press(wp, p, "ATTACK_00_DELAY", reload) or s.just and press(wp, p, "ATTACK_SP", reload) and reload_empty(wp, p) then
            return wp.parts.ask_for(p, "cShootRapidVariableJustReload", wp.below)
        end
    end

    if blocked[p.handling:call(API.type, kind)] then
        return
    end

    if boost.active then
        if not empty or variable or s.burst and s.index <= 24 then
            return chain_blink(wp, p, s, kind)
        end
    elseif special and not empty and core.keep(p, "AIM") then
        local rapid = p.handling:call(wp.api.rapid)
        local flag = rapid and "RAPID_VARIABLE_SHOOT" or "VARIABLE_SHOOT_EX"
        local pre, open

        if s.just and wp.upper_chaser then
            -- checkCancelMotion (0x54cbea5) also checks the active Chaser Shot layer.
            local index = rapid and "CancelIndex_RapidVariableShoot" or "CancelIndex_VariableShootEx"
            pre, open = kit.game_window(p, index, "app.motion_track.Wp13Cancel")
        else
            pre, open = window(wp, p, flag)
        end

        if wp.parts.taken(p, "ATTACK_01_DELAY", pre, open) then
            kit.take_out(p, circle)
            return shoot(wp, p, s, kind, ammo)
        end
    end
end

function chaser.redirect(wp, p, s, target, category)
    if s.blink then
        return category == 2 or category == 1 and target and target:match("^c[A-Za-z]*Idle")
    end
end

return chaser
