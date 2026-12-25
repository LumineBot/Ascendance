local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local points = {}

local api = core.api {
    component = { "via.GameObject", "getComponent(System.Type)" },
    built = { "via.pointgraph.PointGraph", "get_IsBuilded()" },
    graphCount = { "via.pointgraph.PointGraph", "get_GraphCount()" },
    graph = { "via.pointgraph.PointGraph", "GetGraph(System.UInt32)" },
    validGraph = { "via.pointgraph.GraphData", "get_Valid()" },
    graphId = { "via.pointgraph.GraphData", "get_Id()" },
    shared = { "via.pointgraph.GraphData", "get_SharedData()" },
    pointCount = { "via.pointgraph.GraphData", "get_PointCount()" },
    point = { "via.pointgraph.GraphData", "GetPoint(System.UInt32)" },
    valid = { "via.pointgraph.PointData", "get_Valid()" },
    owner = { "via.pointgraph.PointData", "get_OwnerGraphId()" },
    instance = { "via.pointgraph.PointData", "get_InstanceId()" },
    position = { "via.pointgraph.PointData", "get_Position()" },
    attributes = { "via.pointgraph.PointData", "get_Attributes()" },
    area = { "app.point_graph_data.EnemyAreaMove", "get_AreaNo()" },
    combatSetup = { "app.point_graph_data.enemy_combat_areamove_point.EmCombatAreaMovePoint", "setup()" },
    combatArea = { "app.point_graph_data.enemy_combat_areamove_point.EmCombatAreaMovePoint", "get_AreaNo()" },
    areaId = { "app.EnemyManager", "getAreaIDNearPoint(via.vec3, app.FieldDef.STAGE)" },
    areaNo = { "app.EnemyManager", "getAreaNoNearPoint(via.vec3, app.FieldDef.STAGE)" },
    routes = { "app.EnemyManager", "get_RouteManager()" },
    flight = { "app.cEnemyRouteManager", "getRouteInfo(app.cEnemyRouteManager.ROUTE_CATEGORY, System.Int32, System.Int32, app.EnemyDef.ID, System.UInt32)" },
    destinations = { "app.cEnemyRouteManager", "getDestAreas(app.cEnemyRouteManager.ROUTE_CATEGORY, System.Int32, app.EnemyDef.ID, System.UInt32)" },
    destCount = { "System.Collections.Generic.List`1<System.Int32>", "get_Count()" },
    destination = { "System.Collections.Generic.List`1<System.Int32>", "get_Item(System.Int32)" },
    liveTargets = { "app.EnemyManager", "getTargetPointList(app.EnemyDef.ID, app.point_graph_data.enemy_target_point.EnemyTargetPoint.CATEGORY)" },
    condition = { "app.point_graph_data.enemy_stroll_point.EnemyStrollPoint.cSearchCondition", ".ctor(System.Int32, app.EnemyDef.ID, app.EnemyDef.CATEGORY, System.Int32, System.Int64, System.UInt64)" },
    findStroll = { "app.EnemyManager", "searchStrollPointList(app.point_graph_data.enemy_stroll_point.EnemyStrollPoint.cSearchCondition, System.Boolean)" },
    stroll = { "System.Collections.Generic.List`1<app.point_graph_data.enemy_stroll_point.EnemyStrollPoint>", "get_Item(System.Int32)" },
    start = { "app.cEnemyRouteManager.cRoute", "get_StartPoint()" },
    goal = { "app.cEnemyRouteManager.cRoute", "get_GoalPoint()" },
    hasArea = { "System.Collections.Generic.Dictionary`2<System.Int32,app.cEnemyRouteManager.cAreaRouteInfo>", "ContainsKey(System.Int32)" },
    getArea = { "System.Collections.Generic.Dictionary`2<System.Int32,app.cEnemyRouteManager.cAreaRouteInfo>", "get_Item(System.Int32)" },
    hasRoutes = { "System.Collections.Generic.Dictionary`2<System.Int32,System.Collections.Generic.List`1<app.cEnemyRouteManager.cRoute>>", "ContainsKey(System.Int32)" },
    getRoutes = { "System.Collections.Generic.Dictionary`2<System.Int32,System.Collections.Generic.List`1<app.cEnemyRouteManager.cRoute>>", "get_Item(System.Int32)" },
    count = { "System.Collections.Generic.List`1<app.cEnemyRouteManager.cRoute>", "get_Count()" },
    route = { "System.Collections.Generic.List`1<app.cEnemyRouteManager.cRoute>", "get_Item(System.Int32)" },
    targetSetup = { "app.point_graph_data.enemy_target_point.EnemyTargetPoint", "setup(System.Int32)" },
    targetArea = { "app.point_graph_data.enemy_target_point.EnemyTargetPoint", "get_AreaID()" },
    setTargetArea = { "app.point_graph_data.enemy_target_point.EnemyTargetPoint", "set_AreaID(System.Int32)" },
    targetIndex = { "app.point_graph_data.enemy_target_point.EnemyTargetPoint", "get_UniqueIndex()" },
    category = { "app.point_graph_data.enemy_target_point.EnemyTargetPoint", "get_Category()" },
    strollSetup = { "app.point_graph_data.enemy_stroll_point.EnemyStrollPoint", "setup(System.Int32)" },
    strollArea = { "app.point_graph_data.enemy_stroll_point.EnemyStrollPoint", "get_AreaNo()" },
    setStrollArea = { "app.point_graph_data.enemy_stroll_point.EnemyStrollPoint", "set_AreaNo(System.Int32)" },
    strollIndex = { "app.point_graph_data.enemy_stroll_point.EnemyStrollPoint", "get_UniqueIndex()" },
    collect = { "app.point_graph_data.enemy_stroll_point.EnemyStrollPoint", "collectLinkPoint(app.point_graph_data.enemy_stroll_point.EnemyStrollPoint)" },
    initPack = { "app.EnemyManager.TargetPointCategoryPack", ".ctor()" },
    initTargets = { "System.Collections.Generic.List`1<app.point_graph_data.enemy_target_point.EnemyTargetPoint>", ".ctor()" },
    initStroll = { "System.Collections.Generic.List`1<app.point_graph_data.enemy_stroll_point.EnemyStrollPoint>", ".ctor()" },
    addTarget = { "System.Collections.Generic.List`1<app.point_graph_data.enemy_target_point.EnemyTargetPoint>", "Add(app.point_graph_data.enemy_target_point.EnemyTargetPoint)" },
    addStroll = { "System.Collections.Generic.List`1<app.point_graph_data.enemy_stroll_point.EnemyStrollPoint>", "Add(app.point_graph_data.enemy_stroll_point.EnemyStrollPoint)" },
    targets = { "System.Collections.Generic.List`1<app.point_graph_data.enemy_target_point.EnemyTargetPoint>", "get_Count()" },
    strolls = { "System.Collections.Generic.List`1<app.point_graph_data.enemy_stroll_point.EnemyStrollPoint>", "get_Count()" },
}

