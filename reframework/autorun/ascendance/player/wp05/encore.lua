local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local motions = require("ascendance.motions")
local weapon = require("ascendance.player.wpcommon.weapon")
local sound = require("ascendance.sound")
local fx = require("ascendance.fx")
local shell = require("ascendance.player.wpcommon.shell")
local music = require("ascendance.player.wp05.music")
local trans = require("ascendance.player.wp05.trans")
local data = require("ascendance.data.wp05")
local encore = {}

local API = core.api {
    judge = { "app.btable.PlCommand.cWp05M_Start_Judge",
        "judge(app.cPlayerBTableCommandWork, app.btable.PlCommand.cOptionArg)" },
    layer = { "app.cPlayerBTableCommandWork", "get_ActionLayer()" },
    result = { "app.cHunterContext", "get_CommandResult()" },
    on = { "ace.Bitset", "isOn(System.Int32)" },
    three = { "app.cHunterWp05Handling", "get_IsFirstPlay3Tone()" },
    leave = { "app.Wp05Action.cNewAddMStartBase", "doExit()" },
    next = { "ace.cActionController", "get_NextActionID()" },
    guide = { "app.cHunterBaseActionBase", "get_ActionGuideID()" },
    starting = { "app.HunterCharacter", "checkHunterBTableCommandFlag(app.HunterDef.BTABLE_COMMAND_FLAG)" },
    enabled = { "app.HunterCharacter", "checkWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    enable = { "app.HunterCharacter", "onWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    status = { "app.HunterCharacter", "onHunterStatusFlag(app.HunterDef.STATUS_FLAG)" },
    count = { "app.cHunterWp05Handling", "get_MStartCount()" },
    size = { "ace.cFixedRingBuffer`1<app.Wp05Def.WP05_MUSIC_SKILL_TYPE>", "get_Size()" },
    motion = { "app.HunterCharacter", "get_HunterMot()" },
    basic = { "app.HunterCharacter.cMotionSupporter", "get_BaseBasicMotionSeq()" },
    sub = { "app.HunterCharacter.cMotionSupporter", "get_Sub0BasicMotionSeq()" },
    first = { "app.motion_track.HunterBasic", "get_ActionFlag1()" },
    second = { "app.motion_track.HunterBasic", "get_ActionFlag2()" },
    third = { "app.motion_track.HunterBasic", "get_ActionFlag3()" },
    shoot = { "app.motion_track.HunterBasic", "get_ShootTrg()" },
    input = { "app.motion_track.HunterBasic", "get_WpUniqueFlag1()" },
    phase = { "app.motion_track.HunterBasic", "get_MotionPhase()" },
    gui = { "app.GUIManager", "get_GUI020030Accessor()" },
    overlap = { "app.GUI020030Accessor", "requestOverlapMode()" },
    weapon = { "app.HunterCharacter", "get_Weapon()" },
    object = { "via.Component", "get_GameObject()" },
    gimmick = { "app.cHunterWp05Handling", "get_WpGimmickMotType()" },
    support = { "app.Weapon", "get_WeaponMotion()" },
    set = { "app.Weapon.cWeaponMotionSupporter",
        "requestSetMotionSetID(app.WeaponDef.MOTION_SET_USER, System.UInt32, System.Single, System.Int32, System.Boolean)" },
    play = { "app.cHunterWp05Handling", "playMusicW()" },
    aim = { "ace.cShellShootingInfoBase", "set_TargetPos(System.Nullable`1<via.vec3>)" },
    fire = { "app.Weapon", "createShell(System.Int32, app.cShellShootingInfo, System.Action`1<ace.ShellBase>)" },
    tones = { "app.cHunterWp05Handling", "resetToneBuff()" },
    stock = { "app.cHunterWp05Handling", "resetPlayedStockBuff()" },
    free = { "app.cHunterWp05Handling", "beginFreeToneInput(app.Wp05Def.LAG_TYPE)" },
    stop = { "app.cHunterWp05Handling", "endFreeToneInput()" },
    notes = { "app.Wp05Action.cFastPlaying", "doUpdate()" },
    parry = { "app.cHunterWeaponHandlingBase", "get_ParryState()" },
    target = { "app.cHunterWeaponHandlingBase", "get_ParryTarget()" },
    keep = { "app.cHunterWeaponHandlingBase", "set_IsParryInfoContinue(System.Boolean)" },
    valid = { "via.GameObject", "get_Valid()" },
    init = { "app.WpCommonActions.cParryCloseMove", ".ctor()" },
    attach = { "app.cHunterActionBase", "setCharacter(app.CharacterBase)" },
    begin = { "app.WpCommonActions.cParryCloseMove", "doEnter()" },
    update = { "app.WpCommonActions.cParryCloseMove", "doUpdate()" },
    finish = { "app.WpCommonActions.cParryCloseMove", "doExit()" },
}

local starting = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "WP05_MUSIC_MOT_STARTING")
local looping = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP05_MSTART_SUB_MOTIION_LOOPING")
local playing = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP05_PLAYING_MUSIC_ACTION")
local two = core.enum("app.Wp05Def.MULTI_M_START", "TWO")
local base = core.enum("app.AppActionDef.LAYER", "BASE")
local keep_sp = core.enum("app.PlayerCommand.TYPE", "KEEP_ATTACK_SP")
local keep_first = core.enum("app.PlayerCommand.TYPE", "KEEP_ATTACK_00")
local keep_second = core.enum("app.PlayerCommand.TYPE", "KEEP_ATTACK_01")
local sp_two = core.enum("app.btable.PlCommand.cWp05M_Start_Judge.RESULT", "M_ADD_START_2")
local sp_three = core.enum("app.btable.PlCommand.cWp05M_Start_Judge.RESULT", "M_ADD_START_3")
local pair_two = core.enum("app.btable.PlCommand.cWp05M_Start_Judge.RESULT", "M_ADD_START_2_ATTACK_00_01")
local pair_three = core.enum("app.btable.PlCommand.cWp05M_Start_Judge.RESULT", "M_ADD_START_3_ATTACK_00_01")
local mode = core.enum("app.Wp05Def.WP_GIMMICK_MOT_TYPE", "TYPE_01")
local action = core.enum("app.WeaponDef.MOTION_SET_USER", "ACTION_UPDATE")
local success = core.enum("app.HunterDef.PARRY_STATE", "SUCCESS")
local armor = core.enum("app.HunterDef.STATUS_FLAG", "HYPER_ARMOR")
local lag = core.enum("app.Wp05Def.LAG_TYPE", "MUSIC_GAME")
local moving = core.enum("app.HunterDef.MOTION_PHASE", "PHASE_2")
local id = sdk.find_type_definition("ace.ACTION_ID")

