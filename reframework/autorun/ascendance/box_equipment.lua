local core = require("ascendance.core")
local spec = require("ascendance.data.facility").box
local box = {}

local API = core.api {
    execute = { "app.GUI090001", "preExecuteMenu(app.user_data.FacilityMenuData.cBaseData)" },
    active = { "app.GUI090001", "isActiveMenu(app.FacilityMenu.TYPE)" },
    menu_id = { "app.user_data.FacilityMenuData.cBaseData", "get_MenuId()" },
    common = { "app.GUIManager", "get_CommonMenu()" },
    item = { "app.cGUICommonMenu", "getMenuItem(app.Menu.ID)" },
    accessor = { "app.GUIManager", "get_GUI090001Accessor()" },
    closing = { "app.GUI090001Accessor", "get_IsCloseRequest()" },
    suspend = { "ace.GUIBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "requestClose(System.Boolean)" },
    board = { "app.GUI090001", "setBoardSubMenu()" },
    open = { "app.GUIManager", "requestTempTentEquipChange(app.cGUITempTentParam)" },
    ended = { "ace.GUIManagerBase.cFlowManager.cHandle", "get_IsEnd()" },
    param = { "app.cGUITempTentParam", ".ctor(app.ProcessingGUIDef.ProcessingCharacterType, app.UITypeEnum)" },
    context = { "ace.cGUIFlowBase`1<app.GUIFlowTempTent.cContext>", "get_Context()" },
    args = { "app.GUIFlowTempTent.cContext", "get_Param()" },
    stop = { "app.GUIFlowTempTent.cContext", "onEndFlow()" },
    start = { "app.GUIFlowTempTent.Flow.Start", "onUpdate()" },
    fade = { "app.GUIFlowTempTent.Flow.StartFadeWait", "onUpdate()" },
    ready = { "app.GUIFlowTempTent.Flow.StartFadeWait", "onFadeCompleted()" },
    finish = { "app.GUIFlowTempTentEnd.Flow.EndFadeInWait", "onFadeCompleted()" },
    hud = { "app.GUIManager", "onAppContinueFlag(app.GUIManager.APP_CONTINUE_FLAG)" },
    mask = { "app.GameInputManager", "setPlayerButtonMask(app.PlayerDef.ButtonMask.USER)" },
    camp = { "app.HunterCharacter", "get_IsInBaseCamp()" },
    distance = { "app.Gm170_002", "doUpdateEnd()" },
    nearest = { "app.GimmickManager", "getNearestGimmick_ID(app.GimmickDef.ID, System.Nullable`1<via.vec3>)" },
    find = { "app.cFindGimmick", "getGimmicktListID(app.GimmickDef.ID)" },
    owner = { "via.Component", "get_GameObject()" },
    valid = { "via.GameObject", "get_Valid()" },
    axis = { "via.Transform", "get_AxisZ()" },
    rotation = { "via.Transform", "get_Rotation()" },
    world = { "via.Transform", "get_WorldMatrix()" },
    project = { "via.vector", "transformCoord(via.vec3, via.mat4)" },
    angle = { "ace.CameraUtil", "convertRotation_DirToDeg2(via.vec3)" },
    camera = { "app.CameraManager", "get_Tent()" },
    preview = { "app.mcCamSys_TentCamera", "startMiniCamp(via.GameObject)" },
    resume = { "app.mcCamSys_TentCamera", "finishMiniCamp()" },
    orbit = { "app.cHunterContext", "get_CameraRequest()" },
    turn = { "app.cHunterCameraRequest", "requestRotationDegree(via.vec2)" },
    camera_data = { "app.user_data.PlayerGlobalParam", "get_CameraBasic()" },
    pitch = { "app.user_data.PlayerCameraBasicParam", "get_DefaultPitchDegree()" },
    enter = { "app.HunterCharacter", "enterTent(app.mcHunterTentAction.TENT_TYPE)" },
    leave = { "app.HunterCharacter", "exitTent()" },
    tent = { "app.HunterCharacter", "get_TentAction()" },
    load = { "app.HunterCharacter", "requestLoadDynamicMotionList(app.HunterDef.DYNAMIC_MOTION_LIST_ID, System.UInt32[])" },
    unload = { "app.HunterCharacter", "requestUnloadDynamicMotionList(app.HunterDef.DYNAMIC_MOTION_LIST_ID)" },
    on = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    off = { "app.HunterCharacter", "offHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    warp = { "app.HunterCharacter", "warp(via.vec3, System.Nullable`1<via.Quaternion>, System.Boolean)" },
    ground = { "app.CharacterBase",
        "castRayGround(via.vec3, System.Single, System.Nullable`1<System.Single>, System.Nullable`1<app.RAY_CAST_TYPE>)" },
    count = { "via.physics.CastRayResult", "get_NumContactPoints()" },
    point = { "via.physics.CastRayResult", "getContactPoint(System.UInt32)" },
    clothes = { "app.HunterCharacter", "get_ClothesCoordinator()" },
    cloth_warp = { "app.mcSecondaryAnimationCoordinator", "warp()" },
    restart = { "app.mcSecondaryAnimationCoordinator", "restartSecondary()" },
    begin = { "app.mcHunterTentAction", "resetCommonStatus()" },
    inside = { "app.mcHunterTentAction", "inTent()" },
    state = { "app.mcHunterTentAction", "setTentActionState(app.mcHunterTentAction.STATE)" },
    scene = { "app.mcHunterTentAction", "set_TentObject(via.GameObject)" },
    anchor = { "app.mcHunterTentAction", "get_TentObject()" },
    direction = { "app.mcHunterTentAction", "setResetDir(via.Quaternion)" },
    kind = { "app.mcHunterTentAction", "get_TentType()" },
    set_kind = { "app.mcHunterTentAction", "set_TentType(app.mcHunterTentAction.TENT_TYPE)" },
    event = { "app.mcHunterTentAction", "guiEventAction(app.gui_action_message.cGUIActionMessageBaseToPl)" },
    end_scene = { "app.mcHunterTentAction", "updateEnd()" },
    mesh = { "app.HunterCharacter", "get_MeshFadeController()" },
    speed = { "app.user_data.PlayerGlobalParam", "get_AlphaZero_MoveSpeed()" },
    restore_speed = { "app.cMeshFadeController", "set_DefaultSpeed(System.Single)" },
    receiver = { "app.HunterCharacter", "get_GUIActionMessage()" },
    remove = { "app.GUIActionMessageReceiver", "removeEvent(ace.cSafeEventHandler)" },
    status = { "app.PlayerCommonAction.cTempTentStatus", "doEnter()" },
    player = { "app.cHunterActionBase", "get_Chara()" },
    otomo = { "app.OtomoManager", "getMasterOtomoInfo()" },
    companion = { "app.cOtomoManageInfo", "get_Character()" },
    setting = { "app.VariousDataManager", "get_Setting()" },
    gui_data = { "app.user_data.VariousDataManagerSetting", "get_GUIVariousData()" },
}

local item_box = core.enum("app.FacilityMenu.TYPE", "ITEM_BOX")
local hub = core.enum("app.FieldDef.STAGE", "ST404")
local pl = core.enum("app.ProcessingGUIDef.ProcessingCharacterType", "PL")
local ot = core.enum("app.ProcessingGUIDef.ProcessingCharacterType", "OT")
local equipment = core.enum("app.UITypeEnum", "EquipChange")
local appearance = core.enum("app.UITypeEnum", "Appearance")
local camp_anchor = core.enum("app.GimmickDef.ID", "GM100_002_00")
local temp_anchor = core.enum("app.GimmickDef.ID", "GM100_003_00")
local return_box = core.enum("app.GimmickDef.ID", "GM170_002_00")
local idle = core.enum("app.mcHunterTentAction.STATE", "IDLE")
local temp = core.enum("app.mcHunterTentAction.TENT_TYPE", "TEMP")
local layer = core.enum("app.AppActionDef.LAYER", "BASE")
local preparation = core.enum("app.HunterDef.DYNAMIC_MOTION_LIST_ID", "PREPARATION")
local no_action = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_CHANGE_BASE_ACTION")
local in_temp = core.enum("app.HunterDef.CONTINUE_FLAG", "IN_TEMP_TENT")
local motion_end = core.enum("app.HunterDef.CONTINUE_FLAG", "VARIETY_MOTION_END")
local look_end = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_LOOK_AT_FORCE_END")
local no_blend = core.enum("app.HunterDef.CONTINUE_FLAG", "IDLE_NO_INTERPOLATION")
local hide = core.enum("app.GUIManager.APP_CONTINUE_FLAG", "HIDE_HUD")
local disable_pre_input = core.enum("app.GUIManager.APP_CONTINUE_FLAG", "DISABLE_SYSTEM_PRE_INPUT")
local mask = core.enum("app.PlayerDef.ButtonMask.USER", "ALL")

local routes = {
    ["app.cGUICommonMenu_ChangeEquip"] = { pl, equipment },
    ["app.cGUICommonMenu_EquipAppearance"] = { pl, appearance },
    ["app.cGUICommonMenu_ChangeOtomoEquip"] = { ot, equipment },
    ["app.cGUICommonMenu_OtomoEquipAppearance"] = { ot, appearance },
}

local session, ending, placing, otomo_lookup

local function master()
    local players = sdk.get_managed_singleton("app.PlayerManager")
    local info = players and players:call(core.API.master)
    return info and info:call(core.API.info_character)
end

local function player_params()
    local catalog = sdk.get_managed_singleton("app.PlayerManager"):call(core.API.catalog)
    return catalog:call(core.API.global_param)
end

local function static(owner, field)
    return sdk.find_type_definition(owner):get_field(field):get_data(nil)
end

local function request(hunter, name)
    return hunter:call(core.API.request, layer, static("app.PlayerCommonAction.SetID", name), false)
end

local function camera()
    return sdk.get_managed_singleton("app.CameraManager"):call(API.camera)
end

local function nearest(id, hunter)
    local where = core.nullable_vec3(core.position(hunter))
    local gimmick = sdk.get_managed_singleton("app.GimmickManager"):call(API.nearest, id, where)
    local object = gimmick and gimmick:call(API.owner)
    if object and object:call(API.valid) then
        return object
    end
end

local function world(frame, offset)
    local project = sdk.find_type_definition("via.vector"):get_method(API.project)
    return project:call(nil, offset, frame:call(API.world))
end

local function move(hunter, position, q)
    local dir = ValueType.new(sdk.find_type_definition("System.Nullable`1<via.Quaternion>"))
    dir:write_byte(0, 1)

    for i, n in ipairs({ q.x, q.y, q.z, q.w }) do
        dir:write_float(0x10 + (i - 1) * 4, n)
    end

    hunter:call(API.warp, position, dir, true)
end

local function cloth(hunter)
    local clothes = hunter:call(API.clothes)
    if clothes then
        clothes:call(API.cloth_warp)
        clothes:call(API.restart)
    end
end

-- cTempTentStatus.doEnter, beta 0xc5bde3b. The box uses the camp transform and a short ground probe.
local function place(hunter, scene)
    local tent = hunter:call(API.tent)
    local frame = tent:call(API.anchor):call(core.API.object_transform)
    local at = world(frame, Vector3f.new(table.unpack(spec.offset)))
    local height = ValueType.new(sdk.find_type_definition("System.Nullable`1<System.Single>"))
    height:write_byte(0, 1)
    height:write_float(4, 0.5)
    local ray_type = ValueType.new(sdk.find_type_definition("System.Nullable`1<app.RAY_CAST_TYPE>"))
    local ray = hunter:call(API.ground, at, 1.5, height, ray_type)
    if ray and ray:call(API.count) > 0 then
        at = ray:call(API.point, 0):get_field("Position")
    end

    local axis = frame:call(API.axis)
    local yaw = (math.atan(axis.x, axis.z) + math.rad(scene.layout.yaw)) / 2
    local dir = Quaternion.new(math.cos(yaw), 0, math.sin(yaw), 0)
    tent:call(API.direction, dir)
    move(hunter, at, dir)
    hunter:call(API.on, motion_end)
    hunter:call(API.on, look_end)
    cloth(hunter)
    scene.placed = true
end

-- cItemBoxEquipStart, beta 0x6134c91.
local function start_hunter(scene, hunter)
    local anchor = assert(nearest(camp_anchor, hunter), "missing camp")
    local tent = hunter:call(API.tent)
    scene.tent = tent:get_address()
    scene.previous = tent:call(API.kind)
    scene.anchor = tent:call(API.anchor)
    if scene.anchor then
        scene.anchor:add_ref()
    end

    hunter:call(API.enter, spec.type)
    tent:call(API.scene, anchor)
    local banks = sdk.create_managed_array("System.UInt32", 1)
    banks:write_dword(0x20, static("app.HunterDef.cBankID", "Preparation"))
    hunter:call(API.load, preparation, banks)
    scene.loaded = true
    camera():call(API.preview, anchor)
    scene.camera = true
    request(hunter, "TEMP_TENT_STATUS")
    hunter:call(API.on, no_action)
end

-- cItemBoxEquipEnd, beta 0x6134f09. Return to the box, facing back towards it.
local function return_to_box(hunter)
    local object = nearest(return_box, hunter)
    if not object then
        return
    end

    local frame = object:call(core.API.object_transform)
    local at = world(frame, Vector3f.new(0, 0, 1.5))
    local dir = core.product({ x = 0, y = 1, z = 0, w = 0 }, frame:call(API.rotation))
    move(hunter, at, dir)

    local convert = sdk.find_type_definition("ace.CameraUtil"):get_method(API.angle)
    local angles = convert:call(nil, frame:call(API.axis))
    local pitch = player_params():call(API.camera_data):call(API.pitch)
    local request = hunter:call(core.API.hunter_context):call(API.orbit)
    request:call(API.turn, Vector2f.new(angles.x + pitch, angles.y + 25))
    hunter:call(API.on, no_blend)
    cloth(hunter)
end

local function close()
    local scene = session
    if not scene then
        return
    end

    session = nil
    local hunter = master()
    local same = hunter and hunter:get_address() == scene.player
    if same and scene.tent then
        ending = scene

        core.guard("leave item box", function()
            hunter:call(API.leave)
            hunter:call(API.tent):call(API.scene, scene.anchor)
        end)

        if scene.loaded then
            core.guard("release preparation", function()
                hunter:call(API.unload, preparation)
            end)
        end
    end

    if scene.anchor then
        scene.anchor:release()
    end

    if scene.camera then
        core.guard("resume camera", function()
            camera():call(API.resume)
        end)
    end

    if same and scene.tent then
        if scene.placed then
            core.guard("return to item box", return_to_box, hunter)
        end

        request(hunter, "Idle")
        core.request_sub(hunter, "app.PlayerCommonSubAction.SetID", "RootStand")
    end
end

local function restore_tent(tent, scene)
    ending = nil
    tent:call(API.set_kind, scene.previous)
    local hunter = tent:get_field("_Chara")
    hunter:call(API.mesh):call(API.restore_speed, player_params():call(API.speed))
    local event = tent:get_field("_GUIEventHandler")
    if event then
        hunter:call(API.receiver):call(API.remove, event)
    end
end

local function check_ending(hunter, resetting)
    local tent = hunter and hunter:get_address() == ending.player and hunter:call(API.tent)
    if not tent or tent:get_address() ~= ending.tent or tent:call(API.kind) ~= spec.type then
        ending = nil
        return
    end

    local state = tent:get_field("_UpdateState")
    if state == 0 then
        tent:call(API.set_kind, ending.previous)
        ending = nil
    elseif resetting and state == 3 then
        -- exitTent queues updateEnd for the next tick (cOrderedActionBase.update, 0x622702d).
        tent:set_field("_UpdateState", 0)
        restore_tent(tent, ending)
    end
end

local function check_flow()
    local hunter = master()

    if ending then
        check_ending(hunter, false)
    end

    if not session then
        return
    end

    if not hunter or hunter:get_address() ~= session.player then
        return close()
    end

    local gui = sdk.get_managed_singleton("app.GUIManager")
    local key = session.closing and "_TempTentEquipChangeEndFlowHandle" or "_TempTentEquipChangeFlowHandle"
    local handle = gui and gui:get_field(key)
    if not handle or handle:get_address() ~= session.handle then
        return close()
    end

    if not handle:call(API.ended) then
        session.running = true
    elseif session.running then
        close()
    end
end

local function open(gui, menu, hunter, stage, kind, ui)
    local param = sdk.create_instance("app.cGUITempTentParam", true)
    if not param then
        core.fail("item box", "could not allocate app.cGUITempTentParam")
        return
    end

    param:call(API.param, kind, ui)
    gui:call(API.hud, disable_pre_input)

    session = {
        param = param:get_address(),
        player = hunter:get_address(),
        layout = stage == hub and spec.hub or spec.camp,
        kind = kind,
    }

    local handle = gui:call(API.open, param)
    if handle then
        session.handle = handle:get_address()
        -- GUIFlowTempTent already queues the return to UI090001 (beta 0x918f1ab, 0x18d1ff1).
        menu:call(API.suspend, false)
        menu:call(API.board)
    else
        session = nil
        core.fail("item box", "equipment flow unavailable")
    end
end

local function execute(args)
    local menu = sdk.to_managed_object(args[2])
    if not menu:call(API.active, item_box) then
        return
    end

    local gui = sdk.get_managed_singleton("app.GUIManager")
    local row = sdk.to_managed_object(args[3])
    local item = gui:call(API.common):call(API.item, row:call(API.menu_id))
    local route = item and routes[item:get_type_definition():get_full_name()]
    if not route then
        return
    end

    if session or ending or gui:call(API.accessor):call(API.closing) then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end

    local hunter = master()
    local stage = sdk.get_managed_singleton("app.MasterFieldManager"):call(core.API.stage)
    if not hunter or (stage ~= hub and not hunter:call(API.camp)) then
        return
    end

    core.guard("open item box equipment", open, gui, menu, hunter, stage, route[1], route[2])
    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function matches(context)
    local param = context and context:call(API.args)
    return param and param:get_address() == session.param
end

local function fade(args, first)
    if not session then
        return
    end

    local ctx = sdk.to_managed_object(args[2]):call(API.context)
    if not matches(ctx) then
        return
    end

    session.running = true

    if first and session.kind == pl then
        -- Only Start.onUpdate dispatches the tent walk-in before fading (base game 0x9155b59).
        local param = ctx:call(API.args)
        thread.get_hook_storage().walk = param
        param:set_field("_CharacterType", ot)
    end

    if not first or session.kind == pl then
        sdk.get_managed_singleton("app.GameInputManager"):call(API.mask, mask)
        sdk.get_managed_singleton("app.GUIManager"):call(API.hud, hide)
    end
end

local function ready(args)
    if not session or not matches(sdk.to_managed_object(args[2]):call(API.context)) then
        return
    end

    local hunter = master()
    if not hunter or hunter:get_address() ~= session.player then
        return
    end

    if session.kind == pl then
        start_hunter(session, hunter)
    else
        local info = sdk.get_managed_singleton("app.OtomoManager"):call(API.otomo)
        local pet = info and info:call(API.companion)
        if pet then
            local gui = sdk.get_managed_singleton("app.VariousDataManager"):call(API.setting):call(API.gui_data)
            local h = thread.get_hook_storage()
            h.gui, h.offset = gui, gui:get_field("_TempTentOtomoOffset")
            h.pet = pet:call(core.API.character_object)
            gui:set_field("_TempTentOtomoOffset", Vector3f.new(table.unpack(session.layout.palico)))
            otomo_lookup = true
        end
    end
end

local function after_ready(h)
    otomo_lookup = nil

    if h.gui then
        h.gui:set_field("_TempTentOtomoOffset", h.offset)

        if h.pet and h.pet:call(API.valid) and session then
            camera():call(API.preview, h.pet)
            session.camera = true
        end
    end
end

local function status_enter(args)
    if not session or not session.tent or session.placed then
        return
    end

    local hunter = sdk.to_managed_object(args[2]):call(API.player)
    if hunter and hunter:get_address() == session.player then
        local tent = hunter:call(API.tent)
        local h = thread.get_hook_storage()
        h.tent, h.original = tent, tent:get_field("_TempTentObject")
        tent:set_field("_TempTentObject", tent:call(API.anchor))
        placing = session
    end
end

local function event(args)
    if not session or not session.tent or sdk.to_int64(args[2]) ~= session.tent then
        return
    end

    local msg = sdk.to_managed_object(args[3])
    local kind = msg and msg:get_type_definition():get_full_name()
    if kind == "app.gui_action_message.cChangeEquip" or kind == "app.gui_action_message.cInteractInTent" then
        local tent = sdk.to_managed_object(args[2])
        thread.get_hook_storage().tent = tent
        tent:call(API.set_kind, temp)
    end
end

local function hook(owner, method, pre, post)
    sdk.hook(sdk.find_type_definition(owner):get_method(method), pre, post)
end

function box.install()
    hook("app.GUI090001", API.execute, function(args)
        if core.cfg.enabled then
            return core.guard("outdoor equipment", execute, args)
        end
    end)

    -- Gm170_002 skips the distance check during the equipment flow (beta 0x1152b60).
    hook("app.Gm170_002", API.distance, function()
        if session then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    hook("app.GUIFlowTempTent.Flow.Start", API.start, function(args)
        core.guard("item box fade", fade, args, true)
    end, function(ret)

        local param = thread.get_hook_storage().walk
        if param then
            param:set_field("_CharacterType", pl)
        end

        return ret
    end)

    local wait = "app.GUIFlowTempTent.Flow.StartFadeWait"
    hook(wait, API.fade, function(args)
        core.guard("item box fade", fade, args, false)
    end)

    hook(wait, API.ready, function(args)
        core.guard("item box preview", ready, args)
    end, function(ret)

        core.guard("Palico preview", after_ready, thread.get_hook_storage())
        return ret
    end)

    hook("app.cFindGimmick", API.find, function(args)
        if otomo_lookup and sdk.to_int64(args[3]) & 0xffffffff == temp_anchor then
            args[3] = sdk.to_ptr(camp_anchor)
            otomo_lookup = nil
        end
    end)

    hook("app.GUIFlowTempTent.cContext", API.stop, function(args)
        if session and matches(sdk.to_managed_object(args[2])) then
            thread.get_hook_storage().closing = session
        end
    end, function(ret)

        if session and thread.get_hook_storage().closing == session then
            local gui = sdk.get_managed_singleton("app.GUIManager")
            local handle = gui and gui:get_field("_TempTentEquipChangeEndFlowHandle")
            session.closing = true
            session.running = false
            session.handle = handle and handle:get_address()
        end

        return ret
    end)

    hook("app.GUIFlowTempTentEnd.Flow.EndFadeInWait", API.finish, function()
        if session and session.closing then
            core.guard("leave item box", close)
        end
    end)

    local tent = "app.mcHunterTentAction"

    -- ITEMBOX skips resetCommonStatus and the tent's extra motion unload (beta 0x9d67ec8, 0x9d68698).
    hook(tent, API.begin, function(args)
        if session and sdk.to_int64(args[2]) == session.tent then
            sdk.to_managed_object(args[2]):call(API.state, idle)
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    hook(tent, API.inside, function(args)
        if session and sdk.to_int64(args[2]) == session.tent then
            thread.get_hook_storage().hunter = sdk.to_managed_object(args[2]):get_field("_Chara")
        end
    end, function(ret)

        local hunter = thread.get_hook_storage().hunter
        if hunter then
            hunter:call(API.off, in_temp)
        end

        return ret
    end)

    hook(tent, API.end_scene, function(args)
        local scene = ending or session
        if scene and sdk.to_int64(args[2]) == scene.tent and sdk.to_managed_object(args[2]):call(API.kind) == spec.type then
            core.guard("leave equipment pose", restore_tent, sdk.to_managed_object(args[2]), scene)
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    hook(tent, API.event, event, function(ret)
        local action = thread.get_hook_storage().tent
        if action then
            action:call(API.set_kind, spec.type)
        end

        return ret
    end)

    -- The native action retries doEnter when the preparation bank is ready.
    hook("app.PlayerCommonAction.cTempTentStatus", API.status, function(args)
        core.guard("equipment pose", status_enter, args)
    end, function(ret)

        local h = thread.get_hook_storage()
        if h.tent then
            placing = nil
            h.tent:set_field("_TempTentObject", h.original)
        end

        return ret
    end)

    hook("app.HunterCharacter", API.warp, function(args)
        if placing and sdk.to_int64(args[2]) == placing.player then
            local scene = placing
            placing = nil
            core.guard("equipment position", place, sdk.to_managed_object(args[2]), scene)
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    re.on_script_reset(function()
        core.guard("reset item box", function()
            close()

            if ending then
                check_ending(master(), true)
            end
        end)
    end)

    re.on_pre_application_entry("UpdateBehavior", function()
        if session or ending then
            core.guard("outdoor equipment", check_flow)
        end
    end)

end

return box
