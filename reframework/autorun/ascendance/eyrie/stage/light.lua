local core = require("ascendance.core")
local refs = require("ascendance.eyrie.refs")
local light = require("ascendance.eyrie.data.eyrie").light
local M = {}

local HOST = core.enum("app.FieldDef.STAGE", "ST405")
local INVALID = core.enum("app.FieldDef.STAGE", "INVALID")
local NORMAL = core.enum("app.cEnvBABUpdater_MaterialParam.TIME_STATE", "NORMAL")
local OVERRIDE_ALL = core.enum("app.WindDirectional", "OVERRIDE_ALL")
local CUTSCENE = core.enum("app.PostEffectDef.Layer", "CUTSCENE")
local ROOT = "Ascendance/Skybound/"
-- getTimeChangeEnvironment reads up to 20 later phases (0x90dd1ed).
local FORECASTS = 20

local RECORD = {
    phases = "_Environments", durations = "_AllTimes", remaining = "_RemainingTime",
    phase = "_EnvirionmentType", total = "_AllTime",
}

local API = core.api {
    settings = { "app.VariousDataManager", "get_Setting()" },
    effect_data = { "ace.cInstanceGuidArray`1<ace.user_data.PostEffectSceneBank.cEffectHolder>", "get_DataArray()" },
    effect_param = { "ace.user_data.PostEffectSceneBank.cEffectHolder", "get_Param()" },
    ev = { "ace.PostEffect.cExposureParam", "get_EV()" },
    dynamic = { "ace.PostEffect.cExposureParam", "get_IsDynamicEV()" },
    exposure = { "ace.PostEffect.cController`1<ace.PostEffect.cExposureParam>", "requestParam(ace.PostEffectDef.LAYER, ace.PostEffect.cEffectParamBase, ace.PostEffect.cInterpolationParam, ace.PostEffect.cInterpolationParam)" },
    local_exposure = { "ace.PostEffect.cController`1<ace.PostEffect.cLocalExposureParam>", "requestParam(ace.PostEffectDef.LAYER, ace.PostEffect.cEffectParamBase, ace.PostEffect.cInterpolationParam, ace.PostEffect.cInterpolationParam)" },
    update = { "app.LightControlZoneManager", "update()" },
    refresh = { "app.LightControlZoneManager", "needUpdateTimelineCheck(System.Collections.Generic.Dictionary`2<System.UInt32,System.Single>)" },
    section = { "app.cLightSectionParam", "update()" },
    weather_hud = { "app.GUI020009", "updateEnvironmentTypeInfo()" },
    slider = { "app.GUI060102PartsForcastSummary", "initEnvSlider(app.FieldDef.STAGE)" },
    ruin = { "app.GUI060102PartsForcastSummary", "setupEnvSlider_RuinStart()" },
    abnormal = { "app.GUI060102PartsForcastSummary", "setupEnvSlider_AbnormalStart()" },
    fertility = { "app.GUI060102PartsForcastSummary", "setupEnvSlider_FertilityStart()" },
    slider_value = { "ace.cGUIParamFloat", "setValue(System.Single)" },
    environment = { "app.EnvironmentManager", "updateEnvironment(app.EnvironmentManager.MULTIPLAY_TYPE)" },
    stopped = { "app.EnvironmentManager", "get_IsStop()" },
    clock = { "app.EnvironmentManager", "getGameCount(System.UInt32)" },
    frame = { "app.EnvironmentManager", "calcTime2GameCount(System.Int32, System.Int32, System.Int32)" },
    zone = { "app.EnvironmentManager", "calcurateTimeZone(System.Single)" },
    init_clock = { "app.cGameCountData_Override", ".ctor()" },
    empty_clock = { "app.cGameCountData_Override", "get_IsEmpty()" },
    set_empty = { "app.cGameCountData_Override", "set_IsEmpty(System.Boolean)" },
    set_count = { "app.cGameCountData_Override", "set_Count(System.Single)" },
    get_count = { "app.cGameCountData_Override", "get_Count()" },
    delta = { "app.EnvironmentManager", "get_ElapsedEnvForcastSeconds()" },
    updater = { "app.EnvironmentManager", "get_BABUpdater()" },
    stride = { "app.user_data.EnvMaterialParamData", "get_VariationSize()" },
    copy = { "System.Array", "Copy(System.Array, System.Array, System.Int32)" },
    clear = { "System.Array", "Clear(System.Array, System.Int32, System.Int32)" },
    winds = { "app.WindManager", "get_WindGlobalAnimationData()" },
    set_winds = { "app.WindManager", "set_WindGlobalAnimationData(app.user_data.WindGlobalAnimationData)" },
    direction = { "app.WindManager", "get_WindDirectional()" },
    animation = { "app.WindManager", "get_AnimationCtrl()" },
    wind = { "app.WindDirectional", "update()" },
    scale = { "ace.WindManagerBase", "get_GlobalWindScale()" },
    context = { "app.CharacterBase", "get_CharaContext()" },
    field = { "app.cCharacterContext", "get_FieldAreaInfo()" },
    area = { "app.cFieldAreaInfo", "get_MapAreaNumSafety()" },
    emit_count = { "System.Collections.Generic.List`1<app.EnvironmentEffectController.EmitController>", "get_Count()" },
    emit = { "System.Collections.Generic.List`1<app.EnvironmentEffectController.EmitController>", "get_Item(System.Int32)" },
    weather = { "ace.LightController", "setWeatherBlendGroup()" },
    clouds = { "app.CloudScape2ParamTransition", "getEnvData(System.String, app.CloudScape2ParamTransition.cData_Base, System.Single)" },
    gi = { "app.DPGIParamTransition.cContainer", "getEnvData(System.String, app.DPGIParamTransition.cChangeData_Base, System.Single)" },
    enabled = { "via.render.Atmosphere2", "get_Enabled()" },
    height = { "via.render.Atmosphere2", "get_AtmosHeight()" },
    texture = { "via.render.Atmosphere2", "get_BlendingTexture()" },
    set_texture = { "via.render.Atmosphere2", "set_BlendingTexture(via.render.TextureResourceHolder)" },
    texture_path = { "via.ResourceHolder", "get_ResourcePath()" },
    blend_exposure = { "via.render.Atmosphere2", "get_BlendingTextureExposure()" },
    set_blend_exposure = { "via.render.Atmosphere2", "set_BlendingTextureExposure(System.Single)" },
    blend_alpha = { "via.render.Atmosphere2", "get_BlendingTextureAlphaScale()" },
    set_blend_alpha = { "via.render.Atmosphere2", "set_BlendingTextureAlphaScale(System.Single)" },
    altitude = { "via.render.Atmosphere2", "get_SunAltitude()" },
    set_altitude = { "via.render.Atmosphere2", "set_SunAltitude(System.Single)" },
    sun_size = { "via.render.Atmosphere2", "get_SunSize()" },
    set_sun_size = { "via.render.Atmosphere2", "set_SunSize(System.Single)" },
    luminance = { "via.render.Atmosphere2", "get_SunLuminance()" },
    set_luminance = { "via.render.Atmosphere2", "set_SunLuminance(System.Single)" },
    azimuth = { "via.render.Atmosphere2", "get_SunAzimuth()" },
    set_azimuth = { "via.render.Atmosphere2", "set_SunAzimuth(System.Single)" },
    offset = { "via.render.Atmosphere2", "get_IBLHeightOffset()" },
    set_offset = { "via.render.Atmosphere2", "set_IBLHeightOffset(System.Single)" },
    brief = { "via.render.Cloudscape2", "get_UseBriefAp()" },
    set_brief = { "via.render.Cloudscape2", "set_UseBriefAp(System.Boolean)" },
    shadows = { "via.render.DirectionalLight", "get_AllowTranslucentShadows()" },
    set_shadows = { "via.render.DirectionalLight", "set_AllowTranslucentShadows(System.Boolean)" },
    probe = { "via.render.DynamicProbeGI", "get_TransparentProbeSphericalFibonacciDirection()" },
    set_probe = { "via.render.DynamicProbeGI", "set_TransparentProbeSphericalFibonacciDirection(System.Boolean)" },
    timeline = { "ace.LightController", "get_CachedTimelineBlend()" },
    groups = { "via.timeline.TimelineBlend", "getBlendGroupCount()" },
    group = { "via.timeline.TimelineBlend", "getBlendGroup(System.UInt32)" },
    name = { "via.timeline.TimelineBlendGroup", "get_UnicodeNameHash()" },
    read = { "via.timeline.TimelineBlendGroup", "get_BlendRate()" },
    write = { "via.timeline.TimelineBlendGroup", "set_BlendRate(System.Single)" },
    count = { "System.Collections.Generic.List`1<app.LightBlendLayer>", "get_Count()" },
    register = { "app.LightControlZoneManager", "registerZone(app.LightBlendLayer)" },
    camera = { "app.CameraManager", "get_PlCameraAccess()" },
    water = { "app.cPlayerCameraAccessor", "get_IsInWater()" },
    battle = { "app.cPlayerCameraAccessor", "get_IsInWaterEx()" },
    scene = { "via.SceneManager", "get_CurrentScene()" },
    find = { "via.Scene", "findGameObject(System.Guid)" },
    move = { "via.Transform", "set_Position(via.vec3)" },
    setup = { "app.cEffectController", ".ctor(via.GameObject)" },
    play = { "app.cEffectController", "playEffect(app.EffectID_Common.ID, via.GameObject, app.cEffectOverwriteParams)" },
    parameter = { "via.effect.script.CreatedEffectContainer", "setExternParameter(System.String, System.Single)" },
    finish = { "via.effect.script.CreatedEffectContainer", "finishAll()" },
    kill = { "via.effect.script.CreatedEffectContainer", "killAll()" },
    seconds = { "via.Application", "get_ElapsedSecond()" },
    folder = { "via.GameObject", "get_Folder()" },
    ready = { "via.Folder", "get_Valid()" },
    draw = { "via.Folder", "get_DrawSelf()" },
    set_draw = { "via.Folder", "set_DrawSelf(System.Boolean)" },
    tick = { "via.Folder", "get_UpdateSelf()" },
    set_tick = { "via.Folder", "set_UpdateSelf(System.Boolean)" },
    material = { "via.render.VolumeDecal", "get_MaterialController()" },
    index = { "via.render.SingleClusterMaterialController", "getMaterialVariableIndex(System.UInt32)" },
    variables = { "via.render.SingleClusterMaterialController", "get_MaterialVariableNum()" },
    color = { "via.render.SingleClusterMaterialController", "getMaterialFloat4(System.UInt32)" },
    set_color = { "via.render.SingleClusterMaterialController", "setMaterialFloat4(System.UInt32, via.Float4)" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    valid = { "via.Component", "get_Valid()" },
    intensity = { "via.relib.light.ReLibVFogBehavior", "set_ExternalLightIntensityRate(System.Single)" },
    emission = { "via.relib.light.ReLibVFogBehavior", "set_ExternalEmissionStrengthRate(System.Single)" },
}

local travel, active, forecast, preview, title_buffer
local sliders = { API.ruin, API.abnormal, API.fertility }
local layers, fog, sky = {}, {}, {}
local switches, contacts = {}, {}
local wind = light.wind
local storm = light.tornado
local emitter = storm.emitter

local function hunter()
    local players = sdk.get_managed_singleton("app.PlayerManager")
    local player = players and players:call(core.API.master)
    return player and player:call(core.API.info_character)
end

local function hold(value, state)
    return refs.hold(state or forecast, value)
end

local release = refs.release

local function refresh_materials(updater)
    updater:set_field("_BeforeStage", INVALID)
    updater:set_field("_TimeState", NORMAL)
    updater:set_field("_IsDerty", true)
end

-- The base game sizes the buffer once (0x90d9721). Keep its full stride and allocation.
local function set_materials(state)
    local manager = sdk.get_managed_singleton("app.EnvironmentManager")
    local bab = manager and manager:call(API.updater)
    local updater = bab and bab:get_field("_MaterialParamUpdater")
    local data = updater and updater:get_field("_Data")
    local buffer = updater and updater:get_field("_BABValBuffer")
    if not data or not buffer then
        return
    end

    local stride = data:call(API.stride)
    local count = updater:get_field("_BufferLength")
    assert(count > light.last_slot * stride and (not state.materials or stride == state.materials:call(API.stride)))
    local copy = hold(refs.array("System.Single", count), state)
    local array = sdk.find_type_definition("System.Array")
    array:get_method(API.copy):call(nil, buffer, copy, count)
    array:get_method(API.clear):call(nil, copy, 1 + (light.first_slot - 1) * stride, (light.last_slot - light.first_slot + 1) * stride)
    state.updater = hold(updater, state)
    state.old_buffer = hold(buffer, state)
    state.buffer = copy
    updater:set_field("_BABValBuffer", copy)

    if state.materials then
        state.old_materials = hold(data, state)
        updater:set_field("_Data", state.materials)
        refresh_materials(updater)
    else
        updater:set_field("_IsDerty", true)
    end
end

local function restore_materials(state)
    local updater = state.updater
    if not updater then
        return
    end

    if core.same(updater:get_field("_BABValBuffer"), state.buffer) then
        updater:set_field("_BABValBuffer", state.old_buffer)
        updater:set_field("_IsDerty", true)
    end

    if state.materials and core.same(updater:get_field("_Data"), state.materials) then
        updater:set_field("_Data", state.old_materials)
        refresh_materials(updater)
    end
end

local function set_winds()
    local manager = sdk.get_managed_singleton("app.WindManager")
    local original = manager and manager:call(API.winds)
    if original then
        forecast.old_winds = hold(original)
        manager:call(API.set_winds, forecast.winds)
    end
end

local function restore_winds()
    local manager = forecast.old_winds and sdk.get_managed_singleton("app.WindManager")
    if manager and core.same(manager:call(API.winds), forecast.winds) then
        manager:call(API.set_winds, forecast.old_winds)
    end
end

local function set_time(state, phase, elapsed)
    local total = light.forecast.durations[phase + 1]
    state.phase = phase
    state.total = total
    state.elapsed = elapsed
    state.remaining = total - elapsed
end

local function start_time(state)
    local first = light.forecast.first
    set_time(state, first, light.forecast.transitions[first + 1])
end

-- getOtherEnvironmentInfo (0x90de360) answers every forecast lookup of ST405 from this private record.
-- Only awakeGA (0x90db394) writes it. The six getters derive their rates from it.
local function start_record(state)
    local manager = sdk.get_managed_singleton("app.EnvironmentManager")
    local base = manager:get_type_definition():get_field("_ST405Info"):get_offset_from_base()
    local info = sdk.find_type_definition("app.EnvironmentManager.ENVIRONMENT_INFO")
    local record = { manager = hold(manager, state) }

    for key, name in pairs(RECORD) do
        record[key] = base + info:get_field(name):get_offset_from_fieldptr()
    end

    record.old = {
        phase = manager:read_dword(record.phase),
        total = manager:read_float(record.total),
        remaining = manager:read_float(record.remaining),
        phases = manager:read_qword(record.phases),
        durations = manager:read_qword(record.durations),
    }

    record.next_phases = hold(refs.array("app.EnvironmentType.ENVIRONMENT", FORECASTS), state)
    record.next_durations = hold(refs.array("System.Single", FORECASTS), state)
    state.record = record
end

local function write_record(state)
    local record = state.record
    local manager = record.manager

    if not record.current then
        -- The record owns a reference of its own while it points at the arrays.
        record.next_phases:add_ref()
        record.next_durations:add_ref()
    end

    if record.current ~= state.phase then
        local durations = light.forecast.durations

        for i = 0, FORECASTS - 1 do
            local phase = (state.phase + i + 1) % #durations
            record.next_phases:write_dword(0x20 + 4 * i, phase)
            record.next_durations:write_float(0x20 + 4 * i, durations[phase + 1])
        end

        manager:write_dword(record.phase, state.phase)
        manager:write_float(record.total, state.total)
        manager:write_qword(record.phases, record.next_phases:get_address())
        manager:write_qword(record.durations, record.next_durations:get_address())
        record.current = state.phase
    end

    manager:write_float(record.remaining, state.remaining)
end

local function end_record(state)
    local record = state.record
    if record and record.current then
        local manager, old = record.manager, record.old
        manager:write_qword(record.phases, old.phases)
        manager:write_qword(record.durations, old.durations)
        manager:write_dword(record.phase, old.phase)
        manager:write_float(record.total, old.total)
        manager:write_float(record.remaining, old.remaining)
        record.next_phases:release()
        record.next_durations:release()
        record.current = nil
    end
end

-- ms810000 sets an unfixed 08:00 quest clock (setupMissionStartTimeData, 0x72bcf20).
local function first_frame(manager)
    return manager:call(API.frame, 8, 0, 0)
end

local function start_clock(state)
    local manager = sdk.get_managed_singleton("app.EnvironmentManager")
    local old = manager and manager:get_field("_QuestTime")
    if not old or not old:call(API.empty_clock) then
        return
    end

    local clock = hold(sdk.create_instance("app.cGameCountData_Override"), state)
    clock:call(API.init_clock)
    clock:call(API.set_count, state.frame or first_frame(manager))
    clock:call(API.set_empty, false)
    clock:set_field("_IsNeedSendPacket", false)
    state.old_clock, state.clock = hold(old, state), clock
    manager:set_field("_QuestTime", clock)
end

local function end_clock(state)
    local manager = sdk.get_managed_singleton("app.EnvironmentManager")
    if manager and state.clock and core.same(manager:get_field("_QuestTime"), state.clock) then
        manager:set_field("_QuestTime", state.old_clock)
    end
end

function M.overview(show)
    preview = nil

    if show then
        preview = {}
        start_time(preview)
    end
end

function M.map_time()
    if preview and not active and core.cfg.enabled then
        if not preview.frame then
            local manager = sdk.get_managed_singleton("app.EnvironmentManager")
            preview.frame = first_frame(manager)
            preview.zone = manager:call(API.zone, preview.frame)
        end

        return preview
    end
end

function M.rest(phase, frame)
    local next_visit = {}

    if frame >= 0 then
        next_visit.frame = frame
    elseif forecast and forecast.clock then
        next_visit.frame = forecast.clock:call(API.get_count)
    end

    -- FacilityManager.executeChangeTime requests a full transition (0x43edfe6).
    if light.forecast.durations[phase + 1] then
        next_visit.phase = phase
        next_visit.elapsed = light.forecast.transitions[phase + 1]
    elseif forecast then
        next_visit.phase, next_visit.elapsed = forecast.phase, forecast.elapsed
        next_visit.fade, next_visit.finishing = forecast.fade, forecast.finishing
    end

    return next_visit
end

local function current()
    if core.cfg.enabled then
        return forecast and travel.active() and forecast or preview
    end
end

function M.map_phase()
    local state = current()
    return state and state.phase or light.forecast.first
end

local function advance(args)
    local manager = sdk.to_managed_object(args[2])

    -- ms810000 fixes its weather.
    if manager:call(API.stopped) or travel.hunting() then
        return
    end

    local delta = manager:call(API.delta)
    if delta < forecast.remaining then
        set_time(forecast, forecast.phase, forecast.elapsed + delta)
    else
        -- updateCore takes the next full duration (beta 0x568e4ed).
        forecast.fade = forecast.blend
        forecast.finishing = forecast.phase == light.forecast.abnormal
        set_time(forecast, (forecast.phase + 1) % #light.forecast.durations, 0)
    end
end

-- initEnvSlider measures the next hour in whole percentages (beta 0x999ddb6).
local function percent(seconds)
    return math.ceil(seconds / 60 / 60 * 100)
end

local function fill_slider(panel, state)
    local times = panel:get_field("_EnvAllTimes")
    local durations = light.forecast.durations

    if state == preview then
        panel:get_field("_EnvAllPos"):call(API.slider_value, percent(state.elapsed))
        panel:get_field("_EnvFertility00Pos"):call(API.slider_value, 0)
        panel:get_field("_EnvFertility00Scale"):call(API.slider_value, percent(state.total))
    end

    for i = 0, refs.length(times) - 1 do
        times:write_float(0x20 + 4 * i, durations[(state.phase + i + 1) % #durations + 1])
    end

    panel:call(sliders[state.phase + 1])
end

local function install_slider()
    local parts = sdk.find_type_definition("app.GUI060102PartsForcastSummary")
    sdk.hook(parts:get_method(API.slider), function(args)
        if current() and sdk.to_int64(args[3]) & 0xffffffff == HOST then
            thread.get_hook_storage().panel = sdk.to_managed_object(args[2])
        end
    end, function(result)

        local state = current()
        local panel = state and thread.get_hook_storage().panel
        if panel then
            core.guard("Eyrie forecast bars", fill_slider, panel, state)
        end

        return result
    end)
end

local function storm_distance(x, z)
    local radius = storm.stop
    local progress = 1

    if forecast.phase == light.forecast.abnormal then
        local t = (forecast.elapsed - storm.wait) / storm.duration
        if t <= 0 then
            return
        end

        progress = math.min(t, 1)
        radius = storm.start + (storm.stop - storm.start) * progress
    elseif not forecast.finishing or forecast.elapsed >= storm.fade then
        return
    end

    local dx, dz = x - storm.x, z - storm.z
    return math.sqrt(dx * dx + dz * dz) - radius, radius, progress
end

local function interpolate(curve, d)
    local left = curve[1]
    if d <= left[1] then
        return left[2]
    end

    for i = 2, #curve do
        local right = curve[i]
        if d <= right[1] then
            return left[2] + (right[2] - left[2]) * (d - left[1]) / (right[1] - left[1])
        end

        left = right
    end

    return left[2]
end

local function tornado(d)
    if not d then
        return 0
    end

    if forecast.finishing then
        return math.min(forecast.fade, 1 - forecast.elapsed / storm.fade)
    end

    return d < storm.radius and interpolate(storm.curve, d) or 0
end

-- updateWindAreaOverride takes precedence over Tornado.executeVisibleData (beta 0x1bf734b).
local function override_wind(manager)
    local character = hunter()
    local context = character and character:call(API.context)
    local field = context and context:call(API.field)
    if field and field:call(API.area) == wind.area then
        return forecast.area_wind, OVERRIDE_ALL
    end

    local d = forecast.distance
    if not d or d >= storm.radius then
        return
    end

    local animation = manager:call(API.animation)
    local base = animation and animation:get_field("_WindSettingNow")
    if not base then
        return
    end

    local t = forecast.finishing and 1 - forecast.elapsed / storm.fade or (d - wind.start) / (wind.stop - wind.start)
    t = math.max(0, math.min(t, 1))
    local setting = forecast.storm_wind

    for key, value in pairs(wind.values) do
        local from = base:get_field(key)
        setting:set_field(key, from + (value - from) * t)
    end

    return setting, wind.mask
end

local function begin_wind(args)
    local manager = sdk.get_managed_singleton("app.WindManager")
    local direction = sdk.to_managed_object(args[2])
    if not manager or not core.same(direction, manager:call(API.direction)) then
        return
    end

    local setting, flags = override_wind(manager)
    local params = setting and direction:get_field("_OverrideParams")
    if params then
        local saved = thread.get_hook_storage()
        saved.params = params:add_ref()
        saved.direction = direction
        direction:set_field("_OverrideParams", setting)
        direction:set_field("_OverrideFlag", flags)
    end
end

local function end_wind(saved)
    saved.direction:set_field("_OverrideParams", saved.params)
    saved.params:release()
end

local function weather_groups(timeline)
    if not timeline or timeline:call(API.groups) ~= #storm.groups then
        return
    end

    local groups = {}

    for i, hash in ipairs(storm.groups) do
        local group = timeline:call(API.group, i - 1)
        if not group or group:call(API.name) & 0xffffffff ~= hash then
            return
        end

        groups[i] = group
    end

    return groups
end

-- Beta 0x59997 reserves the junction weight before blending in the tornado.
local function set_weather(controller)
    local groups = weather_groups(controller:call(API.timeline))
    if not groups then
        return
    end

    local weight = forecast.blend
    groups[4]:call(API.write, weight * (1 - groups[5]:call(API.read)))

    if weight > 0 then
        for i = 1, 3 do
            groups[i]:call(API.write, groups[i]:call(API.read) * (1 - weight))
        end
    end
end

local function cloud_transition()
    local data = light.sky.transition
    local kind = "app.CloudScape2ParamTransition.cEnvChangeData"
    local name = hold(sdk.create_managed_string(data.name))
    local change = hold(sdk.create_instance(kind, true))
    change:set_field("_BlendGroupName", name)
    change:set_field("_TemporalBlendVal", data.temporal)
    change:set_field("_FadeInTime", data.fade_in)
    change:set_field("_FadeOutTime", data.fade_out)
    change:set_field("TargetBlendGroupIndex", 3)

    local list = hold(refs.array(kind, 1))
    list:call("Set", 0, change)
    forecast.clouds = { name = name, list = list }
end

-- Beta setCurrentWeather (0x5a167) selects Tornado after Junction.
local function begin_transition(args, clouds)
    local controller = sdk.to_managed_object(args[2])
    local groups = weather_groups(controller:get_field("_TimeLineBlend"))
    if not groups or groups[5]:call(API.read) > 0 or groups[4]:call(API.read) <= 0 then
        return
    end

    if not forecast.clouds then
        cloud_transition()
    end

    -- ST106 LightDev already carries the GI transition. CommonSky only has the base cloud groups.
    if clouds then
        local saved = thread.get_hook_storage()
        saved.groups = controller:get_field("_EnvChangeDatas"):add_ref()
        saved.controller = controller
        controller:set_field("_EnvChangeDatas", forecast.clouds.list)
    end

    args[3] = sdk.to_ptr(forecast.clouds.name:get_address())
end

local function end_clouds(saved)
    saved.controller:set_field("_EnvChangeDatas", saved.groups)
    saved.groups:release()
end

local function register(manager, hash, rate)
    local layer = layers[hash]
    if not layer then
        layer = sdk.create_instance("app.LightBlendLayer", true):add_ref()
        layer:set_field("_ZoneNameHash", hash)
        layers[hash] = layer
    end

    layer:set_field("_Rate", rate)
    manager:call(API.register, layer)
end

local function dot(v, x, y, z)
    return v[1] * x + v[2] * y + v[3] * z
end

-- The smallest containing box wins (beta 0x5470300).
local function blend(manager, px, py, pz)
    for _, box in ipairs(light.boxes) do
        local x, y, z = px - box.center[1], py - box.center[2], pz - box.center[3]
        local h = box.half
        if math.abs(dot(box.x, x, y, z)) <= h[1] and math.abs(dot(box.y, x, y, z)) <= h[2]
            and math.abs(dot(box.z, x, y, z)) <= h[3] then
            local rate = 1

            if box.source then
                local along = box.down and -dot(box.y, x, y, z) / h[2] or dot(box.z, x, y, z) / h[3]
                rate = math.max(0, math.min(1, ((along + 1) / 2 - box.start) / (box.stop - box.start)))
                register(manager, box.source, 1 - rate)
            end

            register(manager, box.dest, rate)
            return
        end
    end
end

local function distance_squared(p, x, y, z)
    local dx, dy, dz = p[1] - x, p[2] - y, p[3] - z
    return dx * dx + dy * dy + dz * dz
end

-- PointedSpace SINGLE uses the nearest point and its nearest linked neighbour.
local function point_pair(points, radius, x, y, z)
    local p, nearest = nil, math.huge

    for _, point in ipairs(points) do
        local d = distance_squared(point, x, y, z)
        if d < nearest then
            p, nearest = point, d
        end
    end

    if nearest > radius * radius then
        return
    end

    local q
    nearest = math.huge

    for i = 5, #p do
        local point = points[p[i]]
        local d = distance_squared(point, x, y, z)
        if d < nearest then
            q, nearest = point, d
        end
    end

    if not q or p[4] == q[4] then
        return p[4], nil, 0
    end

    local dx, dy, dz = q[1] - p[1], q[2] - p[2], q[3] - p[3]
    local projection = (x - p[1]) * dx + (y - p[2]) * dy + (z - p[3]) * dz
    return p[4], q[4], math.max(0, projection / (dx * dx + dy * dy + dz * dz))
end

local function current_scene()
    return sdk.find_type_definition("via.SceneManager"):get_method(API.scene):call(nil)
end

local function find(scene, key)
    local guid = ValueType.new(sdk.find_type_definition("System.Guid"))

    for i = 1, 4 do
        guid:write_dword((i - 1) * 4, key[i])
    end

    return scene:call(API.find, guid)
end

local function finish_loop(state, key, method)
    local effect = state.loops[key]
    if effect then
        state.loops[key] = nil
        core.guard("Eyrie stop tornado", effect.call, effect, method)
        effect:release()
    end
end

local function clear_storm(method)
    local state = forecast.storm
    if state then
        for key in pairs(emitter.loops) do
            finish_loop(state, key, method)
        end

        forecast.storm = nil

        if state.transform:call(API.valid) then
            state.transform:call(API.move, state.original)
        end
    end
end

local function begin_storm()
    local scene = current_scene()
    local obj = scene and find(scene, emitter.guid)
    local manager = obj and obj:call(API.component, sdk.typeof("via.effect.script.ObjectEffectManager2"))
    local transform = manager and manager:call(API.valid) and obj:call(core.API.object_transform)
    if not transform then
        return
    end

    local controller = hold(sdk.create_instance("app.cEffectController", true))
    controller:call(API.setup, obj)

    local state = {
        controller = controller,
        transform = hold(transform),
        original = transform:call(core.API.transform_position),
        loops = {},
        params = { RotateY = 0, InnerRate = 0 },
    }

    transform:call(API.move, Vector3f.new(storm.x, storm.y, storm.z))
    forecast.storm = state
    return state
end

local function play_loop(state, key, player)
    if not state.loops[key] then
        local effect = state.controller:call(API.play, emitter.loops[key].id, player, nil)
        if effect then
            state.loops[key] = effect:add_ref()
            return effect
        end
    end
end

-- Tornado.calcRotY measures the horizontal direction from the center to the hunter.
local function rotation(at, previous)
    local dx, dz = at.x - storm.x, at.z - storm.z
    local length2 = dx * dx + dz * dz
    if length2 < emitter.epsilon then
        return previous
    end

    local angle = dz < emitter.opposite * math.sqrt(length2) and -math.pi or math.atan(dx, dz)
    return angle * emitter.degrees
end

local function update_storm(character, at)
    if not forecast.distance then
        clear_storm(API.finish)
        return
    end

    local state = forecast.storm
    if state and not state.transform:call(API.valid) then
        clear_storm(API.kill)
        state = nil
    end

    state = state or begin_storm()
    if not state then
        return
    end

    local params = state.params

    if forecast.finishing then
        local effect = play_loop(state, "finish", character:call(core.API.character_object))
        if effect then
            local manager = sdk.get_managed_singleton("app.EnvironmentManager")
            effect:call(API.parameter, "Time", manager:call(API.clock, emitter.clock) / emitter.divisor)
        end

        params.Fin_Opacity = 1 - forecast.elapsed / storm.fade
    else
        -- playEffect reissues missing loops. onProgressEnd finishes the two entry effects.
        play_loop(state, "enter")
        play_loop(state, "inside")
        play_loop(state, "outside")

        if forecast.progress >= 1 and params.Progress ~= forecast.progress then
            finish_loop(state, "outside", API.finish)
            finish_loop(state, "enter", API.finish)
        end

        local hit = forecast.distance < storm.radius
        params.RotateY = hit and rotation(at, params.RotateY) or 0
        params.InnerRate = hit and interpolate(storm.inner, forecast.distance) or 0
        params.Fin_Opacity = 1
    end

    local p, q, t = point_pair(emitter.edge, emitter.search, at.x, at.y, at.z)
    params.Edge_Opacity = q and p + (q - p) * t or p or 1
    params.Opacity_Wind = sdk.get_managed_singleton("app.WindManager"):call(API.scale)
    params.WeatherRate = forecast.blend
    params.Radius = forecast.radius
    params.Progress = forecast.progress

    for key, effect in pairs(state.loops) do
        for _, name in ipairs(emitter.loops[key].args) do
            effect:call(API.parameter, name, params[name])
        end
    end
end

local function bind_effect(scene, key)
    local object = find(scene, key)
    local controller = object and object:call(API.component, sdk.typeof("app.EnvironmentEffectController"))
    local list = controller and controller:call(API.valid) and controller:get_field("_ControllerList")
    local effect = list and list:call(API.emit_count) == 1 and list:call(API.emit, 0)
    local data = effect and effect:get_field("_Data")
    if data and data:get_field("SpeicalCondition") == storm.outside then
        return { controller = hold(controller), data = hold(data), weather = data:get_field("Weather") }
    end
end

-- IsHitAbnormal tests the outside of the shrinking circle (beta 0x512142).
local function tornado_effects(hidden)
    if forecast.hidden == hidden then
        return
    end

    forecast.hidden = nil
    local scene = hidden and current_scene()
    local ready = true

    for i, key in ipairs(storm.effects) do
        local entry = forecast.effects[i]
        if scene and (not entry or not entry.controller:call(API.valid)) then
            entry = bind_effect(scene, key)
            forecast.effects[i] = entry
        end

        if entry then
            -- EmitTimeData.checkRange rejects a zero weather mask before advancing its fade.
            entry.data:set_field("Weather", hidden and 0 or entry.weather)
        elseif hidden then
            ready = false
        end
    end

    if ready then
        forecast.hidden = hidden
    end
end

local function bind(scene, target)
    local object = find(scene, target.guid)
    local behavior = object and object:call(API.component, sdk.typeof("via.relib.light.ReLibVFogBehavior"))
    if behavior and behavior:call(API.valid) then
        return {
            intensity = behavior:get_field("_ExternalIntensityRate"),
            emission = behavior:get_field("_ExternalEmissionStrengthRate"),
            behavior = behavior:add_ref(),
        }
    end
end

local function apply_fog(entries, first, second, t)
    local scene

    for i, target in ipairs(light.targets) do
        local entry = entries[i]
        if entry and not entry.behavior:call(API.valid) then
            entry.behavior:release()
            entries[i], entry = nil, nil
        end

        if not entry then
            scene = scene or current_scene()
            entry = scene and bind(scene, target)
            entries[i] = entry
        end

        if entry then
            local rate = target.zone == first and 1 - t or target.zone == second and t or 0

            if target.inverse then
                rate = 1 - rate
            end

            if entry.rate ~= rate then
                entry.behavior:call(API.intensity, rate)
                entry.behavior:call(API.emission, rate)
                entry.rate = rate
            end
        end
    end
end

local function clear_fog(entries)
    for i, entry in pairs(entries) do
        local behavior = entry.behavior
        if behavior:call(API.valid) then
            behavior:call(API.intensity, entry.intensity)
            behavior:call(API.emission, entry.emission)
        end

        behavior:release()
        entries[i] = nil
    end
end

local sky_settings = {
    ["via.render.Cloudscape2"] = { API.brief, API.set_brief },
    ["via.render.DirectionalLight"] = { API.shadows, API.set_shadows },
    ["via.render.DynamicProbeGI"] = { API.probe, API.set_probe },
}

local function apply_sky(entries)
    local scene

    for i, target in ipairs(light.sky.targets) do
        local entry = entries[i]
        if entry and not entry.component:call(API.valid) then
            entry.component:release()
            entries[i], entry = nil, nil
        end

        if not entry then
            scene = scene or current_scene()
            local obj = scene and find(scene, target.guid)
            local component = obj and obj:call(API.component, sdk.typeof(target.kind))
            if component and component:call(API.valid) then
                local get, set = table.unpack(sky_settings[target.kind])
                local prior = component:call(get)
                entries[i] = { component = component:add_ref(), original = prior }

                if prior ~= target.value then
                    component:call(set, target.value)
                end
            end
        end
    end
end

local function clear_sky(entries)
    for i, entry in pairs(entries) do
        local component, target = entry.component, light.sky.targets[i]
        if entry.original ~= target.value and component:call(API.valid) then
            local get, set = table.unpack(sky_settings[target.kind])
            if component:call(get) == target.value then
                component:call(set, entry.original)
            end
        end

        component:release()
        entries[i] = nil
    end
end

local vista = light.sky.vista
local sky_properties = { "blend_exposure", "blend_alpha", "sun_size", "altitude", "luminance", "azimuth", "offset" }

-- SaveSelectSceneController.doStart reads the SaveSlotSelect scene from PostCommon.
local function title_exposure(args, state)
    local source = vista.exposure
    local current = sdk.to_managed_object(args[4])
    if not current or current:call(API.ev) ~= source.ev or current:call(API.dynamic) then
        return
    end

    if not state.exposure then
        local manager = sdk.get_managed_singleton("app.VariousDataManager")
        local settings = manager and manager:call(API.settings)
        local bank = settings and settings:get_field("_PostCommon")
        local effects = bank and bank:get_field("_Effects")
        local group = effects and source.slot < refs.length(effects) and refs.entry(effects, source.slot)
        local rows = group and group:call(API.effect_data)
        local holder = rows and source.index < refs.length(rows) and refs.entry(rows, source.index)
        local value = holder and holder:call(API.effect_param)
        if not value or not value:call(API.dynamic) then
            return
        end

        state.exposure = hold(value, state)
    end

    args[4] = sdk.to_ptr(state.exposure:get_address())
end

local function restore_vista(state)
    local sky = state.atmosphere
    if not state.original or not sky or not sky:call(API.valid) then
        return
    end

    for _, key in ipairs(sky_properties) do
        if sky:call(API[key]) == vista[key] then
            sky:call(API["set_" .. key], state.original[key])
        end
    end

    local current = sky:call(API.texture)
    if current and current:call(API.texture_path) == state.texture:call(API.texture_path) then
        sky:call(API.set_texture, state.original.texture)
    end
end

-- EVC2060 enables the outdoor atmosphere at frame 460 of cut 70 and throughout cut 71.
local function title_sky(state)
    local sky = state.atmosphere
    if not sky or not sky:call(API.valid) then
        local scene = current_scene()
        local obj = scene and find(scene, vista.guid)
        sky = obj and obj:call(API.component, sdk.typeof("via.render.Atmosphere2"))
        if not sky or not sky:call(API.valid) then
            return
        end

        state.atmosphere = hold(sky, state)
        state.original = nil
    end

    state.texture = state.texture or core.resource("via.render.TextureResource", vista.texture)

    if not sky:call(API.enabled) or sky:call(API.height) ~= vista.height then
        return
    end

    if not state.texture or state.original then
        return true
    end

    local prior = sky:call(API.texture)
    local original = { texture = prior and hold(prior, state) }

    for _, key in ipairs(sky_properties) do
        original[key] = sky:call(API[key])
    end

    state.original = original
    sky:call(API.set_texture, state.texture)

    for _, key in ipairs(sky_properties) do
        sky:call(API["set_" .. key], vista[key])
    end

    return true
end

local function clear_title()
    if title_buffer then
        core.guard("Eyrie title sky restore", restore_vista, title_buffer)
        core.guard("Eyrie title material restore", restore_materials, title_buffer)
        release(title_buffer)
        local owner = title_buffer.owner
        title_buffer = nil
        clear_fog(owner.fog)
        clear_sky(owner.sky)
    end
end

-- The title has no VFog point graph (beta 0x122a16, 0x280830).
function M.title_lighting(cache, show)
    if not show then
        if title_buffer and title_buffer.owner == cache then
            clear_title()
        end
    elseif not active and not forecast then
        -- EVC2060 has no current field. The beta leaves its private material slots empty (0x68a9ec).
        if not title_buffer or title_buffer.owner ~= cache then
            clear_title()
            title_buffer = { owner = cache, refs = {} }
        end

        if not title_buffer.updater then
            core.guard("Eyrie title materials", set_materials, title_buffer)
        end

        apply_fog(cache.fog)
        apply_sky(cache.sky)
        title_buffer.outside = title_sky(title_buffer)
        return title_buffer.outside
    end
end

local function contains(area, at)
    if at.y < area.bottom or at.y > area.top then
        return false
    end

    local previous = area.corners[#area.corners]

    for _, point in ipairs(area.corners) do
        local dx, dz = point[1] - previous[1], point[2] - previous[2]
        if dx * (at.z - previous[2]) < dz * (at.x - previous[1]) then
            return false
        end

        previous = point
    end

    return true
end

local function command(code)
    local index = math.abs(code)
    local entry = switches[index] or { decals = {} }
    switches[index] = entry
    entry.enabled = code > 0
    entry.alpha = entry.alpha or (entry.enabled and 0 or 1)
    entry.done = false
end

local function bind_decal(scene, key)
    local object = find(scene, key)
    local decal = object and object:call(API.component, sdk.typeof("via.render.VolumeDecal"))
    local material = decal and decal:call(API.valid) and decal:call(API.material)
    if material then
        local index = material:call(API.index, light.color) & 0xffffffff
        if index < material:call(API.variables) then
            local color = material:call(API.color, index)
            return { decal = hold(decal), index = index, alpha = color.w }
        end
    end
end

local function set_alpha(slot, alpha)
    local material = slot.decal:call(API.valid) and slot.decal:call(API.material)
    if material and slot.index < material:call(API.variables) then
        local color = material:call(API.color, slot.index)
        color.w = alpha
        material:call(API.set_color, slot.index, color)
    end
end

-- SceneSwitchRegister keeps the folder visible until its decals have faded.
local function apply_switch(scene, entry, target, dt)
    if not entry.folder or not entry.folder:call(API.ready) then
        local marker = find(scene, target.guid)
        local folder = marker and marker:call(API.folder)
        if not folder or not folder:call(API.ready) then
            return
        end

        entry.folder = hold(folder)
        entry.visible = nil
        entry.draw = folder:call(API.draw)
        entry.tick = folder:call(API.tick)
        entry.decals = {}
    end

    local goal = entry.enabled and 1 or 0

    if target.fade > 0 then
        local step = dt / target.fade
        entry.alpha = entry.enabled and math.min(1, entry.alpha + step) or math.max(0, entry.alpha - step)

        for i, key in ipairs(target.decals) do
            local slot = entry.decals[i]
            if not slot or not slot.decal:call(API.valid) then
                slot = bind_decal(scene, key)
                entry.decals[i] = slot
            end

            if slot then
                set_alpha(slot, entry.alpha)
            end
        end
    end

    entry.done = target.fade == 0 or entry.alpha == goal
    local visible = entry.enabled or not entry.done
    if entry.visible ~= visible then
        entry.folder:call(API.set_draw, visible)
        entry.folder:call(API.set_tick, visible)
        entry.visible = visible
    end
end

local function update_switches()
    local character = hunter()
    if not character then
        return
    end

    local at = core.position(character)

    for i, area in ipairs(light.areas) do
        local inside = contains(area, at)
        if inside ~= (contacts[i] or false) then
            contacts[i] = inside

            for _, code in ipairs(inside and area.enter or area.leave) do
                command(code)
            end
        end
    end

    local scene, dt

    for index, entry in pairs(switches) do
        if not entry.done then
            scene = scene or current_scene()
            dt = dt or sdk.find_type_definition("via.Application"):get_method(API.seconds):call(nil)

            if scene then
                apply_switch(scene, entry, light.switches[index], dt)
            end
        end
    end
end

local function restore_switch(entry)
    if entry.folder and entry.folder:call(API.ready) then
        entry.folder:call(API.set_draw, entry.draw)
        entry.folder:call(API.set_tick, entry.tick)
    end

    for _, slot in pairs(entry.decals) do
        set_alpha(slot, slot.alpha)
    end
end

local function update_zones(args)
    local character = hunter()
    if not character then
        forecast.blend = 0
        forecast.distance = nil
        tornado_effects(false)
        apply_fog(fog)
        return
    end

    local at = core.position(character)
    local x, y, z = at.x, at.y, at.z
    forecast.distance, forecast.radius, forecast.progress = storm_distance(x, z)
    forecast.blend = tornado(forecast.distance)
    tornado_effects(forecast.distance ~= nil and forecast.distance > 0)

    if forecast.distance or forecast.storm then
        core.guard("Eyrie tornado", update_storm, character, at)
    end

    local manager = sdk.to_managed_object(args[2])
    local queue = manager:get_field("_LightControlZoneList")
    if queue and queue:call(API.count) == 0 then
        local cameras = sdk.get_managed_singleton("app.CameraManager")
        local access = cameras and cameras:call(API.camera)
        if not access or not access:call(API.water) and not access:call(API.battle) then
            blend(manager, x, y, z)
        end
    end

    apply_fog(fog, point_pair(light.points, light.radius, x, y, z))
end

-- Only the light section tests the carrier stage here (base game 0x842bccf, 0x842c364).
local function begin_section(args)
    local section = sdk.to_managed_object(args[2])
    if section:get_field("_Stage") == HOST then
        local saved = thread.get_hook_storage()
        saved.junction = section:get_field("_JanctionRate")
        saved.section = section
        section:set_field("_Stage", light.stage)
    end
end

local function end_section(saved)
    saved.section:set_field("_Stage", HOST)
    -- Beta 0x59443 retains the junction rate across frames on ST106.
    saved.section:set_field("_JanctionRate", saved.junction)
end

-- GUI020009 checks the last exclusion (ST405) inline after updating the weather text (0x6dcdab1).
local function begin_hud(hud)
    local list = hud:get_field("ENVIRONMENT_INVALID_STAGE"):get_data(nil)
    local count = list and refs.length(list)
    if not count or count == 0 then
        return
    end

    local offset = 0x20 + (count - 1) * 4
    if list:read_dword(offset) == HOST then
        local saved = thread.get_hook_storage()
        saved.hidden = list
        saved.offset = offset
        list:write_dword(offset, INVALID & 0xffffffff)
    end
end

local function end_hud(saved)
    if saved.hidden:read_dword(saved.offset) & 0xffffffff == INVALID & 0xffffffff then
        saved.hidden:write_dword(saved.offset, HOST)
    end
end

function M.install(context)
    travel = context
    local exposure = sdk.find_type_definition("ace.PostEffect.cController`1<ace.PostEffect.cExposureParam>")
    sdk.hook(exposure:get_method(API.exposure), function(args)
        if title_buffer and title_buffer.outside and sdk.to_int64(args[3]) & 0xffffffff == CUTSCENE then
            core.guard("Eyrie title exposure", title_exposure, args, title_buffer)
        end
    end)

    local contrast = sdk.find_type_definition("ace.PostEffect.cController`1<ace.PostEffect.cLocalExposureParam>")
    sdk.hook(contrast:get_method(API.local_exposure), function(args)
        if title_buffer and title_buffer.outside and sdk.to_int64(args[3]) & 0xffffffff == CUTSCENE then
            -- A disabled track releases its layer with three nulls (beta 0x54600ba).
            local none = sdk.to_ptr(0)
            args[4], args[5], args[6] = none, none, none
        end
    end)

    install_slider()
end

function M.install_field()
    local manager = sdk.find_type_definition("app.EnvironmentManager")
    local hud = sdk.find_type_definition("app.GUI020009")
    sdk.hook(hud:get_method(API.weather_hud), function()
        if active and travel.active() and core.cfg.enabled then
            core.guard("Eyrie weather HUD", begin_hud, hud)
        end
    end, function(result)

        local saved = thread.get_hook_storage()
        if saved.hidden then
            core.guard("Eyrie restore weather HUD", end_hud, saved)
        end

        return result
    end)

    sdk.hook(manager:get_method(API.environment), function(args)
        if active and travel.active() then
            core.guard("Eyrie forecast", advance, args)
            core.guard("Eyrie forecast record", write_record, forecast)
        end
    end)

    sdk.hook(sdk.find_type_definition("app.WindDirectional"):get_method(API.wind), function(args)
        if active and travel.active() and forecast.old_winds then
            core.guard("Eyrie wind", begin_wind, args)
        end
    end, function(result)

        local saved = thread.get_hook_storage()
        if saved.direction then
            core.guard("Eyrie wind", end_wind, saved)
        end

        return result
    end)

    sdk.hook(sdk.find_type_definition("ace.LightController"):get_method(API.weather), function(args)
        if active and travel.active() then
            thread.get_hook_storage().controller = sdk.to_managed_object(args[2])
        end
    end, function(result)

        local controller = thread.get_hook_storage().controller
        if controller and forecast then
            core.guard("Eyrie weather", set_weather, controller)
        end

        return result
    end)

    sdk.hook(sdk.find_type_definition("app.CloudScape2ParamTransition"):get_method(API.clouds), function(args)
        if active and travel.active() then
            core.guard("Eyrie clouds", begin_transition, args, true)
        end
    end, function(result)

        local saved = thread.get_hook_storage()
        if saved.groups then
            core.guard("Eyrie clouds", end_clouds, saved)
        end

        return result
    end)

    sdk.hook(sdk.find_type_definition("app.DPGIParamTransition.cContainer"):get_method(API.gi), function(args)
        if active and travel.active() then
            core.guard("Eyrie GI", begin_transition, args, false)
        end
    end)

    local zones = sdk.find_type_definition("app.LightControlZoneManager")
    sdk.hook(zones:get_method(API.refresh), function() end, function(result)
        return active and travel.active() and sdk.to_ptr(1) or result
    end)

    sdk.hook(zones:get_method(API.update), function(args)
        if active and travel.active() then
            core.guard("Eyrie lighting", update_zones, args)
        end
    end)

    sdk.hook(sdk.find_type_definition("app.cLightSectionParam"):get_method(API.section), function(args)
        if active and travel.active() then
            core.guard("Eyrie light section", begin_section, args)
        end
    end, function(retval)

        local saved = thread.get_hook_storage()
        if saved.section then
            core.guard("Eyrie light section", end_section, saved)
        end

        return retval
    end)
end

function M.reset()
    active = false
    preview = nil

    for _, entry in pairs(switches) do
        core.guard("Eyrie restore scene", restore_switch, entry)
    end

    switches, contacts = {}, {}

    if forecast then
        core.guard("Eyrie forecast release", end_record, forecast)
        core.guard("Eyrie clock release", end_clock, forecast)
        core.guard("Eyrie reset tornado", clear_storm, API.kill)
        core.guard("Eyrie restore effects", tornado_effects, false)
        core.guard("Eyrie restore materials", restore_materials, forecast)
        core.guard("Eyrie restore wind", restore_winds)
        release(forecast)
        forecast = nil
    end

    for _, layer in pairs(layers) do
        layer:release()
    end

    layers = {}
    clear_fog(fog)
    clear_sky(sky)
end

function M.prepare(enter, rest)
    if enter and not forecast then
        clear_title()
        forecast = { fade = 0, blend = 0, refs = {}, effects = {} }

        if rest and rest.phase then
            set_time(forecast, rest.phase, rest.elapsed)
            forecast.fade, forecast.finishing = rest.fade or 0, rest.finishing
        else
            start_time(forecast)
        end

        start_record(forecast)
        write_record(forecast)
        forecast.frame = rest and rest.frame
        forecast.materials = hold(sdk.create_userdata("app.user_data.EnvMaterialParamData", ROOT .. "envmaterialparamdata.user"))
        forecast.winds = hold(sdk.create_userdata("app.user_data.WindGlobalAnimationData", ROOT .. "windglobalanimationdata.user"))
        local row = refs.entry(forecast.winds:get_field("_DataList"), wind.index)
        forecast.area_wind = hold(row:get_field("_WindSetting"))
        forecast.storm_wind = hold(sdk.create_instance("ace.cWindSettingDirectional"))

        for _, key in ipairs(wind.constants) do
            forecast.storm_wind:set_field(key, forecast.area_wind:get_field(key))
        end
    end

    return true
end

function M.update()
    local fields = travel.active() and core.cfg.enabled and sdk.get_managed_singleton("app.MasterFieldManager")
    if fields and fields:call(core.API.stage) == HOST then
        if not forecast then
            M.prepare(true)
        end

        if not active then
            core.guard("Eyrie field clock", start_clock, forecast)
            active = true
        end

        core.guard("Eyrie sky", apply_sky, sky)

        if not forecast.updater then
            core.guard("Eyrie materials", set_materials, forecast)
        end

        if not forecast.old_winds then
            core.guard("Eyrie global wind", set_winds)
        end

        if not travel.busy() then
            core.guard("Eyrie scene switches", update_switches)
        end
    elseif active or forecast and (not travel.active() or not core.cfg.enabled) then
        M.reset()
    end
end

return M
