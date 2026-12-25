local core = { cfg = nil, player = nil }

local CONFIG = "ascendance.json"

local DEFAULTS = {
    enabled = true,
    -- options of the beta's menus, as the number the game stores
    hud_size = 1, -- Boost Gauge: small, default, large, hidden (app.GUIHudDef.DISPLAY)
    hud_display = 1, -- Boost Gauge Display: fixed, dynamic
    health_stamina_display = 0, -- Health & Stamina Gauge Display (HEALTH_EFFECT_HIDE)
    cb_ctrl = 0,
    reload_on_draw = 0,
    aim_mode_switch = 0,
    gunner_gauge_display = 1,
    hb_reload = 0,
    cluster_bomb = 0,
    seikret_auto_glide = 0,
    terrain_auto_glide = 0,
    glide_pad = 0,
    glide_keyboard = 0,
    seikret_weapon_switch = 1,
    floating_text_size = 1,
    weapon_switch_notice = 0,
    reward_cursor = 0,
    radial_speed = 0,
    radial_editor = 0,
    mantle_shortcut = 0,
    target_focus = 0,
    skill_notice = 1,
    locale_effects = false,
    focus_hold = false, -- Focus Camera, type 3
    focus_off = false, -- the base game's own setting was off when type 3 was chosen
    camera_retarget = 0,
    seikret_supply = 0,
    quest_timer = 0,
    skip_scenes = 1,
    evade_input = 0, -- Evasion Input Settings for Weapons: type 1, type 2
    hint_stocks_shown = 0,
    hint_boosted_shown = 0,
    bracer_level = 1, -- the beta reads this from the equipped bracer
    flap_no_cooldown = false,
    pad_boost_toggle = 4096 + 8192, -- L3 + R3, as in the beta
    pad_boost_action = 1024 + 16 + 128, -- R1 + △ + ○
    -- names of ace.ACE_MKB_KEY.INDEX, each with a second key
    key_boost_toggle = "G",
    key_boost_toggle_2 = false,
    key_boost_action = "Z",
    key_boost_action_2 = false,
}

core.defaults = DEFAULTS

function core.load_config()
    local cfg = json.load_file(CONFIG) or {}

    if cfg.hud == false and cfg.hud_size == nil then -- options of older versions, here and below
        cfg.hud_size = 3
    end

    for k, v in pairs(DEFAULTS) do
        if k:find("^key_") and type(cfg[k]) == "number" then
            cfg[k] = cfg[k] >= 0x41 and cfg[k] <= 0x5A and string.char(cfg[k]) or nil
        end

        if cfg[k] == nil then
            cfg[k] = v
        end
    end

    core.cfg = cfg
end

function core.save_config()
    json.dump_file(CONFIG, core.cfg)
end

local reported = {}

function core.fail(where, err)
    local text = where .. ": " .. tostring(err)
    if core.closing or reported[text] then
        return
    end

    reported[text] = true
    log.error("[Ascendance] " .. text)
end

function core.guard(where, fn, ...)
    local ok, result = pcall(fn, ...)
    if not ok then
        core.fail(where, result)
    end

    return ok and result or nil
end

local pre_hooks = {}

