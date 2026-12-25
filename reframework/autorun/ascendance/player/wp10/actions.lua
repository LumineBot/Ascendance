local core = require("ascendance.core")
local kit = require("ascendance.kit")
local motions = require("ascendance.motions")
local boost = require("ascendance.player.common.boost")
local bracer = require("ascendance.player.common.bracer")
local data = require("ascendance.data.wp10")
local air = require("ascendance.player.wp10.air")
local charge = require("ascendance.player.wp10.charge")
local focus = require("ascendance.player.wp10.focus")
local evade = require("ascendance.player.wp10.evade")
local actions = {}

local API = core.api {
    hold = { "app.Wp10Action.cHoldAttack", "doEnter()" },
    strong = { "app.Wp10Action.cHoldAttackSuper", "doEnter()" },
    level = { "app.cHunterWp10Handling", "get_ChargeLv()" },
}

local holds = { cHoldAttack = 57, cHoldAttackSuper = 56 }
local dives = kit.set("cBatonJDiveAttack", "cBatonJDiveAttackLand", "cBatonJDiveAttackLandSuper")
local keep = kit.set("cBatonUSlashSuper", "cBatonWSlashSuper", "cBatonSSlashSuper", "cBatonFSlash")
local hint = kit.set("cBatonSpinSlashSuper", "cHoldAttack", "cHoldAttackSuper")


local function trigger(wp, p, state, toggle)
    if not state or state.name or state.second or not hint[state.class] or boost.active or state.triggered then
        return false
    end

    local _, _, flags = wp.tracks(p)
    local timing = flags and flags.Basic02_BoostTriggerTiming
    if not timing or p.frame < timing[1][1] or p.frame >= timing[1][2] then
        return false
    end

    -- BOOST_TRIGGER has its own undelayed R1 key (PAD 58).
    local pressed = toggle or wp.trigger_frame == kit.frame and kit.press("BOOST_TRIGGER").pushed
    if pressed and not toggle then
        boost.input("BOOST_TRIGGER")
    end

    if not boost.available("BOOST_TRIGGER") then
        return false
    end

    -- checkBoostTriggerCommand (0xea2456) sets flag 319 before the input check.
    wp.trigger_row = true
    wp.window = true

    if not pressed or wp.parts.chord() then
        return false
    end

    state.trigger_frame = kit.frame
    wp.window = false
    return true
end

function actions.toggle_trigger(wp, p)
    return trigger(wp, p, wp.state, true)
end

local function boost_trigger(wp, p, state)
    if state.trigger_frame ~= kit.frame then
        wp.window, wp.trigger_row = false, false
        trigger(wp, p, state, false)
    end

    if state.trigger_frame == kit.frame and not boost.active and boost.request("BOOST_TRIGGER") then
        bracer.effect("PL_GAUNTLET_BOOST_TRIGGER")
        state.triggered = true
        wp.trigger_row = true
    end
end

-- cHoldAttack.doUpdate (0xb22adb0). _MotionPhase starts the new motion. _ActionTrg1 keeps it through the second half.
local function descending(wp, p, state, id)
    kit.armor(p)

    if state.triggered and not state.boost_motion then
        local motion = data.base_windows[p.motion_id]
        if p.bank == data.main_bank and kit.key_at(motion and motion.motion_phase, p.frame) == "PHASE_2" then
            state.boost_motion = true
            motions.set(p, wp.motion(id))
        end
    end

    if p.bank == data.bank and p.motion_id == id then
        state.boost_motion = true
        local at = data.motions[id].trigger.ActionTrg1[1]
        if p.frame >= at and not state.second then
            charge.unbuffer(state)
            p.handling:set_field("IsChargePreSucess", false)

            if id == 56 then
                wp.replace(state, wp.action(p, state.class), "_IsForcedInsectBack", false)
            end

            state.triggered = false
            state.second = true
            state.curve = id == 56 and "strong_descend" or "descend"
            state.fresh = true
        end
    end
end

