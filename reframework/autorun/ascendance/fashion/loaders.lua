local core = require("ascendance.core")

local API = core.api {
    old = { "app.cHunterLoader", "get_OldCreateInfo()" },
    current = { "app.cHunterLoader", "get_CurrentCreateInfo()" },
    loading = { "app.cHunterLoader", "get_NowLoading()" },
    target = { "app.cHunterLoader", "isLoadTarget(app.PlayerDef.LOAD_CONTENTS)" },
    series = { "app.cHunterCreateInfo", "get_ArmorSeriesID()" },
    gender = { "app.cHunterCreateInfo", "get_Gender()" },
    male = { "app.cPlayerCatalogHolder", "addMaleArmorSetPackage(app.ARMOR_SET_ID, app.cArmorSetPackage)" },
    female = { "app.cPlayerCatalogHolder", "addFemaleArmorSetPackage(app.ARMOR_SET_ID, app.cArmorSetPackage)" },
    duplicate = { "via.Prefab", "duplicate()" },
    standby = { "via.Prefab", "set_Standby(System.Boolean)" },
    physique = { "app.characteredit.cAppearance", "get_PhysiqueStyle()" },
    reload = { "app.cPlayerManageControl", "requestStartReload(app.cHunterCreateInfo, ace.Bitset`1<app.HunterDef.CREATE_HUNTER_OPTION>)" },
    valid = { "app.OtomoManager.cOtomoManageControl", "get_Valid()" },
    active = { "app.OtomoManager.cOtomoManageControl", "get_CharacterValid()" },
    ready = { "app.OtomoManager.cOtomoManageControl", "get_InstanceLoadFinished()" },
    context = { "app.OtomoCharacter", "get_OtomoContext()" },
    info = { "app.cOtomoContext", "get_CreateInfo()" },
    create = { "app.OtomoManager.cOtomoManageControl", "requestCreateOtomo(app.cOtomoCreateInfo, app.HunterCharacter, System.Boolean, System.Boolean)" },
}

local first = core.enum("app.PlayerDef.LOAD_CONTENTS", "ARMOR_BEGIN")
local helm = core.enum("app.OtomoDef.PARTS_CATEGORY", "ARMOR_HELM")
local body = core.enum("app.OtomoDef.PARTS_CATEGORY", "ARMOR_BODY")
local count = core.enum("app.ArmorDef.ARMOR_PARTS", "MAX")
local none = core.enum("app.ArmorDef.SERIES", "NONE")
local ordinary = core.enum("app.ArmorDef.SERIES", "ID_037")
local costume = sdk.find_type_definition("app.ArmorDef"):get_field("ID_70_ARMOR_ID")
local set_id = sdk.find_type_definition("app.ARMOR_SET_ID")
local ready = core.enum("app.cPlayerManageControl.INSTANTIATE_PHASE", "EXIST_INSTANCE")
local idle = core.enum("app.cPlayerManageControl.RELOAD_PHASE", "NONE")
local male = core.enum("app.CharacterDef.GENDER", "MALE")
local female = core.enum("app.CharacterDef.GENDER", "FEMALE")
local equip_phase = core.enum("app.EventModelSetupper.SETUP_PHASE", "EQUIP_SETTING")
local create_phase = core.enum("app.EventModelSetupper.SETUP_PHASE", "EQUIP_CREATE")
local xy = core.enum("app.characteredit.Definition.PHYSIQUE_STYLE", "XY")
local xx = core.enum("app.characteredit.Definition.PHYSIQUE_STYLE", "XX")
local f, eq, pending, catalog
local keys, loading, asking = {}, {}, {}

local function queue(kind, before, after)
    local slot = f.slot()
    if not slot then
        return
    end

    local changes = pending and pending.slot == slot and pending or { slot = slot }
    local dirty = changes[kind] or {}
    local n = kind == "hunter" and count or #eq.parts.otomo
    for part = 0, n - 1 do
        local old = eq.selected(kind, before, part)
        local new = eq.selected(kind, after, part)
        if old ~= new then
            if dirty[part] then
                old = dirty[part].from
            end

            dirty[part] = old ~= new and { from = old, to = new } or nil
        end
    end

    changes[kind] = next(dirty) and dirty or nil
    pending = changes
