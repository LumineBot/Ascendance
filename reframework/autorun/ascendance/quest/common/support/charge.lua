local core = require("ascendance.core")
local slinger = require("ascendance.quest.common.support.slinger")
local charge = {}

local bindings = {
    entity = { "app.cNpcEntityExtendHunter", "entityUpdateEnd()" },
    hunter = { "app.cNpcEntityExtendHunterBase", "get_HunterCharacter()" },
    extend = { "app.HunterCharacter", "get_HunterExtend()" },
    access = { "app.HunterCharacter.cHunterExtendNpc", "get_Access()" },
    weapon = { "app.HunterCharacter", "get_WeaponType()" },
    check = { "app.HunterCharacter", "checkWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    enable = { "app.HunterCharacter", "onWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    chara = { "app.cHunterActionBase", "get_Chara()" },
    lash = { "app.Wp04Action.cCharge3Lash", "doUpdate()" },
    bounce = { "app.Wp04Action.cBounceAttackBase", "doUpdate()" },
    event = { "app.HunterCharacter.cMotionSupporter", "weaponMotionSequenceEvent(app.motion_track.WpCancelBase, ace.MOTION_SEQUENCE_UPDATER_ARGS)" },
    motion = { "app.CharacterBase", "get_MotionComponent()" },
    layer = { "via.motion.Motion", "getLayer(System.UInt32)" },
    bank = { "via.motion.TreeLayer", "get_MotionBankID()" },
    id = { "via.motion.TreeLayer", "get_MotionID()" },
    frame = { "via.motion.TreeLayer", "get_Frame()" },
    scan = { "app.cPlayerBTableManager", "toPrepareActionMode(app.cPlayerBTableManager.cPrepareScanSetting)" },
    mode = { "app.cPlayerBTableCommandWork", "get_ExecuteMode()" },
    target = { "app.cPlayerBTableCommandWork", "get_Character()" },
    base = { "app.cPlayerBTableCommandWork", "get_ActionLayer()" },
    setting = { "app.cPlayerBTableCommandWork", "get_PrevPrepareScanSetting()" },
    source = { "app.cPlayerBTableManager.cPrepareScanSetting", "get_ScanActionID()" },
    command = { "app.cPlayerBTableCommandWork", "registerUsePlayerCommand_ForScan(app.PlayerCommand.TYPE, app.HunterDef.BTABLE_COMMAND_OPTION)" },
    action = { "app.cPlayerBTableCommandWork", "registerUseActionID_ForScan(app.AppActionDef.LAYER, ace.ACTION_ID)" },
    test = { "app.PlayerUtil", "checkCommandResult(app.cPlayerBTableCommandWork, app.HunterDef.BTABLE_COMMAND_OPTION, app.PlayerCommand.TYPE)" },
    fall = { "app.btable.PlCommand.cNoGroundHighToRequestAction", "executeCheck(app.cPlayerBTableCommandWork, app.btable.PlCommand.cRequestActionArg)" },
    judge = { "app.btable.PlCommand.cWp04ChargeInputJudge", "judge(app.cPlayerBTableCommandWork, app.btable.PlCommand.cOptionArg)" },
    hit = { "app.HunterCharacter", "checkHunterBTableCommandFlag(app.HunterDef.BTABLE_COMMAND_FLAG)" },
    success = { "app.btable.PlCommand.cRequestAction", "success(app.cPlayerBTableCommandWork, app.btable.PlCommand.cRequestActionArg)" },
}

local api = core.api(bindings)
local hammer = core.enum("app.NpcDef.ID", "NPC102_00_007")
local wp04 = core.enum("app.WeaponDef.TYPE", "HAMMER")
local can = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP04_CAN_SUPER_CHARGE")
local layerBase = core.enum("app.AppActionDef.LAYER", "BASE")
local prepare = core.enum("app.HunterDef.BTABLE_EXECUTE_MODE", "PREPARE_ACTION")
local normal = core.enum("app.HunterDef.BTABLE_EXECUTE_MODE", "NORMAL")
local none = core.enum("app.HunterDef.BTABLE_COMMAND_OPTION", "NONE")
local watch = core.enum("app.HunterDef.BTABLE_COMMAND_OPTION", "WATCH_CANCEL")
local ignore = core.enum("app.HunterDef.BTABLE_COMMAND_OPTION", "NOT_WATCH_CANCEL")
local sp = core.enum("app.PlayerCommand.TYPE", "KEEP_ATTACK_SP")
local spB = core.enum("app.PlayerCommand.TYPE", "KEEP_ATTACK_SP_B")
local hold0 = core.enum("app.PlayerCommand.TYPE", "KEEP_ATTACK_00")
local hold1 = core.enum("app.PlayerCommand.TYPE", "KEEP_ATTACK_01")
local triple = core.enum("app.PlayerCommand.TYPE", "ATTACK_SP_00_01")
local attack1 = core.enum("app.PlayerCommand.TYPE", "ATTACK_01")
local first = core.enum("app.btable.PlCommand.cWp04ChargeInputJudge.INPUT_TYPE", "CHARGE")
local bounced = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "WP04_BOUNCE_HITTED")

