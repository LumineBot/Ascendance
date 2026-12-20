local core = require("ascendance.core")
local spec = require("ascendance.data.settings").status
local skill = {}

local API = core.api {
    log = { "app.ChatLogUtil", "addChatLog(app.ChatDef.LOG_ID, System.Guid)" },
    setting = { "app.VariousDataManager", "get_Setting()" },
    common = { "app.user_data.VariousDataManagerSetting", "get_SkillCommonData()" },
    levels = { "app.user_data.VariousDataManagerSetting", "get_SkillData()" },
    skill_name = { "app.user_data.SkillCommonData.cData", "get_skillName()" },
    skill_id = { "app.user_data.SkillCommonData.cData", "get_skillId()" },
    level_name = { "app.user_data.SkillData.cData", "get_skillName()" },
    level_id = { "app.user_data.SkillData.cData", "get_skillId()" },
    values = { "ace.user_data.ExcelUserData", "get_Values()" },
    food = { "app.MealDef", "Data(app.MealDef.SKILL)" },
    food_name = { "app.user_data.MealSkillData.cData", "get_Name()" },
    food_icon = { "app.user_data.MealSkillData.cData", "get_SkillIcon()" },
    song = { "app.Wp05Def", "MusicSkillName(app.Wp05Def.WP05_MUSIC_SKILL_TYPE)" },
    tune = { "app.Wp05Def", "MusicSkillName(app.Wp05Def.WP05_MUSIC_SKILL_TYPE, app.Wp05Def.WP05_MUSIC_SKILL_HIGH_FREQ_TYPE)" },
    song_icon = { "app.Wp05Def", "IconType(app.Wp05Def.WP05_MUSIC_SKILL_TYPE)" },
    tune_icon = { "app.Wp05Def", "IconType(app.Wp05Def.WP05_MUSIC_SKILL_HIGH_FREQ_TYPE)" },
    skill_icon = { "app.IconUtil", "setSkillIcon(via.gui.Panel, app.HunterDef.Skill, app.IconDef.OBJECT_TYPE)" },
    icon = { "app.IconUtil", "setIcon(via.gui.Control, app.IconDef.CATEGORY, System.Int32, app.ColorPreset.TYPE, app.IconDef.OBJECT_TYPE, System.Single)" },
    resolve = { "via.gui.message", "get(System.Guid)" },
    text = { "via.gui.Text", "set_Message(System.String)" },
    ctor = { "ace.cGUIControlDuplicator", ".ctor(via.gui.Control, System.Int32, System.Boolean)" },
    use = { "ace.cGUIControlDuplicator", "use(System.Boolean)" },
    release = { "ace.cGUIControlDuplicator", "release(via.gui.Control)" },
    state = { "via.gui.Control", "get_PlayState()" },
    play = { "via.gui.Control", "set_PlayState(System.String)" },
    position = { "via.gui.TransformObject", "get_Position()" },
    move = { "via.gui.TransformObject", "set_Position(via.vec3)" },
    hidden = { "via.gui.PlayObject", "set_ForceInvisible(System.Boolean)" },
}

local HIDDEN = core.enum("app.GUIHudDef.DISPLAY", "HIDDEN")
local STATE = core.enum("app.IconDef.CATEGORY", "STATE")
local SKILL = core.enum("app.IconDef.CATEGORY", "SKILL")
local MATERIAL = core.enum("app.IconDef.OBJECT_TYPE", "MATERIAL")
local UNKNOWN = core.enum("app.IconDef.OBJECT_TYPE", "UNKNOWN")
local icons = sdk.find_type_definition("app.IconUtil")
local horn = sdk.find_type_definition("app.Wp05Def")
local message = sdk.find_type_definition("via.gui.message"):get_method(API.resolve)
local queue = {}

-- The base game inlines the skill helpers and calls addChatLog directly (0x5920dc6, 0x6d7bcd9, 0x5323dc8).
local routes = {
    [core.enum("app.ChatDef.LOG_ID", "LOG_0034")] = { "hunter", true },
    [core.enum("app.ChatDef.LOG_ID", "LOG_0035")] = { "hunter", false },
    [core.enum("app.ChatDef.LOG_ID", "LOG_0036")] = { "meal", true },
    [core.enum("app.ChatDef.LOG_ID", "LOG_0037")] = { "meal", false },
    [core.enum("app.ChatDef.LOG_ID", "LOG_0112")] = { "song", true },
    [core.enum("app.ChatDef.LOG_ID", "LOG_0113")] = { "song", true },
    [core.enum("app.ChatDef.LOG_ID", "LOG_0114")] = { "song", false },
    [core.enum("app.ChatDef.LOG_ID", "LOG_0130")] = { "echo", true },
}

local function key(guid)
    return string.pack("jjjj", guid:read_dword(0), guid:read_dword(4), guid:read_dword(8), guid:read_dword(12))
end

local by_name = {}

