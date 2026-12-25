local arrays = require("ascendance.enemy.arrays")
local core = require("ascendance.core")
local M = {}
local bridge, methods, api, bool_type, timing_type
local signs, leased, watched = {}, {}, {}
local prepared
local skip = sdk.PreHookResult.SKIP_ORIGINAL
local head = core.enum("app.EnemyDef.Damage.ACTION_TYPE", "MULTI_PARTS_GRP_02")
local blast = core.enum("app.EnemyDef.Damage.ACTION_PRIORITY_CATEGORY", "BLAST")
local block = core.enum("app.EnemyDef.Damage.ACTION_PRIORITY_CATEGORY", "BLOCK")
-- No PLAY_TARGET has this value.
local marker = 0x7fffffff

local gate = core.api({
    enabled = { "app.cEmModuleEvent.cRequestEventPlayArg", "get_IsEnableIntrrput()" },
})

function M.arm(entry)
    local event = entry.event
    if event:get_field("_PlayTargetType") == 0 and not event:get_field("_IsWaitAccept") then
        event:set_field("_PlayTargetType", marker)
    end
end

function M.unwatch(entry)
    if watched[entry.key] == entry then
        watched[entry.key] = nil

        if entry.event:get_field("_PlayTargetType") == marker then
            entry.event:set_field("_PlayTargetType", 0)
        end
    end
end

-- updateInterrupt asks an event with a target at 0x99fe660, after EVENT_PLAYING and before NPC_JACK. No ends the pass.
function M.watch(em, run)
    local event = assert(em:get_field("Event"):get_field("RequestEventPlayArg"))
    local entry = { event = event, key = event:get_address(), run = run }
    assert(not watched[entry.key], "enemy interrupts already watched")
    watched[entry.key] = entry
    M.arm(entry)
    return entry
end

local function asked(args)
    local entry = watched[sdk.to_int64(args[2])]
    if entry then
        local storage = thread.get_hook_storage()
        storage.interrupts = entry

        if entry.event:get_field("_PlayTargetType") == marker then
            storage.armed = true
            return skip
        end
    end
end

local function answered(value)
    local storage = thread.get_hook_storage()
    local entry = storage.interrupts
    if entry and (storage.armed or sdk.to_int64(value) & 1 ~= 0) then
        return sdk.to_ptr(entry.run() and 0 or 1)
    end

    return value
end

function M.prepare()
    if not prepared then
        local ty = sdk.find_type_definition("app.cEmModuleEvent.cRequestEventPlayArg")
        assert(ty:get_field("_PlayTargetType") and ty:get_field("_IsWaitAccept"))
        sdk.hook(ty:get_method(assert(gate.enabled)), asked, answered)

        re.on_script_reset(function()
            for _, entry in pairs(watched) do
                M.unwatch(entry)
            end
        end)

        prepared = true
    end

    return true
end

local function active(h)
    bridge.verify(h)
    local manager = assert(h.em:get_field("AIStateManager"))
    local ai = assert(manager:get_field("_AIUpdate"))
    assert(bridge.same(ai:call(api.ai_context), h.spec.holder))
    assert(bridge.same(ai:call(api.ai_params), h.spec.accessor:call(api.params)))
    return manager, ai
end

local function lookup(h, kind, fixed)
    local data = h.bindings.dictionary
    local desc = assert(data.rows[kind] and data.rows[kind][fixed], "unknown reaction")
    local accessor = h.spec.accessor
    local dictionary = assert(accessor:call(api.params):call(api.dictionary))
    local holder = assert(dictionary:get_field("_ActionIDHolder"))
    assert(bridge.guid_matches(holder:get_field("_ExportGuid"), data.export))
    assert(holder:get_field("_ActionID"):get_field("_ConvertDict"))
    local field = kind == "damage" and "_DamageConditionActionTupleDict" or "_StateSignConditionActionTupleDict"
    local rows = assert(dictionary:get_field(field))
    local extension = assert(accessor:call(api.extend):get_field("<Base>k__BackingField"))
    -- setup keeps fixed keys at 0x824fc42, including rows outside the runtime enums.
    local id = assert(dictionary:call(api.check_action, rows, fixed, h.em, extension))
    local index = id:get_field("_Index")
    assert(id:get_field("_Category") == 0 and desc.actions[index] ~= nil, "unavailable reaction")
    return bridge.carrier(h, index), id, desc, dictionary
