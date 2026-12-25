local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local probe = require("ascendance.enemy.probe")
local events = require("ascendance.enemy.motion")
local refs = require("ascendance.enemy.refs")
local unique = require("ascendance.quest.araketa.data.unique")._SpeciesInfo
local flags = require("ascendance.quest.araketa.enemy.continue")
local effects = require("ascendance.quest.araketa.enemy.tracks_fx")
local movement = require("ascendance.quest.araketa.enemy.tracks_move")
local traces = require("ascendance.quest.araketa.stage.traces")
local dive = require("ascendance.quest.araketa.enemy.tracks_dive")
local tracks = {}

local bindings = {
    manager = { "app.EnemyCharacter", "get_MotionTrackManager()" },
    live = { "app.EnemyCharacter", "get_ValidGameObject()" },
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    position = { "via.Transform", "get_Position()" },
    move = { "via.Transform", "set_Position(via.vec3)" },
    delta = { "via.Component", "get_DeltaTime()" },
    current = { "app.EnemyCharacter", "getCurrentAction()" },
    ground = { "app.EmCommonActionComponent.acFlySetting", "transitionGround()" },
    fly = { "app.EmCommonActionComponent.acFlySetting", "transitionToFly()" },
    enabled = { "app.mcMotionTrackManager", "get_IsEnabled()" },
    init = { "ace.minicomponent.cUpdatableBase", ".ctor()" },
    add = { "ace.minicomponent.cMiniComponentContainer_Updatable", "addMiniComponent(via.GameObject, ace.minicomponent.cUpdatableBase)" },
    remove = { "ace.minicomponent.cMiniComponentContainer_Updatable", "removeMiniComponent(ace.minicomponent.cUpdatableBase)" },
    copy = { "System.Array", "Copy(System.Array, System.Array, System.Int32)" },
    node = { "app.mcMotionTrackManager", "getOriginalMotionNode(System.Int32)" },
    blend = { "app.mcMotionTrackManager", "getOriginalBlendNodeList(System.Int32)" },
    count = { "System.Collections.Generic.ICollection`1<via.motion.MotionNodeCtrl>", "get_Count()" },
    item = { "System.Collections.Generic.IList`1<via.motion.MotionNodeCtrl>", "get_Item(System.Int32)" },
    bank = { "via.motion.MotionNodeCtrl", "get_MotionBankID()" },
    motion = { "via.motion.MotionNodeCtrl", "get_MotionID()" },
    frame = { "via.motion.MotionNodeCtrl", "get_Frame()" },
    last = { "via.motion.MotionNodeCtrl", "get_EndFrame()" },
    previous = { "via.motion.MotionNodeCtrl", "get_MotionPrevFrame()" },
    filter = { "via.motion.MotionNodeCtrl", "getSequenceFilteringParam(System.UInt32)" },
    playing = { "via.motion.MotionNodeCtrl", "get_SequenceActive()" },
    component = { "app.CharacterBase", "get_MotionComponent()" },
    layer = { "via.motion.Motion", "getLayer(System.UInt32)" },
    layer_bank = { "via.motion.TreeLayer", "get_MotionBankID()" },
    layer_motion = { "via.motion.TreeLayer", "get_MotionID()" },
    motion_info = { "via.motion.Motion", "getMotionInfo(System.UInt32, System.UInt32, via.motion.MotionInfo)" },
    mirror = { "via.motion.MotionInfo", "get_SymmetryMirror()" },
    layer_index = { "app.cMotionTrackControllerBase", "get_LayerIndex()" },
    blocked = { "app.cMotionTrackControllerBase.cTrackInfo", "get_IsFilterFailed()" },
    number = { "app.cMotionTrackControllerBase.cTrackInfo", "get_TrackNo()" },
    range = { "app.cMotionTrackControllerRangeBase`1<app.motion_track.EmMotionTrack.HeightAdjust>", "getCurrentRangeIndex(System.Int32)" },
    continue = { "app.cMotionTrackControllerBase", "trySetOverwriteEndMode(app.cMotionTrackControllerBase.END_MODE)" },
    trace = { "app.EmMotionTrackController.cCreateTraceGimmickBase`1<app.motion_track.EmMotionTrack.CreateTraceGimmick>",
        "doTriggered(System.Int32)" },
    triggers = { "app.cMotionTrackControllerTriggerBase`1<app.motion_track.EmMotionTrack.CreateTraceGimmick>",
        "getTriggerCount(System.Int32)" },
    fixed = { "app.motion_track.EmMotionTrack.CreateTraceGimmick", "get_GmID()" },
    crossing = { "app.EmMotionTrackController.cChangeStateFly", "doRangeUpdate(System.Int32, System.Single)" },
    height = { "app.EmMotionTrackController.cHeightAdjust", "doRangeUpdate(System.Int32, System.Single)" },
    calc = { "app.EmMotionTrackController.cHeightAdjust", "calcMoveVec(System.Int32)" },
    angle = { "app.EmMotionTrackController.cRotAdjustTargetRange", "doRangeEnter(System.Int32)" },
    speed = { "app.EmMotionTrackController.cPosAdjustTargetDynamic", "calcSpeedParameter(System.Int32)" },
    cast = { "app.AppRaycastManager",
        "castRayImmediate(app.RAY_CAST_TYPE, via.vec3, via.vec3, System.Action`1<via.physics.CastRayResult>)" },
    contacts = { "via.physics.CastRayResult", "get_NumContactPoints()" },
    point = { "via.physics.CastRayResult", "getContactPoint(System.UInt32)" },
}

