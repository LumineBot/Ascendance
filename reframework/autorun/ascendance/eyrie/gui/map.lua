local core = require("ascendance.core")
local refs = require("ascendance.eyrie.refs")
local light = require("ascendance.eyrie.stage.light")
local camp = require("ascendance.eyrie.npc.camp")
local terrain = require("ascendance.eyrie.data.eyrie").map
local map = {}

local API = core.api {
    settings = { "app.VariousDataManager", "get_Setting()" },
    ready = { "via.UserData", "op_Inequality(via.UserData, via.UserData)" },
    area = { "app.FieldDef", "getAREA_IDFromFixed(app.FieldDef.AREA_ID_Fixed, app.FieldDef.AREA_ID)" },
    area_id = { "app.user_data.AreaPackages.cData", "get_EnumFixedID()" },
    area_stage = { "app.user_data.AreaPackages.cData", "get_StageFixedID()" },
    area_slot = { "ace.user_data.EnumMaker", "getEnumValue(System.Int32)" },
    area_new = { "System.Collections.Generic.Dictionary`2<System.Int32,System.Int32>", ".ctor()" },
    area_add = { "System.Collections.Generic.Dictionary`2<System.Int32,System.Int32>", "Add(System.Int32, System.Int32)" },
    area_find = { "System.Collections.Generic.Dictionary`2<System.Int32,System.Int32>", "TryGetValue(System.Int32, System.Int32)" },
    stage_name = { "app.GUIUtilApp.MapUtil", "getStageName(app.FieldDef.STAGE, System.Guid)" },
    quest_page = { "app.GUI060102PartsQuest", "setupDispQuestData(app.cGUIQuestViewData)" },
    quest_id = { "app.cGUIQuestViewData", "get_MissionID()" },
    quest_tile = { "app.GUI050000QuestListParts.cQuestItemUpdater",
        "updateQuestItem(app.GUI050000, via.gui.SelectItem, app.cGUIQuestViewData)" },
    active_page = { "app.GUI050000PrevQuestParts", "setupQuestInfo(app.cActiveQuestData)" },
    active_close = { "app.GUI050000PrevQuestParts", "onClose()" },
    active_id = { "app.cActiveQuestData", "get_MissionId()" },
    field_path = { "app.GUI060102PartsQuest", "get__PathFieldInfo()" },
    field_panel = { "via.gui.asset.ui060102._PNL_03_fieldInfo_", "get_PNL_01_fieldBg1()" },
    path_name = { "via.gui.GUIPath", "op_Implicit(via.gui.GUIPath)" },
    find = { "via.gui.Control", "getObject(System.String, System.Type)" },
    card = { "app.GUI020206",
        "requestBase(System.Guid, System.Guid, app.FieldDef.STAGE, app.FieldDef.LIFE_AREA, System.Boolean)" },
    stage_icon = { "app.IconUtil", "getStageIconNo(app.FieldDef.STAGE)" },
    full_name = { "app.GUIUtilApp.MapUtil", "getStageFullName(app.FieldDef.STAGE, System.Guid)" },
    name_new = { "System.Collections.Generic.Dictionary`2<System.Int32,System.Guid>", ".ctor()" },
    name_add = { "System.Collections.Generic.Dictionary`2<System.Int32,System.Guid>", "Add(System.Int32, System.Guid)" },
    name_find = { "System.Collections.Generic.Dictionary`2<System.Int32,System.Guid>", "TryGetValue(System.Int32, System.Guid)" },
    weather_name = { "app.MessageUtil", "getEnvironmentMsg(app.EnvironmentType.ENVIRONMENT, app.FieldDef.STAGE)" },
    revealed = { "app.GUIUtilApp.MapUtil", "isOpenArea(app.FieldDef.STAGE, System.Int32)" },
    reveal = { "app.GUIUtilApp.MapUtil", "onOpenArea(app.FieldDef.STAGE, System.Int32)" },
    conceal = { "app.GUIUtilApp.MapUtil", "offOpenArea(app.FieldDef.STAGE, System.Int32)" },
    model_stage = { "app.user_data.MapModelData.cData", "get_StageFixedID()" },
    draw_stage = { "app.user_data.MapStageDrawData.cDrawData", "get_StageFixedID()" },
    value = { "app.FieldDef.STAGE_Serializable", "get_Value()" },
    map = { "app.GUIManager", "get_MAP3D()" },
    ground = { "app.cGUIMapController", "get_GUIGround()" },
    drawing = { "app.cGUIMapController", "get_DrawParam()" },
    ground_active = { "app.GUI060008", "get_IsActive()" },
    ground_destroy = { "app.GUI060008", "guiDestroy()" },
    camera = { "app.cGUIMapController", "get_Camera()" },
    camera_pos = { "app.cGUIMapCameraController", "getGUICameraPosVec()" },
    project = { "app.GUIUtilApp.MapUtil", "gamePos2GuiPos(via.vec3, app.FieldDef.STAGE)" },
    attach = { "app.GUIUtilApp.MapUtil", "gamePos2GuiCameraAttachPos(via.vec3, app.FieldDef.STAGE)" },
    phase = { "app.EnvironmentManager", "getEnvironmentType(app.FieldDef.STAGE, System.UInt32)" },
    adapted = { "app.GimmickUtil", "isAdaptedEnvironment(app.EnvironmentType.ENVIRONMENT, System.UInt32)" },
    area_info = { "app.cFieldAreaInfo", ".ctor()" },
    capture = { "app.cFieldAreaInfo", "setup(via.vec3, app.CollisionFilter.MASK_ZONE)" },
    number = { "app.cFieldAreaInfo", "get_MapAreaNumSafety()" },
    floor = { "app.cFieldAreaInfo", "get_MapFloorNumSafety()" },
    duplicate = { "ace.cGUIControlDuplicator", ".ctor(via.gui.Control, System.Int32, System.Boolean)" },
    use = { "ace.cGUIControlDuplicator", "use(System.Boolean)" },
    clear = { "ace.cGUIControlDuplicator", "removeAll()" },
    priority = { "via.gui.PlayObject", "get_Priority()" },
    set_priority = { "via.gui.PlayObject", "set_Priority(System.UInt16)" },
    pattern = { "via.gui.Control", "set_StatePattern(System.UInt32)" },
    animate = { "via.gui.Control", "setCommonState(via.gui.CommonState)" },
    position = { "via.gui.TransformObject", "set_Position(via.vec3)" },
    rotation = { "via.gui.TransformObject", "set_Rotation(via.vec3)" },
    scale = { "via.gui.TransformObject", "set_Scale(via.vec3)" },
    blocked = { "app.GUIManager", "isOpenReadyGUI060102()" },
    unload = { "app.cGUI3DMapModelLoader", "unLoadArea(System.Int32)" },
    remove = { "System.Collections.Generic.List`1<app.user_data.MapModelData.cData>", "Remove(app.user_data.MapModelData.cData)" },
    active = { "app.GUI060009", "onActive()" },
    local_open = { "app.GUI060000", "onOpen()" },
    local_destroy = { "app.GUI060000", "guiDestroy()" },
    page_owner = { "app.cGUIPartsGUI060102PageBase", "get__MyOwner()" },
    page_stage = { "app.GUI060102", "get_TargetStage()" },
    environment_info = { "app.GUI060102", "setEnvironmentInfo()" },
    set_phase = { "app.GUI060102", "set_CurrentEnvType(app.EnvironmentType.ENVIRONMENT)" },
    page_close = { "app.GUI060102", "onClose()" },
    summary = { "app.GUI060009", "setupSummary(System.Int32)" },
    source = { "app.GUI060102", "get_OpenFrom()" },
    target = { "app.GUI060102", "setSummaryInfo(app.FieldDef.STAGE, app.GUI060102.SELECT_SUMMARY_CATEGORY, app.cGUISummaryViewItem.ITEM_TYPE, System.Int32)" },
    close = { "app.GUI060009", "onClose()" },
    changed = { "app.GUI060009", "callback_SelectionChanged(ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>, System.Int32, System.Int32)" },
    decide = { "app.GUI060009", "callback_Decide(via.gui.Control, via.gui.SelectItem, System.UInt32)" },
    start = { "app.GUI060009", "get_StartCursorStage()" },
    set_start = { "app.GUI060009", "set_StartCursorStage(app.FieldDef.STAGE)" },
    sync = { "app.GUI060009", "updateVirtualMousePosSyncSelectStage()" },
    request_close = { "ace.GUIBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "requestClose(System.Boolean)" },
    message = { "app.GUIBaseApp", "setMessageApp(via.gui.Text, System.Guid, System.Func`2<System.String,System.String>)" },
    grid_count = { "via.gui.FluentItemsControlLink", "get_FicCount()" },
    grid = { "via.gui.FluentItemsControlLink", "getFicByIndex(System.UInt32)" },
    selectable = { "via.gui.FluentItemsControlLink", "setFicSelectable(System.UInt32, System.Boolean)" },
    index = { "via.gui.FluentItemsControlLink", "get_SelectedFicIndex()" },
    select = { "via.gui.FluentItemsControlLink", "set_SelectedFicIndex(System.Int32)" },
    visible = { "via.gui.PlayObject", "set_Visible(System.Boolean)" },
    hit = { "via.gui.PlayObject", "set_HitVisible(System.Boolean)" },
    hide = { "via.gui.PlayObject", "set_ForceInvisible(System.Boolean)" },
    field_stage = { "app.cGUIPartsGUI060102PageSummaryBase", "setupFieldStage(app.FieldDef.STAGE)" },
    field_env = { "app.cGUIPartsGUI060102PageSummaryBase", "setupEnvironment(app.FieldDef.STAGE, app.EnvironmentType.ENVIRONMENT)" },
    field_time = { "app.cGUIPartsGUI060102PageSummaryBase", "setupTimeZone(app.EnvironmentManager.TIME_ZONE)" },
    forecast_time = { "app.GUI060102PartsForcastSummary", "initTimeZoneSlider(System.Single, app.EnvironmentManager.TIME_ZONE)" },
    forecast_env = { "app.GUI060102PartsForcastSummary", "setCurrentEnvInfo(app.FieldDef.STAGE, app.EnvironmentType.ENVIRONMENT)" },
    field_info = { "app.cGUIPartsGUI060102PageSummaryBase", "get_PanelFieldInfo()" },
    stage_view = { "app.cGUIPartsGUI060102PageSummaryBase", "get_StageViewChange()" },
    play_frame = { "via.gui.Control", "set_PlayFrame(System.Single)" },
    uv = { "via.gui.Texture", "get_UVSequence()" },
    set_uv = { "via.gui.Texture", "set_UVSequence(via.uvsequence.UVSequenceResourceHolder)" },
    uv_pattern = { "via.gui.Texture", "get_UVPatternNo()" },
    set_uv_pattern = { "via.gui.Texture", "set_UVPatternNo(System.UInt32)" },
    resource_path = { "via.ResourceHolder", "get_ResourcePath()" },
    make = { "app.GUI060009.cStageParts", ".ctor(app.FieldDef.STAGE, via.gui.FluentScrollGrid, via.gui.Panel)" },
    item = { "app.GUI060009.cStageParts", "get_Item()" },
    icon = { "app.GUI060009.cStageParts", "initStageIcon(System.Boolean)" },
    env_icon = { "app.GUI060009.cStageParts", "setEnvIcon(app.EnvironmentType.ENVIRONMENT)" },
    show = { "app.GUI060009.cStageParts", "setVisible(System.Boolean)" },
    enabled = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "changeItemEnabled(via.gui.SelectItem, System.Boolean)" },
    can_select = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "changeCanSelect(via.gui.SelectItem, System.Boolean)" },
    can_decide = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "changeCanDecide(via.gui.SelectItem, System.Boolean)" },
}

