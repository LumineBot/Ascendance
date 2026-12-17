local core = require("ascendance.core")
local boost = require("ascendance.boost")
local fx = require("ascendance.fx")
local shell = require("ascendance.shell")
local sound = require("ascendance.sound")
local param = require("ascendance.data.wp10").param
local evade = {}

local JUST_DODGE_EFX = "Art/VFX/EffectEditor/Weapon/it11/11_it11_050.efx"
local JUST_DODGE_GROUP = "Group_0"
local JUST_DODGE_SOUND = 2882888191

local API = core.api {
    motion = { "app.HunterCharacter", "get_HunterMot()" },
    seq = { "app.HunterCharacter.cMotionSupporter", "get_BaseBasicMotionSeq()" },
    trigger = { "app.motion_track.HunterBasic", "get_ActionTrg3()" },
    flag = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    status = { "app.HunterCharacter", "onHunterStatusFlag(app.HunterDef.STATUS_FLAG)" },
    clear = { "app.cHunterWeaponHandlingBase", "resetMikiriCashInfo()" },
    setup = { "app.mcShellPlMikiri", "onSetup()" },
    object = { "ace.mcShellBase", "get_Shell()" },
    comp_object = { "via.Component", "get_GameObject()" },
    settings = { "app.mcShellPlMikiri", "get_ParamMikiri()" },
    active = { "app.HunterPrepare", "get_ActiveSkillController()" },
    mantle = { "app.mcActiveSkillController", "isWearActiveMantle(app.HunterDef.ACTIVE_SKILL)" },
    level = { "app.cHunterSkill", "getSkillDodgeNoHitLv()" },
    hits = { "System.Collections.Generic.List`1<app.cHunterWeaponHandlingBase.cMikiriInfo>", "get_Count()" },
    hit_item = { "System.Collections.Generic.List`1<app.cHunterWeaponHandlingBase.cMikiriInfo>", "get_Item(System.Int32)" },
    armor = { "app.HunterCharacter", "startHyperArmorTimer(System.Single)" },
    rotation = { "via.Transform", "get_Rotation()" },
    forward = { "via.Transform", "get_AxisZ()" },
    set_position = { "via.Transform", "set_Position(via.vec3)" },
    set_rotation = { "via.Transform", "set_Rotation(via.Quaternion)" },
    valid = { "via.GameObject", "get_Valid()" },
    stand = { "app.CharacterBase", "get_StandState()" },
    on_hit_damage = { "app.cHunterWeaponHandlingBase", "doOnHit_Damage" },
    do_hit_mikiri = { "app.HunterCharacter", "doHitMikiri" },
    ev_hit_damage = { "app.HunterCharacter", "evHit_Damage" },
    attack_owner = { "app.HitInfo", "get_AttackOwner()" },
    actual_attack_owner = { "app.HitInfo", "getActualAttackOwner()" },
    damage_obj = { "app.HitInfo", "get_DamageObj()" },
    hit_id = { "app.HitInfo", "get_HitID()" },
}

local mantle = core.enum("app.HunterDef.ACTIVE_SKILL", "A_SKILL_004")
local no_hit = core.enum("app.HunterDef.CONTINUE_FLAG", "NO_HIT")
local riding = core.enum("app.HunterDef.CONTINUE_FLAG", "BATTLE_RIDE_CONST")
local flying = core.enum("app.CharacterDef.STAND_STATE", "FLY")
local hyper_armor = core.enum("app.HunterDef.STATUS_FLAG", "HYPER_ARMOR")
local hit_pass = core.enum("app.Hit.RESULT", "PASS") or 2
local guid

local function dodge_vibration()
    if not guid then
        guid = ValueType.new(sdk.find_type_definition("System.Guid"))

        for i, word in ipairs(param.JustDodgeVibration) do
            guid:write_dword((i - 1) * 4, word)
        end
    end

    core.vibrate(guid)
end

