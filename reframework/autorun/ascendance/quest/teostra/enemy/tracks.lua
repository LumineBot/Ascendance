local arrays = require("ascendance.enemy.arrays")
local core = require("ascendance.core")
local callbacks = require("ascendance.enemy.motion")
local shell = require("ascendance.quest.teostra.enemy.shell")
local terrain = require("ascendance.quest.teostra.enemy.terrain")
local data = require("ascendance.quest.teostra.enemy.tracks_data")
local tracks = {}
local active, installed, sceneMethod, deltaMethod

local methods = {
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    delta = { "via.Component", "get_DeltaTime()" },
    globalDelta = { "via.Application", "get_DeltaTime()" },
    scene = { "via.SceneManager", "get_CurrentScene()" },
    scale = { "via.Scene", "get_TimeScale()" },
    manager = { "app.EnemyCharacter", "get_MotionTrackManager()" },
    motion = { "app.CharacterBase", "get_MotionComponent()" },
    layer = { "via.motion.Motion", "getLayer(System.UInt32)" },
    layerEnd = { "via.motion.TreeLayer", "get_EndFrame()" },
    advance = { "via.motion.TreeLayer", "get_LocalAddFrame()" },
    speed = { "via.motion.TreeLayer", "get_Speed()" },
    original = { "app.mcMotionTrackManager", "getOriginalMotionNode(System.Int32)" },
    predict = { "app.mcMotionTrackManager", "predictNextMotionEnd(via.motion.MotionNodeCtrl, System.Single)" },
    bank = { "via.motion.MotionNodeCtrl", "get_MotionBankID()" },
    id = { "via.motion.MotionNodeCtrl", "get_MotionID()" },
    frame = { "via.motion.MotionNodeCtrl", "get_Frame()" },
    finish = { "via.motion.MotionNodeCtrl", "get_EndFrame()" },
    page = { "via.motion.MotionNodeCtrl", "getSequenceFilteringParam(System.UInt32)" },
    enemy = { "app.cEnemyContextHolder", "get_Em()" },
    parts = { "app.cEmModuleParts", "get_BreakPartsByMultiPartsIdx()" },
    broken = { "app.cEmModuleParts.cBreakParts", "get_IsBreak()" },
    grapple = { "app.cEmAIStateManager", "get_IsGrapple()" },
    add = { "app.CharacterBase", "addMotionSequenceFilter(app.MOTION_SEQUENCE_FILTER_ID, System.Boolean, System.Int32)" },
}

local api = core.api(methods)

local function single(n)
    return (string.unpack("<f", string.pack("<f", n)))
end

local delay, frameSeconds = single(0.02), single(1 / 60)

local function add(state, page, bit)
    state.filter:set_field("PageNo", page)
    state.filter:set_field("FilterNo", bit)
    state.character:call(api.add, state.filter, false, 0)
end

local function filters(state)
    local values = state.behavior.state
    local mode, level = values.barrier_mode, values.barrier_level
    local context = state.behavior.holder:call(api.enemy)
    assert(context and context:get_type_definition():is_a("app.cEnemyContext"), "Teostra context unavailable")
    local parts = context:get_field("Parts")
    local broken = parts and parts:call(api.parts)
    local head = broken and arrays.length(broken) > 3 and arrays.entry(broken, 3)
    local ai = context:get_field("AIStateManager")

    if values.quest_rank == 3 then
        add(state, 0, 30)
    end

    if values.barrier_sealed then
        add(state, 0, 31)
    end

    -- doUpdateBegin 0x7dea23 sets both level 2 bits.
    if level == 2 then
        add(state, 0, 2)
        add(state, 0, 5)
    elseif (level == 0 or level == 1) and (mode == 0 or mode == 1) then
        add(state, 0, 3 * mode + level)
    end

    if head and head:call(api.broken) then
        add(state, 0, 13)
    end

    if values.enable_barrier_effect then
        add(state, 1, values.enable_angry_effect and 1 or 0)
    end

    if ai and ai:call(api.grapple) then
        add(state, 0, 10)
    end