local API = core.api(bindings)
local terrain = core.enum("app.RAY_CAST_TYPE", "TERRAIN_CHARACTER")
local continue = core.enum("app.cMotionTrackControllerBase.END_MODE", "CONTINUE")
local instances, actors, managers = {}, {}, {}
local hooks = {}
local data

local function list_item(list, index)
    if list and index >= 0 and list:get_field("_size") > index then
        return arrays.entry(list:get_field("_items"), index)
    end
end

local function character(behavior)
    if not behavior.active or not behavior.info or not behavior.holder
        or not core.same(behavior.info:get_field("<Context>k__BackingField"), behavior.holder) then
        return
    end

    local em = behavior.holder:get_field("_Em")
    local basic = em and em:get_field("Basic")
    if basic and basic:get_field("EmID") == behavior.herd.id then
        return behavior.info:get_field("<Character>k__BackingField")
    end
end

local function transform(actor)
    local object = actor:call(API.object)
    return object and object:call(API.transform)
end

local function valid(state)
    local actor = state and character(state.owner)
    if not actor or actor:get_address() ~= state.actor then
        return
    end

    -- 0x4451090 only tests pointers. The first invoke can report a pending engine exception.
    local ok, live = pcall(actor.call, actor, API.live)
    if not ok then
        if not tostring(live):find("Invoke threw an exception", 1, true) or not core.same(character(state.owner), actor) then
            error(live, 0)
        end

        live = actor:call(API.live)
    end

    if live then
        return actor
    end
end

local function failed(state, reason)
    state.interrupted = true
    core.fail("Araketa tracks", reason)
end

local function leaf(manager, node, bank, id)
    if bank ~= 50 or not data.trees[id] then
        return node, bank, id
    end

    local blends = manager:call(API.blend, 0)
    local chosen

    for i = 0, blends and blends:call(API.count) - 1 or -1 do
        local child = blends:call(API.item, i)
        if child and child:call(API.playing) then
            local slot = child:call(API.bank)
            local motion = child:call(API.motion)

            for _, pair in ipairs(data.trees[id]) do
                if slot == pair[1] and motion == pair[2] then
                    assert(not chosen, "Multiple Araketa sequence nodes")
                    chosen = child
                    bank = slot
                end
            end
        end
    end

    if chosen then
        return chosen, bank, chosen:call(API.motion)
    end
end

local function sequence(manager)
    local node = manager:call(API.node, 0)
    if not node then
        return
    end

    local current, slot, id = leaf(manager, node, node:call(API.bank), node:call(API.motion))
    local bank = data.banks[slot]
    return current, bank and bank[id], slot, id
end

local function filtered(row, mask)
    return (not row.needs or mask & row.needs ~= 0) and (not row.excludes or mask & row.excludes == 0)
end

local function end_camera(state, next_active)
    for key in pairs(state.camera) do
        if not next_active[key] and state.owner.endCamera then
            state.owner.endCamera(state.owner, key)
        end
    end

    state.camera = next_active