-- mcShellPlMikiri.onSetup (0x10a503c), WP10_JUST_DODGE.
local function setup(p, part)
    local settings = part:call(API.settings)
    if not core.same(p.hunter, part:get_field("_Hunter")) or not settings
        or not settings:get_type_definition():is_a("app.cShellminiParamPlMikiri") or settings:get_field("_MikiriType") ~= 10 then
        return
    end

    local object = part:call(API.object)
    local prepare = p.hunter:get_field("_HunterComp"):get_field("Prepare")
    local active = prepare and prepare:call(API.active)
    local worn = active and active:call(API.mantle, mantle)
    local skill = p.hunter:call(core.API.skill)
    local level = skill and skill:call(API.level) or 0
    local rate = param.SkillDodgeJudgeTimeRate[level] or 1

    if worn then
        rate = rate * param.ASkill004JudgeTimeRate
        part:set_field("_IsASkill004Enable", true)
    end

    if boost.active then
        rate = rate * param.BoostJudgeTimeRate
    end

    local _, limit = shell.timing(object)
    shell.set_time(object, nil, limit * rate)
end

local function dodge_alive(dodge)
    if not dodge then
        return false
    end

    local timer = dodge:get_field("_LifeTimer")
    if not timer or timer:get_field("_IsTimeOut") then
        return false
    end

    local t, limit = timer:get_field("_Timer"), timer:get_field("_Limit")
    return t ~= nil and limit ~= nil and t < limit
end

local function as_hit_info(obj)
    local td = obj and obj:get_type_definition()
    return td and td:is_a("app.HitInfo") and obj or nil
end

local function hit_key(owner, id)
    if not owner or id == nil then
        return nil
    end

    local addr = owner:get_address()
    return addr and (tostring(addr) .. ":" .. tostring(id)) or nil
end

local function info_owner_and_id(info)
    if not info then
        return nil, nil
    end

    local owner = (API.actual_attack_owner and info:call(API.actual_attack_owner))
        or (API.attack_owner and info:call(API.attack_owner))
    local id = API.hit_id and info:call(API.hit_id)
    return owner, id
end

local function prune_negated(wp, now)
    local hits = wp.negated_hits
    if not hits then
        return
    end

    for k, expires in pairs(hits) do
        if expires <= now then
            hits[k] = nil
        end
    end
end

local function mark_negated(wp, owner, id)
    local key = hit_key(owner, id)
    if not key then
        return
    end

    local now = os.clock()
    wp.negated_hits = wp.negated_hits or {}
    prune_negated(wp, now)
    wp.negated_hits[key] = now + param.JustSuccessHATime
end

local function is_negated(wp, owner, id)
    local hits = wp.negated_hits
    local key = hits and hit_key(owner, id)
    if not key then
        return false
    end

    local expires = hits[key]
    if not expires then
        return false
    end

    if expires <= os.clock() then
        hits[key] = nil
        return false
    end

    return true
end

local function record_mikiri_hits(wp, p)
    local contacts = p.handling:get_field("_MikiriInfo")
    local count = contacts and API.hits and contacts:call(API.hits) or 0
    if count <= 0 then
        return 0
    end

    if API.hit_item then
        for i = 0, count - 1 do
            local item = contacts:call(API.hit_item, i)
            if item then
                mark_negated(wp, item:get_field("MikiriAtkOwner"), item:get_field("MikiriHitID"))
            end
        end
    end

    return count
end

local MIKIRI_OFFSET_Z = 0.5

local function sync_dodge(p, state)
    local dodge = state.dodge
    if not dodge or not API.comp_object or not API.set_position or not API.set_rotation then
        return
    end

    local ok, dodge_obj = pcall(function() return dodge:call(API.comp_object) end)
    if not ok or not dodge_obj then
        return
    end

    if API.valid then
        local ok_v, valid = pcall(function() return dodge_obj:call(API.valid) end)
        if not ok_v or not valid then
            return
        end
    end

    local hunter_obj = p.hunter:call(core.API.character_object)
    local h_tf = hunter_obj and hunter_obj:call(core.API.object_transform)
    local d_tf = dodge_obj:call(core.API.object_transform)
    if not h_tf or not d_tf then
        return
    end

    local pos = h_tf:call(core.API.transform_position)
    local rot = h_tf:call(API.rotation)
    if pos then
        local fwd = API.forward and h_tf:call(API.forward)
        d_tf:call(API.set_position, fwd and (pos + fwd * MIKIRI_OFFSET_Z) or pos)
    end
    if rot then
        d_tf:call(API.set_rotation, rot)
    end