local HOST = core.enum("app.FieldDef.STAGE", "ST405")
local FIXED = core.enum("app.FieldDef.STAGE_Fixed", "ST405")
local INVALID = core.enum("app.FieldDef.STAGE", "INVALID")
local ST503 = core.enum("app.FieldDef.STAGE", "ST503")
local NO_SUMMARY = core.enum("app.user_data.MapLinkData.WORLD_MAP_GRID", "ST503")
local SUMMARY_GRID = core.enum("app.user_data.MapLinkData.WORLD_MAP_GRID", "ST101")
local SUMMARY_STAGE = core.enum("app.FieldDef.STAGE", "ST101")
local WORLD = core.enum("app.GUI060102.OPEN_FROM", "WORLD_MAP_MENU")
local LOCAL = core.enum("app.GUI060102.OPEN_FROM", "MAP_CONTENTS_MENU")
local GIMMICK = core.enum("app.CollisionFilter.MASK_ZONE", "ZONE_GIMMICK")
local RADAR = core.enum("app.GUIMapDef.MapViewMode", "RADAR")
local DEFAULT = core.enum("app.GUIMapDef.MapOpenType", "DEFAULT")
local FADE_IN = core.enum("via.gui.CommonState", "FadeIn")
local FADE_OUT = core.enum("via.gui.CommonState", "FadeOut")
local SKY = 9 -- MapLinkData_MR.ST106
local FIRST_AREA, LAST_AREA = 507, 529 -- st106_01 through st106_50
local NAME = { 1977554435, 1319592458, 551021957, 2044879226 } -- RefEnvironment_MR_0000_0006
local SHORT = { 2481390454, 1297570945, 972147628, 2504116420 }

