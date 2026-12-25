local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local motions = require("ascendance.motions")
local weapon = require("ascendance.player.wpcommon.weapon")
local data = require("ascendance.data.wp01")
local air = {}

local API = core.api {
    input = { "app.cHunterActionBase", "get_ActionArg()" },
    active = { "app.cHunterActionArg", "get_IsEnableStartInputWorldDir()" },
    dir = { "app.cHunterActionArg", "get_StartInputWorldDir()" },
    result = { "app.cHunterContext", "get_CommandResult()" },
    magnitude = { "app.cPlayerCommandResult", "get_LStickMagnitude()" },
    turn = { "app.cHunterActionBase", "jumpTurnDirectionInputDir(System.Single, System.Single)" },
    fly = { "app.HunterCharacter", "toFly()" },
    status = { "app.HunterCharacter", "onHunterStatusFlag(app.HunterDef.STATUS_FLAG)" },
    parry = { "app.cHunterWeaponHandlingBase", "get_ParryState()" },
}

local armor = core.enum("app.HunterDef.STATUS_FLAG", "HYPER_ARMOR")
local success = core.enum("app.HunterDef.PARRY_STATE", "SUCCESS")
local below = "attack fall aim walk"

local function launch(p, s, settings)
    local arg = s.action:call(API.input)
    local dir = arg:call(API.active) and arg:call(API.dir) or nil
    -- cBoostAction2Air (0x6045809), cJumpSlashUp (0x609012c) and cWpFlyOn (0x5f85b47).
    local scale = dir and p.hunter:call(core.API.hunter_context):call(API.result):call(API.magnitude)
    weapon.jump(p, settings, dir, false, scale)
    s.launched = true
end

function air.enter(wp, p, s, starting)
    if starting and not s.name and (s.class == "cWpFlyOn" or s.class == "cWpFlySpOn") then
        -- The draw uses EX40 then 91 (0x8d5493e). The follow-up stays on 350 and 351.
        local action = wp.action(p, s.class)
        if action then
            wp.replace(s, action, "_WpFlyOn_StartMotionID", wp.motion(wp.clips.cJumpSlashUp))
            wp.replace(s, action, "_WpFlyOn_LoopMotionID", data.main_bank << 12 | 91)
            s.action, s.draw_up = action, true
        end
    elseif s.name == "cBoostAction2Air" then
        s.high = s.motion == 14
    elseif s.class == "cFallBashLand" and s.boosted then
        local action = wp.action(p, s.class)
        if action and action:get_type_definition():is_a("app.Wp01Action.cFallBashLand") then
            wp.replace(s, action:get_field("_SetMotionID"), "_MotionSetID", wp.motion(72))
            s.boost_land = true
        end
    end
end

local function dive(wp, p, s)
    boost.hold(0)

    if (boost.active or s.triggered) and not s.bash then
        s.bash = true

        weapon.multiply(p, data.param.BoostPassiveSuccessSpeedJumpShieldSlash)
        motions.set(p, wp.motion(70))
    end

    if not s.bash then
        return
    end

    p.hunter:call(API.status, armor)
    kit.armor(p)

    if p.bank == data.main_bank and p.motion_id == 356 then
        motions.set(p, wp.motion(71))
    end

    if not s.parried and p.handling:call(API.parry) == success then
        s.parried = true
        boost.confirm()
    end
end

function air.step(wp, p, s)
    if s.boost_land and p.bank == data.bank and p.motion_id == 72 then
        kit.armor(p)
        boost.hold(0)
    elseif s.class == "cFallBash" then
        dive(wp, p, s)
    elseif s.draw_up then
        if s.fresh then
            launch(p, s, data.param.JumpSlashUpJumpParam)
        end

        s.action:call(API.turn, -1.0, 180.0)
    elseif s.name == "cBoostAction2Air" or s.name == "cJumpSlashUp" then
        local uppercut = s.name == "cBoostAction2Air"
        if uppercut then
            boost.hold(0)
        elseif s.fresh then
            launch(p, s, data.param.JumpSlashUpJumpParam)
        end

        p.hunter:call(API.fly)
        s.action:call(API.turn, -1.0, 180.0)

        if not s.launched and motions.over(p) then
            wp.play(p, s, s.high and 15 or 13)
            launch(p, s, s.move.JumpParam)
        elseif s.launched and not s.fresh and not s.loop and motions.over(p) then
            s.loop = true
            wp.play(p, s, s.high and 16 or (data.main_bank << 12 | 91))
        end

        if s.launched and not weapon.landed(p) then
            s.airborne = true
        end
    end
end

local function aerial_input(wp, p, s, cancel, key, flag)
    local open = wp.parts.open(p, cancel, flag)
    if not open and not wp.parts.pre_open(p, cancel, flag) then
        return false
    end

    local input = kit.press(key)
    if input.pushed or core.command(p, key) then
        s.buffer = key
    end

    if s.buffer ~= key then
        return false
    end

    return true, open and not input.waiting
end

function air.commands(wp, p, s)
    local up = s.name == "cJumpSlashUp" or s.draw_up
    if not up and s.name ~= "cBoostAction2Air" then
        return false
    end

    if not s.launched or s.draw_up and weapon.landed(p) then
        return true
    end

    local parts = wp.parts
    local landed = weapon.landed(p) and (s.airborne or s.loop)
    if up and landed then
        return parts.ask_for(p, "cJumpSlashLand", below)
    end

    local _, cancel = wp.tracks(p)
    local pair, plunge = aerial_input(wp, p, s, cancel, "ATTACK_00_01", "FALL_STAB")
    if pair then
        if plunge then
            return parts.ask_for(p, "cFallStab", below)
        end
    else
        local _, slash = aerial_input(wp, p, s, cancel, "ATTACK_00", "JUMP_SLASH")
        local bash = not up or parts.open(p, cancel, "FALL_BASH")
        local _, circle = aerial_input(wp, p, s, cancel, "ATTACK_01", bash and "FALL_BASH" or "JUMP_SLASH")
        if circle and up and bash then
            return parts.ask_for(p, "cFallBash", below)
        end

        if slash or circle and up then
            if up then
                return parts.ask_for(p, "cWpFlyOn_2", below)
            end

            return wp.start(p, "cJumpSlashUp", below)
        end

        if wp.input(p, "AIM_SP_B", "AIM_COMBO_START") then
            return parts.ask_for(p, "cAimComboStartFly", below)
        end

        if circle then
            return parts.ask_for(p, "cFallBash", below)
        end
    end

    if landed then
        return parts.ask_for(p, "cLandSmall", below)
    end

    return true
end

function air.redirect(wp, p, s, target, category)
    if s.name == "cBoostAction2Air" or s.name == "cJumpSlashUp" then
        return category == 2 or target == "cIdle" or target == "cFall" or target == "cMove"
    end

    if target == "cWpFlyOn_2" and wp.row(p, "cJumpSlashUp") then
        if core.command(p, "ATTACK_01") and not core.command(p, "ATTACK_00") then
            return true
        end

        return wp.start(p, "cJumpSlashUp", below)
    end
end

return air
