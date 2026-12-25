local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local weapon = require("ascendance.player.wpcommon.weapon")
local shots = {}

local API = core.api {
    hit = { "app.cHunterWp12Handling", "doOnHit_AttackPre(app.HitInfo, System.Boolean, System.Boolean)" },
    owner = { "app.HitInfo", "get_AttackOwner()" },
    part = { "via.GameObject", "getComponent(System.Type)" },
    hash = { "ace.ShellBase", "get_NameHash()" },
    current = { "app.cHunterWpGunHandling", "get_ActionShellType()" },
    level = { "app.EquipDef.BowgunShellInfo", "get_ShellLv()" },
    set_level = { "app.EquipDef.BowgunShellInfo", "set_ShellLv(app.BowgunShellLv.SHELL_LV)" },
    select = { "app.cHunterWpGunHandling", "setActionShellType(System.Int32, app.AppActionDef.LAYER)" },
    fire = { "app.cHunterWpGunHandling", "shootShell(via.vec3, System.Boolean, System.Int32, System.Boolean, System.Nullable`1<via.vec3>, System.Boolean)" },
    energy_rate = { "app.Wp12Def.cEnergyBulletInfo", "get_CurrentEnergyRate()" },
    unique = { "app.AppShell", "get_ShellUniqueIndex()" },
    available = { "app.cHunterWp12Handling", "checkCurrentAmmoToShoot()" },
    riding = { "app.HunterCharacter", "get_IsPorterRiding()" },
    layer = { "app.cPlayerBTableCommandWork", "get_ActionLayer()" },
    mortar = { "app.btable.PlCommand.cWpGunSelectMortar", "executeNormal(app.cPlayerBTableCommandWork)" },
    loaded = { "app.btable.PlCommand.cWpGunCheckMortarAmmo", "executeNormal(app.cPlayerBTableCommandWork)" },
    ready = { "app.btable.PlCommand.cWpGunMortarAimStart",
        "executeCheck(app.cPlayerBTableCommandWork, app.btable.PlCommand.cRequestActionArg)" },
    aim_type = { "app.cHunterWpGunHandling", "updateAimType()" },
    selected = { "app.cHunterWpGunHandling", "get_ShellType()" },
    ammo = { "app.cHunterWpGunHandling", "getAmmo(System.Int32)" },
}

local success = core.enum("app.Hit.RESULT", "SUCCESS")
local base = core.enum("app.AppActionDef.LAYER", "BASE")
local sub = core.enum("app.AppActionDef.LAYER", "SUB")
local none = core.enum("app.GunnerAim.TYPE", "INVALID")
local cluster = core.enum("app.WeaponGunDef.SHELL_TYPE", "MORTAR")
local wyvern = core.enum("app.WeaponGunDef.SHELL_TYPE", "RYUUGEKI")
local aim_fire = core.enum("app.PlayerCommand.TYPE", "KEEP_AIM_SP")
local slider = core.enum("app.PlayerCommand.TYPE", "ITEM_SLIDER_OPEN")
local fire = { core.enum("app.PlayerCommand.TYPE", "ATTACK_SP"), core.enum("app.PlayerCommand.TYPE", "ATTACK_SP_SUB") }
local from_stance = kit.set("cIdle", "cIdleTurn", "cMove", "cMoveStop", "cMoveTurn", "cAimIdle", "cAimWalk", "cAimWalkStop")
local native_shot = kit.set("cShootMiddle", "cShootHigh")

local reloaded = {
    [0] = core.enum("app.cWeaponGunAmmo.AMMO_RELOADED_TYPE", "FULL"),
    [3] = core.enum("app.cWeaponGunAmmo.AMMO_RELOADED_TYPE", "EMPTY_3"),
    [5] = core.enum("app.cWeaponGunAmmo.AMMO_RELOADED_TYPE", "EMPTY_5"),
}

local later = core.enum("app.cWeaponGunAmmo.AMMO_RELOADED_TYPE", "EMPTY_3_MORE")
local other = core.enum("app.cWeaponGunAmmo.AMMO_RELOADED_TYPE", "OTHER")
local driver, rail = 42, 43 -- WeaponGunDef.SHELL_TYPE.BOOST, ENERGY_RAILGUN

-- WeaponGunDef.SHELL_TYPE 20–31 overlap base game Ignition ammo.
local indices = { [0] = 53, 54, 57, 66, 74, 71, 79, 58, 59, 60, 61, 62 }

