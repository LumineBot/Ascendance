local core = require("ascendance.core")
local refs = require("ascendance.eyrie.refs")
local data = require("ascendance.eyrie.data.eyrie")
local map = require("ascendance.eyrie.gui.map")
local light = require("ascendance.eyrie.stage.light")
local devices = require("ascendance.eyrie.stage.devices")
local fall = require("ascendance.eyrie.stage.fall")
local wind = require("ascendance.eyrie.stage.wind")
local sound = require("ascendance.eyrie.stage.sound")
local lockon = require("ascendance.eyrie.enemy.camera")
local camp = require("ascendance.eyrie.npc.camp")
local companion = require("ascendance.eyrie.npc.companion")
local gimmick = require("ascendance.eyrie.stage.gimmick")
local small = require("ascendance.eyrie.enemy.small")
local animal = require("ascendance.eyrie.stage.animal")
local ambient = require("ascendance.eyrie.stage.ambient")
local nerscylla = require("ascendance.eyrie.enemy.nerscylla")
local overview = require("ascendance.eyrie.gui.overview")
local travel = {}

local API = core.api {
    ready = { "via.UserData", "op_Inequality(via.UserData, via.UserData)" },
    unload = { "app.cGameSceneTransition", "destroyGameObjectInstance()" },
    loading = { "app.GameFlowManager", "get_Loading()" },
    rest = { "app.cGUICommonMenu_Rest", "isEnable(System.Guid)" },
    rest_option = { "app.GUI090302.<>c__DisplayClass31_0", "<setupSubMenuPhase>g__setSubmenuItem|0(System.Int32, System.Boolean, System.Boolean)" },
    saving = { "app.SaveDataManager", "get_IsSaveLoadFlowRunning()" },
    current = { "app.MasterFieldManager", "get_CurrentStage()" },
    previous = { "app.MasterFieldManager", "get_PrevStage()" },
    loaded = { "app.MasterFieldManager", "isLoadedCurrentStage()" },
    layout_id = { "app.MasterFieldManager", "getPlayerLayoutId(app.FieldDef.STAGE)" },
    save_layout = { "app.MasterFieldManager", "setSavePlayerLayoutId(app.FieldDef.STAGE, System.Boolean)" },
    register = { "app.MasterFieldManager", "registerStageSceneFolder(app.FieldDef.STAGE, via.Folder)" },
    context = { "app.savedata.cContextSaveParam", "getContextParam(app.FieldDef.STAGE)" },
    sighting = { "app.cFirstDiscoveryOperator", "onDiscoveredSimple(app.EnemyDef.ID, System.Boolean, app.TARGET_ACCESS_KEY, app.cFirstDiscoveryOperator.CAMERA_FLAG)" },
    discover = { "app.EnemyReportUtil", "setReleaseTrigger(app.EnemyDef.ID, app.EnemyReportUtil.RELEASE_TRIGGER_TYPE, app.EnemyReportUtil.HUNT_TARGET_TYPE)" },
    record = { "app.EnemyReportUtil", "setWriteRecord(app.EnemyDef.ID, app.EnemyReportUtil.HUNT_RECORD_TYPE, System.Int32, System.Int32)" },
    folder = { "System.Collections.Generic.Dictionary`2<System.Int32,via.Folder>", "get_Item(System.Int32)" },
    contains = { "System.Collections.Generic.Dictionary`2<System.Int32,via.Folder>", "ContainsKey(System.Int32)" },
    name = { "via.Folder", "get_Name()" },
    parent = { "via.Folder", "get_Parent()" },
    first = { "via.Folder", "get_Child()" },
    next = { "via.Folder", "get_Next()" },
    active = { "via.Folder", "get_Active()" },
    master = { "app.PlayerManager", "getMasterPlayer()" },
    character = { "app.cPlayerManageInfo", "get_Character()" },
    user = { "app.HunterCharacter", "get_IsUserControl()" },
    local_hunter = { "app.HunterCharacter", "get_IsMaster()" },
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    pos = { "via.Transform", "get_Position()" },
    rot = { "via.Transform", "get_Rotation()" },
    layout = { "app.PlayerManager", "getPlayerLayout(System.Int32, System.Int32)" },
    set_layout = { "app.PlayerManager", "setPlayerLayout(System.Int32, app.cPlayerLayoutInfo[])" },
    resident = { "app.PlayerLayoutResident", "doStart()" },
    layout_rot = { "app.cCharacterLayoutInfo", "get_Rotation()" },
    quest = { "app.MissionManager", "get_IsActiveQuest()" },
    departing = { "app.MissionManager", "get_IsGoQuest()" },
    session = { "app.NetworkManager", "get_SessionService()" },
    multiplayer = { "app.Net_SessionService", "isMultiplay(app.net_session_manager.SESSION_TYPE)" },
    fast = { "app.GameMiniEventManager", "get_FastTravel()" },
    controller = { "app.GUIManager", "get_FastTravel()" },
    depart = { "app.cFastTravelController", "travel(app.cGimmickContextHolder, System.Boolean)" },
    messages = { "app.HunterCharacter", "get_MessageHolder()" },
    request = { "app.HunterCharacter.cHunterMessageHolder", "get_FastTravelMsg()" },
    holder = { "app.game_message.cFastTravelGo", "get_Holder()" },
    target = { "app.game_message.cFastTravelGo", "get_TargetStage()" },
    info = { "app.HunterCharacter", "get_HunterInfoHolder()" },
    trip = { "app.HunterCharacter.cHunterInfoHolder", "get_FastTravelInfo()" },
    entity = { "app.cGameContextHolder", "get_Object()" },
    wingdrake = { "app.HunterUtil", "isUseYokuryuuFastTravel(app.HunterCharacter, app.FieldDef.STAGE)" },
    setup = { "app.PlayerCommonAction.cFastTravelGo", "setupArrivalInfo()" },
    chara = { "app.PlayerCommonAction.cFastTravelGo", "get_Chara()" },
    arrival = { "app.Gm800", "getFastTravelArrivePointInfo(app.GimmickDef.FAST_TRAVEL_POINT_TYPE, System.Boolean)" },
    context_holder = { "app.GimmickBaseApp", "get_ContextHolder()" },
    warp = { "app.mcFastTravel", "warpPlayer(app.HunterCharacter, app.FieldDef.STAGE, via.vec3, via.Quaternion, app.mcFastTravel.WarpInfo, app.GimmickBaseApp)" },
    settings = { "app.VariousDataManager", "get_Setting()" },
    areas = { "app.user_data.AreaFieldZonePackages", "doAwake(app.user_data.AreaPackages)" },
    effects = { "via.effect.script.EffectSingleton`1<via.relib.effect.EffectMaterialGroupManager>", "get_Instance()" },
    stage_no = { "app.AppEffectManager", "getStageNoFromStage(app.FieldDef.STAGE)" },
    material_area = { "via.relib.effect.userdata.EffectMaterialGroupParameterContainer", "getStageData(System.Int32)" },
    material_data = { "via.relib.effect.EffectMaterialGroupManager", "getData(System.Int32, System.Boolean)" },
    far = { "ace.CameraManagerBase", "getDefaultFarClipPlane(ace.CameraDef.TARGET)" },
    set_far = { "ace.CameraManagerBase", "setDefaultFarClipPlane(ace.CameraDef.TARGET, System.Single)" },
    map_input = { "app.cGUIMapController", "requestDisableMapInput(System.Boolean, app.cGUIMapInputMaskBit.INPUT_TYPE)" },
}

