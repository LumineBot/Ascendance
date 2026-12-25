local core = require("ascendance.core")
local hud = require("ascendance.gui.hud")
local timer = {}

local ASSET = "GUI/ui020000/ui025000/ui025006.gui"
local SCALE = "RootWindow/PNL_All/PNL_Scale"
local BRINK = 5.0 -- minutes left, cGUIWatchParts

local API = core.api {
    view = { "via.gui.GUI", "get_View()" },
    segment = { "via.gui.GUI", "get_Segment()" },
    set_segment = { "via.gui.GUI", "set_Segment(System.UInt32)" },
    find = { "via.gui.GUI", "findParameterVariable(System.String)" },
    set_float = { "via.gui.ParameterVariable", "set_ValueFloat(System.Single)" },
    set_state = { "via.gui.ParameterVariable", "set_ValueState(System.String)" },
    position = { "via.gui.TransformObject", "get_Position()" },
    move = { "via.gui.TransformObject", "set_Position(via.vec3)" },
    scale = { "via.gui.TransformObject", "get_Scale()" },
    set_scale = { "via.gui.TransformObject", "set_Scale(via.vec3)" },
    hidden = { "via.gui.PlayObject", "set_ForceInvisible(System.Boolean)" },
    pattern = { "via.gui.Control", "set_StatePattern(System.UInt32)" },
    destroy = { "via.GameObject", "destroy(via.GameObject)" },
    valid = { "via.GameObject", "get_Valid()" },
    visible = { "app.cGUIHudDisplayControl", "isHudVisible()" },
    awake = { "app.GUI020018", "guiHudAwake()" },
    panel = { "app.MissionGuideGUIParts.MissionGuidePartsBase", "get_DuplicatePanel()" },
    mission = { "app.MissionGuideGUIParts.SmallMissionPanelBase", "get_SmallMissionInfo()" },
    setup = { "app.MissionGuideGUIParts.TaskPanelData", "panelSetup()" },
    icon = { "app.MissionGuideGUIParts.TaskPanelData", "updateIconPos()" },
    count = { "System.Collections.Generic.List`1<app.MissionGuideGUIParts.MissionGuidePartsBase>", "get_Count()" },
    item = { "System.Collections.Generic.List`1<app.MissionGuideGUIParts.MissionGuidePartsBase>",
        "get_Item(System.Int32)" },
    director = { "app.MissionManager", "get_QuestDirector()" },
    menu = { "app.GUI030102", "onOpen()" },
    kind = { "app.user_data.HudDisplayOptionData.cSetting", "get_Type()" },
    going = { "app.cQuestDirector", "isGoQuest()" },
    elapsed = { "app.cQuestDirector", "get_QuestElapsedTime()" },
    limit = { "app.cQuestDirector", "getActiveTimeLimit()" },
}

local HEALTH = core.enum("app.GUIID.ID", "UI020003")
local OBJECTIVES = core.enum("app.GUIID.ID", "UI020018")
local TASK = "app.MissionGuideGUIParts.TaskPanelData"
local NAMES = require("ascendance.data.settings").rows[458].names

local ROWS = {
    [core.enum("app.GUIHudDef.TYPE", "HEALTH")] = { value = 1, name = NAMES[1] },
    [core.enum("app.GUIHudDef.TYPE", "PROGRESS")] = { value = 0, name = NAMES[2] },
}

local screen, placed, renamed = {}, false, {}

local function left()
    return core.cfg.enabled and core.cfg.quest_timer == 1
end

-- TaskPanelData.changePanelStatePattern (beta 0x603aa10). Pattern 1 leaves room for the clock.
local function task(panel, on)
    local info = panel:call(API.mission)
    if info and info:get_field("IsQuest") then
        panel:call(API.panel):call(API.pattern, on and 0 or 1)
    end
end

-- isVisibleWatch decides about the digital time too, so the base game's clock is only made invisible.
local function clock(objectives, on)
    local watch = objectives:get_field("_WatchPanelData")
    local panel = watch and watch:call(API.panel)
    if panel then
        panel:call(API.hidden, on)
    end
end

local function place(on)
    local objectives = hud.screen(OBJECTIVES)

    if objectives then
        clock(objectives, on)
        local panels = objectives:get_field("_MissionDuplicatePanelDataList")

        for i = 0, (panels and panels:call(API.count) or 0) - 1 do
            local panel = panels:call(API.item, i)
            if panel and panel:get_type_definition():is_a(TASK) then
                task(panel, on)
            end
        end
    end

    placed = on
end

