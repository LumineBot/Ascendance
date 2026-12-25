local core = require("ascendance.core")
local herd = require("ascendance.quest.araketa.enemy.herd")
local guard = require("ascendance.quest.araketa.enemy.call_guard")
local signals = {}
local boss = core.enum("app.EnemyDef.ROLE_ID", "BOSS")
local damage = core.enum("app.EnemyDef.AI_INTERRUPT_ID", "DAMAGE")
local press = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_PRESS_ONLY_EM")
local move = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_AREA_MOVE")
local first = core.enum("app.cEmModuleTarget.TARGET_ORDER", "FIRST")
local enemy = core.enum("app.TARGET_ACCESS_KEY.CATEGORY", "ENEMY")
local ended = core.enum("ace.ActionDef.UPDATE_RESULT", "END")
local ongoing = core.enum("ace.ActionDef.UPDATE_RESULT", "CONTINUE")

local methods = {
    em = { "app.cEnemyContextHolder", "get_Em()" },
    host = { "app.cEnemyNetMemberInfo", "get_IsMaster()" },
    moving = { "app.cEmAIStateManager", "get_IsAreaMoveState()" },
    interrupt = { "app.cEmAIStateManager", "isExistInterrupt(app.EnemyDef.AI_INTERRUPT_ID, System.Boolean)" },
    any = { "app.cEmAIStateManager", "isAnyInterrupt(System.Boolean)" },
    route = { "app.cEmModuleArea.cAreaMoveSchedule", "isInFixedRoute()" },
    squad = { "app.EnemyManager", "findSquad(app.cEmModuleGroup)" },
    target = { "app.cEmModuleTarget", "getTarget(System.Boolean, app.cEmModuleTarget.TARGET_ORDER)" },
    on = { "app.cEnemyContext", "onContinueFlag(app.EnemyDef.CONTINUE_FLAG)" },
    support = { "app.cEnemyActionBase", "get_Supporter()" },
    motion = { "app.cMotionSetIDBase", "setMotion(app.cCharacterActionSupporter, System.Int32)" },
    mot = { "app.CharacterBase", "get_Mot()" },
    over = { "app.EnemyCharacter.cMotionSupporter", "isMotionEnd(System.Int32)" },
    delta = { "via.Component", "get_DeltaTime()" },
    stop = { "app.CharacterCommonActionComponent.acLoopTimeBase", "requestTimerStop()" },
}

local api = core.api(methods)
local calls = { [189] = 1, [190] = 2, [191] = 4, [192] = 3 }

local function float(v)
    return (string.unpack("<f", string.pack("<f", v)))
end

local seconds = float(1 / 60)

local function leader(b)
    local row, em, role = herd.context(b.herd, herd.leader(b.herd, b.info))
    if row and role == boss then
        return row.Boss, em
    end
end

-- checkStartAreaMove, 0xc7c430. A fixed route only joins the formation at its start point.
local function waiting(em)
    local ai = em:get_field("AIStateManager")
    if ai:call(api.interrupt, damage, true) or not ai:call(api.moving) then
        return false
    end

    local route = em:get_field("Area"):get_field("_AreaMoveSchedule")
    if route and route:call(api.route) and not route:get_field("_IsTargetStartPoint") then
        return false
    end

    local id = em:get_field("ActionArgument"):get_field("ID")
    return id:get_field("_Category") ~= 0 or id:get_field("_Index") ~= 4
end

local function canDepart(b)
    if b.role ~= boss then
        local lead = leader(b)
        return not lead or lead.IsStartAreaMove
    end

    for _, mob in ipairs(herd.squadMobs(b.herd, b.info, true) or {}) do
        if waiting(mob.em) then
            return false
        end
    end

    return true
end

local function waitMotion(state)
    state.actor._MotSetID:call(api.motion, state.action:call(api.support), 0)
end

local function enterArea(b, value)
    local state = b.actors[4]
    state.elapsed = 0
    waitMotion(state)
    return value
end

local function updateArea(b)
    local state = b.actors[4]
    state.elapsed = float(state.elapsed + float(b.character:call(api.delta) * seconds))

    if b.holder:call(api.em):get_field("NetInfo"):call(api.host)
        and (state.elapsed >= state.actor._TimeSec or canDepart(b)) then
        return sdk.to_ptr(ended)
    end

    if b.character:call(api.mot):call(api.over, 0) then
        waitMotion(state)
    end

    return sdk.to_ptr(ongoing)
end

local function exitArea(b, value)
    if b.role == boss and b.holder:call(api.em):get_field("AIStateManager"):call(api.moving) then
        assert(herd.endAreaMoveFormation(b.herd, b.info))
    end

    return value
end

local function enterWait(b, value, row, action)
    if row.id == 6 then
        b.actors[6].actor._IsWaitBossCallEnd = true

        if b.role ~= boss then
            local loop = action:get_field("<Loop>k__BackingField")
            loop:set_field("_LoopSec", b.member.Mob.AssistAttackInfo.WaitTimeSec)
        end
    else
        b.actors[9].actor._AcSpAttack.IsDisableCharaCtrl = false
    end

    return value
end