end

local function spawn_dodge(p, state)
    if state.dodge then
        return
    end

    local obj = p.hunter:call(core.API.character_object)
    local transform = obj and obj:call(core.API.object_transform)
    if not transform then
        return
    end

    local pos = transform:call(core.API.transform_position)
    local rot = transform:call(API.rotation)
    local fwd = API.forward and transform:call(API.forward)
    local at = (pos and fwd) and (pos + fwd * MIKIRI_OFFSET_Z) or pos

    state.dodge = shell.create(p, 10, at, rot)
    if state.dodge then
        p.hunter:call(API.flag, no_hit)
    end
end

function evade.enter(wp, p, state)
    if not state.name and state.class == "cAirDodge" then
        p.handling:call(API.clear)
        state.evading = true
        spawn_dodge(p, state)
    end
end

local function trigger_success(wp, p, state)
    if state.success then
        return
    end

    state.success, wp.step_bonus = true, true
    p.hunter:call(API.armor, param.JustSuccessHATime)
    if API.status and hyper_armor then
        p.hunter:call(API.status, hyper_armor)
    end
    dodge_vibration()

    local obj = p.hunter:call(core.API.character_object)
    local parent = obj and obj:call(core.API.object_transform)
    if parent then
        fx.play { path = JUST_DODGE_EFX, group = JUST_DODGE_GROUP, parent = parent, joint = "Spine_1", kind = "body" }
        local pos = parent:call(core.API.transform_position)
        if pos then
            sound.trigger_at(p.hunter, JUST_DODGE_SOUND, pos)
        else
            sound.trigger(p.hunter, JUST_DODGE_SOUND)
        end
    else
        sound.trigger(p.hunter, JUST_DODGE_SOUND)
    end
end

-- doOnHit_Damage (base 0x8427220) records the collision in _MikiriInfo after the weapon callback.
local function success(wp, p, state)
    if state.success or record_mikiri_hits(wp, p) == 0 then
        return
    end

    trigger_success(wp, p, state)
end

function evade.update(wp, p, state)
    if state.evading then
        if not state.dodge then
            spawn_dodge(p, state)
        else
            sync_dodge(p, state)
            success(wp, p, state)
        end
    end

    if wp.step_bonus and (p.hunter:call(API.stand) ~= flying or p.hunter:call(core.API.continue_flag, riding)) then
        local landing = state.category == 2 and (state.index == 49 or state.index == 51 or state.index == 52)
        if not state.success and not landing then
            wp.step_bonus = nil
        end
    end
end

function evade.exit(wp, p, state)
    if state.evading then
        if state.dodge then
            success(wp, p, state)
            shell.destroy(state.dodge)
            state.dodge = nil
        end

        p.handling:call(API.clear)
    end
end

function evade.leave(wp)
    shell.destroy(wp.state and wp.state.dodge)
    wp.step_bonus = nil
    wp.negated_hits = nil
end

local function on_mikiri_result(wp, ctx, retval)
    local p, state = ctx.p, ctx.state
    local count = record_mikiri_hits(wp, p)
    local info = as_hit_info(ctx.info)
    local shell_hit = false

    if info and API.damage_obj and API.comp_object and state.dodge then
        local dmg_obj = info:call(API.damage_obj)
        local dodge_obj = state.dodge:call(API.comp_object)
        shell_hit = dmg_obj ~= nil and dodge_obj ~= nil and core.same(dmg_obj, dodge_obj)
    end

    if count > 0 or shell_hit then
        if info then
            local owner, id = info_owner_and_id(info)
            mark_negated(wp, owner, id)
        end

        trigger_success(wp, p, state)

        if (sdk.to_int64(retval) & 0xffffffff) == 0 then
            return sdk.to_ptr(hit_pass)
        end
    end

    return retval
