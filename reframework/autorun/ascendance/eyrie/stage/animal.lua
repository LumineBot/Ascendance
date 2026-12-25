local core = require("ascendance.core")
local refs = require("ascendance.eyrie.refs")
local skybound = require("ascendance.eyrie.data.eyrie")
local data = skybound.small
local nerscylla = require("ascendance.eyrie.enemy.nerscylla")
local animal = {}

local API = core.api {
    settings = { "app.VariousDataManager", "get_Setting()" },
    stage = { "app.MasterFieldManager", "get_CurrentStage()" },
    spawn = { "app.cAnimalPopAreaCreationCondition", "checkCreatable(app.EnemyDef.ID, app.TARGET_ACCESS_KEY, app.point_graph_data.AnimalPopAreaPointData)" },
    phase = { "app.EnvironmentManager", "getEnvironmentType(app.FieldDef.STAGE, System.UInt32)" },
    option = { "app.point_graph_data.AnimalPopAreaPointData", "get_OptionTag()" },
    populate = { "app.cAnimalPopArea", "createPopInstance(app.cAnimalPopArea.cPopInfo, System.Int32, System.Boolean)" },
    point = { "app.cAnimalPopArea", "get_PointData()" },
    graph = { "via.pointgraph.PointData", "get_OwnerGraphId()" },
    position = { "via.pointgraph.PointData", "get_LocalPosition()" },
    activate = { "app.cAnimalPopInstance", "activate(app.cContextCreateArg_Enemy, via.GameObject, System.Action`2<app.cAnimalPopInstance,app.cEnemyContextHolder>)" },
    created = { "app.cAnimalPopInstance", "onContextCreated(app.ANIMAL_CONTEXT_CREATED_INFO)" },
    active = { "app.cAnimalPopInstance", "get_IsActive()" },
    enemy = { "app.cEnemyContextHolder", "get_Em()" },
    species = { "app.cEnemyContext", "get_EmID()" },
    area_stage = { "app.cEmModuleArea", "get_CurrentStageNo()" },
    enter = { "app.cEmAIState", "enter()" },
    ai = { "app.cEmAIState", "get_ID()" },
    context = { "app.cEmAIBasicState", "get_Context()" },
    extend = { "app.cEmAIBasicState", "get_Extend()" },
    base = { "app.cEnemyExtendHolder", "get_Base()" },
    character = { "app.cEnemyExtendBase", "get_Character()" },
    condition = { "app.EnemyCharacter", "setModelCondition(app.EnemyDef.MCD_RESOURCE_ID, System.Guid, System.Boolean)" },
    owner = { "app.cEnemyExtendBase", "get_Context()" },
    size = { "app.cEm5223ContextUnique", "getUniqueRandomSize(app.cEnemyContextHolder)" },
    start = { "app.cEm5223_00Extend", "doStartBegin()" },
    carrier = { "app.cEm5223_00Extend", "setupCondition()" },
    random = { "ace.cDefaultRandom", "genU32()" },
    fraction = { "ace.cDefaultRandom", "genF32()" },
    seed = { "via.Random", ".ctor(System.Int32)" },
    seeded = { "via.Random", "genF32()" },
    setup = { "app.cEffectController", ".ctor(via.GameObject)" },
    play = { "app.cEffectController", "playEffect(System.UInt32, app.EffectID_Common.ID, via.GameObject, app.cEffectOverwriteParams)" },
    color = { "via.effect.script.CreatedEffectContainer", "setExternParameter(System.String, via.Color)" },
    finish = { "via.effect.script.CreatedEffectContainer", "finishAll()" },
    destroy = { "app.EnemyCharacter", "doOnDestroy()" },
    entrance = { "app.cEmModuleEntrance", "setupEntranceRoute(app.cEnemyContextHolder, app.cEnemyExtendHolder, app.cEnemyControllerEntityHolders, app.cEmModuleEntrance.ENTRANCE_TYPE, app.cEmModuleEntrance.SORT_TYPE, System.Boolean)" },
    sort = { "System.Collections.Generic.List`1<app.point_graph_data.EnemyRoute_Entrance>", "Sort(System.Comparison`1<app.point_graph_data.EnemyRoute_Entrance>)" },
    count = { "System.Collections.Generic.List`1<app.point_graph_data.EnemyRoute_Entrance>", "get_Count()" },
    route = { "System.Collections.Generic.List`1<app.point_graph_data.EnemyRoute_Entrance>", "get_Item(System.Int32)" },
    remove = { "System.Collections.Generic.List`1<app.point_graph_data.EnemyRoute_Entrance>", "RemoveRange(System.Int32, System.Int32)" },
    transition = { "app.EnvironmentManager", "getEnvTransitionRate(app.FieldDef.STAGE, System.UInt32)" },
    capture = { "app.cAnimalCaptureManager", "notifyCaptured(app.cAnimalCaptureRewardRequest)" },
    controller = { "app.cRewardController", ".ctor()" },
    initialize = { "app.cRewardController", "initialize(System.Int32)" },
    create = { "app.cRewardController", "createReward(app.REWARD_CATEGORY, System.Int32, app.cSendItemInfo[])" },
    reset = { "app.cRewardController", "resetReward(app.REWARD_CATEGORY, System.Int32)" },
    pick = { "app.cRewardController", "pickReward(app.REWARD_CATEGORY, System.Int32, System.Int32)" },
    item = { "app.cSendItemInfo", ".ctor(app.ItemDef.LOG_TYPE, app.ItemDef.ID, System.Int16, app.ItemDef.LOG_TYPE, System.Int32)" },
}

