local core = require("ascendance.core")
local kit = require("ascendance.kit")
local shield = require("ascendance.player.wpcommon.shield")
local guard = {}

guard.tech = kit.set("cGuardReaction_Tech", "cGuardReaction_TechMiddle")
local reaction = kit.set("cGuardReaction_Small", "cGuardReaction_Middle", "cGuardReaction_Large")

function guard.alternate()
    return core.cfg.cb_ctrl == 1
end

function guard.enter(wp, p, s, old)
    shield.enter(wp, p, s)

    if old and (s.class == "cGuard" or s.class == "cGuardWalk") then
        if old.class == "cSwordShieldAttack" then
            s.shield_window = wp.data.param.GuardShieldEnhanceTime
        elseif guard.tech[old.class] then
            s.counter_window = wp.data.param.GuardShieldEnhanceTime
        else
            s.shield_window, s.counter_window = old.shield_window, old.counter_window
        end
    end
end

function guard.update(wp, p, s)
    shield.update(wp, p, s)

    if guard.tech[s.class] then
        local _, _, flags = wp.tracks(p)
        local charging = kit.in_window(flags, "ActionFlag1", p.frame) and core.keep(p, "KEEP_ATTACK_00")
            and not core.keep(p, "KEEP_ATTACK_01") and core.keep(p, "KEEP_ATTACK_SP") ~= guard.alternate()
        s.charging = charging and (s.charging or 0) + p.seconds or 0
    end

    if s.shield_window then
        s.shield_window = s.shield_window - p.seconds
    end

    if s.counter_window then
        s.counter_window = s.counter_window - p.seconds
    end
end

local function held(wp, p, s)
    if not core.keep(p, "KEEP_ATTACK_00") or not core.keep(p, "KEEP_ATTACK_SP") then
        return
    end

    if s.shield_window and s.shield_window > 0 and core.keep(p, "KEEP_ATTACK_01") then
        return wp.ask(p, "cSwordEnhanceShiled")
    end

    if s.counter_window and s.counter_window > 0 then
        if guard.alternate() then
            return wp.ask(p, "cAxeEnhanceAttack")
        end

        return wp.charge(p)
    end
end

local function perfect(wp, p, s)
    if wp.input(p, "ATTACK_SP_00_01", "AXE_DISCHARGE_START") then
        return wp.ask(p, p.handling:call(wp.api.shield) and "cAxeDischargeStart_2" or "cAxeDischargeStart")
    end

    if core.command(p, "ATTACK_00_01") then
        return
    elseif wp.input(p, "AIM_SP_B", "AIM_SLASH_START") then
        return wp.ask(p, "cSwordAimSlash")
    elseif core.command(p, "ATTACK_SP_01") then
        return
    end

    local alternate = guard.alternate()

    if s.charging and s.charging >= wp.data.param.Attack_SP_KeyLag
        or wp.input(p, alternate and "ATTACK_00" or "ATTACK_SP_00", "SWORD_ENERGY_SLASH") then
        return wp.charge(p)
    end

    if alternate and wp.input(p, "ATTACK_SP_00", "MODE_CHANGE") then
        return wp.ask(p, "cAxeEnhanceAttack")
    end
end

local after_dodge = "aim walk"
local sub = core.enum("app.AppActionDef.LAYER", "SUB")
local disabled = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "DISABLE_GUARD_START")
local aim_sub = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "WP_AIM_SUB_ACTION")
local slinger = { "slinger" }

