local core = require("ascendance.core")
local lighting = require("ascendance.eyrie.stage.light")
local refs = require("ascendance.eyrie.refs")
local forecast = require("ascendance.eyrie.data.eyrie").light.forecast
local M = {}

local API = core.api {
    demo = { "app.TitleController", "getTitleDemoNo(System.Boolean)" },
    loop = { "app.TitleController", "getTitleLoopDemoNo(System.Int32)" },
    display = { "app.TitleController", "setCharacterDisplay(System.Boolean)" },
    title_input = { "app.GUI010100", "callback_ListTrigger(ace.GUIDef.BUTTON_SLOT, via.gui.Control, via.gui.SelectItem, System.UInt32)" },
    save = { "app.MasterFieldManager", "get_SaveSelect()" },
    register = { "app.cStageControllerBase", "register(via.Folder)" },
    root = { "app.cStageControllerBase", "get_Root()" },
    showing = { "app.cStageControllerBase", "get_IsActive()" },
    start = { "app.cStageControllerBase", "activate()" },
    stop = { "app.cStageControllerBase", "deactivate()" },
    camera = { "app.SaveSelectSceneCameraController", "doLateUpdate()" },
    dither = { "app.CameraManager", "get_Dither()" },
    opaque = { "app.CameraManager", "requestSkipDither()" },
    playing = { "app.DemoMediator", "checkEventPlaying(app.TimelineEventDefine.ID, System.Boolean)" },
    flow = { "app.DemoMediator", "getCurrentFlowNo()" },
    loaded = { "app.AppEventManager", "isExistContext(app.TimelineEventDefine.ID)" },
    owner = { "app.EventConditionManager", "get_TitleFieldSceneActivator()" },
    current = { "app.TitleFieldSceneActivator", "get_CurrentStage()" },
    background = { "app.cSt100Controller", "load(app.FieldDef.STAGE)" },
    destroy = { "app.TitleFieldSceneActivator", "onDestroy()" },
    music = { "soundlib.SoundStateManager", "setState(System.UInt32, System.UInt32)" },
    states = { "soundlib.SoundStateManager", "get_CurrentStateDict()" },
    has_music = { "System.Collections.Generic.Dictionary`2<System.UInt32,System.UInt32>", "ContainsKey(System.UInt32)" },
    music_state = { "System.Collections.Generic.Dictionary`2<System.UInt32,System.UInt32>", "get_Item(System.UInt32)" },
    execute = { "app.snd_user_data.SoundMusicGameFlowSettings", "execute(app.snd_user_data.SoundMusicGameFlowSettings.TITLE_FLOW)" },
    trigger = { "app.snd_user_data.MusicAction", "get_IsActionTrigger()" },
    play = { "app.snd_user_data.MusicAction", "execute()" },
    info = { "app.EnvironmentSectionManager", "updateInfo(app.EnvironmentType.ENVIRONMENT, System.Single, System.Single)" },
    parameters = { "app.EnvironmentSectionManager", "updateSectionParam(System.Single, System.Single)" },
    contains = { "System.Collections.Generic.Dictionary`2<System.Int32,via.Folder>", "ContainsKey(System.Int32)" },
    stage = { "System.Collections.Generic.Dictionary`2<System.Int32,via.Folder>", "get_Item(System.Int32)" },
    replace = { "System.Collections.Generic.Dictionary`2<System.Int32,via.Folder>", "set_Item(System.Int32, via.Folder)" },
    scene = { "via.SceneManager", "get_CurrentScene()" },
    find = { "via.Scene", "findGameObject(System.Guid)" },
    folder = { "via.GameObject", "get_Folder()" },
    name = { "via.Folder", "get_Name()" },
    parent = { "via.Folder", "get_Parent()" },
    first = { "via.Folder", "get_Child()" },
    next = { "via.Folder", "get_Next()" },
    active = { "via.Folder", "get_Active()" },
    activate = { "via.Folder", "activate()" },
    deactivate = { "via.Folder", "deactivate()" },
    valid = { "via.Folder", "get_Valid()" },
    draw = { "via.Folder", "get_DrawSelf()" },
    set_draw = { "via.Folder", "set_DrawSelf(System.Boolean)" },
    set_update = { "via.Folder", "set_UpdateSelf(System.Boolean)" },
}

