local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local slinger = require("ascendance.quest.common.support.slinger")
local weak = {}
local owner = core.enum("app.NpcDef.ID", "NPC101_00_030")
local stock = "gamedesign/npc/partner/commondata/desire/pack/partner_combat_wp12_desirepack.user"

local api = core.api {
    setup = { "app.cNpcDesireGroup", "setup(app.cNpcDesireCategory, app.user_data.NpcDesirePack, app.NpcPartnerDef.AI_STATE_ID[], app.NPC_DESIRE_SETUP_ARG)" },
    path = { "via.UserData", "get_Path()" },
    entries = { "app.user_data.NpcDesirePack", "get_DataList()" },
    enum = { "app.user_data.NpcDesirePack", "get_DesireEnum()" },
    index = { "ace.user_data.EnumMaker", "getEnumValue(System.Int32)" },
    fixed = { "app.user_data.NpcDesirePack.cData", "get_EnumFixedID()" },
    on = { "app.user_data.NpcDesirePack.cData", "get_IsEnable()" },
    retry = { "app.user_data.NpcDesirePack.cData", "get_RetryCount()" },
    category = { "app.user_data.NpcDesirePack.cData", "get_Category()" },
    param = { "app.user_data.NpcDesirePack.cData", "get_DesireParam()" },
    checks = { "app.user_data.NpcDesireParam.cParam", "get_StartConditionParams()" },
    condition = { "app.cNpcDesireConditionHolder", "get_Param()" },
    inverse = { "app.cNpcDesireConditionHolder", "get_Inverse()" },
    comparison = { "app.NpcDesireConditions.cWp12CheckEnergyGauge_Param", "get_Compare()" },
    cost = { "app.NpcDesireConditions.cWp12CheckEnergyGauge_Param", "get_CompareValue()" },
}

local enabled, packs = false, {}

local function compatible(pack, data)
    local old, rows = pack:call(api.entries), data:call(api.entries)
    if arrays.length(old) ~= 10 then
        return false
    end

    for i = 0, 9 do
        local a, b = arrays.entry(old, i), arrays.entry(rows, i)
        if not a or a:call(api.fixed) ~= b:call(api.fixed) or a:call(api.on) ~= b:call(api.on)
            or a:call(api.retry) ~= b:call(api.retry) or a:call(api.category) ~= b:call(api.category)
            or not core.same(a:call(api.param), b:call(api.param)) then
            return false
        end
    end

    return true
end

-- registerDesirePack passes group 14's pack in r9 at 0x7c9865c.
local function setup(args)
    if not next(packs) then
        return
    end

    local actor, pack, states = slinger.group(args, 14)
    local data = actor and actor.id == owner and packs[actor.row]
    if not data or arrays.length(states) ~= 2 or arrays.enum(states, 0) ~= 2 or arrays.enum(states, 1) ~= 3 then
        return
    end

    if pack:call(api.path):lower():gsub("\\", "/") == stock and compatible(pack, data) then
        args[4] = sdk.to_ptr(data:get_address())
    end
end

function weak.install()
    if not enabled then
        assert(owner and api.setup)
        local method = assert(sdk.find_type_definition("app.cNpcDesireGroup"):get_method(api.setup))
        sdk.hook(method, function(args) core.guard("Rosso weak-point shot", setup, args) end, function(value) return value end)
        enabled = true
    end

    return true
end

function weak.prepare(row, inputs)
    assert(enabled and not packs[row])
    local pack = assert(inputs.cbtwp12_desirepack)
    local enum, entries = pack:call(api.enum), pack:call(api.entries)
    assert(arrays.length(entries) == 11 and enum:call(api.index, 11) == -1)

    for i = 0, 10 do
        local entry = arrays.entry(entries, i)
        local fixed = entry:call(api.fixed)
        assert(fixed == (i == 10 and 12 or i + 1) and enum:call(api.index, fixed) == i)
    end

    local entry = arrays.entry(entries, 10)
    assert(entry:call(api.on) and entry:call(api.retry) == 1)
    local param = entry:call(api.param)
    assert(param:get_type_definition():is_a("app.user_data.NpcDesireParam"))
    local checks = param:get_field("_DefaultParam"):call(api.checks)
    assert(arrays.length(checks) == 1)
    local check = arrays.entry(checks, 0)
    local condition = check:call(api.condition)

    assert(check:call(api.inverse) == false
        and condition:get_type_definition():is_a("app.NpcDesireConditions.cWp12CheckEnergyGauge_Param")
        and condition:call(api.comparison) == 1 and condition:call(api.cost) == 5)
    packs[row] = pack
    return true
end

function weak.cleanup(row)
    if row.depth ~= 0 then
        return false
    end

    packs[row] = nil
    return true
end

return weak
