local core = require("ascendance.core")
local motions = require("ascendance.motions")
local boost = require("ascendance.player.common.boost")
local kit = require("ascendance.kit")
local data = require("ascendance.data.wp00")
local base = require("ascendance.player.wp00.base")
local actions = require("ascendance.player.wp00.actions")

local guard = {}

local wp00 = base.weapon
local parts = wp00.parts

actions.types.cGuard = "app.WpCommonActions.cGuard"
actions.types.cGuardEnd = "app.PlayerCommonAction.cHunterActionSingleMotionBase"
actions.types.cGuardReaction_Block = "app.WpCommonActions.cGuardReaction_Block"
actions.types.cBlockFinish = "app.WpCommonActions.cBlockFinish"

local TURN_NONE = 0                  -- cGuard.TURN_STATE

-- The boosted guard: its own motions and always a perfect guard. Holding guard and pressing R1 turns Boost on.
local ARM = { raise = 70, hold = 71 }
local skip_start = kit.set(123, 124, 125, 126, 128, 405) -- cBoostGuard.doEnter (0x9bfbe82)

function guard.update(p, cancel, dt)
    local class, on = wp00.class, boost.active
    local action = actions.action_of(p, "cGuard")
    if not action then
        return
    end

    if wp00.guarding ~= on then
        actions.restore(wp00.guard_motions)

        if on then
            actions.change(wp00.guard_motions, action, { _StartMotionID = base.id(60), _LoopMotionID = base.id(61) })
        end

        if class == "cGuard" and wp00.guarding ~= nil then
            action:set_field("_Phase", base.PHASE_START)
            action:set_field("_CurrentAimTurnState", TURN_NONE)
            motions.set(p, action:get_field("_StartMotionID"))
        end

        wp00.guarding = on

        if not on and wp00.guard_notes then -- the boosted guard's end motion only lasts while Boost is on
            actions.restore(wp00.guard_notes)
            wp00.guard_notes = nil
        end
    end

    -- the bracer arm, which the turning motions do not have: raised with the guard, then held
    local arm = wp00.arm

    if class == "cGuard" and on then
        local raised = arm and (arm.motion == ARM.hold or motions.sub_over(p, 0, data.bank, ARM.raise))
        local motion = (raised or not arm and action:get_field("_Phase") ~= base.PHASE_START) and ARM.hold or ARM.raise

        if not arm or arm.motion ~= motion then
            motions.set_sub(p, 0, data.bank, motion,
                { moving = 1.0, speed = 1.0, observe = true, connect = data.sub_connect[motion] })
            wp00.arm = { motion = motion }
        end
    elseif arm then
        motions.sub_end(p, 0, data.bank, arm.motion)
        wp00.arm = nil
    end

    local drawing = class == "cWpSpOn" or class == "cWpMoveSpOn"

    if wp00.draw_over and core.keep(p, "KEEP_ATTACK_SP") and not wp00.pending then
        actions.go(p, "cGuard")
    end

    -- Boost ran out in a draw begun with it on: BOOST_EMPTY_IN_ACTION (beta 0x142a41e) and the draw's row @b39c91
    if drawing and wp00.entry_boost and not on and not wp00.pending then
        actions.go(p, "cGuard")
    end

    if parts.boost_row() or not (class == "cGuard" or drawing) then
        return
    end

    local pre, open = kit.window(cancel, "BoostGuard", p.frame)
    local pressed = parts.taken(p, "BOOST_GUARD", pre or kit.in_window(cancel, "PreAll", p.frame),
        open or kit.in_window(cancel, "All", p.frame))

    if kit.press("BOOST_GUARD").reported then
        boost.input("GUARD")
    end

    if pressed and boost.available("GUARD") and boost.request("GUARD") then -- cBoostGuard
        local ending = actions.action_of(p, "cGuardEnd")
        wp00.guard_notes = {}
        wp00.guard_kept = not (p.bank == data.main_bank and skip_start[p.motion_id] or p.bank == data.bank and p.motion_id == 61)
        kit.boost_commands_off()

        if ending then
            actions.change_motion(wp00.guard_notes, ending, base.id(62))
        end

        if drawing then
            actions.go(p, "cGuard")
        end
    end
end

-- With Boost on the Power Clash finisher is 520/90, the same motion as 20/137. The True Charge after it has its
-- lead-in from there.
local function boosted_finish(p, on)
    if on == (wp00.finish_notes ~= nil) then
        return
    end

    actions.restore(wp00.finish_notes or {})
    wp00.finish_notes = nil

    local finish = on and actions.action_of(p, "cBlockFinish")
    if finish then
        wp00.finish_notes = {}
        actions.change_motion(wp00.finish_notes, finish, base.id(90))
    end
end

-- cGuardReaction_Block.updateBlock raises BLOCK_FINISH for the next frame (beta 0xcef166).
-- It sees manual Boost activation one update later (0xcef0c6).
function guard.clash(p)
    local action = wp00.class == "cGuardReaction_Block" and actions.action_of(p, wp00.class)
    if not action or wp00.pending then
        return
    end

    local value = action:get_field("_MashingValue")
    local mashed = value > wp00.mashed
    wp00.mashed = value
    boosted_finish(p, boost.active)

    if action:get_field("_Phase") == base.PHASE_START then
        return
    end

    -- the press raises BOOST_TRIGGER_INPUT_REQUESTED, which tests the Boost Trigger's row (beta 0x2fc3dc, 0x62e041)
    local pressed = parts.trigger_input()
    if pressed then
        boost.input("BOOST_TRIGGER")
    end

    if pressed and boost.available("GUARD_BLOCK_BOOST") then
        boost.request("GUARD_BLOCK_BOOST")
        boosted_finish(p, boost.active)
        wp00.marked = true
        return actions.go(p, "cBlockFinish")
    end

    if boost.active and (mashed or wp00.switched) then
        wp00.marked = true
        return actions.go(p, "cBlockFinish")
    end
end

return guard