-- RefEnvironment_0002_0001, _0002_0, _0000. The beta lacks the ST106 storm text.
local WEATHER = {
    { 1196851279, 1267721931, 1467189135, 1987840176 },
    { 2069575982, 1327582817, 1352390298, 2626100593 },
    { 374538138, 1144153933, 3257223331, 710964611 },
}

local ROOT = "Ascendance/Skybound/"
local travel, menu, visit, links, ready, atlas
local header_phase
local clear_emblems
local header, board, counter, card = {}, {}, {}, {}
local TILE_ICON = 14 -- beta cQuestItemUpdater.getStageUVPattern(ST106) 0x63bf120
local TILES = "gui/ui_texture/tex050000/uvsas5000.uvs"

local function settings()
    local manager = sdk.get_managed_singleton("app.VariousDataManager")
    return manager and manager:call(API.settings)
end

local function controller()
    local gui = sdk.get_managed_singleton("app.GUIManager")
    return gui and gui:call(API.map)
end

local hold = refs.hold

local release = refs.release

local function guid(words)
    local value = ValueType.new(sdk.find_type_definition("System.Guid"))

    for i, word in ipairs(words) do
        value:write_dword((i - 1) * 4, word)
    end

    return value
end

-- isOpenArea (0x671b240) reads the save, and returns false for area 0.
local function open_area()
    local method = sdk.find_type_definition("app.GUIUtilApp.MapUtil"):get_method(API.revealed)

    for stage = 0, HOST - 1 do
        for area = 1, 64 do
            if method:call(nil, stage, area) then
                return { stage = sdk.to_ptr(stage), area = sdk.to_ptr(area), none = sdk.to_ptr(0) }
            end
        end
    end
end

-- getAREA_IDFromFixed has a compiled switch through 121 (0x63199f0).
local function area_ids(state, data)
    local package = data:get_field("_StageLocation")
    local ids = package:get_field("_LocationEnum")
    local rows = package:get_field("_DataList")
    local areas = hold(state, sdk.create_instance("System.Collections.Generic.Dictionary`2<System.Int32,System.Int32>"))
    areas:call(API.area_new)

    for id = FIRST_AREA, LAST_AREA do
        local slot = ids:call(API.area_slot, id)
        assert(slot >= 0 and slot < refs.length(rows))
        local row = refs.entry(rows, slot)
        assert(row:call(API.area_id) == id and row:call(API.area_stage) == FIXED)
        areas:call(API.area_add, id, slot)
    end

    -- The beta's openAllStageArea (0x8491ccd) opens 1..7 and the camp.
    state.open = { true, true, true, true, true, true, true, [50] = true }
    state.areas = areas
    state.revealed = open_area()
end

local function stage_names(state)
    local names = hold(state, sdk.create_instance("System.Collections.Generic.Dictionary`2<System.Int32,System.Guid>"))
    names:call(API.name_new)
    names:call(API.name_add, 1, guid(SHORT))
    names:call(API.name_add, 2, guid(NAME))

    for i, words in ipairs(WEATHER) do
        names:call(API.name_add, i + 2, guid(words))
    end

    state.names = names
end

local listed, quest

local function quest_names()
    if not listed and not travel.hunting() then
        return
    end

    if not quest then
        quest = { refs = {} }
        stage_names(quest)
    end

    return quest.names
end

local function active_names()
    return visit and visit.names or menu and menu.overview and menu.names or quest_names()
end

local function environment_name(args, values)
    -- The 16-byte Guid returns through the caller's buffer (0x94ae410).
    local stage = sdk.to_int64(args[3]) & 0xffffffff
    local phase = header_phase

    if phase == nil and stage == HOST then
        phase = sdk.to_int64(args[2]) & 0xffffffff
    elseif phase == nil and args[4] and sdk.to_int64(args[4]) & 0xffffffff == HOST then
        phase = stage
    end

    if phase and phase < #WEATHER then
        local saved = thread.get_hook_storage()
        saved.values, saved.key = values, phase + 3
    end
end

function map.has_overview()
    return menu and menu.overview or travel.active()
end

function map.preview()
    if menu and menu.overview and not travel.active() then
        menu.preview = menu.preview or { refs = menu.refs }
        return menu.preview
    end
end

function map.is_overview(page)
    local owner = page and page:call(API.page_owner)
    if owner and owner:call(API.page_stage) == HOST then
        local source = owner:call(API.source)
        return source == WORLD or (source == LOCAL and travel.active())
    end
end

