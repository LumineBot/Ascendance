local core = require("ascendance.core")
local refs = require("ascendance.eyrie.refs")
local data = require("ascendance.eyrie.data.eyrie").sound
local sound = {}

local API = core.api {
    current = { "app.MasterFieldManager", "get_CurrentStage()" },
    settings = { "app.SoundManagerApp", "get_AppSettings()" },
    environment = { "app.SoundManagerApp", "get_Environment()" },
    phase = { "app.EnvironmentManager", "getEnvironmentType(app.FieldDef.STAGE, System.UInt32)" },
    elapsed = { "app.EnvironmentManager", "getEnvElapsedRate(app.FieldDef.STAGE, System.UInt32)" },
    parameters = { "soundlib.SoundSubManager`1<soundlib.SoundGameParameterManager>", "get_Instance()" },
    set = { "soundlib.SoundGameParameterManager",
        "setRtpcValue(System.UInt64, System.UInt32, System.Single, System.Boolean, System.Single, System.Boolean)" },
}

local HOST = core.enum("app.FieldDef.STAGE", "ST405")
local FIRST = core.enum("app.FieldDef.STAGE", "ST101")
local LAST = core.enum("app.FieldDef.STAGE", "ST105")
local ROOT = "Ascendance/Skybound/Sound/"
local PARAMETERS = "soundlib.SoundSubManager`1<soundlib.SoundGameParameterManager>"
local visit

local function hold(item)
    return refs.hold(visit, item)
end

local function replace(field, kind, path)
    local old = hold(visit.settings:get_field(field))
    local value = hold(sdk.create_userdata(kind, ROOT .. path))
    visit.changed[field] = { original = old, value = value }
    visit.settings:set_field(field, value)
    assert(core.same(visit.settings:get_field(field), value))
end

local function prepare()
    local manager = sdk.get_managed_singleton("app.SoundManagerApp")
    visit.settings = hold(manager:call(API.settings))
    local env = manager:call(API.environment)
    visit.previous = env and env:get_field("_PlStagePrev")
    replace("_StageStateListData", "app.snd_user_data.SoundStageStateListData", "stage.user")
    replace("_RoomsAndPortalsSettings", "app.snd_user_data.SoundRoomsAndPortalsSettings", "rooms.user")
    return true
end

-- SoundEnvironmentManager.update only cycles ST101 through ST105 (0x7349e05).
local function set_phase(stage)
    local env = sdk.get_managed_singleton("app.EnvironmentManager")
    local phase = env and env:call(API.phase, stage, 0x88)
    if not phase or phase < 0 then
        return
    end

    local value = phase + env:call(API.elapsed, stage, 0x88)
    if value == visit.last then
        return
    end

    local params = sdk.find_type_definition(PARAMETERS):get_method(API.parameters):call(nil)
    if params then
        local wrapped = visit.last and visit.last > 2 and value < 1 or false
        params:call(API.set, 0, data.current, value, true, 0, wrapped)
        visit.last = value
    end
end

local function restore(field, swap)
    if core.same(visit.settings:get_field(field), swap.value) then
        visit.settings:set_field(field, swap.original)
    end
end

local function reset()
    if not visit then
        return
    end

    if visit.last and visit.previous and visit.previous >= FIRST and visit.previous <= LAST then
        core.guard("Eyrie sound phase", set_phase, visit.previous)
    end

    for key, swap in pairs(visit.changed) do
        core.guard("Eyrie sound release", restore, key, swap)
    end

    refs.release(visit)

    visit = nil
end

function sound.prepare(enabled)
    reset()

    if enabled then
        visit = { changed = {}, refs = {} }

        if not core.guard("Eyrie ambience", prepare) then
            reset()
        end
    end

    return true
end

function sound.update()
    if visit then
        local manager = sdk.get_managed_singleton("app.MasterFieldManager")
        if manager and manager:call(API.current) == HOST then
            set_phase(HOST)
        end
    end
end

return sound