local start, pair = "cNewAddBoostMStartBase", "cNewAddBoostMStartAttack00_01"
local slash, finish, close = "cNewAddBoostMSlash", "cNewAddBoostMEnd", "cNewAddBoostMClose"
local ordinary = { cNewAddMStartBase = start, cNewAddMStartAttack00_01 = pair }
local charging = kit.set(start, pair)
local special = "cSpParrySoundAttackEnd"
local below = "attack aim walk sheathe slinger whetstone"

local function held(p, name)
    local keep = p.hunter:call(core.API.hunter_context):call(API.result):get_field("_CommandResultKeep")

    if name == start then
        return keep:call(API.on, keep_sp)
    elseif name == pair then
        return keep:call(API.on, keep_first) and keep:call(API.on, keep_second)
    end

    -- cNewAddMStartAttack00_01.checkInput (0x60ecb00).
    return keep:call(API.on, keep_first) or keep:call(API.on, keep_second)
end

-- cWp05M_Start_Judge (0x101dfa0) accepts held commands after the performance starts.
local function judge(p)
    local sp = held(p, start) and not music.stocked(p)
    if not sp and not held(p, pair) then
        return
    end

    if not p.hunter:call(API.starting, starting) or p.handling:get_field("_PlayedStockBuff"):call(API.size) == 0 then
        return
    end

    local count = p.handling:call(API.count)
    local sub = p.hunter:call(API.motion):call(API.sub)
    local loop = count == two and p.hunter:call(API.enabled, looping)
    if count > 0 and sub:call(loop and API.second or API.first) then
        return
    end

    local _, open = kit.game_window(p, "CancelIndex_AddM", "app.motion_track.Wp05Cancel")
    if open then
        -- The base game splits each input by tone count (0x53aab40).
        local three = p.handling:call(API.three)

        if sp then
            return three and sp_three or sp_two
        end

        return three and pair_three or pair_two
    end
end

-- The base game's doExit (0x3d35540) clears both buffers before playMusicW can use them.
local function preserve(wp, p, receiver)
    local s, next = wp.state, wp.pending
    if not s or not next or ordinary[s.class] ~= next.name or not charging[next.name] then
        return false
    end

    if not core.same(wp.action(p, s.class), sdk.to_managed_object(receiver)) then
        return false
    end

    local pending = p.hunter:call(core.API.base_controller):call(API.next)
    return pending and sdk.get_native_field(pending, id, "_Category") == next.category
        and sdk.get_native_field(pending, id, "_Index") == next.index
end

