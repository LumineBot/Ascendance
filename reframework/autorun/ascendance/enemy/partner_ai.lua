local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local partner = {}
local owners, hooks, posts = {}, {}, {}
local active, jumpObserver

local pairsByName = {
    scan = { "app.mcNpcEnemyMetaActionDetector", "updateTarget(app.TARGET_ACCESS_KEY)" },
    get = { "app.mcNpcEnemyMetaActionDetector", "getMetaActionType(app.cEnemyManageInfo, app.mcNpcEnemyMetaActionDetector.cTargetInfo)" },
    partner = { "app.NpcAccessor", "get_PartnerController()" },
    updater = { "app.NpcPartnerController", "get_AITableUpdater()" },
    rebuild = { "app.mcNpcAITableUpdater", "build(app.user_data.NpcAITableRootData)" },
    selector = { "app.cNpcAITableSelector", "selectTable(System.Action`1<app.cNpcAITableEffect>)" },
    reset = { "app.cNpcAITableSelector", "reset()" },
    init = { "app.cNpcAITableSelector", "init()" },
    path = { "via.UserData", "get_Path()" },
    holder = { "app.user_data.NpcAITableLayerData", "get_TableHolder()" },
    create = { "app.cNpcAITableHolder", "createSelector()" },
    tableCount = { "ace.DYNAMIC_ARRAY`1<app.cNpcAITable>", "get_Count()" },
    conditionCount = { "ace.DYNAMIC_ARRAY`1<app.cNpcAITableCondition>", "get_Count()" },
    assign = { "app.cNpcAITableCondition", "set_Access(app.NpcAccessor)" },
    getAccess = { "app.cNpcAITableCondition", "get_Access()" },
    setup = { "app.cNpcAITableCondition", "setup()" },
    effectOwner = { "app.cNpcAITableEffect", "set_Access(app.NpcAccessor)" },
    metaParam = { "app.NpcAITableConditions.cTargetEnemyMetaActionDetected", "get_Param()" },
    metaType = { "app.NpcAITableConditions.cTargetEnemyMetaActionDetected_Param", "get_ActionType()" },
    planParam = { "app.NpcAITableEffects.cStreak", "get_Param()" },
    plan = { "app.NpcAITableEffects.cStreak_Param", "get_StreakPlanData()" },
    actions = { "app.user_data.NpcStreakPlanData", "get_ActionDataList()" },
    slots = { "ace.cInstanceGuidArray`1<app.user_data.NpcStreakPlanData.cActionData>", "get_DataArray()" },
    guid = { "app.user_data.NpcStreakPlanData.cActionData", "get_InstanceGuid()" },
    actionData = { "app.user_data.NpcStreakPlanData.cActionData", "get_ActionData()" },
    evaluate = { "app.cNpcDerivedActionSelector.cDerivedAction", "evaluate()" },
    update = { "app.NpcStreakEffects.cRequestSpeech", "effect()" },
    jump = { "app.NpcStreakEffects.cSetDodge_Action", "createHunterAction()" },
    porter = { "app.NpcStreakEffects.cDismountPorter_Action", "doEffect()" },
    judge = { "app.btable.PlCommand.cPorterRideDismountJudge", "judge(app.cPlayerBTableCommandWork, app.btable.PlCommand.cOptionArg)" },
    aim = { "app.NpcStreakEffects.cAimBase", "setAim(via.vec3)" },
    camera = { "app.cNpcInputController.cNpcCamera", "update()" },
    rescue = { "app.NpcAITableConditions.cObservePorterRescue", "execuatable()" },
    wants = { "app.NpcStreakEvaluators.cIsWantPorterRescue", "calcDesirability()" },
    failed = { "app.NpcStreakEffects.cPorterCall", "checkRequestFailed()" },
    calling = { "app.NpcStreakEffects.cPorterCall", "doEffect()" },
    range = { "app.mcNpcCombatDetector", "getCombatState(app.mcNpcCombatDetector.TARGET_STATE, app.mcNpcCombatDetector.EM_CONDITION_TYPE)" },
    hit = { "app.HunterStatusWatchers.cAttackHistory", "addApplyDamage(app.TARGET_ACCESS_KEY, System.Single)" },
    candidate = { "app.mcNpcPartnerAnalyzer.cNpcCombatDetector", "update(app.NpcWorldAnalyzer)" },
}

local api = core.api(pairsByName)
local none = core.enum("app.NpcPartnerDef.ENEMY_MEATACTION_TYPE_Fixed", "NONE")
local metaCondition = "app.NpcAITableConditions.cTargetEnemyMetaActionDetected"
local tableLayer = "app.cNpcAITableLayer"
local tableAction = "app.cNpcAITableAction"

local function dispatch(entries, args)
    if jumpObserver and entries == hooks.jump then
        local saved = core.guard("Support Hunter dodge", jumpObserver.before, args)
        if saved then
            thread.get_hook_storage().dodge = saved
        end
    end

    local item = entries[active]
    if item then
        local frame = thread.get_hook_storage()
        frame.partner = item
        return item.pre(args, frame)
    end
end

local function result(value)
    local frame = thread.get_hook_storage()
    if frame.dodge then
        core.guard("Support Hunter dodge", jumpObserver.after, frame.dodge, value)
    end

    local item = frame.partner
    if item and item.post then
        return item.post(value, frame)
    end

    return value
