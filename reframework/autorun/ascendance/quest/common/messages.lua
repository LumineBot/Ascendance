local core = require("ascendance.core")
local assets = require("ascendance.quest.common.assets")
local refs = require("ascendance.enemy.refs")
local arrays = require("ascendance.enemy.arrays")
local messages = {}

local bindings = {
    scene = { "via.SceneManager", "get_CurrentScene()" },
    manager = { "ace.GAElement`1<ace.InstantiateManager>", "get_Instance()" },
    validFolder = { "via.Folder", "get_Valid()" },
    parentScene = { "via.Folder", "get_Scene()" },
    prefab = { "app.user_data.DialogueEffectPrefabData", "get_EfcPrefab()" },
    path = { "via.Prefab", "get_Path()" },
    ready = { "via.Prefab", "get_Ready()" },
    spawn = { "via.Prefab", "instantiate(via.vec3, via.Folder)" },
    valid = { "via.GameObject", "get_Valid()" },
    parent = { "via.GameObject", "get_FolderSelf()" },
    name = { "via.GameObject", "get_Name()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    attached = { "via.Component", "get_Valid()" },
    find = { "via.Scene", "findGameObject(System.String, via.Folder)" },
    destroy = { "ace.AceUtil", "destroyGameObjectWithCheck(via.GameObject)" },
    exists = { "via.gui.message", "isExistName(System.String)" },
}

local api = core.api(bindings)
local resident = core.enum("app.SceneDef.INSTANTIATE_LAYER", "RESIDENT")

local function method(key)
    local signature = assert(api[key], key)
    return sdk.find_type_definition(bindings[key][1]):get_method(signature)
end

local function folder()
    local scene = method("scene"):call(nil)
    local manager = scene and method("manager"):call(nil)

    if not manager or manager:get_type_definition():get_full_name() ~= "app.AppInstantiateManager" then
        return
    end

    local pack = manager:get_field("_InstanceFolder")
    local roots = pack and pack:get_field("_RootFolders")
    local root = roots and arrays.length(roots) > resident and arrays.entry(roots, resident)
    if root and root:call(api.validFolder) and core.same(scene, root:call(api.parentScene)) then
        return root, scene
    end
end

local function release(owner)
    local state = owner.messagePack
    if not state then
        return true
    end

    if state.object then
        if not state.destroyed and state.object:call(api.valid) then
            method("destroy"):call(nil, state.object)
            state.destroyed = true
        end

        if state.held then
            refs.drop(state.object)
        end

        state.object = nil
    end

    if state.users then
        assert(assets.cleanup(state.users))
    end

    owner.messagePack = nil
    return true
end

local function attached(state, parent)
    local object = state.object
    return object and object:call(api.valid) and object:call(api.name) == state.name
        and core.same(object:call(api.parent), parent)
end

function messages.owns(owner)
    local state = owner and owner.messagePack
    return state ~= nil and not state.destroyed and attached(state, folder()) == true
end

local function prepare(owner, root, title)
    local state = owner.messagePack
    if not state then
        for key in pairs(bindings) do
            assert(api[key], "Missing message method " .. key)
        end

        local species = assert(root:match("^ascendance/([%w_]+)/"), root)
        assert(resident == 0, "Missing resident folder")
        state = { root = root, name = "Ascendance_" .. species .. "_AdditionalMessage" }
        owner.messagePack = state
        local users, why, held = assets.prepare({ { type = bindings.prefab[1], path = root .. "questtext.user" } })
        state.users = users or held
        assert(users, why)
    end

    assert(root == state.root and not state.destroyed, "Wrong quest text owner")
    local loaded, reason = assets.ready(state.users)
    assert(loaded ~= nil, reason)

    if not loaded then
        return false, "Loading quest text"
    end

    local parent, scene = folder()
    if not parent then
        return false, "Waiting for the resident scene"
    end

    if not state.object then
        local prefab = assert(state.users[1]:call(api.prefab), "Missing quest text prefab")
        assert(prefab:call(api.path):lower():gsub("\\", "/") == root .. "questtext.pfb", "Wrong quest text prefab")

        if not prefab:call(api.ready) then
            return false, "Loading the quest text prefab"
        end

        if scene:call(api.find, "/" .. state.name, parent) then
            return false, "Waiting for the previous quest text to close"
        end

        -- AdditionalMessage registers its MessageList at 0x173db1b7.
        local object = assert(prefab:call(api.spawn, Vector3f.new(0, 0, 0), parent), "Cannot create quest text")
        state.object = object
        refs.hold(object)
        state.held = true
    end

    assert(attached(state, parent), "Quest text object unavailable")
    local component = state.object:call(api.component, sdk.typeof("via.gui.AdditionalMessage"))
    assert(component and component:call(api.attached), "Missing quest text component")

    if title and not method("exists"):call(nil, title) then
        return false, "Waiting for quest text " .. title
    end

    return true
end

function messages.prepare(owner, root, title)
    local ok, result, reason = pcall(prepare, owner, root, title)
    if not ok then
        return nil, result
    end

    return result, reason
end

function messages.cleanup(owner)
    local ok, result = pcall(release, owner)
    if not ok then
        return nil, result
    end

    return result
end

return messages
