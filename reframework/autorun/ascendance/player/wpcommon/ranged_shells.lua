local core = require("ascendance.core")
local shell = require("ascendance.player.wpcommon.shell")
local weapon = require("ascendance.player.wpcommon.weapon")
local ranged = {}

local API = core.api {
    setup = { "app.mcShellPlPenetrateHit", "onSetup()" },
    step = { "app.mcShellPlPenetrateHit", "update(System.Single)" },
    first = { "app.mcShellPlPenetrateHit", "evAttackHitPre(app.HitInfo)" },
    hunter = { "app.mcShellPlPenetrateHit", "getHunter()" },
    start = { "app.mcShellColHit", "onStart()" },
    pre = { "app.mcShellColHit", "evAttackPreProcess(app.HitInfo)" },
    end_shell = { "app.AppShell", "doOnDestroy()" },
    shell = { "ace.mcShellBase", "get_Shell()" },
    hash = { "ace.ShellBase", "get_NameHash()" },
    destroying = { "ace.ShellBase", "isRequestDestroy()" },
    object = { "via.Component", "get_GameObject()" },
    delta = { "via.Component", "get_DeltaTime()" },
    set_position = { "via.Transform", "set_Position(via.vec3)" },
    old = { "ace.mcShellMoveBase", "get_OldPos()" },
    direction = { "ace.mcShellMoveBase", "get_LastMoveDir()" },
    position = { "app.HitInfo", "get_Position()" },
    target = { "app.HitInfo", "get_DamageOwner()" },
    body = { "app.HitInfo", "get_DamageObj()" },
    tag = { "via.GameObject", "get_TagValue()" },
    data = { "app.HitInfo", "get_AttackData()" },
    attack = { "app.HitInfo", "get_AttackCollidable()" },
    damage = { "app.HitInfo", "get_DamageCollidable()" },
    shape = { "via.physics.Collidable", "get_TransformedShape()" },
    previous = { "via.physics.ContinuousSphereShape", "get_PreviousSphere()" },
    sphere = { "via.physics.ContinuousSphereShape", "get_Sphere()" },
    center = { "via.Sphere", "get_Center()" },
    radius = { "via.Sphere", "get_Radius()" },
    query = { "ace.RaycastManager`1<app.RAY_CAST_TYPE>", "createAppQueryInfo(System.Int32)" },
    cast = { "ace.RaycastManagerBase",
        "castSphereImmediate(ace.RaycastManagerBase.cQueryInfo, via.vec3, via.vec3, System.Single, System.Action`1<via.physics.ShapeCastResult>)" },
    count = { "via.physics.ShapeCastResult", "get_NumContactPoints()" },
    point = { "via.physics.ShapeCastResult", "getContactPoint(System.UInt32)" },
    collider = { "via.physics.ShapeCastResult", "getContactCollidable(System.UInt32)" },
    pose = { "via.physics.RequestSetCollider", "updatePose(System.UInt32, System.UInt32)" },
    registered = { "via.physics.RequestSetCollider", "isRegisteredRequestSet(System.UInt32, System.UInt32)" },
    attack_id = { "app.mcShellColHit", "getAttackCollisionID()" },
    gun_rate = { "app.mcShellPlGun", "getAttackRate(app.HitInfo, app.Hit.HIT_TIMING)" },
    heavy = { "app.cShellminiParamPlGun", "get_IsHeavy()" },
    begin_rate = { "app.cShellminiParamPlGun", "get_SkillBallisticBeginDistRate()" },
    end_rate = { "app.cShellminiParamPlGun", "get_SkillBallisticEndDistRate()" },
    minimum = { "via.Range", "getMin()" },
    maximum = { "via.Range", "getMax()" },
    catalog = { "app.PlayerManager", "get_Catalog()" },
    params = { "app.cPlayerCatalogHolder", "get_Wp12ActionParam()" },
    common = { "app.user_data.WpGunActionParamBase", "get_GunCommonParam()" },
    slash = { "app.mcShellPlGunSlashBlast", "onSetup()" },
    owner = { "ace.ShellBase", "get_ShellOwner()" },
    weapon = { "app.HunterCharacter", "get_Weapon()" },
    curve = { "app.AppAnimationCurve", ".ctor()" },
    append = { "via.AnimationCurve", "appendKey(via.KeyFrame)" },
    minimum_value = { "via.AnimationCurve", "set_MinValue(System.Single)" },
    maximum_value = { "via.AnimationCurve", "set_MaxValue(System.Single)" },
    loop_start = { "via.AnimationCurve", "set_LoopStartTime(System.Single)" },
    loop_end = { "via.AnimationCurve", "set_LoopEndTime(System.Single)" },
    loop_count = { "via.AnimationCurve", "set_LoopCount(System.UInt32)" },
    loop_wrap = { "via.AnimationCurve", "set_LoopWrapNo(System.Int32)" },
}

