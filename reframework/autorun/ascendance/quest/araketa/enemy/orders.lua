local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local herd = require("ascendance.quest.araketa.enemy.herd")
local orders = {}

local bindings = {
    squad = { "app.EnemyManager", "findSquad(app.cEmModuleGroup)" },
    count = { "app.cEnemySquadManageInfo", "get_MemberCount()" },
    holder = { "app.cEnemyManageInfo", "get_Context()" },
    valid = { "app.cEnemyManageInfo", "get_CharacterValid()" },
    actor = { "app.cEnemyManageInfo", "get_Character()" },
    object = { "via.Component", "get_GameObject()" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    pos = { "app.cGameContextHolder", "get_Pos()" },
    role = { "app.cEnemyContext", "get_RoleID()" },
    id = { "app.cEnemyContext", "get_EmID()" },
    flag = { "app.cEnemyContext", "checkFlagBit(app.EnemyDef.FLAG_BIT)" },
    asleep = { "app.cEmModuleDying", "get_IsSleeping()" },
    current = { "app.cEmAIStateManager", "get_CurrentAIStateID()" },
    next = { "app.cEmAIStateManager", "get_NextAIStateID()" },
    moves = { "app.cEmAIStateManager", "get_IsAreaMoveState()" },
    interrupt = { "app.cEmAIStateManager", "isExistInterrupt(app.EnemyDef.AI_INTERRUPT_ID, System.Boolean)" },
    any = { "app.cEmAIStateManager", "isAnyInterrupt(System.Boolean)" },
    life = { "app.cEmModuleLife", "get_LifeActType()" },
    action = { "app.EnemyCharacter", "getCurrentAction()" },
    controller = { "app.CharacterBase", "get_BaseActionController()" },
    actionId = { "ace.cActionController", "get_CurrentActionID()" },
    area = { "app.cEmModuleArea", "get_CurrentAreaNo()" },
    child = { "app.cEmModuleArea", "get_CurrentAreaChildNo()" },
    targetChild = { "app.cEmModuleArea", "get_TargetAreaChildNo()" },
    scheduled = { "app.cEmModuleArea", "get_ScheduledAreaNo()" },
    direction = { "app.cCharacterActionDirection", "get_DirLR()" },
    parts = { "app.cEmModuleParts", "get_BreakParts()" },
    broken = { "app.cEmModuleParts.cBreakParts", "get_IsBreak()" },
    this = { "app.cEmModuleTarget", "get_This()" },
    get = { "app.cEmModuleTarget", "getTarget(System.Boolean, app.cEmModuleTarget.TARGET_ORDER)" },
    targetPos = { "app.cEmModuleTarget", "getTargetPosition(System.Int32, System.Boolean)" },
    clear = { "app.cEmModuleTarget", "clearTarget(app.cEmModuleTarget.TARGET_ORDER)" },
    setObject = { "app.cEmModuleTarget", "setTarget(via.GameObject, app.cEmModuleTarget.TARGET_ORDER)" },
    setKey = { "app.cEmModuleTarget", "setTarget(app.TARGET_ACCESS_KEY, app.cHorizontalUDDirection, app.cEmModuleTarget.TARGET_ORDER, System.Nullable`1<System.UInt32>)" },
    setPoint = { "app.cEmModuleTarget", "setTarget(via.vec3, app.EnemyDef.TARGET_POINT_CATEGORY, System.Nullable`1<via.vec3>, System.Boolean, app.cEmModuleTarget.TARGET_ORDER, System.Nullable`1<System.UInt32>, System.Boolean)" },
    status = { "app.btable.EmCommonCommand.CheckStatus", "execute(app.TARGET_ACCESS_KEY, app.btable.EmCommonCommand.cCheckStatusArg, System.Boolean)" },
}

local api = core.api(bindings)
local BOSS = core.enum("app.EnemyDef.ROLE_ID", "BOSS")
local COMBAT = core.enum("app.EnemyDef.AI_STATE_ID", "COMBAT")
local COMBAT_EM = core.enum("app.EnemyDef.AI_STATE_ID", "COMBAT_EM")
local CHILD = core.enum("app.EnemyDef.AI_STATE_ID", "AREA_MOVE_CHILD")
local MOVE = core.enum("app.EnemyDef.AI_STATE_ID", "AREA_MOVE_COMBAT")
local DIE = core.enum("app.EnemyDef.AI_STATE_ID", "DIE")
local REPOP = core.enum("app.EnemyDef.AI_STATE_ID", "REPOP")
local READY = core.enum("app.EnemyDef.FLAG_BIT", "DONE_CONTEXT_SETUP_END")
local STORY = core.enum("app.EnemyDef.AI_INTERRUPT_ID", "STORY")
local INVALID = core.enum("app.EnemyDef.AREAMOVE_OBJECTIVE_TYPE", "INVALID")
local FIRST = core.enum("app.cEmModuleTarget.TARGET_ORDER", "FIRST")
local SECOND = core.enum("app.cEmModuleTarget.TARGET_ORDER", "SECOND")
local UNIQUE = core.enum("app.EnemyDef.TARGET_POINT_CATEGORY", "UNIQUE")

local function leader(row, corps)
    local info = herd.leader(row.herd, row.info, corps)
    if info then
        local holder = info:call(api.holder)
        local em = holder:call(api.em)
        if em:call(api.role) == BOSS then
            return em, info, holder
        end
    end
end

local function either(ai, a, b)
    local cur, pending = ai:call(api.current), ai:call(api.next)
    return cur == a or cur == b or pending == a or pending == b
end

local function index(id)
    if id:get_field("_Category") == 0 then
        return id:get_field("_Index")
    end
end

local function action(actor)
    return index(actor:call(api.controller):call(api.actionId))
end

local function storyMoving(em, actor)
    if em:get_field("Basic"):get_field("OptionTag") & 1 == 0 or not em:get_field("AIStateManager"):call(api.interrupt, STORY, true) then
        return false
    end

    local current = actor:call(api.action)
    return current ~= nil and current:get_field("_UniqueAttrBit") & 1 ~= 0
end

local function normalLife(em, actor)
    if not actor or em:get_field("Life"):call(api.life) ~= INVALID then
        return false
    end

    local id = action(actor)
    return id ~= 15 and id ~= 16 and not em:get_field("AIStateManager"):call(api.any, true)
end

local function follow(target, info)
    if not info then
        return false
    end

    local actor = info:call(api.actor)
    local object = actor and actor:call(api.object)
    if not object then
        return false
    end

    local em = info:call(api.holder):call(api.em)
    if em:get_field("AIStateManager"):call(api.moves) or storyMoving(em, actor) then
        return false
    end

    target:call(api.setObject, object, FIRST)
    return true
end

local function point(row, target, pos, order)
    target:call(api.setPoint, pos, UNIQUE, core.nullable_vec3(nil), false, order, ValueType.new(row.herd.nullable), false)
    return true
end

local function keyOrPoint(row, target, boss, sourceOrder, order, pos, reason, fallback)
    assert(not reason, reason)

    if fallback then
        target:call(api.clear, order)
        return point(row, target, assert(pos, "Missing Araketa fallback"), order)
    end

    local key = boss:get_field("Target"):call(api.get, false, sourceOrder)
    target:call(api.setKey, key, nil, order, ValueType.new(row.herd.nullable))
    return true
end

-- 0x5c8f880 assigns the secondary target before the circling position.
local function circle(row, target)
    local state, info = row.herd, row.info
    local data = herd.getSpecialAttackCirclingInfo(state, info)
    local boss = leader(row)
    if not data or not data.IsEnable or not boss then
        return false
    end

    local pos

    if row.role == BOSS then
        local xyz = data.Data._Pos
        pos = Vector3f.new(xyz[1], xyz[2], xyz[3])
    else
        local i = herd.getOffsetPointType(state, info)
        pos = assert(data.MobPosArray[i + 1], "Missing circling member position")
    end

    keyOrPoint(row, target, boss, FIRST, SECOND, herd.getSpecialAttackCirclingTargetPos(state, info, false, FIRST))
    return point(row, target, pos, FIRST)
end

local function bossTarget(row, target, second)
    local boss, info = leader(row)
    if not boss then
        return false
    end

    if second then
        return keyOrPoint(row, target, boss, SECOND, FIRST, herd.getSpecialAttackCirclingTargetPos(row.herd, row.info, false, SECOND))
    end

    if not either(boss:get_field("AIStateManager"), COMBAT, COMBAT_EM) then
        return false
    end

    local current = row.member.CurrentUniqueInterruptType
    local id = action(row.character)
    if current == 2 or current == 3 or id == 190 or id == 191 then
        return keyOrPoint(row, target, boss, FIRST, FIRST, herd.getSpecialAttackDiveTargetPos(row.herd, row.info, info, false))
    end

    return keyOrPoint(row, target, boss, FIRST, FIRST)
end

local function chaseChild(row, target)
    local boss, _, holder = leader(row, true)
    if not boss then
        return false
    end

    local pos = holder:call(api.pos)

    if boss:get_field("AIStateManager"):call(api.moves) then
        local dest = boss:get_field("Target"):call(api.targetPos, FIRST, false)
        if dest and dest:get_field("_HasValue") then
            pos = dest:get_field("_Value")
        end
    end

    return point(row, target, pos, FIRST)
end

-- 0xe27890 maps destination categories onto a separate offset enum.
local offset = { [0] = 0, [1] = 1, [3] = 2, [4] = 4, [5] = 7, [6] = 6, [7] = 8 }

local function destination(row, em, category)
    local target = em:get_field("Target")
    local kind = offset[category]
    assert(kind or category == 2 or (category >= 10 and category <= 14), "Unknown Araketa destination")
    target:call(api.clear, SECOND)

    if kind then
        if kind == 0 then
            local boss = leader(row)
            if not boss or boss:get_field("AIStateManager"):call(api.moves) then
                return false
            end
        end

        local ok, result = herd.calcOffsetTarget(row.herd, row.info, kind, nil, true)
        assert(ok ~= nil, result)

        if kind == 7 and not ok then
            return point(row, target, assert(herd.getSpecialAttackCirclingFailInsurancePos(row.herd, row.info)), FIRST)
        end

        return ok
    end

    if category == 2 then
        return circle(row, target)
    elseif category == 10 or category == 11 then
        return bossTarget(row, target, category == 11)
    elseif category == 12 then
        return follow(target, herd.leader(row.herd, row.info))
    elseif category == 13 then
        return follow(target, herd.mobNear(row.herd, row.info, normalLife))
    end

    return chaseChild(row, target)
end

local function independent(member)
    return member.CurrentUniqueInterruptType == 4 or member.Mob.IndependentActionInfo.IsEnabled
end

local function independentCount(row)
    local count = 0

    for _, follower in ipairs(herd.squadMobs(row.herd, row.info) or {}) do
        if independent(follower.row) then
            count = count + 1
        end
    end

    return count
end

-- 0x1301240 walks the whole manager list, including members of other squads.
local function inStage(state)
    local all = state.manager:get_field("_AllEnemyList")
    local count = all:get_field("_Count")
    local array = all:get_field("_Array")
    assert(count >= 0 and (count == 0 or array and count <= arrays.length(array)), "Invalid enemy list")

    for i = 0, count - 1 do
        local info = arrays.entry(array, i)
        if info and info:call(api.valid) then
            local em = info:call(api.holder):call(api.em)
            if em:call(api.id) == state.id and em:call(api.role) ~= BOSS and em:call(api.flag, READY)
                and not either(em:get_field("AIStateManager"), DIE, REPOP) then
                return true
            end
        end
    end

    return false
end

local function differentArea(row, em)
    if row.role ~= BOSS then
        return true
    end

    local scheduled = em:get_field("Area"):call(api.scheduled)

    for _, follower in ipairs(herd.squadMobs(row.herd, row.info) or {}) do
        if follower.em:get_field("Area"):call(api.area) ~= scheduled then
            return true
        end
    end

    return false
end

local checkStatus

local function bossStatus(row, side, name, slot)
    local source = assert(side.sources and side.sources[name], "Missing Araketa command table")
    assert(source.args and slot < arrays.length(source.args), "Missing Araketa status slot")
    local arg = assert(arrays.entry(source.args, slot), "Missing Araketa status argument")
    local boss = leader(row)
    if not boss then
        return false
    end

    if not checkStatus then
        checkStatus = assert(sdk.find_type_definition(bindings.status[1]):get_method(api.status))
    end

    return checkStatus:call(nil, boss:get_field("Target"):call(api.this), arg, false)
end

local function moveChild(row, em)
    local mob = row.member.Mob
    if row.role == BOSS or not mob.IsBossChaseChildAreaMove then
        return false
    end

    local boss = leader(row, true)
    if not boss then
        return false
    end

    mob.IsBossChaseChildAreaMove = false
    local area, other = em:get_field("Area"), boss:get_field("Area")
    return other:call(api.area) == area:call(api.area) and other:call(api.targetChild) ~= area:call(api.child)
end

local function broken(em, direction)
    if direction ~= 0 and direction ~= 1 then
        return false
    end

    local parts = em:get_field("Parts"):call(api.parts)
    assert(parts and arrays.length(parts) > direction + 1, "Missing Araketa break slots")
    return arrays.entry(parts, direction + 1):call(api.broken)
end

local argument = {
    [133] = "_EditCheckState",
    [134] = "_EditCategory",
    [136] = "_PointType",
    [137] = "_AttackType",
    [140] = "_OffsetPointType",
    [146] = "_Num",
    [147] = "_CallNum",
    [152] = "_UniqueInterruptLateJoinState",
    [153] = "_UniqueInterruptLateJoinState",
    [154] = "_UniqueInterruptAttackResult",
    [155] = "_UniqueInterruptAttackResult",
    [156] = "_UniqueInterruptAttackResult",
    [161] = "_EditCategory",
    [165] = "_DirLR",
}

local function execute(row, em, side, order, slot, arg, name)
    local state, info, member = row.herd, row.info, row.member
    local boss = row.role == BOSS

    if order == 132 then
        if boss then
            return true
        end

        local other = leader(row)
        return other ~= nil and not other:get_field("Dying"):call(api.asleep) and not em:get_field("IsMainTarget")
    elseif order == 133 then
        return member.CurrentUniqueInterruptType == arg._EditCheckState
    elseif order == 134 then
        return destination(row, em, arg._EditCategory)
    elseif order == 135 then
        local squad = state.manager:call(api.squad, em:get_field("Group"))
        return squad ~= nil and squad:call(api.count) == 1
    elseif order == 136 then
        assert(math.type(arg._AttackType) == "integer" and type(arg._WaitTimeSec) == "number"
            and type(arg._TargetOffsetX) == "number" and type(arg._TargetOffsetZ) == "number", "Invalid Araketa assist")
        return herd.addRequestAssistAttackInfo(state, info, arg._PointType, arg._AttackType, arg._WaitTimeSec, arg._TargetOffsetX, arg._TargetOffsetZ)
    elseif order == 137 then
        return not boss and member.Mob.AssistAttackInfo.AttackType == arg._AttackType
    elseif order == 138 then
        return member.IsHuntSuccess
    elseif order == 139 then
        return herd.isEnableSpecialAttackCircling(state, info)
    elseif order == 140 then
        return herd.getOffsetPointType(state, info) == arg._OffsetPointType
    elseif order == 141 then
        if not boss or not member.Boss.IsRecievedCombatDetector then
            return false
        end

        local id = index(em:get_field("ActionArgument"):get_field("ID"))
        return id ~= 35 and id ~= 36
    elseif order == 142 then
        return herd.isEnableSpecialAttackDive(state, info)
    elseif order == 143 then
        return herd.isEnableAssistAttack(state, info)
    elseif order == 144 then
        local kind = member.Mob.AreaMoveType
        return either(em:get_field("AIStateManager"), MOVE, CHILD)
            or (member.AreaMoveStartPointData ~= nil and not boss and kind >= 1 and kind <= 3)
    elseif order == 145 then
        return not boss and independent(member)
    elseif order == 146 then
        return independentCount(row) == arg._Num
    elseif order == 147 then
        herd.setForceGatherCallNum(state, info, arg._CallNum)
        return true
    elseif order == 148 then
        return inStage(state)
    elseif order == 149 then
        return herd.canCooperate(state, info)
    elseif order == 150 then
        return herd.canForceGather(state, info)
    elseif order == 151 then
        return herd.formation(state, info)
    elseif order == 152 then
        return member.UniqueInterruptLateJoinState == arg._UniqueInterruptLateJoinState
    elseif order == 153 then
        member.UniqueInterruptLateJoinState = arg._UniqueInterruptLateJoinState
        return true
    elseif order == 154 then
        return herd.getAssistAttackResult(state, info) == arg._UniqueInterruptAttackResult
    elseif order == 155 then
        return herd.getSpecialAttackCirclingResult(state, info) == arg._UniqueInterruptAttackResult
    elseif order == 156 then
        return herd.getSpecialAttackDiveResult(state, info) == arg._UniqueInterruptAttackResult
    elseif order == 157 then
        return storyMoving(em, row.character)
    elseif order == 158 then
        return differentArea(row, em)
    elseif order == 159 then
        return herd.inNest(state, info)
    elseif order == 160 then
        if not row.character:call(api.object) then
            return false
        end

        local id = action(row.character)
        return id == 35 or id == 36 or id == 37
    elseif order == 161 then
        return bossStatus(row, side, name, slot)
    elseif order == 162 then
        return em:get_field("Basic"):get_field("OptionTag") & 1 ~= 0 and member.Story ~= nil and member.Story.IsStorySkipLife == true
    elseif order == 163 then
        return moveChild(row, em)
    elseif order == 164 then
        return broken(em, em:get_field("ActionArgument"):get_field("Direction"):call(api.direction))
    elseif order == 165 then
        return broken(em, arg._DirLR)
    end
end

function orders.command(row, side, order, slot, arg, name)
    if order < 132 or order > 165 then
        return nil
    end

    local spec = side.h and side.h.spec
    assert(spec and side.command and row.herd and spec.id == row.herd.id and not row.disposed
        and core.same(row.holder, spec.holder) and core.same(row.character, spec.character), "Stale Araketa command owner")
    local member, em, role, holder = herd.context(row.herd, row.info)
    assert(member and member == row.member and role == row.role and core.same(holder, spec.holder)
        and core.same(row.info:call(api.actor), spec.character), "Araketa command member changed")
    local field = argument[order]
    assert(math.type(order) == "integer" and math.type(slot) == "integer", "Invalid Araketa command index")

    if field then
        assert(slot >= 0 and type(arg) == "table" and math.type(arg[field]) == "integer", "Invalid Araketa command " .. order)
    else
        assert(slot == -order and arg == nil, "Unexpected Araketa argument " .. order)
    end

    local ok, reason = execute(row, em, side, order, slot, arg, name)
    assert(type(ok) == "boolean", reason or "Missing Araketa command result")
    return ok
end

return orders
