local core = require("ascendance.core")
local effect = {}

local api = core.api {
    run = { "app.NpcStreakEffects.cSetHunterActionBase", "doEffect()" },
}

local handlers, owners = {}, {}

local function dispatch(args)
    for _, handler in ipairs(handlers) do
        if next(handler.states) then
            local action = sdk.to_managed_object(args[2])
            local name = action and action:get_type_definition():get_full_name()
            local target = owners[name]
            if target and next(target.states) then
                thread.get_hook_storage().supportPost = target.after
                return target.before(args)
            end

            return
        end
    end
end

local function finish(value)
    local post = thread.get_hook_storage().supportPost
    return post and core.guard("Support Hunter action", post, value) or value
end

function effect.register(classes, states, before, after)
    for name in pairs(classes) do
        assert(not owners[name], name)
    end

    if #handlers == 0 then
        local owner = assert(sdk.find_type_definition("app.NpcStreakEffects.cSetHunterActionBase"))
        local method = assert(owner:get_method(assert(api.run)))
        sdk.hook(method, function(args) return core.guard("Support Hunter action", dispatch, args) end, finish)
    end

    local handler = { states = states, before = before, after = after }
    handlers[#handlers + 1] = handler

    for name in pairs(classes) do
        owners[name] = handler
    end

    return true
end

return effect