end

local function reset(state, actor)
    if actor and state.shadow then
        for row in pairs(state.active) do
            if row.kind == "MoveSpecialAttackDiveShadow" then
                effects.update(state, actor, row, 1)
            end
        end
    end

    movement.clear(state)
    state.crossing = {}
    end_camera(state, {})
    state.node, state.mask, state.frame = nil, nil, nil
    state.interrupted = nil
    state.active = {}
end

local function transition(state, pointer)
    local actor = valid(state)
    if actor then
        reset(state, actor)
        local node = sdk.to_managed_object(pointer)
        state.mask = node and node:call(API.filter, 0)
    end
end

local function flight(actor, target)
    local action = actor:call(API.current)
    local array = action and action:get_field("_ActionComponentArray")
    local list = array and array:get_field("_ElementList")
    if list then
        for i = 0, list:get_field("_size") - 1 do
            local element = list_item(list, i)
            local component = element and element:get_type_definition():is_a(
                "app.AppActionUtil.cActionParamEditableArray`1.cElement<app.cCharacterActionComponentBase>") and element:get_field("Data")
            if component and component:get_type_definition():is_a("app.EmCommonActionComponent.acFlySetting") then
                component:call(target == "GROUND" and API.ground or API.fly)
                return
            end
        end
    end
end

-- The rush ray uses TERRAIN_CHARACTER, with vertical speed in units per second (beta 0xd80780).
local function rush(actor)
    local root = transform(actor)
    local pos = root:call(API.position)
    local from = Vector3f.new(pos.x, pos.y + unique.RushRayCheckYStart, pos.z)
    local to = Vector3f.new(pos.x, pos.y + unique.RushRayCheckYEnd, pos.z)
    local manager = sdk.get_managed_singleton("app.AppRaycastManager")
    local ray = manager:call(API.cast, terrain, from, to, nil)
    if not ray or ray:call(API.contacts) == 0 then
        return
    end

    local ground = ray:call(API.point, 0):get_field("Position")
    local step = root:call(API.delta) * 0.01666666753590107 * unique.RushMaxChangeHeightSpeed
    local height = math.max(pos.y - step, math.min(pos.y + step, ground.y))
    root:call(API.move, Vector3f.new(pos.x, height, pos.z))
end

local function symmetry(actor, layer_index)
    local motion = actor:call(API.component)
    local layer = motion:call(API.layer, layer_index)
    local info = sdk.create_instance("via.motion.MotionInfo")
    return motion:call(API.motion_info, layer:call(API.layer_bank), layer:call(API.layer_motion), info)
        and info:call(API.mirror)
end

local function native_event(state, ctrl, index, name)
    if ctrl:call(API.layer_index) ~= 0 then
        return
    end

    local info = list_item(ctrl:get_field("_TrackInfos"), index)
    if not info or info:call(API.blocked) then
        return
    end

    local range

    if name == "CreateTraceGimmick" then
        -- updateAfterMotionEnd advances the index after doTriggered (base game 0x3b1fb74).
        if ctrl:call(API.triggers, index) ~= 1 then
            return
        end

        range = 0
    else
        range = ctrl:call(API.range, index)
    end

    local number = info:call(API.number)

    if name == "ChangeStateFly" then
        local key = ctrl:get_address()

        -- 0x6db2f34 and 0x6db3085 still run the previous track after the layer switches.
        if ctrl:get_field("_IsProcessingAfterMotion") then
            local row = state.carried[key]
            if row and row.native == number and row.range == range then
                return row, true
            end

            return
        end

        state.carried[key] = nil
    end

    local _, entries = sequence(state.manager)
    if entries then
        for _, row in ipairs(entries) do
            if row.kind == name and row.native == number and row.range == range then
                return row
            end
        end
    end
end

