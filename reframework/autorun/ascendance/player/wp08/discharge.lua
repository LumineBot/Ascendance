local core = require("ascendance.core")
local weapon = require("ascendance.player.wpcommon.weapon")
local attachment = require("ascendance.player.wpcommon.attachment")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local data = require("ascendance.data.wp08")
local discharge = {}

local API = core.api {
    request = { "app.cHunterContext", "get_CameraRequest()" },
    rotate = { "app.cHunterCameraRequest", "requestLStickRotate(app.CAMERA_LSTICK_ROTATION_RATE)" },
    camera_update = { "app.CameraMainAction.cWpConstEnemyBase", "update()" },
    character = { "app.cCameraActionBase", "get_Character()" },
    controller = { "app.cCameraActionBase", "get_PlCam()" },
    recenter = { "app.cCameraActionBase", "requestRotation(via.vec2)" },
    rotating = { "app.PlayerCameraController", "checkContinueFlag(app.PlayerCameraController.CONTINUE_FLAG)" },
    seed = { "app.PlayerCameraController", "overwriteRotationDegree(via.vec2, System.Boolean)" },
    angle = { "app.PlayerCameraController", "get_RotationDegree()" },
    apply = { "app.cCameraParamArgument_AttachObject", "applyToCameraParam(ace.cCameraParam)" },
    enemy = { "app.cHunterWp08Handling", "get_DischargeConstEmUniqueIndex()" },
    occupied = { "app.cHunterWp08Handling", "checkOtherPlayerConstSamePos(System.Boolean)" },
    find = { "app.EnemyManager", "findEnemy_UniqueIndex(System.Int32)" },
    position = { "app.cEnemyManageInfo", "get_Pos()" },
    arg = { "app.cHunterActionBase", "get_ActionArg()" },
    pending = { "app.cHunterContext", "get_NextActionArg()" },
    has_mark = { "app.cHunterActionArg", "hasMarkedValue(System.Int32)" },
    mark = { "app.cHunterActionArg", "getMarkedValue(System.Int32)" },
    aim = { "app.cHunterActionArg", "get_IsAimAttack()" },
    camera = { "app.cHunterActionArg", "get_StartCameraLookAtDir()" },
    moving = { "app.cHunterActionArg", "get_IsEnableStartInputWorldDir()" },
    input = { "app.cHunterActionArg", "get_StartInputWorldDir()" },
    stab = { "app.Wp08Action.cSwordDischargeStab", "doUpdate()" },
    motion = { "app.HunterCharacter", "get_HunterMot()" },
    basic = { "app.HunterCharacter.cMotionSupporter", "get_BaseBasicMotionSeq()" },
    status = { "app.HunterCharacter", "get_HunterStatus()" },
    armor = { "app.cHunterStatus", "get_OverwriteHyperArmorDamageReduceRate()" },
    check = { "app.cHunterStatus", "checkHunterStatusFlag(app.HunterDef.STATUS_FLAG)" },
    damage = { "app.cHunterStatus", "applyDamage(app.cHunterDamageInfo, app.HunterCharacter)" },
    owner = { "app.HunterBadConditions.cHunterBadConditionBase", "get_Status()" },
    accumulate = { "app.HunterBadConditions.cHunterBadConditionBase",
        "addAccumulator(System.Single, app.HunterDef.BAD_CONDITION, System.Boolean)" },
}

local keep = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP08_KEEP_SWORD_AWAKEN")
local rotate = core.enum("app.PlayerCameraController.CONTINUE_FLAG", "ROTATE_OPERATION")
local blast = core.enum("app.HunterDef.NEXT_MARKED_VALUE_TYPE", "WP08_DISCHARGE_BLAST_TO_SWITCH")
local attack = core.enum("app.Wp08Action.cWpFlyOn.PHASE", "ATTACK")
local hyper = core.enum("app.HunterDef.STATUS_FLAG", "HYPER_ARMOR")
local guard = core.enum("app.HunterDef.DAMAGE_TYPE", "GUARD_S")
local power_guard = core.enum("app.HunterDef.DAMAGE_TYPE", "POWER_GUARD")
local caught = core.enum("app.HunterDef.DAMAGE_TYPE", "CATCH_BOSS")
local frozen = core.enum("app.HunterDef.BAD_CONDITION", "FROZEN")
local charged = "cSwordDischargeConstFinish"
local ambush = "cBoostDischargeFollowFinish"
local land = "cBoostDischargeFollowFinishLand"
local stab = "cSwordDischargeStab"
local short = "cSwordDischargeStabShort"
local dash = "cSwordBoostDischargeStab"
local stop = "cSwordBoostDischargeStabLand"
local release = "cSwordDischargeSwitchFinishStart"
local below = "attack aim dodge fall sheathe slinger step walk whetstone"

