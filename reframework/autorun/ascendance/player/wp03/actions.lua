local core = require("ascendance.core")
local motions = require("ascendance.motions")
local boost = require("ascendance.player.common.boost")
local fx = require("ascendance.fx")
local kit = require("ascendance.kit")
local sound = require("ascendance.sound")
local data = require("ascendance.data.wp03")
local base = require("ascendance.player.wp03.base")
local movement = require("ascendance.player.wp03.movement")

local actions = {}

local wp03 = base.weapon
local parts = wp03.parts
local P = data.params
local WP = base.API

local API = core.api {
    extend = { "app.HunterCharacter", "get_HunterExtend()" },
    start_turn = { "app.HunterCharacter",
        "beginActionStartTurn(app.cHunterBaseActionBase, app.HunterDef.ACTION_START_TURN_TYPE)" },
    draw_skill = { "app.cHunterSkill", "startBttoWaza(System.Boolean)" },
    end_draw_skill = { "app.cHunterSkill", "disableBattoPowerFlag()" },
    no_pickup = { "app.HunterCharacter", "requestGiveUpRidePorter()" },
}

local NO_START_TURN = core.enum("app.HunterDef.ACTION_START_TURN_TYPE", "NONE")
local SHEATHE_LOOP = 250   -- the base game's Special Sheathe loop (bank 20)
local IAI_TIME = P.iai_wait -- _IaiWpOffWaitTime per move
local IAI_HELD = 3 -- not a real cIaiWpOff phase, so its update only runs the timer
local IAI_LOOP = 1         -- cIaiWpOff.PHASE, stance loop
local INSTANT_SOUND = data.burst.instant.sound -- the Instant's entry effect

-- the beta's draw attacks (attribute START_SKILL_WP_ON, read by onBaseActionEnter, base game 0x55e2c69)
local DRAW_ATTACK = kit.set("finish", "double_slash")

-- Weapon actions each move can go into, from the beta's command table. The carrier has its own rows on the same
-- buttons, so everything else is refused while the move plays.
local FOLLOW = {
    none = {},
    slash = kit.set("cWeakHitStart", "cMikiriSlash", "cKijinStub", "cIaiWpOff", "cSlash1", "cUSlash", "cLeftStepSlash",
        "cRightStepSlash", "cBackSlash"),
    dash = kit.set("cWeakHitStart", "cIaiWpOff"),
    sheathe = kit.set("cIaiEnd", "cIaiSlash", "cIaiKijinSlash", "cIaiKijinSlashWhite", "cIaiKijinSlashYellow",
        "cIaiKijinSlashRed"),
    iai = kit.set("cWeakHitStart", "cKijinStub", "cSlash1", "cIaiWpOff", "cKijinCharge", "cKijinSlash3"),
}

-- The evasions and the like below the row of a move in the beta's tables (tools/out/btdec). Where none is listed, they
-- come first.
local BELOW = { close_slash = "fall dodge sheathe slinger whetstone walk",
    close_hit = "fall dodge sheathe slinger whetstone walk", boost_on = "walk", boost_failed = "walk" }

-- stance motions where the hunter stands: start, loop, turns, and the stop after the dash
local STANDING = kit.set(13, 14, 16, 17, 18, 19, 40)

