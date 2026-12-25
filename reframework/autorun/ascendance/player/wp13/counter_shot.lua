local core = require("ascendance.core")
local shell = require("ascendance.player.wpcommon.shell")
local shot = {}

local API = core.api {
    current = { "app.cHunterWpGunHandling", "get_ActionShellType()" },
    select = { "app.cHunterWpGunHandling", "setActionShellType(System.Int32, app.AppActionDef.LAYER)" },
    fire = { "app.cHunterWpGunHandling", "shootShell(via.vec3, System.Boolean, System.Int32, System.Boolean, System.Nullable`1<via.vec3>, System.Boolean)" },
    unique = { "app.AppShell", "get_ShellUniqueIndex()" },
    dead = { "ace.ShellBase", "isRequestDestroy()" },
    object = { "via.Component", "get_GameObject()" },
    right = { "via.Transform", "get_AxisX()" },
    aim = { "via.matrix", "makeXZ(via.vec3, via.vec3, via.vec3)" },
    quaternion = { "via.matrix", "rotateQuaternion(via.mat4)" },
    rotation = { "via.Transform", "get_Rotation()" },
    rotate = { "via.Transform", "set_Rotation(via.Quaternion)" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    context = { "app.EnemyAccessor", "get_ContextEm()" },
    enemy = { "app.cEnemyContext", "get_EmID()" },
    distance = { "app.mcShellPlGunParry", "calcHitDist(via.vec3)" },
    mark = { "app.mcShellPlGunParry", "callExHitMarkEffect(app.AppShellDef.EX_EFFECT_TYPE, System.Int32, System.Single)" },
}

local counter = 45 -- WeaponGunDef.SHELL_TYPE.WP13_PARRY
local base = core.enum("app.AppActionDef.LAYER", "BASE")
local normal = core.enum("app.AppShellDef.EX_EFFECT_TYPE", "EX_A")
local matrix = sdk.find_type_definition("via.matrix")
local aim_matrix, rotation = matrix:get_method(API.aim), matrix:get_method(API.quaternion)

local effects = {
    [core.enum("app.HunterDef.PARRY_STATE", "HIT")] = core.enum("app.AppShellDef.EX_EFFECT_TYPE", "EX_B"),
    [core.enum("app.HunterDef.PARRY_STATE", "SUCCESS")] = core.enum("app.AppShellDef.EX_EFFECT_TYPE", "EX_C"),
}

-- cParryShot.doEnter (0xb22ded0), cShootBase.shootShell (0xbf3cec) and cParryShot.onShoot (0xb22e127).
local function fire(wp, p, target, aim)
    local gun = p.handling
    local old, layer = gun:call(API.current), gun:get_field("_ActionShellTypeLayer")
    local direction = core.nullable_vec3()
    gun:call(API.select, counter, base)
    wp.counter_bullet = counter
    local ok, object = pcall(gun.call, gun, API.fire, target, aim, 1, true, direction, false)
    wp.counter_bullet = nil
    gun:call(API.select, old, layer)

    if not ok then
        error(object)
    end

    if not object then
        return
    end

    local parry = shell.component(object, "app.mcShellPlGunParry")
    if parry then
        parry:set_field("_HitEffectWaitTimer", wp.data.param.ParryHitEffectWaitTime)
        wp.counter_shell = { object = object, unique = object:call(API.unique), parry = parry, hunter = p.hunter }
        local hunter = p.hunter:call(core.API.character_object):call(core.API.object_transform)
        local transform = object:call(API.object):call(core.API.object_transform)

        if aim then
            local dir = target - transform:call(core.API.transform_position)
            if dir:length() >= 1.1920929e-7 then
                dir = dir:normalized()
            end

            local facing = aim_matrix:call(nil, hunter:call(API.right), dir, Vector3f.new(0, 0, 0))
            transform:call(API.rotate, rotation:call(nil, facing))
        else
            transform:call(API.rotate, hunter:call(API.rotation))
        end
    end

    return object
end

local function alive(row)
    return row and row.object:call(API.unique) == row.unique and not row.object:call(API.dead)
end

-- mcShellPlGunParry.onParryEvent (0x5f4329e). Only the Heavy Bowgun creates blast children.
local function event(row, p, state, enemy, pos)
    local effect = effects[state]
    if not effect or not alive(row) or not core.same(p.hunter, row.hunter) then
        return
    end

    local accessor = enemy and enemy:call(API.component, sdk.typeof("app.EnemyAccessor"))
    local context = accessor and accessor:call(API.context)
    if not context then
        return
    end

    local id = context:call(API.enemy)
    local distance = row.parry:call(API.distance, pos)
    row.parry:call(API.mark, effect, id, distance)

    if row.parry:get_field("_IsHitAttack") then
        row.parry:call(API.mark, normal, id, distance)
        row.parry:set_field("_PlayedHitEffect", true)
    end
end

function shot.reset(wp)
    if alive(wp.counter_shell) then
        shell.destroy(wp.counter_shell.object)
    end

    wp.counter_bullet, wp.counter_shell = nil, nil
end

function shot.install(wp)
    function wp.counter_fire(p, target, aim)
        return fire(wp, p, target, aim)
    end

    function wp.counter_event(p, state, enemy, pos)
        event(wp.counter_shell, p, state, enemy, pos)
    end
end

return shot