local function direction(p, s)
    local arg = s.action:call(API.arg)
    if arg and arg:call(API.aim) then
        local dir = arg:call(API.camera)
        if dir and dir:get_field("_HasValue") then
            return dir:get_field("_Value")
        end
    end

    if arg and arg:call(API.moving) then
        return arg:call(API.input)
    end

    local manager = s.options.enemy and sdk.get_managed_singleton("app.EnemyManager")
    local enemy = manager and manager:call(API.find, s.options.enemy)
    if enemy then
        local pos = core.position(p.hunter)
        local dest = enemy:call(API.position)
        local x, z = dest.x - pos.x, dest.z - pos.z
        local len = math.sqrt(x * x + z * z)
        local forward = weapon.forward(p)
        if len > 0 and (x * forward.x + z * forward.z) / len < math.cos(math.rad(45)) then
            return Vector3f.new(x / len, 0, z / len)
        end
    end
end

function discharge.prepare(wp, p, s)
    if s.name == ambush then
        wp.replace(s, s.action, "_StartMotionID", wp.motion(100))
        wp.replace(s, s.action, "_LoopMotionID", wp.motion(101))
        s.motion = nil
    end
end

function discharge.enter(wp, p, s, old)
    if s.name == ambush then
        wp.sword(p)
    elseif not s.name then
        if s.class == charged then
            s.enemy = old and old.enemy or p.handling:call(API.enemy)
            local action = wp.action(p, charged)
            if not action or not action:get_type_definition():is_a("app.Wp08Action.cSwordDischargeConstFinish") then
                return
            end

            local param = action:get_field("_JumpParam")
            local jump = data.param.ZeroSumJump
            wp.replace(s, param, "_JumpVelocity", Vector3f.new(table.unpack(jump.JumpVelocity)))
            wp.replace(s, param, "_Gravity", jump.Gravity)
            wp.replace(s, param, "_GravityRate", jump.GravityRate)
        elseif s.class == "cSwordDischargeConst" then
            s.enemy = p.handling:call(API.enemy)
            -- cSwordDischargeConst.doUpdate (0x9055222).
            s.rotation = ValueType.new(sdk.find_type_definition("app.CAMERA_LSTICK_ROTATION_RATE"))
            s.rotation:set_field("Base", 1.0)
            s.rotation:set_field("Vertical", 1.0)
        elseif s.class == release and old
            and (old.class == "cSwordDischargeStabFinish" or old.class == "cSwordDischargeStabAimFinish") then
            -- cSwordDischargeSwitchFinishStart._BlastToChargeTime (0x60c61d3, 0x60c6461).
            local arg = p.hunter:call(core.API.hunter_context):call(API.pending)
            if arg and arg:call(API.has_mark, 0) and arg:call(API.mark, 0) == blast then
                wp.replace(s, wp.action(p, release), "_ChargeTime", 0.7)
            end
        elseif s.class == "cSwordJumpDischargeStabLand" then
            s.jump_stab = wp.action(p, s.class)
        elseif s.class == stab or s.class == short then
            local action = wp.action(p, s.class)
            if not action or not action:get_type_definition():is_a("app.Wp08Action.cSwordDischargeStab") then
                return
            end

            s.stab = action
            s.short = s.class == short
            if s.short and old and old.class == stab and wp.parts.boost_row() then
                s.dash = dash
                wp.replace(s, s.stab, "_Motion", wp.motion(30))
            end
        elseif s.class == "cSwordCounterSlashSuccess" then
            local action = wp.action(p, s.class)
            if action and action:get_type_definition():is_a("app.Wp08Action.cSwordCounterSlashSuccess") then
                s.counter = action

                if boost.active then
                    wp.replace(s, action, "_Motion", wp.motion(35))
                end
            end
        elseif s.class == "cSwordDodgeFront" or s.class == "cSwordDodgeBack" or s.class == "cSwordDodgeLeft"
            or s.class == "cSwordDodgeRight" then
            wp.replace(s, wp.action(p, s.class):get_field("_StartTurnInfo"), "_StartTurnType", 0)
        end
    end
