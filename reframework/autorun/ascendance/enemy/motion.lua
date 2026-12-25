local core = require("ascendance.core")
local probe = require("ascendance.enemy.probe")
local refs = require("ascendance.enemy.refs")
local motion = {}
local pool = {}

local methods = {
    init = { "app.EmMotionTrackController.cRequestFriendCall", ".ctor()" },
    node = { "app.mcMotionTrackManager", "getOriginalMotionNode(System.Int32)" },
    add = { "System.Collections.Generic.List`1<app.cMotionTrackControllerBase>", "Add(app.cMotionTrackControllerBase)" },
    insert = { "System.Collections.Generic.List`1<app.cMotionTrackControllerBase>",
        "Insert(System.Int32, app.cMotionTrackControllerBase)" },
    remove = { "System.Collections.Generic.List`1<app.cMotionTrackControllerBase>", "Remove(app.cMotionTrackControllerBase)" },
}

local virtuals = {
    gate = {
        setup = { "app.cMotionTrackControllerBase", "onMotionTransitionSetuped(via.motion.MotionNodeCtrl)" },
    },
    tail = {
        begin = { "app.cMotionTrackControllerBase", "onMotionTransitionBegin(via.motion.MotionNodeCtrl)" },
        frame = { "app.cMotionTrackControllerBase", "updateAfterMotionEnd(System.Single)" },
        hold = { "app.cMotionTrackControllerBase", "updateMotionSequence(via.motion.MotionNodeCtrl, System.Single, System.Boolean)" },
    },
}

local api = core.api(methods)
local PREDICT = core.enum("app.cMotionTrackControllerBase.END_MODE", "PREDICT")
local CONTINUE = core.enum("app.cMotionTrackControllerBase.END_MODE", "CONTINUE")
local HOLD = core.enum("app.cMotionTrackControllerBase.END_MODE", "STOP_KEEP_LAST_FRAME")
local MODE = "<DefaultEndMode>k__BackingField"
local ENDED = "<IsMotionEndOrPredictEnd>k__BackingField"
local handlers = {}

-- 0x6e23f5f skips an ended controller, so the gate only runs in the first Setuped after a Begin.
local function arm(slot, on)
    slot.gate:set_field(ENDED, not on)
end

function handlers.setup(slot, args)
    arm(slot, false)
    slot.sink.setup(args[3])

    if slot.sink.before then
        -- Stay behind the controllers this transition added (0x6e23ce9).
        slot.list:call(api.remove, slot.tail)
        slot.list:call(api.add, slot.tail)
    end
end

function handlers.begin(slot)
    arm(slot, true)

    if slot.sink.begin then
        slot.sink.begin()
    end
end

-- updateMotionSequence 0x6e21924, before updateKeyFrames.
function handlers.frame(slot)
    local node = slot.manager:call(api.node, 0)
    if not node then
        arm(slot, true)
    end

    if slot.sink.before then
        slot.sink.before()
    elseif node then
        slot.tail:set_field("<IsMotionChanged>k__BackingField", false)
        slot.tail:set_field(MODE, HOLD)
    else
        slot.sink.after()
    end
end

-- updateMotionEnd 0x6e22ab9, after updateKeyFrames. It needs a node.
function handlers.hold(slot)
    slot.tail:set_field(MODE, CONTINUE)
    slot.sink.after()
end

function motion.prime(count)
    assert(probe.available() and PREDICT and CONTINUE and HOLD, "Enemy motion controllers unavailable")

    for key in pairs(methods) do
        assert(api[key], "Missing enemy motion binding " .. key)
    end

    for _ = 1, count do
        local slot = { ready = {} }

        for name, rows in pairs(virtuals) do
            local host = assert(sdk.create_instance("app.EmMotionTrackController.cRequestFriendCall", true)):add_ref()
            local original = probe.capture(host)

            for key, pair in pairs(rows) do
                local method = assert(sdk.find_type_definition(pair[1]):get_method(pair[2]))
                sdk.hook_vtable(host, method, function(args)
                    if slot.sink then
                        handlers[key](slot, args)
                    end
                end, function(value) return value end)
            end

            slot[name] = host
            slot.ready[name] = probe.attach(host, original, rows)
        end

        pool[#pool + 1] = slot
    end
end

local function ready(slot)
    return slot.ready.gate() and slot.ready.tail()
end

function motion.ready()
    for _, slot in ipairs(pool) do
        if not ready(slot) then
            return false
        end
    end

    return #pool > 0
end

function motion.detach(slot)
    slot.sink = nil
    slot.list:call(api.remove, slot.gate)
    slot.list:call(api.remove, slot.tail)
    refs.drop(slot.list)
    slot.list, slot.manager = nil, nil
end

-- _IsActive stays clear: doMotionTransitionBegin 0x39b5e would remove the gate.
local function insert(slot, manager, sink)
    slot.list = refs.hold(assert(manager:get_field("_ActiveControllers"), "Enemy motion controllers unavailable"))
    slot.manager = manager
    slot.gate:call(api.init)
    slot.tail:call(api.init)
    slot.gate:set_field(MODE, PREDICT)
    slot.tail:set_field(MODE, CONTINUE)
    slot.tail:set_field(ENDED, true)
    arm(slot, true)
    slot.list:call(api.insert, 0, slot.gate)

    if sink.before then
        slot.list:call(api.add, slot.tail)
    else
        slot.list:call(api.insert, 1, slot.tail)
    end

    slot.sink = sink
end

-- setup(node pointer) and begin() follow layer 0. before() or after() runs around each updateKeyFrames.
function motion.attach(manager, sink)
    for _, slot in ipairs(pool) do
        if not slot.list and ready(slot) then
            local ok, reason = pcall(insert, slot, manager, sink)
            if ok then
                return slot
            end

            if slot.list then
                motion.detach(slot)
            end

            return nil, reason
        end
    end

    return nil, "No free enemy motion controllers"
end

return motion
