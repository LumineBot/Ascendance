local core = require("ascendance.core")
local motions = require("ascendance.motions")
local boost = require("ascendance.boost")
local bracer = require("ascendance.bracer")
local kit = require("ascendance.kit")
local sound = require("ascendance.sound")
local data = require("ascendance.data.wp03")
local base = require("ascendance.wp03_base")
local movement = require("ascendance.wp03_movement")
local actions = require("ascendance.wp03_actions")
local charge = require("ascendance.wp03_charge")
local hits = require("ascendance.wp03_hits")
local commands = require("ascendance.wp03_commands")
local followups = require("ascendance.wp03_followups")
local guide_id = require("ascendance.wp03_guide")

local wp03 = base.weapon
local parts = wp03.parts
local TACHI = wp03.type
local WP = base.API

local API = core.api {
    handling_update = { "app.cHunterWp03Handling", "doUpdate()" },
    use_stamina = { "app.cHunterStamina", "requestUseStaminaContinuous(System.Single)" },
    camera_flag = { "app.cHunterCameraRequest", "onFlag(app.cHunterCameraRequest.FLAG)" },
}

wp03.guide_id = guide_id

local P = data.params -- the beta's action data, global parameters and stamina costs
local STANCE_STAMINA = P.stance_stamina -- per second

local VIA_FILTERS = { [base.VIA_CHARGE] = true }

-- Boost keep priority of cSlash1..3 at red, by motion (setBoostOnKeep in their doUpdate)
-- 327 and 328 lead into 285 to 287
local RED_SLASH = { [285] = 200, [286] = 200, [287] = 200, [288] = 200, [289] = 300, [327] = 200, [328] = 200 }

-- The counter's success sound sets this parameter for 3 seconds. While it is 1, the Instant's sounds use their
-- second variant.
local MIKIRI_PARAMETER = { 830237709, 1.0, 3.0, 0.0 } -- { id, value, seconds, value afterwards }

-- for the finisher, while _MotionPhase is 1
local NO_LOCKON = core.enum("app.cHunterCameraRequest.FLAG", "DISABLE_LOCKON")

local updates = {} -- what the beta's actions do in their own update, from the weapon's update

-- The swing, gear and footstep curves of the beta's action behind the current move. Over the idle action the standing
-- Boost gestures are sub actions, only out of another action the Boost on is a base action of its own.
local function sound_curves(p)
    local host, want = wp03.host, nil
    local category, index = core.live_action(p.hunter)

    if host and host.applied and category == host.action[1] and index == host.action[2]
        and not (host.move.back and host.same) then
        want = (data.sound_curves or {})[host.name]
    end

    if want ~= wp03.curves then
        wp03.curves = want
        sound.curves(p.hunter, want, host ~= nil and not host.same)
    end
end

-- Add filters after the hunter clears them and before motion evaluation (base game 0x495a912, 0x495be7d).
local function requests(p)
    core.guard("sheathed gesture", wp03.parts.cut_sheathed, p)
    core.guard("gesture end", wp03.parts.gestures_end, p)
    core.guard("move start", actions.arrive, p)
    core.guard("move sound curves", sound_curves, p)
    local host = wp03.host

    local now = host and host.applied and core.look(p)

    if now and now.category == host.action[1] and now.index == host.action[2] then
        if host.move.keep == true then
            boost.hold(0)
        end

        -- cBoostAction.doUpdate (beta 0x5f98ff4) drains stamina from the first update, even at rest.
        if host.name == "boost_action" and WP.stamina and API.use_stamina then
            local stamina = p.hunter:call(WP.stamina)
            if stamina then
                stamina:call(API.use_stamina, STANCE_STAMINA)
            end
        end
    end

    core.guard("boost keep", updates.keep_boost, core.look(p))
    core.guard("crescent slash hit", updates.slash_hit, p)
    core.guard("multislash end", updates.renzoku_end, p)
    core.guard("boost updates", kit.updated, "actions")
    core.guard("red foresight", updates.foresight_short, core.look(p))
    core.guard("boost updates", kit.updated, "handling")

    kit.boost_filters(p)

    if host and host.name == "finish" and host.charged then
        kit.filter(p, base.VIA_CHARGE)
    end

    hits.burst_filter(p, host)

    local now = host and host.name == "renzoku_finish" and host.bank == data.bank and p.bank == data.bank
        and data.motions[p.motion_id]
    if now and kit.key_at(now.motion_phase, p.frame) == "PHASE_2"
        and WP.context and WP.camera_request and API.camera_flag and NO_LOCKON then
        -- no lock-on camera during the dash through the target and the slide back
        local request = p.hunter:call(WP.context):call(WP.camera_request)
        if request then
            request:call(API.camera_flag, NO_LOCKON)
        end
    end

    -- the beta's get-up attacks keep the damage camera on every frame until their stance ends (beta 0x5f94848)
    local damage = core.enum("app.cHunterCameraRequest.FLAG", "DAMAGE")
    if host and host.name == "down_sheathe" and damage and WP.context and WP.camera_request
        and API.camera_flag then
        local request = p.hunter:call(WP.context):call(WP.camera_request)
        if request then
            request:call(API.camera_flag, damage)
        end
    end
