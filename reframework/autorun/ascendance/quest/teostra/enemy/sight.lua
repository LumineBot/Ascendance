local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local sight = {}
local installed, active
local stealth = core.enum("app.user_data.EmParamSense.TARGET_TYPE", "STEALTH")
local unique = core.enum("app.user_data.EmParamSense.USE_STEALTH_SIGHT_TYPE", "UNIQUE")
local path = "ascendance/teostra/enemy/stealth.user"

local api = core.api {
    em = { "app.cEnemyContextHolder", "get_Em()" },
    path = { "via.UserData", "get_Path()" },
    preset = { "app.user_data.EmParamSense", "getSightPresetForSomething(app.user_data.EmParamSense.TARGET_TYPE)" },
    find = { "app.user_data.EmParamSensePreset.cSight", "getPrisetData(System.Guid)" },
}

local function matches(guid)
    return guid and guid:read_dword(0) & 0xffffffff == 0x79be1ffe and guid:read_dword(4) & 0xffffffff == 0x402d4bd0
        and guid:read_dword(8) & 0xffffffff == 0xada56db8 and guid:read_dword(12) & 0xffffffff == 0x07118ceb
end

local function sense(holder)
    local em = holder:call(api.em)
    local module = em and em:get_field("Sight")
    return module and module:get_field("_ParamSense")
end

local function owned(t)
    return t.actor.allowed() and core.same(sense(t.actor.holder), t.param)
end

local function before(args)
    local t = active
    if t and sdk.to_int64(args[3]) & 0xffffffff == stealth and sdk.to_int64(args[2]) == t.param:get_address() then
        thread.get_hook_storage().sight = t
    end
end

-- The rear arc falls through to the neck check at 0x56388f2.
local function after(result)
    local t = thread.get_hook_storage().sight
    if t and active == t and (not result or sdk.to_int64(result) == 0) and core.guard("Teostra sight", owned, t) then
        return sdk.to_ptr(t.row:get_address())
    end

    return result
end

function sight.install()
    if not installed then
        assert(stealth and unique and api.em and api.path and api.preset and api.find, "Missing stealth sight bindings")
        sdk.hook(sdk.find_type_definition("app.user_data.EmParamSense"):get_method(api.preset), before, after)
        installed = true
    end

    return true
end

function sight.prepare(plan, assets)
    for i, entry in ipairs(plan) do
        if entry.path == path then
            local list = assert(assets[i])
            assert(list:get_type_definition():is_a("app.user_data.EmParamSensePreset"))
            local group = assert(list:get_field("_Sight_Stealth"))
            local data = group:get_field("_PresetArray"):get_field("_DataArray")
            local row = assert(arrays.length(data) == 1 and arrays.entry(data, 0))
            local guid = row:get_field("_InstanceGuid")
            assert(matches(guid) and core.same(group:call(api.find, guid), row), "Invalid Teostra sight preset")
            return row
        end
    end
end

function sight.bind(b, row)
    assert(installed and not active and row and b.allowed())
    local param = assert(sense(b.holder))
    assert(param:call(api.path):lower():gsub("\\", "/") == "gamedesign/enemy/em0027/00/data/em0027_00_param_sense.user")
    assert(param:get_field("UseStealthSightType") == unique)
    local settings = param:get_field("_SightPreset_Stealth")
    local choice = assert(arrays.length(settings) == 1 and arrays.entry(settings, 0))
    assert(choice:get_type_definition():is_a("app.user_data.EmParamSense.SightSetting"))
    local ref = assert(choice:get_field("Sight_ForStealth"))
    assert(ref:get_type_definition():is_a("app.cEmParamGuidBase"))
    assert(matches(ref:get_field("Value")), "Mismatched Teostra stealth sight")
    active = { actor = b, row = row, param = param }
    return true
end

function sight.unbind(b)
    if not active or active.actor ~= b then
        return false
    end

    active = nil
    return true
end

return sight