-- Run every handler in registration order, even if one skips the original.
function core.shared_pre(owner, method, handler)
    local key = owner .. "." .. method
    local handlers = pre_hooks[key]
    if handlers then
        handlers[#handlers + 1] = handler
        return
    end

    handlers = { handler }

    sdk.hook(sdk.find_type_definition(owner):get_method(method), function(args)
        local result

        for _, run in ipairs(handlers) do
            if core.guard(key, run, args) == sdk.PreHookResult.SKIP_ORIGINAL then
                result = sdk.PreHookResult.SKIP_ORIGINAL
            end
        end

        return result
    end)

    pre_hooks[key] = handlers
end

-- Resolves { type, method signature } pairs. Missing ones are left out, so check for nil.
function core.api(decl)
    local out = {}

    for key, pair in pairs(decl) do
        local td = sdk.find_type_definition(pair[1])
        if td and td:get_method(pair[2]) then
            out[key] = pair[2]
        end
    end

    return out
end

function core.enum(type_name, literal)
    local td = sdk.find_type_definition(type_name)
    local field = td and td:get_field(literal)
    return field and field:get_data(nil)
end

-- REFramework caches wrappers by address, so an array can come with the one of a freed object, without the array
-- methods. release() makes it forget that wrapper and to_managed_object builds a new one.
function core.array(object)
    if not object or object.get_size then
        return object
    end

    local address = object:get_address()
    object:release()
    return sdk.to_managed_object(address)
end

function core.new_array(element, count)
    return core.array(assert(sdk.create_managed_array(element, count), element))
end

local API = core.api {
    master = { "app.PlayerManager", "getMasterPlayer()" },
    info_character = { "app.cPlayerManageInfo", "get_Character()" },
    info_controller = { "app.cPlayerManageInfo", "get_Controller()" },
    entity_holder = { "app.HunterController", "get_ControllerEntityHolder()" },
    holder_master = { "app.cPlayerControllerEntityHolders", "get_Master()" },
    check_normal = { "app.cPlayerCommandController", "checkNormalCommand(System.Int32)" },
    check_keep = { "app.cPlayerCommandController", "checkKeepCommand(System.Int32)" },
    merged_input = { "app.cPlayerCommandController", "get_MergedVirtualInput()" },
    stick_magnitude = { "app.cPlayerGameInputBase", "get_CameraLStickMagnitude()" },
    hunter_context = { "app.HunterCharacter", "get_HunterContext()" },
    action_arg = { "app.cHunterContext", "get_ActionArg()" },
    input_on = { "app.cHunterActionArg", "get_IsEnableInputWorldDir()" },
    is_master = { "app.HunterCharacter", "get_IsMaster()" },
    is_user = { "app.HunterCharacter", "get_IsUserControl()" },
    weapon_type = { "app.HunterCharacter", "get_WeaponType()" },
    handling = { "app.HunterCharacter", "get_WeaponHandling()" },
    elapsed = { "app.cHunterWeaponHandlingBase", "get_ElapsedSecond()" },
    weapon_on = { "app.HunterCharacter", "get_IsWeaponOn()" },
    combat = { "app.HunterCharacter", "get_IsCombat()" },
    skill = { "app.HunterCharacter", "get_HunterSkill()" },
    combat_angry = { "app.cHunterSkill", "isCombatAngryBoss(app.HunterCharacter)" },
    request = { "app.HunterCharacter", "changeActionRequest(app.AppActionDef.LAYER, ace.ACTION_ID, System.Boolean)" },
    base_controller = { "app.CharacterBase", "get_BaseActionController()" },
    sub_controller = { "app.CharacterBase", "get_SubActionController()" },
    motion_component = { "app.CharacterBase", "get_MotionComponent()" },
    current_action = { "ace.cActionController", "get_CurrentActionID()" },
    get_action = { "ace.cActionController", "getAction(ace.ACTION_ID)" },
    vibration = { "app.AppPadVibrationManager",
        "requestVibration(System.Guid, via.GameObject, ace.cJointHash, System.Nullable`1<via.vec3>, System.Boolean)" },
    layer = { "via.motion.Motion", "getLayer(System.UInt32)" },
    bank_count = { "via.motion.Motion", "getDynamicMotionBankCount()" },
    set_bank_count = { "via.motion.Motion", "setDynamicMotionBankCount(System.Int32)" },
    get_bank = { "via.motion.Motion", "getDynamicMotionBank(System.Int32)" },
    set_bank = { "via.motion.Motion", "setDynamicMotionBank(System.Int32, via.motion.DynamicMotionBank)" },
    setup_banks = { "via.motion.Motion", "setupMotionBank()" },
    bank_resource = { "via.motion.DynamicMotionBank", "get_MotionBank()" },
    set_bank_resource = { "via.motion.DynamicMotionBank", "set_MotionBank(via.motion.MotionBankResourceHolder)" },
    layer_bank = { "via.motion.TreeLayer", "get_MotionBankID()" },
    layer_motion = { "via.motion.TreeLayer", "get_MotionID()" },
    layer_frame = { "via.motion.TreeLayer", "get_Frame()" },
    layer_end = { "via.motion.TreeLayer", "get_EndFrame()" },
    change_motion = { "via.motion.TreeLayer", "changeMotion(System.UInt32, System.UInt32, System.Single)" },
    change_motion_blend = { "via.motion.TreeLayer",
        "changeMotion(System.UInt32, System.UInt32, System.Single, System.Single, via.motion.InterpolationMode, via.motion.InterpolationCurve)" },
    combat_boss = { "app.HunterCharacter", "get_IsCombatBoss()" },
    life_area = { "app.HunterCharacter", "get_IsInLifeArea()" },
    in_tent = { "app.HunterCharacter", "get_IsInTent()" },
    continue_flag = { "app.HunterCharacter", "checkHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    pad_buttons = { "via.hid.GamePadDevice", "get_Button()" },
    pad_merged = { "via.hid.GamePad", "get_MergedDevice()" }, -- unused, lets lua_check see poll_input's native call
    action_object = { "ace.cActionController", "get_CurrentAction()" },
    is_attr = { "app.cHunterActionBase", "isAttr(app.HunterDef.ACTION_ATTR)" },
    table_flag = { "app.HunterCharacter", "checkHunterBTableCommandFlag(app.HunterDef.BTABLE_COMMAND_FLAG)" },
    in_cutscene = { "app.CharacterBase", "get_IsBindingCutscene()" },
    health = { "app.HunterCharacter", "get_HunterHealth()" },
    health_manager = { "app.cHunterHealth", "get_HealthMgr()" },
    health_value = { "app.cHealthManager", "get_Health()" },
    event_playing = { "app.AppEventManager", "isEventPlaying(System.Boolean)" },
    dialogue_flag = { "app.DialogueManager", "checkContinueFlag(app.DialogueManager.CONTINUE_FLAG)" },
    character_object = { "app.CharacterBase", "get_GameObject()" },
    object_transform = { "via.GameObject", "get_Transform()" },
    transform_position = { "via.Transform", "get_Position()" },
    gui_child = { "via.gui.Control", "getObject(System.String)" },
    catalog = { "app.PlayerManager", "get_Catalog()" },
    global_param = { "app.cPlayerCatalogHolder", "get_GlobalParam()" },
    stick_min = { "app.user_data.PlayerGlobalParam", "get_LStickThreshold_Min()" },
    key_mask = { "app.GameInputManager", "isActivePlayerButtonMask(app.PlayerDef.MASK_GROUP_BIT)" },
    stage = { "app.MasterFieldManager", "get_CurrentStage()" },
    frame_seconds = { "ace.WorkRate", "getAppElapsedSecond()" },
    key_down = { "via.hid.KeyboardDevice", "isDown(via.hid.KeyboardKey)" },
    mouse_down = { "via.hid.MouseDevice", "isDown(via.hid.MouseButton)" },
    open_gui = { "ace.GUIManagerBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "isOpenGUI(app.GUIID.ID)" },
}

core.API = API

function core.find_control(node, path)
    for name in path:gmatch("[^/]+") do
        node = node and node:call(API.gui_child, name)
    end

    return node
end

-- guid: its 16 bytes as four numbers, the way the build exports a text's id
function core.write_guid(object, field, guid)
    local at = object:get_type_definition():get_field(field):get_offset_from_base()

    for k = 1, 4 do
        object:write_dword(at + 4 * (k - 1), guid[k])
    end
end

local LAYER_BASE = core.enum("app.AppActionDef.LAYER", "BASE")
local LAYER_SUB = core.enum("app.AppActionDef.LAYER", "SUB")
local FLAG = {}

for _, name in ipairs({ "BONFIRE", "IN_TENT", "IN_TEMP_TENT", "FAST_TRAVELING", "UNDER_WATER", "HALF_COMBAT",
    "EX_FIELD", "DRAW_OFF", "DRAW_OFF_DIALOGUE", "ALPHA_ZERO", "DISABLE_CALL_EFFECT", "WP_DRAW_OFF", "WP_ALPHA_ZERO", "PERFECT_STEALTH",
    "COMBAT_ANGRY_BOSS" }) do
    FLAG[name] = core.enum("app.HunterDef.CONTINUE_FLAG", name)
end

local ATTR_MOUNTED = core.enum("app.HunterDef.ACTION_ATTR", "BATTLE_RIDING")
local ATTR_DIE = core.enum("app.HunterDef.ACTION_ATTR", "DIE")
local ATTR_RESPAWN = core.enum("app.HunterDef.ACTION_ATTR", "RESPAWN")
local ATTR_DAMAGE = core.enum("app.HunterDef.ACTION_ATTR", "DAMAGE")
local STORY_HALT = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "STORY_HALT_FORCE_ACTION_END")
local TRAINING_AREA = core.enum("app.FieldDef.STAGE", "ST503")
local TOP_DIALOGUE = core.enum("app.DialogueManager.CONTINUE_FLAG", "TOP_DIALOGUE_PLAYING")

local COMMAND = {} -- app.PlayerCommand.TYPE values, these follow the player's key bindings

for _, name in ipairs({ "DODGE", "ATTACK_00", "ATTACK_00_DELAY", "ATTACK_01", "ATTACK_00_01", "ATTACK_SP", "ATTACK_SP_B",
    "ATTACK_SP_00", "ATTACK_SP_00_01", "ATTACK_SP_01", "ATTACK_SP_02", "AIM_SP_B", "KEEP_AIM_SP_B", "KEEP_ATTACK_00", "KEEP_ATTACK_01",
    "KEEP_ATTACK_SP", "KEEP_ATTACK_SP_B", "KEEP_ATTACK_SP_SP_B", "ATTACK_SP_RELEASE", "WEAPON_SP_ON", "AIM", "WEAPON_OFF", "WEAPON_MOVE_OFF",
    "WEAPON_OFF_DASH", "WEAPON_MOVE_OFF_DASH", "WP_ON_SLINGER_SHOOT", "ATTACK_SP_FRONT", "ATTACK_SP_LSTICK",
    "ATTACK_00_LSTICK", "ATTACK_00_BACK", "ATTACK_01_LSTICK", "ATTACK_01_BACK" }) do
    COMMAND[name] = core.enum("app.PlayerCommand.TYPE", name)
end

local ACTION_ID = sdk.find_type_definition("ace.ACTION_ID")
local GAMEPAD = sdk.find_type_definition("via.hid.GamePad")
local ALL_BUTTON = core.enum("app.PlayerDef.MASK_GROUP_BIT", "ALL_BUTTON")
local ATTACK = core.enum("app.PlayerDef.MASK_GROUP_BIT", "ATTACK")
local MOUSE_STYLE = core.enum("app.InputDef.DEVICE_STYLE", "MOUSE_KEYBOARD")
local MONGOLIAN_STYLE = core.enum("app.InputDef.DEVICE_STYLE", "MONGOLIAN")
local SHORTCUTS = core.enum("app.GUIID.ID", "UI020600") -- the radial shortcut menu
local ids = {}

local function same(a, b)
    return a ~= nil and b ~= nil and a:get_address() == b:get_address()
end

core.same = same

local frame_seconds = API.frame_seconds and sdk.find_type_definition("ace.WorkRate"):get_method(API.frame_seconds)
local last_clock

-- The frame's seconds times the world's speed, the clock of the beta's command rows and gauge (0x61eb9a0).
function core.delta_time()
    local now = os.clock()
    local dt = last_clock and now - last_clock or 0
    last_clock = now

    local game = frame_seconds and frame_seconds:call(nil)
    return type(game) == "number" and game or math.min(dt, 0.1)
end

-- What hides the hunter. With `mute_body` or `mute_weapon` the game plays no effects on the body or the weapon
-- (playBodyEffect 0x45ccd20 and playWpEffect 0x45d4040 in the base game).
local function concealed(p, flag)
    p.hidden = flag("DRAW_OFF") or flag("DRAW_OFF_DIALOGUE") or flag("ALPHA_ZERO")
    p.grill = flag("BONFIRE")
    p.mute_body = p.hidden or flag("DISABLE_CALL_EFFECT")
    p.mute_weapon = p.mute_body or flag("WP_DRAW_OFF") or flag("WP_ALPHA_ZERO")
end

function core.snapshot()
    local pm = sdk.get_managed_singleton("app.PlayerManager")
    local info = pm and pm:call(API.master)
    local hunter = info and info:call(API.info_character)
    if not hunter or not hunter:call(API.is_master) or not hunter:call(API.is_user) then
        core.player = nil
        return nil
    end

    local motion = hunter:call(API.motion_component)
    local layer = motion and motion:call(API.layer, 0)
    local controller = hunter:call(API.base_controller)
    local id = controller and controller:call(API.current_action)
    if not layer or not id then
        core.player = nil
        return nil
    end

    local function flag(name)
        return FLAG[name] ~= nil and hunter:call(API.continue_flag, FLAG[name]) == true
    end

    -- _Operation and _CommandController are read as fields: for a few seconds after loading a save _Operation is
    -- still empty, and its getter faults instead of returning nil.
    local commands, entity
    local hunter_controller = API.info_controller and info:call(API.info_controller)
    local holder = hunter_controller and API.entity_holder and hunter_controller:call(API.entity_holder)
    if holder and API.holder_master and holder:get_type_definition():is_a("app.cPlayerControllerEntityHolders") then
        entity = holder:call(API.holder_master)
        local operation = entity and entity:get_type_definition():is_a("app.cPlayerInputControllerEntity")
            and entity:get_field("_Operation")
        if operation and operation:get_type_definition():is_a("app.cHunterOperation") then
            commands = operation:get_field("_CommandController")
        end
    end

    local action = API.action_object and controller:call(API.action_object)
    local hunter_action = action and action:get_type_definition():is_a("app.cHunterActionBase")

    local function attr(value)
        return hunter_action and API.is_attr ~= nil and value ~= nil and action:call(API.is_attr, value) == true
    end

    local health = API.health and hunter:call(API.health)
    local health_manager = health and API.health_manager and health:call(API.health_manager)
    local health_left = health_manager and API.health_value and health_manager:call(API.health_value)
    local fainted = attr(ATTR_DIE) or attr(ATTR_RESPAWN) or (type(health_left) == "number" and health_left <= 0)

    local events = sdk.get_managed_singleton("app.AppEventManager")
    local event = events and API.event_playing and events:call(API.event_playing, true) == true
    local story_halt = API.table_flag and STORY_HALT and hunter:call(API.table_flag, STORY_HALT) == true
    local dialogues = sdk.get_managed_singleton("app.DialogueManager")
    local dialogue = dialogues and API.dialogue_flag and TOP_DIALOGUE
        and dialogues:call(API.dialogue_flag, TOP_DIALOGUE) == true

    -- cooking scene of the Portable BBQ Grill ("bonfire" in the game's code)
    local cooking = action and API.in_cutscene and hunter:call(API.in_cutscene) == true and not flag("BONFIRE")
        and action:get_type_definition():is_a("app.PlayerCommonAction.cBonfireCooking")

    local fields = sdk.get_managed_singleton("app.MasterFieldManager")
    local camp = hunter:call(API.life_area) == true
    local travel = flag("FAST_TRAVELING")
    local tent = flag("IN_TENT") or flag("IN_TEMP_TENT") or hunter:call(API.in_tent) == true
    local handling = hunter:call(API.handling)
    local skill = API.skill and hunter:call(API.skill)

    local p = {
        hunter = hunter,
        commands = commands,
        entity = entity,
        camp = camp,
        training = fields ~= nil and API.stage ~= nil and TRAINING_AREA ~= nil
            and fields:call(API.stage) == TRAINING_AREA,
        rest = fainted or camp or travel or tent or flag("BONFIRE") or attr(ATTR_MOUNTED) or story_halt or event
            or dialogue,
        halt = fainted or camp or travel or tent or flag("UNDER_WATER") or flag("EX_FIELD") or cooking,
        event = event,
        health_left = health_left,
        -- the first action of any hit reaction, see changeActionRequestWithDamageCheck (base game 0x8731430)
        hurt = attr(ATTR_DAMAGE),
        motion = motion,
        layer = layer,
        weapon = hunter:call(API.weapon_type),
        handling = handling,
        -- the hunter's own time this frame (cHunterStatus.update, beta 0x30f994)
        seconds = handling and API.elapsed and handling:call(API.elapsed) or nil,
        drawn = hunter:call(API.weapon_on),
        combat = hunter:call(API.combat),
        stealth = flag("PERFECT_STEALTH"),
        half_combat = flag("HALF_COMBAT"),
        -- an enraged monster this hunter fights, as in get_IsChallenger (beta 0x2fc0d0)
        angry = skill ~= nil and API.combat_angry ~= nil and skill:call(API.combat_angry, hunter) == true,
        angry_boss = flag("COMBAT_ANGRY_BOSS"),
        boss = hunter:call(API.combat_boss),
        category = sdk.get_native_field(id, ACTION_ID, "_Category"),
        index = sdk.get_native_field(id, ACTION_ID, "_Index"),
        bank = layer:call(API.layer_bank),
        motion_id = layer:call(API.layer_motion),
        frame = layer:call(API.layer_frame),
        paused = pm:get_field("_IsCurrentFramePause") == true,
    }

    concealed(p, flag)
    core.player = p
    return p
end

-- The hunter's action and motion as they are now, written to `to` (default: a copy of p).
function core.look(p, to)
    if not to then
        to = {}

        for key, value in pairs(p) do
            to[key] = value
        end
    end

    local id = p.hunter:call(API.base_controller):call(API.current_action)
    if id then
        to.category = sdk.get_native_field(id, ACTION_ID, "_Category")
        to.index = sdk.get_native_field(id, ACTION_ID, "_Index")
    end

    to.bank = p.layer:call(API.layer_bank)
    to.motion_id = p.layer:call(API.layer_motion)
    to.frame = p.layer:call(API.layer_frame)
    return to
end

function core.refresh(p)
    core.look(p, p)

    local function flag(name)
        return FLAG[name] ~= nil and p.hunter:call(API.continue_flag, FLAG[name]) == true
    end

    concealed(p, flag)
end

-- Quaternions are { x, y, z, w }. product(a, b) applies b first.
function core.turned(q, v)
    local tx, ty, tz = 2 * (q.y * v.z - q.z * v.y), 2 * (q.z * v.x - q.x * v.z), 2 * (q.x * v.y - q.y * v.x)
    return Vector3f.new(v.x + q.w * tx + q.y * tz - q.z * ty, v.y + q.w * ty + q.z * tx - q.x * tz,
        v.z + q.w * tz + q.x * ty - q.y * tx)
end

function core.product(a, b)
    return { x = a.w * b.x + a.x * b.w + a.y * b.z - a.z * b.y, y = a.w * b.y - a.x * b.z + a.y * b.w + a.z * b.x,
        z = a.w * b.z + a.x * b.y - a.y * b.x + a.z * b.w, w = a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z }
end

function core.position(target)
    local object = target:get_type_definition():is_a("via.GameObject") and target or target:call(API.character_object)
    return object:call(API.object_transform):call(API.transform_position)
end

-- core.command is true on the frame a game command is triggered, core.keep while it is held.
function core.command(p, name)
    return p.commands ~= nil and COMMAND[name] ~= nil and p.commands:call(API.check_normal, COMMAND[name]) == true
end

function core.keep(p, name)
    return p.commands ~= nil and COMMAND[name] ~= nil and p.commands:call(API.check_keep, COMMAND[name]) == true
end

local stick_min -- PlayerGlobalParam._LStickThreshold_Min, the limit of the game's own stick test (base game 0x7c20e09)

local function stick_limit()
    if not stick_min then
        local players = sdk.get_managed_singleton("app.PlayerManager")
        local catalog = players and API.catalog and players:call(API.catalog)
        local global = catalog and API.global_param and catalog:call(API.global_param)
        stick_min = global and API.stick_min and global:call(API.stick_min)
    end

    return stick_min or 1
end

-- True while there is movement input. The stick value alone misses the keyboard, so this also checks
-- cHunterActionArg.IsEnableInputWorldDir, like the game's own actions.
function core.stick(p)
    local context = API.hunter_context and p.hunter:call(API.hunter_context)
    local arg = context and API.action_arg and context:call(API.action_arg)
    if arg and API.input_on and arg:call(API.input_on) == true then
        return true
    end

    if not p.commands or not API.merged_input or not API.stick_magnitude then
        return false
    end

    local input = p.commands:call(API.merged_input)
    return input ~= nil and input:call(API.stick_magnitude) > stick_limit()
end

-- Category and index of the current base action, or of the sub action with `sub`. The snapshot is taken before the
-- game's update, so later in the frame it can be one action behind.
function core.live_action(hunter, sub)
    local controller = hunter:call(sub and API.sub_controller or API.base_controller)
    local id = controller and controller:call(API.current_action)
    if not id then
        return nil
    end

    return sdk.get_native_field(id, ACTION_ID, "_Category"), sdk.get_native_field(id, ACTION_ID, "_Index")
end

function core.optional_action(value)
    if value and value:get_field("_HasValue") then
        local id = value:get_field("_Value")
        return id:get_field("_Category"), id:get_field("_Index")
    end
end

function core.nullable_vec3(value)
    local arg = ValueType.new(sdk.find_type_definition("System.Nullable`1<via.vec3>"))

    if value then
        arg:set_field("_HasValue", true)
        arg:set_field("_Value", value)
    end

    return arg
end

local function action_id(category, index)
    local key = category * 100000 + index
    local id = ids[key]
    if not id then
        id = ValueType.new(ACTION_ID)
        id:set_field("_Category", category)
        id:set_field("_Index", index)
        ids[key] = id
    end

    return id
end

core.action_id = action_id

function core.request_action(hunter, category, index)
    return hunter:call(API.request, LAYER_BASE, action_id(category, index), false) == true
end

-- The hunter's own instance of an action. The game makes each once and reuses it.
function core.action(hunter, category, index)
    local controller = API.get_action and hunter:call(API.base_controller)
    return controller and controller:call(API.get_action, action_id(category, index)) or nil
end

function core.vibrate(guid)
    local manager = sdk.get_managed_singleton("app.AppPadVibrationManager")
    if manager and API.vibration and guid then
        local nowhere = core.nullable_vec3()
        manager:call(API.vibration, guid, nil, nil, nowhere, false)
    end
end

-- Starts the sub action that belongs to a base action again, which ends what runs on the sub layers. With `soft` the
-- game may refuse it, as it does in the first 0.166 s of an action that resets the sub action itself.
function core.reset_sub(hunter, action, soft)
    local root = action:get_field("_RootSubActionId")
    if not root or root:get_field("_HasValue") ~= true or not LAYER_SUB then
        return false
    end

    return hunter:call(API.request, LAYER_SUB, root:get_field("_Value"), not soft) == true
end

-- An action's root sub action as category * 1000 + index, false if it has none, nil if unreadable.
function core.root_sub(action)
    local root = action:get_field("_RootSubActionId")
    if not root then
        return nil
    end

    if root:get_field("_HasValue") ~= true then
        return false
    end

    local id = root:get_field("_Value")
    return id and id:get_field("_Category") * 1000 + id:get_field("_Index") or nil
end

-- Sets it, `key` as core.root_sub gives it. Returns true if it was written.
function core.set_root_sub(action, key)
    local td = sdk.find_type_definition("System.Nullable`1<ace.ACTION_ID>")
    if not td then
        return false
    end

    local root = ValueType.new(td)
    root:set_field("_HasValue", key ~= false)

    if key then
        root:set_field("_Value", action_id(key // 1000, key % 1000))
    end

    return pcall(action.set_field, action, "_RootSubActionId", root) == true
end

-- Asks for an action's root sub action at once, as the start of a base action does. Without one it is {0,0}, the
-- nullable's default (HunterCharacter.doBaseActionEnter, beta 0x85e574).
function core.request_root(hunter, action)
    local key = core.root_sub(action)
    if key == nil or not LAYER_SUB then
        return false
    end

    key = key or 0
    return hunter:call(API.request, LAYER_SUB, action_id(key // 1000, key % 1000), true) == true
end

-- Requests a sub action by its static id, e.g. ("app.WpCommonSubAction.SetID", "AIM_START").
function core.request_sub(hunter, set, name)
    local td = sdk.find_type_definition(set)
    local field = td and td:get_field(name)
    local id = field and field:get_data(nil)
    if not id or not LAYER_SUB then
        return false
    end

    return hunter:call(API.request, LAYER_SUB, id, false) == true
end

-- Resource holder for the engine's setters, cached per path.
local holders = {}

function core.resource(resource_type, path)
    local holder = holders[path]
    if not holder then
        local resource = sdk.create_resource(resource_type, path)
        if not resource then
            return nil
        end

        holder = resource:add_ref():create_holder(resource_type .. "Holder"):add_ref()
        holders[path] = holder
    end

    return holder
end

-- Loading is asynchronous, and the engine's setters do nothing with a resource that is still loading. A GUI, for
-- example, builds its view in set_Asset or never.
local warm_at

function core.preload(list)
    for _, item in ipairs(list) do
        core.guard("preload", core.resource, item[1], item[2])
    end

    warm_at = os.clock() + 2
end

function core.preloaded()
    return warm_at ~= nil
end

function core.warmed()
    return warm_at ~= nil and os.clock() >= warm_at
end

-- True if the motion sequence filters in `filters` let a track play. Its `when` and `unless` name one filter, or a list
-- of which any one is enough.
function core.met(track, filters)
    local function any(names)
        if type(names) ~= "table" then
            return filters[names] == true
        end

        for _, name in ipairs(names) do
            if filters[name] then
                return true
            end
        end

        return false
    end

    if not filters then
        return track.when == nil
    end

    return (track.when == nil or any(track.when)) and not (track.unless ~= nil and any(track.unless))
end

local bank_slot -- of the mod's bank

-- An event that ends cuts the list back to its length before the event (base game 0x3e2c0e1).
function core.bank_lost(motion)
    return bank_slot ~= nil and motion:call(API.bank_count) <= bank_slot
end

-- Weapon banks reuse ids. The common gestures must survive a weapon change.
function core.attach_bank(motion, resource_path, shared)
    local count = motion:call(API.bank_count)
    local mine

    for slot = 0, count - 1 do
        local bank = motion:call(API.get_bank, slot)
        local holder = bank and bank:call(API.bank_resource)
        local path = holder and holder:call("get_ResourcePath")
        if shared and path and path:lower() == resource_path:lower() then
            return true
        end

        if not shared and path and path:lower():find("^ascendance/player/wp") then
            mine, bank_slot = bank, slot

            if path:lower() == resource_path:lower() then
                return true
            end
        end
    end

    local holder = core.resource("via.motion.MotionBankResource", resource_path)
    if not holder then
        return false
    end

    if mine then
        mine:call(API.set_bank_resource, holder)
        motion:call(API.setup_banks)
        return true
    end

    local bank = sdk.create_instance("via.motion.DynamicMotionBank"):add_ref()
    bank:call(API.set_bank_resource, holder)
    motion:call(API.set_bank_count, count + 1)
    motion:call(API.set_bank, count, bank)
    motion:call(API.setup_banks)

    if not shared then
        bank_slot = count
    end

    return true
end

-- The base game's table of keyboard functions has two rows after its last function (app.PlayerKey.MKB.MAX). The Boost
-- keys go there, for the icons in the guide, the training log and the gauge. The game reads no input from them.
core.KEY_ROW = { action = 87, toggle = 88 }

-- Mouse and keyboard keys as the game's own key settings name them. A key is a place on the board, not its letter.
local key_numbers

function core.mouse_keys()
    if not key_numbers then
        key_numbers = {}

        for _, field in ipairs(sdk.find_type_definition("ace.ACE_MKB_KEY.INDEX"):get_fields()) do
            if field:is_static() then
                key_numbers[field:get_name()] = field:get_data(nil)
            end
        end
    end

    return key_numbers
end

local DEVICES = {
    { type = "via.hid.Keyboard", map = "KEYBOARD_KEY_MAP", down = API.key_down },
    { type = "via.hid.Mouse", map = "MOUSE_KEY_MAP", down = API.mouse_down },
}

-- The game's own tables from a key's number to the code of its device.
local function read_codes(name)
    local map = sdk.find_type_definition("ace.cMouseKeyboardInfo"):get_field(name):get_data(nil)
    local codes = {}

    for i = 0, map and map:get_size() - 1 or -1 do
        local pair = map:get_element(i)
        codes[pair:read_dword(0x14)] = pair:read_dword(0x10)
    end

    return next(codes) and codes or nil
end

local function read_keys(source, now)
    source.codes = source.codes or read_codes(source.map)
    local codes = source.codes
    if not codes then
        return
    end

    local cfg, numbers = core.cfg, core.mouse_keys()
    local toggle, toggle2 = codes[numbers[cfg.key_boost_toggle]], codes[numbers[cfg.key_boost_toggle_2]]
    local action, action2 = codes[numbers[cfg.key_boost_action]], codes[numbers[cfg.key_boost_action_2]]
    if not (toggle or toggle2 or action or action2) then
        return
    end

    source.td = source.td or sdk.find_type_definition(source.type)
    local singleton = sdk.get_native_singleton(source.type)
    local device = singleton and sdk.call_native_func(singleton, source.td, "get_MergedDevice")
    if not device then
        return
    end

    if (toggle and device:call(source.down, toggle) == true) or (toggle2 and device:call(source.down, toggle2) == true) then
        now.boost_toggle = true
    end

    if (action and device:call(source.down, action) == true) or (action2 and device:call(source.down, action2) == true) then
        now.boost_action = true
    end
end

-- The default chord uses the game's attack key delays.
function core.default_action_pad()
    return core.cfg.pad_boost_action == DEFAULTS.pad_boost_action
end

local function pad_down(buttons, mask)
    return mask ~= 0 and buttons & mask == mask
end

local held, pressed, raw, now = {}, {}, {}, {}

function core.poll_input()
    local buttons = 0
    local pad = sdk.get_native_singleton("via.hid.GamePad")
    local device = pad and sdk.call_native_func(pad, GAMEPAD, "get_MergedDevice")
    if device then
        buttons = device:call(API.pad_buttons) or 0
    end

    -- Menus, the chat and events switch groups of the player's keys off. The beta's Boost keys are in the groups of the
    -- attack keys (player_gamekey).
    local inputs = sdk.get_managed_singleton("app.GameInputManager")
    local off = inputs ~= nil and API.key_mask ~= nil
        and (inputs:call(API.key_mask, ALL_BUTTON) == true or inputs:call(API.key_mask, ATTACK) == true)

    -- With mouse and keyboard the beta switches the Boost on keys of both devices off while the radial shortcut menu is
    -- open (updateBoostOnOffInput, beta 0x12979d).
    local gui = sdk.get_managed_singleton("app.GUIManager")
    local style = inputs and inputs:get_field("_DeviceStyle")
    local shortcuts = style ~= nil and (style == MOUSE_STYLE or style == MONGOLIAN_STYLE) and gui ~= nil
        and API.open_gui ~= nil and SHORTCUTS ~= nil and gui:call(API.open_gui, SHORTCUTS) == true

    local cfg = core.cfg
    now.boost_toggle, now.boost_action = false, false

    for _, source in ipairs(DEVICES) do
        core.guard("keys", read_keys, source, now)
    end

    core.toggle_key = now.boost_toggle and not shortcuts
    now.pad_boost_action = not core.default_action_pad() and pad_down(buttons, cfg.pad_boost_action)
    now.boost_toggle = pad_down(buttons, cfg.pad_boost_toggle) or now.boost_toggle

    for name, down in pairs(now) do
        local cut = off or (shortcuts and name == "boost_toggle")
        pressed[name] = down and not raw[name] and not cut
        held[name] = down and not cut
        raw[name] = down
    end

    core.buttons = off and 0 or shortcuts and buttons & ~cfg.pad_boost_toggle or buttons
end

function core.pressed(name)
    return pressed[name] == true
end

function core.held(name)
    return held[name] == true
end

return core
