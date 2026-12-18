local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.boost")
local weapon = require("ascendance.weapon")
local motions = require("ascendance.motions")
local axe = {}

local API = core.api {
    status = { "app.HunterCharacter", "get_HunterStatus()" },
    skills = { "app.cHunterStatus", "get_HunterSkill()" },
    reload_rate = { "app.cHunterSkill", "getSkillReloadUpMotionSpeed()" },
    empty = { "app.cHunterWp09Handling", "consumeAllBin()" },
    parry = { "app.cHunterWeaponHandlingBase", "get_ParryState()" },
    motion = { "app.HunterCharacter", "get_HunterMot()" },
    basic = { "app.HunterCharacter.cMotionSupporter", "get_BaseBasicMotionSeq()" },
    branch = { "app.motion_track.HunterBasic", "get_ActionBTableTrg()" },
    turn_info = { "app.cHunterBaseActionBase", "get_StartTurnInfo()" },
    direction = { "app.cHunterActionArg", "get_ActionInputWorldDir()" },
    rotate = { "app.HunterCharacter", "startAngleYRotator(System.Single, System.Single, "
        .. "app.mcAngleYRotator.SET_TYPE, via.curve.EaseType, System.Boolean)" },
    curve = { "app.AppAnimationCurve", ".ctor()" },
    append = { "via.AnimationCurve", "appendKey(via.KeyFrame)" },
    minimum = { "via.AnimationCurve", "set_MinValue(System.Single)" },
    maximum = { "via.AnimationCurve", "set_MaxValue(System.Single)" },
    evaluate = { "via.AnimationCurve", "evaluate(System.Single)" },
}

local hit = core.enum("app.HunterDef.PARRY_STATE", "HIT")
local success = core.enum("app.HunterDef.PARRY_STATE", "SUCCESS")
local saw = core.enum("app.Wp09Def.AXE_SAW_HIT_STOP_STATE", "HIT")
local no_turn = core.enum("app.HunterDef.ACTION_START_TURN_TYPE", "NONE")
local offset = kit.set("cAxeDischargeSlash", "cAxeDischargeSlash2")
local regular = kit.set("cAxeFinishDischargeSlash", "cAxeSuperDischargeSlash")
local full = kit.set("cBoostSuperDischargeSlash", "cBoostSuperDischargeSlashMove")
local automatic = kit.set("cIdle", "cMove", "cAimIdle", "cAimWalk", "cGuard", "cGuardWalk")
local dodge = kit.set("cAxeDodge_2", "cAxeDodgeBack", "cAxeDodgeLeft", "cAxeDodgeRight")

local follow = {
    [core.enum("ace.AceUtil.DIR4_FBLR", "F")] = "cAxeDSlash",
    [core.enum("ace.AceUtil.DIR4_FBLR", "B")] = "cAxeBackSlash",
    [core.enum("ace.AceUtil.DIR4_FBLR", "L")] = "cAxeLeftSlash",
    [core.enum("ace.AceUtil.DIR4_FBLR", "R")] = "cAxeRightSlash",
}

local curves = {}

local function evaluate(param, time)
    local curve = curves[param]
    if not curve then
        curve = sdk.create_instance("app.AppAnimationCurve"):add_ref()
        curve:call(API.curve)
        curve:call(API.minimum, param.MinValue)
        curve:call(API.maximum, param.MaxValue)

        for _, bytes in ipairs(param.Keys) do
            local key = ValueType.new(sdk.find_type_definition("via.KeyFrame"))
            local raw = bytes:gsub("..", function(pair) return string.char(tonumber(pair, 16)) end)

            for i = 0, 12, 4 do
                local value = string.unpack("<I4", raw, i + 1)
                key:write_dword(i, value)
            end

            curve:call(API.append, key)
        end

        curves[param] = curve
    end

    return curve:call(API.evaluate, time)
end

local function parry(wp, p, s)
    kit.armor(p)
    local _, _, flags = wp.tracks(p)
    local rate

    if kit.in_window(flags, "ActionFlag1", p.frame) then
        local state = p.handling:call(API.parry)
        if state == hit or state == success then
            local param = wp.data.param
            local curve = state == success and param.Discharge2Parry_SuccessHitStopCurve or param.Discharge2Parry_HitStopCurve
            rate = evaluate(curve, s.elapsed or 0)
            s.elapsed = (s.elapsed or 0) + p.seconds
        end
    end

    if (rate or s.slow) and p.handling:get_field("_AxeSawHitStopState") ~= saw then
        weapon.speed(p, rate or 1.0)
        s.slow = rate ~= nil
    end
