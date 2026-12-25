local core = require("ascendance.core")
local herd = require("ascendance.quest.araketa.enemy.herd")
local damage = {}

local bindings = {
    em = { "app.cEnemyContextHolder", "get_Em()" },
    master = { "app.cEnemyContextHolder", "get_IsMaster()" },
    character = { "app.cEnemyManageInfo", "get_Character()" },
    context = { "app.cEnemyManageInfo", "get_Context()" },
    current = { "app.cEmAIStateManager", "get_CurrentAIStateID()" },
    next = { "app.cEmAIStateManager", "get_NextAIStateID()" },
    interrupt = { "app.cEmAIStateManager", "isExistInterrupt(app.EnemyDef.AI_INTERRUPT_ID, System.Boolean)" },
    parts = { "app.EnemyCharacter", "get_PartsController()" },
    disable = { "app.mcEnemyPartsController", "disableMultiParts(System.Int32)" },
    break_part = { "app.EnemyCharacter", "requestMultiPartsBreakDamage(System.Int32)" },
    stock = { "app.EnemyCharacter", "get_StockDamage()" },
    enemy = { "app.cEnemyStockDamage",
        "calcDamageRate_Em(app.cEnemyStockDamage.cDamageRate, app.cEnemyStockDamage.cPreCalcDamage, app.user_data.EmParamParts.cMeat)" },
    hunter = { "app.cEnemyStockDamage",
        "detailCalcDamageRate_PlOt(app.cEnemyStockDamage.cDamageRate, app.cEnemyStockDamage.cPreCalcDamage, app.user_data.EmParamParts.cMeat)" },
    gimmick = { "app.cEnemyStockDamage",
        "calcDamageRate_Gm(app.cEnemyStockDamage.cDamageRate, app.cEnemyStockDamage.cPreCalcDamage, app.user_data.EmParamParts.cMeat)" },
}

local API = core.api(bindings)
local boss = core.enum("app.EnemyDef.ROLE_ID", "BOSS")
local fly = core.enum("app.CharacterDef.STAND_STATE", "FLY")
local ride = core.enum("app.EnemyDef.AI_INTERRUPT_ID", "RIDE")
local life = core.enum("app.EnemyDef.AI_STATE_ID", "AREA_MOVE_LIFE")
local combat = core.enum("app.EnemyDef.AI_STATE_ID", "AREA_MOVE_COMBAT")
local child = core.enum("app.EnemyDef.AI_STATE_ID", "AREA_MOVE_CHILD")
local none = core.enum("app.HitDef.ACTION_TYPE", "NONE")
local stock = core.enum("app.EnemyDef.Damage.MULTI_PARTS_STOCK_TYPE", "STOCK")
local no_break = core.enum("app.EnemyDef.Damage.MULTI_PARTS_STOCK_TYPE", "STOCK_NO_BREAK")
local installed, producers = {}, {}

local function context(behavior)
    if not behavior.active or not behavior.holder or not behavior.info
        or not core.same(behavior.info:call(API.context), behavior.holder) then
        return
    end

    local em = behavior.holder:call(API.em)
    local basic = em and em:get_field("Basic")
    if basic and basic:get_field("EmID") == behavior.herd.id then
        return em, basic
    end
end

local function follower(behavior, em, basic)
    return basic:get_field("RoleID") ~= boss and not em:get_field("IsMainTarget") and herd.hasBoss(behavior.herd, behavior.info)
end

function damage.update(behavior)
    local em, basic = context(behavior)
    if not em then
        return false
    end

    if not follower(behavior, em, basic) then
        local actor = behavior.info:call(API.character)
        local parts = actor and actor:call(API.parts)
        if not parts then
            return false
        end

        parts:call(API.disable, 0)
    end

    return true
end

local forced = {
    cDamagePrePointHit = true,
    cDamagePrePointHitFly = true,
    cDamageCriticalHitHead = true,
    cDamageCriticalHitWingLeft = true,
    cDamageCriticalHitWingRight = true,
    cDamageParry = true,
    cDamageParryFly = true,
    cToDamageBlockReturn = true,
}

-- 0x5c6aa30 runs before the common fall enter for the airborne variants.
function damage.enter(behavior, class)
    if not forced[class] then
        return true
    end

    local em, basic = context(behavior)
    if not em then
        return false
    end

    if follower(behavior, em, basic) then
        local actor = behavior.info:call(API.character)
        if not actor then
            return false
        end

        actor:call(API.break_part, 0)
    end

    return true
end

