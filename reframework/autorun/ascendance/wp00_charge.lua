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

local charge = {}

local wp00 = base.weapon
local parts = wp00.parts
local WP = base.API

local API = core.api {
    charge_enter = { "app.Wp00Action.cChargeBase", "doEnter()" },
    slash_enter = { "app.Wp00Action.cParrySlash", "doEnter()" },
    set_lean = { "app.cHunterWp00Handling", "set_ChargeTurnDeg(System.Nullable`1<System.Single>)" },
    action_info = { "app.HunterCharacter", "get_CurrentActionInfo()" },
    set_camera = { "app.HunterCharacter.cCurActionInfo", "set_BaseCameraAttachParamGuid(System.Guid)" },
    camera_of = { "app.cHunterBaseActionBase", "get_BaseCameraAttachParamGuid()" },
    body_effect = { "app.cHunterEffect", "playBodyEffect(app.EffectID_Common.ID, app.cEffectOverwriteParams)" },
}

actions.types.cTackle = "app.Wp00Action.cTackle"
actions.types.cTackle2 = "app.Wp00Action.cTackle"

local OPTIONAL = sdk.find_type_definition("System.Nullable`1<System.Single>")
local TREES = 21                     -- bank of the charge loops, blend trees with no event tracks of their own

local REQUEST_BASIC = core.enum("app.Wp00Def.CHARGE_REQUEST_TYPE", "BASIC")
local BT_RIDE = core.enum("app.Wp00Def.CHARGE_TYPE", "BT_RIDE")
local THIRD_LEVEL_TACKLE = core.enum("app.EffectID_Common.ID", "PL_WP00_JUST_TACKLE_CHARGE_3")
local LEVEL_FILTER = 3               -- Wp00_MotSeqFilter.ChargeLv3, its effect filter is on page 1
local BOOSTED = kit.BOOSTED
local RUMBLE = sdk.find_type_definition("app.Wp00PadVibaration") -- the typo is the game's

-- Charge: the fourth level and the faster charges, which the base game's update lacks. Its timer gets the missing time
-- here and its time limit is lifted. From the fourth level on this replaces it, or it shows the third level's glow.
local optional

local function set_optional(wp, setter, value)
    optional = optional or ValueType.new(OPTIONAL)
    optional:set_field("_HasValue", value ~= nil)
    optional:set_field("_Value", value or 0.0)
    wp:call(setter, optional)
end

local function set_limit(wp, seconds)
    set_optional(wp, WP.set_overheat, seconds)
end

function charge.before(p, wp)
    if wp00.fake then -- see charge.tackle()
        wp:set_field("_ChargeLevel", 0)
    end

    wp00.charge.own = nil
    wp00.charge.asked = wp:get_field("_ChargeRequestType")

    if wp00.charge.asked == base.REQUEST_NONE then
        return
    end

    -- the charge out of a landed slash starts late in its motion
    if wp00.charge.wait then
        local bank, motion = p.layer:call(core.API.layer_bank), p.layer:call(core.API.layer_motion)
        local here = bank == data.bank and motion == wp00.charge.wait.motion
        if not (bank == TREES or (here and p.layer:call(core.API.layer_frame) >= wp00.charge.wait.frame)) then
            wp:set_field("_ChargeRequestType", base.REQUEST_NONE)
            wp00.charge.asked = base.REQUEST_NONE
            return
        end

        wp00.charge.wait = nil
    end

    if wp00.charge.asked ~= REQUEST_BASIC then
        if wp00.charge.lv4 then
            wp:set_field("_ChargeRequestType", base.REQUEST_NONE)
        end

        return
    end

    -- the base game's cChargeFly.doUpdate puts the slide's type and level back every frame (0x92f66a4)
    if wp00.charge.fly then
        wp:set_field("_ChargeTimer", wp00.charge.fly.timer)
        wp:set_field("_ChargeType", wp00.charge.fly.kind)

        if wp00.charge.fly.level then
            wp:set_field("_ChargeLevel", wp00.charge.fly.level)
            wp:set_field("_EffectChargeLevel", wp00.charge.fly.effect)
        end
    end

    local kind = wp00.charge.kind or wp:get_field("_ChargeType")
    local fourth = boost.active and kind ~= BT_RIDE
    if not fourth and not wp00.charge.quick and not wp00.charge.kind then
        return
    end

    local rule, quick = data.charge.types[kind], wp00.charge.quick and data.charge.rates[wp00.charge.quick] or 1
    local rate, step = wp:call(WP.charge_rate), wp:call(WP.seconds)
    local set = wp:call(WP.get_overheat)
    local timer = wp:get_field("_ChargeTimer")

    wp00.charge.own = { rule = rule, fourth = fourth, rate = rate / quick,
        limit = set and set:get_field("_HasValue") == true and set:get_field("_Value") or nil }

    if wp00.charge.lv4 and fourth then
        wp:set_field("_ChargeTimer", timer + step * rate / quick)
        wp:set_field("_ChargeRequestType", base.REQUEST_NONE)
    else
        wp:set_field("_ChargeTimer", timer + step * rate * (1 / quick - 1))
        set_limit(wp, 1.0e6)
    end
