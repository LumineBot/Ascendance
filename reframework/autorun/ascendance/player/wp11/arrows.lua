local core = require("ascendance.core")
local boost = require("ascendance.player.common.boost")
local weapon = require("ascendance.player.wpcommon.weapon")
local shell = require("ascendance.player.wpcommon.shell")
local coating = require("ascendance.player.wp11.coating")
local arrows = {}

local API = core.api {
    arg = { "app.cHunterContext", "get_ActionArg()" },
    moving = { "app.cHunterActionArg", "get_IsEnableInputWorldDir()" },
    direction = { "app.cHunterActionArg", "get_ActionInputWorldDir()" },
    aimed = { "app.cHunterContext", "get_IsAim()" },
    camera = { "app.cHunterActionArg", "get_CameraLookAtDir()" },
    root_delta = { "app.HunterCharacter", "adjustMotionRootDelta(via.vec3, via.Quaternion)" },
    dir4 = { "ace.AceUtil", "calcDir4_FBLR(via.vec3, via.vec3, System.Single, System.Single)" },
    gauge = { "app.cHunterWp11Handling", "get_ArrowGauge()" },
    value = { "app.cValueHolderF", "get_Value()" },
    spend = { "app.cValueHolderF", "sub(System.Single, System.Boolean)" },
    charge = { "app.cHunterWp11Handling", "get_ChargeLv()" },
    previous = { "app.cHunterWp11Handling", "get_PrevShotChargeLv()" },
    set_previous = { "app.cHunterWp11Handling", "set_PrevShotChargeLv(app.Wp11Def.CHARGE_LV)" },
    charge_effect = { "app.cHunterWp11Handling", "callChargeEffect()" },
    evade_level = { "app.cHunterSkill", "getSkillDodgeNoHitLv()" },
    no_hit = { "app.HunterCharacter", "startNoHitTimer(System.Single)" },
    off = { "app.HunterCharacter", "offWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    stamina = { "app.HunterCharacter", "get_HunterStamina()" },
    enough = { "app.cHunterStamina", "checkStaminaEnough(System.Single, System.Boolean)" },
    use = { "app.cHunterStamina", "requestUseStaminaTrigger(System.Single)" },
    muzzle = { "app.cHunterWp11Handling", "getMazzlePos()" },
    set_start = { "ace.cShellShootingInfoBase", "set_StartPos(System.Nullable`1<via.vec3>)" },
    target = { "ace.cShellShootingInfoBase", "get_TargetPos()" },
    set_target = { "ace.cShellShootingInfoBase", "set_TargetPos(System.Nullable`1<via.vec3>)" },
    set_rotation = { "ace.cShellShootingInfoBase", "set_StartRot(System.Nullable`1<via.Quaternion>)" },
    cast = { "app.AppRaycastManager",
        "castRayImmediate(app.RAY_CAST_TYPE, via.vec3, via.vec3, System.Action`1<via.physics.CastRayResult>)" },
    points = { "via.physics.CastRayResult", "get_NumContactPoints()" },
    point = { "via.physics.CastRayResult", "getContactPoint(System.UInt32)" },
    weapon = { "app.HunterCharacter", "get_Weapon()" },
    create = { "app.Weapon", "createShell(System.Int32, app.cShellShootingInfo, System.Action`1<ace.ShellBase>)" },
    index = { "app.cHunterWp11Handling", "getShootShellIndex(app.Wp11Def.ARROW_TYPE, System.Boolean)" },
    setup = { "app.cHunterWp11Handling",
        "setupShellArrow(ace.ShellBase, app.Wp11Def.ARROW_TYPE, System.Boolean, System.Boolean, System.Int32)" },
    mini = { "app.mcShellPlWp11Arrow", "setupTsugiya(app.Wp11Def.CHARGE_LV)" },
    critical = { "app.user_data.Wp11ActionParam", "getHomingCriticalParam(app.Wp11Def.ARROW_TYPE)" },
}

-- Wp11Def.ARROW_TYPE and Wp11ShellList._FixedID
local fuse, phoenix, offset = 110, 111, 112
local none = core.enum("app.Wp11Def.CHARGE_LV", "NONE")
local twin = core.enum("app.Wp11Def.ARROW_TYPE", "TWIN")
local volley = core.enum("app.Wp11Def.ARROW_TYPE", "GOSHA_RAPID")
local fired = sdk.find_type_definition("app.Wp11Action.cShotBase"):get_field("_IsShotted")
local dir4 = sdk.find_type_definition("ace.AceUtil"):get_method(API.dir4)
local vec3 = sdk.find_type_definition("via.vec3")
local cardinal = { [0] = 0, math.pi, math.pi / 2, -math.pi / 2 }
local gosha = core.enum("app.Wp11Def.SHOT_STAMINA_RESUME_TYPE", "GOSHA")
local free = core.enum("app.Wp11Def.SHOT_STAMINA_RESUME_TYPE", "ZERO")
local special = core.enum("app.Wp11Def.SHOT_STAMINA_RESUME_TYPE", "SPECIAL")
local charging = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP11_CHARGING")
local phoenix_ids = { 70, 71, 72, 73 }
local offset_ids = { 75, 79, 80, 78 }
local attack_ray = core.enum("app.RAY_CAST_TYPE", "ATTACK_GET_PLAYER")
local fuse_motion = { [-1] = 10, [0] = 11, 14, 13, 12 }
local flash_motion = { [-1] = 20, [0] = 21, 24, 23, 22 }

local shot = {
    cStickStepShot = { type = fuse, range = 40.0, stamina = free },
    cStepTwihShot = { type = twin, range = 10.0, stamina = free },
    cGoushaRapidAdditionalShot = { type = phoenix, range = 20.0, stamina = gosha },
    cBoostActionShot = { type = offset, range = 40.0, stamina = special },
}

function arrows.fired(s)
    return fired:get_data(s.action)
end

-- cBoostActionShot 0x60f680f, cStickStepShot 0xbadeaf0, cStepTwihShot 0xc201d0e.
-- HunterCharacter.doBaseActionEnter copies these to Start* after this hook (base 0x87272ac–0x87274e3).
function arrows.direction(p, s, old)
    local context = p.hunter:call(core.API.hunter_context)
    local arg = context:call(API.arg)
    if not arg or not arg:call(API.moving) then
        return -1
    end

    local facing, input = weapon.forward(p), arg:call(API.direction)
    local dir = dir4:call(nil, facing, input, 45.0, 135.0)

    if s.shot == offset then
        return dir
    end

    -- acRootTransposeOffset4Dir (0xc7a0415) uses the hunter's axes even when aiming.
    if cardinal[dir] then
        local yaw = math.atan(input.x, input.z) - cardinal[dir]
        s.root_yaw = (yaw + math.pi) % (2 * math.pi) - math.pi
    end

    local just = s.shot == twin and old and old.class == "cJustDodge"
    if not just and context:call(API.aimed) then
        return dir4:call(nil, arg:call(API.camera), input, 45.0, 135.0)
    end

    return dir
end

-- acRootTransposeOffset4Dir.adjustMotionRootDelta (0xc3afc2f).
local function adjust_root(p, yaw, args)
    if not core.same(p.hunter, sdk.to_managed_object(args[2])) then
        return
    end

    local forward = weapon.forward(p)
    local angle = yaw - math.atan(forward.x, forward.z)
    local sin, cos = math.sin(angle), math.cos(angle)
    local x, z = sdk.get_native_field(args[3], vec3, "x"), sdk.get_native_field(args[3], vec3, "z")
    sdk.set_native_field(args[3], vec3, "x", x * cos + z * sin)
    sdk.set_native_field(args[3], vec3, "z", z * cos - x * sin)
end

function arrows.gauge(p)
    return p.handling:call(API.gauge):call(API.value)
end

function arrows.stamina(p, cost, spend)
    local stamina = p.hunter:call(API.stamina)
    local enough = stamina:call(API.enough, cost, false)

    if spend then
        stamina:call(API.use, cost)
    end

    return enough
end

function arrows.prepare(wp, p, s)
    local props = shot[s.name]
    if not props then
        return
    end

    s.shot = props.type
    wp.replace(s, s.action, "_ArrowType", props.type)
    wp.replace(s, s.action, "_ShotRange", props.range)
    wp.replace(s, s.action, "_StaminaResumeType", props.stamina)
    wp.replace(s, s.action, "_IsMaxLvNoReset", props.type ~= offset)
    wp.replace(s, s.action, "_IsStopStaminaRecover", props.type ~= twin and props.type ~= fuse)
    wp.replace(s, s.action, "_IsStaminaRecoverSlow", props.type ~= fuse)
    wp.replace(s, s.action, "_IsChargeShot", props.type == fuse)
    wp.replace(s, s.action, "_IsChargeLvUp", false)
    s.motion = nil
end

function arrows.enter(wp, p, s, old)
    if old and s.class == "cJustDodge" then
        local level = p.hunter:call(core.API.skill):call(API.evade_level)
        -- cJustDodge.doEnter (0x605d6b5).
        p.hunter:call(API.no_hit, wp.data.param.JustDodgeFrames[level + 1] / 60)
    end

    -- cSpecialCharge.doExit passes IsForceCombo to cSpecialShot (0x610836a).
    if old and s.class == "cSpecialCharge" then
        s.force_combo = old.shot == fuse or old.shot == offset
    end

    if (s.force_combo or s.class == "cSpecialShot" and old and old.force_combo)
        and p.handling:call(API.previous) == none then
        p.handling:call(API.set_previous, p.handling:call(API.charge))
        s.clear_previous = true
    end

    if not s.shot then
        return
    end

    local motion = wp.clips[s.name]

    if s.shot == fuse then
        motion = fuse_motion[arrows.direction(p, s, old)]
        s.previous = p.handling:call(API.previous)
        s.tracer = p.handling:get_field("IsPrevShotTsugiya")
        p.handling:call(API.gauge):call(API.spend, wp.data.param.StepTsugiyaUseGauge, false)
    elseif s.shot == twin then
        p.hunter:call(API.off, charging)
        local dir = arrows.direction(p, s, old)
        if dir >= 0 and (arrows.stamina(p, wp.data.param.StepTwinStamina, true) or old and old.class == "cTwinShot") then
            motion = flash_motion[dir]
        end
    end

    wp.replace(s, s.action, "_ShotMotion", wp.motion(motion))
end

function arrows.restore_combo(wp, p, s)
    if s and s.clear_previous then
        s.clear_previous = nil

        -- Instant Dragon Piercer fires at frame 0 of wp11_00_262.
        if s.class ~= "cSpecialShot" or not fired:get_data(wp.action(p, s.class)) then
            p.handling:call(API.set_previous, none)
        end
    end
end

function arrows.step(wp, p, s)
    arrows.restore_combo(wp, p, s)

    if s.shot == fuse and not s.fired and arrows.fired(s) then
        s.fired = true
        p.handling:call(API.set_previous, s.previous)
        p.handling:set_field("IsPrevShotTsugiya", s.tracer)
    elseif s.shot == twin and not s.fired and arrows.fired(s) then
        s.fired = true
        arrows.stamina(p, wp.data.param.BoostTwinStamina, true)
    elseif s.shot == phoenix or not s.name and (s.class == "cGoushaRapidShot" or s.class == "cGoushaShot") then
        p.handling:call(API.charge_effect)
    end
end

local function index(wp, p, kind, homing)
    local fixed

    if kind == fuse then
        fixed = 69
    elseif kind == phoenix then
        fixed = homing and 74 or phoenix_ids[p.handling:call(API.charge)]
    elseif kind == offset then
        fixed = offset_ids[p.handling:call(API.charge)]
    elseif kind == twin and boost.active then
        fixed = homing and 89 or 88
    end

    return fixed and wp.data.shell_index[fixed]
end

local function setup(p, args)
    local kind = sdk.to_int64(args[4]) & 0xffffffff
    if kind == phoenix then
        args[4] = sdk.to_ptr(volley)
    elseif kind == fuse or kind == offset then
        args[5] = sdk.to_ptr(0)

        if kind == fuse then
            local object = sdk.to_managed_object(args[3])
            local arrow = object and shell.component(object, "app.mcShellPlWp11Arrow")
            if arrow and arrow:get_field("_CallChildShellComponent") then
                arrow:call(API.mini, p.handling:call(API.previous))
            end
        end
    end

    return coating.tetrad(p.handling, sdk.to_int64(args[7]) & 0xffffffff == 0)
end

-- cHunterWp11Handling.shootShell, 0x5ce2f1f
local function aim_offset(wp, p, info)
    local target = info:call(API.target)
    if not target:get_field("_HasValue") then
        return
    end

    -- cBoostActionShot disables aim correction in getShootStartPos (0x5ce37e5).
    local pos, goal = p.handling:call(API.muzzle), target:get_field("_Value")
    local x, z = goal.x - pos.x, goal.z - pos.z
    local length = x * x + z * z
    if length >= 0.01 then
        local forward = weapon.forward(p)
        x, z = forward.x, forward.z
    elseif length >= 2 ^ -46 then
        x, z = x / math.sqrt(length), z / math.sqrt(length)
    end

    local y = -math.tan(math.rad(wp.data.param.ParryShotDegree))
    local distance = 10.0 / math.sqrt(x * x + y * y + z * z)
    local point = Vector3f.new(pos.x + x * distance, pos.y + y * distance, pos.z + z * distance)
    local manager = sdk.get_managed_singleton("app.AppRaycastManager")
    local ray = manager and manager:call(API.cast, attack_ray, pos, point, nil)
    local count = ray and ray:call(API.points) or 0
    if count > 0 then
        point = ray:call(API.point, count - 1):get_field("Position")
    end

    info:call(API.set_start, core.nullable_vec3(pos))
    info:call(API.set_target, core.nullable_vec3(point))

    local yaw, pitch = math.atan(x, z) * 0.5, math.atan(-y, math.sqrt(x * x + z * z)) * 0.5
    local q = Quaternion.new(math.cos(yaw) * math.cos(pitch), math.cos(yaw) * math.sin(pitch),
        math.sin(yaw) * math.cos(pitch), -math.sin(yaw) * math.sin(pitch))
    local rotation = ValueType.new(sdk.find_type_definition("System.Nullable`1<via.Quaternion>"))
    rotation:set_field("_HasValue", true)
    rotation:set_field("_Value", q)
    info:call(API.set_rotation, rotation)
end

-- Wp11ActionParam.getHomingCriticalParam, 0x5bce678
local critical

local function phoenix_critical(wp)
    if not critical then
        local values = wp.data.param.GoshaRapidAdditionalHomingCritical
        local param = sdk.create_instance("app.user_data.Wp11ActionParam.cHomingCriticalParam"):add_ref()
        param:set_field("_Critical_Begin_Dist", values.Critical_Begin_Dist)
        param:set_field("_Critical_End_Dist", values.Critical_End_Dist)
        param:set_field("_Critical_AttackRate", values.Critical_AttackRate)
        param:set_field("_Before_Critical_AttackRate", values.Before_Critical_AttackRate)
        param:set_field("_After_Critical_AttackRate", values.After_Critical_AttackRate)
        critical = param
    end

    return sdk.to_ptr(critical:get_address())
end

function arrows.reset()
    critical = nil
end

function arrows.hooks(wp)
    core.shared_pre("app.HunterCharacter", API.root_delta, function(args)
        local yaw = wp.state and wp.state.root_yaw
        if yaw and yaw ~= 0 then
            local p = wp.player()
            if p then
                core.guard("Bow step", adjust_root, p, yaw, args)
            end
        end
    end)

    local owner = sdk.find_type_definition(wp.owner)
    sdk.hook(owner:get_method(API.index), function(args)
        local p = wp.player()
        if p and core.same(p.handling, sdk.to_managed_object(args[2])) then
            thread.get_hook_storage().bow_index = core.guard("Bow shell", index, wp, p,
                sdk.to_int64(args[3]) & 0xffffffff, sdk.to_int64(args[4]) & 1 ~= 0)
        end
    end, function(retval)

        local row = thread.get_hook_storage().bow_index
        return row and sdk.to_ptr(row) or retval
    end)

    sdk.hook(owner:get_method(API.setup), function(args)
        local p = wp.player()
        if p and core.same(p.handling, sdk.to_managed_object(args[2])) then
            thread.get_hook_storage().tetrad = core.guard("Bow arrow", setup, p, args)
        end
    end, function(retval)

        local saved = thread.get_hook_storage().tetrad
        if saved then
            core.guard("Bow coating", coating.restore_count, saved)
        end

        return retval
    end)

    core.shared_pre("app.Weapon", API.create, function(args)
        local p = wp.player()
        if not p or not wp.state then
            return
        end

        local row = sdk.to_int64(args[3])
        if boost.active and row == wp.data.shell_index[43] then
            if core.same(p.hunter:call(API.weapon), sdk.to_managed_object(args[2])) then
                args[3] = sdk.to_ptr(wp.data.shell_index[84])
            end
        elseif wp.state.shot == offset and core.same(p.hunter:call(API.weapon), sdk.to_managed_object(args[2])) then
            for _, fixed in ipairs(offset_ids) do
                if row == wp.data.shell_index[fixed] then
                    core.guard("Offset Evade Shot", aim_offset, wp, p, sdk.to_managed_object(args[4]))
                    break
                end
            end
        end
    end)

    sdk.hook(sdk.find_type_definition("app.user_data.Wp11ActionParam"):get_method(API.critical), function(args)
        if sdk.to_int64(args[3]) & 0xffffffff ~= phoenix then
            return
        end

        local p = wp.player()
        if p and core.same(p.handling:get_field("_ActionParam"), sdk.to_managed_object(args[2])) then
            thread.get_hook_storage().critical = core.guard("Power Phoenix Shot", phoenix_critical, wp)
        end
    end, function(retval)

        return thread.get_hook_storage().critical or retval
    end)
end

return arrows
