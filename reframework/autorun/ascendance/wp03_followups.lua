local core = require("ascendance.core")
local motions = require("ascendance.motions")
local boost = require("ascendance.boost")
local bracer = require("ascendance.bracer")
local kit = require("ascendance.kit")
local data = require("ascendance.data.wp03")
local base = require("ascendance.wp03_base")
local commands = require("ascendance.wp03_commands")
local boost_moves = require("ascendance.wp03_boost_moves")

local wp03 = base.weapon
local parts = wp03.parts
local P = data.params
local WP = base.API

local API = core.api {
    charge = { "app.cHunterWp03Handling", "get_RealKijinChargeLv()" },
    stamina_enough = { "app.cHunterStamina", "checkStaminaEnough(System.Single, System.Boolean)" },
    stamina_use = { "app.cHunterStamina", "requestUseStaminaTrigger(System.Single)" },
}

local CHARGE_FULL = core.enum("app.Wp03Def.KIJIN_CHARGE_LV", "LV3")
local WALK_CHARGE = { BOOST_ACTION_FINISH = { { 0, math.huge } }, Basic02_BoostTriggerTiming = { { 0, math.huge } } }

-- the Follow-up Crescent moves are not pushed by water waves
local NO_FLOW = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_FLOW")

-- set on every frame of the stance, the multislash and its finisher
local NO_SEIKRET = { core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_PORTER_CALL"),
    core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_PORTER_RIDE") }

-- More rows the base game's tables lack, in the beta's order (parts.late_rows)
local WHETSTONE_ROWS = { "slinger", "fall", "sheathe", "whetstone", "aim" } -- table_dbefc999
local MANTLE_ROWS = table.pack("whetstone", "sheathe") -- cASkill004Dodge, table_abc73d8d

-- In these the beta has the roll above the slashes, the carrier below cIaiSlash (cBoostRenzokuSlashFinish,
-- cDownFaceDownToAttack, cDownFaceUpToAttack).
local ROLL_FIRST = kit.set("renzoku_finish", "down_sheathe")
local COMMAND = {}

for _, name in ipairs({ "ATTACK_00", "ATTACK_SP", "DODGE", "AIM_SP_B" }) do
    COMMAND[name] = core.enum("app.PlayerCommand.TYPE", name)
end

-- True while the `name` cancel window is open and its button was pressed now, or while only its pre-cancel window
-- was on. The game keeps such a press until the window opens.
local function buffered(host, name, cancel, frame, pressed)
    local open = kit.in_window(cancel, name, frame)
    if host and pressed and not open and kit.in_window(cancel, "Pre_" .. name, frame) then
        host.buffered = host.buffered or {}
        host.buffered[name] = true
    end

    return open and (pressed or (host ~= nil and host.buffered ~= nil and host.buffered[name] == true))
end

-- Pre-cancel and cancel window of the Offset Slash. In Spirit Charge the upper body has its own motion on sub layer 0:
-- the cancel window has to be open in both (checkCancelMotion, beta 0x54cbb10), the pre-cancel window in one
-- (0x54cca60).
local function finish_windows(p, cancel, charging)
    local pre, open = kit.in_window(cancel, "Pre_BOOST_ACTION_FINISH", p.frame),
        kit.in_window(cancel, "BOOST_ACTION_FINISH", p.frame)
    local layer = charging and core.API.layer and motions.sub_layer(p, 0)
    local upper = layer and layer:call(core.API.layer_bank) == data.main_bank
        and data.base_windows[layer:call(core.API.layer_motion)]

    if upper then
        local at = layer:call(core.API.layer_frame)
        pre = pre or kit.in_window(upper, "Pre_BOOST_ACTION_FINISH", at)
        open = open and kit.in_window(upper, "BOOST_ACTION_FINISH", at)
    end

    return pre, open
end

local function attack_followups(p, host, name, press, cancel, flags)
    local frame = p.frame

    -- BOOST_TRIGGER in a trigger window flashes the gauge if there is not enough
    if kit.in_window(flags, "Basic02_BoostTriggerTiming", frame) and parts.trigger_input() then
        boost.input("BOOST_TRIGGER")
    end

    -- Boost Trigger: a successful Foresight Slash or a full Spirit Charge can turn Boost on.
    local charging = parts.on_action(p, "cKijinCharge", "cKijinChargeWalk", "cKijinChargeWalkStop")
    -- the Foresight's canActivateBoost (beta 0x89acf50) reads its _IsSuccess, which its update sets a frame after the
    -- counter's IsMikiriSuccessed
    local foresight_action = parts.on_action(p, "cMikiriSlash") and WP.action_object and base.current_action(p)
    local earned = foresight_action and foresight_action:get_type_definition():is_a("app.Wp03Action.cMikiriSlash")
        and foresight_action:get_field("_IsSuccess") == true

    if charging then
        earned = API.charge ~= nil and p.handling:call(API.charge) == CHARGE_FULL
    end

    if kit.in_window(flags, "Basic02_BoostTriggerTiming", frame) and not boost.active and earned
        and boost.gauge >= boost.need() then
        wp03.window = true -- shows the sparkles, see bracer.cue
        wp03.trigger_row = true -- also in the frame of the trigger: the training log takes the next move's keys from it

        -- the Boost Action chord reported in the same frame refuses the trigger (checkBoostTriggerCommand, beta 0xea248a)
        if parts.trigger_input() and not parts.chord() and boost.gauge >= boost.cost("BOOST_TRIGGER") then
            wp03.window = false -- no sparkles after the trigger
            local category, index = p.category, p.index

            -- in the action's own update (acBoostPassiveTrigger.preUpdate, beta 0x8fcde0), which an action the table
            -- starts in this frame replaces
            kit.in_update(function()
                local category_now, index_now = core.live_action(p.hunter)
                if category_now ~= category or index_now ~= index or boost.active then
                    return
                end

                boost.request("BOOST_TRIGGER")
                bracer.effect("PL_GAUNTLET_BOOST_TRIGGER")
                -- Lasts as long as the action that earned it. The charge actions pass it on to each other, but a
                -- Foresight does not pass it on to the charge.
                wp03.triggered = charging
                wp03.foresight_triggered = not charging
            end)
        end
    end

    -- Foresight Slash while boosted, after it succeeded: at red it changes to the short motion, at other levels the
    -- follow-through plays faster.
    local foresight = not host and boost.active and parts.on_action(p, "cMikiriSlash")
        and p.handling:get_field("IsMikiriSuccessed") == true
    if foresight and p.bank == data.main_bank and p.motion_id ~= base.MIKIRI_RED
        and kit.in_window(flags, "ActionFlag2", frame) then
        wp03.speed_now = P.mikiri_speed
    end

    local short = foresight and p.bank == data.bank and p.motion_id == base.MIKIRI_SHORT
    -- the beta's flag WP03_BOOST_RED_MIKIRI_SHORT, on from the red slash itself
    local red_short = short or (foresight and p.bank == data.main_bank and p.motion_id == base.MIKIRI_RED)
    wp03.red_short = red_short

    if short then
        wp03.short_until = os.clock() + 0.2 -- for a Spirit Charge right after it
    end

    -- its follow-ups below need the counter slash to have hit (cWp03MikiriSuccessed[WP03_MIKIRI])
    local landed = foresight and p.handling:get_field("IsMikiriHitSuccessed") == true

    -- ATTACK_SP_01 during the boosted Foresight Whirl Slash is buffered from the pre-cancel window on, and carries
    -- over to the Spirit Charge after the short motion
    local sp01 = core.command(p, "ATTACK_SP_01") or (core.keep(p, "KEEP_ATTACK_SP") and core.command(p, "ATTACK_01"))
    local finish_pre, finish_open = finish_windows(p, cancel, charging)
    if landed and sp01 and (finish_open or finish_pre) then
        wp03.pre_finish = true
    elseif not foresight and not charging then
        wp03.pre_finish = false
    end

    -- With that flag the ATTACK_SP row to the Spirit Roundslash is off (see the request hook). A short press goes
    -- to the Roundslash, a long one to the Spirit Charge, which starts in its loop, fully charged.
    if red_short and landed and not (finish_open and (sp01 or wp03.pre_finish)) then
        local phase = short and (kit.phase_now(data.motions[base.MIKIRI_SHORT], frame) or "PHASE_1")
            or (commands.first_phase(p) and "PHASE_1" or "PHASE_2")
        local kind = commands.press_kind(p, press, phase)

        if kind == "long" then
            local charge = data.actions.cKijinCharge
            if charge and core.request_action(p.hunter, charge[1], charge[2]) then
                wp03.quick_charge = 30
            end

            return
        elseif kind == "short" then
            commands.request_round(p)
            return
        end
    end

    -- Spirit Charge accepts BOOST_TRIGGER or ATTACK_SP_01. Foresight Whirl Slash takes ATTACK_SP_01.
    local stamina = charging and WP.stamina and p.hunter:call(WP.stamina)
    local winded = stamina and WP.stamina_left and stamina:call(WP.stamina_left) <= 0

    -- a press in the pre-cancel window is kept for the cancel window
    wp03.charge_press = charging and boost.active and not winded and (finish_open or finish_pre)
        and (wp03.charge_press or sp01 or parts.trigger_input())

    -- letting go of ATTACK_SP comes before both of the first (table_b56636c5)
    local from_charge = charging and (wp03.pre_finish
        or (not winded and core.keep(p, "KEEP_ATTACK_SP") and (wp03.triggered or (finish_open and wp03.charge_press))))

    local from_counter = finish_open and landed and (sp01 or wp03.pre_finish)
        and not kit.accepted(p, COMMAND.AIM_SP_B) -- the Focus Strike

    if not host and boost.active and (from_charge or from_counter) then
        wp03.triggered, wp03.pre_finish = false, false

        wp03.start(p, "finish", nil, { charged = true, below = from_charge and "dodge walk" or "" })
        return
    end

    -- An Offset Slash from Spirit Charge that offset nothing has the normal ATTACK_SP follow-ups instead of the
    -- multislash (hold: Spirit Charge, tap: Spirit Blade I)
    if name == "finish" and host.charged and not host.parried and p.bank == data.bank then
        local kind = commands.press_kind(p, press, kit.phase_now(data.motions[p.motion_id], frame) or "PHASE_1")
        local to = (kind == "long" and data.actions.cKijinCharge) or (kind == "short" and data.actions.cKijinSlash1)
        if to and core.request_action(p.hunter, to[1], to[2]) then
            return
        end
    end

    -- A clean offset leads to Follow-up Crescent Slash. The Spirit Charge route requires an offset.
    if parts.taken(p, "ATTACK_SP", kit.window(cancel, "BOOST_RENZOKU_SLASH", frame)) then
        local allowed = name == "close_slash" or name == "close_hit"
            or (not host and parts.boost_row() and parts.on_action(p, "cRedKijinSlashFinal"))

        if name == "finish" then
            allowed = host.parried ~= base.PARRY_SUCCESS

            if host.charged then
                allowed = host.parried == base.PARRY_HIT or host.parried == base.PARRY_RECOIL
            end
        end

        if allowed then
            return wp03.start(p, "renzoku")
        end
    end

    -- Follow-up Crescent Slash: starts by itself after a clean offset, if the offset monster is still there
    local target = name == "finish" and host.parried == base.PARRY_SUCCESS
        and kit.in_window(cancel, "CLOSE_MOVE", frame)
        and WP.parry_target and p.handling:call(WP.parry_target)
    if target and WP.valid and target:call(WP.valid) == true then
        core.guard("dash target", kit.mark, p, core.position(target), true)
        return wp03.start(p, "close_move", nil, { target = target:add_ref() })
    end

    -- After the Spirit Charge version of the Offset Slash, Crimson Slash I opens with the Follow-up Crescent Slash.
    -- Its row is the first with ATTACK_00 in the beta's table, and a command keeps the first window it gets.
    if name == "finish" and host.charged
        and parts.taken(p, "ATTACK_00", kit.window(cancel, "CLOSE_MOVE", frame)) then
        local slash = data.actions.cSlash1
        if slash and core.request_action(p.hunter, slash[1], slash[2]) then
            return
        end
    end

    -- Iai Spirit Slash: Instant, in PHASE_2
    if buffered(host, "IAI_KIJIN_SLASH2", cancel, frame, core.command(p, "ATTACK_SP"))
        and not kit.accepted(p, COMMAND.ATTACK_00) and kit.phase_now(data.motions[p.bank == data.bank and p.motion_id], frame) == "PHASE_2" then
        return wp03.start(p, "iai_instant")
    end
end

local function rules(p, dt)
    local host, press = wp03.host, wp03.press
    wp03.press = nil

    if host and host.stale then
        return
    end

    local name = host and host.applied and host.name
    local _, cancel, flags = base.tracks(p)
    local frame = p.frame

    if name == "boost_on" then
        -- Boost turns on at _ActionTrg1. No rumble here, the motion has its own
        local trigger = p.bank == data.bank and data.motions[p.motion_id] and data.motions[p.motion_id].trigger
        if not host.requested and trigger and frame >= trigger.ActionTrg1[1] then
            host.requested = true
            kit.switch_on(true) -- whatever the cooldown the gesture started
        end
    end

    if name == "boost_on" or name == "boost_failed" then
        if parts.boost_window(p, cancel, flags) then
            return wp03.start(p, "boost_action")
        end

        parts.chord_first(p, cancel)
        return
    end

    if (name == "boost_action" or name == "renzoku" or name == "renzoku_finish") and WP.flag_on then
        for _, flag in ipairs(NO_SEIKRET) do
            p.hunter:call(WP.flag_on, flag)
        end
    end

    if name == "boost_action" then
        return boost_moves.stance_input(p, host, dt, cancel, flags)
    elseif name == "renzoku" then
        return boost_moves.multislash_input(p, host, dt, cancel, flags)
    end

    if (name == "close_move" or name == "close_slash" or name == "close_hit") and WP.flag_on and NO_FLOW then
        p.hunter:call(WP.flag_on, NO_FLOW)
    end

    if name == "close_slash" or name == "close_hit" then
        kit.armor(p)
    end

    if name == "close_move" then
        return boost_moves.crescent_dash(p, host, dt, cancel, flags)
    end

    if name == "close_slash" and wp03.slash_landed then
        return wp03.start(p, "close_hit") -- the slash hit
    end

    if name == "finish" then
        kit.armor(p)
    end

    if (name == "double_slash" or name == "renzoku_finish" or name == "down_sheathe") and host.bank == data.bank then
        boost_moves.sheathe_motion(p, host, name, dt, flags)
    end

    local roll = ROLL_FIRST[name] and kit.accepted(p, COMMAND.DODGE)

    if roll then
        kit.take_out(p, { COMMAND.ATTACK_00 })
    end

    -- Double Slash: ATTACK_01 in Special Sheathe, also while it turns toward the aim
    local stance = parts.on_action(p, "cIaiWpOff") and p.bank == data.main_bank
        and parts.open(p, cancel, "IAI_MOVE_WP_OFF_SLASH")
    local slash_pre, slash_open = kit.window(cancel, "IAI_MOVE_WP_OFF_SLASH", frame)
    local double = parts.taken(p, "ATTACK_01", slash_pre, stance or slash_open)

    -- Iai Slash comes first, and from a knockdown the Iai Spirit Slash as well
    if double and not roll and not kit.accepted(p, COMMAND.ATTACK_00)
        and not (name == "down_sheathe" and kit.accepted(p, COMMAND.ATTACK_SP)) then
        local stamina = WP.stamina and p.hunter:call(WP.stamina)
        if not stamina or not API.stamina_enough
            or stamina:call(API.stamina_enough, P.double_slash_stamina, false) == true then
            local way = kit.steering(p) and kit.input_dir(p)

            if not wp03.start(p, "double_slash", nil, { way = way or (WP.object and base.forward_of(p)),
                stick = way ~= nil and way ~= false, below = "dodge" }) then
                return false
            end

            if stamina and API.stamina_use then
                stamina:call(API.stamina_use, P.double_slash_stamina)
            end

            return true
        end
    end

    if not host and core.guard("knockdown sheathe", commands.knockdown, p) then
        return true
    end

    if parts.boost_idle(p, cancel) then
        return wp03.start(p, "boost_action")
    end

    -- Spirit Charge while walking uses blend trees, which are not in the exported tables. Their motions (20/275 to 278)
    -- have the windows open throughout, so the upper body's motion decides (finish_windows).
    if not cancel and not host and parts.on_action(p, "cKijinChargeWalk", "cKijinChargeWalkStop") then
        cancel, flags = WALK_CHARGE, WALK_CHARGE
    end

    if parts.boost_window(p, cancel, flags) then
        return wp03.start(p, "boost_action")
    end

    parts.chord_first(p, cancel)

    if not host and parts.on_action(p, "cUseItemToishi") then
        local attacked = commands.whetstone_attack(p)
        return core.guard("whetstone", parts.late_rows, p, WHETSTONE_ROWS, attacked, "walk") or attacked
    end

    if not host and parts.on_action(p, "cASkill004Dodge")
        and core.guard("mantle dodge", parts.late_rows, p, MANTLE_ROWS, false, "dodge step walk") then
        return true
    end

    if cancel then
        return attack_followups(p, host, name, press, cancel, flags)
    end
end

return rules