end

function charge.after(wp)
    local own = wp00.charge.own
    if not own then
        if wp00.charge.fly then
            wp00.charge.fly.timer, wp00.charge.fly.level = wp:get_field("_ChargeTimer"), wp:get_field("_ChargeLevel")
            wp00.charge.fly.effect = wp:get_field("_EffectChargeLevel")
        end

        return
    end

    set_limit(wp, own.limit)
    local timer, rule = wp:get_field("_ChargeTimer"), own.rule
    local over = own.limit or (own.fourth and rule.overheat_lv4) or rule.overheat

    if over > 0 and timer >= own.rate * over then -- real seconds, whatever the charge speed
        local level = own.fourth and 4 or (own.limit and 3) or rule.overheat_level
        wp00.charge.lv4, wp00.charge.over = level == 4, true
        wp:set_field("_ChargeLevel", math.min(level, 3))
        wp:set_field("_IsOverheat", true)
    elseif own.fourth and timer >= rule.time[4] then
        if not wp00.charge.lv4 and RUMBLE then
            core.guard("charge vibration", function() core.vibrate(RUMBLE:get_field("Wp00_Charge"):get_data(nil)) end)
        end

        wp00.charge.lv4 = true
    else
        wp00.charge.lv4 = false
    end

    if wp00.charge.fly then
        wp00.charge.fly.timer, wp00.charge.fly.level = timer, wp:get_field("_ChargeLevel")
        wp00.charge.fly.effect = wp:get_field("_EffectChargeLevel")
    end
end

function charge.glow(p)
    local on = wp00.charge.lv4 == true and wp00.charge.asked ~= nil
        and wp00.charge.asked ~= base.REQUEST_NONE and not p.mute_body
    if on and not (wp00.glow and wp00.glow.player) then
        local e, object = data.charge_effect, p.hunter:call(core.API.character_object)
        local started = wp00.glow ~= nil -- a loop that ended early, its sound has played

        wp00.glow = fx.play { path = e.path, parent = object:call(core.API.object_transform), joint = e.joint,
            offset = e.offset, rotate = e.rotate, scale = e.scale, wait_idle = true }

        local kind = math.min(wp00.charge.kind and 5 or p.handling:get_field("_ChargeType"), 6)
        if not started and e.sounds[kind] then
            sound.trigger(p.hunter, e.sounds[kind])
        end
    elseif not on and wp00.glow then
        fx.stop(wp00.glow)
        wp00.glow = nil
    end
end

