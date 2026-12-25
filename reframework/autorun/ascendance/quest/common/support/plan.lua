local core = require("ascendance.core")
local slinger = require("ascendance.quest.common.support.slinger")
local conditions = require("ascendance.quest.common.support.conditions")
local predict = require("ascendance.quest.common.support.predict")
local sign = require("ascendance.quest.common.support.sign")
local traps = require("ascendance.quest.common.support.traps")
local plan = {}

local api = core.api {
    start = { "app.NpcPartnerController", "startAITable(app.user_data.NpcAITableRootData)" },
    path = { "via.UserData", "get_Path()" },
    controller = { "app.NpcAccessor", "get_PartnerController()" },
}

local profiles = {
    {
        id = core.enum("app.NpcDef.ID", "NPC112_00_021"),
        data = require("ascendance.quest.common.support.data.wp06"),
        handlers = { require("ascendance.quest.common.support.lance"), (require("ascendance.quest.common.support.rush")) },
    },
    {
        id = core.enum("app.NpcDef.ID", "NPC102_00_007"),
        data = require("ascendance.quest.common.support.data.wp04"),
        handlers = {
            require("ascendance.quest.common.support.avoid").hammer,
            require("ascendance.quest.common.support.parry"),
            require("ascendance.quest.common.support.hammer"),
            (require("ascendance.quest.common.support.charge")),
        },
    },
    {
        id = core.enum("app.NpcDef.ID", "NPC101_00_030"),
        data = require("ascendance.quest.common.support.data.wp12"),
        handlers = {
            require("ascendance.quest.common.support.avoid").bowgun,
            require("ascendance.quest.common.support.switch"),
            require("ascendance.quest.common.support.bowgun"),
            (require("ascendance.quest.common.support.weak")),
        },
    },
}

local enabled, states = false, {}
local files, fields, byId = {}, {}, {}

local function include(data)
    local folder = data.folder or ("ascendance/quest/support/plans/wp%02d/"):format(data.weapon)
    local names = {}

    for name in pairs(data.inputs) do
        names[#names + 1] = name
    end

    table.sort(names)

    for _, name in ipairs(names) do
        files[#files + 1] = { type = data.inputs[name], path = folder .. name .. ".user", name = name }
    end

    for key, rules in pairs(data.fields) do
        assert(data.inputs[key] and not fields[key], key)
        fields[key] = rules
    end
end

for _, profile in ipairs(profiles) do
    local data = profile.data
    include(data)
    assert(profile.id and not byId[profile.id] and data.inputs[data.root])
    byId[profile.id] = profile
end

include(require("ascendance.quest.common.support.data.sign"))

function plan.inputs(entries)
    for _, input in ipairs(files) do
        entries[#entries + 1] = { type = input.type, path = input.path }
    end
end

local function redirect(args)
    if not next(states) then
        return
    end

    local controller = sdk.to_managed_object(args[2])
    local access = controller:get_field("_Access")
    local actor = slinger.actor(access)
    local inputs = actor and states[actor.row]
    local profile = inputs and byId[actor.id]
    if not profile or not core.same(controller, access:call(api.controller)) then
        return
    end

    local current = sdk.to_managed_object(args[3])
    local path = current and current:call(api.path)
    if not path or path:lower():gsub("\\", "/") ~= profile.data.stock then
        return
    end

    local root = inputs[profile.data.root]
    thread.get_hook_storage().plan = actor.row
    actor.row.depth = actor.row.depth + 1
    args[3] = sdk.to_ptr(root:get_address())
end

local function finish(value)
    local row = thread.get_hook_storage().plan
    if row then
        row.depth = row.depth - 1
    end

    return value
end

function plan.install()
    if enabled then
        return true
    end

    assert(api.path and api.controller and api.start)
    local start = assert(sdk.find_type_definition("app.NpcPartnerController"):get_method(api.start))
    assert(conditions.install())
    assert(predict.install())
    assert(traps.install())
    assert(sign.install())

    for _, profile in ipairs(profiles) do
        for _, handler in ipairs(profile.handlers) do
            assert(handler.install())
        end
    end

    sdk.hook(start, function(args) core.guard("Support Hunter combat", redirect, args) end, finish)
    enabled = true
    return true
end

function plan.prepare(row, users, owner)
    assert(enabled and not states[row] and row.depth == 0)
    local inputs = {}
    local offset = #users - #files

    for i, file in ipairs(files) do
        local data = users[offset + i]
        assert(data and not inputs[file.name] and data:call(api.path):lower():gsub("\\", "/") == file.path, file.path)
        inputs[file.name] = data
    end

    assert(conditions.prepare(row, inputs, fields))
    assert(predict.prepare(row, inputs.wp06_step_pqsscoringdata, owner))
    assert(traps.prepare(row, inputs))
    assert(sign.prepare(row, inputs))

    for _, profile in ipairs(profiles) do
        assert(row.profiles[profile.id].weapon == profile.data.weapon)

        for _, handler in ipairs(profile.handlers) do
            assert(handler.prepare(row, inputs))
        end
    end

    states[row] = inputs
    return true
end

function plan.retire(row)
    return sign.retire(row)
end

function plan.cleanup(row)
    if row.depth ~= 0 then
        return false
    end

    for _, profile in ipairs(profiles) do
        for _, handler in ipairs(profile.handlers) do
            assert(handler.cleanup(row))
        end
    end

    assert(sign.cleanup(row))
    assert(traps.cleanup(row))
    assert(predict.cleanup(row))
    assert(conditions.cleanup(row))
    states[row] = nil
    return true
end

return plan
