local core = require("ascendance.core")
local sets = require("ascendance.eyrie.data.eyrie").wind
local wind = {}

local API = core.api {
    phase = { "app.EnvironmentManager", "getEnvironmentType(app.FieldDef.STAGE, System.UInt32)" },
    scene = { "via.SceneManager", "get_CurrentScene()" },
    find = { "via.Scene", "findGameObject(System.Guid)" },
    get = { "via.GameObject", "getComponent(System.Type)" },
    ready = { "via.physics.ColliderSet", "get_Ready()" },
    count = { "via.physics.ColliderSet", "get_CollidersCount()" },
    collider = { "via.physics.ColliderSet", "getCollider(System.UInt32)" },
    enabled = { "via.physics.Collidable", "get_Enabled()" },
    enable = { "via.physics.Collidable", "set_Enabled(System.Boolean)" },
}

local HOST = core.enum("app.FieldDef.STAGE", "ST405")
local ANY = core.enum("app.EnvironmentType.ENVIRONMENT", "INVALID")
local previous

local function find(scene, key)
    local guid = ValueType.new(sdk.find_type_definition("System.Guid"))

    for i = 1, 4 do
        guid:write_dword((i - 1) * 4, key[i])
    end

    local obj = scene:call(API.find, guid)
    return obj and obj:call(API.get, sdk.typeof("via.physics.ColliderSet"))
end

-- ZoneSet_PorterAirStream.updateCollider (0x546a409). Story columns stay locked in the trial.
local function apply(scene, set, phase)
    local body = find(scene, set.guid)
    if not body or not body:call(API.ready) then
        return false
    end

    assert(body:call(API.count) == #set.currents)

    for i, current in ipairs(set.currents) do
        local col = body:call(API.collider, i - 1)
        local active = current._StoryPackageFlagFixed == -1
            and (current._Environment == ANY or current._Environment == phase)
        if col:call(API.enabled) ~= active then
            col:call(API.enable, active)
        end
    end

    return true
end

function wind.update()
    local env = sdk.get_managed_singleton("app.EnvironmentManager")
    local phase = env and env:call(API.phase, HOST, 0x88)
    if not phase or phase == previous then
        return
    end

    local scene = sdk.find_type_definition("via.SceneManager"):get_method(API.scene):call(nil)
    if not scene then
        return
    end

    for _, set in ipairs(sets) do
        if (not set.static or not previous) and not apply(scene, set, phase) then
            return
        end
    end

    previous = phase
end

function wind.reset()
    previous = nil
end

return wind
