local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local motions = require("ascendance.motions")
local weapon = require("ascendance.player.wpcommon.weapon")
local shell = require("ascendance.player.wpcommon.shell")
local adhesive = require("ascendance.player.wp12.adhesive")
local fx = require("ascendance.fx")
local sound = require("ascendance.sound")
local cannon = {}

local API = core.api {
    mouse = { "app.cPlayerCameraOperator", "mouseRotation()" },
    gyro = { "app.cPlayerCameraOperator", "gyroRotation()" },
    character = { "app.cRefByCameraAction", "get_Character()" },
    commands = { "app.cRefByCameraAction", "get_CommandResult()" },
    calc_mouse = { "app.cCameraOperateCalculator", "calcMouse(via.vec2)" },
    result = { "app.cHunterContext", "get_CommandResult()" },
    stick = { "app.cPlayerCommandResult", "get_IsEnableLStick()" },
    moving = { "app.cHunterActionArg", "get_IsEnableInputWorldDir()" },
    input = { "app.cHunterActionArg", "get_ActionInputWorldDir()" },
    aimed = { "app.cHunterContext", "get_IsAim()" },
    pending = { "app.cHunterContext", "get_NextActionArg()" },
    has_mark = { "app.cHunterActionArg", "hasMarkedValue(System.Int32)" },
    marked = { "app.cHunterActionArg", "getMarkedValue(System.Int32)" },
    dir4 = { "app.HunterUtil", "judgeDir4Attack(app.HunterCharacter, System.Boolean, via.vec3, via.vec3, System.Single, System.Single)" },
    dir2 = { "app.HunterUtil", "judgeDir2Attack(app.HunterCharacter, System.Boolean, via.vec3, via.vec3, System.Single)" },
    give_up = { "app.HunterCharacter", "requestGiveUpRidePorter()" },
    gun = { "app.HunterCharacter", "get_Weapon()" },
    hunter_accessory = { "app.HunterCharacter", "get_Accessory()" },
    gun_accessory = { "app.Weapon", "get_Accessory()" },
    transfer = { "app.Weapon", "moveAccessoryFromHunter(System.UInt32, System.UInt32)" },
    accessory = { "app.Weapon", "runDynamicAccessoryAction(app.accessory.cDynamicAction, System.UInt32)" },
    state = { "app.Weapon", "requestAccessoryState(System.Guid, System.Guid, System.UInt32)" },
    barrel = { "app.cHunterWp12Handling", "get_IsDispPowerBarrel()" },
    grenade = { "app.cHunterWp12Handling", "shootEneryGrenade(via.vec3)" },
    init = { "app.accessory.cAccessoryAccessor", ".ctor()" },
    ready = { "app.accessory.cAccessoryAccessor", "get_Ready()" },
    part = { "app.accessory.cAccessoryAccessor", "get_GameObject()" },
    valid = { "via.GameObject", "get_Valid()" },
    joint = { "via.Transform", "getJointByName(System.String)" },
    joint_valid = { "via.Joint", "get_Valid()" },
    position = { "via.Joint", "get_Position()" },
    target = { "app.cHunterActionArg", "get_StartShootTargetPos()" },
    current = { "app.cHunterWpGunHandling", "get_ActionShellType()" },
    select = { "app.cHunterWpGunHandling", "setActionShellType(System.Int32, app.AppActionDef.LAYER)" },
    shoot = { "app.cHunterWpGunHandling", "shootShell(via.vec3, System.Boolean, System.Int32, System.Boolean, System.Nullable`1<via.vec3>, System.Boolean)" },
    unique = { "app.AppShell", "get_ShellUniqueIndex()" },
    dead = { "ace.ShellBase", "isRequestDestroy()" },
    setting = { "ace.ShellBase", "get_Setting()" },
    collision = { "ace.cShellSetupArgs", "get_AttackCollisionID()" },
    object = { "via.Component", "get_GameObject()" },
    set_position = { "via.Transform", "set_Position(via.vec3)" },
    rotation = { "via.Transform", "get_Rotation()" },
    rotate = { "via.Transform", "set_Rotation(via.Quaternion)" },
    direction = { "app.mcShellPlGun", "setShootCameraLookAtDir(via.vec3)" },
    ray = { "app.mcShellColHit", "castRayToStockResult(via.vec3, via.vec3, via.vec3)" },
    collider = { "via.physics.RequestSetCollider", "getCollidable(System.UInt32, System.UInt32, System.UInt32)" },
    shape = { "via.physics.Collidable", "get_Shape()" },
    endpoint = { "via.physics.CapsuleShape", "get_PosB()" },
    shorten = { "via.physics.CapsuleShape", "set_PosB(via.vec3)" },
    parameter = { "app.mcShellCallEffect", "setCommonEffectExternParameter(app.AppShellDef.COMMON_EFFECT_TYPE, System.String, System.Single)" },
    update = { "app.mcShellPlGun", "update(System.Single)" },
    finish = { "app.mcShellPlGun", "onDestroy()" },
    post = { "app.mcShellPlGun", "evAttackHitPost(app.HitInfo)" },
    hit_position = { "app.HitInfo", "get_Position()" },
    shell_mark = { "app.mcShellCallEffect", "callShellHitMarkEffect(app.HitInfo, via.vec3, via.Quaternion)" },
    charge = { "via.effect.script.CreatedEffectContainer", "setExternParameter(System.String, System.Single)" },
    target_object = { "app.HitInfo", "get_DamageOwner()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    context = { "app.EnemyAccessor", "get_ContextEm()" },
    enemy = { "app.cEnemyContext", "get_UniqueIndex()" },
    cast = { "app.AppRaycastManager", "castRayImmediate(app.RAY_CAST_TYPE, via.vec3, via.vec3, System.Action`1<via.physics.CastRayResult>)" },
    contacts = { "via.physics.CastRayResult", "get_NumContactPoints()" },
    contact = { "via.physics.CastRayResult", "getContactCollidable(System.UInt32)" },
    point = { "via.physics.CastRayResult", "getContactPoint(System.UInt32)" },
    owner = { "via.physics.Collidable", "get_GameObject()" },
    mark = { "app.mcShellPlGun", "callHitMarkEffect(app.HitInfo, System.Nullable`1<via.vec3>, System.Nullable`1<via.Quaternion>)" },
}

local driver = 42 -- WeaponGunDef.SHELL_TYPE.BOOST
local base = core.enum("app.AppActionDef.LAYER", "BASE")
local characters = core.enum("app.RAY_CAST_TYPE", "ATTACK_GET_PLAYER_CHARA_ALL")
local body = core.enum("app.AppShellDef.COMMON_EFFECT_TYPE", "BODY_LOOP")
local single = core.enum("app.AppShellDef.COMMON_EFFECT_TYPE", "BODY_SINGLE")
local no_call = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_PORTER_CALL")
local attack = core.enum("app.HunterDef.CONTINUE_FLAG", "WP_ATTACK_COLLISION_ON")
local no_sub = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_CHANGE_SUB_ACTION")
local no_ride = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_PORTER_RIDE")
local no_reset = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_CAMERA_RESET")
local fire = core.enum("app.accessory.Def.Wp12AccessoryList.JointConst", "VFX_Fire")
local power = core.enum("app.accessory.Def.Wp12AccessoryList.JointConst", "VFX_FirePower")
local util = sdk.find_type_definition("app.HunterUtil")
local judge4 = util:get_method(API.dir4)
local judge2 = util:get_method(API.dir2)
local motion_id = sdk.find_type_definition("app.PlayerCommonAction.cHunterActionSingleMotionBase"):get_field("_SetMotionID")
local ending = { [0] = 55, 52, 53, 54 }
local recovery = { [0] = "_MotionMoveFrontSetID", "_MotionMoveBackSetID", "_MotionMoveLeftSetID", "_MotionMoveRightSetID" }
local lock = "attack walk aim sheathe dodge slinger whetstone"

-- Wp12AccessoryList.BoostBulletPartsState, 0x67c4070
local function guid(a, b, c, d)
    local value = ValueType.new(sdk.find_type_definition("System.Guid"))
    value:write_dword(0, a)
    value:write_dword(4, b)
    value:write_dword(8, c)
    value:write_dword(12, d)
    return value
end

local visible = guid(0x092990ca, 0x4cdf421d, 0x6f8d02ab, 0x6c740201)
local hidden = guid(0xd675eb44, 0x44754958, 0xf6309898, 0x2b7b2d8f)

local function holder(accessory, index)
    local slots = accessory and accessory:get_field("_Holder")
    local array = slots and slots:get_field("_Array")
    local slot = array and index < array:get_size() and array:get_element(index)
    return slot and slot:get_type_definition():is_a("app.accessory.cHolder") and slot
end

local function part_object(s)
    local object = s.part and s.part:call(API.ready) and s.part:call(API.part)
    return object and object:call(API.valid) and object
end

-- cBoostAction transfers hunter holder 0 to weapon holder 1. cBoostActionShot acquires it again.
local function attach(p, s, transfer)
    local gun = p.hunter:call(API.gun)
    if not gun or not holder(gun:call(API.gun_accessory), 1) then
        return
    end

    local joint = p.handling:call(API.barrel) and power or fire

    if transfer then
        local source = holder(p.hunter:call(API.hunter_accessory), 0)
        if not source or not source:get_field("_Accessory") then
            return
        end

        gun:call(API.transfer, 0, 1)
    else
        gun:call(API.state, visible, joint, 1)
    end

    local part = sdk.create_instance("app.accessory.cAccessoryAccessor"):add_ref()
    part:call(API.init)
    gun:call(API.accessory, part, 1)
    s.part, s.joint, s.weapon = part, joint, gun
end

local function position(joint)
    return joint and joint:call(API.joint_valid) and joint:call(API.position)
end

local function alive(s)
    return s.beam and s.beam:call(API.unique) == s.unique and not s.beam:call(API.dead)
end

-- cBoostActionShot.shootShell (0x5c00921) skips the magazine and keeps the native hit flags.
local function launch(wp, gun, target, origin)
    local old, layer = gun:call(API.current), gun:get_field("_ActionShellTypeLayer")
    local reload = gun:get_field("_ShootAmmoReloadType")
    gun:call(API.select, driver, base)
    wp.firing_driver = true
    local ok, beam = pcall(gun.call, gun, API.shoot, target, false, 1, true, origin, false)
    wp.firing_driver = nil
    gun:call(API.select, old, layer)
    gun:set_field("_ShootAmmoReloadType", reload)

    if not ok then
        error(beam)
    end

    return beam
end

local function shoot(wp, p, s)
    -- cBoostActionShot.shootShell (0x5c007e2) requires the accessory's nozzle before launch.
    local object = part_object(s)
    local part = object and object:call(core.API.object_transform)
    local nozzle = part and part:call(API.joint, "nozzle")
    local origin = position(nozzle)
    if not origin then
        return
    end

    local arg = wp.arg(p)
    local start = arg:call(API.target)
    local target = start and start:get_field("_HasValue") and start:get_field("_Value") or arg:call(wp.api.target)
    local beam = launch(wp, p.handling, target, core.nullable_vec3(origin))
    if beam then
        s.nozzle = nozzle
        s.beam, s.unique = beam, beam:call(API.unique)
        s.gun = shell.component(beam, "app.mcShellPlGun")
        local weapon_object = s.weapon:call(API.object)
        local gun = weapon_object and weapon_object:call(core.API.object_transform)
        if gun then
            s.fire = gun:call(API.joint, "VFX_Fire")
            s.default_nozzle = gun:call(API.joint, p.handling:call(API.barrel) and "VFX_FirePower" or "VFX_Fire")
            s.ray_start = gun:call(API.joint, "VFX_Eject")
        end
    end
end

-- mcShellPlGunBoost checks ten enemy slots (0xd93770) and the first matching ray contact (0xd93b00).
local function impact(wp, s, info)
    local target = info:call(API.target_object)
    local accessor = target and target:call(API.component, sdk.typeof("app.EnemyAccessor"))
    local context = accessor and accessor:call(API.context)
    local id = context and context:call(API.enemy)
    if not id or not s.shape or not s.direction or not alive(s) then
        return
    end

    local timers = s.timers
    if not timers[id] then
        if s.targets >= 10 then
            return
        end

        timers[id], s.targets = 0, s.targets + 1
    elseif timers[id] > 0 then
        return
    end

    local from = position(s.fire)
    local manager = from and sdk.get_managed_singleton("app.AppRaycastManager")
    local ray = manager and manager:call(API.cast, characters, from, from + s.direction * s.shape:call(API.endpoint).z, nil)
    for i = 0, (ray and ray:call(API.contacts) or 0) - 1 do
        local contact = ray:call(API.contact, i)
        if contact and core.same(contact:call(API.owner), target) then
            local point = ray:call(API.point, i):get_field("Position")
            s.gun:call(API.mark, info, core.nullable_vec3(point), ValueType.new(sdk.find_type_definition("System.Nullable`1<via.Quaternion>")))
            timers[id] = wp.data.param.BoostHitEffectIntervalTime
            return
        end
    end
end

local function capsule(s, hit)
    local req = hit:get_field("_ReqSetCol")
    local settings = s.beam:call(API.setting)
    local collider = req and settings and req:call(API.collider, 0, settings:call(API.collision), 0)
    local shape = collider and collider:call(API.shape)
    if shape and shape:get_type_definition():is_a("via.physics.CapsuleShape") then
        s.shape, s.tip = shape, shape:call(API.endpoint)
    end
end

-- mcShellPlGunEnergyRailGun.onSetup (0x60fc13e) retracts the capsule before its first update.
local function rail_fire(wp, p, target, level)
    local beam = wp.create_rail(p, target)
    if not beam then
        return
    end

    local gun = shell.component(beam, "app.mcShellPlGun")
    local hit = beam:get_field("_ColHitComponent")
    local row = { beam = beam, unique = beam:call(API.unique), level = level, charge = math.min(level * 0.25, 1), elapsed = 0 }

    if hit then
        capsule(row, hit)
    end

    if not gun or not row.shape then
        shell.destroy(beam)
        return
    end

    row.transform = beam:call(API.object):call(core.API.object_transform)
    local dir = target - row.transform:call(core.API.transform_position)
    row.direction = dir:dot(dir) > 0.001 and dir:normalized() or dir
    local weapon = p.hunter:call(API.gun):call(API.object):call(core.API.object_transform)
    row.ray_start = weapon:call(API.joint, "VFX_Eject")
    row.limit = row.tip.z
    wp.rail_shots[gun:get_address()] = row
    row.shape:call(API.shorten, Vector3f.new(0, 0, 0))
    return beam
end

-- mcShellPlGun.update (0xca23b6) sets the effect before mcShellPlGunEnergyRailGun.update extends the shot (0x1ad7ad8).
local function rail_step(wp, row, dt)
    if not alive(row) then
        return
    end

    local length = row.shape:call(API.endpoint).z
    local effect = row.beam:get_field("_CallEffectComponent")
    if effect then
        effect:call(API.parameter, single, "Length", length)
        effect:call(API.parameter, single, "Charge", row.charge)
    end

    local from = position(row.ray_start)
    local hit = row.beam:get_field("_ColHitComponent")
    if from and hit and row.direction:dot(row.direction) > 0 then
        local point = Vector3f.new(0, 0, 0)
        if hit:call(API.ray, from, from + row.direction * row.tip.z, point) then
            row.limit = math.max(0, (point - from):length() - 1.5)
        end
    end

    if row.limit > length then
        local duration = wp.data.param.EnergyRailGunExtendTime
        length = math.min(row.limit, length + row.tip.z * row.elapsed / duration)
        row.elapsed = math.min(duration, row.elapsed + dt)
    else
        length = math.min(row.limit, row.tip.z)
    end

    row.shape:call(API.shorten, Vector3f.new(0, 0, length))
end

local function rail_impact(row, info)
    local effect = row.beam:get_field("_CallEffectComponent")
    if effect and row.beam:call(API.unique) == row.unique then
        local mark = effect:call(API.shell_mark, info, info:call(API.hit_position), row.transform:call(API.rotation))
        if mark then
            mark:call(API.charge, "Charge", row.charge)
        end
    end
end

local function rail_end(wp, key, row, cancel)
    wp.rail_shots[key] = nil

    if row.beam:call(API.unique) == row.unique then
        row.shape:call(API.shorten, row.tip)

        if cancel and not row.beam:call(API.dead) then
            shell.destroy(row.beam)
        end
    end
end

-- mcShellPlGunBoost.update, 0xca1b10
local function steer(wp, p, s)
    local origin = position(s.nozzle)
    if not origin then
        s.nozzle = s.default_nozzle
        origin = position(s.nozzle)
    end

    local dir = wp.arg(p):call(wp.api.camera)
    local object = s.beam:call(API.object)
    local transform = object and object:call(core.API.object_transform)
    if not transform or not origin then
        return
    end

    local scale = math.sqrt(math.max(0, 2 * (1 + dir.z)))
    local turn = dir.z > -0.9999 and Quaternion.new(scale * 0.5, -dir.y / scale, dir.x / scale, 0)
        or Quaternion.new(0, 0, 1, 0)
    transform:call(API.set_position, origin)
    transform:call(API.rotate, turn)

    if s.gun then
        s.direction = dir

        for id, seconds in pairs(s.timers) do
            s.timers[id] = math.max(0, seconds - p.clock)
        end

        s.gun:call(API.direction, dir)
    end

    local hit = s.beam:get_field("_ColHitComponent")
    if hit and not s.shape then
        capsule(s, hit)
    end

    if hit and s.shape then
        -- mcShellPlGun.update (0xca264d) sets the beam length before the next raycast.
        local effect = s.beam:get_field("_CallEffectComponent")
        if effect then
            effect:call(API.parameter, body, "Length", s.shape:call(API.endpoint).z)
        end

        local tip = s.tip
        local from = position(s.ray_start)
        local point = Vector3f.new(0, 0, 0)
        if from and hit:call(API.ray, from, from + dir * tip.z, point) then
            tip = Vector3f.new(0, 0, math.min(tip.z, (point - from):length()))
        end

        s.shape:call(API.shorten, tip)
    end
end

function cannon.prepare(wp, p, s)
    if s.name == "cBoostActionEnd" then
        s.end_motion = motion_id:get_data(s.action)
    end
end

-- cBoostActionEnd (0x5e01a3b) and cBoostActionEndToMove (0x5d4e714) sample input separately.
-- Base doBaseActionEnter (0x87272ac–0x87276e0) copies these fields after the prehook.
local function direction(wp, p, front)
    local context = p.hunter:call(core.API.hunter_context)
    local arg = wp.arg(p)
    if not context:call(API.result):call(API.stick) or not arg:call(API.moving) then
        if front then
            return 1
        end

        local pending = context:call(API.pending)
        return pending:call(API.has_mark, 0) and pending:call(API.marked, 0) or 0
    end

    local aim, input = context:call(API.aimed), arg:call(API.input)
    local look = arg:call(wp.api.camera)
    if front and judge2:call(nil, p.hunter, aim, input, look, front) == 0 then
        return 0
    end

    return judge4:call(nil, p.hunter, aim, input, look, 45.0, 135.0)
end

function cannon.enter(wp, p, s)
    if s.name == wp.primary then
        p.hunter:call(API.give_up)
    elseif s.name == "cBoostActionShot" then
        s.timers, s.targets = {}, 0
        attach(p, s, false)
    elseif s.name == "cBoostActionEnd" then
        s.motion = ending[direction(wp, p, s.move.EnableFrontDeg)] or 52
        wp.replace(s, s.end_motion, "_MotionSetID", wp.motion(s.motion))
    elseif s.name == "cBoostActionEndToMove" then
        -- Base cShootAfterMove lacks the beta's _Dir4 override (0x5d4e965).
        local field = recovery[direction(wp, p)]
        if field then
            local motion = s.action:get_field(field)

            for _, name in pairs(recovery) do
                wp.replace(s, s.action, name, motion)
            end
        end
    end
end

function cannon.exit(wp, p, old, s)
    if not s and wp.rail_shots then
        adhesive.reset(wp)

        for key, row in pairs(wp.rail_shots) do
            rail_end(wp, key, row, true)
        end
    end

    if alive(old) then
        if old.shape then
            old.shape:call(API.shorten, old.tip)
        end

        shell.destroy(old.beam)
    end

    if not old.part or s and s.name == "cBoostActionShot" then
        return
    end

    local object = part_object(old)

    if holder(old.weapon:call(API.gun_accessory), 1) then
        old.weapon:call(API.state, hidden, old.joint, 1)
    end

    local effect = wp.data.effects.ADD_BOOST_BULLET_CANCEL_PARTS
    if object and effect and p and s then
        local handle = fx.play {
            parent = object:call(core.API.object_transform),
            path = effect.path,
            joint = effect.joint,
            externs = effect.externs,
            kind = "weapon",
        }

        fx.switch(handle, "IsCancel", s.name ~= "cBoostActionEnd")

        if effect.sound then
            sound.trigger(p.hunter, effect.sound)
        end
    end
end

function cannon.step(wp, p, s)
    if not s.name then
        local parry = s.class == "cParryShotCharge"
        if parry then
            p.hunter:call(wp.api.carry, no_sub)
        end

        if parry or s.class == "cEnergyGrenadeStart" or s.class == "cEnergyGrenadeCharge" then
            p.hunter:call(wp.api.carry, no_call)
        end

        return
    end

    if p.bank ~= wp.data.bank or p.motion_id ~= s.motion then
        return
    end

    if s.name == wp.primary then
        boost.hold(0)
        p.hunter:call(wp.api.carry, no_call)
        p.hunter:call(wp.api.carry, no_ride)
        p.hunter:call(wp.api.carry, no_reset)
        wp.aim(p, false, 1.0)

        if wp.fired(p, s, "ActionTrg1") then
            attach(p, s, true)
        end

        if part_object(s) then
            s.weapon:call(API.state, visible, s.joint, 1)
        end
    elseif s.name == "cBoostActionShot" then
        boost.hold(0)
        p.hunter:call(wp.api.carry, no_reset)
        wp.aim(p, true, s.move.TurnRate)

        if wp.fired(p, s, "ShootTrg") then
            shoot(wp, p, s)
        end

        if alive(s) then
            steer(wp, p, s)
        end
    elseif s.name == "cBoostActionEnd" then
        p.hunter:call(wp.api.carry, no_reset)
    end
end

function cannon.commands(wp, p, s)
    if s.name == wp.primary or s.name == "cBoostActionShot" then
        wp.parts.claim(lock)

        if p.bank == wp.data.bank and p.motion_id == s.motion then
            if s.name == wp.primary then
                if motions.over(p) then
                    wp.start(p, "cBoostActionShot", lock)
                end
            elseif motions.over(p) or core.command(p, "ATTACK_00") or core.command(p, "DODGE") then
                wp.start(p, "cBoostActionEnd", lock)
            end
        end

        return true
    end
end

function cannon.redirect(wp, p, s, target, category)
    if s and (s.name == wp.primary or s.name == "cBoostActionShot") then
        return category == 2
    end
end

function cannon.recover(wp, p, s)
    if s.name == "cBoostActionEnd" then
        local entry = wp.tracks(p)
        if kit.phase_reached(entry, "PHASE_2", p.frame) or motions.over(p) then
            wp.start(p, "cBoostActionEndToMove", "attack walk")
        end

        return true
    end
end

-- cBoostActionShot (0xc58a30). Mouse limits apply after sensitivity and FOV scaling (0x3b407d).
local function beam_input(wp, camera, mouse)
    local p = wp.player()
    local ref = p and camera:get_field("_Ref")
    if not ref or not core.same(ref:call(API.character), p.hunter) then
        return
    end

    local param = wp.data.param
    local calculator = camera:get_field("_Calculator")
    local option = calculator:get_field("_Option")
    local scope = thread.get_hook_storage()
    scope.changes = {}

    if mouse then
        local delta = ref:call(API.commands):get_field("_MouseDeltaPos")
        local amount = calculator:call(API.calc_mouse, delta)

        local function limit(key, angle, bound)
            if bound > 0 and math.abs(angle) > bound then
                weapon.replace(scope, option, key, option:get_field(key) * bound / math.abs(angle))
            end
        end

        limit("_MouseSensitivityVertical", amount.x, param.BoostMouseVerticalLimit)
        limit("_MouseSensitivityHorizontal", amount.y, param.BoostMouseHorizontalLimit)
    else
        local rate = param.BoostGyroSensitivityRate
        weapon.replace(scope, option, "_GyroSensitivityVertical", option:get_field("_GyroSensitivityVertical") * rate)
        weapon.replace(scope, option, "_GyroSensitivityHorizontal", option:get_field("_GyroSensitivityHorizontal") * rate)
    end
end

local function camera_hook(wp, method)
    sdk.hook(sdk.find_type_definition("app.cPlayerCameraOperator"):get_method(method), function(args)
        local s = wp.state
        if s and s.name == "cBoostActionShot" and s.beam then
            core.guard("Driver aim", beam_input, wp, sdk.to_managed_object(args[2]), method == API.mouse)
        end
    end, function(retval)

        local scope = thread.get_hook_storage()
        if scope.changes then
            core.guard("Driver aim", weapon.restore, scope)
        end

        return retval
    end)
end

function cannon.install(wp)
    camera_hook(wp, API.mouse)
    camera_hook(wp, API.gyro)
    wp.rail_shots = {}
    adhesive.install(wp)

    function wp.rail_fire(p, target, level)
        return rail_fire(wp, p, target, level)
    end

    local gun = sdk.find_type_definition("app.mcShellPlGun")
    sdk.hook(gun:get_method(API.update), function(args)
        local key = sdk.to_int64(args[2])
        local row = wp.rail_shots[key]
        if row and wp.player() then
            core.guard("Wyvernrail beam", rail_step, wp, row, sdk.to_float(args[3]))
        else
            adhesive.step(key, args[3])
        end
    end)

    sdk.hook(gun:get_method(API.finish), function(args)
        local key = sdk.to_int64(args[2])
        local row = wp.rail_shots[key]
        if row then
            core.guard("Wyvernrail end", rail_end, wp, key, row)
        else
            adhesive.finish(key)
        end
    end)

    sdk.hook(gun:get_method(API.post), function(args)
        local row = wp.rail_shots[sdk.to_int64(args[2])]
        local s = wp.state

        if row and wp.player() then
            core.guard("Wyvernrail impact", rail_impact, row, sdk.to_managed_object(args[3]))
        elseif s and s.beam and s.gun and wp.player() and core.same(s.gun, sdk.to_managed_object(args[2])) then
            core.guard("Heavy Bowgun beam impact", impact, wp, s, sdk.to_managed_object(args[3]))
        end
    end)

    -- shootEneryGrenade sets WP_ATTACK_COLLISION_ON on its common exit (0xaac88e1).
    sdk.hook(sdk.find_type_definition(wp.owner):get_method(API.grenade), function(args)
        local p = wp.player()
        if p and core.same(p.handling, sdk.to_managed_object(args[2])) then
            thread.get_hook_storage().grenade = p.hunter

            if wp.adhesive_enabled(p) then
                wp.adhesive_gun = p.hunter:call(API.gun)
            end
        end
    end, function(result)

        local hunter = thread.get_hook_storage().grenade
        if hunter then
            wp.adhesive_gun = nil
            core.guard("Heavy Bowgun grenade", hunter.call, hunter, wp.api.carry, attack)
        end

        return result
    end)
end

return cannon