end

local function counter(p, s)
    local success = s.class == "cSwordCounterSlashSuccess"
    s.immune, s.stun_rate = nil, nil
    local seq = p.hunter:call(API.motion):call(API.basic)

    if not seq or success and not seq:get_field("_HyperArmor") then
        return
    end

    local just = success and s.counter and s.counter:get_field("_IsJust") or
        not success and seq:get_field("_ActionFlag2")

    s.immune = boost.active and just

    if boost.active then
        boost.hold(100)

        kit.armor(p, just and data.param.SwordJustCounterHyperArmorDamageReduceRate_Boost
            or data.param.SwordCounterHyperArmorDamageReduceRate_Boost)
        s.stun_rate = just and data.param.SwordJustCounterHyperArmorStunDamageReduceRate_Boost
            or data.param.SwordCounterHyperArmorStunDamageReduceRate_Boost
    elseif just then
        s.stun_rate = data.param.SwordJustCounterHyperArmorStunDamageReduceRate
    end
end

local function play_dash(wp, p, s, name, id)
    s.dash = name
    s.stab:set_field("_PushCount", 0)
    s.stab:set_field("_IsKeepInput", false)
    s.stab:set_field("_IsShortConnect", false)
    wp.play(p, s, id)
end

local function thrust(wp, p, s)
    if s.dash then
        if s.short and s.fresh then
            s.stab:set_field("_IsShortConnect", false)
        end

        if s.dash == dash and s.short and s.dash_hit then
            local motion = wp.tracks(p)
            if kit.key_at(motion and motion.phase, p.frame) == "PHASE_2" then
                play_dash(wp, p, s, stop, 31)
            end
        end
    elseif p.bank == data.main_bank and wp.parts.boost_row() then
        -- wp08_00 HunterBasic.ActionBTableTrg on the long and short thrusts.
        local at = p.motion_id == 511 and 67 or p.motion_id == 529 and 17
        if at and (s.at or -1) < at and p.frame >= at then
            play_dash(wp, p, s, dash, 30)
        end
    end
end

function discharge.step(wp, p, s)
    if s.rotation then
        p.hunter:call(core.API.hunter_context):call(API.request):call(API.rotate, s.rotation)
    elseif s.name == ambush then
        boost.hold(500)
        wp.flag(p, keep)

        if s.fresh then
            s.action:set_field("_Phase", attack)
            local dir = direction(p, s)
            if dir then
                wp.turn(s.action, s.move.TurnTime, dir)
            end

            weapon.jump(p, s.move.JumpParam, dir)
        end

        if wp.fired(p, s, "ActionTrg1") and p.bank == data.bank and p.motion_id == 100 then
            weapon.jump(p, s.options.early and s.move.ShootParam_Early or s.move.ShootParam)
        end
    elseif s.name == land then
        wp.flag(p, keep)
    elseif s.stab then
        thrust(wp, p, s)
    elseif s.class == "cSwordCounterSlash" or s.class == "cSwordCounterSlashSuccess" then
        counter(p, s)
    end
end