local ray = core.enum("app.RAY_CAST_TYPE", "ATTACK_GET_PLAYER_ALL")
local pass = core.enum("app.Hit.RESULT", "PASS")
local bow = core.enum("app.WeaponDef.TYPE", "BOW")
local heavy = core.enum("app.WeaponDef.TYPE", "HEAVY_BOWGUN")
local unset = core.enum("app.Hit.HIT_TIMING", "MAX")
local close = core.enum("app.Hit.HIT_TIMING", "JUST_BEFORE")
local critical = core.enum("app.Hit.HIT_TIMING", "JUST")
local far = core.enum("app.Hit.HIT_TIMING", "JUST_AFTER")
local collider_index = sdk.find_type_definition("app.mcShellPlWp11Arrow"):get_field("_OverwriteColliderIndex")
local cooldown = {}

-- ShellList._ShellNameHash and PlPenetrateHitContinuous._HitCooldownTime
for frames, names in pairs({
    [3] = { 3229520939, 900058040, 1142140901, 3685953304, 911645478, 3240009249, 826979680,
        655011008, 2486577758, 1997034299, 3280590430, 366341680, 2638092090, 3665369383,
        1302189284, 1524037719, 337624778 },
    [5] = { 360860532, 747519045, 818797347, 2553124920, 2657553749, 4232455787, 304221273,
        2061164259, 350410328, 765908179, 3162104878 },
    [8] = { 689575799, 2477941813, 1701259828, 2144493395, 1735911171 },
    [1.8] = { 934110709, 2512326039 },
    [1.5] = { 1250056340, 1878075465 },
    [1.3] = { 2216609878, 3505314146 },
    [1] = { 2526287549, 736955883, 142566686, 3741797103, 3166588246, 2100159447, 319315271,
        2019810923, 1942869252 },
}) do

    for _, name in ipairs(names) do
        cooldown[name] = frames
    end
end

local by_part, by_col, by_shell, by_gun = {}, {}, {}, {}
local players = {}
local compressed = {}
local caps = { [0] = "_Penetrate_MaxHitNum", "_PenetrateLv2_MaxHitNum", "_PenetrateLv3_MaxHitNum" }
local speed

local function speed_curve(data)
    local curve = sdk.create_instance("app.AppAnimationCurve"):add_ref()
    curve:call(API.curve)
    curve:call(API.minimum_value, data.MinValue)
    curve:call(API.maximum_value, data.MaxValue)

    for _, bytes in ipairs(data.Keys) do
        local key = ValueType.new(sdk.find_type_definition("via.KeyFrame"))
        local raw = bytes:gsub("..", function(pair) return string.char(tonumber(pair, 16)) end)

        for i = 0, 12, 4 do
            local value = string.unpack("<I4", raw, i + 1)
            key:write_dword(i, value)
        end

        curve:call(API.append, key)
    end

    curve:call(API.loop_start, data.LoopStartTime)
    curve:call(API.loop_end, data.LoopEndTime)
    curve:call(API.loop_count, data.LoopCount)
    curve:call(API.loop_wrap, data.LoopWrapNo)
    return curve
