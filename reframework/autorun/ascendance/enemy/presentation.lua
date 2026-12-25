local refs = require("ascendance.enemy.refs")
local arrays = require("ascendance.enemy.arrays")
local core = require("ascendance.core")
local catalog = require("ascendance.enemy.catalog")
local presentation = {}

local methods = {
    icon = { "app.user_data.GUIEnemyIconTextureData", "getData(app.EnemyDef.ID)" },
    sketch = { "app.EnemyReportTextureUtil.TextureInfo", "requestLoadTexture(via.gui.Texture)" },
    loaded = { "app.EnemyReportTextureUtil.TextureInfo", "onResourceLoaded(via.render.TextureResourceHolder)" },
    path = { "via.ResourceHolder", "get_ResourcePath()" },
    visible = { "app.EnemyReportUtil", "isOnReleaseTrigger(app.EnemyDef.ID, app.EnemyReportDef.RELEASE_TYPE)" },
    tabs = { "app.GUI060102", "setMonsterNum(System.Int32)" },
    no_tabs = { "app.GUI060102", "setNoMonsterTab()" },
}

local views = {
    standard = { "app.IconUtil",
        "setEnemyIcon(via.gui.Panel, app.EnemyDef.ID, app.IconDef.OBJECT_TYPE, via.gui.Panel, via.gui.Panel, app.EnemyDef.ROLE_ID, app.EnemyDef.LEGENDARY_ID, app.IconDef.ENEMY_STATE_TYPE)" },
    detail = { "app.QuestUtil", "isDrawQuestDetail(app.MissionIDList.ID)" },
    summary = { "app.QuestUtil", "isAllOpenMonsterIdArray(app.EnemyDef.ID[])" },
    first = { "app.GUI060102", "isFirstEnemyOpen()" },
    page = { "app.GUI060102PartsQuest", "onActive()" },
    icon = { "app.GUI060102PartsQuest", "setupQuestMonsterIcon()" },
    sketch = { "app.GUI060102PartsQuest", "setSketchVisible(System.Boolean)" },
    rewards = { "app.GUI060102PartsQuest", "isDisplayQuestReward()" },
    all = { "app.GUI060102PartsQuest", "isAllOpenMonsterIdArray()" },
    previous = { "app.GUI050000PrevQuestParts", "setupQuestMonsterIcon(app.cActiveQuestData)" },
    previous_sketch = { "app.GUI050000PrevQuestParts", "setupQuestMonsterSketch(app.cActiveQuestData)" },
    map = { "app.cGUIMapEmBossIconDrawUpdater", "setupBossIcon(app.cGUIBeaconEM)" },
    interact = { "app.cGUIBeaconEM", "getMapInteractInfo()" },
    pin = { "app.cGUIMapEmQuestCounterDummyIconController.cIcon",
        "setIcon(app.EnemyDef.ID, app.EnemyDef.ROLE_ID, app.EnemyDef.LEGENDARY_ID, System.Boolean)" },
    target = { "app.cGUI020012TargetIcon.cTargetIcon",
        "setEnemyIcon(app.EnemyDef.ID, app.EnemyDef.ROLE_ID, app.EnemyDef.LEGENDARY_ID, System.Boolean)" },
}

local API, VIEW = core.api(methods), core.api(views)
local SKETCH = core.enum("app.EnemyReportTextureUtil.TEX_TYPE", "SKETCH")
local KNOWN = core.enum("app.EnemyReportDef.RELEASE_TYPE", "TYPE_1")
local owners, installed, scopes = {}, {}, {}
local known

function presentation.register_known(fn)
    if type(fn) ~= "function" or known and known ~= fn then
        return false
    end

    known = fn
    return true
end

local function enter(key, args)
    if next(owners) then
        local saved, ctx = thread.get_hook_storage(), sdk.to_int64(args[1])
        saved.ctx, saved.previous, saved.view = ctx, scopes[ctx], key

        if key == "icon" and args[2] then
            saved.page = sdk.to_int64(args[2])
        end

        scopes[ctx] = saved
    end
end

local function leave(result)
    local saved = thread.get_hook_storage()
    if saved.ctx then
        scopes[saved.ctx] = saved.previous
    end

    return result
end

-- The beta's public discovery check returns true at 0x5b4fe80.
local function visible(args)
    if not next(owners) or sdk.to_int64(args[3]) & 0xffffffff ~= KNOWN then
        return
    end

    local ctx, id = sdk.to_int64(args[1]), sdk.to_int64(args[2]) & 0xffffffff
    local scope = scopes[ctx]

    -- The map checks interaction before testing new field quests at 0x5d1c5ec.
    if scope and scope.view == "interact" then
        scopes[ctx] = nil
    end

    if (known and core.guard("enemy discovery", known, ctx, id) == true) or (scope and owners[id]) then
        thread.get_hook_storage().known = true
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