function discharge.commands(wp, p, s)
    if s.class == charged and not weapon.landed(p) and wp.parts.boost_row() then
        local motion = wp.tracks(p)
        if (not motion or not motion.phase or kit.key_at(motion.phase, p.frame) == "PHASE_1")
            and (s.triggered or core.command(p, "ATTACK_00_01") or wp.parts.trigger_input()) then
            local early = kit.key_at(motion and motion.motion_phase, p.frame) == "PHASE_2"
            return wp.start(p, ambush, below, { early = early, enemy = s.enemy })
        end
    elseif s.name == ambush then
        if weapon.landed(p) then
            return wp.start(p, land, below)
        end

        return true
    elseif s.stab or s.class == "cSwordDischargeStabEnd" then
        local m = wp.tracks(p)
        local phase = kit.key_at(m and m.phase, p.frame)
        if phase and phase ~= "PHASE_1" then
            return false
        end

        if s.class == "cSwordDischargeStabEnd" and wp.input(p, "ATTACK_SP", "MODE_CHANGE") then
            return wp.parts.ask_for(p, release, below)
        end

        if wp.slash(p) > 0 and wp.input(p, "ATTACK_SP_00", "MODE_CHANGE") then
            return wp.parts.ask_for(p, "cSwordCounterSlash", below)
        end

        if wp.input(p, "ATTACK_SP_01", "MODE_CHANGE") then
            return wp.parts.ask_for(p, "cSwordToAxeForwardVSlash", below)
        end
    end

    return false
end

function discharge.redirect(wp, p, s, target)
    if s.name == ambush and (target == "cAxeJumpSlashLand" or target == "cJumpReloadLand") then
        return wp.start(p, land, below)
    elseif s.name == land then
        if target == "cSwordDoubleSlash" then
            return wp.parts.ask_for(p, "cSwordSpinSlash", below)
        elseif target == "cSwordToAxeSSlash" then
            return wp.parts.ask_for(p, "cSwordToAxeDoubleSlash", below)
        end
    elseif s.class == "cSwordDischargeStabAttack" and target == "cSwordDischargeSwitchFinish" then
        return wp.parts.ask_for(p, release, below)
    elseif (s.stab or s.class == "cSwordDischargeStabEnd") and (target == release
        or target == "cSwordUSlashRight" or target == "cSwordDoubleSlash" or target == "cSwordAimSlashStart") then
        local m = wp.tracks(p)
        local phase = kit.key_at(m and m.phase, p.frame)
        if phase and phase ~= "PHASE_1" then
            return true
        end
    end
end

function discharge.guide(s)
    if s.dash then
        return data.moves[s.dash].ActionGuideID
    end
end

-- cSwordDischargeStab.doUpdate (0xec4da7) skips Focus Mode steering during Boost.
local function hold_direction(p)
    local seq = p.hunter:call(API.motion):call(API.basic)
    if seq and seq:get_field("_ActionFlag2") then
        thread.get_hook_storage().seq = seq
        seq:set_field("_ActionFlag2", false)
    end
end

-- PlayerPrepare applies queued hits before cHunterStatus.update clears the armor override (base game 0x66ae768).
local function counter_active(p, status)
    local rate = core.same(status, p.hunter:call(API.status)) and status:call(API.armor)
    return rate and rate:get_field("_HasValue")
end

-- cHunterStatus.applyDamage (0xc3b660..0xc3b6bb) scales the copied hit before cStun adds its own effects.
local function scale_stun(p, s, status, info)
    if not counter_active(p, status) or not status:call(API.check, hyper) then
        return
    end

    local kind = info:get_field("_DamageType")
    if kind == caught or kind >= guard and kind <= power_guard or info:get_field("_ForceKillType") ~= 0 then
        return
    end

    local storage = thread.get_hook_storage()
    storage.info, storage.stun = info, info:get_field("_StunDamage")
    info:set_field("_StunDamage", storage.stun * s.stun_rate)
end

local function protected(p, condition, id)
    -- BAD_CONDITION_ARMOR is checked by POISON through FROZEN, including isImmuneElement (0x5cccf79).
    return id <= frozen and counter_active(p, condition:call(API.owner))
end

