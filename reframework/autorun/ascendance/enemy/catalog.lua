local arrays = require("ascendance.enemy.arrays")
local core = require("ascendance.core")
local roster = require("ascendance.enemy.roster")
local catalog = {}

local COUNT = 150
local GROUPS = 30
local PREDATORS = 20
local MAX_ID = core.enum("app.EnemyDef.ID", "MAX")
local commonType = "app.user_data.EnemyIndividualCommonData.cCommonParam"
local musicType = "app.snd_user_data.SoundMusicEmDefine"
local musicList = "app.snd_user_data.SoundMusicEmDefineListData"
local packageType = "app.user_data.EnemyPackageList.cData"

local API = core.api {
    setup = { "app.EnemyEntityManager", "setupEntity()" },
    unbind = { "app.cEnemyManageInfo", "unbindObject()" },
    path = { "via.UserData", "get_Path()" },
    clear = { "app.EnemyManager.cPackageHolder", "clear()" },
    loaded = { "app.EnemyManager", "onLoadPackage(app.EnemyDef.ID)" },
    pending = { "app.EnemyCharacter", "setupByOtherPackageState()" },
    battle = { "app.SoundMusicManager", "get_BattleMusic()" },
    counts = { "app.BattleMusicManager", "get_Count()" },
    discovery = { "app.CameraManager", "get_Discovery()" },
    gui = { "app.VariousDataManager", "get_GUI020001DataCacheHolder()" },
}

local enemy
local installed
local packageBits = { "_PackageRequested", "_PackageInstantiating", "_PackageUnload" }
local characterBits = { "_OnPackageLoadBit", "_OnPackageUnloadRequestBit" }

local function prepare_character(t, character)
    local key = character:get_address()
    local saved = t.characters[key]
    if saved then
        assert(arrays.owns(saved), "enemy package state changed")
        return
    end

    local fields = arrays.new()
    t.characters[key] = fields
    arrays.retain(fields, character)

    for _, name in ipairs(characterBits) do
        arrays.bits(fields, character:get_field(name), COUNT, t.size)
    end

    arrays.commit(fields)
end

local function prepare_all(t)
    -- The legacy getter returns a byref to this field (base 0xcc76cf0).
    local valid = t.manager:get_field("_EnemyCharacterValidList")
    local count = valid:get_field("_Count")
    local data = valid:get_field("_Array")
    assert(count == 0 or count > 0 and data and count <= arrays.length(data), "active enemy list")

    for i = 0, count - 1 do
        prepare_character(t, arrays.entry(data, i):get_field("<Character>k__BackingField"))
    end
end

-- A pending load can publish its holder at 0x81ab6cf after the last removal at 0xa01f672.
local function clear_late(t, manager)
    local id = t.id

    if not t.latePackage or not core.same(t.manager, manager) or not roster.owns(enemy, t)
        or not arrays.owns(t.fields) or arrays.value(t.counter, id) ~= 0
        or not arrays.test_bit(manager:get_field("_PackageUnload"), id)
        or arrays.test_bit(manager:get_field("_PackageRequested"), id)
        or arrays.test_bit(manager:get_field("_PackageInstantiating"), id) then
        return
    end

    local holder = arrays.entry(t.holders, id)
    local data = holder and holder:get_field("_PackageData")
    local path = data and data:call(API.path)
    local counts = holder and holder:get_field("_InstanceCnt")
    if not path or path:lower():gsub("\\", "/") ~= t.latePackage or not counts
        or arrays.length(counts) ~= 6 + holder:get_field("_LostPartsCnt") then
        return
    end

    for i = 0, arrays.length(counts) - 1 do
        if arrays.value(counts, i) ~= 0 then
            return
        end
    end

    holder:call(API.clear)

    if core.same(arrays.entry(t.holders, id), holder) and arrays.value(t.counter, id) == 0 then
        t.holders:call("Set", id, nil)
    end
end

local function load(args)
    local t = enemy and enemy.byID[sdk.to_int64(args[3]) & 0xffffffff]
    if t then
        prepare_all(enemy)
        clear_late(t, sdk.to_managed_object(args[2]))
    end
end

local function setup(args)
    if enemy then
        local entity = sdk.to_managed_object(args[2])
        prepare_character(enemy, entity:get_field("_Character"))
    end
end

local function unbind(args)
    local info = sdk.to_managed_object(args[2])
    local character = info:get_field("<Character>k__BackingField")
    local key = character and character:get_address()
    local fields = key and enemy.characters[key]
    if fields then
        assert(arrays.close(fields))
        enemy.characters[key] = nil
    end
end

