local core = require("ascendance.core")
local kit = require("ascendance.kit")
local motions = require("ascendance.motions")
local fx = require("ascendance.fx")
local sound = require("ascendance.sound")
local shell = require("ascendance.player.wpcommon.shell")
local compress = require("ascendance.player.wpgun.compress")
local support = require("ascendance.player.wpgun.support")
local mode = require("ascendance.player.wpgun.mode")
local bowgun = {}

local API = core.api {
    heavy_draw = { "app.Wp12Action.cWpOn", "doEnter()" },
    light_draw = { "app.Wp13Action.cWpOn", "doEnter()" },
    hunter = { "app.cHunterActionBase", "get_Chara()" },
    layer = { "app.cPlayerBTableCommandWork", "get_ActionLayer()" },
    judge = { "app.btable.PlCommand.cWpGunShootJudge",
        "judge(app.cPlayerBTableCommandWork, app.btable.PlCommand.cOptionArg)" },
    fire = { "app.cHunterWpGunHandling", "shootShell(via.vec3, System.Boolean, System.Int32, System.Boolean, System.Nullable`1<via.vec3>, System.Boolean)" },
    effects = { "app.cHunterWpGunHandling", "callEffectSkillAssaultShotForceShot()" },
    faint = { "app.cHunterWpGunHandling", "resetDie()" },
    selected = { "app.cHunterWpGunHandling", "get_ShellType()" },
    index = { "app.cHunterWpGunHandling", "getShootShellIndex(app.WeaponGunDef.SHELL_TYPE)" },
    save = { "app.cHunterWpGunHandling", "saveActionShellType(app.AppActionDef.LAYER)" },
    clear = { "app.cHunterWpGunHandling", "clearActionShellType(app.AppActionDef.LAYER)" },
    available = { "app.cHunterWpGunHandling", "checkCurrentAmmoToShoot()" },
    energy = { "app.cHunterWp12Handling", "get_IsEnergyMode()" },
    rapid = { "app.cHunterWp13Handling", "get_IsRapidShotBoost()" },
    gauge = { "app.cHunterWp13Handling", "get_IsRapidShotBoostGauge()" },
    gun = { "app.HunterCharacter", "get_Weapon()" },
    blocked = { "app.HunterCharacter", "checkWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    flag = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    command = { "app.HunterCharacter", "onHunterBTableCommandFlag(app.HunterDef.BTABLE_COMMAND_FLAG)" },
    give_up = { "app.HunterCharacter", "requestGiveUpRidePorter()" },
    riding = { "app.HunterCharacter", "get_IsPorterRiding()" },
    porter = { "app.HunterCharacter", "get_PorterComm()" },
    slow = { "app.mcPorterCommunicator", "requestMovingBreak(app.PorterDef.MOVING_SLOW_DOWN_TYPE, System.Boolean)" },
    speed = { "app.cHunterSkill", "getSkillConcentrationChargeTimeSpeedRate()" },
    object = { "via.Component", "get_GameObject()" },
    level = { "app.mcShellPlGun", "get_ShellLevel()" },
    before = { "app.cShellminiParamPlGun", "get_BeforeCriticalAttackRate()" },
    critical = { "app.cShellminiParamPlGun", "get_CriticalAttackRate()" },
    after = { "app.cShellminiParamPlGun", "get_AfterCriticalAttackRate()" },
    lv2 = { "app.cShellminiParamPlGun", "get_Lv2AttackRate()" },
    lv3 = { "app.cShellminiParamPlGun", "get_Lv3AttackRate()" },
}

local heavy = core.enum("app.WeaponDef.TYPE", "HEAVY_BOWGUN")
local ammo = core.enum("app.WeaponGunDef.SHELL_TYPE", "DRAGON")
local base = core.enum("app.AppActionDef.LAYER", "BASE")
local sub = core.enum("app.AppActionDef.LAYER", "SUB")
local disable = core.enum("app.WeaponDef.CONTINUE_FLAG", "WPGUN_DISABLE_SHOOT")
local aim_sub = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "WP_AIM_SUB_ACTION")
local slow = core.enum("app.PorterDef.MOVING_SLOW_DOWN_TYPE", "BOW_GUN_ON_AIM")
local no_call = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_PORTER_CALL")
local no_ride = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_PORTER_RIDE")
local trigger = { core.enum("app.PlayerCommand.TYPE", "ATTACK_SP"), core.enum("app.PlayerCommand.TYPE", "ATTACK_SP_SUB") }
local force_dodge = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP13_CAN_FORCE_DODGE")
local owners = {}
local before = core.enum("app.Hit.HIT_TIMING", "JUST_BEFORE")
local after = core.enum("app.Hit.HIT_TIMING", "JUST_AFTER")
local timing_max = core.enum("app.Hit.HIT_TIMING", "MAX")
local level2 = core.enum("app.BowgunShellLv.SHELL_LV", "SL_001")
local level3 = core.enum("app.BowgunShellLv.SHELL_LV", "SL_002")

