local core = require("ascendance.core")
local kit = require("ascendance.kit")
local shell = require("ascendance.player.wpcommon.shell")
local weapon = require("ascendance.player.wpcommon.weapon")
local adhesive = {}

local API = core.api {
    enough = { "app.cHunterWp12Handling", "checkEnoughEnergy(app.Wp12Def.ENERGY_BULLET_TYPE)" },
    energy = { "app.Wp12Def.cEnergyBulletInfo", "get_CurrentEnergy()" },
    power = { "app.Wp12Def.cEnergyBulletInfo", "get_PowerEnergyShellType()" },
    param = { "app.cHunterWp12Handling", "get_Wp12Param()" },
    cost = { "app.cHunterWp12Handling", "setUsingEnergy(System.Single)" },
    start = { "app.Wp12Action.cEnergyGrenadeStart", "doEnter()" },
    charge = { "app.Wp12Action.cEnergyGrenadeCharge", "doEnter()" },
    character = { "app.cHunterActionBase", "get_Chara()" },
    give_up = { "app.HunterCharacter", "requestGiveUpRidePorter()" },
    weapon = { "app.HunterCharacter", "get_Weapon()" },
    shell_owner = { "ace.ShellBase", "get_ShellOwner()" },
    catalog = { "app.PlayerManager", "get_Catalog()" },
    params = { "app.cPlayerCatalogHolder", "get_Wp12ActionParam()" },
    aim = { "app.cHunterWp12Handling", "updateEnergyModeAimRange()" },
    gun_setup = { "app.mcShellPlGun", "onSetup()" },
    create = { "app.Weapon", "createShell(System.Int32, app.cShellShootingInfo, System.Action`1<ace.ShellBase>)" },
    setup = { "app.mcShellPLConstraintSync", "onSetup()" },
    hunter = { "app.mcShellPLConstraintSync", "getHunter()" },
    packet = { "app.mcShellPLConstraintSync", "get_PacketInfo()" },
    object = { "ace.mcShellBase", "get_Shell()" },
    hash = { "ace.ShellBase", "get_NameHash()" },
    unique = { "app.AppShell", "get_ShellUniqueIndex()" },
    expire = { "app.AppShell", "forceLifeEnd()" },
    dead = { "ace.ShellBase", "isRequestDestroy()" },
    game_object = { "via.Component", "get_GameObject()" },
    rotation = { "via.Transform", "get_Rotation()" },
    passing = { "ace.mcShellCallChildShellBase", "get_PassingInfo()" },
    first = { "app.cShellPassingInfo", "get_HitInfo()" },
    copy = { "app.HitInfo", "copy(app.HitInfo)" },
    normal = { "app.HitInfo", "get_Normal()" },
    rotate = { "app.ConstraintUpdater", "setOffsetRotationQuat(via.Quaternion)" },
    damage = { "app.HitInfo", "get_DamageData()" },
    hit_id = { "app.HitInfo", "get_HitID()" },
    attack = { "app.HitInfo", "get_AttackData()" },
    source = { "app.HitInfo", "get_AttackObj()" },
    owner = { "app.HitInfo", "get_AttackOwner()" },
    tag = { "via.GameObject", "get_TagValue()" },
    part = { "via.GameObject", "getComponent(System.Type)" },
    kind = { "app.mcShellPlGun", "get_ShellType()" },
    pre = { "app.mcShellColHit", "evDamagePreProcess(app.HitInfo)" },
    process = { "app.mcShellColHit", "evDamageProcess(app.HitInfo)" },
    blast = { "app.mcShellCallChildShell", "createCustomChildShell(ace.cShellShootingInfoBase, app.AppShellDef.CUSTOM_INDEX)" },
    find = { "app.EnemyManager", "findEnemy_UniqueIndex(System.Int32)" },
    enemy = { "app.cEnemyManageInfo", "get_Object()" },
    valid = { "via.GameObject", "get_Valid()" },
    browser = { "app.cEnemyManageInfo", "get_Browser()" },
    ready = { "app.cEnemyBrowser", "get_IsContextValid_DoneSetupEnd()" },
    sleep = { "app.cEnemyBrowser", "get_IsSleep()" },
    self_sleep = { "app.cEnemyBrowser", "get_IsSleepSelf()" },
}

