local refs = {}
local active = {}

local function key(object)
    return object.get_address and object:get_address() or object
end

function refs.hold(object)
    local id = key(object)
    local entry = active[id]
    if entry then
        entry.count = entry.count + 1
        return entry.object
    end

    -- REFramework counts only the first manual add_ref for a cached pointer.
    local ref = assert(object:add_ref())
    active[id] = { object = ref, count = 1 }
    return ref
end

function refs.drop(object)
    local id = key(object)
    local entry = assert(active[id], "Unexpected release")
    if entry.count == 1 then
        entry.object:release()
        active[id] = nil
    else
        entry.count = entry.count - 1
    end
end

return refs
