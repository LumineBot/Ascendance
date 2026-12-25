local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local terrain = {}

local methods = {
    layerIndex = { "app.cMotionTrackControllerBase", "get_LayerIndex()" },
    manager = { "app.EnemyCharacter", "get_MotionTrackManager()" },
    node = { "app.mcMotionTrackManager", "getOriginalMotionNode(System.Int32)" },
    bank = { "via.motion.MotionNodeCtrl", "get_MotionBankID()" },
    id = { "via.motion.MotionNodeCtrl", "get_MotionID()" },
    spine = { "app.EnemyCharacter", "get_IkLegSpine()" },
    pitch = { "via.motion.IkLegSpine", "get_CenterRXAdjustRate()" },
    roll = { "via.motion.IkLegSpine", "get_CenterRZAdjustRate()" },
    limit = { "via.motion.IkLegSpine", "get_FootRollLimit()" },
    setLimit = { "via.motion.IkLegSpine", "set_FootRollLimit(System.Single)" },
    warp = { "ace.cEaseRate", "warp(System.Single)" },
    motion = { "app.CharacterBase", "get_MotionComponent()" },
    layer = { "via.motion.Motion", "getLayer(System.UInt32)" },
    liveBank = { "via.motion.TreeLayer", "get_MotionBankID()" },
    liveId = { "via.motion.TreeLayer", "get_MotionID()" },
    info = { "ace.MotionUtil", "getMotionInfo(via.motion.Motion, System.UInt32, System.UInt32)" },
    mirror = { "ace.MotionUtil", "isMirrorMotion(via.motion.MotionInfo)" },
}

local api = core.api(methods)

local callbacks = {
    enter = { "app.EmMotionTrackController.cIkLegSpineChangeAdjustSlope", "doRangeEnter(System.Int32)" },
    exit = { "app.EmMotionTrackController.cIkLegSpineChangeAdjustSlope", "doRangeExit(System.Int32)" },
    update = { "app.EmMotionTrackController.cIkLegSpineChangeAdjustSlope", "doUpdate()" },
    position = { "app.EmMotionTrackController.cPosAdjustTargetDynamic", "calcSpeedParameter(System.Int32)" },
}

local updateBegin = core.enum("app.EmMotionTrackController.cIkLegSpineChangeAdjustSlope.EXIT_STATE", "UPDATE_BEGIN")
local enable = core.enum("app.motion_track.EmMotionTrack.IkLegSpineChangeAdjustSlope.STATE", "ENABLE")
local disable = core.enum("app.motion_track.EmMotionTrack.IkLegSpineChangeAdjustSlope.STATE", "DISABLE")
local info, mirror
local heat = { [205] = true, [206] = true, [207] = true, [208] = true, [210] = true, [211] = true, [212] = true, [214] = true, [215] = true }

local function original(state)
    local manager = state.character:call(api.manager)
    local reserved = manager and manager:get_field("_ReservedNodes")
    if reserved and arrays.length(reserved) > 0 and arrays.entry(reserved, 0) then
        return manager:call(api.node, 0)
    end
end

-- 0xe6ea2f and 0xe6ea73 interpolate from the live spine angles.
local function seed(controller, spine, frame)
    local pitch = spine:call(api.pitch)
    local roll = spine:call(api.roll)

    if controller:get_field("_ExitState") == updateBegin then
        controller:get_field("_PitchRate"):call(api.warp, pitch)
        controller:get_field("_RollRate"):call(api.warp, roll)
        return
    end

    if controller:get_field("_IsActivePitchRate") then
        frame.pitch = controller:get_field("_OriginalPitchRate")
        controller:set_field("_OriginalPitchRate", pitch)
    end

    if controller:get_field("_IsActiveRollRate") then
        frame.roll = controller:get_field("_OriginalRollRate")
        controller:set_field("_OriginalRollRate", roll)
    end
end