local function pending(args)
    if enemy then
        prepare_character(enemy, sdk.to_managed_object(args[2]))
    end
end

local function intercept(fn, args)
    if not enemy then
        return
    end

    local ok, reason = pcall(fn, args)
    if not ok then
        enemy.failure = reason
        core.fail("enemy package", reason)

        if fn == load or fn == pending then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end
end

function catalog.install()
    if installed ~= nil then
        return installed
    end

    installed = false
    local manager = sdk.find_type_definition("app.EnemyManager")
    local character = sdk.find_type_definition("app.EnemyCharacter")
    local entity = sdk.find_type_definition("app.EnemyEntityManager")
    local info = sdk.find_type_definition("app.cEnemyManageInfo")
    if not (manager and character and entity and info and MAX_ID and API.unbind and API.setup and API.loaded and API.pending and API.path and API.clear
        and API.battle and API.counts and API.discovery and API.gui) then
        return false
    end

    core.shared_pre("app.EnemyEntityManager", API.setup, function(args) return intercept(setup, args) end)
    sdk.hook(info:get_method(API.unbind), function(args) return intercept(unbind, args) end)
    sdk.hook(manager:get_method(API.loaded), function(args) return intercept(load, args) end)
    sdk.hook(character:get_method(API.pending), function(args) return intercept(pending, args) end)
    installed = true
    return true
end

local function row(t, name, path, expected, field)
    local data = arrays.retain(t.assets, sdk.create_userdata(name, path))
    local source = field and data:get_field(field) or data
    local list = source:get_field(field and "_ParamList" or "_DataList")
    assert(list and arrays.length(list) == 1, path)
    local entry = arrays.entry(list, 0)
    assert(entry and entry:get_type_definition():is_a(expected), path)
    return entry
end

local function prepare_world(t)
    local world = sdk.get_managed_singleton("app.EnemyWorldAnalyzer")
    local buffers = { "_TempPredatorInfoArrayFirst", "_TempPredatorInfoArraySecond" }
    local element = "app.EnemyWorldAnalyzer.PREDATOR_INFO"

    for _, name in ipairs(buffers) do
        local data = arrays.grow(t.fields, world, name, element .. "[]", COUNT, t.size)
        assert(arrays.length(arrays.entry(data, 0)) == PREDATORS, name)

        for i = COUNT, t.size - 1 do
            data:call("Set", i, arrays.allocate(t.fields, element, PREDATORS))
        end
    end

    arrays.grow(t.fields, world, "_PredatorIndexArray", "System.Int32", COUNT, t.size)
    arrays.follow(t.fields, world, "_PredatorInfoArray", buffers)
end

local function prepare_music(s)
    local battle = sdk.get_managed_singleton("app.SoundMusicManager"):call(API.battle)
    local count = battle:call(API.counts)
    s.music = arrays.grow(s.fields, battle, "_EmDefineList", musicType, COUNT, s.size)
    arrays.grow(s.fields, count, "_EmBattleCountList", "System.Int32", COUNT, s.size)
    arrays.grow(s.fields, count, "_CurrentEmBattleList", "System.Boolean", COUNT, s.size)
    arrays.grow(s.fields, count, "_PrevEmBattleList", "System.Boolean", COUNT, s.size)
end

local function prepare_discovery(s)
    local operator = sdk.get_managed_singleton("app.CameraManager"):call(API.discovery)
    local tracker = operator:get_field("_TrackContainer")
    local helper = operator:get_field("_Save")
    local indices = arrays.grow(s.fields, tracker, "_TrackerIndexTable", "System.Int32", COUNT, s.size)
    s.discoveryIndex = arrays.grow(s.fields, helper, "_IndexTable", "System.Int32", COUNT, s.size)

    for i = COUNT, s.size - 1 do
        indices[i] = -1
        s.discoveryIndex[i] = -1
    end
end

local function prepare_tables(s)
    local manager = sdk.get_managed_singleton("app.VariousDataManager")
    local settings = manager:get_field("_Setting")
    local rewards = settings:get_field("_EnemyRewardSettingData")
    s.cache = arrays.grow(s.fields, rewards, "_RewardTableCache", "app.user_data.EnemyRewardData", COUNT, s.size)
    roster.init(s, settings, COUNT)

    local gui = manager:call(API.gui)
    local kind = "app.cGUI020001DataCacheHolder.ENEMY_DATA_CACHE"
    local entries = arrays.grow(s.fields, gui, "EmDataCache", kind, COUNT, s.size)

    for i = COUNT, s.size - 1 do
        local value = ValueType.new(sdk.find_type_definition(kind))
        value:set_field("EmId", i)
        entries[i] = value
        assert(arrays.entry(entries, i):get_field("EmId") == i, "enemy GUI cache")
    end
