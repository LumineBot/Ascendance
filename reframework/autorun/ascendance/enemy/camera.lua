local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local refs = require("ascendance.enemy.refs")
local camera = {}
local active, installed
local count = core.enum("app.EnemyDef", "MaxID")
local invalid = core.enum("app.EnemyDef.ID", "MAX")

local API = core.api {
    catalog = { "app.PlayerManager", "get_Catalog()" },
    param = { "app.cPlayerCatalogHolder", "get_GlobalParam()" },
    guid = { "app.user_data.EmCameraParamPackList", "getParam(System.Guid)" },
}

local function key(guid)
    return string.pack("<I4I4I4I4", guid:read_dword(0) & 0xffffffff, guid:read_dword(4) & 0xffffffff,
        guid:read_dword(8) & 0xffffffff, guid:read_dword(12) & 0xffffffff)
end

function camera.install()
    if installed then
        return true
    end

    if not (count and invalid and API.catalog and API.param and API.guid) then
        return nil, "Missing enemy camera bindings"
    end

    installed = true
    return true
end

local function load_pack(spec)
    local list = sdk.create_userdata("app.user_data.EmCameraParamPackList", spec.path)
    local data = list and list:get_field("_Data")
    local rows = data and data:get_field("_DataArray")
    local pack = rows and arrays.length(rows) == 1 and arrays.entry(rows, 0)
    local guid = pack and pack:get_field("_InstanceGuid")
    if not guid or key(guid) ~= spec.guid then
        return nil
    end

    local result = list:call(API.guid, guid)
    if not result or result:get_address() ~= pack:get_address() then
        return nil
    end

    return { pack = pack, list = list }
end

-- Every camera reads PlayerGlobalParam's list. The ID overload (0x79907b0) caches a row index per enemy without
-- a bounds check, at 0x7990824 and 0x79908b8.
local function share(lease, id, guid)
    local t = arrays.new()
    lease.tables = t
    local list = sdk.get_managed_singleton("app.PlayerManager"):call(API.catalog):call(API.param):get_field("_EmCameraParamPackList")
    local data = list:get_field("_Data")
    local rows = data:get_field("_DataArray")
    local total, slots = arrays.length(rows), arrays.length(list:get_field("_IndexList"))

    for i = 0, total - 1 do
        assert(key(arrays.entry(rows, i):get_field("_InstanceGuid")) ~= guid, "enemy camera pack occupied")
    end

    arrays.grow(t, data, "_DataArray", "app.cEmCameraParamPack", total, total + 1):call("Set", total, lease.pack)
    local cache = arrays.grow(t, list, "_IndexList", "System.Int32", slots, math.max(slots, id + 1))

    for i = slots, id do
        cache[i] = -1
    end

    arrays.commit(t)
end

function camera.activate(ticket, spec)
    if not installed or active or not ticket or not spec or ticket.failure or not ticket.offline() then
        return nil, "Enemy camera unavailable"
    end

    if math.type(ticket.id) ~= "integer" or ticket.id <= count or ticket.id == invalid
        or type(spec.guid) ~= "string" or #spec.guid ~= 16 or spec.guid == string.rep("\0", 16) then
        return nil, "Invalid enemy camera identity"
    end

    local lease = core.guard("Enemy camera", load_pack, spec)
    if not lease then
        return nil, "Missing private camera pack"
    end

    refs.hold(lease.list)
    local ok, reason = pcall(share, lease, ticket.id, spec.guid)
    if not ok then
        assert(not lease.tables or arrays.close(lease.tables))
        refs.drop(lease.list)
        return nil, reason
    end

    lease.ticket = ticket
    active = lease
    return true
end

function camera.owns(ticket)
    return active and active.ticket == ticket and not ticket.failure and ticket.offline() and arrays.owns(active.tables)
end

function camera.cleanup(ticket)
    if not active or active.ticket ~= ticket or not arrays.close(active.tables) then
        return false
    end

    local list = active.list
    active = nil
    refs.drop(list)
    return true
end

return camera