-- Uses the camera setting of another action. The game reads it every frame from the current action's info.
local function use_camera(p, class)
    local info = API.action_info and p.hunter:call(API.action_info)
    local action = actions.action_of(p, class)

    if info and action and API.set_camera and API.camera_of then
        info:call(API.set_camera, action:call(API.camera_of))
    end
end

function charge.stop_walk(p, host)
    local action = actions.action_of(p, "cParryCharge")
    host.stopped = true
    core.guard("sub action", wp00.sub_rules, p, host, "walk_stop", true)
    wp00.charge.quick = nil -- a new action in the beta

    for _, field in ipairs(host.notes) do
        if field.name == "_JustChargeMotion" and action then
            action:set_field(field.name, field.values[1].value)
        end
    end

    if action then
        action:set_field("_Phase", base.PHASE_START)
        action:set_field("_IsChargeMax", p.handling:call(WP.just_timing) == true)
        actions.turn_to_stick(p, action, true) -- the stick is still held if the stamina ran out (doEnter 0x60711a0)
    end

    motions.set(p, base.id(4))
end

function charge.hit_start(p, action, host)
    local motion = action:get_field("_ChargeStartMotion") & 0xFFF
    wp00.charge.quick = "hit"
    wp00.charge.wait = { motion = motion, frame = data.motions[motion].flags.ActionFlag1[1][1] }
    host.boosted = boost.active
    core.guard("charge camera", use_camera, p, "cVerticalSlash") -- slash camera on the lead-in
end

-- Sets up cSpiritCharge the way the beta starts it with Boost on. `motion` plays before the loop.
local function full_charge(p, motion, fresh)
    local action = actions.action_of(p, "cSpiritCharge")
    if not action then
        return
    end

    wp00.tuned = wp00.tuned or {}
    actions.change(wp00.tuned, action, actions.TRUE_CHARGE)
    action:set_field("_Phase", base.PHASE_START)
    action:set_field("_NeedLoopMotion", false)
    motions.set(p, base.id(motion))
    wp00.charge.full, wp00.charge.fresh, wp00.charge.released = true, fresh, false

    if not fresh then -- a level up motion on the upper body ends
        core.guard("sub action", core.reset_sub, p.hunter, action)
    end
end

-- The boosted True Charge. Its fields go in at doEnter: the action's first update runs in the frame it starts, and any
-- later the normal loop has played and the lead-in to 520/78 is lost.
local function charge_enter(p, entering)
    local host = wp00.host
    if not boost.active or (host and host.name == "hit_true" and not host.entered) then
        return
    end

    local action = actions.action_of(p, "cSpiritCharge")
    if not action or action:get_address() ~= entering:get_address() then
        return
    end

    actions.restore(wp00.tuned or {})
    wp00.tuned, wp00.armed = {}, true
    actions.change(wp00.tuned, action, actions.TRUE_CHARGE)
    actions.change(wp00.tuned, action, { _ChargeStartMotion = base.id(78) })
end

-- The carrier of a Boost Action would turn by the charge's lean.
local function slash_enter(p, entering)
    local host = wp00.host
    if not host or host.entered or host.standing or not host.move.boost or not API.set_lean then
        return
    end

    local action = actions.action_of(p, host.class)
    if action and action:get_address() == entering:get_address() then
        set_optional(p.handling, API.set_lean, nil)
    end
end

-- Motion sequence filters the beta adds, and the fourth level in place of the third.
function charge.filter_tracks(p)
    if boost.active then
        kit.filter(p, 13, 0) -- IsBoost
        kit.filter(p, 6, 1)  -- Vfx_Boost
    end

    kit.boost_filters(p)

    for page = 0, wp00.charge.lv4 and 1 or -1 do
        if kit.drop_filter(p, page, LEVEL_FILTER) then
            kit.filter(p, LEVEL_FILTER + 1, page)
        end
    end

    if wp00.fake then -- see charge.tackle()
        wp00.fake = false

        if kit.drop_filter(p, 0, 1) then
            kit.filter(p, 0, 0)
        end
    end

    if wp00.move == "spin" and wp00.host and wp00.host.added then
        local step = math.max((wp00.charge.lv4 and 4 or p.handling:get_field("_ChargeLevel")) - 1, 0)
        kit.filter(p, 14 + step, 0) -- Boost2ParryAdd
        kit.filter(p, 15 + step, 1)
    elseif wp00.move == "destruction" and wp00.entry_boost then
        kit.filter(p, 5, 1) -- Vfx_SpiritSlashEnhanced, with Boost on at the start (doEnter 0x60ebfea)
    end