local function header_page(args)
    if (menu and menu.overview or visit) and sdk.to_int64(args[3]) & 0xffffffff == HOST then
        local page = sdk.to_managed_object(args[2])
        if map.is_overview(page) then
            return page
        end
    end
end

-- Both header renderers exclude ST405 (0x7883be4, 0x87a01b0).
local function weather_header(method)
    sdk.hook(method, function(args)
        if not map.has_overview() then
            return
        end

        local storage = thread.get_hook_storage()
        storage.previous = header_phase
        header_phase = nil

        if core.guard("Eyrie weather header", header_page, args) then
            header_phase = light.map_phase()
            args[3] = sdk.to_ptr(SUMMARY_STAGE)
            args[4] = sdk.to_ptr(header_phase)
        end
    end, function(result)

        if header_phase or map.has_overview() then
            header_phase = thread.get_hook_storage().previous
        end

        return result
    end)
end

local function preview_weather(panel)
    if panel:call(API.page_stage) == HOST and panel:call(API.source) == WORLD then
        panel:call(API.set_phase, light.map_phase())
    end
end

local function preview_time(args, slider)
    if map.is_overview(sdk.to_managed_object(args[2])) then
        local time = light.map_time()
        if time and slider then
            args[3], args[4] = sdk.float_to_ptr(time.frame), sdk.to_ptr(time.zone)
        elseif time then
            args[3] = sdk.to_ptr(time.zone)
        end
    end
end

-- TryGetValue has the same out parameters as the native lookups.
local function lookup(values, method, key, out)
    if values:call(method, key, out) then
        thread.get_hook_storage().resolved = true
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function resolved(ret)
    return thread.get_hook_storage().resolved and sdk.to_ptr(1) or ret
end

-- About 120 calls a frame. Changing the arguments needs no post callback.
local function revealed(args)
    local known = visit and visit.revealed
    if not known or sdk.to_int64(args[2]) & 0xffffffff ~= HOST then
        return
    end

    if visit.open[sdk.to_int64(args[3]) & 0xffffffff] then
        args[2], args[3] = known.stage, known.area
    else
        args[3] = known.none
    end
end