local HOST = core.enum("app.FieldDef.STAGE", "ST405")
local TITLE = core.enum("app.cFieldSceneParam.SCENE_TYPE", "TITLE")
local REST = core.enum("app.WarpDef.SITUATION_TYPE", "REST")
local TENT_REST = core.enum("app.WarpDef.SITUATION_TYPE", "REST_SIMPLE_TENT")
-- MsgGUI090302_0000_01_HELP, the stage exclusion at 0x8dae75b.
local AREA_HELP = { 0xa2ac04d1, 0x4e7957f5, 0x1dc36a90, 0x084ab3ce }

-- getQuestStartPlayerLayoutId 0xc9439e0 maps ST405 to the second entry.
local LAYOUTS = {
    core.enum("app.PlayerDef.LAYOUT_ID", "ST_405"),
    core.enum("app.PlayerDef.LAYOUT_ID", "ST_405_QUEST_START"),
}

local FIRST = core.enum("app.FieldDef.STAGE", "ST101")
local LAST = core.enum("app.FieldDef.STAGE", "ST503")
local QUEST = core.enum("app.net_session_manager.SESSION_TYPE", "QUEST")
local CAMERA = core.enum("ace.CameraDef.TARGET", "TARGET_0")
local DIRECT = core.enum("app.WarpDef.SITUATION_TYPE", "PLAYER_ONLY")
local SET_PIN = core.enum("app.cGUIMapInputMaskBit.INPUT_TYPE", "SET_PIN")
local ROOT = "Ascendance/Skybound/"
local visit, pending, transition, restoring
local loading, ready, field_hooks
local install_travel
local installed, recovering = false, true
local hunt, mission, herd
local modules = { map, light, sound, devices, camp, companion, gimmick, small, animal, ambient, nerscylla }
local borrowed = {}

for _, slot in ipairs(data.small.slots) do
    if slot.package then
        borrowed[slot.id] = true
    end
end

