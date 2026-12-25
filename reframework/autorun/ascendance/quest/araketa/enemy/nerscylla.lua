local core = require("ascendance.core")
local areas = require("ascendance.quest.araketa.enemy.areas")
local creation = require("ascendance.enemy.creation")
local spider = {}
local owners, live, flags = {}, {}, {}
local installed

local methods = {
    setup = { "app.mcEnemyAttackAreaDetector", "setup(app.EnemyAccessor, app.user_data.AttackAreaParam)" },
    character = { "app.EnemyAccessor", "get_Character()" },
    holder = { "app.EnemyAccessor", "get_ContextHolder()" },
    detector = { "app.EnemyCharacter", "get_AttackAreaDetctor()" },
}

local api = core.api(methods)

-- EM0070 AttackAreaParam.OptionBit matched by GUID to base game action IDs.
for mask, ids in pairs({
    [0] = { 39, 61, 62, 63, 64, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 83, 87, 88, 91, 93, 95, 97, 103, 156, 159 },
    [2] = { 57, 58, 59, 60, 65, 66, 79, 82, 84, 85, 86, 100, 101, 104, 105, 106, 107 },
    [6] = { 80, 81, 99 },
}) do

    for _, id in ipairs(ids) do
        flags[id] = mask
    end
end

local function detach(row)
    if row.character then
        areas.unbind(row)
        live[row.character:get_address()] = nil
        row.character = nil
    end
end

local function destroy(args)
    local row = live[sdk.to_int64(args[2])]
    if row then
        detach(row)
    end
end

local function start(args)
    local accessor = sdk.to_managed_object(args[3])
    local holder = accessor and accessor:call(api.holder)
    local row = holder and owners[holder:get_address()]
    if row then
        local state = thread.get_hook_storage()
        state.row, state.accessor, state.detector = row, accessor, sdk.to_managed_object(args[2])
    end
end

local function before(args)
    if next(owners) then
        core.guard("Nerscylla attack setup", start, args)
    end
end

-- EnemyCharacter.doStartBegin passes the character's package at 0x943cc2a.
local function attach(row, accessor, detector)
    local character = assert(accessor:call(api.character))
    assert(core.same(character:call(api.detector), detector) and core.same(character:get_field("_Context"), row.holder)
        and core.same(detector:get_field("_AttackAreaData"), row.param), "Nerscylla prediction owner changed")
    detach(row)
    local key = character:get_address()
    assert(not live[key], "Nerscylla already bound")
    row.character, live[key] = character, row
    assert(areas.bind(row))
end

local function after(value)
    local state = thread.get_hook_storage()
    local row = state.row
    if row and owners[row.key] == row then
        local ok, reason = pcall(attach, row, state.accessor, state.detector)
        if not ok then
            detach(row)
            core.guard("Nerscylla attack setup", row.failArea, row, reason)
        end
    end

    return value
end

function spider.prepare()
    if installed then
        return true
    end

    for name in pairs(methods) do
        assert(api[name], "missing attack area binding " .. name)
    end

    local setup = sdk.find_type_definition(methods.setup[1])
    assert(setup:get_field("_AttackAreaData") and sdk.find_type_definition("app.EnemyCharacter"):get_field("_Context"))
    assert(areas.prepare())
    sdk.hook(setup:get_method(api.setup), before, after)
    creation.beforeDestroy(destroy)
    installed = true
    return true
end

function spider.bind(holder, param, active, fail)
    local key = holder:get_address()
    if not installed or owners[key] or not param then
        return nil, "Nerscylla attack predictions unavailable"
    end

    local row = { holder = holder, param = param, key = key, areaFlags = flags, failArea = fail }
    row.owns = function(actor)
        return owners[key] == row and core.same(row.character, actor) and core.same(actor:get_field("_Context"), holder)
    end

    row.areaActive = function() return active(holder) end
    owners[key] = row
    return row
end

function spider.unbind(row)
    if owners[row.key] ~= row then
        return false
    end

    detach(row)
    owners[row.key] = nil
    return true
end

return spider