local function loaded(wp, p)
    local mag = wp.magazine
    return mag and mag.loaded > 0 and not p.handling:call(wp.api.energy) and mag
end

local function special(mag)
    return mag and mag.index ~= cluster and mag.index ~= wyvern
end

local function reduce(wp, p, old)
    return boost.active and not (p.bank == wp.data.bank and p.motion_id == 45)
        and not (old and old.recoil)
end

function shots.prepare(wp, p, s)
    s.recoil_clip = reduce(wp, p, wp.state) and 45 or 10
end

function shots.enter(wp, p, s, old)
    if s.name == "cShootExtraHeavy" then
        s.motion = s.recoil_clip
        wp.replace(s, s.action:get_field("_SetMotionID"), "_MotionSetID", wp.motion(s.motion))
    elseif s.class == "cShootHighToMove" or s.class == "cRyuugekiToAim" or s.class == "cRyuugekiAimIdle" then
        -- WP12_DISABLE_BOOST_RECOIL_REDUCE (0x5f2f2f5, 0x60d0313)
        s.recoil = boost.active and old and (old.motion == 45 or old.recoil)
    elseif s.class == "cRyuugekiShot" then
        local motion = reduce(wp, p, old) and 45 or loaded(wp, p) and 10
        local action = motion and wp.action(p, s.class)
        if action and action:get_type_definition():is_a("app.Wp12Action.cRyuugekiShot") then
            wp.replace(s, action:get_field("_SetMotionID"), "_MotionSetID", wp.motion(motion))
            s.motion = motion
        end
    elseif s.class == "cMortarAimIdle" and old and old.class == "cMortarShot" then
        s.end_aim = not core.keep(p, "KEEP_ATTACK_SP")
    end
end

function shots.select(wp, p, class)
    if native_shot[class] and special(loaded(wp, p)) and not p.hunter:call(API.riding) then
        return "cShootExtraHeavy"
    end
end

local function alternate(wp, p)
    return core.cfg.cluster_bomb == 1 and wp.ammo_type == cluster and not p.handling:call(wp.api.energy)
end

function shots.update(wp, p, s)
    if s.class == "cMortarAimIdle" and alternate(wp, p) and p.commands and p.commands:call(core.API.check_normal, slider) then
        s.end_aim = true
    end
end

local function mortar(wp, p, s)
    if s.class == "cMortarAimIdle" then
        if s.end_aim then
            return wp.parts.ask_for(p, "cMortarAimEnd", "attack walk aim")
        elseif core.keep(p, "AIM") and not core.keep(p, "KEEP_ATTACK_SP")
            and p.handling:call(API.available) then
            return wp.parts.ask_for(p, "cMortarShot", "attack walk aim")
        end
    end
end

function shots.commands(wp, p, s)
    if alternate(wp, p) then
        return mortar(wp, p, s)
    end

    if special(loaded(wp, p)) and wp.row(p, "cShootExtraHeavy") and p.drawn and not p.hunter:call(API.riding)
        and wp.input(p, "ATTACK_SP", "SHOOT", from_stance[s.class])
        and wp.start(p, "cShootExtraHeavy", "attack walk aim") then
        kit.take_out(p, fire)
        return true
    end
end

function shots.redirect(wp, p, s, target)
    if target == "cMortarShot" and s.class ~= "cMortarToNoAim" and alternate(wp, p) then
        return s.class ~= "cMortarAimIdle" or core.keep(p, "KEEP_ATTACK_SP") or s.end_aim
    end
end

-- cNothing<8b51> permits cAimStart on L2. cWpGunMortarAimStart (0x106d743) requires KEEP_AIM_SP.
local function mortar_check(wp, work, aiming)
    local p = wp.player()
    if not p or not wp.ready or not alternate(wp, p) or kit.not_ours(p, work) then
        return
    end

    if aiming then
        return not p.commands or not p.commands:call(core.API.check_keep, aim_fire)
    end

    return sdk.to_managed_object(work):call(API.layer) == sub
end

