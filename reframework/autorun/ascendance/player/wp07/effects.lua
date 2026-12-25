local core = require("ascendance.core")
local fx = require("ascendance.fx")
local boost = require("ascendance.player.common.boost")
local sound = require("ascendance.sound")
local kit = require("ascendance.kit")
local shells = require("ascendance.player.wp07.shell")
local effects = {}

local API = core.api {
    late = { "app.cHunterWeaponHandlingBase", "lateUpdate()" },
    weapon = { "app.HunterCharacter", "get_Weapon()" },
    object = { "via.Component", "get_GameObject()" },
    joint = { "via.Transform", "getJointByName(System.String)" },
    valid = { "via.Joint", "get_Valid()" },
    position = { "via.Joint", "get_Position()" },
    rotation = { "via.Joint", "get_Rotation()" },
    set_position = { "via.Joint", "set_Position(via.vec3)" },
    set_rotation = { "via.Joint", "set_Rotation(via.Quaternion)" },
    local_position = { "via.Joint", "get_LocalPosition()" },
    local_rotation = { "via.Joint", "get_LocalRotation()" },
    set_local_position = { "via.Joint", "set_LocalPosition(via.vec3)" },
    set_local_rotation = { "via.Joint", "set_LocalRotation(via.Quaternion)" },
    motion = { "app.Weapon", "get_MotionComponent()" },
    supporter = { "app.HunterCharacter", "get_HunterMot()" },
    basic = { "app.HunterCharacter.cMotionSupporter", "get_BaseBasicMotionSeq()" },
    scale = { "app.motion_track.HunterBasic", "get_ActionValue1()" },
    hunter_effect = { "app.HunterCharacter", "get_HunterEffect()" },
    pulse = { "app.cHunterEffect", "playWpEffect(app.EffectID_Common.ID, via.GameObject, app.cEffectOverwriteParams)" },
    loop = { "app.cHunterEffect", "playWpEffectLoop(app.EffectID_Common.ID, System.UInt64, via.GameObject, app.cEffectOverwriteParams)" },
    progress = { "via.effect.script.CreatedEffectContainer", "setExternParameter(System.String, System.Single)" },
    loaded = { "app.cHunterWp07Handling", "get_LoadedAmmo()" },
    limit = { "app.cHunterWp07Handling", "get_LimitAmmo()" },
}

local ryuugeki = core.enum("app.EffectID_Common.ID", "PL_WP07_CHARGE_RYUUGEKI")

local folded = kit.set("cRevolvingSteakStart", "cRevolvingSteakShoot", "cRevolvingSteakEnd",
    "cBoostActionFinishParryJumpStart", "cBoostActionFinishParryJump", "cBoostActionFinishParryJumpAttack",
    "cRevolvingSteakConstStart", "cRevolvingSteakConstShoot", "cPileShoot")

local function weapon_object(p)
    local source = p.hunter:call(API.weapon)
    return source and source:call(API.object)
end

local function restore_muzzle(wp)
    local saved = wp.muzzle
    wp.muzzle = nil

    if saved and saved.fire:call(API.valid) then
        saved.fire:call(API.set_local_position, saved.position)
        saved.fire:call(API.set_local_rotation, saved.rotation)
    end
end

-- cHunterWp07Handling.doLateUpdate (0x1049630). The effects also bind VFX_Fire internally.
local function align_muzzle(wp, p)
    local object = weapon_object(p)
    local saved = wp.muzzle
    if saved and (not core.same(saved.object, object) or not saved.fire:call(API.valid) or not saved.pile:call(API.valid)) then
        restore_muzzle(wp)
        saved = nil
    end

    if not saved then
        local transform = object and object:call(core.API.object_transform)
        local fire = transform and transform:call(API.joint, "VFX_Fire")
        local pile = transform and transform:call(API.joint, "VFX_Pile")
        if not fire or not pile or not fire:call(API.valid) or not pile:call(API.valid) then
            return
        end

        saved = {
            object = object,
            fire = fire,
            pile = pile,
            position = fire:call(API.local_position),
            rotation = fire:call(API.local_rotation),
        }

        wp.muzzle = saved
    end

    saved.fire:call(API.set_position, saved.pile:call(API.position))
    saved.fire:call(API.set_rotation, saved.pile:call(API.rotation))
end

local function play(wp, p, name)
    local effect = wp.data.effects[name]
    local object = weapon_object(p)
    if object then
        return fx.play {
            parent = object:call(core.API.object_transform),
            kind = "weapon",
            path = effect.path:gsub("^@", ""),
            joint = effect.joint,
            rotate = name == "ADD_BOOST_ACTION_DRILL" and { 0, 0, 180 } or nil,
            group = effect.group,
            filter_group = true,
            externs = effect.externs,
        }
    end
