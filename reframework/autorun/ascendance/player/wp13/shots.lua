local core = require("ascendance.core")
local kit = require("ascendance.kit")
local weapon = require("ascendance.player.wpcommon.weapon")
local shell = require("ascendance.player.wpcommon.shell")
local rates = require("ascendance.player.wp13.rates")
local data = require("ascendance.data.wp13")
local shots = {}

local API = core.api {
    up = { "via.Transform", "get_AxisY()" },
    current = { "app.cHunterWpGunHandling", "get_ActionShellType()" },
    select = { "app.cHunterWpGunHandling", "setActionShellType(System.Int32, app.AppActionDef.LAYER)" },
    fire = { "app.cHunterWpGunHandling", "shootShell(via.vec3, System.Boolean, System.Int32, System.Boolean, System.Nullable`1<via.vec3>, System.Boolean)" },
    recoil = { "app.cHunterWp13Handling", "getShootActType(System.Int32)" },
    index = { "app.cHunterWp13Handling", "getShootShellIndex(app.WeaponGunDef.SHELL_TYPE)" },
    after = { "app.cHunterWp13Handling", "onShell_PostShoot(app.AppShell)" },
    hit = { "app.cHunterWp13Handling", "doOnHit_AttackPre(app.HitInfo, System.Boolean, System.Boolean)" },
    parent = { "ace.ShellBase", "get_ParentShell()" },
    hash = { "ace.ShellBase", "get_NameHash()" },
    id = { "app.AppShell", "get_ShellUniqueIndex()" },
    part = { "via.GameObject", "getComponent(System.Type)" },
    attack = { "app.HitInfo", "get_AttackData()" },
    object = { "app.HitInfo", "get_AttackObj()" },
    owner = { "app.HitInfo", "get_AttackOwner()" },
    type = { "app.cShellminiParamPlGun", "get_ShellType()" },
    rapid = { "app.mcShellPlGun", "get_IsRapidBullet()" },
    variable = { "app.mcShellPlGun", "get_IsVriableBullet()" },
    motion = { "app.mcShellPlGun", "get_MotionRateLight()" },
    attribute = { "app.mcShellPlGun", "get_AttrRateLight()" },
    status = { "app.mcShellPlGun", "get_CondRateLight()" },
    rapid_motion = { "app.mcShellPlGun", "get_MotionRateRapidLight()" },
    rapid_attribute = { "app.mcShellPlGun", "get_AttrRateRapidLight()" },
    rapid_status = { "app.mcShellPlGun", "get_CondRateRapidLight()" },
    variable_status = { "app.mcShellPlGun", "get_AttrRateVariableLight()" },
    variable_motion = { "app.mcShellPlGun", "get_MotionRateVariableLight()" },
    last = { "app.mcShellPlGun", "get_IsRapidVriableLastBullet()" },
    last_motion = { "app.mcShellPlGun", "get_MotionRateRapidVariableLastShootLight()" },
    last_attribute = { "app.mcShellPlGun", "get_MotionAttrRateRapidVariableLastShootLight()" },
    last_status = { "app.mcShellPlGun", "get_MotionCondRateRapidVariableLastShootLight()" },
    flag = { "app.HunterCharacter", "checkWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
}

local rapid_chaser = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP13_EN_ADD_SHOOT")
local last_chaser = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP13_LAST_EN_ADD_SHOOT")
local normal_round = core.enum("app.WeaponGunDef.SHELL_PARAM_TYPE", "NORMAL")
local mine = core.enum("app.WeaponGunDef.SHELL_PARAM_TYPE", "SET_BOMB_BLAST")
local driver = 44 -- WeaponGunDef.SHELL_TYPE.WP13_BOOST
local full = core.enum("app.cWeaponGunAmmo.AMMO_RELOADED_TYPE", "FULL")
local other = core.enum("app.cWeaponGunAmmo.AMMO_RELOADED_TYPE", "OTHER")
local dragon = core.enum("app.WeaponGunDef.SHELL_TYPE", "DRAGON")
local dragon_attr = core.enum("app.WeaponDef.ATTR", "DRAGON")
local spread = core.enum("app.WeaponGunDef.SHELL_TYPE", "SHOT_GUN")
local slicing = core.enum("app.WeaponGunDef.SHELL_TYPE", "SLASH")
local base = core.enum("app.AppActionDef.LAYER", "BASE")
local sub = core.enum("app.AppActionDef.LAYER", "SUB")
local status = { "_PoisonDamage", "_ParalyseDamage", "_SleepDamage", "_StunDamage" }
local param = data.param
local parry_index = 74
local parry_hash = param.ShellHashes[parry_index + 1]
local default_rate = { motion = 1, attr = 1, cond = 1 }

-- getShootActType (0x8d40b0), cAddShootStart and cWpGunShootJudgeCase.
local recoil = {
    [spread] = {
        [core.enum("app.WeaponGunDef.SHOOT_ACT_TYPE", "BUST_HIGH")] = core.enum("app.WeaponGunDef.SHOOT_ACT_TYPE", "BUST_MIDDLE"),
    },
    [slicing] = {
        [core.enum("app.WeaponGunDef.SHOOT_ACT_TYPE", "HIGH")] = core.enum("app.WeaponGunDef.SHOOT_ACT_TYPE", "MIDDLE"),
        [core.enum("app.WeaponGunDef.SHOOT_ACT_TYPE", "RAPID_HIGH")] = core.enum("app.WeaponGunDef.SHOOT_ACT_TYPE", "RAPID_MIDDLE"),
    },
}

local dragon_heavy = {
    [core.enum("app.WeaponGunDef.SHOOT_ACT_TYPE", "MIDDLE")] = core.enum("app.WeaponGunDef.SHOOT_ACT_TYPE", "BUST_HIGH"),
    [core.enum("app.WeaponGunDef.SHOOT_ACT_TYPE", "BUST_RAPID_MIDDLE")] = core.enum("app.WeaponGunDef.SHOOT_ACT_TYPE", "BUST_RAPID_HIGH"),
}

local dragon_air = {
    [core.enum("app.WeaponGunDef.SHOOT_ACT_TYPE", "BUST_RAPID_MIDDLE")] = core.enum("app.WeaponGunDef.SHOOT_ACT_TYPE", "MIDDLE"),
}

local airborne = kit.set("cWpSlidingOn", "cWpSlidingSpOn", "cStepUpCancelJump", "cWallDashSlipDown",
    "cFall", "cJump", "cDamageSmashUpperFront", "cDamageSmashUpperBack", "cDamageSmashUpperLeft", "cDamageSmashUpperRight",
    "cPorterDismountJumpOff", "cWeakAmmoFall", "cSlidingDodge")

local function kick_rate(object)
    return param.KickUpRates[object:call(API.hash) & 0xffffffff] or default_rate
end

local function remember(wp, object)
    if not object then
        return
    end

    if object:call(API.hash) & 0xffffffff == parry_hash then
        return true
    end

    local s = wp.state
    local trick = s and s.name == "cBoostKickUpShoot"
    local chain = wp.chain or 0
    local address = object:get_address()

    -- onShell_PostShoot (0x10238c3). The projectile's rapid flags are set after shootShell returns.
    local p = wp.player()
    local chaser = p and (p.hunter:call(API.flag, rapid_chaser) or p.hunter:call(API.flag, last_chaser))
    if trick or chain > 0 or chaser then
        wp.bullets[address] = {
            id = object:call(API.id),
            trick = trick,
            counter = trick and s.counter,
            chain = chain,
            chaser = chaser,
        }
    else
        wp.bullets[address] = nil
    end
end

local function find(wp, object)
    while object and object:get_type_definition():is_a("app.AppShell") do
        local bullet = wp.bullets[object:get_address()]
        if bullet and bullet.id == object:call(API.id) then
            return bullet
        end

        object = object:call(API.parent)
    end
end

local function scale(attack, key, value)
    if value ~= 1 then
        attack:set_field(key, attack:get_field(key) * value)
    end
end

local function hit_shell(hit, getter)
    local source = hit:call(getter or API.object)
    local object = source and source:call(API.part, sdk.typeof("app.AppShell"))
    local part = object and shell.component(object, "app.mcShellPlGun")
    return object, part, part and part:get_field("_ParamGun")
end

-- 0x100de11 uses AttackOwner. The base game lacks SHELL_PARAM_TYPE_Fixed.DRAGON_CHARGE and DRAGON_CHARGE_BLAST.
function shots.charged_attribute(_, args)
    if sdk.to_int64(args[4]) & 0xffffffff == dragon_attr then
        local _, _, param = hit_shell(sdk.to_managed_object(args[3]), API.owner)
        local kind = param and param:get_field("_ShellType")
        local id = kind and kind:get_field("_Value")
        return id == 22842 or id == 30097
    end
end

local function normal_chaser(bullet, info)
    return bullet and bullet.chaser and info:call(API.type) == normal_round
end

-- doOnHit_AttackPre (0x1022b41, 0x1022d4d).
local function motion_rate(wp, hit)
    local object, part, info = hit_shell(hit)
    if not info then
        return 1
    end

    if part:call(API.variable) then
        return part:call(API.variable_motion)
    end

    local bullet = find(wp, object)
    if bullet and bullet.trick then
        return kick_rate(object).motion
    elseif not part:call(API.rapid) then
        return part:call(API.motion)
    end

    local last = part:call(API.last) or normal_chaser(bullet, info)
    return part:call(API.rapid_motion) * (last and part:call(API.last_motion) or 1)
end

local function damage(wp, hit)
    local object, part, info = hit_shell(hit)
    local attack = hit:call(API.attack)

    if not object then
        wp.kick_hit(wp, hit)
        return
    end

    if not info or not attack or not attack:get_type_definition():is_a("app.cAttackParamPl") then
        return
    end

    local bullet = find(wp, object)

    if info:call(API.type) == mine then
        wp.player().handling:call(wp.api.gauge):call(wp.api.add, param.SetBombHitAddEnergy)
    end

    local cond = 1
    local variable = part:call(API.variable)
    if variable then
        cond = part:call(API.variable_status)
    elseif bullet and bullet.trick then
        local kick = kick_rate(object)
        local rapid = part:call(API.rapid)
        local adjust = bullet.counter and param.BoostKickUpJustDamageRate or 1
        scale(attack, "_Attack", kick.motion * adjust / part:call(rapid and API.rapid_motion or API.motion))
        scale(attack, "_AttrValue", kick.attr / part:call(rapid and API.rapid_attribute or API.attribute))
        cond = kick.cond / part:call(rapid and API.rapid_status or API.status)
    elseif not part:call(API.rapid) then
        return
    elseif normal_chaser(bullet, info) and not part:call(API.last) then
        scale(attack, "_Attack", part:call(API.last_motion))
        scale(attack, "_AttrValue", part:call(API.last_attribute))
        cond = part:call(API.last_status)
    end

    if bullet and (variable or bullet.chaser) and not bullet.trick then
        local chain = param.VariableChainDmageRate[math.min(bullet.chain + 1, #param.VariableChainDmageRate)]
        if chain and chain > 1 then
            scale(attack, "_Attack", chain)
        end
    end

    for _, key in ipairs(status) do
        scale(attack, key, cond)
    end
end

-- cBoostDashShoot.shoot (0x5cb82a3–0x5cb8460).
function shots.direction(p, angle)
    local transform = p.hunter:call(core.API.character_object):call(core.API.object_transform)
    local ahead = weapon.forward(p)
    local up = transform:call(API.up)
    local rad = math.rad(angle)
    local f, u = math.cos(rad), math.sin(rad)
    return Vector3f.new(ahead.x * f + up.x * u, ahead.y * f + up.y * u, ahead.z * f + up.z * u)
end

-- shootShellBoost (0x5cb84d0) and cBoostKickUpShoot.shootShell (0x8d5b740).
function shots.fire(wp, p, s, dash)
    if dash and dash.ammo <= 0 then
        return
    end

    local arg = wp.arg(p)
    local target = arg:call(wp.api.target)
    local gun = p.handling
    local old, layer = gun:call(API.current), gun:get_field("_ActionShellTypeLayer")
    local count = dash and 1 or s.count + 1
    local aim = dash and arg:call(wp.api.aim) or false
    if dash and not aim and s.name == "cBoostDashShoot" then
        local pos, dir = core.position(p.hunter), shots.direction(p, dash.recoil)
        target = Vector3f.new(pos.x + 20 * dir.x, pos.y + 1 + 20 * dir.y, pos.z + 20 * dir.z)
    end

    local direction = core.nullable_vec3()
    local reload = dash and gun:get_field("_ShootAmmoReloadType")
    gun:call(API.select, dash and driver or s.ammo, dash and sub or base)

    if dash then
        wp.driver_reload = dash.ammo == param.BoostBulletInfo.MaxAmmo and full or other
    end

    local ok, object = pcall(gun.call, gun, API.fire, target, aim, count, dash ~= nil or count > 1, direction, dash == nil)
    wp.driver_reload = nil
    gun:call(API.select, old, layer)

    if dash then
        gun:set_field("_ShootAmmoReloadType", reload)
    end

    if not ok then
        error(object)
    end

    if object then
        remember(wp, object)

        if dash then
            dash.ammo = dash.ammo - 1
            wp.vibrate(param.ShootBoostVibration)
        end
    end
end

function shots.reset(wp)
    wp.bullets = {}
    wp.driver_reload = nil
end

function shots.install(wp)
    shots.reset(wp)

    function wp.shot_rate(info)
        return motion_rate(wp, info)
    end

    -- setSpecialShellReloadedType (0xa5f6d3).
    function wp.shot_effects(p)
        if wp.driver_reload and p.handling:call(API.current) == driver then
            p.handling:set_field("_ShootAmmoReloadType", wp.driver_reload)
        end
    end

    local td = sdk.find_type_definition(wp.owner)

    local function local_gun(args)
        local p = wp.player()
        return p and core.same(p.handling, sdk.to_managed_object(args[2]))
    end

    sdk.hook(td:get_method(API.recoil), function(args)
        if local_gun(args) then
            local kind = sdk.to_int64(args[3]) & 0xffffffff
            if kind >= 0x80000000 then
                kind = sdk.to_managed_object(args[2]):call(wp.api.selected)
            end

            local map = recoil[kind]

            if kind == dragon then
                local class = wp.state and not wp.state.name and wp.state.class
                map = (class == "cAddShootStart" or wp.step_recoil(args[1])) and dragon_heavy or airborne[class] and dragon_air
            end

            if map then
                thread.get_hook_storage().recoil = map
            end
        end
    end, function(retval)

        local map = thread.get_hook_storage().recoil
        local type = map and map[sdk.to_int64(retval) & 0xffffffff]
        return type and sdk.to_ptr(type) or retval
    end)

    -- getShootShellIndex (0x10242c8, 0x10242e8). Variable shots set WPGUN_USE_DRAGON_CHARGE_SHELL.
    sdk.hook(td:get_method(API.index), function(args)
        if local_gun(args) then
            local id = sdk.to_int64(args[3]) & 0xffffffff

            if id == wp.counter_bullet then
                thread.get_hook_storage().index = parry_index
            elseif id == driver and wp.driver_reload then
                thread.get_hook_storage().index = 73
            elseif id == dragon then
                local s = wp.state
                local variable = s and s.variable and s.category == 2 and s.index >= 9 and s.index <= 15
                if wp.charged_step or variable and rates.chaser(wp, wp.player()) or not variable and wp.dragon_fired then
                    thread.get_hook_storage().index = 67
                end
            end
        end
    end, function(retval)

        local index = thread.get_hook_storage().index
        return index and sdk.to_ptr(index) or retval
    end)

    -- Weapon.evShell_PostShoot selects ATTACK_PARRY_GET from this result (0x6067e3b, beta 0x1023854).
    sdk.hook(td:get_method(API.after), function(args)
        if local_gun(args) then
            thread.get_hook_storage().parry = core.guard("Light Bowgun shell", remember, wp, sdk.to_managed_object(args[3]))
        end
    end, function(retval)

        return thread.get_hook_storage().parry and sdk.to_ptr(1) or retval
    end)

    sdk.hook(td:get_method(API.hit), function(args)
        if local_gun(args) then
            core.guard("Light Bowgun damage", damage, wp, sdk.to_managed_object(args[3]))
        end
    end)
end

return shots