local function mortar_hooks(wp)
    local function filter(owner, method, aiming)
        sdk.hook(sdk.find_type_definition(owner):get_method(method), function(args)
            if core.cfg.cluster_bomb == 1 and core.guard("Cluster Bomb", mortar_check, wp, args[3], aiming) then
                thread.get_hook_storage().blocked = true
            end
        end, function(retval)

            return thread.get_hook_storage().blocked and sdk.to_ptr(0) or retval
        end)
    end

    filter("app.btable.PlCommand.cWpGunSelectMortar", API.mortar, false)
    filter("app.btable.PlCommand.cWpGunMortarAimStart", API.ready, true)

    -- cWpGunCheckMortarAmmo also accepts COMP_MORTAR at 0x10636fe.
    sdk.hook(sdk.find_type_definition("app.btable.PlCommand.cWpGunCheckMortarAmmo"):get_method(API.loaded), function(args)
        local p = wp.ready and wp.ammo_type == cluster and wp.player()
        if p and loaded(wp, p) and not p.hunter:call(API.riding) and p.handling:get_field("_UseUIShellType")
            and not kit.not_ours(p, args[3]) then
            thread.get_hook_storage().compressed = true
        end
    end, function(retval)

        return thread.get_hook_storage().compressed and sdk.to_ptr(1) or retval
    end)

    -- cHunterWp12Handling.updateAimType, 0x381a0a
    sdk.hook(sdk.find_type_definition("app.cHunterWpGunHandling"):get_method(API.aim_type), function(args)
        local p = core.cfg.cluster_bomb == 1 and wp.player()
        if p and wp.ready and core.same(p.handling, sdk.to_managed_object(args[2])) then
            thread.get_hook_storage().gun = p.handling
        end
    end, function(retval)

        local gun = thread.get_hook_storage().gun
        if gun and gun:get_field("_UseUIShellType") and gun:call(API.selected) == cluster
            and not gun:call(wp.api.energy) and gun:call(API.ammo, cluster) then
            gun:set_field("_AimUIType", none)
        end

        return retval
    end)
end

local function begin(wp, p, args, storage)
    if wp.firing then
        storage.previous = wp.firing
        storage.reload = p.handling:get_field("_ShootAmmoReloadType")
        storage.extra = p.handling:get_field("_IsShootedSkill218")
        wp.firing = nil
    end

    local id = p.handling:call(API.current)
    local mag = wp.magazines and wp.magazines[id]
    if not mag or mag.loaded == 0 or p.handling:call(wp.api.energy) or p.hunter:call(API.riding) then
        return
    end

    local index = indices[id] + (id == 1 and mag.level or 0)
    -- cHunterWpGunHandling.shootShell, 0xa5e721 and 0xa5e793.
    local first = sdk.to_int64(args[5]) & 0xffffffff <= 1
    local shot = { index = index, mag = mag, consume = first and sdk.to_int64(args[6]) & 0xff == 0 }

    if first then
        -- shootShell (0xa5ec0d) checks the compressed magazine before spending the round.
        local used = mag.limit - mag.loaded
        shot.reload = reloaded[used] or (used > 3 and later or other)
    end

    -- The base game reads the ordinary row for both the shot and each pellet (0x5316c54, 0x5317af9).
    if mag.shell then
        storage.shell, storage.level = mag.shell, mag.shell:call(API.level)
        mag.shell:call(API.set_level, mag.level)
    end

    wp.firing = shot
    -- shootShell skips subAmmo and pouch consumption at 0x5316a30.
    args[6] = sdk.to_ptr(1)
end

-- cHunterWpGunHandling.doOnHit_AttackPre (0xab5b35). Child shells have their own rates.
local function compression(wp, projectile)
    return projectile and wp.data.param.CompressRates[projectile:call(API.hash) & 0xffffffff]
end

local boolean = core.enum("app.Hit.HIT_MARK_EXTERN_PARAMETER_TYPE", "BOOL")

-- cHunterWp12Handling.doOnHit_AttackPre (0xab4dc1), before the shared bowgun rates.
local function rail_damage(wp, p, hit)
    local owner = hit:call(API.owner)
    local beam = owner and owner:call(API.part, sdk.typeof("app.AppShell"))

    for _, row in pairs(wp.rail_shots) do
        if core.same(row.beam, beam) and row.unique == beam:call(API.unique) then
            local attack = weapon.player_attack(hit)
            if attack then
                local param = wp.data.param
                local custom = p.handling:get_field("_EnergyBulletCustomLv")
                local rate = param.EnergyRailGunChargeData.AttackRate[row.level + 1]
                attack:set_field("_Attack", attack:get_field("_Attack") * rate * param.EnergyRailGunCustomAttackRate[custom + 1])
            end

            return
        end
    end
end

