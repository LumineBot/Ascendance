local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local refs = require("ascendance.enemy.refs")
local partner = require("ascendance.enemy.partner_ai")
local effects = require("ascendance.enemy.partner_effect")
local response = {}
local binding = {}
local mt = { __index = binding }

local pairsByName = {
    rng = { "System.Random", ".ctor()" },
    roll = { "System.Random", "NextDouble()" },
    current = { "app.mcNpcEnemyMetaActionDetector", "get_CurrentTarget()" },
    partner = { "app.NpcAccessor", "get_PartnerController()" },
    detector = { "app.NpcPartnerController", "get_EnemyMetaActionDetector()" },
    updater = { "app.NpcPartnerController", "get_AITableUpdater()" },
    streak = { "app.NpcPartnerController", "get_StreakUpdater()" },
    controller = { "app.CharacterBase", "get_BaseActionController()" },
    action = { "ace.cActionController", "get_CurrentActionID()" },
    changed = { "ace.cActionController", "get_ActionChangeTrigger()" },
    actor = { "app.EnemyCharacter", "getCurrentAction()" },
    seconds = { "app.cEnemyActionBase", "get_RawTotalElapsedSecond()" },
    context = { "app.cEnemyManageInfo", "get_Context()" },
    valid = { "app.cEnemyManageInfo", "get_CharacterValid()" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    flag = { "app.cEnemyContext", "checkFlagBit(app.EnemyDef.FLAG_BIT)" },
    resolve = { "app.TargetAccessKeyUtil", "getEnemyManageInfo(app.TARGET_ACCESS_KEY, System.Boolean)" },
    reset = { "app.cNpcAITableSelector", "reset()" },
    clear = { "app.cNpcAITableSelector", "clear()" },
    getAccess = { "app.cNpcAITableCondition", "get_Access()" },
    terminate = { "app.NpcAITableEffects.cStreak", "forceTermination()" },
    actionData = { "app.user_data.NpcStreakPlanData.cActionData", "get_ActionData()" },
    stick = { "app.user_data.NpcStreakActionData", "get_LStickEffectParam()" },
    speech = { "app.NpcStreakEffects.cRequestSpeech_Param", ".ctor()" },
    count = { "System.Collections.Generic.List`1<app.cNpcDerivedActionSelector.cDerivedAction>", "get_Count()" },
    item = { "System.Collections.Generic.List`1<app.cNpcDerivedActionSelector.cDerivedAction>", "get_Item(System.Int32)" },
    access = { "app.cNpcStreakEffect", "get_Access()" },
    entity = { "app.cNpcStreakEffect", "get_HunterEntity()" },
    arm = { "app.cHunterArmIk", "update(System.Single, System.Boolean)" },
    desire = { "app.NpcStreakEvaluators.cIsWantPorterRescue", "get_Access()" },
    request = { "app.NpcStreakEffects.cPorterCall", "get_Param()" },
    rideEnd = { "app.NpcStreakEffects.cPorterCall_Param", "get_EndOfAfterRide()" },
    riding = { "app.NpcUtil", "isPorterRiding(app.NpcAccessor)" },
    copy = { "System.Object", "MemberwiseClone()" },
    frame = { "via.Application", "get_FrameCount()" },
    conditions = { "app.user_data.NpcPartnerGlobalParam", "get_CombatPreConditionParam()" },
    list = { "app.user_data.NpcPartnerGlobalParam.cCombatPreConditionParam", "get_ConditionParams()" },
    watcher = { "app.NpcPartnerUtil", "getMasterPlayerStatusWatcher()" },
    history = { "app.mcHunterStatusWatcher", "get_AttackHistory()" },
    bosses = { "app.mcNpcPartnerAnalyzer.cNpcCombatDetector", "get_BossCombatInfoList()" },
    specials = { "app.mcNpcPartnerAnalyzer.cNpcCombatDetector", "get_SpecialBossTargetCombatInfoList()" },
    targets = { "app.mcNpcPartnerAnalyzer.cNpcCombatDetector", "get_QuestBossTargetCombatInfoList()" },
    insert = { "ace.DYNAMIC_ARRAY`1<app.mcNpcPartnerAnalyzer.cNpcCombatDetector.COMBAT_INFO>", "Insert(System.Int32, app.mcNpcPartnerAnalyzer.cNpcCombatDetector.COMBAT_INFO)" },
}

local api = core.api(pairsByName)
local complete = core.enum("app.EnemyDef.FLAG_BIT", "DONE_CONTEXT_SETUP_END")
local outside = core.enum("app.mcNpcCombatDetector.EM_CONDITION_TYPE", "IS_OUT_CONDITION_RANGE")
local none = core.enum("app.NpcPartnerDef.ENEMY_MEATACTION_TYPE_Fixed", "NONE")
local errorState = core.enum("app.cNpcStreakEffect.EFFECT_STATE", "ERROR")
local flying = core.enum("app.CharacterDef.STAND_STATE", "FLY")
local silent = core.enum("app.NpcPartnerDef.SPEECH_SITUATION_Fixed", "MAX")
local targetType = "app.mcNpcCombatDetector.TARGET_STATE"
local combatType = "app.mcNpcPartnerAnalyzer.cNpcCombatDetector.COMBAT_INFO"
local ruleType = "app.user_data.NpcPartnerGlobalParam.cCombatPreConditionParam.ConditionParam"
local updaterType = "app.mcNpcStreakUpdater.cNpcStreakEffectUpdater"
local selectorType = "app.cNpcDerivedActionSelector"
local attackType = "app.NPC_HUNTER_ACTION"

local function method(key)
    return sdk.find_type_definition(pairsByName[key][1]):get_method(api[key])
end

local group2 = {}

-- HunterCharacter.doLateUpdateBegin runs group 2 immediately after arm IK at 0x8722d58. The IK (0x6022780) only moves bones.
function response.beforeGroup2(listener)
    assert(type(listener) == "function")

    if #group2 == 0 then
        sdk.hook(assert(method("arm")), function(args)
            local arm = sdk.to_int64(args[2])

            for _, run in ipairs(group2) do
                core.guard("Hunter flags", run, arm)
            end
        end)
    end

    group2[#group2 + 1] = listener
    return true
end

local function draw()
    local rng = assert(sdk.create_instance("System.Random"))
    rng:call(api.rng)
    return rng:call(api.roll)
end

local function id(value)
    if value then
        return { category = value:get_field("_Category"), index = value:get_field("_Index") }
    end
end

local function typed(obj, name)
    return obj and obj:get_type_definition():get_full_name() == name
end

local function targetOwner(key)
    if key and key:get_field("Category") ~= -1 and key:get_field("UniqueIndex") >= 0 then
        return method("resolve"):call(nil, key, false)
    end
end

local function create(spec)
    for key in pairs(pairsByName) do
        assert(api[key], "Missing Support Hunter binding " .. key)
    end

    assert(complete and outside and none and errorState and flying and silent)

    local self = setmetatable({
        data = spec.data,
        spec = spec,
        owners = {},
        selectors = {},
        partners = {},
        retiring = {},
        clones = {},
        calls = 0,
    }, mt)

    self.live = function(owner)
        return self.service and self.service.allowed(owner)
    end

    self.state = spec.state.new(spec.data, function(slot)
        local owner = slot.owner
        return not slot.retired and owner.info and self.owners[owner.info:get_address()] == owner
            and self.live(owner) and owner.owns(owner.character)
    end, draw, effects.prepare(spec.data))

    self.effects = effects.new(self.state)
    return self
end

local function hold(slot, name, value)
    local previous = slot[name]
    if previous and value and core.same(previous, value) then
        return previous
    end

    slot[name] = value and refs.hold(value)

    if previous then
        refs.drop(previous)
    end

    return slot[name]
end

local function finalize(self, slot)
    if slot.calls ~= 0 then
        return
    end

    if slot.private then
        local controller = slot.access:call(api.partner)
        local tables = controller and controller:call(api.updater)
        local streak = controller and controller:call(api.streak)
        if tables and streak and core.same(tables:get_field("_CurrentEffect"), slot.effect)
            and core.same(streak:get_field("_StreakPlanData"), slot.plan) then
            slot.effect:call(api.terminate)
        end

        slot.private:call(api.reset)
        slot.private:call(api.clear)
    end

    -- 0x94c77c0 can still be reading the last clone. A bind in a later frame drops it.
    if slot.clone then
        self.clones[#self.clones + 1] = { slot.clone, slot.filtered, frame = method("frame"):call(nil) }
        slot.clone, slot.filtered = nil, nil
    end

    for _, name in ipairs({ "private", "selector", "layer", "filtered", "original", "detected", "access" }) do
        hold(slot, name)
    end

    slot.plan, slot.actions, slot.effect = nil, nil, nil
    self.retiring[slot] = nil
end

local function clearRuntime(self, slot)
    if not slot or slot.retired then
        return
    end

    slot.retired = true

    if slot.native and self.selectors[slot.native] == slot then
        self.selectors[slot.native] = nil
    end

    if self.partners[slot.key] == slot then
        self.partners[slot.key] = nil
    end

    if self.state.active[slot.key] == slot then
        self.state.active[slot.key] = nil
    end

    self.effects:forget(slot)
    self.retiring[slot] = true
    finalize(self, slot)
end

local function idle(self)
    return not next(self.owners) and not next(self.retiring) and not next(self.partners)
        and not next(self.selectors) and not next(self.state.active) and self.calls == 0
        and not self.lastHistory and not next(self.effects.commands) and not next(self.effects.camera)
        and not next(self.effects.flags)
end

function binding:bind(service, owner)
    assert(owner.info and owner.character and owner.owns(owner.character), "Support Hunter owner missing")
    assert(not self.service or self.service == service, "Support Hunter service busy")
    local key = owner.info:get_address()
    assert(not self.owners[key] or self.owners[key] == owner, "Support Hunter owner changed")

    for slot in pairs(self.retiring) do
        if slot.owner == owner or slot.enemy == key then
            return nil, "Support Hunter callback pending"
        end
    end

    if idle(self) then
        self.failure = nil
    end

    for i = #self.clones, 1, -1 do
        if self.clones[i].frame ~= method("frame"):call(nil) then
            local old = table.remove(self.clones, i)
            refs.drop(old[1])
            refs.drop(old[2])
        end
    end

    assert(partner.activate(self))
    self.service, self.owners[key] = service, owner
    return true
end

function binding:unbind(service, owner)
    if self.service ~= service then
        return self.service == nil
    end

    for key, row in pairs(self.owners) do
        if row == owner then
            self.owners[key] = nil
        end
    end

    for slot in pairs(self.retiring) do
        if slot.owner == owner then
            finalize(self, slot)
        end
    end

    self.state:forget(owner)

    if self.lastHit == owner then
        self.lastHit = nil
        hold(self, "lastHistory")
    end

    for _, slot in pairs(self.partners) do
        if slot.owner == owner then
            clearRuntime(self, slot)
        end
    end

    if idle(self) then
        assert(partner.deactivate(self))
        self.service = nil
    end

    return true
end

-- Both effects end at once by default. None shares its effect() with other classes, this one has its own (0x60dd660).
local function carry(self, action)
    local holder = action:call(api.stick)
    local param = holder:get_field("_Param")

    if not self.carrier then
        local carrier = assert(sdk.create_instance(pairsByName.speech[1]))
        carrier:call(api.speech)
        assert(carrier:get_field("_SpeechSituation") == silent, "Support Hunter effect")
        self.carrier = refs.hold(carrier)
    end

    if not core.same(param, self.carrier) then
        -- A script reset leaves the previous one in place.
        assert(typed(param, "app.cNpcStreakEffectParam_None") or typed(param, pairsByName.speech[1]), "Support Hunter stick effect")
        holder:set_field("_Param", self.carrier)
    end
end

local function register(self, slot, access)
    local selector = partner.selector(access)
    if slot.native and (not selector or slot.native ~= selector:get_address()) then
        self.selectors[slot.native] = nil
        slot.private:call(api.reset)
        hold(slot, "selector")
        slot.native = nil
    end

    if selector and not slot.native then
        if not slot.private then
            local layer = assert(self.service.layer(slot.owner), "Support Hunter layer unavailable")
            local private, effect, plan, actions = partner.build(access, selector, layer, self.data)
            hold(slot, "private", private)
            hold(slot, "layer", layer)
            slot.effect, slot.plan, slot.actions = effect, plan, actions

            for name in pairs(self.spec.move) do
                carry(self, actions[name])
            end
        end

        local key = selector:get_address()
        assert(not self.selectors[key] and not core.same(selector, slot.private), "Support Hunter selector alias")
        hold(slot, "selector", selector)
        slot.native, self.selectors[key] = key, slot
    end
end

local function owned(self, info)
    local row = info and self.owners[info:get_address()]
    if row and self.live(row) and row.owns(row.character) and info:call(api.valid)
        and core.same(info:call(api.context), row.holder) and row.holder:call(api.em):call(api.flag, complete) then
        return row
    end
end

function binding:detect(detector, info, target)
    local row = owned(self, info)
    if not row or self.spec.herd and row.role ~= self.state.enums.boss or not target or not core.same(targetOwner(target:get_field("Key")), info) then
        return
    end

    local access = detector:get_field("_Access")
    local controller = access and access:call(api.partner)
    if not controller or not core.same(controller:call(api.detector), detector) then
        return
    end

    local key = access:get_address()
    local old = self.partners[key]

    local function elapsed()
        local action = row.character:call(api.actor)
        return action and action:call(api.seconds)
    end

    local slot = self.state:detect(row, key, target:get_address(), id(target:get_field("ActionID")), id(target:get_field("PrevID")), elapsed)
    if old ~= slot then
        clearRuntime(self, old)
    end

    if slot then
        if not self.partners[key] then
            self.partners[key], slot.calls, slot.enemy = slot, 0, info:get_address()
            hold(slot, "access", access)
            hold(slot, "detected", target)
        end

        register(self, slot, access)
        return self.data.meta
    end
end

local function clock(self, slot)
    if slot and self.state:lookup(slot.key) == slot then
        local detector = slot.access:call(api.partner):call(api.detector)
        local target = detector and detector:call(api.current)
        if target and target:get_address() == slot.target and target:get_field("MetaType") == self.data.meta
            and core.same(targetOwner(target:get_field("Key")), slot.owner.info) then
            local character = slot.owner.character
            local controller = character:call(api.controller)
            local current = controller and id(controller:call(api.action))
            local action = current and character:call(api.actor)
            return current, controller and controller:call(api.changed), action and action:call(api.seconds)
        end
    end
end

function binding:redirect(selector)
    local slot = self.selectors[selector]
    if not slot then
        return
    end

    local current, changed, seconds = clock(self, slot)
    if current and self.state:select(slot.key, slot.target, current, changed, seconds) then
        return slot
    end

    if slot.private:get_field("_CurrentTable") then
        slot.private:call(api.reset)
    end
end

local function privatePlan(self, slot)
    if slot and slot.private and self.state:lookup(slot.key) == slot then
        local updater = slot.access:call(api.partner):call(api.streak)
        if updater and core.same(updater:get_field("_StreakPlanData"), slot.plan) then
            return updater
        end
    end
end

function binding:evaluate(instance)
    for _, slot in pairs(self.partners) do
        local updater = privatePlan(self, slot)
        local interrupts = updater and updater:get_field("_InterruptSelector")
        if typed(interrupts, selectorType) then
            local list = interrupts:get_field("_DerivedActions")
            for i = 0, list:call(api.count) - 1 do
                if core.same(instance, list:call(api.item, i)) then
                    local data = instance:get_field("_ActionData"):call(api.actionData)

                    for _, name in ipairs(self.spec.timed) do
                        if core.same(data, slot.actions[name]) then
                            local current, changed, seconds = clock(self, slot)
                            return self.state:evaluate(slot.key, slot.target, current, changed, seconds, name)
                        end
                    end
                end
            end
        end
    end
end

function binding:effect(instance, index)
    local access = instance and instance:call(api.access)
    local slot = access and self.partners[access:get_address()]
    local updater = privatePlan(self, slot)
    local current = updater and updater:get_field("_EffectUpdater")
    if not typed(current, updaterType) then
        return
    end

    local entries = current:get_field("_EffectUpdater")
    if entries and arrays.length(entries) == 3 and core.same(arrays.entry(entries, index), instance) then
        local action = current:get_field("_StreakActionData")

        for name, data in pairs(slot.actions) do
            if core.same(action, data) then
                return slot, name
            end
        end
    end
end

local function copy(obj)
    local result = obj:call(api.copy)
    assert(result and not core.same(result, obj) and typed(result, obj:get_type_definition():get_full_name()),
        "Support Hunter parameter clone failed")
    return result
end

-- Base 0x94c7823 reads the detector parameters once. Beta 0x55854d3 skips only the range condition.
local function filtered(data, source)
    local parent = copy(source)
    local preconditions = copy(source:call(api.conditions))
    local old = preconditions:call(api.list)
    assert(arrays.length(old) == data.conditionCount)
    local rows = assert(arrays.create(ruleType, data.conditionCount - 1))
    assert(arrays.length(rows) == data.conditionCount - 1)
    local used = 0

    for i = 0, arrays.length(old) - 1 do
        local rule = arrays.entry(old, i)
        if rule:get_field("Type") == outside then
            assert(i == data.rangeIndex)
        else
            rows:call("Set", used, rule)
            used = used + 1
        end
    end

    assert(used == data.conditionCount - 1)
    preconditions:set_field("_ConditionParams", rows)
    parent:set_field("_CombatPreConditionParam", preconditions)
    assert(core.same(parent:call(api.conditions):call(api.list), rows))
    assert(core.same(source:call(api.conditions):call(api.list), old))
    return parent
end

function binding:range(detector, target)
    if not detector or not detector:get_type_definition():is_a("app.mcNpcCombatDetector") then
        return
    end

    local access = detector:get_field("_Access")
    local slot = access and self.state:lookup(access:get_address())
    if not slot then
        return
    end

    -- One detector checks its targets in turn, so the previous call has returned.
    hold(slot, "clone")

    if not slot.ignoreRange then
        return
    end

    slot.ignoreRange = nil

    if not core.same(target:get_field("EmInfo"), slot.owner.info) then
        return
    end

    local param = detector:get_field("_PartnerGlobalParam")
    if not core.same(slot.original, param) then
        hold(slot, "filtered", filtered(self.data, param))
        hold(slot, "original", param)
    end

    local private = copy(detector)
    private:set_field("_PartnerGlobalParam", slot.filtered)
    assert(core.same(detector:get_field("_PartnerGlobalParam"), param))
    assert(core.same(private:get_field("_PartnerGlobalParam"), slot.filtered))
    return hold(slot, "clone", private)
end

local function historyOwner(history)
    local watcher = method("watcher"):call(nil)
    return watcher and core.same(watcher:call(api.history), history)
end

function binding:hit(history, key)
    if historyOwner(history) then
        local target = targetOwner(key)
        self.lastHit = target and self.owners[target:get_address()] or nil
        hold(self, "lastHistory", self.lastHit and history or nil)
    end
end

local function combatList(list)
    local count = list:get_field("_Count")
    local data = list:get_field("_Array")
    assert(count == 0 or count > 0 and data and count <= arrays.length(data), "Invalid NPC combat list")
    return data, count
end

-- Only earlier bosses have been appended at the beta special check (0x1ef3f9, 0x1f0daa).
function binding:special(detector, row)
    if row.role == self.state.enums.boss or not historyOwner(self.lastHistory) then
        return
    end

    local bosses, count = combatList(detector:call(api.bosses))
    local info, index

    for i = 0, count - 1 do
        local entry = arrays.entry(bosses, i)
        if core.same(entry:get_field("EmInfo"), row.info) and entry:get_field("IsBoss") and not entry:get_field("IsQuest") then
            info, index = entry, i
            break
        end
    end

    if not info or row ~= owned(self, row.info) then
        return
    end

    local candidate = {
        key = row,
        role = row.role,
        group = info:get_field("GroupID"),
        fly = row.holder:call(api.em):get_field("StandState") == flying,
    }

    local matches = {}

    for i = 0, index do
        local other = arrays.entry(bosses, i)
        local entry = other:get_field("EmInfo")
        local actor = entry and self.owners[entry:get_address()]
        if actor and other:get_field("GroupID") == candidate.group and self.live(actor) and actor.owns(actor.character) then
            matches[1] = { group = candidate.group, current = id(actor.character:call(api.controller):call(api.action)) }
            break
        end
    end

    if not self.state:special(candidate, self.lastHit, matches) then
        return
    end

    local specials = detector:call(api.specials)
    local entries, size = combatList(specials)
    for i = 0, size - 1 do
        if core.same(arrays.entry(entries, i):get_field("EmInfo"), row.info) then
            return
        end
    end

    local at = 0

    for i = 0, index - 1 do
        if at == size then
            break
        end

        local earlier = arrays.entry(bosses, i)
        if not earlier:get_field("IsQuest") and core.same(earlier:get_field("EmInfo"), arrays.entry(entries, at):get_field("EmInfo")) then
            at = at + 1
        end
    end

    local value = sdk.to_valuetype(sdk.to_ptr(bosses:get_address() + 0x20 + index * 0x80), combatType)
    assert(core.same(value:get_field("EmInfo"), row.info), "NPC boss record changed")
    specials:call(api.insert, at, value)
    detector:set_field("_SpecialBossTargetCombatInfoList", specials)
end

-- Base 0x78948dd and 0x78948fe copy the quest target into both lists. COMBAT_INFO[] indexing at 0x5105cda.
local function setDown(self, list, state)
    local data, count = combatList(list)
    for i = 0, count - 1 do
        local info = arrays.entry(data, i)
        local row = not info:get_field("IsDownEx") and owned(self, info:get_field("EmInfo"))
        if row then
            local current = id(row.character:call(api.controller):call(api.action))
            if current and current.category == 0 and self.spec.down[current.index] then
                local ptr = sdk.to_ptr(data:get_address() + 0x20 + i * 0x80)
                sdk.set_native_field(ptr, state, "IsDownEx", true)
            end
        end
    end
end

function binding:ban(instance, name)
    local accessor = name == "rescue" and api.getAccess or name == "wants" and api.desire or api.access
    local access = instance:call(accessor)
    local slot = access and self.state:lookup(access:get_address())
    if not slot or not slot.banRide then
        return
    end

    if name == "rescue" or name == "wants" then
        return 0
    elseif name == "failed" then
        return 1
    elseif name == "calling" and instance:get_field("_RequestCall")
        and instance:call(api.request):call(api.rideEnd) and not method("riding"):call(nil, access) then
        return errorState
    end
end

local function unpackValue(ptr, name)
    return sdk.to_valuetype(sdk.to_ptr(sdk.to_int64(ptr) & 0x7fffffffffffffff), name)
end

local function get(ptr)
    return sdk.to_managed_object(ptr)
end

local function skip(value)
    thread.get_hook_storage().result = value
    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function result(value)
    return thread.get_hook_storage().result or value
end

local function safe(self, key, callback, ...)
    local ok, output = pcall(callback, ...)
    if ok then
        return output
    end

    if not self.failure then
        self.failure = "Support Hunter " .. key .. " " .. tostring(output)

        if self.service then
            core.guard(self.spec.label .. " Support Hunter", self.service.fail, self.failure)
        end

        core.fail(self.spec.label, self.failure)
    end
end

local function enterCall(self, storage, slot)
    self.calls = self.calls + 1
    storage.slot = slot
    storage.active = true

    if slot then
        slot.calls = slot.calls + 1
    end
end

local function exitCall(self, storage)
    self.calls = self.calls - 1
    local slot = storage.slot
    if slot then
        slot.calls = slot.calls - 1

        if slot.retired then
            finalize(self, slot)
        end
    end

    if idle(self) then
        assert(partner.deactivate(self))
        self.service = nil
    end
end

function binding:install()
    assert(not self.installed)

    local function before(name, pre, post)
        assert(partner.register(self, name, function(args, storage)
            if next(self.owners) and not self.failure then
                return safe(self, name, pre, args, storage)
            end
        end, post))
    end

    local function hook(name, pre, post)
        before(name, pre, function(value, storage)

            if storage.active then
                local slot = storage.slot
                if post and not self.failure and (not slot or safe(self, name, self.state.lookup, self.state, slot.key) == slot) then
                    value = safe(self, name, post, value, storage) or value
                end

                safe(self, name, exitCall, self, storage)
            end

            return result(value)
        end)
    end

    if self.spec.herd then
        -- Beta 0x4876c0 excludes non-leaders before the meta action scan.
        hook("scan", function(args)
            local row = owned(self, targetOwner(unpackValue(args[3], "app.TARGET_ACCESS_KEY")))
            if row and row.role ~= self.state.enums.boss then
                local detector = get(args[2])
                local access = detector:get_field("_Access")
                local controller = access and access:call(api.partner)
                if controller and core.same(controller:call(api.detector), detector) then
                    return skip()
                end
            end
        end)
    end

    hook("get", function(args)
        if self.owners[sdk.to_int64(args[3])] then
            local meta = self:detect(get(args[2]), get(args[3]), get(args[4]))
            if meta then
                return skip(sdk.to_ptr(meta))
            end
        elseif self.spec.other and next(self.partners) then
            local target = get(args[4])
            if target and target:get_field("EmID") == self.spec.other then
                local detector = get(args[2])
                local access = detector:get_field("_Access")
                local controller = access and access:call(api.partner)
                if controller and core.same(controller:call(api.detector), detector) then
                    self.state:other(access:get_address())
                end
            end
        end
    end)

    hook("rebuild", function(args, storage)
        if next(self.partners) then
            local updater = get(args[2])
            local access = updater:get_field("_Access")
            local slot = access and self.partners[access:get_address()]
            if slot and core.same(updater, access:call(api.partner):call(api.updater)) then
                enterCall(self, storage, slot)
            end
        end
    end, function(_, storage)

        local slot = storage.slot
        if self.state:lookup(slot.key) == slot then
            register(self, slot, slot.access)
        end
    end)

    before("reset", function(args)
        local slot = self.selectors[sdk.to_int64(args[2])]
        if slot and slot.private:get_field("_CurrentTable") then
            slot.private:call(api.reset)
        end
    end)

    hook("selector", function(args, storage)
        local slot = self:redirect(sdk.to_int64(args[2]))
        if slot then
            enterCall(self, storage, slot)
            args[2] = sdk.to_ptr(slot.private:get_address())
        end
    end)

    hook("evaluate", function(args)
        if next(self.partners) and self:evaluate(get(args[2])) == 0 then
            return skip(sdk.float_to_ptr(0))
        end
    end)

    hook("update", function(args)
        if not next(self.partners) then
            return
        end

        local instance = get(args[2])
        local slot, name = self:effect(instance, 1)
        local kind = slot and self.spec.move[name]
        if kind then
            local state, reason = self.effects:move(slot, instance, kind)
            assert(state ~= nil, reason)
            return skip(sdk.to_ptr(state))
        end
    end)

    before("aim", function(args)
        local instance = get(args[2])
        local slot, name = self:effect(instance, 2)
        if slot and name == "guard" then
            self.effects:aim(slot, instance)
        end
    end)

    hook("jump", function(args, storage)
        local instance = get(args[3])
        local slot, name = self:effect(instance, 0)
        if slot and self.spec.jump[name] then
            enterCall(self, storage, slot)
            storage.instance, storage.output = instance, args[1]
        end
    end, function(value, storage)

        assert(sdk.to_int64(storage.output) == sdk.to_int64(value))
        local action = unpackValue(value, attackType)

        if storage.instance:call(api.entity):get_field("_WeaponHandling") then
            self.effects:jump(storage.slot, storage.instance, action:get_field("<StickInputWorldVec>k__BackingField"))
        end
    end)

    hook("porter", function(args)
        local instance = get(args[2])
        local slot, name = self:effect(instance, 0)
        if slot and name == "dismount" then
            local value = self.effects:porter(slot, instance)
            if value ~= nil then
                return skip(sdk.to_ptr(value))
            end
        end
    end)

    hook("judge", function(args, storage)
        if next(self.effects.commands) then
            local work = get(args[3])
            local slot = self.effects:command(work)
            if slot then
                enterCall(self, storage, slot)
                storage.work = work
            end
        end
    end, function(value, storage)

        if self.effects:command(storage.work) == storage.slot then
            return sdk.to_ptr(self.effects:judge(storage.work, sdk.to_int64(value) & 0xffffffff))
        end
    end)

    hook("camera", function(args, storage)
        local slot = self.effects.camera[sdk.to_int64(args[2])]
        if slot then
            storage.camera = get(args[2])
            storage.point = self.effects:aimBefore(storage.camera)
            if storage.point then
                enterCall(self, storage, slot)
            end
        end
    end, function(_, storage)

        self.effects:aimAfter(storage.camera, storage.point)
    end)

    response.beforeGroup2(function(arm)
        if self.effects.flags[arm] then
            self.effects:execute(arm, 2)
        end
    end)

    for _, key in ipairs({ "rescue", "wants", "failed", "calling" }) do
        hook(key, function(args)
            local answer = self:ban(get(args[2]), key)
            if answer ~= nil then
                return skip(key == "wants" and sdk.float_to_ptr(answer) or sdk.to_ptr(answer))
            end
        end)
    end

    if self.spec.range then
        before("range", function(args)
            if next(self.state.active) then
                local private = self:range(get(args[2]), unpackValue(args[3], targetType))
                if private then
                    args[2] = sdk.to_ptr(private:get_address())
                end
            end
        end)
    end

    if self.spec.herd then
        before("hit", function(args)
            self:hit(get(args[2]), unpackValue(args[3], "app.TARGET_ACCESS_KEY"))
        end)
    end

    if self.spec.herd or self.spec.down then
        local state = assert(sdk.find_type_definition(combatType))

        hook("candidate", function(args, storage)
            if self.spec.down or self.lastHit and self.lastHit.role ~= self.state.enums.boss then
                enterCall(self, storage)
                storage.lastHit = self.lastHit
                storage.detector = get(args[2])
            end
        end, function(_, storage)

            if self.spec.down then
                setDown(self, storage.detector:call(api.bosses), state)
                setDown(self, storage.detector:call(api.targets), state)
            elseif storage.lastHit and self.lastHit == storage.lastHit then
                self:special(storage.detector, storage.lastHit)
            end
        end)
    end

    self.installed = true
    return true
end

function response.new(spec)
    local npc = {}
    local runtime, installError

    function npc.install()
        if installError then
            return nil, installError
        end

        if not runtime then
            local ok, err = pcall(function()
                runtime = create(spec)
                runtime:install()
            end)

            if not ok then
                installError = tostring(err)
                return nil, installError
            end
        end

        return true
    end

    function npc.prepare(layer, allowed, fail)
        local ok, err = npc.install()
        if not ok then
            return nil, err
        end

        if type(layer) ~= "function" or type(allowed) ~= "function" or type(fail) ~= "function" then
            return nil, "Missing Support Hunter services"
        end

        local service = { layer = layer, allowed = allowed, fail = fail }

        function service.bind(owner)
            return runtime:bind(service, owner)
        end

        function service.unbind(owner)
            return runtime:unbind(service, owner)
        end

        return service
    end

    function npc.idle()
        return not runtime or idle(runtime)
    end

    return npc
end

return response
