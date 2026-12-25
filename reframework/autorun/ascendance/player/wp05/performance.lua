local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local motions = require("ascendance.motions")
local shell = require("ascendance.player.wpcommon.shell")
local weapon = require("ascendance.player.wpcommon.weapon")
local music = require("ascendance.player.wp05.music")
local data = require("ascendance.data.wp05")
local performance = {}

local API = core.api {
    mot = { "app.HunterCharacter", "get_HunterMot()" },
    basic = { "app.HunterCharacter.cMotionSupporter", "get_BaseBasicMotionSeq()" },
    phase = { "app.motion_track.HunterBasic", "get_ActionPhase()" },
    count = { "app.cHunterWp05Handling", "get_MStartCount()" },
    ammo = { "app.Wp13Def.cTimeChargeAmmoBase", "get_Ammo()" },
    free = { "app.cHunterWp05Handling", "beginFreeToneInput(app.Wp05Def.LAG_TYPE)" },
    stop = { "app.cHunterWp05Handling", "endFreeToneInput()" },
    catalog = { "app.PlayerManager", "get_Catalog()" },
    params = { "app.cPlayerCatalogHolder", "getWeaponActionParam(app.WeaponDef.TYPE)" },
    hibiki = { "app.cHunterWp05Handling", "createHibikiFloatShell(System.Nullable`1<via.vec3>)" },
    notes = { "app.cWp05MusicGame", "checkNotesResult()" },
}

local starts = kit.set("cMStart1", "cMStart1_SP_00", "cMStart1_SP_01", "cMStart1FrontOnly",
    "cMStart1_SP_00_FrontOnly", "cMStart1_SP_01_FrontOnly", "cMStart2", "cMStart3", "cJumpM_StartLand",
    "cWpSpOn", "cWpMoveSpOn", "cWpSlidingSpOn")
local loops = kit.set("cMWait", "cMMove")
local aiming = kit.set("cAimIdle", "cAimWalk", "cAimWalkStop")
local draw = kit.set("cWpSpOn", "cWpMoveSpOn", "cWpSlidingSpOn")
local dodge = core.enum("app.PlayerCommand.TYPE", "KEEP_DODGE")
local second = core.enum("app.HunterDef.ACTION_PHASE", "PHASE_2")

local special = {
    [core.enum("app.Wp05Def.WP05_MUSIC_SKILL_TYPE", "SP_PARRY_SOUND_ATTACK")] = "cSpParrySoundAttack",
    [core.enum("app.Wp05Def.WP05_MUSIC_SKILL_TYPE", "SP_PENETRATE_SOUND_ATTACK")] = "cSpPenetrateSoundAttack",
    [core.enum("app.Wp05Def.WP05_MUSIC_SKILL_TYPE", "SP_HEAL")] = "cSpHeal",
}

local one = core.enum("app.Wp05Def.MULTI_M_START", "ONE")
local lag = core.enum("app.Wp05Def.LAG_TYPE", "HIBIKI")
local ids = data.guide.ids

local regular = {
    cStrongAttack = ids.WP05_EXP_STRONG_ATTACK,
    cComboStrongAttack = ids.WP05_EXP_COMBO_STRONG_ATTACK,
    cSmash = ids.WP05_EXP_SMASH,
}

function performance.can_trigger(p, s)
    if s.name then
        return false
    end

    if s.class == "cFastPlaying" then
        local info = p.handling:get_field("_HibikiFloatShellInfo")
        return info and info:call(API.ammo) > 0
    end

    return loops[s.class] or starts[s.class] and music.stocked(p)
end

function performance.enter(wp, p, s, old)
    if draw[s.class] and core.keep(p, "KEEP_ATTACK_00") and core.keep(p, "KEEP_ATTACK_01") then
        s.draw_song = special[p.handling:get_field("_SpMusicStockBuff")]
    end

    if starts[s.class] then
        local action = wp.action(p, s.class)
        if action and action:get_type_definition():is_a("app.Wp05Action.cMStartBase") then
            s.perform = action
            s.aim = old and aiming[old.class]
        end
    end
end

