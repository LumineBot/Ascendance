local core = require("ascendance.core")
local motions = require("ascendance.motions")
local boost = require("ascendance.boost")
local kit = require("ascendance.kit")
local data = require("ascendance.data.wp00")
local base = require("ascendance.wp00_base")
local actions = require("ascendance.wp00_actions")
local charge = require("ascendance.wp00_charge")

local commands = {}

local wp00 = base.weapon
local parts = wp00.parts
local WP = base.API

local API = core.api {
    hunter_motion = { "app.HunterCharacter", "get_HunterMot()" },
    base_seq = { "app.HunterCharacter.cMotionSupporter", "get_BaseBasicMotionSeq()" },
    action_flag1 = { "app.motion_track.HunterBasic", "get_ActionFlag1()" },
    landed = { "app.cHunterWeaponHandlingBase", "get_IsHitAttackToEnemy()" },
    stop_hit_stop = { "app.HunterCharacter", "terminateHitStop()" },
    stamina_left = { "app.cHunterStamina", "get_Stamina()" },
    aiming = { "app.cHunterActionArg", "get_IsAim()" },
    look_dir = { "app.cHunterActionArg", "get_CameraLookAtDir()" },
    action_info = { "app.HunterCharacter", "get_CurrentActionInfo()" },
    request = { "app.btable.PlCommand.cRequestAction",
        "success(app.cPlayerBTableCommandWork, app.btable.PlCommand.cRequestActionArg)" },
    request_full = { "app.btable.PlCommand.cRequestActionFull",
        "success(app.cPlayerBTableCommandWork, app.btable.PlCommand.cRequestActionFullArg)" },
    command_result = { "app.cHunterContext", "get_CommandResult()" },
    work_context = { "app.cPlayerBTableCommandWork", "get_HunterContext()" },
    held = { "app.cPlayerCommandResult", "checkKeepCommand(System.Int32)" },
    slinger_judge = { "app.btable.PlCommand.cSlingerShootJudge",
        "judge(app.cPlayerBTableCommandWork, app.btable.PlCommand.cOptionArg)" },
    cancel_window = { "app.cPlayerCommandController",
        "setCancelIndexForCommand(System.Int32, app.ACTION_CANCEL_INDEX, System.Boolean, System.Int32)" },
    bit_on = { "ace.Bitset", "isOn(System.Int32)" },
    bit_set = { "ace.Bitset", "set(System.Int32, System.Boolean)" },
}

-- commands the slinger judge reads, named by their default pad buttons
local SLINGER_SHOT = core.enum("app.PlayerCommand.TYPE", "SLINGER_SHOOT")
local CATCH_SHOT = core.enum("app.PlayerCommand.TYPE", "CATCH_SLINGER_SHOOT")
local HELD_R1 = core.enum("app.PlayerCommand.TYPE", "KEEP_ATTACK_SP_B")
local HELD_R2 = core.enum("app.PlayerCommand.TYPE", "KEEP_ATTACK_SP")
local HELD_TRIANGLE = core.enum("app.PlayerCommand.TYPE", "KEEP_ATTACK_00")
local HELD_CIRCLE = core.enum("app.PlayerCommand.TYPE", "KEEP_ATTACK_01")
local AIMED_R1 = core.enum("app.PlayerCommand.TYPE", "AIM_SP_B")
local WALK = core.enum("app.PlayerCommand.TYPE", "WALK")

local LEAP_SIDE = 60                 -- degrees off the facing from which the second slash turns (calcDir2FSB)
-- turn: seconds to turn to the second slash's direction, push: metres per second, push_angle: degrees off forward
local LEAP = data.leap
local LEAP_SECOND = 111              -- the second slash starts at this frame after a turn motion

local SPIN_ADD = { 93, 96 }          -- a press between these frames restarts the Spinslam at the first one

local function both_up(p)
    return not core.keep(p, "KEEP_ATTACK_00") and not core.keep(p, "KEEP_ATTACK_01")
end

local RULES = {}

