local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local weapon = require("ascendance.player.wpcommon.weapon")
local data = require("ascendance.data.wp08")
local guide = {}

local API = core.api {
    stand = { "app.CharacterBase", "get_StandState()" },
}

local fly = core.enum("app.CharacterDef.STAND_STATE", "FLY")
local heavy = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "WP08_DEMPSEY_EX_SLASH")
local ids = data.guide.ids
local draw = kit.set("cWpSpOn", "cWpMoveSpOn", "cWpStepSpOn")

local triggered = {
    cAxeBoostSwitchFollowAttack = ids.WP08_EXP_AXE_BOOST_SWITCH_FOLLOW_ATTACK_TRIGGER,
    cSwordBoostSwitchFollowAttack = ids.WP08_EXP_SWORD_BOOST_SWITCH_FOLLOW_ATTACK_TRIGGER,
    cBoostDischargeFollowFinish = ids.WP08_EXP_BOOST_DISCHARGE_FOLLOW_FINISH_TRIGGER,
}

-- cHunterWp08Handling.doUpdateActionGuide (0xcf25b0)
local function program(wp, p, s)
    if s.name then
        if s.from_trigger then
            return triggered[s.name]
        end

        if not s.axe then
            if s.name == "cBoostAction" then
                return ids.WP08_EXP_SWORD_BOOST_ACTION
            elseif s.name == "cBoostAction0Attack" then
                return ids.WP08_EXP_SWORD_BOOST_ACTION_0_ATTACK
            end
        end

        return
    end

    if s.swing and boost.active then
        return p.hunter:call(core.API.table_flag, heavy) and ids.WP08_EXP_BOOST_AXE_DEMPSEY_REINFORCEMENT
            or ids.WP08_EXP_BOOST_AXE_DEMPSEY
    elseif s.class == "cReload" or s.class == "cSwordCounterSlashSuccess" then
        local motion = wp.tracks(p)
        local phase = kit.key_at(motion and motion.motion_phase, p.frame)

        if s.class == "cReload" then
            return phase == "PHASE_1" and ids.WP08_EXP_AXE_RELOAD_FINISH or nil
        elseif phase == "PHASE_2" then
            return boost.active and ids.WP08_EXP_BOOST_SWORD_COUNTER_SLASH_SUCCESS_PROGRESS
                or ids.WP08_EXP_SWORD_COUNTER_SLASH_SUCCESS_PROGRESS
        elseif boost.active then
            return ids.WP08_EXP_BOOST_SWORD_COUNTER_SLASH_SUCCESS
        end
    elseif s.class == "cSwordCounterSlash" and boost.active then
        return ids.WP08_EXP_SWORD_BOOST_COUNTER_SLASH
    elseif s.stab and not s.dash and boost.active then
        return ids.WP08_EXP_SWORD_BOOST_DISCHARGE_STAB
    elseif s.class == "cSwordDischargeConstFinish" and p.hunter:call(API.stand) == fly then
        return ids.WP08_EXP_SWORD_DISCHARGE_CONST_FINISH_FLY
    end
end

function guide.id(wp, p, s, base)
    if draw[s.class] then
        return ids.WP08_EXP_SP_ON
    end

    local id = program(wp, p, s)

    if s.name then
        return s.move.ActionGuideID, id
    elseif base then
        return base, id
    end

    return weapon.program(p, id)
end

return guide