end

-- cBoostRenzokuSlash.doUpdate (0x109efb6) ends a missed rush at _ActionTrg1.
-- cActionEndToRequestAction (0x13105f0) starts the finisher next frame.
function updates.renzoku_end(p)
    local host = wp03.host
    if not host or host.name ~= "renzoku" or not host.applied or host.ended or p.bank ~= data.bank
        or p.motion_id ~= 20 then
        return
    end

    local m = data.motions[20]

    if motions.over(p) then
        host.ended = p.frame
    elseif host.missed then
        for _, at in ipairs(m.trigger and m.trigger.ActionTrg1 or {}) do
            if at > host.missed and p.frame >= at then
                host.ended = p.frame
            end
        end
    end
end

-- The boosted red Foresight Slash changes to the short motion in its own update, after a Boost Trigger of the same
-- update (cMikiriSlash.doUpdate, beta 0xb621d65).
function updates.foresight_short(p)
    local _, _, flags = base.tracks(p)

    if not wp03.host and boost.active and parts.on_action(p, "cMikiriSlash") and p.bank == data.main_bank
        and p.motion_id == base.MIKIRI_RED and p.handling:get_field("IsMikiriSuccessed") == true
        and kit.in_window(flags, "ActionFlag1", p.frame) and data.motions[base.MIKIRI_SHORT] then
        motions.set(p, data.bank << 12 | base.MIKIRI_SHORT)
    end
end

-- The slash that hit raises WP03_BOOST_PARRY_HIT in its _ActionFlag1 (cCloseSlash.doUpdate, beta 0x70728ad), and the
-- table reads it in the next frame.
function updates.slash_hit(p)
    local host = wp03.host
    local _, _, flags = base.tracks(p)
    wp03.slash_landed = host ~= nil and host.name == "close_slash" and host.applied and host.struck
        and p.bank == data.bank and p.motion_id == host.motion and kit.in_window(flags, "ActionFlag1", p.frame)
end

-- Boost keep priority of the base game's actions (setBoostOnKeep in the beta's doUpdate of each). `p`: the action and
-- motion that run now.
function updates.keep_boost(p)
    local priority = parts.on_action(p, "cSlash1", "cSlash1NoCombo", "cSlash2", "cSlash3")
        and p.bank == data.main_bank and RED_SLASH[p.motion_id]

    if parts.on_action(p, "cMikiriSlash") then
        -- red or pre-red (_IsRed)
        priority = ((p.bank == data.main_bank and p.motion_id == base.MIKIRI_RED)
            or (p.bank == data.bank and p.motion_id == base.MIKIRI_SHORT)) and 400
    elseif parts.on_action(p, "cKijinCharge", "cKijinChargeWalk", "cKijinChargeWalkStop") then
        priority = 500
    elseif parts.on_action(p, "cKijinSlashRound") then
        local action = WP.action_object and base.current_action(p)
        priority = action and action:get_type_definition():is_a("app.Wp03Action.cKijinSlashBase")
            and action:get_field("_IsRed") == true and 600
    elseif parts.on_action(p, "cRedKijinSlashFinal") and not wp03.host then
        priority = 700
    end

    if priority then
        boost.hold(priority)
    end
end

-- Bracer effects on shared Crimson Slash motions.
local function boosted_tracks(p)
    local boosted = boost.active and p.bank == data.main_bank and data.boosted[p.motion_id] or nil
    if boosted and boosted.when == "foresight"
        and not (parts.on_action(p, "cMikiriSlash") and p.handling:get_field("IsMikiriSuccessed") == true) then
        return nil
    end

    return boosted
end

