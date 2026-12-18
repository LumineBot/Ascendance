local core = require("ascendance.core")
local mode = {}

local API = core.api {
    result = { "app.cHunterContext", "get_CommandResult()" },
    owner = { "app.cPlayerBTableCommandWork", "get_Character()" },
    commands = { "app.cPlayerBTableCommandWork", "get_CommandResult()" },
    normal = { "app.cPlayerCommandResult", "checkNormalCommand(System.Int32)" },
    keep = { "app.cPlayerCommandResult", "checkKeepCommand(System.Int32)" },
    check = { "ace.Bitset", "isOn(System.Int32)" },
    set = { "ace.Bitset", "set(System.Int32, System.Boolean)" },
    heavy = { "app.Wp12Sub_Pack_Export", "table_f6e8ca6f_2769_43cc_b1fc_d62ff85b672b(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    light = { "app.Wp13Sub_Pack_Export", "table_54c67bc2_bb03_452c_9a2f_d27cdc39aebf(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    energy = { "app.GUI020007", "updateEnergyDisp()" },
    hunter = { "app.GUI020007", "get_HunterCharacter()" },
    key = { "app.GUI020007", "get_ParamState_ChangeKeyOnOff()" },
    aiming = { "app.cHunterContext", "get_IsAim()" },
    state = { "ace.cGUIParamState", "setValue(System.String)" },
}

local heavy = core.enum("app.WeaponDef.TYPE", "HEAVY_BOWGUN")
local mantle = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "USING_MANTLE_ITEM")
local aim = core.enum("app.PlayerCommand.TYPE", "AIM")
local focus = core.enum("app.PlayerCommand.TYPE", "ATTACK_SP_B")
local switch = core.enum("app.PlayerCommand.TYPE", "ATTACK_01")
local held = core.enum("app.PlayerCommand.TYPE", "KEEP_ATTACK_01")
local states = sdk.find_type_definition("ace.GUIDef"):get_field("UI_SELECTITEM_COMMON_STATE")

-- cHunterWpGunHandling.checkEnWpOnCommand (0x8161b0)
function mode.drawing(p)
    if p.hunter:call(core.API.table_flag, mantle) then
        return false
    end

    local result = p.hunter:call(core.API.hunter_context):call(API.result)
    if result:call(API.normal, focus) or core.cfg.aim_mode_switch == 1 and result:call(API.normal, aim) then
        return false
    end

    return result:call(API.normal, switch) or result:call(API.keep, held)
end

-- cPlayerCommandNoRegister reads AIM from Normal. The manual switch checks Cancel.
local function mask(p, work)
    if not core.same(work:call(API.owner), p.hunter) then
        return
    end

    local result = work:call(API.commands)
    if result:call(API.normal, aim) then
        local cancel = result:get_field("_CommandResultCancel")
        if cancel:call(API.check, switch) then
            thread.get_hook_storage().mode_switch = cancel
            cancel:call(API.set, switch, false)
        end
    end
end

local function restore(retval)
    local cancel = thread.get_hook_storage().mode_switch
    if cancel then
        core.guard("bowgun mode restore", cancel.call, cancel, API.set, switch, true)
    end

    return retval
end

-- GUI020007.updateEnergyDisp (0x5e6d1c, 0x5e6f56)
local function hide_key(p, gui)
    if core.same(gui:call(API.hunter), p.hunter) and p.hunter:call(core.API.hunter_context):call(API.aiming) then
        local key = gui:call(API.key)
        if key then
            key:call(API.state, states:get_data(nil):get_element(9))
        end
    end
end

function mode.install(wp, owners, first)
    local name = wp.type == heavy and "app.Wp12Sub_Pack_Export" or "app.Wp13Sub_Pack_Export"
    local entry = wp.type == heavy and API.heavy or API.light
    sdk.hook(sdk.find_type_definition(name):get_method(entry), function(args)
        local p = core.cfg.aim_mode_switch == 1 and wp.player()
        if p then
            core.guard("bowgun mode command", mask, p, sdk.to_managed_object(args[3]))
        end
    end, restore)

    if not first then
        return
    end

    sdk.hook(sdk.find_type_definition("app.GUI020007"):get_method(API.energy), function(args)
        local p = core.cfg.aim_mode_switch == 1 and core.player
        local owner = p and owners[p.weapon]
        if owner and owner.player() then
            thread.get_hook_storage().energy_hud = args[2]
        end
    end, function(retval)

        local gui = thread.get_hook_storage().energy_hud
        if gui then
            core.guard("bowgun mode icon", hide_key, core.player, sdk.to_managed_object(gui))
        end

        return retval
    end)
end

return mode