local function undo_names()
    for _, row in ipairs(renamed) do
        core.write_guid(row.setting, "_Name", row.name)
        row.setting:release()
    end

    renamed = {}
end

-- GUI030102.setSettingName (beta 0x916b8d0)
local function name_rows(menu)
    undo_names()
    local settings = core.cfg.enabled and menu:get_field("_Settings")

    for i = 0, (settings and settings:get_size() or 0) - 1 do
        local setting = settings:get_element(i)
        local row = setting and ROWS[setting:call(API.kind)]

        if row and row.value == core.cfg.quest_timer then
            local name = setting:get_field("_Name")
            local words = {}

            for k = 1, 4 do
                words[k] = name:read_dword(4 * (k - 1))
            end

            renamed[#renamed + 1] = { setting = setting:add_ref(), name = words }
            core.write_guid(setting, "_Name", row.name)
        end
    end
end

local function dispose()
    local object = screen.object

    if next(screen) then
        screen = {}
    end

    if object and object:call(API.valid) then
        object:call(API.destroy, object)
    end
end

function timer.reset()
    if placed then
        core.guard("quest timer", place, false)
    end

    undo_names()
    dispose()
end

local function set(name, method, value)
    if screen.sent[name] ~= value then
        screen.params[name]:call(method, value)
        screen.sent[name] = value
    end
end

-- cGUIWatchParts.onVisibleUpdate (beta 0x2ef740)
local function tick()
    local manager = sdk.get_managed_singleton("app.MissionManager")
    local quest = manager and manager:call(API.director)
    local going = quest ~= nil and quest:call(API.going)

    if going ~= screen.going then
        screen.going = going
        set("State_QuestTimer", API.set_state, going and "DISABLE_UNFOCUS" or "DISABLE_FOCUS")
    end

    if going then
        local elapsed, limit = quest:call(API.elapsed), quest:call(API.limit)
        set("Frame_timerCurrent", API.set_float, elapsed / 60)
        set("Frame_timerLimit", API.set_float, limit)
        set("State_QuestTimer", API.set_state, BRINK > (limit * 60 - elapsed) / 60 and "BRINK" or "DEFAULT")
    end
end

local function start(health)
    local view = screen.gui:call(API.view)
    screen.gui:call(API.set_segment, health:get_field("_GUI"):call(API.segment))
    screen.window = core.find_control(view, "RootWindow")
    screen.panel = core.find_control(view, SCALE)
    screen.params, screen.sent = {}, {}

    for _, name in ipairs({ "Frame_timerCurrent", "Frame_timerLimit", "State_QuestTimer" }) do
        screen.params[name] = screen.gui:call(API.find, name)
    end

    set("State_QuestTimer", API.set_state, "DISABLE_SELECT")
    screen.state, screen.drawn, screen.going = "WAIT", true, false
end

function timer.update(dt)
    local on = left()
    if on ~= placed then
        place(on)
    end

    local health = on and hud.screen(HEALTH)
    if not health or screen.object and not screen.object:call(API.valid) then
        dispose()
    end

    if not health or screen.failed then
        return
    end

    if not screen.object and not hud.create_screen(screen, ASSET, "AscendanceQuestTimer") then
        screen.failed = true
        core.fail("quest timer", "clock not available (the Loose File Loader may be off)")
        return
    end

    if not screen.params then
        if not hud.view_ready(screen, dt) then
            return
        end

        start(health)
    end

    -- GUI025006 has the health gauge's HUD type, so it shares its visibility, size and offset.
    if hud.fade(screen, health:get_field("_DisplayControl"):call(API.visible)) then
        tick()
    end

    if screen.drawn then
        local gauge = core.find_control(health:get_field("_Root"), SCALE)
        screen.panel:call(API.move, gauge:call(API.position))
        screen.panel:call(API.set_scale, gauge:call(API.scale))
    end
end

function timer.install()
    local function after(type_name, method, run)
        sdk.hook(sdk.find_type_definition(type_name):get_method(method), function(args)
            if left() then
                thread.get_hook_storage().quest_timer = sdk.to_managed_object(args[2])
            end
        end, function(ret)

            local object = thread.get_hook_storage().quest_timer
            if object then
                core.guard("quest timer", run, object, true)
            end

            return ret
        end)
    end

    sdk.hook(sdk.find_type_definition("app.GUI030102"):get_method(API.menu), function(args)
        core.guard("HUD display menu", name_rows, sdk.to_managed_object(args[2]))
    end)

    after("app.GUI020018", API.awake, clock)
    after(TASK, API.setup, task)
    after(TASK, API.icon, task)
end

return timer