end

local function disabled(h, stock)
    local timing = ValueType.new(timing_type)
    if methods.disabled_state:call(nil, h.spec.holder, 0, timing)
        or methods.disabled_interrupt:call(nil, h.spec.holder, 2, timing) then
        return true
    end

    if h.em:call(api.continued, core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_DAMAGE_ACTION"))
        or h.em:call(api.continued, core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_DAMAGE_ACTION_IGNORE_FORCE_KILL"))
        or h.em:call(api.continued, core.enum("app.EnemyDef.CONTINUE_FLAG", "SUPER_ARMOR"))
        or h.em:call(api.continued, core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_DAMAGE_DURING_GRAPPLE")) then
        return true
    end

    local action = h.spec.character:call(api.current_action)
    if action and action:call(api.action_attr, core.enum("app.EnemyDef.ACT_ATTR", "DISABLE_BELOW_SLEEP_DAMAGE")) then
        return true
    end

    local flags = assert(stock:call(api.stock_flags))
    return flags:call(api.stock_flag, core.enum("app.cEnemyStockDamage.GLOBAL_FLAG", "IS_HIT_NO_DAMAGE_REACTION"))
end

local function stronger(hit, cutoff)
    local current = hit:get_field("DamageActionType")
    if current == 0 then
        return hit:call(api.hit_pending)
    end

    return current == head or hit:get_field("DamageActionPriority") <= cutoff
end

-- Running reactions outrank Elderseal through BLAST. On a fresh hit it follows BLOCK (beta 0x90e4ac, 0x1c663d3).
function M.can_seal(h, stock)
    return not stronger(assert(h.em:get_field("Hit")), blast) and not disabled(h, stock)
end

local function apply(h, name, route, stock)
    assert(name == "BARRIER_SEALED" and h.spec.state().barrier_sealed_ready == true)
    local hit = assert(h.em:get_field("Hit"))
    if disabled(h, stock) or stronger(hit, block) then
        h.spec.reacted(name, "limit")
        return true
    end

    local action, id = lookup(h, route.kind, route.fixed)
    local old = hit:get_field("DamageActionID")
    local previous = ValueType.new(sdk.find_type_definition("ace.ACTION_ID"))
    previous:set_field("_Category", old:get_field("_Category"))
    previous:set_field("_Index", old:get_field("_Index"))
    hit:set_field("DamageActionID", id)
    local chosen = hit:get_field("DamageActionID")
    if chosen:get_field("_Category") ~= action.category or chosen:get_field("_Index") ~= action.index then
        hit:set_field("DamageActionID", previous)
        error("Teostra hit selection failed")
    end

    h.damage = { hit = hit, previous = previous, index = action.index, kind = hit:get_field("DamageActionType") }
    h.spec.reacted(name, "activate")
    return true
end

local function controller(h, manager)
    local interrupts = assert(manager:get_field("_AIInterrputs"))
    local unique = bridge.typed(arrays.entry(interrupts, 7), "app.cEmAIInterruptUnique")
    assert(bridge.same(unique:get_field("_Context"), h.spec.holder))
    assert(bridge.same(unique:get_field("_AIStateManager"), manager))
    local master = assert(unique:get_field("_EntityHolders"):get_field("<Master>k__BackingField"))
    assert(bridge.same(master:get_field("_Accessor"), h.spec.accessor))
    assert(bridge.same(master:get_field("Character"), h.spec.character))
    return master, interrupts, unique
end

function M.mark(h, name, stock)
    local manager = active(h)
    local route = assert(h.bindings.dictionary.routes[name], "unknown Teostra reaction")
    assert(type(h.spec.reacted) == "function")
    assert(h.em:get_field("Conditions"):get_field("_Enable"))

    if route.kind == "damage" then
        return apply(h, name, route, stock)
    end

    assert(name == "BARRIER_SEALED_END")

    if h.sign or h.pending then
        return true
    end

    controller(h, manager)
    h.pending = M.watch(h.em, function() return M.interrupt(h) end)
    return true
end

local function cancel(h)
    if h.pending then
        M.unwatch(h.pending)
        h.pending = nil
    end
end

local function release(h)
    local sign = h.sign
    if not sign then
        return
    end

    local entries = sign.manager:get_field("_AIInterrputs")
    if bridge.same(entries, sign.entries) and bridge.same(arrays.entry(entries, 7), sign.instance) then
        entries:call("Set", 7, sign.original)
        assert(bridge.same(arrays.entry(entries, 7), sign.original))
    end

    signs[sign.instance:get_address()] = nil
    leased[sign.manager:get_address()] = nil
    h.sign = nil
end

local function sign_instance(h, manager)
    local obj = h.sign_instance
    if not obj then
        obj = bridge.create(h, "app.cEmAIInterruptStateSign")
        if not obj:get_field("_EnterEvent") then
            obj:call(api.sign_init)
        end

        assert(obj:get_field("_ExitEvent") and obj:get_field("_EnterEvent"))
        assert(obj:get_field("_ID") == -1)
        obj:set_field("_ID", 7)
        obj:call(api.sign_context, h.spec.holder)
        obj:call(api.sign_accessor, h.spec.accessor)
        h.sign_instance = obj
    end

    assert(obj:get_field("_ID") == 7)
    assert(bridge.same(obj:get_field("_Context"), h.spec.holder))
    assert(bridge.same(obj:get_field("_AIStateManager"), manager))
    assert(bridge.same(obj:get_field("_ParamHolder"), h.spec.accessor:call(api.params)))
    assert(bridge.same(obj:get_field("_Extend"), h.spec.accessor:call(api.extend)))
    return obj
end

local function ready(h, manager)
    local state = h.spec.state()
    if not state.barrier_sealed_end_ready or not h.em:get_field("Conditions"):get_field("_Enable") then
        cancel(h)
        return false
    end

    local option = h.em:call(api.transition)
    if option == 5 or manager:call(api.area_move) then
        return false
    end

    if option >= 2 and option <= 4 and not h.em:call(api.continued, core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_ACTION_CANCEL")) then
        return false
    end

    return state.override_ai_transition_timing_now or h.em:get_field("BTable"):get_field("_IsBTableEnd")
end

local checks = {
    state = { "app.EnemyUtil.AI", "requestChangeState(app.cEnemyContextHolder, app.EnemyDef.AI_STATE_ID, System.Nullable`1<app.EnemyDef.AI_TRANSITION_TIMING>)" },
    sign = { "app.EnemyUtil.AI", "requestInterrupt(app.cEnemyContextHolder, app.EnemyParamHolder, app.cEnemyExtendHolder, app.EnemyDef.STATE_SIGN_ACTION_TYPE, System.Nullable`1<app.EnemyDef.AI_TRANSITION_TIMING>)" },
    resist = { "app.cEnemyBadConditionFlash", "get_FlashResistLevel()" },
    finish = { "app.cEnemyActivateValueBase", "endCore()" },
    timeout = { "app.cEnemyActivateValueBase", "timeout()" },
    angry = { "app.cEnemyContext", "get_IsAngry()" },
    coordinator = { "app.EnemyManager", "get_AreaMoveCoordinatorManager()" },
    schedule = { "app.mcEnemyAreaMoveCoordinator", "recalcScheule(app.cEnemyContextHolder, app.mcEnemyAreaMoveCoordinator.CALC_SCHEDULE_TYPE, System.Boolean, System.Boolean, System.Boolean)" },
    enable = { "ace.minicomponent.cMiniComponentContainer_OrderedBase", "activateComponentBase(System.Int32)" },
    disable = { "ace.minicomponent.cMiniComponentContainer_OrderedBase", "deactivateComponentBase(System.Int32)" },
}

local check = {}

-- The active flash that updateInterrupt picks at 0x99fe6da.
function M.flash(conditions)
    local conflict = arrays.entry(conditions:get_field("_Conditions"), 19)
    local field = conflict:get_field("_State") == 1 and "<FlashEm>k__BackingField" or "<Flash>k__BackingField"
    local flash = assert(conditions:get_field(field))
    return flash:get_field("_State") == 1 and flash or nil
end

local function flash_interrupt(conditions, manager, updating, request)
    local flash = M.flash(conditions)
    if not flash or manager:call(api.interrupt_exists, 15, true) then
        return false
    end

    if check.resist:call(flash) ~= 2 then
        if request(15) then
            return true
        end

        if not updating then
            return false
        end
    end

    check.finish:call(flash)
    local value = assert(flash:get_field("_Value"))
    value:set_field("_Value", value:get_field("DefaultValue"))
    return false
end

local function angry_components(manager, toggle)
    local components = assert(manager:get_field("MiniCompUpdator_CtrlUpdate"))
    toggle:call(components, 47)
    toggle:call(components, 45)
end

-- Only while the seal is ready. Beta 0x54d86e3 inserts its sign before ATTACK_HIT.
local function earlier(h, manager)
    local em, holder = h.em, h.spec.holder
    local btable = em:get_field("BTable")
    local updating = btable:get_field("_IsReuqestUpdateBTable")
    local normal = ValueType.new(timing_type)

    local function request(id, timing)
        return methods.interrupt:call(nil, holder, id, timing or normal)
    end

    if request(17) or request(2) then
        return true
    end

    local conditions = em:get_field("Conditions")
    if flash_interrupt(conditions, manager, updating, request)
        or (manager:call(api.interrupt_exists, 26, true) and btable:get_field("_IsForbidCancelBTableFromStory"))
        or request(14) then
        return true
    end

    local now = ValueType.new(timing_type)
    now:set_field("_HasValue", true)
    now:set_field("_Value", 0)
    local immediate = em:get_field("Entrance"):get_field("<IsSuspend_Exit>k__BackingField") or arrays.value(em:get_field("_FlagArray"), 28)
    if request(25, immediate and now or normal) then
        check.state:call(nil, holder, 1, now)
        return true
    end

    local params, extend = h.spec.accessor:call(api.params), h.spec.accessor:call(api.extend)

    local function sign(id, force)
        return check.sign:call(nil, holder, params, extend, id, force and now or normal)
    end

    local angry = conditions:get_field("<Angry>k__BackingField")
    if sign(0, angry:get_field("_IsImmediateActivate") or angry:get_field("_IsSkipStateSignStart")) then
        if em:get_field("Area"):get_field("_IsTransitionAreaMove") then
            local coordinator = check.coordinator:call(sdk.get_managed_singleton("app.EnemyManager"))
            check.schedule:call(coordinator, holder, 29, false, false, false)
        end

        angry_components(manager, check.enable)
        return true
    end

    if sign(1, angry:get_field("_IsSkipStateSignEnd")) then
        angry_components(manager, check.disable)
        return true
    end

    local tired = conditions:get_field("<Tired>k__BackingField")
    if sign(2, tired:get_field("_IsSkipStateSignStart")) or sign(3, tired:get_field("_IsSkipStateSignEnd")) then
        return true
    end

    if not sign(4) then
        return false
    end

    if check.angry:call(em) then
        check.timeout:call(angry)
        angry:set_field("_IsSkipStateSignEnd", true)
    end

    return true
end

local function request_sign(h)
    local manager, ai = active(h)
    if not ready(h, manager) then
        return false
    end

    local master, entries, unique = controller(h, manager)

    if earlier(h, manager) then
        return true
    end

    assert(bridge.same(master:get_field("_UpdateBTable"), ai))
    assert(h.pending and not h.sign)
    assert(not manager:call(api.interrupt_exists, 7, true))
    assert(manager:call(api.interrupt_priority, 7) == h.bindings.dictionary.sign_priority)
    assert(h.em:get_field("RequestInterruptUniqueID") == 0 and unique:get_field("_CurrentUniqueID") == 0)
    local exists = assert(h.em:get_field("BTable"):get_field("_ExistBTableArray"))
    assert(arrays.length(exists) > 35 and not arrays.value(exists, 34) and not arrays.value(exists, 35))
    assert(arrays.value(exists, 25) and h.em:get_field("StateSignActionType") == -1)
    local route = h.bindings.dictionary.routes.BARRIER_SEALED_END
    lookup(h, route.kind, route.fixed)
    local instance = sign_instance(h, manager)
    local lease = { instance = instance, manager = manager, original = unique, entries = entries, master = master, ai = ai }
    assert(not leased[manager:get_address()] and not signs[instance:get_address()])

    if not h.original_interrupt then
        h.original_interrupt = unique:add_ref()
        h.refs[#h.refs + 1] = unique
    end

    assert(bridge.same(unique, h.original_interrupt))
    h.sign = lease
    signs[instance:get_address()] = h
    leased[manager:get_address()] = h
    entries:call("Set", 7, instance)
    assert(bridge.same(arrays.entry(entries, 7), instance))
    -- Beta 0x54da88f uses requestInterrupt after the end checks.
    manager:call(api.interrupt_request, 7)
    assert(manager:call(api.interrupt_exists, 7, true))
    cancel(h)
    return true
end

function M.interrupt(h)
    if h.closed or h.error or h.ending then
        return false
    end

    local ok, accepted = pcall(request_sign, h)
    if not ok then
        bridge.stop(h, accepted)
        return true
    end

    return accepted
end

local function start(h, entering)
    local manager, ai = active(h)
    local sign = h.sign
    assert(bridge.same(manager, sign.manager) and bridge.same(ai, sign.ai))
    assert(bridge.same(arrays.entry(sign.entries, 7), sign.instance))
    assert(h.em:get_field("StateSignActionType") == -1)

    if entering then
        sign.entered = true
        h.spec.reacted("BARRIER_SEALED_END", "enter")
    end

    local wait = sign.master:call(api.wait_for_end, 25, ValueType.new(bool_type))
    ai:call(api.change_table, 25, wait, false)
end

local function enter(entering)
    return function(args)
        local h = signs[sdk.to_int64(args[2])]
        if not h then
            return
        end

        local ok, reason = pcall(start, h, entering)
        if not ok then
            return bridge.stop(h, reason)
        end

        return skip
    end
end

local function exit(args)
    local h = signs[sdk.to_int64(args[2])]
    if h and h.sign.entered then
        h.sign.entered = false
        local ok, reason = pcall(h.spec.reacted, "BARRIER_SEALED_END", "exit")
        if not ok then
            return bridge.stop(h, reason)
        end
    end
end

local function pop_pre(args)
    local h = leased[sdk.to_int64(args[2])]
    if h then
        thread.get_hook_storage().actor = h
    end
end

local function pop_post(value)
    local h = thread.get_hook_storage().actor
    if h and h.sign and not h.sign.manager:call(api.interrupt_exists, 7, true) then
        local ok, reason = pcall(release, h)
        if not ok then
            bridge.stop(h, reason)
        end
    end

    return value
end

local function owned(side, name)
    local sign = side.h.sign
    return name == "btable_statesign" and sign and sign.entered
        and sign.manager:get_field("_CurrentAIInterruptID") == 7
        and bridge.same(sign.ai:get_field("_MainBTableManager"), side.manager)
end

function M.command(side, order, slot, name)
    if order == 58 and owned(side, name) then
        assert(slot >= 0 and slot < side.h.bindings.dictionary.sign_slot)
        return false
    end
end

function M.selector(side, request, data)
    if request.name == "btable_damage" then
        side.h.damage = nil
    end

    if not owned(side, request.name) then
        return
    end

    local h = side.h
    local config = h.bindings.dictionary
    local route = config.routes.BARRIER_SEALED_END
    assert(request.slot == config.sign_slot and request.branch == -1)
    local action, _, desc, dictionary = lookup(h, route.kind, route.fixed)
    local rows = dictionary:get_field("_StateSignParam"):get_field("_ParamList")
    local row = arrays.entry(rows, desc.row)
    assert(row:get_field("EnumValue") == route.fixed)
    local list = row:get_field("_ConditionalActionDataList")
    local index = desc.actions[action.index]
    assert(index >= 0 and index < list:get_field("_size"))
    local selected = assert(arrays.entry(list:get_field("_items"), index))
    local class = "app.btable.EmCommonCommand.cSelectActionArg"
    -- The selector caches its first ID at 0x59e9301.
    h.sign_args = h.sign_args or {}
    local arg = h.sign_args[action.index]
    if not arg then
        arg = bridge.create(h, class)
        if not arg:get_field("_EditAssetIndex") then
            arg:call(api.arg_init)
        end

        arg:call(api.arg_copy, bridge.argument(data, config.template, class))
        arg:get_field("_EditActionGuid"):set_field("_Value", selected:get_field("_ActionGuid"))
        arg:call(api.arg_setting, data.setting)
        h.sign_args[action.index] = arg
    end

    local actual = arg:call(api.arg_action)
    assert(actual:get_field("_Category") == action.category and actual:get_field("_Index") == action.index)
    assert(arg:call(api.arg_branch) == -1)
    return arg, 4
end

function M.cleanup(h)
    cancel(h)

    release(h)
    local damage = h.damage
    if damage and damage.kind == damage.hit:get_field("DamageActionType") and not damage.hit:get_field("IsDamageActionInfoClear") then
        local actual = damage.hit:get_field("DamageActionID")
        if actual:get_field("_Category") == 0 and actual:get_field("_Index") == damage.index then
            damage.hit:set_field("DamageActionID", damage.previous)
        end
    end

    h.damage, h.sign_instance, h.sign_args, h.original_interrupt = nil, nil, nil, nil
end

function M.install(runtime, bound, calls)
    if bridge then
        return bridge == runtime
    end

    assert(sdk.find_type_definition("app.cEnemyContext"):get_field("RequestInterruptUniqueID"))
    assert(sdk.find_type_definition("app.cEmAIInterruptUnique"):get_field("_CurrentUniqueID"))
    assert(sdk.find_type_definition("app.cEmAIInterruptStateSign"):get_field("_EnterEvent"))
    assert(sdk.find_type_definition("app.cMasterEnemyControllerEntity"):get_field("_UpdateBTable"))
    assert(sdk.find_type_definition("app.cEmAIStateManager"):get_field("MiniCompUpdator_CtrlUpdate"))
    assert(sdk.find_type_definition("app.cEmModuleBTable"):get_field("_IsReuqestUpdateBTable"))
    assert(sdk.find_type_definition("app.cEmModuleEvent"):get_field("RequestEventPlayArg"))
    assert(sdk.find_type_definition("app.cEmModuleEntrance"):get_field("<IsSuspend_Exit>k__BackingField"))
    assert(sdk.find_type_definition("app.cEmModuleConditions"):get_field("_Conditions"))
    assert(sdk.find_type_definition("app.cEmModuleArea"):get_field("_IsTransitionAreaMove"))
    assert(sdk.find_type_definition("app.cEnemyActivateValueBase"):get_field("_State"))
    assert(sdk.find_type_definition("app.cEnemyAngryCondition"):get_field("_IsImmediateActivate"))
    assert(sdk.find_type_definition("app.cEnemyTiredCondition"):get_field("_IsSkipStateSignStart"))
    assert(sdk.find_type_definition("app.cValueHolderF"):get_field("DefaultValue"))
    assert(sdk.find_type_definition("app.cEmAIUpdateBTable"):get_field("_MainBTableManager"))
    assert(sdk.find_type_definition("ace.cActionIDHolder"):get_field("_ActionID"))
    assert(sdk.find_type_definition("app.user_data.EmParamActionDictionary"):get_field("_StateSignParam"))
    assert(sdk.find_type_definition("app.user_data.EmParamActionDictionary.cActionData"):get_field("_ConditionalActionDataList"))
    assert(sdk.find_type_definition("app.user_data.EmParamActionDictionary.cConditionalActionData"):get_field("_ActionGuid"))
    bool_type = assert(sdk.find_type_definition("System.Nullable`1<System.Boolean>"))
    timing_type = assert(sdk.find_type_definition("System.Nullable`1<app.EnemyDef.AI_TRANSITION_TIMING>"))

    for key, pair in pairs(checks) do
        check[key] = assert(sdk.find_type_definition(pair[1]):get_method(pair[2]), pair[2])
    end

    bridge, methods, api = runtime, bound, calls
    assert(M.prepare())
    sdk.hook(methods.sign_enter, enter(true))
    sdk.hook(methods.sign_return, enter(false))
    sdk.hook(methods.sign_exit, exit)
    sdk.hook(methods.after_pop, pop_pre, pop_post)
    sdk.hook(methods.clear_interrupts, pop_pre, pop_post)
    return true
end

return M
