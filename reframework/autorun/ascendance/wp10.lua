local core = require("ascendance.core")
local kit = require("ascendance.kit")
local motions = require("ascendance.motions")
local boost = require("ascendance.boost")
local bracer = require("ascendance.bracer")
local sound = require("ascendance.sound")
local data = require("ascendance.data.wp10")
local actions = require("ascendance.wp10_actions")
local commands = require("ascendance.wp10_commands")
local kinsect = require("ascendance.wp10_kinsect")
local powder = require("ascendance.wp10_powder")
local guide = require("ascendance.wp10_guide")
local extract_hud = require("ascendance.wp10_extract_hud")

local wp = {
    type = core.enum("app.WeaponDef.TYPE", "ROD"),
    rules = data.boost,
    effects = {
        data.effects.kinsect.path,
        data.effects.rise.path,
        "Art/VFX/EffectEditor/Weapon/it11/11_it11_050.efx",
        "Art/VFX/EffectEditor/Weapon/it10/11_it10_520.efx",
        "Art/VFX/EffectEditor/Weapon/it10/11_it10_521.efx",
        "Art/VFX/EffectEditor/Weapon/it10/11_it10_522.efx",
        "Art/VFX/EffectEditor/Weapon/it10/11_it10_530.efx",
        "Art/VFX/EffectEditor/Weapon/it10/11_it10_531.efx",
        "Art/VFX/EffectEditor/Weapon/it10/11_it10_532.efx",
    },
    sounds = {
        file = "11_TriggerInfoList/2_00_00/Weapon/HunterWp10_Effect_2_00_00TriggerInfoListData.user",
        trigger = 2521727347,
        media = "12_Bank/2_00_00/Weapon/Wp10/Wp10_2_00_00_m_BankListData.user",
        bank = "Wp10_Cmn_2_00_00_m",
        insect = {
            file = "11_TriggerInfoList/2_00_00/Weapon/HunterWp10_Insect_Effect_2_00_00_TriggerInfoListData.user",
            trigger = 3768910015,
            media = "12_Bank/2_00_00/Weapon/Wp10/Wp10_Insect/Wp10_Insect_2_00_00_m_BankListData.user",
            bank = "Wp10_Insect_Cmn_2_00_00_m",
        },
        extra = {
            {
                file = "11_TriggerInfoList/Weapon/HunterWp11_Effect_TriggerInfoListData.user",
                trigger = 2882888191,
                media = "12_Bank/Weapon/Wp11/Wp11_m_BankListData.user",
                bank = "Wp11_Cmn_m",
                global = true,
            },
        },
    },
}

local API = core.api {
    update = { "app.cHunterWp10Handling", "doUpdate()" },
    enter = { "app.HunterCharacter", "doBaseActionEnter(ace.ACTION_ID)" },
    red = { "app.cHunterWp10Handling", "get_IsRed()" },
    triple = { "app.cHunterWp10Handling", "get_IsTrippleUp()" },
}

local classes = {}

for name, pair in pairs(data.actions) do
    if name:sub(1, 1) == "c" then
        classes[pair[1] * 1000 + pair[2]] = name
    end
end

function wp.class(category, index)
    return category and classes[category * 1000 + index]
end

function wp.action(p, class)
    local id = data.actions[class]
    return id and core.action(p.hunter, id[1], id[2])
end

function wp.red(p)
    return p.handling:call(API.red) or wp.reserved_red ~= nil
end

function wp.triple(p)
    return p.handling:call(API.triple) == true
end

function wp.tracks(p)
    local list = p.bank == data.bank and data.motions or p.bank == data.main_bank and data.base_windows
    local entry = list and list[p.motion_id] or nil
    local extra = data.common_cancel[p.bank]
    return entry, entry and entry.cancel or extra and extra[p.motion_id], entry and entry.flags
end

local cues = { boost_on = data.gesture_sounds[0], boost_failed = data.gesture_sounds[4] }

