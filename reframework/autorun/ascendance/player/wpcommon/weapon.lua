local core = require("ascendance.core")
local kit = require("ascendance.kit")
local motions = require("ascendance.motions")
local boost = require("ascendance.player.common.boost")
local bracer = require("ascendance.player.common.bracer")
local sound = require("ascendance.sound")
local weapon = {}
local owners = {}
local hooks = false

local API = core.api {
    members = { "app.PlayerManager", "get_QuestPlayerListCount()" },
    member = { "ace.cLimitedArray`1<System.Int32>", "get_Item(System.Int32)" },
    info = { "app.cPlayerManageControl", "get_PlayerInfo()" },
    present = { "app.cPlayerManageInfo", "get_CharacterValid()" },
    leaving = { "app.cPlayerManageInfo", "get_IsRequestedDestroy()" },
    status = { "app.HunterCharacter", "onHunterStatusFlag(app.HunterDef.STATUS_FLAG)" },
    weak = { "app.cHunterWeaponHandlingBase", "get_IsHitWeakPoint()" },
    attack = { "app.HitInfo", "get_AttackData()" },
    skill_active = { "app.cHunterSkill", "checkSkillActive(app.HunterDef.Skill)" },
    attribute = { "app.cHunterAttackPower", "calcAttrPower(app.HitInfo, app.WeaponDef.ATTR, System.Single, System.Boolean, System.Boolean, app.HunterCharacter, System.Boolean)" },
    add_mark = { "System.Collections.Generic.List`1<app.Hit.HIT_MARK_EXTERN_PARAMETER>", "Add(app.Hit.HIT_MARK_EXTERN_PARAMETER)" },
    manager = { "app.cHunterOperation", "get_BaseBTableManager()" },
    holder = { "app.cPlayerBTableCommandWork", "get_HunterContextHolder()" },
    land_init = { "app.btable.PlCommand.cLandJudge", ".ctor()" },
    land_enter = { "app.btable.PlCommand.cLandJudge", "enter(app.cPlayerBTableCommandWork, app.btable.PlCommand.cOptionArg)" },
    land = { "app.btable.PlCommand.cLandJudge", "judge(app.cPlayerBTableCommandWork, app.btable.PlCommand.cOptionArg)" },
    components = { "app.AppActionUtil.cActionParamEditableArray`1<app.cCharacterActionComponentBase>", "get_DataArray()" },
    attach = { "app.cCharacterActionComponentBase", "setCharacter(app.CharacterBase, app.cCharacterActionBase)" },
    buried_init = { "app.PlayerCommonActionComponent.acConstBuriedCheck", ".ctor()" },
    move_init = { "app.PlayerCommonActionComponent.acInputAdditionalTrans", ".ctor()" },
    buried_awake = { "app.PlayerCommonActionComponent.acConstBuriedCheck", "awake()" },
    guide_id = { "app.cHunterBaseActionBase", "get_ActionGuideID()" },
    previous = { "app.HunterCharacter", "get_PrevActionInfo()" },
    previous_id = { "app.HunterCharacter.cPrevActionInfo", "get_ActionGuideID()" },
    get_motion = { "app.cSetMotionID", "get_MotionSetID()" },
    set_motion = { "app.cSetMotionID", "setMotionSetID(System.UInt32)" },
    speed = { "app.HunterCharacter", "get_ActionMotionSpeed()" },
    set_speed = { "app.HunterCharacter", "set_ActionMotionSpeed(System.Single)" },
    enter = { "app.HunterCharacter", "doBaseActionEnter(ace.ACTION_ID)" },
    request = { "app.btable.PlCommand.cRequestAction",
        "success(app.cPlayerBTableCommandWork, app.btable.PlCommand.cRequestActionArg)" },
    full = { "app.btable.PlCommand.cRequestActionFull",
        "success(app.cPlayerBTableCommandWork, app.btable.PlCommand.cRequestActionFullArg)" },
    result = { "app.cHunterContext", "get_CommandResult()" },
    aim = { "app.cHunterContext", "get_IsAim()" },
    direction = { "app.cPlayerCommandResult", "get_ActionInputWorldDir()" },
    moving = { "app.cPlayerCommandResult", "get_IsEnableInputWorldDir()" },
    sight = { "app.HunterCharacter", "get_SightController()" },
    camera = { "app.cHunterSightController", "get_CameraLookAtDir()" },
    dir4 = { "app.HunterUtil", "judgeDir4Attack(app.HunterCharacter, System.Boolean, via.vec3, via.vec3, System.Single, System.Single)" },
    dir2 = { "app.HunterUtil", "judgeDir2Attack(app.HunterCharacter, System.Boolean, via.vec3, via.vec3, System.Single)" },
    layer = { "app.cPlayerBTableCommandWork", "get_ActionLayer()" },
    fly = { "app.HunterCharacter", "toFly()" },
    landed = { "app.CharacterBase", "get_Landed()" },
    forward = { "via.Transform", "get_AxisZ()" },
    jump = { "app.HunterCharacter", "shootBodyHunterAxis(app.cGravityJumpParam, via.vec3, System.Single)" },
    init = { "app.cGravityJumpParam", ".ctor()" },
    input = { "app.cHunterActionBase", "get_ActionArg()" },
    active = { "app.cHunterActionArg", "get_IsEnableStartInputWorldDir()" },
    dir = { "app.cHunterActionArg", "get_StartActionInputWorldDir()" },
    turn = { "app.cHunterActionBase",
        "startAngleYRotToTarget(via.vec3, System.Single, app.mcAngleYRotator.SET_TYPE, via.curve.EaseType)" },
}

