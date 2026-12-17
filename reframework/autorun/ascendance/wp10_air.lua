local core = require("ascendance.core")
local kit = require("ascendance.kit")
local motions = require("ascendance.motions")
local data = require("ascendance.data.wp10")
local charge = require("ascendance.wp10_charge")
local air = {}

local API = core.api {
    enter = { "app.Wp10Action.cSelfJump", "doEnter()" },
    update = { "app.Wp10Action.cSelfJump", "doUpdate()" },
    input = { "app.cHunterActionBase", "get_ActionArg()" },
    active = { "app.cHunterActionArg", "get_IsEnableStartInputWorldDir()" },
    dir = { "app.cHunterActionArg", "get_StartActionInputWorldDir()" },
    turn = { "app.cHunterActionBase",
        "startAngleYRotToTarget(via.vec3, System.Single, app.mcAngleYRotator.SET_TYPE, via.curve.EaseType)" },
    forward = { "via.Transform", "get_AxisZ()" },
    fly = { "app.HunterCharacter", "toFly()" },
    landed = { "app.CharacterBase", "get_Landed()" },
    jump = { "app.HunterCharacter", "shootBodyHunterAxis(app.cGravityJumpParam, via.vec3, System.Single)" },
    previous = { "ace.cActionController", "get_PrevActionID()" },
    init = { "app.cGravityJumpParam", ".ctor()" },
    stamina = { "app.HunterCharacter", "get_HunterStamina()" },
    recovery = { "app.cHunterStamina", "get_StaminaRecoveryRate()" },
    set_recovery = { "app.cHunterStamina", "set_StaminaRecoveryRate(System.Single)" },
    keep = { "app.cHunterWp10Handling", "updateCharge(System.Int32)" },
    filter = { "app.Wp10Action", "addChargeLvFilter(app.HunterCharacter)" },
    sync = { "app.Wp10Action", "insectStaminaSync(app.HunterCharacter)" },
    parry = { "app.cHunterWeaponHandlingBase", "get_ParryState()" },
    parry_success = { "app.cHunterWeaponHandlingBase", "onParrySuccess(app.HunterDef.PARRY_STATE)" },
    parry_hit = { "app.cHunterWeaponHandlingBase", "onParryHit(app.HunterDef.PARRY_STATE, via.GameObject, via.vec3)" },
    enemy_attack_pre = { "app.EnemyCharacter", "evHit_AttackPreProcess(app.HitInfo)" },
    hit_owner = { "app.HitInfo", "get_DamageOwner()" },
    hyper_armor_timer = { "app.HunterCharacter", "startHyperArmorTimer(System.Single)" },
    status = { "app.HunterCharacter", "onHunterStatusFlag(app.HunterDef.STATUS_FLAG)" },
}

local action = sdk.find_type_definition("app.Wp10Action")
local filter = API.filter and action:get_method(API.filter)
local sync = API.sync and action:get_method(API.sync)
local success = core.enum("app.HunterDef.PARRY_STATE", "SUCCESS")
local parry_hit_state = core.enum("app.HunterDef.PARRY_STATE", "HIT")
local parry_recoil_state = core.enum("app.HunterDef.PARRY_STATE", "RECOIL")
local armor = core.enum("app.HunterDef.STATUS_FLAG", "HYPER_ARMOR")
local PARRY_COLLISION_LAYER = 18
local PARRY_ARMOR_FRAMES = 20
local PARRY_ARMOR_SECONDS = PARRY_ARMOR_FRAMES / 60.0
local parry_states = {}
if parry_hit_state then parry_states[parry_hit_state] = true end
if success then parry_states[success] = true end
if parry_recoil_state then parry_states[parry_recoil_state] = true end
local last_parry_armor_frame = -1
local launch = { neutral = 40, front = 43, back = 46, left = 49, right = 52 }
local jumps = {}