local function selected(p, wp)
    if p.handling:call(API.selected) ~= ammo then
        return false
    end

    return p.weapon ~= heavy or not (p.handling:call(API.energy) or wp.magazine and wp.magazine.loaded > 0)
end

local function stop(wp, p)
    local d = wp.dragon
    if not d then
        return
    end

    wp.dragon = nil

    if d.effect then
        fx.stop(d.effect)
    end

    if d.sound then
        sound.trigger(d.hunter, wp.data.effects.ADD_DRAGON_CHARGE.stop)
    end

    if p and p.motion and core.same(p.handling, d.handling) then
        motions.sub_end(p, d.slot, d.bank, d.upper)

        if d.riding then
            motions.sub_end(p, 2, 21, d.body, true)
        else
            motions.sub_end(p, 1, d.bank, d.upper - 1)
        end

        d.handling:call(API.clear, sub)
    end
end

bowgun.stop_charge = stop

-- wp12_00_mct uses a shorter fade to empty than wp13_00_mct and both wp*_tree_mct files.
local ride_upper = { start = 0, frames = 10, mode = 1, curve = 0, to_empty = 10 }
local ride_tree = { start = 0, frames = 10, mode = 1, curve = 0, to_empty = 20 }

local function play(wp, p, d, loop)
    d.loop = loop
    d.upper = d.first + (loop and 2 or 0)

    -- cPorterRideDragonCharge (0x6d1541a, 0x6d154fc). Only the upper layer uses _BlendRateMoveSpeed_Ride.
    if d.riding then
        d.body = loop and 17 or 16

        return motions.set_sub(p, 1, d.bank, d.upper, {
            speed = 3.0, moving = 1.0, observe = true, loop = loop, connect = p.weapon == heavy and ride_upper or ride_tree,
        }) and motions.set_sub(p, 2, 21, d.body, {
            speed = 1.0, moving = 1.0, observe = true, loop = loop, add = true, connect = ride_tree,
        })
    end

    local connect = wp.data.sub_connect or {}

    return motions.set_sub(p, 0, d.bank, d.upper, {
        speed = 1.0, moving = 1.0, observe = true, loop = loop, connect = connect[d.upper],
    }) and motions.set_sub(p, 1, d.bank, d.upper - 1, {
        speed = 1.0, moving = 0.0, observe = true, loop = loop, connect = connect[d.upper - 1],
    })
end

local function charging(wp, p, d)
    local params = wp.data.param.GunCommonParam02
    local skill = p.hunter:call(core.API.skill)
    local rate = skill and skill:call(API.speed) or 1.0
    d.elapsed = math.min(params.DragonChargetime, d.elapsed + (p.seconds or 0) * rate)
    d.full = d.elapsed >= params.DragonChargetime

    local effect = wp.data.effects.ADD_DRAGON_CHARGE
    if effect and not d.effect then
        local gun = p.hunter:call(API.gun)
        local object = gun and gun:call(API.object)
        if object then
            d.effect = fx.play {
                parent = object:call(core.API.object_transform),
                path = effect.path,
                joint = effect.joint,
                externs = effect.externs,
                kind = "weapon",
            }
        end
    end

    if effect and effect.sound and d.sound == nil and not p.mute_weapon then
        d.sound = sound.loop(d.hunter, effect.sound) or false
    end

    local value = d.elapsed / params.DragonChargetime

    if d.effect then
        fx.set_value(d.effect, "Charge", value)
    end

    if d.sound then
        sound.loop_value(d.sound, effect.rtpc, value)
    end
