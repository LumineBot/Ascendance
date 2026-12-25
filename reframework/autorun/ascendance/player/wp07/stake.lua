local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local effects = require("ascendance.player.wp07.effects")
local weapon = require("ascendance.player.wpcommon.weapon")
local attachment = require("ascendance.player.wpcommon.attachment")
local motions = require("ascendance.motions")
local shells = require("ascendance.player.wp07.shell")

local stake = {}
local start = "cRevolvingSteakStart"
local rapid = "cRevolvingSteakShoot"
local finish = "cRevolvingSteakEnd"
local load = "cRevolvingSteakFullReloadAttack"
local attach = "cRevolvingSteakConstStart"
local fire = "cRevolvingSteakConstShoot"
local cannon = "cPileShoot"
local thrust = "cPileStab"
local auger = "cBoostActionFinishStab"
local follow = kit.set(start, rapid, finish, cannon, thrust)

local API = core.api {
    swing_enter = { "app.cWpAttackActionBase", "doEnter()" },
    swing_update = { "app.cWpAttackActionBase", "doUpdate()" },
    land_enter = { "app.PlayerCommonAction.cHunterActionSingleMotionBase", "doEnter()" },
    land_update = { "app.PlayerCommonAction.cHunterActionSingleMotionBase", "doUpdate()" },
    motion = { "app.HunterCharacter", "get_HunterMot()" },
    basic = { "app.HunterCharacter.cMotionSupporter", "get_BaseBasicMotionSeq()" },
    phase = { "app.motion_track.HunterBasic", "get_ActionPhase()" },
    trigger = { "app.motion_track.HunterBasic", "get_ActionTrg1()" },
    charging = { "app.motion_track.HunterBasic", "get_ActionFlag1()" },
    shoot = { "app.motion_track.HunterBasic", "get_ShootTrg()" },
    post = { "app.cHunterWp07Handling", "doOnHit_AttackPost(app.HitInfo, System.Boolean)" },
    damage = { "app.HitInfo", "get_DamageOwner()" },
    position = { "app.HitInfo", "get_Position()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    valid = { "via.GameObject", "get_Valid()" },
    context = { "app.EnemyAccessor", "get_ContextEm()" },
    browser = { "app.cEnemyContext", "get_Browser()" },
    find = { "app.EnemyManager", "findEnemy_UniqueIndex(System.Int32)" },
    present = { "app.cEnemyManageInfo", "get_CharacterValid()" },
    object = { "app.cEnemyManageInfo", "get_Object()" },
    enemy = { "app.cEnemyBrowser", "get_UniqueIndex()" },
    live = { "app.cEnemyBrowser", "get_IsContextValid()" },
    alive = { "app.cEnemyBrowser", "get_IsCharacterValid()" },
    disabled = { "app.cEnemyBrowser", "get_IsDisableConstCharacter()" },
    mesh = { "app.cEnemyBrowser", "get_Mesh()" },
    point = { "app.cEnemyBrowser", "getSlashAxeMeshConstResult(via.vec3, System.Single)" },
    result = { "app.cMeshIntersectionResultWrapper", "get_Result()" },
    part = { "via.render.MeshIntersectionResult", "get_PartId()" },
    count = { "via.render.Mesh", "getPartsEnableCount()" },
    visible = { "via.render.Mesh", "getPartsEnable(System.UInt64)" },
    joint = { "via.Transform", "getJointByName(System.String)" },
    mount = { "app.HunterCharacter",
        "activateConstrainObject(via.Joint, via.GameObject, app.cMeshIntersectionResultWrapper, System.Single, System.Nullable`1<via.vec3>, System.Nullable`1<via.vec3>, System.UInt64)" },
    constraint = { "app.HunterCharacter", "isConstraintObjectVisible()" },
    buried = { "app.PlayerCommonActionComponent.acConstBuriedCheck", "get_IsBuried()" },
    shock = { "app.HunterCharacter", "sendEmDisableShockAbsorber(via.GameObject, System.Boolean, System.Nullable`1<via.vec3>, System.Single)" },
    stamina = { "app.HunterCharacter", "get_HunterStamina()" },
    enough = { "app.cHunterStamina", "checkStaminaEnough(app.HunterStaminaUseTrigger.TYPE_Fixed)" },
    option = { "app.HunterCharacter", "setConstrainObjectAttr(app.mcConstrainObject.CONSTRAINT_OPTIONBit, System.Boolean)" },
    release = { "app.HunterCharacter", "deactivateConstrainObject(System.Single, System.Nullable`1<via.vec3>)" },
    posture = { "app.HunterCharacter", "resetPosture(System.Single)" },
    character = { "app.CharacterBase", "onContinueFlag(app.CharacterDef.CONTINUE_FLAG)" },
    hunter = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    fire = { "app.cHunterWp07Handling", "shootRyuugekiShell()" },
    rate = { "app.cHunterSkill", "getSkillArtilleryWp07RyuugekiTimerRate()" },
    reload = { "app.cHunterSkill", "getSkillReloadUpMotionSpeed()" },
    aim = { "app.cHunterActionArg", "get_IsAim()" },
    camera = { "app.cHunterActionArg", "get_CameraLookAtDir()" },
    params = { "app.cPlayerCatalogHolder", "get_Wp07ActionParam()" },
    drill = { "app.user_data.Wp07ActionParam", "get_AimDrill_AimAdjustParam()" },
    adjust = { "app.HunterCharacter", "onGunnerAimAdjust(via.vec3, app.cGunnerAimAdjustParam, System.Nullable`1<via.vec3>)" },
}

local press = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_PRESS")
local first_phase = core.enum("app.HunterDef.ACTION_PHASE", "PHASE_1")
local finished = core.enum("ace.ActionDef.UPDATE_RESULT", "END")
local ongoing = core.enum("ace.ActionDef.UPDATE_RESULT", "CONTINUE")
local control = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_CHARA_CTRL_OVERWRITE_POS")
local replica = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_CHARA_CTRL_OVERWRITE_POS_REPLICA")
local constrained = core.enum("app.HunterDef.CONTINUE_FLAG", "CONST_TO_EM")
local gravity = core.enum("app.CharacterDef.CONTINUE_FLAG", "ZERO_GRAVITY")
local normal = core.enum("app.mcConstrainObject.CONSTRAINT_OPTIONBit", "MESH_CONST_AXIS_Z_TO_NORMAL_MINUS")
local freeze_x = core.enum("app.mcConstrainObject.CONSTRAINT_OPTIONBit", "FREEZE_AXIS_X")
local freeze_z = core.enum("app.mcConstrainObject.CONSTRAINT_OPTIONBit", "FREEZE_AXIS_Z")
local forward = core.enum("app.PlayerCommand.TYPE", "DODGE_FRONT")
local dodge = core.enum("app.HunterStaminaUseTrigger.TYPE_Fixed", "BASIC_DODGE")
local steps = { [-1] = "cDodgeBack", [0] = "cDodgeFront", "cDodgeBackLong", "cDodgeLeft", "cDodgeRight" }

local function clear_target(wp)
    if wp.target then
        wp.target.point:release()
        wp.target = nil
    end
end

local function valid(target)
    return target and target.object:call(API.valid) and target.browser:call(API.live)
        and target.browser:call(API.alive) and not target.browser:call(API.disabled)
end

-- isVisibleParts (0x4c7a130) indexes PartsEnable with the intersection's part ID.
local function visible(target)
    if not valid(target) then
        return false
    end

    local mesh = target.browser:call(API.mesh)
    local id = target.part
    return mesh and (not id or id < mesh:call(API.count) and mesh:call(API.visible, id))
end

local function hit(wp, p, s, info)
    local object = info:call(API.damage)
    local accessor = object and object:call(API.component, sdk.typeof("app.EnemyAccessor"))
    local context = accessor and accessor:call(API.context)
    local browser = context and context:call(API.browser)
    if not browser or browser:call(API.disabled) then
        return
    end

    if s.name == auger then
        s.hitting = true
    elseif s.name ~= finish or not s.fired then
        -- setPileConstMesh (0x5ed3f6e) uses Wp08's SwordDischargeConst_MaxBeginLength.
        local result = browser:call(API.point, info:call(API.position), 10.0)
        local point = result and result:get_field("Item1")
        clear_target(wp)

        if point then
            local enemy, index = browser:call(API.enemy), result:get_field("Item2")
            if enemy >= 0 and not attachment.occupied(p, enemy, index, false) then
                local intersection = point:call(API.result)

                wp.target = {
                    point = point:add_ref(),
                    part = intersection and intersection:call(API.part),
                    browser = browser,
                    object = object,
                    enemy = enemy,
                    index = index,
                }
            end
        end
    end
end

local function can_attach(wp, p)
    return wp.target and p.handling:call(wp.api.ready) and not p.handling:call(wp.api.dull) and visible(wp.target)
end

local function prepare_mount(wp, p, starting)
    local target = wp.target
    if not visible(target) then
        return false
    end

    -- cWp07PileConst.success (0x72f4f75) resolves the monster from the saved index.
    local manager = sdk.get_managed_singleton("app.EnemyManager")
    local info = manager and manager:call(API.find, target.enemy)
    local object = info and info:call(API.present) and info:call(API.object)
    if not object then
        return false
    end

    target.object = object
    attachment.mark(p, target, starting)
    return true
end

local function mount(wp, p, s)
    local target = wp.target
    local transform = p.hunter:call(core.API.character_object):call(core.API.object_transform)
    local joint = transform:call(API.joint, "R_Wep")
    if not joint then
        return false
    end

    local pos = core.nullable_vec3(Vector3f.new(table.unpack(s.move.ConstOffsetPos)))
    local rot = core.nullable_vec3(Vector3f.new(table.unpack(s.move.ConstRotateRate)))
    p.hunter:call(API.mount, joint, target.object, target.point, s.move.PhantomWarpTime, pos, rot, normal)
    wp.attached = p.hunter
    p.hunter:call(API.option, freeze_x, true)
    p.hunter:call(API.option, freeze_z, true)
    s.timer = wp.data.param.RyuugekiShot_ChargeTime - wp.data.param.RyuugekiShot_ChargeTime_Short
    s.rate = p.hunter:call(core.API.skill):call(API.rate)
    return true
end

local function release(wp, shooting)
    local hunter, target = wp.attached, wp.target and wp.target.object
    if hunter then
        if target and target:call(API.valid) then
            hunter:call(API.shock, target, true, core.nullable_vec3(), 0.0)
        end

        if not shooting then
            wp.attached = nil
            hunter:call(API.release, 0.5, core.nullable_vec3())
        end
    end

    clear_target(wp)
end

function stake.enter(wp, p, s, starting)
    local name = s.name or s.class
    s.stake = follow[name] or name == attach or name == fire

    if name == thrust or name == start and s.motion == 20 then
        wp.heat = 0
    end

    if name == thrust or not s.stake then
        clear_target(wp)
    end

    if name == load then
        s.reload = true
    elseif name == attach then
        s.prepared = prepare_mount(wp, p, starting)
    elseif name == fire then
        s.airborne = true
    end
end

function stake.exit(wp, p, old, s)
    if old.name == attach then
        effects.stop(wp)
        release(wp, s and s.name == fire)
    elseif old.name == fire and wp.attached then
        release(wp)
    elseif old.name == rapid and s and s.name == rapid then
        clear_target(wp)
    elseif old.name == finish and old.fired or old.name == cannon then
        wp.heat = 0
    end
end

-- ConstStart keeps the constraint through the motion change to ConstShoot (0x8a3f538, 0x836ddb5).
local function entered(wp, p, s)
    if s.name == attach then
        s.attached = s.prepared and mount(wp, p, s)
    else
        release(wp)
        p.hunter:call(API.posture, -1.0)
        weapon.jump(p, s.move.JumpParam)
    end
end

local function detach(s, seq)
    s.detached = true
    s.fall = seq:call(API.phase) == first_phase
    return finished
end

local function charging(wp, p, s, seq, ended)
    if s.detached then
        return finished
    end

    p.hunter:call(wp.api.fly)
    p.hunter:call(API.character, gravity)
    p.hunter:call(API.hunter, press)
    p.hunter:call(API.hunter, control)
    p.hunter:call(API.hunter, replica)
    p.hunter:call(API.hunter, constrained)

    if not s.attached or not valid(wp.target) or not p.hunter:call(API.constraint)
        or s.component and s.component:call(API.buried) then
        return detach(s, seq)
    end

    if seq:call(API.trigger) then
        p.hunter:call(API.shock, wp.target.object, false, core.nullable_vec3(core.position(p.hunter)), s.move.ShockAbsoberDisableRadius)
    end

    local full = wp.data.param.RyuugekiShot_ChargeTime

    if seq:call(API.charging) then
        s.timer = s.timer + p.handling:call(core.API.elapsed) * s.rate
        effects.charge(p, s.timer / full)
    end

    -- ConstStart.doUpdate (0x8a3f26b, 0x8a3f36c) hands off to the shell on ShootTrg.
    if seq:call(API.shoot) then
        effects.stop(wp)
        shells.pile(wp, p)
        s.fired = true
    elseif not s.fired then
        effects.drill(wp, p)
    end

    if s.motion == 25 then
        s.charged = s.timer >= full
    elseif ended then
        wp.play(p, s, 25)
    end

    if attachment.occupied(p, wp.target.enemy, wp.target.index, true) then
        return detach(s, seq)
    end

    return ongoing
end

local function shooting(wp, p, s, seq, ended)
    if not s.fired then
        effects.charge(p, 1.0)

        if seq:call(API.shoot) then
            p.handling:call(API.fire)
            shells.heat(wp, p, 1)
            s.fired = true
        end
    end

    if seq:call(API.trigger) then
        shells.blast(wp)
    end

    if s.motion == 28 then
        return ended and finished or ongoing
    elseif weapon.landed(p) then
        wp.play(p, s, 28)
    else
        p.hunter:call(wp.api.fly)

        if s.motion == 26 and ended then
            wp.play(p, s, 27)
        end
    end

    return ongoing
end

local function update(wp, p, s, ended)
    local seq = p.hunter:call(API.motion):call(API.basic)

    if s.name == attach then
        return charging(wp, p, s, seq, ended)
    end

    return shooting(wp, p, s, seq, ended)
end

local function aim(wp, p)
    local _, _, flags = wp.tracks(p)
    if kit.in_window(flags, "ActionFlag2", p.frame, wp.filters) then
        local arg = p.hunter:call(core.API.hunter_context):call(core.API.action_arg)
        if arg:call(API.aim) then
            -- Wp07ActionParam02._RevolvingSteakAimAdjustParam matches _AimDrill_AimAdjustParam (0x868ebcb).
            local param = sdk.get_managed_singleton("app.PlayerManager"):call(core.API.catalog):call(API.params)
            p.hunter:call(API.adjust, arg:call(API.camera), param:call(API.drill), core.nullable_vec3())
        end
    end
end

function stake.step(wp, p, s)
    local name = s.name
    if name == start or name == rapid or name == finish or name == cannon then
        if name ~= cannon then
            boost.hold(0)
            aim(wp, p)
        end

        if name == finish or name == cannon then
            wp.short(p)
        end

        if not s.fired and wp.fired(p, s, "ShootTrg") then
            if name == rapid then
                shells.rapid(wp, p)
            elseif name ~= start or p.handling:call(wp.api.pile) then
                if name == cannon then
                    shells.heat(wp, p, 2)
                end

                shells.pile(wp, p)
            end

            s.fired = true
        end
    elseif name == load then
        boost.hold(200)
        wp.guard(p)

        if s.fresh then
            weapon.multiply(p, p.hunter:call(core.API.skill):call(API.reload))
        end
    end
end

local function after_reload(wp, p)
    if wp.input(p, "ATTACK_00_01", "BULLET_FIRE") then
        return wp.parts.ask_for(p, "cBulletFire", wp.priority)
    elseif wp.dash(p) then
        return true
    elseif wp.input(p, "ATTACK_SP_00", "STAB_COMBO") then
        return wp.parts.ask_for(p, "cGuardStab1", wp.priority)
    elseif wp.input(p, "ATTACK_00", "STAB_COMBO") then
        return wp.parts.ask_for(p, "cStab1", wp.priority)
    elseif wp.input(p, "ATTACK_SP_01", "RELOAD") then
        return wp.reload(p)
    end
end

-- updateCommand (0x54cc87f) masks both single presses even during pre-cancel.
local function point_blank(wp, p)
    local mount = wp.input(p, "ATTACK_SP_00_01", "REVOLVING_STEAK_CONST_START")
    if mount or wp.kept.ATTACK_SP_00_01 then
        wp.kept.ATTACK_00, wp.kept.ATTACK_01 = nil, nil
        return mount, true
    end
end

local function burst(wp, p, s)
    if not p.handling:call(wp.api.dull) then
        local mount, masked = point_blank(wp, p)
        if mount and can_attach(wp, p) then
            return wp.start(p, attach, wp.priority)
        end

        if not masked and p.handling:call(wp.api.loaded) and wp.input(p, "ATTACK_01", "REVOLVING_STEAK_SHOOT") then
            return wp.start(p, rapid, wp.priority)
        end

        if not masked and wp.input(p, "ATTACK_00", "PILE_SHOOT") then
            if p.handling:call(wp.api.pile) then
                return wp.start(p, finish, wp.priority)
            end

            return wp.reload(p)
        end
    end

    if not s.fresh and motions.over(p) then
        return wp.start(p, finish, wp.priority)
    end

    return true
end

local function on_thrust(wp, p, loaded)
    -- Wp07_Pack.table_906e6363 and Wp07.table_47315458 share the R2 + △ + ○ press.
    local mount, masked = point_blank(wp, p)
    local spin = not masked and wp.input(p, "ATTACK_01", "REVOLVING_STEAK_START")
    local shoot = not masked and wp.input(p, "ATTACK_00", "PILE_SHOOT")
    if not (spin or mount or shoot) then
        return
    end

    if not loaded then
        return wp.reload(p)
    elseif p.handling:call(wp.api.dull) then
        return wp.parts.ask_for(p, "cPileNoAmmo", wp.priority)
    elseif spin then
        return wp.start(p, start, wp.priority)
    elseif mount and can_attach(wp, p) then
        return wp.start(p, attach, wp.priority)
    end

    return wp.parts.ask_for(p, cannon, wp.priority)
end

function stake.evade(wp, p, s)
    if s.name or s.class ~= thrust then
        return
    end

    local _, cancel = wp.tracks(p)
    local pre = kit.in_window(cancel, "PreDodge", p.frame)
    local open = wp.parts.open(p, cancel, "Dodge")
    if (pre or open) and kit.press("DODGE").pushed then
        s.dodge = weapon.direction(p)
    end

    if wp.parts.taken(p, "DODGE", pre, open) and p.hunter:call(API.stamina):call(API.enough, dodge) then
        return wp.parts.ask_for(p, steps[s.dodge or weapon.direction(p)], wp.priority)
    end
end

function stake.commands(wp, p, s)
    local name = s.name or s.class
    if name == load then
        return after_reload(wp, p)
    elseif name == attach then
        if s.charged or s.detached and not s.fall then
            return wp.start(p, fire, wp.priority)
        elseif s.detached then
            return wp.parts.ask_for(p, "cFall", wp.priority)
        end

        return true
    elseif name == fire then
        return s.motion ~= 28
    elseif name == start or name == rapid then
        return burst(wp, p, s)
    elseif not follow[name] then
        return
    end

    local loaded = p.handling:call(wp.api.pile)

    if name == thrust then
        return on_thrust(wp, p, loaded)
    elseif loaded and name == cannon and p.commands and p.commands:call(core.API.check_normal, forward) then
        return wp.start(p, start, wp.priority)
    end

    if loaded and wp.input(p, "ATTACK_SP_00_01", "REVOLVING_STEAK_CONST_START") and can_attach(wp, p) then
        return wp.start(p, attach, wp.priority)
    elseif (name == finish or name == cannon) and not loaded
        and wp.input(p, "ATTACK_00", "REVOLVING_STEAK_FULLRELOAD_ATTACK") then
        return wp.start(p, load, wp.priority)
    end
end

function stake.redirect(wp, p, s, target, category)
    local name = s.name
    if not name and s.class == thrust then
        if target == "cPileNoAmmo" and not p.handling:call(wp.api.pile) then
            return wp.reload(p)
        elseif target == cannon and p.handling:call(wp.api.dull) then
            return wp.parts.ask_for(p, "cPileNoAmmo", wp.priority)
        end
    elseif name == attach or name == fire and s.motion ~= 28 or name == start or name == rapid then
        return category == 2 or target == "cIdle" or target == "cMove" or target == "cFall"
    elseif name == fire then
        return category == 2 and target ~= "cAimStab" and target ~= "cRyuugekiStart" and target ~= "cNoAmmo"
    elseif name == finish or name == cannon or name == load then
        return target == "cPileStab" or target == "cQuickReload"
            or name ~= load and (target == "cGuardStab1" or target == "cBulletFire")
    end
end

function stake.guide(wp, p, s)
    local ids = wp.data.guide.ids

    if (s.name or s.class) == thrust then
        return ids.WP07_EXP_PILE_STAB, can_attach(wp, p) and ids.WP07_EXP_PILE_STAB_CONST or nil
    elseif s.name == start or s.name == rapid or s.name == finish then
        return ids.WP07_EXP_REVOLVING_STEAK_START, can_attach(wp, p) and ids.WP07_EXP_REVOLVING_STEAK_START_CONST or nil
    end
end

function stake.hooks(wp)
    local function before(args)
        local s = wp.state
        if s and (s.name == attach or s.name == fire) and core.same(s.action, sdk.to_managed_object(args[2])) then
            thread.get_hook_storage().point_blank = s
        end
    end

    local function after_enter(result)
        local s = thread.get_hook_storage().point_blank
        local p = s and s == wp.state and wp.player()
        if p then
            core.guard("Point Blank entry", entered, wp, p, s)
        end

        return result
    end

    local function after_update(result)
        local s = thread.get_hook_storage().point_blank
        local p = s and s == wp.state and wp.player()
        if p then
            local status = core.guard("Point Blank update", update, wp, p, s, sdk.to_int64(result) == finished)
            if status ~= nil then
                return sdk.to_ptr(status)
            end
        end

        return result
    end

    local swing = sdk.find_type_definition("app.cWpAttackActionBase")
    local land = sdk.find_type_definition("app.PlayerCommonAction.cHunterActionSingleMotionBase")
    sdk.hook(swing:get_method(API.swing_enter), before, after_enter)
    sdk.hook(land:get_method(API.land_enter), before, after_enter)
    sdk.hook(swing:get_method(API.swing_update), before, after_update)
    sdk.hook(land:get_method(API.land_update), before, after_update)

    sdk.hook(sdk.find_type_definition(wp.owner):get_method(API.post), function(args)
        local p, s = wp.player(), wp.state
        if p and s and (follow[s.name or s.class] or s.name == auger and sdk.to_int64(args[4]) & 1 == 0)
            and core.same(p.handling, sdk.to_managed_object(args[2])) then
            core.guard("Wyrmstake hit", hit, wp, p, s, sdk.to_managed_object(args[3]))
        end
    end)
end

function stake.reset(wp)
    effects.reset(wp)
    release(wp)
end

return stake
