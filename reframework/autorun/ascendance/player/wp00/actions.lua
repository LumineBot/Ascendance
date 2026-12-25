local core = require("ascendance.core")
local motions = require("ascendance.motions")
local boost = require("ascendance.player.common.boost")
local kit = require("ascendance.kit")
local data = require("ascendance.data.wp00")
local base = require("ascendance.player.wp00.base")

local actions = {}

local wp00 = base.weapon
local parts = wp00.parts
local WP = base.API

local API = core.api {
    components = { "app.AppActionUtil.cActionParamEditableArray`1<app.cCharacterActionComponentBase>",
        "get_DataArray()" },
    get_motion = { "app.cSetMotionID", "get_MotionSetID()" },
    set_motion = { "app.cSetMotionID", "setMotionSetID(System.UInt32)" },
    has_attr = { "app.cHunterActionBase", "isAttr(app.HunterDef.ACTION_ATTR)" },
    on_attr = { "app.cHunterActionBase", "onAttr(app.HunterDef.ACTION_ATTR)" },
    off_attr = { "app.cHunterActionBase", "offAttr(app.HunterDef.ACTION_ATTR)" },
    action_arg = { "app.cHunterContext", "get_ActionArg()" },
    start_on = { "app.cHunterActionArg", "get_IsEnableStartInputWorldDir()" },
    start_dir = { "app.cHunterActionArg", "get_StartInputWorldDir()" },
}

local KEEP_DRAW_SKILL = core.enum("app.HunterDef.ACTION_ATTR", "KEEP_SKILL_WP_ON")
local NO_START_TURN = core.enum("app.HunterDef.ACTION_START_TURN_TYPE", "NONE")
local NO_MOTION = 0xFFFFFFFF
local NO_HIT_STOP = -361180672       -- PlayerDef.HIT_STOP_TYPE_Fixed.INVALID
local START_TURN = 0.2               -- seconds to turn to the stick when a move starts

-- gimmick ends the carrier's charge effect. The beta exempts charges and cBoostAction2
-- (endWpGimmickType0304_onActionEnter, 0x5d1ac80).
local MOVES = {
    -- Boosted Leaping Slash (cBoostAction). `other`: it can follow its carrier, an action cannot restart itself.
    leap = { beta = "cBoostAction", carrier = "cParrySlashForward", other = "cParrySlash", motion = 40,
        usage = "ACTION", boost = true, plain = true, walk = 341, gimmick = true,
        guide = "WP00_EXP_BOOST_ACTION",
        refuse = kit.set("cCharge", "cSideSlash", "cParrySlashHitS", "cParrySlashHitM", "cParrySlashHitL") },
    -- boosted Offset Rising Slash (cBoostAction2)
    offset = { carrier = "cParrySlash", motion = 50, hold = 300, armor = true, boost = true,
        guide = "WP00_EXP_BOOST_ACTION2",
        met = "WP00_EXP_BOOST_ACTION2_MIDDlE_SUCCESS",
        refuse = kit.set("cParrySlashHitS", "cParrySlashHitM", "cAttackToWalk") },
    -- Offset Return Stroke (cBoostAction2ParryCharge, cBoostAction2ParryAttack)
    stroke_charge = { carrier = "cParryCharge", hold = 300, guide = "WP00_EXP_BOOST_ACTION2_PARRY_CHARGE",
        fields = { _ChargeStartMotion = base.id(54), _ChargeMotion = base.id(55), _JustChargeMotion = base.id(57),
            _IsTurnJustMotUpper = false, _AimTurnMotionL = NO_MOTION, _AimTurnMotionR = NO_MOTION,
            _AimSuddenTurnMotionL = NO_MOTION, _AimSuddenTurnMotionR = NO_MOTION } },
    stroke = { beta = "cBoostAction2ParryAttack", carrier = "cParrySlash", motion = 56, hold = 300, armor = true,
        guide = "WP00_EXP_BOOST_ACTION2_PARRY_ATTACK",
        met = "WP00_EXP_BOOST_ACTION2_PARRY_ATTACK_MIDDLE_SUCCESS",
        refuse = kit.set("cCharge", "cSideSlash", "cParrySlashHitS", "cParrySlashHitM", "cAttackToWalk") },
    -- Follow-up Spinslam Slash (cBoostAction2Success)
    spin = { carrier = "cParrySlash", motion = 53, hold = 400, armor = true, boost = true, plain = true, walk = 341,
        gimmick = true, guide = "WP00_EXP_BOOST_ACTION2_SUCCESS",
        refuse = kit.set("cCharge", "cSideSlash", "cParrySlashHitS", "cParrySlashHitM", "cParrySlashHitL") },
    -- walking Offset Rising Slash charge from a draw (cIdleToMoveParryCharge, cMoveParryChargeStop, cMoveParrySlash)
    walk_charge = { carrier = "cParryCharge", hold = 300,
        fields = { _ChargeStartMotion = base.id(3), _JustChargeMotion = NO_MOTION } },
    walk_slash = { beta = "cMoveParrySlash", carrier = "cParrySlash", motion = 2, hold = 300, armor = true,
        refuse = kit.set("cAttackToWalk") },
    -- the next charge right after a slash that hit (cHitStopVSlashToStrongCharge, cHitStopStrongVSlashToSpilitCharge)
    hit_strong = { carrier = "cStrongCharge", hold = 200, gimmick = true,
        fields = { _ChargeStartMotion = base.id(20) } },
    hit_true = { carrier = "cSpiritCharge", gimmick = true, fields = { _ChargeStartMotion = base.id(21) } },
    -- True Charged Slash: Destruction (cSpiritVerticalSlashLv4)
    destruction = { beta = "cSpiritVerticalSlashLv4", carrier = "cSpiritVerticalSlash2", motion = 75, hold = 500,
        armor = true,
        guide = "WP00_EXP_SPIRIT_VERTICAL_SLASH_LV4" },
    -- Leaping Wide Slash after a full offset (cSpiritSideSlashParryHitL), then its dash (cSpiritSideSlashCloseMove)
    side_hit = { carrier = "cParrySlashHitL", hold = 300, guide = "INVALID",
        tail = { class = "cCloseMove", name = "side_dash" } },
    side_dash = {},
}

