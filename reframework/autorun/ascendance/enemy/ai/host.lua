local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local M = {}
local actors, managers, requests, steps = {}, {}, {}, {}
local installed, shared = {}, {}
local private = {}

local check = {
    loaded = { "via.UserData", "op_Inequality(via.UserData, via.UserData)" },
    equal = { "System.Type", "op_Equality(System.Type, System.Type)" },
}

local operator = {
    init = { "ace.btable.cRuntimeBTable", ".ctor()" },
    append = { "System.Collections.Generic.List`1<ace.btable.cRuntimeBTable>", "Add(ace.btable.cRuntimeBTable)" },
    row = { "ace.btable.cOperatorWork", "set_CurrentRow(ace.btable.cRuntimeBTable.cRowElement)" },
    step = { "ace.btable.cOperatorWork", "set_CurrentOperator(ace.btable.cOperator)" },
    execute = { "ace.btable.cOperatorVersionIf", "onExecute(ace.btable.cOperatorWork, ace.btable.cVersionOperatorArgument, ace.btable.COMMAND_RESULT)" },
}

local loaded, equal, native
local api, waiting, sync_hooked, position
local skip = sdk.PreHookResult.SKIP_ORIGINAL

local function same(a, b)
    return a and b and a:get_address() == b:get_address()
end

local function typed(obj, class)
    assert(obj and obj:get_type_definition():is_a(class), class)
    return obj
end