end

local function ignite(state)
    local owner = state.behavior

    if state.pending then
        local ok, why = shell.destroy(owner, state.pending)
        if ok == nil then
            error(why)
        end

        state.pending = nil
    end

    if not state.ignite then
        return
    end

    local object = state.character:call(api.object)
    local transform = object and object:call(api.transform)
    assert(transform, "Teostra dust clock unavailable")
    state.timer = single(state.timer - single(transform:call(api.delta) * frameSeconds))

    if state.head > state.tail then
        state.ignite, state.timer = false, 0
        return
    end

    if state.timer > 0 then
        return
    end

    -- DustIgnitionUpdate 0x7df01a spends one queue entry per call, even for an expired shell.
    local item = state.queue[state.head]
    state.queue[state.head] = nil
    state.head = state.head + 1
    if state.head > state.tail then
        state.head, state.tail = 1, 0
    end

    local made, why = shell.child(owner, item)
    if made == nil then
        error(why)
    end

    if made then
        state.pending, state.timer = item, delay
    end
end

local function emit(state, spec, phase, frame)
    if spec.name == "DustIgnition" then
        state.ignite = true
        return
    end

    local ok, reason = state.behavior.track(state.behavior, spec.name, phase, spec.props, frame)
    if ok == false or ok == nil and reason then
        error(reason or "Teostra track failed " .. spec.name)
    end
end

local function close(state, frame)
    local motion = state.motion
    if motion and motion.range then
        local spec = motion.range
        motion.range = nil
        emit(state, spec, "exit", frame or motion.last)
    end
end

local function detach(state)
    close(state)
    state.motion = nil
    state.initialized = true
end

local function setup(state, node)
    detach(state)

    if not node then
        return
    end

    local bank, id = node:call(api.bank), node:call(api.id)
    local list = data[bank] and data[bank][id]
    if not list then
        return
    end

    state.motion = { bank = bank, id = id, events = list }
end

-- getSequenceTracks checks the node's live filters at 0x5528740.
local function enabled(node, spec)
    if not spec.page then
        return true
    end

    local page = node:call(api.page, spec.page)
    return spec.needs and page & spec.needs ~= 0 or spec.barred and page & spec.barred == 0
end

local function advance(state, motion, frame)
    local range = motion.range
    if range and motion.last < frame then
        emit(state, range, "update", math.min(frame, range.stop))

        if frame >= range.stop then
            close(state, range.stop)
        end
    end

    motion.last = frame
end

local function sample(state, motion, node, first, last, include)
    motion.last = first

    for _, spec in ipairs(motion.events) do
        if spec.first > last then
            break
        end

        if spec.first > first or include and (spec.first == first or spec.stop and first < spec.stop) then
            local frame = math.max(spec.first, first)
            advance(state, motion, frame)

            if spec.stop then
                motion.range = spec
                emit(state, spec, "enter", frame)
            elseif enabled(node, spec) then
                emit(state, spec, "trigger", frame)
            end
        end
    end

    advance(state, motion, last)
end