local windows = {
    [31] = { "app.Wp04Action.cCharge3Lash", 231, 67, 110, 276 },
    [40] = { "app.Wp04Action.cBounceAttack4", 210, 40, 100, 180 },
    [41] = { "app.Wp04Action.cBounceFinish", 209, 110, 150, 300 },
}

local active, scopes, hooks, methods = {}, {}, {}, {}

local function owner(hunter)
    local ext = hunter and hunter:call(api.extend)
    if ext and ext:get_type_definition():is_a("app.HunterCharacter.cHunterExtendNpc") and hunter:call(api.weapon) == wp04 then
        local actor = slinger.actor(ext:call(api.access))
        if actor and actor.id == hammer and active[actor.row] then
            return actor
        end
    end
end

local function current(hunter)
    local category, index = core.live_action(hunter)
    if category == 2 and windows[index] then
        return index
    end
end

-- Beta 106f7b6 and a02b2d renew the flag on each action update.
local function update(args)
    local action = sdk.to_managed_object(args[2])
    local hunter = action:call(api.chara)
    local index = owner(hunter) and current(hunter)
    if index and action:get_type_definition():is_a(windows[index][1]) then
        hunter:call(api.enable, can)
    end
end

local function enter(frame, actor)
    frame.actor = actor
    actor.row.depth = actor.row.depth + 1
end

local function leave(frame)
    if frame.actor then
        local row = frame.actor.row
        row.depth = row.depth - 1
    end
end

