local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local motions = require("ascendance.motions")
local weapon = require("ascendance.player.wpcommon.weapon")
local data = require("ascendance.data.wp04")

local bang = {}
local ids = data.guide.ids

local API = core.api {
    hit = { "app.cHunterWp04Handling", "get_IsBounceAttackHit()" },
}

local strikes = { cBounceAttack1 = 1, cBounceAttack2 = 2, cBounceAttack3 = 3, cBounceAttack4 = 4 }
local recoils = { cBounce1 = 1, cBounce2 = 2, cBounce3 = 3, cBounce4 = 4 }
local follow = { "cBounceAttack2", "cBounceAttack3", "cBounceAttack4", "cBounceFinish" }
local link_end = { [90] = 30, [91] = 35, [92] = 30, [93] = 30 }

local guide = {
    ids.WP04_EXP_BOOST_BOUNCE_ATTACK_ONE,
    ids.WP04_EXP_BOOST_BOUNCE_ATTACK_TWO,
    ids.WP04_EXP_BOOST_BOUNCE_ATTACK_THREE,
    ids.WP04_EXP_BOOST_BOUNCE_ATTACK_FOUR,
}

local hit_guide = {
    ids.WP04_EXP_BOUNCE_ATTACK_ONE_HIT,
    ids.WP04_EXP_BOUNCE_ATTACK_TWO_HIT,
    ids.WP04_EXP_BOUNCE_ATTACK_THREE_HIT,
}

function bang.enter(wp, p, s, old)
    local strike, recoil = strikes[s.class], recoils[s.class]
    local finish = s.class == "cBounceFinish"
    if not strike and not recoil and not finish then
        return
    end

    s.strike, s.recoil, s.finish = strike, recoil, finish
    s.count = 0

    -- cBounceAttackBase.setNextActionCombo (0xbdc780) increments on the hit, once per swing.
    if old and old.count and strike ~= 1 then
        if old.recoil then
            s.count = old.count
        elseif old.hit or recoil then
            s.count = old.count + 1
        end
    end

    local id

    if finish then
        if s.count == 0 then
            id = boost.active and 84 or 83
        elseif boost.active then
            id = 75
        end
    elseif strike and strike > 1 and s.count == 0 then
        id = 78 + strike
    end

    if id then
        local motion = wp.motion(id)
        wp.replace(s, wp.action(p, s.class), "_Motion", motion)
        s.after_miss = s.count == 0 and motion
    end
end

function bang.step(wp, p, s)
    -- wpEX04_00_mct ends each missed swing's link at _MotionEndFrame.
    local cut = s.after_miss and p.bank == data.bank and link_end[p.motion_id]
    if cut and p.frame >= cut then
        motions.set(p, s.after_miss, p.frame - cut)
    end

    if s.strike then
        local value = p.handling:call(API.hit)
        if value and value:get_field("_HasValue") then
            s.hit = value:get_field("_Value")
        end
    end

    boost.hold(s.finish and 300 or 200)

    if not s.finish and boost.active and s.count > 0 then
        local _, _, flags = wp.tracks(p)
        if kit.in_window(flags, "ActionFlag2", p.frame) then
            weapon.speed(p, data.param["BounceAttack_MotRateCombo" .. s.count])
        end
    end
end

function bang.commands(wp, p, s)
    if s.strike and not s.hit and wp.input(p, "ATTACK_01", "BOUNCE_ATTACK") and s.hit == false then
        return wp.parts.ask_for(p, follow[s.strike], "attack aim")
    end
end

function bang.guide(p, s)
    if s.finish then
        return weapon.program(p, boost.active and ids.WP04_EXP_BOOST_BOUNCE_ATTACK_FINISH)
    end

    if s.recoil and hit_guide[s.recoil] then
        return hit_guide[s.recoil]
    end

    if boost.active and s.count > 0 then
        return weapon.program(p, guide[s.strike or s.recoil])
    end
end

return bang
