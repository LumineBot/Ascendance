local core = require("ascendance.core")
local refs = require("ascendance.eyrie.refs")
local data = require("ascendance.eyrie.data.eyrie").camp
local camp = {}

local API = core.api {
    current = { "app.MasterFieldManager", "get_CurrentStage()" },
    loaded = { "app.MasterFieldManager", "isLoadedCurrentStage()" },
    activate = { "app.MasterFieldManager", "requestSwitchFolderActive(app.SWITCH_SLOT, System.Int32)" },
    deactivate = { "app.MasterFieldManager", "requestSwitchFolderDeactive(app.SWITCH_SLOT)" },
    settings = { "app.VariousDataManager", "get_Setting()" },
    finder = { "app.GimmickManager", "get_FindGimmick()" },
    points = { "app.cFindGimmick", "getGimmicktListID(app.GimmickDef.ID)" },
    count = { "System.Collections.Generic.List`1<app.GimmickBaseApp>", "get_Count()" },
    point = { "System.Collections.Generic.List`1<app.GimmickBaseApp>", "get_Item(System.Int32)" },
    camp_start = { "app.Gm800", "doStartEnd()" },
    params = { "app.Gm800", "get_AaaUniqueParam()" },
    point_id = { "app.GimmickBaseApp", "get_ID()" },
    asset = { "app.GimmickBaseApp", "get_AssetHolder()" },
    context = { "app.GimmickBaseApp", "get_ContextHolder()" },
    valid = { "app.cGameContextHolder", "get_Valid()" },
    entity = { "app.cGameContextHolder", "get_Object()" },
    live = { "via.GameObject", "get_Valid()" },
    gimmick = { "app.cGimmickContextHolder", "get_Gimmick()" },
    gm_id = { "app.cGimmickContext", "get_GmID()" },
    area = { "app.cGimmickContext", "get_FieldAreaInfo()" },
    set_area = { "app.cGimmickContext", "set_FieldAreaInfo(app.cFieldAreaInfo)" },
    field = { "app.cFieldAreaInfo", ".ctor()" },
    hit = { "app.cFieldAreaInfo", "onHitStageID(app.FieldDef.STAGE)" },
    number = { "app.cFieldAreaInfo", "setMapAreaNum(System.Int32)" },
    floor = { "app.cFieldAreaInfo", "setCommonAreaFloor(System.Int32)" },
    apply = { "app.cFieldAreaInfo", "updateAreaInfo()" },
    point_stage = { "app.user_data.Gm800_AaaUniqueParam", "get_Stage()" },
    point_number = { "app.user_data.Gm800_AaaUniqueParam", "get_AreaNum()" },
    point_floor = { "app.user_data.Gm800_AaaUniqueParam", "get_FloorNum()" },
    fast = { "app.cGUIBeaconGimmick", "isEnableFastTravel(System.Boolean)" },
    beacon = { "app.cGUIBeaconGimmick", "get_ContextHolder()" },
    names = { "app.VariousDataManager", "createNpcNameDataIndexCache()" },
    enums = { "app.user_data.VariousDataManagerSetting", "get_NpcEnum()" },
    max = { "ace.user_data.EnumMaker", "get_EnumMax()" },
    slot = { "ace.user_data.EnumMaker", "getEnumValue(System.Int32)" },
    fixed = { "ace.user_data.EnumMaker", "getFixedID(System.Int32)" },
    npc_id = { "app.user_data.NpcPackageList.cData", "get_EnumFixedID()" },
    package = { "app.user_data.NpcPackageList.cData", "get_PackagePrefab()" },
    personal = { "app.user_data.NpcPackageList.cData", "get_Resident()" },
    character = { "app.user_data.NpcResidentPackage", "get_PersonalData()" },
    lend = { "System.Collections.Generic.Dictionary`2<System.Int32,app.NpcDef.ID>", "set_Item(System.Int32, app.NpcDef.ID)" },
    lent = { "System.Collections.Generic.Dictionary`2<System.Int32,app.NpcDef.ID>", "ContainsKey(System.Int32)" },
    lender = { "System.Collections.Generic.Dictionary`2<System.Int32,app.NpcDef.ID>", "get_Item(System.Int32)" },
    recall = { "System.Collections.Generic.Dictionary`2<System.Int32,app.NpcDef.ID>", "Remove(System.Int32)" },
    roles = { "System.Collections.Generic.Dictionary`2<System.Int32,System.Int32>", ".ctor()" },
    role = { "System.Collections.Generic.Dictionary`2<System.Int32,System.Int32>", "Add(System.Int32, System.Int32)" },
    role_count = { "System.Collections.Generic.Dictionary`2<System.Int32,System.Int32>", "get_Count()" },
    has_role = { "System.Collections.Generic.Dictionary`2<System.Int32,System.Int32>", "ContainsKey(System.Int32)" },
    actor = { "System.Collections.Generic.Dictionary`2<System.Int32,System.Int32>", "get_Item(System.Int32)" },
    drop_role = { "System.Collections.Generic.Dictionary`2<System.Int32,System.Int32>", "Remove(System.Int32)" },
    talk_load = { "app.DialogueResourceManager", "requestLoadDialogueList_NpcID(app.NpcDef.ID, System.Action`1<System.Int32>)" },
    talk_unload = { "app.DialogueResourceManager", "requestUnLoadDialogueList_NpcID(app.NpcDef.ID)" },
    talk_loaded = { "app.DialogueResourceManager", "isLoaded(app.NpcDef.ID)" },
    talk_refresh = { "app.NpcManager", "requestDialogueUpdate(app.NpcDef.ID)" },
    talk_queue = { "System.Collections.Generic.List`1<app.DialogueManager.cRequestLoadQuery>", "get_Count()" },
    present = { "app.NpcManager", "findNpcInfo_NpcId(System.Int32)" },
    talk = { "app.cDialogueSituationRequestAbsorber.RequestData", "createRequestData(app.DialogueDef.DialogueID, app.DialogueAISituation.TYPE, System.Single, System.Boolean, app.DialogueDef.DialogueID, app.DialogueDef.DialogueID)" },
    talk_data = { "app.cDialogueSituationRequestAbsorber.RequestData", "get_ReqData()" },
    talk_setting = { "app.cDialogueSituationRequestAbsorber.RequestData", "get_Setting()" },
    talk_roles = { "app.DialogueManager.cDialogueReqData", "get_DynamicNpcDict()" },
    set_talk_roles = { "app.DialogueManager.cDialogueReqData", "set_DynamicNpcDict(System.Collections.Generic.Dictionary`2<System.Int32,System.Int32>)" },
    catalog = { "app.NpcManager", "get_Catalog()" },
    base = { "app.NpcManager", "get_BaseCampScene()" },
    groups = { "app.NpcManager", "get_GroupAI()" },
    group = { "app.cNpcGroupAIHolder", "getGroupAI(app.NpcDef.GROUP_AI_TYPE)" },
    sale = { "app.cBaseCampSceneHolder", "get_IsSale()" },
    wandering = { "app.cBaseCampSceneHolder", "get_CurrentWandering()" },
    flag = { "app.MissionUtil", "isEnableSyncStoryPackingFlag(app.StoryPackageFlag.TYPE_Fixed, System.Int32)" },
    random = { "via.random", "genU32()" },
    probability = { "via.random", "genF32()" },
    add = { "app.cNpcCatalogHolder", "addNpcPackagePrefab(System.Int32, app.user_data.NpcPackageList.cData)" },
    remove = { "app.cNpcCatalogHolder", "removeNpcPackagePrefab(System.Int32)" },
    has_prefab = { "System.Collections.Generic.Dictionary`2<System.Int32,via.Prefab>", "ContainsKey(System.Int32)" },
    has_resident = { "System.Collections.Generic.Dictionary`2<System.Int32,app.user_data.NpcResidentPackage>", "ContainsKey(System.Int32)" },
    prefab = { "System.Collections.Generic.Dictionary`2<System.Int32,via.Prefab>", "get_Item(System.Int32)" },
    resident = { "System.Collections.Generic.Dictionary`2<System.Int32,app.user_data.NpcResidentPackage>", "get_Item(System.Int32)" },
    runtime = { "app.NpcGroupAIManagerBase", "get_RuntimeCastingList()" },
    set_runtime = { "app.NpcGroupAIManagerBase", "set_RuntimeCastingList(app.cNpcRuntimeCastingPackageList[])" },
    register = { "app.NpcGroupAIManagerBase", "registerCastingPackageList(app.NpcGroupAIDef.CASTING_OVERWRITE_LAYER, app.user_data.NpcCastingPackageList, app.user_data.NpcMediatorKeyList)" },
    unregister = { "app.NpcGroupAIManagerBase", "unregisterCastingPackageList(app.NpcGroupAIDef.CASTING_OVERWRITE_LAYER, app.user_data.NpcCastingPackageList, app.user_data.NpcMediatorKeyList, System.Boolean, System.Boolean)" },
    changed = { "app.NpcGroupAIManagerBase", "notifyCastingPackageChanged()" },
    events = { "app.mcNpcGroupAIEventController", "build(app.user_data.NpcGroupAIEventData)" },
    start = { "app.NpcGroupAIManagerBase", "stageLoadStart(app.FieldDef.STAGE)" },
    stop = { "app.NpcGroupAIManagerBase", "stageUnloadStart(app.FieldDef.STAGE)" },
    object = { "via.Component", "get_GameObject()" },
    story = { "app.user_data.NpcContextLayoutData.cData", "getLayoutData(app.FieldDef.STAGE)" },
    transform = { "via.GameObject", "get_Transform()" },
    position = { "via.Transform", "get_Position()" },
    move = { "via.Transform", "set_Position(via.vec3)" },
    loading = { "app.NpcManager", "evStageLoadStart(app.FieldDef.STAGE)" },
    arrived = { "app.NpcManager", "evStageLoadEnd(app.FieldDef.STAGE)" },
    unloading = { "app.NpcManager", "evStageUnloadStart(app.FieldDef.STAGE)" },
    text = { "app.GimmickDef", "TextData(app.GimmickDef.ID)" },
    basic = { "app.GimmickDef", "Data(app.GimmickDef.ID)" },
}

