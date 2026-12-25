local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local weapon = require("ascendance.player.wpcommon.weapon")
local ids = require("ascendance.data.wp12").guide.ids
local guide = {}

local API = core.api {
    action = { "app.HunterCharacter", "get_CurrentActionInfo()" },
    id = { "app.HunterCharacter.cCurActionInfo", "get_ActionGuideID()" },
    sub = { "app.HunterCharacter", "get_CurrentSubActionInfo()" },
    guide = { "app.HunterCharacter.cCurSubActionInfo", "get_ActionGuideID()" },
}

local waiting = core.enum("app.ActionGuideID.WP12_Fixed", "WP12_WAIT_NORMAL")
local aiming = core.enum("app.ActionGuideID.WP12_Fixed", "WP12_AIM")
local reaction = kit.set("cGuardReaction_Small", "cGuardReaction_Middle", "cGuardReaction_Large")
local reload = core.enum("app.ActionGuideID.WP12_Fixed", "WP12_RELOAD")
local wait_options = { ids.WP12_WAIT_NORMAL_OPTION1, ids.WP12_WAIT_NORMAL_OPTION2, ids.WP12_WAIT_NORMAL_OPTION3 }
local aim_options = { ids.WP12_AIM_OPTION1, ids.WP12_AIM_OPTION2, ids.WP12_AIM_OPTION3 }

-- cHunterWp12Handling.doUpdateActionGuide (0xa4d6c0)
function guide.action(wp, p, s)
    if s.name then
        return
    end

    local class = s.class
    if reaction[class] then
        return ids.WP12_EXP_GUARD_REACTION
    elseif class == "cReloadHigh" or class == "cReloadMiddle" or wp.sub_reload then
        return reload
    elseif class == "cGuard" and boost.active then
        return weapon.program(p, ids.WP12_EXP_BOOST_GUARD)
    elseif class == "cWeakPointSnipeShot" and boost.active then
        return weapon.program(p, ids.WP12_EXP_BOOST_POINT_SNIPE_BULLET_DISPLAY)
    elseif class == "cMortarAimIdle" or class == "cMortarToAim" then
        if core.cfg.cluster_bomb == 1 then
            return weapon.program(p, ids.WP12_EXP_CLUSTERBOMB_OPTION2)
        end

        return
    end

    local action = p.hunter:call(API.action)
    local id = action and action:call(API.id)
    local options = id == waiting and wait_options or id == aiming and aim_options
    if not options or p.handling:call(wp.api.energy) then
        return
    end

    local sub = p.hunter:call(API.sub)
    if not sub or sub:call(API.guide) == -1 then
        return id, options[1 + (core.cfg.hb_reload or 0)]
    end
end

return guide