local parts = kit.new(wp, data, {
    tracks = wp.tracks,
    action = "spiral",
    upper = { boost_on = 1, boost_off = 3, boost_failed = 5 },
    sounds = cues,
    hosted = function() return wp.host and wp.state == wp.host and wp.host.entered end,
    after_trigger = function() return wp.state and wp.state.triggered end,
    trigger = function(p) return actions.toggle_trigger(wp, p) end,
})

wp.parts = parts

function wp.player()
    local p = core.player
    if p and p.handling and kit.current == parts and core.cfg.enabled then
        return p
    end
end

local carriers = {
    mark_front = "cBatonMarking",
    mark_back = "cBatonMarking",
    mark_left = "cBatonMarking",
    mark_right = "cBatonMarking",
    mark_second = "cBatonVSlash",
    inverted = "cSelfJump",
    tornado = "cBatonFinish",
    charge = "cInsectAttackPenetrate",
    shoot = "cInsectAttackPenetrate",
    rise = "cSelfJump",
    rise_land = "cBatonVSlash",
    combo = "cBatonUSlash",
    spiral = "cBatonUSlash",
}

local alternates = {
    cBatonUSlash = "cBatonUSlashSuper",
    cBatonVSlash = "cBatonVSlashSuper",
    cBatonMarking = "cBatonUSlash",
    cBatonFinish = "cBatonSpinSlashSuper",
}

local clips = {
    mark_front = 30, mark_back = 34, mark_left = 32, mark_right = 33, mark_second = 31,
    tornado = 20, charge = 15, shoot = 16, rise = 23, combo = 10, spiral = 8,
    boost_on = 0, boost_failed = 4,
}

function wp.motion(id)
    return data.bank << 12 | id
end

local function write(object, name, value)
    if name == "_RootSubActionId" then
        core.set_root_sub(object, value)
    else
        object:set_field(name, value)
    end
end

