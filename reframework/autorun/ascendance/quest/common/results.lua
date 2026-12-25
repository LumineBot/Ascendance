local core = require("ascendance.core")
local catalog = require("ascendance.quest.common.catalog")
local results = {}

local bindings = {
    rewards = { "app.QuestRewardUtil", "getRewardItemData(app.MissionIDList.ID, app.cQuestDirector.TIME_RANK, System.Int32)" },
    candidates = { "app.QuestRewardUtil", "getRewardAllItemData(app.MissionIDList.ID, app.QuestDef.RANK)" },
    items = { "System.Collections.Generic.List`1<app.cGUIRewardItems>", ".ctor()" },
    preview = { "System.Collections.Generic.List`1<app.savedata.cItemWork>", ".ctor()" },
    clear_items = { "System.Collections.Generic.List`1<app.cGUIRewardItems>", "Clear()" },
    clear_preview = { "System.Collections.Generic.List`1<app.savedata.cItemWork>", "Clear()" },
    mission = { "app.cGUIQuestResultInfo", "get_MissionId()" },
    is_quest = { "app.cGUIQuestResultInfo", "get_IsQuest()" },
    current = { "app.MissionManager", "get_ActiveQuestData()" },
    params = { "app.cGUIQuestResultInfo", "get_ResultParams()" },
    count = { "app.cQuestResultParams", "get_ResultNum()" },
    row = { "app.cQuestResultParams", "getResultParam(System.Int32)" },
    set = { "app.cQuestResultParams.cParam", "set(app.QuestResultDef.PARAM_TYPE, System.Int32, System.Int32)" },
    rank = { "app.cGUIQuestResultInfo", "get_HunterRankOld()" },
    money_type = { "app.cGUIQuestResultInfo", "set_AdditionalMoneyType(app.QuestResultDef.ADDITIONAL_MOENY)" },
    money_rate = { "app.cGUIQuestResultInfo", "set_AdditionalMoneyRate(System.Int32)" },
    point_type = { "app.cGUIQuestResultInfo", "set_AdditionalPointType(app.QuestResultDef.ADDITIONAL_POINT)" },
    point_rate = { "app.cGUIQuestResultInfo", "set_AdditionalPointRate(System.Int32)" },
    set_items = { "app.cGUIQuestResultInfo", "set_RewardItems(System.Collections.Generic.List`1<app.cGUIRewardItems>)" },
    judge = { "app.cGUIQuestResultInfo", "get_JudgeItems()" },
    clear_judge = { "app.cGUIRewardItems", "Clear()" },
    basic = { "app.cGUIQuestResultInfo",
        "setQuestBasicInfo(System.String, app.MissionIDList.ID, System.Boolean, System.Int32, System.Int32, System.Int32, app.cQuestDirector.QUEST_END_TYPE, app.cQuestDirector.QUEST_FAILED_TYPE, System.Boolean, System.Boolean)" },
    money = { "app.cGUIQuestResultInfo",
        "setRewardMoneyInfo(System.Int32, System.Int32, System.Int32, System.Int32, System.Int32, app.QuestResultDef.ADDITIONAL_MOENY, System.Int32)" },
    setup = { "app.cGUIQuestResultInfo", "setupInfo()" },
    automatic = { "app.cGUIQuestResultInfo", "setRewardAutoParams()" },
    recipe = { "app.cGUIQuestResultInfo", "checkWeaponRecipe()" },
    item_work = { "app.cGUIQuestResultInfo",
        "addRewardItems(app.ItemDef.LOG_CATEGORY, System.Collections.Generic.List`1<app.savedata.cItemWork>)" },
    send_item = { "app.cGUIQuestResultInfo",
        "addRewardItems(app.ItemDef.LOG_CATEGORY, System.Collections.Generic.List`1<app.cSendItemInfo>)" },
    receive = { "app.cGUIQuestResultInfo", "allRewardReceive()" },
    execute = { "app.cGUIQuestResultInfo", "execute()" },
    done = { "app.cGUIQuestResultInfo", "set_Executed(System.Boolean)" },
    available = { "app.GUI050001_AcceptList", "get_TicketCount()" },
    order = { "app.GUI050001_AcceptList", "get_CurrentQuestOrderParam()" },
    active = { "app.cQuestDirector", "get_QuestData()" },
    spend = { "app.cQuestDirector", "useLuckyTicket(System.Boolean)" },
    enter = { "app.cQuestResult", "enter()" },
    success = { "app.cQuestClear", "enter()" },
    bounty = { "app.FacilityDeliveryBounty", "checkQuestBounty(app.FacilityDeliveryBounty.QUEST_INFO)" },
    director = { "app.cQuestFlowPartsBase", "get_Owner()" },
    dining = { "app.FacilityDining", "addQuestNum()" },
    id = { "app.cActiveQuestData", "get_MissionId()" },
    quest = { "app.cActiveQuestData", "get_QuestData()" },
}