-- Motion ids are the beta's. cRedKijinSlashFinal has the usual attack follow-ups, cBackSlash is a plain attack with
-- no code of its own. `beta`: the beta's action, for the moves its Boost gestures play over (data.gesture_rules).
local MOVES = {
    -- Boosted Sheathe: Radiance (cBoostAction). Starts moving if the stick is held.
    boost_action = { carrier = "cIaiWpOff", usage = "ACTION", keep = "enter", allow = FOLLOW.none,
        first = function(p) return core.stick(p) and 10 or 13 end, loop = { [10] = 11, [13] = 14 } },
    -- Offset Slash: Flash (cBoostActionFinish). Has a second motion for the standing stance.
    finish = { beta = "cBoostActionFinish", carrier = "cRedKijinSlashFinal", keep = true, allow = FOLLOW.slash,
        first = function(_, from) return STANDING[from] and 15 or 12 end },
    -- Peerless Multislash (cBoostRenzokuSlash)
    renzoku = { carrier = "cBackSlash", keep = true, allow = FOLLOW.none, first = function() return 20 end },
    -- Peerless Multislash Finish (cBoostRenzokuSlashFinish): 21, then 22, then the Special Sheathe loop
    renzoku_finish = { carrier = "cIaiWpOff", keep = true, allow = FOLLOW.sheathe, first = function() return 21 end,
        next = { [21] = 22 }, sheathe = true },
    -- Follow-up Crescent Slash (cCloseMove, cCloseSlash, cCloseSlashHit)
    close_move = { carrier = "cRedKijinSlashFinal", keep = true, allow = FOLLOW.dash, first = function() return 25 end,
        next = { [25] = 27 } }, -- the dash, then its stop
    close_slash = { beta = "cCloseSlash", carrier = "cRedKijinSlashFinal", keep = true, allow = FOLLOW.slash,
        first = function() return 26 end },
    close_hit = { beta = "cCloseSlashHit", carrier = "cRedKijinSlashFinal", keep = true, allow = FOLLOW.slash,
        first = function() return 28 end },
    -- Double Slash (cIaiMoveWpOffSlash), ends in Special Sheathe
    double_slash = { carrier = "cIaiWpOff", allow = FOLLOW.sheathe,
        first = function(p) return kit.steering(p) and 45 or 44 end, sheathe = true },
    -- Special Sheathe from a knockdown (cDownFaceDownToAttack, cDownFaceUpToAttack), motion 50 to 53 from the caller
    down_sheathe = { carrier = "cIaiWpOff", allow = FOLLOW.sheathe, first = function(_, motion) return motion or 50 end,
        sheathe = true },
    -- Iai Spirit Slash: Instant (cIaiKijinSlash2). One motion and one carrier per spirit level.
    iai_instant = { beta = "cIaiKijinSlash2", carriers = { "cIaiKijinSlash", "cIaiKijinSlashWhite",
        "cIaiKijinSlashYellow", "cIaiKijinSlashRed" }, allow = FOLLOW.iai,
        first = function(p) return 46 + wp03.level(p) end },
    -- The bracer gesture while standing (cBoostOnOff, cBoostOnFailedSub). While moving it is on sub layers.
    boost_on = { carrier = "cIdle", first = function() return 0 end, back = true },
    boost_failed = { carrier = "cIdle", first = function() return 4 end, back = true },
}

-- Returns the Special Sheathe action (cIaiWpOff) if it is the current one.
function actions.sheathe_action(p)
    local action = WP.action_object and base.current_action(p)
    return action and action:get_type_definition():is_a("app.Wp03Action.cIaiWpOff") and action or nil
end

-- The carrier gets the start turn type of the beta's action. The game reads the type of the action that starts and of the
-- one before it (base game 0x8727bb9, 0x87471a0), so it stays until the next action has started.
local function set_start_turn(p, key, kind)
    local action = kind and core.action(p.hunter, key[1], key[2])
    local info = action and action:get_field("_StartTurnInfo")

    if info and info:get_type_definition():is_a("app.cHunterActionTurnInfo") then
        local at = key[1] * 1000 + key[2]
        wp03.turns[at] = wp03.turns[at] or { info = info, own = info:get_field("_StartTurnType") }
        info:set_field("_StartTurnType", kind)
    end
end

function actions.reset_start_turns(p)
    local host = wp03.host

    for at, turn in pairs(wp03.turns) do
        if not p or (at ~= p.category * 1000 + p.index and not (host and at == host.action[1] * 1000 + host.action[2])) then
            turn.info:set_field("_StartTurnType", turn.own)
            wp03.turns[at] = nil
        end
    end

    for at, own in pairs(wp03.roots) do
        if not p or (at ~= p.category * 1000 + p.index and not (host and at == host.action[1] * 1000 + host.action[2])) then
            own.action:set_field("_SubMotionInfluence", own.influence)
            core.set_root_sub(own.action, own.root)
            wp03.roots[at] = nil
        end
    end
end

