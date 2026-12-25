local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local refs = require("ascendance.enemy.refs")
local probe = require("ascendance.enemy.probe")
local decor = {}
local active
local slots = {}
local copy
local hidden = core.enum("app.cEmPropDecoEnemyController.STATE", "HIDE")
local life = core.enum("app.cEmPropDecoEnemyController.STATE", "LIFE")

local inactive = core.enum("app.cEmPropDecoEnemyController.STATE", "MAX")

local climate = {
    [core.enum("app.EnvironmentType.ENVIRONMENT", "RUIN")] = core.enum("app.EnvironmentType.ENVIRONMENT_Fixed", "RUIN"),
    [core.enum("app.EnvironmentType.ENVIRONMENT", "ABNORMAL")] = core.enum("app.EnvironmentType.ENVIRONMENT_Fixed", "ABNORMAL"),
    [core.enum("app.EnvironmentType.ENVIRONMENT", "FERTILITY")] = core.enum("app.EnvironmentType.ENVIRONMENT_Fixed", "FERTILITY"),
}

local function point(x, y, z)
    return string.pack("fff", x, y, z)
end

-- ST103 EmProp0002 enemy layouts, both clients.
local layouts = {
    [point(887.701904, -0.254036784, 40.9403648)] = 0,
    [point(889.21814, -0.392270565, 38.2085991)] = 0,
    [point(871.377991, -0.889171898, 53.2550163)] = 0,
    [point(898.275085, -4.12603045, 20.9982662)] = 0,
    [point(902.706482, -4.76954699, 20.368803)] = 0,
    [point(964.174561, -12.1569595, 43.4356003)] = 0,
    [point(939.635498, -10.0441895, 39.458477)] = 0,
    [point(975.929749, -5.76297951, 37.5467644)] = 0,
    [point(953.032532, -5.23713923, 35.6190834)] = 0,
    [point(844.577209, -3.87124538, 65.9617081)] = 0,
    [point(893.000793, 17.9280243, 65.1653595)] = 0,
    [point(846.755676, 21.749176, 65.0184555)] = 0,
    [point(877.90564, 30.2040863, 62.2490921)] = 0,
    [point(904.164368, 40.0929604, 24.38274)] = 1,
    [point(904.69574, 31.482666, 52.841156)] = 1,
    [point(921.656372, 31.482666, 45.2130547)] = 1,
    [point(934.928406, 43.9311295, 88.3831024)] = 1,
}

local bindings = {
    entities = { "app.EmPropManager", "get_EntityManager()" },
    propStart = { "app.EmPropController", "start()" },
    propDestroy = { "app.EmPropController", "onDestroy()" },
    propValid = { "app.EmPropController", "get_IsValid()" },
    init = { "ace.minicomponent.cUpdatableBase", ".ctor()" },
    add = { "ace.minicomponent.cMiniComponentContainer_Updatable", "addMiniComponent(via.GameObject, ace.minicomponent.cUpdatableBase)" },
    remove = { "ace.minicomponent.cMiniComponentContainer_Updatable", "removeMiniComponent(ace.minicomponent.cUpdatableBase)" },
    copy = { "System.Array", "Copy(System.Array, System.Array, System.Int32)" },
    ended = { "app.cEmPropDecoEnemyController", "isActionEnd()" },
    request = { "app.cEmPropDecoEnemyController", "requestAction(ace.ACTION_ID)" },
    creation = { "app.cEmPropMiniComponent", "get_CreationInfo()" },
    destroyed = { "ace.minicomponent.cMiniComponent", "get_IsDestroy()" },
    data = { "app.cEmPropCreationInfo", "get_PointData()" },
    valid = { "via.pointgraph.PointData", "get_Valid()" },
    local_position = { "via.pointgraph.PointData", "get_LocalPosition()" },
    pack = { "app.cEnumerableParam`2<app.EnvironmentType.ENVIRONMENT_Fixed,app.cEmDecoParam.cActionPack>", "getParam(System.Int32)" },
    current = { "ace.cActionController", "get_CurrentActionID()" },
    fade = { "app.cMeshFadeController", "fade(System.Single, System.Single)" },
    show = { "app.cMeshFadeController", "fadeIn(System.Single)" },
    enter = { "app.TentLightController", "getIn()" },
    default = { "app.TentLightController", "activateDefaultLightBehavior()" },
    cave = { "app.TentLightController", "activateCaveLightBehavior()" },
    component = { "via.Component", "get_Valid()" },
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    position = { "via.Transform", "get_Position()" },
}

local api = core.api(bindings)
local step = { tick = { "ace.minicomponent.cUpdatableBase", "update()" } }