-- cWp08ConstStab.enter (0xb22ea3e) enables manual rotation on the first camera input (0x905ae75).
local function unlock_camera(wp, p, action)
    if not action:get_type_definition():is_a("app.CameraMainAction.cWp08ConstStab") or not core.same(action:call(API.character), p.hunter) then
        return
    end

    local direct = action:get_field("_DirectCam")
    if wp.free_camera and core.same(direct, wp.free_camera.direct) then
        return
    end

    wp.free_camera = nil
    local controller = action:call(API.controller)
    if controller:call(API.rotating, rotate) then
        local argument = action:get_field("_Argument")
        controller:call(API.seed, argument:get_field("RotationDegree"), false)
        wp.free_camera = { action = action, controller = controller, direct = direct, argument = argument }
    end
end

-- The base game clones _Argument at 0x58a31db before applying it to both camera attachments.
local function apply_rotation(camera, copy)
    local angle = camera.controller:call(API.angle)
    camera.argument:set_field("RotationDegree", angle)
    copy:set_field("RotationDegree", angle)
end

function discharge.hooks(wp)
    sdk.hook(sdk.find_type_definition("app.CameraMainAction.cWpConstEnemyBase"):get_method(API.camera_update), function(args)
        local p = wp.player()
        if p and wp.ready then
            core.guard("Zero Sum Discharge camera", unlock_camera, wp, p, sdk.to_managed_object(args[2]))
        end
    end)

    sdk.hook(sdk.find_type_definition("app.cCameraParamArgument_AttachObject"):get_method(API.apply), function(args)
        local camera = wp.free_camera
        if camera and wp.player() and core.same(camera.direct, sdk.to_managed_object(args[3])) then
            core.guard("Zero Sum Discharge rotation", apply_rotation, camera, sdk.to_managed_object(args[2]))
        end
    end)

    -- cWpConstEnemyBase.exit (0x905afab) only recenters when the camera stayed locked.
    sdk.hook(sdk.find_type_definition("app.cCameraActionBase"):get_method(API.recenter), function(args)
        local camera = wp.free_camera
        if camera and core.same(camera.action, sdk.to_managed_object(args[2])) then
            wp.free_camera = nil

            if wp.player() then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end
    end)

    sdk.hook(sdk.find_type_definition(wp.owner):get_method(API.occupied), function(args)
        local p = wp.player()
        if p and wp.ready and core.same(p.handling, sdk.to_managed_object(args[2])) then
            thread.get_hook_storage().stake = core.guard("Discharge point", attachment.discharge, p, sdk.to_int64(args[3]) & 1 ~= 0)
        end
    end, function(result)

        return thread.get_hook_storage().stake and sdk.to_ptr(1) or result
    end)

    sdk.hook(sdk.find_type_definition("app.Wp08Action.cSwordDischargeStab"):get_method(API.stab), function(args)
        local p, s = wp.player(), wp.state
        local action = s and (s.stab or s.jump_stab)
        if p and action and boost.active and core.same(action, sdk.to_managed_object(args[2])) then
            core.guard("Element Discharge steering", hold_direction, p)
        end
    end, function(result)

        local seq = thread.get_hook_storage().seq
        if seq then
            seq:set_field("_ActionFlag2", true)
        end

        return result
    end)

    sdk.hook(sdk.find_type_definition("app.cHunterStatus"):get_method(API.damage), function(args)
        local p, s = wp.player(), wp.state
        if p and s and s.stun_rate and core.same(p.hunter, sdk.to_managed_object(args[4])) then
            local status = sdk.to_managed_object(args[2])
            core.guard("Switch Axe counter stun", scale_stun, p, s, status, sdk.to_managed_object(args[3]))
        end
    end, function(result)

        local storage = thread.get_hook_storage()
        if storage.info then
            storage.info:set_field("_StunDamage", storage.stun)
        end

        return result
    end)

    local condition = sdk.find_type_definition("app.HunterBadConditions.cHunterBadConditionBase")
    sdk.hook(condition:get_method(API.accumulate), function(args)
        local p, s = wp.player(), wp.state
        if not p or not s or not s.immune then
            return
        end

        local id = sdk.to_int64(args[4]) & 0xffffffff
        if core.guard("Switch Axe counter immunity", protected, p, sdk.to_managed_object(args[2]), id) then
            thread.get_hook_storage().blocked = true
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(result)

        return thread.get_hook_storage().blocked and sdk.to_ptr(0) or result
    end)
end

return discharge