end

local function prepare_corps(s)
    local fields, manager = s.fields, s.manager
    local length = COUNT * GROUPS
    local size = s.size * GROUPS
    local corps = manager:get_field("_CorpsList")
    arrays.grow(fields, corps, "_RawArray", "app.cEnemyCorpsManageInfo", length, size)
    local groups = arrays.grow(fields, manager, "_ArgGroupIDArray", "System.Int32", length, size)

    for i = length, size - 1 do
        groups[i] = -1
    end

    s.categories = arrays.grow(fields, manager, "_CorpsCategoryIndexList", "System.Int32", COUNT, s.size)
    s.corps = arrays.grow(fields, manager, "_CorpsCategoryEnemyCount", "System.Int32", COUNT, s.size)
end

local function grow(s)
    local fields, manager, size = s.fields, s.manager, s.size
    assert(manager:get_field("_IsCatalogAllLoaded"), "enemy catalog not loaded")
    local registry = manager:get_field("_Catalog")
    local common = manager:get_field("_Setting"):get_field("_CommonData")
    s.runtime = arrays.grow(fields, common, "_RuntimeData", commonType, COUNT, size)
    s.prefabs = arrays.grow(fields, registry, "_EnemyPackagePrefabList", "via.Prefab", COUNT, size)
    s.stages = arrays.grow(fields, registry, "_EnemyStageResidentHolderPrefabList", "via.Prefab", COUNT, size)
    s.residents = arrays.grow(fields, registry, "_EnemyResidentList", "app.user_data.EnemyResident", COUNT, size)
    s.counter = arrays.grow(fields, manager, "_EnemyCounter", "System.Int32", COUNT, size)
    s.holders = arrays.grow(fields, manager, "_PackageHolders", "app.EnemyManager.cPackageHolder", COUNT, size)
    s.targets = arrays.grow(fields, manager, "_TargetPointListTbl", "app.EnemyManager.TargetPointCategoryPack", COUNT, size)
    s.stroll = arrays.grow(fields, manager, "_StrollPointListTbl", "System.Collections.Generic.List`1<app.point_graph_data.enemy_stroll_point.EnemyStrollPoint>", COUNT, size)
    arrays.grow(fields, manager, "_IsSyncArray", "System.Boolean", COUNT, size)

    for _, name in ipairs(packageBits) do
        arrays.bits(fields, manager:get_field(name), COUNT, size)
    end

    prepare_corps(s)
    prepare_world(s)
    prepare_music(s)
    prepare_discovery(s)
    prepare_tables(s)
    prepare_all(s)
end

