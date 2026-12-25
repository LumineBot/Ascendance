local core = require("ascendance.core")
local boost = require("ascendance.player.common.boost")
local hud = require("ascendance.gui.hud")
local bracer = require("ascendance.player.common.bracer")
local fx = require("ascendance.fx")
local sound = require("ascendance.sound")
local guide = require("ascendance.gui.guide")
local combo = require("ascendance.gui.combo")
local kit = require("ascendance.kit")
local focus = require("ascendance.player.common.focus")
local loading = require("ascendance.gui.loading")
local training = require("ascendance.gui.training")
local hints = require("ascendance.gui.hints")
local settings = require("ascendance.gui.settings")
local disconnect = require("ascendance.gui.menu.disconnect")
local facility = require("ascendance.facility")
local counter = require("ascendance.facility.counter")
local departure = require("ascendance.facility.departure")
local camp_map = require("ascendance.gui.map.camp")
local locale_map = require("ascendance.gui.map.locale")
local quest_timer = require("ascendance.gui.quest_timer")
local scenes = require("ascendance.facility.recurring_scenes")
local seikret = require("ascendance.porter")
local supplies = require("ascendance.porter.supplies")
local flight = require("ascendance.porter.air")
local moves = require("ascendance.porter.moves")
local wp00 = require("ascendance.player.wp00")
local wp01 = require("ascendance.player.wp01")
local wp02 = require("ascendance.player.wp02")
local wp04 = require("ascendance.player.wp04")
local wp05 = require("ascendance.player.wp05")
local wp06 = require("ascendance.player.wp06")
local wp07 = require("ascendance.player.wp07")
local wp08 = require("ascendance.player.wp08")
local wp09 = require("ascendance.player.wp09")
local wp11 = require("ascendance.player.wp11")
local wp12 = require("ascendance.player.wp12")
local wp13 = require("ascendance.player.wp13")
local wp03 = require("ascendance.player.wp03")
local wp10 = require("ascendance.player.wp10")
local weapons = { wp00, wp01, wp02, wp04, wp05, wp06, wp07, wp08, wp09, wp11, wp12, wp13, wp03, wp10 }
local common = require("ascendance.data.common")

local function weapon_of(p)
    for _, weapon in ipairs(weapons) do
        if weapon.type == p.weapon then
            return weapon
        end
    end
end

core.load_config()
core.guard("settings", settings.install)
core.guard("Go offline", disconnect.install)
core.guard("facility", facility.install)
core.guard("quest counter", counter.install)
core.guard("quest confirmation", departure.install)
core.guard("camp map", camp_map.install)
core.guard("locale map", locale_map.install)

-- Fashion is optional: the main mod also runs without its files.
local has_fashion, fashion = pcall(require, "ascendance.fashion")

if has_fashion then
    core.guard("fashion", fashion.install)
    bracer.slinger = fashion.slinger
elseif not tostring(fashion):find("module 'ascendance.fashion' not found", 1, true) then
    core.fail("fashion", fashion)
end

boost.setup(weapons[1].rules) -- gauge levels and shared rules are the same for every weapon
core.guard("install", boost.install, function(p) return weapon_of(p) ~= nil end)

core.guard("install", kit.install)
core.guard("install", focus.install)
core.guard("quest timer", quest_timer.install)
core.guard("recurring cutscenes", scenes.install)
core.guard("Seikret", seikret.install)
core.guard("Seikret supplies", supplies.install)
core.guard("Seikret flight", flight.install)
core.guard("Seikret moves", moves.install)

for _, weapon in ipairs(weapons) do
    core.guard("install", weapon.install)
end

core.guard("install", guide.install, weapon_of, weapons, flight.guide)
core.guard("install", guide.light_rows, weapon_of)
core.guard("install", guide.label_tabs, common.play_guide.tabs)
core.guard("install", guide.caption_media, common.play_guide)
core.guard("install", guide.weapon_pages, common.play_guide)
core.guard("install", guide.mark_new, common.play_guide.new)
core.guard("install", combo.install, weapon_of)
core.guard("install", combo.install_log)
core.guard("install", loading.install)
core.guard("install", training.install)
core.guard("install", hud.install)