borrowed[core.enum("app.EnemyDef.ID", "EM0070_00_0")] = true

local function fields()
    return sdk.get_managed_singleton("app.MasterFieldManager")
end

local function master()
    local players = sdk.get_managed_singleton("app.PlayerManager")
    local info = players and players:call(API.master)
    return info and info:call(API.character)
end

local function player()
    local hunter = master()
    if hunter and hunter:call(API.local_hunter) and hunter:call(API.user) then
        return hunter
    end
end

local function fast_travel()
    local events = sdk.get_managed_singleton("app.GameMiniEventManager")
    return events and events:call(API.fast)
end

local function moving(fast)
    local state = fast and fast:get_field("_UpdateState")
    return state == 1 or state == 2 -- mcFastTravel.warpPlayer 0x60cb84a
end

local function destination(manager)
    local dict = manager:get_field("StageSceneFolderDict")
    if dict and dict:call(API.contains, HOST) then
        return dict:call(API.folder, HOST)
    end
end

local function sibling(folder, name)
    local parent = folder and folder:call(API.parent)
    local child = parent and parent:call(API.first)

    while child do
        if child:call(API.name) == name then
            return child
        end

        child = child:call(API.next)
    end
end

local function host(manager)
    local folder = destination(manager)
    if not folder or folder:call(API.name) ~= "st405" or folder:call(API.active) then
        return
    end

    return sibling(folder, data.folder)
end

local function free()
    local mission = sdk.get_managed_singleton("app.MissionManager")
    if not mission or mission:call(API.quest) or mission:call(API.departing) then
        return false
    end

    local net = sdk.get_managed_singleton("app.NetworkManager")
    local session = net and net:call(API.session)
    return session and not session:call(API.multiplayer, QUEST)
end

function travel.active()
    return visit ~= nil
end

function travel.busy()
    return pending ~= nil or transition ~= nil or restoring or moving(fast_travel())
end

local function origin(stage)
    return stage and stage >= FIRST and stage <= LAST and stage ~= HOST
end

local function playable(manager, stage)
    return origin(stage) and manager:call(API.loaded)
end

function travel.available()
    if visit or field_hooks == "failed" or not core.cfg.enabled or travel.busy() then
        return false
    end

    local manager = fields()
    return manager and playable(manager, manager:call(API.current)) and free() and player() ~= nil and fast_travel() ~= nil
        and host(manager) ~= nil or false
end

function travel.enter()
    if not travel.available() then
        return false
    end

    if loading then
        loading.stage = fields():call(API.current)
    end

    pending = "enter"
    return true
end

function travel.leave()
    if not visit or travel.busy() or not player() or not free() then
        return false
    end

    pending = "leave"
    return true
end

local function install_field()
    install_travel()
    fall.install()
    map.install_field()
    light.install_field()
    camp.install(travel)
    companion.install()
    gimmick.install()
    small.install(travel)
    lockon.install(small.present)
    animal.install()
    ambient.install()
    nerscylla.install_field()
    return true
end

