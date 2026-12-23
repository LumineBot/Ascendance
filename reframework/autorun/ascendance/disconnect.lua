local core = require("ascendance.core")
local disconnect = {}

local bindings = {
    context = { "app.NetworkManager", "get_ContextManager()" },
    notify = { "app.NetworkManager", "get_NotifyService()" },
    connected = { "app.net_context_manager.cContextManager", "IsLoginServer()" },
    move = { "app.net_context_manager.cContextManager", "move()" },
    shutdown = { "app.net_context_manager.cContextManager", "requestShutdownContext(System.Action)" },
}

local api = core.api(bindings)
local inactive = core.enum("app.net_context_manager.cContextManager.CONTEXT_STATE", "INACTIVE")
local requested = core.enum("app.Net_NotifyService.RETRY_CONNECT_STATUS", "CONNECT_REQUEST")
local connecting = core.enum("app.Net_NotifyService.RETRY_CONNECT_STATUS", "CONNECTING")
local installed, pending

local function consume()
    if not pending then
        return
    end

    pending = false
    local net = sdk.get_managed_singleton("app.NetworkManager")
    local context = net:call(api.context)
    if context:call(api.connected) ~= true then
        return
    end

    -- A reconnect opens its socket without checking the context (0x975b460), so let it finish first.
    local retry = net:call(api.notify):get_field("_retryConnectStatus")
    if retry == requested or retry == connecting then
        pending = true
        return
    end

    -- Net_NotifyService.onLeave makes this call when the connection drops (0x97569c0).
    context:call(api.shutdown, nil)
end

function disconnect.install()
    for key in pairs(bindings) do
        assert(api[key], "Missing disconnect method " .. key)
    end

    assert(inactive and requested and connecting, "Missing connection state")
    core.shared_pre(bindings.move[1], api.move, consume)
    installed = true
end

function disconnect.draw()
    if not core.cfg.enabled then
        pending = false
        return true
    end

    if not installed then
        return false
    end

    local net = sdk.get_managed_singleton("app.NetworkManager")
    local context = net and net:call(api.context)
    if not context or context:call(api.connected) ~= true then
        local offline = context and context:get_field("_ContextState") == inactive
        imgui.text(offline and "Offline Mode" or "Connecting")
    elseif pending then
        imgui.text("Going offline")
    elseif imgui.button("Go offline") then
        pending = true
    end

    return true
end

return disconnect