end

function bowgun.charge_tick(wp, p, s, d)
    if not d.loop and motions.sub_over(p, d.slot, d.bank, d.upper) then
        if not play(wp, p, d, true) then
            stop(wp, p)
            return
        end

        d.active = true
    end

    local layer = motions.sub_layer(p, d.slot)
    if layer and layer:call(core.API.layer_bank) == d.bank and layer:call(core.API.layer_motion) == d.upper then
        if not d.active and not d.riding then
            local entry = wp.data.motions[d.upper]
            local keys = entry.trigger and entry.trigger.ActionTrg1
            d.active = keys and layer:call(core.API.layer_frame) >= keys[1]
        end
    elseif not d.riding and s.class == "cFall" and d.active then
        if not play(wp, p, d, true) then
            stop(wp, p)
            return
        end
    elseif not d.action and d.born ~= kit.frame then
        stop(wp, p)
        return
    end

    -- cDragonChargeStart.doUpdate, 0x665f8df.
    if not d.riding then
        p.hunter:call(API.command, aim_sub)

        if p.weapon ~= heavy then
            p.hunter:call(wp.api.flag, force_dodge)
        end

        p.hunter:call(API.flag, no_call)
        p.hunter:call(API.flag, no_ride)
    else
        local porter = p.hunter:call(API.porter)
        if porter then
            porter:call(API.slow, slow, true)
        end
    end

    if d.active then
        charging(wp, p, d)
    end
end

function bowgun.step(wp, p, s)
    local d = wp.dragon
    if d and not d.action then
        bowgun.charge_tick(wp, p, s, d)
    end
end

function bowgun.fire(wp, p, d, falling)
    if not d.action then
        stop(wp, p)
    end

    if falling and not d.riding then
        local id = wp.data.actions.cShootHighFly

        if core.request_action(p.hunter, id[1], id[2]) then
            stop(wp, p)
            p.handling:call(API.save, base)
            wp.dragon_fired = d.full and { frame = kit.frame, id = id[2], airborne = true } or nil
            return true
        end

        return
    end

    local name

    if d.riding then
        name = "PORTER_RIDE_SHOOT_HEAVY"
    elseif p.weapon ~= heavy and p.handling:call(API.rapid) and p.handling:call(API.gauge) then
        name = d.full and "SHOOT_TRIPLE_HIGH" or "SHOOT_TRIPLE"
    else
        name = d.full and "SHOOT_HIGH" or "SHOOT_MIDDLE"
    end

    local set = p.weapon == heavy and "app.Wp12SubAction.SetID" or "app.Wp13SubAction.SetID"
    if core.request_sub(p.hunter, set, name) then
        stop(wp, p)
        p.handling:call(API.save, sub)
        wp.dragon_fired = d.full and { frame = kit.frame, id = core.enum(set, name):get_field("_Index") } or nil
        return true
    end
end

-- cShootBase 0x7ecde9, cShootRapidBase 0xb4238f. The charge lasts through the last pellet.
function bowgun.update_shot(wp, p)
    local shot = wp.dragon_fired
    if shot and shot.frame ~= kit.frame then
        local category, index = core.live_action(p.hunter, not shot.airborne)
        if category ~= 2 or index ~= shot.id then
            wp.dragon_fired = nil
        end
    end
end