local HOST = core.enum("app.FieldDef.STAGE", "ST405")
local HORNET = core.enum("app.EnemyDef.ID", "EM5007_00_0")
local COMBAT = core.enum("app.EnemyDef.AI_STATE_ID", "COMBAT")
local UNIQUE = core.enum("app.EnemyDef.MCD_RESOURCE_ID", "UNIQUE")
local MATERIAL = "Art/Model/Character/ch80/504/0100/ch80_504_0100_unique_mmi.user"
local CURLMOT = core.enum("app.EnemyDef.ID", "EM5200_00_0")
local SKYDER = core.enum("app.EnemyDef.ID", "EM5223_00_0")
local DIE = core.enum("app.EnemyDef.AI_STATE_ID", "DIE")
local LOOP = core.enum("app.EffectID_Common.ID", "EC_COMMON_LOOP")
local COLOR = sdk.find_type_definition("via.Color")
local OPTIONAL = sdk.find_type_definition("System.Nullable`1<System.Int32>")
local ENTRY = core.enum("app.cEmModuleEntrance.ENTRANCE_TYPE", "ENTRY")
local EXIT = core.enum("app.cEmModuleEntrance.ENTRANCE_TYPE", "EXIT")
local NEAREST = core.enum("app.cEmModuleEntrance.SORT_TYPE", "NEAREST")
local ABNORMAL = core.enum("app.EnvironmentType.ENVIRONMENT", "ABNORMAL")
local FIRST_AID = core.enum("app.ItemDef.ID", "ITEM_0146")
local FIELD = core.enum("app.ItemDef.LOG_TYPE", "FIELD")
local NONE = core.enum("app.ItemDef.LOG_TYPE", "INVALID")
local NORMAL = core.enum("app.REWARD_CATEGORY", "NORMAL")
local POINTER = sdk.find_type_definition("System.UInt64")
local CREATED = "app.ANIMAL_CONTEXT_CREATED_INFO"
local ROOT = "Ascendance/Skybound/Enemy/Animal/"
local carriers = {}
local state

for _, slot in ipairs(data.slots) do
    if slot.animal then
        carriers[slot.id] = true
    end
end

local function hold(value)
    return refs.hold(state, value)
end

local function stop_light(key)
    local effect = state.lights[key]
    if effect then
        state.lights[key] = nil
        core.guard("Skyder light", effect.call, effect, API.finish)
        effect:release()
    end
end

local function restore()
    for key in pairs(state.lights) do
        stop_light(key)
    end

    if state.names and core.same(state.settings:get_field("_EnemyData"), state.names) then
        state.settings:set_field("_EnemyData", state.original)
    end
end

function animal.prepare(enabled)
    if state then
        core.guard("Eyrie species names", restore)

        refs.release(state)

        state = nil
    end

    if enabled then
        state = { refs = {}, pending = 0, spawning = {}, instances = {}, links = {}, searches = {}, colors = {}, lights = {} }
        state.settings = hold(sdk.get_managed_singleton("app.VariousDataManager"):call(API.settings))
        state.original = hold(state.settings:get_field("_EnemyData"))
        state.names = hold(sdk.create_userdata("app.user_data.EnemyData", ROOT .. "names.user"))
        state.settings:set_field("_EnemyData", state.names)
        assert(core.same(state.settings:get_field("_EnemyData"), state.names))
    end

    return true
end