local function grant_parry_armor(p)
    if not p or not p.hunter then
        return
    end

    if last_parry_armor_frame == kit.frame then
        return
    end
    last_parry_armor_frame = kit.frame

    if API.hyper_armor_timer then
        p.hunter:call(API.hyper_armor_timer, PARRY_ARMOR_SECONDS)
    end

    if API.status and armor then
        p.hunter:call(API.status, armor)
    end

    kit.armor(p)
end

local function forward(p)
    local object = p.hunter:call(core.API.character_object)
    return object:call(core.API.object_transform):call(API.forward)
end

local function jump_param(settings)
    local key = settings or "slide"
    local param = jumps[key]
    if not param then
        param = sdk.create_instance("app.cGravityJumpParam"):add_ref()
        param:call(API.init)

        if settings then
            param:set_field("_JumpVelocity", Vector3f.new(table.unpack(settings.velocity)))
            param:set_field("_Gravity", settings.gravity)
            param:set_field("_GravityRate", settings.rate)
        end

        jumps[key] = param
    end

    return param
end

local function jump(p, settings, direction)
    p.hunter:call(API.jump, jump_param(settings), direction or forward(p), -1.0)
end

-- cBatonSpinSlashSuperSecond.doEnter (0x605ce60), relative to the hunter's facing at entry.
local function heading(p, dir)
    if not dir then
        return "neutral"
    end

    local angle = kit.angle_to(p, dir)
    if math.abs(angle) <= 45 then
        return "front"
    elseif math.abs(angle) > 135 then
        return "back"
    end

    return angle > 0 and "left" or "right"
end

local function start(wp, p, state)
    if state.started then
        return
    end

    local input = state.action:call(API.input)
    local dir = input:call(API.active) and input:call(API.dir) or nil
    state.air_phase = 0

    if state.name == "inverted" then
        state.dir, state.heading = dir, heading(p, dir)
        state.motion = launch[state.heading]
        sync:call(nil, p.hunter)
    else
        if dir then
            state.action:call(API.turn, dir, 0.4, 0, 8)
        end

        charge.rise(wp, p, state)
        state.charge_hand = p.handling
        filter:call(nil, p.hunter)
        state.heading = "neutral"
    end

    motions.set(p, wp.motion(state.motion))
    state.started = true
end

-- cBatonJHoldAttack (0x74d3b10) and cBatonSpinSlashSuperSecond (0x605d1f0).
local function phase(wp, p, state)
    local rise = state.name == "rise"
    if rise then
        kit.armor(p)
        filter:call(nil, p.hunter)
        local stamina = p.hunter:call(API.stamina)
        stamina:call(API.set_recovery, stamina:call(API.recovery) * data.param.SelfJumpStaminaRecoverSpeedRate)
        p.handling:call(API.keep, 0)
    elseif state.air_phase == 1 or state.air_phase == 2 then
        p.hunter:call(API.fly)
    end

    if state.air_phase == 0 then
        if motions.over(p) then
            p.hunter:call(API.fly)

            if not rise then
                jump(p, state.move.jump[state.heading], state.dir)
            end

            state.air_phase = 1
            motions.set(p, wp.motion(state.motion + 1))

            if rise then
                jump(p, state.move.jump.neutral)
            end
        end
    elseif state.air_phase == 1 then
        if motions.over(p) then
            state.air_phase = 2
            local side = state.heading == "left" or state.heading == "right"
            motions.set(p, side and wp.motion(state.motion + 2) or (data.main_bank << 12 | 190))
        end
    elseif state.air_phase == 2 and p.hunter:call(API.landed) then
        state.air_phase = 3
        motions.set(p, data.main_bank << 12 | 183)
    end

    if not rise then
        p.handling:call(API.keep, 2)
    elseif state.air_phase > 0 then
        p.hunter:call(API.fly)
    end
end

function air.enter(wp, p, state)
    last_parry_armor_frame = -1
    if state.name == "spiral" and state.from.sliding then
        jump(p)
    end
end

function air.update(wp, p, state)
    if state.name == "rise_land" then
        p.handling:call(API.keep, 0)
    elseif state.name == "rise" or state.class == "cBatonJDiveAttack" then
        if p.handling:call(API.parry) == success then
            state.parry_success = true
        end
    end

    if state.parried then
        p.hunter:call(API.status, armor)
    end
