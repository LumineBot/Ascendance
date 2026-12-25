local refs = require("ascendance.enemy.refs")
local assets = {}

local methods = {
    loaded = { "via.UserData", "op_Inequality(via.UserData, via.UserData)" },
    path = { "via.UserData", "get_Path()" },
}

local user = sdk.find_type_definition(methods.loaded[1])
local loaded = user and user:get_method(methods.loaded[2])
local path = user and user:get_method(methods.path[2])

local function close(h)
    for i = #h, 1, -1 do
        refs.drop(h[i])
        h[i] = nil
    end

    h.closed = true
    return true
end

function assets.cleanup(h)
    local ok, result = pcall(close, h)
    if not ok then
        return nil, result
    end

    return result
end

local function open(h, plan)
    assert(loaded and path and #plan > 0, "Quest USER bindings unavailable")
    local seen = {}

    for i, entry in ipairs(plan) do
        local key = entry.path:lower():gsub("\\", "/")
        assert(key:match("%.user$") and not seen[key], key)
        seen[key] = true
        local data = assert(sdk.create_userdata(entry.type, entry.path), key)
        h[i] = refs.hold(data)
        assert(data:get_type_definition():get_full_name() == entry.type, key)
        local actual = data:call(methods.path[2])
        assert(actual and actual:lower():gsub("\\", "/") == key, key)
    end
end

function assets.prepare(plan)
    local h = { cursor = 1 }
    local ok, reason = pcall(open, h, plan)
    if not ok then
        if not assets.cleanup(h) then
            return nil, reason, h
        end

        return nil, reason
    end

    return h
end

local function check(h)
    assert(not h.closed, "Quest resources closed")

    while h.cursor <= #h do
        -- Base game 0xcaf4c80 tests the USER and its dependencies against nil.
        local ready = loaded:call(nil, h[h.cursor], nil)
        assert(type(ready) == "boolean", "Invalid quest USER state")

        if not ready then
            return false
        end

        h.cursor = h.cursor + 1
    end

    return true
end

function assets.ready(h)
    local ok, ready = pcall(check, h)
    if not ok then
        return nil, ready
    end

    if not ready then
        return false, "Waiting for quest resources", true
    end

    return true
end

return assets
