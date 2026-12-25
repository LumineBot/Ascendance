local refs = require("ascendance.enemy.refs")
local core = require("ascendance.core")
local catalog = require("ascendance.quest.common.catalog")
local arrays = require("ascendance.enemy.arrays")
local results = require("ascendance.quest.common.results")
local presentation = require("ascendance.enemy.presentation")
local rewards = {}

local bindings = {
    em = { "app.cEnemyContextHolder", "get_Em()" },
    active = { "app.cQuestDirector", "get_QuestData()" },
    context = { "app.cBossContextSaver", "isSaveTarget(app.cEnemyContextHolder, System.Boolean, System.Boolean)" },
    scar = { "app.mcEnemyScarManager", "get__Context()" },
    state = { "app.cEmAIBasicState", "get_Context()" },
    part_owner = { "app.EnemyLostParts", "get_Owner()" },
    damage = { "app.HitInfo", "get_DamageData()" },
    target = { "app.cDamageParamEm", "get_SelfAcceesKey()" },
    steal = { "app.cOtomoGatheringItemController.cEnemyRewardItemInfo", "get_TargetAccessKey()" },
    create = { "app.cRewardController",
        "createReward_Enemy(app.EnemyDef.ID, app.REWARD_CATEGORY, app.EnemyReward.RewardType, System.Int32)" },
    pick = { "app.cRewardController",
        "pickReward_Enemy(app.EnemyDef.ID, app.REWARD_CATEGORY, app.EnemyReward.RewardType, app.ItemDef.LOG_TYPE, System.Int32, app.ItemDef.LOG_TYPE, System.Int32)" },
    advisor = { "app.cRewardController",
        "pickRewardAdvisor_Enemy(app.EnemyDef.ID, app.REWARD_CATEGORY, app.EnemyReward.RewardType, app.ItemDef.LOG_TYPE, System.Int32)" },
    drop = { "app.cEmModuleControlGm", "requestDropReward(app.cEmModuleControlGm.cDropRewardRequestInfo)" },
    parts = { "app.EnemyCharacter",
        "isBreakPartsRewardGet(System.Int32, System.Collections.Generic.List`1<System.Int32>, System.Collections.Generic.List`1<System.Int32>)" },
    wound = { "app.mcEnemyScarManager", "pickRewardStateOld(System.Int32)" },
    flag = { "ace.Bitset", "get_Item(System.Int32)" },
    setFlag = { "ace.Bitset", "set_Item(System.Int32, System.Boolean)" },
    sever = { "app.EnemyLostParts",
        "setup(app.cEnemyContextHolder, System.Int32, app.TARGET_ACCESS_KEY, System.Boolean, app.EnemyDef.LEGENDARY_ID, System.Int32)" },
    destroy = { "app.EnemyLostParts", "doOnDestroy()" },
    sever_carve = { "app.EnemyLostParts", "setHagitori()" },
    sever_check = { "app.EnemyLostParts", "checkEnableHagitori()" },
    otomo = { "app.cOtomoGatheringItemController.cEnemyRewardItemInfo", "getEnemyRewardItem(app.cDamageParamEm)" },
    experience = { "app.OtomoManager", "addStockExp(app.cEnemyContext)" },
    hit = { "app.cHunterSkill", "evHit_AttackPostProcess(app.HitInfo, app.HunterCharacter, app.WeaponDef.TYPE, System.Boolean, app.cAttackParamPl)" },
    plunder = { "app.QuestRewardUtil", "getHunterBundoriReward(app.QuestDef.EM_REWARD_RANK)" },
    empty = { "app.cGUIRewardItems", "Clear()" },
    die = { "app.cEmAIStateDie", "onEnter()" },
    capture = { "app.cEmAIStateCapture", "onEnter()" },
    list = { "app.EnemyManager", "findEnemyList_EmID(app.EnemyDef.ID)" },
    managed = { "app.cEnemyManageInfo", "get_Context()" },
    scan = { "app.cFirstDiscoveryOperator", "doUpdateIdle()" },
    execute = { "app.cFirstDiscoveryOperator", "execute(app.TARGET_ACCESS_KEY, System.Boolean)" },
    tracking = { "app.cFirstDiscoveryOperator",
        "onTrackingCompleteSimple(app.cFirstDiscoveryOperator.cTargetTracker, app.cFirstDiscoveryOperator.CAMERA_FLAG)" },
    tracked = { "app.cFirstDiscoveryOperator.cTargetTracker", "get_TrackingTarget()" },
    sighting = { "app.cFirstDiscoveryOperator",
        "onDiscoveredSimple(app.EnemyDef.ID, System.Boolean, app.TARGET_ACCESS_KEY, app.cFirstDiscoveryOperator.CAMERA_FLAG)" },
    bounty = { "app.FacilityDeliveryBounty", "checkEnemyBounty(app.FacilityDeliveryBounty.EM_INFO)" },
    size = { "app.EnemyUtil", "isUpdateReportSize(app.cEnemyContextHolder, System.Boolean)" },
    profile = { "app.cQuestDirector", "checkEnemyReport(app.cEnemyBrowser)" },
    unlock = { "app.cQuestDirector", "checkQuestOpen(app.cQuestDirector.EM_STATE, app.cEnemyBrowser)" },
}