end

-- Charge loops are blend trees: their bracer effects are in the leaf with the most weight, the middle one, or a side
-- once the lean passes half way to it. The sides of the Offset charge have none.
local LEAF = { [10] = 227, [11] = 230, [12] = 238, [13] = 241, [14] = 249, [15] = 252, [18] = 475, [19] = 478 }

function charge.bracer_entry(p, entry)
    -- ponytail: matches the beta as played, not its files, which start the moving draw's glow (20/221) at once. The
    -- glow waits a frame, so a draw the Focus Strike replaces after one frame shows none.
    if (wp00.class == "cWpOn" or wp00.class == "cWpMoveOn") and wp00.draw_frames < 1 then
        return nil
    end

    if p.bank ~= TREES then
        return entry
    end

    local action = p.motion_id >= 18 and actions.action_of(p, wp00.class)
    local lean = action and action:get_field("_BlendRate")
    if lean and math.abs(lean - 0.5) > 0.25 then
        return nil
    end

    return data.base_windows[LEAF[p.motion_id]]
end

-- The sequence filters that are on, for the tracks the script plays. Page 1 counts from 32.
function charge.filters_on(p)
    local level = wp00.charge.lv4 and 4 or p.handling:get_field("_ChargeLevel")
    local on = { [BOOSTED] = boost.active, [13] = boost.active, [32 + 6] = boost.active, [32 + level] = true }

    if not base.CHARGES[wp00.class] and wp00.class ~= "cWpMoveOn" then -- level filters apply to attacks
        on[level] = true
    end

    if wp00.move == "spin" and wp00.host and wp00.host.added then
        on[14 + math.max(level - 1, 0)], on[32 + 15 + math.max(level - 1, 0)] = true, true
    elseif wp00.move == "destruction" then
        on[32 + 5] = wp00.entry_boost == true
    end

    return on
end

-- Boost Trigger: R1 in a charge turns Boost on and speeds up the rest of it. Returns true if Boost came on. `chord`:
-- pressed with the Boost chord, which does not flash the gauge for the trigger (updateGlobalCommandCheck).
function wp00.pull(p, pressed, chord)
    local _, _, flags = base.tracks(p)
    local open = base.CHARGES[wp00.class] and not boost.active and not wp00.charge.over
        and p.handling:get_field("_IsOverheat") ~= true -- canActivateBoost, beta 0x5b8f860
        and (p.bank == TREES or kit.in_window(flags, "Basic02_BoostTriggerTiming", p.frame, charge.filters_on(p)))
    if not open then
        return false
    end

    if pressed and not chord then
        boost.input("BOOST_TRIGGER")
    end

    if not boost.available("BOOST_TRIGGER") then
        return false
    end

    wp00.window = not pressed -- shows the sparkles, see bracer.cue
    wp00.trigger_row = true

    -- the Boost Action chord reported in the same frame refuses the trigger (checkBoostTriggerCommand, beta 0xea248a)
    if not pressed or parts.chord() then
        return false
    end

    -- in the charge's own update (acBoostPassiveTrigger.preUpdate, beta 0x8fcde0), which an action the table starts
    -- in this frame replaces
    local class = wp00.class

    kit.in_update(function()
        -- an overheated charge refuses it (cChargeBase.canActivateBoost, beta 0x5b8f860)
        if wp00.class ~= class or boost.active or p.handling:get_field("_IsOverheat") == true then
            return
        end

        boost.request("BOOST_TRIGGER")
        bracer.effect("PL_GAUNTLET_BOOST_TRIGGER")
        wp00.charge.quick = "trigger"
        local action = actions.action_of(p, class)

        if action then
            action:set_field("_IsChargeMax", true) -- no level up motion for the rest of this charge
        end
    end)

    return true
