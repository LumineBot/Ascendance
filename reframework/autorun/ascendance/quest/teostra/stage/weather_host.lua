local arrays = require("ascendance.enemy.arrays")
local core = require("ascendance.core")
local refs = require("ascendance.enemy.refs")
local weather = require("ascendance.quest.teostra.stage.weather")
local host = {}
local active

local STATE = "soundlib.SoundSubManager`1<soundlib.SoundStateManager>"
local GROUP = 1716823845
local START, STOP = 2464041410, 1566293207

local api = core.api {
    sample = { "app.EnvironmentUtil.cTransitionRate", ".ctor(via.Range, via.Range)" },
    elapsed = { "app.EnvironmentManager", "get_ElapsedEnvForcastSeconds()" },
    paused = { "app.PauseManager", "get_IsSystemPause()" },
    camera = { "ace.CameraManagerBase", "getActiveCamera(ace.CameraDef.TARGET)" },
    info = { "app.CameraManager", "getCurrentCameraInfo()" },
    object = { "via.Component", "get_GameObject()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    transform = { "via.GameObject", "get_Transform()" },
    position = { "via.Transform", "get_Position()" },
    delta = { "via.Component", "get_DeltaTime()" },
    controller = { "app.cEffectController", ".ctor(via.GameObject)" },
    destroy = { "app.cEffectController", "destroy()" },
    params = { "app.cEffectOverwriteParams", ".ctor()" },
    setPosition = { "app.cEffectOverwriteParams", "set_Pos(via.vec3)" },
    id = { "app.EffectID_Common", "getID(app.EffectID_Common.TYPE_ID_Fixed, app.EffectID_Common.CATEGORY_ID_Fixed, app.EffectID_Common.ELEMENT_ID_Fixed)" },
    loop = { "app.cEffectController", "playEffectLoop(app.EffectID_Common.ID, System.UInt64, via.GameObject, app.cEffectOverwriteParams)" },
    rate = { "via.effect.script.CreatedEffectContainer", "setExternParameter(System.String, System.Single)" },
    lists = { "soundlib.SoundContainer", "get_AllTriggerInfoListData()" },
    count = { "System.Collections.Generic.List`1<soundlib.SoundTriggerInfoListData>", "get_Count()" },
    list = { "System.Collections.Generic.List`1<soundlib.SoundTriggerInfoListData>", "get_Item(System.Int32)" },
    triggers = { "soundlib.SoundTriggerInfoListData", "get_TriggerInfoList()" },
    triggerID = { "soundlib.SoundTriggerInfo", "get_TriggerId()" },
    trigger = { "soundlib.SoundContainer", "trigger(System.UInt32, via.GameObject, via.GameObject, System.UInt32, System.Boolean, System.UInt32, via.simplewwise.CallbackType, System.Action`1<soundlib.SoundManager.RequestInfo>, System.Action`1<soundlib.SoundManager.RequestInfo>, System.Action`1<soundlib.SoundManager.RequestInfo>, System.Action`1<soundlib.SoundManager.RequestInfo>)" },
    states = { "soundlib.SoundSubManager`1<soundlib.SoundStateManager>", "get_Instance()" },
    state = { "soundlib.SoundStateManager", "setState(System.UInt32, System.UInt32)" },
}

local function method(owner, name)
    return assert(sdk.find_type_definition(owner):get_method(assert(name, owner)), owner)
end

local function pin(t, object)
    assert(object, "missing weather object")
    t.refs[#t.refs + 1] = refs.hold(object)
    return object
end

local function range(value, width)
    local result = ValueType.new(sdk.find_type_definition("via.Range"))
    result:set_field("s", value)
    result:set_field("r", width)
    return result
end

local function sample(t)
    t.clock:call(api.sample, range(4, 0.5), range(0, 0))
    local duration = t.clock:get_field("_TransitionSec")
    assert(duration >= 4 and duration <= 4.5 and t.clock:get_field("_DelaySec") == 0, "unexpected weather duration")
    return duration
end

local function inFade()
    local flow = sdk.get_managed_singleton("app.GameFlowManager")
    local jumper = flow:get_field("_GameJumper")
    local scene = jumper:get_field("_GameSceneTransition")
    assert(scene and scene:get_type_definition():is_a("app.cGameSceneTransition"), "invalid scene transition")

    if scene:get_field("_Phase") == 0 then
        return false
    end

    -- Beta 0x5bff1d also tests IsVisibleEventWhite, absent in the base game.
    local fade = sdk.get_managed_singleton("app.FadeManager")
    return fade:get_field("_FadeBit") & 0x4f8000 ~= 0
end

local function soundContainer(actor)
    local emitter = assert(actor:call(api.component, sdk.typeof("app.SoundEnemyContainer")), "no enemy sound container")
    local lists = emitter:call(api.lists)
    local start, stop = false, false

    for i = 0, lists and lists:call(api.count) - 1 or -1 do
        local rows = lists:call(api.list, i):call(api.triggers)
        for j = 0, rows and arrays.length(rows) - 1 or -1 do
            local id = arrays.entry(rows, j):call(api.triggerID) & 0xffffffff
            start = start or id == START
            stop = stop or id == STOP
            if start and stop then
                return emitter
            end
        end
    end

    error("EnvUnique_Em0027 trigger list unavailable")
end

local function state(t, group, value)
    if group then
        assert(group == GROUP and t.group == group, "missing ambient state")
        local manager = method(STATE, api.states):call(nil)
        if manager then
            manager:call(api.state, group, value)
        end
    end
end

local function play(t, id, key, object, params, rate)
    local created = t.controller:call(api.loop, t.ids[id], key, object, params)
    if created then
        created:call(api.rate, "WeatherRate", rate)
    end
end

local function effects(t, camera, dragon)
    local eye, world, rate = weather.effects(t.weather)
    if eye then
        play(t, eye, 0, camera, nil, rate)
    end

    if world then
        t.params:call(api.setPosition, dragon)
        play(t, world, 7 << 32, nil, t.params, rate)
    end
end

local function prepare(t, mission, stage, fixed, climate, actor, oem, ambientGroup)
    assert(not active and mission == 810001 and stage == 2 and fixed == 18117 and climate == 1961958400, "wrong quest or climate")
    assert(ambientGroup == GROUP, "missing Teostra Init state")
    assert(actor and oem and actor:get_address() ~= oem:get_address(), "missing private weather object")
    assert(oem:call(api.component, sdk.typeof("via.effect.script.ObjectEffectManager2")), "missing weather provider")
    local emitter = soundContainer(actor)

    t.actor, t.sound, t.group = pin(t, actor), pin(t, emitter), ambientGroup
    t.oem = pin(t, oem)
    local id = method("app.EffectID_Common", api.id)

    t.ids = {
        [50] = assert(id:call(nil, 6, 16, 50)),
        [49] = assert(id:call(nil, 6, 16, 49)),
    }

    t.clock = pin(t, sdk.create_instance("app.EnvironmentUtil.cTransitionRate"))
    t.sample = function() return sample(t) end
    t.weather = weather.new(t.sample())
    t.params = pin(t, sdk.create_instance("app.cEffectOverwriteParams"))
    t.params:call(api.params)
    t.controller = pin(t, sdk.create_instance("app.cEffectController"))
    t.controller:call(api.controller, t.oem)
    t.position = { x = 0, y = 0, z = 0 }
    active = t
end

function host.release(t)
    if not t or not t.refs then
        return
    end

    if active == t then
        active = nil
    end

    if t.weather then
        core.guard("Teostra ambient exit", state, t, weather.destroy(t.weather))
    end

    if t.controller then
        core.guard("Teostra effects", function() t.controller:call(api.destroy) end)
    end

    for i = #t.refs, 1, -1 do
        refs.drop(t.refs[i])
    end

    t.refs = nil
end

function host.prepare(...)
    local t = { refs = {} }
    local ok, reason = pcall(prepare, t, ...)
    if not ok then
        host.release(t)
        return nil, reason
    end

    return t
end

-- 0x133d50c tests the registered dragon, independently of the camera's blend.
function host.inZone(position)
    local t = active
    return t ~= nil and not t.failure and t.weather.active and weather.inZone(t.position, position)
end

local function update(t, player, dead)
    local paused = sdk.get_managed_singleton("app.PauseManager")
    if paused:call(api.paused) then
        return
    end

    local camera = sdk.get_managed_singleton("app.CameraManager")
    local environment = sdk.get_managed_singleton("app.EnvironmentManager")
    local eye = camera:call(api.info):get_field("_EyePos")
    local target = camera:call(api.camera, 0):call(api.object)
    local actor = t.actor:call(api.transform)
    local dragon = actor:call(api.position)
    t.position = dragon
    local hunter = player and player:call(api.transform):call(api.position)
    weather.update(t.weather, eye, dragon, environment:call(api.elapsed), dead, inFade(), t.sample)
    effects(t, target, dragon)

    local trigger, group, value = weather.sound(t.weather, hunter, dragon, actor:call(api.delta) / 60, dead)
    if trigger then
        t.sound:call(api.trigger, trigger, t.actor, nil, 0xffffffff, false, 0, 1, nil, nil, nil, nil)
    end

    state(t, group, value)
end

function host.update(t, player, dead)
    if not t or active ~= t or t.failure then
        return nil, t and t.failure or "inactive weather"
    end

    local ok, reason = pcall(update, t, player, dead)
    if not ok then
        t.failure = reason
        return nil, reason
    end

    return true
end

return host