end

-- chargeShotProcess (0x5fb0a56, 0x5fb0bcb) uses the base effects for Fire and None.
local attributes = {
    [2] = "WATER", [3] = "ICE", [4] = "ELEC", [5] = "DRAGON",
    [6] = "POISON", [7] = "PARALYSIS", [8] = "SLEEP", [9] = "BOMB",
}

function effects.stop_shell(wp, p)
    local glow = wp.shell_glow
    if glow then
        wp.shell_glow = nil
        fx.stop(glow)

        if p and glow.hunter == p.hunter:get_address() then
            sound.trigger(p.hunter, glow.effect.stop)
        end
    end
end

local function charge_rate(p, s)
    local row = shells.info(p)
    local first = s.quick and row.ChargeShortShot_MinChargeTime or row.ChargeShot_MinChargeTime
    local interval = s.quick and row.ChargeShortShot_ChargeTime or row.ChargeShot_ChargeTime
    local elapsed = p.handling:get_field("_ChargeShotElapsedTimer")
    return math.min(p.handling:call(API.loaded), 1 + (elapsed - first) / interval) / p.handling:call(API.limit)
end

local function shell_effect(wp, p, s, owner, loop)
    if p.mute_weapon or not core.same(p.hunter:call(API.hunter_effect), owner) then
        return
    end

    local controller = owner:get_field("_Controller")
    local attr = attributes[shells.attribute(p)]
    if not attr or not controller or not controller:get_field("_Enable") then
        return
    end

    local name = (loop and "ADD_CHARGE_SHOT_" or "ADD_CHARGE_ADD_") .. attr
    local effect = wp.data.effects[name]
    local handle = loop and wp.shell_glow or nil
    if handle and handle.effect ~= effect then
        effects.stop_shell(wp, p)
        handle = nil
    end

    if not fx.alive(handle) then
        local start = not handle
        handle = play(wp, p, name)
        if not handle then
            return
        end

        if start then
            sound.trigger(p.hunter, effect.sound)
        end
    end

    if loop then
        handle.loop, handle.frame, handle.effect, handle.hunter = true, kit.frame, effect, p.hunter:get_address()
        wp.shell_glow = handle
        fx.set_value(handle, "ChargeRate", charge_rate(p, s))
    end

    return true
end

function effects.hooks(wp)
    sdk.hook(sdk.find_type_definition("app.cHunterWeaponHandlingBase"):get_method(API.late), function(args)
        if wp.state and folded[wp.state.name] then
            local p = wp.player()
            if p and core.same(p.handling, sdk.to_managed_object(args[2])) then
                core.guard("Gunlance muzzle", align_muzzle, wp, p)
            end
        end
    end)

    local function replace(method, id, loop)
        sdk.hook(sdk.find_type_definition("app.cHunterEffect"):get_method(method), function(args)
            local s = wp.state
            if s and s.charging and sdk.to_int64(args[3]) & 0xffffffff == id then
                local p = wp.player()
                if p and core.guard("Charged Shelling", shell_effect, wp, p, s, sdk.to_managed_object(args[2]), loop) then
                    thread.get_hook_storage().shell_effect = true
                    return sdk.PreHookResult.SKIP_ORIGINAL
                end
            end
        end, function(result)

            return thread.get_hook_storage().shell_effect and sdk.to_ptr(0) or result
        end)
    end

    replace(API.pulse, core.enum("app.EffectID_Common.ID", "PL_WP07_CHARGE_ADD"), false)
    replace(API.loop, core.enum("app.EffectID_Common.ID", "PL_WP07_CHARGE_SHOT"), true)
end

function effects.stop(wp)
    fx.stop(wp.stake_loop)
    wp.stake_loop = nil
end

local function heat(wp)
    return math.min(1, (wp.heat or 0) / wp.data.param.HeatPileMax)
end

function effects.drill(wp, p)
    if not fx.alive(wp.stake_loop) then
        wp.stake_loop = play(wp, p, "ADD_DRILL")
    end

    fx.set_value(wp.stake_loop, "HeatRate", heat(wp))
    fx.switch(wp.stake_loop, "IsBoost", boost.active)
end

function effects.charge(p, rate)
    local owner = p.hunter:call(API.hunter_effect)
    local object = weapon_object(p)
    local handle = owner and object and owner:call(API.loop, ryuugeki, 0, object, nil)
    if handle then
        handle:call(API.progress, "ChargeRate", rate)
    end
end