local function height(actor, ctrl, index, args)
    -- Beta 0x8ea77d scales by the track frame delta for these nine windows.
    local delta = sdk.to_float(args[4])
    local root = transform(actor)
    ctrl:set_field("_ElapsedFrame", ctrl:get_field("_ElapsedFrame") + delta)

    if ctrl:get_field("_IsUpdateTargetPos") then
        ctrl:call(API.calc, index)
    end

    local pos = root:call(API.position)
    root:call(API.move, Vector3f.new(pos.x, pos.y + delta * ctrl:get_field("_MoveValue"), pos.z))
    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function mirror(actor, ctrl, index, row)
    if not symmetry(actor, 0) then
        return
    end

    local track = arrays.entry(ctrl:get_field("_Tracks"), index)
    local def = track:get_type_definition()
    assert(row.angle and def:is_a("app.motion_track.EmMotionTrack.RotAdjustTargetRange")
        or not row.angle and def:is_a("app.motion_track.EmMotionTrack.PosAdjustTargetDynamic"))
    local settings = track:get_field("_AdvancedSettings")
    local field = row.angle and "_BaseAngleOffset" or "_TargetOffset"
    local old = settings:get_field(field)
    local storage = thread.get_hook_storage()
    storage.settings, storage.field, storage.value = settings, field, old

    if row.angle then
        assert(old == row.angle)
        settings:set_field(field, -old)
    else
        assert(math.abs(old.x - row.x) < 1e-6)
        settings:set_field(field, Vector3f.new(-old.x, old.y, old.z))
    end
end

local function after_mirror(value)
    local storage = thread.get_hook_storage()
    if storage.settings then
        storage.settings:set_field(storage.field, storage.value)
    end

    return value
end

local names = {
    trace = "CreateTraceGimmick",
    crossing = "ChangeStateFly",
    height = "HeightAdjust",
    speed = "PosAdjustTargetDynamic",
    angle = "RotAdjustTargetRange",
}

local function controller(state, actor, ctrl, key, args)
    if state.interrupted or not valid(state) then
        return
    end

    local index = sdk.to_int64(args[3]) & 0xffffffff
    local row, carried = native_event(state, ctrl, index, names[key])
    if not row then
        return
    end

    if key == "trace" then
        local track = arrays.entry(ctrl:get_field("_Tracks"), index)
        if track:call(API.fixed):get_field("_Value") == row.gimmick and traces.request(state.owner, actor, row) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    elseif key == "height" then
        return height(actor, ctrl, index, args)
    elseif key == "crossing" then
        flags.on(state.owner, 108)

        if carried then
            return
        end

        state.carried[ctrl:get_address()] = row

        if not state.crossing[row] then
            ctrl:call(API.continue, continue)
            state.crossing[row] = true
        end
    else
        mirror(actor, ctrl, index, row)
    end
end

local function advance(state, actor, row, frame)
    local behavior = state.owner

    if row.kind == "ActionFlyState" then
        flight(actor, row.state)
    elseif row.kind == "DisableEscapeDashPlayer" then
        behavior.escape(behavior, 0)
    elseif row.kind == "EnableEscapeDashAlwaysPlayer" then
        behavior.escape(behavior, 1)
    elseif row.kind == "MoveSpecialAttackDiveShadow" then
        effects.update(state, actor, row, math.min(1, (frame - row.start) / (row.stop - row.start + 1)))
    elseif row.kind == "RushActionHeightAdjust" then
        rush(actor)
    end
end

local function update(state)
    local actor = valid(state)
    local manager = state.manager

    if state.interrupted then
        reset(state, actor)
    end

    if not actor or not manager:call(API.enabled) then
        reset(state, actor)
        return
    end

    local node, entries = sequence(manager)
    if not entries then
        if state.node then
            reset(state, actor)
        end

        return
    end

    local frame = node:call(API.frame)
    if state.node and (state.node ~= entries or frame < state.frame) then
        reset(state, actor)
    end

    if not state.mask then
        state.mask = node:call(API.filter, 0)
    end

    local previous = state.frame
    if previous == nil then
        local prior = manager:get_field("_PrevFrame")
        previous = prior and arrays.value(prior, 0) or node:call(API.previous)
        if previous > frame then
            previous = 0
        end
    end

    local camera, active = {}, {}
    local last = node:call(API.last)

    for _, row in ipairs(entries) do
        if filtered(row, state.mask) then
            local first = row.start
            local stop = math.min(last, row.stop + 1)

            if row.trigger then
                if first <= frame and (first > previous or not state.node and first == previous) then
                    advance(state, actor, row, frame)
                end
            elseif first <= frame and frame < stop then
                active[row] = true

                if row.kind == "EnemyCamera" or row.kind == "DisableTargetCamera" then
                    camera[row.kind] = row
                else
                    if not state.active[row] then
                        movement.enter(state, actor, node, row, frame)
                    end

                    advance(state, actor, row, frame)
                end
            elseif frame >= stop and previous < stop and (state.active[row] or previous <= first) then
                if row.kind == "MoveSpecialAttackDiveShadow" then
                    effects.update(state, actor, row, 1)
                end

                if not state.active[row] then
                    movement.enter(state, actor, node, row, frame)
                end

                movement.exit(state, actor, node, row)
                state.crossing[row] = nil
            end
        end
    end

    end_camera(state, camera)

    for key, row in pairs(camera) do
        state.owner.camera(state.owner, key, row.low, row.high)
    end

    state.frame, state.node, state.active = frame, entries, active