local function keys(state)
    if state.initialized and not state.motion then
        return
    end

    local manager = state.manager
    local reserved = manager:get_field("_ReservedNodes")
    if not reserved or arrays.length(reserved) == 0 or not arrays.entry(reserved, 0) then
        return
    end

    -- The manager keeps the original node here through deferred layer transitions.
    local node = manager:call(api.original, 0)

    if not state.initialized then
        setup(state, node)
    end

    local motion = state.motion
    if not motion or not node or motion.finished then
        return
    end

    if node:call(api.bank) ~= motion.bank or node:call(api.id) ~= motion.id then
        detach(state)
        return
    end

    local layer = state.character:call(api.motion):call(api.layer, 0)
    local frame, finish = node:call(api.frame), node:call(api.finish)
    if not layer or frame < 0 or finish <= 0 then
        return
    end

    local first, last = motion.last == nil, motion.last
    if first then
        local layerEnd = layer:call(api.layerEnd)
        last = layerEnd > 0 and single(frame - layer:call(api.advance) * finish / layerEnd) or frame
        if last < 2 ^ -23 then
            last = 0
        end
    end

    if frame < last - 0.001 then
        sample(state, motion, node, last, finish, first)
        close(state, finish)
        last, first = 0, true
    end

    if frame >= last then
        sample(state, motion, node, last, frame, first)
    end

    if layer:call(api.speed) >= 2 ^ -23 then
        local scene = sceneMethod:call(nil)
        local delta = scene and single(deltaMethod:call(nil) * scene:call(api.scale))
        if delta and manager:call(api.predict, node, delta) then
            sample(state, motion, node, frame, finish, false)
            close(state, finish)
            motion.finished = true
        end
    end
end

local function checked(state, fn, ...)
    local ok, reason = pcall(fn, state, ...)
    if ok then
        return reason
    end

    state.error = tostring(reason)
    core.fail("Teostra motion tracks", reason)
end

local function owned(state, fn, ...)
    local character = state.manager:get_field("_Character")
    if character and character:get_address() == state.character:get_address() then
        fn(state, ...)
    end
end

local function listen(state, fn)
    return function(...)
        if state == active and not state.error then
            checked(state, owned, fn, ...)
        end
    end
end

function tracks.install()
    if installed then
        return true
    end

    for key in pairs(methods) do
        if not api[key] then
            return nil, "Teostra motion API unavailable " .. key
        end
    end

    sceneMethod = sdk.find_type_definition("via.SceneManager"):get_method(api.scene)
    deltaMethod = sdk.find_type_definition("via.Application"):get_method(api.globalDelta)
    local ready, reason = terrain.install(function() return active end, checked)
    if not ready then
        return nil, reason
    end

    callbacks.prime(1)
    installed = true
    return true
end

function tracks.bind(behavior, character)
    if not installed or active or not behavior or not behavior.holder or not behavior.track or not character then
        return nil, "Teostra motion owner unavailable"
    end

    local manager = character:call(api.manager)
    if not manager then
        return nil, "Teostra motion manager unavailable"
    end

    local state = {
        behavior = behavior,
        character = character,
        manager = manager,
        filter = ValueType.new(sdk.find_type_definition("app.MOTION_SEQUENCE_FILTER_ID")),
        queue = {},
        head = 1,
        tail = 0,
        timer = 0,
    }

    local slot, reason = callbacks.attach(manager, {
        setup = listen(state, function(_, pointer) setup(state, sdk.to_managed_object(pointer)) end),
        begin = listen(state, detach),
        after = listen(state, keys),
    })

    if not slot then
        return nil, reason
    end

    state.slot = slot
    active = state
    return true
end

function tracks.unbind(behavior)
    if not active or active.behavior ~= behavior then
        return false
    end

    callbacks.detach(active.slot)
    checked(active, terrain.unbind)
    active = nil
    return true
end

function tracks.update(behavior)
    if not active or active.behavior ~= behavior then
        return nil, "Teostra motion owner mismatch"
    end

    if active.error then
        return nil, active.error
    end

    return true
end

function tracks.dust(behavior, object)
    if object and active and not active.error and active.behavior == behavior then
        active.tail = active.tail + 1
        active.queue[active.tail] = object
        return true
    end

    return false
end

function tracks.begin(behavior)
    local ok, reason = tracks.update(behavior)
    if not ok then
        return nil, reason
    end

    checked(active, filters)

    if not active.error then
        checked(active, ignite)
    end

    return tracks.update(behavior)
end

function tracks.roar(behavior)
    local ok, reason = tracks.update(behavior)
    if not ok then
        return nil, reason
    end

    checked(active, add, 1, 2)
    return tracks.update(behavior)
end

return tracks