function bowgun.start_charge(wp, p, riding, action)
    local hbg = p.weapon == heavy

    local d = {
        born = kit.frame,
        hunter = p.hunter,
        handling = p.handling,
        action = action,
        first = riding and (hbg and 549 or 547) or (hbg and 41 or 91),
        bank = riding and wp.data.main_bank or wp.data.bank,
        riding = riding,
        slot = riding and 1 or 0,
        elapsed = 0,
    }

    wp.dragon = d

    if not riding then
        p.hunter:call(API.give_up)
    end

    p.handling:call(API.save, sub)

    if not play(wp, p, d, false) then
        stop(wp, p)
        return
    end

    if not action then
        kit.take_out(p, trigger)
    end

    return true
end

function bowgun.can_charge(p)
    if p.hunter:call(API.blocked, disable) then
        return false
    end

    -- cWpGunCanDragonCharge (0x108a629). The ammo check requests a reload on empty.
    local owner = p.weapon == heavy and "app.motion_track.Wp12Cancel" or "app.motion_track.Wp13Cancel"
    local _, open = kit.game_window(p, "CancelIndex_Shoot", owner)
    return open and p.handling:call(API.available)
end

function bowgun.commands(wp, p, s)
    local d = wp.dragon
    wp.ride_start = nil

    if not p.drawn or p.hurt or not selected(p, wp) then
        stop(wp, p)
        return
    end

    local riding = p.hunter:call(API.riding)

    if d and d.action then
        return
    end

    local held = core.keep(p, "KEEP_ATTACK_SP")

    if d then
        if riding ~= d.riding or not core.same(d.handling, p.handling) then
            stop(wp, p)
        elseif not held then
            bowgun.fire(wp, p, d, s.class == "cFall")
            return true
        else
            kit.take_out(p, trigger)
        end

        return
    end

    if riding then
        wp.ride_start = kit.frame
        return
    end

    if wp.dragon_input or s.class == "cFall" or not (held or core.command(p, "ATTACK_SP")) then
        return
    end

    if bowgun.can_charge(p) then
        return bowgun.start_charge(wp, p, false)
    end
end

function bowgun.reset(wp, p)
    stop(wp, p)
    wp.dragon_fired, wp.ride_start, wp.dragon_request = nil, nil, nil
end

-- Mounted Dragon uses cWpGunShootJudge (0x8d3de3), after Catch and Focus commands.
local function mounted(work)
    local p = core.player
    local wp = p and owners[p.weapon]
    if wp and wp.ride_start == kit.frame and wp.ready and wp.player() and not kit.not_ours(p, work)
        and sdk.to_managed_object(work):call(API.layer) == sub then
        wp.ride_start = nil
        return bowgun.start_charge(wp, p, true)
    end
end

local function local_owner(args)
    local p = core.player
    local owner = p and owners[p.weapon]
    if owner and owner.player() and core.same(p.handling, sdk.to_managed_object(args[2])) then
        return owner, p
    end
end

-- cHunterWpGunHandling.doOnHit_AttackPre, _BowgunBoostGaugeAttack (0xab556c, 0xab5f63, 0xab601a).
local function gauge_rate(timing, projectile)
    local part = projectile and shell.component(projectile, "app.mcShellPlGun")
    local param = part and part:get_field("_ParamGun")
    if not param then
        return 1
    end

    local rate = 1

    if part:get_field("_OverwriteHitTiming") ~= timing_max or part:get_field("_ShellMoveComponent") then
        rate = param:call(timing == before and API.before or timing == after and API.after or API.critical)
    end

    local level = part:call(API.level)
    if level == level2 then
        rate = rate * param:call(API.lv2)
    elseif level == level3 then
        rate = rate * param:call(API.lv3)
    end

    return rate
end