local function index(kind)
    local entries = {}

    if kind == "hunter" then
        local manager = sdk.get_managed_singleton("app.VariousDataManager")
        local setting = manager:call(API.setting)

        -- getHunterSkillNameChatLog uses the common name or a level-specific name (0x94dc5f0).
        local function add(data, name, id)
            local rows = data:call(API.values)
            for i = 0, rows:get_size() - 1 do
                local row = rows:get_element(i)
                if row then
                    entries[key(row:call(name))] = row:call(id)
                end
            end
        end

        add(setting:call(API.common), API.skill_name, API.skill_id)
        add(setting:call(API.levels), API.level_name, API.level_id)
    elseif kind == "meal" then
        local food = sdk.find_type_definition("app.MealDef"):get_method(API.food)

        for id = 1, core.enum("app.MealDef.SKILL", "MAX") - 1 do
            local data = food:call(nil, id)
            if data then
                entries[key(data:call(API.food_name))] = data:call(API.food_icon)
            end
        end
    else
        local song, icon = horn:get_method(API.song), horn:get_method(API.song_icon)

        for id = 1, core.enum("app.Wp05Def.WP05_MUSIC_SKILL_TYPE", "MAX") - 1 do
            entries[key(song:call(nil, id))] = icon:call(nil, id)
        end

        local high = core.enum("app.Wp05Def.WP05_MUSIC_SKILL_TYPE", "HIGH_FREQ")
        local tune, tune_icon = horn:get_method(API.tune), horn:get_method(API.tune_icon)

        for freq = 1, core.enum("app.Wp05Def.WP05_MUSIC_SKILL_HIGH_FREQ_TYPE", "MAX") - 1 do
            entries[key(tune:call(nil, high, freq))] = tune_icon:call(nil, freq)
        end
    end

    by_name[kind] = entries
    return entries
end

local function enqueue(route, ptr)
    local guid = sdk.to_valuetype(ptr, "System.Guid")
    local name = message:call(nil, guid)
    if name then
        queue[#queue + 1] = { name = name, kind = route[1], active = route[2], key = key(guid) }
    end
end

function skill.install()
    local log = sdk.find_type_definition("app.ChatLogUtil")
    sdk.hook(log:get_method(API.log), function(args)
        local mode = core.cfg.skill_notice
        if not core.cfg.enabled or mode ~= 0 and mode ~= 2 then
            return
        end

        local route = routes[sdk.to_int64(args[2]) & 0xFFFFFFFF]
        if route then
            if mode == 0 and core.cfg.floating_text_size ~= HIDDEN then
                core.guard("skill notification", enqueue, route, args[3])
            end

            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)
end

function skill.reset(screen)
    queue = {}

    if screen.pool then
        screen.pool:release()
        screen.pool = nil
    end
end

function skill.pending(screen)
    return queue[1] or screen.logs and screen.logs[1]
end

local function move(panel, y)
    local pos = panel:call(API.position)
    pos.y = y
    panel:call(API.move, pos)
end

local function show(screen, event)
    local panel = screen.pool:call(API.use, true)
    local status = core.find_control(panel, "PNL_Status")
    local icon = core.find_control(status, "PNL_ref_icon00")
    local sign = ValueType.new(sdk.find_type_definition("System.Guid"))

    for i, word in ipairs(event.active and spec.plus or spec.minus) do
        sign:write_dword((i - 1) * 4, word)
    end

    status:call(API.play, event.active and "DEFAULT" or "DISABLE")
    core.find_control(status, "txt_Sign"):call(API.text, message:call(nil, sign))
    core.find_control(status, "txt_Status"):call(API.text, event.name)

    local kind = event.kind
    local id = kind == "echo" and 112 or (by_name[kind] or index(kind))[event.key] -- beta 0x8b1284a
    icon:call(API.hidden, id == nil)

    if id and kind == "hunter" then
        icons:get_method(API.skill_icon):call(nil, icon, id, MATERIAL)
    elseif id then
        local meal = kind == "meal"
        icons:get_method(API.icon):call(nil, icon, meal and SKILL or STATE, id, 0, meal and UNKNOWN or MATERIAL, 1.0)
    end

    for _, entry in ipairs(screen.logs) do
        entry.from = entry.panel:call(API.position).y
    end

    screen.slide = 0
    move(panel, screen.origin)
    panel:call(API.hidden, false)
    panel:call(API.play, "FADE_IN")
    table.insert(screen.logs, { panel = panel, time = 0 })
end

-- GUI025008PartsStatusChange.onUpdate (0xfcb1b0) shifts older notices down one row.
function skill.update(screen, dt)
    if not skill.pending(screen) then
        return false
    end

    if not screen.pool then
        screen.logs = {}
        screen.origin = screen.template:call(API.position).y
        screen.pool = sdk.create_instance("ace.cGUIControlDuplicator", true):add_ref()
        screen.pool:call(API.ctor, screen.template, spec.count, false)
    end

    local logs = screen.logs
    screen.slide = math.min((screen.slide or spec.slide) + dt, spec.slide)

    for i = #logs, 1, -1 do
        local entry = logs[i]
        local panel = entry.panel
        local state = panel:call(API.state)
        if state == "HIDDEN" or core.cfg.skill_notice ~= 0 then
            panel:call(API.hidden, true)
            screen.pool:call(API.release, panel)
            table.remove(logs, i)
        else
            if entry.from then
                move(panel, entry.from + spec.spacing * (1 - (1 - screen.slide / spec.slide) ^ 3))

                if screen.slide == spec.slide then
                    entry.from = nil
                end
            end

            entry.time = entry.time + dt
            if state == "DEFAULT" and (entry.time >= spec.duration or i == 1 and queue[1] and #logs == spec.count) then
                panel:call(API.play, "FADE_OUT")
            end
        end
    end

    if core.cfg.skill_notice ~= 0 then
        queue = {}
    elseif queue[1] and #logs < spec.count and screen.slide == spec.slide then
        show(screen, table.remove(queue, 1))
    end

    return #logs > 0
end

return skill
