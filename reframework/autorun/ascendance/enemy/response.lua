local core = require("ascendance.core")
local parts = require("ascendance.enemy.part_reactions")
local response = {}
local leases, holders = {}, {}
local installed

local bindings = {
    stock = { "app.cEnemyStockDamage",
        "calcStockDamage(app.cEnemyStockDamage.cCalcDamage, app.cEnemyStockDamage.cPreCalcDamage, app.cEnemyStockDamage.cDamageRate, System.Boolean)" },
    holder = { "app.cEnemyStockDamage", "get_Context()" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
}

local API = core.api(bindings)
local low = core.enum("app.Hit.HIT_RESPONSE", "LOW")
local recoil = core.enum("app.Hit.HIT_RESPONSE", "RECOIL")
local result_type = "app.cEnemyStockDamage.cCalcDamage"

local function begin(args)
    local stock = sdk.to_managed_object(args[2])
    local holder = stock and stock:call(API.holder)
    local actor = holder and holders[holder:get_address()]
    local em = actor and holder:call(API.em)

    if em and em:get_address() == actor.em then
        local saved = thread.get_hook_storage()
        saved.actor = actor
        saved.output = sdk.to_int64(args[3]) & 0x7fffffffffffffff
    end
end

-- Beta 0x89628f selects HitResponseThresholdMR. Base 0x5ff3aa2 copies the result after calcStockDamage.
local function adjust(saved)
    local ptr = sdk.to_valuetype(sdk.to_ptr(saved.output), "System.UInt64"):read_qword(0)
    local hit = ptr ~= 0 and sdk.to_managed_object(sdk.to_ptr(ptr))
    if not hit or not hit:get_type_definition():is_a(result_type) or hit:get_field("HitResponse") ~= low then
        return
    end

    local rate = hit:get_field("RateHitResult")
    if rate >= 0.25 and rate < 0.2800000011920929 then
        hit:set_field("HitResponse", recoil)
    end
end

local function before(args)
    if next(holders) then
        core.guard("enemy hit response", begin, args)
    end
end

local function after(value)
    local saved = thread.get_hook_storage()
    local actor = saved.actor
    if actor and holders[actor.ptr] == actor and saved.output and saved.output ~= 0 then
        core.guard("enemy hit response", adjust, saved)
    end

    return value
end

function response.install()
    if installed then
        return true
    end

    local td = sdk.find_type_definition(result_type)
    if not (API.stock and API.holder and API.em and low and recoil and td and td:get_field("RateHitResult")
        and td:get_field("HitResponse") and thread.get_hook_storage and sdk.to_valuetype) then
        return nil, "enemy hit response unavailable"
    end

    assert(parts.install(holders))
    sdk.hook(sdk.find_type_definition(bindings.stock[1]):get_method(API.stock), before, after)
    installed = true
    return true
end

function response.prepare(ticket)
    if not ticket or leases[ticket] then
        return nil, "hit response owner unavailable"
    end

    local ok, reason = response.install()
    if not ok then
        return nil, reason
    end

    leases[ticket] = { count = 0 }
    return true
end

function response.bind(ticket, holder, ranked)
    local lease = leases[ticket]
    local ptr = holder and holder:get_address()
    local em = lease and ptr and not holders[ptr] and holder:get_type_definition():is_a("app.cEnemyContextHolder")
        and holder:call(API.em)
    if not em then
        return nil, "hit response holder unavailable"
    end

    holders[ptr] = { ptr = ptr, em = em:get_address(), lease = lease, ranked = ranked == true }
    lease.count = lease.count + 1
    return true
end

function response.unbind(ticket, holder)
    local lease = leases[ticket]
    local actor = holder and holders[holder:get_address()]
    if not lease or not actor or actor.lease ~= lease then
        return false
    end

    holders[actor.ptr] = nil
    lease.count = lease.count - 1
    return true
end

function response.cleanup(ticket)
    local lease = leases[ticket]
    if not lease or lease.count ~= 0 then
        return false
    end

    leases[ticket] = nil
    return true
end

return response