function RULES.leap(p, host, dt, flags)
    if p.bank ~= data.bank then
        return
    end

    if p.motion_id == 40 and not host.turned then
        local way = kit.steering(p) and kit.input_dir(p)
        if way and way:length() > 0.01 and kit.in_window(flags, "ActionFlag3", p.frame)
            and math.abs(kit.angle_to(p, way) or 180) < LEAP.push_angle then
            way = way:normalized()
            wp00.push = { x = way.x * LEAP.push * dt, z = way.z * LEAP.push * dt }
        end

        if p.frame < data.motions[40].trigger.ActionTrg1[1] then
            return
        end

        -- the second slash goes to the aim in Focus Mode, else to the stick
        host.turned = true
        local arg, action = actions.action_arg(p), actions.action_of(p, host.class)
        local to = arg and ((arg:call(API.aiming) == true and arg:call(API.look_dir))
            or (arg:call(WP.input_on) == true and arg:call(WP.input_dir))) or nil
        local angle = to and kit.angle_to(p, to)
        if not angle or not action then
            return
        end

        action:call(WP.turn_to, to, LEAP.turn, 0, 8)

        if math.abs(angle) > LEAP_SIDE then
            host.turning = true
            motions.set(p, base.id(angle > 0 and 44 or 45))
        end
    elseif host.turning and (p.motion_id == 44 or p.motion_id == 45) then
        if motions.over(p) then
            host.turning = false
            motions.set(p, base.id(40), LEAP_SECOND)
        end
    end
end

-- One press of an attack button or R1 after a hit adds a fast last hit.
function RULES.spin(p, host, dt, flags)
    if not host.added and kit.in_window(flags, "ActionFlag1", p.frame) and p.handling:call(API.landed) == true
        and (core.command(p, "ATTACK_00") or core.command(p, "ATTACK_01") or core.command(p, "ATTACK_SP_B")) then
        host.added = true

        if API.stop_hit_stop then
            p.hunter:call(API.stop_hit_stop)
        end

        if p.frame > SPIN_ADD[1] and p.frame < SPIN_ADD[2] then
            motions.set(p, base.id(53), SPIN_ADD[1] - dt * 60, true)
        end
    end

    if host.added and kit.key_at(data.motions[53].motion_phase, p.frame) == "PHASE_2" then
        wp00.speed = data.charge.spin_speed
    end
end

local function command_bits(p)
    local context = WP.context and p.hunter:call(WP.context)
    local result = context and context:call(API.command_result)
    return result and result:get_field("_CommandResultKeep"), result and result:get_field("_CommandResultNormal")
end

local function bit_on(bits, command)
    return command ~= nil and bits:call(API.bit_on, command) == true
end

-- Wp00.table_8c22b0b9 (0x5bd7ab5) checks stamina and WALK only during WP00_PARRY_MOVING.
local function stop_walk(p)
    local stamina = WP.stamina and p.hunter:call(WP.stamina)
    if stamina and API.stamina_left and stamina:call(API.stamina_left) <= 0 then
        return true
    end

    local _, now = command_bits(p)
    return now and not bit_on(now, WALK)
end

function RULES.walk_charge(p, host, dt, flags, cancel)
    local moving = p.bank == data.bank and (p.motion_id == 3 or p.motion_id == 4)

    if moving and kit.phase_now(data.motions[p.motion_id], p.frame) == "PHASE_2" then
        kit.steer(p, data.charge.walk_turn * dt)
    end

    -- in the standing loop after it the base game's own rows apply, see refuse()
    if wp00.charge.over or (moving and both_up(p) and kit.in_window(cancel, "MOVE_PARRY_SLASH", p.frame)) then
        return wp00.start(p, boost.active and "offset" or "walk_slash")
    end

    if not host.stopped and host.moving and stop_walk(p) then
        charge.stop_walk(p, host)
    end
end

function RULES.stroke_charge(p, _, _, _, cancel)
    if wp00.charge.over or (both_up(p) and kit.in_window(cancel, "BOOST_ACTION2_PARRY_ATTACK", p.frame)) then
        return wp00.start(p, "stroke")
    end
end

function RULES.destruction(p)
    if p.handling:call(WP.parry_state) == base.PARRY_SUCCESS then
        return actions.go(p, "cParrySlashHitL", "guard " .. actions.EVADES)
    end
end

local function offset_met(p)
    return base.met(p.handling:call(WP.parry_state))
end

local function has_landed(p)
    return p.handling:call(API.landed) == true
end

