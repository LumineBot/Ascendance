local core = require("ascendance.core")
-- EM0093 has a native ID pair and no package in the base game.
local identity = { id = 183, fixed = 29221 }
local active, integer, native

local api = core.api {
    from = { "app.EnemyDef", "getIDFromFixed(app.EnemyDef.ID_Fixed, app.EnemyDef.ID)" },
    to = { "app.EnemyDef", "getFixedFromID(app.EnemyDef.ID, app.EnemyDef.ID_Fixed)" },
    settings = { "app.VariousDataManager", "get_Setting()" },
    enums = { "app.user_data.VariousDataManagerSetting", "get_EmEnum()" },
    maker = { "app.user_data.EnemyEnum", "get_EmID()" },
    value = { "ace.user_data.EnumMaker", "getEnumValue(System.Int32)" },
    fixed = { "ace.user_data.EnumMaker", "getFixedID(System.Int32)" },
}

local function maker()
    local settings = sdk.get_managed_singleton("app.VariousDataManager"):call(api.settings)
    return settings:call(api.enums):call(api.maker)
end

function identity.install()
    if native then
        return true
    end

    assert(api.from and api.to and api.settings and api.enums and api.maker and api.value and api.fixed, "Enemy ID bindings unavailable")
    local td = sdk.find_type_definition("app.EnemyDef")
    integer = assert(sdk.find_type_definition("System.Int32"))
    native = { from = assert(td:get_method(api.from)), to = assert(td:get_method(api.to)) }
    return true
end

local function translate(method, key)
    local output = ValueType.new(integer)
    local address = output:address()
    if method:call(nil, key, type(address) == "number" and sdk.to_ptr(address) or address) then
        return output:read_dword(0)
    end
end

function identity.prepared(id, fixed)
    return id == identity.id and fixed == identity.fixed and identity.install()
end

local function check(id, fixed)
    assert(not active and identity.prepared(id, fixed), "Araketa ID unavailable")

    assert(core.enum("app.EnemyDef.ID", "EM0093_00_0") == id
        and core.enum("app.EnemyDef.ID_Fixed", "EM0093_00_0") == fixed, "Araketa slot changed")
    local source = assert(maker(), "Missing enemy ID catalog")

    assert(translate(native.from, fixed) == id and translate(native.to, id) == fixed
        and source:call(api.value, fixed) == id and source:call(api.fixed, id) == fixed, "Araketa ID mapping changed")
    active = { id = id, fixed = fixed, source = source:get_address() }
    return active
end

function identity.prepare(id, fixed)
    local ok, ticket = pcall(check, id, fixed)
    if ok then
        return ticket
    end

    return nil, ticket
end

function identity.owns(ticket)
    if not active or ticket ~= active then
        return false
    end

    local source = maker()
    return source and ticket.source == source:get_address() and source:call(api.value, ticket.fixed) == ticket.id
        and source:call(api.fixed, ticket.id) == ticket.fixed or false
end

function identity.cleanup(ticket)
    if not active or ticket ~= active then
        return nil, "Unowned enemy ID"
    end

    active = nil
    return true
end

return identity