-- On a reused carrier, request the data.sub_roots root immediately (HunterCharacter.doBaseActionEnter 0x85d7e0).
function wp03.sub_rules(p, key, name, same)
    local sub = (data.sub_roots or {})[name]
    local action = sub and core.action(p.hunter, key[1], key[2])
    local root = action and core.root_sub(action)
    local influence = action and action:get_field("_SubMotionInfluence")
    if root == nil or type(influence) ~= "number" then
        return
    end

    local at = key[1] * 1000 + key[2]
    wp03.roots[at] = wp03.roots[at] or { action = action, root = root, influence = influence }

    if influence ~= sub._SubMotionInfluence then
        action:set_field("_SubMotionInfluence", sub._SubMotionInfluence)
    end

    if root ~= sub._RootSubActionId then
        core.set_root_sub(action, sub._RootSubActionId)
    end

    if same and sub.resets then
        core.request_root(p.hunter, action)
    end
end

-- cIaiWpOff turns to the stick in its doEnter, after the game's start turn (base game 0x45cd076). These beta actions have
-- only the start turn, so the carrier's turn is undone and the start turn run again.
local ENTER_TURN_UNDONE = kit.set("boost_action", "down_sheathe")

local function redo_start_turn(p, host)
    local action = base.current_action(p)
    if not action then
        return
    end

    action:call(WP.turn_to, base.forward_of(p), 0.05, 0, 8)
    local kind = P.start_turn[host.name]

    if kind and kind ~= NO_START_TURN and API.start_turn then
        p.hunter:call(API.start_turn, action, kind)
    end
end

local take_over

-- `more`: fields for the host that the move needs from its first frame on.
function wp03.start(p, name, from, more)
    local move = MOVES[name]
    local carrier = move and (move.carriers and move.carriers[wp03.level(p) + 1] or move.carrier)
    local action = carrier and data.actions[carrier]
    if not action then
        return false
    end

    if move.usage and not boost.available(move.usage) then
        return false
    end

    core.guard("start turn", set_start_turn, p, action, P.start_turn[name])
    local same = p.category == action[1] and p.index == action[2] -- already on the carrier, only the motion changes
    core.guard("sub action", wp03.sub_rules, p, action, name, same)

    if not same and not core.request_action(p.hunter, action[1], action[2]) then
        return false
    end

    if same then -- a new action in the beta
        kit.action_changed()
    end

    if move.usage then
        kit.boost_commands_off() -- cBoostAction's doEnter masks the dash sheathes for the next frame
    end

    if wp03.host then
        parts.turn_on(wp03.host)
    end

    local host = { name = name, move = move, action = action, carrier = carrier, motion = move.first(p, from),
        applied = false, wait = 0, lost = 0, time = 0, rush = 0, edges = 0, parried = false, struck = false,
        actions = kit.actions, born = kit.frame, same = same,
        source = { id = p.bank << 12 | p.motion_id, frame = p.frame } }
    wp03.host = host

    for key, value in pairs(more or {}) do
        host[key] = value
    end

    if name == "renzoku_finish" and WP.object and WP.forward then -- where the finisher started, it slides back there
        host.from = core.position(p.hunter)
        host.facing = base.forward_of(p)
    end

    host.below = host.below or move.usage and parts.below_boost(p) or BELOW[name] or ""
    parts.claim(host.below)

    if same then
        -- After a hit shakes the camera, the game mutes the motions' own shakes until the next action. The same
        -- carrier is not a new action, so clear the flag here.
        core.guard("move start", function()
            local extend = API.extend and p.hunter:call(API.extend)
            if extend and extend:get_type_definition():is_a("app.HunterCharacter.cHunterExtendPlayer") then
                extend:set_field("_IsDisableMotSeqCameraShake", false)
            end
        end)

        core.guard("move start", take_over, p, host)
    end

    return true
end

function wp03.stop()
    local host, p = wp03.host, core.player
    wp03.host = nil

    if host and host.applied and host.bank == data.bank and host.move.carrier == "cIaiWpOff" and p then
        core.guard("sheathe phase", function()
            local carrier = actions.sheathe_action(p)
            if carrier and carrier:get_field("_Phase") == IAI_HELD then
                carrier:set_field("_Phase", IAI_LOOP)
            end
        end)
    end

    if host then
        parts.turn_on(host)
    end
end

function actions.apply(p, host, bank, motion_id)
    local id = bank << 12 | motion_id

    if host.applied or host.same then
        motions.set(p, id)
    else
        motions.set_after(p, id, host.source) -- the carrier has just set its own motion
    end

    -- Restarted on the same motion (Double Slash into Double Slash). The snapshot still has the late frame of the
    -- previous run for one more frame, so ignore it.
    host.stale = p.bank == bank and p.motion_id == motion_id and { frame = p.frame, age = 0 } or nil
    host.motion, host.bank, host.applied = motion_id, bank, true
