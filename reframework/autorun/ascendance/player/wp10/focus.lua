local core = require("ascendance.core")
local kit = require("ascendance.kit")
local charge = require("ascendance.player.wp10.charge")
local boost = require("ascendance.player.common.boost")
local param = require("ascendance.data.wp10").param
local focus = {}

local API = core.api {
    stand = { "app.CharacterBase", "get_StandState()" },
    stamina = { "app.HunterCharacter", "get_HunterStamina()" },
    enough = { "app.cHunterStamina", "checkStaminaEnough(app.HunterStaminaUseTrigger.TYPE_Fixed)" },
    keep = { "app.cHunterWp10Handling", "updateCharge(System.Int32)" },
}

local dodge = core.enum("app.HunterStaminaUseTrigger.TYPE_Fixed", "BASIC_DODGE")
local air = core.enum("app.CharacterDef.STAND_STATE", "FLY")
local riding = core.enum("app.HunterDef.CONTINUE_FLAG", "BATTLE_RIDE_CONST")
local below = "attack aim walk"

-- cAimAttackAir.doEnter (0xda99910) and updateEnemyStepCount (0xf81310).
function focus.update(wp, p, state)
    if state.category == 2 and state.index >= 23 and state.index <= 26 then
        if state.index == 25 and state.fresh then
            wp.air_aims = (wp.air_aims or 0) + 1
        end

        p.handling:call(API.keep, 0)

        if (state.index == 23 or state.index == 25) and p.handling:get_field("IsAimAttackHitted") then
            state.aim_hit = true
            boost.motion_rate = 0
        end
    end

    if wp.air_aims and (p.hunter:call(API.stand) ~= air or p.hunter:call(core.API.continue_flag, riding)) then
        wp.air_aims = nil
    end

    wp.aim_locked = (wp.air_aims or 0) >= param.AirAimAttackMaxCount
end

local function air_dodge(wp, p, take, priorities)
    if take("DODGE", "AIR_DODGE") and p.hunter:call(API.stamina):call(API.enough, dodge) then
        return wp.parts.ask_for(p, "cAirDodge", priorities or below)
    end
end

local function charge_input(wp, p, state, cancel, aerial, take)
    if not wp.red(p) then
        charge.unbuffer(state)
        return
    end

    local direct = take("ATTACK_00_01", "FINAL_ATTACK")
    local open = wp.parts.open(p, cancel, "CHARGE")
    local duration = aerial and param.AirChargePressTime or param.ChargePressTime

    if direct or charge.released(p, state, open, duration) then
        local attack = aerial and "cBatonJDiveAttack" or wp.triple(p) and "cHoldAttackSuper" or "cHoldAttack"
        return wp.parts.ask_for(p, attack, below)
    end
end

function focus.commands(wp, p, state, index, cancel, mark_input)
    local advancing = state.class == "cWpFlyOn" or index == 47 or index == 48
    if not advancing and (not index or index < 23 or index > 26 or state.aim_hit) then
        return
    end

    local parts = wp.parts

    local function take(key, flag)
        return parts.taken(p, key, parts.pre_open(p, cancel, flag), parts.open(p, cancel, flag))
    end

    if advancing then
        if air_dodge(wp, p, take, "aim walk") then
            state.air_dodge = kit.frame
        end

        return
    end

    local aerial = index == 25 or index == 26
    if not aerial and air_dodge(wp, p, take) or charge_input(wp, p, state, cancel, aerial, take) then
        return true
    end

    local strong = wp.triple(p)

    if aerial then
        if air_dodge(wp, p, take) then
            return true
        elseif take("ATTACK_00", "AIR_ATTACK") then
            return parts.ask_for(p, strong and "cBatonJMoveSlashSuper" or "cBatonJMoveSlash", below)
        elseif charge.once(wp, p, state, cancel, true) then
            return parts.ask_for(p, strong and "cBatonJSlashSuper" or "cBatonJSlash", below)
        elseif parts.open(p, cancel, "AIR_ATTACK") and core.command(p, "KEEP_ATTACK_SP_SP_B") then
            return parts.ask_for(p, "cGunShotAir", below)
        end

        return mark_input(wp, p, state, cancel, true)
    elseif take("ATTACK_SP_02", "JUMP") and p.hunter:call(API.stamina):call(API.enough, dodge) then
        return parts.ask_for(p, kit.aiming(p) and "cSelfJump" or "cSelfJumpNoCombo", below)
    elseif not core.keep(p, "KEEP_ATTACK_SP") then
        if take("ATTACK_00", "ATTACK_00_COMBO") then
            local class = strong and "cBatonVSlashSuper" or "cBatonVSlash"

            if kit.steering(p) then
                class = strong and "cBatonMoveAttack2_2" or "cBatonMoveAttack2"
            end

            return parts.ask_for(p, class, below)
        elseif charge.once(wp, p, state, cancel) then
            return parts.ask_for(p, strong and "cBatonSSlashSuper" or "cBatonSSlash", below)
        end
    end
end

return focus