end

local function player()
    local manager = sdk.get_managed_singleton("app.PlayerManager")
    local list = manager and manager:get_field("_PlayerList")
    return list and list:get_size() > 0 and list:get_element(0) or nil
end

local function displayed(kind, preview)
    local choices = eq.choices(kind, preview)
    local batch = pending and pending[kind]
    if preview or not batch or not f.active() or pending.slot ~= f.slot() then
        return choices
    end

    -- The live builder still owns the preceding set until prefabStandby accepts the next one.
    local current = f.copy(choices)

    for i, key in ipairs(eq.parts[kind]) do
        local change = batch[i - 1]
        if change then
            current[key] = change.from and change.from.id
        end
    end

    return current
end

local function accept(kind, part, change)
    local batch = pending and pending[kind]
    if not batch or not change or pending.slot ~= f.slot() then
        return
    end

    if batch[part] == change then
        batch[part] = nil

        if not next(batch) then
            pending[kind] = nil
        end
    elseif batch[part] then
        batch[part].from = change.to
    end
end

local function costume_set(armor)
    local body = armor and armor:get_field("_Body")
    local id = body and costume:get_data(nil)
    return id and body:get_field("_ID") == id:get_field("_ID") and body:get_field("_SubID") == id:get_field("_SubID")
end

local function full_body(info)
    return info and costume_set(info:get_field("ArmorSetID_WholeBody"))
end

local function compare(loader, state, dirty)
    local old = loader:call(API.old)
    local upcoming = loader:get_field("_NextCreateInfo")
    local current = loader:call(API.current)
    if not old or not upcoming or not current then
        return
    end

    -- prefabStandby compares its private old copy at 0x6023276, even when only the overlay changed.
    local series = old:call(API.series)
    local target = upcoming:call(API.series)
    local n = series and series:get_size()
    if not n or n < count or not target or target:get_size() ~= n or core.same(series, target) or core.same(series, current:call(API.series)) then
        return
    end

    state.series, state.saved = series, {}

    for i in pairs(dirty) do
        local offset = 0x20 + i * 4
        local value = series:read_dword(offset)

        if value == target:read_dword(offset) then
            state.saved[offset] = value
            series:write_dword(offset, value == none and ordinary or none)
        end
    end
end

local function register(row)
    if not keys[row] then
        local male = eq.armor(row, false)
        local female = eq.armor(row, true)
        if not male or not female then
            return
        end

        catalog = catalog or sdk.create_instance("app.cPlayerCatalogHolder"):add_ref()
        local key = ValueType.new(set_id)
        key:set_field("_ID", row.model)
        key:set_field("_SubID", row.sub)
        catalog:call(API.male, key, male)
        catalog:call(API.female, key, female)
        keys[row] = key
    end

    return keys[row]
end

local function layer_models(choices, equipment)
    local parts = {}

    for part = 0, count - 1 do
        local row = eq.worn("hunter", choices, part, false, equipment)
        if row then
            parts[part] = register(row)
            if not parts[part] then
                return
            end
        end
    end

    return parts
end

local function models(info, choices)
    -- duplicateArmorPrefab cannot resolve an uninitialized appearance (0x7c1df93).
    local gender = info and info:call(API.gender)
    if gender == male or gender == female then
        return layer_models(choices)
    end
end

local function request(args, state)
    if not next(loading) then
        return
    end

    local load = loading[f.thread_id()]
    local part = sdk.to_int64(args[5]) & 0xffffffff
    local key = load and load.parts[part]
    if key then
        if load.title then
            local gender = sdk.to_int64(args[3]) & 0xffffffff
            if gender ~= male and gender ~= female or costume_set(load.title:get_field("_ArmorSet")) then
                return
            end
        end

        -- prefabStandby retains and starts the returned prefab (0x602330f).
        local address = sdk.to_ptr(key:address())
        args[2] = sdk.to_ptr(catalog:get_address())
        args[4] = address
        state.load, state.part = load, part
    end