-- The beta keeps the target count, but disables the field guide tabs at 0xa6ad964.
local function tabs(args)
    local scope = scopes[sdk.to_int64(args[1])]
    if not (scope and scope.page and sdk.to_int64(args[3]) & 0xffffffff == 1) then
        return
    end

    local gui = sdk.to_managed_object(args[2])
    local page = gui and gui:get_type_definition():is_a("app.GUI060102") and gui:get_field("_PartsQuest")
    if not (page and page:get_address() == scope.page and page:get_type_definition():is_a("app.GUI060102PartsQuest")
        and page:get_field("_MonsterTabNum") == 1) then
        return
    end

    local ids = page:get_field("_MonsterIdTabArray")
    local owner = ids and arrays.length(ids) > 0 and owners[arrays.enum(ids, 0)]
    if owner and presentation.owns(owner.ticket) then
        page:set_field("_MonsterTabNum", 0)
        local ok, reason = pcall(function() gui:call(API.no_tabs) end)
        if not ok then
            page:set_field("_MonsterTabNum", 1)
            error(reason)
        end

        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function icon(args)
    local owner = owners[sdk.to_int64(args[3]) & 0xffffffff]
    if owner and sdk.to_int64(args[2]) == owner.source then
        thread.get_hook_storage().entry = owner.entry
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

-- requestLoadTexture uses its cached holder directly at 0x91193ad.
local function sketch(args)
    if next(owners) then
        local info = sdk.to_managed_object(args[2])
        local owner = info and owners[info:get_field("_TargetEmId")]
        if owner and info:get_field("_TexType") == SKETCH and not info:get_field("_TextureResource")
            and not info:get_field("_Texture") then
            info:call(API.loaded, owner.sketch)
        end
    end
end

function presentation.install()
    if installed.ready then
        return true
    end

    assert(SKETCH and KNOWN and thread.get_hook_storage, "enemy presentation bindings unavailable")

    for key in pairs(methods) do
        assert(API[key], key)
    end

    for key in pairs(views) do
        assert(VIEW[key], key)
    end

    local function hook(key, ty, signature, pre, post)
        if not installed[key] then
            sdk.hook(sdk.find_type_definition(ty):get_method(signature), pre, post)
            installed[key] = true
        end
    end

    for key, pair in pairs(views) do
        hook("view_" .. key, pair[1], VIEW[key], function(args) enter(key, args) end, leave)
    end

    hook("visible", methods.visible[1], API.visible, visible, function(result)
        return thread.get_hook_storage().known and sdk.to_ptr(1) or result
    end)

    hook("tabs", methods.tabs[1], API.tabs, function(args)
        return core.guard("enemy report tabs", tabs, args)
    end)

    hook("icon", methods.icon[1], API.icon, icon, function(result)
        local row = thread.get_hook_storage().entry
        return row and sdk.to_ptr(row:get_address()) or result
    end)

    hook("sketch", methods.sketch[1], API.sketch, function(args)
        core.guard("enemy sketch", sketch, args)
    end)

    installed.ready = true
    return true
end

local function setting()
    local manager = sdk.get_managed_singleton("app.VariousDataManager")
    local settings = manager and manager:get_field("_Setting")
    if settings and settings:get_type_definition():is_a("app.user_data.VariousDataManagerSetting") then
        return settings:get_field("_GUIEnemyIconTextureData")
    end
end

local function hold(owner, object)
    assert(object, "missing enemy texture")
    owner.refs[#owner.refs + 1] = refs.hold(object)
    return object
end

local function check(holder, path)
    local actual = holder and holder:call(API.path)
    assert(actual and actual:lower():gsub("\\", "/"):gsub("^natives/stm/", ""):gsub("%.%d+$", "") == path, path)
end

local function prepare(owner, root)
    local ticket = owner.ticket
    assert(root and catalog.owns(ticket) and not owners[ticket.id], "enemy presentation unavailable")
    presentation.install()
    local source = assert(setting(), "enemy icon table unavailable")
    local existing = source:get_field("_DataList")
    for i = 0, arrays.length(existing) - 1 do
        local row = arrays.entry(existing, i)
        assert(not row or row:get_field("_ID_Serializable") ~= ticket.fixed, "enemy icon occupied")
    end

    local data = hold(owner, sdk.create_userdata("app.user_data.GUIEnemyIconTextureData", root .. "enemyicon.user"))
    local list = data:get_field("_DataList")
    assert(list and arrays.length(list) == 1, "missing enemy icon row")
    local entry = arrays.entry(list, 0)
    assert(entry and entry:get_type_definition():is_a("app.user_data.GUIEnemyIconTextureData.cData")
        and entry:get_field("_ID_Serializable") == ticket.fixed, "wrong enemy icon row")
    check(entry:get_field("_Texture"), root .. "enemyicon.tex")
    local raw = hold(owner, sdk.create_resource("via.render.TextureResource", root .. "enemysketch.tex"))
    owner.sketch = hold(owner, raw:create_holder("via.render.TextureResourceHolder"))
    check(owner.sketch, root .. "enemysketch.tex")
    owner.entry, owner.source = entry, source:get_address()
    owners[ticket.id] = owner
end

local function release(owner)
    for i = #owner.refs, 1, -1 do
        refs.drop(owner.refs[i])
        owner.refs[i] = nil
    end
end

function presentation.prepare(ticket, root)
    local owner = { ticket = ticket, refs = {} }
    local ok, reason = pcall(prepare, owner, root)
    if not ok then
        release(owner)
        return nil, reason
    end

    return true
end

function presentation.owns(ticket)
    local owner = ticket and owners[ticket.id]
    local current = owner and setting()
    return owner ~= nil and owner.ticket == ticket and current ~= nil and owner.source == current:get_address()
        and owner.entry:get_field("_ID_Serializable") == ticket.fixed and catalog.owns(ticket)
end

function presentation.cleanup(ticket)
    local owner = ticket and owners[ticket.id]
    if not owner or owner.ticket ~= ticket then
        return false
    end

    owners[ticket.id] = nil
    release(owner)
    return true
end

return presentation
