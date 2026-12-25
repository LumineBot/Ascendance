local core = require("ascendance.core")
local refs = require("ascendance.eyrie.refs")
local commands = {}

local API = core.api {
    success = { "app.btable.PlCommand.cPushPopJudgeCase", "success(app.cPlayerBTableCommandWork, app.btable.PlCommand.cPopPushJudgeArg)" },
    target = { "app.btable.AppBTableUtil.cSelectActionArgBase", "getActionID()" },
    mode = { "app.cPlayerBTableCommandWork", "get_ExecuteMode()" },
    scan = { "app.cPlayerBTableCommandWork", "get_PrevPrepareScanSetting()" },
    scan_id = { "app.cPlayerBTableManager.cPrepareScanSetting", "get_ScanActionID()" },
    lift = { "app.Common_Export", "table_62e0b13c_24fd_0a6a_0555_e26f8c5715ff(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    move = { "app.Common_Export", "table_957a66e2_5df1_89e7_eaba_b3f626724df0(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    aim = { "app.Common_Export", "table_4273a896_9f5a_9ed4_90cc_b18025306faa(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    stop = { "app.Common_Export", "table_6d9303ad_4c00_431f_f1ab_846c264b7b20(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
}

local PICK = core.enum("app.ActBtnCategory.TYPE", "BARREL_PICK")
local BASE = core.enum("app.AppActionDef.LAYER", "BASE")
local COMMON = core.enum("app.cHunterOperation.BTABLE_CATEGORY", "COMMON_BASE")
local PREPARE = core.enum("app.HunterDef.BTABLE_EXECUTE_MODE", "PREPARE_ACTION")
local ACTION_ID = sdk.find_type_definition("ace.ACTION_ID")
local state

function commands.reset()
    if state then
        refs.release(state)
        state = nil
    end
end

local function check(arg, index)
    local id = arg:call(API.target)
    assert(sdk.get_native_field(id, ACTION_ID, "_Category") == 0 and sdk.get_native_field(id, ACTION_ID, "_Index") == index)
    return arg
end

local function keep(original, once)
    local row = refs.hold(state, sdk.create_instance("app.btable.PlCommand.cBombLPopInputTypeJudgeArg"))

    for _, key in ipairs({ "<ArgumentSetting>k__BackingField", "_EditAssetIndex", "_EditActionGuid", "_EditBranchedParamGuid" }) do
        row:set_field(key, assert(once:get_field(key)))
    end

    row:set_field("_EditArg_1", assert(original:get_field("_EditArg_1")))
    return check(row, 201)
end

-- Common dispatch (0x234ae0) shares Lift with Pick. Only these four methods use this private argument list.
local function prepare(hunter, handle, request)
    local player = core.player
    assert(player and core.same(hunter, player.hunter))
    check(request, 194)
    assert(player.entity:get_type_definition():is_a("app.cPlayerInputControllerEntity"))
    local operation = player.entity:get_field("_Operation")
    assert(operation:get_type_definition():is_a("app.cHunterOperation"))
    local manager = refs.entry(operation:get_field("_BTableManagers"), COMMON)
    assert(manager:get_type_definition():is_a("app.cPlayerBTableManager"))
    local source = manager:get_field("_ExportRuntimeBTable")
    assert(source:get_type_definition():is_a("app.Common_Export"))
    local work = manager:get_field("_PlayerCommandWork")
    assert(core.same(hunter, work:get_field("_Character")))
    local args = source:get_field("_CommandArgumentsList")
    state = { refs = {}, owner = hunter:get_address(), work = work:get_address(), source = source:get_address() }
    local proxy = refs.hold(state, sdk.create_instance("app.Common_Export"))
    local rows = refs.hold(state, refs.array("ace.btable.cCommandArgument", refs.length(args)))
    proxy:set_field("_CommandList", assert(source:get_field("_CommandList")))
    proxy:set_field("_ImportTable_0", assert(source:get_field("_ImportTable_0")))
    proxy:set_field("_CommandArgumentsList", rows)

    -- GM043 1893..1949 sends KEEP and ONCE to Throw and both forced releases to LiftEnd.
    for i = 987, 1044 do
        rows:call("Set", i, refs.entry(args, i))
    end

    for _, i in ipairs({ 989, 1005, 1018, 1032 }) do
        rows:call("Set", i, keep(check(refs.entry(args, i), 196), check(refs.entry(args, i + 1), 201)))
        rows:call("Set", i + 3, check(refs.entry(args, i + 5), 197))
    end

    rows:call("Set", 1000, check(refs.entry(args, 999), 199))
    rows:call("Set", 1001, refs.entry(rows, 994))
    state.proxy = proxy
    state.pending = handle
    return true
end

local function select_pick(args, pending)
    local work = sdk.to_managed_object(args[3])
    if work:get_field("<ActionJudgeResult0>k__BackingField") ~= PICK or work:get_field("<ActionLayer>k__BackingField") ~= BASE then
        return
    end

    local hunter = work:get_field("_Character")
    if state and state.pending and hunter:get_address() == state.owner then
        commands.reset()
    end

    local handle, matched = pending(hunter)
    if not matched then
        return
    end

    if state or not handle then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end

    if not core.guard("Gandron commands", prepare, hunter, handle, sdk.to_managed_object(args[4])) then
        commands.reset()
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

function commands.pending()
    return state and state.pending
end

function commands.pick(hunter)
    if state and state.owner == hunter:get_address() then
        local handle = state.pending
        state.pending = nil
        return handle
    end
end

local function route(args, active)
    if not state or not state.proxy or state.source ~= sdk.to_int64(args[2]) or state.work ~= sdk.to_int64(args[3]) then
        return
    end

    local work = sdk.to_managed_object(args[3])
    local hunter = work:get_field("_Character")
    if hunter:get_address() ~= state.owner then
        return
    end

    -- TakeOut 193 shares the Lift dispatch even during a prepare scan.
    local scan = work:call(API.mode) == PREPARE and work:call(API.scan)
    local category, id = core.optional_action(scan and scan:call(API.scan_id))
    if not category then
        category, id = core.live_action(hunter)
    end

    if category == 0 and id ~= 193 and (state.pending and id == 194 or active(hunter)) then
        args[2] = sdk.to_ptr(state.proxy:get_address())
    end
end

function commands.install(pending, active, has_target)
    sdk.hook(sdk.find_type_definition("app.btable.PlCommand.cPushPopJudgeCase"):get_method(API.success), function(args)
        if state or has_target() then
            return core.guard("Gandron access", select_pick, args, pending)
        end
    end)

    local common = sdk.find_type_definition("app.Common_Export")

    for _, method in ipairs({ API.lift, API.move, API.aim, API.stop }) do
        sdk.hook(common:get_method(method), function(args)
            if state then
                core.guard("Gandron command", route, args, active)
            end
        end)
    end
end

return commands