local function enter(state, controller, index, frame)
    state.slope = nil
    local node = original(state)
    if not node or node:call(api.bank) ~= 8 then
        return
    end

    local id = node:call(api.id)
    local fixed = id >= 180 and id <= 189 or heat[id]
    local current = id == 399 or id >= 401 and id <= 406
    if not fixed and not current then
        return
    end

    local track = arrays.entry(controller:get_field("_Tracks"), index)
    local expected = fixed and disable or enable

    if not track or not track:get_type_definition():is_a("app.motion_track.EmMotionTrack.IkLegSpineChangeAdjustSlope") then
        return
    end

    if track:get_field("_PitchState") ~= expected or track:get_field("_RollState") ~= expected then
        return
    end

    local spine = assert(state.character:call(api.spine))

    if current then
        seed(controller, spine, frame)
        return
    end

    -- The Teostra prefab starts with FootRollLimit 1.0 (0xfcb878, 0xe6eb38).
    state.slope = { owner = controller:get_address(), spine = spine:get_address(), limit = spine:call(api.limit) }
    frame.limit = 1.0
    frame.spine = spine
    spine:call(api.setLimit, frame.limit)
end

local function position(state, controller, frame)
    local motion = state.character:call(api.motion)
    local layer = motion and motion:call(api.layer, 0)
    if not layer or layer:call(api.liveBank) ~= 0 then
        return
    end

    local id = layer:call(api.liveId)
    if id ~= 100 and id ~= 103 then
        return
    end

    local entry = info:call(nil, motion, 0, id)
    if not entry or not mirror:call(nil, entry) then
        return
    end

    -- 0xb00305 flips TargetOffset.x for the mirrored step.
    local settings = controller:get_field("_Track"):get_field("_AdvancedSettings")
    if not settings:get_type_definition():is_a("app.motion_track.EmMotionTrack.PosAdjustTargetDynamic.cAdvancedSettings") then
        return
    end

    local offset = settings:get_field("_TargetOffset")
    frame.settings, frame.offset = settings, Vector3f.new(offset.x, offset.y, offset.z)
    settings:set_field("_TargetOffset", Vector3f.new(-offset.x, offset.y, offset.z))
end

local function before(state, args, mode)
    local controller = sdk.to_managed_object(args[2])
    local actor = controller and controller:get_field("_Character")
    if not actor or actor:get_address() ~= state.character:get_address() or controller:call(api.layerIndex) ~= 0 then
        return
    end

    local frame = thread.get_hook_storage()
    frame.terrain, frame.controller = state, controller

    if mode == "enter" then
        enter(state, controller, sdk.to_int64(args[3]) & 0xffffffff, frame)
    elseif mode == "position" then
        position(state, controller, frame)
    else
        local spine = state.character:call(api.spine)
        if spine and spine:get_address() == state.slope.spine then
            frame.spine = spine
            frame.limit = mode == "exit" and state.slope.limit or spine:call(api.limit)

            if mode == "exit" then
                state.slope.exited = true
            end
        end
    end
end

local function after(state, frame)
    if frame.pitch then
        frame.controller:set_field("_OriginalPitchRate", frame.pitch)
    end

    if frame.roll then
        frame.controller:set_field("_OriginalRollRate", frame.roll)
    end

    if frame.spine and frame.spine:call(api.limit) ~= frame.limit then
        frame.spine:call(api.setLimit, frame.limit)
    end

    if frame.settings then
        frame.settings:set_field("_TargetOffset", frame.offset)
    end
end

function terrain.unbind(state)
    local slope = state.slope
    if slope and not slope.exited then
        local spine = state.character:call(api.spine)
        if spine and spine:get_address() == slope.spine and spine:call(api.limit) == 1.0 then
            spine:call(api.setLimit, slope.limit)
        end
    end

    state.slope = nil
end

function terrain.install(current, checked)
    for key in pairs(methods) do
        if not api[key] then
            return nil, "Teostra terrain API unavailable " .. key
        end
    end

    local targets = {}

    for mode, pair in pairs(callbacks) do
        local td = sdk.find_type_definition(pair[1])
        targets[mode] = td and td:get_method(pair[2])
        if not targets[mode] then
            return nil, "Teostra terrain callback unavailable " .. mode
        end
    end

    local util = sdk.find_type_definition("ace.MotionUtil")
    info = util:get_method(api.info)
    mirror = util:get_method(api.mirror)
    if not (info and mirror and updateBegin and enable and disable) then
        return nil, "Teostra terrain bindings unavailable"
    end

    for mode, method in pairs(targets) do
        sdk.hook(method, function(args)
            local state = current()
            if state and not state.error then
                if mode == "enter" or mode == "position" or state.slope and state.slope.owner == sdk.to_int64(args[2]) then
                    checked(state, before, args, mode)
                end
            end
        end, function(result)

            local frame = thread.get_hook_storage()
            if frame.terrain then
                checked(frame.terrain, after, frame)
            end

            return result
        end)
    end

    return true
end

return terrain