local area = "app.point_graph_data.EnemyAreaMove"
local combat = "app.point_graph_data.enemy_combat_areamove_point.EmCombatAreaMovePoint"
local entrance = "app.point_graph_data.EnemyRoute_Entrance"
local fly = "app.point_graph_data.EnemyRoute_AreaMoveFly"
local sleep = "app.point_graph_data.enemy_target_point.EnemySleepPoint"
local stroll = "app.point_graph_data.enemy_stroll_point.EnemyStrollPoint"
local life = "app.point_graph_data.enemy_target_point.EnemyUniqueLifeActionPoint"
local mainNest = 0x322f56fd00070417
local privateStroll = 0x0fb8312a16251650

-- ST103 POGs in beta list order. Last columns give area numbers or the first unique index.
local graphs = {
    { area, 0x9be00d64450ea02b, 17 },
    { combat, 0x3a901aab9cc2fe32, 17 },
    { entrance, 0x50436f9811b4c9c7, 22, 2 },
    { entrance, 0xb984c5b8c4e14151, 12, 7 },
    { entrance, 0x872600ac65307823, 14, 15 },
    { fly, 0x1d17b7e9c09f48a9, 4, 1, 2 },
    { fly, 0xbec18e04772fe9c9, 3, 2, 8 },
    { fly, 0x8881d0fc2fe004e7, 4, 2, 4 },
    { fly, 0xea4fa99e9eba0cc6, 5, 3, 7 },
    { fly, 0x4432adac7fd59285, 4, 8, 7 },
    { fly, 0x5c44af11031f49ed, 7, 8, 9 },
    { fly, 0x5e0cd5c0669f0ca5, 4, 8, 12 },
    { fly, 0xac79f9cd93400d31, 4, 8, 10 },
    { fly, 0xad278f6468b55025, 4, 9, 13 },
    { fly, 0xd26a180aa547d9bf, 3, 4, 5 },
    { fly, 0x94c9c713d7d942dd, 4, 4, 6 },
    { fly, 0xc94d0b2e57e4924b, 7, 14, 16 },
    { fly, 0x013deb285607cb08, 13, 15, 17 },
    { fly, 0xe8b767cc0d21ba55, 4, 13, 15 },
    { sleep, 0x7312f600e55271d7, 6, 20300012 },
    { sleep, mainNest, 6, 20300024 },
    { stroll, 0x9172c1600519f7dd, 17, 200000 },
    { stroll, privateStroll, 13, 200147 },
    { life, 0xf69e0ef36b466c08, 20, 20900135 },
}