local function add(frame, key)
    if not frame.track:get_field(key) then
        frame[#frame + 1] = key
        frame.track:set_field(key, true)
    end
end

-- shiftCancelFlags consumes both booleans at 50cf0fc.
local function motion(args, frame)
    local track = sdk.to_managed_object(args[3])
    if not track or not track:get_type_definition():is_a("app.motion_track.Wp04Cancel") then
        return
    end

    local support = sdk.to_managed_object(args[2])
    local hunter = support:get_field("_Chara")
    local actor = owner(hunter)
    local index = actor and current(hunter)
    local w = windows[index]
    if not w then
        return
    end

    local component = hunter:call(api.motion)
    local layer = component and component:call(api.layer, 0)
    if not layer or layer:call(api.bank) ~= 20 or layer:call(api.id) ~= w[2] then
        return
    end

    local t = layer:call(api.frame)
    if t >= w[3] and t <= w[5] then
        enter(frame, actor)
        frame.track = track
        add(frame, "_Pre_SUPER_CHARGE_START_TO_LOOP")

        if index == 40 then
            add(frame, "_Pre_BOUNCE_ATTACK")
        end

        if t >= w[4] then
            add(frame, "_SUPER_CHARGE_START_TO_LOOP")

            if index == 40 then
                add(frame, "_BOUNCE_ATTACK")
            end
        end
    end
end

local function finishMotion(frame)
    for _, key in ipairs(frame) do
        frame.track:set_field(key, false)
    end
end

local function scan(args, frame)
    local manager = sdk.to_managed_object(args[2])
    local work = manager:get_field("_PlayerCommandWork")
    if work and work:call(api.base) == layerBase then
        local actor = owner(work:call(api.target))
        if actor then
            enter(frame, actor)
            frame.work = work
        end
    end
end

-- 8a9a695 clears the scan before the native rows run.
local function prepareWork(frame)
    local work = frame.work
    local hunter = work:call(api.target)
    if work:call(api.mode) ~= prepare or work:call(api.base) ~= layerBase or owner(hunter) ~= frame.actor then
        return
    end

    local setting = work:call(api.setting)
    local category, index

    if setting then
        category, index = core.optional_action(setting:call(api.source))
    end

    if category == nil then
        category, index = core.live_action(hunter)
    end

    if category ~= 2 or not windows[index] then
        return
    end

    if index ~= 40 then
        work:call(api.command, sp, watch)
    end

    work:call(api.command, hold0, watch)
    work:call(api.command, hold1, watch)
    work:call(api.action, layerBase, core.action_id(2, 76))
    work:call(api.command, triple, watch)
    work:call(api.action, layerBase, core.action_id(2, 76))

    if index == 40 then
        work:call(api.command, attack1, watch)
        work:call(api.action, layerBase, core.action_id(2, 41))
    end
end

local function entity(args, frame)
    local npc = sdk.to_managed_object(args[2])
    local access = npc:get_field("_Access")
    local actor = slinger.actor(access)
    frame.ctx = sdk.to_int64(args[1])
    frame.previous = scopes[frame.ctx]
    scopes[frame.ctx] = nil

    if actor and actor.id == hammer and active[actor.row] then
        local hunter = npc:call(api.hunter)
        local index = owner(hunter) == actor and current(hunter)
        if index then
            enter(frame, actor)
            frame.hunter, frame.index = hunter, index
            scopes[frame.ctx] = frame
        end
    end
end

local function workFor(scope, args)
    local work = sdk.to_managed_object(args[3])
    if work and work:call(api.mode) == normal and work:call(api.base) == layerBase
        and core.same(work:call(api.target), scope.hunter) and current(scope.hunter) == scope.index
        and owner(scope.hunter) == scope.actor then
        return work
    end
end

local function has(work, command, mode)
    return methods.test:call(nil, work, mode or none, command) == true
end

local function charged(scope, work)
    if scope.index == 40 then
        if not has(work, sp, ignore) or not scope.hunter:call(api.check, can) or has(work, spB, ignore) then
            return false
        end
    elseif not scope.hunter:call(api.check, can) then
        return false
    end

    return ((scope.index == 40 or has(work, sp)) and has(work, hold0) and has(work, hold1)) or has(work, triple)
end

local function redirect(args, frame, key)
    local scope = scopes[sdk.to_int64(args[1])]
    if not scope or scope.pending or scope.done or (key == "fall") == (scope.index == 40) then
        return
    end

    local work = workFor(scope, args)
    if not work then
        return
    end

    if not charged(scope, work) then
        if key == "judge" then
            frame.scope, frame.work = scope, work
        end

        return
    end

    scope.pending, scope.work, scope.request = key, work, 76

    if key == "fall" then
        scope.command = sdk.to_managed_object(args[2])
    end

    frame.answer = key == "judge" and first or 1
    return sdk.PreHookResult.SKIP_ORIGINAL
end

-- Table 9393f80 for action 40 reads this judge, WP04_BOUNCE_HITTED for cBounce4, then the aim swing row this request precedes.
local function finisher(frame, value)
    local scope = frame.scope
    if sdk.to_int64(value) & 0xffffffff == 0 and has(frame.work, attack1) and not scope.hunter:call(api.hit, bounced) then
        scope.pending, scope.work, scope.request = "judge", frame.work, 41
        frame.answer = first
    end
end

-- 7cc3039 calls success on a positive result. Keep the same STOP branch.
local function request(args)
    if not next(scopes) then
        return
    end

    local scope = scopes[sdk.to_int64(args[1])]
    if not scope or not scope.pending or not core.same(sdk.to_managed_object(args[3]), scope.work) then
        return
    end

    local command = sdk.to_managed_object(args[2])

    if scope.pending == "judge" then
        if not command:get_type_definition():is_a("app.btable.PlCommand.cWp04ChargeInputJudgeCase") then
            return
        end
    elseif not core.same(command, scope.command) then
        return
    end

    scope.pending, scope.done = nil, true

    if workFor(scope, args) then
        core.guard("Support Hunter Hammer request", core.request_action, scope.hunter, 2, scope.request)
    end

    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function hook(key, before, after)
    if hooks[key] then
        return
    end

    local enabled = before == redirect and scopes or active

    sdk.hook(methods[key], function(args)
        if next(enabled) then
            return core.guard("Support Hunter Hammer " .. key, before, args, thread.get_hook_storage(), key)
        end
    end, function(value)

        local frame = thread.get_hook_storage()
        if frame.ctx then
            scopes[frame.ctx] = frame.previous
        end

        if frame.actor then
            if after then
                core.guard("Support Hunter Hammer " .. key, after, frame)
            end

            leave(frame)
        elseif frame.scope then
            core.guard("Support Hunter Hammer " .. key, after, frame, value)
        end

        if frame.answer then
            return sdk.to_ptr(frame.answer)
        end

        return value
    end)

    hooks[key] = true
end

function charge.install()
    if hooks.success then
        return true
    end

    assert(hammer and wp04 and can and layerBase and prepare and normal and none and watch and ignore)
    assert(sp and spB and hold0 and hold1 and triple and attack1 and first and bounced and thread.get_hook_storage)

    for key, binding in pairs(bindings) do
        methods[key] = assert(sdk.find_type_definition(binding[1]):get_method(assert(api[key], key)), key)
    end

    hook("lash", update)
    hook("bounce", update)
    hook("event", motion, finishMotion)
    hook("scan", scan, prepareWork)
    hook("entity", entity)
    hook("fall", redirect)
    hook("judge", redirect, finisher)
    core.shared_pre("app.btable.PlCommand.cRequestAction", api.success, request)
    hooks.success = true
    return true
end

function charge.prepare(row)
    assert(hooks.success and row and row.depth == 0 and not active[row])
    active[row] = true
    return true
end

function charge.cleanup(row)
    if active[row] and row.depth > 0 then
        return false
    end

    active[row] = nil
    return true
end

return charge