local hyper = core.enum("app.HunterDef.STATUS_FLAG", "HYPER_ARMOR")
local base = core.enum("app.AppActionDef.LAYER", "BASE")
local jumps = {}
local scaled_jumps = {}
local util = sdk.find_type_definition("app.HunterUtil")
local judge4 = API.dir4 and util:get_method(API.dir4)
local judge2 = API.dir2 and util:get_method(API.dir2)
local charge_master = core.enum("app.HunterDef.Skill", "HunterSkill_048")
local attribute_hook = false

-- Horn and bowguns share an empty isSkill_048_ValidAttack. makeActualAttackParam passes its result at 0x87421f2 and 0x8742936.
local function charge_hit(wp, args)
    local p = wp.player()
    if p and sdk.to_int64(args[8]) == p.hunter:get_address() and sdk.to_int64(args[3]) ~= 0
        and sdk.to_int64(args[9]) & 1 == 0 and wp.charged_attribute(wp.state, args)
        and p.hunter:call(core.API.skill):call(API.skill_active, charge_master) then
        args[7] = sdk.to_ptr(1)
    end
end

function weapon.watch_charge_master()
    if attribute_hook then
        return
    end

    sdk.hook(sdk.find_type_definition("app.cHunterAttackPower"):get_method(API.attribute), function(args)
        local wp = owners[kit.current]
        if wp and wp.charged_attribute then
            core.guard("Charge Master", charge_hit, wp, args)
        end
    end)

    attribute_hook = true
end

-- PlayerManager.getQuestMembers (0x874f480).
function weapon.any_other_player(matches, ...)
    local manager = sdk.get_managed_singleton("app.PlayerManager")
    local count = manager and manager:call(API.members)
    if not count or count == 0 then
        return false
    end

    local members = manager:get_field("_QuestPlayerList")
    local players = manager:get_field("_PlayerList")

    for i = 0, count - 1 do
        local control = players:get_element(members:call(API.member, i))
        local info = control and control:call(API.info)
        if info and info:call(API.present) and not info:call(API.leaving) then
            local other = info:call(core.API.info_character)
            if other and not other:call(core.API.is_user) and matches(other, ...) then
                return true
            end
        end
    end

    return false
end

function weapon.player_attack(hit)
    local attack = hit:call(API.attack)
    if attack and attack:get_type_definition():is_a("app.cAttackParamPl") then
        return attack
    end
end

