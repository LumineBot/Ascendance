local core = require("ascendance.core")
local flight = {}
local scopes = {}
local vector, normalize

local bindings = {
    buildPath = { "app.cEmModuleTarget.cFixedRouteInfo", "buildFixedRoute_AreaMove(System.UInt64, System.Int32, app.cEnemyContextHolder)" },
    offset = { "app.cEmModuleArea", "calcFixedRouteOffsetForGroup(app.cEnemyContextHolder, via.pointgraph.PointData, System.UInt32, app.point_graph_data.EnemyRoute_AreaMove.cSharedData)" },
    linkCount = { "via.pointgraph.PointData", "get_LinkCount()" },
    linked = { "via.pointgraph.PointData", "GetLinkPointData(System.Int32)" },
    pointId = { "via.pointgraph.PointData", "get_InstanceId()" },
    pointAttr = { "via.pointgraph.PointData", "get_Attributes()" },
    pointPos = { "via.pointgraph.PointData", "get_Position()" },
    laneWidth = { "app.point_graph_data.EnemyRouteBase", "get_RouteWidth()" },
    laneHeight = { "app.point_graph_data.EnemyRouteBase", "get_RouteHeight()" },
    enabled = { "app.cEmModuleTarget", "get_IsEnableFixedRouteOffset()" },
    squad = { "app.EnemyManager", "findSquad(app.cEmModuleGroup)" },
    count = { "app.cEnemySquadManageInfo", "get_MemberCount()" },
    unit = { "via.MathEx", "normalize(via.vec3)" },
}

local api = core.api(bindings)

local function method(key)
    return sdk.find_type_definition(bindings[key][1]):get_method(api[key])
end

local function unit(v)
    return normalize:call(nil, v)
end

local function product(a, b)
    return (string.unpack("<f", string.pack("<f", a * b)))
end

-- Beta 0xe40942 also uses the incoming direction on a one-way bend.
local function bend(scope, point, previousID)
    local previous = scope.point
    scope.point = point

    if not previous or not point or not point:get_type_definition():is_a("app.point_graph_data.EnemyRoute_AreaMoveFly")
        or point:call(api.pointAttr) & 3 ~= 0 or point:call(api.linkCount) ~= 1
        or previous:call(api.pointId) ~= previousID then
        return
    end

    local em = scope.em
    local group = em:get_field("Group")
    local squad = group:get_field("_Enable") and scope.state.manager:call(api.squad, group)
    if not squad or squad:call(api.count) == 1 then
        return
    end

    local h = em:get_field("FixedRouteRandomOffsetH")
    local w = em:get_field("FixedRouteRandomOffsetW")
    if h == 0 and w == 0 then
        return
    end

    local pos = point:call(api.pointPos)
    local following = point:call(api.linked, 0)
    local dir = unit(following:call(api.pointPos) - pos) + unit(pos - previous:call(api.pointPos))
    local side = unit(Vector3f.new(-dir.z, 0, dir.x))
    local up = unit(Vector3f.new(product(-side.z, dir.y), product(side.z, dir.x) - product(side.x, dir.z),
        product(side.x, dir.y)))

    return up * point:call(api.laneHeight) * 0.5 * h + side * point:call(api.laneWidth) * 0.5 * w
end

local function replace(saved, result)
    if sdk.to_int64(saved.output) ~= sdk.to_int64(result) or not saved.em:get_field("Target"):call(api.enabled) then
        return
    end

    sdk.set_native_field(result, vector, "x", saved.lane.x)
    sdk.set_native_field(result, vector, "y", saved.lane.y)
    sdk.set_native_field(result, vector, "z", saved.lane.z)
end

function flight.install(active, owner, fail)
    for key in pairs(bindings) do
        assert(api[key], "Missing flight binding " .. key)
    end

    vector = assert(sdk.find_type_definition("via.vec3"))
    normalize = method("unit")

    sdk.hook(method("buildPath"), function(args)
        if not next(active) and not next(scopes) then
            return
        end

        local saved = thread.get_hook_storage()
        local ctx = sdk.to_int64(args[1])
        saved.ctx, saved.previous = ctx, scopes[ctx]
        scopes[ctx] = saved

        local holder = sdk.to_managed_object(args[5])
        local state, _, em = owner(holder)
        if state and em and em:get_type_definition():is_a("app.cEnemyContext") then
            saved.state, saved.em, saved.key = state, em, holder:get_address()
            state.depth = state.depth + 1
        end
    end, function(result)

        local saved = thread.get_hook_storage()
        if saved.ctx then
            scopes[saved.ctx] = saved.previous
        end

        if saved.state then
            saved.state.depth = saved.state.depth - 1
        end

        return result
    end)

    sdk.hook(method("offset"), function(args)
        local scope = scopes[sdk.to_int64(args[2])]
        if not scope or not scope.state or scope.key ~= sdk.to_int64(args[3]) or scope.state.error then
            return
        end

        local ok, lane = pcall(bend, scope, sdk.to_managed_object(args[4]), sdk.to_int64(args[5]) & 0xffffffff)
        if not ok then
            fail(scope.state, lane)
        elseif lane then
            local saved = thread.get_hook_storage()
            saved.output, saved.lane, saved.em, saved.state = args[1], lane, scope.em, scope.state
        end
    end, function(result)

        local saved = thread.get_hook_storage()
        if saved.lane then
            local ok, reason = pcall(replace, saved, result)
            if not ok then
                fail(saved.state, reason)
            end
        end

        return result
    end)
end

return flight
