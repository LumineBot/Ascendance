local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local herd = require("ascendance.quest.araketa.enemy.herd")
local damage = require("ascendance.quest.araketa.enemy.damage")
local ai = require("ascendance.quest.araketa.enemy.ai")
local voice = require("ascendance.quest.araketa.enemy.voice")
local ducking = require("ascendance.quest.araketa.enemy.ducking")
local areas = require("ascendance.quest.araketa.enemy.areas")
local transitions = require("ascendance.quest.araketa.enemy.transition")
local navigation = require("ascendance.quest.araketa.enemy.squad_nav")
local model = require("ascendance.quest.araketa.enemy.model")
local alignment = require("ascendance.enemy.warp")
local flags = require("ascendance.quest.araketa.enemy.continue")
local unique = require("ascendance.quest.araketa.data.unique")
local rush = require("ascendance.quest.araketa.enemy.rush")
local behavior = {}

local bindings = {
    actor = { "app.cEnemyExtendBase", "get_Character()" },
    holder = { "app.cEnemyExtendBase", "get_Context()" },
    fall = { "app.cEnemyExtendBase", "get_FallDamageEndActionIDs()" },
    grapple = { "app.cEnemyExtendBase", "setupGrappleOtherDynamicMotionInfo(app.cEmModuleGrapple)" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    index = { "app.cEnemyContext", "get_UniqueIndex()" },
    manage = { "app.EnemyManager", "findEnemy_UniqueIndex(System.Int32)" },
    context = { "app.cEnemyManageInfo", "get_Context()" },
    character = { "app.cEnemyManageInfo", "get_Character()" },
    bind = { "app.cEnemyManageInfo", "bindObject(via.GameObject)" },
    stand = { "app.EnemyCharacter", "get_StandState()" },
    controller = { "app.CharacterBase", "get_BaseActionController()" },
    previous = { "ace.cActionController", "get_PrevActionID()" },
    filter = { "app.CharacterBase", "addMotionSequenceFilter(app.MOTION_SEQUENCE_FILTER_ID, System.Boolean, System.Int32)" },
    delta = { "via.Component", "get_DeltaTime()" },
    koyasi = { "app.cEmModuleConditions", "get_Koyasi()" },
    activate = { "app.cEnemyActivateValueBase", "activate()" },
    flag = { "app.cEnemyContext", "checkContinueFlag(app.EnemyDef.CONTINUE_FLAG)" },
    interrupt = { "app.cEmAIStateManager", "isExistInterrupt(app.EnemyDef.AI_INTERRUPT_ID, System.Boolean)" },
    current = { "app.cEmAIStateManager", "get_CurrentAIStateID()" },
    next = { "app.cEmAIStateManager", "get_NextAIStateID()" },
    area = { "app.cEmModuleArea", "get_CurrentAreaNo()" },
    scheduled = { "app.cEmModuleArea", "get_ScheduledAreaNo()" },
}

local api = core.api(bindings)
local boss = core.enum("app.EnemyDef.ROLE_ID", "BOSS")
local normal = core.enum("app.EnemyDef.ROLE_ID", "NORMAL")
local fly = core.enum("app.CharacterDef.STAND_STATE", "FLY")
local live = core.enum("app.EnemyDef.PREY_CONDITION", "LIVE")
local combat = core.enum("app.EnemyDef.AI_STATE_ID", "COMBAT")
local versus = core.enum("app.EnemyDef.AI_STATE_ID", "COMBAT_EM")
local chase = core.enum("app.EnemyDef.AI_STATE_ID", "AREA_MOVE_COMBAT")
local child = core.enum("app.EnemyDef.AI_STATE_ID", "AREA_MOVE_CHILD")
local enabled = core.enum("app.EnemyDef.CONTINUE_FLAG", "ENABLE_WARP_AT_COG")
local attacked = core.enum("app.EnemyDef.AI_INTERRUPT_ID", "DAMAGE")
local effects = {}
local pending = {}
local installed, bossFilter, partIndex

local function context(row)
    local holder = row.holder
    if not holder or row.disposed or not core.same(row.info:call(api.context), holder) then
        return
    end

    local em = holder:call(api.em)
    local basic = em and em:get_field("Basic")
    if basic and basic:get_field("EmID") == row.herd.id and basic:get_field("RoleID") == row.role then
        return em
    end
end

local function setup(row, extension)
    local holder = extension:call(api.holder)
    assert(core.same(row.holder, holder) and not row.disposed, "Araketa context changed")
    local em = holder:call(api.em)
    local info = row.herd.manager:call(api.manage, em:call(api.index))
    assert(info and core.same(info:call(api.context), holder), "Araketa manager entry missing")
    assert(not row.info or core.same(row.info, info), "Araketa manager entry changed")
    row.info = info
    row.detached = nil
    row.character = assert(extension:call(api.actor))
    assert(context(row), "Araketa role changed")
    assert(row.services.pool.bind(row, row.character))
end

local function owns(row, actor)
    return row.active ~= nil and core.same(actor, row.character)
        and context(row) ~= nil and core.same(actor, row.info:call(api.character))
end

-- 0x94eed00 leaves the sixth fall slot at its constructor value.
local fall = { [0] = 230, 226, 227, 228, 224, [6] = 216, [7] = 224 }

local function awake(row, extension)
    local em = assert(context(row))
    local ids = assert(extension:call(api.fall))
    assert(arrays.length(ids) == 8, "Unexpected fall slots")

    for i, index in pairs(fall) do
        ids[i] = core.action_id(0, index)
        local value = arrays.entry(ids, i)
        assert(value:get_field("_Category") == 0 and value:get_field("_Index") == index, "Araketa fall action")
    end

    em:get_field("Predator"):set_field("PreyCondition", live)

    if em:get_field("Basic"):get_field("OptionTag") & 1 ~= 0 then
        row.member.Story = { IsStoryCatchActionEnd = false }
    end

    -- setupEntity binds the character at 0x5949aeb, between awake and AI setup.
    local key = row.info:get_address()
    assert(not pending[key], "Duplicate Araketa character binding")
    pending[key] = { key = key, row = row, extension = extension }
end

local function binding(args)
    if next(pending) then
        local entry = pending[sdk.to_int64(args[2])]
        if entry then
            thread.get_hook_storage().araketa = entry
        end
    end
end

local function attach(row, extension)
    assert(not row.detached and row.owns(row.character) and core.same(row.active.actor, extension),
        "Araketa character changed during binding")
    assert(ai.bind(row, extension))
    assert(navigation.bind(row))
end

local function bound(value)
    if next(pending) then
        local entry = thread.get_hook_storage().araketa
        if entry and pending[entry.key] == entry then
            pending[entry.key] = nil
            local row = entry.row
            local ok, reason = pcall(attach, row, entry.extension)
            if not ok then
                row.failure = tostring(reason)
                row.services.ai.fail(row, row.failure)
            end
        end
    end

    return value
end

local function gather(row)
    local em = context(row)
    if em and row.role == normal and not em:get_field("IsMainTarget") and herd.hasBoss(row.herd, row.info) then
        row.member.Mob.ForceGatherTime = 0
        row.member.Mob.ForceGatherLimit = unique._SpeciesInfo._ForceGatherTimeSec_Koyasi
    end
end

local function activate(args)
    local ptr = sdk.to_int64(args[2])
    if effects[ptr] then
        thread.get_hook_storage().koyasi = ptr
    end
end

local function activated(value)
    local row = effects[thread.get_hook_storage().koyasi]
    if row then
        core.guard("Araketa Koyasi", gather, row)
    end

    return value
end

local function start(row)
    if row.failure then
        return
    end

    assert(not pending[row.info:get_address()], "Araketa character was not bound")
    assert(row.services.pool.ready(row))
    assert(row.services.escape.bind(row))
    local em = assert(context(row))
    assert(herd.routeOffset(row.herd, row.info), "Araketa route offset unavailable")

    if row.role == normal then
        local effect = assert(em:get_field("Conditions"):call(api.koyasi))
        local ptr = effect:get_address()
        assert(not effects[ptr] or effects[ptr] == row, "Araketa Koyasi owner changed")
        effects[ptr], row.koyasi = row, ptr
    end

    assert(model.start(row.character, row.owns), "Araketa role visibility unavailable")
    assert(voice.bind(row))
    assert(ducking.bind(row))
    assert(areas.bind(row))
    assert(row.services.npc.bind(row))
    row.support = true
end

local function motion(row, args)
    if not row.failure and not row.detached then
        assert(row.services.tracks.bind(row, sdk.to_managed_object(args[3])))
    end
end

local function destroy(row)
    if row.detached then
        return
    end

    local key = row.info and row.info:get_address()
    if pending[key] and pending[key].row == row then
        pending[key] = nil
    end

    if row.support then
        assert(row.services.npc.unbind(row))
        row.support = nil
    end

    if row.aligned then
        assert(alignment.unbind(row.character, row.holder))
        row.aligned = nil
    end

    if row.koyasi then
        effects[row.koyasi], row.koyasi = nil, nil
    end

    navigation.unbind(row)
    assert(ai.unbind(row))
    transitions.unbind(row)
    areas.unbind(row)
    ducking.retire(row)
    voice.unbind(row)
    row.services.tracks.unbind(row)
    row.services.escape.unbind(row)
    row.detached = true
end

local function begin(row)
    if row.failure or row.detached then
        return
    end

    flags.advance(row)

    if row.role == boss then
        row.character:call(api.filter, bossFilter, false, 0)
    end

    assert(row.services.escape.update(row), "Araketa escape sensor unavailable")
    assert(damage.update(row), "Araketa multipart state unavailable")
    local ok, reason = herd.updateBegin(row.herd, row.info, row.character:call(api.delta))
    assert(ok, reason or "Araketa squad unavailable")
    ducking.update(row)
end

local function finish(row)
    row.services.escape.finish(row)
end

-- Beta 0x90ff300 returns HEAD (0). The base game sets UniqueEsiInfo bit 2 before doOnBreak_Parts.
local function head(row, result)
    if row.active and not row.detached and row.owns(row.character) then
        sdk.set_native_field(result, partIndex, "_Value", 0)
        sdk.set_native_field(result, partIndex, "_HasValue", true)
    end

    return result
end

local function broken(row, args)
    local part = sdk.to_int64(args[3])
    if part >= 0 and part <= 2 then
        assert(model.on_break(row.character, part, row.owns), "Araketa part condition unavailable")
    end
end

local function action(id)
    if id:get_field("_Category") == 0 then
        return id:get_field("_Index")
    end
end

local function exit(row, args)
    local id = action(sdk.to_valuetype(args[3], "ace.ACTION_ID"))
    if row.member.Story and id == 126 then
        row.member.Story.IsStoryCatchActionEnd = true
    end

    if row.role == boss and (id == 35 or id == 36) then
        row.member.Boss.IsRecievedCombatDetector = false
    end
end

local function warpAction(row, args)
    local id = action(sdk.to_valuetype(args[3], "ace.ACTION_ID"))
    if id == 243 then
        return false
    end

    if id == 151 or id == 143 then
        local controller = row.character:call(api.controller)
        local prev = action(controller:call(api.previous))
        return not prev or prev < 155 or prev > 158
    end

    return true
end

-- 0x539b20 keeps the current correction across a crossing. Only a damage interrupt can request another.
local function warp(row, args)
    if flags.check(row, 108) and not context(row):get_field("AIStateManager"):call(api.interrupt, attacked, true) then
        return false
    end

    return warpAction(row, args)
end

local function keep(row, args)
    local em = context(row)
    return em and (flags.check(row, 108) or em:call(api.flag, enabled) and warpAction(row, args))
end

local function grapple(row)
    local em = assert(context(row))
    return row.active.actor:call(api.grapple, em:get_field("Grapple"))
end

local function moving(id)
    return id == combat or id == versus or id == chase or id == child
end

function behavior.canHunt(row, holder)
    local em = context(row)
    local prey = holder and holder:call(api.em)
    if not em or not prey then
        return false
    end

    local ai = em:get_field("AIStateManager")
    if moving(ai:call(api.next)) or moving(ai:call(api.current)) then
        if em:get_field("Area"):call(api.scheduled) ~= prey:get_field("Area"):call(api.area) then
            return false
        end
    end

    local myenmao = row.services.myenmao
    if myenmao and myenmao.matches(holder) then
        return myenmao.canHunt(row, holder)
    end

    return true
end

local function predator(row, args)
    if not behavior.canHunt(row, sdk.to_managed_object(args[3])) then
        thread.get_hook_storage().reject = true
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function prey(_, value)
    if thread.get_hook_storage().reject then
        return sdk.to_ptr(0)
    end

    return value
end

local function takeout(row, args)
    local myenmao = row.services.myenmao
    return myenmao ~= nil and myenmao.takeout(sdk.to_valuetype(args[3], "app.TARGET_ACCESS_KEY"))
end

local function event(pair, run)
    return {
        method = pair,
        pre = function(row, args)
            run(row, args)
            return sdk.PreHookResult.SKIP_ORIGINAL
        end,
    }
end

local function notify(pair, run, first)
    return event(pair, function(row, args)
        if first then
            first(row)
        end

        local ok, err = run(row.herd, row.info, sdk.to_int64(args[3]))
        assert(ok, err or pair[2])
    end)
end

local function answer(pair, value)
    return {
        method = pair,
        pre = function(row, args)
            local result = value

            if type(value) == "function" then
                result = value(row, args)
            end

            assert(result ~= nil, pair[2])
            thread.get_hook_storage().answer = type(result) == "number" and result or result and 1 or 0
            return sdk.PreHookResult.SKIP_ORIGINAL
        end,
        post = function(_, original)
            local result = thread.get_hook_storage().answer
            return result and sdk.to_ptr(result) or original
        end,
    }
end

local function transition(row, args)
    local id = sdk.to_int64(args[3]) & 0xffffffff
    return transitions.unique(row, id, herd.transitionInterrupt(row.herd, row.info, id))
end

local function complete(row, args)
    return herd.completeInterrupt(row.herd, row.info, sdk.to_int64(args[3]))
end

local virtuals = {
    event({ "app.cEnemyBossZakoExtend", "doStartBegin()" }, start),
    event({ "app.cEnemyExtendBase", "setupMotionTrackManager(app.mcMotionTrackManager)" }, motion),
    event({ "app.cEnemyBossZakoExtend", "doUpdateBegin()" }, begin),
    event({ "app.cEnemyBossZakoExtend", "doUpdateEnd()" }, finish),
    event({ "app.cEnemyBossZakoExtend", "doDestroy()" }, destroy),
    { method = { "app.cEnemyBossZakoExtend", "get_BreakHeadIndex()" }, post = head },
    event({ "app.cEnemyBossZakoExtend", "doOnBreak_Parts(System.Int32)" }, broken),
    event({ "app.cEnemyExtendBase", "onExitAction(ace.ACTION_ID)" }, exit),
    event({ "app.cEnemyExtendBase", "onEnterAction(ace.ACTION_ID)" }, function(row, args)
        rush.entered(row)
        alignment.entered(row.character, args)
    end),
    notify({ "app.cEnemyExtendBase", "onEnterAIState(app.EnemyDef.AI_STATE_ID)" }, herd.enterState, transitions.entered),
    notify({ "app.cEnemyExtendBase", "onExitAIState(app.EnemyDef.AI_STATE_ID)" }, herd.exitState),
    notify({ "app.cEnemyExtendBase", "onEnterAIInterrupt(app.EnemyDef.AI_INTERRUPT_ID)" }, herd.enterInterrupt, transitions.entered),
    notify({ "app.cEnemyExtendBase", "onExitAIInterrupt(app.EnemyDef.AI_INTERRUPT_ID)" }, herd.exitInterrupt),
    navigation.virtual,
    answer({ "app.cEnemyExtendBase", "getOverwriteAITransitionOption()" }, transitions.option),
    answer({ "app.cEnemyExtendBase", "isTransitionInterruptUnique(app.EnemyDef.INTERRUPT_UNIQUE_ID)" }, transition),
    answer({ "app.cEnemyExtendBase", "isCompleteInterruptedUniqueBtable(app.EnemyDef.INTERRUPT_UNIQUE_ID)" }, complete),
    answer({ "app.cEnemyExtendBase", "isEnableWarpAtCog(ace.ACTION_ID)" }, warp),
    answer({ "app.cEnemyBossZakoExtend", "isAcceptBrockFlyState()" }, true),
    answer({ "app.cEnemyExtendBase", "isGatherLeadSquad()" }, false),
    answer({ "app.cEnemyExtendBase", "isSendFriendCall(app.cEnemyNoticeFriendCallDetectorAttribute.TYPE)" }, true),
    answer({ "app.cEnemyExtendBase", "isEnablePredatorReady()" }, true),
    answer({ "app.cEnemyExtendBase", "isEnablePredatorTakeOut(app.TARGET_ACCESS_KEY)" }, takeout),
    answer({ "app.cEnemyExtendBase", "getOverrideConstraintInfoIndex_Predator(app.EnemyDef.ID)" }, 0),
    answer({ "app.cEnemyExtendBase", "isCanGrappleAttacker(app.cEnemyContextHolder, app.user_data.EmParamGrapple.cPairData)" }, false),
    answer({ "app.cEnemyExtendBase", "getGrappleCombatResult(app.TARGET_ACCESS_KEY)" }, 0),
    answer({ "app.cEnemyExtendBase", "setupGrappleDynamicMotionInfo()" }, grapple),
    {
        method = { "app.cEnemyExtendBase", "isEnablePredatorTarget(app.cEnemyContextHolder, System.Boolean)" },
        pre = predator,
        post = prey,
    },
}

for _, spec in ipairs(damage.virtuals) do
    virtuals[#virtuals + 1] = spec
end

local function install()
    for key in pairs(bindings) do
        assert(api[key], "Missing Araketa binding " .. key)
    end

    assert(fly and live and boss and normal and combat and versus and chase and child, "Missing Araketa enums")
    assert(enabled and attacked and alignment.install())
    assert(voice.prepare())
    assert(ducking.prepare())
    assert(areas.prepare())
    assert(transitions.prepare())
    assert(navigation.prepare())
    assert(damage.prepare())

    if not installed then
        partIndex = assert(sdk.find_type_definition("System.Nullable`1<System.Int32>"))
        assert(partIndex:get_field("_HasValue") and partIndex:get_field("_Value"), "Missing Araketa part index")
        bossFilter = ValueType.new(sdk.find_type_definition("app.MOTION_SEQUENCE_FILTER_ID"))
        bossFilter:set_field("PageNo", 0)
        bossFilter:set_field("FilterNo", 12)
        sdk.hook(sdk.find_type_definition(bindings.activate[1]):get_method(api.activate), activate, activated)
        sdk.hook(sdk.find_type_definition(bindings.bind[1]):get_method(api.bind), binding, bound)
        installed = true
    end

    return true
end

behavior.virtuals = virtuals

function behavior.motionReady()
    return alignment.ready() and areas.ready()
end

function behavior.prepare()
    local ok, result = pcall(install)
    if not ok then
        return nil, result
    end

    return true
end

local function stand(actor, offset)
    local flying = actor:call(api.actor):call(api.stand) == fly
    return { category = 0, index = flying and offset + 1 or offset }
end

function behavior.new(services)
    local row = {
        meshScale = 0.5,
        virtuals = virtuals,
        unique = unique,
        services = services,
        escape = services.escape.request,
        camera = services.camera.request,
        endCamera = services.camera.finish,
    }

    row.setup = function(actor)
        setup(row, actor)
        local brain = row.services.ai

        assert(alignment.bind(row.character, row.holder,
            function() return brain.allowed(row) end,
            function(reason) brain.fail(row, reason) end,
            function(args) return keep(row, args) end))
        row.aligned = true
    end

    row.awake = function(actor)
        awake(row, actor)
    end

    row.idle = function(actor)
        return stand(actor, 0)
    end

    row.turn = function(actor)
        return stand(actor, 48)
    end

    row.condition = function(_, code)
        local kind = row.member.CurrentUniqueInterruptType
        return code == 14406 and (kind == 2 or kind == 3)
    end

    row.detector = function(_, attribute)
        return herd.receiveDetector(row.herd, row.info, attribute)
    end

    row.owns = function(actor)
        return owns(row, actor)
    end

    return row
end

function behavior.assign(row, state, holder)
    local em = holder and holder:call(api.em)
    local basic = em and em:get_field("Basic")
    local role = basic and basic:get_field("RoleID")

    if row.holder or not state or not basic or basic:get_field("EmID") ~= state.id
        or role ~= boss and role ~= normal then
        return nil, "Unexpected Araketa assignment"
    end

    row.herd, row.holder, row.role = state, holder, role
    row.member, row.failure = herd.member(), nil
    row.member.IsHuntSuccess = role == boss
    return true
end

local function release(row)
    herd.removeMember(row.herd, row.member)
    row.herd, row.holder, row.info, row.member = nil, nil, nil, nil
    row.role, row.disposed = nil, nil
end

function behavior.unbind(row)
    if row.character then
        row.disposed = true
    else
        release(row)
    end

    return true
end

function behavior.retire(row)
    destroy(row)
    assert(row.services.pool.unbind(row))
    row.character = nil

    if row.disposed then
        release(row)
    elseif row.holder then
        herd.removeMember(row.herd, row.member)
        row.member = herd.member()
        row.member.IsHuntSuccess = row.role == boss
    end

    return true
end

return behavior