-- The rod and net both pass the request by reference (0x816345b and 0x3e0d010).
local function capture(args)
    local manager = sdk.get_managed_singleton("app.MasterFieldManager")
    if not manager or manager:call(API.stage) ~= HOST then
        return
    end

    local ref = sdk.to_ptr(sdk.to_int64(args[3]) & 0x7fffffffffffffff)
    local ptr = sdk.get_native_field(ref, POINTER, "m_value")
    local request = sdk.to_managed_object(sdk.to_ptr(ptr))
    if request and request:get_type_definition():is_a("app.cAnimalCaptureRewardRequest") and carriers[request:get_field("EmId")] then
        state.pending = state.pending + 1
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

-- checkCreatable 0x461fa5, check_Em5228Core 0x84198f0.
local function spawn(args)
    local id = sdk.to_int64(args[3]) & 0xffffffff
    if id ~= CURLMOT and id ~= SKYDER then
        return
    end

    local field = sdk.get_managed_singleton("app.MasterFieldManager")
    if not field or field:call(API.stage) ~= HOST then
        return
    end

    if id == CURLMOT then
        return 1
    end

    local env = sdk.get_managed_singleton("app.EnvironmentManager")
    if env:call(API.phase, HOST, 0x88) ~= ABNORMAL then
        return 1
    end

    local area = sdk.to_managed_object(args[5])
    local tag = area:call(API.option):get_field("Value")
    return tag & 1 ~= 0 and env:call(API.transition, HOST, 0) >= 1 and 1 or 0
end

local function populate(args)
    local point = sdk.to_managed_object(args[2]):call(API.point)
    if point:call(API.graph) ~= data.skyder.graph then
        return
    end

    local pos = point:call(API.position)

    for _, link in ipairs(data.skyder.links) do
        local p = link.position
        if pos.x == p[1] and pos.y == p[2] and pos.z == p[3] then
            local key = sdk.to_int64(args[1])
            thread.get_hook_storage().key = key
            state.spawning[key] = link
            return
        end
    end
end

local function created(args)
    local id = sdk.to_int64(args[2])
    local link = state.instances[id]
    state.instances[id] = nil
    local info = sdk.to_valuetype(args[3], CREATED)
    local holder = info:get_field("Context")
    if holder then
        state.colors[holder:get_address()] = nil
        state.links[holder:get_address()] = link and sdk.to_managed_object(args[2]):call(API.active) and link or nil
    end
end

local function entrance(args, link, key)
    if sdk.to_int64(args[6]) & 0xffffffff ~= NEAREST then
        return
    end

    local kind = sdk.to_int64(args[5]) & 0xffffffff
    local graph = kind == ENTRY and link.entry or kind == EXIT and link.leave
    if not graph or graph == 0 then
        return
    end

    local enemy = sdk.to_managed_object(args[2]):call(API.enemy)
    if enemy and enemy:call(API.species) == SKYDER then
        state.searches[key] = graph
    end
end

-- setupEntranceRoute (0xe833b6) keeps the normal search if the linked graph is absent.
local function prefer(routes, graph)
    local n = routes:call(API.count)
    for i = 0, n - 1 do
        if routes:call(API.route, i):call(API.graph) == graph then
            if i + 1 < n then
                routes:call(API.remove, i + 1, n - i - 1)
            end

            if i > 0 then
                routes:call(API.remove, 0, i)
            end

            return
        end
    end
end

local function install_routes()
    sdk.hook(sdk.find_type_definition("app.cAnimalPopArea"):get_method(API.populate), function(args)
        if state then
            core.guard("Skyder spawn", populate, args)
        end
    end, function(ret)

        local key = state and thread.get_hook_storage().key
        if key then
            state.spawning[key] = nil
        end

        return ret
    end)

    local instance = sdk.find_type_definition("app.cAnimalPopInstance")
    sdk.hook(instance:get_method(API.activate), function(args)
        if state then
            state.instances[sdk.to_int64(args[2])] = state.spawning[sdk.to_int64(args[1])]
        end
    end)

    sdk.hook(instance:get_method(API.created), function(args)
        if state then
            core.guard("Skyder context", created, args)
        end
    end)

    sdk.hook(sdk.find_type_definition("app.cEmModuleEntrance"):get_method(API.entrance), function(args)
        if state then
            local key = sdk.to_int64(args[1])
            local link = state.links[sdk.to_int64(args[2])]
            if link or state.searches[key] then
                local storage = thread.get_hook_storage()
                storage.searches, storage.key = state.searches, key
                storage.outer, state.searches[key] = state.searches[key], nil

                if link then
                    core.guard("Skyder entrance", entrance, args, link, key)
                end
            end
        end

        core.guard("Eyrie Nerscylla entrance", nerscylla.entrance, args)
    end, function(ret)

        local storage = thread.get_hook_storage()
        if storage.searches then
            storage.searches[storage.key] = storage.outer
        end

        if storage.nerscylla then
            nerscylla.release_entrance(storage.nerscylla)
        end

        return ret
    end)

    sdk.hook(sdk.find_type_definition("System.Collections.Generic.List`1<app.point_graph_data.EnemyRoute_Entrance>"):get_method(API.sort), function(args)
        if state then
            local key = sdk.to_int64(args[1])
            local graph = state.searches[key]
            if graph then
                state.searches[key] = nil
                core.guard("Skyder route", prefer, sdk.to_managed_object(args[2]), graph)
            end
        end
    end)
