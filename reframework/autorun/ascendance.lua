local core = require("ascendance.core")
core.load_config()

-- The comparison needs a fresh Lua state before any gameplay hooks are installed.
local expires = core.cfg.performance_until
local compare = type(expires) == "number" and os.time() <= expires

if expires then
    core.cfg.performance_until = nil
    core.save_config()
end

local guard = core.guard
local sample, results, compare_until

local function stop_sample()
    core.guard, sample = guard, nil
end

local function start_sample()
    results = {}
    local second, ready, start, last, frames, worst
    local rows, total, calls
    local enabled = core.cfg.enabled

    local function report(format, ...)
        results[#results + 1] = format:format(...)
    end

    local function timed(name, fn, ...)
        local row = rows[name]
        if not row then
            row = { name = name:match("^[^(]+"), seconds = 0, calls = 0 }
            rows[name] = row
        end

        -- Subtract nested calls from the parent's time.
        local prior, begin = total, os.clock()
        local result = guard(name, fn, ...)
        local elapsed = os.clock() - begin
        row.seconds = row.seconds + elapsed - (total - prior)
        row.calls = row.calls + 1
        total, calls = prior + elapsed, calls + 1
        return result
    end

    local function breakdown()
        report("Guarded calls per update    %.2f ms    %.1f calls", total * 1000 / frames, calls / frames)
        local order = {}

        for _, row in pairs(rows) do
            order[#order + 1] = row
        end

        table.sort(order, function(a, b) return a.seconds > b.seconds end)

        for i = 1, math.min(#order, 5) do
            local row = order[i]
            report("  %s    %.3f ms    %.1f calls", row.name, row.seconds * 1000 / frames, row.calls / frames)
        end
    end

    local function step()
        if reframework:is_drawing_ui() then
            core.guard, ready, start = guard, nil, nil
            return
        end

        local now = os.clock()
        ready = ready or now + 2
        if now < ready then
            return
        end

        if not start then
            if enabled ~= core.cfg.enabled then
                report("Enabled changed. Restart the measurement.")
                return true
            end

            if second and not compare then
                rows, total, calls = {}, 0, 0
                core.guard = timed
            end

            start, last, frames, worst = now, now, 0, 0
            return
        end

        worst = math.max(worst, now - last)
        frames, last = frames + 1, now
        local elapsed = now - start
        if elapsed < 7 then
            return
        end

        core.guard = guard
        local label = second and "Profiled" or enabled and "Enabled" or "Disabled"

        if compare then
            label = second and "Data only" or "Before data"
        end

        report("%s    %.1f updates/s    %.2f ms avg    %.0f ms max", label, frames / elapsed,
            elapsed * 1000 / frames, worst * 1000)

        if second then
            if not compare then
                breakdown()
            end

            local mode = compare and "without gameplay hooks" or "with gameplay hooks"
            log.info("[Ascendance] Performance " .. mode)

            for _, line in ipairs(results) do
                log.info("[Ascendance] " .. line)
            end

            report("Results saved to re2_framework_log.txt")
            return true
        end

        if compare then
            require("ascendance.data.common")
            require("ascendance.data.settings")
            require("ascendance.data.seikret")

            for i = 0, 13 do
                require(("ascendance.data.wp%02d"):format(i))
            end
        end

        second, ready, start = true, nil, nil
    end

    sample = function()
        local ok, finished = pcall(step)
        if not ok or finished then
            stop_sample()

            if not ok then
                report("Measurement stopped. See the REFramework log.")
                core.fail("performance measurement", finished)
            end
        end
    end
end

local function performance_menu()
    if not compare and not imgui.tree_node("Performance") then
        return
    end

    if results then
        for _, line in ipairs(results) do
            imgui.text(line)
        end
    end

    if sample then
        imgui.text("Close REFramework for 20 seconds. Opening it restarts the current sample.")

        if not compare and imgui.button("Cancel measurement") then
            stop_sample()
        end
    elseif compare then
        imgui.text("Use ScriptRunner > Reset scripts to restore Ascendance.")
    elseif compare_until and os.time() <= compare_until then
        imgui.text("Use ScriptRunner > Reset scripts within a minute.")
        imgui.text("This resets all scripts and skips Ascendance gameplay hooks once.")

        if imgui.button("Cancel comparison") then
            compare_until = nil
        end
    else
        if imgui.button("Start measurement") then
            start_sample()
        end

        if imgui.button("Compare without hooks") then
            compare_until = os.time() + 60
        end
    end

    if not compare then
        imgui.tree_pop()
    end
end

if compare then
    start_sample()

    re.on_pre_application_entry("UpdateBehavior", function()
        if sample then
            sample()
        end
    end)

    re.on_draw_ui(function()
        if imgui.tree_node("Ascendance") then
            imgui.text("Performance comparison    Gameplay hooks off")
            performance_menu()
            imgui.tree_pop()
        end
    end)

    return
end

local boost = require("ascendance.boost")
local hud = require("ascendance.hud")
local bracer = require("ascendance.bracer")
local fx = require("ascendance.fx")
local sound = require("ascendance.sound")
local guide = require("ascendance.guide")
local combo = require("ascendance.combo")
local kit = require("ascendance.kit")
local loading = require("ascendance.loading")
local training = require("ascendance.training")
local hints = require("ascendance.hints")
local settings = require("ascendance.settings")
local seikret = require("ascendance.seikret")
local wp00 = require("ascendance.wp00")
local wp01 = require("ascendance.wp01")
local wp02 = require("ascendance.wp02")
local wp04 = require("ascendance.wp04")
local wp05 = require("ascendance.wp05")
local wp06 = require("ascendance.wp06")
local wp07 = require("ascendance.wp07")
local wp08 = require("ascendance.wp08")
local wp09 = require("ascendance.wp09")
local wp11 = require("ascendance.wp11")
local wp12 = require("ascendance.wp12")
local wp13 = require("ascendance.wp13")
local wp03 = require("ascendance.wp03")
local wp10 = require("ascendance.wp10")
local weapons = { wp00, wp01, wp02, wp04, wp05, wp06, wp07, wp08, wp09, wp11, wp12, wp13, wp03, wp10 }
local common = require("ascendance.data.common")

local function weapon_of(p)
    for _, weapon in ipairs(weapons) do
        if weapon.type == p.weapon then
            return weapon
        end
    end
end

core.guard("settings", settings.install)

boost.setup(weapons[1].rules) -- gauge levels and shared rules are the same for every weapon
core.guard("install", boost.install, function(p) return weapon_of(p) ~= nil end)

core.guard("install", kit.install)
core.guard("Seikret", seikret.install)

for _, weapon in ipairs(weapons) do
    core.guard("install", weapon.install)
end

core.guard("install", guide.install, weapon_of)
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
        kit.decide(frame.weapon.update, core.player, frame.dt)
        core.guard("bracer motion", bracer.switched)
    end
end

kit.run = function()
    if pending and core.player then
        core.guard("Seikret input", seikret.input, core.player)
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
    core.guard("Seikret reset", seikret.reset, p)
    core.guard("play guide controls", guide.restore_controls)
    take(nil)
    core.guard("key delays", kit.restore_lags)
    core.guard("bracer", bracer.destroy, p and p.hunter)
    core.guard("health and stamina", hud.health_stamina, 0)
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
        core.guard("Seikret reset", seikret.reset, p)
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
    if sample then
        sample()
    end

    if not core.cfg.enabled then
        remove()
        return
    end

    core.guard("health and stamina", hud.health_stamina, core.cfg.health_stamina_display)
    core.guard("update", update)
end)

re.on_pre_application_entry("LateUpdateBehavior", function()
    local p = core.cfg.enabled and core.player
    local weapon = p and weapon_of(p)

    if weapon then
        decide()
        core.guard("weapon update", kit.updated) -- where the weapon's update did not run
    end

    core.guard("hints", hints.update)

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
    performance_menu()
    number("Boost Bracer level", "bracer_level", 1, #boost.rules.levels)
    choice("Boost Gauge", "hud_size", "Small", "Default", "Large", "Hidden")
    choice("Floating Text", "floating_text_size", "Small", "Default", "Large", "Hidden")
    choice("Boost Gauge Display", "hud_display", "Fixed", "Dynamic")
    choice("Health & Stamina Gauge Display", "health_stamina_display", "Type 1", "Type 2")
    choice("Evasion Input Settings for Weapons", "evade_input", "Type 1", "Type 2")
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

    if changed then
        settings.apply_locale_effects()
        core.save_config()
    end

    imgui.tree_pop()
end)

re.on_config_save(core.save_config)

re.on_script_reset(function()
    stop_sample()
    remove()

    if compare_until and os.time() <= compare_until then
        core.cfg.performance_until = compare_until
        core.save_config()
    end
end)
