local order = {}

-- cGUIPartsPouchBox.updateDispItems, beta 0xb3bf26e.
function order.marker(first, last)
    if first then
        return last and "START_END" or "START"
    end

    return last and "END" or "HIDDEN"
end

-- The pre-move item at destination - 1 determines the new group (beta 0xb3c03ed).
function order.preview(entries, source, destination, limit)
    local result = {}

    for i, item in ipairs(entries) do
        result[i] = item
    end

    local item = table.remove(result, source)
    table.insert(result, destination, item)
    local prev = result[destination - 1]
    local stack = prev and prev.stack
    local join = stack and (stack == item.stack or prev.row < #stack)
    local overflow = join and stack ~= item.stack and #stack == limit and stack[limit]
    local groups = {}

    for i, value in ipairs(result) do
        if value == item then
            groups[i] = join and stack or item
        elseif value == overflow then
            groups[i] = value
        else
            groups[i] = value.stack
        end
    end

    local states = {}

    for i, group in ipairs(groups) do
        states[i] = order.marker(groups[i - 1] ~= group, groups[i + 1] ~= group)
    end

    return result, { previous = prev, join = join, overflow = overflow, states = states }
end

return order
