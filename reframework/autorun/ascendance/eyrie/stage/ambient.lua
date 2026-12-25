local core = require("ascendance.core")
local refs = require("ascendance.eyrie.refs")
local data = require("ascendance.eyrie.data.eyrie").ambient
local ambient = {}

local API = core.api {
    packages = { "app.EmPropManager", "get_PackageManager()" },
    config = { "app.EmPropManager", "get_Config()" },
    container = { "app.cEmPropPackageManager", "getPackageContainer(app.EnemyDef.EM_PROP_ID)" },
    package_ctor = { "app.cEmPropPackageContainer", ".ctor()" },
    holder = { "app.cEmPropPackageContainer", "get_ParamHolder()" },
    prefab = { "app.user_data.EmPropPackage", "get_EntityPrefab()" },
    set_prefab = { "app.cEmPropPackageContainer", "set_EntityPrefab(via.Prefab)" },
    load = { "app.cEmPropParamHolder", "load(app.user_data.EmPropResidentParamPack, app.user_data.EmPropParamPack)" },
    duplicate = { "via.Prefab", "duplicate()" },
    standby = { "via.Prefab", "set_Standby(System.Boolean)" },
    ready = { "via.Prefab", "get_Ready()" },
    info_ctor = { "app.user_data.EmPropCullingSetting.cInfo", ".ctor()" },
    kind = { "app.user_data.EmPropCullingSetting.cInfo", "set_Type(app.EnemyDef.EM_PROP_CULLING_TYPE)" },
    initialize = { "app.cEmPropDevice", "initialize(app.user_data.EmPropParamBasic, app.point_graph_data.EmPropPointData, via.mat4)" },
    culling = { "app.cEmPropDevice", "set_CullingType(app.EnemyDef.EM_PROP_CULLING_TYPE)" },
    instantiate = { "app.cEmPropInstantiationManager", "instantiate(app.cEmPropPackageContainer, app.cEmPropInstantiationManager.INSTANTIATION_REQUEST)" },
    creation = { "app.cEmPropEntity", "get_CreationInfo()" },
    id = { "app.cEmPropEntity", "get_Id()" },
    point = { "app.cEmPropCreationInfo", "get_PointData()" },
    graph = { "via.pointgraph.PointData", "get_OwnerGraphId()" },
    info = { "app.cEmPropMiniComponent", "get_CreationInfo()" },
    object = { "app.cEmPropMiniComponent", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    scale = { "via.Transform", "set_LocalScale(via.vec3)" },
    build = { "app.cEmPropDecoEnemyController", "buildAction(ace.cActionIDHolder, ace.user_data.ActionParam)" },
    action = { "ace.cActionController", "getAction(System.Int32, System.Int32)" },
}

local POINTER = sdk.find_type_definition("System.UInt64")
local INFO = "app.user_data.EmPropCullingSetting.cInfo"
local state

local function hold(value)
    return refs.hold(state, value)
end

local function restore()
    if state.current and core.same(state.settings:get_field("_Infos"), state.current) then
        state.settings:set_field("_Infos", state.original)
    end

    for _, slot in pairs(state.slots) do
        slot.prefab:call(API.standby, false)
    end
end

function ambient.prepare(enabled)
    if state then
        core.guard("Eyrie flocks", restore)

        refs.release(state)

        state = nil
    end

    if enabled then
        state = { refs = {}, slots = {} }
        local manager = sdk.get_managed_singleton("app.EmPropManager")
        local packages = manager:call(API.packages)
        state.settings = hold(manager:call(API.config):get_field("_CullingSetting"))
        state.original = hold(state.settings:get_field("_Infos"))
        state.index = refs.length(state.original)

        for graph, row in pairs(data.graphs) do
            local src = hold(sdk.create_userdata("app.user_data.EmPropPackage", row.package))
            local prefab = hold(src:call(API.prefab):call(API.duplicate))
            local container = hold(sdk.create_instance("app.cEmPropPackageContainer"))
            local resident = packages:call(API.container, row.id):get_field("_ResidentParamPack")
            container:call(API.package_ctor)
            container:call(API.holder):call(API.load, assert(resident), src:get_field("_ParamPack"))
            container:call(API.set_prefab, prefab)
            state.slots[graph] = { id = row.id, container = container, prefab = prefab, profile = data.profiles[row.profile] }
            prefab:call(API.standby, true)
        end
    end

    return true
end

-- updateCulling (0x10a124) ignores a missing slot while the two prefabs load.
function ambient.update()
    if not state or state.current then
        return
    end

    for _, slot in pairs(state.slots) do
        if not slot.prefab:call(API.ready) then
            return
        end
    end

    local n = state.index
    local info = hold(sdk.create_instance(INFO))
    info:call(API.info_ctor)
    info:call(API.kind, n)
    info:set_field("_DistanceFromPlayer", data.distance)
    local list = hold(refs.array(INFO, n + 1))

    for i = 0, n - 1 do
        list:call("Set", i, refs.entry(state.original, i))
    end

    list:call("Set", n, info)
    assert(core.same(state.settings:get_field("_Infos"), state.original))
    state.settings:set_field("_Infos", list)
    state.current = list
end

local function slot(info)
    local point = info and info:call(API.point)
    return point and state.slots[point:call(API.graph)]
end

-- The instantiation request holds an entity reference at offset 0 (0x40cd3d8).
local function instantiate(args)
    local ref = sdk.to_ptr(sdk.to_int64(args[4]) & 0x7fffffffffffffff)
    local ptr = sdk.get_native_field(ref, POINTER, "m_value")
    local entity = sdk.to_managed_object(sdk.to_ptr(ptr))
    local s = entity and slot(entity:call(API.creation))
    if s and entity:call(API.id) == s.id then
        entity:set_field("_PackageContainer", s.container)
        args[3] = sdk.to_ptr(s.container:get_address())
    end
end

local function configure(owner, profile)
    local controller = owner:get_field("_ActionController")

    for _, row in ipairs(profile.actions) do
        local action = controller:call(API.action, row.index, 0)
        assert(action:get_type_definition():get_full_name() == row.action)

        for k, v in pairs(row.fields) do
            action:set_field(k, v)
        end
    end

    local wait = ValueType.new(sdk.find_type_definition("ace.ACTION_ID"))
    wait:set_field("_Category", 0)
    wait:set_field("_Index", 0)
    owner:set_field("_WaitActionID", wait)
    local transform = owner:call(API.object):call(API.transform)
    transform:call(API.scale, Vector3f.new(table.unpack(profile.scale)))
end

function ambient.install()
    local device = sdk.find_type_definition("app.cEmPropDevice")
    sdk.hook(device:get_method(API.initialize), function(args)
        if state then
            local point = sdk.to_managed_object(args[4])
            if point and state.slots[point:call(API.graph)] then
                thread.get_hook_storage().device = sdk.to_managed_object(args[2])
            end
        end
    end, function(ret)

        local target = thread.get_hook_storage().device
        if state and target then
            target:call(API.culling, state.index)
        end

        return ret
    end)

    local manager = sdk.find_type_definition("app.cEmPropInstantiationManager")
    sdk.hook(manager:get_method(API.instantiate), function(args)
        if state and state.current then
            core.guard("Eyrie flock entity", instantiate, args)
        end
    end)

    local deco = sdk.find_type_definition("app.cEmPropDecoEnemyController")
    sdk.hook(deco:get_method(API.build), function(args)
        if state and state.current then
            local owner = sdk.to_managed_object(args[2])
            local active = slot(owner:call(API.info))
            if active then
                local storage = thread.get_hook_storage()
                storage.owner = owner
                storage.profile = active.profile
            end
        end
    end, function(ret)

        local storage = thread.get_hook_storage()
        if state and storage.owner then
            core.guard("Eyrie flock actions", configure, storage.owner, storage.profile)
        end

        return ret
    end)
end

return ambient
