local core = require("ascendance.core")
local catalog = require("ascendance.enemy.catalog")
local arrays = require("ascendance.enemy.arrays")
local trace = {}
local installed, active, makeKey, exists, keyType, iconType

local max = core.enum("app.GimmickDef.ID", "MAX")
local enemyKey = core.enum("app.TARGET_ACCESS_KEY.CATEGORY", "ENEMY")
local disable = core.enum("ace.GimmickDef.BASE_STATE", "TO_DISABLE")
local pop = core.enum("app.GimmickDef.POP_TYPE", "POP_NO_RARE")
local gimmick = core.enum("app.GUIAccessIconControl.OBJECT_CATEGORY", "GIMMICK")
local action = core.enum("app.GUIAccessIconControl.OBJECT_CATEGORY", "GIMMICK_ACTION")
local root = "ascendance/teostra/trace/"
local listType = "System.Collections.Generic.List`1<app.GimmickBaseApp>"
local itemType = "System.Collections.Generic.List`1<app.cSendItemInfo>"
local cacheType = "app.cGUI020001DataCacheHolder.GIMMICK_DATA_CACHE"

local methods = {
    has = { "System.Collections.Generic.Dictionary`2<System.Int32,System.Int32>", "ContainsKey(System.Int32)" },
    at = { "System.Collections.Generic.Dictionary`2<System.Int32,System.Int32>", "get_Item(System.Int32)" },
    add = { "System.Collections.Generic.Dictionary`2<System.Int32,System.Int32>", "Add(System.Int32, System.Int32)" },
    remove = { "System.Collections.Generic.Dictionary`2<System.Int32,System.Int32>", "Remove(System.Int32)" },
    init = { "System.Collections.Generic.List`1<app.GimmickBaseApp>", ".ctor()" },
    count = { "System.Collections.Generic.List`1<app.GimmickBaseApp>", "get_Count()" },
    initItems = { "System.Collections.Generic.List`1<app.cSendItemInfo>", ".ctor()" },
    countItems = { "System.Collections.Generic.List`1<app.cSendItemInfo>", "get_Count()" },
    gui = { "app.VariousDataManager", "get_GUI020001DataCacheHolder()" },
    catalog = { "app.GimmickManager", "get_Catalog()" },
    enabled = { "app.cGimmickCatalogHolder", "isEnable(app.GimmickDef.ID)" },
    path = { "via.Prefab", "get_Path()" },
    pop = { "app.user_data.GimmickControlData.cData", "get_PopType()" },
    fixed = { "app.GimmickDef.ID_Serializable", "get_Value()" },
    exists = { "via.gui.message", "isExistGuid(System.Guid)" },
    key = { "app.TargetAccessKeyUtil", "makeTargetAccessKey(app.CharacterBase)" },
    requested = { "app.cContextCreateArg_Gimmick", "get_GmID()" },
    context = { "app.cGimmickContextHolder", "get_Gimmick()" },
    id = { "app.cGimmickContext", "get_GmID()" },
    owner = { "app.cGimmickContext", "get_RequestSetOwnerKey()" },
    source = { "app.cGimmickContext", "get_RequestSetOwnerEmInfo()" },
    species = { "app.cGimmickContext.OwnerEmInfo", "get_ID()" },
    actor = { "app.GimmickBaseApp", "get_ID()" },
    holder = { "app.GimmickBaseApp", "get_ContextHolder()" },
    param = { "app.cGimmickContext", "get_BaseParam()" },
    state = { "ace.cGimmickBaseParam", "get_BaseState()" },
    setState = { "ace.cGimmickBaseParam", "set_BaseState(ace.GimmickDef.BASE_STATE)" },
    change = { "app.GimmickBaseApp", "changeStateApp(ace.GimmickDef.BASE_STATE)" },
    localOnly = { "app.GimmickBaseApp", "setDisableSendSyncPacket(System.Boolean)" },
    panelOwner = { "app.GUI020001PanelParams", "get_MyOwner()" },
    panelID = { "app.GUI020001PanelParams", "get_GimmickID()" },
    panelContext = { "app.GUI020001PanelParams", "get_GimmickContext()" },
    panelCategory = { "app.GUI020001PanelParams", "get_ObjectCategory()" },
    message = { "app.GUIBaseApp", "setMessageApp(via.gui.Text, System.Guid, System.Func`2<System.String,System.String>)" },
    handle = { "app.cGameContextHolder", "get_Handle()" },
    managed = { "app.cGameContextHolder", "get_IsManaged()" },
    destroy = { "app.ContextManager", "requestRemoveContext_Gimmick(app.CONTEXT_HANDLE)" },
}

