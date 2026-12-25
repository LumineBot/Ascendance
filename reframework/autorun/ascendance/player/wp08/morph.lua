local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local weapon = require("ascendance.player.wpcommon.weapon")
local data = require("ascendance.data.wp08")
local morph = {}

local API = core.api {
    status = { "app.HunterCharacter", "get_HunterStatus()" },
    skill = { "app.cHunterStatus", "get_HunterSkill()" },
    info = { "app.cHunterSkill", "getSkillInfo(app.HunterDef.Skill)" },
    level = { "app.cHunterSkill", "getSkillLevel(app.HunterDef.Skill, System.Boolean, System.Boolean)" },
    rows = { "app.EquipDef.EquipSkillData", "get_SkillLevelData()" },
    count = { "System.Collections.Generic.List`1<app.user_data.SkillData.cData>", "get_Count()" },
    row = { "System.Collections.Generic.List`1<app.user_data.SkillData.cData>", "get_Item(System.Int32)" },
    values = { "app.user_data.SkillData.cData", "get_value()" },
}

local sword = "cSwordBoostSwitchFollowAttack"
local axe = "cAxeBoostSwitchFollowAttack"
local transform = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP_TRANSFORM_ATTACK")
local rapid = core.enum("app.HunterDef.Skill", "HunterSkill_047")
local draw = { cWpSpOn = true, cWpMoveSpOn = true, cWpStepSpOn = true }

local conditional = {
    cWpFlySpOn = "app.Wp08Action.cWpFlySpOn",
    cAxeJumpSlash = "app.Wp08Action.cAxeJumpSlash",
    cAxeJumpSlashLand = "app.Wp08Action.cAxeJumpSlashLand",
    cSwordJumpSlash = "app.Wp08Action.cSwordJumpSlash",
    cSwordJumpSlashLand = "app.Wp08Action.cSwordJumpSlashLand",
    cSwordStepUpToSlash = "app.Wp08Action.cSwordStepUpToSlash",
}

local routes = {
    cAxeParryFinishSlashToSword = sword,
    cAxeToSwordVSlash = sword,
    cAxeToSwordVSlashMove = sword,
    cAxeToSwordDoubleSlash = sword,
    cSwordStepUpToSlash = sword,
    cSwordJumpSlashLand = sword,
    cSwordToAxeSSlash = axe,
    cSwordToAxeDoubleSlash = axe,
    cSwordToAxeBackSlash = axe,
    cSwordToAxeForwardSlash = axe,
    cSwordToAxeForwardSlashFromDodge = axe,
    cSwordToAxeForwardVSlash = axe,
    cSwordToAxeStepUpToSlash = axe,
    cAxeJumpSlashLand = axe,
}

local function speed(p)
    local skill = p.hunter:call(API.status):call(API.skill)
    local level = skill:call(API.level, rapid, false, false)
    if level > 0 then
        local info = skill:call(API.info, rapid)
        local rows = info and info:call(API.rows)
        local count = rows and rows:call(API.count) or 0
        if count > 0 then
            local row = rows:call(API.row, math.min(level, count) - 1)
            return row:call(API.values):get_element(0) * 0.01
        end
    end

    return 1.0
end

function morph.speed(wp, p)
    local _, _, flags = wp.tracks(p)
    local s = wp.state

    if kit.in_window(flags, "ActionFlag3", p.frame) then
        s.rapid = s.rapid or speed(p)
        weapon.speed(p, s.rapid)
    else
        weapon.speed(p, 1.0)
    end
end

function morph.enter(wp, p, s, old)
    wp.reinforce = false

    if s.name then
        return
    end

    local class = s.class
    local route = routes[class] or draw[class] and sword
    if route or class == "cAxeDempseyFinish" or conditional[class] then
        s.morph = true
        s.follow = route
        s.keep = core.keep(p, "KEEP_ATTACK_SP")
        s.wait_r1 = draw[class] and core.keep(p, "KEEP_ATTACK_SP_B")

        if conditional[class] then
            s.check = wp.action(p, class)
            s.morph = s.check and s.check:get_type_definition():is_a(conditional[class])
        end

        -- cAxeJumpSlash, cWpFlySpOn and cAxeDempseyFinish pass mark 0x5d.
        if class == "cAxeJumpSlashLand" or class == "cSwordJumpSlashLand" then
            s.latched = s.keep or old and old.latched
        elseif class == "cAxeToSwordVSlash" and old and old.class == "cAxeDempseyFinish" then
            s.latched = old.latched
        end
    end
end

local function active(s)
    return s.morph and (not s.check or s.check:get_field("_IsTransform"))
end

-- acTransformAttackBoostTrigger.preUpdate (0xf0c4f0)
local function prepare(wp, p, s)
    local _, cancel, flags = wp.tracks(p)
    local pre = kit.in_window(cancel, "Pre_BOOST_SWITCH_FOLLOW_ATTACK", p.frame)
    local open = kit.in_window(cancel, "BOOST_SWITCH_FOLLOW_ATTACK", p.frame)
    local r1 = core.keep(p, "KEEP_ATTACK_SP_B")

    if s.keep then
        if kit.in_window(flags, "Basic02_ActionTrgExp1", p.frame) then
            s.latched = true
        end

        s.keep = core.keep(p, "KEEP_ATTACK_SP")
    end

    if not r1 then
        s.wait_r1 = false
    end

    local chord = core.keep(p, "KEEP_ATTACK_00") and core.keep(p, "KEEP_ATTACK_01")

    if s.delay then
        if chord then
            s.chord, s.delay = true, nil
        else
            s.delay = s.delay + (p.seconds or 0)
            if s.delay >= data.param.TransformFollowAttack_InputWaitTime then
                s.latched, s.delay = true, nil
            end
        end
    end

    if pre and not s.delay and not s.latched and (r1 and not s.wait_r1 and not s.chord or wp.switched and not s.boosted) then
        s.delay = 0
    end

    if open then
        s.open = true
    elseif s.open then
        s.after = (s.after or 0) + (p.seconds or 0)
        if s.after > 0.2 then
            s.latched = false
        end
    end

    s.ready = s.latched and s.open and not chord
    wp.reinforce = s.latched and boost.active
    wp.window = wp.window or pre and boost.active
end

function morph.step(wp, p, s)
    if s.name == sword or s.name == axe then
        wp.flag(p, transform)

        if s.name == axe and wp.fired(p, s, "ActionTrg1") then
            s.shell_hit = false
        end
    elseif active(s) then
        prepare(wp, p, s)
    end
end

function morph.commands(wp, p, s)
    if s.follow and s.ready and wp.parts.boost_row() then
        return wp.start(p, s.follow, "attack dodge sheathe slinger aim step walk whetstone")
    end

    return false
end

return morph