local API = core.api(bindings)
local noCarve = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_HAGITORI")
local enemy = core.enum("app.TARGET_ACCESS_KEY.CATEGORY", "ENEMY")
local discovery = core.enum("app.EnemyReportUtil.RELEASE_TRIGGER_TYPE", "DISCOVERY")
local binoculars = core.enum("app.EnemyReportUtil.RELEASE_TRIGGER_TYPE", "SOUGANKYO")
local weakness = core.enum("app.EnemyReportUtil.RELEASE_TRIGGER_TYPE", "WEAKNESS")
local faint = core.enum("app.EnemyReportUtil.RELEASE_TRIGGER_TYPE", "DEATH")
local sightings, scan, foreign = {}, {}, {}
local policies, holders, controllers, drops, contexts, targets, parts = {}, {}, {}, {}, {}, {}, {}
local installed, hits, deaths = {}, {}, {}

local function target(key)
    if key and key:get_field("Category") == enemy then
        return key:get_field("UniqueIndex")
    end
end

local function tracked(obj, map)
    return obj and map[obj:get_address()]
end

local function holder(obj)
    return tracked(obj, holders)
end

-- The shared save and load predicate runs before onInitialize for an existing story context (base 0x5901ea6).
local function private_context(obj)
    if holder(obj) then
        return true
    end

    if obj then
        for ticket, prebind in pairs(policies) do
            if prebind ~= true and ticket.visit and catalog.owns(ticket) then
                return prebind(ticket, obj) == true
            elseif prebind ~= true and catalog.claimed(ticket) and catalog.owns(ticket) then
                local manager = sdk.get_managed_singleton("app.MissionManager")
                local director = manager and manager:get_field("_QuestDirector")
                if director and catalog.accepted(ticket, director:call(API.active)) then
                    return prebind(ticket, obj) == true
                end
            end
        end
    end
end

local function severed(obj)
    local actor = tracked(obj, parts)
    return actor and target(obj:call(API.part_owner)) == actor.key
end

local function method(key)
    return sdk.find_type_definition(bindings[key][1]):get_method(API[key])
end

local function hook(key, pre, post)
    if not installed[key] then
        sdk.hook(method(key), pre, post)
        installed[key] = true
    end
end

local function deny(key, owns, boolean)
    hook(key, function(args)
        if next(policies) and core.guard("quest loot " .. key, owns, sdk.to_managed_object(args[2]), args) then
            if boolean then
                thread.get_hook_storage().blocked = true
            end

            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, boolean and function(retval)

        if thread.get_hook_storage().blocked then
            return sdk.to_ptr(0)
        end

        return retval
    end or nil)
end

-- These nested static calls carry only a rank or a species. Their callers still have the actor.
local function scope(key, stack, owner)
    hook(key, function(args)
        if next(holders) then
            local saved, ctx = thread.get_hook_storage(), sdk.to_int64(args[1])
            saved.ctx, saved.previous = ctx, stack[ctx]
            stack[ctx] = core.guard("quest loot " .. key, owner, args)
        end
    end, function(retval)

        local saved = thread.get_hook_storage()
        if saved.ctx then
            stack[saved.ctx] = saved.previous
        end

        return retval
    end)
end