local HOST = core.enum("app.FieldDef.STAGE", "ST405")
local BASE = core.enum("app.GimmickDef.ID", "GM800_011_00")
local POINTS = { BASE, core.enum("app.GimmickDef.ID", "GM800_011_01"), core.enum("app.GimmickDef.ID", "GM800_011_02") }
-- Shares its text and map icon with ST106's GM800_012_00 (gimmicktextdata_mr, gimmickbasicdata_mr).
local TITLED = core.enum("app.GimmickDef.ID", "GM800_004_00")
local LABEL = { { "text", "_Name", 4 }, { "text", "_Explain", 4 }, { "basic", "_MapIconType", 1 } }
local FIRST = core.enum("app.FieldDef.STAGE", "ST101")
local GROUP = core.enum("app.NpcDef.GROUP_AI_TYPE", "ST201")
local DEFAULT = core.enum("app.NpcGroupAIDef.CASTING_OVERWRITE_LAYER", "DEFAULT")
local EX = core.enum("app.StoryPackageFlag.TYPE_Fixed", "STORY_000669")
local WANDERING = core.enum("app.StoryPackageFlag.TYPE_Fixed", "STORY_000757")
local ROOT = "Ascendance/Skybound/"
local CAST = "GameDesign/NPC/Data/Casting/_PackageList/NpcCastingPackageList_st206.user"
local EVENTS = "GameDesign/NPC/Data/GroupAIEvent/st206/_Desire/GroupAI_st206_EventData.user"
local SHOP = core.enum("app.FacilityDef.ID_Fixed", "ITEM_SHOP")

