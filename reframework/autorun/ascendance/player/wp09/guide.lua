local boost = require("ascendance.player.common.boost")
local kit = require("ascendance.kit")
local weapon = require("ascendance.player.wpcommon.weapon")
local ids = require("ascendance.data.wp09").guide.ids

local fixed = {
    cAxeLeftSlash = ids.WP09_EXP_AXE_LEFT_RIGHT_SLASH_LEFT,
    cAxeRightSlash = ids.WP09_EXP_AXE_LEFT_RIGHT_SLASH_RIGHT,
    cSwordMoveSlash = ids.WP09_EXP_SWORD_MOVE_SLASH,
    cAxeAttributeSlash1Front = ids.WP09_EXP_AXE_ATTRIBUTE_SLASH_1_FRONT,
}

local boosted = {
    cGuard = ids.WP09_EXP_BOOST_GUARD,
    cGuardWalk = ids.WP09_EXP_BOOST_GUARD,
    cAxeAttributeSlash1 = ids.WP09_EXP_BOOST_AXE_ATTRIBUTE_SLASH_1,
    cAxeAttributeSlash1Front = ids.WP09_EXP_BOOST_AXE_ATTRIBUTE_SLASH_1_FRONT,
    cAxeAttributeSlash2 = ids.WP09_EXP_BOOST_AXE_ATTRIBUTE_SLASH_2,
    cAxeDischargeStart = ids.WP09_EXP_BOOST_AXE_DISCHARGE_START,
    cAxeDischargeStart_2 = ids.WP09_EXP_BOOST_AXE_GUARD_TO_DISCHARGE_START,
}

-- cHunterWp09Handling.doUpdateActionGuide (0xbafdf0).
return function(wp, p, s)
    local shield = p.handling:call(wp.api.shield)

    if s.name == "cBoostAction" then
        local charging = kit.phase_now(wp.tracks(p), p.frame) == "PHASE_2"

        if s.axe then
            local call = charging and ids.WP09_EXP_AXE_BOOST_ACTION
                or shield and ids.WP09_EXP_AXE_BOOST_ACTION_LATTER_ENHANCEMENT
                or ids.WP09_EXP_AXE_BOOST_ACTION_LATTER
            return s.move.ActionGuideID, call
        end

        return s.move.ActionGuideID, charging and ids.WP09_EXP_SWORD_BOOST_ACTION_LATTER or nil
    elseif s.name == "cBoostAxeActionGuardSuccess" then
        return s.move.ActionGuideID, shield and ids.WP09_EXP_BOOST_AXE_ACTION_GUARD_SUCCESS_ENHANCEMENT or nil
    elseif s.name == "cAxeSuperDischargeQuickReload" then
        return s.move.ActionGuideID, boost.active and ids.WP09_EXP_BOOST_AXE_SUPER_DISCHARGE_SLASH_CHARGE or nil
    elseif s.name then
        return
    end

    local call = boost.active and boosted[s.class] or nil

    if boost.active and s.class == "cAxeDischargeSlash" then
        call = shield and ids.WP09_EXP_BOOST_AXE_DISCHARGE_SLASH_ENHANCEMENT or ids.WP09_EXP_BOOST_AXE_DISCHARGE_SLASH
    elseif wp.guard.tech[s.class] and wp.guard.alternate() then
        call = shield and ids.WP09_EXP_GUARD_REACTION_TECH_ENHANCEMENT_OPTION2 or ids.WP09_EXP_GUARD_REACTION_TECH_OPTION2
    end

    if fixed[s.class] then
        return fixed[s.class], call
    end

    return weapon.program(p, call)
end