local function discovery(args, value)
    if not visit or not visit.areas or sdk.to_int64(args[2]) & 0xffffffff ~= HOST then
        return
    end

    local number = sdk.to_int64(args[3]) & 0xffffffff
    if number >= 1 and number <= 64 and number ~= 22 then
        -- onOpenArea (0x475814) also tracks subareas. Area 22 needs STORY_001246.
        visit.open[number] = value
    end

    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function host_row(state, data, source, field)
    local stage = field == "Values" and API.model_stage or API.draw_stage
    local values = hold(state, data:get_field(field))
    local row = refs.entry(source:get_field(field), 0)
    assert(row:call(stage):call(API.value) == FIXED)

    for i = 0, refs.length(values) - 1 do
        local old = refs.entry(values, i)
        if old:call(stage):call(API.value) == FIXED then
            local swap = { values = values, index = i, old = hold(state, old), new = hold(state, row) }
            state.rows[#state.rows + 1] = swap
            return swap
        end
    end

    error("Missing ST405 map row")
end

local function unload(row)
    local ctrl = controller()
    local loader = ctrl and ctrl:get_field("_Loader")
    if not loader then
        return
    end

    local queued = loader:get_field("_LoadingModelDatas")
    if queued then
        queued:call(API.remove, row)
    end

    if loader:get_field("_InstantiatedModelDict") then
        loader:call(API.unload, FIXED)
    end
end

local function prepare()
    local state = { refs = {}, rows = {} }
    visit = state
    local data = settings()
    local model = hold(state, sdk.create_userdata("app.user_data.MapModelData", ROOT .. "mapmodeldata.user"))
    local draw = hold(state, sdk.create_userdata("app.user_data.MapStageDrawData", ROOT .. "mapstagedrawdata.user"))
    local slot = host_row(state, data:get_field("_MapModelData"), model, "Values")
    local all = data:get_field("_MapStageDrawData")
    host_row(state, all, draw, "_DrawDatas")
    area_ids(state, data)
    stage_names(state)

    local ctrl = controller()
    local current = ctrl and ctrl:get_field("_MapStageDrawData")
    if current and not core.same(current, all) then
        host_row(state, current, draw, "_DrawDatas")
    end

    unload(slot.old)

    for _, swap in ipairs(state.rows) do
        -- array[i] = object counts references on top of the native Set (0x6bf8680), which frees the old row early.
        swap.values:call("Set", swap.index, swap.new)
        assert(core.same(refs.entry(swap.values, swap.index), swap.new))
    end

    state.model = slot.new
    return true
end

local function clear_drafts()
    local wind = visit and visit.wind
    if not wind then
        return
    end

    visit.wind = nil

    if wind.floor and wind.priority then
        wind.floor:call(API.set_priority, wind.priority)
    end

    if wind.pool then
        wind.pool:call(API.clear)
    end

    release(wind)
end

local function vector(row)
    return Vector3f.new(row[1], row[2], row[3])
end

local function create_drafts(owner)
    local root = owner:get_field("_RootWindow")
    local template = core.find_control(root, "PNL_All/PNL_UpDraft")
    local floor = core.find_control(root, "PNL_All/PNL_floorSelect")
    if not template or not floor then
        return
    end

    local wind = { refs = {}, drafts = {} }
    visit.wind = wind
    wind.owner = hold(wind, owner)
    wind.floor = hold(wind, floor)
    wind.priority = floor:call(API.priority)
    wind.pool = hold(wind, sdk.create_instance("ace.cGUIControlDuplicator", true))
    wind.pool:call(API.duplicate, template, 10, false)
    floor:call(API.set_priority, 5) -- GUI060008.guiStart, 0x7a03788

    local util = sdk.find_type_definition("app.GUIUtilApp.MapUtil")
    local project = util:get_method(API.project)
    local attach = util:get_method(API.attach)
    wind.adapted = sdk.find_type_definition("app.GimmickUtil"):get_method(API.adapted)

    for _, row in ipairs(terrain.updrafts) do
        local pos = vector(row)
        local info = sdk.create_instance("app.cFieldAreaInfo", true)
        info:call(API.area_info)
        info:call(API.capture, pos, GIMMICK)
        local area = info:call(API.number)
        local center = terrain.centers[area]
        local panel = wind.pool:call(API.use, false)
        panel:call(API.position, project:call(nil, pos, HOST))
        panel:call(API.rotation, Vector3f.new(row[4], row[5], row[6]))
        panel:call(API.scale, Vector3f.new(row[7], row[8], row[7]))

        wind.drafts[#wind.drafts + 1] = {
            panel = panel,
            area = area,
            floor = info:call(API.floor),
            mask = row[9],
            center = center and attach:call(nil, vector(center), HOST),
            point = attach:call(nil, pos, HOST),
        }
    end

    return wind
end

local function distance(a, b)
    local x, y, z = a.x - b.x, a.y - b.y, a.z - b.z
    return x * x + y * y + z * z
end

local function draw_draft(draft, floor, radar, camera)
    local panel = draft.panel
    local here = floor == draft.floor
    local show = draft.enabled and visit.open[draft.area] and (here or not radar)
    if show then
        local pattern = here and 0 or 1
        if pattern ~= draft.pattern then
            panel:call(API.pattern, pattern)
            draft.pattern = pattern
        end

        -- drawUpdateTerrainPriority (0x505ee0) compares camera distances.
        if draft.center and camera then
            local priority = distance(camera, draft.point) < distance(camera, draft.center) and 10 or 0
            if priority ~= draft.priority then
                panel:call(API.set_priority, priority)
                draft.priority = priority
            end
        end

        if not draft.shown then
            panel:call(API.hide, false)
            panel:call(API.visible, true)
            panel:call(API.animate, FADE_IN)
            draft.shown = true
        end
    elseif draft.shown then
        panel:call(API.animate, FADE_OUT)
        draft.shown = false
    end
end

local function drafts()
    local ctrl = controller()
    local owner = ctrl and ctrl:call(API.ground)
    local param = ctrl and ctrl:call(API.drawing)
    if not owner or not param or param:get_field("CurrentOpenStage") ~= HOST or param:get_field("OpenType") ~= DEFAULT then
        clear_drafts()
        return true
    end

    if not owner:call(API.ground_active) then
        return true
    end

    if visit.wind and not core.same(visit.wind.owner, owner) then
        clear_drafts()
    end

    local wind = visit.wind or create_drafts(owner)
    if not wind then
        return true
    end

    local env = sdk.get_managed_singleton("app.EnvironmentManager"):call(API.phase, HOST, 0x88)
    local floor = param:get_field("CurrentFloorCount") - param:get_field("SelectedFloorNum") - 1
    local radar = param:get_field("ViewMode") == RADAR
    local camera = ctrl:call(API.camera)
    local pos = camera and camera:call(API.camera_pos)

    for _, draft in ipairs(wind.drafts) do
        if wind.env ~= env then
            draft.enabled = wind.adapted:call(nil, env, draft.mask)
        end

        draw_draft(draft, floor, radar, pos)
    end

    wind.env = env
    return true
end

local function drop_quest()
    if quest then
        release(quest)
        quest = nil
    end
end

local function restore()
    drop_quest()

    if not visit then
        return
    end

    if visit.model then
        core.guard("Eyrie updrafts", clear_drafts)
        core.guard("Eyrie map unload", unload, visit.model)
    end

    visit.areas, visit.names, visit.revealed = nil, nil, nil
    clear_emblems(visit)
    clear_emblems(header)
    clear_emblems(card)

    for _, swap in ipairs(visit.rows) do
        if core.same(refs.entry(swap.values, swap.index), swap.new) then
            swap.values:call("Set", swap.index, swap.old)
        end
    end

    release(visit)
    visit = nil
end

function map.prepare(active)
    if not active then
        restore()
        return true
    end

    if visit or core.guard("Eyrie map data", prepare) then
        return true
    end

    restore()
    return false
end

local function uses_atlas(texture, path)
    return texture and texture:call(API.resource_path) == path
end

local function set_emblem(normal, glow, state)
    if not normal or not glow or not atlas then
        return false
    end

    local path = atlas:call(API.resource_path)

    for _, icon in ipairs({ normal, glow }) do
        local original = icon:call(API.uv)
        if not uses_atlas(original, path) then
            if state then
                if not original then
                    return false
                end

                state.emblems = state.emblems or { refs = {} }
                local saved = state.emblems
                saved[#saved + 1] = {
                    icon = hold(saved, icon),
                    uv = hold(saved, original),
                    pattern = icon:call(API.uv_pattern),
                }
            end

            icon:call(API.set_uv, atlas)

            if not uses_atlas(icon:call(API.uv), path) then
                return false
            end
        end

        icon:call(API.set_uv_pattern, terrain.icon)
    end

    return true
end

local function restore_emblem(entry)
    if uses_atlas(entry.icon:call(API.uv), atlas:call(API.resource_path)) then
        entry.icon:call(API.set_uv, entry.uv)
        entry.icon:call(API.set_uv_pattern, entry.pattern)
    end
end

function clear_emblems(state)
    if state.emblems then
        for _, entry in ipairs(state.emblems) do
            core.guard("Eyrie icon restore", restore_emblem, entry)
        end

        release(state.emblems)
        state.emblems = nil
    end
end

local function locale_emblem(owner)
    local ctrl = controller()
    local param = ctrl and ctrl:call(API.drawing)
    if not param or param:get_field("CurrentOpenStage") ~= HOST then
        clear_emblems(visit)
        return
    end

    local panel = owner:get_field("_PNL_TitlePanel")
    local normal = core.find_control(panel, "tex_stageIcon")
    local glow = core.find_control(panel, "tex_stageIcon1")
    set_emblem(normal, glow, visit)
end

local function field_emblem(panel, view, state)
    local front = core.find_control(panel, "PNL_ref_StageIcon")
    local back = core.find_control(panel, "PNL_ref_StageIconGlow")
    local normal = core.find_control(front, "tex_stageIcon")
    local glow = core.find_control(back, "tex_stageIconGlow")
    local show = view and core.guard("Eyrie field icon", set_emblem, normal, glow, state)

    for _, layer in pairs({ front, back }) do
        layer:call(API.hide, not show)
    end

    -- setupFieldStage (0x788391c) selects Oilwell Basin for ST405.
    if show then
        view:call(API.play_frame, terrain.icon_frame)
    end
end

local function page_emblem(page)
    field_emblem(core.find_control(page:call(API.field_info), "PNL_01_fieldBg1"), page:call(API.stage_view), header)
end

local function quest_emblem(kind, parts, view, state)
    local info = sdk.find_type_definition(kind):get_method(API.field_path):call(nil)
    local path = sdk.find_type_definition("via.gui.GUIPath"):get_method(API.path_name):call(nil, info:call(API.field_panel))
    field_emblem(parts:get_field("_Control"):call(API.find, path, sdk.typeof("via.gui.Panel")), view, state)
end

local function tile_emblem(item)
    local icon = core.find_control(item, "PNL_window00/tex_stageicon")
    local sheet = icon and icon:call(API.uv)
    if sheet and sheet:call(API.resource_path):lower() == TILES then
        icon:call(API.set_uv_pattern, TILE_ICON)
    end
end

local function card_emblem(owner)
    local normal, glow = owner:get_field("_StageIconTexture"), owner:get_field("_StageIconGlowTexture")
    local host = sdk.find_type_definition("app.IconUtil"):get_method(API.stage_icon):call(nil, HOST)
    if normal and normal:call(API.uv_pattern) == host then
        set_emblem(normal, glow, card)
    else
        clear_emblems(card)
    end
end

local function hide(state, closing)
    if state.link:call(API.index) == SKY then
        -- A delayed selection callback can reopen the origin's Environment Overview.
        state.link:call(API.select, closing and NO_SUMMARY or state.previous)
    end

    state.link:call(API.selectable, SKY, false)
    state.grid:call(API.hit, false)
    state.grid:call(API.visible, false)

    if state.part then
        state.part:call(API.show, false)
        state.owner:get_field("_FluentInputCtrl"):call(API.can_select, state.part:call(API.item), false)
    end
end

local function close(closing)
    if not menu then
        return
    end

    local state = menu
    menu = nil
    clear_emblems(header)
    light.overview(false)

    if state.parts then
        if core.same(state.data:get_field("_MapLinkData"), links) then
            state.data:set_field("_MapLinkData", state.original)
        end

        core.guard("Eyrie marker", hide, state, closing)

        if core.same(state.owner:get_field("_StagePartsList"), state.parts) then
            state.owner:set_field("_StagePartsList", state.base)
        end
    end

    release(state)
end

local function disable(closing)
    close(closing)
    drop_quest()
    header_phase = nil
    clear_emblems(header)

    if visit then
        clear_emblems(visit)
    end

    if links then
        links:release()
    end

    links = nil
    atlas = nil
end

function map.end_session()
    disable(true)
end

local function prefetch()
    links = false
    atlas = core.resource("via.uvsequence.UVSequenceResource", ROOT .. "stageicon.uvs")
    local data = sdk.create_userdata("app.user_data.MapLinkData", ROOT .. "maplinkdata.user")
    if data then
        links = data:add_ref()
    end
end

local function marker_weather(state, part)
    state.live_weather = travel.active()
    local phase = light.map_phase()
    if state.phase ~= phase then
        part:call(API.env_icon, phase)
        local panel = part:get_field("_EnvironmentIconPNL")
        if panel then
            panel:call(API.hide, false)
        end

        state.phase = phase
    end
end

local function marker(state)
    local part = hold(state, sdk.create_instance("app.GUI060009.cStageParts", true))
    part:call(API.make, HOST, state.grid, nil)
    part:call(API.icon, false)
    part:call(API.show, true)

    local normal = part:get_field("_StageIconTex")
    local glow = part:get_field("_StageIconGlowTex")
    local show = core.guard("Eyrie map icon", set_emblem, normal, glow)

    for _, icon in pairs({ normal, glow }) do
        icon:call(API.hide, not show)
    end

    marker_weather(state, part)
    local mission = part:get_field("_MissionIconPNL")
    if mission then
        mission:call(API.hide, true)
    end

    local events = part:get_field("_EventVisiblePNLs")
    for i = 0, refs.length(events) - 1 do
        local icon = refs.entry(events, i)
        if icon then
            icon:call(API.hide, true)
        end
    end

    state.owner:call(API.message, part:get_field("_StageNameTxt"), guid(NAME), nil)
    return part
end

local function overview(state, selected)
    if selected and state.overview then
        return true
    end

    if selected and not state.names then
        stage_names(state)
    elseif not selected then
        clear_emblems(header)
    end

    state.overview = selected
    light.overview(selected)
    return selected
end

local function open(state)
    if state.previous == nil then
        state.previous = state.link:call(API.index)
    end

    -- onCheckFsgInput (0x9140d39) waits for the resource before reading its rows.
    local rows = ready:call(nil, links, nil) and links:get_field("_Values")
    if not rows then
        return true
    end

    local owner, link, grid = state.owner, state.link, state.grid
    if refs.length(rows) ~= SKY + 1 or not core.same(owner:get_field("_FluentCtrlLink"), link) then
        return false
    end

    local data = settings()
    local original = data and data:get_field("_MapLinkData")
    local values = original and original:get_field("_Values")
    local base = owner:get_field("_StagePartsList")
    if not base or refs.length(base) ~= SKY or not values or refs.length(values) ~= SKY then
        return false
    end

    state.data = hold(state, data)
    state.base = hold(state, base)
    state.original = hold(state, original)
    state.parts = hold(state, refs.array("app.GUI060009.cStageParts", SKY + 1))

    state.part = marker(state)

    for i = 0, SKY - 1 do
        state.parts:call("Set", i, refs.entry(base, i))
    end

    state.parts:call("Set", SKY, state.part)
    -- onCheckFsgInput indexes the parts directly when it follows a link.
    owner:set_field("_StagePartsList", state.parts)
    assert(core.same(owner:get_field("_StagePartsList"), state.parts) and core.same(refs.entry(state.parts, SKY), state.part))
    data:set_field("_MapLinkData", links)
    assert(core.same(data:get_field("_MapLinkData"), links))
    grid:call(API.visible, true)
    grid:call(API.hit, true)
    link:call(API.selectable, SKY, true)

    local input = owner:get_field("_FluentInputCtrl")
    local item = state.part:call(API.item)
    assert(item)
    input:call(API.enabled, item, true)
    input:call(API.can_decide, item, true)
    input:call(API.can_select, item, true)

    if state.returning and link:call(API.index) == state.previous then
        link:call(API.select, SKY)

        if link:call(API.index) == SKY and not state.overview then
            overview(state, true)
            owner:call(API.summary, SUMMARY_GRID)
        end

        owner:call(API.sync)
    end

    return true
end

local function show_marker()
    if not core.guard("Eyrie map open", open, menu) then
        core.guard("Eyrie map close", close)
    end
end

local function activate(owner)
    close()

    if not core.cfg.enabled and not travel.active() then
        return
    end

    local link = owner:get_field("_FluentCtrlLink")
    local grid = link and link:call(API.grid_count) == SKY + 1 and link:call(API.grid, SKY)
    if not grid then
        return
    end

    if not links then
        prefetch()
    end

    if not links then
        return
    end

    local stage = owner:call(API.start)
    menu = { refs = {}, link = link, grid = grid, returning = travel.active() and (stage == INVALID or stage == HOST) }
    menu.owner = hold(menu, owner)

    if menu.returning then
        owner:call(API.set_start, ST503)
    end

    return true
end

local function decide(owner)
    local gui = sdk.get_managed_singleton("app.GUIManager")
    if not gui or gui:call(API.blocked) or travel.busy() then
        return
    end

    local accepted

    if travel.active() then
        accepted = travel.leave()
    elseif core.cfg.enabled and travel.available() then
        accepted = travel.enter()
    end

    if accepted then
        owner:call(API.request_close, false)
    end
end

function map.update()
    if not core.cfg.enabled and not travel.active() then
        disable()
    elseif links == nil then
        prefetch()
    elseif menu and not menu.part and menu.previous ~= nil then
        show_marker()
    elseif menu and menu.part and (menu.live_weather or travel.active()) then
        core.guard("Eyrie marker weather", marker_weather, menu, menu.part)
    end

    if visit and travel.active() and not travel.busy() and not visit.wind_error then
        if not core.guard("Eyrie updrafts", drafts) then
            visit.wind_error = true
            core.guard("Eyrie clear updrafts", clear_drafts)
        end
    end
end

function map.install_field()
    sdk.hook(sdk.find_type_definition("app.GUI020206"):get_method(API.card), function(args)
        if visit then
            thread.get_hook_storage().card = sdk.to_managed_object(args[2])
        end
    end, function(result)

        local owner = visit and thread.get_hook_storage().card
        if owner then
            core.guard("Eyrie locale card", card_emblem, owner)
        end

        return result
    end)

    local locale = sdk.find_type_definition("app.GUI060000")
    sdk.hook(locale:get_method(API.local_open), function(args)
        if visit and travel.active() then
            thread.get_hook_storage().locale = sdk.to_managed_object(args[2])
        end
    end, function(result)

        local owner = visit and thread.get_hook_storage().locale
        if owner then
            core.guard("Eyrie locale icon", locale_emblem, owner)
        end

        return result
    end)

    sdk.hook(locale:get_method(API.local_destroy), function()
        if visit then
            core.guard("Eyrie locale icon restore", clear_emblems, visit)
        end
    end)

    sdk.hook(sdk.find_type_definition("app.GUI060008"):get_method(API.ground_destroy), function(args)
        if visit and visit.wind and visit.wind.owner:get_address() == sdk.to_int64(args[2]) then
            core.guard("Eyrie updrafts", clear_drafts)
        end
    end)

    -- The radar calls onOpenArea every frame and would save ST405 exploration.
    local util = sdk.find_type_definition("app.GUIUtilApp.MapUtil")
    sdk.hook(util:get_method(API.revealed), revealed)

    sdk.hook(util:get_method(API.reveal), function(args)
        return discovery(args, true)
    end)

    sdk.hook(util:get_method(API.conceal), function(args)
        return discovery(args, false)
    end)

    sdk.hook(sdk.find_type_definition("app.FieldDef"):get_method(API.area), function(args)
        if visit and visit.areas then
            local id = sdk.to_int64(args[2]) & 0xffffffff
            if id >= FIRST_AREA and id <= LAST_AREA then
                return core.guard("Eyrie area", lookup, visit.areas, API.area_find, id, args[3])
            end
        end
    end, resolved)
end

function map.install(callbacks)
    if travel then
        return
    end

    travel = callbacks
    ready = sdk.find_type_definition("via.UserData"):get_method(API.ready)
    local world = sdk.find_type_definition("app.GUI060009")
    local util = sdk.find_type_definition("app.GUIUtilApp.MapUtil")

    for index, method in ipairs({ API.stage_name, API.full_name }) do
        sdk.hook(util:get_method(method), function(args)
            local values = active_names()
            if values and sdk.to_int64(args[2]) & 0xffffffff == HOST then
                return core.guard("Eyrie name", lookup, values, API.name_find, index, args[3])
            end
        end, resolved)
    end

    -- setupFieldStage 0x94a7980 names the field inside this call.
    sdk.hook(sdk.find_type_definition("app.GUI060102PartsQuest"):get_method(API.quest_page), function(args)
        local view = sdk.to_managed_object(args[3])
        listed = view ~= nil and travel.lists(view:call(API.quest_id))
        thread.get_hook_storage().parts = listed and sdk.to_managed_object(args[2])
        camp.label(listed)

        if not listed then
            clear_emblems(board)
        end
    end, function(ret)

        listed = nil

        local parts = thread.get_hook_storage().parts
        if parts then
            core.guard("Eyrie quest icon", quest_emblem, "app.GUI060102PartsQuest", parts, parts:call(API.stage_view), board)
        end

        return ret
    end)

    local active = sdk.find_type_definition("app.GUI050000PrevQuestParts")
    sdk.hook(active:get_method(API.active_page), function(args)
        local data = sdk.to_managed_object(args[3])
        listed = data ~= nil and travel.lists(data:call(API.active_id))
        thread.get_hook_storage().active = listed and sdk.to_managed_object(args[2])

        if not listed then
            clear_emblems(counter)
        end
    end, function(ret)

        listed = nil

        local parts = thread.get_hook_storage().active
        if parts then
            core.guard("Eyrie active quest icon", quest_emblem, "app.GUI050000PrevQuestParts", parts,
                parts:get_field("_StageViewChangeParam"), counter)
        end

        return ret
    end)

    sdk.hook(active:get_method(API.active_close), function()
        clear_emblems(counter)
    end)

    sdk.hook(sdk.find_type_definition("app.GUI050000QuestListParts.cQuestItemUpdater"):get_method(API.quest_tile), function(args)
        local view = sdk.to_managed_object(args[4])
        if view and travel.lists(view:call(API.quest_id)) then
            thread.get_hook_storage().tile = sdk.to_managed_object(args[3])
        end
    end, function(ret)

        local item = thread.get_hook_storage().tile
        if item then
            core.guard("Eyrie tile icon", tile_emblem, item)
        end

        return ret
    end)

    sdk.hook(sdk.find_type_definition("app.MessageUtil"):get_method(API.weather_name), function(args)
        local values = active_names()
        if values then
            core.guard("Eyrie weather name", environment_name, args, values)
        end
    end, function(result)

        local saved = active_names() and thread.get_hook_storage()
        if saved and saved.values and result and sdk.to_int64(result) ~= 0 then
            core.guard("Eyrie weather text", function()
                saved.values:call(API.name_find, saved.key, result)
            end)
        end

        return result
    end)

    -- WORLD_MAP_STAGE ends at ST503. Route the panel through a valid summary row.
    sdk.hook(world:get_method(API.changed), function(args)
        local selected = sdk.to_int64(args[4]) & 0xffffffff == SKY
        local show = menu and menu.part and (selected or menu.overview or header.emblems)
            and menu.owner:get_address() == sdk.to_int64(args[2])
            and core.guard("Eyrie overview", overview, menu, selected)

        if selected then
            args[4] = sdk.to_ptr(show and SUMMARY_GRID or NO_SUMMARY)
        end
    end)

    local panel = sdk.find_type_definition("app.GUI060102")
    sdk.hook(panel:get_method(API.page_close), function()
        clear_emblems(board)
        camp.label(false)

        if header.emblems then
            core.guard("Eyrie header restore", clear_emblems, header)
        end
    end)

    sdk.hook(panel:get_method(API.target), function(args)
        if menu and menu.overview and sdk.to_int64(args[3]) & 0xffffffff == SUMMARY_STAGE
            and menu.link:call(API.index) == SKY and sdk.to_managed_object(args[2]):call(API.source) == WORLD then
            args[3] = sdk.to_ptr(HOST)
        end
    end)

    -- setSummaryInfo reads the cached weather when building the pages (0x5972312).
    sdk.hook(panel:get_method(API.environment_info), function(args)
        if menu and menu.overview and not travel.active() and core.cfg.enabled then
            thread.get_hook_storage().panel = sdk.to_managed_object(args[2])
        end
    end, function(result)

        local owner = menu and menu.overview and thread.get_hook_storage().panel
        if owner then
            core.guard("Eyrie preview weather", preview_weather, owner)
        end

        return result
    end)

    local page = sdk.find_type_definition("app.cGUIPartsGUI060102PageSummaryBase")
    local forecast = sdk.find_type_definition("app.GUI060102PartsForcastSummary")
    weather_header(page:get_method(API.field_env))
    weather_header(forecast:get_method(API.forecast_env))

    sdk.hook(page:get_method(API.field_time), function(args)
        if menu and menu.overview then
            core.guard("Eyrie overview time", preview_time, args, false)
        end
    end)

    sdk.hook(forecast:get_method(API.forecast_time), function(args)
        if menu and menu.overview then
            core.guard("Eyrie forecast time", preview_time, args, true)
        end
    end)

    sdk.hook(page:get_method(API.field_stage), function(args)
        if not header.emblems and not map.has_overview() then
            return
        end

        local target = core.guard("Eyrie map header", header_page, args)
        thread.get_hook_storage().field_page = target

        if not target and header.emblems then
            core.guard("Eyrie header restore", clear_emblems, header)
        end
    end, function(result)

        local target = map.has_overview() and thread.get_hook_storage().field_page
        if target then
            core.guard("Eyrie overview icon", page_emblem, target)
        end

        return result
    end)

    sdk.hook(world:get_method(API.decide), function(args)
        local owner = sdk.to_managed_object(args[2])
        local link = owner:get_field("_FluentCtrlLink")
        if link and link:call(API.index) == SKY then
            if menu and menu.part and core.same(menu.owner, owner) then
                core.guard("Eyrie travel", decide, owner)
            end

            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    sdk.hook(world:get_method(API.close), function(args)
        if menu and menu.owner:get_address() == sdk.to_int64(args[2]) then
            core.guard("Eyrie map close", close, true)
        end
    end)

    sdk.hook(world:get_method(API.active), function(args)
        if not core.guard("Eyrie map open", activate, sdk.to_managed_object(args[2])) and menu then
            core.guard("Eyrie map close", close)
        end
    end, function(ret)

        if menu then
            show_marker()
        end

        return ret
    end)

    re.on_script_reset(function()
        core.guard("Eyrie map close", disable)
        core.guard("Eyrie map reset", restore)
    end)
end

return map