-- cSpiritCharge while boosted: its own loop, no level motion, no turning toward the aim
local TRUE_CHARGE = { _ChargeMotion = base.id(76), _JustChargeMotion = NO_MOTION, _AimTurnMotionL = NO_MOTION,
    _AimTurnMotionR = NO_MOTION, _AimSuddenTurnMotionL = NO_MOTION, _AimSuddenTurnMotionR = NO_MOTION }
-- lead-ins from a full offset into the dash motion 20/482, the slinger shot at the target is on them
local DASH_LINKS = kit.set(13, 17, 87)

-- Expected types of the actions whose fields the script changes, in case a game update renumbers the actions.
actions.types = {
    cStrongCharge = "app.Wp00Action.cChargeBase",
    cSpiritCharge = "app.Wp00Action.cChargeBase",
    cParryCharge = "app.Wp00Action.cChargeBase",
    cParrySlash = "app.Wp00Action.cChargeAttackBase",
    cParrySlashForward = "app.Wp00Action.cChargeAttackBase",
    cSpiritVerticalSlash2 = "app.Wp00Action.cChargeAttackBase",
    cParrySlashHitL = "app.WpCommonActions.cParryHitBase",
    cCloseMove = "app.WpCommonActions.cParryCloseMove",
}

function actions.action_of(p, class)
    local key = data.actions[class]
    local action = key and core.action(p.hunter, key[1], key[2])
    if not action or (actions.types[class] and not action:get_type_definition():is_a(actions.types[class])) then
        return nil
    end

    return action
end

function actions.action_arg(p)
    local context = WP.context and p.hunter:call(WP.context)
    return context and API.action_arg and context:call(API.action_arg) or nil
end

-- Fields the script has changed. The running move and the next one can hold the same field, so each field keeps the
-- game's own value, then one entry per move. The last entry is the one written.
local changed = {}

local function write(field, value)
    if type(field.name) == "number" then
        field.object:call(value and API.on_attr or API.off_attr, field.name)
    elseif field.name == "_RootSubActionId" then
        core.set_root_sub(field.object, value)
    elseif field.name then
        field.object:set_field(field.name, value)
    else
        field.object:call(API.set_motion, value)
    end
end

