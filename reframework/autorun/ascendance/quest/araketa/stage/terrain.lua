local core = require("ascendance.core")
local identity = require("ascendance.enemy.identity")
local refs = require("ascendance.enemy.refs")
local catalog = require("ascendance.enemy.catalog")
local owners = require("ascendance.enemy.owners")
local residents = require("ascendance.enemy.residents")
local arrays = require("ascendance.enemy.arrays")
local terrain = {}
local current, sceneMethod, destroyMethod
local hooks, combatScope = {}, {}

local bindings = {
    path = { "via.Prefab", "get_Path()" },
    queued = { "via.Prefab", "get_Standby()" },
    ready = { "via.Prefab", "get_Ready()" },
    spawn = { "via.Prefab", "instantiate(via.vec3)" },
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
    stage = { "app.MasterFieldManager", "isLoadedStage(app.FieldDef.STAGE)" },
    stageExit = { "app.EnemyManager", "evStageUnloadBegin(app.FieldDef.STAGE)" },
    stageReady = { "app.EnemyManager", "onStageLoadEnd(app.FieldDef.STAGE)" },
    loaded = { "app.EnemyManager", "isReadyCreateEm(app.FieldDef.STAGE)" },
    built = { "via.pointgraph.PointGraph", "get_IsBuilded()" },
    count = { "via.pointgraph.PointGraph", "get_GraphCount()" },
    graph = { "via.pointgraph.PointGraph", "GetGraph(System.UInt32)" },
    validGraph = { "via.pointgraph.GraphData", "get_Valid()" },
    graphId = { "via.pointgraph.GraphData", "get_Id()" },
    shared = { "via.pointgraph.GraphData", "get_SharedData()" },
    points = { "via.pointgraph.GraphData", "get_PointCount()" },
    point = { "via.pointgraph.GraphData", "GetPoint(System.UInt32)" },
    validPoint = { "via.pointgraph.PointData", "get_Valid()" },
    owner = { "via.pointgraph.PointData", "get_OwnerGraphId()" },
    flags = { "app.cEnemyCheckBoxBase", "setup()" },
    sharedPoint = { "via.pointgraph.PointData", "get_SharedData()" },
    allowed = { "app.cEnemyCheckBox", "isEnable(app.EnemyDef.ID)" },
    newPack = { "app.EnemyManager.TargetPointCategoryPack", ".ctor()" },
    newTargets = { "System.Collections.Generic.List`1<app.point_graph_data.enemy_target_point.EnemyTargetPoint>", ".ctor()" },
    newStroll = { "System.Collections.Generic.List`1<app.point_graph_data.enemy_stroll_point.EnemyStrollPoint>", ".ctor()" },
    addTarget = { "System.Collections.Generic.List`1<app.point_graph_data.enemy_target_point.EnemyTargetPoint>", "Add(app.point_graph_data.enemy_target_point.EnemyTargetPoint)" },
    addStroll = { "System.Collections.Generic.List`1<app.point_graph_data.enemy_stroll_point.EnemyStrollPoint>", "Add(app.point_graph_data.enemy_stroll_point.EnemyStrollPoint)" },
    targetCategory = { "app.point_graph_data.enemy_target_point.EnemyTargetPoint", "get_Category()" },
    routes = { "app.EnemyManager", "get_RouteManager()" },
    flight = { "app.cEnemyRouteManager", "getRouteInfo(app.cEnemyRouteManager.ROUTE_CATEGORY, System.Int32, System.Int32, app.EnemyDef.ID, System.UInt32)" },
    guid = { "app.point_graph_data.ContextLayoutEnemy.cSharedData", "get_InstanceGuid()" },
    start = { "app.point_graph_data.EnemyRoute_AreaMove.cSharedData", "get_AreaNo0()" },
    endArea = { "app.point_graph_data.EnemyRoute_AreaMove.cSharedData", "get_AreaNo1()" },
    reverse = { "app.point_graph_data.EnemyRoute_AreaMove.cSharedData", "get_IsReversible()" },
    layout = { "app.EnemyManager", "getLayoutInfo(app.FieldDef.STAGE)" },
    population = { "app.EnemyManager", "getBossZakoCount()" },
    schedule = { "app.cEmModuleArea.mcAreaMoveScheduleChecker", "updateAreaMoveSchedule(app.cEnemyContextHolder, System.Nullable`1<via.vec3>, app.mcEnemyAreaMoveCoordinator.cSchedule)" },
    relay = { "app.mcEnemyAreaMoveCoordinator.<>c__DisplayClass90_0", "<makeAreaMoveRoute>g__removeIgnoreAreaId|12(System.Collections.Generic.List`1<System.Int32>, System.Collections.Generic.List`1<System.Int32>, System.Collections.Generic.List`1<System.Int32>, System.Boolean)" },
    goal = { "app.cEnemyBrowser", "get_AreaMoveGoalPos()" },
    context = { "app.cEnemyContextHolder", "get_Em()" },
    species = { "app.cEnemyContext", "get_EmID()" },
    request = { "app.ContextLayouter", "requestCreateContextEnemy()" },
    create = { "app.ContextLayouter", "createContextEnemy(via.pointgraph.GraphData, System.UInt32, System.Boolean)" },
    handles = { "System.Collections.Generic.List`1<app.CONTEXT_HANDLE>", "get_Count()" },
    mainCount = { "System.Collections.Generic.List`1<app.user_data.EnemyLayoutDataBossZako.cMainTarget>", "get_Count()" },
    mainTarget = { "System.Collections.Generic.List`1<app.user_data.EnemyLayoutDataBossZako.cMainTarget>", "get_Item(System.Int32)" },
    dropMain = { "System.Collections.Generic.List`1<app.user_data.EnemyLayoutDataBossZako.cMainTarget>", "Clear()" },
}