local function create(h, class)
    local obj = assert(sdk.create_instance(class), class):add_ref()
    h.refs[#h.refs + 1] = obj
    return obj
end

local function stopped(h)
    return h.error or h.ending
end

local function withdraw(side)
    if side.published then
        local manager = side.manager
        if same(manager:get_field("_OperatorWork"), side.operator) then
            manager:set_field("_OperatorWork", nil)
        end

        side.published = nil
    end
end

local function stop(h, reason)
    for _, key in ipairs(h.keys) do
        local side = managers[key]
        if side and side.h == h then
            withdraw(side)
        end
    end

    if not stopped(h) then
        h.error = tostring(reason)
        core.fail("Enemy AI", h.error)
        core.guard("Enemy AI fault", h.spec.fail, h.error)
    end

    return skip
end

local function identity(h)
    assert(not stopped(h) and not h.closed, "Enemy AI inactive")
    local s = h.spec
    if s.allowed() ~= true then
        -- The quest can end before both BTable managers finish their last update.
        h.ending = h.bound and s.ending and s.ending() == true
        error("Quest inactive")
    end

    assert(same(s.accessor:call(api.holder), s.holder) and same(s.accessor:call(api.actor), s.character))
    assert(same(s.holder:call(api.em), h.em) and h.em:call(api.enemy) == s.id)
end

local function host(h)
    local net = h.em:get_field("NetInfo")
    if net then
        local owner = net:get_field("_HostMemberIndex")
        assert(owner == -1 or owner == net:get_field("_SelfMemberIndex"), "Enemy host changed")
    end
end

local function attached(side)
    local h, manager = side.h, side.manager
    identity(h)
    host(h)
    local s = h.spec
    assert(same(s.character:get_field("_Context"), s.holder))
    assert(same(side.ai:call(api.ai_context), s.holder))
    assert(same(side.ai:call(api.ai_params), s.accessor:call(api.params)))
    assert(same(manager:get_field("_Owner"), s.accessor:call(api.game_object)))
    assert(same(manager:get_field("_VariableStorage"), side.storage))
    assert(same(manager:call(api.rng), side.rng))
    assert(s.accessor:call(api.extend):get_field("<Base>k__BackingField"))
end

local function argument(source, slot, class)
    assert(slot >= 0 and slot < arrays.length(source.args))
    return typed(arrays.entry(source.args, slot), class)
end

local function guid_matches(guid, words)
    for i, word in ipairs(words) do
        if guid:read_dword((i - 1) * 4) & 0xffffffff ~= word then
            return false
        end
    end

    return true
end

-- setupTable(nil) clears native work at 0x54c5da5 if the actor never reached AI binding.
local function clear_unbound(args, data)
    if not data or not loaded:call(nil, data, nil) or not data:get_field("_UseExportArgData") then
        return
    end

    local guid = data:get_field("_ThisGuid")
    local candidates = private[guid:read_dword(0) & 0xffffffff]
    if not candidates then
        return
    end

    for _, words in ipairs(candidates) do
        if guid_matches(guid, words) then
            local export = data:get_field("_ExportBTableType")
            if not export or equal:call(nil, export, nil) then
                args[3] = sdk.to_ptr(0)
                return true
            end
        end
    end
end

local function source(h, table_data)
    local guid = table_data:get_field("_ThisGuid")

    for name, desc in pairs(h.bindings.sources) do
        if guid_matches(guid, desc.guid) then
            local args = assert(table_data:get_field("_CommandArgArray"))
            assert(arrays.length(args) == desc.count and table_data:get_field("_UseExportArgData"))
            local bank = assert(table_data:get_field("_OrderBank"))
            local settings = assert(bank:get_field("_CommandArgumentSettingList"))
            assert(arrays.length(settings) > 0)
            local setting = typed(arrays.entry(settings, 0), "app.btable.AppBTableUtil.cSelectActionArgSetting")
            local list = assert(setting:get_field("_AssetDataList"))
            assert(list:get_field("_size") == 1 and arrays.entry(list:get_field("_items"), 0))
            local asset = assert(setting:call(api.asset, 0))
            local params = assert(setting:call(api.asset_params, 0))
            assert(asset:get_field("_ActionID"):get_field("_ConvertDict"))
            assert(params:get_field("_IndexDictionary") and params:get_field("_IsUseBranchedParam") == (desc.branched ~= false))
            return { key = desc.key, name = name, args = args, setting = setting, imports = desc.imports }
        end
    end
end

local function run(side, order, slot, input, name)
    local h, bindings = side.h, side.h.bindings
    if h.reactions then
        local result = h.reactions.command(side, order, slot, name)
        if result ~= nil then
            return result
        end
    end

    if h.spec.command then
        local result = h.spec.command(side, order, slot, input, name)
        if result ~= nil then
            return result
        end
    end

    local cmd = assert(h.commands[order])
    local method = h.api["run" .. order]

    if slot < 0 then
        assert(order == -slot and bindings.bare[order])
        return cmd:call(method, side.command)
    end

    local ref = assert(bindings.slots[name][slot])
    assert(ref[1] == order)
    local arg = argument(side.sources[name], slot, bindings.specs[ref[2]].__type__)
    return cmd:call(method, side.command, arg)
end

local function carrier(h, id)
    local guid = assert(h.bindings.guids[id], "unknown enemy action")
    local action = assert(h.spec.resolve(id, guid), "unavailable enemy action")
    assert(action.category == 0 and action.index == id, "Enemy carrier mismatch")
    return action
end

local function selector(side, request)
    local h = side.h
    local data = assert(side.sources[request.name])

    if request.order == 6 then
        if h.reactions then
            local arg, order = h.reactions.selector(side, request, data)
            if arg then
                return arg, order
            end
        end

        return argument(data, request.slot, "app.btable.EmCommonCommand.cRequestSelectedActionArg")
    end

    local action = carrier(h, request.id)
    local cache = h.selectors[data.args:get_address()]
    if not cache then
        cache = {}
        h.selectors[data.args:get_address()] = cache
    end

    local arg = cache[request.slot]
    if not arg then
        local desire = request.order == 40
        local class = desire and "app.btable.EmCommonCommand.cSelectActionDesireRecoverArg"
            or "app.btable.EmCommonCommand.cSelectActionArg"
        local original = argument(data, request.slot, class)
        assert(original:get_field("_EditAssetIndex"):get_field("_Value") == 0)
        assert(original:get_field("_EditActionGuid") and original:get_field("_EditBranchedParamGuid"))
        arg = create(h, class)
        if not arg:get_field("_EditAssetIndex") then
            arg:call(desire and api.desire_init or api.arg_init)
        end

        assert(arg:get_field("_EditAssetIndex") and arg:get_field("_EditActionGuid") and arg:get_field("_EditBranchedParamGuid"))
        arg:call(api.arg_copy, original)

        if desire then
            arg:set_field("_EditType", assert(original:get_field("_EditType")))
        end

        arg:call(api.arg_setting, data.setting)
        cache[request.slot] = arg
    end

    local actual = assert(arg:call(api.arg_action))
    assert(actual:get_field("_Category") == action.category and actual:get_field("_Index") == action.index)

    if request.order ~= 5 then
        assert(arg:call(api.arg_branch) == request.branch, "Enemy branch mismatch")
    end

    return arg
end

local function requested(side, args)
    local ptr = sdk.to_ptr(sdk.to_int64(args[3]) & 0x7fffffffffffffff)
    local id = sdk.to_valuetype(ptr, "ace.ACTION_ID")
    local action = carrier(side.h, id:get_field("_Index"))
    assert(id:get_field("_Category") == action.category)
    return action.index
end

local function check_request(side, args)
    assert(not side.sent and side.last)
    local index = requested(side, args)
    local branch = side.last.branch

    if side.last.order == 5 then
        assert(index == side.sync)
        branch = -1
    end

    assert(sdk.to_int64(args[4]) & 0xffffffff == branch & 0xffffffff)
    side.sent = true
end

local function sync_pre(args)
    local side = requests[sdk.to_int64(args[2])]
    if side and side.last.order == 5 then
        thread.get_hook_storage().syncSide = side

        local ok, why = pcall(function()
            assert(not side.sync and sdk.to_int64(args[4]) & 0xff == 0)
            side.sync = requested(side, args)
        end)

        if not ok then
            return stop(side.h, why)
        end
    end
end

local function sync_post(value)
    local side = thread.get_hook_storage().syncSide
    if side then
        if stopped(side.h) then
            return sdk.to_ptr(0)
        end

        -- requestActionSync returns false before requestActionCore when no target is ready.
        side.declined = sdk.to_int64(value) & 0xff == 0
        if side.declined == side.sent then
            stop(side.h, "Enemy sync request mismatch")
            return sdk.to_ptr(0)
        end
    end

    return value
end

local function verify(args)
    local side = requests[sdk.to_int64(args[2])]
    if side then
        local ok, why = pcall(check_request, side, args)
        if not ok then
            return stop(side.h, why)
        end
    end
end

local function submit(side)
    local h = side.h
    attached(side)

    if h.em:get_field("BTable"):call(api.mask) then
        return
    end

    local arg, selected = selector(side, side.last)
    -- cRequestAction applies convertAction, host checks and flag clears at 0x4a2d340.
    local key, order = h.spec.character:get_address(), selected or side.last.order
    assert(not requests[key], "nested enemy command")
    requests[key], side.sent, side.sync, side.declined = side, false, nil, nil

    local ok, why = pcall(function()
        h.commands[order]:call(h.api["run" .. order], side.command, arg)
    end)

    requests[key] = nil
    assert(ok, why)
    assert((side.sent or side.declined) and not stopped(h), "unverified enemy request")
    assert(h.em:call(api.flag_check, waiting) == false, "Enemy request did not run")
    h.spec.root.request_processed(side.work)
end

local function input(side)
    local h = side.h
    local state = assert(h.spec.state(side))

    local result = {
        waiting = function(value) h.em:call(value and api.flag_on or api.flag_off, waiting) end,
        next_uint = function() return side.rng:call(api.draw) end,
        command = function(...) return run(side, ...) end,
    }

    for k, v in pairs(state) do
        assert(result[k] == nil, "reserved AI input " .. k)
        result[k] = v
    end

    return result
end

local function begin(side)
    local work = side.work
    local first = work.root[1]
    return not first or (#work.root == 1 and #work.stack == 0 and first[1] == 0 and first[2] == 0)
end

-- get_IsTableRoot reads this row at 0x4678b84.
local function locate(side)
    local row = side.work and not begin(side) and 1 or 0
    if side.row ~= row then
        side.operator:write_dword(position + 8, row)
        side.row = row
    end
end

local function update(side)
    attached(side)
    local root, work = side.h.spec.root, side.work
    if #work.root == 0 then
        root.start(work, side.name)
    end

    local id, branch, slot, name, order = root.step(work, input(side))
    if slot ~= nil then
        side.last = { id = id, branch = branch, slot = slot, name = name, order = order }
        submit(side)
    else
        side.last = nil
    end

    locate(side)
    return slot == nil
end

-- updateTable runs the current operator at 0x54c68ba and ends the table on RETURN (2), not on YIELD (1).
local function execute(args)
    local side = steps[sdk.to_int64(args[2])]
    if not side then
        return
    end

    local storage = thread.get_hook_storage()
    local ok, ended = pcall(update, side)
    if not ok then
        stop(side.h, ended)
        ended = side.manager:get_field("<IsTableEnd>k__BackingField")
    end

    storage.operatorResult = ended and 2 or 1
    return skip
end

local function executed(value)
    local result = thread.get_hook_storage().operatorResult
    return result and sdk.to_ptr(result) or value
end

local function resume(side)
    if side.last then
        submit(side)
        locate(side)
    end

    return skip
end

local function clear(side)
    withdraw(side)

    if side.work then
        if side.h.spec.clear then
            core.guard("Enemy AI command cleanup", side.h.spec.clear, side)
        end

        side.h.spec.root.abort(side.work)
        side.work = nil
    end

    side.name, side.last, side.sources = nil, nil, nil
end

-- The native validity check reads RuntimeBTableList.Count (0x54c5c40).
local function publish(side)
    local manager, h = side.manager, side.h

    if not side.operator then
        position = position or sdk.find_type_definition("ace.btable.cOperatorWork"):get_field("_CurrentPosition"):get_offset_from_base()
        assert(position == 0xa0, "operator position moved")
        local op = create(h, "ace.btable.cOperatorWork")
        local runtime = assert(sdk.create_instance("ace.btable.cRuntimeBTable", true)):add_ref()
        h.refs[#h.refs + 1] = runtime
        runtime:call(native.init)
        op:get_field("RuntimeBTableList"):call(native.append, runtime)
        local row = assert(sdk.create_instance("ace.btable.cRuntimeBTable.cRowElement", true)):add_ref()
        h.refs[#h.refs + 1] = row
        op:call(native.row, row)
        local step = create(h, "ace.btable.cOperatorVersionIf")
        op:call(native.step, step)
        op:write_dword(position, 0)
        op:write_dword(position + 4, 0)
        side.operator, side.step = op, step:get_address()
        steps[side.step] = side
    end

    locate(side)

    assert(not stopped(h) and not h.closed and not manager:get_field("_OperatorWork") and not manager:get_field("_IsExportTable"))
    side.published = true
    manager:set_field("_OperatorWork", side.operator)
    assert(same(manager:get_field("_OperatorWork"), side.operator) and manager:call(api.valid))
end

local function setup(side, args)
    local table_data = sdk.to_managed_object(args[3])
    clear(side)

    if not table_data then
        return
    end

    local h, manager = side.h, side.manager
    local data = source(h, table_data)
    if not data then
        clear_unbound(args, table_data)
        return
    end

    local s = h.spec

    if manager:call(api.valid) then
        manager:call(api.clear)
    end

    side.name = data.name
    side.storage = assert(manager:get_field("_VariableStorage"))
    side.rng = assert(manager:call(api.rng))
    attached(side)
    assert(data.key >= 0 and same(table_data, side.ai:call(api.ai_params):call(api.source, data.key)))
    assert(h.bindings.slots[data.name], "unavailable enemy table " .. data.name)
    side.sources = { [data.name] = data }
    local imports = assert(table_data:get_field("_ImportBTableList"))
    assert(arrays.length(imports) == #data.imports)

    for i = 0, arrays.length(imports) - 1 do
        local child = assert(source(h, assert(arrays.entry(imports, i))))
        assert(child.name == data.imports[i + 1])
        side.sources[child.name] = child
    end

    local vars = assert(side.storage:get_field("<OwnerAssetList>k__BackingField"))
    assert(arrays.length(vars) > 0)
    manager:call(api.ended, false)
    side.storage:call(api.change)

    if not side.command then
        side.command = create(h, "app.cEnemyBTableCommandWork")
        if not side.command:get_field("_IsIfBlockProcessRunning") then
            side.command:call(api.work)
        end
    end

    local cmd = side.command
    cmd:call(api.setup, side.storage, side.rng)
    cmd:call(api.accessor, s.accessor)
    cmd:call(api.object, manager:get_field("_Owner"))
    assert(same(cmd:call(api.context), s.holder) and same(cmd:call(api.character), s.character))
    assert(same(cmd:call(api.owner), manager:get_field("_Owner")) and same(cmd:call(api.work_random), side.rng))
    side.work = s.root.new(s.common, s.lottery)
    s.root.start(side.work, data.name)
    publish(side)
    return skip
end

local function attach(h, ai)
    local s = h.spec
    identity(h)
    assert(same(ai:call(api.ai_context), s.holder))
    assert(same(ai:call(api.ai_params), s.accessor:call(api.params)))

    for _, field in ipairs({ "_MainBTableManager", "_JumpBTableManager" }) do
        local manager = assert(ai:get_field(field))
        local key = manager:get_address()
        local existing = managers[key]
        if not existing then
            managers[key] = { h = h, ai = ai, manager = manager }
            h.keys[#h.keys + 1] = key
        else
            assert(existing.h == h and same(existing.ai, ai))
        end
    end
end

local function observe(args)
    if not next(actors) then
        return
    end

    local ai = sdk.to_managed_object(args[2])
    local holder = ai and ai:call(api.ai_context)
    local h = holder and actors[holder:get_address()]
    if h then
        local ok, reason = pcall(attach, h, ai)
        if not ok then
            return stop(h, reason)
        end
    end
end

local function hook(method, fn)
    local function pre(args)
        local side = managers[sdk.to_int64(args[2])]
        if fn == setup and (not side or stopped(side.h)) and clear_unbound(args, sdk.to_managed_object(args[3])) then
            return
        end

        if not side then
            return
        end

        if fn == clear then
            clear(side)
            return
        end

        if not side.name and fn ~= setup then
            return
        end

        if stopped(side.h) then
            return skip
        end

        local ok, result = pcall(fn, side, args)
        if not ok then
            return stop(side.h, result)
        end

        return result
    end

    sdk.hook(method, pre)
end

local function common_hooks(methods, shared_api)
    loaded = assert(sdk.find_type_definition(check.loaded[1]):get_method(check.loaded[2]))
    equal = assert(sdk.find_type_definition(check.equal[1]):get_method(check.equal[2]))
    native = core.api(operator)
    assert(native.init and native.append and native.row and native.step and native.execute)
    api = shared_api

    re.on_script_reset(function()
        for _, side in pairs(managers) do
            withdraw(side)
        end
    end)

    waiting = assert(core.enum("app.EnemyDef.FLAG_BIT", "WAITING_REQUEST_ACTION_RANDOM_OPERATOR"))
    sdk.hook(methods.ai_setup, observe)
    sdk.hook(methods.request, verify)
    sdk.hook(sdk.find_type_definition(operator.execute[1]):get_method(native.execute), execute, executed)
    hook(methods.load, setup)
    hook(methods.resume, resume)
    hook(methods.clear, clear)
    hook(methods.destroy, clear)
end

local function verify_actor(h)
    identity(h)
    host(h)
    assert(same(h.spec.character:get_field("_Context"), h.spec.holder))
end

local bridge = {
    actors = actors,
    argument = argument,
    carrier = carrier,
    create = create,
    guid_matches = guid_matches,
    same = same,
    stop = stop,
    typed = typed,
    verify = verify_actor,
}

function M.install(data, reactions)
    if installed[data] then
        assert(installed[data].reactions == reactions)
        return true
    end

    assert(not data.dictionary or reactions, "missing species reactions")
    assert(sdk.find_type_definition("app.cEnemyContext"):get_field("AIStateManager"))
    assert(sdk.find_type_definition("app.EnemyCharacter"):get_field("_Context"))
    assert(sdk.find_type_definition("app.cEnemyBTableManager"):get_field("_VariableStorage"))
    assert(sdk.find_type_definition("ace.btable.cManager"):get_field("_OperatorWork"))
    assert(sdk.find_type_definition("ace.btable.cManager"):get_field("_IsExportTable"))
    assert(sdk.find_type_definition("ace.btable.cOperatorWork"):get_field("RuntimeBTableList"))
    assert(sdk.find_type_definition("ace.btable.cOperatorWork"):get_field("_CurrentPosition"))
    assert(sdk.find_type_definition("app.cEnemyBTableCommandWork"):get_field("_IsIfBlockProcessRunning"))
    assert(sdk.find_type_definition("ace.btable.user_data.BTable"):get_field("_CommandArgArray"))
    assert(sdk.find_type_definition("ace.btable.user_data.BTable"):get_field("_ExportBTableType"))
    assert(sdk.find_type_definition("ace.btable.user_data.BTable"):get_field("_UseExportArgData"))
    assert(sdk.find_type_definition("ace.btable.user_data.BTable"):get_field("_ThisGuid"))
    assert(sdk.find_type_definition("app.btable.AppBTableUtil.cSelectActionArgSetting"):get_field("_AssetDataList"))
    assert(sdk.find_type_definition("app.btable.EmCommonCommand.cSelectActionDesireRecoverArg"):get_field("_EditType"))
    assert(sdk.find_type_definition("ace.cActionIDHolder"):get_field("_ActionID"))
    assert(sdk.find_type_definition("ace.user_data.ActionParam"):get_field("_IndexDictionary"))
    local methods = {}

    for key, pair in pairs(data.methods) do
        local td = sdk.find_type_definition(pair[1])
        methods[key] = assert(td and td:get_method(pair[2]), pair[2])

        if not key:match("^init%d+$") and not key:match("^run%d+$") then
            local name = table.concat(pair, ".")
            assert(not shared[key] or shared[key] == name, "conflicting enemy method " .. key)
            shared[key] = name
        end
    end

    local bound = core.api(data.methods)

    if data.commands[5] then
        assert(methods.request_sync and methods.run5 and methods.init5)

        if not sync_hooked then
            sdk.hook(methods.request_sync, sync_pre, sync_post)
            sync_hooked = true
        end
    end

    if not api then
        common_hooks(methods, bound)
    end

    if reactions then
        assert(reactions.install(bridge, methods, bound))
    end

    for _, desc in pairs(data.sources) do
        local key = desc.guid[1]
        private[key] = private[key] or {}
        table.insert(private[key], desc.guid)
    end

    installed[data] = { api = bound, reactions = reactions }
    return true
end

function M.mark(h, name, stock)
    local ok, result = pcall(function()
        verify_actor(h)
        return h.reactions.mark(h, name, stock)
    end)

    if not ok then
        return nil, result
    end

    return result
end

function M.cleanup(h)
    if not h or h.closed then
        return false
    end

    h.closed = true

    if h.reactions then
        core.guard("Enemy AI cleanup", h.reactions.cleanup, h)
    end

    if actors[h.key] == h then
        actors[h.key] = nil
    end

    for _, key in ipairs(h.keys) do
        local side = managers[key]
        if side and side.h == h then
            clear(side)
            managers[key] = nil

            if side.step then
                steps[side.step] = nil
            end
        end
    end

    for i = #h.refs, 1, -1 do
        h.refs[i]:release()
        h.refs[i] = nil
    end

    h.spec, h.commands, h.selectors, h.em = nil, nil, nil, nil
    return true
end

local function prepare(h)
    local s = h.spec
    local bindings = s.bindings
    local group = assert(installed[bindings], "enemy bindings missing")
    h.bindings, h.api, h.reactions = bindings, group.api, group.reactions
    assert(s.accessor and s.holder and s.character and s.root and s.lottery and s.common)
    assert(s.allowed and s.resolve and s.state and s.fail)
    h.key = s.holder:get_address()
    assert(not actors[h.key])
    h.em = assert(s.holder:call(api.em))
    identity(h)

    for order, class in pairs(bindings.commands) do
        local cmd = create(h, class)
        if not cmd:get_field("<Tag>k__BackingField") then
            cmd:call(h.api["init" .. order])
        end

        h.commands[order] = cmd
    end

    actors[h.key] = h
    local state = h.em:get_field("AIStateManager")
    local ai = state and state:get_field("_AIUpdate")
    if ai and ai:get_type_definition():is_a("app.cEmAIUpdateBTable") and same(ai:call(api.ai_context), s.holder) then
        attach(h, ai)
    end
end

function M.bind(s)
    local h = { spec = s, keys = {}, refs = {}, commands = {}, selectors = {} }
    local ok, why = pcall(prepare, h)
    if not ok then
        M.cleanup(h)
        return nil, why
    end

    h.bound = true
    return h
end

return M