end

local function ensure(name, post)
    local entries = hooks[name]
    if not entries then
        for key in pairs(pairsByName) do
            assert(api[key], "Missing Support Hunter binding " .. key)
        end

        local method = assert(sdk.find_type_definition(pairsByName[name][1]):get_method(api[name]))
        entries = {}
        sdk.hook(method, function(args) return dispatch(entries, args) end, post and result or nil)
        hooks[name], posts[name] = entries, post
    end

    return entries
end

function partner.watchJump(before, after)
    if jumpObserver then
        assert(jumpObserver.before == before and jumpObserver.after == after)
        return true
    end

    assert(type(before) == "function" and type(after) == "function")
    ensure("jump", true)
    assert(posts.jump)
    jumpObserver = { before = before, after = after }
    return true
end

function partner.register(owner, name, pre, post)
    if not owner or not api[name] or type(pre) ~= "function" or post and type(post) ~= "function" then
        return nil, "Invalid Support Hunter handler"
    end

    local entries = ensure(name, post ~= nil)

    if posts[name] ~= (post ~= nil) then
        return nil, "Support Hunter handler result " .. name
    end

    local known = entries[owner]
    if known and (known.pre ~= pre or known.post ~= post) then
        return nil, "Duplicate Support Hunter handler " .. name
    end

    entries[owner] = { pre = pre, post = post }
    owners[owner] = true
    return true
end

function partner.activate(owner)
    if not owners[owner] or active and active ~= owner then
        return nil, "Support Hunter handlers unavailable"
    end

    active = owner
    return true
end

function partner.deactivate(owner)
    if active and active ~= owner then
        return nil, "Support Hunter handler changed"
    end

    active = nil
    return true
end

local function typed(obj, name)
    return obj and obj:get_type_definition():get_full_name() == name
end

local function guid(value)
    return string.pack("<I4I4I4I4", value:read_dword(0) & 0xffffffff, value:read_dword(4) & 0xffffffff,
        value:read_dword(8) & 0xffffffff, value:read_dword(12) & 0xffffffff)
end

-- DYNAMIC_ARRAY.get_Item returns a reference to the slot.
local function storage(list, counter)
    if list then
        local count = list:call(counter)
        local items = list:get_field("_Array")
        if count > 0 and items and count <= arrays.length(items) then
            return items, count
        end
    end
end

local function tableAt(selector, index)
    local items, count = storage(selector and selector:get_field("_TableList"), api.tableCount)
    if items and index >= 0 and index < count then
        return arrays.entry(items, index)
    end
end

local function wildcard(layer, access)
    if not typed(layer, tableLayer) then
        return
    end

    local conditions, count = storage(layer:get_field("_Conditions"), api.conditionCount)
    if count ~= 1 then
        return
    end

    local check = arrays.entry(conditions, 0)
    if typed(check, metaCondition) and check:get_field("<Inverse>k__BackingField") and core.same(check:call(api.getAccess), access)
        and check:call(api.metaParam):call(api.metaType) == none then
        return layer:get_field("_TableSelector")
    end
end

function partner.selector(access)
    local updater = access:call(api.partner):call(api.updater)
    local layer = updater and tableAt(updater:get_field("_TableSelector"), 0)
    if typed(layer, tableLayer) then
        return wildcard(layer, access) or wildcard(tableAt(layer:get_field("_TableSelector"), 1), access)
    end
end

-- 0x75e6b80 and 0x75e6be0 assign the effect and condition owners when a selector is built.
function partner.build(access, native, layer, data)
    assert(typed(layer, pairsByName.holder[1]) and layer:call(api.path):gsub("\\", "/") == data.layer, "Support Hunter layer mismatch")
    local private = assert(layer:call(api.holder):call(api.create))
    assert(not core.same(private, native), "Support Hunter selector alias")
    local entry = assert(tableAt(private, 0))
    assert(typed(entry, tableAction) and not tableAt(private, 1))
    local conditions, count = storage(entry:get_field("_Conditions"), api.conditionCount)
    assert(conditions and count == data.conditions)

    for i = 0, count - 1 do
        local condition = assert(arrays.entry(conditions, i))

        if i == 0 then
            assert(typed(condition, metaCondition) and condition:call(api.metaParam):call(api.metaType) == data.meta)
        end

        condition:call(api.assign, access)
        condition:call(api.setup)
    end

    local effect = assert(entry:get_field("_Effect"))
    assert(typed(effect, "app.NpcAITableEffects.cStreak"))
    effect:call(api.effectOwner, access)
    local plan = effect:call(api.planParam):call(api.plan)
    local rows = plan:call(api.actions):call(api.slots)
    local size = 0

    for _ in pairs(data.slots) do
        size = size + 1
    end

    assert(size > 0 and arrays.length(rows) == size)
    local actions = {}

    for i = 0, size - 1 do
        local row = arrays.entry(rows, i)
        local value = guid(row:call(api.guid))
        local instance = row:call(api.actionData)

        for name, config in pairs(data.slots) do
            if string.pack("<I4I4I4I4", table.unpack(config.words)) == value then
                assert(not actions[name])
                actions[name] = instance
            end
        end
    end

    for name in pairs(data.slots) do
        assert(actions[name], "Missing private Support Hunter " .. name)
    end

    private:call(api.init)
    return private, effect, plan, actions
end

return partner
