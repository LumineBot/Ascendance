local shared = require("ascendance.enemy.refs")
local refs = {}

-- REFramework caches wrappers by address, so an array can come with the one of a freed object, without the array
-- methods. release() makes it forget that wrapper and to_managed_object builds a new one.
function refs.fresh(array)
    if not array or array.get_size then
        return array
    end

    local address = array:get_address()
    array:release()
    return sdk.to_managed_object(address)
end

function refs.array(element, count)
    return refs.fresh(assert(sdk.create_managed_array(element, count)))
end

-- An array from a field or a method can have a stale wrapper too, and asking again returns the same one.
function refs.length(array)
    return array.get_size and array:get_size() or array:read_dword(0x1c)
end

function refs.entry(array, i)
    if array.get_element then
        return array:get_element(i)
    end

    return array:call("Get", i)
end

-- REFramework counts all script holds on an object as one, so every module has to share this list.
function refs.hold(state, object)
    local value = shared.hold(object)
    state.refs[#state.refs + 1] = value
    return value
end

function refs.release(state)
    for i = #state.refs, 1, -1 do
        local value = state.refs[i]
        state.refs[i] = nil
        shared.drop(value)
    end
end

return refs