local grenade = core.enum("app.WeaponGunDef.SHELL_PARAM_TYPE", "ENERGY_GRENADE")
local blast = core.enum("app.WeaponGunDef.SHELL_PARAM_TYPE", "ENERGY_GRENADE_BLAST")
local custom = core.enum("app.AppShellDef.CUSTOM_INDEX", "INDEX_1")
local failure = core.enum("app.Hit.RESULT", "FAILURE")
local power = core.enum("app.Wp12Def.ENERGY_BULLET_TYPE", "POWER")
local counter = core.enum("app.BowgunEnergyShellType.POWER", "ESP_000")
local none = core.enum("ace.ShellDef.ShellDestroyRequestType", "NONE")
local lifespan = core.enum("ace.ShellDef.ShellDestroyRequestType", "LIFESPAN")
local by_col, by_gun, attached = {}, {}, {}

-- checkEnoughEnergy (0x2e3225) reserves Wyvernrail's charge before checking the counter.
local function check_power(wp, p, cost)
    local rail = wp.rail

    if wp.adhesive_enabled(p) then
        thread.get_hook_storage().enough = p.handling:get_field("_EnergyBulletInfo"):call(API.energy) >= cost
    elseif rail and rail.charging and core.same(rail.handling, p.handling) then
        local info = p.handling:get_field("_EnergyBulletInfo")
        if info:call(API.power) == counter then
            local data = p.handling:call(API.param):get_field("_ParryBullet_BasicData")
            thread.get_hook_storage().enough = info:call(API.energy) - rail.cost >= data:get_field("_MinUseEnergy")
        end
    end
end

-- checkEnoughEnergy (0x2e3259), cEnergyGrenadeStart and cEnergyGrenadeCharge (0x78884aa, 0xa5a5d4c).
local function energy_hooks(wp)
    local cost = wp.data.param.EnergyGrenade2Bullet_BasicData.MinUseEnergy

    sdk.hook(sdk.find_type_definition(wp.owner):get_method(API.enough), function(args)
        local p = sdk.to_int64(args[3]) & 0xffffffff == power and wp.player()
        if p and core.same(p.handling, sdk.to_managed_object(args[2])) then
            core.guard("Ignition power shot energy", check_power, wp, p, cost)
        end
    end, function(result)

        local enough = thread.get_hook_storage().enough
        if enough ~= nil then
            return sdk.to_ptr(enough and 1 or 0)
        end

        return result
    end)

    local function enter(owner, method, start)
        sdk.hook(sdk.find_type_definition(owner):get_method(method), function(args)
            local p = wp.player()
            if p and core.same(p.hunter, sdk.to_managed_object(args[2]):call(API.character)) and wp.adhesive_enabled(p) then
                thread.get_hook_storage().player = p
            end
        end, function(result)

            local p = thread.get_hook_storage().player
            if p then
                p.handling:call(API.cost, cost)

                if start then
                    p.hunter:call(API.give_up)
                end
            end

            return result
        end)
    end

    enter("app.Wp12Action.cEnergyGrenadeStart", API.start, true)
    enter("app.Wp12Action.cEnergyGrenadeCharge", API.charge, false)
end

-- The native aim and yaw calculations read the shared catalog directly (0x635618, 0xb17030).
local function tune(wp, storage, spread)
    local manager = sdk.get_managed_singleton("app.PlayerManager")
    local catalog = manager and manager:call(API.catalog)
    local params = catalog and catalog:call(API.params)
    if not params then
        return
    end

    storage.changes = {}
    local data = wp.data.param

    if spread then
        wp.replace(storage, params, "_EnergyGrenadeBullet_SpreadRandomY", data.EnergyGrenade2Bullet_SpreadRandomY)
    else
        wp.replace(storage, params, "_EnergyGrenadeBullet_SpreadRange", data.EnergyGrenade2Bullet_SpreadRange)
        wp.replace(storage, params, "_EnergyGrenadeBullet_MaxRange", data.EnergyGrenade2Bullet_MaxRange)
    end
end