local function request_assets()
    local function load(kind, path)
        local item = assert(sdk.create_userdata(kind, path), path)
        loading[#loading + 1] = refs.hold(loading, item)
    end

    local function local_data(kind, path)
        load("app.user_data." .. kind, ROOT .. path .. ".user")
    end

    local_data("AreaPackages", "areapackages")
    local_data("AreaFieldZonePackages", "areafieldzonepackages")
    local_data("DarkAreaSetting", "darkareasetting")
    local_data("MapModelData", "mapmodeldata")
    local_data("MapStageDrawData", "mapstagedrawdata")
    local_data("EnvMaterialParamData", "envmaterialparamdata")
    local_data("WindGlobalAnimationData", "windglobalanimationdata")
    load("via.relib.effect.userdata.EffectMaterialGroupParameter", "Art/VFX/UserData/Stage/st_cm/UDCT_st106.user")
    load("app.snd_user_data.SoundStageStateListData", ROOT .. "Sound/stage.user")
    load("app.snd_user_data.SoundRoomsAndPortalsSettings", ROOT .. "Sound/rooms.user")

    load("ace.user_data.EnumMaker", ROOT .. "npcid.user")
    local_data("NpcPackageList", "npcpackagelist")
    local_data("Gm800_AaaUniqueParam", "camppoints")
    load("app.user_data.NpcCastingPackageList", "GameDesign/NPC/Data/Casting/_PackageList/NpcCastingPackageList_st206.user")
    load("app.user_data.NpcGroupAIEventData", "GameDesign/NPC/Data/GroupAIEvent/st206/_Desire/GroupAI_st206_EventData.user")

    for _, group in ipairs(data.camp.groups) do
        load("app.user_data.NpcCastingPackageList", group.casting)
    end

    local_data("OtomoFreeActParam", "Otomo/camp")
    local_data("OtomoFreeActParam", "Otomo/wait")
    load("ace.user_data.MotionConnectBank", ROOT .. "Otomo/mcb.user")
    load("ace.user_data.MotionExtendBank", ROOT .. "Otomo/meb.user")
    local_data("GimmickList", "Gimmick/catalog")

    for _, kind in ipairs({ "GimmickBasicData", "GimmickControlData", "GimmickTextData", "GimmickRewardData" }) do
        local_data(kind, "Gimmick/" .. kind)
    end

    local_data("EnemyAppearanceStageData", "Enemy/appearance")
    local_data("EnemyCategoryList", "Enemy/categories")
    local_data("EnemyPackageList", "Enemy/catalog")
    local_data("EnemyData", "Enemy/Animal/names")

    for _, pair in pairs(data.small.cache) do
        load("app.user_data.EnemyStageResident", pair.stage)
        load("app.user_data.EnemyStageResident", pair.original)

        if pair.package then
            load("app.user_data.EnemyPackage", pair.package)
            load("app.user_data.EnemyPackage", pair.stock)
        end
    end

    load("ace.user_data.ModelMaterialInfo", data.small.skyder.material)
    load("ace.user_data.ModelMaterialInfo", "Art/Model/Character/ch80/504/0100/ch80_504_0100_unique_mmi.user")
    load("ace.user_data.ModelPartsInfo2", "Art/Model/Character/ch91/166/0000/ch91_166_0000_unique_mpi.user")

    for _, row in pairs(data.ambient.graphs) do
        load("app.user_data.EmPropPackage", row.package)
    end

    for id = 1, 2 do
        load("app.user_data.EmPropPackage", "GameDesign/Enemy/Prop/_Package/EmProp0100_0" .. id .. "_Package.user")
    end

    local_data("EmParamAreaMove", "Nerscylla/route")
    local_data("EmParamEntrance", "Nerscylla/entrance")
    local_data("EmParamDifficulty2", "Nerscylla/difficulty")
    local_data("EnemyRewardData", "Nerscylla/reward")
    load("ace.btable.user_data.BTable", ROOT .. "Nerscylla/areamove.user")
end

-- The native cache returns a wrapper before its fields are deserialized (0xa4a94c0).
local function assets_ready(stage)
    if not loading then
        loading = { stage = stage, next = 1, refs = {} }
        request_assets()
    end

    while loading.next <= #loading do
        if not ready:call(nil, loading[loading.next], nil) then
            return false
        end

        loading.next = loading.next + 1
    end

    return true
end

local function release_assets()
    if loading then
        refs.release(loading)

        loading = nil
    end
end

local hold = refs.hold

local function areas(state)
    local settings = hold(state, sdk.get_managed_singleton("app.VariousDataManager"):call(API.settings))
    local stage = hold(state, sdk.create_userdata("app.user_data.AreaPackages", ROOT .. "areapackages.user"))
    local zones = hold(state, sdk.create_userdata("app.user_data.AreaFieldZonePackages", ROOT .. "areafieldzonepackages.user"))
    local dark = hold(state, sdk.create_userdata("app.user_data.DarkAreaSetting", ROOT .. "darkareasetting.user"))
    assert(stage:get_field("_LocationEnum") and zones:get_field("_EnumMaker"))

    if not zones:get_field("_CacheTable") then
        zones:call(API.areas, stage)
    end

    assert(zones:get_field("_CacheTable") and dark:get_field("_StageList"))
    state.settings = settings

    for field, value in pairs({ _StageLocation = stage, _AreaFieldZonePackages = zones, _DarkAreaData = dark }) do
        state.swaps[field] = { old = hold(state, settings:get_field(field)), new = value }
        settings:set_field(field, value)
        assert(core.same(settings:get_field(field), value))
    end
end

-- Native fall recovery asks PlayerManager for this layout (0x3aeb9fd).
local function player_layout(state, players, id)
    local first = players:call(API.layout, id, 0)
    local held = state.layouts[id]
    if not first or held and core.same(first, refs.entry(held.new, 0)) then
        return
    end

    local old = hold(state, refs.array("app.cPlayerLayoutInfo", #data.layouts))
    local new = hold(state, refs.array("app.cPlayerLayoutInfo", #data.layouts))

    for i, xyz in ipairs(data.layouts) do
        old:call("Set", i - 1, assert(players:call(API.layout, id, i - 1)))
        local row = hold(state, sdk.create_instance("app.cPlayerLayoutInfo"))
        row:set_field("_Pos", Vector3f.new(table.unpack(xyz)))
        row:set_field("_AngleY", data.yaw)
        new:call("Set", i - 1, row)
    end

    state.layouts[id] = { old = old, new = new }
    players:call(API.set_layout, id, new)
    assert(core.same(players:call(API.layout, id, 0), refs.entry(new, 0)))
end

local function layouts(state)
    local players = sdk.get_managed_singleton("app.PlayerManager")
    if players then
        for _, id in ipairs(LAYOUTS) do
            player_layout(state, players, id)
        end
    end
end

local function effect_materials(state)
    local owner = sdk.find_type_definition("via.effect.script.EffectSingleton`1<via.relib.effect.EffectMaterialGroupManager>")
    local manager = owner:get_method(API.effects):call(nil)
    local effects = sdk.get_managed_singleton("app.AppEffectManager")
    local catalog = manager and manager:get_field("Data")
    if not catalog or not effects then
        return
    end

    local number = effects:call(API.stage_no, HOST)
    local row = hold(state, catalog:call(API.material_area, number))
    local old = hold(state, row:get_field("Data"))
    assert(core.same(manager:call(API.material_data, number, false), old))
    local path = "Art/VFX/UserData/Stage/st_cm/UDCT_st106.user"
    local new = hold(state, sdk.create_userdata("via.relib.effect.userdata.EffectMaterialGroupParameter", path))
    state.surface = { row = row, old = old, new = new }
    row:set_field("Data", new)
    assert(core.same(manager:call(API.material_data, number, false), new))
end

local function camera(state)
    local manager = sdk.get_managed_singleton("app.CameraManager")
    if manager and not state.far then
        state.far = manager:call(API.far, CAMERA)
        manager:call(API.set_far, CAMERA, data.far_clip)
    end
end

local function restore_folder()
    local manager = fields()
    local folder = manager and destination(manager)
    restoring = false

    if folder and folder:call(API.name) == data.folder then
        if folder:call(API.active) then
            restoring = true
            return
        end

        local original = sibling(folder, "st405")
        if original then
            manager:call(API.register, HOST, original)
        end
    end
end

local function restore(state)
    local players = sdk.get_managed_singleton("app.PlayerManager")
    for id, held in pairs(players and state.layouts or {}) do
        if core.same(players:call(API.layout, id, 0), refs.entry(held.new, 0)) then
            players:call(API.set_layout, id, held.old)
        end
    end

    local surface = state.surface
    if surface and core.same(surface.row:get_field("Data"), surface.new) then
        surface.row:set_field("Data", surface.old)
    end

    local cam = state.far and sdk.get_managed_singleton("app.CameraManager")
    if cam and cam:call(API.far, CAMERA) == data.far_clip then
        cam:call(API.set_far, CAMERA, state.far)
    end

    for field, swap in pairs(state.swaps) do
        if core.same(state.settings:get_field(field), swap.new) then
            state.settings:set_field(field, swap.old)
        end
    end
end

local function release_modules()
    fall.reset()
    wind.reset()

    for i = #modules, 1, -1 do
        local m = modules[i]
        if m.reset then
            core.guard("Eyrie reset", m.reset)
        end

        if m.prepare then
            core.guard("Eyrie release", m.prepare, false)
        end
    end
end

local function reset()
    pending, transition = nil, nil
    local state = visit
    visit = nil

    if not state then
        release_assets()
        return
    end

    release_modules()
    core.guard("Eyrie restore", restore, state)
    core.guard("Eyrie folder", restore_folder)

    refs.release(state)

    release_assets()
end

local function prepare_modules(rest)
    for _, m in ipairs(modules) do
        if m.prepare and not m.prepare(true, rest) then
            return false
        end
    end

    return true
end

local function reload_camp()
    local facility = sdk.get_managed_singleton("app.FacilityManager")
    local rest = light.rest(facility:get_field("_RequestEnvironment"), facility:get_field("_RequestFrame"))
    transition = "reload"
    release_modules()
    return prepare_modules(rest)
end

local function prepare(home)
    visit = { home = home, refs = {}, swaps = {}, seen = {}, layouts = {} }
    areas(visit)
    layouts(visit)
    effect_materials(visit)
    return prepare_modules()
end

-- Departure 0x8681cc8, retry 0x9a9e45d and return 0x97053d6 all reload the scene.
local function quest_field()
    transition = "reload"

    if not visit then
        return prepare()
    end

    release_modules()
    return prepare_modules()
end

-- cGameSceneTransition.update clears _NextGameScene after unloading the field (0x467b261).
local function unload(args)
    local scene = sdk.to_managed_object(args[2])
    if scene:get_field("_NextGameScene") == TITLE then
        recovering = false
        core.guard("Eyrie map close", map.end_session)
        camp.end_session()
        reset()
    elseif scene:get_field("_NextStage") == HOST then
        if travel.hunting() then
            if not core.guard("Eyrie quest field", quest_field) then
                reset()
            end
        elseif visit and scene:get_field("_BeforeStage") == HOST then
            local warp = scene:get_field("_WarpSituationType")
            if (warp == REST or warp == TENT_REST) and not core.guard("Eyrie camp reload", reload_camp) then
                reset()
            end
        end
    end
end

local function base_camp(manager)
    local stage = manager:call(API.previous)
    if not origin(stage) then
        stage = FIRST
    end

    local id = manager:call(API.layout_id, stage)
    local players = sdk.get_managed_singleton("app.PlayerManager")
    local layout = players and players:call(API.layout, id, 0)
    if layout then
        return { stage = stage, pos = layout:get_field("_Pos"), rot = layout:call(API.layout_rot) }
    end
end

-- warpPlayer creates _WarpInfo at 0x60cb919. doWarpOther reads the situation on update.
local function configure_warp(fast, target)
    local info = fast:get_field("_WarpInfo")
    info:set_field("<WarpSituationType>k__BackingField", target.situation or DIRECT)

    if target.option then
        info:set_field("<Option>k__BackingField", target.option)
    end
end

local function warp(fast, hunter, target)
    -- warpPlayer takes a HunterCharacter by reference (0x60cb8ac).
    local ref = refs.array("app.HunterCharacter", 1):add_ref()
    ref:call("Set", 0, hunter)

    local function start()
        assert(core.same(refs.entry(ref, 0), hunter))
        fast:call(API.warp, sdk.to_ptr(ref:get_address() + 0x20), target.stage, target.pos, target.rot, nil, nil)
        return moving(fast) and fast:get_field("_TargetStage") == target.stage
    end

    local ok = core.guard("Eyrie warp", start)
    ref:release()

    if ok then
        core.guard("Eyrie warp options", configure_warp, fast, target)
    end

    return ok
end

local function request(hunter)
    local messages = hunter:call(API.messages)
    return messages and messages:call(API.request)
end

local function depart(hunter)
    local holder = camp.destination()
    local gui = sdk.get_managed_singleton("app.GUIManager")
    local controller = gui and gui:call(API.controller)
    if not holder or not controller or request(hunter) then
        return false
    end

    visit.departure = { hunter = hunter:get_address(), holder = holder }
    return controller:call(API.depart, holder, false)
end

-- The command clears FastTravelMsg before takeoff. FastTravelInfo survives until landing.
local function departing(trip)
    local hunter = master()
    if not hunter or hunter:get_address() ~= trip.hunter or not core.same(camp.destination(), trip.holder) then
        return false
    end

    local msg = request(hunter)
    if msg then
        return msg:call(API.target) == HOST and core.same(msg:call(API.holder), trip.holder)
    end

    local info = hunter:call(API.info)
    local current = info and info:call(API.trip)
    return current and core.same(current:get_field("ArrivalGimmick"), trip.holder:call(API.entity))
end

-- The quest counter loads the field data before the order, so the departure never waits for it.
function travel.reserve()
    if field_hooks == "failed" then
        return
    end

    local manager = fields()
    return core.cfg.enabled and manager ~= nil and (visit ~= nil or assets_ready(manager:call(API.current))) or false
end

-- The callback stays true from the accepted order until the quest has returned.
function travel.quest(owns, id, sightings)
    hunt, mission, herd = owns, id, sightings
end

function travel.arriving()
    return visit ~= nil and (transition == "enter" or transition == "reload")
end

function travel.open()
    return visit ~= nil and free()
end

function travel.lists(id)
    return hunt ~= nil and id == mission
end

function travel.hunting()
    return hunt ~= nil and hunt() == true
end

function travel.myenmao(predator)
    return small.myenmao(predator)
end

local function begin(command)
    local manager, hunter, fast = fields(), player(), fast_travel()
    if not manager or not hunter or not fast or moving(fast) or not free() then
        return false
    end

    local stage = manager:call(API.current)

    if command == "leave" then
        if visit and stage == HOST then
            local back = visit.home or base_camp(manager)
            if back then
                visit.return_stage = back.stage

                if warp(fast, hunter, back) then
                    transition = command
                    return true
                end

                visit.return_stage = nil
            end
        end

        return false
    end

    if not core.cfg.enabled or not playable(manager, stage) or (loading and loading.stage ~= stage) then
        return false
    end

    local target = host(manager)
    if not target then
        return false
    end

    if not assets_ready(stage) then
        pending = "enter"
        return true
    end

    local transform = hunter:call(API.object):call(API.transform)
    local home = { stage = stage, pos = transform:call(API.pos), rot = transform:call(API.rot) }
    transition = command

    if not prepare(home) then
        return false
    end

    manager:call(API.register, HOST, target)
    assert(core.same(destination(manager), target))
    return depart(hunter)
end

local function register(args)
    if (transition == "enter" or transition == "reload") and sdk.to_int64(args[3]) & 0xffffffff == HOST then
        local folder = sdk.to_managed_object(args[4])
        if folder and folder:call(API.name) == "st405" then
            local sky = sibling(folder, data.folder)
            if sky then
                args[4] = sdk.to_ptr(sky:get_address())
            end
        end
    end
end

local function check_visit()
    if transition == "reload" then
        -- onUnloadAllStage clears CurrentStage before the new folders register (0x915bf5f).
        local flow = sdk.get_managed_singleton("app.GameFlowManager")
        if not flow or flow:call(API.loading) then
            return
        end
    end

    local manager = fields()
    if not manager then
        if visit or loading then
            reset()
        end

        return
    end

    local stage = manager:call(API.current)
    local fast = fast_travel()

    if recovering and not visit and not pending and loading and stage ~= HOST then
        release_assets()
    end

    if recovering and stage and stage >= FIRST and fast then
        recovering = false
        local folder = destination(manager)
        if folder and folder:call(API.name) == data.folder then
            if stage ~= HOST or not folder:call(API.active) then
                restore_folder()
            elseif not assets_ready(stage) then
                recovering = true
            elseif not core.guard("Eyrie resume", prepare) then
                reset()
            end
        end
    end

    if not visit then
        return
    end

    if stage == HOST then
        camera(visit)
    end

    if moving(fast) then
        visit.departure = nil
        return
    end

    if stage ~= HOST then
        if visit.departure and stage == visit.home.stage and core.guard("Eyrie departure", departing, visit.departure) then
            return
        end

        reset()
        return
    end

    if not manager:call(API.loaded) then
        return
    end

    transition, visit.return_stage, visit.departure = nil, nil, nil

    if not core.cfg.enabled then
        travel.leave()
    else
        core.guard("Eyrie air currents", wind.update)
        core.guard("Eyrie fall recovery", fall.update, player(), fast, warp)
    end
end

function travel.update()
    if not core.cfg then
        return
    end

    if field_hooks == "failed" and (pending or recovering) then
        recovering = false
        reset()
    end

    if pending then
        local command = pending
        pending = nil

        if not core.guard("Eyrie " .. command, begin, command) and command == "enter" then
            reset()
        end
    end

    if visit or recovering then
        check_visit()
    end

    if restoring and not visit then
        restore_folder()
    end

    core.guard("Eyrie update", map.update)
    lockon.update()

    if not visit or transition == "reload" then
        return
    end

    for _, m in ipairs(modules) do
        if m ~= map and m.update then
            core.guard("Eyrie update", m.update)
        end
    end
end

local function borrowed_here(id)
    if borrowed[id] then
        local manager = fields()
        return manager and manager:call(API.current) == HOST
    end
end

local function report(args)
    if visit and borrowed_here(sdk.to_int64(args[2]) & 0xffffffff) then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

-- doUpdateIdle retries the discovery camera until the report flag is set (0x3e18b44).
local function sighting(args)
    if not visit then
        return
    end

    local id = sdk.to_int64(args[3]) & 0xffffffff
    if borrowed_here(id) then
        if visit.seen[id] then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end

        visit.seen[id] = true
    end
end

local function on_foot(args, trip)
    local action = sdk.to_managed_object(args[2])
    local hunter = action and action:call(API.chara)
    if hunter and hunter:get_address() == trip.hunter then
        trip.foot = true
        thread.get_hook_storage().departure = trip
    end
end

local function arrival(args, trip)
    local point = sdk.to_managed_object(args[2])
    if point and core.same(point:call(API.context_holder), trip.holder) then
        args[4] = sdk.to_ptr(0)
    end
end

local function install_departure()
    -- PlayerYokuryuuFastTravelData puts ST106 in Group02, separate from all base game origins.
    sdk.hook(sdk.find_type_definition("app.HunterUtil"):get_method(API.wingdrake), function(args)
        if sdk.to_int64(args[3]) & 0xffffffff ~= HOST then
            return
        end

        local trip = visit and visit.departure

        -- Beta 0xbfefc4b selects QUEST_START_PTEROSAUR for the quest departure.
        if trip and sdk.to_int64(args[2]) == trip.hunter or not visit and travel.hunting() then
            thread.get_hook_storage().skybound = true
        end
    end, function(ret)

        return thread.get_hook_storage().skybound and sdk.to_ptr(1) or ret
    end)

    -- Only the on-foot action skips the source stage's voxel Y check (beta 0x97e9c19).
    sdk.hook(sdk.find_type_definition("app.PlayerCommonAction.cFastTravelGo"):get_method(API.setup), function(args)
        if visit and visit.departure then
            core.guard("Eyrie arrival setup", on_foot, args, visit.departure)
        end
    end, function(ret)

        local trip = visit and thread.get_hook_storage().departure
        if trip then
            trip.foot = nil
        end

        return ret
    end)

    sdk.hook(sdk.find_type_definition("app.Gm800"):get_method(API.arrival), function(args)
        local trip = visit and visit.departure
        if trip and trip.foot then
            core.guard("Eyrie arrival point", arrival, args, trip)
        end
    end)
end

local function resting_here()
    local manager = fields()
    return core.cfg.enabled and not travel.busy() and manager and manager:call(API.current) == HOST and free()
end

local function area_blocked(address)
    local reason = sdk.to_valuetype(sdk.to_ptr(address), "System.Guid")

    for i, word in ipairs(AREA_HELP) do
        if reason:read_dword((i - 1) * 4) & 0xffffffff ~= word then
            return false
        end
    end

    local saves = sdk.get_managed_singleton("app.SaveDataManager")
    return saves and not saves:call(API.saving)
end

local function install_rest()
    sdk.hook(sdk.find_type_definition("app.cGUICommonMenu_Rest"):get_method(API.rest), function(args)
        if visit and core.guard("Eyrie Rest menu", resting_here) then
            thread.get_hook_storage().reason = sdk.to_int64(args[3]) & 0x7fffffffffffffff
        end
    end, function(ret)

        local reason = visit and thread.get_hook_storage().reason
        if reason and reason ~= 0 and sdk.to_int64(ret) & 0xff == 0 and core.guard("Eyrie Rest area", area_blocked, reason) then
            return sdk.to_ptr(1)
        end

        return ret
    end)

    -- setupSubMenuPhase includes ST106 alongside the five main fields (beta 0xbfd771c).
    local options = sdk.find_type_definition("app.GUI090302.<>c__DisplayClass31_0")
    sdk.hook(options:get_method(API.rest_option), function(args)
        if visit and core.guard("Eyrie Rest options", resting_here) then
            args[5] = sdk.to_ptr(1)
        end
    end)
end

install_travel = function()
    install_departure()
    install_rest()

    sdk.hook(sdk.find_type_definition("app.MasterFieldManager"):get_method(API.register), function(args)
        if visit then
            core.guard("Eyrie registration", register, args)
        end
    end)

    sdk.hook(sdk.find_type_definition("app.PlayerLayoutResident"):get_method(API.resident), function()
    end, function(ret)

        if visit and not visit.return_stage then
            core.guard("Eyrie layouts", layouts, visit)
        end

        return ret
    end)

    sdk.hook(sdk.find_type_definition("app.MasterFieldManager"):get_method(API.save_layout), function(args)
        if visit and visit.return_stage == sdk.to_int64(args[3]) & 0xffffffff then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    -- cQuestStart turns map pins off on ST402 and ST405 (0x3afdc74). The beta leaves ST106 out (0x1a5e891).
    sdk.hook(sdk.find_type_definition("app.cGUIMapController"):get_method(API.map_input), function(args)
        if visit and sdk.to_int64(args[3]) & 0xff ~= 0 and sdk.to_int64(args[4]) & 0xffffffff == SET_PIN then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    -- getContextParam claims an empty slot even during a lookup (0x5dddbc5).
    sdk.hook(sdk.find_type_definition("app.savedata.cContextSaveParam"):get_method(API.context), function(args)
        if visit and sdk.to_int64(args[3]) & 0xffffffff == HOST then
            thread.get_hook_storage().skybound = true
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(ret)

        return visit and thread.get_hook_storage().skybound and sdk.to_ptr(0) or ret
    end)

    local reports = sdk.find_type_definition("app.EnemyReportUtil")
    sdk.hook(reports:get_method(API.discover), report)
    sdk.hook(reports:get_method(API.record), report)
    sdk.hook(sdk.find_type_definition("app.cFirstDiscoveryOperator"):get_method(API.sighting), sighting)
end

function travel.install()
    if installed then
        return
    end

    installed = true
    ready = sdk.find_type_definition("via.UserData"):get_method(API.ready)

    sdk.hook(sdk.find_type_definition("app.cGameSceneTransition"):get_method(API.unload), function(args)
        core.guard("Eyrie scene unload", unload, args)
    end)

    map.install(travel)
    light.install(travel)
    devices.install(travel)
    nerscylla.install(travel)

    overview.register(function(add, preview)
        if herd and free() then
            herd(add, preview)
        end
    end)

    -- REFramework installs hooks without its Lua lock. Doing that during play can corrupt a running callback.
    field_hooks = core.guard("Eyrie field hooks", install_field) and "ready" or "failed"

    re.on_script_reset(reset)

    re.on_application_entry("LateUpdateBehavior", function()
        core.guard("Eyrie", travel.update)
    end)
end

return travel
