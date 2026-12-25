local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local weapon = require("ascendance.player.wpcommon.weapon")
local fx = require("ascendance.fx")
local sound = require("ascendance.sound")
local status = require("ascendance.player.wpcommon.status")
local power = {}

local API = core.api {
    catalog = { "app.PlayerManager", "get_Catalog()" },
    param = { "app.cPlayerCatalogHolder", "get_Wp06ActionParam()" },
    flag = { "app.HunterCharacter", "checkHunterStatusFlag(app.HunterDef.STATUS_FLAG)" },
    info = { "app.HunterCharacter", "get_HunterInfoHolder()" },
    damage = { "app.HunterCharacter.cHunterInfoHolder", "get_DamageInfo()" },
    reserve = { "app.HunterCharacter", "get_ReserveWeaponHandling()" },
    setup = { "app.cHunterWp06Handling", "doSetup(System.Boolean)" },
    update_reserve = { "app.cHunterWp06Handling", "doUpdateReserve()" },
    react = { "app.cHunterWp06Handling", "powerGuardReactCountAdd(System.Int32)" },
    filter = { "app.cHunterWp06Handling", "updateEffectFilter()" },
    hit = { "app.cHunterWp06Handling", "doOnHit_AttackPre(app.HitInfo, System.Boolean, System.Boolean)" },
    attack = { "app.HitInfo", "get_AttackData()" },
    weapon = { "app.HunterCharacter", "get_Weapon()" },
    object = { "via.Component", "get_GameObject()" },
    effects = { "app.HunterCharacter", "get_HunterEffect()" },
    loop = { "app.cEffectController",
        "playEffectLoop(app.EffectID_Common.ID, System.UInt64, via.GameObject, app.cEffectOverwriteParams)" },
    switch = { "via.effect.script.CreatedEffectContainer", "setExternParameter(System.String, System.Boolean)" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    playing = { "soundlib.SoundContainer", "get_PlayingRequestIdDict()" },
    keys = { "System.Collections.Generic.Dictionary`2<System.UInt32,System.Boolean>", "get_Keys()" },
    count = { "System.Collections.Generic.Dictionary`2.KeyCollection<System.UInt32,System.Boolean>", "get_Count()" },
    copy = { "System.Collections.Generic.Dictionary`2.KeyCollection<System.UInt32,System.Boolean>", "CopyTo(System.UInt32[], System.Int32)" },
    contains = { "System.Collections.Generic.Dictionary`2<System.UInt32,soundlib.SoundManager.RequestInfo>", "ContainsKey(System.UInt32)" },
    request = { "System.Collections.Generic.Dictionary`2<System.UInt32,soundlib.SoundManager.RequestInfo>", "get_Item(System.UInt32)" },
    trigger = { "soundlib.SoundManager.RequestInfo", "get_TriggerId()" },
    event = { "soundlib.SoundManager.RequestInfo", "get_EventId()" },
    emitter = { "soundlib.SoundManager.RequestInfo", "get_GameObjId()" },
    ended = { "soundlib.SoundManager.RequestInfo", "get_PlayEnded()" },
    parameters = { "soundlib.SoundSubManager`1<soundlib.SoundGameParameterManager>", "get_Instance()" },
    set_parameter = { "soundlib.SoundGameParameterManager",
        "setRtpcValue(System.UInt64, System.UInt32, System.Single, System.Boolean, System.Single, System.Boolean)" },
}

local requests = sdk.find_type_definition("soundlib.SoundManager"):get_field("_RequestInfoDict")
local get_manager = sdk.find_type_definition("soundlib.SoundSubManager`1<soundlib.SoundGameParameterManager>"):get_method(API.parameters)
local guard_events = { 1557959117, 3900158128, 2649728651 }

local guard = core.enum("app.HunterDef.STATUS_FLAG", "POWER_GUARD")
local sheathe = core.enum("app.HunterDef.ACTION_ATTR", "WP_OFF")
local draw = kit.set("cWpOn", "cWpFlySpOn", "cWpSlidingOn", "cWpSlidingSpOn")

local guard_effect = {
    core.enum("app.EffectID_Common.ID", "PL_WP06_POWER_GUARD_HIT_1"),
    core.enum("app.EffectID_Common.ID", "PL_WP06_POWER_GUARD_HIT_2"),
    core.enum("app.EffectID_Common.ID", "PL_WP06_POWER_GUARD_HIT_3"),
}

local chain = kit.set("cStrongStab", "cStrongStab_2", "cSuperGuardStart", "cSuperGuardLoop", "cSuperGuardLoop_AfterReaction",
    "cSuperGuardToChargeStab", "cSuperGuardEnd", "cSuperStrongCounterAttack")

local stance = kit.set("cSuperGuardStart", "cSuperGuardLoop", "cSuperGuardLoop_AfterReaction", "cSuperGuardEnd",
    "cGuardReaction_PowerGuard")

local thrust = kit.set("cWpMoveOn", "cWpStepOn", "cStab1", "cStab2", "cStab3", "cStabUp1", "cStabUp2", "cStabUp3",
    "cStrongStab1", "cStrongStab", "cStrongStab_2", "cFullSwing1", "cFullSwing2", "cFullSwing3")

function power.effect(wp, p, name, body)
    local effect = wp.data.effects[name]
    local src = not body and p.hunter:call(API.weapon)
    local object = body and p.hunter:call(core.API.character_object) or src and src:call(API.object)
    if not object or not effect then
        return
    end

    if effect.sound then
        sound.trigger(p.hunter, effect.sound)
    end

    return fx.play {
        parent = object:call(core.API.object_transform),
        kind = body and "body" or "weapon",
        path = effect.path:gsub("^@", ""),
        joint = effect.joint,
        group = effect.group,
        filter_group = true,
        externs = effect.externs,
    }
end

local function end_loop(wp, p, handle, name)
    if not handle then
        return
    end

    fx.stop(handle)
    local id = wp.data.effects[name].stop
    if p and id then
        sound.trigger(p.hunter, id)
    end
end

local function loop(wp, p, handle, name, body)
    if fx.alive(handle) then
        return handle
    end

    handle = power.effect(wp, p, name, body)
    if handle then
        handle.loop = true
    end

    return handle
end

function power.rush(wp, p, active)
    if active and not p.mute_body then
        wp.rush_loop = loop(wp, p, wp.rush_loop, "ADD_BOOST_RUSH_ADD", true)
    elseif wp.rush_loop then
        end_loop(wp, p, wp.rush_loop, "ADD_BOOST_RUSH_ADD")
        wp.rush_loop = nil
    end
end

local function end_stance(wp, p)
    end_loop(wp, p, wp.guard_loop, "ADD_POWER_GUARD_LOOP")
    wp.guard_loop = nil
end

-- cSuperGuardStart / cSuperGuardEnd, ActionTrg1 (0xfcfc10, 0xfe313e).
function power.step(wp, p, s)
    if s.class == "cSuperGuardStart" and wp.fired(p, s, "ActionTrg1") then
        wp.guarding = true
    elseif s.class == "cSuperGuardEnd" and wp.fired(p, s, "ActionTrg1") then
        wp.guarding = false
    end

    if wp.guarding and not p.mute_weapon then
        wp.guard_loop = loop(wp, p, wp.guard_loop, "ADD_POWER_GUARD_LOOP")
    elseif wp.guard_loop then
        end_stance(wp, p)
    end
end

-- Wp06_IsSheathe_Extern applies to the loop's emitter. The impact shares its trigger ID.
local function set_sheathe(request, value)
    local emitter = request:call(API.emitter)
    local manager = get_manager:call(nil)
    if manager and emitter and emitter ~= 0 and emitter ~= -1 and not request:call(API.ended) then
        manager:call(API.set_parameter, emitter, 3404672444, value, false, 0.0, false)
        return true
    end
end

local function restore_sound(b)
    local request = b.quiet
    b.quiet, b.sound_version = nil, nil

    if request then
        set_sheathe(request, 0.0)
    end
end

function power.sound(wp, p)
    local b = wp.buff
    if b.hunter ~= p.hunter:get_address() then
        return
    end

    if not b.hidden then
        restore_sound(b)
        return
    end

    if not (b.glow or b.guard) or b.quiet and not b.quiet:call(API.ended) then
        return
    end

    local object = p.hunter:call(core.API.character_object)
    local container = object and object:call(API.component, sdk.typeof("soundlib.SoundContainer"))
    local playing = container and container:call(API.playing)
    local version = playing and playing:get_field("_version")
    if not playing or version == b.sound_version then
        return
    end

    local live = requests:get_data(nil)
    if not live then
        return
    end

    b.sound_version = version
    local keys = playing:call(API.keys)
    local count = keys:call(API.count)
    if count == 0 then
        return
    end

    local ids = core.new_array("System.UInt32", count)
    keys:call(API.copy, ids, 0)
    local trigger = wp.data.effects[b.effect or "POWER_GUARD_HIT_" .. b.level].sound

    for i = 0, count - 1 do
        local id = ids:get_element(i)
        local request = live:call(API.contains, id) and live:call(API.request, id)
        if request and request:call(API.trigger) == trigger and request:call(API.event) == guard_events[b.level] then
            if set_sheathe(request, 1.0) then
                b.quiet = request
                return
            end

            b.sound_version = nil
        end
    end
end

local function stop(wp, p)
    local b = wp.buff
    if not b then
        return
    end

    if b.quiet or b.sound_version then
        core.guard("Lance sound reset", restore_sound, b)
    end

    if b.guard then
        b.guard:set_field("FinishAllRequest", true)
        b.guard = nil
    end

    end_loop(wp, p, b.glow, b.effect)
    b.glow, b.effect = nil, nil
end

-- changeWeaponFromReserve swaps the handling objects, including Lance to Lance.
local function select_buff(wp, p)
    local b, saved = wp.buff, wp.reserve_buff
    if not (b or saved) then
        return
    end

    local owner, hunter = p.handling:get_address(), p.hunter:get_address()
    if b and b.owner == owner and b.hunter == hunter then
        return
    end

    if saved and saved.hunter ~= hunter then
        saved, wp.reserve_buff = nil, nil
    end

    if not b and (not saved or saved.owner ~= owner) then
        return
    end

    stop(wp, p)
    wp.buff = saved and saved.owner == owner and saved or nil
    local spare = p.hunter:call(API.reserve)
    wp.reserve_buff = b and b.hunter == hunter and spare and b.owner == spare:get_address() and b or nil
end

-- cHunterWp06Handling.powerGuardReactCountAdd (0x5d99800).
function power.add(wp, p, source, charged)
    local param = wp.data.param
    local b = wp.buff or { level = 0, elapsed = -1 }
    b.owner, b.hunter = p.handling:get_address(), p.hunter:get_address()
    wp.buff = b
    local level, max = b.level, param.PowerGuard_MaxReactCount
    local previous = b.spent and 0 or level
    b.spent = false
    b.requested, b.left = source + 1, param.PowerGuardReactCountBuffTime

    local elapsed = b.elapsed

    if not charged or not b.charged or level < max and b.requested >= level then
        stop(wp, p)
    end

    b.charged = charged

    if not charged then
        b.elapsed = math.max(0, elapsed)
    end

    if level == max then
        if source == param.PowerGuard_VersusGuardPower_L then
            b.keep = param.PowerGuardReactCountMaxKeepTime
        end

        return
    end

    if charged then
        if b.requested < level then
            return
        end

        b.level = b.requested
        power.effect(wp, p, "ADD_PARRY_POWER_GUARD_BUFF_LV" .. b.level, true)
    else
        if elapsed < 0 or elapsed > param.PowerGuardReactCountEnableTime and source ~= param.PowerGuard_VersusGuardPower_L then
            b.level = math.max(level, b.requested)
        else
            b.level = level + 1
        end
    end

    if b.level >= max - 1 and (b.level > previous or source == param.PowerGuard_VersusGuardPower_M) then
        b.keep = param.PowerGuardReactCountMaxKeepTime
    end
end

function power.enter(wp, p, s, old)
    select_buff(wp, p)

    if wp.guarding and not stance[s.class] then
        wp.guarding = false
        end_stance(wp, p)
    end

    local b = wp.buff
    if b and (old and old.class == "cSuperStrongCounterAttack" or s.class == "cGuardReaction_Laser") then
        b.spent = true
    end

    if b and draw[s.class] then
        b.draw_delay = wp.data.param.PowerGuardBuffDisableSheatheOffTime
    elseif b and old and old.class == "cWpOn" and s.name == "cBoostAction" then
        b.draw_delay = nil
    end

    if s.name then
        return
    end

    s.thrust = thrust[s.class]
    s.power_combo = chain[s.class] and old and old.power_combo

    if s.class == "cGuardReaction_Block" and p.hunter:call(API.flag, guard) then
        s.power_combo = true
        local info = p.hunter:call(API.info):call(API.damage)
        -- cGuardReaction_Block.doEnter (0x5f39d27, 0x5f39ee9).
        local value = info and info:get_field("_IsActive") and info:get_field("_VersusGuardPower") or 0
        local param = wp.data.param
        local size = value >= 50 and "L" or value >= 40 and value <= 49 and "M" or "S"
        power.add(wp, p, param["PowerGuard_VersusGuardPower_" .. size], false)
    elseif s.class == "cSuperGuardStart" and not s.power_combo and wp.buff then
        wp.buff.elapsed = -1
    end
end

local function parameters(wp)
    local manager = sdk.get_managed_singleton("app.PlayerManager")
    local catalog = manager and manager:call(API.catalog)
    local param = catalog and catalog:call(API.param)
    if param then
        wp.power_params = { changes = {} }

        for _, size in ipairs({ "S", "M", "L" }) do
            local key = "PowerGuardDamageReduceRate_" .. size
            wp.replace(wp.power_params, param, "_" .. key, wp.data.param[key])
        end
    end
end

-- callPowerGuardEffect (0x2e3950) keeps IsSheathe set through the start of the draw.
local function visibility(b, p)
    if b.draw_delay then
        b.draw_delay = b.draw_delay - (p.seconds or 0)
        if b.draw_delay <= 0 then
            b.draw_delay = nil
        end
    end

    local action = p.hunter:call(core.API.base_controller):call(core.API.action_object)

    if not p.hunter:call(core.API.weapon_on)
        or action and action:get_type_definition():is_a("app.cHunterActionBase") and action:call(core.API.is_attr, sheathe) then
        b.hidden = true
    elseif not b.draw_delay then
        b.hidden = false
    end
end

local function update_effect(wp, p, b)
    visibility(b, p)

    -- The base game shares _EffectContainer with Charge Counter.
    if p.handling:get_field("_PowerGuardMaxReactCountEffect") ~= 0 then
        p.handling:set_field("_PowerGuardMaxReactCountEffect", 0)
    end

    if p.mute_body or b.charged and p.mute_weapon then
        stop(wp, p)
        return
    end

    if not b.charged then
        local effects = p.hunter:call(API.effects)
        local controller = effects and effects:get_field("_Controller")
        b.guard = controller and controller:call(API.loop, guard_effect[b.level], 0, nil, nil)
        if b.guard then
            b.guard:call(API.switch, "IsSheathe", b.hidden == true)
        end

        return
    end

    b.effect = "ADD_PARRY_POWER_GUARD_BUFF_LOOP_LV" .. b.level
    b.glow = loop(wp, p, b.glow, b.effect)
    fx.switch(b.glow, "IsSheathe", b.hidden == true)
end

-- updatePowerGuardReactCountBuffTimer (0x2e26c0). Only the buff timer scales in reserve.
local function tick(wp, p, b, rate)
    local param = wp.data.param
    local dt = p.clock or 0
    b.left = b.left - dt * rate
    if b.left <= 0 then
        return false
    end

    if b.keep then
        b.keep = b.keep - dt
        if b.keep <= 0 then
            b.keep = nil

            -- 0x2e2894 tests the current count. Hits still read _LatestPowerGuardMaxReactCount.
            if not b.spent then
                if b == wp.buff then
                    stop(wp, p)
                end

                b.level = math.min(b.level - 1, b.requested)
                b.charged = true

                if b.level >= param.PowerGuard_MaxReactCount - 1 then
                    b.keep = param.PowerGuardReactCountMaxKeepTime
                end
            end
        end
    end

    if b.elapsed >= 0 then
        b.elapsed = b.elapsed + dt
    end

    return true
end

function power.update(wp, p, s)
    if not wp.power_params then
        parameters(wp)
    end

    local active = s.thrust and p.drawn and (s.boosted or boost.active)
    wp.filters[10], wp.filters[42] = active, active

    if active then
        boost.hold(100)
        kit.filter(p, 10)
    end

    select_buff(wp, p)
    local b = wp.buff
    wp.filters[36], wp.filters[37], wp.filters[38] = false, false, false
    wp.filters[43], wp.filters[44], wp.filters[45] = false, false, false

    if not b then
        return
    end

    if not tick(wp, p, b, 1) then
        stop(wp, p)
        wp.buff = nil
        return
    end

    if not b.spent and p.drawn then
        wp.filters[35 + b.level] = true

        if s.power_combo then
            wp.filters[42 + b.level] = true
            kit.filter(p, 10 + b.level, 1)
        end
    end

    update_effect(wp, p, b)
end

-- The base game applies the immediate counter multiplier in doOnHit_AttackPre (0x75a22b3).
local function attack(wp, p, info)
    local s, param, b = wp.state, wp.data.param, wp.buff
    local native = p.handling:get_field("_PowerGuardMaxReactCount")
    local combo = param.PowerGuard_ReactCountComboBuffRate
    local rates = s.power_combo and combo or param.PowerGuard_ReactCountBuffRate
    local rate = (b and rates[b.level] or 1) / (combo[native] or 1)

    if s.thrust and p.drawn and (s.boosted or boost.active) then
        rate = rate * param.BoostStingerBuffAttackRate
    end

    if s.boost_rush or boost.active and p.handling:get_field("_RushLevel") == 1 then
        rate = rate * param.BoostRushAttackRate
    end

    if rate ~= 1 or s.boost_rush then
        local hit = info:call(API.attack)
        if hit and hit:get_type_definition():is_a("app.cAttackParamPl") then
            hit:set_field("_Attack", hit:get_field("_Attack") * rate)

            if s.boost_rush then
                hit:set_field("_IgnoreRecoil", true)
            end
        end
    end
end

-- The base game's updateEffectFilter (0x75a3189) selects one of 11-0 through 11-3.
local function guard_filter(p, b, storage)
    local count = p.handling:get_field("_PowerGuardMaxReactCount")
    local current = b.spent and 0 or b.level
    if current ~= count then
        storage.owner, storage.count = p.handling, count
        p.handling:set_field("_PowerGuardMaxReactCount", current)
    end
end

local function restore_filter(storage)
    storage.owner:set_field("_PowerGuardMaxReactCount", storage.count)
    storage.owner, storage.count = nil, nil
end

function power.install(wp)
    -- 0x2e279b reads the current count, including zero after a counter.
    status.install(wp, function(p, show)
        local b = wp.buff
        if b and b.left and b.owner == p.handling:get_address() and b.hunter == p.hunter:get_address() then
            local level = b.spent and 0 or b.level
            show(level == 3 and 115 or level == 2 and 114 or 113, b.left, wp.data.param.PowerGuardReactCountBuffTime)
        end
    end)

    local handling = sdk.find_type_definition(wp.owner)
    sdk.hook(handling:get_method(API.setup), function(args)
        local owner = sdk.to_int64(args[2])
        if wp.reserve_buff and wp.reserve_buff.owner == owner then
            wp.reserve_buff = nil
        end

        if wp.buff and wp.buff.owner == owner then
            core.guard("Power Guard reset", stop, wp, core.player)
            wp.buff = nil
        end
    end)

    sdk.hook(handling:get_method(API.update_reserve), function(args)
        local b = wp.reserve_buff
        if b and b.owner == sdk.to_int64(args[2]) then
            local p = core.player
            if not p or not core.cfg.enabled or b.hunter ~= p.hunter:get_address()
                or not core.guard("Power Guard reserve", tick, wp, p, b, wp.data.param.PowerGuardReactCountBuffReserveTimerRate) then
                wp.reserve_buff = nil
            end
        end
    end)

    sdk.hook(handling:get_method(API.react), function(args)
        local p = wp.player()
        if p and wp.ready and core.same(p.handling, sdk.to_managed_object(args[2])) then
            if wp.state and wp.state.class == "cGuardReaction_PowerGuard" then
                wp.state.power_combo = true
            end

            core.guard("power guard", power.add, wp, p, sdk.to_int64(args[3]), false)
        end
    end)

    sdk.hook(handling:get_method(API.filter), function(args)
        local p = wp.buff and wp.player()
        if p and wp.ready and core.same(p.handling, sdk.to_managed_object(args[2])) then
            core.guard("power guard filter", guard_filter, p, wp.buff, thread.get_hook_storage())
        end
    end, function(retval)

        local storage = thread.get_hook_storage()
        if storage.owner then
            core.guard("power guard filter", restore_filter, storage)
        end

        return retval
    end)

    sdk.hook(handling:get_method(API.hit), function(args)
        local p = wp.player()
        if p and wp.ready and wp.state and core.same(p.handling, sdk.to_managed_object(args[2])) then
            core.guard("lance damage", attack, wp, p, sdk.to_managed_object(args[3]))
        end
    end)
end

function power.reset(wp, p)
    power.rush(wp, p, false)
    status.reset()
    wp.guarding = false
    end_stance(wp, p)

    if p and p.handling and core.cfg.enabled then
        select_buff(wp, p)
    else
        wp.reserve_buff = nil
    end

    stop(wp, p)
    weapon.restore(wp.power_params)
    wp.power_params, wp.buff = nil, nil
end

return power
