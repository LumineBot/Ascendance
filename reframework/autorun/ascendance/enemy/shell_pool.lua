local refs = require("ascendance.enemy.refs")
local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local pool = {}
local prepared, owners = {}, {}
local installed

local api = core.api {
    object = { "via.Component", "get_GameObject()" },
}

local hooks = {
    setup = { "ace.ShellPoolManagerBase", "setupShellPool(via.GameObject, ace.user_data.ShellList)" },
    activate = { "ace.ShellPoolManagerBase",
        "activateShellfromPool(via.GameObject, via.Prefab, System.UInt32, System.Int32, System.Int32, System.Boolean, System.Boolean, System.Boolean, ace.ShellBase)" },
    lookup = { "ace.ShellPoolManagerBase", "tryGetNameHashList(via.GameObject, System.UInt32, ace.ShellPoolManagerBase.cInfo)" },
    replenish = { "ace.ShellPoolManagerBase", "addToShellPoolReplenishList(ace.ShellPoolManagerBase.cCreateShellInfo)" },
    destroy = { "ace.ShellPoolManagerBase", "destroyShellsFromPool(via.GameObject, System.UInt32)" },
}

local function items(list, count)
    if not list or not list:get_type_definition():is_a("ace.user_data.ShellList") then
        return
    end

    local rows = list:get_field("_DataList")
    if rows and rows:get_field("_size") == count then
        return rows:get_field("_items")
    end
end

local function packageAt(rows, i)
    local row = rows and arrays.entry(rows, i)
    if row and row:get_type_definition():is_a("ace.user_data.ShellList.cData") then
        return row:get_field("_ShellPackage")
    end
end

local function hash(data)
    if data and data:get_type_definition():is_a("ace.cShellPackage") then
        return data:get_field("_ShellNameHash") & 0xffffffff
    end
end

local function matches(list, names)
    local rows = items(list, #names)
    if not rows then
        return false
    end

    for i, name in ipairs(names) do
        if hash(packageAt(rows, i - 1)) ~= name then
            return false
        end
    end

    return true
end

-- cShellCreateController.setup keeps the original list at 0x8907237 and passes it to the pool at 0x890725e.
local function setup(args)
    local t = owners[sdk.to_int64(args[3])]
    if not t or not matches(sdk.to_managed_object(args[4]), t.spec.names) then
        return
    end

    local manager = sdk.to_int64(args[2])
    if not t.manager or t.manager == manager then
        args[4] = sdk.to_ptr(t.list:get_address())
        t.manager = manager
    end
end

local function owner(args, key)
    local t = owners[sdk.to_int64(args[3])]
    if t and t.manager == sdk.to_int64(args[2]) and t.names[sdk.to_int64(args[key]) & 0xffffffff] then
        return t
    end
end

-- The parent check at 0x8f24a4c still needs the attack name. Beta passes both keys at 0xa5fd84.
local function activate(args)
    local t = owner(args, 5)
    if t then
        args[6], args[7] = sdk.to_ptr(t.spec.min), sdk.to_ptr(t.spec.max)
    end
end

local function lookup(args)
    local t = owner(args, 4)
    if t then
        args[4] = sdk.to_ptr(t.spec.hash)
    end
end

-- replenishShellPool indexes the dictionary directly at 0x8f26722.
local function replenish(args)
    if not next(owners) then
        return
    end

    local request = sdk.to_managed_object(args[3])
    if not request or not request:get_type_definition():is_a("ace.ShellPoolManagerBase.cCreateShellInfo") then
        return
    end

    local object = request:get_field("ShellOwner")
    local t = object and owners[object:get_address()]
    if t and t.manager == sdk.to_int64(args[2]) and t.names[request:get_field("ShellNameHash") & 0xffffffff] then
        request:set_field("ShellNameHash", t.spec.hash)
    end
end

-- A single attack name cannot delete the entire prefab pool.
local function destroy(args)
    if owner(args, 4) then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

function pool.install()
    if installed then
        return true
    end

    local callbacks = { setup = setup, activate = activate, lookup = lookup, replenish = replenish, destroy = destroy }

    for key, pair in pairs(hooks) do
        assert(sdk.find_type_definition(pair[1]):get_method(pair[2]), "Missing shell pool callback " .. key)
    end

    for key, pair in pairs(hooks) do
        core.shared_pre(pair[1], pair[2], callbacks[key])
    end

    installed = true
    return true
end

local function prepare(b, spec)
    assert(b and not prepared[b] and spec.path and spec.hash and spec.min > 0 and spec.max >= spec.min and #spec.names > 0)
    local names = {}

    for _, name in ipairs(spec.names) do
        assert(name ~= spec.hash and not names[name], "Shell name conflict")
        names[name] = true
    end

    pool.install()
    local list = assert(sdk.create_userdata("ace.user_data.ShellList", spec.path), "Missing shell pool list")
    local data = packageAt(items(list, 1), 0)
    assert(hash(data) == spec.hash and data:get_field("_ShellPoolMin") == spec.min and data:get_field("_ShellPoolMax") == spec.max
        and data:get_field("_ShellPrefab"), "Unexpected shell pool data")
    prepared[b] = { list = refs.hold(list), names = names, spec = spec }
    return true
end

function pool.prepare(b, spec)
    local ok, result = pcall(prepare, b, spec)
    if not ok then
        return nil, result
    end

    return result
end

function pool.bind(b, character)
    local t = prepared[b]
    local object = character and character:call(api.object)
    local key = object and object:get_address()
    if not t or t.owner or not key or owners[key] then
        return nil, "Shell pool owner unavailable"
    end

    t.owner, owners[key] = key, t
    return true
end

function pool.ready(b)
    local t = prepared[b]
    if t and t.owner and owners[t.owner] == t and t.manager then
        return true
    end

    return nil, "Shell pool setup unavailable"
end

function pool.unbind(b)
    local t = prepared[b]
    if t and t.owner then
        if owners[t.owner] ~= t then
            return nil, "Shell pool owner changed"
        end

        owners[t.owner] = nil
        t.owner, t.manager = nil, nil
    end

    return true
end

function pool.cleanup(b)
    local t = prepared[b]
    if t then
        if t.owner then
            return nil, "Shell pool still active"
        end

        refs.drop(t.list)
        prepared[b] = nil
    end

    return true
end

return pool