local EVENT = core.enum("app.TimelineEventDefine.ID", "evc2060")
local DEMO = core.enum("app.GUI010100.RNO", "DEMO")
-- ActivateTitleStageScene.doStart (0x7931658) selects ST101 for flows outside 1..9.
local HOST = core.enum("app.FieldDef.STAGE", "ST101")
local INVALID = core.enum("app.FieldDef.STAGE", "INVALID")
local FERTILITY = core.enum("app.EnvironmentType.ENVIRONMENT", "FERTILITY")
local NO_DATA = core.enum("app.snd_user_data.SoundMusicGameFlowSettings.TITLE_FLOW", "TITLE_NO_DATA")
-- The second title state in BGM_Resident_ev selects the beta playlist.
local MUSIC_GROUP, NORMAL, SKY = 1772347727, 964811740, 964811743
local TITLE_SONG = 1604312455 -- MusicGameFlowSettings, TITLE and TITLE_NO_DATA
local INTRO, LOOP = 10, 11
local CONTROLLER = { 0x61f2d2b1, 0x4fcedf88, 0xd13216ac, 0x3bb2634b }
local installed, selection, preview
local fallback = 5

local function enabled()
    return core.cfg.enabled
end

local function owner()
    local manager = sdk.get_managed_singleton("app.EventConditionManager")
    return manager and manager:call(API.owner)
end

local function child(parent, name)
    local node = parent and parent:call(API.first)

    while node do
        if node:call(API.name) == name then
            return node
        end

        node = node:call(API.next)
    end
end

local function save_controller()
    local manager = sdk.get_managed_singleton("app.MasterFieldManager")
    return manager and manager:call(API.save)
end

-- Start Game and the gallery both activate a separate stage (base game 0x3ec4976).
local function prepare_preview()
    if preview or not enabled() then
        return
    end

    local controller = save_controller()
    local base = controller and controller:call(API.root)
    if not base or not base:call(API.valid) or base:call(API.name) ~= "st508" or controller:call(API.showing) or base:call(API.active) then
        return
    end

    local field = owner()
    local stages = field and field:get_field("_DicStage")
    local stage = stages and stages:call(API.contains, HOST) and stages:call(API.stage, HOST)
    local sky = stage and child(stage:call(API.parent), "st517")
    if not sky or not sky:call(API.valid) or sky:call(API.active) then
        return
    end

    preview = { refs = {} }
    preview.owner = refs.hold(preview, field)
    preview.controller = refs.hold(preview, controller)
    preview.base = refs.hold(preview, base)
    preview.sky = refs.hold(preview, sky)
    controller:call(API.register, sky)
end

local function restore_preview(s, resume)
    local controller = s.controller
    if not core.same(controller:call(API.root), s.sky) or not s.base:call(API.valid) then
        return
    end

    local active = controller:call(API.showing)
    if active then
        controller:call(API.stop)
    end

    controller:call(API.register, s.base)

    if resume and active then
        controller:call(API.start)
    end
end

local function close_preview(resume)
    local s = preview
    if not s then
        return
    end

    preview = nil
    core.guard("Eyrie save select restore", restore_preview, s, resume)
    refs.release(s)
end

local function check_preview()
    local s = preview
    if not s.controller:call(API.showing) or not core.same(s.controller:call(API.root), s.sky) or not core.same(owner(), s.owner) then
        close_preview(false)
    elseif not enabled() then
        close_preview(true)
    end
end

-- The beta camera requests SAVEDATA_SELECT with both alpha values at 1 (0xab7d906).
local function opaque_preview()
    local camera = sdk.get_managed_singleton("app.CameraManager")
    if camera and camera:call(API.dither) and preview.controller:call(API.showing) and core.same(preview.controller:call(API.root), preview.sky) then
        camera:call(API.opaque)
    end
end