end

local function move(state, late)
    if state.interrupted or not state.moves[1] then
        return
    end

    local actor = valid(state)
    if not actor or not state.manager:call(API.enabled) then
        movement.clear(state)
        return
    end

    local node, entries = sequence(state.manager)
    if entries ~= state.node then
        movement.clear(state)
    elseif late then
        movement.late(state, actor)
    else
        movement.update(state, actor, node)
    end
end

local drivers = {}

local methods = {
    tick = { "ace.minicomponent.cUpdatableBase", "update()" },
    late = { "ace.minicomponent.cUpdatableBase", "lateUpdate()" },
}

local copy

local function drive(slot, late)
    local state = slot.state
    if state and state.moves[1] then
        local ok, reason = pcall(move, state, late)
        if not ok then
            failed(state, reason)
        end
    end
end

local function prime()
    assert(probe.available())
    local info = sdk.find_type_definition("app.cEnemyManageInfo")
    assert(info:get_field("<Context>k__BackingField") and info:get_field("<Character>k__BackingField"))
    assert(sdk.find_type_definition("app.cEnemyContextHolder"):get_field("_Em"))
    assert(sdk.find_type_definition("app.cEnemyContext"):get_field("Basic"))
    assert(sdk.find_type_definition("app.cEmModuleBasic"):get_field("EmID"))
    copy = assert(sdk.find_type_definition("System.Array"):get_method(API.copy))

    for i = #drivers + 1, 3 do
        local host = assert(sdk.create_instance("ace.minicomponent.cUpdatableBase", true)):add_ref()
        local slot = { host = host }
        local original = probe.capture(host)

        for key, pair in pairs(methods) do
            local def = assert(sdk.find_type_definition(pair[1]):get_method(pair[2]))
            sdk.hook_vtable(host, def, function() drive(slot, key == "late") end, function(value) return value end)
        end

        slot.ready = probe.attach(host, original, methods)
        drivers[i] = slot
    end
end

function tracks.ready()
    for _, slot in ipairs(drivers) do
        if not slot.ready() then
            return false
        end
    end

    return #drivers == 3 and events.ready()
end

local function detach(state)
    if state.motion then
        events.detach(state.motion)
        state.motion = nil
    end

    local slot = state.driver
    if slot then
        local host = slot.host
        if not host:get_field("_IsDestroy") then
            state.container:call(API.remove, host)
        end

        host:set_field("_Owner", nil)
        refs.drop(state.container)
        slot.state, state.driver, state.container = nil, nil, nil
    end
end

local function run(state, fn, ...)
    local ok, result = pcall(fn, state, ...)
    if ok then
        return result
    end

    failed(state, result)
end

