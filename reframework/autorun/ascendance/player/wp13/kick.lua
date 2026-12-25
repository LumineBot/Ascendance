local core = require("ascendance.core")
local kit = require("ascendance.kit")
local weapon = require("ascendance.player.wpcommon.weapon")
local boost = require("ascendance.player.common.boost")
local motions = require("ascendance.motions")
local shots = require("ascendance.player.wp13.shots")
local data = require("ascendance.data.wp13")
local kick = {}

local API = core.api {
    fly = { "app.HunterCharacter", "toFly()" },
    ctrl = { "app.CharacterBase", "get_CharaCtrl()" },
    ground = { "via.physics.CharacterController", "get_Ground()" },
    look = { "app.cHunterContext", "get_CameraRequest()" },
    init = { "app.cCameraLookatRequest", ".ctor(app.CameraDef.LOOK_AT_PRIORITY)" },
    follow = { "app.cCameraLookatRequest", "set_FollowSpeed(System.Single)" },
    ease = { "app.cCameraLookatRequest", "set_InterpolationTime(System.Single)" },
    duration = { "app.cCameraLookatRequest", "set_Duration(System.Single)" },
    keep = { "app.cCameraLookatRequest", "set_IsContinueLook(System.Boolean)" },
    request = { "app.cHunterCameraRequest", "requestLookat(app.cCameraLookatRequest)" },
    sight = { "app.cHunterActionArg", "get_StartSightPos()" },
    aim = { "app.cHunterActionArg", "get_IsAimAttack()" },
    active = { "app.cHunterActionArg", "get_IsEnableStartInputWorldDir()" },
    dir = { "app.cHunterActionArg", "get_StartInputWorldDir()" },
    axis = { "app.cHunterActionArg", "get_StartActionInputWorldDir()" },
    dir2 = { "app.HunterUtil", "judgeDir2Attack(app.HunterCharacter, System.Boolean, via.vec3, via.vec3, System.Single)" },
    sight_dir = { "app.cHunterActionBase", "calcSightDir(System.Boolean, System.Nullable`1<System.UInt32>, System.Single)" },
    counter = { "app.HunterCharacter", "checkHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    info = { "app.HunterCharacter", "get_HunterInfoHolder()" },
    damage = { "app.HunterCharacter.cHunterInfoHolder", "get_DamageInfo()" },
    ammo = { "app.cHunterWp13Handling", "getAmmo(System.Int32)" },
    loaded = { "app.cAmmo", "get_LoadedAmmo()" },
    save = { "app.cHunterWp13Handling", "setVariableAmmo(app.cWeaponGunAmmo)" },
    kind = { "app.cHunterWp13Handling", "setVariableShellType(System.Int32)" },
    target = { "app.HitInfo", "get_DamageOwner()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    context = { "app.cEnemyContextHolder", "get_Em()" },
    browser = { "app.cEnemyContext", "get_Browser()" },
    size = { "app.cEnemyBrowser", "get_ModleSize()" },
}

local param = data.param
local judge = sdk.find_type_definition("app.HunterUtil"):get_method(API.dir2)
local priority = core.enum("app.CameraDef.LOOK_AT_PRIORITY", "WEAPON")
local request, bone
local blocked = core.enum("app.HunterDef.CONTINUE_FLAG", "IS_HIT_COUNTERABLE_INVALIDATED_DAMAGE")
local slide = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP13_CAN_SLIDE_DODGE")
local add = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP13_CAN_ADD_SHOOT")
local normal = core.enum("app.WeaponGunDef.SHELL_TYPE", "NORMAL")
local mid = core.enum("app.EnemyDef.MODEL_SIZE", "M_MINUS")
local large = core.enum("app.EnemyDef.MODEL_SIZE", "M_PLUS")
local launch = "cBoostKickUpStart"
local jump = "cBoostKickUpHitJump"
local shoot = "cBoostKickUpShoot"
local fall = "cBoostKickUpShootEnd"
local land = "cBoostKickUpLanding"
local finish = "cBoostKickUpShootLanding"
local air = kit.set(launch, jump, shoot, fall)
local fire = { core.enum("app.PlayerCommand.TYPE", "ATTACK_SP"), core.enum("app.PlayerCommand.TYPE", "ATTACK_SP_SUB") }

function kick.start(wp, p)
    if boost.available("WP13_KICKUP_SHOOT") and wp.start(p, launch, wp.below) then
        kit.boost_commands_off()
        return true
    end
end

function kick.hit(wp, hit)
    local s = wp.state
    if not s or s.name ~= launch or s.hit then
        return
    end

    local object = hit:call(API.target)
    local enemy = object and object:call(API.component, sdk.typeof("app.EnemyCharacter"))
    local holder = enemy and enemy:get_field("_Context")
    local em = holder and holder:call(API.context)
    local browser = em and em:call(API.browser)

    if enemy then
        s.hit = 0
    end

    if browser then
        local size = browser:call(API.size)
        s.size = size < mid and "S" or size >= large and "L" or "M"
    end
end

function kick.enter(wp, p, s, old)
    if not air[s.name] and s.name ~= land and s.name ~= finish then
        return
    end

    s.kick = true

    if s.name == launch then
        s.dash = wp.dash
    elseif old then
        s.dash = old.dash
        s.counter, s.size = old.counter, old.size
    end

    if s.name == shoot then
        s.count = 0
        s.ammo = p.handling:call(wp.api.selected)
        s.rapid = s.ammo == normal or s.dash ~= nil
    elseif s.name == finish then
        local kind = p.handling:call(wp.api.selected)
        local ammo = p.handling:call(API.ammo, kind)
        if ammo then
            p.handling:call(API.save, ammo)
            p.handling:call(API.kind, kind)
        end
    end
end

local function check_counter(wp, p, s)
    local _, _, flags = wp.tracks(p)
    if s.counter or not kit.in_window(flags, "ActionFlag1", p.frame, wp.filters) then
        return
    end

    local damage = p.hunter:call(API.info):call(API.damage)
    if p.hunter:call(API.counter, blocked) or damage and damage:get_field("_IsActive") and damage:get_field("_IsCounterable") then
        s.counter = true
        wp.effect(p, "ADD_KICKUP_JUST")
    end
end

local function leap(wp, p, s)
    check_counter(wp, p, s)

    if s.motion == 100 then
        if motions.over(p) then
            wp.play(p, s, 101)
            weapon.jump(p, s.move.JumpParam)
        end
    else
        if s.motion == 101 then
            if wp.fired(p, s, "ActionTrg1") and not s.used then
                boost.request("WP13_KICKUP_SHOOT")
                s.used = true
            end

            if wp.fired(p, s, "ActionTrg2") then
                weapon.jump(p, s.move.JumpParam2)
            end

            if motions.over(p) then
                wp.play(p, s, 102)
            end
        end

        if s.hit then
            s.hit = s.hit + p.seconds
        end
    end
end

-- cBoostKickUpShoot.doEnter (0x14dc966, 0x14dcb7e).
local function setup(wp, p, s)
    local arg = wp.arg(p)
    local dir, back

    if arg:call(API.active) then
        dir = arg:call(API.dir)

        back = judge:call(nil, p.hunter, arg:call(API.aim), arg:call(API.axis), weapon.forward(p),
            param.BoostKickUpFrontDeg) == 1
        if back then
            dir = Vector3f.new(-dir.x, dir.y, -dir.z)
            wp.play(p, s, 108)
        end
    end

    local prefix = back and "JumpParamBack" or "JumpParam"
    weapon.jump(p, s.move[prefix .. (s.size or "M")], dir)
    local pos = arg:call(API.sight)
    if pos and pos:get_field("_HasValue") then
        if not request then
            request = sdk.create_instance("app.cCameraLookatRequest"):add_ref()
            request:call(API.init, priority)
            request:call(API.follow, 100)
            request:call(API.ease, s.move.CameraLookAtInterpolationTime)
            request:call(API.duration, s.move.CameraLookAtDurationTime)
            request:call(API.keep, false)
            bone = ValueType.new(sdk.find_type_definition("System.Nullable`1<System.UInt32>"))
        end

        request:set_field("_LookatPosDirect", pos:get_field("_Value"))
        p.hunter:call(core.API.hunter_context):call(API.look):call(API.request, request)
        s.aim = true
    end
end

local function trick(wp, p, s)
    if s.fresh then
        setup(wp, p, s)
    end

    if s.motion == 106 or s.motion == 108 then
        if s.aim then
            wp.adjust(p, s.action:call(API.sight_dir, false, bone, 1.0))
        end

        local tick = wp.fired(p, s, s.rapid and "ActionTrg1" or "ActionTrg2")
        if s.pending or tick and s.count == 0 then
            shots.fire(wp, p, s, s.dash)
            s.count = s.count + 1
            s.pending = false
        elseif tick then
            s.pending = true
        end

        if motions.over(p) then
            wp.play(p, s, s.motion + 1)
        end
    end
end

function kick.step(wp, p, s)
    if not s.kick then
        return
    end

    boost.hold(0)

    if s.name == finish then
        p.hunter:call(wp.api.flag, slide)
        p.hunter:call(wp.api.flag, add)
    end

    if not air[s.name] then
        return
    end

    p.hunter:call(API.fly)

    if s.name ~= shoot then
        kit.armor(p, param.BoostKickUpHyperArmorDamageReduceRate)
    end

    if s.name == launch then
        leap(wp, p, s)
    elseif s.name == jump then
        if s.fresh then
            weapon.jump(p, s.move.JumpParam)
        elseif s.motion == 104 and motions.over(p) then
            wp.play(p, s, 105)
        end
    elseif s.name == shoot then
        trick(wp, p, s)
    elseif s.motion == 110 and motions.over(p) then
        wp.play(p, s, 111)
    end
end

local function can_shoot(wp, p, s)
    if s.dash then
        return s.dash.ammo > 0
    end

    if p.handling:get_field("_UseUIShellType") then
        local ammo = p.handling:call(API.ammo, p.handling:call(wp.api.selected))
        return ammo and ammo:call(API.loaded) > 0
    end
end

local function shoot_input(wp, p, s)
    local _, cancel = wp.tracks(p)
    local special = wp.parts.open(p, cancel, "SHOOT") and wp.r1(p) or wp.input(p, "ATTACK_SP", "SHOOT")
    if special and can_shoot(wp, p, s) then
        return wp.start(p, shoot, wp.below, { motion = 106 })
    elseif not s.dash and (special or wp.input(p, "ATTACK_00", "JUMP_ATTACK")) then
        return wp.parts.ask_for(p, "cJumpAttack", wp.below)
    end
end

local function landed(p)
    local ctrl = p.hunter:call(API.ctrl)
    return weapon.landed(p) or ctrl and ctrl:call(API.ground)
end

function kick.commands(wp, p, s)
    if not air[s.name] then
        return
    end

    if s.name == launch then
        if s.hit and s.hit >= param.BoostKickUpHitJustTime then
            return wp.start(p, jump, wp.below)
        elseif s.motion == 102 and landed(p) then
            return wp.start(p, land, wp.below)
        end
    elseif s.name == jump then
        if not s.fresh and weapon.land(wp, p, wp.below) then
            return true
        end

        if shoot_input(wp, p, s) then
            return true
        end
    elseif not s.fresh and landed(p) then
        return wp.start(p, s.name == shoot and fall or finish, wp.below)
    end

    kit.take_out(p, fire)
    return true
end

function kick.redirect(wp, p, s, target, category)
    if air[s.name] then
        return category == 2 or category == 1 and target and not target:match("^cDamage") and not target:match("^cDown")
    end
end

return kick
