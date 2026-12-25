local arrays = require("ascendance.enemy.arrays")
local refs = require("ascendance.enemy.refs")
local core = require("ascendance.core")
local owners = {}
local active, grants = {}, {}
local installed, broken
local base = "app.cEnemyCheckBoxBase"
local extended = "app.cEnemyCheckBox"

local api = core.api {
    enable = { "app.cEnemyCheckBox", "isEnable(app.EnemyDef.ID)" },
    baseEnable = { "app.cEnemyCheckBoxBase", "isEnable(app.EnemyDef.ID)" },
    setup = { "app.cEnemyCheckBoxBase", "setup()" },
    copy = { "System.Array", "Copy(System.Array, System.Array, System.Int32)" },
    entrance = { "app.cEmModuleEntrance", "getSearchPointAttrArray(app.EnemyDef.ID, System.Boolean)" },
}

local function guid(a, b, c, d)
    return string.pack("<I4I4I4I4", a & 0xffffffff, b & 0xffffffff, c & 0xffffffff, d & 0xffffffff)
end

-- Beta EnemyCategoryList presets keyed by the base game slot.
local species = {
    [18117] = {
        runtime = 161,
        bit = 159,
        presets = {
            [guid(0x571ff717, 0x4979eed7, 0xf40e2599, 0x2541298e)] = true,
        },
    },
    [29221] = {
        runtime = 183,
        bit = 266,
        presets = {
            [guid(0x3e36939a, 0x48bf2f49, 0xb858c7af, 0x0474ea6e)] = true,
            [guid(0x247b8195, 0x4b24d74e, 0x9e8aafbb, 0x4cb25a86)] = true,
            [guid(0x2819bfb0, 0x455b4522, 0xaee8e4a9, 0xc5f9ef33)] = true,
            [guid(0x45c40aac, 0x457a3905, 0x6bc2a2ba, 0x6eae9c22)] = true,
            [guid(0x54af9e1b, 0x4a2e72f6, 0x2cc85d82, 0x0dc32fb3)] = true,
        },
    },
}

-- isEnable 0x96c3b6a reads this array without a bounds check. The constructor 0x2853e0 makes it 150 long.
local stockSize, size = 150, 184

local function put(array, index, value)
    array:write_byte(0x20 + index, value and 1 or 0)
end

local function widen(box)
    local from = box:get_field("_BitFlagArray")
    local count = arrays.length(from)
    if count >= size then
        return from
    end

    assert(count == stockSize, "enemy owner flags")
    local to = assert(arrays.create("System.Boolean", size), "enemy owner flags")
    sdk.find_type_definition("System.Array"):get_method(api.copy):call(nil, from, to, count)
    local bits = box:get_field("_EmBitFlagList"):get_field("_Bitset")
    assert(bits:get_type_definition():is_a("ace.Bitset`1<app.EnemyDef.ID_BIT>"), "enemy owner bits")
    local words = bits:get_field("_Value")

    for _, spec in pairs(species) do
        local word = spec.bit // 32
        put(to, spec.runtime, arrays.length(words) > word and arrays.value(words, word) & (1 << (spec.bit % 32)) ~= 0)
    end

    box:set_field("_BitFlagArray", to)
    return to
end

-- An owner without listed enemies skips the array until _IsValidEmIDList at 0x28 is true (0x947c750).
local function allow(box, id, value)
    local flags = widen(box)
    put(flags, id, value)

    if value then
        box:write_short(0x28, 0x101)
    end

    return flags
end

-- Runs before the native setup at 0x4abd90, which only writes the first 150 flags.
local function prepare(args)
    local box = sdk.to_managed_object(args[2])
    local address = box:get_address()

    for _, state in pairs(active) do
        local rule = state.rules[address]
        if rule and rule.others then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end

    widen(box)
end

