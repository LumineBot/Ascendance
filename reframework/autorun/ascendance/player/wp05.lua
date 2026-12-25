local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local motions = require("ascendance.motions")
local weapon = require("ascendance.player.wpcommon.weapon")
local music = require("ascendance.player.wp05.music")
local special = require("ascendance.player.wp05.special")
local stock_hud = require("ascendance.player.wp05.hud")
local encore = require("ascendance.player.wp05.encore")
local performance = require("ascendance.player.wp05.performance")
local trans = require("ascendance.player.wp05.trans")
local data = require("ascendance.data.wp05")

local API = core.api {
    update = { "app.cHunterWp05Handling", "doUpdate()" },
    combo = { "app.user_data.cActionGuideDataSetting", "get_ActionGuideData_Wp05Cobmo()" },
    flag = { "app.CharacterBase", "onContinueFlag(app.CharacterDef.CONTINUE_FLAG)" },
    rate = { "app.HunterCharacter", "set_ActionRootTransRate(via.vec3)" },
    steer = { "app.HunterCharacter", "onMoveDirToInputDir(System.Single)" },
    arg = { "app.cHunterActionBase", "get_ActionArg()" },
    moving = { "app.cHunterActionArg", "get_IsEnableInputWorldDir()" },
    dir = { "app.cHunterActionArg", "get_InputWorldDir()" },
    aim = { "app.cHunterActionArg", "get_IsAimAttack()" },
    start = { "app.cHunterActionArg", "get_IsEnableStartInputWorldDir()" },
    input = { "app.cHunterActionArg", "get_StartInputWorldDir()" },
    turn = { "app.cHunterActionBase", "startAngleYRotToTarget(via.vec3, System.Single, app.mcAngleYRotator.SET_TYPE, via.curve.EaseType)" },
    deactivate = { "ace.minicomponent.cMiniComponentContainer_OrderedBase", "deactivateComponentBase(System.Int32)" },
}

local wp = weapon.new(data, {
    type = core.enum("app.WeaponDef.TYPE", "WHISTLE"),
    guide_type = core.enum("app.ACTION_GUIDE_VIEW_PARAM_TYPE", "WP05"),
    owner = "app.cHunterWp05Handling",
    api = API,
    default = { "cJumpSwingLand", "cWpSlidingOnLanding" },
    clips = {
        cBoostAction = 10,
        cBoostActionFinish = 11,
        cBoostFastPlaying = 30,
        cNewAddBoostMStartBase = 50,
        cNewAddBoostMStartAttack00_01 = 50,
        cNewAddBoostMSlash = 52,
        cNewAddBoostMEnd = 53,
        cNewAddBoostMClose = 54,
    },
})

local lod = core.enum("app.CharacterDef.CONTINUE_FLAG", "DISABLE_ANIMATION_LOD")
local inertia = core.enum("app.HunterDef.MINI_COMPONENT_AFTER_ACTION", "INERTIAL_MOVE")
local smash, finish = "cBoostAction", "cBoostActionFinish"
local below = "attack aim dodge sheathe slinger whetstone walk"

wp.guide_by_id = kit.set(data.guide.ids.WP05_EXP_TRIGGER_BOOST)
wp.can_trigger = performance.can_trigger

function wp.select(p, class)
    if class == "cFastPlaying" and boost.active then
        return "cBoostFastPlaying"
    end
end

function wp.enter(p, s, old)
    if s.name == smash then
        p.handling:set_field("_IsRequestMusicEffect", music.stocked(p))

        if old and old.class == "cWpSlidingOn" then
            weapon.jump(p)
            p.hunter:get_field("_MiniCompUpdater_AfterAction"):call(API.deactivate, inertia)
        end
    elseif s.name == "cBoostFastPlaying" then
        p.handling:set_field("_IsRequestMusicEffect", false)
    end

    performance.enter(wp, p, s, old)
    encore.enter(wp, p, s, old)
end

-- cBoostAction.doUpdate (0x5fad8d0), calcDir4Rad_FBLR (0x5583800).
local function dash(p, s)
    local arg = s.action:call(API.arg)
    if s.fresh and not arg:call(API.aim) and arg:call(API.start) then
        s.action:call(API.turn, arg:call(API.input), s.move.StartTurnInfo.TurnParam.PrimaryTurnTime, 0, 8)
    end

    local m = wp.tracks(p)
    if kit.in_window(m and m.flags, "ActionFlag3", p.frame) then
        p.hunter:call(API.steer, 1.0)
    end

    local brake = false

    if kit.key_at(m and m.phase, p.frame) == "PHASE_2" and arg:call(API.moving) then
        local forward = weapon.forward(p)
        local input = arg:call(API.dir)
        local dot = forward.x * input.x + forward.z * input.z
        brake = dot < math.cos(math.rad(math.max(s.move.BackAngle, 135)))
    end

    if brake and not s.braking then
        s.brake_time = s.move.InputTransRateZKeepSecond
    end

    s.braking = brake or (s.brake_time or 0) > 0
    if s.braking then
        s.brake_time = s.brake_time - (p.seconds or 0)
    end

    p.hunter:call(API.rate, Vector3f.new(1, 1, s.braking and s.move.InputTransRateZ or 1))
end

function wp.step(p, s)
    if s.name == smash then
        p.hunter:call(API.flag, lod)

        if not s.checked and not (kit.boost_action_held(p) or core.keep(p, "KEEP_ATTACK_SP_B")
            or core.keep(p, "KEEP_ATTACK_00") or core.keep(p, "KEEP_ATTACK_01")) then
            s.released = true
        end

        if wp.fired(p, s, "ActionTrg2") then
            music.play(p, s)
        end

        dash(p, s)
    elseif s.name == finish then
        p.hunter:call(API.flag, lod)

        if not s.pushed and wp.fired(p, s, "ActionTrg1") then
            s.pushed = true
            music.stock_wave(p)
        end
    else
        performance.step(wp, p, s)

        if s.name == "cBoostFastPlaying" then
            local m = wp.tracks(p)
            trans.update(p, s, kit.key_at(m and m.motion_phase, p.frame) == "PHASE_2", true)
        end

        encore.step(wp, p, s)
    end
end

function wp.commands(p, s)
    if s.name == smash then
        if motions.over(p) then
            wp.start(p, finish, below)
        end

        return
    end

    if not performance.commands(wp, p, s) and not encore.commands(wp, p, s) then
        wp.boost_action(p)
    end
end

function wp.redirect(p, s, target, category)
    if s.name == smash then
        return category == 2 or target == "cIdle" or target == "cMove"
    end

    return encore.redirect(wp, p, s, target, category)
end

function wp.exit(p, s, next)
    if s.name == smash then
        p.handling:set_field("_IsRequestMusicEffect", false)

        if next.name == finish then
            music.play(p, s)
        end
    elseif s.class == "cFastPlaying" and s.name then
        trans.clear(p, s)
        p.handling:set_field("_IsRequestMusicEffect", false)
    end

    performance.exit(p, s)
    encore.exit(wp, p, s, next)
end

function wp.guide(p, s)
    if s.encore_hold and s.encore_guide then
        return s.encore_guide
    end

    return performance.guide(wp, p, s)
end

function wp.reset(p)
    if p and wp.state and wp.state.name == smash and p.handling and p.handling:get_type_definition():is_a(wp.owner) then
        p.handling:set_field("_IsRequestMusicEffect", false)
    end

    encore.reset(wp, p)
    special.reset()
    stock_hud.reset()
end

function wp.hooks()
    performance.install(wp)
    encore.install(wp)
    special.install(wp)
    stock_hud.hooks(wp, special.count)
end

return wp