end

local function gun_params()
    local manager = sdk.get_managed_singleton("app.PlayerManager")
    local catalog = manager and manager:call(API.catalog)
    local params = catalog and catalog:call(API.params)
    return params and params:call(API.common)
end

-- evAtkPreProcess (0xfc35c7, 0xfc363d) selects both parameters before sampling at hit count minus one.
local function pierce(row, storage)
    local params = gun_params()
    if not params then
        return
    end

    local data = row.wp.data.param.GunCommonParam02
    local cap = caps[row.gun:get_field("_ShellLevel")] or caps[0]
    speed = speed or speed_curve(data.CompressPenetrate_SpeedCurve)
    storage.changes = {}
    row.wp.replace(storage, params, cap, data["Compress" .. cap:sub(2)])
    row.wp.replace(storage, params, "_Penetrate_SpeedCurve", speed)
end

-- mcShellPlGunSlashBlast.onSetup (0xb8c7313) samples its rotation after the base class sets up the attachment.
local function slash(wp, hash, args, storage)
    local p = wp.player()
    local object = p and sdk.to_managed_object(args[2]):call(API.shell)
    if not object or object:call(API.hash) & 0xffffffff ~= hash then
        return
    end

    local gun = p.hunter:call(API.weapon)
    if gun and core.same(object:call(API.owner), gun:call(API.object)) then
        local params = gun_params()
        local offset = wp.data.param.GunCommonParam02.CompressSlashBlastOffsetRot
        storage.changes = {}
        wp.replace(storage, params, "_SlashBlastOffsetRot", Vector2f.new(offset[1], offset[2]))
    end
end

local function restore(result)
    local storage = thread.get_hook_storage()
    if storage.changes then
        core.guard("Compressed ammo parameters", weapon.restore, storage)
    end

    return result
end

local function forget(row)
    by_part[row.part:get_address()] = nil
    by_col[row.col:get_address()] = nil
    by_shell[row.shell:get_address()] = nil

    if row.gun then
        by_gun[row.gun:get_address()] = nil
    end
end

function ranged.reset(wp)
    for _, row in pairs(by_shell) do
        if row.wp == wp then
            forget(row)
        end
    end
end

local function setup(part)
    local object = part:call(API.shell)
    local hash = object:call(API.hash) & 0xffffffff
    local delay = cooldown[hash]
    if not delay or not part:get_field("_IsMasterShell") then
        return
    end

    for wp in pairs(players) do
        local p = wp.player()
        if p and core.same(p.hunter, part:call(API.hunter)) then
            local col = part:get_field("_ShellColHit")
            local move = part:get_field("_ShellMove")
            if not col or not move then
                return
            end

            local old = by_shell[object:get_address()]
            if old then
                forget(old)
            end

            local row = {
                wp = wp, part = part, col = col, move = move, shell = object, delay = delay,
                transform = object:call(API.object):call(core.API.object_transform),
                delta = object:call(API.delta), targets = {}, casts = {},
            }

            if wp.type == bow then
                row.arrow = shell.component(object, "app.mcShellPlWp11Arrow")
            else
                row.gun = shell.component(object, "app.mcShellPlGun")
                if row.gun then
                    row.compressed = wp.type == heavy and compressed[hash]
                    by_gun[row.gun:get_address()] = row
                end
            end

            by_part[part:get_address()] = row
            by_col[col:get_address()] = row
            by_shell[object:get_address()] = row
            return
        end
    end
end

local function pose(row)
    local req = row.col:get_field("_ReqSetCol")
    if not req then
        return
    end

    local id = row.col:call(API.attack_id)
    local index = row.arrow and collider_index:get_data(row.arrow)
    if index and index:get_field("_HasValue") and req:call(API.registered, 0, index:get_field("_Value")) then
        id = index:get_field("_Value")
    end

    if id >= 0 and req:call(API.registered, 0, id) then
        req:call(API.pose, 0, id)
    end
end