end

local function finished(p)
    local m = data.motions[p.motion_id]
    return m and not m.loops and motions.over(p)
end

-- The beta's doEnter: its motion goes on the carrier, which has just started.
function take_over(p, host)
    local move = host.move
    local carrier = move.carrier == "cIaiWpOff" and actions.sheathe_action(p)

    if move.keep then
        boost.hold(0)
    end

    if carrier then
        carrier:set_field("_Phase", IAI_HELD)

        if WP.motion_speed then
            -- cIaiWpOff sets the Quick Sheathe speed in its first update, before it can be held. The beta's moves start
            -- at normal speed.
            p.hunter:call(WP.motion_speed, 1.0)
        end
    end

    -- cBoostAction's doEnter spends the usage and calls off a Seikret that is on its way
    if move.usage then
        boost.request(move.usage)
        boost.events[#boost.events + 1] = { kind = "consume" }

        if API.no_pickup then
            p.hunter:call(API.no_pickup)
        end
    end

    local skill = WP.skill and p.hunter:call(WP.skill)

    if skill and DRAW_ATTACK[host.name] and API.draw_skill then
        skill:call(API.draw_skill, true)
    elseif skill and host.same and API.end_draw_skill then
        skill:call(API.end_draw_skill) -- the game ends it when an action starts, and this one goes on
    end

    actions.apply(p, host, data.bank, host.motion)

    if ENTER_TURN_UNDONE[host.name] and not host.same and WP.turn_to and WP.action_object then
        core.guard("start turn", redo_start_turn, p, host)
    elseif host.name == "double_slash" and host.stick and host.way and WP.turn_to and WP.action_object then
        -- Double Slash turns to the stick over _StartTurnTime
        core.guard("sheathing move turn", function()
            local action = base.current_action(p)
            if action then
                action:call(WP.turn_to, host.way, P.double_slash_turn, 0, 8)
            end
        end)
    elseif host.name == "renzoku_finish" then
        core.guard("finisher turn", movement.aim_start_turn, p)
    elseif host.name == "close_move" then
        core.guard("dash camera", movement.camera_to_target, p, host)
    elseif host.name == "iai_instant" then
        local e = data.burst and data.burst.instant -- effect on the hunter

        if e and WP.object then
            local handle = fx.play { path = e.path, parent = p.hunter:call(WP.object):call(WP.transform),
                joint = e.joint, offset = e.offset, rotate = e.rotate, scale = e.scale }

            if handle then
                sound.trigger(p.hunter, INSTANT_SOUND)
            end
        end
    end
end

function actions.arrive(p)
    local host = wp03.host
    local now = host and not host.applied and core.look(p)

    if now and now.category == host.action[1] and now.index == host.action[2] then
        take_over(now, host)
    end
end

-- Keeps the beta motion on the carrier, starts the next or loop motion, and ends when the action changes.
function actions.drive(p, host, dt)
    local move = host.move
    local on_carrier = p.category == host.action[1] and p.index == host.action[2]
    local carrier = on_carrier and move.carrier == "cIaiWpOff" and actions.sheathe_action(p)
    if carrier then
        -- The beta counts IAI_TIME from the start of the move, so the carrier's timer gets what is left. The
        -- carrier is kept out of its phases, which set the stance's motions and the motion speed.
        local limit = IAI_TIME[host.name]
        carrier:set_field("_WaitTimer", limit and math.max(limit - host.time, 0.0) or 10.0)

        if not host.applied or host.bank == data.bank then
            carrier:set_field("_Phase", IAI_HELD)
        end
    end

    if move.back and host.went_on == p.category * 1000 + p.index and not parts.on_action(p, "cIdle", "cIdleTurn") then
        -- walking, Focus Mode or another action the beta's gesture goes on over: continue it on the sub layers
        local requested = host.requested
        host.requested = true
        wp03.stop()

        if not wp03.gesture and not host.taken then -- a newer one or another sub action plays over it
            parts.gesture(p, host.name, host.frame, requested)
        end

        return
    end

    if not host.applied then
        host.wait = host.wait + 1

        if on_carrier then
            take_over(p, host)
        elseif host.actions ~= kit.actions or host.wait > 6 then
            wp03.stop() -- a hit, or a row of the game's table that comes first
        else
            core.request_action(p.hunter, host.action[1], host.action[2])
            parts.claim(host.below)
        end

        return
    end

    if not on_carrier then
        -- In the beta the stance always ends in the Offset Slash, and the multislash in its finisher. Do the same
        -- if the carrier ended by itself.
        local from, name = host.motion, host.name

        if move.back and parts.on_action(p, "cIdle", "cIdleTurn") then
            -- the idle action changed, so continue the gesture on the new one
            host.action, host.lost = { p.category, p.index }, 0
            motions.set(p, data.bank << 12 | host.motion, host.frame or 0)
            return
        end

        local sheathed, idle = data.actions.cIaiEnd, data.actions.cIdle
        local ended = (name == "boost_action" and sheathed ~= nil
                and p.category == sheathed[1] and p.index == sheathed[2])
            or ((name == "boost_action" or name == "renzoku") and idle ~= nil
                and p.category == idle[1] and p.index == idle[2])
        wp03.no_jump = name == "boost_action"
        wp03.stop()

        if ended and name == "renzoku" then
            -- Only motion 20 advances the phase. Its entry links (61/62) still use phase 1.
            if not actions.finish_renzoku(p, host.ended or host.seen or 0) then
                wp03.owed = 10
            end
        elseif ended then
            wp03.start(p, "finish", from)
        end

        return
    end

    if p.bank ~= host.bank then
        host.lost = host.lost + 1 -- a motion change is visible one frame late
        if host.lost > 2 then
            if move.loop or (carrier and host.bank == data.bank) or not host.frame then
                actions.apply(p, host, data.bank, host.motion) -- the carrier set its own motion
                host.lost, host.frame = 0, host.frame or 0
            else
                wp03.stop()
            end
        end

        return
    end

    host.lost = 0

    if host.stale then
        host.stale.age = host.stale.age + 1
        if p.frame >= host.stale.frame and host.stale.age <= 3 then
            return
        end

        host.stale = nil
    end

    host.time = host.time + dt
    host.frame = p.frame

    if host.bank ~= data.bank then -- Special Sheathe loop, ended by the carrier's timer
        if host.time >= (IAI_TIME[host.name] or 4.5) + 0.5 then -- the timer did not end it
            local idle = data.actions.cIaiEnd
            if idle then
                core.request_action(p.hunter, idle[1], idle[2])
            end

            wp03.stop()
        end

        return
    end

    if finished(p) then
        -- Only if the start motion is still the current one. The snapshot can show it for one more frame after the
        -- stance changed to a turn or to standing.
        local after = (move.next and move.next[p.motion_id])
            or (move.loop and p.motion_id == host.motion and move.loop[p.motion_id])
        if after then
            if host.from and not host.rate then -- _TurnMoveRate.z = distance covered / _MotionMoveZ
                local way = core.position(p.hunter) - host.from
                way.y = 0
                host.rate = way:length() / P.finish_move_z
            end

            actions.apply(p, host, data.bank, after)
        elseif move.loop and p.motion_id == host.motion then
            actions.apply(p, host, data.bank, p.motion_id) -- stance loop
        elseif move.sheathe then
            -- back to the carrier's own loop
            if carrier then
                carrier:set_field("_Phase", IAI_LOOP)
            end

            actions.apply(p, host, data.main_bank, SHEATHE_LOOP)
        elseif move.back and not host.held and motions.hold_last_frame(p, dt) then
            host.held = true -- the last frame once more, see motions.hold_last_frame
        elseif move.back then
            local rest = wp03.rest[p.category * 1000 + p.index]
            if rest then
                motions.set(p, rest[1] << 12 | rest[2]) -- back to the stance's own motion
            else
                core.request_action(p.hunter, host.action[1], host.action[2])
            end

            wp03.stop()
        end
    end
end

local function phase_of(motion, frame)
    local index = 0

    for i, key in ipairs(motion.phase) do
        if frame >= key[1] then
            index = i - 1
        end
    end

    return math.min(index, 4)
end

-- The multislash always goes to its finisher, on Evade or when the slashes stop.
function actions.finish_renzoku(p, frame)
    wp03.phase = phase_of(data.motions[20], frame) -- the finisher's strength depends on how far the multislash got
    return wp03.start(p, "renzoku_finish")
end

return actions