local function present(s)
    return s.owner.ready and s.admitted(s.owner)
end

local function owned(controller)
    if controller:call(api.destroyed) then
        return
    end

    assert(controller:get_type_definition():is_a("app.cEmPropDecoEnemyController"))
    local info = controller:get_field("_PointDataUnique")
    if not info then
        return
    end

    local kind = info:get_type_definition()
    local variant = kind:is_a("app.cEmProp0002_00PointDataUniqueInfo") and 0 or kind:is_a("app.cEmProp0002_01PointDataUniqueInfo") and 1
    if not variant then
        return
    end

    local creation = controller:call(api.creation)
    local data = creation and creation:call(api.data)
    if not data or not data:call(api.valid) then
        return
    end

    local pos = data:call(api.local_position)
    if layouts[point(pos.x, pos.y, pos.z)] == variant then
        return info
    end
end

local function enabled(controller)
    assert(controller:get_type_definition():is_a("app.cEmPropDecoEnemyController"))
    local routine = controller:get_field("_RoutinePack")
    local id = climate[controller:get_field("_CurrentEnvType")]
    if id and routine and routine:get_type_definition():is_a("app.cEmDecoParam.cRoutinePack") then
        local list = routine:get_field("_ActionPackList")
        local pack = list and list:call(api.pack, id)
        if pack and pack:get_type_definition():is_a("app.cEmDecoParam.cActionPack") then
            return pack:get_field("Enable")
        end
    end
end

local function hold(s, controller, info)
    local id = controller:get_address()
    local row = s.hidden[id]
    if not row then
        row = { controller = controller:add_ref(), info = info }
        s.hidden[id] = row
    end

    return row
end

local function release(row)
    local controller = row.controller
    assert(controller:get_type_definition():is_a("app.cEmPropDecoEnemyController"))

    if core.same(owned(controller), row.info) and controller:get_field("_State") == hidden then
        if enabled(controller) then
            controller:get_field("_FadeController"):call(api.show, -1)
            controller:set_field("_State", life)

            if row.previous then
                local wait = controller:get_field("_WaitActionID")
                if wait:read_qword(0) == row.action then
                    controller:set_field("_WaitActionID", row.previous)
                end
            end
        end
    end
end

local function reset(light)
    if light:call(api.component) and light:get_type_definition():is_a("app.TentLightController")
        and light:get_field("_IsDim") and not light:get_field("_InCave") and not light:get_field("_InSandStorm")
        and not light:get_field("_IsDisable") and not light:get_field("_NoCave") then
        light:call(api.default)
    end
end

local function unmask(frame)
    local controller = frame.controller
    if controller:get_type_definition():is_a("app.cEmPropDecoEnemyController")
        and controller:get_field("_State") == inactive then
        controller:set_field("_State", frame.state)
        return true
    end
end

local function items(container)
    assert(container:get_type_definition():is_a("ace.minicomponent.cMiniComponentContainer_Updatable"))
    local list = container:get_field("_MiniComponents")
    return list:get_field("_Array"), list:get_field("_Count")
end

local function remove(container, host)
    local entries, count = items(container)
    for i = 0, count - 1 do
        if core.same(arrays.entry(entries, i), host) then
            container:call(api.remove, host)
            local _, remaining = items(container)
            assert(remaining == count - 1, "Teostra scenery callback still attached")
            break
        end
    end

    host:set_field("_Owner", nil)
end

local function detach(s, id)
    local slot = s.rows[id]
    if not slot then
        return
    end

    if slot.frame then
        unmask(slot.frame)
        slot.frame = nil
    end

    remove(slot.container, slot.last)
    remove(slot.container, slot.first)
    refs.drop(slot.container)
    slot.container, slot.controller, s.rows[id] = nil, nil, nil
end

local function clear(s)
    s.live = false

    for id in pairs(s.rows) do
        detach(s, id)
    end

    s.entries = {}

    for id, row in pairs(s.hidden) do
        release(row)
        row.controller:release()
        s.hidden[id] = nil
    end

    for id, light in pairs(s.lights) do
        reset(light)
        light:release()
        s.lights[id] = nil
    end
end

-- EP0002: leave action, fade and weather updates native, skip the two state branches at 0x52f4d31/0x52f4fbc.
local function begin(s, slot)
    local controller = slot.controller
    assert(controller:get_type_definition():is_a("app.cEmPropDecoEnemyController"))

    if slot.frame then
        unmask(slot.frame)
        slot.frame = nil
    end

    local state = controller:get_field("_State")
    if state ~= life and state ~= hidden then
        return
    end

    local info = owned(controller)
    if not info or not present(s) then
        return
    end

    slot.frame = {
        state = state,
        info = info,
        controller = controller,
        environment = controller:get_field("_CurrentEnvType"),
    }

    controller:set_field("_State", inactive)