end

local function forward(p)
    if not kit.steering(p) then
        return false
    end

    local dir = kit.input_dir(p)
    local facing = weapon.forward(p)
    return dir and dir.x * facing.x + dir.z * facing.z >= 0
end

-- cActionBTableTrg (0x1b71e40) consumes the cue during the command check.
local function branch(p)
    local seq = p.hunter:call(API.motion):call(API.basic)
    return seq and seq:call(API.branch)
end

local function held(p)
    return core.command(p, "KEEP_ATTACK_00") and core.command(p, "KEEP_ATTACK_01")
        and p.handling:get_field("_SwordEnergyState") ~= 0
end

local function quick(wp, p)
    return wp.begin(p, "cAxeSuperDischargeQuickReload", { motion = boost.active and 49 or 48 })
end

function axe.enter(wp, p, s, old)
    if s.name == "cAxeSuperDischargeQuickReload" then
        s.over = p.handling:call(wp.api.over)
        s.transform = p.hunter:call(wp.api.has, wp.transform)
    elseif full[s.name] or not s.name and s.class == "cAxeFinishDischargeSlash" then
        local morph = old and (old.name == "cAxeSuperDischargeQuickReload"
            or full[s.name] and old.class == "cAxeDischargeStart_2")
        s.transform = morph and p.hunter:call(wp.api.has, wp.transform)
    elseif s.name == "cAxeSuperDischargeEnd" and old and old.tail then
        wp.replace(s, s.action:call(API.turn_info), "_StartTurnType", no_turn)
    end
end

-- beginActionStartTurn (0x8605bb), Wp09GlobalActionParam._TurnParam and PlayerGlobalParam._ComboBackLeverDeg.
local function recovery_turn(p)
    local arg = p.hunter:call(core.API.hunter_context):call(core.API.action_arg)
    if not arg:call(core.API.input_on) or p.hunter:call(core.API.weapon_on) and kit.aiming(p) then
        return
    end

    local angle = kit.angle_to(p, arg:call(API.direction))
    if angle and math.abs(angle) >= 10 and math.abs(angle) <= 160 then
        p.hunter:call(API.rotate, angle < 0 and -10 or 10, 0.4, 0, 8, false)
    end
end

-- The base game runs motion 520 inside the discharge. The beta starts a new action.
function axe.recover(wp, p, s)
    local tail = s.name == "cBoostSuperDischargeSlash" and wp.fired(p, s, "ActionTrg2")
    if tail or regular[s.class] and not s.name and p.bank == wp.data.main_bank and p.motion_id == 520 then
        -- cAxeSuperDischargeEnd.doEnter (0xcd20b38) keeps EX50 until motion end.
        s.tail = tail
        s.name = "cAxeSuperDischargeEnd"
        s.move = wp.data.moves[s.name]
        s.transform = nil
        wp.host = s
        recovery_turn(p)
    end
end

local function finish(wp, p, s)
    if s.tail then
        s.done = motions.over(p)
    elseif wp.fired(p, s, "ActionTrg2") then
        p.handling:call(wp.api.change, wp.sword)
    end
end

local function discharge(wp, p, s)
    if wp.fired(p, s, "ShootTrg") and not s.fired then
        s.fired = true
        local count = p.handling:get_field("_ActionEnterBinNum")
        if count > 0 then
            wp.shell.release(wp, p)
            p.handling:call(API.empty)
        end
    end

    if s.name == "cBoostSuperDischargeSlash" then
        s.advance = wp.fired(p, s, "ActionTrg3") and forward(p)
    end

    s.done = motions.over(p)
end

function axe.step(wp, p, s)
    if s.transform then
        p.hunter:call(wp.api.flag, wp.transform)
    end

    if s.class == "cAxeDischargeStart" or s.class == "cAxeDischargeStart_2" then
        kit.armor(p)
    elseif offset[s.class] then
        parry(wp, p, s)
    elseif s.name == "cAxeDischargeSlash2Start" then
        local _, _, flags = wp.tracks(p)
        s.released = s.released or not core.keep(p, "KEEP_ATTACK_01")
        s.done = s.released and kit.in_window(flags, "ActionFlag1", p.frame) or motions.over(p)
    elseif s.name == "cAxeSuperDischargeQuickReload" then
        if s.fresh then
            local status = p.hunter:call(API.status)
            local skills = status and status:call(API.skills)
            if skills then
                weapon.multiply(p, skills:call(API.reload_rate))
            end
        end

        wp.reload(p, s)
        s.done = motions.over(p)
    elseif full[s.name] then
        discharge(wp, p, s)
    elseif s.name == "cAxeSuperDischargeEnd" then
        finish(wp, p, s)
    elseif regular[s.class] then
        -- 0xc200974 and 0x1adc0f0 choose the stationary motion on different inputs.
        if p.bank == wp.data.main_bank and p.motion_id == 519 and wp.fired(p, s, "ActionTrg3") then
            if not kit.steering(p) or s.class == "cAxeFinishDischargeSlash" and not forward(p) then
                wp.play(p, s, 46, p.frame)
            end
        end
    end