end

-- A second hold can cancel release on a boosted start. The table reads the release next frame.
-- Beta cChargeBase.checkSetBoostMotion 0xcfd800, cSpiritCharge.doUpdate 0x103f825.
function charge.true_charge_update(p)
    if wp00.class ~= "cSpiritCharge" then
        return
    end

    local host = wp00.move == "hit_true" and wp00.host or nil

    -- out of a landed slash the normal charge starts at PHASE_2
    if host and not host.through then
        if p.bank ~= data.bank or (p.motion_id ~= 21 and p.motion_id ~= 85)
            or kit.phase_now(data.motions[p.motion_id], p.frame) ~= "PHASE_2" then
            return
        end

        local action = actions.action_of(p, "cSpiritCharge")
        host.through = true
        core.guard("sub action", wp00.sub_rules, p, host, nil, true)
        core.guard("charge camera", use_camera, p, "cSpiritCharge")

        if action then -- the beta's own cSpiritCharge starts here
            actions.own_start_turn(host.notes, action)
        end

        if boost.active then
            if wp00.switched then -- Boost came on during the start motion
                p.handling:set_field("_ChargeTimer", data.charge.types[2].time[4])
            end

            full_charge(p, 78, true)
        elseif action then
            action:set_field("_Phase", base.PHASE_LOOP)
            motions.set(p, action:get_field("_ChargeMotion"))
        end

        return
    end

    if not boost.active and not wp00.charge.full then
        return
    end

    if not wp00.charge.full then -- Boost came on during the hold: the fourth level at once
        p.handling:set_field("_ChargeTimer", data.charge.types[2].time[4])
        full_charge(p, 77, false)
        return
    end

    if not core.keep(p, "KEEP_ATTACK_00") then
        wp00.charge.released = true
    elseif wp00.charge.fresh then
        wp00.charge.released = false
    end
end

-- The boosted True Charge ends in Destruction, once the cancel window is open after a release.
function charge.true_charge(p, cancel)
    if not wp00.charge.full then
        return
    end

    local looping = p.bank == data.bank and p.motion_id == 76

    if wp00.charge.quick == "tackle" then
        wp00.speed = data.charge.tackle_speed
    elseif wp00.charge.quick == "leap" and not looping then
        wp00.speed = data.charge.leap_speed
    end

    if wp00.charge.over or (wp00.charge.released and kit.in_window(cancel, "SPIRIT_VERTICAL_SLASH_LV4", p.frame)) then
        return wp00.start(p, "destruction")
    end
end

-- The charge out of a landed Charged Slash goes into the normal loop at PHASE_2.
function charge.strong_charge(p)
    local host = wp00.class == "cStrongCharge" and wp00.move == "hit_strong" and wp00.host or nil
    if host and not host.through and p.bank == data.bank and p.motion_id == 20
        and kit.phase_now(data.motions[20], p.frame) == "PHASE_2" then
        local action = actions.action_of(p, "cStrongCharge")
        host.through = true
        core.guard("sub action", wp00.sub_rules, p, host, nil, true)
        core.guard("charge camera", use_camera, p, "cStrongCharge")

        if action then -- the beta's own cStrongCharge starts here
            actions.own_start_turn(host.notes, action)
            action:set_field("_Phase", base.PHASE_LOOP)
            motions.set(p, action:get_field("_ChargeMotion"))
        end
    end
end