local api = core.api(methods)

local hooks = {
    icon = { "app.IconUtil", "getGimmickIconSettingData(app.GimmickDef.ID)" },
    guide = { "app.cInteractGuideInsectController", "isGuideInsectEmitBule()" },
    text = { "app.GimmickDef", "TextData(app.GimmickDef.ID)" },
    control = { "app.GimmickDef", "ControlData(app.GimmickDef.ID)" },
    valid = { "app.GimmickDef", "isValid(app.GimmickDef.ID)" },
    reward = { "app.GimmickRewardUtil", "getRewardItemData(app.GimmickDef.ID, app.FieldDef.STAGE, System.Boolean, System.Int32)" },
    extra = { "app.GimmickRewardUtil", "getAddRewardItemData(app.GimmickDef.ID, System.Int32, System.Boolean)" },
    request = { "app.GimmickManager", "requestSetGimmick(app.GimmickDef.ID, via.vec3, via.Quaternion, app.TARGET_ACCESS_KEY, System.Action`1<via.GameObject>, System.Int32, System.Boolean, System.Boolean, System.Boolean, System.Byte, app.ItemDef.ID, System.Nullable`1<via.vec3>)" },
    create = { "app.ContextManager", "createContextHolder_Gimmick(app.cContextCreateArg_Gimmick)" },
    remove = { "app.cGimmickContextHolder", "onDestroy()" },
    save = { "app.cGimmickContextSaver", "isSaveTarget(app.cGimmickContextHolder, System.Boolean, System.Boolean)" },
    success = { "app.Gm030", "successEvent()" },
    name = { "app.GUI020001PanelParams", "setName(via.gui.Text)" },
}

local function same(a, b)
    return a and b and a:get_address() == b:get_address()
end

local function load(s, name, kind, field)
    local user = arrays.retain(s.fields, sdk.create_userdata(kind, root .. name .. ".user"))
    assert(user:get_type_definition():is_a(kind), kind)
    local values = user:get_field(field)
    assert(values and arrays.length(values) == 3, name)

    for n = 1, 3 do
        local value = assert(arrays.entry(values, n - 1))
        assert(value:get_type_definition():is_a(kind .. ".cData"), kind)
        local id = max + n
        local row = s.rows[id]
        local fixed

        if name == "list" then
            assert(value:get_type_definition():is_a("app.user_data.GimmickList.cData"))
            fixed = value:get_field("_GmID"):call(api.fixed)
        else
            fixed = value:get_field("_GimmickId")
        end

        assert(fixed == row.fixed, name)
        row[name] = value
    end
end

