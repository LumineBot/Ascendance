local refs = require("ascendance.enemy.refs")
local core = require("ascendance.core")
local catalog = require("ascendance.enemy.catalog")
local residents = require("ascendance.enemy.residents")
local owners = require("ascendance.enemy.owners")
local points = require("ascendance.quest.teostra.stage.points")
local weather = require("ascendance.quest.teostra.stage.weather_host")
local arrays = require("ascendance.enemy.arrays")
local basin = {}
local current, installed, vec3, sceneMethod, destroyMethod

local ROOT = "ascendance/teostra/st103/"
local HOLDER = "app.user_data.DialogueEffectPrefabData"
local STAGE, EM, FIXED = 2, 161, 18117
local POINTS = ROOT .. "pointgraph/st103_teostra_points.pfb"
local WEATHER = "gamedesign/environment/prefab/elderdragonweathereffect.pfb"
local ROUTE = string.pack("<I4I4I4I4", 0x5b8a8063, 0x4010cb89, 0x7665f39e, 0x1c1cfdf2)
local SUBBOSS = string.pack("<I4I4I4I4", 0x507341d8, 0x413601a4, 0xbd50f6a8, 0x8c089ef8)
local RATE = string.pack("<I4I4I4I4", 0x4937f962, 0x47f3fe53, 0x7059cd84, 0xc381a3ea)