local function preload()
    local list = { { "via.gui.GUIResource", common.hud.asset } }
    seikret.preload(list)
    flight.preload(list)
    local b = common.bracer
    if b.mesh then
        list[#list + 1] = { "via.render.MeshResource", b.mesh }
        list[#list + 1] = { "via.render.MeshMaterialResource", b.material }
        list[#list + 1] = { "via.motion.MotionBankResource", b.bank }
        list[#list + 1] = { "via.motion.JointConstraintsResource", b.constraints }
    end

    local effects = {}

    for _, e in pairs(b.effects) do
        effects[e.path] = true
    end

    for _, weapon in ipairs(weapons) do
        local resource = weapon.data and weapon.data.resource
        if resource and resource.main then
            list[#list + 1] = { "via.motion.MotionListResource", resource.main }
        end

        for _, curves in pairs(weapon.data and weapon.data.sound_curves or {}) do
            for _, place in ipairs(curves.own) do
                if place.asset then
                    list[#list + 1] = { "via.timeline.UserCurveResource", place.asset }
                end
            end
        end

        for _, path in ipairs(weapon.effects) do
            effects[path] = true
        end
    end

    for path in pairs(effects) do
        list[#list + 1] = { "via.effect.EffectResource", path }
    end

    core.preload(list)
end

local current
local pending -- the weapon whose rules have not run in this frame, and the frame's length
local late_dt = 0

-- The weapon's rules, once this frame's commands are known (kit.run). If the game skips the hunter's input, for example
-- in an event, they run after its update.
local function decide()
    local frame = pending
    pending = nil

    if frame and core.player then
        core.guard("Seikret flight input", flight.input, core.player)
        kit.decide(frame.weapon.update, core.player, frame.dt)
        core.guard("bracer motion", bracer.switched)
    end
end

kit.run = function()
    if pending and core.player then
        core.guard("Seikret input", seikret.input, core.player)
        core.guard("Seikret supplies", supplies.input, core.player)
    end

    decide()
end

local function take(weapon)
    if weapon == current then
        return
    end

    if current then
        core.guard("weapon change", current.leave)
        core.guard("button guide reset", guide.reset)
    end

    current, kit.current = weapon, weapon and weapon.parts

    if weapon then
        boost.use(weapon.rules)
    end
end

local function clear_display()
    if hud.object then
        hud.destroy()
    end

    fx.clear()
end

local function remove()
    local p = core.player
    core.guard("Seikret flight reset", flight.reset, p)
    core.guard("Seikret moves reset", moves.reset)
    core.guard("Seikret reset", seikret.reset, p)
    supplies.reset()
    core.guard("play guide controls", guide.restore_controls)
    take(nil)
    core.guard("key delays", kit.restore_lags)
    core.guard("bracer", bracer.destroy, p and p.hunter)
    core.guard("health and stamina", hud.gauge_layouts, {})
    core.guard("quest timer", quest_timer.reset)
    core.guard("recurring cutscenes", scenes.reset)
    clear_display()
    core.player, pending = nil, nil
end

local function update()
    pending = nil
    local dt = core.delta_time()
    local p = core.snapshot()
    local weapon = p and weapon_of(p) or nil
    take(weapon)

    if not weapon then -- no hunter, or a weapon that is not supported yet
        core.guard("Seikret flight reset", flight.reset, p)
        core.guard("Seikret reset", seikret.reset, p)
        supplies.reset()
        core.guard("key delays", kit.restore_lags)

        if p then
            core.guard("boost", boost.update, dt, p) -- Boost and the gauge go on with every weapon
            hud.hide()
        else
            clear_display()
        end

        if bracer.object then
            bracer.destroy(p and p.hunter)
        end

        return
    end

    if not core.preloaded() then
        preload()
    end

    core.poll_input()
    core.guard("command masks", kit.tick, p)
    core.guard("key delays", kit.key_lags, p)
    core.guard("key icons", guide.bind_keys)
    core.guard("boost", boost.update, dt, p)
    p.clock = dt
    pending = { weapon = weapon, dt = p.seconds or dt } -- actions count the hunter's own time, hit stop included
    late_dt = dt
end

re.on_pre_application_entry("UpdateBehavior", function()
    if has_fashion then
        core.guard("fashion", fashion.update)
    end

    if not core.cfg.enabled then
        remove()
        return
    end

    core.guard("health and stamina", hud.gauge_layouts, core.cfg)
    core.guard("update", update)
end)

re.on_pre_application_entry("LateUpdateBehavior", function()
    camp_map.update()
    local p = core.cfg.enabled and core.player
    local weapon = p and weapon_of(p)

    if weapon then
        decide()
        core.guard("weapon update", kit.updated) -- where the weapon's update did not run
    end

    core.guard("hints", hints.update)

    if core.cfg.enabled then
        core.guard("quest timer", quest_timer.update, core.delta_time())
    end

    if not weapon then
        return
    end

    core.guard("late state", core.refresh, p)
    core.guard("sounds", sound.update, p, weapon.sounds)
    core.guard("late update", weapon.late, p, late_dt)
    core.guard("late gesture", weapon.parts.late_gesture, p)
    core.guard("sheathed gesture", weapon.parts.late_sheathed, p)
    core.guard("wing", bracer.late, p, weapon.parts.entry(p), weapon.filters)
    core.guard("bracer", bracer.update, p)
    core.guard("Seikret flight", flight.late, p)
    core.guard("effects", fx.update, late_dt)
    core.guard("gauge flash", boost.late)
    core.guard("gauge", hud.update, late_dt, p)
    core.guard("Seikret switch", seikret.late, p)
end)

-- via.hid.GamePadButton bits, in rows of four
local PAD_BUTTONS = {
    { 1, "↑" }, { 2, "↓" }, { 4, "←" }, { 8, "→" },
    { 256, "L1", "LB" }, { 512, "L2", "LT" }, { 1024, "R1", "RB" }, { 2048, "R2", "RT" },
    { 16, "△", "Y" }, { 32, "✕", "A" }, { 64, "□", "X" }, { 128, "○", "B" },
    { 4096, "L3", "LS" }, { 8192, "R3", "RS" },
}

local function pad_summary(mask)
    local ps_buttons, xbox_buttons = {}, {}

    for _, button in ipairs(PAD_BUTTONS) do
        local bit, ps, xbox = table.unpack(button)
        if mask & bit ~= 0 then
            ps_buttons[#ps_buttons + 1] = ps
            xbox_buttons[#xbox_buttons + 1] = xbox or ps
        end
    end

    if #ps_buttons == 0 then
        return "none"
    end

    local ps, xbox = table.concat(ps_buttons, " + "), table.concat(xbox_buttons, " + ")
    return ps == xbox and ps or ps .. " / " .. xbox
end

local key_names -- what the key lists show: no key, then every key in the game's order

local function list_keys()
    local numbers, by_number = core.mouse_keys(), {}

    for name, number in pairs(numbers) do
        by_number[number] = name
    end

    key_names = { "-" }

    for number = 0, numbers.MAX - 1 do
        key_names[#key_names + 1] = by_number[number]
    end
end

re.on_draw_ui(function()
    if not imgui.tree_node("Ascendance") then
        return
    end

    local cfg, changed = core.cfg, false

    local function option(label, key)
        local hit
        hit, cfg[key] = imgui.checkbox(label, cfg[key])
        changed = changed or hit
    end

    local function number(label, key, low, high)
        local hit
        hit, cfg[key] = imgui.drag_int(label, cfg[key], 1, low or 0, high or 65535)
        changed = changed or hit
    end

    local function choice(label, key, ...) -- the setting counts from 0
        local hit, index = imgui.combo(label, cfg[key] + 1, { ... })
        if hit then
            cfg[key], changed = index - 1, true
        end
    end

    local function pad_buttons(label, key)
        local mask = cfg[key] or 0
        imgui.text(label .. ": " .. pad_summary(mask))

        for column = 1, 4 do
            if column > 1 then
                imgui.same_line()
            end

            imgui.begin_group()

            for i = column, #PAD_BUTTONS, 4 do
                local bit, ps, xbox = table.unpack(PAD_BUTTONS[i])
                local name = xbox and ps .. " / " .. xbox or ps
                local hit, on = imgui.checkbox(name .. "##" .. key, mask & bit ~= 0)
                if hit then
                    mask = on and mask | bit or mask & ~bit
                    cfg[key], changed = mask, true
                end
            end

            imgui.end_group()
        end

        if imgui.button("Default##" .. key) then
            cfg[key], changed = core.defaults[key], true
        end
    end

    local function keyboard_key(label, key)
        local now = 1

        for i, name in ipairs(key_names) do
            if name == cfg[key] then
                now = i
            end
        end

        local hit, index = imgui.combo(label, now, key_names)
        if hit then
            cfg[key], changed = index > 1 and key_names[index] or false, true
        end
    end

    option("Enabled", "enabled")

    if imgui.tree_node("Game Settings") then
        choice("Boost Gauge", "hud_size", "Small", "Default", "Large", "Hidden")
        choice("Floating Text", "floating_text_size", "Small", "Default", "Large", "Hidden")
        choice("Boost Gauge Display", "hud_display", "Fixed", "Dynamic")
        choice("Health & Stamina Gauge Display", "health_stamina_display", "Type 1", "Type 2")
        choice("Quest Timer Placement", "quest_timer", "Next to Objectives", "Next to Health Gauge")
        choice("Next Targeted Monster", "camera_retarget", "Type 1", "Type 2")
        choice("Seikret Supply Settings", "seikret_supply", "Type 1", "Type 2")
        choice("Auto-skip Recurring Cutscenes", "skip_scenes", "On", "Off")
        choice("Evasion Input Settings for Weapons", "evade_input", "Type 1", "Type 2")
        choice("Seikret Auto-glide", "seikret_auto_glide", "On", "Off")
        choice("Terrain-based Auto-glide", "terrain_auto_glide", "On", "Off")
        choice("Accelerated Gliding Controls (Controller)", "glide_pad", "Type 1", "Type 2", "Type 3")
        choice("Accelerated Gliding Controls (Keyboard)", "glide_keyboard", "Type 1", "Type 2", "Type 3")
        choice("Seikret Weapon Switching", "seikret_weapon_switch", "Type 1", "Type 2", "Type 3", "Type 4")
        choice("Item Claiming Cursor Position", "reward_cursor", "Type 1", "Type 2")
        choice("Custom Radial Menu Display Speed", "radial_speed", "1", "2", "3", "4", "5")
        choice("Customize Radial Menu Mode", "radial_editor", "Use Device Settings", "Controller Mode", "Keyboard Mode")
        choice("Equip/Unequip Mantle Shortcut", "mantle_shortcut", "Type 1", "Type 2", "Type 3", "Type 4")
        choice("Target Camera Focus Point", "target_focus", "Type 1", "Type 2")
        option("Display Skill/Item Effects Only in Locales", "locale_effects")
        choice("Skill Effect Notification Type", "skill_notice", "Display as Floating Text", "Display in Chat", "Do Not Display")
        choice("Weapon Switch Notification Type", "weapon_switch_notice", "Display as Floating Text", "Display in Chat", "Do Not Display")
        choice("Charge Blade Perfect Guard Controls", "cb_ctrl", "Type 1", "Type 2")
        choice("Reload When Drawing Weapon", "reload_on_draw", "Reload", "Do Not Reload")
        choice("Overcharge Controls", "hb_reload", "Type 1", "Type 2", "Type 3")
        choice("Cluster Bomb Controls", "cluster_bomb", "Aim", "Hold Special Attack")
        imgui.tree_pop()
    end

    if imgui.tree_node("Bindings") then
        pad_buttons("Controller: Boost on", "pad_boost_toggle")
        pad_buttons("Controller: Boost Action", "pad_boost_action")

        if not key_names then
            list_keys()
        end

        keyboard_key("Keyboard: Boost on", "key_boost_toggle")
        keyboard_key("Keyboard, second key: Boost on", "key_boost_toggle_2")
        keyboard_key("Keyboard: Boost Action", "key_boost_action")
        keyboard_key("Keyboard, second key: Boost Action", "key_boost_action_2")
        imgui.tree_pop()
    end

    if imgui.tree_node("Debug") then
        if not core.guard("Go offline", disconnect.draw) then
            imgui.text("Go offline is unavailable in this game build")
        end

        number("Boost Bracer level", "bracer_level", 1, #boost.rules.levels)
        option("Disable Seikret flap cooldown", "flap_no_cooldown")
        imgui.tree_pop()
    end

    if changed then
        settings.apply_overrides()
        core.save_config()
    end

    imgui.tree_pop()
end)

re.on_config_save(core.save_config)

re.on_script_reset(remove)

-- The game destroys its scenes from this entry on, so no cleanup can succeed any more.
re.on_pre_application_entry("TerminateScene", function()
    core.closing = true
end)

-- The quests are optional too. Araketa loads before Skybound Eyrie and Teostra after it.
local function quest(name, module)
    local ok, err = pcall(require, module)
    if not ok and not tostring(err):find("module '" .. module .. "' not found", 1, true) then
        core.fail(name, err)
    end
end

quest("Araketa", "ascendance.quest.araketa")

-- Skybound Eyrie is optional: the main mod also runs without its files.
local has_eyrie, eyrie = pcall(require, "ascendance.eyrie")

if has_eyrie then
    core.guard("Eyrie install", eyrie.install)

    core.guard("Eyrie title", function()
        local title = require("ascendance.eyrie.stage.title")
        title.install()

        re.on_application_entry("LateUpdateBehavior", function()
            core.guard("Eyrie title", title.update)
        end)
    end)
elseif not tostring(eyrie):find("module 'ascendance.eyrie' not found", 1, true) then
    core.fail("Eyrie", eyrie)
end

quest("Teostra", "ascendance.quest.teostra")
