local core = require("ascendance.core")
local boost = require("ascendance.player.common.boost")
local shell = require("ascendance.player.wpcommon.shell")
local data = require("ascendance.data.wp13")
local dodge = {}

local API = core.api {
    enabled = { "app.mcShellPlMikiri", "isASkill004Enable()" },
    active = { "app.HunterPrepare", "get_ActiveSkillController()" },
    mantle = { "app.mcActiveSkillController", "isWearActiveMantle(app.HunterDef.ACTIVE_SKILL)" },
    power = { "app.mcActiveSkillController", "startAskill004PowerBuff()" },
    clear = { "app.cHunterWeaponHandlingBase", "resetMikiriCashInfo()" },
    motion = { "app.HunterCharacter", "get_HunterMot()" },
    basic = { "app.HunterCharacter.cMotionSupporter", "get_BaseBasicMotionSeq()" },
    dodge = { "app.motion_track.HunterBasic", "get_ActionTrg2()" },
    weapon_dodge = { "app.motion_track.HunterBasic", "get_ActionTrg3()" },
    hits = { "System.Collections.Generic.List`1<app.cHunterWeaponHandlingBase.cMikiriInfo>", "get_Count()" },
    armor = { "app.HunterCharacter", "startHyperArmorTimer(System.Single)" },
    level = { "app.cHunterSkill", "getSkillDodgeNoHitLv()" },
    distance = { "app.cHunterSkill", "getDodgeDistRate(app.HunterDef.DODGE_TYPE)" },
    root = { "app.HunterCharacter", "get_ActionRootTransRate()" },
    scale = { "app.HunterCharacter", "set_ActionRootTransRate(via.vec3)" },
    rot = { "via.Transform", "get_Rotation()" },
    ammo = { "app.cHunterWp13Handling", "getAmmo(System.Int32)" },
    save = { "app.cHunterWp13Handling", "setVariableAmmo(app.cWeaponGunAmmo)" },
    kind = { "app.cHunterWp13Handling", "setVariableShellType(System.Int32)" },
}

local param = data.param
local active = core.enum("app.HunterDef.ACTIVE_SKILL", "A_SKILL_004")
local normal = core.enum("app.HunterDef.DODGE_TYPE", "NORMAL")
local extender = core.enum("app.HunterDef.Skill", "HunterSkill_076")

local step = core.enum("app.WeaponDef.CONTINUE_FLAG", "WPGUN_CAN_STEP_DODGE")
local chaser = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP13_CAN_ADD_SHOOT")
local turns = { [0] = "Front", "Back", "Left", "Right" }
local ordinary, perfect, sliding = {}, {}, {}

for dir, suffix in pairs(turns) do
    perfect["cJustDodge" .. suffix] = dir
    sliding["cBoostDashSliding" .. suffix] = dir

    for _, prefix in ipairs({ "cStepDodge", "cSlideDodge", "cShootStepDodge", "cReloadStepDodge" }) do
        ordinary[prefix .. suffix] = dir
    end
end

ordinary.cStepDodgeFront_2 = 0

local function mantle(p)
    local prepare = p.hunter:get_field("_HunterComp"):get_field("Prepare")
    local ctrl = prepare and prepare:call(API.active)
    return ctrl and ctrl:call(API.mantle, active) and ctrl
end

local function scale(p, s, rate)
    if rate ~= 1 then
        local root = p.hunter:call(API.root)
        s.distance = root
        p.hunter:call(API.scale, Vector3f.new(root.x * rate, root.y * rate, root.z * rate))
    end
end

function dodge.prepare(wp, s)
    if sliding[s.name] then
        wp.replace(s, s.action, "_DodgeMotion", wp.motion(s.motion))
        s.slide = s.motion
        s.motion = nil
    end
end

