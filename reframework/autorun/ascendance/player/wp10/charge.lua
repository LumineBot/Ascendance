local core = require("ascendance.core")
local boost = require("ascendance.player.common.boost")
local fx = require("ascendance.fx")
local sound = require("ascendance.sound")
local data = require("ascendance.data.wp10")
local param = data.param
local follow = param.FollowUp
local charge = {}

local API = core.api {
    update = { "app.cHunterWp10Handling", "updateCharge(System.Int32)" },
    effect = { "app.cHunterWp10Handling", "updateChargeEffect()" },
    timer = { "app.cHunterWp10Handling", "updateExtractTimer(System.Boolean)" },
    secondary = { "app.HunterCharacter", "get_ReserveWeaponHandling()" },
    prolong = { "app.cHunterSkill", "getSkillPowerProlongeTimeRate(app.WeaponDef.TYPE)" },
    collect = { "app.cHunterWp10Handling", "getExtract(app.Wp10Def.EXTRACT_TYPE)" },
    clear = { "app.cHunterWp10Handling", "forceEndTrippleUp()" },
    reset = { "app.cHunterWp10Handling", "reset()" },
    set = { "app.cValueHolderF", "set(System.Single, System.Boolean)" },
    value = { "app.cValueHolderF", "get_Value()" },
    level = { "app.cHunterWp10Handling", "get_ChargeLv()" },
    timer_value = { "app.cHunterWp10Handling", "get_ChargeTimer()" },
    flag = { "app.HunterCharacter", "checkWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    direct = { "app.cHunterWp10Handling", "set_DirectChargeAttackEnableLv(System.Int32)" },
    attack = { "app.cHunterWp10Handling", "doOnHit_AttackPre(app.HitInfo, System.Boolean, System.Boolean)" },
    valid = { "app.cHunterWp10Handling", "isSkill_048_ValidAttack(app.HitInfo, System.Boolean)" },
    hit = { "app.HitInfo", "get_AttackData()" },
    weapon = { "app.HunterCharacter", "get_Weapon()" },
    object = { "via.Component", "get_GameObject()" },
}

local red = core.enum("app.Wp10Def.EXTRACT_TYPE", "RED")
local can_charge = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP10_ENABLE_CHARGE")

local function canceled(p)
    return core.command(p, "DODGE") or core.command(p, "ATTACK_SP_02")
end

-- cWp10Attack01InputType.executeNormal (0xbb7eb6). ONCE waits for release while charging is enabled.
function charge.once(wp, p, state, cancel, aerial)
    local parts = wp.parts
    local flag = aerial and "AIR_ATTACK" or "ATTACK_01_COMBO"
    local pre, open = parts.pre_open(p, cancel, flag), parts.open(p, cancel, flag)
    local pressed = parts.taken(p, "ATTACK_01", pre, open)

    if canceled(p) or core.command(p, "ATTACK_00_01") or not (pre or open or pressed) then
        state.circle = nil
        return false
    end

    if pressed then
        state.circle = true
    end

    if not state.circle or not (open or pressed) then
        return false
    end

    if p.hunter:call(API.flag, can_charge) then
        if core.keep(p, "KEEP_ATTACK_01") then
            return false
        end

        local threshold = aerial and param.AirChargePressTime or param.ChargePressTime
        if wp.red(p) and p.handling:call(API.timer_value) >= threshold and parts.open(p, cancel, "CHARGE") then
            state.circle = nil
            return false
        end
    end

    state.circle = nil
    return true
end

function charge.unbuffer(state)
    if state and state.charged then
        state.charged:set_field("IsChargePreSucess", false)
        state.charged = nil
    end
end

-- updatePreChargeSuccess (0xbb84d0). updateCharge reads IsChargePreSucess before clearing the timer.
function charge.released(p, state, open, duration)
    if not p.hunter:call(API.flag, can_charge) or core.keep(p, "KEEP_ATTACK_01") or canceled(p) then
        charge.unbuffer(state)
    elseif p.handling:call(API.timer_value) >= duration then
        state.charged = p.handling

        if not open then
            p.handling:set_field("IsChargePreSucess", true)
        end
    end

    if open and state.charged then
        state.circle = nil
        return true
    end
end

local function extract_timers(hand)
    local timers = hand:get_field("ExtractTimer")
    return timers:get_element(0), timers:get_element(1), timers:get_element(2), hand:get_field("TrippleUpTimer")
end

-- doUpdateReserve (0x7216ef3) ticks the same handling's countdown after a weapon swap.
local countdowns = {}

function charge.countdown(p)
    local timer = countdowns[p.handling:get_address()]
    if timer and timer.owner == p.hunter:get_address() then
        return timer.left
    end
end

local function equipped(p, id, timer)
    if not p or timer.owner ~= p.hunter:get_address() then
        return false
    end

    local secondary = p.hunter:call(API.secondary)
    if secondary and id == secondary:get_address() then
        return true
    end

    local active = p.hunter:call(core.API.handling)
    return active and id == active:get_address()
end

local function prune(p)
    for id, timer in pairs(countdowns) do
        if not equipped(p, id, timer) then
            countdowns[id] = nil
        end
    end
end

-- setReserveConsumeRed (0x1300690). During triple up, the other two timers resume after red runs out.
local function reserve(wp, p)
    if charge.countdown(p) then
        return
    end

    prune(p)
    local r, w, o, all = extract_timers(p.handling)
    local duration = param.BatonJHoldAttackConsumeTimerRed
    local triple = wp.triple(p)
    local floor = triple and math.max(duration, all:call(API.value)) or duration
    r:call(API.set, duration, false)

    if param.BatonJHoldAttackFloorExtractValue then
        for _, timer in ipairs({ w, o }) do
            local left = timer:call(API.value)
            if left > 0 then
                timer:call(API.set, triple and floor or math.max(left, duration), false)
            end
        end
    end

    if triple then
        all:call(API.set, duration, false)
    end

    countdowns[p.handling:get_address()] = { owner = p.hunter:get_address(), left = duration }
end

local function before_timer(wp, p, args)
    local id = p.handling:get_address()
    local timer = countdowns[id]
    if not timer or timer.owner ~= p.hunter:get_address() then
        return
    end

    local r, w, o, all = extract_timers(p.handling)
    local was = wp.triple(p) and all or r
    local remaining = was:call(API.value)
    if remaining <= 0 or remaining > timer.left then
        countdowns[id] = nil
        return
    end

    local white, orange = w:call(API.value), o:call(API.value)
    local reserve = sdk.to_int64(args[3]) & 1 ~= 0

    return function()
        local left = was:call(API.value)
        if left > 0 then
            timer.left = left
            return
        end

        countdowns[id] = nil

        if not reserve then
            wp.red_expired = id
        end

        -- updateExtractTimer (0x130064b) consumes both colors before the final frame's normal drain.
        local elapsed = param.BatonJHoldAttackConsumeTimerRed

        if was == all then
            local prolong = p.hunter:call(core.API.skill):call(API.prolong, wp.type)
            elapsed = elapsed + p.handling:call(core.API.elapsed) * (reserve and param.ExtractReduceReserveRate or 1) / prolong
        else
            white, orange = w:call(API.value), o:call(API.value)
        end

        w:call(API.set, math.max(0, white - elapsed), false)
        o:call(API.set, math.max(0, orange - elapsed), false)
    end
end

-- updateExtractEffect (0x93f105), PL_WP10_ADD_HAS_RED_BATON_J_HOLD_ATTACK.
function charge.glow(wp, p)
    local id, remaining = p.handling:get_address(), charge.countdown(p)
    if (not remaining or wp.red_source ~= id) and wp.red_effect then
        fx.stop(wp.red_effect)
        wp.red_effect = nil
    end

    if wp.red_expired ~= id then
        wp.red_expired = nil
    end

    if not remaining and not wp.red_expired then
        return
    end

    local weapon = p.hunter:call(API.weapon)
    local object = weapon and weapon:call(API.object)
    if not object then
        return
    end

    local parent = object:call(core.API.object_transform)

    if wp.red_expired then
        local ending = data.effects.rise_end
        wp.red_expired = nil

        if fx.play { path = ending.path, group = ending.group, filter_group = true, parent = parent, kind = "weapon" } then
            sound.trigger(p.hunter, ending.sound)
        end
    end

    if remaining then
        local effect = data.effects.rise
        local amount = remaining / param.BatonJHoldAttackConsumeTimerRed

        if not fx.alive(wp.red_effect) then
            wp.red_source = id

            wp.red_effect = fx.play { path = effect.path, parent = parent, group = effect.group, filter_group = true, kind = "weapon",
                externs = { { name = "ExtractAmount", type = 2, value = amount, bool = true, color = 0xffffffff } } }
        else
            fx.set_value(wp.red_effect, "ExtractAmount", amount)
        end
    end
end

local function collect(wp, p, args)
    if charge.countdown(p) and (sdk.to_int64(args[3]) & 0xffffffff) == red then
        local r = extract_timers(p.handling)
        r:call(API.set, 0, false)
        countdowns[p.handling:get_address()] = nil
    end
end

function charge.rise(wp, p, state)
    local hand, time = p.handling, state.charge_time
    local direct = time < follow.ChargePressTime
    local level = time >= follow.ChargePressTime2 and 2 or direct and state.previous_charge > 0 and 2 or 1
    hand:set_field("IsChargePreSucess", false)
    hand:set_field("ChargeAttackLv", level)
    hand:set_field("IsDirectChargeAttack", direct)
    hand:set_field("IsOnceReleaseCharge", false)
    reserve(wp, p)
end

-- cHunterWp10Handling.updateCharge (0xbb3b40) carries the reached level between charge modes.
local function update(wp, p)
    local s, hand = wp.state, p.handling
    local add = s and not s.name and s.category == 2 and (s.index == 21 or s.index == 22 or s.index == 50) or false
    if add and not wp.follow_charge and wp.red(p) and hand:get_field("_ChargeTimer") > 0 then
        local level = hand:call(API.level)
        hand:set_field("_ChargeTimer", level == 2 and follow.ChargePressTime2 or level == 1 and follow.ChargePressTime or 0)
    end

    wp.follow_charge = add

    if wp.step_bonus and wp.red(p) then
        return function()
            if hand:get_field("_IsAirCharge") then
                hand:call(API.direct, 2)
            end
        end
    end
end

local function scaled(value, low, high)
    if value <= follow.ChargePressTime then
        return value * low / follow.ChargePressTime
    end

    return low + (value - follow.ChargePressTime) * (high - low) / (follow.ChargePressTime2 - follow.ChargePressTime)
end

local function effect(wp, p)
    if not wp.follow_charge then
        return
    end

    local hand = p.handling
    local aerial = hand:get_field("_IsAirCharge")
    local one = aerial and param.AirChargePressTime or param.ChargePressTime
    local two = aerial and param.AirChargePressTime2 or param.ChargePressTime2
    local time, prior = hand:get_field("_ChargeTimer"), hand:get_field("_PreChargeTimer")
    hand:set_field("_ChargeTimer", scaled(time, one, two))
    hand:set_field("_PreChargeTimer", scaled(prior, one, two))

    return function()
        hand:set_field("_ChargeTimer", time)
        hand:set_field("_PreChargeTimer", time)
    end
end

local function attack_data(args)
    local info = sdk.to_managed_object(args[3])
    local hit = info and info:call(API.hit)
    if hit and hit:get_type_definition():is_a("app.cAttackParamPl") then
        return hit, hit:get_field("_GeneralValue1")
    end
end

local function valid(wp, p, args)
    local _, mark = attack_data(args)
    if mark == 12 and not p.handling:get_field("IsDirectChargeAttack") then
        return function() return sdk.to_ptr(1) end
    end
end

-- doOnHit_AttackPre (0x601b360). _GeneralValue1 12 is the leap, 7 and 9 are dive hits.
local function attack(wp, p, args)
    local hit, mark = attack_data(args)
    if mark ~= 7 and mark ~= 9 and mark ~= 10 and mark ~= 11 and mark ~= 12 then
        return
    end

    local rate = 1

    if mark == 12 then
        local level = p.handling:get_field("ChargeAttackLv")
        rate = follow[(boost.active and "BoostCharge" or "Charge") .. level .. "AttackRate"] or 1
    end

    local step = p.handling:get_field("_EmStepCount")
    local count = wp.step_bonus and 2 or math.min(2, step)
    local kind = (mark == 10 or mark == 11) and "Jump" or "Dive"

    if count > 0 then
        rate = rate * param[(boost.active and "Boost" or "") .. "EnemyStep" .. kind .. "AttackRate" .. count]
    end

    if step > 0 and mark ~= 12 then
        rate = rate / param["EnemyStep" .. kind .. "AttackRate" .. math.min(2, step)]
    end

    if rate ~= 1 then
        return function()
            hit:set_field("_Attack", hit:get_field("_Attack") * rate)
        end
    end
end

function charge.leave(wp)
    charge.unbuffer(wp.state)
    fx.stop(wp.red_effect)
    wp.red_source, wp.follow_charge, wp.red_effect, wp.red_expired = nil, nil, nil, nil
    prune(core.cfg.enabled and core.player)
end

local function reset(wp, p)
    countdowns[p.handling:get_address()] = nil

    if p == wp.player() then
        charge.leave(wp)
    end
end

local function other_handling(wp, fn, args, hand)
    local id = hand:get_address()
    local timer = countdowns[id]
    if not timer then
        return
    end

    local p = core.cfg.enabled and core.player
    if not equipped(p, id, timer) then
        countdowns[id] = nil
        return
    end

    return fn(wp, { hunter = p.hunter, handling = hand }, args)
end

function charge.install(wp)
    local td = sdk.find_type_definition("app.cHunterWp10Handling")

    local function hook(method, fn, extract)
        if not method then
            return
        end

        sdk.hook(td:get_method(method), function(args)
            local p = wp.player()
            local hand = (p or extract and next(countdowns)) and sdk.to_managed_object(args[2])

            if p and core.same(p.handling, hand) then
                thread.get_hook_storage().after = core.guard("glaive charge", fn, wp, p, args)
            elseif extract and hand then
                thread.get_hook_storage().after = core.guard("glaive extract", other_handling, wp, fn, args, hand)
            end
        end, function(retval)

            local after = thread.get_hook_storage().after
            if after then
                retval = core.guard("glaive charge", after) or retval
            end

            return retval
        end)
    end

    hook(API.update, update)
    hook(API.effect, effect)
    hook(API.timer, before_timer, true)
    hook(API.collect, collect, true)
    hook(API.clear, reset, true)
    hook(API.reset, reset, true)
    hook(API.attack, attack)
    hook(API.valid, valid)
end

return charge
