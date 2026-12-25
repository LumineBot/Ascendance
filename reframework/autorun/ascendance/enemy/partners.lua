local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local catalog = require("ascendance.enemy.catalog")
local partners = {}

local API = core.api {
    holder = { "app.NpcManager", "get_Catalog()" },
    parts = { "app.cNpcCatalogHolder", "getNpcEmPartsData(app.EnemyDef.ID)" },
    common = { "app.cNpcCatalogHolder", "getNpcEmCommonData(app.EnemyDef.ID)" },
    source = { "app.user_data.NpcEmPartsData", "get_PartsData()" },
    meat = { "app.user_data.NpcEmPartsData", "get_MeatDataList()" },
    lottery = { "app.user_data.NpcEmCommonData", "get_PartnerLotteryTable()" },
}

-- The partner catalog uses ID.MAX (base 0x875be4f, 0x875beab), including reserved species.
local count = core.enum("app.EnemyDef.ID", "MAX")
local current

local function holder()
    local manager = sdk.get_managed_singleton("app.NpcManager")
    return manager and manager:call(API.holder)
end

local partsField, commonField = "_NpcEmPartsDataArray", "_NpcEmCommonDataArray"

function partners.available(id)
    local catalogHolder = holder()
    if not catalogHolder then
        return false
    end

    local parts = catalogHolder:get_field(partsField)
    local common = catalogHolder:get_field(commonField)
    return parts and common and arrays.length(parts) == count and arrays.length(common) == count
        and not arrays.entry(parts, id) and not arrays.entry(common, id)
end

local function owns(s)
    for _, row in ipairs(s.rows) do
        if not core.same(s.holder:get_field(row.field), row.array) then
            return false
        end
    end

    return arrays.owns(s.fields) and core.same(s.holder, holder())
        and core.same(s.parts, s.holder:call(API.parts, s.id))
        and core.same(s.common, s.holder:call(API.common, s.id))
end

function partners.ready(ticket)
    local s = current
    return s ~= nil and s.ticket == ticket and s.live == true and s.id == ticket.id
        and catalog.owns(ticket) and owns(s)
end

local function release(s)
    if s.fields then
        for _, row in ipairs(s.rows) do
            if row.written then
                local current = arrays.entry(row.array, s.id)
                assert(not current or core.same(current, row.data), "partner entry changed")
            end
        end

        for _, row in ipairs(s.rows) do
            if row.written then
                row.array:call("Set", s.id, nil)
                assert(not arrays.entry(row.array, s.id), "partner entry retained")
                row.written = nil
            end
        end

        assert(arrays.close(s.fields))
    end

    current = nil
    return true
end

function partners.cleanup(ticket)
    if current and current.ticket == ticket then
        return pcall(release, current)
    end

    return false, "unknown partner data"
end

local function stage(s, spec)
    local reserved = s.id == 161 and s.ticket.fixed == 18117 or s.id == 183 and s.ticket.fixed == 29221
    assert(count and reserved and s.id < count and catalog.owns(s.ticket),
        "private species unavailable")
    assert(API.holder and API.parts and API.common and API.source and API.meat and API.lottery, "missing NPC bindings")
    s.holder = assert(holder(), "NPC catalog unavailable")
    s.fields = arrays.new()

    local function load(kind, path, field)
        local data = arrays.retain(s.fields, sdk.create_userdata(kind, path))
        assert(data:get_type_definition():is_a(kind), "invalid partner data")
        local array = arrays.retain(s.fields, s.holder:get_field(field))
        assert(arrays.length(array) == count and not arrays.entry(array, s.id), "partner entry in use")

        s.rows[#s.rows + 1] = { array = array, data = data, field = field }
        return data
    end

    -- Counter skills and item selection index these arrays directly (base 0x5df2118, 0x789369a).
    s.parts = load("app.user_data.NpcEmPartsData", spec.parts, partsField)
    s.common = load("app.user_data.NpcEmCommonData", spec.common, commonField)
    assert(s.parts:call(API.source) and s.parts:call(API.meat) and s.common:call(API.lottery), "unresolved partner data")
    assert(catalog.owns(s.ticket) and core.same(holder(), s.holder), "NPC catalog changed")
    arrays.commit(s.fields)

    for _, row in ipairs(s.rows) do
        assert(core.same(row.array, s.holder:get_field(row.field)) and not arrays.entry(row.array, s.id),
            "partner entry in use")
        row.written = true
        row.array:call("Set", s.id, row.data)
    end

    assert(owns(s), "partner lookup failed")
    s.live = true
end

function partners.prepare(ticket, spec)
    if not ticket or current or not spec or not spec.parts or not spec.common then
        return nil, "partner data unavailable"
    end

    local s = { ticket = ticket, id = ticket.id, rows = {} }
    current = s
    local ok, reason = pcall(stage, s, spec)
    if not ok then
        local closed, problem = partners.cleanup(ticket)
        if not closed then
            return nil, tostring(reason) .. " (" .. tostring(problem) .. ")", ticket
        end

        return nil, reason
    end

    return true
end

return partners
