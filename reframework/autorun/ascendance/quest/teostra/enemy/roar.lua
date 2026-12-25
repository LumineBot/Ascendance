local core = require("ascendance.core")
local roar = {}
local active, installed, make_key

local methods = {
    key = { "app.TargetAccessKeyUtil", "makeTargetAccessKey(app.CharacterBase)" },
    hunter = { "app.cHunterActionBase", "get_Chara()" },
    porter = { "app.cPorterActionBase", "get_Chara()" },
    info = { "app.HunterCharacter", "get_DamageInfo()" },
    stock = { "app.PorterCharacter", "get_StockDamage()" },
    attack = { "app.HitInfo", "get_AttackData()" },
    user = { "app.cAttackParamBase", "get_UserData()" },
    index = { "via.physics.RequestSetColliderUserData", "get_RequestSetIndex()" },
    raw = { "app.cPorterStockDamage", "getRawDamageType(app.HitInfo)" },
    duration = { "app.PlayerCommonAction.cDamageEarStartL", "get_DurationTime()" },
    loop = { "app.PorterCommonAction.cDamageEarStartL", "get_LoopTime()" },
}

local api = core.api(methods)
local enemy = core.enum("app.TARGET_ACCESS_KEY.CATEGORY", "ENEMY")
local ear = core.enum("app.HitDef.DAMAGE_TYPE", "EAR")
local large = core.enum("app.HunterDef.DAMAGE_TYPE", "EAR_L")
local rider = core.enum("app.PorterDef.DAMAGE_TYPE", "EAR_L")

local function allowed(state)
    local b = state.b
    return b.running and not b.failure and b.character == state.character and b.allowed()
end

local function match(state, source)
    if not source or source:get_field("Category") ~= enemy then
        return false
    end

    local key = make_key:call(nil, state.character)
    local index = source:get_field("UniqueIndex")
    return index >= 0 and key:get_field("Category") == enemy and key:get_field("UniqueIndex") == index
end

-- cPorterStockDamage saves the preset at 0xbade2a, before the next motion starts.
local function capture(state, args)
    local hit = sdk.to_managed_object(args[3])
    local attack = hit and hit:call(api.attack)
    if not attack or attack:get_field("_DamageType") ~= ear then
        return
    end

    local stock = sdk.to_int64(args[2])
    state.porters[stock] = nil

    if attack:get_type_definition():get_full_name() ~= "app.cAttackParamEm" or not allowed(state)
        or not match(state, attack:get_field("_SelfAccessKey")) then
        return
    end

    local user = attack:call(api.user)
    if user and user:call(api.index) == 0 then
        local frame = thread.get_hook_storage()
        frame.source, frame.porter = state, stock
    end
end

local function raw_pre(args)
    if active then
        core.guard("Teostra roar", capture, active, args)
    end
end

local function raw_post(result)
    local frame = thread.get_hook_storage()
    if active and frame.source == active and sdk.to_int64(result) & 0xffffffff == rider then
        active.porters[frame.porter] = true
    end

    return result
end

local function affected(state, args)
    local action = sdk.to_managed_object(args[2])
    if not action or not allowed(state) then
        return
    end

    local ty = action:get_type_definition()
    if ty:is_a("app.PlayerCommonAction.cDamageEarStartL") then
        local hunter = action:call(api.hunter)
        local info = hunter and hunter:call(api.info)
        if info and info:get_field("_DamageType") == large then
            local source = info:get_field("_AttackerEmInfo")
            return source and match(state, source:get_field("_EmTargetAccessKey"))
        end
    elseif ty:is_a("app.PorterCommonAction.cDamageEarStartL") then
        local porter = action:call(api.porter)
        local stock = porter and porter:call(api.stock)
        return stock and state.porters[stock:get_address()]
    end
end

local function duration_pre(args)
    if active and core.guard("Teostra roar", affected, active, args) then
        thread.get_hook_storage().source = active
    end
end

-- Both getters use 0x71dfdb0. Preset cfae0451 applies before Earplugs scaling.
local function duration_post(result)
    if active and thread.get_hook_storage().source == active then
        return sdk.float_to_ptr(2.0)
    end

    return result
end

function roar.install()
    if installed then
        return true
    end

    for name, pair in pairs(methods) do
        assert(api[name], pair[2])
    end

    assert(enemy and ear and large and rider)
    make_key = assert(sdk.find_type_definition(methods.key[1]):get_method(api.key))
    sdk.hook(sdk.find_type_definition(methods.raw[1]):get_method(api.raw), raw_pre, raw_post)
    sdk.hook(sdk.find_type_definition(methods.duration[1]):get_method(api.duration), duration_pre, duration_post)
    installed = true
    return true
end

function roar.bind(b, character)
    assert(installed and not active and b.character == character)
    active = { b = b, character = character, porters = {} }
    return true
end

function roar.unbind(b)
    if active and active.b == b then
        active = nil
        return true
    end

    return false
end

return roar