local function stage(s, t, spec)
    if not enemy then
        grow(s)
    else
        assert(not s.failure and not s.pending and arrays.owns(s.fields), "enemy catalog changed")
        assert(s.manager:get_address() == sdk.get_managed_singleton("app.EnemyManager"):get_address())

        for _, other in ipairs(s.order) do
            assert(other.fixed ~= t.fixed and catalog.idle(other), "enemy catalog busy")
        end
    end

    local settings = row(t, "app.user_data.EnemyIndividualCommonData", spec.common, commonType, "_Data")
    local package = row(t, "app.user_data.EnemyPackageList", spec.package, packageType)
    assert(package:get_field("_EmID") == t.fixed and settings:get_field("EnumValue") == t.fixed, "wrong enemy")
    assert(settings:get_field("_Category") == core.enum("app.EnemyDef.CATEGORY", "BOSS"), "wrong category")
    assert(not arrays.entry(s.cache, t.id), "occupied reward slot")

    local function cell(array, value, empty)
        t.cells[#t.cells + 1] = { array = array, value = assert(value, "incomplete package"), empty = empty }
    end

    cell(s.runtime, settings)
    cell(s.prefabs, package:get_field("_PackagePrefab"))
    cell(s.stages, package:get_field("_StageResidentHolderPrefab"))
    cell(s.residents, package:get_field("_Resident"))

    if t.corpsCategory ~= t.id then
        local category = t.corpsCategory
        assert(math.type(category) == "integer" and category > 0 and category < COUNT, "invalid corps category")
        assert(arrays.value(s.corps, category) == 0, "corps category busy")

        for i = 0, s.size - 1 do
            assert(arrays.value(s.categories, i) ~= category, "corps category assigned")
        end
    end

    cell(s.categories, t.corpsCategory, 0)

    if spec.music then
        local data = arrays.retain(t.assets, sdk.create_userdata(musicList, spec.music))
        local list = data:get_field("_MusicEmDefineList")
        assert(list and arrays.length(list) == 1 and arrays.entry(list, 0):get_field("_EmId") == t.fixed, "enemy music")
        cell(s.music, arrays.entry(list, 0))
    end

    roster.read(s, t, spec)
    assert(t.offline() and spec.authorize(t), "quest not ready")

    if not enemy then
        arrays.commit(s.fields)
    end

    roster.publish(s, t, true)
end

local function close(s)
    for _, fields in pairs(s.characters) do
        if fields.committed then
            assert(arrays.owns(fields))
        end
    end

    assert(arrays.close(s.fields))

    for _, fields in pairs(s.characters) do
        assert(arrays.close(fields))
    end

    if s.live then
        assert(arrays.close(s.live.memory))
    end

    enemy = nil
end

local function discard(s, t)
    roster.recover(s)

    if not s.byID or not next(s.byID) then
        close(s)
    end

    assert(arrays.close(t.assets))
    t.closed = true
end

function catalog.prepare(spec)
    if not installed or not spec or not spec.offline() then
        return nil, "enemy catalog unavailable"
    end

    local id = spec.id
    if math.type(id) ~= "integer" or id <= COUNT or id == MAX_ID or id > MAX_ID + 1 then
        return nil, "unsupported enemy ID"
    end

    if enemy and (enemy.pending or enemy.retiring or enemy.byID[id]) then
        return nil, "enemy catalog busy"
    end

    local s = enemy or {
        size = MAX_ID + 2,
        manager = sdk.get_managed_singleton("app.EnemyManager"),
        fields = arrays.new(),
        characters = {},
    }

    local t = setmetatable({
        id = id,
        fixed = spec.fixed,
        latePackage = spec.latePackage,
        corpsCategory = spec.corpsCategory or id,
        offline = spec.offline,
        cells = {},
        assets = arrays.new(),
    }, { __index = s })

    local ok, reason = pcall(stage, s, t, spec)
    if not ok then
        local closed, why = pcall(discard, s, t)
        if not closed then
            enemy, s.retiring, t.failure = s, t, why
            return nil, why, t
        end

        return nil, reason
    end

    enemy = s
    return t
end

local function bound(t, checked)
    return t and enemy and not t.closed and not t.failure and not enemy.failure and (checked or t.offline())
        and roster.owns(enemy, t) and arrays.owns(t.fields) and arrays.value(t.categories, t.id) == t.corpsCategory
end

function catalog.owns(t)
    return bound(t, false)
end

function catalog.bound(t)
    return bound(t, true)
end

function catalog.attach(t, pack, stroll)
    if not (catalog.owns(t) and pack and stroll) or arrays.entry(t.targets, t.id) or arrays.entry(t.stroll, t.id) then
        return false
    end

    t.targets:call("Set", t.id, pack)
    t.stroll:call("Set", t.id, stroll)
    return true
end

function catalog.idle(t)
    if not t or not enemy or t.closed or enemy.byID[t.id] ~= t or not arrays.owns(t.fields) then
        return false, "unowned enemy catalog"
    end

    if arrays.value(t.categories, t.id) ~= t.corpsCategory or arrays.value(t.counter, t.id) ~= 0
        or arrays.value(t.corps, t.corpsCategory) ~= 0 or arrays.entry(t.holders, t.id) then
        return false, "enemy still loaded"
    end

    for _, name in ipairs(packageBits) do
        if arrays.test_bit(t.manager:get_field(name), t.id) then
            return false, name
        end
    end

    return true
end

local function remove(s, t)
    roster.recover(s)

    if s.byID and s.byID[t.id] == t then
        for _, other in ipairs(s.order) do
            assert(catalog.idle(other))
        end

        roster.publish(s, t, false)
        s.retiring = t
    end

    discard(s, t)
    s.retiring = nil
end

function catalog.can_cleanup(t)
    if not t or not enemy or t.closed then
        return false
    end

    if enemy.retiring then
        return enemy.retiring == t
    end

    if enemy.byID[t.id] ~= t then
        return false
    end

    for _, other in ipairs(enemy.order) do
        if not catalog.idle(other) then
            return false
        end
    end

    return true
end

function catalog.cleanup(t)
    if not t or not enemy or t.closed or enemy.retiring and enemy.retiring ~= t
        or not enemy.retiring and enemy.byID[t.id] ~= t then
        return nil, "unowned enemy catalog"
    end

    local ok, reason = pcall(remove, enemy, t)
    if not ok then
        return nil, reason
    end

    return true
end

return catalog
