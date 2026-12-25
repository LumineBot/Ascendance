local core = require("ascendance.core")
local catalog = require("ascendance.enemy.catalog")
local danger = {}
local owners, installed = {}, nil
local count = core.enum("app.EnemyDef", "MaxID")
local roles = core.enum("app.EnemyDef.ROLE_ID", "MAX")
local TYPE = "app.user_data.EmParamDanger"

local API = core.api {
    init = { "app.user_data.EmParamDanger", ".ctor()" },
    rank = { "System.Array", "get_Rank()" },
    length = { "System.Array", "get_Length()" },
    dimension = { "System.Array", "GetLength(System.Int32)" },
    get = { "app.user_data.EmParamDanger", "tryGetDangerValueRuntimeData(app.EnemyDef.ID, app.EnemyDef.ROLE_ID, "
        .. "app.user_data.EmParamDanger.DANGER_VALUE_RUNTIME_DATA)" },
}

-- Base 0x87f9745 indexes a 150 × 6 matrix without bounds checks. Use row zero of a detached matrix.
local function before(args)
    local owner = owners[sdk.to_int64(args[3]) & 0xffffffff]
    if owner then
        local storage = thread.get_hook_storage()

        if sdk.to_int64(args[2]) ~= owner.address or sdk.to_int64(args[4]) & 0xffffffff >= roles then
            storage.missing = true
            return sdk.PreHookResult.SKIP_ORIGINAL
        end

        owner.pending = owner.pending + 1
        storage.danger = owner
        args[2] = owner.pointer
        args[3] = sdk.to_ptr(0)
    end
end

local function after(value)
    local storage = thread.get_hook_storage()
    if storage.missing then
        return sdk.to_ptr(0)
    end

    local owner = storage.danger
    if owner then
        owner.pending = owner.pending - 1
    end

    return value
end

local function source(ticket)
    local manager = ticket.manager
    local settings = manager and manager:get_type_definition():is_a("app.EnemyManager") and manager:get_field("_Setting")
    if settings and settings:get_type_definition():is_a("app.user_data.EnemyManagerSetting") then
        return settings:get_field("_Danger")
    end
end

local function checked_matrix(data)
    local rows = data and data:get_field("_RuntimeDataArray")
    local total = count * roles
    assert(rows and rows:call(API.rank) == 2 and rows:call(API.length) == total
        and rows:call(API.dimension, 0) == count and rows:call(API.dimension, 1) == roles
        and rows:read_dword(0x20 + total * 28) == count and rows:read_dword(0x24 + total * 28) == roles,
        "incompatible danger matrix")
    return rows
end

function danger.install()
    if not installed then
        sdk.hook(sdk.find_type_definition(TYPE):get_method(API.get), before, after)
        installed = true
    end

    return true
end

local function prepare(owner, spec)
    local ticket = owner.ticket
    assert(ticket and catalog.owns(ticket) and not owners[ticket.id], "enemy danger owner unavailable")

    assert(API.init and API.get and API.rank and API.length and API.dimension and count and roles and ticket.id > count
        and thread.get_hook_storage,
        "enemy danger binding unavailable")
    local kind = assert(sdk.find_type_definition("app.user_data.EmParamDanger.DANGER_VALUE_RUNTIME_DATA"))
    assert(kind:get_valuetype_size() == 28, "incompatible enemy danger entry")
    local original = source(ticket)
    owner.matrix = checked_matrix(original):get_address()
    owner.address = original:get_address()
    owner.private = assert(sdk.create_instance(TYPE)):add_ref()
    if not owner.private:get_field("_RuntimeDataArray") then
        owner.private:call(API.init)
    end

    local rows = checked_matrix(owner.private)
    assert(rows:get_address() ~= owner.matrix, "enemy danger matrix shared")
    local row = ValueType.new(kind)

    local values = {
        Value = assert(spec.value),
        AddValue = assert(spec.add),
        MaxValue = assert(spec.max),
        Radius = assert(spec.radius),
        Top = assert(spec.top),
        Bottom = assert(spec.bottom),
        IsValid = true,
    }

    for name, value in pairs(values) do
        row:set_field("<" .. name .. ">k__BackingField", value)
    end

    -- get_element takes a single index. Copy only the detached matrix's first 28-byte entry.
    for offset = 0, 24, 4 do
        rows:write_dword(0x20 + offset, row:read_dword(offset))
    end

    for role = 0, roles - 1 do
        local check = ValueType.new(kind)
        local address = check:address()
        local dest = type(address) == "number" and sdk.to_ptr(address) or address
        assert(owner.private:call(API.get, 0, role, dest), "missing enemy danger role")

        for name, value in pairs(values) do
            assert(check:get_field("<" .. name .. ">k__BackingField") == value, "wrong danger " .. name)
        end
    end

    owner.pointer = sdk.to_ptr(owner.private:get_address())

    danger.install()
    owners[ticket.id] = owner
end

function danger.prepare(ticket, spec)
    local owner = { ticket = ticket, pending = 0 }
    local ok, reason = pcall(prepare, owner, spec)
    if not ok then
        if owner.private then
            owner.private:release()
        end

        return nil, reason
    end

    return true
end

function danger.owns(ticket)
    local owner = ticket and owners[ticket.id]
    if not owner or owner.ticket ~= ticket or not catalog.owns(ticket) then
        return false
    end

    local original = source(ticket)
    local matrix = original and original:get_field("_RuntimeDataArray")
    return matrix ~= nil and original:get_address() == owner.address and matrix:get_address() == owner.matrix
end

function danger.cleanup(ticket)
    local owner = ticket and owners[ticket.id]
    if not owner or owner.ticket ~= ticket or owner.pending ~= 0 then
        return false
    end

    owners[ticket.id] = nil
    owner.private:release()
    return true
end

return danger