local sub = core.enum("app.PlayerCommand.TYPE", "ATTACK_SP_SUB")
local stick = core.enum("app.PlayerCommand.TYPE", "ATTACK_00_LSTICK")
local follow = kit.set("cBoostActionFinish", "cBoostFastPlaying", "cBoostFastPlayingSyncPos", "cNewAddBoostMEnd", "cNewAddBoostMClose")

local function followup(wp, p, s)
    local below = "attack aim dodge walk"

    if wp.input(p, "AIM_SP_B", "AIM_STUB") then
        return wp.parts.ask_for(p, "cAimStub", below)
    end

    local _, cancel = wp.tracks(p)

    if s.class == "cWpSlidingOnLanding" and (wp.input(p, "ATTACK_SP_02", "FAST_PLAYING")
        or p.commands:call(core.API.check_keep, dodge) and p.commands:call(core.API.check_normal, sub)
        and wp.parts.open(p, cancel, "FAST_PLAYING")) then
        local info = p.handling:get_field("_HibikiFloatShellInfo")
        if info and info:call(API.ammo) > 0 then
            return wp.parts.ask_for(p, "cFastPlaying", below)
        end
    end

    if s.name == "cBoostActionFinish" and s.class == "cJumpSwingLand"
        and p.commands:call(core.API.check_normal, stick) and wp.parts.open(p, cancel, "FRONT_ATTACK")
        and weapon.direction(p) ~= 1 then
        return wp.parts.ask_for(p, "cFrontAttack", below)
    end
end

-- cWpSpOn and cWpSlidingSpOn (0x836baa0, 0x801abf0).
function performance.commands(wp, p, s)
    if follow[s.name] then
        return followup(wp, p, s)
    end

    if not draw[s.class] then
        return
    end

    if s.draw_song then
        local song = s.draw_song
        s.draw_song = nil
        return wp.parts.ask_for(p, song, "attack aim dodge walk")
    end

    if p.commands:call(core.API.check_keep, dodge) and p.hunter:call(API.mot):call(API.basic):call(API.phase) == second then
        local info = p.handling:get_field("_HibikiFloatShellInfo")
        if info and info:call(API.ammo) > 0 then
            return wp.parts.ask_for(p, "cFastPlaying", "attack aim dodge walk")
        end
    end
end

-- cMStartBase.doEnter (0x5ef9cc0), WP05_MSTART_ATTACK (0xa63ee1).
local function start(wp, p, s, action)
    local first = action:get_field("_StartMotionID")
    local pre = action:get_field("_PreStartMotionID")
    local dir = action:get_field("_Dir")
    if (dir == 2 or dir == 3) and p.handling:call(API.count) == one and action:get_field("_BuffSize") > 0 then
        shell.dodge(p, p.hunter:call(core.API.skill), data.param.NoHitFrames)
    end

    if s.aim and (first == 0x14113 or first == 0x14114) then
        pre = wp.motion(first == 0x14113 and 70 or 71)
        wp.replace(s, action, "_PreStartMotionID", pre)
        wp.replace(s, action, "_Phase", 0)
        motions.set(p, pre)
    end

    if s.boosted and pre == 0x14130 then
        wp.replace(s, action, "_PreStartMotionID", wp.motion(61))
        motions.set(p, wp.motion(61))
    end

    if s.boosted and first == 0x14116 then
        wp.replace(s, action, "_StartMotionID", wp.motion(60))

        if action:get_field("_Phase") == 1 then
            motions.set(p, wp.motion(60))
        end
    end
end