end

local function recovery(wp, p, s)
    if kit.phase_now(wp.tracks(p), p.frame) == "PHASE_3" then
        if wp.input(p, "ATTACK_00", "AXE_00_COMBO") then
            return wp.ask(p, follow[weapon.direction(p)] or "cAxeUSlash")
        end
    elseif wp.input(p, "ATTACK_00_01", "SWORD_SHIELD_ATTACK") then
        return wp.ask(p, "cSwordDashSlash")
    end
end

function axe.commands(wp, p, s)
    local can_reload = s.name == "cBoostSuperDischargeSlash" or not s.name and s.class == "cAxeFinishDischargeSlash"
    if can_reload and branch(p) and held(p) then
        return quick(wp, p)
    elseif s.name == "cAxeDischargeSlash2Start" then
        if s.done then
            return wp.ask(p, "cAxeDischargeSlash2")
        end
    elseif s.name == "cAxeSuperDischargeQuickReload" then
        if wp.parts.boost_row() and (branch(p) or s.done) then
            return wp.begin(p, "cBoostSuperDischargeSlash")
        elseif s.done then
            return wp.ask(p, "cAxeFinishDischargeSlash")
        end
    elseif full[s.name] then
        if s.advance then
            return wp.begin(p, "cBoostSuperDischargeSlashMove")
        end

        -- Wp09.table_d96fc081, wpEX09_00/117.
        if kit.phase_now(wp.tracks(p), p.frame) == "PHASE_2" then
            if wp.input(p, "ATTACK_00_BACK", "AXE_CANCEL_DISCHARGE") then
                return wp.ask(p, "cAxeDischargeSlash")
            elseif wp.input(p, "ATTACK_SP", "MODE_CHANGE") then
                return wp.ask(p, "cAxeDischargeCancelToSwordAttack")
            end
        end

        if s.done then
            return wp.begin(p, "cAxeSuperDischargeEnd", { motion = wp.data.main_bank << 12 | 520 })
        end
    elseif s.name == "cAxeSuperDischargeEnd" then
        if s.tail and s.done then
            return wp.begin(p, "cAxeSuperDischargeEnd", { motion = wp.data.main_bank << 12 | 520 })
        end

        return recovery(wp, p, s)
    end
end

function axe.redirect(wp, p, s, target, category)
    if s.class == "cAxeDischargeSlash" and target == "cAxeDischargeSlash2" then
        return wp.begin(p, "cAxeDischargeSlash2Start")
    elseif offset[s.class] and target == "cAxeFinishDischargeSlash" and wp.parts.boost_row() then
        return wp.begin(p, "cBoostSuperDischargeSlash")
    elseif s.class == "cAxeDischargeStart_2" and target == "cAxeSuperDischargeSlash" then
        if wp.parts.boost_row() then
            return wp.begin(p, "cBoostSuperDischargeSlash")
        elseif held(p) then
            return quick(wp, p)
        end
    elseif s.name == "cAxeDischargeSlash2Start" then
        return category == 2 and not dodge[target] or automatic[target]
    elseif s.name == "cAxeSuperDischargeQuickReload" or full[s.name] or s.tail then
        return category == 2 or automatic[target]
    elseif s.name == "cAxeSuperDischargeEnd" then
        if target == "cSwordShieldAttack" then
            return wp.ask(p, "cSwordDashSlash")
        elseif target == "cSwordSlash2" or target == "cSwordRoundSlash" then
            return wp.ask(p, "cSwordSlash1")
        end
    end
end

function axe.exit(wp, p, s)
    if s.slow and p.handling:get_field("_AxeSawHitStopState") ~= saw then
        weapon.speed(p, 1.0)
    end
end

function axe.reset(wp, p)
    if wp.state and p then
        axe.exit(wp, p, wp.state)
    end
end

return axe
