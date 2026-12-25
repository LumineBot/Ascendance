local core = require("ascendance.core")
local identity = require("ascendance.enemy.identity")
local arrays = require("ascendance.enemy.arrays")
local corps = { id = identity.id, category = 102 }

-- EnemyDef.SameGroupCategoryList maps 102 to 101 at 0xa018cfa. Bucket 102 has no native user.
local first = corps.category * 30
local last = first + 29

local function integers(array, size)
    return array and array:get_type_definition():get_full_name() == "System.Int32[]" and arrays.length(array) >= size
end

local function number(array, index)
    return arrays.value(array, index) & 0xffffffff
end

function corps.mapped(manager, id)
    local indices = manager:get_field("_CorpsCategoryIndexList")
    local counts = manager:get_field("_CorpsCategoryEnemyCount")
    return id == corps.id and integers(indices, id + 1) and integers(counts, id + 1)
        and number(indices, id) == corps.category and number(indices, corps.category) == 101
end

local function available(manager, ticket, claimed)
    if not manager or not manager:get_type_definition():is_a("app.EnemyManager") then
        return nil, "Missing Araketa manager"
    end

    local indices = manager:get_field("_CorpsCategoryIndexList")
    local counts = manager:get_field("_CorpsCategoryEnemyCount")
    local groups = manager:get_field("_ArgGroupIDArray")
    local list = manager:get_field("_CorpsList")
    local used = list and list:get_type_definition():is_a("app.cEnemyCorpsList") and list:get_field("_EnableCorpsIndexList")

    if not used or not used:get_type_definition():is_a("System.Collections.Generic.List`1<System.Int32>") then
        return nil, "Araketa corps index unavailable"
    end

    local raw = list:get_field("_RawArray")
    local size = used:get_field("_size")
    local entries = used:get_field("_items")

    if not integers(indices, 150) or not integers(counts, arrays.length(indices))
        or not integers(groups, last + 1) or not raw or arrays.length(raw) <= last
        or raw:get_type_definition():get_full_name() ~= "app.cEnemyCorpsManageInfo[]"
        or not size or size < 0 or not integers(entries, size) then
        return nil, "Araketa corps table unavailable"
    end

    if ticket and (not corps.mapped(manager, ticket.id) or ticket.corpsCategory ~= corps.category
        or not core.same(indices, ticket.categories) or not core.same(counts, ticket.corps)) then
        return nil, "Araketa corps owner changed"
    end

    if number(indices, 101) ~= 101 or number(indices, 102) ~= 101 or number(counts, corps.category) ~= 0
        or claimed and not core.same(groups, claimed) then
        return nil, "Araketa corps category unavailable"
    end

    for i = 0, arrays.length(indices) - 1 do
        if number(indices, i) == corps.category and (not ticket or i ~= ticket.id) then
            return nil, "Araketa corps category in use"
        end
    end

    for i = 0, size - 1 do
        local entry = number(entries, i)
        if entry >= first and entry <= last then
            return nil, "Araketa corps still enabled"
        end
    end

    for i = first, last do
        local arg = number(groups, i)
        if arrays.entry(raw, i) or arg ~= 0xffffffff and not (claimed and i == last and arg == 0) then
            return nil, "Araketa corps still occupied"
        end
    end

    return groups
end

function corps.categoryFor(manager)
    local groups, reason = available(manager)
    if groups then
        return corps.category
    end

    return nil, reason
end

function corps.begin(ticket)
    return available(ticket.manager, ticket)
end

function corps.drained(ticket, groups)
    return groups and available(ticket.manager, ticket, groups) ~= nil
end

function corps.release(ticket, groups)
    if not corps.drained(ticket, groups) then
        return false
    end

    -- getGroupID stores layout 0 at slot 29. removeGroup searches by slot number.
    if number(groups, last) == 0 then
        groups[last] = -1
    end

    return number(groups, last) == 0xffffffff
end

return corps