-- mcShellPlPenetrateHitContinuous.getTimeOfImpact, 0xc17020
local function impact(row, info, reverse)
    local attack = info:call(API.attack)
    local damage = info:call(API.damage)
    if not attack or not damage then
        return
    end

    local key = attack:get_address()

    if reverse then
        key = -key
    end

    local hits = row.casts[key]
    if not hits then
        local shape = attack:call(API.shape)
        if not shape or not shape:get_type_definition():is_a("via.physics.ContinuousSphereShape") then
            return
        end

        local sphere = shape:call(API.sphere)
        local from, to = shape:call(API.previous):call(API.center), sphere:call(API.center)

        if reverse then
            from, to = to, from
        end

        local manager = sdk.get_managed_singleton("app.AppRaycastManager")
        local query = manager and manager:call(API.query, ray)
        local result = query and manager:call(API.cast, query, from, to, sphere:call(API.radius), nil)
        hits = {}
        row.casts[key] = hits

        if result then
            for i = 0, result:call(API.count) - 1 do
                local contact = result:call(API.collider, i)
                if contact and not hits[contact:get_address()] then
                    hits[contact:get_address()] = result:call(API.point, i):get_field("TimeOfImpact")
                end
            end
        end
    end

    return hits[damage:get_address()]
end

local function dot(a, b)
    return a.x * b.x + a.y * b.y + a.z * b.z
end

function ranged.timing(component, distance, first, last)
    if component:get_field("_OverwriteHitTiming") == unset then
        component:set_field("_OverwriteHitTiming", distance < first and close or last > 0 and distance > last and far or critical)
    end
end

-- mcShellPlGun.getAttackRate skips the second distance adjustment when TimeOfImpact is present (0xab6a06).
local function gun_rate(row)
    local gun = row.gun
    if gun:get_field("_OverwriteHitTiming") ~= unset then
        return
    end

    local range = gun:get_field("_OverwriteCritRange")
    if range:get_field("_HasValue") then
        local value = range:get_field("_Value")
        ranged.timing(gun, row.distance, value:call(API.minimum), value:call(API.maximum))
    else
        local param = gun:get_field("_ParamGun")
        local heavy = param:call(API.heavy)
        local first = param:get_field(heavy and "_Critical_Begin_Dist" or "_Critical_Begin_Dist_Light")
        local last = param:get_field(heavy and "_Critical_End_Dist" or "_Critical_End_Dist_Light")
        ranged.timing(gun, row.distance, first * param:call(API.begin_rate), last * param:call(API.end_rate))
    end
end

-- mcShellPlPenetrateHitContinuous.evAttackHitPreProcess, 0xc16960
local function hit(row, info)
    if not row.part:get_field("_Enable") then
        return
    end

    local owner = info:call(API.target)
    local key = owner and owner:get_address() or 0
    local delta = row.delta
    local wait = row.targets[key] or 0
    if wait >= delta then
        return pass
    end

    local old = row.move:call(API.old)
    local direction = row.transform:call(core.API.transform_position) - old
    local length = dot(direction, direction)
    local t = length > 0 and math.max(0, math.min(1, dot(info:call(API.position) - old, direction) / length)) or 0
    local earliest = wait / delta
    if t >= earliest then
        t = math.max(earliest, impact(row, info, false) or t)
    else
        local last = impact(row, info, true)
        if not last or earliest > 1 - last then
            return pass
        end

        t = earliest
    end

    local attack = info:call(API.data)
    if not attack or not attack:get_type_definition():is_a("app.cAttackParamPl") then
        return
    end

    local count = row.part:get_field("_HitCount")
    attack:set_field("_OverwriteMultiHitCount", count)
    row.part:set_field("_HitCount", count + 1)
    row.targets[key] = row.delay + delta
    local body = info:call(API.body)
    if not row.rollback and body and body:call(API.tag) & 0x40000 ~= 0 then
        row.rollback = t
    end

    local storage = thread.get_hook_storage()
    local original = row.move:get_field("_MovedDistance")
    local distance = original + (t - 1) * dot(direction, row.move:call(API.direction))

    if row.gun then
        storage.gun_row = row
        row.distance = distance

        if row.compressed and row.wp.player() then
            pierce(row, storage)
        end
    else
        storage.move = row.move
        storage.original = original
        row.move:set_field("_MovedDistance", distance)
    end