function wp03.update(p, dt)
    wp03.trigger_row, wp03.window = false, false
    core.guard("start turn", actions.reset_start_turns, p)

    if not parts.on_action(p, "cMikiriSlash", "cKijinCharge", "cKijinChargeWalk", "cKijinChargeWalkStop") then
        wp03.triggered, wp03.charge_press = false, false
    end

    if not parts.on_action(p, "cMikiriSlash") then
        wp03.foresight_triggered = false
    end

    wp03.red_short = false
    local aura = WP.aura and p.handling:call(WP.aura)

    if aura == base.RED and wp03.aura ~= base.RED then
        wp03.red_parries = 0
    end

    wp03.aura = aura

    commands.follow_slashes(p, aura)

    if not wp03.ready or not core.same(wp03.motion, p.motion) or core.bank_lost(p.motion) then
        wp03.ready = core.attach_bank(p.motion, data.resource.bank)
        wp03.motion = p.motion
        wp03.boosted = boost.active -- new hunter, so Boost did not just run out

        if not wp03.ready then
            return
        end
    end

    if not wp03.host and p.drawn and p.bank ~= data.bank and parts.on_action(p, "cIdle", "cAimIdle") then
        wp03.rest[p.category * 1000 + p.index] = { p.bank, p.motion_id }
    end

    if wp03.mikiri then
        wp03.mikiri = nil
        sound.parameter(MIKIRI_PARAMETER[1], MIKIRI_PARAMETER[2], MIKIRI_PARAMETER[3], MIKIRI_PARAMETER[4])
    end

    if wp03.instant then
        local list = p.handling:get_field("_IaiDelayHitInfo")
        if not list or list:call("get_Count") == 0 then
            wp03.instant = false
        end
    end

    if wp03.owed then -- the multislash's carrier ended before the finisher was requested
        wp03.owed = wp03.owed > 1 and wp03.owed - 1 or nil

        if not wp03.host and parts.on_action(p, "cIdle", "cMove") and wp03.start(p, "renzoku_finish") then
            wp03.owed = nil
        end
    end

    if wp03.host then
        actions.drive(p, wp03.host, dt)
    end

    if wp03.no_jump then
        core.guard("dodge", movement.dodge_no_jump, p)
    end

    charge.update(p)

    core.guard("gesture", parts.update_gesture, p, dt)
    core.guard("sheathed gesture", parts.update_sheathed, p)

    if wp03.quick_charge then -- waits for the charge's doEnter hook
        wp03.quick_charge = wp03.quick_charge > 1 and wp03.quick_charge - 1 or nil
    end

    parts.inputs(p)
    parts.boost_on(p)
    parts.boost_over(p)
    wp03.rush, wp03.slide, wp03.back, wp03.speed_now = nil, nil, nil, nil
    parts.ask()
    followups(p, dt)
    movement.aim_turn(p)

    if WP.motion_speed and (wp03.speed_now or wp03.sped) then -- the beta sets the motion speed every frame
        p.hunter:call(WP.motion_speed, wp03.speed_now or 1.0)
        wp03.sped = wp03.speed_now ~= nil
    end

    core.guard("hit groups", hits.share_hits, p)
    hits.update_burst(p, dt)
end

function wp03.leave()
    core.guard("start turn", actions.reset_start_turns)
    wp03.trigger_row, wp03.window = false, false
    wp03.rush, wp03.slide, wp03.back = nil, nil, nil
    wp03.charge_loop, wp03.quick_charge, wp03.short_until = nil, nil, nil
    wp03.host, wp03.gesture, wp03.sheathed, wp03.ready, wp03.curves = nil, nil, nil, false, nil
    wp03.boost_press, wp03.refused, wp03.kept = nil, false, {}
    hits.release_groups()
end

function wp03.late(p)
    local entry = base.tracks(p)
    local slash = wp03.host

    -- a partial offset gives armor for the rest of the slash (cHunterWeaponHandlingBase.lateUpdate, beta 0x28e541)
    if slash and slash.name == "finish" and (slash.parried == base.PARRY_HIT or slash.parried == base.PARRY_RECOIL)
        and p.category == slash.action[1] and p.index == slash.action[2] and WP.on_status and base.HYPER_ARMOR then
        p.hunter:call(WP.on_status, base.HYPER_ARMOR)
    end

    bracer.tracks(p, (p.bank == data.bank and entry) or boosted_tracks(p),
        wp03.host and wp03.host.charged and VIA_FILTERS or nil)

    -- the motion sequence filters the effects depend on
    parts.effect_sounds(p, p.bank == data.bank and entry and entry.effect_sounds or nil, {
        [base.VIA_CHARGE] = wp03.host ~= nil and wp03.host.charged == true,
        [hits.BURST_FILTER[1]] = wp03.burst_filter,
    })

    for _, span in ipairs(entry and entry.timer_rate or {}) do
        if p.frame >= span[1] and p.frame <= span[2] then
            boost.motion_rate = span[3]
        end
    end

    -- the standing gesture's own sound track is not audible
    local host = wp03.host
    local cue = host and host.applied and base.GESTURE_SOUND[host.name]

    if cue and not host.sounded and p.bank == data.bank and p.motion_id == host.motion and p.frame >= cue[1] then
        host.sounded = true
        sound.trigger(p.hunter, cue[2])
    end

    bracer.cue(wp03.window, p.hunter)
end

function wp03.install()
    if API.handling_update then
        sdk.hook(sdk.find_type_definition("app.cHunterWp03Handling"):get_method(API.handling_update), function(args)
            core.guard("move requests", function()
                local p = core.player
                if p and p.weapon == TACHI and p.handling
                    and sdk.to_managed_object(args[2]):get_address() == p.handling:get_address() then
                    requests(p)
                end
            end)
        end)
    end

    hits.install_reset()
    movement.install()
    commands.install()
    hits.install()
    movement.install_aim()
    charge.install()
end

return wp03