end

local function after_request(state, result)
    if state.load and result and sdk.to_int64(result) ~= 0 then
        state.load.accepted[state.part] = true
    end
end

local function begin_load(state)
    local id = f.thread_id()
    state.id, state.previous = id, loading[id]
    loading[id] = nil
end

local function retry_title(actor, view, choices, equipment)
    -- EQUIP_CREATE checks these prefabs at 0x353b07 before instantiating any of them.
    local slots = actor:get_field("_PlEquipPrefab")
    local appearance = actor:get_field("_HunterAppearance")
    local style = appearance and appearance:call(API.physique)
    if not slots or slots:get_size() ~= count or style ~= xy and style ~= xx or costume_set(actor:get_field("_ArmorSet")) then
        return
    end

    local copies = {}

    for part = 0, count - 1 do
        local row = eq.worn("hunter", choices, part, false, equipment)
        if row then
            local file = eq.prefab("hunter", row, part, style == xx)
            local copy = file and file:call(API.duplicate)
            if not copy then
                return
            end

            copies[part] = copy
        end
    end

    for part, copy in pairs(copies) do
        copy:call(API.standby, true)
        slots:call("Set", part, copy)
    end

    view.waiting = nil
end

local function before_title(args, state)
    begin_load(state)
    local actor = sdk.to_managed_object(args[2])
    local choices, equipment, view = eq.title_layers(actor)
    if not choices then
        return
    end

    local phase = actor:get_field("_SetupPhase")
    if phase > equip_phase then
        if phase == create_phase and view.waiting then
            retry_title(actor, view, choices, equipment)
        end

        return
    end

    -- INIT can fall through to EQUIP_SETTING and request all six prefabs (0x353106).
    state.parts = layer_models(choices, equipment)
    view.waiting = not state.parts

    if state.parts then
        state.title, state.accepted = actor, {}
        loading[state.id] = state
    end
end

local function before_load(args, state)
    local dirty = pending and pending.hunter
    local choices = eq.choices("hunter")
    if not dirty and not (choices and next(choices)) and not next(loading) then
        return
    end

    begin_load(state)
    local control = player()
    local loader = control and control:get_field("_HunterLoader")
    if not loader or loader:get_address() ~= sdk.to_int64(args[2]) then
        return
    end

    local info = loader:get_field("_NextCreateInfo")
    if full_body(info) then
        return
    end

    state.parts = models(info, choices)
    if not state.parts then
        queue("hunter", nil, choices)
        return
    end

    state.accepted = {}
    loading[state.id] = state

    if dirty and pending.slot == f.slot() then
        state.loader, state.dirty, state.batch = loader, f.copy(dirty), dirty
        compare(loader, state, dirty)
    end
end

local function after_load(state)
    if state.id then
        loading[state.id] = state.previous
    end

    if state.saved then
        for offset, value in pairs(state.saved) do
            state.series:write_dword(offset, value)
        end
    end

    -- A base layer decision may already have requested the same reload.
    if state.dirty and pending and pending.hunter == state.batch then
        for part, change in pairs(state.dirty) do
            local loaded = not state.parts[part] or state.accepted[part]
            if loaded and state.loader:call(API.target, first + part) then
                accept("hunter", part, change)
            end
        end
    end
end