function wp.replace(state, object, name, value)
    if not object or value == nil then
        return
    end

    local old

    if name == "_RootSubActionId" then
        old = core.root_sub(object)
    else
        old = object:get_field(name)
    end

    if old ~= nil and old ~= value then
        state.changes[#state.changes + 1] = { object, name, old }
        write(object, name, value)
    end
end

local function restore(state)
    if state and state.changes then
        for i = #state.changes, 1, -1 do
            write(table.unpack(state.changes[i]))
        end

        state.changes = {}
    end
end

local function prepare(state)
    local name, action = state.name, state.action
    local root = data.sub_roots[name]
    wp.replace(state, action, "_RootSubActionId", root._RootSubActionId)
    wp.replace(state, action, "_SubMotionInfluence", root._SubMotionInfluence)
    wp.replace(state, action:get_field("_StartTurnInfo"), "_StartTurnType", state.move.turn)

    if action:get_type_definition():is_a("app.Wp10Action.cWp10BatonAttackBase") then
        local motion = name == "rise_land" and (data.main_bank << 12 | 183) or wp.motion(state.motion)
        wp.replace(state, action, "_Motion", motion)
        wp.replace(state, action, "_EnableCharge", name ~= "rise_land")
        wp.replace(state, action, "_DirectChargeLv", name:find("^mark_") and name ~= "mark_second" and 1 or 2)
    end
end

local function show_gesture(p, g)
    g.entered = true
    motions.set(p, wp.motion(g.motion))
end

local function stand(p, name)
    local idle = parts.on_action(p, "cIdle", "cIdleTurn")
    if not idle and not parts.ask_for(p, "cIdle", "attack dodge sheathe slinger whetstone aim walk") then
        return false
    end

    local g = { name = name, motion = clips[name], standing = true, cut = not idle, born = kit.frame }
    wp.host = g

    if idle then
        parts.claim("walk")
        show_gesture(p, g)
    end

    return true
end

local function candidate(p, name)
    local class = carriers[name]
    local current = wp.state and wp.state.class
    if class == current and alternates[class] then
        class = alternates[class]
    end

    local action = wp.action(p, class)
    if not action then
        return nil
    end

    restore(wp.pending)
    local id = data.actions[class]

    local state = {
        name = name,
        class = class,
        action = action,
        category = id[1],
        index = id[2],
        motion = clips[name],
        move = data.moves[name],
        born = kit.frame,
        changes = {},
        from = { id = p.bank << 12 | p.motion_id, frame = p.frame, sliding = current == "cWpSlidingOn" },
    }

    if name == "rise" then
        state.previous_charge = p.handling:get_field("ChargeAttackLv")
        state.charge_time = p.handling:get_field("_ChargeTimer")
    end

    wp.pending = state
    prepare(state)
    kinsect.prepare(wp, p, state)
    return state
end

function wp.start(p, name, below)
    if cues[name] then
        return stand(p, name)
    end

    if not wp.ready or name == "spiral" and not boost.available("ACTION") then
        return false
    end

    local state = candidate(p, name)
    if not state then
        return false
    end

    if not core.request_action(p.hunter, state.category, state.index) then
        restore(state)
        wp.pending = nil
        return false
    end

    if name == "spiral" then
        kit.boost_commands_off()
    end

    parts.claim(below or "attack aim walk")
    return true
end

local function entered(p, category, index, starting)
    -- cWp10InsectAttackJudgeCase (base 0x59f0b45) requests 2/54 directly from the sub table.
    if starting and category == 2 and index == 54 and parts.boost_row()
        and not (wp.pending and wp.pending.name == "charge") then
        candidate(p, "charge")
    end

    local pending, old = wp.pending, wp.state
    local selected = pending and pending.category == category and pending.index == index
    local class = wp.class(category, index)
    local state = selected and pending or { category = category, index = index, class = class, changes = {} }

    if old then
        core.guard("glaive exit", actions.exit, wp, p, old, state)
        restore(old)
    end

    if not selected then
        restore(pending)
    end

    wp.pending, wp.state = nil, state

    if not wp.host or not wp.host.standing then
        wp.host = selected and state or nil
    end

    state.entered = true
    state.boosted = boost.active
    state.triple = wp.triple(p)
    state.fresh = true
    wp.trigger_row, wp.window, wp.switched = false, false, false
    core.guard("glaive entry", actions.enter, wp, p, state)
    core.guard("Kinsect entry", kinsect.enter, wp, p, state)
end

local function gesture(p, g)
    if not parts.on_action(p, "cIdle", "cIdleTurn") then
        if g.went_on == p.category * 1000 + p.index then
            wp.host = nil

            if not wp.gesture and not g.taken then
                parts.gesture(p, g.name, g.frame, g.requested)
            end
        elseif g.entered or kit.frame > g.born + 1 then
            parts.turn_on(g)
            wp.host = nil
        end

        return
    end

    if not g.entered then
        show_gesture(p, g)
    elseif p.bank ~= data.bank or p.motion_id ~= g.motion then
        parts.turn_on(g)
        wp.host = nil
    else
        g.frame = p.frame
        local trigger = data.motions[g.motion].trigger
        if trigger and trigger.ActionTrg1 and p.frame >= trigger.ActionTrg1[1] then
            parts.turn_on(g)
        end

        if motions.over(p) and not g.held and motions.hold_last_frame(p, p.seconds) then
            g.held = true
        elseif motions.over(p) then
            parts.turn_on(g)
            wp.host = nil

            if wp.rest then
                motions.set(p, wp.rest)
            end
        end
    end
end

local function handling(p)
    local now = core.look(p)
    local state = wp.state
    if not state or state.category ~= now.category or state.index ~= now.index then
        entered(now, now.category, now.index)
        state = wp.state
    end

    parts.cut_sheathed(now)
    parts.gestures_end(now)

    if wp.host and wp.host.standing and not wp.host.entered and parts.on_action(now, "cIdle", "cIdleTurn") then
        show_gesture(now, wp.host)
    end

    core.guard("glaive action", actions.update, wp, now, state)
    kit.updated("actions")
    kit.updated("handling")
    kit.boost_filters(now)
    core.guard("Kinsect", kinsect.update, wp, now, state)
    core.guard("powder", powder.update, wp, now)

    local curves = data.sound_curves[state.curve or state.name]
    if wp.curves ~= curves or curves and state.fresh then
        wp.curves = curves
        sound.curves(p.hunter, curves, state.fresh)
    end

    state.fresh = false
end

function wp.update(p, dt)
    if not wp.ready or not core.same(wp.motion_component, p.motion) or core.bank_lost(p.motion) then
        if wp.motion_component then
            wp.leave()
        end

        wp.ready = core.attach_bank(p.motion, data.resource.bank)
        wp.motion_component, wp.boosted = p.motion, boost.active
    end

    if not wp.ready then
        return
    end

    if wp.pending and wp.pending.born < kit.frame then
        restore(wp.pending)
        wp.pending = nil
    end

    if not wp.state then
        entered(p, p.category, p.index)
    end

    if wp.host and wp.host.standing then
        gesture(p, wp.host)
    elseif not wp.host and p.drawn and p.bank ~= data.bank and parts.on_action(p, "cIdle") then
        wp.rest = p.bank << 12 | p.motion_id
    end

    parts.update_gesture(p, dt)
    parts.update_sheathed(p)
    parts.inputs(p)
    parts.boost_on(p)
    parts.boost_over(p)
    parts.ask()
    commands.update(wp, p, wp.state)
end

function wp.late(p)
    local entry, filters = wp.tracks(p), actions.filters(wp, p)
    bracer.tracks(p, entry, filters)
    parts.effect_sounds(p, entry and entry.effect_sounds, filters)
    bracer.cue(wp.window, p.hunter)

    for _, span in ipairs(entry and entry.timer_rate or {}) do
        if p.frame >= span[1] and p.frame <= span[2] then
            boost.motion_rate = span[3]
        end
    end

    local g = wp.host
    local cue = g and g.entered and cues[g.name]
    if cue and not g.sounded and p.bank == data.bank and p.motion_id == g.motion and p.frame >= cue[1] then
        g.sounded = true
        sound.trigger(p.hunter, cue[2])
    end
end

function wp.leave()
    restore(wp.pending)
    restore(wp.state)
    core.guard("glaive reset", actions.leave, wp)
    core.guard("Kinsect reset", kinsect.leave, wp)
    core.guard("powder reset", powder.leave, wp)
    core.guard("input reset", commands.leave, wp)
    wp.ready, wp.motion_component, wp.host, wp.state, wp.pending = false, nil, nil, nil, nil
    wp.gesture, wp.sheathed, wp.curves, wp.rest, wp.heard = nil, nil, nil, nil, nil
    wp.boost_press, wp.refused, wp.kept, wp.trigger_held, wp.trigger_row = nil, false, {}, false, false
    wp.last_red_timer, wp.was_red_soon, wp.red_fading = nil, nil, nil
end

function wp.install()
    local id = sdk.find_type_definition("ace.ACTION_ID")
    if id and API.enter then
        sdk.hook(sdk.find_type_definition("app.HunterCharacter"):get_method(API.enter), function(args)
            local p = wp.player()
            if p and wp.ready and core.same(p.hunter, sdk.to_managed_object(args[2])) then
                core.guard("glaive action start", entered, p, sdk.get_native_field(args[3], id, "_Category"),
                    sdk.get_native_field(args[3], id, "_Index"), true)
            end
        end)
    end

    if API.update then
        sdk.hook(sdk.find_type_definition("app.cHunterWp10Handling"):get_method(API.update), function(args)
            local p = wp.player()
            if p and wp.ready and core.same(p.handling, sdk.to_managed_object(args[2])) then
                core.guard("glaive", handling, p)
            end
        end)
    end

    core.guard("glaive actions", actions.install, wp)
    core.guard("glaive commands", commands.install, wp)
    core.guard("glaive guide", guide, wp)
    core.guard("extract gauge", extract_hud, wp)
    core.guard("Kinsect hooks", kinsect.install, wp)
    core.guard("powder hooks", powder.install, wp)
end

return wp
