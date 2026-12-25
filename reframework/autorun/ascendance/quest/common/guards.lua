local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local guards = {}

local bindings = {
    session = { "app.NetworkManager", "get_SessionService()" },
    capacity = { "app.QuestUtil", "getQuestMaxJoinNumOnData(app.MissionIDList.ID)" },
    analytics = { "app.NetworkManager", "get_AnalysisLogService()" },
    multi = { "app.Net_SessionService", "isMultiplay(app.net_session_manager.SESSION_TYPE)" },
    users = { "app.SaveDataManager", "get_UserSaveData()" },
    busy = { "app.SaveDataManager", "get_IsSaveLoadFlowRunning()" },
    mission = { "app.savedata.cUserSaveParam", "get_Mission()" },
    flag = { "ace.Bitset", "isOn(System.Int32)" },
    profile = { "app.savedata.cHunterProfileParam", "addCount(app.HunterProfileDef.COUNT_TYPE)" },
    medal = { "app.HunterProfileUtil.<>c__DisplayClass22_0", "<addCount>b__0(app.user_data.MedalData.cData)" },
}

local API = core.api(bindings)
local quest = core.enum("app.net_session_manager.SESSION_TYPE", "QUEST")

-- A shared field is a quest session as well (isLinkPartySync, 0x6dd10d0).
function guards.local_session()
    local net = sdk.get_managed_singleton("app.NetworkManager")
    local session = net and net:call(API.session)
    if not session then
        return false
    end

    if session:call(API.multi, quest) ~= false then
        return false
    end

    return true
end

local autosave = {
    ["app.SaveDataManager.cFlowAutoSaveStart"] = true,
    ["app.SaveDataManager.cFlowAutoSaveCheckDetail"] = true,
    ["app.SaveDataManager.cFlowSystemAutoSave"] = true,
    ["app.SaveDataManager.cFlowUserAutoSave"] = true,
}

-- goQuest queues an autosave at 0x603b3a3. Both slots count as busy at 0xb8fd350.
local function saving(save)
    local current, pending = save:get_field("_CurFlow"), save:get_field("_NextFlow")
    return (current or pending) and (not current or autosave[current:get_type_definition():get_full_name()])
        and (not pending or autosave[pending:get_type_definition():get_full_name()])
end

-- getCurrentUserSaveData indexes the array without checking the current slot (base 0x40c52eb).
function guards.player(address, attached)
    local save = sdk.get_managed_singleton("app.SaveDataManager")
    local index = save and save:get_field("CurrentUserDataIndex")
    if not index or index < 0 or not save:get_field("_UserSaveData") then
        return nil
    end

    if save:call(API.busy) ~= false and not (address and attached and saving(save)) then
        return nil
    end

    local users = save:call(API.users)
    local player = users and index < arrays.length(users) and arrays.entry(users, index)
    local active = player and player:get_field("Active")
    if active and active ~= 0 and (not address or address == player:get_address()) then
        return index, player
    end

    return nil
end

local function unset(bits, start, count)
    local raw = bits and bits:get_field("_Value")
    if not raw or start < 0 or start + count > arrays.length(raw) * 32 then
        return false
    end

    for i = start, start + count - 1 do
        if bits:call(API.flag, i) ~= false then
            return false
        end
    end

    return true
end

-- checkMissionClearFlag can hide a set bit behind another objective (base 0x3e3f78c).
function guards.unused(id, player)
    local data = player and player:call(API.mission)
    if not data then
        return false
    end

    for _, key in ipairs({ "_QuestActiveFlag", "_QuestFailedFlag", "_QuestCheckFlag", "_QuestClearFlag", "_MissionClearFlag" }) do
        if not unset(data:get_field(key), id, 1) then
            return false
        end
    end

    -- Objective flags use twenty bits per mission (base 0x3e3fc58).
    return unset(data:get_field("_ObjectiveClearFlag"), id * 20, 20)
end