function weapon.hit_mark(attack, name, kind, value)
    local list = attack:get_field("_HitMarkExternParameter")
    if list then
        local mark = ValueType.new(sdk.find_type_definition("app.Hit.HIT_MARK_EXTERN_PARAMETER"))
        mark:set_field("_Name", sdk.create_managed_string(name))
        mark:set_field("_Value", value)
        mark:set_field("_Type", kind)
        list:call(API.add_mark, mark)
    end
end

function weapon.program(p, id)
    if id then
        local current = p.hunter:call(core.API.base_controller):call(core.API.action_object)
        if current and current:get_type_definition():is_a("app.cHunterBaseActionBase") then
            return current:call(API.guide_id), id
        end
    end
end

function weapon.direction(p, two)
    local context = p.hunter:call(core.API.hunter_context)
    local result = context:call(API.result)
    if not result:call(API.moving) then
        return -1
    end

    local aim = context:call(API.aim)
    local dir = result:call(API.direction)
    local camera = p.hunter:call(API.sight):call(API.camera)

    if two then
        return judge2:call(nil, p.hunter, aim, dir, camera, 135.0)
    end

    return judge4:call(nil, p.hunter, aim, dir, camera, 45.0, 135.0)
end

function weapon.aim_armor(p)
    if p.handling:call(API.weak) then
        p.hunter:call(API.status, hyper)
    end
end

function weapon.speed(p, rate)
    p.hunter:call(API.set_speed, rate)
end

function weapon.multiply(p, rate)
    weapon.speed(p, p.hunter:call(API.speed) * rate)
end

function weapon.landed(p)
    return p.hunter:call(API.landed) == true
end

function weapon.command_work(p)
    if p.entity and p.entity:get_type_definition():is_a("app.cPlayerInputControllerEntity") then
        local op = p.entity:get_field("_Operation")
        local manager = op and op:get_type_definition():is_a("app.cHunterOperation") and op:call(API.manager)
        local work = manager and manager:get_field("_PlayerCommandWork")
        if work and core.same(p.hunter, work:get_field("_Character")) and work:call(API.holder) then
            return work
        end
    end
end

local landing = {
    [core.enum("app.btable.PlCommand.cLandJudge.RESULT", "STAY_0")] = "cLandSmall",
    [core.enum("app.btable.PlCommand.cLandJudge.RESULT", "STAY_1")] = "cLandSmall",
    [core.enum("app.btable.PlCommand.cLandJudge.RESULT", "STAY_2")] = "cLandLarge",
    [core.enum("app.btable.PlCommand.cLandJudge.RESULT", "STAY_3")] = "cLandLarge",
    [core.enum("app.btable.PlCommand.cLandJudge.RESULT", "MOVE_1")] = "cLandSmall",
    [core.enum("app.btable.PlCommand.cLandJudge.RESULT", "MOVE_2")] = "cLandLarge",
    [core.enum("app.btable.PlCommand.cLandJudge.RESULT", "MOVE_3")] = "cLandLarge",
    [core.enum("app.btable.PlCommand.cLandJudge.RESULT", "EX_00")] = "cDamageEx00MoveStop",
}

-- cLandJudge.judge (base 0xa39a020, beta 0xb72810) reads Landed before checking height and flags.
function weapon.land(wp, p, below)
    local work = weapon.landed(p) and weapon.command_work(p)
    if not work then
        return
    end

    local judge = sdk.create_instance("app.btable.PlCommand.cLandJudge"):add_ref()
    judge:call(API.land_init)
    judge:call(API.land_enter, work, nil)
    local target = landing[judge:call(API.land, work, nil)]
    judge:release()
    return target and wp.parts.ask_for(p, target, below)
end

function weapon.forward(p)
    local object = p.hunter:call(core.API.character_object)
    return object:call(core.API.object_transform):call(API.forward)
end