local SPIRIT = { "ATTACK_00", "cSpiritCharge", "SPIRIT_CHARGE" }
local WIDE_LEAP = { "ATTACK_01", "cSpiritSideSlash", "SPIRIT_SIDE_SLASH" }
local OFFSET_CHARGE = { "ATTACK_00_01", "cParryCharge", "PARRY_CHARGE" }
local STRONG = { "ATTACK_00", "cStrongCharge", "STORNG_CHARGE" } -- the typo is the game's
local WIDE = { "ATTACK_01", "cStrongSideSlash", "STRONG_SIDE_SLASH" }
local STRONG_FIRST = { STRONG[1], STRONG[2], STRONG[3], first = true }
local WIDE_FIRST = { WIDE[1], WIDE[2], WIDE[3], first = true }

-- Rows run in order. Only first rows outrank Focus Strike. _DELAY commands have separate windows.
local ROWS = {
    leap = { OFFSET_CHARGE, WIDE_LEAP, SPIRIT },
    offset = {
        { "ATTACK_00_DELAY", "cSpiritCharge", "SPIRIT_CHARGE", offset_met, first = true },
        { "ATTACK_01_DELAY", "cSpiritSideSlash", "SPIRIT_SIDE_SLASH", offset_met, first = true },
        { "ATTACK_00_01", "stroke_charge", "BOOST_ACTION2_PARRY_CHARGE" },
    },
    stroke = {
        { "ATTACK_00_DELAY", "cSpiritCharge", "SPIRIT_CHARGE", offset_met },
        { "ATTACK_01_DELAY", "cSpiritSideSlash", "SPIRIT_SIDE_SLASH", offset_met },
        STRONG,
        WIDE,
    },
    spin = { OFFSET_CHARGE, SPIRIT, WIDE_LEAP },
    side_dash = { { "ATTACK_00", "spin", "BOOST_ACTION2_SUCCESS", parts.boost_row } },
    cCloseMove = { { "ATTACK_00", "spin", "BOOST_ACTION2_SUCCESS", parts.boost_row } },
    cVerticalSlash = { { "ATTACK_00_DELAY", "hit_strong", "HITSTOP_VSLASH_TO_STRONGCHARGE", has_landed } },
    cStrongVerticalSlash = { { "ATTACK_00_DELAY", "hit_true", "HITSTOP_STRONGVSLASH_TO_SPIRITCHARGE", has_landed } },
    cSpiritSideSlash = { { "ATTACK_00_DELAY", "cSpiritCharge", "SPIRIT_CHARGE", offset_met, first = true },
        OFFSET_CHARGE },
    cStrongSideSlash = { OFFSET_CHARGE },
    cVerticalFlyLand = { OFFSET_CHARGE },
    cWallDashAttackLand = { OFFSET_CHARGE },
    cKick = { OFFSET_CHARGE },
    cSlidingSlash2Land = { OFFSET_CHARGE },
    cGuardReaction_Tech = { STRONG_FIRST, WIDE_FIRST },
    cGuardReaction_TechMiddle = { STRONG_FIRST, WIDE_FIRST },
}

local FOCUS_STRIKE = { core.enum("app.PlayerCommand.TYPE", "AIM_SP_B"),
    core.enum("app.PlayerCommand.TYPE", "AIM_ATTACK_00_SP_B"), core.enum("app.PlayerCommand.TYPE", "AIM_ATTACK_01_SP_B") }

-- Commands whose rows the beta has above the evasions in these moves, their carriers below (beta cBoostAction2,
-- cBoostAction2ParryAttack, cBoostAction2Success, cMoveParrySlash).
local ABOVE_EVADES = {
    offset = { core.enum("app.PlayerCommand.TYPE", "ATTACK_00"), core.enum("app.PlayerCommand.TYPE", "ATTACK_01"),
        table.unpack(FOCUS_STRIKE) },
    stroke = FOCUS_STRIKE,
    spin = FOCUS_STRIKE,
    walk_slash = FOCUS_STRIKE,
}

local EVADE_COMMANDS = {} -- what the rows of the rolls and the guard read

