local arrays = require("ascendance.enemy.arrays")
local peq = {}
local watching = {}
local installed, refs

local function loader()
    -- REFramework opens the base library under "base" (dinput8 0x1a7d29).
    local globals = package.loaded.base or package.loaded["_G"]
    local api = type(globals) == "table" and rawget(globals, "event_quest_loader")
    if type(api) == "table" and type(api.reload) == "function" and type(api.get_mission_fixed_id_from_id) == "function" then
        return api
    end
end

local function same(a, b)
    return a and b and a:get_address() == b:get_address()
end

local function guid(value)
    local a = value:read_dword(0) & 0xffffffff
    local b = value:read_dword(4) & 0xffffffff
    local tail = string.pack("<I4I4", value:read_dword(8) & 0xffffffff, value:read_dword(12) & 0xffffffff)

    return string.format("%08x-%04x-%04x-%04x-%012x", a, b & 0xffff, b >> 16,
        string.unpack(">I2", tail), (string.unpack(">I6", tail, 3)))
end

local function first(data, key)
    local rows = data and data:get_field(key)
    return rows and arrays.length(rows) == 1 and arrays.entry(rows, 0)
end

local function number(row, key)
    local serial = row and row:get_field(key)
    return serial and serial:get_field("_Value")
end

local function drop(held)
    if held then
        while #held > 0 do
            refs.drop(held[#held])
            held[#held] = nil
        end
    end
end

local function hold(held, item)
    held[#held + 1] = refs.hold(assert(item))
end

local function report(where, err)
    local ok, core = pcall(require, "ascendance.core")
    if ok then
        core.fail(where, err)
    else
        log.error("[Ascendance] " .. where .. ": " .. tostring(err))
    end
end

local function forget(watch)
    watch.ready = false
    drop(watch.sample)
    watch.sample = nil
end

-- PEQ feeds the game's delivery service. Take our three parsed objects before the Event cache owns them.
local function receive(args, watch, quest, layout)
    local row = {
        manager = sdk.to_managed_object(args[2]):get_address(),
        stream = sdk.to_managed_object(args[3]),
        quest = quest,
        layout = layout,
    }

    local ok, err = pcall(function()
        assert(row.stream and row.stream:get_type_definition():is_a("app.user_data.StreamQuestData")
            and quest:get_type_definition():is_a("app.user_data.QuestData")
            and layout:get_type_definition():is_a("app.user_data.EnemyLayoutDataBossZako"), "Unexpected PEQ delivery type")
        hold(row, row.stream)
        hold(row, row.quest)
        hold(row, row.layout)
    end)

    if not ok then
        drop(row)
        error(err)
    end

    local previous = watch.sample
    watch.sample, watch.ready = row, true
    drop(previous)
end

local function lookup(args)
    local quest = sdk.to_managed_object(args[4])
    local id = number(quest, "_MissionId")
    local watch = watching[id]
    if not watch then
        return
    end

    local msg = quest:get_field("_QuestMsg")
    local title = msg and msg:get_field("_TitleMsg")
    local layout = sdk.to_managed_object(args[5])
    local group = layout and layout:get_field("_SubBossLayoutID")
    local key = group and group:get_field("_ID")
    if not title or not key or guid(title) ~= watch.title or guid(key) ~= watch.layout then
        forget(watch)
        report("PEQ delivery", "another PEQ quest uses mission ID " .. tostring(id))
        return
    end

    local ok, err = pcall(receive, args, watch, quest, layout)
    if not ok then
        forget(watch)
        report("PEQ delivery", err)
    end

    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function install()
    refs = require("ascendance.enemy.refs")
    local manager = sdk.find_type_definition("app.MissionManager")
    local method = assert(manager and manager:get_method("addStreamQuestCache"), "PEQ delivery method unavailable")

    sdk.hook(method, function(args)
        local ok, result = pcall(lookup, args)
        if ok then
            return result
        end

        report("PEQ delivery", result)
    end)

    re.on_script_reset(function()
        for _, watch in pairs(watching) do
            forget(watch)
        end
    end)

    installed = true
end

function peq.watch(fixed, title, layout)
    if not loader() then
        return
    end

    if not installed then
        local ok, reason = pcall(install)
        if not ok then
            report("PEQ hook", reason)
            return
        end
    end

    assert(not watching[fixed], "Duplicate PEQ mission")

    local watch = {
        title = title,
        layout = layout,
        ready = false,
    }

    watching[fixed] = watch

    if pcall(require, "ascendance.core") then
        return watch
    end
end

local function check_stream(stream, mission, entry)
    assert(number(stream, "_MissionTypeSerial") == number(mission, "_MissionTypeSerial"), "PEQ quest category changed")

    for _, key in ipairs({ "_IsSetWorldTimeQuest", "_WorldTimeHourQuest", "_WorldTimeMinuteQuest", "_IsFixWorldTimeQuest" }) do
        assert(stream:get_field(key) == mission:get_field(key), "PEQ quest time changed")
    end

    local weather = first(stream, "_SetEnvironmentDataList")
    local expected = first(mission, "_QuestEnvironmentData")
    assert(weather and expected and weather:get_type_definition():is_a("app.StoryUtil.EnvironmentDataParts")
        and number(weather, "_StageType") == number(expected, "_StageType")
        and number(weather, "_EnvType") == number(expected, "_EnvType") and weather:get_field("_IsFixEnv") == true
        and weather:get_field("_IsTransitionEnv") == false, "PEQ weather changed")

    local actor = stream:get_field("_EmSetData")
    local tag = actor and actor:get_field("_EmSet_AnimalTag")
    local mask = entry:get_field("_EmSet_AnimalTag")
    assert(tag and mask and tag:get_type_definition():is_a("app.cEnemyLayoutTagAnimal")
        and number(tag, "_FieldID") == number(mask, "_FieldID")
        and tag:get_field("_Value") == mask:get_field("_Value"), "PEQ wildlife mask changed")
end

local function set(row, field, value)
    row:set_field(field, value)
    assert(same(row:get_field(field), value), "Could not set " .. field)
end

-- Free quests need MissionData for their objectives and a catalog row for the Optional list.
function peq.bind(ticket)
    local watch = watching[ticket.fixed]
    local sample = watch and watch.sample
    local api = loader()
    assert(api and sample and watch.ready and ticket.manager == sample.manager, "Waiting for PEQ delivery")
    assert(api.get_mission_fixed_id_from_id(ticket.id) == ticket.fixed, "PEQ mission mapping changed")

    local mission = ticket.mission
    local entry = assert(first(first(mission, "_EnemySetDataList"), "_EmSetDataList"), "Unexpected placement count")
    assert(entry:get_type_definition():is_a("app.user_data.MissionData.EmSetDataParts"), "Unexpected PEQ placement")
    local layout = entry:get_field("_EmSet_BossZako")
    check_stream(sample.stream, mission, entry)

    assert(guid(layout:get_field("_SubBossLayoutID"):get_field("_ID")) == watch.layout
        and guid(ticket.quest:get_field("_QuestMsg"):get_field("_TitleMsg")) == watch.title, "PEQ package mismatch")

    local held = { entry = entry, quest = ticket.quest, layout = layout, source = sample }
    ticket.delivery = held
    hold(held, held.quest)
    hold(held, held.layout)
    hold(held, sample.stream)
    hold(held, sample.quest)
    hold(held, sample.layout)

    set(entry, "_EmSet_BossZako", sample.layout)
    set(mission, "_QuestData", sample.quest)
    ticket.quest = sample.quest
end

function peq.current(ticket)
    local watch = watching[ticket.fixed]
    local held = ticket.delivery
    return held and watch and watch.ready and watch.sample == held.source and held.source.manager == ticket.manager
        and loader() ~= nil
        and same(held.source.quest, ticket.quest) and same(held.source.layout, held.entry:get_field("_EmSet_BossZako"))
end

local function detach(row, key, prior, ours)
    local value = row:get_field(key)
    if not same(value, prior) then
        assert(same(value, ours), "Another owner changed " .. key)
        set(row, key, prior)
    end
end

function peq.unbind(ticket)
    local held = ticket.delivery
    if held then
        detach(ticket.mission, "_QuestData", held.quest, held.source.quest)
        detach(held.entry, "_EmSet_BossZako", held.layout, held.source.layout)
        ticket.quest = held.quest
        drop(held)
        ticket.delivery = nil
    end
end

return peq