function bowgun.install(wp)
    compress.install(wp)

    function wp.rules.attack.gun_rate(info, timing, projectile)
        return gauge_rate(timing, projectile) * wp.shot_rate(info, projectile)
    end

    -- Wp12/Wp13 cWpOn.doEnter, BOWGUN_ON_RELOAD (0x5d86636, 0x5f4e849).
    local owner = wp.type == heavy and "app.Wp12Action.cWpOn" or "app.Wp13Action.cWpOn"
    local draw = wp.type == heavy and API.heavy_draw or API.light_draw
    sdk.hook(sdk.find_type_definition(owner):get_method(draw), function(args)
        local p = wp.player()
        if p and core.cfg.reload_on_draw == 1 then
            local action = sdk.to_managed_object(args[2])
            if core.same(action:call(API.hunter), p.hunter) then
                thread.get_hook_storage().draw = action
            end
        end
    end, function(retval)

        local action = thread.get_hook_storage().draw
        if action then
            action:set_field("_IsReload", false)
        end

        return retval
    end)

    local first = not next(owners)
    owners[wp.type] = wp
    mode.install(wp, owners, first)

    if not first then
        return
    end

    support.install(wp.data.param)

    local gun = sdk.find_type_definition("app.cHunterWpGunHandling")

    sdk.hook(sdk.find_type_definition("app.btable.PlCommand.cWpGunShootJudge"):get_method(API.judge), function(args)
        local p = core.player
        local weapon = p and owners[p.weapon]
        if weapon and weapon.ride_start == kit.frame then
            thread.get_hook_storage().ride_shot = args[3]
        elseif weapon and weapon.dragon_table and core.same(weapon.dragon_table.work, sdk.to_managed_object(args[3])) then
            thread.get_hook_storage().dragon = weapon
        elseif weapon and weapon.type == heavy and weapon.magazines then
            thread.get_hook_storage().air_shot = args[3]
        end
    end, function(retval)

        local storage = thread.get_hook_storage()
        local work = storage.ride_shot
        if work and sdk.to_int64(retval) & 0xffffffff ~= 0 and core.guard("Mounted Dragon Ammo", mounted, work) then
            return sdk.to_ptr(0)
        elseif storage.dragon then
            local wp = storage.dragon
            core.guard("Dragon Ammo input", wp.dragon_input, wp.dragon_table, sdk.to_int64(retval) & 0xffffffff ~= 0)
            return sdk.to_ptr(0)
        elseif storage.air_shot then
            return core.guard("Airborne compressed ammo", compress.airborne, owners[heavy], storage.air_shot, retval) or retval
        end

        return retval
    end)

    -- resetAfterItemBoxAccess shares resetDie at 0x53165f0.
    sdk.hook(gun:get_method(API.faint), function(args)
        local owner, p = local_owner(args)
        if owner and owner.reset_die then
            core.guard("Bowgun reset", owner.reset_die, p)
        end
    end)

    sdk.hook(gun:get_method(API.fire), function(args)
        local owner, p = local_owner(args)
        if owner then
            local storage = thread.get_hook_storage()
            storage.bowgun, storage.hunter = owner, p

            if owner.shoot_pre then
                core.guard("Bowgun shot", owner.shoot_pre, p, args, storage)
            end
        end
    end, function(retval)

        local storage = thread.get_hook_storage()
        local owner = storage.bowgun
        if owner and owner.shoot_post then
            core.guard("Bowgun shot", owner.shoot_post, storage.hunter, retval, storage)
        end

        return retval
    end)

    -- Base 0x5316b11 reads the reload state before the Spread pellet loop and single-shell setup.
    sdk.hook(gun:get_method(API.effects), function(args)
        local owner, p = local_owner(args)
        if owner and owner.shot_effects then
            core.guard("Bowgun shot effects", owner.shot_effects, p)
        end
    end)

    -- getShootShellIndex, 0xa5f49e.
    sdk.hook(gun:get_method(API.index), function(args)
        local owner = local_owner(args)
        if owner and owner.type == heavy then
            local id = sdk.to_int64(args[3]) & 0xffffffff
            local index = owner.shot_index and owner.shot_index(id)
            if index or id == ammo and owner.dragon_fired then
                thread.get_hook_storage().index = index or 90
            end
        end
    end, function(retval)

        local index = thread.get_hook_storage().index
        return index and sdk.to_ptr(index) or retval
    end)
end

return bowgun