function weapon.jump(p, settings, dir, fly, forward_scale)
    local cache = forward_scale ~= nil and scaled_jumps or jumps
    local param = cache[settings or false]
    if not param then
        param = sdk.create_instance("app.cGravityJumpParam"):add_ref()
        param:call(API.init)

        if settings then
            param:set_field("_JumpVelocity", Vector3f.new(table.unpack(settings.JumpVelocity)))
            param:set_field("_Gravity", settings.Gravity)
            param:set_field("_GravityRate", settings.GravityRate)
        end

        cache[settings or false] = param
    end

    if forward_scale ~= nil then
        local v = settings.JumpVelocity
        param:set_field("_JumpVelocity", Vector3f.new(v[1], v[2], v[3] * forward_scale))
    end

    p.hunter:call(API.jump, param, dir or weapon.forward(p), -1.0)

    if fly then
        p.hunter:call(API.fly)
    end
end

function weapon.turn(action, seconds)
    local arg = action:call(API.input)
    if arg and arg:call(API.active) then
        action:call(API.turn, arg:call(API.dir), seconds, 0, 0)
    end
end

local function write(object, name, value)
    if name == "_MotionSetID" then
        object:call(API.set_motion, value)
    elseif name == "_RootSubActionId" then
        core.set_root_sub(object, value)
    else
        object:set_field(name, value)
    end
end