local writers = {
    { "app.cSaveDataHelper_MissionParam", "onQuestCheckFlag(app.MissionIDList.ID, System.Int32)" },
    { "app.cSaveDataHelper_MissionParam", "offQuestCheckFlag(app.MissionIDList.ID, System.Int32)" },
    { "app.cSaveDataHelper_MissionParam", "onQuestActiveFlag(app.MissionIDList.ID, System.Int32)" },
    { "app.cSaveDataHelper_MissionParam", "offQuestActiveFlag(app.MissionIDList.ID, System.Int32)" },
    { "app.cSaveDataHelper_MissionParam", "onQuestClearFlag(app.MissionIDList.ID, System.Int32)" },
    { "app.cSaveDataHelper_MissionParam", "offQuestClearFlag(app.MissionIDList.ID, System.Int32)" },
    { "app.cSaveDataHelper_MissionParam", "onQuestFailedFlag(app.MissionIDList.ID, System.Int32)" },
    { "app.cSaveDataHelper_MissionParam", "offQuestFailedFlag(app.MissionIDList.ID, System.Int32)" },
    { "app.cSaveDataHelper_MissionParam", "onMissionClearFlag(app.MissionIDList.ID, System.Int32)" },
    { "app.cSaveDataHelper_MissionParam", "offMissionClearFlag(app.MissionIDList.ID, System.Int32)" },
    { "app.cSaveDataHelper_MissionParam", "onObjectiveClearFlag(app.MissionIDList.ID, System.Int32, System.Int32)" },
    { "app.cSaveDataHelper_MissionParam", "onObjectiveClearFlagNoSave(app.MissionIDList.ID, System.Int32, System.Int32)" },
    { "app.cSaveDataHelper_MissionParam", "setOffObjectiveClearFlag(app.MissionIDList.ID, System.Int32, System.Int32)" },
    { "app.cSaveDataHelper_MissionParam", "onWhileClearObjectiveClearFlag(app.MissionIDList.ID)" },
}

local function analytics()
    local net = sdk.get_managed_singleton("app.NetworkManager")
    return net and net:call(API.analytics)
end

function guards.log_ready()
    local service = analytics()
    return service and service:get_field("_StoreAnalysisQuestParam") == nil
end

local publication = {
    log_start = { "app.AnalysisLogService", "startQuestLog()" },
    log_end = { "app.AnalysisLogService", "endQuestLog()" },
    status = { "app.Net_SessionService", "sendAcceptQuestType(System.Boolean)" },
    request = { "app.Net_UserInfoManager", "requestSendQuestInfo(System.Boolean, System.Boolean)" },
    publish = { "app.Net_UserInfoManager", "isSendQuestInfo(System.Boolean)" },
    invite = { "app.NetworkRequestManager",
        "inviteLinkPartyQuest(System.Action`2<System.Boolean,app.NETWORK_ERROR_CODE>)" },
}

local ride = core.enum("app.HunterProfileDef.COUNT_TYPE", "RIDE")
local stealth = core.enum("app.HunterProfileDef.COUNT_TYPE", "STEALTH")
local weak = core.enum("app.HunterProfileDef.COUNT_TYPE", "WEAK_ATTACK")
local installed = {}
local requests = {}

-- decideQuest takes the offline order below two players (0x9d5dde6). The data keeps the beta's four.
function guards.single(ctx, ticket)
    requests[ctx] = ticket and { ticket = ticket } or nil
end