local wanted = {}

for _, row in ipairs(graphs) do
    wanted[row[2]] = row
end

local function name(obj)
    return obj:get_type_definition():get_full_name()
end

local animal = 0x3784b69b4d2bd0f0
local excluded = { [0xa388bc1be2aecfc6] = 17, [0x11eca4b7e6dac468] = 4, [animal] = 5 }
local indirect = { [0x9172c1600519f7dd] = true, [0x5c44af11031f49ed] = true, [0xe8b767cc0d21ba55] = true }

local function permission(rules, graph, id, row)
    local shared = assert(graph:call(api.shared), "missing ST103 graph metadata")

    if id == animal then
        assert(shared:get_type_definition():is_a("app.point_graph_data.AnimalPopAreaPointData.cSharedData"), "invalid animal data")
        local info = shared:get_field("_TargetInfo")
        assert(info and info:get_type_definition():is_a("app.point_graph_data.AnimalPopAreaPointData.cTargetInfo"), "invalid animal target")
        local param = info:get_field("_Param")
        assert(shared:get_field("_EmId") == -540077248 and name(param) == "app.point_graph_data.AnimalPopAreaPointData.cTargetParam_Enemy", "unexpected animal target")
        rules[#rules + 1] = { box = assert(param:get_field("_EnemyCheckBox")), direct = false, enabled = false }
        return
    end

    local box = assert(shared:get_field("_OwnerEnemyInfo"), "missing ST103 owner")
    local allowed = row ~= nil
    rules[#rules + 1] = { box = box, direct = allowed and not indirect[id], category = id == 0x9172c1600519f7dd, enabled = allowed }

    if row and row[1] == sleep then
        assert(shared:get_type_definition():is_a("app.point_graph_data.enemy_target_point.EnemySleepPoint.cSharedData"), "invalid sleep data")
        local nest = assert(shared:get_field("_MainNestEnemy"), "missing nest owner")
        rules[#rules + 1] = { box = nest, direct = id == mainNest, enabled = id == mainNest }
    end
end

local function collect(live, rules)
    local found = {}
    local pg = assert(sdk.typeof("via.pointgraph.PointGraph"))

    for _, obj in ipairs(live) do
        local component = obj

        if name(obj) == "via.GameObject" then
            component = obj:call(api.component, pg)
        end

        if component and name(component) == "via.pointgraph.PointGraph" and component:call(api.built) then
            for i = 0, component:call(api.graphCount) - 1 do
                local graph = component:call(api.graph, i)
                local id = graph:call(api.validGraph) and graph:call(api.graphId)
                local row = wanted[id]
                if row then
                    assert(not found[id] and graph:call(api.pointCount) == row[3], "duplicate or altered ST103 graph")
                    local nodes = {}

                    for j = 1, row[3] do
                        local node = graph:call(api.point, j - 1)
                        assert(name(node) == row[1] and node:call(api.valid) and node:call(api.owner) == id, "invalid ST103 point")
                        nodes[j] = node
                    end

                    found[id] = nodes

                    if row[1] ~= area then
                        permission(rules, graph, id, row)
                    end
                elseif excluded[id] then
                    assert(not found[id] and graph:call(api.pointCount) == excluded[id], "altered ST103 exclusions")
                    found[id] = true
                    permission(rules, graph, id)
                end
            end
        end
    end

    for _, row in ipairs(graphs) do
        assert(found[row[2]], ("missing ST103 graph %016x"):format(row[2]))
    end

    assert(#rules == 28, "missing ST103 owner exclusions")

    return found
end

local function pin(state, kind, init)
    assert(init, kind)
    local obj = assert(sdk.create_instance(kind, true), kind):add_ref()
    state.refs[#state.refs + 1] = obj
    obj:call(init)
    return obj
end

local function checkArea(n)
    assert(n >= 1 and n <= 17, "unresolved ST103 area")
    return n
end

local function checkAreaId(id)
    assert(id >> 8 == 2, "wrong field on ST103 point")
    checkArea(id & 255)
    return id
end

local function samePoint(a, b)
    return a and a:call(api.owner) == b:call(api.owner) and a:call(api.instance) == b:call(api.instance)
end

-- Both directions live in the start point dictionary. The graph ID map keeps just one.
local function addRoute(state, dictionary, from, to, first, last)
    from = 0x200 | from
    to = 0x200 | to
    assert(dictionary:call(api.hasArea, from), "no ST103 route origin")
    local origin = dictionary:call(api.getArea, from)
    assert(origin and origin:get_type_definition():is_a("app.cEnemyRouteManager.cAreaRouteInfo"), "invalid area routes")
    local info = origin:get_field("_AreaMoveRouteInfo")
    assert(info and info:get_type_definition():is_a("app.cEnemyRouteManager.cAreaRouteInfo.cCategoryRouteInfo"), "invalid flight routes")
    local dest = info:get_field("_StartPointDict")
    assert(dest:call(api.hasRoutes, to), "no ST103 route destination")
    local routes = dest:call(api.getRoutes, to)
    for i = 0, routes:call(api.count) - 1 do
        local route = routes:call(api.route, i)
        if samePoint(route:call(api.start), first) and samePoint(route:call(api.goal), last) then
            local edges = state.flights[from] or {}
            state.flights[from] = edges
            local attr = first:call(api.attributes)
            assert(attr & 2049 == 2049, "invalid flight origin")
            edges[#edges + 1] = { to = to, attr = attr, route = route }
            return
        end
    end

    error(("missing ST103 flight %d to %d"):format(from & 255, to & 255))
end

local function readRoutes(state, manager, all)
    local dictionary = manager:call(api.routes):get_field("_RouteInfoDictionary")

    for _, row in ipairs(graphs) do
        local kind, id, count, a, b = table.unpack(row)
        local nodes = all[id]

        if kind == fly then
            addRoute(state, dictionary, a, b, nodes[1], nodes[count])
            addRoute(state, dictionary, b, a, nodes[count], nodes[1])
        elseif kind == entrance then
            for _, pt in ipairs(nodes) do
                local attr = pt:call(api.attributes)
                if attr & 0x21 == 0x21 then
                    state.entry[a] = pt
                elseif attr & 0x22 == 0x22 then
                    state.entryEnd[a] = pt
                elseif attr & 0x41 == 0x41 then
                    state.exit[a] = pt
                end
            end

            assert(state.entry[a] and state.entryEnd[a] and state.exit[a], "missing ST103 entrance")
        elseif kind == area then
            for _, pt in ipairs(nodes) do
                local n = checkArea(pt:call(api.area))
                assert(not state.area[n], "duplicate ST103 area")
                state.area[n] = pt
            end
        end
    end
end

local function populate(state, manager, live)
    local all = collect(live, state.permissions)
    readRoutes(state, manager, all)

    local targetType = "System.Collections.Generic.List`1<app.point_graph_data.enemy_target_point.EnemyTargetPoint>"
    local pack = pin(state, "app.EnemyManager.TargetPointCategoryPack", api.initPack)
    local targets = pack:get_field("_TargetPointList")
    assert(arrays.length(targets) == 13, "unexpected target pack length")
    local rest = pin(state, targetType, api.initTargets)
    local unique = pin(state, targetType, api.initTargets)
    local walk = pin(state, "System.Collections.Generic.List`1<app.point_graph_data.enemy_stroll_point.EnemyStrollPoint>", api.initStroll)

    for _, row in ipairs(graphs) do
        local kind, id, _, start = table.unpack(row)
        local nodes = all[id]

        if kind == stroll then
            for i, pt in ipairs(nodes) do
                local index = start + i - 1

                if id == privateStroll then
                    pt:call(api.strollSetup, index)
                end

                assert(pt:call(api.strollIndex) == index, "unexpected stroll index")
                walk:call(api.addStroll, pt)
            end

            for _, pt in ipairs(nodes) do
                if id == privateStroll then
                    pt:call(api.collect, pt)
                    local n = manager:call(api.areaNo, pt:call(api.position), 2)
                    pt:call(api.setStrollArea, checkArea(n))
                end

                checkArea(pt:call(api.strollArea))
            end
        elseif kind == sleep or kind == life then
            local category = kind == sleep and 3 or 9
            local list = kind == sleep and rest or unique

            for i, pt in ipairs(nodes) do
                local index = start + i - 1

                if kind == life then
                    pt:call(api.targetSetup, index)
                    local packed = manager:call(api.areaId, pt:call(api.position), 2)
                    pt:call(api.setTargetArea, checkAreaId(packed))
                end

                assert(pt:call(api.category) == category and pt:call(api.targetIndex) == index, "unexpected target category or index")
                checkAreaId(pt:call(api.targetArea))
                list:call(api.addTarget, pt)
            end
        elseif kind == combat then
            for _, pt in ipairs(nodes) do
                pt:call(api.combatSetup)
                local n = checkArea(pt:call(api.combatArea))
                assert(not state.combat[n], "duplicate ST103 combat area")
                state.combat[n] = pt
            end
        end
    end

    targets:call("Set", 3, rest)
    targets:call("Set", 9, unique)
    assert(arrays.entry(targets, 3):call(api.targets) == 12 and arrays.entry(targets, 9):call(api.targets) == 20, "incomplete targets")
    assert(walk:call(api.strolls) == 30, "incomplete stroll points")
    return pack, walk
end

function points.release(state)
    if state and state.refs then
        local refs = state.refs

        for k in pairs(state) do
            state[k] = nil
        end

        for i = #refs, 1, -1 do
            refs[i]:release()
        end
    end
end

function points.prepare(manager, liveObjects, stage, fixedID)
    if stage ~= 2 or fixedID ~= 18117 then
        return nil, nil, "expected ST103 and Teostra"
    end

    local state = { refs = {}, flights = {}, entry = {}, entryEnd = {}, exit = {}, area = {}, combat = {}, permissions = { fixed = fixedID } }
    local ok, pack, walk = pcall(populate, state, manager, liveObjects)
    if not ok then
        points.release(state)
        return nil, nil, tostring(pack)
    end

    return pack, walk, state
end

-- EnemyUtil.getRandomPosInStroll at 0x563ff71 builds this search before drawing its random offset.
function points.verify(state, manager, pack)
    local targets = pack:get_field("_TargetPointList")

    for _, category in ipairs({ 3, 9 }) do
        local actual = manager:call(api.liveTargets, 161, category)
        assert(actual and actual:get_address() == arrays.entry(targets, category):get_address(), "ST103 target dispatch failed")
    end

    local query = assert(sdk.create_instance("app.point_graph_data.enemy_stroll_point.EnemyStrollPoint.cSearchCondition"))
    query:call(api.condition, 8, 161, 0, 0, 0, 1)
    local candidates = manager:call(api.findStroll, query, true)
    assert(candidates and candidates:call(api.strolls) > 0, "missing area 8 start point")

    for i = 0, candidates:call(api.strolls) - 1 do
        local pt = candidates:call(api.stroll, i)
        assert(pt:call(api.owner) == privateStroll and pt:call(api.strollArea) == 8, "wrong area 8 start point")
    end

    local routes = manager:call(api.routes)

    -- EmParamAreaMove._UseFixedRouteBit covers FLY and GROUND at 0x6727027.
    local mask = 3072

    for n in pairs(state.area) do
        local from = 0x200 | n
        local edges = state.flights[from] or {}
        local list = routes:call(api.destinations, 0, from, 161, mask)
        local count = list and list:call(api.destCount) or 0
        assert(count == #edges, "unexpected ST103 route count")
        local available = {}

        for i = 0, count - 1 do
            available[list:call(api.destination, i)] = true
        end

        for _, edge in ipairs(edges) do
            assert(available[edge.to], "unexpected ST103 route destination")
            local route = routes:call(api.flight, 0, from, edge.to, 161, mask)
            assert(route and route:get_address() == edge.route:get_address(), "ST103 flight dispatch failed")
        end
    end

    return true
end

function points.combat(state, n)
    if state and state.combat then
        return state.combat[n]
    end
end

return points