-- Both loops (0x4008050, 0x4008100) walk the same list in ascending order.
local function insert(state, actor, slot)
    local container = assert(actor:get_field("_UpdatableMiniComponentContainer"))
    local list = container:get_field("_MiniComponents")
    local count = list:get_field("_Count")
    local items = list:get_field("_Array")
    assert(count > 0 and count <= arrays.length(items), "Araketa component list unavailable")
    local ordered = refs.hold(assert(arrays.create("ace.minicomponent.cUpdatableBase", count + 1)))
    state.ordered = ordered
    local index = 0

    for i = 0, count - 1 do
        local item = arrays.entry(items, i)
        if core.same(item, state.manager) then
            ordered:call("Set", index, slot.host)
            index = index + 1
        end

        ordered:call("Set", index, item)
        index = index + 1
    end

    assert(index == count + 1, "Araketa motion manager missing from update list")

    local host = slot.host
    host:call(API.init)
    host:set_field("_IsDestroy", false)
    state.container = refs.hold(container)
    slot.state, state.driver = state, slot
    container:call(API.add, assert(actor:call(API.object)), host)
    list = container:get_field("_MiniComponents")
    items = list:get_field("_Array")
    assert(list:get_field("_Count") == count + 1 and core.same(arrays.entry(items, count), host),
        "Unexpected Araketa component order")
    copy:call(nil, ordered, items, count + 1)

    state.motion = assert(events.attach(state.manager, {
        setup = function(pointer) run(state, transition, pointer) end,
        before = function() run(state, update) end,
    }))
end

local function attach(state, actor)
    for _, slot in ipairs(drivers) do
        if not slot.state and slot.ready() then
            local ok, reason = pcall(insert, state, actor, slot)

            if state.ordered then
                refs.drop(state.ordered)
                state.ordered = nil
            end

            if not ok then
                detach(state)
                return nil, reason
            end

            return true
        end
    end

    return nil, "No free Araketa motion component"
end

local function dispatch(key, args)
    if not next(managers) then
        return
    end

    local ctrl = sdk.to_managed_object(args[2])
    local actor = ctrl and ctrl:get_field("_Character")
    local state = actor and actors[actor:get_address()]
    if state then
        return run(state, controller, actor, ctrl, key, args)
    end
end

local function install(source)
    for key in pairs(bindings) do
        assert(API[key], "missing motion binding " .. key)
    end

    prime()
    effects.prepare()
    movement.prepare(source)
    dive.prepare()
    assert(terrain and continue and thread.get_hook_storage and unique.RushAdjustHeightScale1 == 0)

    if not hooks.motion then
        events.prime(3)
        hooks.motion = true
    end

    for _, key in ipairs({ "height", "crossing", "speed", "angle", "trace" }) do
        if not hooks[key] then
            local method = sdk.find_type_definition(bindings[key][1]):get_method(API[key])
            local post = (key == "speed" or key == "angle") and after_mirror or nil
            sdk.hook(method, function(args) return dispatch(key, args) end, post)
            hooks[key] = true
        end
    end
end

function tracks.prepare(source)
    if not source or not source.banks or not source.trees or next(managers) and data ~= source then
        return nil, "missing or changed Araketa motion data"
    end

    local ok, reason = pcall(install, source)
    if not ok then
        return nil, reason
    end

    data = source
    return true
end

function tracks.bind(behavior, manager)
    local actor = data and character(behavior)
    if not actor or not manager or not core.same(manager, actor:call(API.manager))
        or not core.same(actor, manager:get_field("_Character")) then
        return nil, "missing Araketa motion track manager"
    end

    local address = actor:get_address()
    local key = manager:get_address()
    local state = instances[behavior]
    if state then
        if actors[address] == state and managers[key] == state then
            return true
        end

        return nil, "Araketa motion owner changed"
    end

    if actors[address] or managers[key] then
        return nil, "Araketa motion owner collision"
    end

    state = {
        owner = behavior,
        actor = address,
        manager = manager,
        key = key,
        camera = {},
        active = {},
        crossing = {},
        carried = {},
        moves = {},
    }

    local ok, reason = attach(state, actor)
    if not ok then
        return nil, reason
    end

    actors[address], managers[key], instances[behavior] = state, state, state
    return true
end

function tracks.requestDiveShadow(behavior)
    local state = instances[behavior]
    local actor = valid(state)
    if not actor then
        return nil, "missing Araketa dive shadow owner"
    end

    return effects.request(state, actor)
end

function tracks.endDiveShadow(behavior)
    local state = instances[behavior]
    if state then
        effects.stop(state)
    end

    return true
end

function tracks.unbind(behavior)
    local state = instances[behavior]
    if not state then
        return true
    end

    detach(state)
    actors[state.actor], managers[state.key], instances[behavior] = nil, nil, nil
    effects.stop(state)
    reset(state)
    return true
end

return tracks