local API = core.api(bindings)
local none = core.enum("app.QuestResultDef.ADDITIONAL_MOENY", "NONE")
local no_points = core.enum("app.QuestResultDef.ADDITIONAL_POINT", "NONE")
local money = core.enum("app.QuestResultDef.PARAM_TYPE", "TYPE_000")
local points = core.enum("app.QuestResultDef.PARAM_TYPE", "TYPE_002")
local promotion = core.enum("app.QuestResultDef.PARAM_TYPE", "TYPE_003")
local rank_points = core.enum("app.QuestResultDef.PARAM_TYPE", "TYPE_004")
local owners, installed = {}, {}

local function owner(id)
    local policy = owners[id]
    return policy and catalog.owns(policy.ticket) and policy
end

local function private(active)
    local policy = active and owner(active:call(API.id))
    return policy and core.same(policy.ticket.quest, active:call(API.quest))
end

local function managed_list(key)
    local list = assert(sdk.create_instance(bindings[key][1]))
    list:call(API[key])
    return list:add_ref()
end

local function hook(key, before, after)
    if not installed[key] then
        local method = sdk.find_type_definition(bindings[key][1]):get_method(API[key])
        sdk.hook(method, before, after)
        installed[key] = true
    end
end

local function empty(key, field, clear)
    hook(key, function(args)
        local policy = owner(sdk.to_int64(args[2]) & 0xffffffff)
        if policy then
            local list = policy[field]
            list:call(clear)
            thread.get_hook_storage().empty = list
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(retval)

        local list = thread.get_hook_storage().empty
        if list then
            return sdk.to_ptr(list:get_address())
        end

        return retval
    end)
end

local function reset_items(info, policy)
    policy.items:call(API.clear_items)
    info:call(API.set_items, policy.items)
    local judge = info:call(API.judge)
    if judge then
        judge:call(API.clear_judge)
    end
end

function results.matches(ticket, info)
    local policy = ticket and owners[ticket.id]
    return policy ~= nil and policy.ticket == ticket and info ~= nil and policy.info == info:get_address()
        and info:call(API.mission) == ticket.id and catalog.owns(ticket)
end

local function result(args, setup)
    if not next(owners) then
        return
    end

    local info = sdk.to_managed_object(args[2])
    local policy = info and owner(info:call(API.mission))
    if policy then
        if policy.info == info:get_address() then
            return info, policy
        end

        if setup and info:call(API.is_quest) == true and info:get_field("_MissionIdFixed") == policy.ticket.fixed then
            local manager = sdk.get_managed_singleton("app.MissionManager")
            local active = manager and manager:call(API.current)
            if active and active:call(API.id) == policy.ticket.id and private(active) then
                policy.info = info:get_address()
                return info, policy
            end
        end
    end
end

-- execute reads the second word for a rank increase and the first for other payouts (base 0x55d3e05).
local function reset_payout(info)
    info:call(API.done, true)
    info:call(API.money_type, none)
    info:call(API.money_rate, 0)
    info:call(API.point_type, no_points)
    info:call(API.point_rate, 0)
    local params = info:call(API.params)

    for i = 0, params:call(API.count) - 1 do
        local row = params:call(API.row, i)
        local kind = row:get_field("Type")
        if kind == money or kind == points or kind == rank_points then
            row:call(API.set, kind, 0, 0)
        elseif kind == promotion then
            row:call(API.set, kind, info:call(API.rank), 0)
        end
    end