local function area_move(state)
    return state == life or state == combat or state == child
end

local function protected(behavior, em)
    local kind = behavior.member.CurrentUniqueInterruptType
    local ai = em:get_field("AIStateManager")
    return kind == 2 or kind == 3 or area_move(ai:call(API.next)) or area_move(ai:call(API.current))
        or ai:call(API.interrupt, ride, true)
end

local function multipart(behavior, args)
    local em = context(behavior)
    if em then
        local block = sdk.to_int64(args[3]) & 0xffffffff == 0 and protected(behavior, em)
        thread.get_hook_storage().answer = block and no_break or stock
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function friendly(behavior, args)
    local other = sdk.to_managed_object(args[3])
    if context(behavior) and other then
        thread.get_hook_storage().answer = other:get_field("Basic"):get_field("EmID") == behavior.herd.id and 0 or 1
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function answer(_, value)
    local result = thread.get_hook_storage().answer
    return result and sdk.to_ptr(result) or value
end

local function zero(behavior, args)
    if sdk.to_int64(args[3]) & 0xffffffff == 0 and context(behavior) and behavior.holder:call(API.master) then
        local mob = behavior.member.Mob
        mob.RequestAreaMoveFlag = mob.RequestAreaMoveFlag | 0x10
    end
end

-- The base game drops ActionType from the virtual call. Both callers still receive cPreCalcDamage by reference.
local function scope(key)
    local td = sdk.find_type_definition(bindings[key][1])
    sdk.hook(td:get_method(API[key]), function(args)
        local saved, ctx = thread.get_hook_storage(), sdk.to_int64(args[1])
        saved.ctx, saved.previous = ctx, producers[ctx]
        saved.receiver = sdk.to_int64(args[2])
        saved.source = key ~= "gimmick" and sdk.to_int64(args[4]) & 0x7fffffffffffffff
        producers[ctx] = saved
    end, function(value)

        local saved = thread.get_hook_storage()
        producers[saved.ctx] = saved.previous
        return value
    end)

    installed[key] = true
end

local function convert(behavior, args)
    local caller = producers[sdk.to_int64(args[1])]
    if not caller or not caller.source or caller.source == 0 then
        return
    end

    local em = context(behavior)
    if not em or em:get_field("StandState") ~= fly then
        return
    end

    local actor = behavior.info:call(API.character)
    local source = actor and actor:call(API.stock)
    if not source or source:get_address() ~= caller.receiver then
        return
    end

    local address = sdk.to_valuetype(sdk.to_ptr(caller.source), "System.UInt64"):read_qword(0)
    local hit = address ~= 0 and sdk.to_managed_object(sdk.to_ptr(address))
    if hit and hit:get_type_definition():is_a("app.cEnemyStockDamage.cPreCalcDamage") and hit:get_field("ActionType") == none then
        thread.get_hook_storage().fly = true
    end
end

local function scale(_, value)
    if thread.get_hook_storage().fly then
        return sdk.float_to_ptr(sdk.to_float(value) * 0.699999988079071)
    end

    return value
end

damage.virtuals = {
    {
        method = { "app.cEnemyExtendBase", "isStockDamage_FriendlyEm(app.cEnemyContext, app.HitInfo)" },
        pre = friendly,
        post = answer,
    },
    {
        method = { "app.cEnemyExtendBase", "getMultiPartsStockType(System.Int32, System.Int32, app.cEnemyStockDamage.cPreCalcDamage)" },
        pre = multipart,
        post = answer,
    },
    {
        method = { "app.cEnemyExtendBase",
            "convertMultiPartsDamage(app.HitDef.DAMAGE_TYPE, app.HitDef.DAMAGE_TYPE_CUSTOM, System.Int32, System.Single, app.TARGET_ACCESS_KEY)" },
        pre = convert,
        post = scale,
    },
    {
        method = { "app.cEnemyBossZakoExtend", "onVitalZero_MultiParts(System.Int32)" },
        pre = zero,
    },
}

local function install()
    for key in pairs(bindings) do
        assert(API[key], "missing damage binding " .. key)
    end

    assert(boss and fly and ride and life and combat and child and none and stock and no_break
        and thread.get_hook_storage and sdk.to_valuetype, "missing multipart definitions")

    for _, key in ipairs({ "enemy", "hunter", "gimmick" }) do
        if not installed[key] then
            scope(key)
        end
    end

    return true
end

function damage.prepare()
    local ok, result = pcall(install)
    if not ok then
        return nil, result
    end

    return true
end

return damage
