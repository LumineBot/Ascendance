local core = require("ascendance.core")
local refs = require("ascendance.enemy.refs")
local guards = require("ascendance.quest.common.guards")
local peq = require("ascendance.quest.common.peq")
local idle = require("ascendance.quest.common.idle")
local arrays = require("ascendance.enemy.arrays")
local catalog = {}

local bindings = {
    frame = { "via.Application", "get_FrameCount()" },
    rescue = { "app.QuestUtil", "isNetworkRescure()" },
    install = { "app.cMissionCatalogHolder", "setMissionPackage(app.user_data.MissionResident)" },
    remove = { "app.cMissionCatalogHolder", "removeMissionPackage(app.user_data.MissionResident)" },
    mission = { "app.MissionManager", "getMissionData(app.MissionIDList.ID)" },
    kind = { "app.MissionManager", "getMissionTypeFromID(app.MissionIDList.ID)" },
    active = { "app.MissionManager", "get_ActiveQuestData()" },
    create = { "app.MissionManager", "getQuestDataFromMissionId(app.MissionIDList.ID)" },
    id = { "app.user_data.QuestData", "getMissionId()" },
    stream_count = { "System.Collections.Generic.List`1<app.cStreamQuestData>", "get_Count()" },
    stream_item = { "System.Collections.Generic.List`1<app.cStreamQuestData>", "get_Item(System.Int32)" },
    stream_id = { "app.cStreamQuestData", "get_MissionID()" },
    active_id = { "app.cActiveQuestData", "get_MissionId()" },
    active_kind = { "app.cActiveQuestData", "get_MissionType()" },
    active_quest = { "app.cActiveQuestData", "get_QuestData()" },
    list = { "app.GUI050000QuestListParts", "getQuestViewDataList_Free()" },
    sort = { "app.GUI050000QuestListParts.<>c__DisplayClass82_0", "<setSortFree>b__1(app.cGUIQuestViewData)" },
    init = { "app.cGUIQuestViewData", ".ctor(app.cActiveQuestData)" },
    category = { "app.cGUIQuestViewData", "get_QuestCategory()" },
    view_id = { "app.cGUIQuestViewData", "get_MissionID()" },
    count = { "System.Collections.Generic.List`1<app.cGUIQuestViewData>", "get_Count()" },
    item = { "System.Collections.Generic.List`1<app.cGUIQuestViewData>", "get_Item(System.Int32)" },
    add = { "System.Collections.Generic.List`1<app.cGUIQuestViewData>", "Add(app.cGUIQuestViewData)" },
    counter_ended = { "app.GUIManager", "isEndQuestCounterFlow()" },
    result_open = { "app.GUIManager", "IsQuestResultFlow(System.Boolean)" },
    jump = { "app.cCheckSceneJump", "enter()" },
    director = { "app.cQuestFlowPartsBase", "get_Owner()" },
    current = { "app.cQuestDirector", "get_QuestData()" },
    old = { "app.cQuestDirector", "get_OldActiveQuestData()" },
    clear_old = { "app.cQuestDirector", "finalizeOldActiveQuestData()" },
    previous = { "app.cQuestDirector", "get_PrevQuestDataQuestCounter()" },
    set_previous = { "app.cQuestDirector", "set_PrevQuestDataQuestCounter(app.cActiveQuestData)" },
    decide = { "app.GUI050000QuestListParts.cQuestList_ViewParts", "onDecide(via.gui.Control, via.gui.SelectItem, System.Int32)" },
    force = { "app.GUI050000QuestListParts", "forceSelectedQuestDecide()" },
    views = { "app.GUI050000QuestListParts", "get_ViewQuestDataList()" },
    select = { "app.GUI050000QuestListParts", "decideQuest(app.cGUIQuestViewData)" },
    invite = { "app.cGUICommonMenu_AddMember", "isEnable(System.Guid)" },
    open = { "app.cGUICreateQuestSessionHelper", "execute()" },
    alone = { "System.Action", "Invoke()" },
    view = { "app.cGUIQuestViewData", "get_ActiveQuestData()" },
    order = { "app.GUI050001", "orderQuest()" },
    parameter = { "app.GUI050001", "get_QuestOrderParam()" },
    flow_order = { "app.GUIFlowGUI050001View.cGUI050001ViewFlowBase", "get_QuestOrderParam()" },
    flow_context = { "app.GUIFlowGUI050001View.cGUI050001ViewFlowBase", "get_OwnerFlowContext()" },
    counter_order = { "app.GUIFlowQuestCounter.cContext", "get_OrderParam()" },
    accepted = { "app.GUIFlowQuestCounter.cContext", "set_IsAceept(System.Boolean)" },
    setup = { "app.GUIFlowGUI050001View.Flow.Order", "beforeOrderQuest()" },
    begin = { "app.GUIFlowGUI050001View.Flow.OrderHost", "stateStart()" },
    confirm = { "app.GUIFlowGUI050001View.Flow.OrderHost", "stateAccept()" },
    fail = { "app.GUIFlowGUI050001View.Flow.OrderHost", "faildCreateQuestSession(app.NETWORK_ERROR_CODE)" },
    set_order = { "app.GUIManager", "setQuestOrderParam(app.cGUIQuestOrderParam, System.Boolean)" },
    panels = { "ace.GUIManagerBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "getGUI(app.GUIID.ID)" },
    depart = { "app.GUIUtilApp.QuestUtil", "questDepartInOffline()" },
    host_depart = { "app.GUIUtilApp.QuestUtil", "questDepartAsHost()" },
    start_depart = { "app.GUI050002", "QuestDepart()" },
    sync_depart = { "app.GUI050002", "SyncQuestDepart()" },
    late_depart = { "app.GUI050002", "questDepartForLateJoin()" },
    accept = { "app.cQuestDirector", "acceptQuest(app.cActiveQuestData, app.cQuestAcceptArg, System.Boolean, System.Boolean)" },
    argument = { "app.cActiveQuestData", "get_AcceptArg()" },
    cancel = { "app.cQuestDirector", "requestQuestCancel(System.Boolean, System.Boolean, System.Boolean, System.Boolean, System.Boolean)" },
    go = { "app.cQuestDirector", "goQuest(System.Boolean, System.Boolean, System.Boolean, System.Boolean)" },
    session_go = { "app.net_quest_session.cQuestSession", "goQuest(System.Boolean, System.Boolean, System.Byte, System.Boolean)" },
}

local API = core.api(bindings)
local free = core.enum("app.MissionTypeList.TYPE", "FREEQUEST")
local free_fixed = core.enum("app.MissionTypeList.TYPE_Fixed", "FREEQUEST")
local category = core.enum("app.GUI050000.QUEST_TYPE", "FREE")
local invalid = core.enum("app.MissionTypeList.TYPE", "INVALID")
local limit = core.enum("app.MissionIDList.ID", "MAX")
local counter = core.enum("app.cGUIQuestOrderParam.QUEST_ORDER_FROM", "QUEST_COUNTER")
local start = core.enum("app.cGUIQuestOrderParam.QUEST_START_TYPE", "QUEST_COUNTER")
local none = core.enum("app.NETWORK_ERROR_CODE", "NONE")
local panel_id = core.enum("app.GUIID.ID", "UI050002")
local tickets = {}
local frame, rendered, initial = nil, 0, nil
local claim, admitted, admissionDirector

function catalog.claimed(ticket)
    return ticket ~= nil and claim == ticket
end

-- acceptQuest stores the order's wrapper at 0x603a6c1. Retry forwards that same wrapper at 0x9705416.
function catalog.accepted(ticket, active)
    return catalog.claimed(ticket) and (ticket.pending == true or ticket.live == true)
        and active ~= nil and admitted == active:get_address()
end

local ids = sdk.find_type_definition("app.MissionIDList")
local fixedIDs, runtimeIDs = ids:get_field("FixedToID"), ids:get_field("IDToFixed")

local function mapping(id, fixed)
    local forward = fixedIDs:get_data(nil)
    local reverse = runtimeIDs:get_data(nil)
    return forward and reverse and forward:call("ContainsKey", fixed) and reverse:call("ContainsKey", id)
        and forward:call("get_Item", fixed) == id and reverse:call("get_Item", id) == fixed
end

local function collision(list, id, memo, stamp, seen)
    local count = list:call(API.stream_count)
    local version = memo and list:get_field("_version")
    if version and memo.frame == stamp and memo.address == list:get_address()
        and memo.version == version and memo.count == count then
        return false
    end

    for i = 0, count - 1 do
        local stream = list:call(API.stream_item, i)
        if stream then
            local key = stream:call(API.stream_id)

            if seen then
                seen[key] = true
            elseif key == id then
                return true
            end
        end
    end

    if version then
        memo.frame, memo.address, memo.version, memo.count = stamp, list:get_address(), version, count
    end

    return false
end

local function streaming(manager, id, memo, seen)
    local stamp = memo and frame:call(nil)

    for _, key in ipairs({ "_StreamQuestListData", "_StreamQuestListDataCache" }) do
        local list = manager:get_field(key)
        if list then
            if stamp and not memo[key] then
                memo[key] = {}
            end

            if collision(list, id, stamp and memo[key], stamp, seen) then
                return true
            end
        end
    end

    return false
end

-- Both package methods index the catalog and type cache without a bounds check.
local function holder(manager)
    local owner = manager and manager:get_field("_Catalog")
    local list = owner and owner:get_field("_MissionListData")
    local rows = list and list:get_field("_DataList")
    local cache = manager and manager:get_field("_MissionTypeCacheData")
    if rows and cache and arrays.length(rows) == limit and arrays.length(cache) == limit
        and manager:get_field("_MissionValidData") and manager:get_field("_StoryMissionValidData")
        and manager:get_field("_MissionValidData_OtherQuest") then
        return owner
    end
end

local function package_row(resident)
    local list = resident and resident:get_field("_MissionListData")
    local rows = list and list:get_field("_DataList")
    if rows and arrays.length(rows) == 1 then
        return arrays.entry(rows, 0)
    end
end

local function same_package(ticket)
    return core.same(package_row(ticket.resident), ticket.mission)
        and ticket.mission:get_field("_MissionIDSerial"):get_field("_Value") == ticket.fixed
        and ticket.mission:get_field("_MissionTypeSerial"):get_field("_Value") == free_fixed
        and core.same(ticket.mission:get_field("_QuestData"), ticket.quest) and ticket.quest:call(API.id) == ticket.id
end

local function owns(ticket, manager)
    local owner = holder(manager)
    return owner ~= nil and ticket.manager == manager:get_address() and ticket.owner == owner:get_address()
        and core.same(manager:call(API.mission, ticket.id), ticket.mission)
end

local function protected(id)
    local ticket = tickets[id]
    if ticket then
        local ok, owned = pcall(owns, ticket, sdk.get_managed_singleton("app.MissionManager"))
        if not ok then
            core.fail("quest ownership", owned)
            return true
        end

        return owned
    end
end

local function clear_streams(ticket, manager, periodic, running)
    if running and frame then
        ticket.scans = ticket.scans or {}
        return not streaming(manager, ticket.id, ticket.scans)
    end

    if not periodic or idle.due(ticket) or not ticket.streamsClear then
        ticket.streamsClear = nil
        ticket.streamsClear = not streaming(manager, ticket.id)
    end

    return ticket.streamsClear
end

local function current_row(ticket, manager, attached, running)
    if ticket.retiring or tickets[ticket.id] ~= ticket or not owns(ticket, manager) then
        return false
    end

    if guards.player(ticket.user, attached) ~= ticket.player then
        return false
    end

    if manager:call(API.kind, ticket.id) ~= free or not mapping(ticket.id, ticket.fixed) then
        return false
    end

    -- The accepted quest pins its PEQ package. Check the live catalog and player on every call.
    local stamp = running and frame and frame:call(nil)
    if stamp and ticket.packageFrame == stamp and ticket.packageDelivery == ticket.delivery then
        return core.same(ticket.mission:get_field("_QuestData"), ticket.quest)
    end

    local ready = (attached or claim == ticket or peq.current(ticket)) and same_package(ticket)
    ticket.packageFrame = ready and stamp or nil
    ticket.packageDelivery = ready and stamp and ticket.delivery or nil
    return ready
end

local function available(ticket, manager, attached, periodic, running)
    return current_row(ticket, manager, attached, running) and clear_streams(ticket, manager, periodic, running)
end

function catalog.owns(ticket)
    return ticket ~= nil and tickets[ticket.id] == ticket and owns(ticket, sdk.get_managed_singleton("app.MissionManager"))
end

local function solo()
    return core.guard("private quest network", idle.offline) == true
end

function catalog.registered(ticket)
    return ticket ~= nil and available(ticket, sdk.get_managed_singleton("app.MissionManager")) and solo()
end

function catalog.maintain(ticket, waitForCounter)
    if not ticket or ticket.retiring or tickets[ticket.id] ~= ticket then
        return false
    end

    if claim == ticket then
        return catalog.registered(ticket)
    end

    if waitForCounter then
        local safe, ready = idle.poll()
        if not safe then
            return false
        end

        if not ready then
            return catalog.owns(ticket)
        end
    elseif not solo() then
        return false
    end

    return available(ticket, sdk.get_managed_singleton("app.MissionManager"), nil, true)
end

function catalog.display(ticket, active)
    return ticket ~= nil and tickets[ticket.id] == ticket and not ticket.retiring and active ~= nil
        and active:call(API.active_id) == ticket.id and active:call(API.active_kind) == free
        and core.same(active:call(API.active_quest), ticket.quest)
end

local function matches_data(ticket, active, in_quest, fresh, selected)
    if not catalog.display(ticket, active) then
        return false
    end

    local manager = selected or sdk.get_managed_singleton("app.MissionManager")
    local attached = selected ~= nil
    if not attached and in_quest then
        local director = manager and manager:get_field("_QuestDirector")
        attached = director and core.same(director:call(API.current), active)
    end

    local running = attached and not fresh and ticket.live and (selected ~= nil or catalog.accepted(ticket, active))
    return available(ticket, manager, attached, false, running)
end

local function matches(ticket, active, in_quest, fresh)
    return matches_data(ticket, active, in_quest, fresh) and guards.local_session()
end

function catalog.playing(ticket, active, full, selected)
    if not catalog.accepted(ticket, active) then
        return false
    end

    local now, last = os.clock(), ticket.lastPlaying
    if not full and last and now >= last and now - last < 0.1 then
        return true
    end

    ticket.lastPlaying = nil

    if not idle.playing(full) then
        return false
    end

    if full then
        ticket.packageFrame = nil
    end

    local ok = matches_data(ticket, active, true, nil, selected)
    ticket.lastPlaying = ok and now or nil
    return ok
end

function catalog.matches(ticket, active)
    return matches(ticket, active, true)
end

local function append(list, active, id)
    local view = sdk.create_instance("app.cGUIQuestViewData", true):add_ref()

    local ok, err = pcall(function()
        view:call(API.init, active)

        if view:call(API.category) == category then
            list:call(API.add, view)
        else
            core.fail("optional quest list", "mission " .. id .. " is not an Optional Quest")
        end
    end)

    view:release()

    if not ok then
        error(err)
    end
end


-- REFramework queues sdk.hook. Wait for both the render callback and a different game frame.
local function pending_hooks()
    return { frame = assert(frame:call(nil)), rendered = rendered }
end

local function passed(gate)
    if not gate.done and gate.rendered ~= rendered and gate.frame ~= assert(frame:call(nil)) then
        gate.done = true
    end

    return gate.done == true
end

function catalog.ticket_ready(ticket)
    return ticket ~= nil and tickets[ticket.id] == ticket and not ticket.retiring
        and (claim == ticket or peq.current(ticket)) and passed(ticket.hooks)
end

local function visible(ticket)
    return catalog.ticket_ready(ticket) and (not ticket.visible or core.guard("optional quest availability", ticket.visible) == true)
end

-- The Optional list owns its rows (base 0x9d5fcc0). Saved activation stays untouched.
local function show_free(retval)
    if not next(tickets) or not solo() then
        return
    end

    local list = sdk.to_managed_object(retval)
    if not list then
        return
    end

    local present, ids = {}, {}

    for i = 0, list:call(API.count) - 1 do
        local view = list:call(API.item, i)
        if view then
            present[view:call(API.view_id)] = true
        end
    end

    local manager = sdk.get_managed_singleton("app.MissionManager")
    if not manager then
        return
    end

    local seen = {}
    streaming(manager, nil, nil, seen)

    for id, ticket in pairs(tickets) do
        if not present[id] and current_row(ticket, manager) and not seen[id] and visible(ticket) then
            ids[#ids + 1] = id
        end
    end

    table.sort(ids)

    for _, id in ipairs(ids) do
        local active = manager:call(API.create, id)
        if catalog.display(tickets[id], active) then
            append(list, active, id)
        else
            core.fail("optional quest list", "no quest entry for mission " .. id)
        end
    end
end

local function private(active)
    local quest = active and active:call(API.active_quest)
    if quest then
        for _, ticket in pairs(tickets) do
            if core.same(quest, ticket.quest) then
                return ticket
            end
        end
    end
end

local function ready(ticket, active)
    return catalog.ticket_ready(ticket) and type(ticket.admit) == "function" and solo() and core.guard("quest admission", matches, ticket, active, false) == true
        and core.guard("quest log", guards.log_ready) == true
end

local function free_director()
    local manager = sdk.get_managed_singleton("app.MissionManager")
    local director = manager and manager:get_field("_QuestDirector")
    return director ~= nil and not director:call(API.current) and not manager:call(API.active)
end

local function selectable(ticket, active)
    return not claim and core.guard("quest counter", free_director) == true and ready(ticket, active) and visible(ticket)
end

-- FreeQuestSortData starts at zero for the hardest quest. isEasy negates positive indices (0x6a460a0).
local function sort_free(args)
    if not next(tickets) then
        return
    end

    local view = sdk.to_managed_object(args[3])
    local active = view and view:call(API.view)
    local ticket = active and tickets[active:call(API.active_id)]
    if ticket and not ticket.retiring and core.same(active:call(API.active_quest), ticket.quest) then
        local rank = ticket.quest:get_field("_QuestLv") - 10
        if rank > 0 then
            local easy = sdk.to_managed_object(args[2]):get_field("isEasy")
            thread.get_hook_storage().masterIndex = easy and rank or -rank
        end
    end
end

local function select_quest(view)
    local active = view and view:call(API.view)
    local ticket = private(active)
    if ticket and not selectable(ticket, active) then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

-- Both callers disable list input after decideQuest returns (base 0x4408812, 0x9d5ba4d).
local function decide_row(args)
    if next(tickets) then
        local part = sdk.to_managed_object(args[2])
        local owner = part and part:get_field("_OwnerParts")
        local list = owner and owner:call(API.views)
        local index = sdk.to_int64(args[5]) & 0xffffffff
        if list and index < list:call(API.count) then
            return select_quest(list:call(API.item, index))
        end
    end
end

local function force_row(args)
    if next(tickets) then
        local owner = sdk.to_managed_object(args[2])
        return select_quest(owner and owner:get_field("_SelectViewQuestData"))
    end
end

-- The next flow can create a network session before acceptQuest (base 0x7f5d29f).
local function valid_order(order)
    local active = order and order:get_field("ActiveQuestData")
    local view = order and order:get_field("QuestViewData")
    local selected = view and view:call(API.view)
    local ticket = private(active) or private(selected)
    if ticket then
        return ticket, active, core.same(active, selected) and selectable(ticket, active)
            and order:get_field("QuestType") == category and order:get_field("QuestOrderFrom") == counter
            and order:get_field("QuestStartType") == start and order:get_field("IsHost") == true
            and order:get_field("IsOnline") == false and order:get_field("IsJoinRescue") == false
    end
end

local function order_quest(args)
    if next(tickets) then
        local ticket, _, valid = valid_order(sdk.to_managed_object(args[2]):call(API.parameter))
        if ticket and not valid then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end
end

-- The deferred Order flow writes director settings before OrderHost starts (base 0x7c8a3e8).
local function before_order(args)
    if next(tickets) then
        local order = sdk.to_managed_object(args[2]):call(API.flow_order)
        local ticket, _, valid = valid_order(order)
        if ticket and order:get_field("IsHost") == true then
            ticket.denied = nil

            if not valid then
                ticket.denied = order:get_address()
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end
    end
end

local function parameter(arg)
    return arg and arg:get_type_definition():is_a("app.cQuestAcceptArg") and arg:get_field("IsHostStart") == true
        and arg:get_field("IsJoinRescue") == false and arg:get_field("StartType") == start
end

local function current()
    local manager = sdk.get_managed_singleton("app.MissionManager")
    local director = manager and manager:get_field("_QuestDirector")
    return director and director:call(API.current), director
end

-- cCheckSceneJump keeps the scene flag after questInfoClear drops the active wrapper.
function catalog.ending(ticket)
    if not ticket or claim ~= ticket or not ticket.live or not admitted or tickets[ticket.id] ~= ticket then
        return false
    end

    local manager = sdk.get_managed_singleton("app.MissionManager")
    local director = manager and manager:get_field("_QuestDirector")
    if not director or manager:get_address() ~= ticket.manager or director:get_address() ~= admissionDirector then
        return false
    end

    local active, selected = director:call(API.current), manager:call(API.active)
    if active and active:get_address() ~= admitted or selected and selected:get_address() ~= admitted then
        return false
    end

    return ticket.jumping == true or director:get_field("IsQuestEndSceneJump") == true
        or director:get_field("IsQuestRetrySceneJump") == true or active ~= nil and director:get_field("IsResultFix") == true
end

local function private_current()
    if next(tickets) then
        local active = current()
        return private(active), active
    end
end

local function reject(ticket, active)
    if claim == ticket then
        admitted, admissionDirector = nil, nil
    end

    local clean = ticket.reject and core.guard("quest rejection", ticket.reject, ticket, active) == true
    if clean and claim == ticket and not ticket.live then
        local manager = sdk.get_managed_singleton("app.MissionManager")
        local selected, director = current()
        if director and private(selected) ~= ticket and private(manager:call(API.active)) ~= ticket then
            claim = nil
        end
    end
end

local function reservation()
    local env = sdk.get_managed_singleton("app.EnvironmentManager")
    local field = env and env:get_field("_ExFieldDirector")
    local pending = field and field:get_field("_InstantQuestTemporaryHolder")
    return pending and pending:get_type_definition():is_a("app.cInstantQuestTemporaryHolder") and pending
end

local function fail_order(flow)
    local active, director = current()
    if not director then
        return
    end

    local join_limit = director:get_field("_MaxJoinNum")
    local mode = director:get_field("_MultiPlaySetting")
    local auto = director:get_field("_IsAutoAccept")
    local pending = reservation()
    local holding = pending and pending:get_field("_IsHolding")
    local minute = pending and pending:get_field("_CreatedMinute_Game")
    local reserved = pending and pending:get_field("_ReservedQuestTargetUniqueIdxArray")
    if reserved then
        refs.hold(reserved)
    end

    local ok, reason = pcall(function()
        flow:call(API.fail, none)
        local selected, owner = current()
        if not core.same(director, owner) or active and not core.same(active, selected) or not active and selected then
            return
        end

        -- faildCreateQuestSession clears two adjacent fields with one store at 0x7f5d83b.
        if (active or claim) and join_limit and mode and auto ~= nil and owner:get_field("_MaxJoinNum") == 1
            and owner:get_field("_MultiPlaySetting") == 0 and owner:get_field("_IsAutoAccept") == true then
            owner:set_field("_MaxJoinNum", join_limit)
            owner:set_field("_MultiPlaySetting", mode)
            owner:set_field("_IsAutoAccept", auto)
        end

        local holder = reservation()
        if (holding or reserved) and core.same(pending, holder) and not holder:get_field("_ReservedQuestTargetUniqueIdxArray")
            and holder:get_field("_CreatedMinute_Game") == 0 and holder:get_field("_IsHolding") == false then
            holder:set_field("_ReservedQuestTargetUniqueIdxArray", reserved)
            holder:set_field("_CreatedMinute_Game", minute)
            holder:set_field("_IsHolding", holding)
        end
    end)

    if reserved then
        refs.drop(reserved)
    end

    if not ok then
        error(reason)
    end
end

-- OrderHost creates the offline argument at 0x7f5dadb and rebuilds it during stateAccept at 0x7f5d96d.
local accepting, replay = {}, {}

local function host(args, confirm)
    if not next(tickets) then
        return
    end

    local flow = sdk.to_managed_object(args[2])
    local order = flow:call(API.flow_order)
    local ticket, active, valid = valid_order(order)
    if not ticket then
        return
    end

    valid = valid and ticket.denied ~= order:get_address()
    if valid and not confirm then
        return
    end

    local ctx = sdk.to_int64(args[1])
    local arg = flow:get_field("_QuestAcceptArg")
    local context = flow:call(API.flow_context)

    if valid and confirm and not claim and not ticket.pending and not accepting[ctx] and not current() and parameter(arg)
        and context and core.same(context:call(API.counter_order), order) then
        claim, admitted, ticket.pending = ticket, nil, true

        if core.guard("quest admission", ticket.admit, ticket, active, arg) == true and ready(ticket, active)
            and core.guard("quest counter", free_director) == true then
            local saved = thread.get_hook_storage()
            saved.ctx, saved.ticket, saved.active = ctx, ticket, refs.hold(active)
            saved.context, saved.order = refs.hold(context), refs.hold(order)
            accepting[ctx] = saved
            return
        end

        reject(ticket, active)
        ticket.pending = nil
    end

    -- The native failure branch leaves the counter without creating a session (base 0x7f5d73d).
    core.guard("quest order failure", fail_order, flow)
    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function clear_acceptance(saved)
    if core.same(saved.context:call(API.counter_order), saved.order) then
        saved.context:call(API.accepted, false)
    end
end

local function after_host(retval)
    local saved = thread.get_hook_storage()
    if saved.ctx then
        accepting[saved.ctx] = nil

        if not saved.used or not core.same(saved.active, core.guard("accepted quest", current)) then
            core.guard("clear quest acceptance", clear_acceptance, saved)
            reject(saved.ticket, saved.active)
        else
            saved.ticket.live = true
        end

        saved.ticket.pending = nil
        refs.drop(saved.order)
        refs.drop(saved.context)
        refs.drop(saved.active)
    end

    return retval
end

local function same_retry(saved, director, active, arg)
    return director and saved.director == director:get_address() and director:get_field("IsQuestRetry") == true
        and core.same(active, director:get_field("QuestRetryQuestData"))
        and core.same(arg, director:get_field("QuestRetryQuestAcceptArg")) and core.same(arg, active:call(API.argument))
end

local function retryable(ticket)
    return not ticket.retry or core.guard("quest retry", ticket.retry, ticket) == true
end

local function cancel(args)
    if next(tickets) and sdk.to_int64(args[6]) & 0xff ~= 0 then
        local director = sdk.to_managed_object(args[2])
        local active = director:call(API.current)
        local ticket = private(active)
        if ticket and (not ticket.live or not catalog.accepted(ticket, active) or not core.same(active, current()) or not ready(ticket, active)
            or not retryable(ticket) or not parameter(active:call(API.argument))) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end
end

local function accept(args)
    if not next(tickets) then
        return
    end

    local active = sdk.to_managed_object(args[3])
    local ticket = private(active)
    if ticket then
        local ctx = args[1] and sdk.to_int64(args[1])
        local saved = replay[ctx] or accepting[ctx]
        local previous, director = current()
        local arg = sdk.to_managed_object(args[4])

        if claim ~= ticket or not saved or saved.used or saved.ticket ~= ticket or not core.same(saved.active, active)
            or previous or not core.same(director, sdk.to_managed_object(args[2])) or core.guard("quest counter", free_director) ~= true
            or not ready(ticket, active) or not parameter(arg)
            or (replay[ctx] and (not catalog.accepted(ticket, active) or not retryable(ticket) or not same_retry(saved, director, active, arg)
                or sdk.to_int64(args[5]) & 0xff ~= 0 or sdk.to_int64(args[6]) & 0xff ~= 1)) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end

        saved.used, admitted, admissionDirector = true, active:get_address(), director:get_address()
    end
end

-- Retry calls both goQuest methods even if the second acceptance failed (base 0x9705449, 0x9705479).
local function go(args)
    if next(tickets) then
        local saved = replay[sdk.to_int64(args[1])]
        local ticket, active = private_current()
        if saved and (not saved.used or saved.ticket ~= ticket or not core.same(saved.active, active) or not retryable(ticket)) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end

        if ticket and (not catalog.accepted(ticket, active) or not solo() or core.guard("quest departure", matches, ticket, active, true, true) ~= true) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end
end

local function departure_order(args)
    if next(tickets) then
        local order = sdk.to_managed_object(args[3])
        local active = order and order:get_field("ActiveQuestData")
        local ticket = private(active)
        if ticket and (not catalog.accepted(ticket, active) or not solo() or not core.same(active, current())) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end
end

-- A false departure result keeps the counter from closing (base 0x972b623).
local function departure(online)
    return function()
        local ticket, active = private_current()
        if ticket and (not catalog.accepted(ticket, active) or online or not ready(ticket, active)) then
            thread.get_hook_storage().denied = true
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end
end

local function guard_panel(args)
    local ticket, active = private_current()
    if ticket then
        local order = sdk.to_managed_object(args[2]):get_field("CurrentQuestOrderParam")
        if not catalog.accepted(ticket, active) or not order or order:get_field("IsOnline") ~= false or not core.same(order:get_field("ActiveQuestData"), active)
            or not ready(ticket, active) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end
end

local function guard_sync()
    if private_current() then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function departed(retval)
    return thread.get_hook_storage().denied and sdk.to_ptr(0) or retval
end

local function clear_order(ticket)
    local gui = sdk.get_managed_singleton("app.GUIManager")
    local views = gui and gui:get_field("_AllGUI")
    local panel = views and arrays.length(views) > panel_id and gui:call(API.panels, panel_id)
    if panel and panel:get_type_definition():is_a("app.GUI050002") then
        local order = panel:get_field("CurrentQuestOrderParam")
        if order and private(order:get_field("ActiveQuestData")) == ticket then
            gui:call(API.set_order, nil, false)
            assert(not panel:get_field("CurrentQuestOrderParam"), "private departure retained")
        end
    end
end

-- cCheckSceneJump writes the last Optional quest directly (base 0x9704cfc).
local function before_jump(args)
    if next(tickets) then
        local director = sdk.to_managed_object(args[2]):call(API.director)
        local active = director and director:call(API.current)
        local ticket = private(active)
        if ticket and catalog.owns(ticket) then
            local saved = thread.get_hook_storage()
            local previous = director:call(API.previous)
            saved.director = director:get_address()
            saved.active = refs.hold(active)
            saved.ticket = ticket
            ticket.jumping, ticket.live = true, true

            if director:get_field("IsQuestRetry") == true then
                saved.ctx = sdk.to_int64(args[1])
                saved.outer = replay[saved.ctx]
                replay[saved.ctx] = saved
            end

            if previous and not private(previous) then
                saved.previous = refs.hold(previous)
            end
        end
    end
end

local function after_jump(saved)
    local manager = sdk.get_managed_singleton("app.MissionManager")
    local director = manager and manager:get_field("_QuestDirector")
    if director and director:get_address() == saved.director and core.same(director:call(API.previous), saved.active) then
        director:call(API.set_previous, saved.previous)
    end
end

local installed = {}
local listing

function catalog.install()
    if listing then
        return true
    end

    assert(guards.protect(protected, private_current, catalog.claimed), "mission guards unavailable")

    local function hook(key, pre, post)
        if not installed[key] then
            sdk.hook(sdk.find_type_definition(bindings[key][1]):get_method(API[key]), pre, post)
            installed[key] = true
        end
    end

    -- Both automatic and manual SOS use this branch to choose NPC helpers.
    hook("rescue", function()
        if claim then
            local ticket, active = private_current()
            if ticket == claim and catalog.accepted(ticket, active) then
                thread.get_hook_storage().privateRescue = true
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end
    end, function(retval)

        if thread.get_hook_storage().privateRescue then
            return sdk.to_ptr(0)
        end

        return retval
    end)

    hook("sort", sort_free, function(value)
        local index = thread.get_hook_storage().masterIndex
        return index and sdk.to_ptr(index & 0xffffffff) or value
    end)

    hook("decide", decide_row)
    hook("force", force_row)

    local function single(args, ticket)
        local ctx = ticket and sdk.to_int64(args[1])
        thread.get_hook_storage().single = ctx

        if ctx then
            guards.single(ctx, ticket)
        end
    end

    local function singled(retval)
        local ctx = thread.get_hook_storage().single
        if ctx then
            guards.single(ctx)
        end

        return retval
    end

    hook("select", function(args)
        if next(tickets) then
            local view = sdk.to_managed_object(args[3])
            local denied = select_quest(view)
            if denied then
                return denied
            end

            single(args, private(view and view:call(API.view)))
        end
    end, singled)

    -- Other hunters do not have this quest.
    hook("invite", function(args)
        single(args, (private_current()))
    end, singled)

    -- In a lobby goQuest opens a session (0x603b4e5). A failed one departs alone (0x7897660).
    hook("open", function(args)
        local ticket = private_current()
        local helper = ticket and sdk.to_managed_object(args[2])
        if helper and helper:get_field("MissionID") == ticket.id then
            helper:get_field("OnFaildAction"):call(API.alone)
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    hook("order", order_quest)
    hook("setup", before_order)
    hook("begin", function(args) return host(args, false) end)
    hook("confirm", function(args) return host(args, true) end, after_host)
    hook("cancel", cancel)
    hook("accept", accept)
    hook("go", go)
    hook("session_go", go)
    hook("set_order", departure_order)
    hook("start_depart", guard_panel)
    hook("sync_depart", guard_sync)
    hook("late_depart", guard_sync)
    hook("depart", departure(false), departed)
    hook("host_depart", departure(true), departed)

    if not installed.jump then
        sdk.hook(sdk.find_type_definition("app.cCheckSceneJump"):get_method(API.jump), function(args)
            core.guard("previous quest", before_jump, args)
        end, function(retval)

            local saved = thread.get_hook_storage()
            if saved.active then
                core.guard("previous quest", after_jump, saved)

                if saved.ctx then
                    replay[saved.ctx] = saved.outer
                end

                saved.ticket.jumping = nil
                refs.drop(saved.active)

                if saved.previous then
                    refs.drop(saved.previous)
                end
            end

            return retval
        end)

        installed.jump = true
    end

    if not listing then
        sdk.hook(sdk.find_type_definition("app.GUI050000QuestListParts"):get_method(API.list), function() end, function(retval)
            core.guard("optional quest list", show_free, retval)
            return retval
        end)

        listing = true
    end

    return true
end

function catalog.prepared()
    if not initial then
        for key in pairs(bindings) do
            assert(API[key], "missing quest binding " .. key)
        end

        if not frame then
            frame = sdk.find_type_definition("via.Application"):get_method(API.frame)
            re.on_frame(function() rendered = rendered + 1 end)
        end

        catalog.install()
        initial = pending_hooks()
    end

    return passed(initial)
end

local function returning(director)
    -- evSceneLoadFadeIn clears these after the return announcement (base 0x9aa5142).
    local gui = sdk.get_managed_singleton("app.GUIManager")
    return not director or director:get_field("IsQuestEndSceneJump") or director:get_field("IsQuestRetrySceneJump")
        or director:get_field("IsQuestRetry") or not gui or gui:call(API.counter_ended) ~= true
        or gui:call(API.result_open, true) ~= false
end

local function busy(ticket)
    if ticket.pending or ticket.jumping then
        return true
    end

    local manager = sdk.get_managed_singleton("app.MissionManager")
    local director = manager and manager:get_field("_QuestDirector")
    if not director then
        return ticket.live == true or claim == ticket
    end

    if private(director:call(API.current)) == ticket or private(manager:call(API.active)) == ticket then
        return true
    end

    if ticket.live then
        if returning(director) then
            return true
        end

        ticket.live = nil
    end

    return false
end

function catalog.busy(ticket)
    if not ticket or tickets[ticket.id] ~= ticket then
        return false
    end

    local ok, held = pcall(busy, ticket)
    if not ok then
        core.fail("quest return", held)
        return true
    end

    return held
end

local function drained(ticket)
    if not ticket or claim ~= ticket or tickets[ticket.id] ~= ticket or busy(ticket) then
        return false
    end

    local manager = sdk.get_managed_singleton("app.MissionManager")
    return not returning(manager and manager:get_field("_QuestDirector"))
end

function catalog.can_release(ticket)
    return core.guard("quest admission release", drained, ticket) == true
end

function catalog.release(ticket)
    if not catalog.can_release(ticket) then
        return false, "quest admission still in use"
    end

    local ok, reason = pcall(clear_order, ticket)
    if not ok then
        return false, reason
    end

    ticket.scans, ticket.packageFrame, ticket.packageDelivery, ticket.lastPlaying = nil, nil, nil, nil
    claim, admitted, admissionDirector = nil, nil, nil
    return true
end

local function check_release(ticket)
    assert(ticket and tickets[ticket.id] == ticket, "unknown quest")
    assert(claim ~= ticket, "quest runtime still claimed")
    assert(not catalog.busy(ticket), "quest admission, play or return pending")

    local manager = sdk.get_managed_singleton("app.MissionManager")
    local owner = holder(manager)
    assert(owner or not manager or manager:get_address() ~= ticket.manager, "mission catalog unavailable")

    if owns(ticket, manager) then
        assert(same_package(ticket) and mapping(ticket.id, ticket.fixed), "resident or ID mapping changed")
        assert(manager:call(API.kind, ticket.id) == free and not streaming(manager, ticket.id), "mission type changed")
        local director = assert(manager:get_field("_QuestDirector"), "quest director unavailable")
        local active = manager:call(API.active)
        assert(not active or active:call(API.active_id) ~= ticket.id, "quest still active")
        local gui = sdk.get_managed_singleton("app.GUIManager")
        assert(gui and gui:call(API.counter_ended) == true, "quest counter open")
        assert(gui:call(API.result_open, true) == false, "quest results open")
        return manager, owner, director
    end
end

function catalog.can_unregister(ticket)
    local ok, reason = pcall(check_release, ticket)
    if not ok then
        return false, reason
    end

    return true
end

local function remove(ticket)
    local manager, owner, director = check_release(ticket)
    if owner then
        if private(director:call(API.previous)) == ticket then
            director:call(API.set_previous, nil)
            assert(not director:call(API.previous), "previous quest retained")
        end

        local last = director:call(API.old)
        if last and last:get_field("ActiveQuestId") == ticket.id then
            director:call(API.clear_old)
            assert(last:get_field("ActiveQuestId") ~= ticket.id, "old quest retained")
        end

        clear_order(ticket)
        owner:call(API.remove, ticket.resident)

        assert(not manager:call(API.mission, ticket.id) and manager:call(API.kind, ticket.id) == invalid,
            "mission removal failed")
    end

    peq.unbind(ticket)
    refs.drop(ticket.resident)
    tickets[ticket.id] = nil
end

function catalog.unregister(ticket)
    if ticket and tickets[ticket.id] == ticket then
        return pcall(remove, ticket)
    end

    return false, "unknown quest"
end

local function register(spec)
    assert(initial and passed(initial), "quest hooks pending")
    assert(free and free_fixed and category and invalid and limit and counter and start and none and panel_id, "missing quest enum")

    local id, fixed = spec.id, spec.fixed
    assert(math.type(id) == "integer" and id >= 0 and id < limit and math.type(fixed) == "integer"
        and not tickets[id] and mapping(id, fixed), "invalid or registered mission ID")
    assert(solo(), "local session required")

    local player, user = guards.player()
    assert(guards.unused(id, user), "mission flags in use or no player")
    local resident = sdk.create_userdata("app.user_data.MissionResident", spec.resident)
    local mission = package_row(resident)
    assert(mission and mission:get_field("_MissionIDSerial"):get_field("_Value") == fixed
        and mission:get_field("_MissionTypeSerial"):get_field("_Value") == free_fixed, "unexpected mission package")
    local quest = mission:get_field("_QuestData")
    assert(quest and quest:call(API.id) == id, "quest ID mismatch")

    local manager = sdk.get_managed_singleton("app.MissionManager")
    local owner = holder(manager)
    assert(owner and manager:get_field("_QuestDirector") and not manager:call(API.active)
        and not tickets[id] and mapping(id, fixed) and guards.player(user:get_address()) == player
        and guards.unused(id, user) and solo() and not manager:call(API.mission, id)
        and manager:call(API.kind, id) == invalid and not streaming(manager, id), "mission slot unavailable")

    local ticket = {
        hooks = pending_hooks(),
        id = id,
        fixed = fixed,
        player = player,
        user = user:get_address(),
        owner = owner:get_address(),
        manager = manager:get_address(),
        resident = resident,
        mission = mission,
        quest = quest,
        visible = spec.visible,
        admit = spec.admit,
        retry = spec.retry,
        reject = spec.reject,
    }

    assert(same_package(ticket), "mission package changed")
    refs.hold(resident)
    tickets[id] = ticket

    local ok, err = pcall(function()
        peq.bind(ticket)
        local valid, reason = spec.validate(mission, ticket.quest)
        assert(valid == true, reason or "quest data unavailable")
        assert(same_package(ticket) and peq.current(ticket), "quest package changed")
        owner:call(API.install, resident)
        assert(available(ticket, manager), "mission registration failed")
    end)

    if not ok then
        ticket.retiring = true
        local removed, problem = catalog.unregister(ticket)
        if not removed then
            return nil, tostring(err) .. " (rollback failed: " .. tostring(problem) .. ")", tickets[id] == ticket and ticket or nil
        end

        return nil, err
    end

    return ticket
end

function catalog.register(spec)
    local ok, ticket, reason, pending = pcall(register, spec)
    if not ok then
        return nil, ticket
    end

    return ticket, reason, pending
end

return catalog