local function range_hooks(wp)
    local function restore(result)
        local storage = thread.get_hook_storage()
        if storage.changes then
            core.guard("Adhesive Wyvernblast parameters", weapon.restore, storage)
        end

        return result
    end

    sdk.hook(sdk.find_type_definition(wp.owner):get_method(API.aim), function(args)
        local p = wp.player()
        if p and core.same(p.handling, sdk.to_managed_object(args[2])) and wp.adhesive_enabled(p) then
            core.guard("Adhesive Wyvernblast range", tune, wp, thread.get_hook_storage(), false)
        end
    end, restore)

    local hashes = wp.data.param.ShellHashes
    local flying = { [hashes[84]] = true, [hashes[85]] = true, [hashes[86]] = true }

    sdk.hook(sdk.find_type_definition("app.mcShellPlGun"):get_method(API.gun_setup), function(args)
        local p = wp.player()
        if p then
            local object = sdk.to_managed_object(args[2]):call(API.object)
            if object and flying[object:call(API.hash) & 0xffffffff] then
                local gun = p.hunter:call(API.weapon)
                if gun and core.same(object:call(API.shell_owner), gun:call(API.game_object)) then
                    core.guard("Adhesive Wyvernblast spread", tune, wp, thread.get_hook_storage(), true)
                end
            end
        end
    end, restore)
end

local function current(row)
    return row.object:call(API.unique) == row.unique
end

local function forget(row)
    by_col[row.col] = nil
    by_gun[row.gun] = nil

    for i, item in ipairs(attached) do
        if row == item then
            table.remove(attached, i)
            break
        end
    end
end

local function explode(row, forced)
    local transform = row.object:call(API.game_object):call(core.API.object_transform)
    local info = shell.info(transform:call(core.API.transform_position), forced and transform:call(API.rotation))
    row.child:call(API.blast, info, custom)
end

-- mcShellPlGunEnergyGrenade2Const.onForceDelete (0xcafbf60) skips shells already expiring.
local function remove(row, forced)
    forget(row)

    if current(row) and not core.same(row.object:get_field("_DestroyRequestType"), lifespan) then
        if forced then
            explode(row, true)
        end

        shell.destroy(row.object, none)
    end
end