end

-- Beta 0x1c6cd47 hides live props and queues a wait only on subsequent ticks.
local function finish(s, slot)
    local frame = slot.frame
    if not frame then
        return
    end

    slot.frame = nil

    if not unmask(frame) or s.failure or not s.live then
        return
    end

    local controller = frame.controller
    assert(controller:get_type_definition():is_a("app.cEmPropDecoEnemyController"))

    if not core.same(controller:get_field("_PointDataUnique"), frame.info) or controller:call(api.destroyed) then
        return
    end

    if frame.state == hidden then
        if frame.environment ~= controller:get_field("_CurrentEnvType") and enabled(controller) then
            hold(s, controller, frame.info)
        end

        if controller:call(api.ended) and enabled(controller) ~= nil then
            controller:call(api.request, controller:get_field("_WaitActionID"))
        end
    else
        local allow = enabled(controller)
        if allow ~= nil then
            local action = controller:get_field("_ActionController"):call(api.current)

            if allow then
                local row = hold(s, controller, frame.info)
                row.previous, row.action = controller:get_field("_WaitActionID"), action:read_qword(0)
            end

            controller:get_field("_FadeController"):call(api.fade, 0, -1)
            controller:set_field("_State", hidden)
            controller:set_field("_WaitActionID", action)
        end
    end

end

local function driver(slot, method, callback)
    local host = assert(sdk.create_instance("ace.minicomponent.cUpdatableBase", true)):add_ref()
    local original = probe.capture(host)

    sdk.hook_vtable(host, method, function()
        local s = active
        if s and s.live and slot.controller and (not s.failure or callback == finish) then
            local ok, reason = pcall(callback, s, slot)
            if not ok then
                s.failure = reason
                core.fail("Teostra scenery", reason)
            end
        end
    end, function(value) return value end)

    return host, probe.attach(host, original, step)
end

-- EmPropController.update (0x412a4ee) walks the list in order. EP0002 starts with one controller.
local function insert(slot, object, ordered)
    local container = slot.container
    ordered:call("Set", 0, slot.first)
    ordered:call("Set", 1, slot.controller)
    ordered:call("Set", 2, slot.last)

    for _, host in ipairs({ slot.first, slot.last }) do
        host:call(api.init)
        host:set_field("_IsDestroy", false)
        container:call(api.add, object, host)
    end

    local entries, count = items(container)
    assert(count == 3 and core.same(arrays.entry(entries, 0), slot.controller)
        and core.same(arrays.entry(entries, 1), slot.first) and core.same(arrays.entry(entries, 2), slot.last))
    copy:call(nil, ordered, entries, count)

    for i = 0, count - 1 do
        assert(core.same(arrays.entry(entries, i), arrays.entry(ordered, i)))
    end
end

local function attach(s, prop)
    if not prop or not prop:get_type_definition():is_a("app.EmPropController") or s.rows[prop:get_address()] then
        return
    end

    local extend = prop:get_field("_Extend")
    local kind = extend and extend:get_type_definition()
    if not kind or not (kind:is_a("app.cEmProp0002_00Extend") or kind:is_a("app.cEmProp0002_01Extend"))
        or not prop:call(api.component) or not prop:call(api.propValid) then
        return
    end

    local container = extend:get_field("_MiniComponentContainer")
    local entries, count = items(container)
    local controller = count == 1 and arrays.entry(entries, 0)
    if not controller or not controller:get_type_definition():is_a("app.cEmPropDecoEnemyController") or not owned(controller) then
        return
    end

    local object = assert(prop:call(api.object))

    for _, slot in ipairs(slots) do
        if not slot.controller then
            local id = prop:get_address()
            local ordered = refs.hold(assert(arrays.create("ace.minicomponent.cUpdatableBase", 3)))
            slot.container = refs.hold(container)
            slot.controller, s.rows[id] = controller, slot
            local ok, reason = pcall(insert, slot, object, ordered)
            refs.drop(ordered)

            if not ok then
                detach(s, id)
                error(reason)
            end

            return
        end
    end

    error("Teostra scenery layout changed")
end

