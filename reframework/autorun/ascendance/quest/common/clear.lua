local core = require("ascendance.core")
local clear = {}

local bindings = {
    active = { "app.MissionManager", "get_ActiveQuestData()" },
    id = { "app.cActiveQuestData", "get_MissionId()" },
    data = { "app.cActiveQuestData", "get_QuestData()" },
    mission = { "app.SoundMusicManager", "get_Mission()" },
    music = { "app.MissionMusicManager", "get_Quest()" },
    actions = { "app.MissionMusicManager.QuestMusicManager", "get_QuestActionData()" },
    execute = { "app.MissionMusicManager.QuestMusicManager",
        "executeQuestAction(app.snd_user_data.SoundMusicQuestActionListData.QuestEvent)" },
    select = { "app.snd_user_data.SoundMusicQuestActionListData", "getClearBGMTypeStateInfo(app.QuestDef.CLEAR_BGM_TYPE)" },
    queue = { "app.SoundMusicManagerBase`1<app.SoundMusicManager>", "get_SendRequest()" },
    state = { "app.SoundMusicManagerBase`1.RequestQueue<app.SoundMusicManager>",
        "setState(System.UInt32, System.UInt32, System.Single)" },
}

local API = core.api(bindings)
local DEFAULT = core.enum("app.QuestDef.CLEAR_BGM_TYPE", "DEFAULT")
local FIXED = core.enum("app.QuestDef.CLEAR_BGM_TYPE_Fixed", "DEFAULT")
local KILL = core.enum("app.QuestDef.QUEST_TARGET_Fixed", "EM_BOSS_KILL")
local HUNT = core.enum("app.QuestDef.QUEST_TARGET_Fixed", "EM_BOSS_HUNTING")
local CLEAR = core.enum("app.snd_user_data.SoundMusicQuestActionListData.QuestEvent", "Clear")
local COLLAB = core.enum("app.snd_user_data.SoundMusicQuestActionListData.QuestEvent", "Clear_Collab_00")
local FINISH = core.enum("app.snd_user_data.SoundMusicQuestActionListData.QuestEvent", "ClearEnd")
local GROUP, MASTER = 2478370159, 2948536841
local MIX, START, END = 3846688721, 1754255536, 3035183446
local owners = {}
local pending, installed

local function state_is(state, id)
    return state and state:get_type_definition():is_a("soundlib.SoundStateInfo")
        and state:get_field("_StateGroupId") & 0xffffffff == GROUP
        and state:get_field("_StateId") & 0xffffffff == id
end

local function current()
    local manager = sdk.get_managed_singleton("app.MissionManager")
    return manager and manager:call(API.active)
end

local function manager()
    local sound = sdk.get_managed_singleton("app.SoundMusicManager")
    local mission = sound and sound:call(API.mission)
    return mission and mission:call(API.music), sound and sound:call(API.queue)
end

function clear.ready(ticket)
    local t = ticket and owners[ticket.id]
    if not t or t.ticket ~= ticket or ticket.quest:get_field("_ClearBGM") ~= FIXED then
        return false
    end

    local music, queue = manager()
    return queue ~= nil and core.same(music, t.music) and core.same(music:call(API.actions), t.actions)
        and state_is(t.state, MASTER)
end

local function select_state(args)
    if not next(owners) or sdk.to_int64(args[3]) & 0xffffffff ~= DEFAULT then
        return
    end

    local active = current()
    local t = active and owners[active:call(API.id)]
    if t and not pending and sdk.to_int64(args[2]) == t.actions:get_address()
        and core.same(t.ticket.quest, active:call(API.data)) and t.matches(active) and clear.ready(t.ticket) then
        local storage = thread.get_hook_storage()
        storage.clear, storage.active = t, active:get_address()
    end
end

-- The beta selects the MR row before the ordinary clear table at 0x5e386cc.
local function selected(result)
    local storage = thread.get_hook_storage()
    local t = storage.clear
    if t and owners[t.ticket.id] == t and state_is(sdk.to_managed_object(result), 1160234136) then
        pending, t.active = t, storage.active
        return sdk.to_ptr(t.state:get_address())
    end

    return result
