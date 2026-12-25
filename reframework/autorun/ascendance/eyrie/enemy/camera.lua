local core = require("ascendance.core")
local refs = require("ascendance.eyrie.refs")
local gandron = require("ascendance.eyrie.enemy.gandron")
local camera = {}
local state = { refs = {} }

local API = core.api {
    catalog = { "app.PlayerManager", "get_Catalog()" },
    param = { "app.cPlayerCatalogHolder", "get_GlobalParam()" },
    loaded = { "via.UserData", "op_Inequality(via.UserData, via.UserData)" },
    index = { "app.cEnemyBrowser", "get_CameraParamIndex()" },
}

local loaded = sdk.find_type_definition("via.UserData"):get_method(API.loaded)
assert(sdk.find_type_definition("app.cEmCameraParamPack"):get_field("_InstanceGuid"))
assert(sdk.find_type_definition("ace.cInstanceGuidArray`1<app.cEmCameraParamPack>"):get_field("_DataArray"))

local function same(a, b)
    for i = 0, 12, 4 do
        if a:read_dword(i) ~= b:read_dword(i) then
            return false
        end
    end

    return true
end

local function add()
    local players = sdk.get_managed_singleton("app.PlayerManager")
    local catalog = players and players:call(API.catalog)
    local param = catalog and catalog:call(API.param)
    local list = param and param:get_field("_EmCameraParamPackList")
    if not list or not loaded:call(nil, list, nil) then
        return "wait"
    end

    if not state.own then
        state.own = refs.hold(state, assert(sdk.create_userdata("app.user_data.EmCameraParamPackList", "Ascendance/Skybound/Enemy/cameras.user")))
    end

    if not loaded:call(nil, state.own, nil) then
        return "wait"
    end

    local owner = list:get_field("_Data")
    local rows, extra = owner:get_field("_DataArray"), state.own:get_field("_Data"):get_field("_DataArray")
    local count, more = refs.length(rows), refs.length(extra)
    local first = refs.entry(extra, 0):get_field("_InstanceGuid")
    local all = refs.hold(state, refs.array("app.cEmCameraParamPack", count + more))

    for i = 0, count - 1 do
        local row = refs.entry(rows, i)
        if same(row:get_field("_InstanceGuid"), first) then
            return
        end

        all:call("Set", i, row)
    end

    for i = 0, more - 1 do
        all:call("Set", count + i, refs.entry(extra, i))
    end

    owner:set_field("_DataArray", all)
end

-- Araketa and Teostra copy this list during their quests and put it back. Rows added in between would block that.
function camera.update()
    if not state.done then
        state.done = core.guard("Eyrie cameras", add) ~= "wait"
    end
end

function camera.install(active)
    -- cEm1167_00Extend.getCameraParamIndex (0xd45d190)
    sdk.hook(sdk.find_type_definition("app.cEnemyBrowser"):get_method(API.index), function(args)
        if active() then
            thread.get_hook_storage().curled = gandron.in_trap(sdk.to_managed_object(args[2]):get_field("_Character"))
        end
    end, function(ret)

        return thread.get_hook_storage().curled and sdk.to_ptr(1) or ret
    end)
end

return camera