local function assist(b, em, value, action)
    local actor = b.actors[6].actor
    if not actor._IsWaitBossCallEnd then
        return value
    end

    if b.herd.manager:call(api.squad, em:get_field("Group")) then
        local lead = leader(b)
        if not lead or lead.AssistAttackResult == 2 then
            actor._IsWaitBossCallEnd = false

            if em:get_field("NetInfo"):call(api.host) then
                return sdk.to_ptr(ended)
            end
        elseif lead.AssistAttackResult == 1 then
            actor._IsWaitBossCallEnd = false
        else
            action:get_field("<Loop>k__BackingField"):call(api.stop)
        end
    end

    return sdk.to_ptr(ongoing)
end

local function updateWait(b, value, row, action)
    local em = b.holder:call(api.em)
    em:call(api.on, press)

    if row.id == 6 then
        return assist(b, em, value, action)
    elseif row.id == 8 then
        return herd.checkSpecialAttackCirclingTurnStart(b.herd, b.info) and sdk.to_ptr(ended) or value
    elseif not em:get_field("NetInfo"):call(api.host) then
        return value
    end

    if row.id == 5 then
        local _, owner = leader(b)
        if not owner or owner:get_field("AIStateManager"):call(api.moving) then
            return sdk.to_ptr(ended)
        end
    else
        local order

        if row.id == 7 then
            order = herd.getSpecialAttackCirclingInfo(b.herd, b.info)
        else
            order = herd.getSpecialAttackDiveInfo(b.herd, b.info)
        end

        if not order or order.Result == 1 or order.Result == 2 then
            return sdk.to_ptr(ended)
        end
    end

    return value
end

local function talk(b, value)
    if b.role == boss then
        local target = b.holder:call(api.em):get_field("Target"):call(api.target, false, first)
        if target and target:get_field("Category") == enemy then
            local info = b.herd.resolve:call(nil, target, false)
            local row, em = herd.context(b.herd, info)
            if row and not em:get_field("AIStateManager"):call(api.any, true) then
                row.RequestUniqueInterruptType = 5
            end
        end
    end

    return value
end

local function reply(b, value)
    local net = b.holder:call(api.em):get_field("NetInfo")
    if (not net or net:call(api.host)) and b.member.RequestUniqueInterruptType ~= 0 then
        return sdk.to_ptr(ended)
    end

    return value
end

local function call(b, value, row)
    b.actors[row.id].sent = false
    local _, reason = herd.requestCall(b.herd, b.info, calls[row.id], false)
    assert(not reason, reason)
    return value
end

-- cCallBase.onEnd is shared by a completed motion and an interrupted exit.
local function finish(b, id)
    local state = b.actors[id]
    if not state.sent then
        local _, reason = herd.requestCall(b.herd, b.info, calls[id], true)
        assert(not reason, reason)
        state.sent = true
    end
end

local function updateCall(b, value, row)
    -- cCallSpecialDive inherits cCallSpecialCircling.doUpdate (0xf75260).
    local special = row.id == 190 or row.id == 191
    if special or row.id == 192 then
        guard.on(b)
    end

    if special then
        b.holder:call(api.em):call(api.on, move)
    end

    if sdk.to_int64(value) & 0xffffffff == ended then
        finish(b, row.id)
    end

    return value
end

local function exitCall(b, value, row)
    finish(b, row.id)

    if row.id == 189 and b.role == boss then
        local ai = b.holder:call(api.em):get_field("AIStateManager")
        b.member.Boss.AssistAttackResult = ai:call(api.interrupt, damage, true) and 2 or 1
    end

    return value
end

local entry = { "app.cCharacterActionBase", "doEnter()" }
local update = { "app.cCharacterActionBase", "doUpdate()" }
local exit = { "app.cCharacterActionBase", "doExit()" }
local wait = { method = update, post = updateWait }

local area = {
    { method = entry, post = enterArea },
    { method = update, post = updateArea },
    { method = exit, post = exitArea },
}

local order = {
    { method = entry, post = call },
    { method = update, post = updateCall },
    { method = exit, post = exitCall },
}

function signals.initialize(_, action, row)
    -- 0xadb07cf and 0xec96a9 skip the life-loop attributes on the sunbathing action and its exits.
    if row.initial and row.initial._IsSetAttr == false then
        action:set_field("_IsOnAttr", true)
    end

    return true
end

function signals.virtuals(id)
    if id == 4 then
        return area
    elseif id == 6 or id == 9 then
        return { { method = entry, post = enterWait }, wait }
    elseif id >= 5 and id <= 8 then
        return { wait }
    elseif id == 17 or id == 18 then
        return { { method = entry, post = talk } }
    elseif id >= 19 and id <= 21 then
        return { { method = update, post = reply } }
    elseif calls[id] then
        return order
    end

    return {}
end

function signals.prepare()
    for name in pairs(methods) do
        if not api[name] then
            return nil, "Missing Araketa signal binding " .. name
        end
    end

    if not (boss and damage and first and enemy and press and move and ended and ongoing) then
        return nil, "Missing Araketa signal ID"
    end

    if not sdk.find_type_definition("app.EmCommonAction.cLifeLoopMultiEnd"):get_field("_IsOnAttr")
        or not sdk.find_type_definition("app.EmCommonAction.cLoopTimeBase"):get_field("<Loop>k__BackingField")
        or not sdk.find_type_definition("app.cEmModuleActionArgument"):get_field("ID")
        or not sdk.find_type_definition("app.cEmModuleArea"):get_field("_AreaMoveSchedule") then
        return nil, "Missing Araketa formation data"
    end

    return guard.prepare()
end

signals.retire = guard.retire
return signals