local function artwork()
    local scene = sdk.find_type_definition("via.SceneManager"):get_method(API.scene):call(nil)
    local guid = ValueType.new(sdk.find_type_definition("System.Guid"))

    for i, word in ipairs(CONTROLLER) do
        guid:write_dword((i - 1) * 4, word)
    end

    local controller = scene and scene:call(API.find, guid)
    local event = controller and controller:call(API.folder)
    local intro, loop = child(event, "fl10"), child(event, "fl11")
    if not intro or not loop or not intro:call(API.active) or not loop:call(API.active) then
        return
    end

    local light = child(event, "light")
    local effect = child(event, "effect")
    local assets = child(child(light, "common"), "LightAsset")

    local folders = {
        child(assets, "st106_LightSet"),
        child(effect, "evc2060_70"),
        child(effect, "evc2060_71"),
        child(light, "evc2060_70_Light"),
        child(light, "evc2060_71_Light"),
    }

    for i = 1, 5 do
        if not folders[i] or not folders[i]:call(API.valid) then
            return
        end
    end

    return folders
end

local function visible(folders, show)
    for i, folder in ipairs(folders) do
        if folder:call(API.valid) then
            folder:call(API.set_update, show)
            -- EVC2060 controls both cut lights on the timeline.
            folder:call(API.set_draw, show and i <= 3)
        end
    end
end

-- ST106 has no ST100 terrain (beta 0x5442600). ST101 would load a01 above the camera.
local function background(args)
    local s = selection
    if core.same(s.owner, owner()) and core.same(s.owner:get_field("_St100"), sdk.to_managed_object(args[2]))
        and core.same(s.stages:call(API.stage, HOST), s.sky) then
        args[3] = sdk.to_ptr(INVALID & 0xffffffff)
    end
end

local function restore_stage(s, resume)
    if s.stages:call(API.contains, HOST) and core.same(s.stages:call(API.stage, HOST), s.sky) then
        s.stages:call(API.replace, HOST, s.base)

        if s.sky:call(API.valid) and s.base:call(API.valid) then
            local draw = s.sky:call(API.draw)
            s.sky:call(API.deactivate)
            s.sky:call(API.set_draw, s.draw)
            s.base:call(API.set_draw, draw)

            if resume and core.same(owner(), s.owner) and s.owner:call(API.current) == HOST then
                s.base:call(API.activate)
                local terrain = s.owner:get_field("_St100")
                if terrain and terrain:get_field("_Stage") == INVALID then
                    terrain:call(API.background, HOST)
                end
            end
        end
    end
end

local function select_music(args)
    if (sdk.to_int64(args[3]) & 0xffffffff) ~= MUSIC_GROUP or (sdk.to_int64(args[4]) & 0xffffffff) ~= NORMAL then
        return
    end

    if not selection.audio then
        selection.audio = refs.hold(selection, sdk.to_managed_object(args[2]))
    end

    args[4] = sdk.to_ptr(SKY)
end

local function restore_music(manager)
    local states = manager:call(API.states)
    if states and states:call(API.has_music, MUSIC_GROUP) and states:call(API.music_state, MUSIC_GROUP) == SKY then
        manager:call(API.music, MUSIC_GROUP, NORMAL)
    end
end

local function title_flow(args)
    local settings = selection.settings
    if settings and (sdk.to_int64(args[3]) & 0xffffffff) == NO_DATA and settings:get_field("_TitleFlowActionList") then
        args[2] = sdk.to_ptr(settings:get_address())
    end
end

-- cTitle.enter queues the song immediately after requesting the demo (0x59e3f38).
local function defer_song(args)
    local action = sdk.to_managed_object(args[2])
    if action:get_field("_TriggerId") == TITLE_SONG and action:call(API.trigger) then
        selection.song = selection.song or refs.hold(selection, action)
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function start_song(s)
    local song = s.song
    s.indoor, s.song = false, nil

    if song then
        song:call(API.play)
    end
end