local function stage(s)
    local manager = sdk.get_managed_singleton("app.GimmickManager")
    local data = sdk.get_managed_singleton("app.VariousDataManager")
    local settings = data:get_field("_Setting")
    local gui = data:call(api.gui)
    local holder = manager:call(api.catalog)
    local find = manager:get_field("_FindGimmick")
    local rewards = manager:get_field("_GimmickRewardLotsDataCache")
    s.manager, s.holder = manager, holder

    local function grow(owner, field, kind)
        return arrays.grow(s.fields, owner, field, kind, max, max + 4)
    end

    local ids = grow(holder, "_IDList", "app.GimmickDef.ID")
    local prefabs = grow(holder, "_PrefabList", "via.Prefab")
    local lists = grow(find, "_GimmickListID", listType)
    local cache = grow(gui, "GmDataChache", cacheType)
    s.prefabs, s.ids, s.lists = prefabs, ids, lists
    ids[max] = -1
    local columns = {}

    for field, kind in pairs({
        _IsFixInstantiate = "System.Boolean",
        _IsNetActive = "System.Boolean",
        _InstantiateRange = "System.Single",
        _DefalutState = "ace.GimmickDef.BASE_STATE",
        _IsSetSync = "System.Boolean",
        _IsLateJoinSetSync = "System.Boolean",
        _IsResident = "System.Boolean",
        _InstantiateRangeLowMode = "System.Single",
        _IsFadeView = "System.Boolean",
    }) do

        columns[field] = grow(holder, field, kind)
    end

    for _, field in ipairs({ "_NormalInfo", "_AddInfo" }) do
        grow(rewards:get_field(field), "_GetRewardArray", "app.GimmickRewardLotsDataCache.cGetRewardInfo.cRewardInfo")
    end

    for _, field in ipairs({ "GimmickBasicDataIndex", "GimmickTextDataIndex", "GimmickControlDataIndex" }) do
        local values = grow(settings, field, "System.Int32")

        for id = max, max + 3 do
            values[id] = -1
        end
    end

    s.empty = arrays.retain(s.fields, sdk.create_instance(itemType))
    s.empty:call(api.initItems)

    for id, row in pairs(s.rows) do
        local spec = row.list
        assert(not spec:get_field("_IsSetSync") and not spec:get_field("_IsNetActive")
            and not spec:get_field("_IsLateJoinSetSync") and not spec:get_field("_IsResident"), "trace sync")

        assert(not row.control:get_field("_Continuous") and not row.control:get_field("_ContinuousKeepQuest")
            and row.control:get_field("_Life") == 300 and row.control:call(api.pop) == pop, "trace life")

        assert(row.basic:get_type_definition():is_a("app.user_data.GimmickBasicData.cData"))

        assert(row.basic:get_field("_Point") == 0 and not row.basic:get_field("_OtomoPick")
            and not row.basic:get_field("_AdvisorPick") and not row.basic:get_field("_NpcPartnerPick"), "trace rewards")
        local prefab = spec:get_field("_Prefab")
        row.icon = assert(row.basic:get_field("<IconType>k__BackingField"))
        row.color = assert(row.basic:get_field("<IconColor>k__BackingField"))
        row.guide = assert(row.basic:get_field("<GuideTargetType>k__BackingField"))
        assert(row.icon >= 0 and row.guide > 0, "trace presentation")
        local path = "gamedesign/gimmick/_prefab/gm030_" .. (156 + id - max) .. "_00.pfb"
        assert(prefab:call(api.path):lower() == path, path)
        ids[id] = id
        prefabs:call("Set", id, prefab)

        for field, column in pairs(columns) do
            column[id] = spec:get_field(field)
        end

        -- cFindGimmick.add indexes a preconstructed list at 0x9cf6dec.
        local list = sdk.create_instance(listType)
        list:call(api.init)
        lists:call("Set", id, list)
        local entry = ValueType.new(sdk.find_type_definition(cacheType))
        entry:set_field("AccessType", row.basic:get_field("_AccessIconType"))
        cache[id] = entry
        assert(arrays.entry(cache, id):get_field("AccessType") == 2, "trace access")
        row.objects, row.prefab = list, prefab
        row.reward, row.extra = s.empty, s.empty
    end
end

local function mapped(m, key, value)
    return m:call(api.has, key) and m:call(api.at, key) == value
end

local function static(name)
    local field = sdk.find_type_definition("app.GimmickDef"):get_field(name)
    return assert(field and field:get_data(nil), name)
end

local function intact(s)
    if not (same(s.manager, sdk.get_managed_singleton("app.GimmickManager"))
        and same(s.holder, s.manager:call(api.catalog)) and arrays.owns(s.fields)
        and same(s.byID, static("IDToFixed")) and same(s.byFixed, static("FixedToID"))
        and s.empty:call(api.countItems) == 0) then
        return false
    end

    for id, row in pairs(s.rows) do
        if not (mapped(s.byID, id, row.fixed) and mapped(s.byFixed, row.fixed, id)
            and arrays.enum(s.ids, id) == id and same(arrays.entry(s.prefabs, id), row.prefab)
            and same(arrays.entry(s.lists, id), row.objects) and s.holder:call(api.enabled, id)) then
            return false
        end
    end

    return true