function encore.install(wp)
    -- cHunterWp05Handling.isSkill_048_ValidAttack (0xfd2da0).
    function wp.charged_attribute(s)
        return s and s.name == slash and s.options.full
    end

    function wp.after(_, state)
        if state and charging[state.name] then
            weapon.watch_charge_master()
            wp.after = nil
        end
    end

    sdk.hook(sdk.find_type_definition("app.btable.PlCommand.cWp05M_Start_Judge"):get_method(API.judge), function(args)
        local p = wp.player()
        if p and wp.ready and boost.active and not kit.not_ours(p, args[3])
            and sdk.to_managed_object(args[3]):call(API.layer) == base then
            thread.get_hook_storage().encore = p
        end
    end, function(result)

        local player = thread.get_hook_storage().encore
        if player and sdk.to_int64(result) < sp_two then
            local value = core.guard("Encore input", judge, player)
            if value then
                return sdk.to_ptr(value)
            end
        end

        return result
    end)

    sdk.hook(sdk.find_type_definition("app.Wp05Action.cNewAddMStartBase"):get_method(API.leave), function(args)
        local p = wp.player()
        if p and wp.ready and core.guard("Encore stock", preserve, wp, p, args[2]) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)
end

local function effect(p, e)
    local parent = p.hunter:call(API.weapon):call(API.object):call(core.API.object_transform)
    sound.trigger(p.hunter, e.sound)
    return fx.play { path = e.path, group = e.group, joint = e.joint, kind = "weapon", parent = parent, externs = e.externs }
end

local function stop_effect(s)
    if s.charge_fx then
        fx.stop(s.charge_fx)
        s.charge_fx = nil
    end
end

local function charge(wp, p, s)
    s.charge = s.charge + (p.seconds or 0)
    if not s.full and s.charge >= data.param.BoostParryLongPressTime then
        s.full = true
        stop_effect(s)
        effect(p, data.effects.ADD_CHARGE_LV2)
    elseif not s.full and not s.charging then
        s.charging = true
        s.charge_fx = effect(p, data.effects.ADD_CHARGE)
    end

    if not held(p, s.name) then
        s.released = true
    end

    if s.motion == 50 and motions.over(p) then
        wp.play(p, s, 51)
    end
end

local function attack(wp, p, s)
    if not s.played and wp.fired(p, s, "ShootTrg") then
        s.played = true
        p.handling:call(API.play)
    end

    -- cHunterWp05Handling.createParryChargeShell (0x8dcf910), shell 10, attack 200.
    if s.options.full and not s.fired and wp.fired(p, s, "ActionTrg1") then
        s.fired = true
        local dir = weapon.forward(p)
        local pos = core.position(p.hunter) + dir * data.param.ParryChargeShellOffsetZ
        local info = shell.info(pos)
        info:call(API.aim, core.nullable_vec3(pos + dir))
        p.hunter:call(API.weapon):call(API.fire, 10, info, nil)
    end
end

local function begin_close(wp, p, s)
    local move = sdk.create_instance("app.WpCommonActions.cParryCloseMove"):add_ref()
    move:call(API.init)
    move:call(API.attach, p.hunter)
    move:set_field("_CameraResetMoveTime", s.move.CameraResetMoveTime)
    move:set_field("_InputTurnSpeed", s.move.InputTurnSpeed)
    move:set_field("_HomingTurnSpeed", s.move.HomingTurnSpeed)
    move:set_field("_FastTurnSpeed", s.move.FastTurnSpeed)
    move:set_field("_InputEnableDiffDeg", s.move.InputEnableDiffDeg)
    move:set_field("_DashMotionSetID", wp.motion(s.motion))

    p.handling:call(API.free, lag)
    s.dash = move
    move:call(API.begin)

    s.notes = wp.action(p, "cFastPlaying")
    wp.replace(s, s.notes, "_MaxToneCount", s.move.MaxToneCount)
    s.previous_count = s.notes:get_field("_ToneCounter")
    s.notes:set_field("_ToneCounter", 0)
end

local function follow(wp, p, s, seq)
    if not s.dash then
        begin_close(wp, p, s)
    end

    -- cParryCloseMove (0xdc9529) checks the previous action's offset.
    p.hunter:call(API.status, armor)
    trans.update(p, s, seq:call(API.phase) == moving, false)

    -- EX54/55 have no ShootTrg. cFastPlaying runs the same three checkCommand callbacks.
    if s.notes and seq:call(API.input) and seq:call(API.first) and not seq:call(API.shoot) then
        s.notes:call(API.notes)
    end

    -- The base cParryCloseMove always requests a stop motion. The beta leaves its ID unset.
    if s.dash and not motions.over(p) then
        s.dash:call(API.update)
    end
