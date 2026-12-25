local core = require("ascendance.core")
local weapon = require("ascendance.player.wpcommon.weapon")
local boost = require("ascendance.player.common.boost")
local motions = require("ascendance.motions")
local data = require("ascendance.data.wp01")
local sight = require("ascendance.player.wp01.sight")
local aim = {}

local API = core.api {
    rope = { "app.HunterCharacter", "get_SlingerRope()" },
    shoot = { "app.SlingerRopeController", "shootCatchSlinger(via.vec3, app.SlingerTip.BEHAVE, app.cEaseProgressParam, System.Nullable`1<app.SlingerRopeController.SHOT_OPTION>)" },
    retract = { "app.SlingerRopeController", "returnCatchSlinger(System.Boolean, System.Boolean, System.Nullable`1<System.Single>)" },
    progress = { "app.SlingerRopeController", "get_ShootingProgress()" },
    tip = { "app.SlingerRopeController", "get_TipPos()" },
    tip_object = { "app.SlingerRopeController", "get_TipObject()" },
    effects = { "app.HunterCharacter", "get_HunterEffect()" },
    tip_hit = { "app.cHunterEffect", "playSlingerTipEffect(app.EffectID_Common.ID, app.cEffectOverwriteParams)" },
    tip_loop = { "app.cHunterEffect", "playSlingerTipEffectLoop(app.EffectID_Common.ID, System.UInt64, app.cEffectOverwriteParams)" },
    state = { "app.SlingerRopeController", "get_State()" },
    update_shot = { "app.SlingerRopeController", "updateShot()" },
    hit = { "app.SlingerRopeController", "evHit_AttackPostProcess(app.HitInfo)" },
    refresh = { "app.HitController", "refreshHitID(System.UInt32, app.Hit.HIT_ID_GROUP, System.UInt32)" },
    register = { "via.physics.RequestSetCollider", "registerRequestSet(System.UInt32, System.UInt32)" },
    unregister = { "via.physics.RequestSetCollider", "unregisterRequestSet(System.UInt32, System.UInt32)" },
    mesh = { "app.cHunterWp01Handling", "getWeakPointMeshResult()" },
    blocked = { "ace.Bitset", "isOn(System.Int32)" },
    damage = { "app.HitInfo", "get_DamageData()" },
    owner = { "app.HitInfo", "getActualDamageOwner()" },
    key = { "app.TargetAccessKeyUtil", "makeTargetAccessKey(via.GameObject)" },
    scar_index = { "app.cDamageParamEm", "get_ScarIndex()" },
    parts = { "app.cDamageParamEm", "get_PartsIndex()" },
    holder = { "app.HunterCharacter", "get_HunterInfoHolder()" },
    attached = { "app.HunterCharacter.cHunterInfoHolder", "get_ExFieldCatchSlingerInfo()" },
    col = { "app.HitInfo", "get_DamageCollidable()" },
    pos = { "app.HitInfo", "get_Position()" },
    weak = { "app.cHunterWeaponHandlingBase", "onAimAttackHitWeakPoint(via.physics.Collidable, via.vec3)" },
    attach = { "app.cHunterWp01Handling", "doOnHitWeakPoint(app.HitInfo, app.cDamageParamEm)" },
    context = { "app.EnemyAccessor", "get_ContextEm()" },
    browser = { "app.cEnemyContext", "get_Browser()" },
    disabled = { "app.cEnemyBrowser", "checkContinueFlag(app.EnemyDef.CONTINUE_FLAG)" },
    model = { "app.cEnemyBrowser", "get_Mesh()" },
    valid = { "via.GameObject", "get_Valid()" },
    matrix = { "app.cMeshIntersectionResultWrapper", "calculateConstMat(via.Transform, via.render.Mesh, via.mat4, System.UInt64)" },
    continue = { "app.cHunterWeaponHandlingBase", "set_IsHitInfoContinue(System.Boolean)" },
    sight = { "app.HunterCharacter", "get_SightController()" },
    eye = { "app.cHunterSightController", "get_CameraCheckPos()" },
    dir = { "app.cHunterSightController", "get_CameraLookAtDir()" },
    input = { "app.cHunterActionBase", "get_ActionArg()" },
    look = { "app.cHunterActionArg", "get_CameraLookAtDir()" },
    target = { "app.cHunterActionArg", "get_StartSightPos()" },
    face = { "app.HunterCharacter", "setAngleYRotatorDampingTarget(via.vec3, System.Single, System.Single)" },
    query = { "ace.RaycastManager`1<app.RAY_CAST_TYPE>", "createAppQueryInfo(System.Int32)" },
    cast = { "ace.RaycastManagerBase", "castSphereImmediate(ace.RaycastManagerBase.cQueryInfo, via.vec3, via.vec3, System.Single, System.Action`1<via.physics.ShapeCastResult>)" },
    count = { "via.physics.ShapeCastResult", "get_NumContactPoints()" },
    collider = { "via.physics.ShapeCastResult", "getContactCollidable(System.UInt32)" },
    object = { "via.physics.Collidable", "get_GameObject()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    scar = { "app.EnemyScar", "get_Pos()" },
    turn = { "app.cHunterActionBase", "startAngleYRotToTarget(via.vec3, System.Single, app.mcAngleYRotator.SET_TYPE, via.curve.EaseType)" },
    fly = { "app.HunterCharacter", "toFly()" },
    character = { "app.CharacterBase", "onContinueFlag(app.CharacterDef.CONTINUE_FLAG)" },
    flag = { "app.HunterCharacter", "onWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    hunter = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    mot = { "app.HunterCharacter", "get_HunterMot()" },
    basic = { "app.HunterCharacter.cMotionSupporter", "get_BaseBasicMotionSeq()" },
    speed = { "app.motion_track.HunterBasic", "get_ActionValue1()" },
    move = { "via.Transform", "set_Position(via.vec3)" },
}

local dead = core.enum("app.cDamageParamEm.STATUS_BIT", "DEAD")
local catch = core.enum("app.SlingerTip.BEHAVE", "CATCHER")
local wait = core.enum("app.SlingerRopeController.STATE", "RETURN_WAIT")
local ungrouped = core.enum("app.Hit.HIT_ID_GROUP", "NONE")
local disabled = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_CONST_CHARACTER")
local query = core.enum("app.RAY_CAST_TYPE", "ATTACK_GET_PLAYER_CHARA_ALL")
local lock = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP01_HOLD_CONST_INFO")
local target = core.enum("app.WeaponDef.CONTINUE_FLAG", "HOLD_AIM_ATTACK_HIT_TARGET")
local press = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_PRESS")
local control = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_CHARA_CTRL_OVERWRITE_POS")
local replica = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_CHARA_CTRL_OVERWRITE_POS_REPLICA")
local constrained = core.enum("app.HunterDef.CONTINUE_FLAG", "CONST_TO_EM")
local gravity = core.enum("app.CharacterDef.CONTINUE_FLAG", "ZERO_GRAVITY")
local underwater = core.enum("app.HunterDef.CONTINUE_FLAG", "UNDER_WATER")
local ex_field = core.enum("app.HunterDef.CONTINUE_FLAG", "EX_FIELD")
local in_water = core.enum("app.EffectID_Common.ID", "PL_SYSTEM_CATCH_SLINGER_IN_WATER")
local terrain_hit = core.enum("app.EffectID_Common.ID", "PL_SYSTEM_CATCH_SLINGER_HIT_TERRAIN")
local ids = data.guide.ids
local below = "attack guard dodge aim fall walk sheathe"
local use = "WP01_BOOST_AIM"
local float = sdk.find_type_definition("System.Nullable`1<System.Single>")
local target_key = sdk.find_type_definition("app.TargetAccessKeyUtil"):get_method(API.key)

local function optional(value)
    local v = ValueType.new(float)

    if value then
        v:set_field("_HasValue", true)
        v:set_field("_Value", value)
    end

    return v
end

-- cHunterWp01Handling.getNearestScarPosSlingerTarget (0xd490f10).
local function nearest(origin, direction, distance)
    local rays = sdk.get_managed_singleton("app.AppRaycastManager")
    local info = rays and rays:call(API.query, query)
    local result = info and rays:call(API.cast, info, origin, origin + direction * distance, 1.0, nil)
    if not result then
        return
    end

    for i = 0, result:call(API.count) - 1 do
        local collider = result:call(API.collider, i)
        local object = collider and collider:call(API.object)
        local scar = object and object:call(API.component, sdk.typeof("app.EnemyScar"))
        if scar then
            return scar:call(API.scar)
        end
    end
end

local function start(p, s, arg)
    local sight = p.hunter:call(API.sight)
    local origin = sight:call(API.eye)
    local range = s.move.ShootDistMax
    local pos = core.guard("Hook Slinger target", nearest, origin, sight:call(API.dir), range)

    if not pos or pos:length() == 0 then
        pos = origin + arg:call(API.look) * range
    end

    local terrain = arg:call(API.target)
    if terrain and terrain:get_field("_HasValue") then
        local at = terrain:get_field("_Value")
        if (at - origin):length() < (pos - origin):length() then
            s.near = true
            pos = at
        end
    end

    s.point = pos
end

-- SlingerRopeController.doStart binds the wound hitbox to the default tip (0x5dd4dca).
local wound = 100

local function enable_wound(rope, s)
    local collider = rope:get_field("_RequestSetCol")
    local hits = rope:get_field("_HitController")
    if collider and hits then
        hits:call(API.refresh, wound, ungrouped, 0)
        collider:call(API.register, 0, wound)
        s.wound, s.rope = collider, rope
    end
end

local function disable_wound(s)
    if s and s.wound then
        s.wound:call(API.unregister, 0, wound)
        s.wound, s.rope = nil, nil
    end
end

local function shoot(p, s)
    local rope = p.hunter:call(API.rope)
    if not rope then
        return
    end

    local scale = s.near and (s.point - core.position(p.hunter)):length() / s.move.ShootDistMax or 1
    local settings = ValueType.new(sdk.find_type_definition("app.SlingerRopeController.SHOT_OPTION"))
    settings:set_field("EnableAttack", true)
    settings:set_field("OverrideShotTime", optional(s.move.SlingerShotDuration * scale))
    settings:set_field("OverrideWindTime", optional(s.move.SlingerWindDuration * scale))
    local option = ValueType.new(sdk.find_type_definition("System.Nullable`1<app.SlingerRopeController.SHOT_OPTION>"))
    option:set_field("_HasValue", true)
    option:set_field("_Value", settings)
    s.shot = true
    rope:call(API.shoot, s.point, catch, nil, option)
    enable_wound(rope, s)
end

-- evHit_AttackPostProcess only saves the contact. The throw consumes it on the next update (0x93917a0).
local function contact(s, info)
    local damage = info:call(API.damage)
    if not damage or not damage:get_type_definition():is_a("app.cDamageParamEm") or damage:get_field("StatusBit"):call(API.blocked, dead)
        or not (damage:get_field("IsHitWeakPoint_Scar") or damage:get_field("IsHitWeakPoint_Parts")) then
        return
    end

    s.contact, s.damage = info:add_ref(), damage:add_ref()
end

-- Wp01Action.checkOtherPlayerConstSamePos (0xc1fb640).
local function same_wound(other, key, index)
    local holder = other:call(API.holder)
    local hook = holder and holder:call(API.attached)
    if not hook or hook:get_field("PointIndex") ~= index then
        return false
    end

    local target = hook:get_field("TargetEm")
    return target:get_field("Category") == key:get_field("Category")
        and target:get_field("UniqueIndex") == key:get_field("UniqueIndex")
end

local function occupied(object, damage)
    local index = damage:call(API.scar_index)
    if index < 0 then
        index = damage:call(API.parts)
    end

    return weapon.any_other_player(same_wound, target_key:call(nil, object), index)
end

local function latch(p, s)
    local info, damage = s.contact, s.damage
    s.contact, s.damage = nil, nil
    local object = info:call(API.owner)
    local accessor = object and object:call(API.valid) and object:call(API.component, sdk.typeof("app.EnemyAccessor"))
    local context = accessor and accessor:call(API.context)
    local browser = context and context:call(API.browser)

    if not browser or browser:call(API.disabled, disabled) then
        return
    end

    p.handling:call(API.weak, info:call(API.col), info:call(API.pos))
    p.handling:call(API.attach, info, damage)
    local mesh = p.handling:call(API.mesh)

    if mesh and not occupied(object, damage) then
        s.hit = { object = object, browser = browser, mesh = mesh, model = browser:call(API.model) }
    end
end

-- cBoostAimMove.updateTargetPos (0x8d543a0).
local function track(p, s)
    local hit = s.hit
    if not hit.object:call(API.valid) or not hit.model then
        return
    end

    local transform = hit.object:call(core.API.object_transform)
    local mat = s.matrix
    if transform and hit.mesh:call(API.matrix, transform, hit.model, mat, 0) then
        s.point = Vector3f.new(mat:get_field("m30"), mat:get_field("m31"), mat:get_field("m32"))
        local rope = p.hunter:call(API.rope)
        if rope and rope:call(API.state) == wait then
            rope:set_field("_ShootingTargetPos", core.nullable_vec3(s.point))
            rope:set_field("_TipPos", s.point)
        end
    end
end

local function retract(p, immediate)
    local rope = p.hunter:call(API.rope)
    if rope then
        rope:call(API.retract, immediate, true, optional())
    end
end

-- cBoostAimRopeHookThrow.doUpdate (0x9391936) positions the tip before playing the impact.
local function miss(p, s)
    local rope = p.hunter:call(API.rope)
    local tip = rope and rope:call(API.tip_object)
    local effects = p.hunter:call(API.effects)
    if tip and tip:call(API.valid) and effects then
        tip:call(core.API.object_transform):call(API.move, s.point)
        effects:call(API.tip_hit, terrain_hit, nil)
    end
end

local function move(wp, p, s)
    local dt = p.seconds or 0
    p.hunter:call(API.fly)
    p.hunter:call(API.character, gravity)
    p.hunter:call(API.hunter, press)
    p.hunter:call(API.hunter, control)
    p.hunter:call(API.hunter, replica)
    p.hunter:call(API.hunter, constrained)
    p.handling:call(API.continue, true)
    track(p, s)

    if s.motion == 58 then
        if motions.over(p) then
            wp.play(p, s, 53)
        end

        return
    end

    if s.motion == 54 then
        s.elapsed = (s.elapsed or 0) + dt
        if s.elapsed >= s.move.MoveTimeLimit or s.hit.browser:call(API.disabled, disabled) then
            s.failed = true
            return
        end
    end

    local pos = core.position(p.hunter)
    local delta = s.point + Vector3f.new(table.unpack(s.move.ArriveOffset)) - pos
    local distance = delta:length()
    if distance > 0 then
        local speed = p.hunter:call(API.mot):call(API.basic):call(API.speed)
        local step = dt * s.move.MoveSpeed * (speed > 0 and speed or 1)
        local transform = p.hunter:call(core.API.character_object):call(core.API.object_transform)
        transform:call(API.move, pos + delta * (step / distance))
    end

    if distance < s.move.ArriveDist then
        s.arrived = true
        retract(p, false)
    elseif s.motion == 53 and motions.over(p) then
        wp.play(p, s, 54)
    elseif s.motion == 53 and wp.fired(p, s, "ActionTrg1") then
        retract(p, false)
    end
end

function aim.enter(wp, p, s)
    wp.focus, wp.tapped = nil, nil

    if s.name == "cBoostAimMove" then
        s.hit = s.options.hit
        s.point = p.hunter:call(API.rope):call(API.tip)
        s.matrix = ValueType.new(sdk.find_type_definition("via.mat4"))
        p.handling:call(API.continue, true)
        s.action:call(API.turn, s.point - core.position(p.hunter), s.move.StartTurnTime, 0, 8)
    elseif s.class == "cAimComboConst" and wp.hooked then
        s.hooked = true
        wp.hooked = nil
    end
end

function aim.step(wp, p, s)
    if s.name == "cBoostAim" then
        s.aim_range = s.motion == 51 or p.bank == data.bank and p.motion_id == 50 and p.frame >= data.param.AimReadyFrame
        if not s.ready and s.aim_range then
            s.ready = boost.active or boost.available(use) and boost.request(use)
        end

        if s.motion == 50 and motions.over(p) then
            wp.play(p, s, 51)
        end
    elseif s.name == "cBoostAimRopeHookThrow" or s.name == "cBoostAimMove" then
        p.hunter:call(API.flag, lock)
        p.hunter:call(API.flag, target)

        if s.name == "cBoostAimMove" then
            move(wp, p, s)
        elseif not s.shot then
            local arg = s.action:call(API.input)

            if not s.point then
                start(p, s, arg)
            end

            p.hunter:call(API.face, arg:call(API.look), s.move.StartTurnSpeed, 0)

            if wp.fired(p, s, "ShootTrg") then
                s.missed = true
                shoot(p, s)
                s.missed = not s.shot
            end
        elseif not s.hit then
            local rope = p.hunter:call(API.rope)
            s.missed = not rope or rope:call(API.progress) >= 1

            if rope and (p.hunter:call(core.API.continue_flag, underwater) or p.hunter:call(core.API.continue_flag, ex_field)) then
                local effects = p.hunter:call(API.effects)
                if effects then
                    effects:call(API.tip_loop, in_water, 0, nil)
                end
            end

            if s.motion == 52 and motions.over(p) then
                wp.play(p, s, 57)
            end
        end
    elseif s.hooked and s.fresh then
        wp.play(p, s, 55)
    end
end

function aim.commands(wp, p, s)
    if s.name == "cBoostAim" then
        if not core.keep(p, "KEEP_AIM_SP_B") then
            if s.ready then
                return wp.start(p, "cBoostAimRopeHookThrow", below)
            end

            return wp.parts.ask_for(p, "cAimComboStart", below)
        end

        return true
    elseif s.name == "cBoostAimRopeHookThrow" then
        if s.contact then
            core.guard("Hook Slinger attachment", latch, p, s)
        end

        if s.hit then
            return wp.start(p, "cBoostAimMove", below, { motion = 58, hit = s.hit })
        elseif s.missed or not s.shot and motions.over(p) then
            if s.shot and not s.impact then
                s.impact = true
                core.guard("Hook Slinger impact", miss, p, s)
            end

            return wp.start(p, "cBoostAimFail", below)
        end

        return true
    elseif s.name == "cBoostAimMove" then
        if s.arrived then
            wp.hooked = wp.parts.ask_for(p, "cAimComboConst", below)
        elseif s.failed then
            return wp.start(p, "cBoostAimFail", below)
        end

        return true
    end
end

function aim.input(wp, p, s)
    if not wp.row(p, "cBoostAim") or wp.pending or wp.parts.chord() or wp.parts.gesturing() then
        wp.focus, wp.tapped = nil, nil
        return
    end

    local _, cancel = wp.tracks(p)
    local open = wp.parts.open(p, cancel, "AIM_COMBO_START")
        or not cancel and wp.parts.on_action(p, "cIdle", "cAimIdle", "cMove", "cAimWalk", "cAimWalkStop")
    if boost.available(use) and wp.input(p, "AIM_SP_B", "AIM_COMBO_START", open) then
        wp.tapped = true
    end

    if core.keep(p, "KEEP_AIM_SP_B") and boost.available(use) then
        wp.focus = (wp.focus or 0) + (p.seconds or 0)
        if open and wp.focus > data.param.BoostAimLongPressTime then
            return wp.start(p, "cBoostAim", below)
        end

        if wp.tapped then
            wp.parts.claim("attack aim walk sheathe")
        end
    else
        local pending = wp.tapped
        wp.focus, wp.tapped = nil, nil

        if pending and open then
            return wp.parts.ask_for(p, "cAimComboStart", below)
        end
    end
end

function aim.redirect(wp, p, s, name, category)
    if s.name == "cBoostAim" or s.name == "cBoostAimRopeHookThrow" or s.name == "cBoostAimMove" then
        return category == 2 or name == "cIdle" or name == "cFall" or name == "cMove" or name == "cAimIdle"
    end

    if name == "cAimComboStart" and wp.row(p, "cBoostAim") and boost.available(use) and core.keep(p, "KEEP_AIM_SP_B") then
        wp.tapped = true
        return true
    end
end

function aim.exit(wp, p, s, next)
    disable_wound(s)

    if s.name == "cBoostAimRopeHookThrow" and next.name ~= "cBoostAimMove" or s.name == "cBoostAimMove" then
        retract(p, s.name == "cBoostAimMove")
        p.handling:call(API.continue, next.class == "cAimComboConst")
    end

    if next.class ~= "cAimComboConst" then
        wp.hooked = nil
    end
end

function aim.guide(wp, p, s)
    if (s.class == "cAimIdle" or s.class == "cAimWalk" or s.class == "cAimWalkStop") and boost.available(use) then
        return ids.WP01_EXP_BOOST_AIM_WAIT
    end
end

function aim.reset(wp, p)
    disable_wound(wp.state)

    if p and wp.state and (wp.state.shot or wp.state.name == "cBoostAimMove") then
        retract(p, true)
    end

    wp.focus, wp.tapped, wp.hooked = nil, nil, nil
end

-- updateShot registers set 100 before moving the tip (0x8074fb, 0x80792f).
local function register_wound(s, rope)
    if core.same(s.rope, rope) then
        s.wound:call(API.register, 0, wound)
    end
end

function aim.install(wp)
    sight(wp)

    sdk.hook(sdk.find_type_definition("app.SlingerRopeController"):get_method(API.update_shot), function(args)
        local s = wp.state
        if s and s.wound and wp.player() then
            core.guard("Hook Slinger flight", register_wound, s, sdk.to_managed_object(args[2]))
        end
    end)

    sdk.hook(sdk.find_type_definition("app.SlingerRopeController"):get_method(API.hit), function(args)
        local p, s = wp.player(), wp.state
        if p and s and s.shot and not s.hit and core.same(p.hunter:call(API.rope), sdk.to_managed_object(args[2])) then
            core.guard("Hook Slinger wound", contact, s, sdk.to_managed_object(args[3]))
        end
    end)
end

return aim