local function damage(wp, hit)
    local owner = hit:call(API.owner)
    local rates = owner and compression(wp, owner:call(API.part, sdk.typeof("app.AppShell")))
    local attack = rates and weapon.player_attack(hit)
    if not attack then
        return
    end

    weapon.hit_mark(attack, "IsCompress", boolean, 1.0)

    if rates[1] ~= 1 then
        attack:set_field("_Attack", attack:get_field("_Attack") * rates[1])
        attack:set_field("_AttrValue", attack:get_field("_AttrValue") * rates[1])
    end

    if rates[2] ~= 1 then
        attack:set_field("_StunDamage", attack:get_field("_StunDamage") * rates[2])
    end
end

function shots.install(wp)
    mortar_hooks(wp)

    -- shootShellEnergyRailGun (0x5efb3e5) bypasses ammo consumption. Energy is spent after launch.
    function wp.create_rail(p, target)
        local gun = p.handling
        local old, layer = gun:call(API.current), gun:get_field("_ActionShellTypeLayer")
        local reload = gun:get_field("_ShootAmmoReloadType")
        local aim = wp.arg(p):call(wp.api.aim)
        local origin = core.nullable_vec3()
        wp.rail_reload = gun:get_field("_EnergyBulletInfo"):call(API.energy_rate) >= 1 and reloaded[0] or other
        gun:call(API.select, rail, base)
        local ok, beam = pcall(gun.call, gun, API.fire, target, aim, 1, true, origin, false)
        wp.rail_reload = nil
        gun:call(API.select, old, layer)
        gun:set_field("_ShootAmmoReloadType", reload)

        if not ok then
            error(beam)
        end

        return beam
    end

    function wp.shot_effects(p)
        local shot = wp.firing
        if not wp.rail_reload and not (shot and shot.reload) then
            return
        end

        local id = p.handling:call(API.current)
        if wp.rail_reload and id == rail then
            p.handling:set_field("_ShootAmmoReloadType", wp.rail_reload)
        elseif shot and shot.reload and id == shot.mag.index then
            p.handling:set_field("_ShootAmmoReloadType", shot.reload)
            p.handling:set_field("_IsShootedSkill218", false)

            if shot.consume then
                shot.mag.loaded = shot.mag.loaded - 1
                shot.consume = false
            end
        end
    end

    function wp.shot_rate(info, projectile)
        local rates = compression(wp, projectile)
        return rates and rates[1] or 1
    end

    sdk.hook(sdk.find_type_definition(wp.owner):get_method(API.hit), function(args)
        local p = wp.player()
        if p and core.same(p.handling, sdk.to_managed_object(args[2])) then
            if wp.rail_shots and next(wp.rail_shots) then
                core.guard("Wyvernrail damage", rail_damage, wp, p, sdk.to_managed_object(args[3]))
            end

            if (sdk.to_int64(args[4]) & 0xff) ~= 0 then
                thread.get_hook_storage().hit = sdk.to_managed_object(args[3])
            end
        end
    end, function(retval)

        local hit = thread.get_hook_storage().hit
        if hit and (sdk.to_int64(retval) & 0xffffffff) == success then
            core.guard("Heavy Bowgun damage", damage, wp, hit)
        end

        return retval
    end)

    function wp.shoot_pre(p, args, storage)
        begin(wp, p, args, storage)
    end

    function wp.shoot_post(p, _, storage)
        wp.firing = storage.previous

        if storage.shell then
            storage.shell:call(API.set_level, storage.level)
        end

        if wp.firing then
            p.handling:set_field("_ShootAmmoReloadType", storage.reload)
            p.handling:set_field("_IsShootedSkill218", storage.extra)
        end
    end

    function wp.shot_index(id)
        if id == driver and wp.firing_driver then
            return 81
        elseif id == rail and wp.rail_reload then
            return 82
        end

        local shot = wp.firing
        if shot and id == shot.mag.index then
            return shot.index
        end
    end

    -- checkCurrentAmmoToShoot (0xaf9926). A compressed round never requests a normal reload.
    sdk.hook(sdk.find_type_definition(wp.owner):get_method(API.available), function(args)
        local p = wp.player()
        if p and wp.magazines and core.same(p.handling, sdk.to_managed_object(args[2])) then
            local mag = wp.magazines[p.handling:call(API.selected)]
            if mag and mag.loaded > 0 and not p.handling:call(wp.api.energy) then
                thread.get_hook_storage().compressed = p.hunter:call(API.riding) and 0 or 1
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end
    end, function(retval)

        local allowed = thread.get_hook_storage().compressed
        return allowed and sdk.to_ptr(allowed) or retval
    end)
end

function shots.reset(wp)
    wp.firing = nil
end

return shots
