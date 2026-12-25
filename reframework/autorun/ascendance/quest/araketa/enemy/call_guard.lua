local core = require("ascendance.core")
local flags = require("ascendance.quest.araketa.enemy.continue")
local partsResponse = require("ascendance.enemy.part_reactions")
local guard = {}
local holders, characters, weak = {}, {}, {}
local installed
local stock = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_STOCK_DAMAGE")
local weakPoint = core.enum("app.EnemyDef.Damage.ACTION_CHECK_GROUP", "WEAK_POINT")
local none = core.enum("app.EnemyDef.Damage.ACTION_CHECK_GROUP", "NONE")
local checkWeak = core.enum("app.cEnemyApplyDamageEntity.CHECK_TYPE", "WEAK_POINT")
local scar = core.enum("app.cEnemyApplyDamageEntity.LIMIT_TYPE", "SCAR")

local methods = {
    holder = { "app.cEnemyApplyDamageEntity", "get__Context()" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    check = { "app.cEnemyContext", "checkContinueFlag(app.EnemyDef.CONTINUE_FLAG)" },
    enable = { "app.cEnemyContext", "onPermanentFlag(app.EnemyDef.CONTINUE_FLAG)" },
    disable = { "app.cEnemyContext", "offPermanentFlag(app.EnemyDef.CONTINUE_FLAG)" },
    hit = { "app.EnemyCharacter", "evHit_DamagePreProcess(app.HitInfo)" },
    parts = { "app.cEnemyApplyDamageEntity",
        "updateDamageParts(app.cEmModuleParts.cDamageParts, app.cEmModuleParts.cBreakParts, System.Int32, app.cEnemyApplyDamageEntity.CHECK_TYPE, System.Single, System.Boolean, System.Boolean, app.cEnemyApplyDamageEntity.LIMIT_TYPE)" },
    limit = { "app.cEnemyApplyDamageEntity", "isLimit(app.cEnemyApplyDamageEntity.LIMIT_TYPE)" },
}

local api = core.api(methods)

local function limited(args)
    if not next(holders) then
        return false
    end

    local source = sdk.to_managed_object(args[2])
    local holder = source and source:call(api.holder)
    local owner = holder and holders[holder:get_address()]
    return owner and flags.check(owner, 8)
end

-- 0x1b3f1e4 and the next stock check branch to the same exit. Base 0x9457c44 keeps the latter.
local function preHit(args)
    local owner = next(characters) and characters[sdk.to_int64(args[2])]
    if owner and flags.check(owner, 8) then
        local em = owner.holder:call(api.em)
        if not em:call(api.check, stock) then
            thread.get_hook_storage().enemy = em
            em:call(api.enable, stock)
        end
    end
end

local function postHit(value)
    local em = thread.get_hook_storage().enemy
    if em then
        em:call(api.disable, stock)
    end

    return value
end

-- Base 0x6686570 passes PARTS for weak points. Beta 0x56c51e7 distinguishes the two.
local function parts(args)
    if not next(holders) then
        return
    end

    local key = sdk.to_int64(args[1])
    local state = thread.get_hook_storage()
    state.key, state.previous = key, weak[key]
    weak[key] = sdk.to_int64(args[6]) & 0xffffffff == checkWeak and sdk.to_int64(args[2]) or nil
end

local function afterParts(value)
    local state = thread.get_hook_storage()
    if state.key then
        weak[state.key] = state.previous
    end

    return value
end

local function limit(args)
    if not next(holders) or sdk.to_int64(args[3]) & 0xffffffff == scar
        or weak[sdk.to_int64(args[1])] == sdk.to_int64(args[2]) then
        return
    end

    if limited(args) then
        thread.get_hook_storage().blocked = true
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function result(value)
    if thread.get_hook_storage().blocked then
        return sdk.to_ptr(1)
    end

    return value
end

local function reaction(args)
    if next(holders) and sdk.to_int64(args[3]) & 0xffffffff ~= weakPoint and limited(args) then
        -- Native NONE writes the same three outputs as the guarded path at 0x910fb6.
        args[3] = sdk.to_ptr(none)
    end
end

function guard.prepare()
    if installed then
        return true
    end

    if not (stock and weakPoint and none and checkWeak and scar and thread.get_hook_storage) then
        return nil, "Missing Araketa call flags"
    end

    local defs = {}

    for key, pair in pairs(methods) do
        if not api[key] then
            return nil, "Missing Araketa call binding " .. key
        end

        defs[key] = sdk.find_type_definition(pair[1]):get_method(api[key])
    end

    sdk.hook(defs.hit, preHit, postHit)
    sdk.hook(defs.parts, parts, afterParts)
    sdk.hook(defs.limit, limit, result)
    assert(partsResponse.install(nil, reaction))
    installed = true
    return true
end

function guard.on(behavior)
    local holder, character = behavior.holder:get_address(), behavior.character:get_address()
    assert((not holders[holder] or holders[holder] == behavior)
        and (not characters[character] or characters[character] == behavior))
    holders[holder], characters[character] = behavior, behavior
    behavior.callHolder, behavior.callActor = holder, character
    flags.on(behavior, 8)
end

function guard.retire(behavior)
    if behavior.callHolder and holders[behavior.callHolder] == behavior then
        holders[behavior.callHolder] = nil
    end

    if behavior.callActor and characters[behavior.callActor] == behavior then
        characters[behavior.callActor] = nil
    end

    behavior.callHolder, behavior.callActor = nil, nil
end

return guard
