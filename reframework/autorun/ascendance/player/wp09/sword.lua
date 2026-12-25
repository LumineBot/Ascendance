local core = require("ascendance.core")
local kit = require("ascendance.kit")
local fx = require("ascendance.fx")
local driver = require("ascendance.player.wp09.driver")
local motions = require("ascendance.motions")
local sword = {}

local API = core.api {
    enhance = { "app.cHunterWp09Handling", "enhanceSword()" },
    prolong = { "app.cHunterSkill", "getSkillPowerProlongeTimeRate(app.WeaponDef.TYPE)" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    trigger = { "soundlib.SoundContainer", "trigger(System.UInt32, via.GameObject, via.GameObject, System.UInt32, "
        .. "System.Boolean, System.UInt32, via.simplewwise.CallbackType, System.Action`1<soundlib.SoundManager.RequestInfo>, "
        .. "System.Action`1<soundlib.SoundManager.RequestInfo>, System.Action`1<soundlib.SoundManager.RequestInfo>, "
        .. "System.Action`1<soundlib.SoundManager.RequestInfo>)" },
}

local hold_shield = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP09_KEEP_SHIELD_ENHANCED")
local sword_hit = core.enum("app.Wp09Def.SHELL_CREATE_MODE", "SWORD_ENHANCED")
local no_shell = core.enum("app.Wp09Def.SHELL_CREATE_MODE", "NONE")
local reload = kit.set("cSwordEnergyCharge", "cSwordEnergyChargeFail")
local release = kit.set("cBoostSwordEnergySlash", "cBoostSwordEnergySlashNoCharge")
local automatic = kit.set("cIdle", "cMove", "cAimIdle", "cAimWalk", "cGuard", "cGuardWalk")
local beam = "ADD_BOOST_SWORD_ENHANCE_BEAM"
local vibration

-- SoundWp09SfxBehavior.update (0xceb4b2).
local function phial_sound(wp, p, count)
    local id = wp.data.param.BinSounds[count]
    local weapon = id and p.hunter:call(wp.api.weapon)
    local object = weapon and weapon:call(wp.api.object)
    local container = object and object:call(API.component, sdk.typeof("soundlib.SoundContainer"))
    if container then
        container:call(API.trigger, id, object, nil, 0xFFFFFFFF, false, 0, 1, nil, nil, nil, nil)
    end
end

local function level(wp, p, vibrate)
    driver.effect(wp, p, "ADD_BOOST_SWORD_ENHANCE_LV_UP", true)

    if vibrate then
        if not vibration then
            vibration = ValueType.new(sdk.find_type_definition("System.Guid"))
            vibration:write_dword(0, 0x1e63251f)
            vibration:write_dword(4, 0x45ec4e62)
            vibration:write_dword(8, 0x288daf80)
            vibration:write_dword(12, 0xf206e956)
        end

        core.vibrate(vibration)
    end
end

local function stop(wp, p)
    driver.stop(wp, p, beam, wp.beam)
    wp.beam = nil
end

local function glow(wp, p, bins)
    wp.beam = wp.beam or driver.effect(wp, p, beam)
    if wp.beam then
        fx.set_value(wp.beam, "BinRate", bins == 5 and 1.0 or bins >= 3 and 0.5 or 0.0)
    end
end

function sword.enter(wp, p, s)
    if s.name == "cBoostSwordEnergySlashCharge" then
        p.handling:call(wp.api.change, wp.sword)
        s.enhanced = p.handling:call(wp.api.shield)
        s.bins, s.add = 0, 0
    elseif s.name == "cBoostSwordEnergySlash" then
        s.enhanced = p.handling:call(wp.api.shield)
        s.bins = s.enhanced and s.options.bins or 0
    end
end

local reserve

-- doUpdateReserve (0x6a6ad2c) advances both enhancement timers and pauses automatic energy gain.
function sword.select(wp, p)
    local active = wp.enhancement
    if not active and not reserve then
        return
    end

    local owner, hunter = p.handling:get_address(), p.hunter:get_address()
    if active and active.owner == owner and active.hunter == hunter then
        return
    end

    local saved = reserve
    wp.enhancement = nil

    if saved and saved.owner == owner and saved.hunter == hunter then
        local native = p.handling:get_field("_SwordEnhancedTimer")
        saved.time = saved.time - (saved.native - native)
        if native > 0 and native <= saved.native and saved.time > 0 then
            saved.native = native
            wp.enhancement = saved
        end

        reserve = nil
    end

    if active and active.hunter == hunter then
        reserve = active
    elseif reserve and reserve.hunter ~= hunter then
        reserve = nil
    end
end

-- doBaseActionEnter (base 0x8d55000) caches overcharged phials before enhanceSword spends them.
local function enhance(wp, p, s)
    p.handling:call(API.enhance)

    if s.bins > 0 then
        local param = wp.data.param
        local native = p.handling:get_field("_SwordEnhancedTimer")
        local auto = wp.enhancement and wp.enhancement.auto or 0

        wp.enhancement = {
            owner = p.handling:get_address(),
            hunter = p.hunter:get_address(),
            time = native,
            native = native,
            auto = math.min(auto + param.SwordEnhance_AutoGainGaugeTime[s.bins + 1], param.SwordEnhance_AutoGainGaugeTimeMax),
        }

        p.handling:call(wp.api.consume, 2 * s.bins)
        s.shell_mode = math.min(2, s.bins)
    end
end

local function charge(wp, p, s)
    p.hunter:call(wp.api.flag, hold_shield)

    if s.enhanced and kit.phase_now(wp.tracks(p), p.frame) == "PHASE_2" then
        local available = p.handling:get_field("_SwordBinNum"):get_field("_Value") * 0.5
        if wp.fired(p, s, "ActionTrg1") and available > 0 then
            level(wp, p, false)
        end

        s.add = s.add + p.seconds
        if s.add >= s.move.BinAddTime then
            s.add = 0

            if available > s.bins then
                local bins = math.min(s.bins + 1, math.floor(available))
                if bins ~= s.bins then
                    s.bins = bins
                    phial_sound(wp, p, bins)
                end

                level(wp, p, true)
            end
        end

        glow(wp, p, s.bins)
    end

    if s.loop then
        s.loop = s.loop + p.seconds
    elseif motions.over(p) then
        s.loop = 0
        wp.play(p, s, 71)
    end
end

local function slash(wp, p, s)
    if s.enhanced then
        if s.fresh then
            enhance(wp, p, s)
        end

        p.hunter:call(wp.api.flag, hold_shield)
        local _, _, flags = wp.tracks(p)
        if kit.in_window(flags, "ActionFlag1", p.frame) then
            glow(wp, p, s.bins)
        else
            stop(wp, p)
        end
    end

    if wp.fired(p, s, "ActionTrg1") then
        -- cBoostSwordEnergySlash.doUpdate (0xc58faa2). Missed phials carry over to the second hit.
        if s.shell_mode then
            s.shell_mode = math.min(3, s.bins)
        elseif s.bins >= 3 then
            s.shell_mode = s.bins - 2
        end

        if s.enhanced or p.handling:get_field("_SwordEnhancedTimer") > 0 then
            p.handling:set_field("_ShellCreateMode", sword_hit)
        end
    elseif s.fresh and s.shell_mode then
        p.handling:set_field("_ShellCreateMode", sword_hit)
    end
end

function sword.step(wp, p, s)
    if s.name == "cBoostSwordEnergySlashCharge" then
        charge(wp, p, s)
    elseif s.name == "cBoostSwordEnergySlash" then
        slash(wp, p, s)
    elseif s.fresh and s.name == "cBoostAction" and s.class == "cSwordSlash2" and reload[s.from.class] then
        -- Base cSwordSlash2.doEnter (0x5243457) sets this from shield charge alone after a reload.
        if not wp.enhancement and p.handling:get_field("_SwordEnhancedTimer") <= 0
            and p.handling:get_field("_ShellCreateMode") == sword_hit then
            p.handling:set_field("_ShellCreateMode", no_shell)
        end
    elseif reload[s.class] then
        s.branch = wp.fired(p, s, "ActionBTableTrg")
    end
end

local can_charge = kit.set("cSwordSlash1", "cSwordSlash2", "cSwordDashSlash", "cSwordRoundSlash",
    "cSwordShieldAttack", "cSwordEnhanceShiled", "cSwordEnergySlash", "cSwordMoveSlash", "cSwordDodgeToMove",
    "cSwordDodgeTurn180ToMove", "cSwordJumpSlashLand", "cSlidingToRun", "cSlidingStop", "cSwordAimSlash",
    "cAxeAimSlash", "cAxeSuperDischargeEnd", "cBoostSwordEnergySlash", "cBoostSwordEnergySlashNoCharge")

-- cWp09ChargeSlash in the common table, by the matching base game action IDs.
local common_charge = kit.set(0, 8, 14, 15, 16, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32,
    35, 36, 37, 38, 40, 45, 46, 47, 48, 61, 62, 63, 64, 136, 137, 142, 143, 144, 145, 146, 147, 151,
    152, 153, 154, 157, 159, 163, 165, 167)

local function held(s)
    return can_charge[s.name or s.class] or not s.name and s.category == 1 and common_charge[s.index]
end

-- Both timers use Power Prolonger. The energy gain uses elapsed seconds (0xaab3ae..0xaab432).
local function update_gauge(wp, p, gauge)
    local native = p.handling:get_field("_SwordEnhancedTimer")
    local elapsed = math.max(0, gauge.native - native)
    gauge.native = native
    gauge.time = gauge.time - elapsed

    if native <= 0 or gauge.time <= 0 then
        wp.enhancement = nil
    elseif gauge.auto > 0 and p.seconds > 0 then
        -- BATTLE_RIDING pauses sword enhancement but recharge continues (0xaab364, 0xaab3ed).
        local prolong = p.hunter:call(core.API.skill):call(API.prolong, wp.type)
        gauge.auto = gauge.auto - p.seconds / prolong

        if p.handling:get_field("_SwordEnergyState") < 2 then
            p.handling:call(wp.api.add, wp.data.param.SwordEnhance_AutoGainGaugeValue * p.seconds)
        end
    end
end

function sword.update(wp, p, s)
    if wp.enhancement then
        update_gauge(wp, p, wp.enhancement)
    end

    if p.drawn and p.handling:get_field("_Mode") == wp.sword and core.keep(p, "KEEP_ATTACK_01") and held(s) then
        local _, cancel = wp.tracks(p)
        if wp.parts.open(p, cancel, "SWORD_01_COMBO") then
            s.wait = (s.wait or 0) + p.seconds
            return
        end
    end

    s.wait = nil
end

local function release_charge(wp, p, s)
    if core.keep(p, "KEEP_ATTACK_00") and not (s.loop and s.loop >= s.move.LoopTime) then
        return
    end

    local phase = kit.phase_now(wp.tracks(p), p.frame)
    if s.loop or phase == "PHASE_2" then
        return wp.begin(p, "cBoostSwordEnergySlash", { bins = s.bins })
    elseif phase == "PHASE_1" then
        return wp.begin(p, "cBoostSwordEnergySlashNoCharge")
    elseif phase == "PHASE_3" then
        return wp.ask(p, "cSwordSlash2")
    end
end

local function reload_commands(wp, p, s)
    if wp.input(p, "ATTACK_SP_00_01", "SWORD_SHIELD_ATTACK") or wp.input(p, "ATTACK_00_01", "SWORD_SHIELD_ATTACK") then
        return wp.ask(p, "cSwordShieldAttack")
    end

    if s.branch and core.keep(p, "KEEP_ATTACK_00") and not core.keep(p, "KEEP_ATTACK_01") then
        return wp.charge(p)
    end

    if kit.phase_now(wp.tracks(p), p.frame) == "PHASE_2" then
        if wp.input(p, "ATTACK_00", "SWORD_00_COMBO") then
            return wp.ask(p, "cSwordSlash1")
        end
    elseif wp.input(p, "ATTACK_00_DELAY", "SWORD_ENERGY_SLASH") then
        return wp.charge(p)
    end

    if wp.input(p, "ATTACK_SP_00", "MODE_CHANGE") then
        return wp.ask(p, "cChangeSwordToAxeAttack")
    end
end

function sword.commands(wp, p, s)
    if s.name == "cBoostSwordEnergySlashCharge" then
        return release_charge(wp, p, s)
    elseif reload[s.class] then
        return reload_commands(wp, p, s)
    elseif s.class == "cSwordEnergySlashCharge" and wp.parts.boost_row() and kit.phase_now(wp.tracks(p), p.frame) ~= "PHASE_2" then
        return wp.charge(p)
    end

    if s.wait and s.wait >= wp.data.param.ButtonKeepTime_ToCharge and not core.command(p, "ATTACK_00_01")
        and not core.command(p, "ATTACK_SP_01") then
        return wp.ask(p, "cSwordDoubleSlashCharge")
    end
end

function sword.redirect(wp, p, s, target, category)
    if s.name == "cBoostSwordEnergySlashCharge" then
        return category == 2 or automatic[target]
    elseif release[s.name] and (target == "cSwordSlash2" or target == "cSwordRoundSlash") then
        return wp.ask(p, "cSwordSlash1")
    elseif target == "cSwordEnergySlashCharge" and wp.parts.boost_row() then
        return wp.charge(p)
    elseif reload[s.class] and target == "cSwordSlash2" then
        if kit.phase_now(wp.tracks(p), p.frame) == "PHASE_2" then
            return wp.ask(p, "cSwordSlash1")
        end

        return wp.charge(p)
    end
end

function sword.exit(wp, p, s, next)
    if s.name == "cBoostSwordEnergySlash" or s.name == "cBoostSwordEnergySlashCharge" and next.name ~= "cBoostSwordEnergySlash" then
        stop(wp, p)
    end
end

function sword.reset(wp, p)
    stop(wp, p)

    if p and core.cfg.enabled then
        reserve = wp.enhancement or reserve
    else
        reserve = nil
    end

    wp.enhancement = nil
end

return sword