end

local function action(args)
    local t = pending
    if not t or sdk.to_int64(args[2]) ~= t.music:get_address() then
        return
    end

    local event = sdk.to_int64(args[3]) & 0xffffffff
    if (t.started and event ~= FINISH) or (not t.started and event ~= CLEAR and event ~= COLLAB) then
        return
    end

    local active = current()
    if event ~= FINISH and (not active or active:get_address() ~= t.active or not t.matches(active)) then
        return
    end

    if event == FINISH and active and active:call(API.data) and active:get_address() ~= t.active then
        return
    end

    local storage = thread.get_hook_storage()
    storage.clear, storage.event = t, event
end

local function finish(t)
    if t.started then
        local music, queue = manager()
        assert(queue and core.same(t.music, music), "quest music changed")
        queue:call(API.state, MIX, END, 0.0)
    end

    pending, t.active, t.started = nil, nil, nil
end

local function execute()
    local storage = thread.get_hook_storage()
    local t = storage.clear
    if t and t == pending then
        if storage.event == FINISH then
            finish(t)
            return
        end

        -- The EX emote uses its own trigger at 0x5e384d1 and shares ClearEnd.
        if storage.event == CLEAR then
            local music, queue = manager()
            assert(queue and core.same(t.music, music), "quest music changed")
            queue:call(API.state, MIX, START, 2.0)
        end

        t.started = true
    end
end

local function hook(key, pre, post)
    local td = sdk.find_type_definition(bindings[key][1])
    sdk.hook(td:get_method(API[key]), function(args)
        core.guard("quest music", pre, args)
    end, function(result)

        return core.guard("quest music", post, result) or result
    end)
end

function clear.install()
    if installed == nil then
        installed = false
        hook("select", select_state, selected)
        hook("execute", action, execute)
        installed = true
    end

    assert(installed, "quest music hooks")
    return true
end

local function prepare(t)
    assert(DEFAULT == 0 and FIXED == 0 and CLEAR == 1 and FINISH == 5 and COLLAB == 10, "quest music event mismatch")
    local target = t.ticket.quest:get_field("_ClearCondition"):get_field("_TargetType")
    assert(KILL and HUNT and (target == KILL or target == HUNT), "unexpected quest target")
    assert(t.ticket.quest:get_field("_ClearBGM") == FIXED, "unexpected quest clear music")

    for key in pairs(bindings) do
        assert(API[key], key)
    end

    local music, queue = manager()
    assert(music and queue, "quest music unavailable")
    t.music, t.actions = music, music:call(API.actions)
    local _, existing = next(owners)
    if existing then
        assert(core.same(existing.actions, t.actions) and core.same(existing.music, music), "quest music owner changed")
    else
        assert(state_is(t.actions:call(API.select, DEFAULT), 1160234136), "quest clear state changed")
    end

    t.state = sdk.create_instance("soundlib.SoundStateInfo"):add_ref()
    t.state:set_field("_StateGroupId", GROUP)
    t.state:set_field("_StateId", MASTER)
    assert(state_is(t.state, MASTER), "quest music row")

    clear.install()
end

function clear.prepare(ticket, matches)
    if not ticket or not ticket.id or owners[ticket.id] or type(matches) ~= "function" then
        return nil, "quest music owner unavailable"
    end

    local t = { ticket = ticket, matches = matches }
    local ok, reason = pcall(prepare, t)
    if not ok then
        if t.state then
            t.state:release()
        end

        return nil, reason
    end

    owners[ticket.id] = t
    return true
end

function clear.cleanup(ticket)
    local t = ticket and owners[ticket.id]
    if not t or t.ticket ~= ticket then
        return false
    end

    if pending == t then
        finish(t)
    end

    t.state:release()
    owners[ticket.id] = nil
    return true
end

return clear