local function hit_actor(data, entry)
    if data and data:get_type_definition():is_a("app.cDamageParamEm") and data:get_field("_RuntimeData") then
        return targets[target(data:call(API.target))]
    end

    if entry then
        return targets[target(entry:call(API.steal))]
    end
end

local function hunter_hit(args)
    local hit = sdk.to_managed_object(args[3])
    return hit_actor(hit and hit:call(API.damage))
end

-- The Palico can steal through the unkeyed free target (base 0xa306542).
local function otomo_hit(obj, args)
    return hit_actor(sdk.to_managed_object(args[3]), obj)
end

local function state(args)
    return holder(sdk.to_managed_object(args[2]):call(API.state))
end

local function browser(ptr)
    local obj = sdk.to_managed_object(ptr)
    return obj and obj:get_type_definition():is_a("app.cEnemyBrowser") and holder(obj:get_field("_Context"))
end

local function sighted(key)
    return targets[target(key)] or foreign
end

local function owned(actor, id)
    return actor and actor.native == id and targets[actor.key] == actor
        and (actor.ticket.visit or catalog.claimed(actor.ticket)) and catalog.owns(actor.ticket)
end

-- Binoculars, focus and hunter death retain only the species at the report call.
local function native(ctx, id)
    local actor = sightings[ctx]
    if actor and actor ~= scan then
        return owned(actor, id) and actor
    end

    for _, candidate in pairs(holders) do
        if candidate.native == id then
            local manager = sdk.get_managed_singleton("app.EnemyManager")
            local list = manager and manager:call(API.list, id)
            local count = list and arrays.length(list) or 0
            if count == 0 then
                return
            end

            local seen

            for i = 0, count - 1 do
                local info = arrays.entry(list, i)
                local match = info and holder(info:call(API.managed))
                if not owned(match, id) or seen and seen.ticket ~= match.ticket then
                    return
                end

                if not seen or match.discovered then
                    seen = match
                end
            end

            return seen
        end
    end
end

local function known(ctx, id)
    if sightings[ctx] then
        local actor = native(ctx, id)
        return actor and actor.discovered
    end
end

