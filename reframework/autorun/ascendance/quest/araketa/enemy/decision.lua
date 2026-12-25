local decision = {}

function decision.new(tables, lottery)
    return {
        tables = tables,
        lottery = lottery,
        random = lottery.new(),
        history = {},
        root = {},
        stack = {},
    }
end

function decision.start(work, owner)
    assert(#work.root == 0 and work.tables[owner], "Araketa table unavailable")
    work.root[1] = { 0, 0, owner }
end

function decision.abort(work)
    work.root = {}
end

function decision.request_processed(work)
    work.random.waiting_request_action_random_operator = false
end

local function check(data, input, owner, slot)
    local value

    if slot < 0 then
        value = input.command(-slot, slot, nil, owner)
    else
        local command = data.commands[slot]
        local order, arg = command[1], command[2]
        if order == 12 and arg._EditCategory == 2 then
            return assert(input.quest_rank) == arg.QuestRank._EditArg
        end

        value = input.command(order, slot, arg, owner)
    end

    assert(type(value) == "boolean", "missing Araketa decision")
    return value
end

local function choose(node, value)
    for i = #node, 3, -1 do
        local bucket = node[i]
        if value >= bucket[1] then
            return bucket[2]
        end
    end

    error("invalid Araketa random interval")
end

local function previous(work, owner, node)
    local history = work.history[owner]
    local last = history and history[node[2]]
    if last == nil then
        return node[3]
    end

    for i = 4, #node do
        if node[i][1] == last then
            return node[i][2]
        end
    end

    error("invalid Araketa action history")
end

local function execute(work, input, frame)
    local entry, phase, owner = frame[1], frame[2], frame[3]
    local data = work.tables[owner]
    local index = assert(data.program[entry][phase], "invalid Araketa phase")

    while true do
        local node = data.nodes[index]
        local op, slot = node[1], node[2]

        if op == "check" then
            index = check(data, input, owner, slot) and node[4] or node[3]
        elseif op == "switch" then
            local value = input.command(7, slot, nil, owner)
            assert(math.type(value) == "integer")
            -- Damage dispatch at 0xdd51c2 selects a timer for actions 201 through 203.
            local offset = value - node[3]
            index = offset >= 0 and offset < 3 and node[5 + offset] or node[4]
        elseif op == "effect" then
            input.command(data.commands[slot][1], slot, nil, owner)
            index = node[3]
        elseif op == "cancel" then
            assert(input.cancel(slot == 1))
            index = node[3]
        elseif op == "history" then
            index = previous(work, owner, node)
        elseif op == "record" then
            local history = work.history[owner] or {}
            work.history[owner] = history
            history[slot] = node[3]
            index = node[5]
        elseif op == "random" then
            local value = input.next_uint()
            assert(math.type(value) == "integer")
            index = choose(node, (value & 0xffffffff) % slot)
        elseif op == "enter" then
            work.lottery.enter(work.random, slot)
            index = node[3]
        elseif op == "lottery" then
            local choice = work.lottery.pick(work.random, slot, input.next_uint)
            assert(choice.parent == entry)
            input.waiting(true)
            frame[2] = choice.state
            return
        elseif op == "child" then
            frame[2] = node[3]
            work.root[#work.root + 1] = { slot[2], 0, slot[1] }
            return
        elseif op == "select" then
            frame[2] = node[3]
            local order = data.commands[slot][1]
            if order == 6 then
                return nil, -1, slot, owner, order
            end

            local id, branch = work.lottery.action(owner, slot)
            return id, branch, slot, owner, order
        else
            assert(op == "return")

            if node[4] then
                decision.request_processed(work)
                input.waiting(false)
            end

            if node[3] == 1 then
                decision.abort(work)
            else
                work.root[#work.root] = nil
            end

            return
        end
    end
end

function decision.step(work, input)
    while #work.root > 0 do
        local id, branch, slot, owner, order = execute(work, input, work.root[#work.root])
        if slot ~= nil then
            return id, branch, slot, owner, order
        end
    end

    return nil
end

return decision