end

local function scoped(flow, payment)
    local ending = {}

    hook(flow, function(args)
        if next(owners) then
            local saved, ctx = thread.get_hook_storage(), sdk.to_int64(args[1])
            local director = sdk.to_managed_object(args[2]):call(API.director)
            saved.ctx, saved.previous = ctx, ending[ctx]
            ending[ctx] = director and private(director:call(API.active))
        end
    end, function(retval)

        local saved = thread.get_hook_storage()
        if saved.ctx then
            ending[saved.ctx] = saved.previous
        end

        return retval
    end)

    hook(payment, function(args)
        if ending[sdk.to_int64(args[1])] then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)
end

function results.install()
    for key in pairs(bindings) do
        assert(API[key], "missing quest result binding " .. key)
    end

    assert(none and no_points and money and points and promotion and rank_points and thread.get_hook_storage,
        "result context unavailable")

    empty("rewards", "items", API.clear_items)
    empty("candidates", "preview", API.clear_preview)

    -- A negative count disables the native Lucky Voucher toggle (base 0x8463686, 0x8463911).
    hook("available", function(args)
        if next(owners) then
            local order = sdk.to_managed_object(args[2]):call(API.order)
            if order and private(order:get_field("ActiveQuestData")) then
                thread.get_hook_storage().disabled = true
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end
    end, function(retval)

        if thread.get_hook_storage().disabled then
            return sdk.to_ptr(0xffffffff)
        end

        return retval
    end)

    hook("spend", function(args)
        if next(owners) and private(sdk.to_managed_object(args[2]):call(API.active)) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    -- Both calls lack mission IDs. The enclosing flow still owns the active quest.
    scoped("enter", "dining")
    scoped("success", "bounty")

    -- setQuestBasicInfo can award hunter points itself (base 0x55d5960, 0x55d5a39).
    hook("basic", function(args)
        if not next(owners) then
            return
        end

        local info = sdk.to_managed_object(args[2])
        local policy = owner(sdk.to_int64(args[4]) & 0xffffffff)

        for _, other in pairs(owners) do
            if other ~= policy and other.info == info:get_address() then
                other.info = nil
            end
        end

        if policy then
            policy.info = info:get_address()
            args[8] = sdk.to_ptr(0)
            reset_items(info, policy)
        end
    end)

    -- The middle three arguments carry faint, life and party counts (base 0x55d5c2e).
    hook("money", function(args)
        if result(args) then
            args[3], args[4] = sdk.to_ptr(0), sdk.to_ptr(0)
            args[8], args[9] = sdk.to_ptr(none), sdk.to_ptr(0)
        end
    end)

    hook("setup", function(args)
        local info, policy = result(args, true)
        if info then
            reset_items(info, policy)
            reset_payout(info)
        end
    end)

    for _, key in ipairs({ "automatic", "recipe", "item_work", "send_item", "receive" }) do
        hook(key, function(args)
            if result(args) then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end)
    end

    -- The native idempotence flag precedes money, points, experience and profile updates.
    hook("execute", function(args)
        local info = result(args)
        if info then
            info:call(API.done, true)
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    return true
end

function results.prepare(ticket)
    if not catalog.registered(ticket) then
        return nil, "unregistered quest"
    end

    local current = owners[ticket.id]
    if current then
        return current.ticket == ticket
    end

    local policy = { ticket = ticket }

    local ok, reason = pcall(function()
        results.install()
        policy.items = managed_list("items")
        policy.preview = managed_list("preview")
    end)

    if not ok then
        if policy.items then
            policy.items:release()
        end

        return nil, reason
    end

    owners[ticket.id] = policy
    return true
end

function results.cleanup(ticket)
    local policy = owners[ticket.id]
    if policy and policy.ticket == ticket then
        owners[ticket.id] = nil
        policy.items:release()
        policy.preview:release()
    end
end

return results