for _, name in ipairs({ "DODGE_NEUTRAL", "DODGE_FRONT", "DODGE_BACK", "DODGE_LEFT", "DODGE_RIGHT", "KEEP_ATTACK_SP" }) do
    EVADE_COMMANDS[#EVADE_COMMANDS + 1] = core.enum("app.PlayerCommand.TYPE", name)
end

-- Requests of the single attack buttons, which the pair replaces where it has a row above.
local SINGLES = kit.set("cCharge", "cSideSlash", "cStrongCharge", "cStrongSideSlash", "cSpiritCharge",
    "cSpiritSideSlash", "cStrike")

-- The actions whose rows cAttackToWalk keeps until it goes on to cAttackToWalkLater (cPrevActionSwitch, beta 0xb3b42d).
-- All but the Boosted Leaping Slash have one for the Boosted Leaping Slash.
local KEEPS_ROWS = kit.set("cVerticalSlash", "cStrongVerticalSlash", "cSideSlash", "cStrongSideSlash", "cUpSlash",
    "cSpiritVerticalSlash2", "cSpiritSideSlash", "cParrySlash", "cParrySlashForward", "cParrySlashHitM",
    "cPenetrateSlash", "cPenetrateSlashHit", "cPenetrateSlashR", "cPenetrateSlashHitR", "cPenetrateSlashHigh",
    "cPenetrateSlashHighHit", "cGuardReaction_Tech", "cGuardReaction_TechMiddle")

local function rows_now()
    if wp00.class == "cAttackToWalk" then
        return KEEPS_ROWS[wp00.from] and ROWS[wp00.left or wp00.from] or nil
    end

    return ROWS[wp00.move or wp00.class]
end

local function drop_singles()
    local kept = wp00.kept
    wp00.kept = { ATTACK_00_01 = kept.ATTACK_00_01, BOOST_ACTION_SINGLE = kept.BOOST_ACTION_SINGLE }
end

-- Follow-ups from the rows above. A row's condition is checked in the frame its press takes effect.
local function follow_up(p, cancel)
    local rows = rows_now()
    if not rows or wp00.pending or (wp00.host and not wp00.host.entered) then
        wp00.both = false
        return false
    end

    local taken = {}

    for _, row in ipairs(rows) do
        taken[row[1]] = parts.taken(p, row[1], kit.window(cancel, row[3], p.frame))
    end

    -- The pair hides the single buttons in the conflict groups. The base game does that only where its own table has a
    -- row for the pair, so with `both` the request hook also refuses the single buttons until their delay is over.
    local pair = kit.press("ATTACK_00_01")

    if pair.pushed and (taken.ATTACK_00_01 or wp00.kept.ATTACK_00_01) then
        wp00.both, taken = true, { ATTACK_00_01 = taken.ATTACK_00_01 }
        drop_singles()
    elseif not pair.waiting then
        wp00.both = false
    end

    if taken.ATTACK_00_01 ~= nil and wp00.kept.ATTACK_00_01 then
        kit.pair_hides()
    end

    local strike = kit.accepted(p, table.unpack(FOCUS_STRIKE))

    for _, row in ipairs(rows) do
        if taken[row[1]] and (row.first or not strike) and (not row[4] or row[4](p)) then
            local parry = p.handling:call(WP.parry_state)
            local quick = row[2] == "stroke_charge" and (parry == base.PARRY_HIT or parry == base.PARRY_SUCCESS)
            local started = actions.go(p, row[2])

            if started and quick then
                wp00.host.quick = true
            end

            return started
        end
    end

    return false
end

local function leap_allowed(p)
    if wp00.guard_notes then -- cBoostGuard and cBoostGuardEnd have no row for it
        return false
    end

    -- the beta's standing and moving draws only check the Boost Action with R2 up, R2 makes it the Focus Strike
    if (wp00.class == "cWpOn" or wp00.class == "cWpMoveOn") and core.keep(p, "KEEP_ATTACK_SP") then
        return false
    end

    return wp00.class ~= "cAttackToWalk" or (KEEPS_ROWS[wp00.from] == true and wp00.left ~= "leap")
end

-- WP00_WPON_TO_PARRY_SLASH latches on _ActionFlag2 (cWpOn.doUpdate 0x787de05, cWpMoveOn 0xfa7beb).
-- cWp00WponToParrySlash (0x1082700) checks the Normal bits next frame.
function commands.draw_update(p, fresh)
    local entry, _, flags = base.tracks(p)
    local done = entry and entry.trigger and entry.trigger.ActionTrg3
    wp00.to_walk = false

    -- A boosted draw into guard ends at _ActionTrg3 (cWpSpOn.doUpdate, beta 0xfc6ae0), and the table goes on to the
    -- guard in the next frame. In its first frame the snapshot still has the motion before it.
    wp00.draw_over = (wp00.class == "cWpSpOn" or wp00.class == "cWpMoveSpOn") and boost.active and not fresh
        and done ~= nil and p.frame >= done[1]

    if wp00.class ~= "cWpOn" and wp00.class ~= "cWpMoveOn" then
        wp00.drawing = nil
        return
    end

    local keep = command_bits(p)
    if not keep then
        return
    end

    wp00.drawing = (wp00.drawing == nil or wp00.drawing) and bit_on(keep, HELD_TRIANGLE)
    wp00.to_walk = wp00.drawing and not fresh and kit.in_window(flags, "ActionFlag2", p.frame)
end

local function draw(p)
    local _, now = command_bits(p)

    return wp00.to_walk and now ~= nil and bit_on(now, HELD_TRIANGLE) and bit_on(now, HELD_CIRCLE)
        and not bit_on(now, HELD_R2) and not bit_on(now, HELD_R1) and wp00.start(p, "walk_charge")
end

-- cMoveParryChargeBase.doUpdate (0x60714c0) latches _ActionFlag1 for the next command update.
function commands.walk_update(p)
    local host = wp00.move == "walk_charge" and wp00.host
    if host and not host.stopped then
        local motion = p.hunter:call(API.hunter_motion)
        local seq = motion and motion:call(API.base_seq)
        host.moving = seq and seq:call(API.action_flag1) == true
    end
end

-- Rows of the beta's tables that the base game's lack, and what is below them (parts.late_rows)
local LATE_ROWS = {
    cASkill004Dodge = { table.pack("sheathe", "whetstone"), "step walk" },
    cGuardEnd = { table.pack("sheathe", "whetstone", "slinger"), "dodge walk" }, -- not in cBoostGuardEnd
    cUseItemToishi = { { "fall" }, "walk" },
}

function commands.follow_ups(p, host, dt, flags, cancel)
    if wp00.class == "cSpiritCharge" then
        charge.true_charge(p, cancel)
    elseif wp00.class == "cSpiritSideSlash" and p.handling:call(WP.parry_state) == base.PARRY_SUCCESS then
        wp00.start(p, "side_hit")
    end

    -- a full offset dash with Boost switched on by button goes into the Spinslam by itself
    if wp00.class == "cCloseMove" and wp00.switched and kit.in_window(cancel, "BOOST_ACTION2_SUCCESS", p.frame) then
        return wp00.start(p, "spin")
    end

    if host and host.entered and RULES[host.name] and host == wp00.host then
        RULES[host.name](p, host, dt, flags, cancel)
    end

    if wp00.host ~= host or wp00.pending then
        return -- something just started
    end

    if leap_allowed(p) then
        -- cSpiritSideSlashCloseMove buffers the chord but has no leap row (beta 0x7194600).
        local leap = parts.boost_idle(p, nil) or parts.boost_window(p, cancel, flags)
        if leap and wp00.move ~= "side_dash" then
            return wp00.start(p, "leap")
        elseif parts.chord_first(p, cancel) then
            wp00.both = false
            drop_singles()
            return
        end
    else
        wp00.latched = false
    end

    local late = not wp00.guard_notes and LATE_ROWS[wp00.class]

    if late and core.guard("late rows", parts.late_rows, p, late[1], false, late[2]) then
        return
    end

    if not follow_up(p, cancel) and not draw(p) and ABOVE_EVADES[wp00.move]
        and kit.accepted(p, table.unpack(ABOVE_EVADES[wp00.move])) then
        kit.take_out(p, EVADE_COMMANDS)
    end
end

-- Requests from the game's command table that the beta does not have, or replaces with another move.
local function verdict(p, class)
    local name, from, parry = wp00.move, wp00.class, p.handling:call(WP.parry_state)
    local _, cancel = base.tracks(p)
    local walking = from == "cAttackToWalk"

    if walking then -- it has the rows of the move before it
        name, from = wp00.left, wp00.from
    end

    local function near(flag)
        return kit.in_window(cancel, flag, p.frame) or kit.in_window(cancel, "Pre_" .. flag, p.frame)
    end

    -- something was requested, so nothing else may take the same buttons
    if wp00.pending then
        return class ~= wp00.pending.class and "refuse" or nil
    elseif wp00.host and not wp00.host.entered and not wp00.host.standing then
        return class ~= wp00.host.class and "refuse" or nil
    end

    if from == "cParryCharge" or from == "cIdleToParryCharge" then
        local slash = class == "cParrySlash" or class == "cParrySlashForward"
        if name == "stroke_charge" and (slash or class == "cUpSlash") then
            return "refuse" -- RULES.stroke_charge starts it once its window is open
        elseif slash and boost.active then
            return "offset"
        elseif slash and name == "walk_charge" then
            return "walk_slash"
        end
    elseif (name == "hit_strong" or name == "hit_true") and wp00.host and not wp00.host.through then
        return class ~= "cTackle2" and "refuse" or nil -- the start motion cannot be let go early
    elseif from == "cSpiritCharge" and wp00.charge.full then
        if class == "cSpiritVerticalSlash" then
            return wp00.charge.over and "destruction" or "refuse"
        elseif class == "cTackle2" and wp00.charge.released then
            return "refuse"
        end
    elseif not walking and (from == "cVerticalSlash" and class == "cStrongCharge"
        or from == "cStrongVerticalSlash" and class == "cSpiritCharge") then
        return has_landed(p) and "refuse" or nil
    elseif from == "cCloseMove" and class == "cCloseSlash" then
        return parts.boost_row() and "refuse" or nil
    elseif from == "cSpiritSideSlash" and class == "cStrike" then
        return base.met(parry) and near("SPIRIT_CHARGE") and "refuse" or nil
    elseif from == "cGuardReaction_Tech" or from == "cGuardReaction_TechMiddle" then
        return (class == "cCharge" and near("STORNG_CHARGE") or class == "cSideSlash" and near("STRONG_SIDE_SLASH"))
            and "refuse" or nil
    end

    if SINGLES[class] and wp00.both then
        return "refuse"
    end

    if name == "offset" and base.met(parry) and (class == "cCharge" or class == "cSideSlash") then
        return "refuse"
    end

    return name and actions.MOVES[name].refuse and actions.MOVES[name].refuse[class] and "refuse" or nil
end

-- Temporarily mask the overlapping Focus Strike buttons for the sheathed slinger judge.
local function hold_shots(p, work)
    if p.hunter:call(core.API.weapon_on) == true then
        return nil
    end

    local context = sdk.to_managed_object(work):call(API.work_context)
    local result = context and context:call(API.command_result)
    local presses = result and result:get_field("_CommandResultCancel")
    if not presses then
        return nil
    end

    local function held(command)
        return result:call(API.held, command) == true
    end

    local triangle = held(HELD_TRIANGLE)
    if not held(HELD_R1) or not (held(HELD_R2) or triangle) then
        return nil
    end

    local turn = { CATCH_SHOT }

    if held(HELD_CIRCLE) or triangle then
        turn[2] = SLINGER_SHOT
    end

    local off = { bits = presses }

    for _, command in ipairs(turn) do
        if presses:call(API.bit_on, command) == true then
            presses:call(API.bit_set, command, false)
            table.insert(off, command)
        end
    end

    return off
end

local function give_back_shots(off)
    for _, command in ipairs(off) do
        off.bits:call(API.bit_set, command, true)
    end
end

-- the Focus Strike from the draw: the base game's row asks for L2, R1 and Circle, the beta's for R2 as well
local DRAW_STRIKE = kit.set("cPenetrateSlash", "cPenetrateSlashHigh", "cPenetrateSlashR")
local DRAWS = kit.set("cWpOn", "cWpMoveOn")

-- cWp00WpOnPenetrateJudge (beta 0x5b42cb0) leaves AIM_SP_B unregistered. Clear only its window
-- (onActionChanged 0x7c22a50, updateCommand 0x7c220f0). Skipping registration breaks the case rows.
local function draw_window(controller, command)
    local p = core.player
    if not p or command ~= AIMED_R1 or kit.current ~= parts or not core.cfg.enabled then
        return false
    end

    local hunter = sdk.to_managed_object(controller):get_field("<Character>k__BackingField")
    if not hunter or hunter:get_address() ~= p.hunter:get_address() then
        return false
    end

    local category, index = core.live_action(p.hunter)
    return category ~= nil and DRAWS[base.classes[category * 1000 + index]] == true
end

-- After the whetstone the beta turns on the spot before it walks if the stick is 60 degrees or more off (cWpTurn, beta
-- 0x1028aa0). The base game's table goes straight to walking.
local function turns_first(p)
    local info = p.hunter:call(API.action_info)
    local way = not core.command(p, "AIM") and info:get_field("NextMoveSetting") == nil and kit.stick_dir(p)
    local angle = way and kit.angle_to(p, way)
    return angle and math.abs(angle) >= 60
end

local function refuse(args, field)
    local p = core.player
    if not p or kit.current ~= parts or not wp00.class or kit.not_ours(p, args[3]) then
        return
    end

    local ok, answer = pcall(function()
        local category, index = core.optional_action(sdk.to_managed_object(args[4]):get_field(field))
        if category == nil then
            return nil
        end

        local class = base.classes[category * 1000 + index]

        if parts.outranked(category, index) then
            return "refuse"
        end

        if class == "cMove" and wp00.class == "cUseItemToishi" and turns_first(p) then
            local turn = data.actions.cIdleTurn
            return core.request_action(p.hunter, turn[1], turn[2]) and "refuse" or nil
        end

        -- the lead-ins from a landed slash have no row for falling
        if class == "cFall" and (wp00.move == "hit_strong" or wp00.move == "hit_true") and wp00.host
            and not wp00.host.through then
            return "refuse"
        end

        if DRAW_STRIKE[class] and not core.keep(p, "KEEP_ATTACK_SP") then
            -- the request comes from inside the game's update, wp00.class can still be the sheathed action
            local now_category, now_index = core.live_action(p.hunter)
            if now_category and DRAWS[base.classes[now_category * 1000 + now_index]] then
                return "refuse" -- the table's next row then starts the charge from the draw
            end
        end

        return category == 2 and class and verdict(p, class) or nil
    end)

    if not ok then
        core.fail("command table", answer)
        return
    end

    if not answer then
        return
    end

    if answer ~= "refuse" and not core.guard("follow-up", wp00.start, p, answer) then
        return
    end

    return sdk.PreHookResult.SKIP_ORIGINAL
end

function commands.install_slinger()
    if API.slinger_judge and API.command_result and API.held and API.bit_on and API.bit_set
        and SLINGER_SHOT and CATCH_SHOT and HELD_R1 and HELD_R2 and HELD_TRIANGLE and HELD_CIRCLE then
        local off

        sdk.hook(sdk.find_type_definition("app.btable.PlCommand.cSlingerShootJudge"):get_method(API.slinger_judge),
            function(args)
                off = nil
                local p = core.player
                if p and kit.current == parts and core.cfg.enabled and not kit.not_ours(p, args[3]) then
                    off = core.guard("slinger", hold_shots, p, args[3])
                end
            end, function(retval)

                if off then
                    core.guard("slinger", give_back_shots, off)
                    off = nil
                end

                return retval
            end)
    end
end

function commands.install_draw()
    if API.cancel_window and AIMED_R1 then
        sdk.hook(sdk.find_type_definition("app.cPlayerCommandController"):get_method(API.cancel_window), function(args)
            local command = sdk.to_int64(args[3]) & 0xFFFFFFFF
            local full_body = (sdk.to_int64(args[6]) & 0xFFFFFFFF) == 0 -- 1 is the sub action's table
            if command == AIMED_R1 and full_body and core.guard("draw strike", draw_window, args[2], command) then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end, function(retval) return retval end)
    end
end

function commands.install_requests()
    for key, field in pairs({ request = "_ActionID", request_full = "_BaseActionIDCache" }) do
        if API[key] then
            local owner = key == "request" and "app.btable.PlCommand.cRequestAction"
                or "app.btable.PlCommand.cRequestActionFull"
            sdk.hook(sdk.find_type_definition(owner):get_method(API[key]),
                function(args) return refuse(args, field) end, function(retval) return retval end)
        end
    end
end

return commands