local function existing(s)
    local manager = sdk.get_managed_singleton("app.EmPropManager")
    local entities = manager and manager:call(api.entities)
    if not entities then
        return false
    end

    assert(entities:get_type_definition():is_a("app.cEmPropEntityManager"))
    local list = entities:get_field("_Entities")
    local entries = list:get_field("_Array")

    for i = 0, list:get_field("_Count") - 1 do
        local entity = arrays.entry(entries, i)
        if entity and entity:get_type_definition():is_a("app.cEmPropEntity") then
            attach(s, entity:get_field("_Controller"))
        end
    end

    return true
end

local function starting(_, args)
    thread.get_hook_storage().prop = sdk.to_managed_object(args[2])
end

local function started(s, value)
    attach(s, thread.get_hook_storage().prop)
    return value
end

local function destroy(s, args)
    local id = sdk.to_int64(args[2])
    local slot = s.rows[id]
    if slot then
        local key = slot.controller:get_address()
        detach(s, id)

        if s.hidden[key] then
            s.hidden[key].controller:release()
            s.hidden[key] = nil
        end
    end
end

local function enter(s, args)
    local light = sdk.to_managed_object(args[2])
    if not light or not light:get_type_definition():is_a("app.TentLightController") or light:get_field("_IsDisable")
        or light:get_field("_NoCave") or light:get_field("_InCave") then
        return
    end

    local object = light:call(api.object)
    local transform = object and object:call(api.transform)
    if transform and s.inZone(transform:call(api.position)) then
        local ctx = sdk.to_int64(args[1])
        local frame = { ctx = ctx, light = light, parent = s.entries[ctx] }
        s.entries[ctx] = frame
        thread.get_hook_storage().entry = frame
    end
end

local function entered(s, value)
    local frame = thread.get_hook_storage().entry
    if frame and s.entries[frame.ctx] == frame then
        s.entries[frame.ctx] = frame.parent
    end

    return value
end

-- TentLightController.getIn 0x91cfcb5 selects the cave lights inside the weather zone.
local function lighting(s, args)
    local frame = s.entries[sdk.to_int64(args[1])]
    if not frame or frame.light:get_address() ~= sdk.to_int64(args[2]) or not present(s) then
        return
    end

    local light = frame.light
    assert(light:get_type_definition():is_a("app.TentLightController"))
    local id = light:get_address()
    if not light:get_field("_IsDim") and not s.lights[id] then
        s.lights[id] = light:add_ref()
    end

    light:call(api.cave)
    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function hook(key, before, after)
    local method = assert(sdk.find_type_definition(bindings[key][1]):get_method(api[key]))
    sdk.hook(method, function(args)
        local s = active
        if s and s.live and (not s.failure or before == destroy) then
            local ok, result = pcall(before, s, args)
            if ok then
                return result
            end

            s.failure = result
            core.fail("Teostra stage", result)
        end
    end, after and function(value)

        local s = active
        if s and s.live and not s.failure then
            local ok, result = pcall(after, s, value)
            if ok then
                return result
            end

            s.failure = result
            core.fail("Teostra stage", result)
        end

        return value
    end)
end

function decor.install()
    for key in pairs(bindings) do
        assert(api[key], "Missing Teostra stage binding " .. key)
    end

    assert(hidden == 0 and life == 1 and inactive == 2 and climate[0] and climate[1] and climate[2])
    assert(probe.available())
    copy = assert(sdk.find_type_definition("System.Array"):get_method(api.copy))
    local method = assert(sdk.find_type_definition(step.tick[1]):get_method(step.tick[2]))

    for _ in pairs(layouts) do
        local slot = {}
        slot.first, slot.firstReady = driver(slot, method, begin)
        slot.last, slot.lastReady = driver(slot, method, finish)
        slots[#slots + 1] = slot
    end

    hook("propStart", starting, started)
    hook("propDestroy", destroy)
    hook("enter", enter, entered)
    hook("default", lighting)
end

function decor.ready()
    for _, slot in ipairs(slots) do
        if not slot.firstReady() or not slot.lastReady() then
            return false
        end
    end

    return #slots > 0
end

function decor.bind(s, admitted)
    assert(not active)
    assert(decor.ready(), "Teostra scenery callbacks unavailable")

    active = {
        owner = s,
        admitted = admitted,
        inZone = s.inZone,
        hidden = {},
        lights = {},
        rows = {},
        entries = {},
    }
end

function decor.update(s)
    local t = active
    assert(t and t.owner == s and not t.failure, t and t.failure or "Teostra stage owner changed")

    if s.ready and not t.live then
        t.live = true
        t.live = existing(t)
    elseif not s.ready and t.live then
        clear(t)
    end
end

function decor.unbind(s)
    if active and active.owner == s then
        clear(active)
        active = nil
    end
end

return decor