end

local function condition(actor, key, path, index, immediate)
    local info = state[key]
    if not info then
        info = hold(sdk.create_userdata("ace.user_data.ModelMaterialInfo", path))
        assert(info:get_type_definition():is_a("ace.user_data.ModelMaterialInfo"))
        state[key] = info
    end

    local row = refs.entry(info:get_field("_Conditions"), index)
    assert(row:get_type_definition():is_a("ace.model_material_manager.cConditionInfo"))
    actor:call(API.condition, UNIQUE, row:get_field("_ConditionId"), immediate)
end

local function paint(actor, index, immediate)
    condition(actor, "skyder", data.skyder.material, index, immediate)
end

local function skyder(holder)
    local enemy = holder and holder:call(API.enemy)
    if enemy and enemy:call(API.species) == SKYDER and enemy:get_field("Area"):call(API.area_stage) == HOST then
        return enemy:get_field("Basic")
    end
end

local function generator()
    if not state.random then
        state.random = sdk.find_type_definition("ace.cDefaultRandom"):get_field("Generator"):get_data(nil)
    end

    return state.random
end

local function seed(basic)
    local value = basic:get_field("NetSyncRandomValue")
    if value and sdk.get_native_field(value, OPTIONAL, "_HasValue") then
        return sdk.get_native_field(value, OPTIONAL, "_Value")
    end
end

-- cEm5228ContextUnique.onInitialize (0x6327ce0). Roll zero keeps the default color.
local function palette(holder, basic)
    local key = holder:get_address()
    if not state.colors[key] then
        local sync = seed(basic)
        local rng = generator()
        local group, variant = rng:call(API.random), rng:call(API.random)
        local tag = basic:get_field("OptionTag")
        local area = tag & 2 ~= 0 and 0 or tag & 4 ~= 0 and 3 or tag & 8 ~= 0 and 6 or 0
        local roll = ((sync or group) & 0xffffffff) % 101
        local color = roll == 0 and 0 or area + ((sync or variant) & 0xffffffff) % 3
        state.colors[key] = data.skyder.colors[color + 1]
    end

    return state.colors[key]
end

-- updateInstantiate calls the unique size virtual at 0x5903069. Beta bands are inclusive (0x6327f19).
local function scale(holder)
    local basic = skyder(holder)
    if not basic then
        return
    end

    palette(holder, basic)
    local rng = generator()
    local roll, fraction = rng:call(API.random), rng:call(API.fraction)
    local sync = seed(basic)
    if sync then
        local fixed = sdk.create_instance("via.Random", true)
        fixed:call(API.seed, sync)
        roll, fraction = sync, fixed:call(API.seeded)
    end

    roll = (roll & 0xffffffff) % 101
    local sizes = basic:get_field("OptionTag") & 1 ~= 0 and data.skyder.inside or data.skyder.outside
    for _, band in ipairs(sizes) do
        if roll <= band[1] then
            return band[2] + (band[3] - band[2]) * fraction
        end
    end
end

local function illuminate(actor, rgba)
    local key = actor:get_address()
    stop_light(key)
    local controller = sdk.create_instance("app.cEffectController", true)
    controller:call(API.setup, actor:call(core.API.character_object))
    local effect = controller:call(API.play, data.skyder.provider, LOOP, nil, nil)
    if effect then
        state.lights[key] = effect:add_ref()
        local color = ValueType.new(COLOR)
        color:set_field("rgba", rgba)
        effect:call(API.color, "COLOR", color)
    end
end

-- cEm5228Extend.setModelCondition (0xc6d2890), cEm5228_00Extend.doStartBegin (0xca69040).
local function begin(extend)
    local holder = extend:call(API.owner)
    local basic = skyder(holder)
    if not basic then
        return
    end

    local actor = extend:call(API.character)
    local ids = data.skyder.conditions
    local color = palette(holder, basic)
    local cave = basic:get_field("OptionTag") & 1 ~= 0
    if cave then
        paint(actor, ids.BODY_TATAMI, false)
    end

    local roll = generator():call(API.random)
    paint(actor, ids.SIZE_SHORT + ((seed(basic) or roll) & 0xffffffff) % 3, true)

    if not cave then
        paint(actor, ids.LIGHT, false)
        illuminate(actor, color[2])
    end

    paint(actor, color[1], true)