local function cat_load(args, state)
    local index = sdk.to_int64(args[5]) & 0xffffffff
    if index ~= helm and index ~= body then
        return
    end

    local part = index - helm
    local choices = eq.choices("otomo")
    local row = eq.worn("otomo", choices, part)
    local change = pending and pending.otomo and pending.otomo[part]
    if not row and not change then
        return
    end

    local control = eq.otomo()
    local instance = control and control:get_field("_InstancePartsController")
    local loader = instance and instance:get_field("_OtomoLoader")
    if not loader or loader:get_address() ~= sdk.to_int64(args[2]) then
        return
    end

    if row then
        local file = eq.prefab("otomo", row, part)
        local copy = file and file:call(API.duplicate)
        if not copy then
            queue("otomo", nil, choices)
            return
        end

        state.copy = copy:add_ref()
        args[4] = sdk.to_ptr(copy:get_address())
    end

    state.change, state.part = change, part
end

local function after_cat_load(state)
    if state.copy then
        state.copy:release()
    end

    if state.change then
        accept("otomo", state.part, state.change)
    end
end

local function check(args, state)
    if not next(asking) then
        return
    end

    local req = asking[f.thread_id()]
    if req and req.control == sdk.to_int64(args[2]) and req.info == sdk.to_int64(args[3]) then
        state.changed = true
    end
end

local function after_check(state)
    if state.changed then
        return sdk.to_ptr(1)
    end
end

local function reload(control, info)
    -- checkNeedReload only sees the base equipment. requestStartReload copies it and waits for updatePlayerLoad.
    local id = f.thread_id()
    asking[id] = { control = control:get_address(), info = info:get_address() }

    core.guard("layered armor reload", function()
        control:call(API.reload, info, nil)
    end)

    asking[id] = nil
end

local function update()
    if not pending or not (pending.hunter or pending.otomo) then
        pending = nil
        return
    end

    local slot = f.slot()
    if slot and pending.slot ~= slot then
        pending = nil
        return
    end

    local hunter = slot and f.hunter()
    if not hunter then
        return
    end

    local control = player()
    local loader = control and control:get_field("_HunterLoader")
    if not loader or control:get_field("_InstantiatePhase") ~= ready or control:get_field("_ReloadPhase") ~= idle
        or control:get_field("_IsRequestedReloadCreating") or loader:call(API.loading) then
        return
    end

    if pending.hunter then
        local info = loader:call(API.current)
        if info and not full_body(info) and models(info, eq.choices("hunter")) then
            reload(control, info)
        end
    end

    if pending.otomo then
        local cat, character = eq.otomo()
        if cat and character and cat:call(API.valid) and cat:call(API.active) then
            if not cat:call(API.ready) then
                return
            end

            local context = character:call(API.context)
            local info = context and context:call(API.info)
            if info then
                local choices = eq.choices("otomo")

                for part in pairs(pending.otomo) do
                    local row = eq.worn("otomo", choices, part)
                    if row and not eq.prefab("otomo", row, part) then
                        return
                    end
                end

                cat:call(API.create, info, hunter, false, true)
            end
        end
    end
end

local function refresh()
    local profile = f.profile()

    for kind in pairs(eq.parts) do
        local choices = profile and profile[kind]

        if f.active() then
            queue(kind, nil, choices)
        else
            queue(kind, choices, nil)
        end

        eq.redraw(kind)
    end

    update()
end

return function(fashion)
    f, eq = fashion, fashion.equipment
    eq.displayed = displayed
    f.queue_layers, f.update_layers, f.refresh_armor = queue, update, refresh
    f.hook({ "app.cPlayerManageControl", "checkNeedReload(app.cHunterCreateInfo)" }, check, after_check)
    f.hook({ "app.cHunterLoader", "prefabStandby(app.cHunterCreateInfo, app.cHunterCreateInfo)" }, before_load, after_load)
    f.hook({ "app.EventModelSetupper", "setupModelPartsPlayer()" }, before_title, after_load)
    f.hook({ "app.cPlayerCatalogHolder", "duplicateArmorPrefab(app.CharacterDef.GENDER, app.ARMOR_SET_ID, app.ArmorDef.ARMOR_PARTS)" }, request, after_request)
    f.hook({ "app.cOtomoLoader", "setLoadEquipData(System.Int32, via.Prefab, app.OtomoDef.PARTS_CATEGORY)" }, cat_load, after_cat_load)
end