end

function encore.enter(wp, p, s, old)
    if ordinary[s.class] and not s.name then
        s.encore_hold = 0
        local previous = old and old.class and wp.action(p, old.class)
        s.encore_guide = previous and previous:call(API.guide)
    elseif charging[s.name] then
        s.charge = 0
        local gui = sdk.get_managed_singleton("app.GUIManager")
        local hud = gui and gui:call(API.gui)
        if hud then
            hud:call(API.overlap)
        end
    elseif s.name == slash then
        p.handling:call(API.keep, true)
    end
end

function encore.step(wp, p, s)
    if s.encore_hold then
        boost.hold(0)
        local key = s.class == "cNewAddMStartBase" and start or s.class
        s.encore_hold = held(p, key) and s.encore_hold + (p.seconds or 0) or nil
    end

    if s.class == special or s.class == "cSpParrySoundAttack" then
        kit.armor(p)
        return
    end

    local name = s.name
    if not charging[name] and name ~= slash and name ~= finish and name ~= close then
        return
    end

    kit.armor(p)

    if charging[name] or name == slash then
        p.hunter:call(API.enable, playing)
        boost.hold(0)
    end

    if p.handling:call(API.gimmick) == mode then
        p.hunter:call(API.weapon):call(API.support):call(API.set, action, 0x10, 0.0, 0, true)
    end

    if p.bank ~= data.bank or p.motion_id ~= s.motion then
        return
    end

    if charging[name] then
        return charge(wp, p, s)
    end

    local seq = p.hunter:call(API.motion):call(API.basic)
    if seq:call(name == finish and API.first or API.third) then
        p.handling:set_field("_IsRequestMusicEffect", true)
    end

    if name == slash then
        attack(wp, p, s)
    elseif name == close then
        follow(wp, p, s, seq)
    end
end

local function offset(wp, p, s)
    local m = wp.tracks(p)
    if kit.key_at(m and m.phase, p.frame) ~= "PHASE_2" or p.handling:call(API.parry) ~= success then
        return false
    end

    local target = p.handling:call(API.target)
    local pos = target and target:call(API.valid) and core.position(target)
    local motion = s.name == slash and 54 or 55
    if wp.start(p, close, below .. " dodge", { motion = motion }) then
        if pos then
            kit.mark(p, pos, true)
        end

        p.handling:call(API.keep, true)
        return true
    end
end

function encore.commands(wp, p, s)
    if s.encore_hold and s.encore_hold >= data.param.BoostMusicAddLongPressTime and boost.active then
        return wp.start(p, ordinary[s.class], below)
    end

    if s.class == special then
        return offset(wp, p, s)
    end

    if p.bank ~= data.bank or p.motion_id ~= s.motion then
        return
    end

    if charging[s.name] then
        local _, _, flags = wp.tracks(p)
        local open = s.motion == 51 or kit.in_window(flags, "ActionFlag3", p.frame)
        if s.released and open or s.motion == 51 and motions.over(p) then
            return wp.start(p, slash, below, { full = s.full })
        end
    elseif s.name == slash then
        if offset(wp, p, s) then
            return true
        end

        if motions.over(p) then
            return wp.start(p, finish, below .. " dodge")
        end
    end
end

function encore.redirect(wp, p, s, target, category)
    if charging[s.name] or s.name == slash then
        if category == 2 or target == "cMove" or target == "cIdle" then
            return wp.pending ~= nil or not motions.over(p)
        end
    elseif s.name == finish or s.name == close then
        return category == 2 and target and not target:match("^cShortAttack") and not target:match("^cSp")
            and target ~= "cFastPlaying" and target ~= "cAimStub"
    end
end

local function cleanup(p, s)
    stop_effect(s)

    if s.dash then
        s.dash:call(API.finish)
        s.dash = nil
        trans.clear(p, s)
        p.handling:call(API.stop)

        if s.notes then
            s.notes:set_field("_ToneCounter", s.previous_count)
        end
    end

    if charging[s.name] or s.name == slash then
        p.handling:call(API.tones)
        p.handling:call(API.stock)
    end

    if charging[s.name] or s.name == slash or s.name == finish or s.name == close then
        p.handling:set_field("_IsRequestMusicEffect", false)
    end
end

function encore.exit(wp, p, s, next)
    if charging[s.name] and next.name == slash then
        stop_effect(s)
    else
        cleanup(p, s)
    end
end

function encore.reset(wp, p)
    if wp.state and p and p.handling and p.handling:get_type_definition():is_a("app.cHunterWp05Handling") then
        cleanup(p, wp.state)
    elseif wp.state then
        stop_effect(wp.state)
    end
end

return encore