-- The beta ships no dialogue for the camp's shop and Support Desk. They borrow the Grand Hub pair's through
-- app.DialogueNpcIdRecycleConvert (0x7589290), as the base game's tent carpenters do.
local STAFF = {
    {
        id = 28981,
        owner = core.enum("app.NpcDef.ID", "NPC112_01_004"),
        fixed = core.enum("app.NpcDef.ID_Fixed", "NPC112_01_004"),
        shop = true,
    },
    {
        id = 14103,
        owner = core.enum("app.NpcDef.ID", "NPC310_01_007"),
        fixed = core.enum("app.NpcDef.ID_Fixed", "NPC310_01_007"),
    },
}

local travel, visit, site, label

local hold = refs.hold

local release = refs.release

local function owned(state, entry)
    local slot = entry.slot
    return state.prefabs:call(API.has_prefab, slot) and state.residents:call(API.has_resident, slot)
        and core.same(state.prefabs:call(API.prefab, slot), entry.prefab)
        and core.same(state.residents:call(API.resident, slot), entry.resident)
end

-- NPC112_26_003 stands at st106BC_ItemShop with no facility. INVALID is one shared object.
local function stock(state, resident)
    local personal = hold(state, resident:call(API.character))
    local id = hold(state, sdk.create_instance("app.FacilityDef.ID_Serializable", true))
    id:set_field("_Value", SHOP)
    state.shop = { personal = personal, old = hold(state, personal:get_field("_FacilityID")), id = id }
    personal:set_field("_FacilityID", id)
    assert(core.same(personal:get_field("_FacilityID"), id))
