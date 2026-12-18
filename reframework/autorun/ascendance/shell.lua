local core = require("ascendance.core")
local shell = {}

local API = core.api {
    weapon = { "app.HunterCharacter", "get_Weapon()" },
    made = { "app.cShellShootingInfo", ".ctor()" },
    pos = { "ace.cShellShootingInfoBase", "set_StartPos(System.Nullable`1<via.vec3>)" },
    rot = { "ace.cShellShootingInfoBase", "set_StartRot(System.Nullable`1<via.Quaternion>)" },
    create = { "app.Weapon", "createShell(System.Int32, app.cShellShootingInfo, System.Action`1<ace.ShellBase>)" },
    hunter_create = { "app.HunterCharacter", "createShell(System.Int32, app.cShellShootingInfo, System.Action`1<ace.ShellBase>)" },
    dodge = { "app.HunterCharacter", "startNoHitTimer(System.Single)" },
    level = { "app.cHunterSkill", "getSkillDodgeNoHitLv()" },
    skill = { "app.cHunterSkill", "checkSkillActive(app.HunterDef.Skill)" },
    blocked = { "app.HunterCharacter", "checkWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    flag = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    limit = { "app.mcShellPlMikiri", "setLifeTimerLimit(System.Single)" },
    destroy = { "ace.ShellBase", "requestDestroy(ace.ShellDef.ShellDestroyRequestType)" },
}

local lifetime = core.enum("ace.ShellDef.ShellDestroyRequestType", "LIFESPAN")
local blocked = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP02_JUST_DODGE_SUCCESS")
local no_hit = core.enum("app.HunterDef.CONTINUE_FLAG", "NO_HIT")

local evade_skills = {
    core.enum("app.HunterDef.Skill", "HunterSkill_115"),
    core.enum("app.HunterDef.Skill", "HunterSkill_217"),
    core.enum("app.HunterDef.Skill", "HunterSkill_218"),
}

function shell.info(pos, rot, effect_mask)
    local info = sdk.create_instance("app.cShellShootingInfo"):add_ref()
    info:call(API.made)
    info:call(API.pos, core.nullable_vec3(pos))

    if rot then
        local facing = ValueType.new(sdk.find_type_definition("System.Nullable`1<via.Quaternion>"))
        facing:write_byte(0, 1)

        for i, value in ipairs({ rot.x, rot.y, rot.z, rot.w }) do
            facing:write_dword(0x10 + (i - 1) * 4, string.unpack("<I4", string.pack("<f", value)))
        end

        info:call(API.rot, facing)
    end

    if effect_mask then
        local mask = info:get_field("CommonEffectMaskBit")
        mask:set_field("_Value", mask:get_field("_Value") | effect_mask)
        info:set_field("CommonEffectMaskBit", mask)
    end

    return info
end

function shell.create(p, index, pos, rot)
    local weapon = p.hunter:call(API.weapon)
    if weapon then
        return weapon:call(API.create, index, shell.info(pos, rot), nil)
    end
end

function shell.component(object, name)
    local manager = object:get_field("_MiniCompUpdator")
    local list = manager and manager:get_field("_MiniComponentsList")
    local items = list and list:get_field("_Array")
    if items then
        for i = 0, list:get_field("_Count") - 1 do
            local part = items:get_element(i)
            if part and part:get_type_definition():is_a(name) then
                return part
            end
        end
    end
end

-- HunterCharacter.beginDodgeNoHit (0xa63353), PlayerCommonShellList[88].
function shell.dodge(p, skill, frames)
    local seconds = frames[skill:call(API.level) + 1] / 60
    p.hunter:call(API.dodge, seconds)

    for _, id in ipairs(evade_skills) do
        if skill:call(API.skill, id) then
            if p.hunter:call(API.blocked, blocked) then
                return
            end

            local transform = p.hunter:call(core.API.character_object):call(core.API.object_transform)
            local info = shell.info(transform:call(core.API.transform_position))
            local object = p.hunter:call(API.hunter_create, 88, info, nil)
            local marker = object and shell.component(object, "app.mcShellPlMikiri")
            if marker then
                marker:call(API.limit, seconds)
            end

            p.hunter:call(API.flag, no_hit)
            return
        end
    end
end

function shell.destroy(object, reason)
    reason = reason or lifetime
    if object and reason and object:get_field("_DestroyRequestType") then
        object:call(API.destroy, reason)
    end
end

function shell.timing(object)
    local timer = object:get_field("_LifeTimer")
    return timer:get_field("_Timer"), timer:get_field("_Limit")
end

function shell.set_time(object, time, limit)
    local timer = object:get_field("_LifeTimer")

    if time then
        timer:set_field("_Timer", time)
    end

    if limit then
        timer:set_field("_Limit", limit)
    end

    timer:set_field("_IsTimeOut", timer:get_field("_Timer") >= timer:get_field("_Limit"))
    object:set_field("_LifeTimer", timer)
end

return shell
