local core = require("ascendance.core")
local sound = {}

local TRIGGER = 682541153
local VOLUME = 4051022996
local TIME = 2.0

local API = core.api {
    request = { "soundlib.SoundContainer", "createRequestInfo(soundlib.SoundTriggerInfo, via.GameObject, via.GameObject, "
        .. "System.UInt32, System.Boolean, System.Boolean, System.UInt32, via.simplewwise.CallbackType, "
        .. "System.Action`1<soundlib.SoundManager.RequestInfo>, System.Action`1<soundlib.SoundManager.RequestInfo>, "
        .. "System.Action`1<soundlib.SoundManager.RequestInfo>, System.Action`1<soundlib.SoundManager.RequestInfo>)" },
    id = { "soundlib.SoundTriggerInfo", "get_TriggerId()" },
    unload = { "soundlib.SoundContainer", "onUnload()" },
    delta = { "via.Component", "get_DeltaTime()" },
    emitter = { "soundlib.SoundManager", "get_SystemGameObjId()" },
    volume = { "via.simplewwise.SendRequest",
        "setRtpcValue(System.UInt64, System.UInt32, System.Single, System.Boolean, System.Single, System.Boolean)" },
}

local active
local emitter
local volume
local installed

local function set(value)
    volume:call(nil, emitter:call(nil), VOLUME, value, true, 0.0, false)
end

local function reset()
    if active.remaining then
        set(0.0)
        active.remaining = nil
    end
end

local function request(args)
    local row = sdk.to_managed_object(args[3])
    if row and row:call(API.id) == TRIGGER and active.allowed() then
        set(-4.0)
        active.remaining = TIME
    end
end

local function single(x)
    return (string.unpack("<f", string.pack("<f", x)))
end

-- Use the container clock as at 0x56c0f8f.
local function update()
    if not active.allowed() then
        reset()
        return
    end

    local dt = single(active.container:call(API.delta) * single(1 / 60))
    active.remaining = single(active.remaining - dt)
    if active.remaining <= 0 then
        reset()
    end
end

function sound.update(state)
    if state == active and state.remaining then
        core.guard("Teostra sound", update)
    end
end

local function watch(method, fn)
    core.shared_pre("soundlib.SoundContainer", method, function(args)
        if active and sdk.to_int64(args[2]) == active.address then
            core.guard("Teostra sound", fn, args)
        end
    end)
end

function sound.install()
    if not installed then
        assert(API.request and API.id and API.delta and API.emitter and API.volume and API.unload)
        emitter = sdk.find_type_definition("soundlib.SoundManager"):get_method(API.emitter)
        volume = sdk.find_type_definition("via.simplewwise.SendRequest"):get_method(API.volume)
        watch(API.request, request)
        watch(API.unload, reset)
        installed = true
    end

    return true
end

function sound.prepare(container, allowed)
    if not installed or active or not container or not allowed() then
        return nil, "Teostra sound unavailable"
    end

    active = {
        address = container:get_address(),
        container = container,
        allowed = allowed,
    }

    return active
end

function sound.cleanup(state)
    if not state or state ~= active then
        return false
    end

    reset()
    active = nil
    return true
end

return sound