-- The input callback starts the logo inline from DEMO (base game 0x9d44e93).
local function splash(args)
    local gui = sdk.to_managed_object(args[2])
    if gui:get_field("_Rno") == DEMO then
        start_song(selection)
    end
end

local function restore(resume)
    local s = selection
    if not s then
        return
    end

    selection = nil

    if s.audio then
        core.guard("Eyrie title music", restore_music, s.audio)
    end

    core.guard("Eyrie title lighting", lighting.title_lighting, s.lighting, false)
    core.guard("Eyrie title stage", restore_stage, s, resume)
    core.guard("Eyrie title effects", visible, s.folders, false)

    refs.release(s)
end

local function prepare()
    local field = owner()
    local stages = field and field:get_field("_DicStage")
    if not stages or not stages:call(API.contains, HOST) then
        return
    end

    local base = stages:call(API.stage, HOST)
    if not base or base:call(API.name) ~= "st101" then
        return
    end

    local sky = child(base:call(API.parent), "st106")
    local folders = sky and artwork()
    if not folders or sky:call(API.active) then
        return
    end

    selection = {
        owner = field,
        stages = stages,
        base = base,
        sky = sky,
        draw = sky:call(API.draw),
        folders = folders,
        lighting = { fog = {}, sky = {} },
        refs = {},
    }

    for _, value in ipairs({ field, stages, base, sky, table.unpack(folders) }) do
        refs.hold(selection, value)
    end

    local settings = sdk.create_userdata("app.snd_user_data.SoundMusicGameFlowSettings", "Ascendance/Skybound/titlemusic.user")
    if settings then
        selection.settings = refs.hold(selection, settings)
    end

    stages:call(API.replace, HOST, sky)
    sky:call(API.set_draw, base:call(API.draw))
    visible(folders, true)

    -- cTitleDemoLoad can already have loaded ST101 before choosing a loop.
    if base:call(API.active) then
        base:call(API.deactivate)
        local terrain = field:get_field("_St100")
        if terrain and terrain:get_field("_Stage") == HOST then
            terrain:call(API.background, INVALID)
        end

        sky:call(API.activate)
    end

    return true
end

local function private(flow)
    return flow == INTRO or flow == LOOP
end

local function playing()
    local demo = sdk.get_managed_singleton("app.DemoMediator")
    if demo and demo:call(API.playing, EVENT, true) then
        return demo:call(API.flow)
    end
end

-- The beta's EVC2060 branch selects FERTILITY for ST106 (0x5babc4).
local function title_weather(args)
    return sdk.to_managed_object(args[2]):get_field("_Stage") == HOST and core.same(owner(), selection.owner) and private(playing())
end

local function choose(original, loop)
    local current = playing()
    if not enabled() or (current and not private(current)) then
        if not private(current) then
            restore(true)
        end

        return
    end

    if selection and not current and (not core.same(owner(), selection.owner) or not selection.folders[1]:call(API.valid)) then
        restore(false)
    end

    if selection then
        if not current then
            visible(selection.folders, true)
        end
    elseif not core.guard("Eyrie title setup", prepare) then
        restore(true)
        return
    end

    if not loop then
        fallback = original < 5 and original + 5 or original
    end

    local flow = (loop or original >= 5) and LOOP or INTRO
    if selection.indoor == nil or (not current and flow == INTRO) then
        selection.indoor = flow == INTRO
    end

    return sdk.to_ptr(flow)
end

local function check()
    if not core.same(owner(), selection.owner) then
        restore(false)
        return
    end

    local current = playing()
    if private(current) then
        local controller = save_controller()
        if controller and controller:call(API.showing) then
            lighting.title_lighting(selection.lighting, false)
        elseif selection.sky:call(API.valid) and selection.sky:call(API.active) then
            local outside = lighting.title_lighting(selection.lighting, true)
            if selection.indoor and (outside or current == LOOP) then
                start_song(selection)
            end
        end

        return
    end

    if current or not enabled() then
        restore(true)
        return
    end

    lighting.title_lighting(selection.lighting, false)

    -- TitleMenu can queue the loop while EVC2060 is loaded between play requests.
    local events = sdk.get_managed_singleton("app.AppEventManager")
    if not events or not events:call(API.loaded, EVENT) then
        restore(false)
    end