end

local function install_skyder()
    sdk.hook(sdk.find_type_definition("app.cEm5223ContextUnique"):get_method(API.size), function(args)
        if state then
            local value = core.guard("Skyder scale", scale, sdk.to_managed_object(args[3]))
            if value then
                thread.get_hook_storage().value = value
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end
    end, function(ret)

        local value = thread.get_hook_storage().value
        return value and sdk.float_to_ptr(value) or ret
    end)

    local td = sdk.find_type_definition("app.cEm5223_00Extend")
    sdk.hook(td:get_method(API.carrier), function(args)
        if state and core.guard("Skyder material", function()
            return skyder(sdk.to_managed_object(args[2]):call(API.owner))
        end) then

            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    sdk.hook(td:get_method(API.start), function(args)
        if state then
            thread.get_hook_storage().owner = sdk.to_managed_object(args[2])
        end
    end, function(ret)

        local owner = state and thread.get_hook_storage().owner
        if owner then
            core.guard("Skyder appearance", begin, owner)
        end

        return ret
    end)

    sdk.hook(sdk.find_type_definition("app.EnemyCharacter"):get_method(API.destroy), function(args)
        if state then
            stop_light(sdk.to_int64(args[2]))
        end
    end)
end

-- cEm5007_10Extend.onEnterAIState (0xca667a0) and cEm5228Extend.onEnterAIState (0xc6d2390).
local function enter_ai(ai)
    local holder = ai:call(API.context)
    local enemy = holder and holder:call(API.enemy)
    local id = enemy and enemy:call(API.species)
    if id ~= HORNET and (id ~= SKYDER or ai:call(API.ai) ~= DIE) then
        return
    end

    if enemy:get_field("Area"):call(API.area_stage) ~= HOST then
        return
    end

    local actor = ai:call(API.extend):call(API.base):call(API.character)
    if actor and id == HORNET then
        local index = ai:call(API.ai) == COMBAT and 0 or 1
        condition(actor, "hornet", MATERIAL, index, false)
    elseif actor then
        local cave = enemy:get_field("Basic"):get_field("OptionTag") & 1 ~= 0
        local ids = data.skyder.conditions
        paint(actor, cave and ids.CAVE_DIE or ids.OUTSIDE_DIE, false)
        stop_light(actor:get_address())
    end
end

local function controller()
    local reward = hold(sdk.create_instance("app.cRewardController"))
    reward:call(API.controller)
    reward:call(API.initialize, 1)
    local item = hold(sdk.create_instance("app.cSendItemInfo", true))
    item:call(API.item, FIELD, FIRST_AID, 1, NONE, -1)
    local items = hold(refs.array("app.cSendItemInfo", 1))
    items:call("Set", 0, item)
    assert(core.same(refs.entry(items, 0), item))
    reward:call(API.create, NORMAL, 0, items)
    return reward
end

function animal.update()
    if not state or state.pending == 0 then
        return
    end

    local count = state.pending
    state.pending = 0
    state.reward = state.reward or controller()

    for _ = 1, count do
        state.reward:call(API.reset, NORMAL, 0)
        state.reward:call(API.pick, NORMAL, 0, 0)
    end
end

function animal.install()
    install_routes()
    install_skyder()

    sdk.hook(sdk.find_type_definition("app.cEmAIState"):get_method(API.enter), function(args)
        if state then
            thread.get_hook_storage().ai = sdk.to_managed_object(args[2])
        end
    end, function(ret)

        local ai = state and thread.get_hook_storage().ai
        if ai then
            core.guard("Eyrie animal state", enter_ai, ai)
        end

        return ret
    end)

    sdk.hook(sdk.find_type_definition("app.cAnimalPopAreaCreationCondition"):get_method(API.spawn), function(args)
        if state then
            local enabled = core.guard("Eyrie animal spawn", spawn, args)
            if enabled ~= nil then
                thread.get_hook_storage().animal = enabled
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end
    end, function(ret)

        local enabled = thread.get_hook_storage().animal
        return enabled ~= nil and sdk.to_ptr(enabled) or ret
    end)

    sdk.hook(sdk.find_type_definition("app.cAnimalCaptureManager"):get_method(API.capture), function(args)
        if state then
            return core.guard("Eyrie capture", capture, args)
        end
    end)
end

return animal