local function setup(args)
    local ok, result = pcall(prepare, args)

    -- A value can be wrong once while REFramework installs hooks on another thread.
    if not ok then
        ok, result = pcall(prepare, args)
    end

    if ok then
        return result
    end

    broken = broken or tostring(result)
    core.fail("enemy owner", result)

    for _, state in pairs(active) do
        state.failure = state.failure or broken
    end
end

function owners.grant(box, id)
    local key = box:get_address()
    local grant = grants[key]
    if not grant then
        grant = { key = key, box = box, id = id, count = 0, prior = arrays.value(widen(box), id) }
        grants[key] = grant
        allow(box, id, true)
    end

    assert(grant.id == id, "conflicting enemy owner")
    grant.count = grant.count + 1
    return grant
end

function owners.revoke(grant)
    grant.count = grant.count - 1

    if grant.count == 0 then
        grants[grant.key] = nil
        allow(grant.box, grant.id, grant.prior)
    end
end

-- Beta 0xcf7c3f picks FLY first for both species. The water case at 0xcf7dcd is independent.
local function entrance(args)
    local state = active[sdk.to_int64(args[2]) & 0xffffffff]
    if not state or not state.flights or state.failure or sdk.to_int64(args[3]) & 255 ~= 0 then
        return
    end

    local ok, ready = pcall(state.isActive)
    if not ok then
        state.failure = ready
        core.fail("enemy entrance", ready)
    elseif ready then
        thread.get_hook_storage().enemyFlights = state.flights
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function attrArray(original)
    local value = thread.get_hook_storage().enemyFlights
    return value and sdk.to_ptr(value:get_address()) or original
end

function owners.install()
    if installed ~= nil then
        return installed
    end

    installed = false

    if not api.enable or not api.baseEnable or not api.setup or not api.copy or not api.entrance then
        return false
    end

    sdk.hook(sdk.find_type_definition(base):get_method(api.setup), setup)
    sdk.hook(sdk.find_type_definition("app.cEmModuleEntrance"):get_method(api.entrance), entrance, attrArray)
    installed = true
    return true
end

local function drop(state, rules)
    for _, row in pairs(rules) do
        local flags = widen(row.box)

        if row.others then
            put(row.box:get_field("_EmCategoryList"), state.category, true)

            for _, id in ipairs(row.others) do
                put(flags, id, false)
            end
        end

        if row.prior ~= nil then
            put(flags, state.id, row.prior)
        end

        refs.drop(row.box)
    end
end

function owners.clear(state)
    if state and active[state.id] == state then
        local rules = state.rules
        state.rules = {}

        if state.flights then
            local flights = state.flights
            state.flights, state.isActive = nil, nil
            flights:release()
        end

        drop(state, rules)
    end
end

function owners.release(state)
    if state and active[state.id] == state then
        owners.clear(state)
        active[state.id] = nil
        state.rules = nil
    end
end

-- The manager can set up its category presets before the scripts load.
local function presets(state, settings)
    local list = settings:get_field("_EnemyCategoryList")
    assert(list:get_type_definition():is_a("app.user_data.EnemyCategoryList"), "invalid enemy categories")
    local rows = list:get_field("_EnemyCategoryDataArray"):get_field("_DataArray")

    for i = 0, arrays.length(rows) - 1 do
        local row = arrays.entry(rows, i)
        assert(row:get_type_definition():is_a("app.user_data.EnemyCategoryList.cEnemyCategoryData"), "invalid enemy category")
        local box, id = row:get_field("_EnemyCheckBox"), row:get_field("_InstanceGuid")
        if box then
            local value = guid(id:read_dword(0), id:read_dword(4), id:read_dword(8), id:read_dword(12))
            allow(box, state.id, state.spec.presets[value] == true)
        end
    end
end