end

-- mcShellPlPenetrateHitContinuous.update and mcShellMove.rollbackPosition, 0x8787c0 / 0x878a60
local function step(row)
    if not row.part:get_field("_Enable") or row.shell:call(API.destroying) then
        return
    end

    for owner, wait in pairs(row.targets) do
        row.targets[owner] = wait > 0 and wait - row.delta or nil
    end

    row.delta = row.shell:call(API.delta)

    if next(row.casts) then
        row.casts = {}
    end

    if row.rollback then
        local t = math.max(0, math.min(1, row.rollback))
        row.rollback = nil
        local old = row.move:call(API.old)
        local position = row.transform:call(core.API.transform_position)
        local point = old + (position - old) * t
        local difference = math.abs(dot(point - position, row.move:call(API.direction)))
        row.move:set_field("_MovedDistance", row.move:get_field("_MovedDistance") - difference)
        row.transform:call(API.set_position, point)
        pose(row)
    end
end

function ranged.hooks(wp)
    local installed = next(players)

    if wp.type == heavy and not players[wp] then
        local hashes = wp.data.param.ShellHashes

        for slot = 54, 56 do
            compressed[hashes[slot + 1] & 0xffffffff] = true
        end

        local hash = hashes[73 + 1] & 0xffffffff

        sdk.hook(sdk.find_type_definition("app.mcShellPlGunSlashBlast"):get_method(API.slash), function(args)
            core.guard("Compressed Slicing", slash, wp, hash, args, thread.get_hook_storage())
        end, restore)
    end

    players[wp] = true

    if installed then
        return
    end

    local mini = sdk.find_type_definition("app.mcShellPlPenetrateHit")
    local collision = sdk.find_type_definition("app.mcShellColHit")

    sdk.hook(mini:get_method(API.setup), function(args)
        thread.get_hook_storage().part = sdk.to_managed_object(args[2])
    end, function(retval)

        core.guard("Piercing shell", setup, thread.get_hook_storage().part)
        return retval
    end)

    sdk.hook(collision:get_method(API.start), function(args)
        thread.get_hook_storage().row = by_col[sdk.to_int64(args[2])]
    end, function(retval)

        local row = thread.get_hook_storage().row
        if row then
            core.guard("Piercing shell collider", pose, row)
        end

        return retval
    end)

    sdk.hook(mini:get_method(API.step), function(args)
        local row = by_part[sdk.to_int64(args[2])]
        if row then
            core.guard("Piercing shell update", step, row)
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    sdk.hook(mini:get_method(API.first), function(args)
        if by_part[sdk.to_int64(args[2])] then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    sdk.hook(sdk.find_type_definition("app.mcShellPlGun"):get_method(API.gun_rate), function(args)
        local row = by_gun[sdk.to_int64(args[2])]
        if row and row.distance then
            core.guard("Piercing round range", gun_rate, row)
        end
    end)

    sdk.hook(collision:get_method(API.pre), function(args)
        local row = by_col[sdk.to_int64(args[2])]
        if row and core.guard("Piercing shell impact", hit, row, sdk.to_managed_object(args[3])) == pass then
            thread.get_hook_storage().pass = true
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(retval)

        local storage = thread.get_hook_storage()
        if storage.move then
            storage.move:set_field("_MovedDistance", storage.original)
        elseif storage.gun_row then
            storage.gun_row.distance = nil
        end

        return restore(storage.pass and sdk.to_ptr(pass) or retval)
    end)

    sdk.hook(sdk.find_type_definition("app.AppShell"):get_method(API.end_shell), function(args)
        local row = by_shell[sdk.to_int64(args[2])]
        if row then
            forget(row)
        end
    end)
end

return ranged
