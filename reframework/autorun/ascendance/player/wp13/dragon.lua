local core = require("ascendance.core")
local chaser = require("ascendance.player.wp13.chaser")
local bowgun = require("ascendance.player.wpgun")
local dragon = {}

local API = core.api {
    base = { "app.Wp13_Pack_Export", "table_7f70eafc_4f6d_4232_8e60_f68ec44dd8e3(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    sub = { "app.Wp13Sub_Pack_Export", "table_81f722ce_d3ef_495f_8413_c8a95944d95f(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    release = { "app.Wp13Sub_Export", "table_98da27b3_518c_bcd7_41d3_083e4638f94a(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    auto = { "app.btable.PlCommand.cWp13FullAutoJudge",
        "judge(app.cPlayerBTableCommandWork, app.btable.PlCommand.cOptionArg)" },
    mode = { "app.cPlayerBTableCommandWork", "get_ExecuteMode()" },
    owner = { "app.cPlayerBTableCommandWork", "get_Character()" },
    result = { "app.cHunterContext", "get_CommandResult()" },
    next = { "ace.cActionController", "get_NextActionID()" },
    held = { "app.cPlayerCommandResult", "checkKeepCommand(System.Int32)" },
    riding = { "app.HunterCharacter", "get_IsPorterRiding()" },
    hunter = { "app.cHunterActionBase", "get_Chara()" },
    start = { "app.WpCommonSubAction.c2LayerSingleMotionSubActionBase", "doEnter()" },
    tick = { "app.WpCommonSubAction.c2LayerSingleMotionSubActionBase", "doUpdate()" },
    enter = { "app.HunterCharacter", "doSubActionEnter(ace.ACTION_ID)" },
    exit = { "app.HunterCharacter", "doSubActionExit(ace.ACTION_ID, System.Boolean)" },
}

local ammo = core.enum("app.WeaponGunDef.SHELL_TYPE", "DRAGON")
local keep = core.enum("app.PlayerCommand.TYPE", "KEEP_ATTACK_SP")
local wait = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "WP_GUN_WAIT_EN_PARTS_REMOVE")
local normal = core.enum("app.HunterDef.BTABLE_EXECUTE_MODE", "NORMAL")
local entered = core.enum("ace.ActionDef.ENTER_RESULT", "NORMAL")
local running = core.enum("ace.ActionDef.UPDATE_RESULT", "CONTINUE")
local ended = core.enum("ace.ActionDef.UPDATE_RESULT", "END")
local id = sdk.find_type_definition("ace.ACTION_ID")

local function local_table(wp, args)
    local p = wp.ready and wp.player()
    if p and wp.state and not p.hunter:call(API.riding) and p.handling:call(wp.api.selected) == ammo then
        local work = sdk.to_managed_object(args[3])
        if work:call(API.mode) == normal and core.same(work:call(API.owner), p.hunter) then
            return p, work
        end
    end
end

-- The base table can request an empty reload. Only the sub table starts the charge (0xa26ac3, 0xa4351b).
local function watch(wp, class, method, sub)
    sdk.hook(sdk.find_type_definition(class):get_method(method), function(args)
        local p, work = local_table(wp, args)
        if p then
            local scope = { p = p, work = work, sub = sub, previous = wp.dragon_table }
            thread.get_hook_storage().scope = scope
            wp.dragon_table = scope
        end
    end, function(retval)

        local scope = thread.get_hook_storage().scope
        if scope then
            wp.dragon_table = scope.previous

            if scope.requested then
                return sdk.to_ptr(1)
            end
        end

        return retval
    end)
end

local function matches(arg, index)
    return arg and sdk.get_native_field(arg, id, "_Category") == 2 and sdk.get_native_field(arg, id, "_Index") == index
end

local function held(p)
    return p.hunter:call(core.API.hunter_context):call(API.result):call(API.held, keep)
end

function dragon.poll(wp, p)
    local shot = wp.dragon_fired
    if wp.dragon_request or shot and not shot.assigned and not shot.airborne then
        local controller = p.hunter:call(core.API.sub_controller)
        local next_id = controller and controller:call(API.next)
        if wp.dragon_request and (not matches(next_id, wp.data.actions.sub_cShootNone[2])
            or not core.same(wp.dragon_request, p.handling) or p.handling:call(wp.api.selected) ~= ammo) then
            wp.dragon_request = nil
        end

        if shot and matches(next_id, shot.id) then
            return
        end
    end

    bowgun.update_shot(wp, p)
end

local function update(wp, p, d)
    if not d.released then
        bowgun.charge_tick(wp, p, wp.state, d)
        d.released = not held(p)
    end

    return d.released and ended or running
end

function dragon.install(wp)
    -- cWpGunShootJudge tests the accepted press. cWpGunCanDragonCharge also accepts a continued hold.
    function wp.dragon_input(scope, pressed)
        local p, s = scope.p, wp.state
        if wp.dragon or wp.dragon_request or wp.dash or p.hurt or not p.drawn or s.class == "cFall" then
            return
        end

        if not pressed then
            if scope.sub and (s.just or p.hunter:call(core.API.table_flag, wait) or chaser.variable_command(wp, p, s)) then
                return
            end

            if not held(p) or not bowgun.can_charge(p) then
                return
            end
        end

        if scope.sub and core.request_sub(p.hunter, "app.Wp13SubAction.SetID", "SHOOT_NONE") then
            scope.requested, wp.dragon_request = true, p.handling
        end
    end

    watch(wp, "app.Wp13_Pack_Export", API.base, false)
    watch(wp, "app.Wp13Sub_Pack_Export", API.sub, true)

    -- BUST_RAPID_DRAGON falls outside cWp13FullAutoJudge's accepted types (0x1b7218f).
    sdk.hook(sdk.find_type_definition("app.btable.PlCommand.cWp13FullAutoJudge"):get_method(API.auto), function(args)
        if local_table(wp, args) then
            thread.get_hook_storage().blocked = true
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(retval)

        return thread.get_hook_storage().blocked and sdk.to_ptr(0) or retval
    end)

    local hunter = sdk.find_type_definition("app.HunterCharacter")
    local carrier = wp.data.actions.sub_cShootNone[2]

    sdk.hook(hunter:get_method(API.enter), function(args)
        local shot = wp.dragon_fired
        local p = (wp.dragon_request or shot and not shot.airborne) and wp.player()
        if p and core.same(p.hunter, sdk.to_managed_object(args[2])) then
            if not matches(args[3], carrier) then
                wp.dragon_request = nil
            end

            if shot and not matches(args[3], shot.id) then
                wp.dragon_fired = nil
            end
        end
    end)

    -- cShootNone has the charge's two layers, root policy and guide. The base game owns interruptions.
    local action = sdk.find_type_definition("app.WpCommonSubAction.c2LayerSingleMotionSubActionBase")
    sdk.hook(action:get_method(API.start), function(args)
        local p = wp.dragon_request and wp.player()
        if p and core.same(p.handling, wp.dragon_request) then
            local host = sdk.to_managed_object(args[2])
            if host:get_type_definition():is_a("app.Wp13SubAction.cShootNone") and core.same(host:call(API.hunter), p.hunter) then
                wp.dragon_request = nil

                if p.drawn and not p.hurt and p.handling:call(wp.api.selected) == ammo and not p.hunter:call(API.riding)
                    and core.guard("Dragon Ammo start", bowgun.start_charge, wp, p, false, host) then
                    thread.get_hook_storage().charge = true
                    return sdk.PreHookResult.SKIP_ORIGINAL
                end
            end
        end
    end, function(retval)

        return thread.get_hook_storage().charge and sdk.to_ptr(entered) or retval
    end)

    sdk.hook(action:get_method(API.tick), function(args)
        local d = wp.dragon
        local p = d and d.action and wp.player()
        if p and core.same(d.action, sdk.to_managed_object(args[2])) then
            thread.get_hook_storage().result = core.guard("Dragon Ammo update", update, wp, p, d) or ended
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(retval)

        local result = thread.get_hook_storage().result
        return result and sdk.to_ptr(result) or retval
    end)

    -- Wp13Sub.table_c2db1d26 (0x98e11f0), after the shared interrupts.
    sdk.hook(sdk.find_type_definition("app.Wp13Sub_Export"):get_method(API.release), function(args)
        local d = wp.dragon
        local p = d and d.action and local_table(wp, args)
        if p then
            local fired = d.released and core.guard("Dragon Ammo release", bowgun.fire, wp, p, d, wp.state.class == "cFall")
            thread.get_hook_storage().result = fired and 1 or 0
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(retval)

        local result = thread.get_hook_storage().result
        return result and sdk.to_ptr(result) or retval
    end)

    sdk.hook(hunter:get_method(API.exit), function(args)
        local d = wp.dragon
        local p = d and d.action and wp.player()
        if p and core.same(p.hunter, sdk.to_managed_object(args[2])) and matches(args[3], carrier) then
            core.guard("Dragon Ammo exit", bowgun.stop_charge, wp, p)
        end
    end)
end

return dragon
