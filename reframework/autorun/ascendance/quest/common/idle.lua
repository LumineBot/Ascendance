local core = require("ascendance.core")
local guards = require("ascendance.quest.common.guards")
local idle = {}

local methods = {
    director = { "app.MissionManager", "get_QuestDirector()" },
    active = { "app.cQuestDirector", "get_QuestData()" },
    flow = { "app.cQuestDirector", "get_CurFlow()" },
    param = { "app.cQuestDirector", "get_Param()" },
    counter = { "app.GUIManager", "isEndQuestCounterFlow()" },
    result = { "app.GUIManager", "IsQuestResultFlow(System.Boolean)" },
}

local API = core.api(methods)
local lastPlaying

function idle.offline()
    return guards.local_session()
end

-- Several callbacks ask every frame. Only a passed check is reused, for 0.1 seconds.
function idle.playing(full)
    local now = os.clock()
    if not full and lastPlaying and now >= lastPlaying and now - lastPlaying < 0.1 then
        return true
    end

    local ok = guards.local_session()
    lastPlaying = ok and now or nil
    return ok
end

local function ready()
    if not guards.player() then
        return false
    end

    local manager = sdk.get_managed_singleton("app.MissionManager")
    local director = manager and manager:call(API.director)
    local param = director and director:call(API.param)
    local gui = sdk.get_managed_singleton("app.GUIManager")
    if not gui or not param then
        return false
    end

    if director:call(API.active) ~= nil then
        return false
    end

    if director:call(API.flow) ~= nil or director:get_field("_NextFlow") ~= nil then
        return false
    end

    if param:get_field("IsSetup") ~= false or param:get_field("IsGoQuestSeamless") ~= false then
        return false
    end

    if director:get_field("IsQuestRetry") ~= false or director:get_field("IsQuestRetrySceneJump") ~= false
        or director:get_field("IsQuestEndSceneJump") ~= false then
        return false
    end

    if director:get_field("IsQuestInviteSceneJump") ~= false or director:get_field("IsInviteQuestAccept") ~= false
        or director:get_field("IsInviteQuestGo") ~= false then
        return false
    end

    if gui:call(API.counter) ~= true then
        return false
    end

    if gui:call(API.result, true) ~= false then
        return false
    end

    return true
end

function idle.poll()
    if not idle.offline() then
        return false, false
    end

    return true, ready()
end

function idle.available()
    local _, ok = idle.poll()
    return ok
end

-- Background retries only. Admission and cleanup check the current state.
function idle.due(state)
    local now = os.clock()
    local last = state.lastIdleCheck
    if last and now >= last and now - last < 0.25 then
        return false
    end

    state.lastIdleCheck = now
    return true
end

return idle