end

local function register(s)
    s.byID, s.byFixed = static("IDToFixed"), static("FixedToID")

    for n = 1, 3 do
        local id, fixed = max + n, -128 - n
        assert(not s.byID:call(api.has, id) and not s.byFixed:call(api.has, fixed), "trace ID in use")
        s.rows[id] = { fixed = fixed }
    end

    load(s, "list", "app.user_data.GimmickList", "_DataList")
    load(s, "basic", "app.user_data.GimmickBasicData", "_Values")
    load(s, "control", "app.user_data.GimmickControlData", "_Values")
    load(s, "text", "app.user_data.GimmickTextData", "_Values")
    stage(s)
    arrays.commit(s.fields)

    for id, row in pairs(s.rows) do
        s.byID:call(api.add, id, row.fixed)
        row.reverse = true
        s.byFixed:call(api.add, row.fixed, id)
        row.forward = true
    end

    assert(intact(s), "trace catalog unavailable")
end

local function release(s)
    if s.fields.committed then
        assert(arrays.owns(s.fields))
        assert(same(s.byID, static("IDToFixed")) and same(s.byFixed, static("FixedToID")), "trace dictionary changed")
    end

    for id, row in pairs(s.rows) do
        if row.forward then
            assert(mapped(s.byFixed, row.fixed, id), "trace mapping changed")
        end

        if row.reverse then
            assert(mapped(s.byID, id, row.fixed), "trace mapping changed")
        end
    end

    for id, row in pairs(s.rows) do
        if row.forward then
            assert(s.byFixed:call(api.remove, row.fixed))
            row.forward = nil
        end

        if row.reverse then
            assert(s.byID:call(api.remove, id))
            row.reverse = nil
        end
    end

    assert(arrays.close(s.fields))
    active = nil
end

local function answer(ptr)
    thread.get_hook_storage().trace = ptr
    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function result(original)
    local ptr = thread.get_hook_storage().trace
    return ptr and sdk.to_ptr(ptr) or original
end

local function lookup(kind, args)
    local s = active
    if not s then
        return
    end

    local row = s.rows[sdk.to_int64(args[2]) & 0xffffffff]
    if row then
        return answer(kind == "valid" and 1 or row[kind]:get_address())
    end
end

-- IconUtil returns a 12-byte ICON_SETTING_DATA in the caller's buffer (0x3e8af27).
local function icon(args)
    local s = active
    if s then
        local row = s.rows[sdk.to_int64(args[3]) & 0xffffffff]
        if row then
            local frame = thread.get_hook_storage()
            frame.traceIcon, frame.traceOutput = row, args[1]
        end
    end
end

local function draw(value)
    if active then
        local frame = thread.get_hook_storage()
        local row = frame.traceIcon
        if row and sdk.to_int64(value) == sdk.to_int64(frame.traceOutput) and sdk.to_int64(value) ~= 0 then
            sdk.set_native_field(value, iconType, "category", 0)
            sdk.set_native_field(value, iconType, "iconType", row.icon)
            sdk.set_native_field(value, iconType, "color", row.color)
        end
    end

    return value
end

-- initEffectController sets the target at 0x66b2266 and calls here before playing the effect.
local function guide(args)
    local s = active
    if not s or not next(s.holders) then
        return
    end

    local insect = sdk.to_managed_object(args[2])
    local controller = insect and insect:get_field("_InteractController")
    local actor = controller and controller:get_field("_Gimmick")
    local row = actor and s.rows[actor:call(api.actor)]
    if row then
        local holder = actor:call(api.holder)
        local item = holder and s.holders[holder:get_address()]
        local context = item and holder:call(api.context)
        if context and context:get_address() == item.context and s.rows[context:call(api.id)] == row then
            insect:set_field("_GuideTargetType", row.guide)
        end
    end
end

local function bound(behavior, character)
    if not (behavior and same(behavior.character, character) and behavior.holder and behavior.allowed
        and character:get_type_definition():is_a("app.EnemyCharacter") and same(character:get_field("_Context"), behavior.holder)) then
        return false
    end

    local ok, allowed = pcall(behavior.allowed)
    return ok and allowed == true
