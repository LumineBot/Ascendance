local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local motions = require("ascendance.motions")
local counter = {}

local API = core.api {
    update = { "app.Wp06Action.cFinishStinger", "doUpdate()" },
    rate = { "app.cHunterWp06Handling", "setFinishChargeLevel(System.Int32)" },
}

local charging = kit.set("cFinishStingerCharge01", "cFinishStingerChargeSP_01")
local perfect = kit.set("cGuardReaction_Tech", "cGuardReaction_TechMiddle")
local guarding = kit.set("cGuard", "cGuardWalk", "cAttackCancelGuard")
local before = "attack guard aim dodge sheathe step slinger whetstone walk"

function counter.can_trigger(p, s)
    return s.class == "cFinishStinger" and not s.wild or charging[s.class]
end

function counter.enter(wp, p, s, old)
    if s.name then
        return
    end

    if s.class == "cFinishStinger" then
        s.wild = old and old.wild_finish and 41 or s.boosted and 40 or nil
        if s.wild then
            local action = wp.action(p, s.class)
            wp.replace(s, action, "_StartMotion", wp.motion(s.wild))

            if old and old.class == "cFullSwing3" then
                wp.replace(s, action, "_PreMotion", wp.motion(75))
            end
        end
    elseif old and (old.wild == 40 or old.wild_guard) and (guarding[s.class] or perfect[s.class]) then
        if perfect[s.class] then
            s.wild_finish = true

            if s.class == "cGuardReaction_Tech" then
                wp.single_motion(p, s, 41)
            end
        else
            s.wild_guard = true

            s.guard_start = 42 -- WP06_BOOST_STINGER_COMBO, cGuard.doEnter (0xd6a07c)
        end
    elseif charging[s.class] then
        local action = wp.action(p, s.class)
        if not action or not action:get_type_definition():is_a("app.Wp06Action.cFinishStingerChargeBase") then
            return
        end

        s.counter = action

        if s.boosted then
            wp.replace(s, s.counter, "_StartMotionSetID", wp.motion(30))
            wp.replace(s, s.counter, "_LoopMotionSetID", wp.motion(31))
            wp.replace(s, s.counter, "_EndMotionSetID", wp.motion(32))
        end

        s.from_carrier = old and old.name and old.class ~= "cShieldBash"
    elseif s.class == "cFinishCounterStinger" and s.boosted then
        wp.single_motion(p, s, 33)
        s.overdrive = true
    end
end

local function release(wp, p, s)
    if s.fresh and s.from_carrier and p.handling:get_field("_MaxGuardToFinishStingerChargeLvTime") <= 0 then
        -- getFinishStingerChargeLevel (0xa6d700) has no combo bonus for the new actions.
        p.handling:call(API.rate, 0)
        s.counter:set_field("_StartChargeLevel", 0)
    end

    if p.bank == wp.data.bank and p.motion_id == 32 then
        boost.hold(500)
    elseif s.boosted then
        boost.hold(200)
    elseif s.triggered and not s.boost_end then
        wp.replace(s, s.counter, "_EndMotionSetID", wp.motion(32))
        s.boost_end = true
    end

    if p.bank == wp.data.main_bank and boost.active then
        if p.motion_id == 224 or p.motion_id == 225 then
            wp.play(p, s, p.motion_id - 224 + 34)
        end
    end
end

function counter.step(wp, p, s)
    if s.name then
        return
    end

    if s.counter then
        release(wp, p, s)
    elseif s.overdrive then
        boost.hold(200)
    elseif s.class == "cFinishStinger" and s.triggered and not s.wild then
        s.wild = 40
        wp.play(p, s, s.wild)
    elseif s.fresh and s.class == "cSuperStrongCounterAttack" then
        local action = wp.action(p, s.class)
        if action and action:get_type_definition():is_a("app.Wp06Action.cSuperStrongCounterAttack")
            and action:get_field("_IsPreTechnicalGuard") then
            wp.play(p, s, 25)
        end
    end
end

function counter.commands(wp, p, s)
    if s.wild_finish then
        return wp.parts.ask_for(p, "cFinishStinger", before)
    end
end

-- cFinishStinger.doUpdate (0xb59896) changes motion before the base game can end the action.
local function finish(wp, p, s)
    local now = core.look(p)
    if now.bank == wp.data.bank and now.motion_id == 40 and motions.over(now) then
        s.wild = 41
        wp.play(now, s, s.wild)
    end
end

function counter.install(wp)
    sdk.hook(sdk.find_type_definition("app.Wp06Action.cFinishStinger"):get_method(API.update), function(args)
        local p, s = wp.player(), wp.state
        if p and s and s.wild == 40 and core.same(wp.action(p, s.class), sdk.to_managed_object(args[2])) then
            core.guard("wild thrust", finish, wp, p, s)
        end
    end)
end

function counter.guide(wp, p, s)
    local ids = wp.data.guide.ids

    if s.wild or s.wild_finish then
        return ids.WP06_EXP_BOOST_FINISH_STINGER
    elseif s.overdrive then
        return ids.WP06_EXP_BOOST_FINISH_COUNTER_STINGER
    elseif s.counter and (s.boosted or s.triggered) then
        return ids.WP06_EXP_BOOST_FINISH_STINGER_CHARGE
    end
end

return counter