-- cRevolvingStakeEffectUpdater.setup (0x5f552b0). ActionTrg1 advances the phase.
local windup = { phase = 0, advance = true, scaled = true }
local spinning = { phase = 1 }
local spinning_scaled = { phase = 1, advance = true, scaled = true }
local shoot = { phase = 1, advance = true, shoot = true }

local actions = {
    cAimStab = windup,
    cAimStabMove = spinning_scaled,
    cAimDrillMove = spinning,
    cAimDrillMoveStop = spinning,
    cAimDrillFinish = shoot,
    cBoostAction = windup,
    cBoostActionFinishStop = spinning_scaled,
    cBoostActionFinishStab = spinning_scaled,
    cBoostActionFinishParry = spinning_scaled,
    cBoostActionFinishParryJumpStart = spinning,
    cBoostActionFinishParryJump = spinning,
    cBoostActionFinishParryJumpAttack = spinning,
    cRevolvingSteakStart = { phase = 0, advance = true },
    cRevolvingSteakShoot = spinning,
    cRevolvingSteakEnd = shoot,
    cRevolvingSteakFullReloadAttack = {
        phase = 0, advance = true, scaled = true, shoot = true, effect = "ADD_BOOST_FULLRELOAD_DRILL",
    },
    cGuardReloadAttack = {
        phase = 0, advance = true, scaled = true, shoot = true, effect = "ADD_BOOST_GUARD_RELOAD_ATTACK_DRILL",
    },
}

function effects.enter(wp, s)
    if not folded[s.name] then
        restore_muzzle(wp)
    end

    local name = s.name or s.class
    local row = actions[name]

    if s.name == "cPileShoot" then
        row = shoot
    elseif name == "cRevolvingSteakStart" and s.motion == 63 then
        row = spinning
    elseif name == "cAimDrillHit" and wp.drill then
        s.drill = wp.drill
        return
    end

    if row then
        local previous = wp.drill

        s.drill = {
            row = row, phase = row.phase, scale = 0,
            name = previous and previous.name, handle = previous and previous.handle,
        }

        wp.drill = s.drill
    end
end

local function retracting(p)
    local weapon = p.hunter:call(API.weapon)
    local motion = weapon and weapon:call(API.motion)
    local layer = motion and motion:call(core.API.layer, 0)
    return layer and layer:call(core.API.layer_motion) < 4 and layer:call(core.API.layer_bank) & 0xffffffff ~= 0xffffffff
end

local function stop_drill(wp)
    fx.stop(wp.drill.handle)
    wp.drill = nil
end

-- cRevolvingStakeEffectUpdater.doUpdate (0xc72f00).
function effects.update(wp, p, s)
    local d = wp.drill
    if not d then
        return
    end

    if s.drill == d then
        if s.name == "cBoostActionFinishParryJumpAttack" and p.motion_id == 18 and d.row == spinning then
            d.row = spinning_scaled
        end

        if d.row.advance and wp.fired(p, s, "ActionTrg1") then
            d.phase = d.phase + 1
            if d.phase == 2 and d.row.shoot then
                d.phase = 3
            end
        end

        if d.row.scaled then
            local seq = p.hunter:call(API.supporter):call(API.basic)
            d.scale = seq and seq:call(API.scale) or 1
        else
            d.scale = 1
        end
    elseif d.phase == 0 or d.scale <= 0.25 then
        return stop_drill(wp)
    else
        d.phase = 2
    end

    if d.phase == 0 or d.phase >= 3 then
        fx.stop(d.handle)
        d.handle, d.name = nil, nil

        if d.phase >= 3 then
            wp.drill = nil
        end

        return
    end

    if d.phase == 2 then
        d.timer = math.max(0, (d.timer or 0.75) - p.seconds)
        if s.drill ~= d and (d.timer == 0 or retracting(p)) then
            d.scale = math.max(0.25, d.scale - 9 * p.seconds)
        end
    end

    local name = d.row.effect or (d.phase == 1 and "ADD_BOOST_ACTION_DRILL" or "ADD_BOOST_ACTION_DRILL_FINISH")
    if d.name ~= name then
        fx.stop(d.handle)
        d.name, d.handle = name, nil
    end

    if not fx.alive(d.handle) then
        d.handle = play(wp, p, name)
    end

    fx.scale(d.handle, d.scale)

    if name == "ADD_BOOST_ACTION_DRILL" then
        fx.set_value(d.handle, "HeatRate", heat(wp))
    end
end

function effects.reset(wp)
    restore_muzzle(wp)
    effects.stop_shell(wp, core.player)
    effects.stop(wp)

    if wp.drill then
        stop_drill(wp)
    end
end

return effects