function dodge.enter(wp, p, s, old)
    local dir = sliding[s.name] or not s.name and ordinary[s.class]
    if dir then
        p.handling:call(API.clear)
        s.dodge = turns[dir]
        s.motion = s.slide or s.motion
        local step_dodge = s.class:match("^cStepDodge")
        s.marker = step_dodge and 71 or 72
        local shooting = s.class:match("^cShootStep") or s.class:match("^cReloadStep")
        s.check = shooting and API.weapon_dodge or API.dodge
    elseif perfect[s.name] then
        s.just = true
        s.mantle = old and old.mantle
        local kind = p.handling:call(wp.api.selected)
        local ammo = p.handling:call(API.ammo, kind)
        if ammo then
            p.handling:call(API.save, ammo)
            p.handling:call(API.kind, kind)
        end
    end
end

-- mcShellPlMikiri.onSetup, WP13_JUST_DODGE (0x10a5033).
local function start(p, s)
    local transform = p.hunter:call(core.API.character_object):call(core.API.object_transform)
    local object = shell.create(p, s.marker, transform:call(core.API.transform_position), transform:call(API.rot))
    if not object then
        return
    end

    s.shell = object
    local level = p.hunter:call(core.API.skill):call(API.level)
    local rate = param.SkillDodgeJudgeTimeRate[level] or 1.0
    s.mantle = mantle(p)
    if s.mantle then
        rate = rate * param.ASkill004JudgeTimeRate
        local part = shell.component(object, "app.mcShellPlMikiri")
        if part and not part:call(API.enabled) then
            part:set_field("_IsASkill004Enable", true)
        end
    end

    if boost.active then
        rate = rate * param.BoostJudgeTimeRate
    end

    local _, limit = shell.timing(object)
    shell.set_time(object, nil, limit * rate)
end

-- doOnHit_Damage (base 0x84272ec) records a valid evade in _MikiriInfo.
local function success(wp, p, s)
    local hits = p.handling:get_field("_MikiriInfo")
    if not s.shell or s.success or not hits or hits:call(API.hits) == 0 then
        return
    end

    s.success = true
    p.hunter:call(API.armor, param.JustSuccessHATime)

    if s.mantle then
        s.mantle:call(API.power)
    end

    wp.effect(p, "ADD_DODGE_JUST")
    wp.vibrate(param.JustDodgeVibration)
    local rapid = p.handling:call(wp.api.rapid)
    wp.energy(p, rapid and param.JustSuccessRapidShotBoostAddEnergy or param.JustSuccessAddEnergy)
end

function dodge.step(wp, p, s)
    if s.dodge then
        -- BadConditionEx00 changes the dodge triggers on 68 and EX6–9 (0x611c9e3, 0xc5934f0).
        if not s.success and p.hunter:call(API.motion):call(API.basic):call(s.check) then
            start(p, s)
        end

        success(wp, p, s)
    elseif s.just then
        if s.fresh then
            local skill = p.hunter:call(core.API.skill)
            local frames = s.mantle and param.MantleDodgeFrames or param.JustDodgeFrames
            shell.dodge(p, skill, frames)
            scale(p, s, skill:call(API.distance, normal))
        end

        boost.hold(0)

        if not wp.dash then
            p.hunter:call(wp.api.flag, step)
            p.hunter:call(wp.api.flag, chaser)
        end
    elseif s.name == "cBoostVariableDodge" then
        if s.fresh and s.motion ~= 54 then
            local level = p.hunter:call(core.API.skill):call(wp.api.level, extender, false, false)
            scale(p, s, param.VariableDodgeDist[level] or 1.0)
        end

        boost.hold(0)
        p.hunter:call(wp.api.flag, chaser)
    end
end

function dodge.commands(wp, p, s)
    if s.dodge then
        success(wp, p, s)

        if s.success then
            return wp.start(p, "cJustDodge" .. s.dodge, wp.below)
        end
    end
end

function dodge.exit(wp, p, s)
    if s.dodge then
        shell.destroy(s.shell)
        p.handling:call(API.clear)
    end

    if s.distance then
        p.hunter:call(API.scale, s.distance)
    end
end

return dodge