function weapon.replace(state, object, name, value)
    if not object or value == nil then
        return
    end

    local old

    if name == "_MotionSetID" then
        old = object:call(API.get_motion)
    elseif name == "_RootSubActionId" then
        old = core.root_sub(object)
    else
        old = object:get_field(name)
    end

    if old ~= nil and old ~= value then
        state.changes[#state.changes + 1] = { object, name, old }
        write(object, name, value)
    end
end

function weapon.restore(state)
    if state and state.changes then
        for i = #state.changes, 1, -1 do
            write(table.unpack(state.changes[i]))
        end

        state.changes = {}

        if state.component_list then
            state.component_list:release()
            state.component_list, state.component = nil, nil
        end
    end
end

-- cCharacterActionBase.enter/update/exit iterate _DataArray (0x776e361, 0x776e42c, 0x776e566).
local function attach_component(p, s, class)
    local action = s.action or core.action(p.hunter, s.category, s.index)
    local holder = action and action:get_field("_ActionComponentArray")
    local list = holder and holder:call(API.components)
    if not list then
        return
    end

    local size = list:get_size()
    for i = 0, size - 1 do
        local item = list:get_element(i)
        if item and item:get_type_definition():is_a(class) then
            return item
        end
    end

    local added = sdk.create_instance(class):add_ref()

    if class == "app.PlayerCommonActionComponent.acConstBuriedCheck" then
        added:call(API.buried_init)
    elseif class == "app.PlayerCommonActionComponent.acInputAdditionalTrans" then
        added:call(API.move_init)
    end

    added:call(API.attach, p.hunter, action)

    if class == "app.PlayerCommonActionComponent.acConstBuriedCheck" then
        added:call(API.buried_awake)
    end

    local next_list = core.new_array("app.cCharacterActionComponentBase", size + 1):add_ref()

    for i = 0, size - 1 do
        next_list:call("Set", i, list:get_element(i))
    end

    next_list:call("Set", size, added)
    added:release()
    s.component_list = next_list
    weapon.replace(s, holder, "_DataArray", next_list)
    return next_list:get_element(size)
end

local function request(wp, p, args, full)
    if kit.not_ours(p, args[3]) then
        return
    end

    if not full and sdk.to_managed_object(args[3]):call(API.layer) ~= base then
        return
    end

    local arg = sdk.to_managed_object(args[4])
    local td = arg:get_type_definition()
    if full and not td:is_a("app.btable.PlCommand.cSelectActionArgFullBase")
        or not full and not td:is_a("app.btable.AppBTableUtil.cSelectActionArgBase") then
        return
    end

    local category, index = core.optional_action(arg:get_field(full and "_BaseActionIDCache" or "_ActionID"))
    if not category and not full and wp.api.resolve_action then
        -- Guard Quick Reload skips the action ID lookup in executePrepareAction (base game 0xb472ab0).
        arg:call(wp.api.resolve_action)
        category, index = core.optional_action(arg:get_field("_ActionID"))
    end

    if not category then
        return
    end

    if wp.parts.outranked(category, index) then
        return true
    end

    if wp.redirect then
        return wp.redirect(p, wp.state, wp.class(category, index), category, index, arg, full)
    end
end

local function shared_hooks()
    if hooks then
        return
    end

    local id = sdk.find_type_definition("ace.ACTION_ID")
    if id and API.enter then
        core.shared_pre("app.HunterCharacter", API.enter, function(args)
            local wp = owners[kit.current]
            local p = wp and wp.player()
            if p and wp.ready and core.same(p.hunter, sdk.to_managed_object(args[2])) then
                core.guard("action start", wp.entered, p, sdk.get_native_field(args[3], id, "_Category"),
                    sdk.get_native_field(args[3], id, "_Index"), true)
            end
        end)
    end

    local function bind(owner, method, full)
        if method then
            core.shared_pre(owner, method, function(args)
                local wp = owners[kit.current]
                local p = wp and wp.player()
                if p and wp.ready and wp.state and core.guard("follow-up", request, wp, p, args, full) then
                    return sdk.PreHookResult.SKIP_ORIGINAL
                end
            end)
        end
    end

    bind("app.btable.PlCommand.cRequestAction", API.request, false)
    bind("app.btable.PlCommand.cRequestActionFull", API.full, true)
    hooks = true
end

local function trigger(wp, p, s, toggle)
    if not s or boost.active or s.triggered or not wp.can_trigger or not wp.can_trigger(p, s) then
        return false
    end

    local _, _, flags = wp.tracks(p)
    if not kit.in_window(flags, "Basic02_BoostTriggerTiming", p.frame, wp.filters) then
        return false
    end

    -- checkBoostTriggerCommand (0xea24ba) gates BOOST_ONOFF_TRIGGER separately from R1.
    if toggle and not (wp.data.trigger_toggle and wp.data.trigger_toggle[s.name or s.class]) then
        return false
    end

    local pressed = toggle or wp.trigger_frame == kit.frame and kit.press("BOOST_TRIGGER").pushed
    if pressed and not toggle then
        boost.input("BOOST_TRIGGER")
    end

    if not boost.available("BOOST_TRIGGER") then
        return false
    end

    wp.trigger_row, wp.window = true, true

    if pressed and not wp.parts.chord() then
        s.trigger_frame = kit.frame
        wp.window = false
        return true
    end

    return false
end

function weapon.new(data, wp)
    wp.data, wp.rules = data, data.boost
    wp.effects, wp.sounds = {}, data.audio
    wp.guide_rules = data.guide

    wp.combo_rules = data.combo and wp.api.combo and {
        table = wp.api.combo,
        rows = data.combo.rows,
        variant = data.combo.variant,
        original = data.combo.original,
    }

    wp.filters = {}
    wp.replace = weapon.replace
    wp.primary = wp.primary or "cBoostAction"
    wp.cost = wp.cost or "ACTION"

    for _, effect in pairs(data.effects) do
        wp.effects[#wp.effects + 1] = effect.path
    end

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

    function wp.tracks(p)
        local list = p.bank == data.bank and data.motions or p.bank == data.main_bank and data.base_windows
        local entry = list and list[p.motion_id] or nil
        local extra = data.common_cancel[p.bank]
        return entry, entry and entry.cancel or extra and extra[p.motion_id], entry and entry.flags
    end

    -- checkCancelMotion (0x54cbea5) also checks the active shooting layers.
    function wp.shot_window(p, flag, pre, open)
        for slot = 0, 1 do
            local layer = motions.sub_layer(p, slot)
            if layer and layer:call(core.API.layer_bank) == data.main_bank then
                local motion = layer:call(core.API.layer_motion)
                local entry = data.base_windows[motion]
                if entry then
                    local frame = layer:call(core.API.layer_frame)
                    local buffered, ready = kit.window(entry.cancel, flag, frame)
                    ready = ready or kit.in_window(data.group_windows.open[data.main_bank], motion, frame)
                    -- checkPreCancelMotion (0x54cccf4) accepts any layer. The move itself needs every layer.
                    pre = pre or buffered or kit.in_window(data.group_windows.pre[data.main_bank], motion, frame)
                    open = open and ready
                end
            end
        end

        return pre and not open, open
    end

    local on, fail = table.unpack(data.gesture_ids)
    local clips = { boost_on = on, boost_failed = fail }
    local cues = { boost_on = data.gesture_sounds[on], boost_failed = data.gesture_sounds[fail] }
    wp.gesture_clips, wp.gesture_cues = clips, cues
    wp.gesture_upper = { boost_on = on + 1, boost_off = on + 3, boost_failed = fail + 1 }

    local parts = kit.new(wp, data, {
        tracks = wp.tracks,
        action = wp.primary,
        upper = wp.gesture_upper,
        sounds = cues,
        hosted = function() return wp.host and wp.state == wp.host and wp.host.entered end,
        after_trigger = function() return wp.state and wp.state.triggered end,
        trigger = function(p) return trigger(wp, p, wp.state, true) end,
        recovery = function(p) return wp.recovery and wp.recovery(p, wp.state) end,
    })

    wp.parts = parts
    owners[parts] = wp

    function wp.player()
        local p = core.player
        if p and p.handling and kit.current == parts and core.cfg.enabled then
            return p
        end
    end

    function wp.motion(id)
        return data.bank << 12 | id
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

    function wp.row(p, name)
        local s = wp.state
        local rows = data.routes[name]
        local key = s and s.name or p.category * 1000 + p.index
        return rows and rows[key] == true
    end

    function wp.input(p, key, flag, always)
        local _, cancel = wp.tracks(p)
        local open = always or parts.open(p, cancel, flag)

        if key == "BOOST_ACTION_SINGLE" then
            return parts.chord_taken(p, not always and parts.pre_open(p, cancel, flag), open)
        end

        if not kit.tracked(key) then
            return open and core.command(p, key)
        end

        return parts.taken(p, key, not always and parts.pre_open(p, cancel, flag), open)
    end

    function wp.play(p, s, motion, start)
        s.motion = motion
        s.at = nil
        motions.set(p, motion < 4096 and wp.motion(motion) or motion, start)
    end

    function wp.fired(p, s, key)
        local entry = wp.tracks(p)
        local ticks = entry and entry.trigger and entry.trigger[key]
        for _, frame in ipairs(ticks or {}) do
            if frame > (s.at or -1) and frame <= p.frame then
                return true
            end
        end

        return false
    end

    local function candidate(p, name, options)
        local class = options.carrier or wp.carriers and wp.carriers[name] or wp.default
        local current = wp.state and wp.state.class

        if type(class) == "table" then
            class = class[1] == current and class[2] or class[1]
        end

        local id = data.actions[class]
        local action = id and wp.action(p, class)
        if not action then
            return
        end

        weapon.restore(wp.pending)
        local move = data.moves[name]

        local s = {
            name = name, class = class, action = action,
            category = id[1], index = id[2], move = move,
            motion = options.motion or wp.clips[name], options = options,
            born = kit.frame, changes = {},
            from = { id = p.bank << 12 | p.motion_id, frame = p.frame, class = current },
        }

        wp.pending = s
        local root = data.sub_roots[name]
        if root then
            wp.replace(s, action, "_RootSubActionId", root._RootSubActionId)
            wp.replace(s, action, "_SubMotionInfluence", root._SubMotionInfluence)
        end

        if move and move.StartTurnInfo then
            wp.replace(s, action:get_field("_StartTurnInfo"), "_StartTurnType", move.StartTurnInfo.StartTurnType)
        end

        if wp.prepare then
            wp.prepare(p, s)
        end

        if s.motion then
            local motion = s.motion < 4096 and wp.motion(s.motion) or s.motion

            local owner = action:get_type_definition()
            if not s.force_motion and (owner:is_a("app.cWpAttackActionBase") or owner:get_field("_Motion")) then
                wp.replace(s, action, "_Motion", motion)
            elseif not s.force_motion and action:get_type_definition():is_a("app.PlayerCommonAction.cHunterActionSingleMotionBase") then
                wp.replace(s, action:get_field("_SetMotionID"), "_MotionSetID", motion)
            else
                s.first_motion = motion
            end
        end

        return s
    end

    function wp.start(p, name, below, options)
        if clips[name] then
            return stand(p, name)
        end

        if not wp.ready or name == wp.primary and not boost.available(wp.cost) then
            return false
        end

        local s = candidate(p, name, options or {})
        if not s then
            return false
        end

        if not core.request_action(p.hunter, s.category, s.index) then
            weapon.restore(s)
            wp.pending = nil
            return false
        end

        if name == wp.primary then
            kit.boost_commands_off()
        end

        parts.claim(below or "attack aim walk")
        return true
    end

    function wp.entered(p, category, index, starting)
        local old = wp.state
        local class = wp.class(category, index)

        if starting and wp.select and not wp.pending then
            local name, options = wp.select(p, class, old)
            if name then
                options = options or {}
                options.carrier = class
                candidate(p, name, options)
            end
        end

        local pending = wp.pending
        local selected = pending and pending.category == category and pending.index == index
        local state = selected and pending or { category = category, index = index, class = class, changes = {} }

        if old then
            if wp.exit then
                core.guard("action exit", wp.exit, p, old, state)
            end

            weapon.restore(old)
        end

        if not selected then
            weapon.restore(pending)
        end

        wp.pending, wp.state = nil, state

        if not wp.host or not wp.host.standing then
            wp.host = selected and state or nil
        end

        state.entered, state.fresh, state.boosted = true, true, boost.active
        wp.trigger_row, wp.window, wp.switched = false, false, false

        if state.name == wp.primary and not wp.defer_cost then
            boost.hold(0) -- WpCommonActions.cBoostAction.doEnter (0xdc2c33)
            boost.request(wp.cost)
        end

        local draw = not selected and data.draw_action_rows[category * 1000 + index]
        if draw == true then
            local previous = p.hunter:call(API.previous)
            state.before_draw = previous and previous:call(API.previous_id)
        elseif draw and old and not old.name and old.class == "cWpMoveOn" then
            state.slide_draw, state.before_draw = true, old.before_draw
        end

        local component = starting and data.components and data.components[state.name or class]
        if component then
            state.component = core.guard("action component", attach_component, p, state, component)
        end

        if wp.enter then
            core.guard("action entry", wp.enter, p, state, old, starting)
        end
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
        local s = wp.state
        if not s or s.category ~= now.category or s.index ~= now.index then
            wp.entered(now, now.category, now.index)
            s = wp.state
        end

        parts.cut_sheathed(now)
        parts.gestures_end(now)

        if wp.host and wp.host.standing and not wp.host.entered and parts.on_action(now, "cIdle", "cIdleTurn") then
            show_gesture(now, wp.host)
        end

        if s.first_motion then
            motions.set_after(now, s.first_motion, s.from)
            s.first_motion = nil
            now = core.look(p)
        end

        if s.trigger_frame ~= kit.frame then
            wp.window, wp.trigger_row = false, false
            trigger(wp, now, s, false)
        end

        if s.trigger_frame == kit.frame and not boost.active and boost.request("BOOST_TRIGGER") then
            bracer.effect("PL_GAUNTLET_BOOST_TRIGGER")
            s.triggered, wp.trigger_row = true, true
        end

        if s.last_motion ~= now.motion_id or s.last_bank ~= now.bank or now.frame < (s.at or -1) then
            s.at = nil
        end

        core.guard("weapon action", wp.step, now, s)
        s.last_motion, s.last_bank, s.at = now.motion_id, now.bank, now.frame
        kit.updated("actions")
        kit.updated("handling")
        kit.boost_filters(now)

        if wp.handling then
            core.guard("weapon handling", wp.handling, now, s)
        end

        local curves = data.sound_curves[s.curve or s.name]
        if wp.curves ~= curves or curves and s.fresh then
            wp.curves = curves
            sound.curves(p.hunter, curves, s.fresh)
        end

        s.fresh = false
    end

    function wp.boost_action(p, name, below)
        local _, cancel, flags = wp.tracks(p)
        if parts.boost_idle(p, nil) or parts.boost_window(p, cancel, flags) then
            return wp.start(p, name or wp.primary, below or parts.below_boost(p))
        end

        return parts.chord_first(p, cancel)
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
            weapon.restore(wp.pending)
            wp.pending = nil
        end

        if not wp.state then
            wp.entered(p, p.category, p.index)
        end

        if wp.host and wp.host.standing then
            gesture(p, wp.host)
        elseif not wp.host and p.drawn and p.bank ~= data.bank and parts.on_action(p, "cIdle") then
            wp.rest = p.bank << 12 | p.motion_id
        end

        if wp.before_inputs then
            wp.before_inputs(p, wp.state)
        end

        parts.update_gesture(p, dt)
        parts.update_sheathed(p)
        parts.inputs(p)
        parts.boost_on(p)
        parts.boost_over(p)
        parts.ask()
        wp.commands(p, wp.state)
    end

    function wp.guide_id(p, category, index)
        local s = wp.state
        if not s or category and (s.category ~= category or s.index ~= index) then
            return
        end

        if s.draw_guide_frame == kit.frame and s.before_draw then
            return s.before_draw
        end

        if wp.guide then
            local id, call = wp.guide(p, s)
            if id then
                return id, call
            end
        end

        if s.move and s.move.ActionGuideID ~= -1 then
            return s.move.ActionGuideID
        end
    end

    function wp.late(p)
        local filters = wp.filters
        filters[kit.BOOSTED] = boost.active
        filters[32 + kit.BOOSTED] = boost.active
        filters[64 + kit.BOOSTED] = boost.active

        if wp.after then
            wp.after(p, wp.state)
        end

        local entry = wp.tracks(p)
        bracer.tracks(p, entry, filters, wp.shield and wp.state and wp.state.class == "cGuard" and boost.active, wp.reinforce)
        parts.effect_sounds(p, entry and entry.effect_sounds, filters)
        bracer.cue(wp.window, p.hunter)

        for _, span in ipairs(entry and entry.timer_rate or {}) do
            if p.frame >= span[1] and p.frame <= span[2] then
                local t = span[4] and span[2] > span[1] and (p.frame - span[1]) / (span[2] - span[1]) or 0
                boost.motion_rate = span[3] + t * ((span[4] or span[3]) - span[3])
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
        weapon.restore(wp.pending)
        weapon.restore(wp.state)

        if wp.reset then
            core.guard("weapon reset", wp.reset, core.player)
        end

        wp.ready, wp.motion_component, wp.host, wp.state, wp.pending = false, nil, nil, nil, nil
        wp.gesture, wp.sheathed, wp.curves, wp.rest, wp.heard = nil, nil, nil, nil, nil
        wp.boost_press, wp.refused, wp.kept, wp.trigger_held, wp.trigger_row = nil, false, {}, false, false
        wp.filters, wp.window, wp.asked = {}, false, nil
    end

    function wp.install()
        shared_hooks()

        if wp.api.update then
            sdk.hook(sdk.find_type_definition(wp.owner):get_method(wp.api.update), function(args)
                local p = wp.player()
                if p and wp.ready and core.same(p.handling, sdk.to_managed_object(args[2])) then
                    core.guard(wp.owner, handling, p)
                end
            end)
        end

        if wp.api.charge_master then
            sdk.hook(sdk.find_type_definition(wp.owner):get_method(wp.api.charge_master), function(args)
                local p, s = wp.player(), wp.state
                if p and core.same(p.handling, sdk.to_managed_object(args[2])) then
                    thread.get_hook_storage().charged = core.guard("Charge Master", wp.charge_master, s, args)
                end
            end, function(retval)

                local charged = thread.get_hook_storage().charged
                if charged ~= nil then
                    return sdk.to_ptr(charged)
                end

                return retval
            end)
        end

        if wp.hooks then
            wp.hooks()
        end
    end

    return wp
end

return weapon