end

local function matches(s, key)
    if not (key and key:get_field("Category") == enemyKey and key:get_field("UniqueIndex") >= 0
        and bound(s.behavior, s.character)) then
        return false
    end

    local actual = makeKey:call(nil, s.character)
    return actual and actual:get_field("Category") == enemyKey
        and actual:get_field("UniqueIndex") == key:get_field("UniqueIndex")
end

local function request(args)
    local s = active
    if s and s.rows[sdk.to_int64(args[3]) & 0xffffffff] then
        local ptr = sdk.to_ptr(sdk.to_int64(args[6]) & 0x7fffffffffffffff)

        if not (s.manager:get_address() == sdk.to_int64(args[2]) and trace.owns(s.ticket)
            and matches(s, sdk.to_valuetype(ptr, keyType))) then
            return answer(0)
        end

        -- 0x8d356ed builds the send callback when the first Boolean is set.
        args[9] = sdk.to_ptr(0)
    end
end

local function create(args)
    local s = active
    if s then
        local arg = sdk.to_managed_object(args[3])
        if arg and s.rows[arg:call(api.requested)] then
            thread.get_hook_storage().created = s
        end
    end
end

local function created(ret)
    local s = thread.get_hook_storage().created
    if s and s == active then
        local holder = sdk.to_managed_object(ret)
        local context = holder and holder:call(api.context)
        local source = context and context:call(api.source)

        if context and s.rows[context:call(api.id)] and matches(s, context:call(api.owner))
            and (not source or source:call(api.species) == s.ticket.id) then
            s.holders[holder:get_address()] = { holder = holder:add_ref(), context = context:get_address() }
        else
            s.fault = "unknown trace context"
            core.fail("Teostra trace", s.fault)
        end
    end

    return ret
end

local function removed(args)
    local s = active
    if s then
        local key = sdk.to_int64(args[2])
        local item = s.holders[key]
        if item then
            s.holders[key] = nil
            item.holder:release()
        end
    end
end

local function save(args)
    local s = active
    if s and s.holders[sdk.to_int64(args[2])] then
        return answer(0)
    end
end

local function success(args)
    local s = active
    if not s then
        return
    end

    local actor = sdk.to_managed_object(args[2])
    if not actor or not s.rows[actor:call(api.actor)] then
        return
    end

    local holder = actor:call(api.holder)
    local item = holder and s.holders[holder:get_address()]
    local context = item and holder:call(api.context)
    if context and item.context == context:get_address() and s.ticket.offline() then
        local base = context:call(api.param)

        -- Gm030.successEvent at 0x9484ac1 changes state before the log and mission flag.
        if base:call(api.state) ~= disable then
            actor:call(api.localOnly, true)
            actor:call(api.change, disable)
            base:call(api.setState, disable)
        end
    end

    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function panel(args)
    if active and next(active.holders) then
        local frame = thread.get_hook_storage()
        frame.panel, frame.label = sdk.to_managed_object(args[2]), sdk.to_managed_object(args[3])
    end
end

-- The panel inlines the base ID limit at 0x7c4f16b.
local function named(ret)
    local s = active
    if not s or not next(s.holders) then
        return ret
    end

    local frame = thread.get_hook_storage()
    local view = frame.panel
    local row = view and s.rows[view:call(api.panelID)]
    if not row then
        return ret
    end

    local category = view:call(api.panelCategory)
    local context = view:call(api.panelContext)
    if not context or category ~= gimmick and category ~= action then
        return ret
    end

    for _, item in pairs(s.holders) do
        if item.context == context:get_address() and context:call(api.id) == view:call(api.panelID) then
            if frame.label then
                view:call(api.panelOwner):call(api.message, frame.label, row.text:get_field("_Name"), nil)
            end

            break
        end
    end

    return ret
end