end

function M.update()
    if preview then
        core.guard("Eyrie save select", check_preview)
    end

    if selection then
        core.guard("Eyrie title", check)
    end
end

function M.install()
    if installed then
        return
    end

    installed = true
    local controller = sdk.find_type_definition("app.TitleController")
    local field = sdk.find_type_definition("app.TitleFieldSceneActivator")
    local terrain = sdk.find_type_definition("app.cSt100Controller")
    local sections = sdk.find_type_definition("app.EnvironmentSectionManager")
    local camera = sdk.find_type_definition("app.SaveSelectSceneCameraController")
    local audio = sdk.find_type_definition("soundlib.SoundStateManager")
    local settings = sdk.find_type_definition("app.snd_user_data.SoundMusicGameFlowSettings")

    sdk.hook(terrain:get_method(API.background), function(args)
        if selection and (sdk.to_int64(args[3]) & 0xffffffff) == HOST then
            core.guard("Eyrie title background", background, args)
        end
    end)

    sdk.hook(audio:get_method(API.music), function(args)
        if selection then
            core.guard("Eyrie title music", select_music, args)
        end
    end)

    sdk.hook(settings:get_method(API.execute), function(args)
        if selection then
            core.guard("Eyrie title flow", title_flow, args)
        end
    end)

    sdk.hook(sdk.find_type_definition("app.snd_user_data.MusicAction"):get_method(API.play), function(args)
        if selection and selection.indoor then
            return core.guard("Eyrie title song", defer_song, args)
        end
    end)

    sdk.hook(sdk.find_type_definition("app.GUI010100"):get_method(API.title_input), function(args)
        if selection and selection.indoor and enabled() then
            core.guard("Eyrie title splash", splash, args)
        end
    end)

    sdk.hook(controller:get_method(API.display), function(args)
        if (sdk.to_int64(args[2]) & 0xff) ~= 0 then
            core.guard("Eyrie save select setup", prepare_preview)
        end
    end, function(result)

        if preview then
            core.guard("Eyrie save select", check_preview)
        end

        return result
    end)

    sdk.hook(camera:get_method(API.camera), function() end, function(result)
        if preview then
            core.guard("Eyrie save select camera", opaque_preview)
        end

        return result
    end)

    sdk.hook(sections:get_method(API.info), function(args)
        if selection and core.guard("Eyrie title weather", title_weather, args) then
            args[3] = sdk.to_ptr(FERTILITY)
        end
    end)

    sdk.hook(sections:get_method(API.parameters), function(args)
        if selection and core.guard("Eyrie title duration", title_weather, args) then
            args[4] = sdk.float_to_ptr(forecast.durations[FERTILITY + 1])
        end
    end)

    sdk.hook(controller:get_method(API.demo), function() end, function(result)
        local flow = sdk.to_int64(result) & 0xffffffff
        if flow < INTRO then
            return core.guard("Eyrie title", choose, flow, false) or result
        end

        return result
    end)

    sdk.hook(controller:get_method(API.loop), function(args)
        thread.get_hook_storage().sky = private(sdk.to_int64(args[2]) & 0xffffffff)
    end, function(result)

        if thread.get_hook_storage().sky then
            local original = private(sdk.to_int64(result) & 0xffffffff) and sdk.to_ptr(fallback) or result
            return core.guard("Eyrie title loop", choose, fallback, true) or original
        end

        return result
    end)

    sdk.hook(field:get_method(API.destroy), function(args)
        if preview and core.same(sdk.to_managed_object(args[2]), preview.owner) then
            core.guard("Eyrie save select exit", close_preview, false)
        end

        if selection and core.same(sdk.to_managed_object(args[2]), selection.owner) then
            core.guard("Eyrie title exit", restore, false)
        end
    end)

    re.on_script_reset(function()
        core.guard("Eyrie save select reset", close_preview, true)
        core.guard("Eyrie title reset", restore, true)
    end)
end

return M
