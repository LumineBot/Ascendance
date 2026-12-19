local core = require("ascendance.core")
local motions = require("ascendance.motions")
local boost = require("ascendance.boost")
local bracer = require("ascendance.bracer")
local fx = require("ascendance.fx")
local kit = require("ascendance.kit")
local sound = require("ascendance.sound")
local data = require("ascendance.data.wp00")
local base = require("ascendance.wp00_base")
local actions = require("ascendance.wp00_actions")
local charge = require("ascendance.wp00_charge")
local guard = require("ascendance.wp00_guard")
local shield = require("ascendance.shield")
local commands = require("ascendance.wp00_commands")
local guide = require("ascendance.wp00_guide")

local wp00 = base.weapon
local parts = wp00.parts
local WP = base.API

local API = core.api {
    update = { "app.cHunterWp00Handling", "doUpdate()" },
    gimmick_end = { "app.cHunterWp00Handling", "endWpGimmickChargeLv_Type0304()" },
    weapon = { "app.HunterCharacter", "get_Weapon()" },
    grounded = { "app.CharacterBase", "get_Landed()" },
    set_grounded = { "app.CharacterBase", "set_Landed(System.Boolean)" },
    fly_strike_enter = { "app.Wp00Action.cPenetrateSlashFly", "doEnter()" },
    fly_strike_update = { "app.Wp00Action.cPenetrateSlashFly", "doUpdate()" },
    on_flag = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    on_weapon = { "app.HunterCharacter", "onWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    on_character = { "app.CharacterBase", "onContinueFlag(app.CharacterDef.CONTINUE_FLAG)" },
    motion_speed = { "app.HunterCharacter", "set_ActionMotionSpeed(System.Single)" },
    no_pickup = { "app.HunterCharacter", "requestGiveUpRidePorter()" },
    use_stamina = { "app.cHunterStamina", "requestUseStaminaContinuous(System.Single)" },
    skill = { "app.HunterCharacter", "get_HunterSkill()" },
    draw_skill = { "app.cHunterSkill", "startBttoWaza(System.Boolean)" },
    root_delta = { "app.HunterCharacter", "adjustMotionRootDelta(via.vec3, via.Quaternion)" },
    parry_result = { "app.btable.PlCommand.cWpParryResultCheck",
        "success(app.cPlayerBTableCommandWork, app.btable.PlCommand.cWpParryResultCheckArg)" },
    quest = { "app.MissionManager", "get_QuestDirector()" },
    award = { "app.cQuestDirector", "addQuestAwardCount(app.QuestDef.AwardID, System.UInt32)" },
    after_table = { "app.cMasterPlayerControllerEntity", "updateAfterBtable()" },
}

local VEC3 = sdk.find_type_definition("via.vec3")
local HYPER_ARMOR = core.enum("app.HunterDef.STATUS_FLAG", "HYPER_ARMOR")
local NO_DAMAGE = core.enum("app.HunterDef.STATUS_FLAG", "NO_DAMAGE")
local STAMINA_STOP = core.enum("app.HunterDef.STATUS_FLAG", "STAMINA_STOP_AUTO_RECOVER")
local DISABLE_AIM_TURN = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_AIM_TURN")
local NO_ROOT_TURN = core.enum("app.CharacterDef.CONTINUE_FLAG", "MOTION_ROOT_ROTATION_OFF")
local NO_FALL = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_STAND_FALL")
local OFFSET_AWARD = core.enum("app.QuestDef.AwardID", "AWARD_25")
local PARRY_MOVE, BOOST2_PARRY = 7, 8 -- charge types only the beta has
local WALK_STAMINA = data.walk_stamina -- per second

-- Boost keep priority of the base game's own actions (setBoostOnKeep)
local HOLD = {
    cCharge = 0, cStrongCharge = 200, cStrongVerticalSlash = 200, cStrongSideSlash = 200, cSpiritCharge = 500,
    cSpiritVerticalSlash = 500, cSpiritVerticalSlash2 = 500, cIdleToParryCharge = 300, cParryCharge = 300,
    cParrySlashHitS = 300, cParrySlashHitM = 300, cParrySlashHitL = 300, cCloseMove = 300, cCloseSlash = 300,
    cCloseSlash2 = 300, cGuardReaction_Small = 0, cGuardReaction_Middle = 0, cGuardReaction_Large = 0,
    cGuardReaction_Tech = 0, cGuardReaction_TechMiddle = 0, cGuardReaction_Block = 0, cBlockFinish = 0, cBlockEnd = 0,
    cPenetrateSlashHit = 0, cPenetrateSlashHitR = 0, cPenetrateSlashHitWeak = 0, cPenetrateSlashHitWeakR = 0,
}

-- base game attacks that get the damage rate of kit.armor in the beta
local ARMORED = kit.set("cParrySlash", "cParrySlashForward", "cSpiritSideSlash")

-- the beta's actions with attribute 86, which loop the bracer's guard glow with Boost on (updateBoostGauntletEffect,
-- beta 0x2910d4)
local GUARD_GLOW = kit.set("cGuard", "cGuardReaction_Small", "cGuardReaction_Middle", "cGuardReaction_Large",
    "cGuardReaction_Tech", "cGuardReaction_TechMiddle", "cGuardReaction_Laser", "cGuardReaction_Block",
    "cGuardReaction_PowerGuard", "cGuardLaserMoveF", "cGuardLaserMoveL", "cGuardLaserMoveR")

local PERFECT_GUARD = kit.set("cGuardReaction_Tech", "cGuardReaction_TechMiddle")
local LASER_GUARD = kit.set("cGuardReaction_Laser", "cGuardLaserMoveL", "cGuardLaserMoveR", "cGuardLaserMoveF")

-- moves of the base game whose weapon parts open in the beta (_EnableUCSkill)
local OPENING = kit.set("cIdleToParryCharge", "cParryCharge")

-- The beta's Offset Rising Slashes open them too, without the skill's shell (_NoCreateUCSkillShell, cParrySlash ctor
-- 0x836956c). The base game would create it, so the flag is raised by hand.
local UC_SLASH = kit.set("cParrySlash", "cParrySlashForward")
local UC_MOVES = kit.set("stroke", "walk_slash", "offset") -- the boosted one sets it in doEnter (beta 0x60fedd8)
local UC_SKILL = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP00_UCSKILL")

-- common actions a requested move may still start from
local STILL = kit.set("cIdle", "cIdleTurn", "cMove", "cMoveStop", "cMoveTurn", "cGuard", "cGuardReaction_Tech",
    "cGuardReaction_TechMiddle", "cGuardReaction_Block", "cWpOn", "cWpMoveOn", "cWpSpOn", "cWpMoveSpOn", "cAimIdle",
    "cAimWalk", "cAimWalkStop", "cBlockFinish")

-- The offset quest award counts once per move. The base game counts it every frame of a move with no reaction to a
-- partial offset.
local function count_offset(wp)
    if not wp00.offset_new or wp00.awarded or wp:call(WP.parry_state) < base.PARRY_HIT then
        return
    end

    wp00.awarded = true
    local manager = sdk.get_managed_singleton("app.MissionManager")
    local director = manager and API.quest and manager:call(API.quest)

    if director and API.award and OFFSET_AWARD then
        director:call(API.award, OFFSET_AWARD, 1)
    end
end

local function entered(p, wp, class)
    local from, left, host = wp00.class, wp00.move, wp00.host
    local walk = left == "walk_charge" and host and (host.before or host) or nil
    wp00.class, wp00.from, wp00.move, wp00.left = class, from, nil, left
    wp00.from_lead_in = left == "hit_strong" and host ~= nil and not host.through
    wp00.mashed, wp00.draw_frames = 0, 0
    wp00.entry_boost = boost.active
    wp00.awarded, wp00.offset_new = false, wp:call(WP.parry_state) < base.PARRY_HIT -- else it is the last move's offset
    wp00.no_jump = false

    if wp00.charge.fly and wp00.charge.fly.level then
        wp:set_field("_ChargeLevel", wp00.charge.fly.level) -- the game carried over the slide's level
    end

    local lv4 = wp00.charge.lv4 == true and wp:get_field("_ChargeLevel") == 3
    local switched, walked, marked = wp00.switched, wp00.walked, wp00.marked
    wp00.marked = nil
    wp00.charge = { lv4 = lv4, asked = base.REQUEST_NONE }
    wp00.switched, wp00.walked = false, class == "cAttackToWalk" and left == "leap"

    local armed = wp00.armed and class == "cSpiritCharge"
    wp00.armed = nil

    if wp00.tuned and not armed then
        actions.restore(wp00.tuned)
        wp00.tuned = nil
    end

    actions.restore(wp00.linked or {})
    actions.restore(wp00.finish_notes or {})
    wp00.linked, wp00.finish_notes = nil, nil

    if wp00.guard_notes and class ~= "cGuardEnd" and class ~= "cGuard" then
        actions.restore(wp00.guard_notes)
        wp00.guard_notes = nil
    end

    if class ~= "cGuard" then
        wp00.guard_kept = nil -- the guard after cBoostGuardEnd is a plain cGuard, which keeps nothing
    end

    if host and not host.entered and host.class == class then
        host.entered, wp00.move = true, host.name

        if host.before then
            actions.restore(host.before.notes)
            host.before = nil
        end
    elseif host and host.entered then
        local tail = host.move.tail
        if tail and tail.class == class then
            host.name, host.class, host.move = tail.name, class, actions.MOVES[tail.name]
            wp00.move = tail.name
        else
            actions.restore(host.notes)
            wp00.host = nil
        end
    elseif host and host.before then
        actions.restore(host.before.notes)
        host.before = nil
    end

    -- knocked down or the like: give up on what was requested
    local key = type(class) == "string" and data.actions[class]
    if not (key and key[1] == 2) and not STILL[class] then
        if wp00.host and not wp00.host.entered and not wp00.host.standing then
            actions.restore(wp00.host.notes)
            wp00.host = nil
        end

        wp00.pending = wp00.pending and wp00.pending.class == class and wp00.pending or nil
    end

    local name = wp00.move
    local action = actions.action_of(p, class)

    if name and actions.MOVES[name] and actions.MOVES[name].gimmick and API.gimmick_end then
        wp:call(API.gimmick_end)
    end

    if class == "cChargeFly" and from == "cWpSlidingOn" then
        -- the base game holds a jump out of a slide at the slide's level, the beta goes on charging
        wp00.charge.fly = { timer = wp:get_field("_ChargeTimer"), kind = core.enum("app.Wp00Def.CHARGE_TYPE", "FLY") }
    elseif class == "cBlockFinish" then
        -- the finisher asks for the usage once more when the Power Clash's update marked it, whatever Boost is now
        -- (cBlockFinish.doEnter, beta 0x5f738e7); with Boost on that only restarts the cooldown
        if marked then
            boost.request("GUARD_BLOCK_BOOST")
        end

        boost.add("GUARD_BLOCK")
    elseif class == "cWpSlidingOn" and API.no_pickup then
        p.hunter:call(API.no_pickup) -- the draw on a slope calls off a Seikret that is on its way (doEnter 0xcd17ea2)
    end

    if not action then
        return
    end

    -- the walking charge has attribute NEXT_DODGE_NO_JUMP (ctor 0x939095d), its stop does not
    if walk and not walk.stopped and action:get_type_definition():is_a("app.WpCommonActions.cDodge") then
        wp00.no_jump = true
    end

    if base.CHARGES[class] and (left == "leap" or walked) then
        wp00.charge.quick = "leap"
    end

    if name == "hit_strong" or name == "hit_true" then
        charge.hit_start(p, action, host)
    elseif armed then
        wp00.charge.full, wp00.charge.fresh, wp00.charge.released = true, true, false

        if switched then -- Boost came on during the previous action
            wp:set_field("_ChargeTimer", data.charge.types[2].time[4])
        end

        if from == "cTackle2" and wp00.perfect then
            wp00.charge.quick = "tackle"
        end
    elseif name == "stroke_charge" then
        wp00.charge.kind = BOOST2_PARRY

        if host.quick then
            wp00.charge.quick = "parry"
        end
    elseif name == "walk_charge" then
        wp00.charge.kind = PARRY_MOVE
        actions.turn_to_stick(p, action)

        local skill = from == "cWpOn" and API.skill and API.draw_skill and p.hunter:call(API.skill)
        if skill then
            skill:call(API.draw_skill, true)
        end
    elseif name == "leap" or name == "spin" then
        if WP.parry_continue then
            wp:call(WP.parry_continue, false) -- the carrier passes the offset result on, these two do not
        end
    end

    if name == "leap" then -- cBoostAction.doEnter
        boost.request(actions.MOVES.leap.usage)
        boost.events[#boost.events + 1] = { kind = "consume" }
        kit.boost_commands_off()
        boost.hold(0)
        actions.turn_to_stick(p, action)
        wp:set_field("_ChargeLevel", 0)
        wp00.charge.lv4 = false
    elseif name == "offset" then -- cBoostAction2
        boost.request("ACTION_2")
        kit.boost_commands_off()
    elseif name == "destruction" then
        wp:set_field("_IsSpiritSlashEnhanced", false)
    end

    wp00.perfect = false
end

local function raise_flags(p, wp)
    local class, name = wp00.class, wp00.move

    local function status(flag)
        if WP.on_status and flag then
            p.hunter:call(WP.on_status, flag)
        end
    end

    if (name and actions.MOVES[name].armor) or (not name and ARMORED[class]) then
        kit.armor(p)
    end

    if class == "cParrySlashHitL" then
        status(NO_DAMAGE)
        status(HYPER_ARMOR)
    elseif class == "cParrySlashHitM" or class == "cParrySlashHitS" then
        status(HYPER_ARMOR)
    elseif class == "cAttackToWalk" and PERFECT_GUARD[wp00.from] then
        local _, _, flags = base.tracks(p)

        if kit.in_window(flags, "ActionFlag1", p.frame) then
            status(base.GUARD)
        end
    elseif LASER_GUARD[class] then
        status(HYPER_ARMOR)
        kit.armor(p, data.charge.laser_rate)
    elseif class == "cPenetrateSlashFly" and wp00.from == "cWpFlyOn" and API.on_weapon and base.DRAWN_FOCUS_STRIKE then
        p.hunter:call(API.on_weapon, base.DRAWN_FOCUS_STRIKE) -- the button guide names the strike by it
    elseif UC_SLASH[class] and (not name or UC_MOVES[name]) and API.on_weapon and UC_SKILL then
        p.hunter:call(API.on_weapon, UC_SKILL)
    end

    if wp00.offset_new and base.met(wp:call(WP.parry_state)) then
        status(HYPER_ARMOR) -- for the rest of the move, after a full offset the game does it
    end

    -- no jump out of the dodge before the hunter has been on the ground once (cDodge.doUpdate 0x7f3d84)
    if wp00.no_jump and API.grounded and API.on_flag and NO_FALL then
        if p.hunter:call(API.grounded) == true then
            wp00.no_jump = false
        else
            p.hunter:call(API.on_flag, NO_FALL)
        end
    end

    if wp00.charge.full and wp00.charge.released and not wp00.charge.fresh then
        status(HYPER_ARMOR)
    end

    if (class == "cSpiritSideSlash" or name == "destruction") and WP.parry_continue then
        wp:call(WP.parry_continue, true) -- the next action gets the result of the offset
        count_offset(wp)
    end

    local host = wp00.host or {}

    if name == "leap" and host.turning and API.on_character and NO_ROOT_TURN then
        p.hunter:call(API.on_character, NO_ROOT_TURN)
    elseif name == "walk_charge" and not host.stopped then
        -- cMoveParryChargeBase.doUpdate (beta 0x6071422) charges stamina on the same ticks as STAMINA_STOP.
        local stamina = WP.stamina and p.hunter:call(WP.stamina)
        if stamina and API.use_stamina then
            stamina:call(API.use_stamina, WALK_STAMINA)
        end

        status(STAMINA_STOP)
    elseif name == "walk_slash" and API.on_flag and DISABLE_AIM_TURN and kit.steering(p) then
        p.hunter:call(API.on_flag, DISABLE_AIM_TURN)
    end

    -- The beta's fourth level sets parts bit 0x20 instead of the third's 0x10 (updateChargeParts, beta 0xc2f7f30), and
    -- no Great Sword condition reads it (cWp00CommonCondition.updateWp 0x1044d50).
    local weapon = wp00.charge.lv4 and wp:get_field("_EffectChargeLevel") == 3
        and API.weapon and p.hunter:call(API.weapon)
    local kind = weapon and weapon:get_type_definition()
    local parts_bits = kind and kind:is_a("app.Weapon") and kind:get_field("_CustomPartsConditionType")

    if parts_bits then
        local at = parts_bits:get_offset_from_base()
        local bits = weapon:read_byte(at)

        if bits & 0x10 ~= 0 then
            weapon:write_byte(at, bits & ~0x10 | 0x20)
        end
    end
end

-- Boost keep priority of the action that runs now (setBoostOnKeep in the beta's doUpdate of each).
local function hold_boost(p)
    local host = wp00.host
    local move = wp00.move and actions.MOVES[wp00.move]
    local hold = wp00.move and move.hold or HOLD[wp00.class]

    if wp00.move == "side_dash" then
        hold = nil
    elseif wp00.move == "hit_true" then
        -- the lead-in keeps with Boost at its start (0xbad79ec), the cSpiritCharge after it always (0x103f85b)
        hold = host and (host.through or host.boosted) and 500 or nil
    elseif wp00.class == "cVerticalSlash" then
        hold = p.handling:get_field("_ChargeLevel") ~= 0 and 0 or nil
    elseif wp00.class == "cTackle2" and wp00.from == "cStrongCharge" and not wp00.from_lead_in then
        hold = 200 -- the landed slash's lead-in is not a cStrongCharge (cTackle.doEnter 0x5f70d5f)
    elseif wp00.guard_kept and wp00.class == "cGuard" then
        local action = actions.action_of(p, "cGuard")
        hold = action and action:get_field("_Phase") == base.PHASE_START and 0 or nil
    end

    if hold then
        boost.hold(hold)
    end
end

-- actions that show the Boost Trigger's row all the time, without the sparkles of a trigger window
local HINTED = kit.set("cGuard", "cWpSpOn", "cWpMoveSpOn", "cGuardReaction_Block")

-- Right after the actions' update. The beta's actions decide these in their own update, so the requests start in the
-- next frame, then the weapon's updateBoost turns Boost on.
local function before_update(p, wp)
    core.guard("sheathed gesture", parts.cut_sheathed, p)
    core.guard("gesture end", parts.gestures_end, p)
    core.guard("dash lead-in", actions.link_dash, p)

    local category, index = core.live_action(p.hunter)
    local key = category and category * 1000 + index
    local fresh = key ~= nil and key ~= wp00.key
    wp00.fresh = fresh

    if fresh then
        wp00.key = key
        core.guard("action start", entered, p, wp, base.classes[key] or key)
    end

    core.guard("boost keep", hold_boost, p)

    -- Flag 319 selects the guide row before R1 can activate Boost (cGuardReaction_Block, beta 0xceeabf).
    wp00.trigger_row = not boost.active and HINTED[wp00.class] == true and boost.gauge >= boost.need()
    core.guard("power clash", guard.clash, p)
    core.guard("draw", commands.draw_update, p, fresh)
    core.guard("walking charge", commands.walk_update, p)
    core.guard("boost updates", kit.updated, "actions")

    core.guard("boost trigger", wp00.pull, p, parts.trigger_input())
    core.guard("true charge", charge.true_charge_update, p)
    core.guard("strong charge", charge.strong_charge, p)
    core.guard("boost updates", kit.updated, "handling")
    core.guard("charge", charge.before, p, wp)
end

-- The swing, gear and footstep curves of the beta's action behind the current move. A standing Boost gesture is a sub
-- action over the idle one, unless it cut another action short (WpCommon_Pack 0x618c90).
function wp00.sound_curves(p)
    local host, curves = wp00.host, data.sound_curves or {}
    local name = host and host.entered and wp00.move or nil

    if host and host.standing then
        name = host.shown and host.cut and host.name == "boost_on" and "boost_on" or nil
    elseif name == "walk_charge" and host.stopped then
        name = "walk_stop"
    elseif (name == "hit_strong" or name == "hit_true") and host.through then
        name = nil -- the charge itself
    end

    local want = name and curves[name]
    if want ~= wp00.curves then
        wp00.curves = want
        sound.curves(p.hunter, want, wp00.fresh)
    end
end

local function after_update(p, wp)
    local host = wp00.host

    if host and host.standing and not host.shown and (wp00.class == "cIdle" or wp00.class == "cIdleTurn") then
        core.guard("standing gesture", actions.show_standing, p, host) -- the idle action asked for has just started
    end

    core.guard("charge", charge.after, wp)
    core.guard("track filters", charge.filter_tracks, p)
    core.guard("move flags", raise_flags, p, wp)
    core.guard("perfect guard", shield.perfect, wp00, p)
    core.guard("move sound curves", wp00.sound_curves, p)
end

function wp00.update(p, dt)
    if not wp00.ready or not core.same(wp00.motion, p.motion) or core.bank_lost(p.motion) then
        wp00.ready = core.attach_bank(p.motion, data.resource.bank)
        wp00.motion = p.motion
        actions.drop_host()
        actions.restore(wp00.guard_motions or {})
        wp00.boosted = boost.active -- new hunter, so Boost did not just run out
        wp00.guarding, wp00.guard_motions, wp00.arm = nil, {}, nil
        actions.restore(wp00.opening or {})
        wp00.opening = {}

        for class in pairs(OPENING) do
            local action = actions.action_of(p, class)

            if action then
                actions.change(wp00.opening, action, { _EnableUCSkill = true })
            end
        end

        if not wp00.ready then
            return
        end
    end

    if not wp00.class then -- the weapon update has not run yet
        return
    end

    if not wp00.host and p.drawn and p.bank ~= data.bank and parts.on_action(p, "cIdle", "cIdleTurn") then
        wp00.rest[wp00.class] = p.bank << 12 | p.motion_id
    end

    actions.keep_asking(p)

    if wp00.host and wp00.host.standing then
        core.guard("standing gesture", actions.update_standing, p, wp00.host)
    end

    core.guard("gesture", parts.update_gesture, p, dt)
    core.guard("sheathed gesture", parts.update_sheathed, p)

    local _, cancel, flags = base.tracks(p)
    wp00.draw_frames = wp00.draw_frames + 1
    parts.inputs(p)
    parts.boost_on(p)
    parts.boost_over(p)
    parts.ask()

    wp00.push, wp00.speed, wp00.window = nil, nil, false

    local host = wp00.host

    core.guard("tackle", charge.tackle, p, flags)
    core.guard("guard", guard.update, p, cancel, dt)
    core.guard("follow-ups", commands.follow_ups, p, host, dt, flags, cancel)

    if API.motion_speed and (wp00.speed or wp00.sped) then -- the beta sets the motion speed every frame
        p.hunter:call(API.motion_speed, wp00.speed or 1.0)
        wp00.sped = wp00.speed ~= nil
    end
end

function wp00.late(p)
    if not wp00.class then
        return
    end

    local entry, filters = base.tracks(p), charge.filters_on(p)
    bracer.tracks(p, charge.bracer_entry(p, entry), filters, boost.active and GUARD_GLOW[wp00.class] == true)
    parts.effect_sounds(p, entry and entry.effect_sounds or nil, filters)

    for _, span in ipairs(entry and entry.timer_rate or {}) do
        if p.frame >= span[1] and p.frame <= span[2] then
            boost.motion_rate = span[3]
        end
    end

    local host = wp00.host
    local show = host and host.standing and host.shown and base.STANDING[host.name]

    if show and not host.sounded and p.bank == data.bank and p.motion_id == show.motion
        and p.frame >= show.sound[1] then
        host.sounded = true
        sound.trigger(p.hunter, show.sound[2])
    end

    bracer.cue(wp00.window, p.hunter)
    core.guard("charge glow", charge.glow, p)

    if wp00.tackle_glow and wp00.tackle_glow.started then
        fx.stop(wp00.tackle_glow)
        wp00.tackle_glow = nil
    end
end

function wp00.leave()
    actions.drop_host()
    actions.restore(wp00.tuned or {})
    actions.restore(wp00.linked or {})
    actions.restore(wp00.finish_notes or {})
    actions.restore(wp00.guard_notes or {})
    actions.restore(wp00.guard_motions or {})
    actions.restore(wp00.opening or {})

    if wp00.glow then
        fx.stop(wp00.glow)
    end

    if wp00.tackle_glow then
        fx.stop(wp00.tackle_glow)
    end

    wp00.host, wp00.pending, wp00.tuned, wp00.linked, wp00.guard_notes, wp00.glow = nil, nil, nil, nil, nil, nil
    wp00.tackle_glow, wp00.guard_kept = nil, nil
    wp00.finish_notes, wp00.arm = nil, nil
    wp00.gesture, wp00.sheathed, wp00.key, wp00.class, wp00.move, wp00.curves = nil, nil, nil, nil, nil, nil
    wp00.boost_press, wp00.refused, wp00.kept = nil, false, {}
    wp00.ready, wp00.guarding, wp00.perfect, wp00.fake, wp00.armed = false, nil, false, false, nil
    wp00.game_class, wp00.before_draw, wp00.after_draw = nil, nil, nil
    wp00.charge = {}
end

function wp00.install()
    local stock = {}

    for i, row in ipairs(data.charge.clash_stock) do
        stock[i] = { Power = row[1], Value = row[2] }
    end

    shield.clash_stock(wp00, stock)

    local handling = sdk.find_type_definition("app.cHunterWp00Handling")

    local function own(this)
        local p = core.player
        return p and p.handling and kit.current == parts and core.cfg.enabled
            and sdk.to_managed_object(this):get_address() == p.handling:get_address() and p or nil
    end

    if handling and API.update and WP.charge_rate and WP.seconds
        and WP.get_overheat and WP.set_overheat and charge.OPTIONAL then
        local p

        sdk.hook(handling:get_method(API.update), function(args)
            p = own(args[2])

            if p then
                core.guard("weapon update", before_update, p, p.handling)
            end
        end, function(retval)

            if p then
                core.guard("weapon update", after_update, p, p.handling)
            end

            return retval
        end)
    end

    charge.install(handling, own)

    -- The beta's aerial Focus Strike skips its landing check in its first update (_IsEnterFrame, beta 0x97b8c23), the
    -- base game's lands at once if the hunter still counts as landed (0x98c600e).
    if API.fly_strike_enter and API.fly_strike_update and API.grounded and API.set_grounded then
        local strike = sdk.find_type_definition("app.Wp00Action.cPenetrateSlashFly")
        local first, lifted

        local function mine(this)
            local p = core.player
            local action = p and kit.current == parts and core.cfg.enabled
                and actions.action_of(p, "cPenetrateSlashFly")
            return action and action:get_address() == sdk.to_managed_object(this):get_address() and p or nil
        end

        sdk.hook(strike:get_method(API.fly_strike_enter), function(args)
            core.guard("aerial strike", function()
                first = first or mine(args[2]) ~= nil
            end)
        end)

        sdk.hook(strike:get_method(API.fly_strike_update), function(args)
            core.guard("aerial strike", function()
                local p = first and mine(args[2])
                if not p then
                    return
                end

                first = false

                if p.hunter:call(API.grounded) == true then
                    lifted = p.hunter
                    lifted:call(API.set_grounded, false)
                end
            end)
        end, function(retval)

            if lifted then
                core.guard("aerial strike", function() lifted:call(API.set_grounded, true) end)
                lifted = nil
            end

            return retval
        end)
    end

    charge.install_tackle()

    if API.parry_result then
        sdk.hook(sdk.find_type_definition("app.btable.PlCommand.cWpParryResultCheck"):get_method(API.parry_result),
            function(args)
                local p = core.player
                if not p or kit.current ~= parts or not core.cfg.enabled or kit.not_ours(p, args[3]) then
                    return
                end

                if wp00.awarded then
                    return sdk.PreHookResult.SKIP_ORIGINAL -- counting is all it does
                end

                wp00.awarded = true
            end, function(retval) return retval end)
    end

    if API.root_delta and VEC3 then
        sdk.hook(sdk.find_type_definition("app.HunterCharacter"):get_method(API.root_delta), function(args)
            local push, p = wp00.push, core.player
            if push and p and sdk.to_managed_object(args[2]):get_address() == p.hunter:get_address() then
                for axis, more in pairs(push) do
                    sdk.set_native_field(args[3], VEC3, axis, sdk.get_native_field(args[3], VEC3, axis) + more)
                end
            end
        end)
    end

    commands.install_slinger()
    guide.install_combo()

    -- Carry excess frames across the Wide Slash link before actions update
    -- (updateLinkedMotion 0x543d7e3, 0x543d75a, CharacterBase.updateCore 0x543bda0).
    if API.after_table then
        local controller = sdk.find_type_definition("app.cMasterPlayerControllerEntity")
        sdk.hook(controller:get_method(API.after_table), function(args)
            local p, cut = core.player, data.cut_link
            if not p or not p.entity or kit.current ~= parts or not core.cfg.enabled
                or sdk.to_managed_object(args[2]):get_address() ~= p.entity:get_address() then
                return
            end

            if wp00.class == "cUpSlash" and p.bank == data.main_bank and p.motion_id == cut[1] and p.frame >= cut[2]
                and not wp00.cut then
                wp00.cut = true
                core.guard("lead-in cut", motions.set, p, data.main_bank << 12 | cut[3], cut[4] + p.frame - cut[2])
            elseif wp00.class ~= "cUpSlash" then
                wp00.cut = false
            end
        end)
    end

    commands.install_draw()
    guide.install_log()
    commands.install_requests()
end

-- For online.lua. The carriers are the actions checked not to read the marked value of their sync message.
wp00.online = {
    bank = data.bank,
    resource = data.resource.bank,
    motions = data.motions,
    actions = data.actions,
    carrier_classes = { "cSideSlash", "cSpiritSideSlash", "cSpiritCharge", "cSpiritVerticalSlash",
        "cSpiritVerticalSlash2", "cIdleToParryCharge", "cParryCharge", "cParrySlash", "cParrySlashForward",
        "cParrySlashHitL", "cCloseSlash", "cCharge", "cStrongCharge", "cStrongSideSlash" },
    pair_classes = { { "cSpiritVerticalSlash", "cSpiritVerticalSlash2" }, { "cParrySlash", "cParrySlashForward" },
        { "cParryCharge", "cIdleToParryCharge" } },
}

return wp00