-- mcShellPlGunEnergyGrenade2Const.onSetup, 0xcafb7ca.
local function setup(wp, sync)
    local object = sync:call(API.object)
    if object:call(API.hash) & 0xffffffff ~= wp.data.param.ShellHashes[90] then
        return
    end

    local p = wp.player()
    if not p or not core.same(sync:call(API.hunter), p.hunter) then
        return
    end

    local gun = shell.component(object, "app.mcShellPlGun")
    local col = shell.component(object, "app.mcShellColHit")
    local child = shell.component(object, "app.mcShellCallChildShell")
    if not gun or not col or not child then
        return
    end

    local row = {
        object = object,
        unique = object:call(API.unique),
        sync = sync,
        gun = gun:get_address(),
        col = col:get_address(),
        child = child,
        hits = { [0] = true },
        count = 0,
        delay = 0,
    }

    local passing = child:call(API.passing)
    local hit = passing and passing:call(API.first)
    if hit then
        local copy = sdk.create_instance("app.HitInfo"):add_ref()
        copy:call(API.copy, hit)
        child:set_field("_ConditionalAttackHitInfo", copy)
        local damage = copy:call(API.damage)
        if damage and damage:get_type_definition():is_a("app.cDamageParamEm") then
            row.enemy = damage:get_field("UniqueIndex")
        end
    end

    local mesh = shell.component(object, "app.mcShellMeshAttach")
    if mesh then
        child:set_field("_AttachInfo", mesh:get_field("_AttachInfo"))

        -- mcShellPlGun.onSetup (0xb16eab) rotates around AxisZ by the hit normal's yaw.
        local updater = object:call(API.game_object):call(API.part, sdk.typeof("app.ConstraintUpdater"))
        if hit and updater and updater:get_field("_ConstrainObject") then
            local angle = kit.angle_to(p, hit:call(API.normal), Vector3f.new(0, 0, 1))
            local half = math.rad(angle) * 0.5
            updater:call(API.rotate, Quaternion.new(math.cos(half), 0, 0, math.sin(half)))
        end
    end

    if by_gun[row.gun] then
        forget(by_gun[row.gun])
    end

    if #attached >= wp.data.param.EnergyGrenade2ConstMaxNum then
        remove(attached[1], true)
    end

    by_col[row.col], by_gun[row.gun] = row, row
    attached[#attached + 1] = row
end

local function update(row, dt)
    if not current(row) or row.object:call(API.dead) then
        forget(row)
        return
    end

    row.delay = math.max(0, row.delay - dt)
    local packet = not row.enemy and row.sync:call(API.packet)
    local index = row.enemy or packet and packet:get_field("EmUniqeIndex")
    if not index or index == -1 then
        return
    end

    local manager = sdk.get_managed_singleton("app.EnemyManager")
    local enemy = manager and manager:call(API.find, index)
    local object = enemy and enemy:call(API.enemy)
    local browser = object and object:call(API.valid) and enemy:call(API.browser)
    if browser and browser:call(API.ready) and (browser:call(API.sleep) or browser:call(API.self_sleep)) then
        row.object:call(API.expire)
    end
end

-- evDmgHitPre (0xcafbd10) rejects grenade chains, sensors and non-player attacks.
local function blocked(row, info)
    if not current(row) or row.delay > 0 or row.object:get_field("_LifeTimer"):get_field("_IsTimeOut") then
        return true
    end

    local owner = info:call(API.owner)
    local attack = info:call(API.attack)
    if not owner or owner:call(API.tag) & 0x210000 == 0 or not attack
        or not attack:get_type_definition():is_a("app.cAttackParamPl") or attack:get_field("_IsSensor") then
        return true
    end

    local source = info:call(API.source)
    local object = source and source:call(API.part, sdk.typeof("app.AppShell"))
    local gun = object and shell.component(object, "app.mcShellPlGun")
    local kind = gun and gun:call(API.kind)
    return kind == grenade or kind == blast
end

-- hitDetonate (0xcafbb90) uses the lifespan child for the final explosion.
local function detonate(param, row, info)
    local id = info:call(API.hit_id)
    if row.hits[id] or row.delay > 0 or row.count >= param.EnergyGrenade2MaxDamegeCount or not current(row) then
        return
    end

    row.hits[id] = true
    row.count = row.count + 1
    if row.count == param.EnergyGrenade2MaxDamegeCount then
        row.object:call(API.expire)
    else
        explode(row)
        row.delay = param.EnergyGrenade2DamageIntervalTime
    end
end

function adhesive.step(key, delta)
    local row = by_gun[key]
    if row then
        core.guard("Adhesive Wyvernblast", update, row, sdk.to_float(delta))
    end
end

function adhesive.finish(key)
    local row = by_gun[key]
    if row then
        forget(row)
    end
end

function adhesive.reset(wp)
    wp.adhesive_gun = nil

    while #attached > 0 do
        remove(attached[#attached], false)
    end
end

function adhesive.install(wp)
    energy_hooks(wp)
    range_hooks(wp)

    -- shootEneryGrenade (0xaac8715, 0xaac8815) shares the two-shot loop and effect mask.
    core.shared_pre("app.Weapon", API.create, function(args)
        if wp.adhesive_gun and core.same(wp.adhesive_gun, sdk.to_managed_object(args[2])) then
            local index = sdk.to_int64(args[3]) & 0xffffffff
            if index == 43 or index == 44 then
                local info = sdk.to_managed_object(args[4])
                if info and info:get_type_definition():is_a("app.cShellShootingInfo") then
                    local offset = wp.data.param.EnergyGrenade2Bullet_ScatterList[index - 42]
                    info:set_field("ShootOffsetAngle", Vector2f.new(offset[1], offset[2]))
                    args[3] = sdk.to_ptr(index == 43 and 83 or 84)
                end
            end
        end
    end)

    sdk.hook(sdk.find_type_definition("app.mcShellPLConstraintSync"):get_method(API.setup), function(args)
        if wp.player() then
            thread.get_hook_storage().sync = sdk.to_managed_object(args[2])
        end
    end, function(result)

        local sync = thread.get_hook_storage().sync
        if sync then
            core.guard("Adhesive Wyvernblast attachment", setup, wp, sync)
        end

        return result
    end)

    local col = sdk.find_type_definition("app.mcShellColHit")
    sdk.hook(col:get_method(API.pre), function(args)
        local row = by_col[sdk.to_int64(args[2])]
        if row and wp.player() and core.guard("Adhesive Wyvernblast hit", blocked, row, sdk.to_managed_object(args[3])) then
            thread.get_hook_storage().blocked = true
        end
    end, function(result)

        return thread.get_hook_storage().blocked and sdk.to_ptr(failure) or result
    end)

    sdk.hook(col:get_method(API.process), function(args)
        local row = by_col[sdk.to_int64(args[2])]
        if row and wp.player() then
            core.guard("Adhesive Wyvernblast detonation", detonate, wp.data.param, row, sdk.to_managed_object(args[3]))
        end
    end)
end

return adhesive
