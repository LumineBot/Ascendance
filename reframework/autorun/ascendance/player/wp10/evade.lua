local core = require("ascendance.core")
local boost = require("ascendance.player.common.boost")
local shell = require("ascendance.player.wpcommon.shell")
local param = require("ascendance.data.wp10").param
local evade = {}

local API = core.api {
    motion = { "app.HunterCharacter", "get_HunterMot()" },
    seq = { "app.HunterCharacter.cMotionSupporter", "get_BaseBasicMotionSeq()" },
    trigger = { "app.motion_track.HunterBasic", "get_ActionTrg3()" },
    flag = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    clear = { "app.cHunterWeaponHandlingBase", "resetMikiriCashInfo()" },
    setup = { "app.mcShellPlMikiri", "onSetup()" },
    object = { "ace.mcShellBase", "get_Shell()" },
    settings = { "app.mcShellPlMikiri", "get_ParamMikiri()" },
    active = { "app.HunterPrepare", "get_ActiveSkillController()" },
    mantle = { "app.mcActiveSkillController", "isWearActiveMantle(app.HunterDef.ACTIVE_SKILL)" },
    level = { "app.cHunterSkill", "getSkillDodgeNoHitLv()" },
    hits = { "System.Collections.Generic.List`1<app.cHunterWeaponHandlingBase.cMikiriInfo>", "get_Count()" },
    armor = { "app.HunterCharacter", "startHyperArmorTimer(System.Single)" },
    rotation = { "via.Transform", "get_Rotation()" },
    stand = { "app.CharacterBase", "get_StandState()" },
}

local mantle = core.enum("app.HunterDef.ACTIVE_SKILL", "A_SKILL_004")
local no_hit = core.enum("app.HunterDef.CONTINUE_FLAG", "NO_HIT")
local riding = core.enum("app.HunterDef.CONTINUE_FLAG", "BATTLE_RIDE_CONST")
local flying = core.enum("app.CharacterDef.STAND_STATE", "FLY")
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

function evade.enter(wp, p, state, starting)
    if not state.name and state.class == "cAirDodge" then
        p.handling:call(API.clear)
        state.evading = true
    elseif starting and not state.name and state.class == "cBatonBSlash" then
        -- cBatonBSlash.doEnter (0xa5a4a44).
        shell.dodge(p, p.hunter:call(core.API.skill), param.BatonSlashDodgeFrames)
    end
end

local function begin(p, state)
    local seq = p.hunter:call(API.motion):call(API.seq)
    if not seq:call(API.trigger) then
        return
    end

    local transform = p.hunter:call(core.API.character_object):call(core.API.object_transform)
    state.dodge = shell.create(p, 10, transform:call(core.API.transform_position), transform:call(API.rotation))
    p.hunter:call(API.flag, no_hit)
end

-- doOnHit_Damage (base 0x8427220) records the collision in _MikiriInfo after the weapon callback.
local function success(wp, p, state)
    local contacts = p.handling:get_field("_MikiriInfo")
    if state.success or not contacts or contacts:call(API.hits) == 0 then
        return
    end

    state.success, wp.step_bonus = true, true
    p.hunter:call(API.armor, param.JustSuccessHATime)
    dodge_vibration()
end

function evade.update(wp, p, state)
    if state.evading then
        if not state.dodge then
            begin(p, state)
        else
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
end

return evade
