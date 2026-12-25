local core = require("ascendance.core")
local kit = require("ascendance.kit")
local weapon = require("ascendance.player.wpcommon.weapon")
local motions = require("ascendance.motions")
local fx = require("ascendance.fx")
local sound = require("ascendance.sound")
local rail = {}

local API = core.api {
    shoot = { "app.Wp12_Pack_Export", "table_33fc2e70_4d45_4ed0_a791_dc16cc41c1eb(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    shoot_alt = { "app.Wp12_Pack_Export", "table_f9218a46_7e74_4f6d_9ba3_822034a1d03b(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    load = { "app.Wp12Sub_Pack_Export", "table_c7ad8fc9_f431_4bb4_9500_e4052072d911(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    lack_sub = { "app.Wp12Sub_Export", "table_c02eb754_8533_f132_5fd8_226029ab0480(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    aim_end = { "app.Wp12Sub_Pack_Export", "table_0841cf15_c7aa_4a58_8fa4_8f16820570a7(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    walk = { "app.Wp12_Pack_Export", "table_afa0c179_5f0a_40d6_8875_11adef8669a5(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    follow = { "app.Wp12_Pack_Export", "table_85ee968d_e3a5_47c8_b46e_efed9920bff0(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    fall = { "app.WpCommon_Pack_Export", "table_870075a0_70fd_4755_81c4_b7b4ea29862e(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    high = { "app.WpCommon_Pack_Export", "table_a38e6943_3e4d_44cb_9bfd_bba3cdd22975(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    owner = { "app.cPlayerBTableCommandWork", "get_Character()" },
    execute = { "app.cPlayerBTableCommandWork", "get_ExecuteMode()" },
    commands = { "app.cPlayerBTableCommandWork", "get_CommandResult()" },
    keep = { "app.cPlayerCommandResult", "checkKeepCommand(System.Int32)" },
    on = { "ace.Bitset", "isOn(System.Int32)" },
    set = { "ace.Bitset", "set(System.Int32, System.Boolean)" },
    power = { "app.btable.PlCommand.cWp12ShootPowerBulletJudge",
        "judge(app.cPlayerBTableCommandWork, app.btable.PlCommand.cOptionArg)" },
    enter = { "app.Wp12SubAction.cLackOfEnergy", "doEnter()" },
    tick = { "app.Wp12SubAction.cLackOfEnergy", "doUpdate()" },
    update = { "app.WpCommonSubAction.c2LayerSingleMotionSubActionBase", "doUpdate()" },
    hunter = { "app.cHunterActionBase", "get_Chara()" },
    next = { "ace.cActionController", "get_NextActionID()" },
    motion = { "app.cHunterActionBase", "get_CharaMot()" },
    upper = { "app.HunterCharacter.cMotionSupporter", "get_Sub0BasicMotionSeq()" },
    reload = { "app.motion_track.HunterBasic", "get_ReloadTrg()" },
    phase = { "app.motion_track.HunterBasic", "get_MotionPhase()" },
    action = { "app.motion_track.HunterBasic", "get_ActionTrg1()" },
    filter = { "app.HunterCharacter", "get_MotFilterWorldBlend()" },
    blend = { "app.mcHunterMotFilterWorldBlend", "requestActive(app.HunterDef.MOT_WORLD_BLEND_LAYER, app.cMotionWorldBlendFilterParam)" },
    gun = { "app.HunterCharacter", "get_Weapon()" },
    state = { "app.Weapon", "requestAccessoryState(System.Guid, System.Guid, System.UInt32)" },
    release = { "app.cHunterWp12Handling", "requestEnergyPartsState(app.Wp12Def.ENERGY_PARTS_STATE, System.Boolean)" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    valid = { "via.GameObject", "get_Valid()" },
    visible = { "via.render.Mesh", "setPartsEnable(System.UInt64, System.Boolean)" },
    over = { "via.motion.TreeLayer", "get_StateEndOfMotion()" },
    joint = { "via.Transform", "getJointByName(System.String)" },
    hash = { "via.Transform", "getJointByHash(System.UInt32)" },
    joint_valid = { "via.Joint", "get_Valid()" },
    position = { "via.Joint", "get_Position()" },
    move = { "via.Joint", "set_Position(via.vec3)" },
    command = { "app.HunterCharacter", "onHunterBTableCommandFlag(app.HunterDef.BTABLE_COMMAND_FLAG)" },
    status = { "app.HunterCharacter", "onHunterStatusFlag(app.HunterDef.STATUS_FLAG)" },
    blocked = { "app.HunterCharacter", "checkWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    riding = { "app.HunterCharacter", "get_IsPorterRiding()" },
    target = { "app.cHunterActionArg", "get_StartShootTargetPos()" },
    aimed = { "app.cHunterActionArg", "get_IsAimAttack()" },
    speed = { "app.cHunterSkill", "getSkillConcentrationGaugeUpRate()" },
    parts = { "app.cHunterWp12Handling", "get_EnergyParts()" },
    info = { "app.cHunterWp12Handling", "get_EnergyBulletInfo()" },
    lack = { "app.cHunterWp12Handling", "get_RequestLackOfEnergyAction()" },
    energy = { "app.Wp12Def.cEnergyBulletInfo", "get_CurrentEnergy()" },
    using = { "app.Wp12Def.cEnergyBulletInfo", "get_UsingEnergy()" },
    debit = { "app.Wp12Def.cEnergyBulletInfo", "subEnergy(System.Single)" },
}

local normal = core.enum("app.HunterDef.BTABLE_EXECUTE_MODE", "NORMAL")
local trigger = core.enum("app.PlayerCommand.TYPE", "KEEP_ATTACK_SP")
local press = core.enum("app.PlayerCommand.TYPE", "ATTACK_SP")
local aim = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "WP_AIM_SUB_ACTION")
local disable = core.enum("app.WeaponDef.CONTINUE_FLAG", "WPGUN_DISABLE_SHOOT")
local keep = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP12_KEEP_USING_ENERGY")
local range = core.enum("app.WeaponDef.CONTINUE_FLAG", "WPGUN_KEEP_AIM_RANGE")
local armor = core.enum("app.HunterDef.STATUS_FLAG", "SUPER_ARMOR")
local vibration = core.enum("app.Wp12PadVibaration", "Wp12_Charge")
local sub = core.enum("app.AppActionDef.LAYER", "SUB")
local carrier = core.enum("app.Wp12SubAction.SetID", "LACK_OF_ENERGY")
local ended = core.enum("ace.ActionDef.UPDATE_RESULT", "END")
local first = core.enum("app.HunterDef.ACTION_PHASE", "PHASE_1")
local second = core.enum("app.HunterDef.ACTION_PHASE", "PHASE_2")
local blend = core.enum("app.HunterDef.MOT_WORLD_BLEND_LAYER", "SUB_0")
local hand = core.enum("app.HunterDef.JointHash", "WpSubHandL")
local root = core.enum("app.accessory.Def.Wp12AccessoryList.JointConst", "Root")
local use_end = core.enum("app.Wp12Def.ENERGY_PARTS_STATE", "USE_END")
local empty = core.enum("app.Wp12Def.ENERGY_PARTS_STATE", "USE_END_EMPTY")
local guid = sdk.find_type_definition("System.Guid")
local action_id = sdk.find_type_definition("ace.ACTION_ID")
local update = sdk.find_type_definition("app.WpCommonSubAction.c2LayerSingleMotionSubActionBase"):get_method(API.update)
local perfect = kit.set("cGuardReaction_Tech", "cGuardReaction_TechMiddle", "cBlockFinish")
local sheathe = kit.set("cWpOff", "cWpMoveOff", "cWpFlyOff")
local shots = { 16, 17, 17, 18, 18, 18 } -- cEnergyRailGunShot.doEnter, 0xf7c38e0

-- Wp12Basic._DisableShootRailGun on wp12_00 and wpEX12_00.
local all = math.huge

local blocked = {
    [20] = {
        [60] = 58, [61] = 58, [62] = 58, [63] = 58, [64] = all, [65] = all, [66] = all,
        [67] = 22, [68] = 17, [69] = 41, [70] = 41, [71] = 41, [72] = 41,
        [77] = 54, [78] = 54, [79] = 54, [80] = 54, [90] = 14, [91] = 14, [93] = 6,
        [94] = 38, [95] = 34, [96] = 36, [97] = 53, [98] = 77, [99] = 49, [100] = all,
        [101] = 74, [102] = all, [103] = all, [104] = 19, [105] = all, [106] = 19,
        [107] = 36, [108] = 53, [109] = 77, [112] = all, [120] = 28, [121] = 88,
        [122] = 68, [123] = 118, [124] = 41, [125] = all, [126] = all, [129] = 68,
        [130] = all, [131] = all, [132] = all, [133] = 197, [134] = all, [135] = all,
        [136] = all, [137] = all, [450] = 79, [451] = 79, [452] = 66,
    },
    [520] = {
        [5] = 30, [6] = 30, [7] = 30, [8] = 30, [25] = 79, [26] = 79,
        [27] = 79, [28] = 79, [29] = 79, [90] = 197,
    },
}

local function locked(layer)
    local bank = layer and blocked[layer:call(core.API.layer_bank)]
    local frame = bank and bank[layer:call(core.API.layer_motion)]
    return frame and layer:call(core.API.layer_frame) < frame
end

-- Wp12AccessoryList.EnergyPartsState (0xdff5420), weapon holder 0.
local function id(a, b, c, d)
    local value = ValueType.new(guid)
    value:write_dword(0, a)
    value:write_dword(4, b)
    value:write_dword(8, c)
    value:write_dword(12, d)
    return value
end

local states = {
    id(0x654e4973, 0x48ddffb8, 0xfa2b768b, 0x8f0449c6),
    id(0xf6b72d0b, 0x42db0bd2, 0x58b6e3ba, 0xd8687744),
    id(0x0a9e40e3, 0x4757d909, 0xfbe01bb0, 0xdfcc151c),
    id(0x99cd4dce, 0x40d7b687, 0xe9a88bb1, 0x5e185488),
}

local discharge = id(0x74de9720, 0x4bef9143, 0xf5aec69b, 0x04d4a7e2)
local cancel_parts = id(0xd63b15f9, 0x47602075, 0xc929f084, 0xd13fe1db)

local function part_state(wp, p, state)
    local gun = p.hunter:call(API.gun)
    if gun then
        gun:call(API.state, state, root, 0)
        wp.rail_parts = { gun = gun, handling = p.handling, state = state }
    end
end

local function cancel(wp, p)
    local parts = wp.rail_parts
    wp.rail_parts = nil

    if parts and p and core.same(parts.handling, p.handling) and core.same(parts.gun, p.hunter:call(API.gun)) then
        parts.gun:call(API.state, cancel_parts, root, 0)
    end
end

local function visible(state, index, on)
    if state.object and state.object:call(API.valid) then
        local mesh = state.object:call(API.component, sdk.typeof("via.render.Mesh"))
        if mesh then
            mesh:call(API.visible, index, on)
        end
    end
end

-- cEnergyRailGunModeChangeBase (0xd5e4e0) and mcHunterLatePosAdjust (0x56d7f40).
local function bins(p, state, track)
    local filter = p.hunter:call(API.filter)
    if filter then
        filter:call(API.blend, blend, nil)
    end

    local object = p.handling:call(API.parts)
    if not object or not object:call(API.valid) then
        return
    end

    state.object = object
    local phase = track:call(API.phase)
    if phase == first then
        visible(state, state.bin, false)
    elseif phase == second then
        visible(state, state.bin, true)

        if not state.joint then
            state.joint = object:call(core.API.object_transform):call(API.joint, state.ending and "Red_Bin" or "Blue_Bin")
            state.hand = p.hunter:call(core.API.character_object):call(core.API.object_transform):call(API.hash, hand)
        end
    else
        state.joint = nil
    end

    if track:call(API.action) then
        visible(state, state.other, false)
    end
end

-- updateEnergyParts (0x292440). The odd-numbered motions loop after each level's start.
local function after(wp, p)
    local state = wp.rail_sub
    if state and state.joint and state.hand and state.joint:call(API.joint_valid) and state.hand:call(API.joint_valid) then
        state.joint:call(API.move, state.hand:call(API.position))
    end

    local parts = wp.rail_parts
    if not parts or not core.same(parts.handling, p.handling) then
        return
    end

    local object = p.handling:call(API.parts)
    local motion = object and object:call(API.valid) and object:call(API.component, sdk.typeof("via.motion.Motion"))
    local layer = motion and motion:call(core.API.layer, 0)
    if not layer or not layer:call(API.over) then
        return
    end

    local current = layer:call(core.API.layer_motion)

    if parts.state == discharge then
        if current == 45 then
            wp.rail_parts = nil
            local left = p.handling:call(API.info):call(API.energy)
            p.handling:call(API.release, left < wp.data.param.EnergyRailGunChargeData.EnergyCost[1] and empty or use_end, true)
        end
    elseif current >= 30 and current <= 36 and current % 2 == 0 then
        layer:call(core.API.change_motion, 0, current + 1, 0.0)
    end
end

local function effect(p, entry, value)
    local object = p.handling:call(API.parts)
    local hunter = p.hunter:call(core.API.character_object)
    if object and entry and hunter then
        local handle = fx.play {
            creator = hunter,
            parent = object:call(core.API.object_transform),
            path = entry.path,
            group = entry.group,
            filter_group = true,
            externs = entry.externs,
            values = { Charge = value },
            kind = "weapon",
        }

        if handle and entry.sound then
            sound.trigger(p.hunter, entry.sound)
        end

        return handle
    end
end

local function stop(wp, p)
    local r = wp.rail
    if r and r.loop then
        fx.stop(r.loop)

        if p and core.same(p.handling, r.handling) then
            sound.trigger(p.hunter, wp.data.effects.ADD_RAILGUN_CHARGE_PARTS.stop)
        end

        r.loop = nil
    end
end

local function level_up(wp, p, r)
    r.level = r.paid + r.guard
    r.enhanced = r.level >= 4

    if r.level >= 2 then
        part_state(wp, p, states[r.level])
    end

    core.vibrate(vibration)
    effect(p, wp.data.effects.ADD_RAILGUN_CHARGE_LV_UP, math.min(1, r.level * 0.25))
end

-- cEnergyBulletInfo.getRailGunChargeEffectExternValue (0x2e72c0).
local function progress(r, costs)
    local level = r.level

    if r.cost <= 0 then
        return 0
    elseif level == 0 then
        return r.cost * 0.025
    elseif level >= 4 then
        return 1
    end

    local cost = r.cost + (r.guard > 0 and costs[r.guard + 1] or 0)
    local from = costs[level + 1]
    return math.min(1, (level + (cost - from) / (costs[level + 2] - from)) * 0.25)
end

-- chargeEnergyRailGun (0x2e6f10), increaseUsingRailGunEnergy (0x2e74c0).
local function charge(wp, p, r)
    p.hunter:call(API.status, armor)
    local param = wp.data.param.EnergyRailGunChargeData
    local costs = param.EnergyCost
    local value = progress(r, costs)

    if r.loop then
        fx.set_value(r.loop, "Charge", value)
    else
        r.loop = effect(p, wp.data.effects.ADD_RAILGUN_CHARGE_PARTS, value)
    end

    local cap = costs[(r.guard > 0 and 4 or 3) - r.guard + 1]
    if r.cost >= cap then
        return
    end

    local info = p.handling:call(API.info)
    local skill = p.hunter:call(core.API.skill)
    local rate = skill and skill:call(API.speed) or 1.0
    local cost = math.min(cap, info:call(API.energy) - info:call(API.using), r.cost + param.Charge * (p.seconds or 0) * rate)
    if cost > r.cost then
        r.cost = cost

        if cost >= costs[r.paid + 2] then
            r.paid = r.paid + 1
            level_up(wp, p, r)
        end
    end
end

local function finish_sub(wp, p)
    local state = wp.rail_sub
    if state and state.action then
        visible(state, state.other, false)
    end

    weapon.restore(state)
    wp.rail_sub = nil

    if wp.rail and wp.rail.loading then
        cancel(wp, p)
        wp.rail = nil
    end
end

local function request_sub(wp, p, ending)
    local previous = wp.rail_sub
    if previous and (ending or not previous.ending or not previous.action) then
        return false
    end

    if not p.hunter:call(core.API.request, sub, carrier, ending or previous ~= nil) then
        return false
    end

    if previous then
        finish_sub(wp, p)
    end

    wp.rail_sub = { hunter = p.hunter, ending = ending, born = kit.frame, changes = {} }
    return true
end

local function start_sub(wp, p, state, action)
    state.action = action
    state.bin, state.other = state.ending and 5 or 4, state.ending and 4 or 5
    wp.replace(state, action, "_UpperMotionGrpSetID", state.ending and 0x214105b3e9388f or 0x21481aedb36c8b)
    wp.replace(state, action, "_BodyMotionGrpSetID", state.ending and 0x214c49251efc59 or 0x214690b6e6d90e)

    if not state.ending then
        part_state(wp, p, states[1])
    end
end

-- Both rail sub actions use the two-layer player without cLackOfEnergy's guard and mode changes.
local function update_sub(wp, p, state)
    p.hunter:call(API.command, aim)
    local action = state.action
    local track = action:call(API.motion):call(API.upper)
    local r = wp.rail
    if not state.ending and r and r.loading and track:call(API.reload) then
        r.loading, r.charging = false, true
        level_up(wp, p, r)
    end

    bins(p, state, track)
    return update:call(action)
end

local function available(wp, p)
    return p.drawn and not p.hurt and not p.halt and p.handling:call(wp.api.energy)
        and not p.hunter:call(API.riding) and wp.rail_enabled(p)
end

local function route(wp, p, args, method)
    local work = sdk.to_managed_object(args[3])
    if work:call(API.execute) ~= normal or not core.same(work:call(API.owner), p.hunter) or not available(wp, p) then
        return
    end

    -- cEnergyRailGunShot (0x6121b4) and cEnergyRailGunStart (0x667d09) use different follow-ups from the carriers.
    if method == API.walk or method == API.fall then
        local next_row = method == API.walk and API.follow or API.high
        return sdk.to_managed_object(args[2]):call(next_row, work, sdk.to_managed_object(args[4])) and 1 or 0
    elseif method == API.lack_sub then
        local pack = sdk.to_managed_object(args[2]):get_field("_ImportTable_3")
        return pack:call(API.aim_end, work, sdk.to_managed_object(args[4])) and 1 or 0
    end

    local result = work:call(API.commands)
    local r = wp.rail

    -- Wp12Sub_Pack 0x668cad reads Cancel. cWpGunShootJudge 0x8d3d09 reads Keep on release.
    if method == API.load then
        if not r and (p.handling:call(API.lack) or p.handling:call(API.info):call(API.energy) <= 0) then
            return
        end

        if not r and result:get_field("_CommandResultCancel"):call(API.on, trigger) and request_sub(wp, p, false) then
            wp.rail = {
                handling = p.handling,
                loading = true,
                charging = false,
                paid = 0,
                guard = 0,
                level = 0,
                cost = 0,
                enhanced = false,
            }

            return 1
        end
    elseif r and r.charging and not wp.pending and r.cost >= wp.data.param.EnergyRailGunChargeData.EnergyCost[1]
        and not p.hunter:call(API.blocked, disable)
        and (not result:call(API.keep, trigger) and not locked(p.layer) and not locked(motions.sub_layer(p, 0))
            or result:get_field("_CommandResultCancel"):call(API.on, press)) then
        return wp.start(core.look(p), "cEnergyRailGunShot", "aim attack slinger walk", { motion = shots[r.level + 1] }) and 1 or 0
    end

    return 0
end

function rail.enter(wp, p, s, old)
    if sheathe[s.class] and (wp.rail or wp.rail_parts) then
        rail.reset(wp, p)
        return
    end

    local r = wp.rail
    if not r then
        return
    end

    if s.name == "cEnergyRailGunShot" then
        r.charging = false
        stop(wp, p)
        local arg = wp.arg(p)
        local start = not arg:call(API.aimed) and arg:call(API.target)
        s.target = start and start:get_field("_HasValue") and start:get_field("_Value") or arg:call(wp.api.target)
    elseif old and old.name == "cEnergyRailGunShot" and not r.charging and not r.loading then
        cancel(wp, p)
        wp.rail = nil
    elseif r.charging and perfect[s.class] and r.level < 4 then
        r.guard = r.guard + 1
        level_up(wp, p, r)
    end
end

local function current(p, state)
    local controller = state and p and core.same(p.hunter, state.hunter) and p.hunter:call(core.API.sub_controller)
    return controller and state.action and core.same(state.action, controller:call(core.API.action_object))
end

function rail.reset(wp, p)
    local state = wp.rail_sub
    if current(p, state) then
        local next_id = p.hunter:call(core.API.sub_controller):call(API.next)
        local base = p.hunter:call(core.API.base_controller):call(core.API.action_object)
        if base and (not next_id or sdk.get_native_field(next_id, action_id, "_Category") < 0
            or sdk.get_native_field(next_id, action_id, "_Index") < 0) then
            core.request_root(p.hunter, base)
        end
    end

    finish_sub(wp, p)
    cancel(wp, p)
    stop(wp, p)
    wp.rail = nil
end

function rail.step(wp, p, s)
    local state = wp.rail_sub
    if state and (state.action and not current(p, state) or not state.action and kit.frame > state.born) then
        finish_sub(wp, p)
    end

    local r = wp.rail
    local shooting = s.name == "cEnergyRailGunShot"
    if not (r or wp.rail_sub or wp.rail_parts or shooting) then
        return
    end

    if not available(wp, p) or r and not core.same(p.handling, r.handling) then
        rail.reset(wp, p)
        return
    end

    if r and r.charging then
        charge(wp, p, r)
    end

    if shooting then
        p.hunter:call(wp.api.flag, keep)
        p.hunter:call(wp.api.flag, range)

        if p.bank == wp.data.bank and p.motion_id == s.motion then
            if r and not s.fired and wp.fired(p, s, "ShootTrg") then
                s.fired = true
                wp.rail_fire(p, s.target, r.level)
                p.handling:call(API.info):call(API.debit, r.cost)
                wp.rail = nil
                part_state(wp, p, discharge)
            end

            local _, cancel = wp.tracks(p)
            if not s.ending and kit.in_window(cancel, "SUB_CHANGE_RED_BIN", p.frame) then
                s.ending = request_sub(wp, p, true)
            end
        end
    end
end

-- The beta's power shot judge (0x1079b89) omits the base game's trigger check at 0x7f98fba.
local function allow_power(wp, p, work)
    if work and core.same(work:call(API.owner), p.hunter) and available(wp, p) then
        local keep = work:call(API.commands):get_field("_CommandResultKeep")
        if keep:call(API.on, trigger) then
            keep:call(API.set, trigger, false)
            thread.get_hook_storage().rail_keep = keep
        end
    end
end

function rail.install(wp)
    function wp.after(p)
        after(wp, p)
    end

    sdk.hook(sdk.find_type_definition("app.btable.PlCommand.cWp12ShootPowerBulletJudge"):get_method(API.power), function(args)
        local p = wp.ready and wp.player()
        if p then
            core.guard("Wyvernrail power shot", allow_power, wp, p, sdk.to_managed_object(args[3]))
        end
    end, function(result)

        local keep = thread.get_hook_storage().rail_keep
        if keep then
            keep:call(API.set, trigger, true)
        end

        return result
    end)

    -- The base game's idle handler requests PartsOn every frame (0x56034b3).
    sdk.hook(sdk.find_type_definition("app.Weapon"):get_method(API.state), function(args)
        local parts = wp.rail_parts
        if parts and core.same(parts.gun, sdk.to_managed_object(args[2]))
            and sdk.get_native_field(args[3], guid, "mData1") == 0x3a203687 then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    local function watch(owner, method)
        sdk.hook(owner:get_method(method), function(args)
            if method == API.walk or method == API.fall then
                if not wp.state or wp.state.name ~= "cEnergyRailGunShot" then
                    return
                end
            elseif method == API.lack_sub and (not wp.rail_sub or wp.rail_sub.ending or not wp.rail_sub.action) then
                return
            end

            local p = wp.ready and wp.player()
            if p then
                local result = core.guard("Wyvernrail command", route, wp, p, args, method)
                if result then
                    thread.get_hook_storage().result = result
                    return sdk.PreHookResult.SKIP_ORIGINAL
                end
            end
        end, function(retval)

            local result = thread.get_hook_storage().result
            return result and sdk.to_ptr(result) or retval
        end)
    end

    local base = sdk.find_type_definition("app.Wp12_Pack_Export")
    watch(base, API.shoot)
    watch(base, API.shoot_alt)
    watch(base, API.walk)
    watch(sdk.find_type_definition("app.WpCommon_Pack_Export"), API.fall)
    watch(sdk.find_type_definition("app.Wp12Sub_Pack_Export"), API.load)
    watch(sdk.find_type_definition("app.Wp12Sub_Export"), API.lack_sub)

    local lack = sdk.find_type_definition("app.Wp12SubAction.cLackOfEnergy")
    sdk.hook(lack:get_method(API.enter), function(args)
        local state = wp.rail_sub
        local p = state and wp.player()
        if p then
            local action = sdk.to_managed_object(args[2])
            if core.same(action:call(API.hunter), state.hunter) then
                if state.action then
                    finish_sub(wp, p)
                else
                    core.guard("Wyvernrail load", start_sub, wp, p, state, action)
                end
            end
        end
    end)

    sdk.hook(lack:get_method(API.tick), function(args)
        local state = wp.rail_sub
        local p = state and wp.player()
        if p and core.same(state.action, sdk.to_managed_object(args[2])) then
            thread.get_hook_storage().result = core.guard("Wyvernrail sub action", update_sub, wp, p, state) or ended
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(retval)

        local result = thread.get_hook_storage().result
        return result and sdk.to_ptr(result) or retval
    end)
end

return rail