local api = core.api(bindings)

local function retain(t, obj)
    local ref = refs.hold(assert(obj))
    t.refs[#t.refs+1]=ref
    return ref
end

local function create(t, key)
    local obj = retain(t, sdk.create_instance(bindings[key][1]))
    obj:call(api[key])
    return obj
end

local function release(t)
    for i=#t.refs,1,-1 do
        refs.drop(t.refs[i])
        t.refs[i]=nil
    end
end

local function sameGuid(value, words)
    for i=1,4 do
        if value:read_dword((i-1)*4) & 0xffffffff ~= words[i] then
            return false
        end
    end

    return true
end

local function failed(t, reason)
    if not t.failure then
        t.failure = tostring(reason)
        core.fail("Araketa terrain",reason)
    end

    return nil,t.failure
end

local function owned(t,playing)
    if not t or t~=current or t.closed then
        return false
    end

    if t.residents then
        local check=playing and residents.bound or residents.owns
        return t.residents.enemy==t.enemy and core.same(t.manager,t.residents.manager)
            and check(t.residents)
    end

    return catalog.owns(t.enemy) and core.same(t.manager,sdk.get_managed_singleton("app.EnemyManager"))
end

local function visiting(t)
    return t.visiting ~= nil and t.visiting()
end

-- The active quest is set at acceptance. changeLayout writes the boss GUID at 0xa0218b1.
function terrain.applies(t)
    if not t or t~=current or not t.selected() then
        return false
    end

    if visiting(t) then
        return true
    end

    local layout=t.manager:call(api.layout,t.data.stage)
    return layout~=nil and sameGuid(layout:get_field("BossLayoutIDForMission"),t.data.boss)
end

local function live(t)
    return t and t.armed and t.world and t.world.ready and not t.retiring and not t.loading
        and not t.failure and not t.rules.failure and t.active() and terrain.applies(t)
end

-- Retry can reuse the accepted quest while unloading all of its field graphs.
local function transition(args,loading)
    local t=current
    if not t or not t.manager or not t.data or t.manager:get_address()~=sdk.to_int64(args[2])
        or sdk.to_int64(args[3]) & 0xffffffff ~= t.data.stage then
        return
    end

    t.loading=loading
    local w=t.world
    if not loading or not w or t.retiring then
        return
    end

    t.retiring=true

    if t.onUnload then
        w.depth=w.depth+1
        local ok,result,reason=pcall(t.onUnload)
        w.depth=w.depth-1

        if not ok or result~=true then
            failed(t,not ok and result or reason or "Field scene cleanup failed")
        end
    end
end

-- 0x7f27494 checks the layout GUID. Use the next graph index for makeStaticContextId.
local function subboss(t,w)
    local host=w.host
    local count=w.stock:call(api.count)

    assert(host:get_field("_StageNo")==t.data.stage and host:get_field("_LayoutTypeEm")==w.layout
        and host:get_field("_ContextEnabled") and count==w.index and count<256, "Subboss layout changed")
    assert(t.manager:call(api.population)+w.size<=200, "No space for the Araketa subbosses")
    local handles=host:get_field("_CreatedContextHandleList")
    local before=handles:call(api.handles)
    host:call(api.create,w.graph,count,false)
    local added=handles:call(api.handles)-before
    -- A pass for this stage removes the herd first (0xa021c40). Rows without a keep ID are always created again.
    assert(added==w.size or w.created and added>=0 and added<=(w.field and w.size or 0), "Incomplete Araketa subboss placement")
    w.created=true
end

local function place(t)
    local w=t.world
    w.depth=w.depth+1
    local ok,reason=pcall(subboss,t,w)
    w.depth=w.depth-1

    if not ok then
        failed(t,reason)
    end
end

local function request(args)
    local t=current
    if not t or not t.world or not t.world.ready or sdk.to_int64(args[2])~=t.world.host:get_address()
        or t.manager:get_field("CurrentLayoutChangeStage")~=t.data.stage or not live(t) then
        return
    end

    place(t)
end

-- cLayoutInfo.clear (0x3b229d0) keeps the main targets. A visit's layout would place the last quest's alpha again (0xa0228d0).
local function forget(t)
    local layout=t.manager:call(api.layout,t.data.stage)
    local list=layout and layout:get_field("MainTargetInfoList")
    if list and list:call(api.mainCount)>0 and list:call(api.mainTarget,0):get_field("_EmID")==t.enemy.fixed then
        list:call(api.dropMain)
    end
end

-- The three callers pass only the species to getEnemyCombatAreaMovePos.
local function entering(args,site)
    local t=current
    if not t or not t.world or not t.world.ready or t.data.combat~=false then
        return
    end

    local key=sdk.to_int64(args[site=="goal" and 2 or 1])
    local entry={world=t.world,key=key,previous=combatScope[key]}
    thread.get_hook_storage().terrain=entry
    entry.world.depth=entry.world.depth+1
    combatScope[key]=nil

    local holder=sdk.to_managed_object(args[site=="goal" and 3 or 2])

    if site=="goal" then
        holder=holder:get_field("_Context")
    elseif site=="relay" then
        holder=holder:get_field("context")
    end

    local em=holder and holder:call(api.context)
    local id=em and em:call(api.species)
    if (id==t.enemy.id or id==t.data.spider) and live(t) and t.owns(holder) then
        combatScope[key]=id
    end
end

local function leaving(value)
    local entry=thread.get_hook_storage().terrain
    if entry then
        combatScope[entry.key]=entry.previous
        entry.world.depth=entry.world.depth-1
    end

    return value
end

-- ST106 excludes both species. Beta 0x55019a7 clears the byref vector on failure.
local function combat(args)
    local t=current
    if not t or not next(combatScope) or sdk.to_int64(args[2])~=t.manager:get_address()
        or combatScope[sdk.to_int64(args[1])]~=sdk.to_int64(args[4]) & 0xffffffff then
        return
    end

    local address=sdk.to_int64(args[3]) & 0x7fffffffffffffff
    assert(address~=0,"Missing area movement output")
    local out=sdk.to_ptr(address)

    for _,axis in ipairs({"x","y","z"}) do
        sdk.set_native_field(out,t.vector,axis,0)
    end

    return sdk.PreHookResult.SKIP_ORIGINAL,false
end

function terrain.install()
    for key in pairs(bindings) do
        assert(api[key],"Missing Araketa terrain method "..key)
    end

    sceneMethod=sdk.find_type_definition("via.SceneManager"):get_method(api.scene)
    destroyMethod=sdk.find_type_definition("via.GameObject"):get_method(api.destroy)

    for _,site in ipairs({"schedule","relay","goal"}) do
        if not hooks[site] then
            local method=sdk.find_type_definition(bindings[site][1]):get_method(api[site])
            sdk.hook(method,function(args) core.guard("Araketa movement",entering,args,site) end,leaving)
            hooks[site]=true
        end
    end

    assert(residents.beforeCombat(combat))

    for _,name in ipairs({"stageExit","stageReady"}) do
        if not hooks[name] then
            core.shared_pre(bindings[name][1],api[name],function(args) transition(args,name=="stageExit") end)
            hooks[name]=true
        end
    end

    if not hooks.request then
        core.shared_pre(bindings.request[1],api.request,request)
        hooks.request=true
    end

    return true
end

local function collect(t,w,scene)
    local root,objects=w.root,{}
    if not root:call(api.valid) then
        return
    end

    assert(root:call(api.name)==t.data.sets[1].name,"Wrong Araketa graph prefab")
    objects[root:call(api.name)]=root
    local child=root:call(api.transform):call(api.child)
    while child do
        local object=child:call(api.object)
        local name=object:call(api.name)
        assert(not objects[name],"Duplicate Araketa graph object")
        objects[name]=object
        child=child:call(api.next)
    end

    local sets={}

    for _,group in ipairs(t.data.sets) do
        local native=scene:call(api.find,t.guids[group])
        local object=group.native and native or objects[group.name]
        if not object or not native or not object:call(api.valid) or not native:call(api.valid) then
            return
        end

        objects[group.name]=nil
        assert(native:call(api.name)==group.stock,"Wrong stock graph object")
        local stock=native:call(api.component,t.graphType)
        local graph=object:call(api.component,t.graphType)
        if not stock or not graph or not graph:call(api.built) or not stock:call(api.built) then
            return
        end

        assert((group.native or graph:call(api.count)==#group.graphs) and stock:call(api.count)==group.stockCount,
            "Changed graph count for "..group.stock)

        if group.kind=="subboss" then
            local host=native:call(api.component,t.hostType)
            if not host or host:get_field("_StageNo")==-1 then
                return
            end

            assert(host:get_field("_StageNo")==t.data.stage and host:get_field("_LayoutTypeEm")==group.layout
                and host:get_field("_ContextEnabled"),"Wrong subboss layouter")
            w.host,w.stock,w.layout,w.index=host,stock,group.layout,group.stockCount
        elseif group.kind=="flight" or group.kind=="entrance" then
            local route=native:call(api.component,t.routeType)
            if not route or not route:get_field("_IsInitialized") then
                return
            end

            assert(route:get_field("_StageNo")==t.data.stage,"Wrong flight layouter")
        end

        sets[#sets+1]={group=group,component=graph,stock=native,base=stock}
    end

    assert(not next(objects),"Unexpected Araketa graph object")

    return sets
end

local function permission(w,shared,field,spec)
    local box=assert(shared:get_field(field),"Missing "..field)
    local key=box:get_address()
    if not w.boxes[key] then
        box:call(api.flags)
        w.boxes[key]=true
    end

    local rules=w.permissions
    rules[#rules+1]={box=box,direct=spec.direct,category=spec.category,enabled=spec.enabled}
end

local function readGraphs(t,w,sets)
    local seen={}

    for _,entry in ipairs(sets) do
        local group=entry.group
        for i,row in ipairs(group.graphs) do
            local graph=entry.component:call(api.graph,row.slot or i-1)
            local id=assert(tonumber(row.id,16))
            assert(graph and graph:call(api.validGraph) and graph:call(api.graphId)==id and not seen[id]
                and graph:call(api.points)==row.count,"Wrong graph in "..group.name)
            seen[id]=true
            local shared=assert(graph:call(api.shared),"Missing shared graph data")
            assert(shared:get_type_definition():get_full_name()==row.shared,"Wrong graph metadata")
            local nodes={}

            for j=1,row.count do
                local node=graph:call(api.point,j-1)
                assert(node and node:call(api.validPoint) and node:call(api.owner)==id
                    and (not row.point or node:get_type_definition():get_full_name()==row.point),"Wrong point in "..group.name)
                nodes[j]=node
            end

            if group.kind=="subboss" then
                if sameGuid(shared:call(api.guid),w.field and t.data.field or t.data.boss) then
                    assert(not w.graph,"Duplicate subboss graph")
                    w.graph,w.size=graph,row.count
                end
            elseif group.kind=="entrance" then
                -- setupRoute_Entrance reads the permission of each point (0x96ded8b).
                for _,node in ipairs(nodes) do
                    local own=assert(node:call(api.sharedPoint),"Missing exit data")
                    if not w.boxes[own:get_field("_OwnerEnemyInfo"):get_address()] then
                        permission(w,own,"_OwnerEnemyInfo",row._OwnerEnemyInfo)
                    end
                end
            else
                permission(w,shared,"_OwnerEnemyInfo",row._OwnerEnemyInfo)

                if row._MainNestEnemy then
                    permission(w,shared,"_MainNestEnemy",row._MainNestEnemy)
                end

                if group.kind=="flight" then
                    assert(shared:call(api.start)==row.start and shared:call(api.endArea)==row.goal
                        and shared:call(api.reverse)==row.reverse,"Wrong flight route")
                end

                w.graphs[#w.graphs+1]={row=row,group=group,graph=graph,nodes=nodes}
            end
        end
    end

    assert(w.graph and w.host,"No subboss graph")
    assert(owners.bind(t.rules,w.permissions))

    assert(owners.enableFlights(t.rules,function()return live(t)end))
end

local function targets(t,w,entry)
    local group,row=entry.group,entry.row
    local list

    if row._OwnerEnemyInfo.enabled then
        list=arrays.entry(w.targets, group.category)
        if not list then
            list=create(w,"newTargets")
            w.targets:call("Set",group.category,list)
        end
    end

    -- onStageLoadEnd (0xa01ed58) indexes the points that ship with the stage.
    for _,node in ipairs(entry.nodes) do
        assert(node:call(api.targetCategory)==group.category,"Unexpected target category")
        list:call(api.addTarget,node)
    end
end

local function stroll(t,w,entry)
    for _,node in ipairs(entry.nodes) do
        w.walk:call(api.addStroll,node)
    end
end

local function flight(t,w)
    local stage=t.data.stage
    local routes=assert(t.manager:call(api.routes),"Missing field route manager")
    w.stockRoutes=routes:get_address()

    for _,entry in ipairs(w.graphs) do
        if entry.group.kind=="flight" then
            local row=entry.row
            local start,goal=stage << 8 | row.start,stage << 8 | row.goal
            assert(routes:call(api.flight,0,start,goal,w.id,2048),"Missing Araketa flight")

            if row.reverse then
                assert(routes:call(api.flight,0,goal,start,w.id,2048),"Missing Araketa return flight")
            end
        end
    end
end

local function bind(t,w,sets)
    readGraphs(t,w,sets)
    w.pack=create(w,"newPack")
    w.targets=w.pack:get_field("_TargetPointList")
    assert(arrays.length(w.targets)==13,"Unexpected target pack size")
    w.walk=create(w,"newStroll")

    for _,entry in ipairs(w.graphs) do
        if entry.group.kind=="target" then
            targets(t,w,entry)
        elseif entry.group.kind=="stroll" then
            stroll(t,w,entry)
        end
    end

    flight(t,w)

    for _,permission in ipairs(w.permissions) do
        local flags=permission.box:get_field("_BitFlagArray")
        assert(arrays.value(flags,w.id)==permission.enabled
            and permission.box:call(api.allowed,w.id)==permission.enabled,"Wrong Araketa graph owner")
    end

    assert(not t.rules.failure,t.rules.failure)
    assert(catalog.attach(t.enemy,w.pack,w.walk),"Occupied Araketa point slot")
    w.sets,w.ready=sets,true
end

local function slots(t,w)
    local e=t.enemy

    if w and w.ready then
        return core.same(arrays.entry(e.targets, e.id),w.pack) and core.same(arrays.entry(e.stroll, e.id),w.walk)
    end

    return not arrays.entry(e.targets, e.id) and not arrays.entry(e.stroll, e.id)
end

local function step(t,full)
    if not t.active(full) then
        return false
    end

    -- active() already checked the local session for this update.
    assert(owned(t,true) and slots(t,t.world),"Araketa terrain ownership changed")
    assert(not t.rules.failure,t.rules.failure)
    assert(not t.failure,t.failure)

    if not t.armed or t.retiring or t.loading or not terrain.applies(t) then
        return false
    end

    local scene=sceneMethod:call(nil)
    local w=t.world
    if w then
        assert(scene and scene:get_address()==w.scene,"Araketa scene changed")

        -- A quest accepted during a visit waits for its own graph.
        if w.field~=visiting(t) then
            return false
        end

        if w.ready then
            assert(w.root:call(api.valid) and w.graph:call(api.validGraph)
                and t.manager:call(api.routes):get_address()==w.stockRoutes,"Araketa terrain lost")

            for _,entry in ipairs(w.sets) do
                assert(entry.stock:call(api.valid),"Araketa field graph lost")
            end

            -- The stage's layout pass is already over when a visit prepares the herd again.
            if t.late then
                t.late=nil

                if not w.created then
                    place(t)
                end
            end

            return true
        end
    end

    local field=sdk.get_managed_singleton("app.MasterFieldManager")
    local stage=t.data.stage
    if not scene or not field or not field:call(api.stage,stage) or not t.manager:call(api.loaded,stage)
        or not t.prefab:call(api.ready) then
        return false
    end

    if not w then
        w={id=t.enemy.id,scene=scene:get_address(),refs={},depth=0,permissions={fixed=t.enemy.fixed},
            boxes={},graphs={},field=visiting(t)}
        t.world=w
        w.root=retain(w,t.prefab:call(api.spawn,Vector3f.new(0,0,0)))
    end

    local sets=collect(t,w,scene)
    if not sets then
        return false
    end

    bind(t,w,sets)
    return true
end

local function setup(t,opts)
    local enemy=t.enemy
    assert(enemy and enemy.id==identity.id and enemy.fixed==identity.fixed and catalog.owns(enemy) and slots(t),
        "Invalid Araketa catalog")
    t.manager=enemy.manager
    t.residents=opts.residents
    t.data=assert(opts.locale.terrain,"Missing Araketa terrain")
    t.selected=assert(opts.selected,"Missing Araketa quest selection")
    t.active=assert(opts.active,"Missing Araketa quest predicate")
    t.owns=assert(opts.owns,"Missing Araketa quest ownership")
    t.visiting=opts.visiting
    t.late=opts.late
    assert(opts.onUnload==nil or type(opts.onUnload)=="function","Invalid Field unload callback")
    t.onUnload=opts.onUnload
    t.vector=assert(sdk.find_type_definition("via.vec3"))
    assert(sdk.set_native_field and thread.get_hook_storage,"Missing combat position binding")

    assert(type(t.active)=="function" and type(t.selected)=="function" and type(t.owns)=="function"
        and t.data.spider==9 and t.data.stage==13,
        "Invalid Araketa terrain settings")
    terrain.install()
    t.graphType=assert(sdk.typeof("via.pointgraph.PointGraph"))
    t.hostType=assert(sdk.typeof("app.ContextLayouter"))
    t.routeType=assert(sdk.typeof("app.EnemyAreaMoveRouteLayouter"))
    local guid=assert(sdk.find_type_definition("System.Guid"))

    local function identify(group)
        local id=ValueType.new(guid)

        for i=1,4 do
            id:write_dword((i-1)*4,group.guid[i])
        end

        t.guids[group]=id
    end

    for _,group in ipairs(t.data.sets) do
        identify(group)
    end

    t.rules=assert(owners.reserve(t.manager,enemy.id,enemy.fixed))
    local prefab=retain(t,assert(opts.prefab,"Missing Araketa point prefab"))

    assert(prefab:call(api.path):lower():gsub("\\","/")==t.data.prefab,
        "Wrong Araketa point prefab")
    t.prefab=prefab
    assert(prefab:call(api.queued),"Araketa point prefab not queued")
end

local function unload(t)
    local w=t.world
    if w then
        w.ready=false
        local e=t.enemy
        if core.same(w.walk,arrays.entry(e.stroll, e.id)) then
            e.stroll:call("Set",e.id,nil)
        end

        if core.same(w.pack,arrays.entry(e.targets, e.id)) then
            e.targets:call("Set",e.id,nil)
        end

        owners.clear(t.rules)

        if w.root and w.root:call(api.valid) then
            destroyMethod:call(nil,w.root)
        end

        release(w)
        t.world=nil
    end

    t.armed,t.retiring=false,nil
end

local function close(t)
    unload(t)

    if t.data then
        forget(t)
    end

    owners.release(t.rules)
    release(t)
    t.closed=true
    current=nil
end

function terrain.prepare(enemy,opts)
    if current then
        return nil,"Araketa terrain busy"
    end

    local t={enemy=enemy,guids={},refs={}}
    current=t
    local ok,reason=pcall(setup,t,opts)
    if not ok then
        local closed,why=pcall(close,t)
        if not closed then
            return nil,why,t
        end

        return nil,reason
    end

    return t
end

function terrain.ready(t)
    if not owned(t) or t.failure or t.rules.failure or not slots(t,t.world) then
        return nil,t and (t.failure or t.rules.failure) or "Araketa terrain unavailable"
    end

    return t.prefab:call(api.ready)
end

function terrain.activate(t)
    local ready,why=terrain.ready(t)
    if not ready or t.armed then
        return nil,why or "Araketa terrain not ready"
    end

    t.armed=true
    return true
end

function terrain.update(t,full)
    if not t or t~=current then
        return nil,"Araketa terrain unavailable"
    end

    local ok,result=pcall(step,t,full)
    if not ok then
        return failed(t,result)
    end

    return result
end

function terrain.steady(t)
    local w=t and t==current and t.world
    if not w or not w.ready or not t.armed or t.retiring or t.loading or t.failure or t.rules.failure or w.field~=visiting(t) then
        return false
    end

    return true
end

function terrain.idle(t)
    if not t or t~=current then
        return false,"Araketa terrain unavailable"
    end

    if t.world then
        local e=t.enemy
        if t.world.depth>0 or arrays.value(e.counter,e.id)~=0 or arrays.value(e.corps,e.corpsCategory)~=0
            or arrays.entry(e.holders, e.id) then
            return false,"Araketa terrain in use"
        end
    end

    return true
end

local function finish(t,fn)
    local idle,reason=terrain.idle(t)
    if not idle then
        return nil,reason
    end

    local ok,why=pcall(fn,t)
    if not ok then
        return failed(t,why)
    end

    return true
end

function terrain.deactivate(t)
    return finish(t,unload)
end

function terrain.cleanup(t)
    return finish(t,close)
end

return terrain