local function reserve(manager, state)
    assert(state.spec and state.spec.runtime == state.id and not active[state.id], "unknown or occupied enemy ID")
    local settings = manager:get_field("_Setting")
    assert(settings and settings:get_type_definition():is_a("app.user_data.EnemyManagerSetting"), "invalid enemy settings")
    local common = settings:get_field("_CommonData"):get_field("_RuntimeData")
    assert(common and arrays.length(common) > state.id, "enemy ID outside live catalog")
    local row = arrays.entry(common, state.id)
    assert(row and row:get_type_definition():is_a("app.user_data.EnemyIndividualCommonData.cCommonParam")
        and row:get_field("EnumValue") == state.fixed, "wrong enemy in live catalog")
    state.category = row:get_field("_Category")
    assert(state.category == 0, "expected boss category")
    assert(owners.install(), "missing enemy owner methods")
    assert(not broken, broken)
    state.common = common
    presets(state, settings)
    active[state.id] = state
end

function owners.reserve(manager, id, fixed)
    local state = { id = id, fixed = fixed, spec = species[fixed], rules = {} }
    local ok, reason = pcall(reserve, manager, state)
    if not ok then
        return nil, tostring(reason)
    end

    return state
end

-- 0x96c3bc8 accepts the whole category. List its other enemies so that one can be left out.
local function exclude(state, row, flags)
    row.others = {}

    for id = 0, math.min(size, arrays.length(state.common)) - 1 do
        local common = id ~= state.id and arrays.entry(state.common, id)
        if common and common:get_field("_Category") == state.category and not arrays.value(flags, id) then
            allow(row.box, id, true)
            row.others[#row.others + 1] = id
        end
    end

    put(row.box:get_field("_EmCategoryList"), state.category, false)
end

local function apply(state, row)
    local flags = widen(row.box)
    row.prior = arrays.value(flags, state.id)
    allow(row.box, state.id, row.enabled)

    if not row.enabled and arrays.value(row.box:get_field("_EmCategoryList"), state.category) then
        exclude(state, row, flags)
    end

    assert(row.box:call(api.enable, state.id) == row.enabled, "wrong enemy owner")
end

local function bind(state, rules, permissions)
    assert(state and active[state.id] == state and not next(state.rules) and not state.failure, "enemy owners unavailable")
    assert(permissions and permissions.fixed == state.fixed and #permissions > 0, "missing beta owners")

    for _, r in ipairs(permissions) do
        local kind = r.box:get_type_definition():get_full_name()
        assert(kind == extended or kind == base, "unexpected owner type")
        assert(type(r.direct) == "boolean" and type(r.enabled) == "boolean", "missing owner bits")
        local key = r.box:get_address()
        local prior = rules[key]
        local category = r.category == true
        assert(r.enabled or not r.direct and not category, "invalid owner bits")

        if not prior then
            rules[key] = { box = refs.hold(r.box), direct = r.direct, category = category, enabled = r.enabled }
        else
            assert(prior.direct == r.direct and prior.category == category and prior.enabled == r.enabled, "conflicting beta owners")
        end
    end

    for _, row in pairs(rules) do
        apply(state, row)
    end

    state.rules = rules
end

function owners.bind(state, permissions)
    local rules = {}
    local ok, reason = pcall(bind, state, rules, permissions)
    if not ok then
        drop(state, rules)
        return nil, tostring(reason)
    end

    return true
end

local function flightArray()
    local result = assert(arrays.create("app.EnemyDef.ROUTE_ATTR", 2))
    result[0], result[1] = 2048, 1024
    assert(arrays.length(result) == 2 and arrays.enum(result, 0) == 2048 and arrays.enum(result, 1) == 1024, "invalid entrance attributes")
    return result:add_ref()
end

function owners.enableFlights(state, isActive)
    if not state or active[state.id] ~= state or state.failure or state.flights or not next(state.rules)
        or type(isActive) ~= "function" then
        return nil, "enemy owners unavailable"
    end

    local ok, value = pcall(flightArray)
    if not ok then
        return nil, tostring(value)
    end

    state.flights, state.isActive = value, isActive
    return true
end

return owners