local api = core.api {
    prefab = { "app.user_data.DialogueEffectPrefabData", "get_EfcPrefab()" },
    path = { "via.Prefab", "get_Path()" },
    duplicate = { "via.Prefab", "duplicate()" },
    validPrefab = { "via.Prefab", "get_Valid()" },
    standby = { "via.Prefab", "set_Standby(System.Boolean)" },
    ready = { "via.Prefab", "get_Ready()" },
    instantiate = { "via.Prefab", "instantiate(via.vec3)" },
    destroy = { "via.GameObject", "destroy(via.GameObject)" },
    valid = { "via.GameObject", "get_Valid()" },
    name = { "via.GameObject", "get_Name()" },
    transform = { "via.GameObject", "get_Transform()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    object = { "via.Component", "get_GameObject()" },
    child = { "via.Transform", "get_Child()" },
    next = { "via.Transform", "get_Next()" },
    scene = { "via.SceneManager", "get_CurrentScene()" },
    find = { "via.Scene", "findGameObject(System.Guid)" },
    built = { "via.pointgraph.PointGraph", "get_IsBuilded()" },
    stage = { "app.MasterFieldManager", "isLoadedStage(app.FieldDef.STAGE)" },
    loaded = { "app.EnemyManager", "isReadyCreateEm(app.FieldDef.STAGE)" },
    begin = { "app.EnemyManager", "evStageLoadStart(app.FieldDef.STAGE)" },
    unload = { "app.EnemyManager", "evStageUnloadBegin(app.FieldDef.STAGE)" },
    flow = { "app.EnemyManager", "get_CurrentLayoutChangeFlow()" },
    layoutType = { "app.EnemyManager.cLayoutInfo", "get_LayoutType()" },
    spawn = { "app.EnemyManager", "createMainTargetContext(app.FieldDef.STAGE, System.Boolean)" },
    count = { "System.Collections.Generic.List`1<app.user_data.EnemyLayoutDataBossZako.cMainTarget>", "get_Count()" },
    item = { "System.Collections.Generic.List`1<app.user_data.EnemyLayoutDataBossZako.cMainTarget>", "get_Item(System.Int32)" },
    position = { "via.pointgraph.PointData", "get_Position()" },
    enemy = { "app.cEnemyContext", "get_EmID()" },
}

local sceneGraphs = {
    { "EnemyAreaMovePoint", 0xe51f88e8, 0x4c0eff6c, 0xd05a09b7, 0x6058b496 },
    { "EnemyRouteLayouter_Entrance", 0xb54197ba, 0x45d1837b, 0xf7d55ba1, 0x271696ac, true },
    { "EnemyRouteLayouter_Fly", 0x3ce19534, 0x4823872c, 0xf3aa0190, 0xaa5d4798, true },
    { "EnemyRouteLayouter_Crack", 0xa62c2ed4, 0x4706f5e8, 0x6a666f9a, 0x6d30cadf, true },
    { "EnemyStrollLayouter", 0x962e00c5, 0x4f344f05, 0x265f9fb1, 0x23caca98 },
    { "EnemyTargetLayouter_Sleep", 0xa09add7a, 0x47e3d8ed, 0xc6afd994, 0xea6871a2 },
    { "EnemyCombatAreaMoveLayouter", 0xf73484b0, 0x42d71d0b, 0x397623b6, 0x815ae94a },
    { "AnimalPopAreaLayouter", 0x15b9eed6, 0x4098794d, 0x79a6f3bc, 0x4382c3e0 },
}

local function same(left, right)
    if left == nil or right == nil then
        return left == right
    end

    return left:get_address() == right:get_address()
end

local function guid(value)
    return string.pack("<I4I4I4I4", value:read_dword(0) & 0xffffffff, value:read_dword(4) & 0xffffffff,
        value:read_dword(8) & 0xffffffff, value:read_dword(12) & 0xffffffff)
end

local function fail(t, why)
    if not t.failure then
        t.failure = tostring(why)
        core.fail("Teostra ST103", why)
    end
end

local function pin(t, object)
    assert(object, "missing ST103 resource")
    t.refs[#t.refs + 1] = refs.hold(object)
    return object
end

local function load(t, key, path)
    local holder = pin(t, sdk.create_userdata(HOLDER, ROOT .. key .. ".user"))
    local source = assert(holder:call(api.prefab), "no " .. key .. " prefab")
    local prefab = pin(t, source:call(api.duplicate))
    assert(not same(prefab, source) and prefab:call(api.validPrefab), "invalid " .. key .. " prefab")
    assert(prefab:call(api.path):lower():gsub("\\", "/") == path, "wrong " .. key .. " prefab")
    t.prefabs[key] = prefab
    prefab:call(api.standby, true)
end

local function slots(t)
    local e, w = t.enemy, t.world
    return same(arrays.entry(e.targets, EM), w and w.pack) and same(arrays.entry(e.stroll, EM), w and w.walk)
end

local function owned(t)
    return t and t == current and not t.failure and not t.rules.failure and catalog.owns(t.enemy)
        and same(t.enemy.manager, sdk.get_managed_singleton("app.EnemyManager")) and slots(t)
end

function basin.prepared(t)
    return owned(t) and t.prefabs.points:call(api.ready) and t.prefabs.weather:call(api.ready) or false
end

local function placement(row)
    if not row or not row:get_type_definition():is_a("app.user_data.EnemyLayoutDataBossZako.cMainTarget") then
        return false
    end

    local route, rate = row:get_field("_RouteID"), row:get_field("_DifficultyRankId")
    return row:get_field("_EmID") == FIXED and row:get_field("_StoryTargetID") == 101
        and row:get_field("_SetAreaNo") == 8 and row:get_field("_AreaNo") == 255
        and row:get_field("_GroupID") == 0 and row:get_field("_LayoutKeepID") == -1
        and row:get_field("_RoleID") == 0 and row:get_field("_LegendaryID") == 0
        and row:get_field("_FixedSize") == 100 and row:get_field("_IsUseRandomSize") == false
        and route and guid(route:get_field("_Value")) == ROUTE and rate and guid(rate:get_field("Value")) == RATE
end

local function preflight(t, s)
    if not s or s.enemy ~= t.enemy or not basin.prepared(t) then
        return false
    end

    local layout = s.layout
    if not layout or not layout:get_type_definition():is_a("app.user_data.EnemyLayoutDataBossZako") then
        return false
    end

    local list = layout:get_field("_MainTargetDataList")
    local row = list and arrays.length(list) == 1 and arrays.entry(list, 0)
    local extra = layout:get_field("_SubBossLayoutID")
    if not placement(row) or not same(row, s.target) or not extra or guid(extra:get_field("_ID")) ~= SUBBOSS then
        return false
    end

    local rate = row:get_field("_DifficultyRankId")

    if t.rate then
        return same(t.source, row) and same(t.rate, rate)
    end

    t.source, t.rate = pin(t, row), pin(t, rate)
    return true
end

function basin.preflight(t, s)
    if not t or t ~= current then
        return false
    end

    local ok, result = pcall(preflight, t, s)
    if not ok then
        fail(t, result)
    end

    return ok and result or false
end

function basin.ready(t)
    local w = t and t.world
    return w and w.verified and not t.unloading and t.rules.flights and next(t.rules.rules)
        and basin.prepared(t) and w.root:call(api.valid) and w.oem:call(api.valid) or false
end

local function stopWeather(t)
    if t.host then
        weather.release(t.host)
        t.host = nil
    end
end

local function destroy(object)
    if object then
        if object:call(api.valid) then
            destroyMethod:call(nil, object)
        end

        refs.drop(object)
    end
end

local function detach(array, value)
    if value and same(arrays.entry(array, EM), value) then
        array:call("Set", EM, nil)
        assert(not same(arrays.entry(array, EM), value), "ST103 slot still attached")
    end
end

local function unload(t)
    stopWeather(t)
    local w = t.world
    if w then
        w.verified = false
        detach(t.enemy.stroll, w.walk)
        detach(t.enemy.targets, w.pack)
        owners.clear(t.rules)
        points.release(w.data)
        destroy(w.oem)
        w.oem = nil
        destroy(w.root)
        t.world = nil
    end
end

local function create(prefab)
    return refs.hold(assert(prefab:call(api.instantiate, Vector3f.new(0, 0, 0)), "ST103 prefab creation failed"))
end

local function collect(t, w, scene)
    local live = {}

    for _, row in ipairs(sceneGraphs) do
        local obj = scene:call(api.find, row.guid)
        if not obj or not obj:call(api.valid) then
            return
        end

        assert(obj:call(api.name) == row[1], "wrong ST103 graph object")

        if row[6] then
            local route = assert(obj:call(api.component, t.routeType), "missing route layouter")
            if not route:get_field("_IsInitialized") then
                return
            end

            assert(route:get_field("_StageNo") == STAGE, "wrong route stage")
        end

        live[#live + 1] = obj
    end

    local expected = { Teostra_EnemyTargetLayouter_UniqueLife = true, Teostra_EnemyCombatAreaMoveLayouter = true }
    assert(w.root:call(api.name) == "Teostra_EnemyStrollLayouter", "wrong ST103 prefab")
    live[#live + 1] = w.root
    local child = w.root:call(api.transform):call(api.child)
    while child do
        local obj = child:call(api.object)
        local name = obj:call(api.name)
        assert(expected[name], "unexpected private ST103 child")
        expected[name] = nil
        live[#live + 1] = obj
        child = child:call(api.next)
    end

    if next(expected) then
        return
    end

    for _, obj in ipairs(live) do
        local graph = obj:call(api.component, t.graphType)
        if not graph or not graph:call(api.built) then
            return
        end
    end

    return live
end

local function bindWorld(t, w, scene)
    if not w.root:call(api.valid) or not w.oem:call(api.valid) then
        return
    end

    assert(w.oem:call(api.name) == "ElderDragonWeatherEffect", "wrong weather prefab")

    if not w.oem:call(api.component, t.oemType) then
        return
    end

    local live = collect(t, w, scene)
    if not live then
        return
    end

    local pack, walk, data = points.prepare(t.enemy.manager, live, STAGE, FIXED)
    assert(pack, data)
    w.pack, w.walk, w.data = pack, walk, data
    assert(owners.bind(t.rules, data.permissions))
    assert(owners.enableFlights(t.rules, function() return basin.ready(t) and t.active() end))
    assert(catalog.attach(t.enemy, pack, walk) and slots(t), "ST103 point slots unavailable")
    assert(points.verify(data, t.enemy.manager, pack))
    assert(owned(t) and t.active(), "ST103 mission changed")
    w.live, w.verified = live, true
end

local function step(t)
    assert(owned(t), t.rules.failure or "ST103 ownership changed")

    if not t.active() or t.unloading then
        if t.world then
            unload(t)
        end

        return
    end

    assert(t.rate, "missing ST103 placement preflight")

    if not basin.prepared(t) then
        assert(not t.world, "ST103 prefab lost")
        return
    end

    local scene = sceneMethod:call(nil)
    local w = t.world
    if w then
        assert(scene and scene:get_address() == w.scene, "ST103 scene changed")

        if w.verified then
            assert(w.oem:call(api.valid), "ST103 weather object lost")

            for _, obj in ipairs(w.live) do
                assert(obj:call(api.valid), "ST103 graph lost")
            end

            return
        end
    end

    local field = sdk.get_managed_singleton("app.MasterFieldManager")
    if not scene or not field or not field:call(api.stage, STAGE) or not t.enemy.manager:call(api.loaded, STAGE) then
        return
    end

    if not w then
        w = { scene = scene:get_address() }
        t.world = w
        w.root = create(t.prefabs.points)
        w.oem = create(t.prefabs.weather)
    end

    bindWorld(t, w, scene)
end

function basin.step(t)
    if not t or current ~= t or t.failure then
        return nil, t and t.failure or "inactive ST103 ticket"
    end

    local ok, why = pcall(step, t)
    if not ok then
        fail(t, why)
        pcall(unload, t)
        return nil, t.failure
    end

    return true
end

local function bind(t, actor, holder)
    assert(basin.ready(t) and t.active() and not t.actor, "ST103 actor unavailable")
    assert(holder and holder:get_type_definition():is_a("app.cEnemyContextHolder"), "invalid enemy holder")
    local context = assert(holder:get_field("_Em"), "missing ST103 context")
    assert(context:call(api.enemy) == EM and context:get_field("StoryTargetID") == 101, "wrong ST103 actor")
    assert(actor and actor:call(api.valid), "invalid ST103 actor")
    t.host = assert(weather.prepare(810001, STAGE, FIXED, 1961958400, actor, t.world.oem, t.ambient))
    t.actor = actor:get_address()
end

function basin.bind(t, actor, holder)
    local ok, why = pcall(bind, t, actor, holder)
    if not ok then
        return nil, why
    end

    return true
end

function basin.attached(t, actor)
    return t ~= nil and current == t and actor ~= nil and t.actor == actor:get_address() and t.host ~= nil
        and t.world ~= nil and t.world.verified and not t.unloading and not t.failure and not t.rules.failure
end

function basin.update(t, player, dead)
    if not basin.ready(t) or not t.host then
        return nil, "inactive ST103 actor"
    end

    if not t.active() then
        stopWeather(t)
        return true
    end

    return weather.update(t.host, player, dead)
end

function basin.unbind(t, actor)
    if not t or current ~= t or not actor or actor:get_address() ~= t.actor then
        return false
    end

    stopWeather(t)
    t.actor = nil
    return true
end

function basin.drain(t)
    if not t or t ~= current or t.actor or t.active() then
        return false
    end

    local ok, why = pcall(unload, t)
    if not ok then
        core.fail("Teostra ST103", why)
    end

    return ok
end

local function mine(t, args)
    return t and sdk.to_int64(args[2]) == t.enemy.manager:get_address()
end

local function stage(args, leaving)
    local t = current
    if mine(t, args) and sdk.to_int64(args[3]) & 0xffffffff == STAGE then
        local notify = leaving and not t.unloading and t.onUnload
        t.unloading = leaving

        if leaving then
            local ok, why = pcall(unload, t)
            if ok and notify then
                ok, why = pcall(notify)
            end

            if not ok then
                fail(t, why)
            end
        end
    end
end

local function target(t)
    local layout = arrays.entry(t.enemy.manager:get_field("_LayoutInfoArray"), STAGE)
    if not layout or not layout:get_type_definition():is_a("app.EnemyManager.cLayoutInfo") or layout:call(api.layoutType) ~= 0 then
        return
    end

    local list = layout:get_field("MainTargetInfoList")
    local count = list and list:call(api.count) or 0
    for i = 0, count - 1 do
        local row = list:call(api.item, i)

        -- The copy constructor at 0x4779143 keeps the source difficulty object and copies the route GUID.
        if row and same(row:get_field("_DifficultyRankId"), t.rate) then
            return layout, row, count
        end
    end
end

local function block(t, dispatch)
    local manager = t.enemy.manager
    if not dispatch and (manager:call(api.flow) ~= 1 or manager:get_field("CurrentLayoutChangeStage") ~= STAGE) then
        return false
    end

    local layout, row, count = target(t)
    if not row then
        return false
    end

    if not t.active() then
        return dispatch
    end

    assert(count == 1 and guid(layout:get_field("BossLayoutIDForMission")) == SUBBOSS
        and placement(row) and placement(t.source), "private ST103 placement changed")

    if not basin.ready(t) then
        return true
    end

    local scene = sceneMethod:call(nil)
    assert(scene and scene:get_address() == t.world.scene, "ST103 scene changed before spawn")

    for _, obj in ipairs(t.world.live) do
        assert(obj:call(api.valid), "ST103 graph lost before spawn")
    end

    return false
end

local function gate(args, dispatch)
    local t = current
    if not mine(t, args) or not t.rate or dispatch and sdk.to_int64(args[3]) & 0xffffffff ~= STAGE then
        return
    end

    -- WAIT_EXIT calls createMainTargetContext at 0xa021004 before the context hooks run.
    local ok, skip = pcall(block, t, dispatch)
    if not ok then
        fail(t, skip)
    end

    if not ok or skip then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function combat(args)
    local t = current
    if not mine(t, args) or sdk.to_int64(args[4]) & 0xffffffff ~= EM or not basin.ready(t) or not t.active() then
        return
    end

    local node = points.combat(t.world.data, sdk.to_int64(args[5]) & 0xffffffff)
    if not node then
        return
    end

    -- The vec3 output at 0xa02889f carries the managed byref tag.
    local address = sdk.to_int64(args[3]) & 0x7fffffffffffffff
    assert(address ~= 0, "missing combat position output")
    local output = sdk.to_ptr(address)
    local position = node:call(api.position)

    for _, axis in ipairs({ "x", "y", "z" }) do
        sdk.set_native_field(output, vec3, axis, position[axis])
    end

    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function post(value)
    return value
end

function basin.install()
    if installed ~= nil then
        return installed
    end

    installed = false
    local manager = assert(sdk.find_type_definition("app.EnemyManager"))
    local guids = assert(sdk.find_type_definition("System.Guid"))
    vec3 = assert(sdk.find_type_definition("via.vec3"))
    assert(sdk.set_native_field and thread.get_hook_storage)
    sceneMethod = assert(sdk.find_type_definition("via.SceneManager"):get_method(api.scene))
    destroyMethod = assert(sdk.find_type_definition("via.GameObject"):get_method(api.destroy))

    for _, row in ipairs(sceneGraphs) do
        row.guid = ValueType.new(guids)

        for i = 2, 5 do
            row.guid:write_dword((i - 2) * 4, row[i])
        end
    end

    sdk.hook(assert(manager:get_method(api.begin)), function(args) stage(args, false) end, post)
    core.shared_pre("app.EnemyManager", api.unload, function(args) stage(args, true) end)
    assert(residents.beforeLayout(function(args) return gate(args, false) end))
    sdk.hook(assert(manager:get_method(api.spawn)), function(args) return gate(args, true) end, post)

    assert(residents.beforeCombat(combat))

    installed = true
    return true
end

local function prepare(t)
    local e = t.enemy
    assert(e and e.id == EM and e.fixed == FIXED and catalog.owns(e) and slots(t), "invalid Teostra catalog")
    assert(t.ambient == 1716823845 and type(t.active) == "function", "missing ST103 dependencies")
    assert(t.onUnload == nil or type(t.onUnload) == "function", "invalid ST103 unload handler")
    assert(basin.install(), "missing ST103 methods")
    t.graphType = assert(sdk.typeof("via.pointgraph.PointGraph"))
    t.routeType = assert(sdk.typeof("app.EnemyAreaMoveRouteLayouter"))
    t.oemType = assert(sdk.typeof("via.effect.script.ObjectEffectManager2"))
    t.rules = assert(owners.reserve(e.manager, EM, FIXED))
    load(t, "points", POINTS)
    load(t, "weather", WEATHER)
end

local function close(t)
    unload(t)
    owners.release(t.rules)

    for _, prefab in pairs(t.prefabs) do
        prefab:call(api.standby, false)
    end

    for i = #t.refs, 1, -1 do
        refs.drop(t.refs[i])
        t.refs[i] = nil
    end

    current = nil
end

function basin.prepare(enemy, ambientGroup, active, onUnload)
    if current then
        return nil, "ST103 in use"
    end

    local t = { enemy = enemy, ambient = ambientGroup, active = active, onUnload = onUnload, refs = {}, prefabs = {} }
    local ok, why = pcall(prepare, t)
    if not ok then
        local closed, reason = pcall(close, t)
        if not closed then
            current, t.failure = t, reason
            return nil, reason, t
        end

        return nil, why
    end

    current = t
    return t
end

function basin.cleanup(t)
    if not t or current ~= t or t.actor then
        return nil, "ST103 ticket unavailable or actor still bound"
    end

    local ok, why = pcall(close, t)
    if not ok then
        return nil, why
    end

    return true
end

return basin