function performance.step(wp, p, s)
    local action = s.perform
    if loops[s.class] or (action or s.class == "cJumpMStart") and music.stocked(p) then
        boost.hold(0)
    end

    if action then
        if s.fresh then
            start(wp, p, s, action)
        end

        if s.triggered and not s.switched then
            s.switched = true
            local phase = action:get_field("_Phase")
            if phase == 0 or phase == 1 then
                wp.replace(s, action, "_StartMotionID", wp.motion(60))
            end

            if phase == 1 then
                wp.replace(s, action, "_StartToLoopMotionID", 0xffffffff)
                motions.set(p, wp.motion(60))
            end
        end

        if boost.active then
            local _, _, flags = wp.tracks(p)
            local fast = kit.in_window(flags, "ActionFlag3", p.frame)
            weapon.speed(p, fast and data.param.MStartAttackBoostMotSpeedRate or 1.0)
            s.speed = true
        elseif s.speed then
            weapon.speed(p, 1.0)
            s.speed = nil
        end
    elseif s.class == "cFastPlaying" then
        if s.triggered and not s.name then
            local current = wp.action(p, s.class)
            if not current or not current:get_type_definition():is_a("app.Wp05Action.cFastPlaying") then
                return
            end

            current:set_field("_ToneCounter", 0)
            p.handling:call(API.free, lag)
            s.name = "cBoostFastPlaying"
            s.move = data.moves[s.name]
            wp.play(p, s, 30)
        end

        if s.name == "cBoostFastPlaying" and p.bank == data.bank and p.motion_id == 30 then
            local m = wp.tracks(p)
            if kit.phase_reached(m, "PHASE_3", p.frame) then
                s.name = "cBoostFastPlayingSyncPos"
                s.move = data.moves[s.name]
                p.handling:call(API.stop)
            end
        end
    end
end

function performance.exit(p, s)
    if s.speed then
        weapon.speed(p, 1.0)
    end
end

function performance.guide(wp, p, s)
    if s.class == "cFastPlaying" then
        local m = wp.tracks(p)

        if s.name then
            return ids.WP05_EXP_BOOST_FAST_PLAYNG,
                kit.phase_reached(m, "PHASE_2", p.frame) and ids.WP05_EXP_BOOST_FAST_PLAYNG_FINISH or nil
        end

        local phase = kit.key_at(m and m.motion_phase, p.frame)
        return ids.WP05_EXP_FAST_PLAYING, phase == "PHASE_2" and ids.WP05_EXP_FAST_PLAYING_FINISH or nil
    end

    if boost.active then
        if s.class == "cMStart2" or s.class == "cMStart3" then
            return weapon.program(p, ids.WP05_EXP_BOOST_HIT_PLAYING)
        elseif s.perform and s.class ~= "cJumpM_StartLand" and s.class ~= "cWpSlidingSpOn" then
            return weapon.program(p, ids.WP05_EXP_BOOST_M_START_1)
        end
    end

    return regular[s.class]
end

local function parameters(wp)
    local players = sdk.get_managed_singleton("app.PlayerManager")
    local catalog = players and players:call(API.catalog)
    return catalog and catalog:call(API.params, wp.type)
end

function performance.install(wp)
    local function scoped(owner, method, matches, apply)
        sdk.hook(sdk.find_type_definition(owner):get_method(method), function(args)
            local p = wp.player()
            if p and wp.state and matches(p, sdk.to_managed_object(args[2])) then
                local change = { changes = {} }
                thread.get_hook_storage().horn = change
                core.guard("Hunting Horn", apply, change, parameters(wp))
            end
        end, function(result)

            weapon.restore(thread.get_hook_storage().horn)
            return result
        end)
    end

    scoped("app.cHunterWp05Handling", API.hibiki, function(p, h)
        return wp.state.name == "cBoostFastPlaying" and core.same(p.handling, h)
    end, function(s, param)

        wp.replace(s, param, "_MusicFloatOffsetZ", data.param.MusicFloatOffsetZBoost)
    end)

    local function playing(p, game)
        return boost.active and core.same(game, p.handling:get_field("_MusicGame"))
    end

    local function timing(s, param)
        wp.replace(s, param, "_MusicGameJudgeTimingRate", Vector2f.new(table.unpack(data.param.MusicGameJudgeTimingRateBoost)))
        wp.replace(s, param, "_MusicGameJustTimingRate", Vector2f.new(table.unpack(data.param.MusicGameJustTimingRateBoost)))
    end

    -- checkPushResult (0x4c90350) jumps to checkNotesResult (0x4c8fc40).
    scoped("app.cWp05MusicGame", API.notes, playing, timing)
end

return performance