local function sword_after_item(wp, p, s)
    if wp.input(p, "ATTACK_00", "SWORD_00_COMBO") then
        return "cSwordSlash1"
    elseif (wp.input(p, "ATTACK_01", "SWORD_01_COMBO") or s.wait and s.wait >= wp.data.param.ButtonKeepTime_ToCharge)
        and not core.command(p, "ATTACK_00_01") and not core.command(p, "ATTACK_SP_01") then
        return "cSwordDoubleSlashCharge"
    elseif wp.input(p, "ATTACK_00_01", "SWORD_SHIELD_ATTACK") then
        return "cSwordDashSlash"
    elseif wp.input(p, "ATTACK_SP_01", "SWORD_ENERGY_CHARGE") then
        return p.handling:get_field("_SwordEnergyState") ~= 0 and "cSwordEnergyCharge" or "cSwordEnergyChargeFail"
    elseif wp.input(p, "AIM_SP_B", "AIM_SLASH_START") then
        return "cSwordAimSlash"
    end

    local _, cancel = wp.tracks(p)

    if not p.hunter:call(core.API.table_flag, disabled) and core.keep(p, "KEEP_ATTACK_SP")
        and wp.parts.open(p, cancel, "Guard") then
        return "cGuard"
    end
end

local function axe_after_item(wp, p)
    if wp.input(p, "ATTACK_00_01", "AXE_DISCHARGE_START") then
        return "cAxeDischargeStart"
    elseif wp.input(p, "ATTACK_01", "AXE_01_COMBO") then
        return core.command(p, "ATTACK_01_LSTICK") and "cAxeAttributeSlash1Front" or "cAxeAttributeSlash1"
    elseif wp.input(p, "ATTACK_SP", "MODE_CHANGE") then
        return "cChangeAxeToSwordAttack"
    end

    local slash = wp.input(p, "ATTACK_00", "AXE_00_COMBO")
    if slash and core.command(p, "ATTACK_00_LSTICK") then
        return "cAxeDSlash"
    elseif wp.input(p, "AIM_SP_B", "AIM_SLASH_START") then
        return "cAxeAimSlash"
    elseif slash then
        return "cAxeUSlash"
    end
end

-- cUseItemToishi<63cc>, after the two dodge rows.
function guard.sharpen(wp, p, s)
    local sword = p.handling:get_field("_Mode") == wp.sword
    local target

    if sword and wp.input(p, "ATTACK_SP_00", "MODE_CHANGE") then
        target = "cChangeSwordToAxeAttack"
    elseif wp.boost_action(p, nil, after_dodge) then
        return
    elseif sword then
        target = sword_after_item(wp, p, s)
    else
        target = axe_after_item(wp, p)
    end

    if not target and p.hunter:call(core.API.table_flag, aim_sub) then
        target = sword and "cAimIdle" or "cAxeAimIdle"
    end

    if target and wp.parts.ask_for(p, target, after_dodge) then
        if target == "cGuard" then
            local id = wp.data.actions.sub_cGuardStart
            p.hunter:call(core.API.request, sub, core.action_id(id[1], id[2]), false)
        end
    else
        wp.parts.late_rows(p, slinger, false, after_dodge)
    end
end

function guard.commands(wp, p, s)
    if s.class == "cGuard" then
        if held(wp, p, s) then
            return true
        end
    elseif guard.tech[s.class] then
        return perfect(wp, p, s)
    elseif reaction[s.class] and not core.command(p, "ATTACK_00_01") then
        if wp.input(p, "AIM_SP_B", "AIM_SLASH_START") then
            return wp.ask(p, "cSwordAimSlash")
        elseif not core.command(p, "ATTACK_SP_01") and wp.input(p, "ATTACK_SP_00", "MODE_CHANGE") then
            return wp.ask(p, guard.alternate() and "cChangeSwordToAxeAttack" or "cSwordSlash2")
        end
    end

    return shield.command(wp, p, s)
end

function guard.redirect(wp, p, s, target)
    if s.class == "cUseItemToishi" and target == "cAxeMove" then
        return wp.asked and wp.asked.frame == kit.frame
    end

    if guard.alternate() then
        if guard.tech[s.class] and target == "cAxeEnhanceAttack" then
            return wp.charge(p)
        elseif reaction[s.class] and target == "cChangeSwordToAxeAttack" then
            return wp.ask(p, "cSwordSlash2")
        end
    end
end

function guard.reset(wp, p)
    shield.reset(wp, p)
end

return guard