-- The Link Party callback also tries to open a quest. Its single-player branch is at 0x8b211ae.
local function solo_capacity(active, claimed)
    if installed.capacity then
        return
    end

    local create = assert(sdk.find_type_definition("app.Net_SessionService"):get_method("createQuestSessionImmediateSys"))
    local capacity = assert(sdk.find_type_definition("app.QuestUtil"):get_method(assert(API.capacity)))

    sdk.hook(create, function(args)
        local ctx = sdk.to_int64(args[1])
        local frame = thread.get_hook_storage()
        frame.ctx, frame.previous = ctx, requests[ctx]
        requests[ctx] = nil

        local ticket, quest = active()
        if ticket and quest and claimed(ticket) then
            local net = sdk.get_managed_singleton("app.NetworkManager")
            local service = net and net:call(API.session)
            if service and service:get_address() == sdk.to_int64(args[2]) then
                frame.ticket, frame.quest = ticket, quest:get_address()
                requests[ctx] = frame
            end
        end
    end, function(result)

        local frame = thread.get_hook_storage()
        requests[frame.ctx] = frame.previous
        return result
    end)

    sdk.hook(capacity, function(args)
        local ctx = sdk.to_int64(args[1])
        local request = requests[ctx]
        if request and request.ticket.id == (sdk.to_int64(args[2]) & 0xffffffff) then
            requests[ctx] = nil
            local ticket, quest = active()

            if not request.quest
                or ticket == request.ticket and quest and quest:get_address() == request.quest and claimed(ticket) then
                thread.get_hook_storage().solo = true
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end
    end, function(value)

        return thread.get_hook_storage().solo and sdk.to_ptr(1) or value
    end)

    installed.capacity = true
end

function guards.protect(owns, active, claimed)
    if not (ride and stealth and weak and API.profile and API.medal and claimed) then
        return false
    end

    local hooks = core.api(writers)

    for i = 1, #writers do
        if not hooks[i] then
            return false
        end
    end

    solo_capacity(active, claimed)

    local function combat_profile(kind)
        if kind ~= ride and kind ~= stealth and kind ~= weak then
            return
        end

        local ticket = active()
        if ticket and ticket.live and claimed(ticket) then
            local index, player = guards.player(ticket.user, true)
            if index == ticket.player and player then
                return player:get_field("_HunterProfile")
            end
        end
    end

    -- checkQuestAward records combat counts before results (base 0x8af0c3d, 0x5a26c36).
    if not installed.profile then
        core.shared_pre(bindings.profile[1], API.profile, function(args)
            local profile = combat_profile(sdk.to_int64(args[3]) & 0xffffffff)
            if profile and profile:get_address() == sdk.to_int64(args[2]) then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end)

        installed.profile = true
    end

    -- A threshold already met can unlock a medal even without a new count (base 0xa06c525, 0x8af824d).
    if not installed.medal then
        sdk.hook(sdk.find_type_definition(bindings.medal[1]):get_method(API.medal), function(args)
            local predicate = sdk.to_managed_object(args[2])
            if predicate and combat_profile(predicate:get_field("countType")) then
                thread.get_hook_storage().blocked = true
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end, function(result)

            return thread.get_hook_storage().blocked and sdk.to_ptr(0) or result
        end)

        installed.medal = true
    end

    -- Quest, lobby and link sends all use isSendQuestInfo (base 0xa37b374/81c/e93).
    local network = core.api(publication)

    for key, pair in pairs(publication) do
        if not network[key] then
            return false
        end

        if not installed[key] then
            local function before(args)
                local ticket = active()
                if ticket then
                    -- Quest logs include the targets even before the server check (base 0x90c8a4f).
                    if key == "log_start" or key == "log_end" then
                        local service = analytics()
                        if not claimed(ticket) or not service or sdk.to_int64(args[2]) ~= service:get_address() then
                            return
                        end
                    end

                    if key == "publish" then
                        thread.get_hook_storage().blocked = true
                    end

                    return sdk.PreHookResult.SKIP_ORIGINAL
                end
            end

            local function after(retval)
                return thread.get_hook_storage().blocked and sdk.to_ptr(0) or retval
            end

            sdk.hook(sdk.find_type_definition(pair[1]):get_method(network[key]), before, key == "publish" and after or nil)
            installed[key] = true
        end
    end

    local function block_write(args)
        local id = sdk.to_int64(args[3]) & 0xffffffff
        if owns(id) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end

    local owner = sdk.find_type_definition("app.cSaveDataHelper_MissionParam")

    for i, method in ipairs(hooks) do
        if not installed[i] then
            sdk.hook(owner:get_method(method), block_write)
            installed[i] = true
        end
    end

    return true
end

return guards
