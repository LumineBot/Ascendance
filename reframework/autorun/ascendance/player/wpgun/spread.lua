local core = require("ascendance.core")
local spread = {}

local API = core.api {
    fire = { "app.cHunterWpGunHandling",
        "createShotGunShell(System.Int32, app.cShellShootingInfo, app.cWeaponGunAmmo.AMMO_RELOADED_TYPE, System.Int32, System.Boolean, System.Boolean)" },
    copy = { "app.cShellShootingInfo", ".ctor(app.cShellShootingInfo)" },
    weapon = { "app.HunterCharacter", "get_Weapon()" },
    create = { "app.Weapon", "createShell(System.Int32, app.cShellShootingInfo, System.Action`1<ace.ShellBase>)" },
    pellet = { "app.cHunterWpGunHandling",
        "onCreateShotGunShell(ace.ShellBase, app.cWeaponGunAmmo.AMMO_RELOADED_TYPE, System.Int32, System.Boolean, System.Boolean)" },
    volley = { "app.cHunterWp12Handling", "onShootShotGun(System.Int32)" },
    flag = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    hit = { "app.cHunterWpGunHandling", "doOnHit_AttackPre(app.HitInfo, System.Boolean, System.Boolean)" },
    owner = { "app.HitInfo", "get_AttackOwner()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    hash = { "ace.ShellBase", "get_NameHash()" },
}

local shotgun = core.enum("app.WeaponGunDef.SHELL_TYPE", "SHOT_GUN")
local collision = core.enum("app.HunterDef.CONTINUE_FLAG", "WP_ATTACK_COLLISION_ON")
local compressed = 57 -- Wp12ShellList, WpGunCompressShotGun

-- createShotGunShell (0xa61520). Only the first pellet plays the common effect.
local function fire(p, offsets, args, storage)
    local weapon = p.hunter:call(API.weapon)
    local source = sdk.to_managed_object(args[4])
    if not weapon or not source then
        return
    end

    local reload = sdk.to_int64(args[5]) & 0xffffffff
    local sequence = sdk.to_int64(args[6]) & 0xffffffff
    local hien = sdk.to_int64(args[7]) & 0xff ~= 0
    local skill218 = sdk.to_int64(args[8]) & 0xff ~= 0

    for i, offset in ipairs(offsets) do
        local info = sdk.create_instance("app.cShellShootingInfo"):add_ref()
        info:call(API.copy, source)
        info:set_field("ShootOffsetAngle", Vector2f.new(offset[1], offset[2]))

        if i > 1 then
            local mask = info:get_field("CommonEffectMaskBit")
            mask:set_field("_Value", mask:get_field("_Value") | 1)
            info:set_field("CommonEffectMaskBit", mask)
        end

        storage.shell = weapon:call(API.create, compressed, info, nil)
        storage.fired = true

        if storage.shell then
            p.handling:call(API.pellet, storage.shell, reload, sequence, hien, skill218)
        end
    end

    p.handling:call(API.volley, sequence)
    p.hunter:call(API.flag, collision)
end

function spread.install(wp)
    local gun = sdk.find_type_definition("app.cHunterWpGunHandling")
    local param = wp.data.param.GunCommonParam02

    local scatter = {
        [0] = param.CompressShotGun_ScatterList,
        [1] = param.CompressShotGunLv2_ScatterList,
        [2] = param.CompressShotGunLv3_ScatterList,
    }

    local normal, limit = param.ShotGun_NearHitNum, param.CompressShotGun_NearHitNum
    local hash = wp.data.param.ShellHashes[compressed + 1] & 0xffffffff
    local shell = sdk.typeof("app.AppShell")

    sdk.hook(gun:get_method(API.fire), function(args)
        local shot = wp.firing
        if not shot or shot.mag.index ~= shotgun or sdk.to_int64(args[3]) & 0xffffffff ~= compressed then
            return
        end

        local p = wp.player()
        if p and core.same(p.handling, sdk.to_managed_object(args[2])) then
            local storage = thread.get_hook_storage()
            core.guard("Compressed Spread", fire, p, scatter[shot.mag.level] or scatter[0], args, storage)

            if storage.fired then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end
    end, function(retval)

        local storage = thread.get_hook_storage()
        if storage.fired then
            return sdk.to_ptr(storage.shell and storage.shell:get_address() or 0)
        end

        return retval
    end)

    -- Base 0x5315513 compares against the normal cap. Beta 0xab65ae selects the cap per pellet.
    sdk.hook(gun:get_method(API.hit), function(args)
        local p = wp.player()
        if not p or sdk.to_int64(args[4]) & 0xff == 0 or not core.same(p.handling, sdk.to_managed_object(args[2])) then
            return
        end

        local count = p.handling:get_field("_ShotGunNearHitCount")
        if count < normal or count >= limit then
            return
        end

        local owner = sdk.to_managed_object(args[3]):call(API.owner)
        local pellet = owner and owner:call(API.component, shell)
        if pellet and pellet:call(API.hash) & 0xffffffff == hash then
            p.handling:set_field("_ShotGunNearHitCount", count - (limit - normal))
            thread.get_hook_storage().gun = p.handling
        end
    end, function(retval)

        local handling = thread.get_hook_storage().gun
        if handling then
            handling:set_field("_ShotGunNearHitCount", handling:get_field("_ShotGunNearHitCount") + (limit - normal))
        end

        return retval
    end)
end

return spread