end

local function catalog(state, manager)
    local settings = hold(state, manager:call(API.settings))
    local enums = hold(state, settings:call(API.enums))
    local base = hold(state, enums:get_field("_NpcID"))
    local ids = hold(state, sdk.create_userdata("ace.user_data.EnumMaker", ROOT .. "npcid.user"))
    local list = hold(state, sdk.create_userdata("app.user_data.NpcPackageList", ROOT .. "npcpackagelist.user"))
    local values = list:get_field("_DataList")
    assert(refs.length(values) == #data.slots and ids:call(API.max) == base:call(API.max))

    local slots = {}

    for _, row in ipairs(data.slots) do
        assert(ids:call(API.slot, row.id) == row.slot and ids:call(API.fixed, row.slot) == row.id)
        slots[row.id] = row.slot
    end

    state.catalog = hold(state, state.npcs:call(API.catalog))
    state.prefabs = hold(state, state.catalog:get_field("_NpcPackagePrefabDict"))
    state.residents = hold(state, state.catalog:get_field("_NpcResidentPackageDict"))
    state.settings, state.enums, state.base, state.ids = settings, enums, base, ids
    state.names = hold(state, settings:get_field("NpcNameDataIndexCache"))

    for i = 0, refs.length(values) - 1 do
        local row = refs.entry(values, i)
        local slot = assert(slots[row:call(API.npc_id)])
        assert(not state.prefabs:call(API.has_prefab, slot) and not state.residents:call(API.has_resident, slot))

        local entry = {
            slot = slot,
            prefab = hold(state, row:call(API.package)),
            resident = hold(state, row:call(API.personal)),
        }

        state.entries[#state.entries + 1] = entry
        state.catalog:call(API.add, slot, row)
        assert(owned(state, entry))

        for _, staff in ipairs(STAFF) do
            if staff.id == row:call(API.npc_id) then
                staff.slot = slot

                if staff.shop then
                    core.guard("Eyrie camp staff", stock, state, entry.resident)
                end
            end
        end
    end

    enums:set_field("_NpcID", ids)
    assert(core.same(enums:get_field("_NpcID"), ids))
    manager:call(API.names)
    state.cache = hold(state, settings:get_field("NpcNameDataIndexCache"))
end

local function uninstall(state)
    if state.cache and core.same(state.settings:get_field("NpcNameDataIndexCache"), state.cache) then
        state.settings:set_field("NpcNameDataIndexCache", state.names)
    end

    if state.ids and core.same(state.enums:get_field("_NpcID"), state.ids) then
        state.enums:set_field("_NpcID", state.base)
    end

    for _, entry in ipairs(state.entries) do
        if owned(state, entry) then
            state.catalog:call(API.remove, entry.slot)
        end
    end

    local shop = state.shop
    if shop and core.same(shop.personal:get_field("_FacilityID"), shop.id) then
        shop.personal:set_field("_FacilityID", shop.old)
    end
end

local function choose(state)
    local flags = sdk.find_type_definition("app.MissionUtil"):get_method(API.flag)
    local random = sdk.find_type_definition("via.random")
    local roll = random:get_method(API.random)

    local function pick(t)
        return (roll:call(nil) & 0xffffffff) % #t + 1
    end

    -- cBaseCampSceneHolder.decideLotGroup0Stage, lotMainGroup and lotMobRandom.
    if not site or roll:call(nil) & 1 == 1 then
        site = data.sites[pick(data.sites)]
    end

    local ex = flags:call(nil, EX, -1)
    local options = {}

    for i, group in ipairs(data.groups) do
        if i > 1 or not ex then
            options[#options + 1] = group
        end
    end

    local selected = site == data.sky and data.groups[1] or options[pick(options)]
    local mobs = {}

    for _, group in ipairs(data.groups) do
        if group.mob and group ~= selected then
            mobs[#mobs + 1] = group.mob
        end
    end

    state.team = hold(state, sdk.create_userdata("app.user_data.NpcCastingPackageList", selected.casting))
    state.variant = selected.variant
    state.mob = {}

    for _ = 1, data.mobs do
        local index = pick(mobs)
        state.mob[table.remove(mobs, index)] = true
    end

    local base = state.npcs:call(API.base)
    state.wandering = ex and flags:call(nil, WANDERING, -1) and not base:call(API.wandering)
        and random:get_method(API.probability):call(nil) * 100 < data.wandering
end

local function place(state)
    local fields = sdk.get_managed_singleton("app.MasterFieldManager")

    local function slot(area, index, variant)
        local key = ValueType.new(sdk.find_type_definition("app.SWITCH_SLOT"))
        key:write_dword(0, HOST)
        key:write_dword(4, area)
        key:write_dword(8, index)

        if variant then
            fields:call(API.activate, key, variant)
        else
            fields:call(API.deactivate, key)
        end
    end

    for _, row in ipairs(data.scenery) do
        slot(table.unpack(row))
    end

    if not state.ai then
        state.arrived = true
        return
    end

    slot(30, 1, state.variant)
    slot(30, 2, state.variant)
    slot(30, 3, state.npcs:call(API.base):call(API.sale) and 0)

    for _, group in ipairs(data.groups) do
        if group.mob then
            slot(30, group.mob, state.mob[group.mob] and 0)
        end
    end

    slot(30, 17, state.wandering and 0)
    state.arrived = true
end

local function setup(state)
    local ai = state.ai
    local group = hold(ai, state.npcs:call(API.groups):call(API.group, GROUP))
    ai.transform = hold(ai, group:call(API.object):call(API.transform))
    ai.old = hold(ai, group:call(API.runtime))
    ai.runtime = hold(ai, refs.array("app.cNpcRuntimeCastingPackageList", refs.length(ai.old)))
    ai.center = group:get_field("_CenterPos")
    ai.range = group:get_field("_InstantiateRange")
    ai.release = group:get_field("_InstantiateRange_Delete")
    ai.position = ai.transform:call(API.position)
    ai.group = group

    local events = group:get_field("_MiniComponents"):get_field("<EventCtrl>k__BackingField")
    local original = events and events:get_type_definition():is_a("app.mcNpcGroupAIEventController")
        and events:get_field("_EventUpdaters")
    if original then
        ai.events = hold(ai, events)
        ai.original = hold(ai, original)
        -- registerStageResource (0xaf7fcf0) uses the same BC desire pack as ST201.
        events:call(API.events, state.event_data)
        ai.updaters = hold(ai, events:get_field("_EventUpdaters"))
        assert(not core.same(ai.updaters, original))
    end

    local center = Vector3f.new(table.unpack(data.center))
    group:set_field("_CenterPos", center)
    group:set_field("_InstantiateRange", data.range)
    group:set_field("_InstantiateRange_Delete", data.release)
    ai.transform:call(API.move, center)
    group:call(API.set_runtime, ai.runtime)
    assert(core.same(group:call(API.runtime), ai.runtime))
    group:call(API.register, DEFAULT, state.cast, nil)
    ai.cast = state.cast
    group:call(API.register, DEFAULT, state.team, nil)
    ai.team = state.team
    assert(refs.entry(ai.runtime, DEFAULT))
    group:call(API.start, HOST)
    ai.started = true
    return true
end

local function lend(ai)
    local recycle = sdk.find_type_definition("app.DialogueNpcIdRecycleConvert"):get_field("_NpcIdFromNpcId"):get_data(nil)
    local lists = sdk.get_managed_singleton("app.DialogueResourceManager")
    if not recycle or not lists then
        return
    end

    local talk = { recycle = hold(ai, recycle), lists = hold(ai, lists), roles = {} }
    ai.talk = talk

    for _, staff in ipairs(STAFF) do
        assert(staff.slot, "missing camp staff")
        -- One dictionary per owner: the base game only clears the ended dialogue's actors (0x7ce32f0).
        local roles = hold(ai, sdk.create_instance("System.Collections.Generic.Dictionary`2<System.Int32,System.Int32>"))
        roles:call(API.roles)
        roles:call(API.role, staff.owner, staff.slot)
        talk.roles[staff.fixed & 0xffffffff] = roles
        recycle:call(API.lend, staff.slot, staff.owner)
    end
end

-- isLoaded (0x6a17bd0) is true before the settings register (updateLoad 0x606b1f0) and with no request at all.
-- A request made while the owner is still present does nothing, so it is repeated.
local function loading(state, talk)
    local ready = true
    talk.asked = true

    for _, staff in ipairs(STAFF) do
        talk.lists:call(API.talk_load, staff.owner, nil)
        ready = ready and talk.lists:call(API.talk_loaded, staff.owner)
    end

    local manager = sdk.get_managed_singleton("app.DialogueManager")
    local queue = manager and manager:get_field("_LoadingQueryList")
    if not ready or not queue or queue:call(API.talk_queue) > 0 then
        return true
    end

    for _, staff in ipairs(STAFF) do
        state.npcs:call(API.talk_refresh, staff.slot)
    end

    return false
end

-- addRequestDynamicNpcChange (0x497f740) is createRequestData, this dictionary, then addRequestCore.
local function recast(talk, row)
    local setting = row:call(API.talk_setting)
    local owner = setting and setting:get_field("_BeginNpcId")
    local roles = owner and talk.roles[owner:get_field("_Value") & 0xffffffff]
    local request = roles and row:call(API.talk_data)
    if not request then
        return
    end

    local cast = request:call(API.talk_roles)
    if not cast or cast:call(API.role_count) == 0 then
        request:call(API.set_talk_roles, roles)
    end
end

local function retire(talk, staff, cast, npcs)
    if talk.recycle:call(API.lent, staff.slot) and talk.recycle:call(API.lender, staff.slot) == staff.owner then
        talk.recycle:call(API.recall, staff.slot)
    end

    -- A pair left here would send the Grand Hub NPC's menu to this camp.
    if cast and cast:call(API.has_role, staff.fixed) and cast:call(API.actor, staff.fixed) == staff.id then
        cast:call(API.drop_role, staff.fixed)
    end

    -- The unload is not counted: an owner that is present keeps its list.
    if talk.asked and not npcs:call(API.present, staff.owner) then
        talk.lists:call(API.talk_unload, staff.owner)
    end
end

local function withdraw(state, talk)
    local manager = sdk.get_managed_singleton("app.DialogueManager")
    local converter = manager and manager:get_field("_NpcIdConverter")
    local cast = converter and converter:get_field("_DynamicNpcFixedIdConvertDict")

    for _, staff in ipairs(STAFF) do
        core.guard("Eyrie camp staff", retire, talk, staff, cast, state.npcs)
    end
end

local function restore_group(ai)
    local group = ai.group

    if ai.started then
        core.guard("Eyrie camp stop", group.call, group, API.stop, HOST)
    end

    if core.same(group:call(API.runtime), ai.runtime) then
        if ai.team then
            core.guard("Eyrie team release", group.call, group, API.unregister, DEFAULT, ai.team, nil, true, true)
        end

        if ai.cast then
            core.guard("Eyrie cast release", group.call, group, API.unregister, DEFAULT, ai.cast, nil, true, true)
        end

        group:call(API.set_runtime, ai.old)
        core.guard("Eyrie cast restore", group.call, group, API.changed)
    end

    if ai.updaters and core.same(ai.events:get_field("_EventUpdaters"), ai.updaters) then
        ai.events:set_field("_EventUpdaters", ai.original)
    end

    group:set_field("_CenterPos", ai.center)
    group:set_field("_InstantiateRange", ai.range)
    group:set_field("_InstantiateRange_Delete", ai.release)
    ai.transform:call(API.move, ai.position)
end

local function stop(state)
    local ai = state.ai
    if ai then
        state.ai = nil

        if ai.talk then
            core.guard("Eyrie camp staff", withdraw, state, ai.talk)
        end

        if ai.group then
            core.guard("Eyrie camp release", restore_group, ai)
        end

        release(ai)
    end
end

local function start(state)
    if state.ai or state.failed then
        return
    end

    state.ai = { refs = {} }

    if core.guard("Eyrie camp start", setup, state) then
        core.guard("Eyrie camp staff", lend, state.ai)
    else
        state.failed = true
        core.guard("Eyrie camp release", stop, state)
    end
end

local function bind_point(state, point, main)
    local asset = point:call(API.asset)
    local holder = point:call(API.context)
    local context = holder and holder:call(API.gimmick)
    if not asset or not context or state.points[holder:get_address()] then
        return
    end

    local params = point:call(API.params)
    local area = context:call(API.area)
    if not params or not area or params:call(API.point_stage) ~= HOST then
        return
    end

    -- Gm800.doStartEnd (0x75c65c0) stores the map location separately.
    local field = hold(state, sdk.create_instance("app.cFieldAreaInfo", true))
    field:call(API.field)

    if main then
        field:call(API.number, state.camp:call(API.point_number))
        field:call(API.floor, state.camp:call(API.point_floor))
        field:call(API.hit, HOST)
        field:call(API.apply)
    end

    state.points[holder:get_address()] = {
        main = main,
        holder = hold(state, holder),
        asset = hold(state, asset),
        params = hold(state, params),
        context = hold(state, context),
        area = hold(state, area),
        field = field,
    }

    asset:set_field("_AaaUniqueParam", state.camp)
    context:call(API.set_area, field)
    assert(core.same(point:call(API.params), state.camp) and core.same(context:call(API.area), field))
end

local function bind_camp(state)
    state.camp = hold(state, sdk.create_userdata("app.user_data.Gm800_AaaUniqueParam", ROOT .. "camppoints.user"))
    assert(state.camp:call(API.point_stage) == HOST)
    local finder = sdk.get_managed_singleton("app.GimmickManager"):call(API.finder)

    for _, id in ipairs(POINTS) do
        local list = finder:call(API.points, id)
        if list then
            for i = 0, list:call(API.count) - 1 do
                bind_point(state, list:call(API.point, i), id == BASE)
            end
        end
    end
end

function camp.destination()
    if not visit then
        return
    end

    for _, entry in pairs(visit.points) do
        local holder = entry.holder
        if entry.main and holder:call(API.valid) and core.same(entry.asset:get_field("_AaaUniqueParam"), visit.camp) then
            local object = holder:call(API.entity)
            if object and object:call(API.live) and core.same(holder:call(API.gimmick), entry.context) and entry.context:call(API.gm_id) == BASE then
                return holder
            end
        end
    end
end

local function release_point(state, entry)
    if core.same(entry.asset:get_field("_AaaUniqueParam"), state.camp) then
        entry.asset:set_field("_AaaUniqueParam", entry.params)
    end

    if core.same(entry.context:call(API.area), entry.field) then
        entry.context:call(API.set_area, entry.area)
    end
end

local function camp_started(point)
    local id = point:call(API.point_id)
    if id == BASE or id == POINTS[2] or id == POINTS[3] then
        bind_point(visit, point, id == BASE)
    end
end

local function alt_point(beacon)
    local holder = beacon:call(API.beacon)
    local entry = holder and visit.points[holder:get_address()]
    return entry and not entry.main
end

local function prepare()
    local state = { refs = {}, entries = {}, points = {} }
    visit = state
    state.npcs = hold(state, sdk.get_managed_singleton("app.NpcManager"))
    state.cast = hold(state, sdk.create_userdata("app.user_data.NpcCastingPackageList", CAST))
    state.event_data = hold(state, sdk.create_userdata("app.user_data.NpcGroupAIEventData", EVENTS))
    choose(state)
    catalog(state, sdk.get_managed_singleton("app.VariousDataManager"))
    bind_camp(state)
    return true
end

local function relabel(state)
    local def = sdk.find_type_definition("app.GimmickDef")

    for _, entry in ipairs(LABEL) do
        local row = def:get_method(API[entry[1]]):call(nil, BASE)
        local source = def:get_method(API[entry[1]]):call(nil, TITLED)
        local at = row:get_type_definition():get_field(entry[2]):get_offset_from_base()
        hold(state, row)

        for k = 0, entry[3] - 1 do
            state.old[#state.old + 1] = { row, at + 4 * k, row:read_dword(at + 4 * k) }
            row:write_dword(at + 4 * k, source:read_dword(at + 4 * k))
        end
    end
end

function camp.label(shown)
    shown = shown or visit ~= nil

    if shown and not label then
        label = { refs = {}, old = {} }
        core.guard("Eyrie camp name", relabel, label)
    elseif not shown and label then
        for _, saved in ipairs(label.old) do
            saved[1]:write_dword(saved[2], saved[3])
        end

        release(label)
        label = nil
    end
end

function camp.end_session()
    site = nil
end

function camp.reset()
    local state = visit
    visit = nil

    if state then
        for _, entry in pairs(state.points) do
            core.guard("Eyrie camp return", release_point, state, entry)
        end

        core.guard("Eyrie camp release", stop, state)
        core.guard("Eyrie catalog release", uninstall, state)
        release(state)
    end

    camp.label(false)
end

function camp.prepare(active)
    if not active then
        camp.reset()
        return true
    end

    if visit or core.guard("Eyrie camp data", prepare) then
        camp.label(true)
        return true
    end

    camp.reset()
    return false
end

local function arrive()
    if visit and not visit.leaving and travel.active() then
        start(visit)
        place(visit)

        if visit.ai and visit.ai.talk then
            visit.ai.talk.waiting = true
        end
    end
end

function camp.update()
    if visit and not visit.arrived and not visit.leaving then
        local fields = sdk.get_managed_singleton("app.MasterFieldManager")
        if fields and fields:call(API.current) == HOST and fields:call(API.loaded) then
            arrive()
        end
    end

    local talk = visit and visit.ai and visit.ai.talk
    if talk and talk.waiting then
        talk.waiting = core.guard("Eyrie camp staff", loading, visit, talk) == true
    end
end

local function leave()
    if visit then
        visit.leaving = true
        visit.arrived, visit.failed = nil, nil
        core.guard("Eyrie camp stop", stop, visit)
    end
end

function camp.install(callbacks)
    if travel then
        return
    end

    travel = callbacks

    -- NpcContextLayoutData1040 adds six ST405 story NPCs outside the stage scene.
    sdk.hook(sdk.find_type_definition("app.user_data.NpcContextLayoutData.cData"):get_method(API.story), function(args)
        if visit and sdk.to_int64(args[3]) & 0xffffffff == HOST then
            thread.get_hook_storage().skybound = true
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(ret)

        return thread.get_hook_storage().skybound and sdk.to_ptr(0) or ret
    end)

    sdk.hook(sdk.find_type_definition("app.Gm800"):get_method(API.camp_start), function(args)
        if visit and visit.camp then
            thread.get_hook_storage().point = sdk.to_managed_object(args[2])
        end
    end, function(ret)

        local point = thread.get_hook_storage().point
        if point and visit and visit.camp then
            core.guard("Eyrie camp arrival", camp_started, point)
        end

        return ret
    end)

    -- The list also accepts points with no visible map beacon.
    sdk.hook(sdk.find_type_definition("app.cGUIBeaconGimmick"):get_method(API.fast), function(args)
        if visit and core.guard("Eyrie camp list", alt_point, sdk.to_managed_object(args[2])) then
            thread.get_hook_storage().blocked = true
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(ret)

        return thread.get_hook_storage().blocked and sdk.to_ptr(0) or ret
    end)

    if API.talk then
        local request = sdk.find_type_definition("app.cDialogueSituationRequestAbsorber.RequestData")
        sdk.hook(request:get_method(API.talk), function() end, function(ret)
            local talk = visit and visit.ai and visit.ai.talk
            local row = talk and sdk.to_managed_object(ret)
            if row then
                core.guard("Eyrie camp talk", recast, talk, row)
            end

            return ret
        end)
    end

    local npc = sdk.find_type_definition("app.NpcManager")
    sdk.hook(npc:get_method(API.loading), function(args)
        if visit and travel.active() then
            local stage = sdk.to_int64(args[3]) & 0xffffffff
            if stage == HOST then
                visit.leaving = false
                start(visit)
            elseif stage == FIRST and visit.ai then
                leave()
            end
        end
    end)

    sdk.hook(npc:get_method(API.arrived), function(args)
        if visit and sdk.to_int64(args[3]) & 0xffffffff == HOST then
            thread.get_hook_storage().skybound = true
        end
    end, function(ret)

        if thread.get_hook_storage().skybound then
            core.guard("Eyrie camp layout", arrive)
        end

        return ret
    end)

    sdk.hook(npc:get_method(API.unloading), function(args)
        if visit and sdk.to_int64(args[3]) & 0xffffffff == HOST then
            leave()
        end
    end)
end

return camp