function trace.install()
    if installed then
        return true
    end

    if max ~= 1021 or not (enemyKey and pop and disable and gimmick and action and sdk.to_valuetype and thread.get_hook_storage) then
        return nil, "trace bindings unavailable"
    end

    for key in pairs(methods) do
        if not api[key] then
            return nil, "trace API unavailable " .. key
        end
    end

    local bindings = {}

    for key, pair in pairs(hooks) do
        local td = sdk.find_type_definition(pair[1])
        bindings[key] = td and td:get_method(pair[2])
        if not bindings[key] then
            return nil, "trace callback unavailable " .. key
        end
    end

    keyType = sdk.find_type_definition("app.TARGET_ACCESS_KEY")
    iconType = sdk.find_type_definition("app.IconUtil.ICON_SETTING_DATA")
    if not (sdk.set_native_field and iconType and iconType:get_field("category") and iconType:get_field("iconType")
        and iconType:get_field("color") and sdk.find_type_definition("app.InteractController"):get_field("_Gimmick")) then
        return nil, "trace icon bindings unavailable"
    end

    makeKey = sdk.find_type_definition("app.TargetAccessKeyUtil"):get_method(api.key)
    exists = sdk.find_type_definition("via.gui.message"):get_method(api.exists)
    if not (keyType and makeKey and exists) then
        return nil, "trace owner bindings unavailable"
    end

    sdk.hook(bindings.icon, icon, draw)
    sdk.hook(bindings.guide, guide)

    for _, kind in ipairs({ "control", "text", "valid", "reward", "extra" }) do
        sdk.hook(bindings[kind], function(args)
            return lookup(kind, args)
        end, result)
    end

    sdk.hook(bindings.request, request, result)
    sdk.hook(bindings.create, create, created)
    sdk.hook(bindings.remove, removed, result)
    sdk.hook(bindings.save, save, result)
    sdk.hook(bindings.success, success, result)
    sdk.hook(bindings.name, panel, named)
    installed = true
    return true
end

function trace.owns(ticket)
    local s = active
    return s ~= nil and s.ticket == ticket and not s.fault and not s.closing and catalog.owns(ticket) and intact(s)
end

function trace.prepare(ticket)
    if active then
        if trace.owns(ticket) then
            return true
        end

        return nil, active.fault or "trace catalog is busy"
    end

    if not (installed and ticket and ticket.id == 161 and catalog.owns(ticket)) then
        return nil, "Teostra catalog unavailable"
    end

    local s = { ticket = ticket, rows = {}, holders = {}, fields = arrays.new() }
    local ok, why = pcall(register, s)
    if not ok then
        local closed, reason = pcall(release, s)
        if not closed then
            s.fault = reason
            active = s
            return nil, reason, ticket
        end

        return nil, why
    end

    active = s
    return true
end

function trace.activate(ticket, behavior, character)
    if not (trace.owns(ticket) and bound(behavior, character)) or active.behavior then
        return nil, "trace owner unavailable"
    end

    for _, row in pairs(active.rows) do
        if not (exists:call(nil, row.text:get_field("_Name")) and exists:call(nil, row.text:get_field("_Explain"))) then
            return nil, "trace text unavailable"
        end
    end

    active.behavior, active.character = behavior, character
    return true
end

function trace.deactivate(ticket, behavior)
    if not active or active.ticket ~= ticket or active.behavior ~= behavior then
        return false
    end

    active.behavior, active.character = nil, nil
    return true
end

function trace.idle(ticket)
    local s = active
    if not s or s.ticket ~= ticket or s.behavior then
        return false
    end

    s.closing = true

    if next(s.holders) then
        local manager = sdk.get_managed_singleton("app.ContextManager")

        for _, item in pairs(s.holders) do
            local holder = item.holder
            local context = holder:call(api.context)
            if not item.removing and manager and context and context:get_address() == item.context
                and holder:call(api.managed) then
                manager:call(api.destroy, holder:call(api.handle))
                item.removing = true
            end
        end

        return false
    end

    for _, row in pairs(s.rows) do
        if row.objects and row.objects:call(api.count) > 0 then
            return false
        end
    end

    return true
end

function trace.cleanup(ticket)
    if not trace.idle(ticket) then
        return nil, "trace contexts active"
    end

    local ok, why = pcall(release, active)
    if not ok then
        return nil, why
    end

    return true
end

return trace