end

function air.reset(state)
    last_parry_armor_frame = -1
    if state and state.charge_hand then
        state.charge_hand:set_field("ChargeAttackLv", -1)
        state.charge_hand:set_field("IsDirectChargeAttack", false)
        state.charge_hand = nil
    end
end

function air.exit(wp, p, old, next_action)
    if old.name == "rise" then
        air.reset(old)
    end

    if next_action.name == "rise_land" or next_action.category == 2 and (next_action.index == 51 or next_action.index == 52) then
        next_action.parried = old.parry_success or p.handling:call(API.parry) == success
    end
end

function air.install(wp)
    local td = sdk.find_type_definition("app.Wp10Action.cSelfJump")

    local function bind(method, enter)
        if not method then
            return
        end

        local override

        sdk.hook(td:get_method(method), function(args)
            override = false
            local state = enter and wp.pending or wp.state
            local p = wp.player()
            if p and state and (state.name == "rise" or state.name == "inverted")
                and core.same(state.action, sdk.to_managed_object(args[2])) then
                override = true
                core.guard("glaive jump", start, wp, p, state)

                if not enter and state.started then
                    core.guard("glaive jump phase", phase, wp, p, state)
                end

                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end, function(retval)

            return override and sdk.to_ptr(0) or retval
        end)
    end

    bind(API.enter, true)
    bind(API.update, false)

    local id = sdk.find_type_definition("ace.ACTION_ID")
    if API.previous and API.jump and id then
        sdk.hook(sdk.find_type_definition("app.HunterCharacter"):get_method(API.jump), function(args)
            local p = wp.player()
            if not p or not core.same(p.hunter, sdk.to_managed_object(args[2])) then
                return
            end

            local category, index = core.live_action(p.hunter)
            if category == 2 and index == 45 then
                local prev = p.hunter:call(core.API.base_controller):call(API.previous)
                if prev and sdk.get_native_field(prev, id, "_Category") == 2 and sdk.get_native_field(prev, id, "_Index") == 53 then
                    args[3] = sdk.to_ptr(jump_param(data.param.StepJump):get_address())
                end
            end
        end)
    end

    -- Grant 20 frames (0.333s) of Hyper Armor immediately on any IG native parry clash
    -- (Layer 18 pre-process hook as in IGParryHyperArmor, plus WeaponHandling parry callbacks).
    local enemy_td = sdk.find_type_definition("app.EnemyCharacter")
    if enemy_td and API.enemy_attack_pre then
        sdk.hook(enemy_td:get_method(API.enemy_attack_pre), function(args)
            local p = wp.player()
            if not p or not wp.ready then
                return
            end

            core.guard("glaive parry pre", function()
                local hit_info = sdk.to_managed_object(args[3])
                if not hit_info then
                    return
                end

                local layer = hit_info:get_field("<CollisionLayer>k__BackingField")
                if layer ~= PARRY_COLLISION_LAYER then
                    return
                end

                local owner = API.hit_owner and hit_info:call(API.hit_owner)
                    or hit_info:get_field("<DamageOwner>k__BackingField")
                local hunter_obj = p.hunter:call(core.API.character_object)
                if owner and hunter_obj and core.same(owner, hunter_obj) then
                    grant_parry_armor(p)
                end
            end)
        end)
    end

    local handling_td = sdk.find_type_definition("app.cHunterWeaponHandlingBase")
    local function on_parry(args)
        local p = wp.player()
        if not p or not wp.ready or not core.same(p.handling, sdk.to_managed_object(args[2])) then
            return
        end

        local state_val = sdk.to_int64(args[3]) & 0xFFFFFFFF
        if parry_states[state_val] then
            core.guard("glaive parry armor", grant_parry_armor, p)
        end
    end

    if handling_td and API.parry_success then
        sdk.hook(handling_td:get_method(API.parry_success), on_parry)
    end

    if handling_td and API.parry_hit then
        sdk.hook(handling_td:get_method(API.parry_hit), on_parry)
    end
end

return air