-- The fourth level's perfect tackle effect (cTackle.doUpdate 0x102ab83). The beta asks for the loop once, so it is
-- finished right after it starts (cEffectItem.update 0x54389f0).
local function tackle_glow(p)
    local e, object = data.charge_effect, p.hunter:call(core.API.character_object)
    wp00.tackle_glow = fx.play { path = e.path, parent = object:call(core.API.object_transform), joint = e.joint,
        offset = e.offset, rotate = e.rotate, scale = e.scale }

    if wp00.tackle_glow and e.tackle_sound then
        sound.trigger(p.hunter, e.tackle_sound)
    end
end

-- Tackle. The base game needs a charge level for a perfect tackle, so in its window level 0 is set to 1 while the
-- action runs (charge.before and charge.filter_tracks undo it). A perfect tackle at the fourth level keeps that level.
function charge.tackle(p, flags)
    local wp, action = p.handling, (wp00.class == "cTackle" or wp00.class == "cTackle2")
        and actions.action_of(p, wp00.class)
    if not action then
        return
    end

    local perfect = action:get_field("_IsJusted") == true
    if perfect and not wp00.perfect and wp00.charge.lv4 then
        local time = data.charge.types[0].time
        wp:set_field("_ChargeTimer", time[4])
        set_limit(wp, time[4] + time[3])
        core.guard("tackle glow", tackle_glow, p)
    end

    wp00.perfect = perfect

    if not perfect and wp:get_field("_ChargeLevel") == 0 and kit.in_window(flags, "ActionFlag1", p.frame) then
        wp:set_field("_ChargeLevel", 1)
        wp00.fake = true
    end
end

function charge.install(handling, own)
    if handling and WP.just_timing then
        local timed

        sdk.hook(handling:get_method(WP.just_timing), function(args)
            timed = boost.active and own(args[2]) ~= nil
        end, function(retval)

            local wp = timed and core.player and core.player.handling
            local kind = wp and (wp00.charge.kind or wp:get_field("_ChargeType"))
            if not wp or kind == BT_RIDE then
                return retval
            end

            -- with Boost on the last level is the fourth
            local rule = data.charge.types[kind]
            return sdk.to_ptr(wp:get_field("_ChargeTimer") >= rule.time[4] - data.charge.just_before and 1 or 0)
        end)
    end

    if API.charge_enter then
        sdk.hook(sdk.find_type_definition("app.Wp00Action.cChargeBase"):get_method(API.charge_enter), function(args)
            local p = core.player
            if p and kit.current == parts and core.cfg.enabled then
                core.guard("charge start", charge_enter, p, sdk.to_managed_object(args[2]))
            end
        end)
    end

    if API.slash_enter then
        sdk.hook(sdk.find_type_definition("app.Wp00Action.cParrySlash"):get_method(API.slash_enter), function(args)
            local p = core.player
            if p and p.handling and kit.current == parts and core.cfg.enabled then
                core.guard("slash start", slash_enter, p, sdk.to_managed_object(args[2]))
            end
        end)
    end
end

function charge.install_tackle()
    -- at the fourth level the beta plays the effect of tackle_glow instead
    if API.body_effect and THIRD_LEVEL_TACKLE then
        sdk.hook(sdk.find_type_definition("app.cHunterEffect"):get_method(API.body_effect), function(args)
            local p = core.player
            if not p or not wp00.charge.lv4 or kit.current ~= parts or not core.cfg.enabled
                or (sdk.to_int64(args[3]) & 0xFFFFFFFF) ~= THIRD_LEVEL_TACKLE then
                return
            end

            local own = p.hunter:get_field("_HunterEffect")
            if own and own:get_address() == sdk.to_managed_object(args[2]):get_address() then
                return sdk.PreHookResult.SKIP_ORIGINAL -- cTackle does not use the container it returns
            end
        end, function(retval) return retval end)
    end
end

charge.OPTIONAL = OPTIONAL

return charge