local function setup_attack(wp, p, state)
    if state.name then
        if state.name == "spiral" then
            boost.hold(0)
            boost.request("ACTION")
        elseif state.name == "tornado" or state.name == "charge" then
            boost.confirm()

            if state.name == "tornado" and state.from.id == (data.main_bank << 12 | 260) then
                state.carry_frame = state.from.frame
            end
        end

        return
    end

    local id = holds[state.class]
    if id or state.class == "cBatonJDiveAttack" then
        local action = wp.action(p, state.class)
        wp.replace(state, action, "_EnableCharge", true)
        state.boost_motion = id and state.boosted or false
    end
end

function actions.enter(wp, p, state, starting)
    -- cHunterWp10Handling.doBaseActionEnter (0xf805fd).
    state.start_charge = API.level and p.handling:call(API.level)
    setup_attack(wp, p, state)
    air.enter(wp, p, state)
    evade.enter(wp, p, state, starting)
end

function actions.exit(wp, p, old, next_action)
    charge.unbuffer(old)
    air.exit(wp, p, old, next_action)
    evade.exit(wp, p, old)
end

function actions.update(wp, p, state)
    boost_trigger(wp, p, state)

    -- Wp10Action.addChargeLvFilter (0xc9aec37).
    if (state.name == "rise" or dives[state.class] or holds[state.class] or state.class == "cBatonUpSlashSuper")
        and p.handling:get_field("ChargeAttackLv") == 2 then
        kit.filter(p, 3, 0)
    end

    if state.name == "tornado" then
        if state.carry_frame then
            motions.set(p, wp.motion(state.motion), state.carry_frame)
            state.carry_frame = nil
        end

        boost.hold(100)
    elseif state.name == "charge" then
        boost.hold(0)
    elseif state.name == "spiral" then
        kit.armor(p)
    elseif not state.name then
        local id = holds[state.class]
        if id then
            descending(wp, p, state, id)
        elseif dives[state.class] then
            kit.armor(p)
        elseif state.class == "cBatonSpinSlashSuper" then
            state.phase2 = kit.phase_now(wp.tracks(p), p.frame) == "PHASE_2"
        elseif keep[state.class] then
            boost.hold(0)
        end
    end

    focus.update(wp, p, state)
    air.update(wp, p, state)
    evade.update(wp, p, state)
    charge.glow(wp, p)
end

function actions.filters(wp, p)
    local state, hand = wp.state, p.handling
    local level = hand:get_field("ChargeAttackLv")

    return {
        [0] = state and state.triple,
        [2] = level == 0 or level == 1,
        [3] = level == 2,
        [4] = wp.insect_attack,
        [5] = wp.insect_back,
        [40] = wp.insect_attack,
        [41] = wp.insect_back,
        [kit.BOOSTED] = boost.active,
        [32 + kit.BOOSTED] = boost.active,
        [64 + kit.BOOSTED] = boost.active,
    }
end

function actions.leave(wp)
    air.reset(wp.state)
    charge.leave(wp)
    evade.leave(wp)
    wp.trigger_frame, wp.trigger_edge, wp.window = nil, nil, false
end

local function hold_motion(wp, owner, class, method)
    if not method then
        return
    end

    local action, old

    sdk.hook(sdk.find_type_definition(owner):get_method(method), function(args)
        action = nil
        local p = wp.player()
        if p and wp.ready and wp.parts.boost_row() then
            local current = sdk.to_managed_object(args[2])
            if core.same(wp.action(p, class), current) then
                action, old = current, current:get_field("_Motion")
                current:set_field("_Motion", wp.motion(holds[class]))
            end
        end
    end, function(retval)

        if action then
            action:set_field("_Motion", old)
            action = nil
        end

        return retval
    end)
end

function actions.install(wp)
    hold_motion(wp, "app.Wp10Action.cHoldAttack", "cHoldAttack", API.hold)
    hold_motion(wp, "app.Wp10Action.cHoldAttackSuper", "cHoldAttackSuper", API.strong)
    air.install(wp)
    charge.install(wp)
    evade.install(wp)
end

return actions
