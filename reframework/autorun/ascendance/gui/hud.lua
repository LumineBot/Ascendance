local core = require("ascendance.core")
local boost = require("ascendance.player.common.boost")
local spec = require("ascendance.data.common").hud
local names = require("ascendance.data.common").pad_page -- texts of the controller page's rows

local hud = { object = nil, gui = nil, holder = nil, failed = false, ready = false }

local API = core.api {
    create = { "via.GameObject", "create(System.String)" },
    destroy = { "via.GameObject", "destroy(via.GameObject)" },
    add = { "via.GameObject", "createComponent(System.Type)" },
    valid = { "via.GameObject", "get_Valid()" },
    draw = { "via.GameObject", "set_DrawSelf(System.Boolean)" },
    set_asset = { "via.gui.GUI", "set_Asset(via.gui.GUIResourceHolder)" },
    set_output = { "via.gui.GUI", "set_RenderOutputID(System.UInt32)" },
    set_clear = { "via.gui.GUI", "set_RenderTargetClear(System.Boolean)" },
    is_ready = { "via.gui.GUI", "get_Ready()" },
    view = { "via.gui.GUI", "get_View()" },
    is_valid = { "via.gui.ParameterVariable", "IsValid()" },
    find = { "via.gui.GUI", "findParameterVariable(System.String)" },
    get_float = { "via.gui.ParameterVariable", "get_ValueFloat()" },
    set_float = { "via.gui.ParameterVariable", "set_ValueFloat(System.Single)" },
    set_uint = { "via.gui.ParameterVariable", "set_ValueUnsignedInt(System.UInt32)" },
    set_state = { "via.gui.ParameterVariable", "set_ValueState(System.String)" },
    get_string = { "via.gui.ParameterVariable", "get_ValueString()" },
    play_state = { "via.gui.Control", "get_PlayState()" },
    play_frame = { "via.gui.Control", "set_PlayFrame(System.Single)" },
    frame = { "via.gui.Control", "get_PlayFrame()" },
    finish = { "via.gui.Control", "get_StateFinishFrame()" },
    common_state = { "via.gui.Control", "setCommonState(via.gui.CommonState)" },
    sound = { "app.HunterCharacter", "callSoundTrigger(System.UInt32)" },
    hud_on = { "app.cGUIHudDisplayControl", "get__VisibleHud()" },
    restricted = { "app.HunterCharacter", "checkMovementRetrictionAction()" },
    riding = { "app.HunterCharacter", "get_IsPorterRiding()" },
    stand_state = { "app.CharacterBase", "get_StandState()" },
    open_gui = { "ace.GUIManagerBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "isOpenGUI(app.GUIID.ID)" },
    get_gui = { "ace.GUIManagerBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "getGUI(app.GUIID.ID)" },
    valid_screen = { "via.Component", "get_Valid()" },
    action_guide = { "app.GUIManager", "get_ActionGuide()" },
    log_row = { "app.cGUIActionGuideController", "getActiomGuideLogViewParam(app.ACTION_GUIDE_PL_PARAM)" },
    slider_open = { "app.cGUIActionGuideController", "get_IsOpenItemSlider()" },
    slider_all_open = { "app.cGUIActionGuideController", "get_IsAllOpenItemSlider()" },
    gauge_size = { "app.GaugeOpenManager", "updateIsOpenGauge(app.HunterCharacter)" },
    set_scale = { "via.gui.TransformObject", "set_Scale(via.vec3)" },
    setting = { "app.VariousDataManager", "get_Setting()" },
    gui_data = { "app.user_data.VariousDataManagerSetting", "get_GUIVariousData()" },
    size_table = { "app.user_data.GUIVariousData", "get_HudSizeTable()" },
}

local FADE_IN = core.enum("via.gui.CommonState", "FadeIn")
local FADE_OUT = core.enum("via.gui.CommonState", "FadeOut")
local CLOSE_DELAY = core.enum("app.GaugeOpenManager", "GAUGE_CLOSE_DELAY")
local SHORTCUTS = core.enum("app.GUIID.ID", "UI020600") -- the radial shortcut menu
local WALL = core.enum("app.CharacterDef.STAND_STATE", "WALL")
local HIDDEN = core.enum("app.GUIHudDef.DISPLAY", "HIDDEN")
local ELEMENTS = 0x20 -- first element of a managed array

-- The beta raises BOOST_INPUT_KEY_UI_DISABLE in these, a flag the base game lacks.
local SLINGER_PULL = {
    ["app.PlayerCommonAction.cCatchSlingerGimmickPull"] = true,
    ["app.PlayerCommonAction.cCatchSlingerGimmickPullEnd"] = true,
}

-- The radial menu and expanded item bar also hide the gauge (beta 0x1025c40).
local control

local function hud_on()
    local manager = sdk.get_managed_singleton("app.GUIManager")
    local guide = manager and API.action_guide and manager:call(API.action_guide)

    if (manager and API.open_gui and SHORTCUTS and manager:call(API.open_gui, SHORTCUTS) == true)
        or (guide and API.slider_open and API.slider_all_open and guide:call(API.slider_all_open) == true
            and guide:call(API.slider_open) == true) then
        return false
    end

    return hud.visible()
end

function hud.visible()
    if not API.hud_on then
        return true
    end

    if control == nil then
        local made = sdk.create_instance("app.cGUIHudDisplayControl")
        control = made and made:add_ref() or false
    end

    return not control or control:call(API.hud_on) ~= false
end

local function item_bar() -- whether it is open
    local manager = sdk.get_managed_singleton("app.GUIManager")
    local guide = manager and API.action_guide and manager:call(API.action_guide)
    return guide ~= nil and API.slider_open ~= nil and guide:call(API.slider_open) == true
end

local ROW = sdk.find_type_definition("app.ACTION_GUIDE_PL_PARAM")
    and sdk.find_type_definition("app.ACTION_GUIDE_VIEW_PARAM")

-- The guide's current row: a program call before the action's own row (updateGaugeInfo, beta 0x16722b).
local function guide_param()
    local manager = ROW and sdk.get_managed_singleton("app.GUIManager")
    local guide = manager and API.action_guide and manager:call(API.action_guide)
    local param = guide and guide:get_field("_CurrentProgramCallActionGuideParam")

    if not param or param:get_field("ActionGuideID") == -1 then
        param = guide and guide:get_field("_CurrentActionGuideParam")
    end

    local id = param and param:get_field("ActionGuideID")
    if type(id) ~= "number" or id == -1 then
        return nil
    end

    return param, guide, id
end

-- The row as the gauge compares it: the weapon type + 1 when drawn, 0 sheathed.
local function guide_row()
    local param, _, id = guide_param()
    if not param then
        return nil
    end

    local weapon = param:get_field("WeaponType")
    local weapon_on = param:get_field("IsWeaponOnAction") == true and type(weapon) == "number" and weapon < 14
    return (weapon_on and weapon + 1 or 0) .. ":" .. id
end

-- The two key guides under the gauge. The icons are set directly: UVSequenceNo is the device's icon set,
-- UVPatternNo the key.
local GUIDE = core.api {
    child = { "via.gui.Control", "getObject(System.String)" },
    visible = { "via.gui.PlayObject", "set_Visible(System.Boolean)" },
    hidden = { "via.gui.PlayObject", "set_ForceInvisible(System.Boolean)" },
    sequence = { "via.gui.Texture", "set_UVSequenceNo(System.UInt32)" },
    pattern = { "via.gui.Texture", "set_UVPatternNo(System.UInt32)" },
    message = { "via.gui.Text", "set_Message(System.String)" },
    device = { "app.GUIManager", "get_LastInputDeviceIgnoreMouseMove()" },
    device_icons = { "app.GUIManager", "convertFuncToIconUVSequence(ace.GUIDef.INPUT_DEVICE)" },
    icon = { "app.GUIManager", "convertFuncToIconUVPattern(ace.GUIDef.INPUT_DEVICE, ace.GUIDef.IconSetting)" },
    setting = { "app.GUIManager", "createIconSettingFromPlayerFunc(app.PlayerKey.PAD, app.PlayerKey.MKB)" },
}

local PAD = core.enum("ace.GUIDef.INPUT_DEVICE", "PAD")
local KEYBOARD = core.enum("ace.GUIDef.INPUT_DEVICE", "KEYBOARD")
local MOUSE = core.enum("ace.GUIDef.INPUT_DEVICE", "MOUSE")
local NO_KEY = core.enum("app.PlayerKey.MKB", "INVALID")
local NO_BUTTON = core.enum("app.PlayerKey.PAD", "INVALID")
local PAT00 = "RootWindow/PNL_All/PNL_Scale/PNL_Pat00/"
local GUIDE_ROOT = PAT00 .. "PNL_Guide/"

local GUIDES = {
    { -- Boost on
        base = "PNL_Guide00/PNL_Guide00_LChange/",
        buttons = "PNL_GuideButtons00/",
        text = "PNL_Text00/txt_Text00",
        slots = "PNL_ref_Key_S00 PNL_ref_Key_S01",
        plus = "PNL_ref_Key_S_add",
    },
    { -- Boost Action: three pad buttons, or a single key
        base = "PNL_Guide01/PNL_Guide01_LChange/",
        buttons = "PNL_GuideButtons02/",
        text = "PNL_Text01/txt_Text01",
        slots = "PNL_ref_Key_S00 PNL_ref_Key_S01 PNL_ref_Key_S02",
        plus = "PNL_ref_Key_S_add PNL_ref_Key_S_add1",
    },
}

-- via.hid.GamePadButton bits of the Boost on chord, with their app.GUIIconPad.ICON
local PAD_ICONS = {
    { 4096, core.enum("app.GUIIconPad.ICON", "L3") }, { 8192, core.enum("app.GUIIconPad.ICON", "R3") },
    { 256, core.enum("app.GUIIconPad.ICON", "L1") }, { 1024, core.enum("app.GUIIconPad.ICON", "R1") },
    { 512, core.enum("app.GUIIconPad.ICON", "L2") }, { 2048, core.enum("app.GUIIconPad.ICON", "R2") },
    { 16, core.enum("app.GUIIconPad.ICON", "R_UP") }, { 32, core.enum("app.GUIIconPad.ICON", "R_DOWN") },
    { 64, core.enum("app.GUIIconPad.ICON", "R_LEFT") }, { 128, core.enum("app.GUIIconPad.ICON", "R_RIGHT") },
    { 1, core.enum("app.GUIIconPad.ICON", "AR_UP") }, { 2, core.enum("app.GUIIconPad.ICON", "AR_DOWN") },
    { 4, core.enum("app.GUIIconPad.ICON", "AR_LEFT") }, { 8, core.enum("app.GUIIconPad.ICON", "AR_RIGHT") },
}

local ACTION_KEYS = { core.enum("app.PlayerKey.PAD", "ATTACK_SP_B"), core.enum("app.PlayerKey.PAD", "ATTACK_00"),
    core.enum("app.PlayerKey.PAD", "ATTACK_01") }
local guides

local find = core.find_control

local function reveal(object, on)
    object:call(GUIDE.visible, on)
    object:call(GUIDE.hidden, not on)
end

local function panels(base, g, names)
    local list = {}

    for name in names:gmatch("%S+") do
        local panel = find(base, g.buttons .. name)
        if not panel then
            return nil
        end

        list[#list + 1] = panel
    end

    return list
end

local function resolve()
    local view = hud.gui:call(API.view)
    local out = {}

    for i, g in ipairs(GUIDES) do
        local base = find(view, GUIDE_ROOT .. g.base)
        local text = base and find(base, g.text)
        local slots = panels(base, g, g.slots)
        local plus = slots and panels(base, g, g.plus)
        if not plus then
            return nil
        end

        out[i] = { slots = slots, plus = plus, text = text }
    end

    return out
end

-- patterns[n] is the icon of panel n. The panel between two keys has a plus, an "or" and an arrow: only the plus is used.
local function draw_keys(slots, plus, patterns, icons, held)
    for n, panel in ipairs(slots) do
        local pattern = patterns[n]
        local on = pattern ~= nil and pattern >= 0
        reveal(panel, on)
        local texture = on and find(panel, "PNL_Icon00/tex_key00")
        if texture then
            texture:call(GUIDE.sequence, icons)
            texture:call(GUIDE.pattern, pattern)
        end

        -- The held-key mark (type texture, pattern 4). In the beta only the Boost Action key of some weapons has it, the
        -- pad buttons do not.
        local mark = find(panel, "PNL_Icon00/tex_on00")
        if mark then
            local marked = on and held and n == 1
            reveal(mark, marked)

            if marked then
                mark:call(GUIDE.pattern, 4)
            end
        end

        if n > 1 and plus[n - 1] then
            reveal(plus[n - 1], on)

            for name, show in pairs({ tex_plus = true, txt_or = false, tex_twoway = false }) do
                local part = on and find(plus[n - 1], "PNL_Icon00/" .. name)
                if part then
                    reveal(part, show)
                end
            end
        end
    end
end

local function pad_icons(mask)
    local icons = {}

    for _, pair in ipairs(PAD_ICONS) do
        if mask & pair[1] ~= 0 then
            icons[#icons + 1] = pair[2]
        end
    end

    return icons
end

local function action_icons(manager)
    if not core.default_action_pad() then
        return pad_icons(core.cfg.pad_boost_action)
    end

    local icons = {}

    for n, func in ipairs(ACTION_KEYS) do
        icons[n] = manager:call(GUIDE.icon, PAD, manager:call(GUIDE.setting, func, NO_KEY))
    end

    return icons
end

local function draw_guides(weapon, refresh)
    local manager = sdk.get_managed_singleton("app.GUIManager")
    if not manager then
        return
    end

    -- a mouse click counts as keyboard, anything else as pad, including INVALID before the first input
    local device = manager:call(GUIDE.device)
    device = (device == KEYBOARD or device == MOUSE) and KEYBOARD or PAD
    local icons = manager:call(GUIDE.device_icons, device)
    local keys

    if device == PAD then
        keys = { pad_icons(core.cfg.pad_boost_toggle), action_icons(manager) }
    else
        -- the beta's Boost on keys here (MKB BOOST_ONOFF_L and R) have no binding, so it shows none
        local action = manager:call(GUIDE.setting, NO_BUTTON, core.KEY_ROW.action)
        keys = { {}, { manager:call(GUIDE.icon, device, action) } }
    end

    for i, row in ipairs(guides) do
        local patterns = keys[i]
        local held = device ~= PAD and i == 2 and spec.hold_key[weapon] == true
        local changed = refresh or not row.patterns or row.icons ~= icons or row.held ~= held

        for n = 1, #row.slots do
            changed = changed or row.patterns[n] ~= patterns[n]
        end

        if changed then
            draw_keys(row.slots, row.plus, patterns, icons, held)

            if row.text and GUIDE.message then
                row.text:call(GUIDE.message, "")
            end

            row.patterns, row.icons, row.held = patterns, icons, held
        end
    end
end

local params, sent, panel_cache
local gauge, timer -- displayed values, they move toward the real ones
local mode, stock, opener, smooth
local sized -- the size option last applied
local seen -- the guide row the gauge compared last

-- A new gauge fills from empty (weaponGUIHudAwake, beta 0x18cb390).
local function reset()
    params, sent, panel_cache = {}, {}, {}
    gauge = { value = 0, from = 0, target = 0, time = 0 }
    timer = { value = 0, from = 0, target = 0, time = 0 }
    mode, stock, opener, smooth = nil, nil, nil, 0.1
    hud.window, hud.state, hud.drawn, sized = nil, "WAIT", true, nil
    seen = nil
end

reset()

function hud.destroy()
    local object = hud.object
    hud.object, hud.gui, hud.ready, hud.waited = nil, nil, false, nil
    guides = nil
    reset()

    if object and API.destroy then
        pcall(function() object:call(API.destroy, object) end)
    end
end

function hud.create_screen(screen, asset, name)
    local holder = core.resource("via.gui.GUIResource", asset)
    if not holder then
        return false
    end

    local create = sdk.find_type_definition("via.GameObject"):get_method(API.create)
    local object = create:call(nil, name)
    if not object then
        return false
    end

    screen.object = object:add_ref()
    local gui = object:call(API.add, sdk.typeof("via.gui.GUI"))
    gui:call(API.set_output, 1) -- same settings as the beta's GUI025000 prefab and the base game's HUD prefabs
    gui:call(API.set_clear, true)
    gui:call(API.set_asset, holder)
    screen.gui, screen.holder, screen.retry = gui, holder, 0
    return true
end

-- The engine only builds the view if the resource was ready during set_Asset.
function hud.view_ready(screen, dt)
    if screen.gui:call(API.is_ready) == true then
        return true
    end

    screen.waited = (screen.waited or 0) + dt
    screen.retry = screen.retry + dt
    if screen.retry >= 0.25 and screen.waited <= 20 then
        screen.retry = 0
        screen.gui:call(API.set_asset, screen.holder)
    end

    return false
end

local function variable(name)
    local v = params[name]
    if v == nil then
        v = hud.gui:call(API.find, name) or false
        if v and API.is_valid and v:call(API.is_valid) ~= true then
            v = false
        end

        params[name] = v
    end

    return v
end

local function set(kind, name, value, always)
    if not always and sent[name] == value then
        return
    end

    local v = variable(name)
    if v then
        v:call(API[kind], value)
        sent[name] = value
    end
end

-- Panels of the gauge's one-shot states. A panel has to go back to frame 0 before its state is set, otherwise the
-- same state does not play twice. The consume panel's path is a parameter of the asset.
local PANEL = {
    State_DECIDE_INV = "PNL_ParamSetters/PNL_DECIDE_INV",
    State_GaugeHeal = PAT00 .. "PNL_GaugeAll/PNL_GaugeMain/PNL_GaugeParts00/PNL_GaugeMain00/PNL_BoostHeal",
    State_TimerHeal = PAT00 .. "PNL_Symbol/PNL_TimerHeal",
}

local function panel(name)
    local found = panel_cache[name]
    if found == nil then
        local path = PANEL[name]
        if not path then
            local v = variable("Path_" .. name)
            path = v and API.get_string and v:call(API.get_string)
        end

        local view = GUIDE.child and API.view and hud.gui:call(API.view)
        found = view and type(path) == "string" and (find(view, path) or find(view, "RootWindow/" .. path)) or false
        panel_cache[name] = found
    end

    return found
end

-- `idle`: skip while the panel is still playing, so the gain flash does not restart halfway
local function flash(name, value, idle)
    local target = panel(name)
    if target and API.play_frame then
        if idle and API.play_state and target:call(API.play_state) ~= "DEFAULT" then
            return
        end

        target:call(API.play_frame, 0.0)
    end

    set("set_state", name, value, true)
end

-- FOCUS starts only from rest and UNFOCUS only from SELECT, where the asset goes when FOCUS is done. A change in
-- between waits (gaugeStateUpdate beta 0xb5d50, updateGaugeInfo 0x166e9b).
local function focus(name, on)
    local target = panel(name)
    local now = target and API.play_state and target:call(API.play_state)
    if now == (on and "DEFAULT" or "SELECT") then
        set("set_state", name, on and "FOCUS" or "UNFOCUS", true)
    end
end

local function ramp(r, target, dt)
    if target ~= r.target then
        r.from, r.target, r.time = r.value, target, 0
    end

    local before = r.value
    r.time = r.time + dt
    r.value = r.from + (r.target - r.from) * math.min(r.time / smooth, 1)
    return r.value ~= before
end

local function sound(p, name)
    local id = spec.sounds[name]
    if id and API.sound then
        p.hunter:call(API.sound, id)
    end
end

-- A fade is over once the root window's state has played to its finish frame, where the engine calls the window's
-- StateFinished (beta 0x5363640) and GUIBase's handler sets the trigger (beta 0x1b40b60, base 0x59529c0).
local function faded(window, name)
    return window:call(API.play_state) ~= name or window:call(API.frame) >= window:call(API.finish)
end

-- GUIBase.updateState (beta 0x56db800, base game 0x5951a30) updates through the first closing frame.
-- Wait for the fade-out before reopening.
-- `screen` has the window, whether its object is drawn, and the state: WAIT, OPEN, VISIBLE or CLOSE.
function hud.fade(screen, on)
    local window, state = screen.window, screen.state
    local readable = window and API.common_state and API.play_state and API.frame and API.finish

    if not readable then
        state = on and "VISIBLE" or "WAIT"
    elseif state == "WAIT" and on then
        window:call(API.common_state, FADE_IN)
        state = "OPEN"
    elseif state == "OPEN" and faded(window, "FADE_IN") then
        state = "VISIBLE"
    elseif state == "CLOSE" and faded(window, "FADE_OUT") then
        state = "WAIT"
    end

    if not on and (state == "OPEN" or state == "VISIBLE") then
        window:call(API.common_state, FADE_OUT)
        state = "CLOSE"
    end

    local draw = state ~= "WAIT"
    if draw ~= screen.drawn then
        screen.object:call(API.draw, draw)
        screen.drawn = draw
    end

    local was = screen.state
    screen.state = state

    if not readable then
        return on
    end

    return was == "VISIBLE"
end

local function show(on)
    local was = hud.state
    local updates = hud.fade(hud, on)

    -- onHudVisible forgets the guide row (beta 0xafc9c10), so a Boost Action that still shows flashes again
    if hud.state == "VISIBLE" and was ~= "VISIBLE" then
        seen = nil
    end

    return updates
end

function hud.hide()
    if hud.object and hud.ready then
        core.guard("hud", show, false)
    end
end

-- A Boost that ends while the gauge still opens skips the release sound (updateGaugeInfo, beta 0x1670ce).
local function starting()
    local target = panel("State_GaugeMode")
    return target and API.play_state and target:call(API.play_state) == "TOBOOST"
end

-- The player's HUD size option (cGUIHudDisplayManager.applySetting, beta 0x1073460).
function hud.scale_panel(scaled, size)
    if not API.set_scale or not API.setting or not API.gui_data or not API.size_table then
        return
    end

    local manager = sdk.get_managed_singleton("app.VariousDataManager")
    local setting = scaled and manager and manager:call(API.setting)
    local sizes = setting and setting:call(API.gui_data):call(API.size_table)

    if sizes and size < sizes:get_size() then
        local scale = sizes:read_float(ELEMENTS + 4 * size)
        scaled:call(API.set_scale, Vector3f.new(scale, scale, 1.0))
        return size
    end
end

local function resize()
    local size = core.cfg.hud_size
    if size ~= sized then
        sized = hud.scale_panel(find(hud.gui:call(API.view), "RootWindow/PNL_All/PNL_Scale"), size)
    end
end

-- A Boost Action's row: marked in the Boost id list (isBoostConsumeAction, beta 0xafca210), and the row that led to it
-- has the Boost Action keys (updateGaugeInfo, beta 0x1678f3).
local function boost_action(row)
    local param, guide = guide_param()
    local view = spec.boost_rows[row] == true and param and API.log_row and guide:call(API.log_row, param)
    local keys = view and view:get_field("PadKeys")

    if not keys or keys:get_size() < #ACTION_KEYS then
        return false
    end

    for i, key in ipairs(ACTION_KEYS) do
        if keys:read_dword(ELEMENTS + 4 * (i - 1)) ~= key then
            return false
        end
    end

    return true
end

-- No Boost Action prompt while riding, on a wall, or during a slinger pull (isBoostActionAvailable, beta 0x167f30).
local function stuck(p)
    local current = core.API.action_object and p.hunter:call(core.API.base_controller):call(core.API.action_object)
    return (API.restricted and p.hunter:call(API.restricted) == true)
        or (API.riding and p.hunter:call(API.riding) == true)
        or (API.stand_state and WALL and p.hunter:call(API.stand_state) == WALL)
        or (current ~= nil and SLINGER_PULL[current:get_type_definition():get_full_name()] == true)
end

local function update(dt, p, row)
    local need, max = boost.need(), boost.max()
    set("set_float", "Gauge_Max", max)
    set("set_float", "Gauge_Threshold", need)
    local moved = ramp(gauge, boost.gauge, dt)
    set("set_float", "Gauge_Current", gauge.value)
    local left = 0

    if boost.active and boost.enabled and boost.limit > 0 then
        left = math.max(0, math.min(1 - boost.timer / boost.limit, 1)) * 100
    end

    ramp(timer, left, dt)
    set("set_float", "Gauge_Timer", timer.value)
    set("set_uint", "Num_AddTimer", 0) -- extra timers come from a skill only the beta has

    local current = gauge.value

    if boost.active then
        if mode ~= "BOOST" then
            mode = "BOOST"
            set("set_state", "State_GaugeMode", "TOBOOST", true)
        end
    elseif mode == "BOOST" and not starting() then
        mode = "CHARGE"
        sound(p, current < need and "BOOST_RELEASE_NO_GAUGE" or "BOOST_RELEASE")
        set("set_state", "State_GaugeMode", "TOCHARGE", true)
    elseif current < need then
        if mode ~= "CHARGE" then
            mode = "CHARGE"
            set("set_state", "State_GaugeMode", "TOCHARGE", true)
        end
    elseif mode == "ACTIVE" then
        if moved and stock and math.floor(current / need) ~= stock then
            sound(p, "ENERGY_CHARGE")
        end
    else
        mode = "ACTIVE"
        sound(p, "ENERGY_CHARGE_FIRST")
        set("set_state", "State_GaugeMode", "TOACTIVE", true)
    end

    stock = math.floor(current / need)

    -- CONSUME when the guide moves to the Boost Action's row (updateGaugeInfo, beta 0x16789c)
    if row and row ~= seen then
        seen = row

        if boost_action(row) then
            flash("State_Consume", "CONSUME")
        end
    end

    -- Full size in combat and while boosting. The game's own class adds the open item bar, an egg and the time after
    -- half combat, and leaves them out once the quest is over.
    if API.gauge_size then
        opener = opener or sdk.create_instance("app.GaugeOpenManager"):add_ref()
        opener:call(API.gauge_size, p.hunter)

        if not p.combat and p.half_combat then
            opener:set_field("_GaugeOpenTimer", CLOSE_DELAY)
        end

        focus("State_All", core.cfg.hud_display == 0 or boost.active or p.combat
            or opener:get_field("_IsOpenGaugeEx") == true)
        focus("State_L1ON", opener:get_field("_IsOpenGauge") == true)
    end

    local bar = item_bar()

    if guides then
        local mode_state, action_state = sent.State_Guide00, sent.State_Guide01
        local usable = boost.gauge >= need and not boost.active and not p.camp
        local action = not p.camp and not bar and boost.available("ACTION") and not stuck(p)
        set("set_state", "State_Guide00", usable and "FADE_IN" or "FADE_OUT")

        if not action then
            set("set_state", "State_Guide01", "FADE_OUT")
        elseif action_state ~= "FADE_IN" and action_state ~= "FADE_IN2" then
            -- FADE_IN2 right after the item bar closed
            set("set_state", "State_Guide01", hud.bar and "FADE_IN2" or "FADE_IN")
        end

        if usable or action then
            local refresh = mode_state ~= sent.State_Guide00 or action_state ~= sent.State_Guide01
            core.guard("gauge guides", draw_guides, p.weapon, refresh)
        end
    end

    hud.bar = bar
end

-- Gains and refusals reach the beta's gauge open or closed, the refusal with its sound (GUIManagerBase.updateOnceAction,
-- beta 0x452a80).
local function requests(p)
    for _, event in ipairs(boost.events) do
        local kind = hud.ready and event.kind

        if event.kind == "invalid" then
            sound(p, "INVALID_BOOST")
        end

        if kind == "gain" then
            if event.gauge > 0 then
                flash("State_GaugeHeal", "HEAL", true)
            end

            if event.timer > 0 then
                flash("State_TimerHeal", "HEAL", true)
            end
        elseif kind == "invalid" then
            flash("State_DECIDE_INV", "DECIDE")
        end
    end
end

-- HEALTH_STAMINA_GAUGE_ANIM.apply (beta 0x6db5ce0) and each screen's resetCurrentFloatState.
local GAUGES = {
    {
        id = core.enum("app.GUIID.ID", "UI020003"),
        awake = { "app.GUI020003", "guiHudAwake()" },
        values = {
            "Gauge_Amount", "Gauge_Bomb", "Gauge_DamageLength", "Gauge_HealGainLength", "Gauge_HealGainPoint",
            "Gauge_Max", "Gauge_MaxGainPoint", "Gauge_MaxLimit", "Gauge_Ratio", "Gauge_RedGainLength",
            "Gauge_RedGainPoint", "gauge_SkillLine00", "gauge_SkillLine01", "gauge_SkillLine02",
        },
    },
    {
        id = core.enum("app.GUIID.ID", "UI020011"),
        awake = { "app.GUI020011", "guiHudAwake()" },
        values = {
            "Gauge_Amount20", "Gauge_Ratio20", "Gauge_MAX20", "Gauge_Amount30", "Gauge_Ratio30", "Gauge_MAX30",
            "Gauge_Amount40", "Gauge_Ratio40", "Gauge_MAX40", "Gauge_Amount50", "Gauge_Ratio50", "Gauge_MAX50",
        },
    },
    {
        id = core.enum("app.GUIID.ID", "UI020004"),
        awake = { "app.GUI020004", "guiHudAwake()" },
        values = { "Gauge_Amount", "Gauge_Max", "Gauge_MaxGainPoint", "Gauge_MaxLimit", "Gauge_Ratio" },
    },
}

-- Quest Timer Placement moves the first and last gauge (requestTimerStateChange, beta 0x8e15a10 and 0x9d2d1e0).
local LAYOUTS = {
    { key = "health_stamina_display", panel = "PNL_EXP_ChangeGauge", state = "State_EXPGauge" },
    { key = "quest_timer", panel = "PNL_EXP_PosTimer", state = "State_EXPTimer" },
}

local function change_gauge(screen, entry, layout, on)
    local root = screen and screen:call(API.valid_screen) and screen:get_field("_Root")
    local panel = root and find(root, "PNL_paramSetters/" .. layout.panel)
    if not panel or panel:call(API.play_state) ~= (on and "DEFAULT" or "SELECT") then
        return
    end

    local gui = screen:get_field("_GUI")
    local display = gui and gui:call(API.find, layout.state)
    if not display or not display:call(API.is_valid) then
        return
    end

    display:call(API.set_state, on and "SELECT" or "DEFAULT")

    for _, name in ipairs(entry.values) do
        local param = gui:call(API.find, name)
        if param and param:call(API.is_valid) then
            param:call(API.set_float, param:call(API.get_float))
        end
    end
end

local function screens()
    local manager = sdk.get_managed_singleton("app.GUIManager")
    return manager and manager:get_field("_AllGUI") and manager
end

function hud.screen(id)
    local manager = screens()
    local screen = manager and manager:call(API.get_gui, id)
    return screen and screen:call(API.valid_screen) and screen or nil
end

function hud.gauge_layouts(cfg)
    for _, layout in ipairs(LAYOUTS) do
        local value = cfg[layout.key] or 0
        local manager = layout.value ~= value and screens()

        if manager then
            for _, entry in ipairs(GAUGES) do
                local screen = entry.id and manager:call(API.get_gui, entry.id)
                core.guard("gauge display", change_gauge, screen, entry, layout, value == 1)
            end

            layout.value = value
        end
    end
end

local PAGE = core.api {
    awake = { "app.GUI600201", "guiAwake()" },
    items = { "via.gui.FluentScrollGrid", "get_ItemInstTbl()" },
    state = { "via.gui.Control", "set_PlayState(System.String)" },
    text = { "via.gui.message", "get(System.Guid)" },
}

-- The beta's controller page of the menu has two more rows below the picture (GUI600201.setBoostGuideIcons 0xa6c7f10).
local PAGE_ROWS = {
    { state = "TWO_BTN", slots = "PNL_ref_Key_S00 PNL_ref_Key_S01", plus = "PNL_ref_Key_S_add_01" },
    {
        state = "THREE_BTN",
        slots = "PNL_ref_Key_S00 PNL_ref_Key_S01 PNL_ref_Key_S02",
        plus = "PNL_ref_Key_S_add_00 PNL_ref_Key_S_add_01",
    },
}

local function controller_page(page)
    local view = page:get_field("_Root")
    local layout = view and find(view, "PNL_ParamSetters/PNL_Layout")
    local list = view and find(view, "RootWindow/PNL_All/PNL_Group00/PNL_PadLists/FSG_PadList07")
    local items = list and list:call(PAGE.items)
    local manager = sdk.get_managed_singleton("app.GUIManager")
    if not layout or not items or items:get_size() < #PAGE_ROWS or not manager then
        return
    end

    local patterns = { pad_icons(core.cfg.pad_boost_toggle), action_icons(manager) }

    for i, row in ipairs(PAGE_ROWS) do
        local item = items:get_element(i - 1)
        local base, text = find(item, "PNL_BtnGuide"), find(item, "txt_String")
        local g = { buttons = "" }
        local slots, plus = panels(base, g, row.slots), panels(base, g, row.plus)
        local guid = ValueType.new(sdk.find_type_definition("System.Guid"))

        for k = 1, 4 do
            guid:write_dword(4 * (k - 1), names[i][k])
        end

        base:call(PAGE.state, row.state)
        draw_keys(slots, plus, patterns[i], manager:call(GUIDE.device_icons, PAD), false)
        text:call(GUIDE.message, sdk.find_type_definition("via.gui.message"):get_method(PAGE.text):call(nil, guid))
    end

    layout:call(PAGE.state, "BOOST")
end

function hud.install()
    for _, entry in ipairs(GAUGES) do
        local td = sdk.find_type_definition(entry.awake[1])
        local awake = td and td:get_method(entry.awake[2])
        if awake then
            local screen

            sdk.hook(awake, function(args)
                screen = args[2]
            end, function(retval)

                for _, layout in ipairs(core.cfg.enabled and LAYOUTS or {}) do
                    core.guard("gauge display", change_gauge, sdk.to_managed_object(screen), entry, layout,
                        core.cfg[layout.key] == 1)
                end

                return retval
            end)
        end
    end

    local page

    for _, needed in ipairs({ "awake", "items", "state", "text" }) do
        if not PAGE[needed] then
            return
        end
    end

    sdk.hook(sdk.find_type_definition("app.GUI600201"):get_method(PAGE.awake), function(args)
        page = args[2]
    end, function(retval)

        core.guard("controller page", controller_page, sdk.to_managed_object(page))
        return retval
    end)
end

function hud.update(dt, p)
    if hud.failed or core.cfg.hud_size == HIDDEN or not boost.rules then
        hud.hide()
        requests(p)
        boost.events = {}
        return
    end

    if hud.object and hud.object:call(API.valid) ~= true then
        hud.object, hud.gui, hud.ready, hud.waited = nil, nil, false, nil
        reset()
    end

    if not hud.object then
        local ok, built = pcall(hud.create_screen, hud, spec.asset, "AscendanceBoostGauge")
        if not ok or not built then
            hud.failed = true
            core.fail("hud", ok and "gauge not available (the Loose File Loader may be off)" or built)
            return
        end
    end

    if not hud.ready then
        if not hud.view_ready(hud, dt) then
            if hud.waited > 20 then
                core.fail("hud", "gauge view was not built")
            end

            return
        end

        hud.ready = true
        hud.window = GUIDE.child and find(hud.gui:call(API.view), "RootWindow")
        local time = variable("Time_Gauge")
        if time then
            smooth = math.max(time:call(API.get_float), 0.001)
        end

        set("set_float", "Gauge_Current", 0)
        set("set_uint", "Num_AddTimer", 0)
        set("set_state", "State_Guide00", "FADE_OUT")
        set("set_state", "State_Guide01", "FADE_OUT")
        local complete = GUIDE.child and GUIDE.visible and GUIDE.hidden and GUIDE.sequence and GUIDE.pattern
            and GUIDE.device and GUIDE.device_icons and GUIDE.icon and GUIDE.setting
        guides = complete and core.guard("gauge guides", resolve) or nil
    end

    core.guard("gauge size", resize)
    local row = core.guard("gauge guide row", guide_row)

    if show(hud_on()) then
        update(dt, p, row)
    end

    requests(p)
    boost.events = {}
end

return hud