function rewards.install()
    if installed.ready then
        return true
    end

    for key in pairs(bindings) do
        assert(API[key], "missing reward binding " .. key)
    end

    assert(enemy and thread.get_hook_storage, "reward context unavailable")
    assert(discovery and binoculars and weakness and faint, "missing report triggers")

    local function controller(obj)
        return tracked(obj, controllers)
    end

    -- Capture, carving and direct collection use the instance's reward bank.
    deny("create", controller)
    deny("pick", controller)
    deny("advisor", controller)
    deny("drop", function(obj) return tracked(obj, drops) end)
    deny("parts", function(obj) return holder(obj:get_field("_Context")) end, true)
    deny("wound", function(obj) return holder(obj:call(API.scar)) end, true)

    -- Detached parts can outlive their parent monster.
    hook("sever", function(args)
        if next(policies) then
            parts[sdk.to_int64(args[2])] = holders[sdk.to_int64(args[3])]
        end
    end)

    hook("destroy", function(args)
        parts[sdk.to_int64(args[2])] = nil
    end)

    if not installed.sever_carve then
        core.shared_pre("app.EnemyLostParts", API.sever_carve, function(args)
            if next(parts) and severed(sdk.to_managed_object(args[2])) then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end)

        installed.sever_carve = true
    end

    deny("sever_check", severed, true)
    deny("otomo", otomo_hit, true)
    deny("experience", function(_, args) return contexts[sdk.to_int64(args[3])] end)
    -- checkCrownSizeUpdate reads the report before adding a crown to the result (base 0x603351f).
    deny("size", holder, true)
    deny("context", private_context, true)
    deny("profile", function(_, args) return browser(args[3]) end)
    deny("unlock", function(_, args) return browser(args[4]) end)

    scope("hit", hits, hunter_hit)

    -- getHunterBundoriReward returns a new list, then the caller loops over its size (base 0x55ffb31).
    hook("plunder", function(args)
        thread.get_hook_storage().blocked = hits[sdk.to_int64(args[1])]
    end, function(retval)

        if thread.get_hook_storage().blocked then
            local items = sdk.to_managed_object(retval)
            if items then
                items:call(API.empty)
            end
        end

        return retval
    end)

    scope("die", deaths, state)
    scope("capture", deaths, state)
    scope("scan", sightings, function() return scan end)

    scope("execute", sightings, function(args)
        return sighted(sdk.to_valuetype(args[3], "app.TARGET_ACCESS_KEY"))
    end)

    scope("tracking", sightings, function(args)
        return sighted(sdk.to_managed_object(args[3]):call(API.tracked))
    end)

    scope("sighting", sightings, function(args)
        return sighted(sdk.to_valuetype(args[5], "app.TARGET_ACCESS_KEY"))
    end)

    hook("bounty", function(args)
        if deaths[sdk.to_int64(args[1])] then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    assert(presentation.register_known(known), "discovery callback in use")
    installed.ready = true
    return true
end

function rewards.prepare(ticket, prebind)
    if prebind ~= nil and type(prebind) ~= "function" then
        return nil, "invalid monster context check"
    end

    if policies[ticket] and policies[ticket] ~= (prebind or true) then
        return nil, "monster context check changed"
    end

    if not catalog.registered(ticket) then
        return nil, "inactive reward owner"
    end

    if not installed.ready then
        local ok, reason = pcall(rewards.install)
        if not ok then
            return nil, reason
        end

    end

    local ok, reason = results.prepare(ticket)
    if ok then
        policies[ticket] = prebind or true
    end

    return ok, reason
end

function rewards.bind(ticket, context, secondary)
    if not policies[ticket] or not catalog.owns(ticket) or not context then
        return nil, "missing monster reward policy"
    end

    local ptr = context:get_address()
    local em = context:call(API.em)
    local reward = em and em:get_field("RewardController")
    local gm = em and em:get_field("ControlGm")
    local key = em and target(em:get_field("ThisKey"))
    local basic = em and em:get_field("Basic")
    local species = basic and basic:get_type_definition():is_a("app.cEmModuleBasic") and basic:get_field("EmID")
    if not key or not reward or not gm or not species or species < 0 then
        return nil, "incomplete monster context"
    end

    if secondary and species ~= secondary then
        return nil, "unexpected secondary monster"
    end

    if holders[ptr] or contexts[em:get_address()] or controllers[reward:get_address()] or drops[gm:get_address()] or targets[key] then
        return nil, "monster reward owner in use"
    end

    local actor = {
        ticket = ticket,
        key = key,
        species = species,
        native = secondary,
        em = em:get_address(),
        reward = reward:get_address(),
        gm = gm:get_address(),
    }

    -- checkEnableHagitori reads this flag directly (base 0x96db2e9).
    local flags = em:get_field("_PermanentFlag")
    if not flags:call(API.flag, noCarve) then
        actor.carve = refs.hold(flags)
        flags:call(API.setFlag, noCarve, true)
    end

    holders[ptr], contexts[actor.em], controllers[actor.reward], drops[actor.gm], targets[key] = actor, actor, actor, actor, actor
    return true
end

-- Death and capture pass the same context and Basic.EmID to both native report writers.
function rewards.blocks_record(ctx, id, release)
    local actor = deaths[ctx]
    if actor then
        return actor.species == id
    end

    if release == discovery or release == binoculars or release == weakness or release == faint then
        actor = core.guard("quest report", native, ctx, id)
        if actor then
            if release == discovery then
                actor.discovered = true
            end

            return true
        end
    end

    return false
end

function rewards.unbind(ticket, context)
    local ptr = context and context:get_address()
    local actor = holders[ptr]
    if not actor or actor.ticket ~= ticket then
        return false
    end

    if actor.carve then
        actor.carve:call(API.setFlag, noCarve, false)
        refs.drop(actor.carve)
    end

    holders[ptr], contexts[actor.em], controllers[actor.reward], drops[actor.gm], targets[actor.key] = nil, nil, nil, nil, nil
    return true
end

function rewards.can_cleanup(ticket)
    if not policies[ticket] then
        return false
    end

    for _, actor in pairs(holders) do
        if actor.ticket == ticket then
            return false, "quest monsters still bound"
        end
    end

    for _, actor in pairs(parts) do
        if actor.ticket == ticket then
            return false, "quest parts still bound"
        end
    end

    return true
end

function rewards.cleanup(ticket)
    local ok, reason = rewards.can_cleanup(ticket)
    if not ok then
        return false, reason
    end

    results.cleanup(ticket)
    policies[ticket] = nil
    return true
end

return rewards