end

local function should_negate_damage(wp, p, raw_info)
    local info = as_hit_info(raw_info)
    if not info then
        return false
    end

    local state = wp.state
    if state and state.evading and state.dodge then
        if record_mikiri_hits(wp, p) > 0 then
            trigger_success(wp, p, state)
        end
    end

    local owner, id = info_owner_and_id(info)
    if is_negated(wp, owner, id) then
        return true
    end

    local hunter_obj = p.hunter:call(core.API.character_object)
    if state and state.evading and not state.success and dodge_alive(state.dodge)
        and owner and not core.same(owner, hunter_obj) then
        mark_negated(wp, owner, id)
        trigger_success(wp, p, state)
        return true
    end

    return false
end

function evade.install(wp)
    if API.setup and sdk.find_type_definition("app.HunterCharacter.COMPONENT_HOLDER"):get_field("Prepare") then
        local part

        sdk.hook(sdk.find_type_definition("app.mcShellPlMikiri"):get_method(API.setup), function(args)
            part = wp.player() and sdk.to_managed_object(args[2])
        end, function(retval)

            if part then
                core.guard("midair evade", setup, core.player, part)
                part = nil
            end

            return retval
        end)
    end

    if API.on_hit_damage then
        local handling_td = sdk.find_type_definition("app.cHunterWeaponHandlingBase")
        local method = handling_td and handling_td:get_method(API.on_hit_damage)
        if method then
            local hit_ctx

            sdk.hook(method, function(args)
                hit_ctx = nil
                local p = wp.player()
                local state = wp.state
                if p and state and state.evading and state.dodge
                    and core.same(p.handling, sdk.to_managed_object(args[2])) then
                    hit_ctx = { p = p, state = state }
                end
            end, function(retval)
                if hit_ctx then
                    local ctx = hit_ctx
                    hit_ctx = nil
                    core.guard("midair evade hit", success, wp, ctx.p, ctx.state)
                end

                return retval
            end)
        end
    end

    local hunter_td = sdk.find_type_definition("app.HunterCharacter")

    if API.do_hit_mikiri and hunter_td then
        local method = hunter_td:get_method(API.do_hit_mikiri)
        if method then
            local mikiri_ctx

            sdk.hook(method, function(args)
                mikiri_ctx = nil
                local p = wp.player()
                local state = wp.state
                if p and state and state.evading and state.dodge
                    and core.same(p.hunter, sdk.to_managed_object(args[2])) then
                    mikiri_ctx = { p = p, state = state, info = args[3] and sdk.to_managed_object(args[3]) }
                end
            end, function(retval)
                if mikiri_ctx then
                    local ctx = mikiri_ctx
                    mikiri_ctx = nil
                    local override = core.guard("midair evade mikiri", on_mikiri_result, wp, ctx, retval)
                    if override ~= nil then
                        return override
                    end
                end

                return retval
            end)
        end
    end

    if API.ev_hit_damage and hunter_td then
        local method = hunter_td:get_method(API.ev_hit_damage)
        if method then
            local skip_damage

            sdk.hook(method, function(args)
                skip_damage = false
                local p = wp.player()
                if p and core.same(p.hunter, sdk.to_managed_object(args[2])) then
                    local info = args[3] and sdk.to_managed_object(args[3])
                    if core.guard("midair evade negate", should_negate_damage, wp, p, info) then
                        skip_damage = true
                        return sdk.PreHookResult.SKIP_ORIGINAL
                    end
                end
            end, function(retval)
                if skip_damage then
                    skip_damage = false
                    return sdk.to_ptr(hit_pass)
                end

                return retval
            end)
        end
    end
end

return evade