-- Changes a field and records it in `notes`, restore(notes) undoes it. No name: the motion of a cSetMotionID. A number:
-- an action attribute.
local function claim(notes, object, name, value)
    local key = object:get_address() .. ":" .. (name or "")
    local field = changed[key]

    if not field then
        local own

        if type(name) == "number" then
            own = object:call(API.has_attr, name) == true
        elseif name == "_RootSubActionId" then
            own = core.root_sub(object)
        elseif name then
            own = object:get_field(name)
        else
            own = object:call(API.get_motion)
        end

        field = { key = key, object = object, name = name, values = { { value = own } } }
        changed[key] = field
    end

    field.values[#field.values + 1] = { owner = notes, value = value }
    notes[#notes + 1] = field
    write(field, value)
end

function actions.change(notes, object, fields)
    for name, value in pairs(fields) do
        claim(notes, object, name, value)
    end
end

local function no_start_turn(notes, action)
    local turn = action:get_field("_StartTurnInfo")
    if turn and turn:get_type_definition():is_a("app.cHunterActionTurnInfo") then
        actions.change(notes, turn, { _StartTurnType = NO_START_TURN })
    end
end

-- The carrier's own start turn type again. The next action reads it as the previous one's (base game 0x87471a0).
function actions.own_start_turn(notes, action)
    local turn = action:get_field("_StartTurnInfo")
    local field = turn and changed[turn:get_address() .. ":_StartTurnType"]
    if field then
        claim(notes, turn, "_StartTurnType", field.values[1].value)
    end
end

function actions.change_motion(notes, action, motion)
    local holder = action:get_field("_SetMotionID")
    if not holder or not API.get_motion or not API.set_motion then
        return false
    end

    claim(notes, holder, nil, motion)
    return true
end

-- The motion cAttackToWalk plays belongs to the action it follows.
local NEXT_MOVE = "app.PlayerCommonActionComponent.acNextMoveSetting"

local function walk_out_with(notes, action, motion)
    local array = action:get_field("_ActionComponentArray")
    local list = array and API.components and array:call(API.components)

    for i = 0, list and list:get_size() - 1 or -1 do
        local component = list:get_element(i)
        local setting = component and component:get_type_definition():is_a(NEXT_MOVE)
            and component:get_field("<Setting>k__BackingField")

        if setting then
            claim(notes, setting, "StartMotionFront", data.main_bank << 12 | motion)
        end
    end
end

function actions.restore(notes)
    for i = #notes, 1, -1 do
        local field = notes[i]
        local values, last = field.values, false
        notes[i] = nil

        for at = #values, 2, -1 do
            if values[at].owner == notes then
                last = last or at == #values
                table.remove(values, at)
            end
        end

        if last then
            pcall(write, field, values[#values].value)
        end

        if #values == 1 then
            changed[field.key] = nil
        end
    end
end

function actions.drop_host()
    local host = wp00.host
    wp00.host = nil

    while host do
        actions.restore(host.notes)
        host = host.before
    end
end

function actions.show_standing(p, host)
    motions.set(p, base.id(base.STANDING[host.name].motion))
    host.shown, host.class = true, wp00.class
end

-- The rows below the script's in the beta's tables (tools/out/btdec), by move or action. Where none is listed, the
-- evasions, the guard and the sheathes come first.
local EVADES = "dodge sheathe slinger whetstone aim walk"

local BELOW = {
    offset = "fall guard " .. EVADES, cVerticalFlyLand = "fall guard " .. EVADES,
    cWallDashAttackLand = "fall guard " .. EVADES, cSlidingSlash2Land = "fall guard " .. EVADES,
    cGuardReaction_Tech = "fall guard dodge walk", cGuardReaction_TechMiddle = "fall guard dodge walk",
    cWpOn = "sheathe slinger walk", cWpMoveOn = "walk", cSpiritCharge = "walk",
}

-- The same for the Boost on gesture: an action the game starts in the same frame ends the one of a standing hunter.
local BELOW_GESTURE = {
    cIdle = "walk", cIdleTurn = "walk", cWpOff = "fall walk", cWpDodgeOff = "fall walk",
    cDodge = "guard attack " .. EVADES, cDodgeFront = "guard attack " .. EVADES, cDodgeBack = "guard attack " .. EVADES,
    cDodgeLeft = "guard attack " .. EVADES, cDodgeRight = "guard attack " .. EVADES,
}

-- The Boost gestures of a standing hunter run on the idle action. While moving they are on sub layers, see kit.lua.
local function stand(p, name)
    local below = BELOW_GESTURE[wp00.class] or "attack " .. EVADES
    local cut = not parts.on_action(p, "cIdle", "cIdleTurn")

    if not parts.on_action(p, "cIdle", "cIdleTurn") then
        local idle = data.actions.cIdle
        if not core.request_action(p.hunter, idle[1], idle[2]) then
            return false
        end
    end

    actions.drop_host()
    wp00.host = { name = name, standing = true, cut = cut, notes = {}, wait = 0, lost = 0, actions = kit.actions }
    parts.claim(below)

    if parts.on_action(p, "cIdle", "cIdleTurn") then
        actions.show_standing(p, wp00.host)
    end

    return true
end

-- Apply data.sub_roots before entry. On a reused carrier, request the root immediately
-- (HunterCharacter.doBaseActionEnter, beta 0x85d7e0).
function wp00.sub_rules(p, host, name, again)
    local action = actions.action_of(p, host.class)
    local sub = name and (data.sub_roots or {})[name]
    if not action or (name and not sub) then
        return
    end

    local function take(field, now)
        local record = changed[action:get_address() .. ":" .. field]
        local want = sub and sub[field]

        if not sub and record then
            want = record.values[1].value
        end

        if now ~= nil and want ~= nil and now ~= want then
            claim(host.notes, action, field, want)
        end
    end

    take("_SubMotionInfluence", action:get_field("_SubMotionInfluence"))
    take("_RootSubActionId", core.root_sub(action))

    if again and (not sub or sub.resets) then
        core.request_root(p.hunter, action)
    end
end

-- Starts a move. The carrier's motion and fields are set before the request, so the game starts it with them.
function wp00.start(p, name)
    if base.STANDING[name] then
        return stand(p, name)
    end

    local move = MOVES[name]
    if move.usage and not boost.available(move.usage) then
        return false
    end

    local class = wp00.class == move.carrier and move.other or move.carrier
    local key, action = data.actions[class], actions.action_of(p, class)
    if not action then
        return false
    end

    local old = wp00.host
    if old and not old.entered then -- an earlier start whose action never began
        parts.turn_on(old)
        actions.restore(old.notes)
        old = old.before
    end

    local host = { name = name, move = move, class = class, key = key, notes = {}, wait = 0, before = old,
        actions = kit.actions }

    if move.motion and not actions.change_motion(host.notes, action, base.id(move.motion)) then
        return false
    end

    actions.change(host.notes, action, move.fields or {})
    core.guard("sub action", wp00.sub_rules, p, host, name)

    no_start_turn(host.notes, action)

    if move.boost and API.has_attr and API.on_attr and API.off_attr and KEEP_DRAW_SKILL then
        claim(host.notes, action, KEEP_DRAW_SKILL, false)
    end

    if move.walk then
        walk_out_with(host.notes, action, move.walk)
    end

    if move.plain then
        actions.change(host.notes, action, { _EnableDarkBladeSkill = false, _EnableUCSkill = false })
    end

    if name == "hit_true" and boost.active then
        actions.change(host.notes, action, TRUE_CHARGE)
        actions.change(host.notes, action, { _ChargeStartMotion = base.id(85) })
    elseif name == "side_hit" then
        local dash = actions.action_of(p, "cCloseMove")
        local stop = action:get_field("_HitStopType")
        if dash and stop then
            actions.change(host.notes, dash, data.side_dash)
            no_start_turn(host.notes, dash)
            actions.change(host.notes, stop, { _Value = NO_HIT_STOP })
        end
    end

    if not core.request_action(p.hunter, key[1], key[2]) then
        actions.restore(host.notes)
        return false
    end

    host.below = BELOW[wp00.move] or move.usage and parts.below_boost(p) or BELOW[wp00.class] or ""
    wp00.host, wp00.pending = host, nil
    parts.claim(host.below)
    return true
end

-- Requests a hosted move or one of the weapon's own actions. The game's table reads the same buttons, so other
-- requests are refused until it starts. `below`: the rows that come after it, if not those of BELOW.
function actions.go(p, target, below)
    if MOVES[target] then
        return wp00.start(p, target)
    end

    local key = data.actions[target]
    if not key or not core.request_action(p.hunter, key[1], key[2]) then
        return false
    end

    if target == "cSpiritSideSlash" and WP.parry_continue then
        p.handling:call(WP.parry_continue, false) -- its own offset counts, not the one before it
    end

    wp00.pending = { class = target, key = key, wait = 0, actions = kit.actions,
        below = below or BELOW[wp00.move or wp00.class] or "" }
    parts.claim(wp00.pending.below)
    return true
end

function actions.keep_asking(p)
    local wish = wp00.pending or (wp00.host and not wp00.host.entered and not wp00.host.standing and wp00.host) or nil
    if not wish then
        return
    end

    wish.wait = wish.wait + 1

    if wish == wp00.pending and wp00.class == wish.class then
        wp00.pending = nil
    elseif wish.actions == kit.actions and wish.wait <= 6 then -- not after an action the table put before it
        core.request_action(p.hunter, wish.key[1], wish.key[2])
        parts.claim(wish.below)
    elseif wish == wp00.pending then
        wp00.pending = nil
    else
        actions.restore(wish.notes)
        wp00.host = wish.before
    end
end

-- The hunter turns to the stick at the start of some moves. `now`: the move starts inside the carrier's action, whose
-- own start direction is older.
function actions.turn_to_stick(p, action, now)
    local arg, on, way = actions.action_arg(p), API.start_on, API.start_dir

    if now then
        on, way = WP.input_on, WP.input_dir
    end

    if arg and on and way and WP.turn_to and arg:call(on) == true then
        action:call(WP.turn_to, arg:call(way), START_TURN, 0, 8) -- SET_TYPE OVERWRITE, EaseType OutCubic
    end
end

-- The base game's cCloseMove starts 20/482 unless its dash motion plays already, which cuts a lead-in before its
-- slinger shot. The beta lets the lead-in finish, so while one plays it is set as the dash motion.
function actions.link_dash(p)
    local motion = p.layer:call(core.API.layer_motion)
    local playing = wp00.class == "cParrySlashHitL" and p.layer:call(core.API.layer_bank) == data.bank
        and DASH_LINKS[motion]

    if playing and not wp00.linked then
        local dash = actions.action_of(p, "cCloseMove")
        wp00.linked = {}

        if dash then
            actions.change(wp00.linked, dash, { _DashMotionSetID = base.id(motion) })
        end
    elseif not playing and wp00.linked then
        actions.restore(wp00.linked)
        wp00.linked = nil
    end
end

local function cut_short(host)
    wp00.host = nil
    parts.turn_on(host)
end

function actions.update_standing(p, host)
    local show = base.STANDING[host.name]
    local m = data.motions[show.motion]
    local idle = parts.on_action(p, "cIdle", "cIdleTurn")

    if not idle and host.went_on == p.category * 1000 + p.index then
        -- walking, Focus Mode or another action the beta's gesture goes on over: continue it on the sub layers
        wp00.host = nil

        if not wp00.gesture and not host.taken then -- a newer one or another sub action plays over it
            parts.gesture(p, host.name, host.frame, host.requested)
        end

        return
    end

    if not host.shown then
        host.wait = host.wait + 1

        if idle then
            actions.show_standing(p, host)
        elseif host.wait > 30 then
            cut_short(host)
        end

        return
    end

    if not idle then
        return cut_short(host)
    end

    if p.bank ~= data.bank or p.motion_id ~= show.motion then
        host.lost = host.lost + 1 -- a motion change is visible one frame late

        if host.class ~= wp00.class then -- the idle action changed, continue on the new one
            host.class, host.lost = wp00.class, 0
            motions.set(p, base.id(show.motion), host.frame or 0)
        elseif host.lost > 2 then
            cut_short(host)
        end

        return
    end

    host.lost, host.frame = 0, p.frame

    if host.name == "boost_on" and not host.requested and p.frame >= m.trigger.ActionTrg1[1] then
        host.requested = true
        kit.switch_on(true) -- no rumble, the motion has its own; ignores the cooldown the gesture started
    end

    if motions.over(p) and not host.held and motions.hold_last_frame(p, p.seconds) then
        host.held = true
    elseif motions.over(p) then
        local rest = wp00.rest[wp00.class] or wp00.rest.cIdle
        wp00.host = nil

        if rest then
            motions.set(p, rest)
        end
    end
end

actions.MOVES = MOVES
actions.TRUE_CHARGE = TRUE_CHARGE
actions.EVADES = EVADES

return actions
