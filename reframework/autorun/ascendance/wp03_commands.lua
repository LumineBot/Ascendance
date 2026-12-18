local core = require("ascendance.core")
local motions = require("ascendance.motions")
local kit = require("ascendance.kit")
local data = require("ascendance.data.wp03")
local base = require("ascendance.wp03_base")
local actions = require("ascendance.wp03_actions")

local commands = {}

local wp03 = base.weapon
local parts = wp03.parts
local TACHI = wp03.type
local WP = base.API

local API = core.api {
    renki = { "app.cHunterWp03Handling", "checkRenkiEnough(app.Wp03Def.KIJIN_ACTION_TYPE)" },
    request = { "app.btable.PlCommand.cRequestAction",
        "success(app.cPlayerBTableCommandWork, app.btable.PlCommand.cRequestActionArg)" },
    press_check = { "app.btable.PlCommand.cWp03AttackSPInputTypeCheck",
        "executeNormal(app.cPlayerBTableCommandWork, app.btable.PlCommand.cWp03AttackSPInputTypeArg)" },
    request_full = { "app.btable.PlCommand.cRequestActionFull",
        "success(app.cPlayerBTableCommandWork, app.btable.PlCommand.cRequestActionFullArg)" },
    cancel = { "app.HunterCharacter", "checkCancelMotion(app.ACTION_CANCEL_INDEX, System.Boolean)" },
    pre_cancel = { "app.HunterCharacter", "checkPreCancelMotion(app.ACTION_CANCEL_INDEX)" },
    table_flag = { "app.HunterCharacter", "checkHunterBTableCommandFlag(app.HunterDef.BTABLE_COMMAND_FLAG)" },
    hunter_status = { "app.HunterCharacter", "get_HunterStatus()" },
    down_time = { "app.cHunterStatus", "get_DurationActionTimer()" },
    hunter_motion = { "app.HunterCharacter", "get_HunterMot()" },
    base_seq = { "app.HunterCharacter.cMotionSupporter", "get_BaseBasicMotionSeq()" },
    seq_phase = { "app.motion_track.HunterBasic", "get_ActionPhase()" },
    dodge_judge = { "app.btable.PlCommand.cDodgeTypeJudge",
        "judge(app.cPlayerBTableCommandWork, app.btable.PlCommand.cOptionArg)" },
    combat_enemies = { "app.HunterCharacter", "get_CombatEnemyList()" },
    enemy_count = { "System.Collections.Generic.List`1<app.TARGET_ACCESS_KEY>", "get_Count()" },
    fall_check = { "app.btable.PlCommand.cNoGroundHighToRequestAction",
        "executeCheck(app.cPlayerBTableCommandWork, app.btable.PlCommand.cRequestActionArg)" },
}

local ROUND = core.enum("app.Wp03Def.KIJIN_ACTION_TYPE", "KIJIN_SLASH_ROUND")
local SHORT_PRESS = core.enum("app.btable.PlCommand.cWp03AttackSPInputTypeCheck.INPUT_TYPE", "SHORT")
local PHASE_1 = core.enum("app.HunterDef.ACTION_PHASE", "PHASE_1")
local PHASE_3 = core.enum("app.HunterDef.ACTION_PHASE", "PHASE_3")
local FROM_BACK = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "SMASH_SMALL_STAND_FROM_BACK")
local DOWN_SLOT = core.enum("app.motion_track.WpCancelBase.COMMON", "DOWN_TO_ATTACK")

-- moves without a fall row in the beta's command table, on carriers that have one
local NO_FALL = kit.set("renzoku", "renzoku_finish", "down_sheathe")

-- Step of the Crimson Slash combo, and the Spirit attack after each step with the gauge check of its row
local SLASH_STEP = { cSlash1NoCombo = 1, cSlash1 = 1, cSlash2 = 2, cSlash3 = 3 }

local NEXT_BLADE = {
    { "cKijinSlash2", core.enum("app.Wp03Def.KIJIN_ACTION_TYPE", "KIJIN_SLASH_2") },
    { "cKijinSlash3", core.enum("app.Wp03Def.KIJIN_ACTION_TYPE", "KIJIN_SLASH_3") },
    { "cKijinSlashRound", ROUND },
}

-- Crimson Slash after the landing of a jumping Spirit attack at red
local LANDING_SLASH = {
    cKijinJumpSlash1Land = { "cSlash2" },
    cKijinJumpSlash2Land = { "cSlash3" },
    cKijinJumpSlash3Land = { "cSlash3" },
}

-- Whetstone follow-ups in table_7329c114. ATTACK_01_DELAY shares the Double Slash button.
local WHETSTONE = {
    { "ATTACK_SP_00", "cKijinStub", "cKijinStub", hides = kit.set("ATTACK_SP", "ATTACK_00") },
    { "AIM_SP_B", "cWeakHitStart", "cWeakHitStart" },
    { "ATTACK_00_01", "cBackSlash", "step", hides = kit.set("ATTACK_00", "ATTACK_01_DELAY") },
    { "ATTACK_00", "cSlash1NoCombo", "cSlash1NoCombo" },
    { "ATTACK_01_DELAY", "cStub", "cStub" },
    { "ATTACK_SP", "cKijinSlash1NoCombo", "cKijinSlash1" },
}

-- After a stealth attack the beta's table (table_4315dff1) has the attacks before dodging, sheathing and moving, the base
-- game's has them last.
local STEALTH_ACTIONS = table.pack("cStealthAttack", "cStealthJumpAttack")

local STEALTH = {
    { command = "AIM_SP_B", attack = "cWeakHitStart" },
    { command = "ATTACK_SP_01", attack = "cMikiriSlash" },
    { command = "ATTACK_SP_00", attack = "cKijinStub" },
    { command = "ATTACK_SP_02", attack = "cIaiWpOff" },
    { command = "ATTACK_00", attack = "cSlash1" },
    { command = "ATTACK_01", attack = "cUSlash" },
    { command = "ATTACK_00_01", attack = "step" },
}

for _, row in ipairs(STEALTH) do
    row.id = core.enum("app.PlayerCommand.TYPE", row.command)
end

local AFTER_ATTACKS = kit.set("cDodge", "cDodgeFront", "cDodgeBack", "cDodgeLeft", "cDodgeRight", "cWpOff", "cWpMoveOff",
    "cSlingerShoot", "cUseItemToishi", "cMove", "cAimWalk", "cIdle")

local BELOW_KNOCKDOWN = { cDownFaceDownToMove = "fall sheathe slinger whetstone step walk",
    cDownFaceUpToMove = "fall sheathe slinger whetstone step walk", cDownFaceDownStandUp = "walk",
    cDownFaceUpStandUp = "walk" }

-- Hold time for a long press of ATTACK_SP (Wp03ActionParam._KijinChargePressTime).
function wp03.press_time(p)
    local ok, value = pcall(function()
        local param = p.handling:get_field("_ActionParam")
        return param:get_type_definition():is_a("app.user_data.Wp03ActionParam")
            and param:get_field("_KijinChargePressTime")
    end)

    return ok and type(value) == "number" and value or 0.6
end

local function other_press(p)
    return core.command(p, "ATTACK_SP_00") or core.command(p, "ATTACK_SP_01") or core.command(p, "ATTACK_SP_00_01")
        or core.command(p, "ATTACK_SP_02")
end

-- "long" or "short" press of ATTACK_SP, from the motion's PHASE_3 on (cWp03AttackSPInputTypeCheck, beta 0xc4a0b0). `s`
-- is wp03.press of the frame before, so a frame that does not ask starts it over.
function commands.press_kind(p, s, phase)
    s = s or { time = 0.0 }
    wp03.press = s
    local held, pressed = core.keep(p, "KEEP_ATTACK_SP"), core.command(p, "ATTACK_SP")
    s.released = s.released or not held
    -- Both rows run the same timer, so it counts twice a frame. Table rows do not count the hunter's time (beta 0xc4a33f).
    local step = held and 2 * p.clock or 0.0

    if phase == "PHASE_1" then
        s.other, s.down = false, held and s.released
        s.time = held and s.time + step or 0.0
        return nil
    end

    if phase == "PHASE_2" or phase == "PHASE_5" then
        if other_press(p) then
            s.other, s.time = true, 0.0
        elseif pressed and s.released and not s.other then
            s.down = true
        end

        s.time = s.down and held and s.time + step or 0.0
        return nil
    end

    if not held then
        s.time = 0.0
    end

    if s.time > wp03.press_time(p) and not s.other then
        return "long"
    end

    if s.down and not held then
        return "short"
    end

    s.time, s.down = s.time + step, s.down or pressed
end

-- The base game takes a press in PHASE_3 as short at once, the beta waits for the release or the hold time (0xc4a317).
-- Returns the check if a short press has to wait.
local function late_press(args)
    local p = core.player
    if not p or p.weapon ~= TACHI or kit.not_ours(p, args[3]) then
        return nil
    end

    local arg = sdk.to_managed_object(args[4])
    local short = arg:get_type_definition():is_a("app.btable.PlCommand.cWp03AttackSPInputTypeArg")
        and arg:get_field("_EditArg"):get_field("_Value") == SHORT_PRESS

    return short and core.keep(p, "KEEP_ATTACK_SP") and sdk.to_managed_object(args[2]) or nil
end

-- attack: { action, gauge check of its row }
local function request_attack(p, attack)
    local action, kind = data.actions[attack[1]], attack[2]
    if action and (not kind or (API.renki and p.handling:call(API.renki, kind) == true)) then
        core.request_action(p.hunter, action[1], action[2])
    end
end

function commands.request_round(p)
    request_attack(p, NEXT_BLADE[3])
end

-- Both attack buttons in Focus Mode: the stick against where the camera looks (cWp03MoveKijinSlashDirTypeJudge, beta
-- 0x76bda50)
local function step_slash(p)
    local param = p.handling:get_field("_ActionParam")
    local sight = p.hunter:get_field("<SightController>k__BackingField")
    local way = kit.aiming(p) and kit.stick_dir(p)
    local angle = way and sight:get_type_definition():is_a("app.cHunterSightController")
        and kit.angle_to(p, way, sight:get_field("_CameraLookAtDir"))

    if angle and param:get_type_definition():is_a("app.user_data.Wp03ActionParam")
        and math.abs(angle) > param:get_field("_MoveSlashMinHorizontalInputDeg")
        and math.abs(angle) < param:get_field("_MoveSlashMaxHorizontalInputDeg") then
        return angle > 0 and "cLeftStepSlash" or "cRightStepSlash"
    end

    return "cBackSlash"
end

-- The windows are _PreAll_IgnoreMove and _All_IgnoreMove of 20/4.
function commands.whetstone_attack(p)
    local pre, open = parts.pre_open(p, nil, "All"), parts.open(p, nil, "All")
    local taken = {}

    for _, row in ipairs(WHETSTONE) do
        taken[row[1]] = parts.taken(p, row[1], pre, open)
    end

    for _, row in ipairs(WHETSTONE) do
        if taken[row[1]] or wp03.kept[row[1]] then
            for single in pairs(row.hides or {}) do
                taken[single], wp03.kept[single] = nil, nil
            end
        end
    end

    for _, row in ipairs(WHETSTONE) do
        if taken[row[1]] then
            local class = row[kit.aiming(p) and 3 or 2]
            local both = row[1] == "ATTACK_SP_00" and core.command(p, "ATTACK_SP_00_01")
            return not both and parts.ask_for(p, class == "step" and step_slash(p) or class)
        end
    end

    return false
end

-- Thrust and Rising Slash keep the step of the Crimson Slash they came from at red, also from one to the other.
function commands.follow_slashes(p, aura)
    if parts.on_action(p, "cStub", "cUSlash") then
        if wp03.slash_from then
            wp03.slash_step, wp03.slash_from = aura == base.RED and wp03.slash_from or nil, nil
        end

        return
    end

    wp03.slash_step, wp03.slash_from = nil, nil

    for class, step in pairs(SLASH_STEP) do
        if parts.on_action(p, class) then
            wp03.slash_from = step
        end
    end
end

-- The attack the beta's row asks for where the base game's asks for `class`
local function beta_attack(p, class)
    local red = WP.aura and p.handling:call(WP.aura) == base.RED

    if class == "cKijinSlash1" or class == "cKijinSlash1NoCombo" then
        local step = red and parts.on_action(p, "cSlash3") and 3
            or parts.on_action(p, "cStub", "cUSlash") and wp03.slash_step
        return step and NEXT_BLADE[step] or nil
    end

    if class == "cSlash1" and red then
        for landing, attack in pairs(LANDING_SLASH) do
            if parts.on_action(p, landing) then
                return attack
            end
        end
    end
end

-- True in the first action phase of the motion the game plays.
function commands.first_phase(p)
    local supporter = API.hunter_motion and p.hunter:call(API.hunter_motion)
    local seq = supporter and API.base_seq and supporter:call(API.base_seq)
    return seq ~= nil and API.seq_phase ~= nil and seq:call(API.seq_phase) == PHASE_1
end

local function classes_of(category)
    local classes = {}

    for class, id in pairs(data.actions) do
        if id[1] == category then
            classes[id[2]] = class
        end
    end

    return classes
end

-- Face up or face down per downed action, for the Special Sheathe from a knockdown. The beta's cEmShellWaterFlow is not
-- in the base game.
local FACE_DOWN = kit.set("cDamageSlipBack", "cLandSmashFront", "cLandSmashLeft", "cLandSmashRight",
    "cDownFaceDownToMove", "cSmashMiddleFrontToStandUp", "cSmashMiddleLeftToStandUp", "cSmashMiddleRightToStandUp",
    "cSmashWallCrashLandBack", "cLandSmashHyper")

local FACE_UP = kit.set("cDamageSlipFront", "cDamageSlipLeft", "cDamageSlipRight", "cLandSmashBack",
    "cDownFaceUpToMove", "cSmashMiddleBackToStandUp", "cSmashWallCrashLandFront", "cLandSmashUpper",
    "cLandSmashUpperReverse", "cDamageEx00Middle", "cDamageEx00LargeLand")

local FACE_BY_FLAG = kit.set("cSmashSmallLandFront", "cSmashSmallLandBack", "cSmashSmallLandLeft",
    "cSmashSmallLandRight", "cSlipPullLand")
local common_actions

local function down_face(p)
    common_actions = common_actions or classes_of(1)
    local class = common_actions[p.index]
    if not class then
        return nil
    end

    if FACE_DOWN[class] then
        return "down"
    end

    if FACE_UP[class] then
        return "up"
    end

    -- cDurationDamageEnd: the two slides have to be over
    local function slid()
        local status = API.hunter_status and API.down_time and p.hunter:call(API.hunter_status)
        return status ~= nil and (status:call(API.down_time) or 0) <= 0
    end

    if FACE_BY_FLAG[class] then
        return API.table_flag and FROM_BACK and p.hunter:call(API.table_flag, FROM_BACK) == true and "down" or "up"
    elseif class == "cSmashMiddleFaceDownSlideMove" then
        return slid() and (commands.first_phase(p) and "down" or "up") or nil
    elseif class == "cSmashMiddleFaceUpSlideMove" then
        return slid() and (commands.first_phase(p) and "up" or "down") or nil
    elseif class == "cDownFaceDownStandUp" then -- the stand-ups only in their first phase
        return commands.first_phase(p) and "down" or nil
    elseif class == "cDownFaceUpStandUp" then
        return commands.first_phase(p) and "up" or nil
    end
end

-- Checks the motion's _DOWN_TO_ATTACK cancel and pre-cancel windows. The cancel index is a copy of the game's Guard
-- one with another slot.
local down_index

local function down_window(p)
    if down_index == nil then
        down_index = false
        local owner = sdk.find_type_definition("app.motion_track.WpCancelBase")
        local guard = owner and owner:get_field("CancelIndex_Guard")
        guard = guard and guard:get_data(nil)
        local kind = sdk.find_type_definition("app.ACTION_CANCEL_INDEX")
        if guard and kind and DOWN_SLOT then
            local index = ValueType.new(kind)

            for at = 0, 0x14, 4 do
                index:write_dword(at, guard:read_dword(at))
            end

            index:set_field("_CancelIndex", DOWN_SLOT)
            down_index = index
        end
    end

    if not down_index or not API.cancel then
        return false, false
    end

    return p.hunter:call(API.cancel, down_index, false) == true,
        API.pre_cancel ~= nil and p.hunter:call(API.pre_cancel, down_index) == true
end

-- ATTACK_SP_02 starts the move in its window.
function commands.knockdown(p)
    local face = p.drawn and p.category == 1 and down_face(p)
    local open, pre = false, false

    if face then
        open, pre = down_window(p)
        -- the base game's copies of the common knockdown motions lack the window
        local _, cancel = base.tracks(p)
        local shared = data.knockdown_windows[p.bank]
        cancel = cancel or (shared and shared[p.motion_id])
        open = open or kit.in_window(cancel, "DOWN_TO_ATTACK", p.frame)
        pre = pre or kit.in_window(cancel, "PRE_DOWN_TO_ATTACK", p.frame)
    end

    if not parts.taken(p, "ATTACK_SP_02", pre, open) then
        return false
    end

    -- stick held backwards: use the motion that gets up toward the back
    local forward = WP.object and base.forward_of(p)
    local way = core.stick(p) and kit.input_dir(p)
    local back = way and forward and way:dot(forward) < 0
    return wp03.start(p, "down_sheathe", (face == "up" and 52 or 50) + (back and 1 or 0),
        { below = BELOW_KNOCKDOWN[common_actions[p.index]] or "dodge walk" })
end

-- The attack the beta's table would have taken in this frame after a stealth attack, or nil. `work`: the row's first
-- argument.
local press_row -- the base game's check of R2 (cWp03AttackSPInputTypeCheck)

local function stealth_attack(p, work)
    local on = kit.commands(work, true)

    for _, row in ipairs(STEALTH) do
        if on(row.id) and not (row.command == "ATTACK_SP_00" and core.command(p, "ATTACK_SP_00_01")) then
            return row.attack == "step" and step_slash(p) or row.attack
        end
    end

    local supporter = press_row and API.hunter_motion and p.hunter:call(API.hunter_motion)
    local seq = supporter and API.base_seq and API.seq_phase and supporter:call(API.base_seq)
    if not seq or seq:call(API.seq_phase) ~= PHASE_3 then
        return nil
    end

    local held = core.keep(p, "KEEP_ATTACK_SP")
    if held and press_row:get_field("_PressedTimer") > wp03.press_time(p)
        and press_row:get_field("_IsOncePressedOtherKey") ~= true then
        return "cKijinCharge"
    end

    return not held and press_row:get_field("_IsOncePressedR2") == true and "cKijinSlash1" or nil
end

-- Respect the beta's row order and substitute red-level follow-ups via beta_attack.
local weapon_actions

local function refuse(args, field)
    local host, p = wp03.host, core.player
    if not p or p.weapon ~= TACHI or kit.not_ours(p, args[3]) then
        return
    end

    weapon_actions = weapon_actions or classes_of(2)

    local ok, verdict = pcall(function()
        local category, index = core.optional_action(sdk.to_managed_object(args[4]):get_field(field))
        if category == nil then
            return nil
        end

        if parts.outranked(category, index) then
            return "refuse"
        end

        if not host and category == 1 and parts.on_action(p, table.unpack(STEALTH_ACTIONS)) then
            common_actions = common_actions or classes_of(1)
            local attack = AFTER_ATTACKS[common_actions[index]] and stealth_attack(p, args[3])
            return attack and { attack } or nil
        end

        local idle = data.actions.cIdle
        if host and idle and category == idle[1] and index == idle[2] then
            -- in the beta the end of the multislash goes to the finisher
            if host.applied and host.name == "renzoku" then
                return "finisher"
            end

            if not host.applied and host.name == "renzoku_finish" then
                return "refuse"
            end
        end

        if category ~= 2 then
            return nil
        end

        local class = weapon_actions[index]
        if not class then
            return nil
        end

        if class == "cKijinStub" and core.command(p, "ATTACK_SP_00_01") then
            return "refuse"
        end

        if not host then
            -- boosted red Foresight Whirl Slash: no ATTACK_SP to the Roundslash
            if class == "cKijinSlashRound" and wp03.red_short and parts.on_action(p, "cMikiriSlash") then
                return "refuse"
            end

            return beta_attack(p, class)
        end

        local verdict = "refuse"

        -- a move starts in this frame, and the table must not take the same buttons for the old or the new one
        if not host.applied or host.born == kit.frame then
            if class == host.carrier and not host.same then
                verdict = nil
            end
        elseif not host.move.allow or p.category ~= host.action[1] or p.index ~= host.action[2] then
            verdict = nil
        else
            local motion = host.bank == data.bank and data.motions[p.motion_id]
            local over = motion and not motion.loops and not host.move.loop and host.name ~= "renzoku"
                and not (host.move.next and host.move.next[p.motion_id]) and motions.over(p)
            -- in PHASE_2 of the sheathing moves ATTACK_SP is the Instant's, also where the normal slash's window is open
            local instant = host.move.sheathe and class:find("^cIaiKijinSlash") ~= nil
                and kit.phase_now(motion, p.frame) == "PHASE_2"

            if not instant and (over or host.move.allow[class]) then
                verdict = nil
            end
        end

        return verdict
    end)

    if not ok or not verdict then
        return
    end

    if verdict == "finisher" then
        local started = core.guard("multislash end", actions.finish_renzoku, p, p.frame)
        if not started then
            return
        end

        return sdk.PreHookResult.SKIP_ORIGINAL
    end

    if type(verdict) == "table" then
        request_attack(p, verdict)
    end

    return sdk.PreHookResult.SKIP_ORIGINAL
end

function commands.install()
    if API.press_check and SHORT_PRESS then
        local row = sdk.find_type_definition("app.btable.PlCommand.cWp03AttackSPInputTypeCheck")

        sdk.hook(row:get_method(API.press_check), function(args)
            thread.get_hook_storage().waiting = core.guard("late press", late_press, args)

            core.guard("stealth press", function()
                local p = core.player
                local known = press_row and press_row:get_address() == sdk.to_int64(args[2])

                if p and p.weapon == TACHI and not known and parts.on_action(p, table.unpack(STEALTH_ACTIONS))
                    and not kit.not_ours(p, args[3]) then
                    press_row = sdk.to_managed_object(args[2]):add_ref()
                end
            end)
        end, function(retval)

            local waiting = thread.get_hook_storage().waiting
            if not waiting or (sdk.to_int64(retval) & 0xFFFFFFFF) == 0 then
                return retval
            end

            waiting:set_field("_IsOncePressedR2", true)
            return sdk.to_ptr(0)
        end)
    end

    for key, field in pairs({ request = "_ActionID", request_full = "_BaseActionIDCache" }) do
        if API[key] then
            local owner = key == "request" and "app.btable.PlCommand.cRequestAction"
                or "app.btable.PlCommand.cRequestActionFull"
            sdk.hook(sdk.find_type_definition(owner):get_method(API[key]),
                function(args) return refuse(args, field) end, function(retval) return retval end)
        end
    end

    -- true if the row is run for the player's hunter during one of the moves in `names`
    local function in_move(args, names)
        local p, host = core.player, wp03.host
        return p ~= nil and p.weapon == TACHI and host ~= nil and names[host.name] == true
            and not kit.not_ours(p, args[3])
    end

    -- WP03_IAI (beta 0xe5c9b1) blocks the escape dodge in isEscapeDashCondition (0x237554).
    local function in_sheathe(args)
        local p, key = core.player, data.actions.cIaiWpOff
        return p ~= nil and p.weapon == TACHI and p.category == key[1] and p.index == key[2] and not kit.not_ours(p, args[3])
    end

    if API.dodge_judge and API.combat_enemies and API.enemy_count then
        -- The judge tries the escape dodge on each monster of this list, and with none it goes on to its other checks.
        sdk.hook(sdk.find_type_definition("app.btable.PlCommand.cDodgeTypeJudge"):get_method(API.dodge_judge),
            function(args)
                local list = in_sheathe(args) and core.player.hunter:call(API.combat_enemies)
                if list then
                    local saved = thread.get_hook_storage()
                    saved.enemies, saved.count = list, list:call(API.enemy_count)
                    list:set_field("_size", 0)
                end
            end, function(retval)

                local saved = thread.get_hook_storage()
                if saved.enemies then
                    saved.enemies:set_field("_size", saved.count)
                end

                return retval
            end)
    end

    if API.fall_check then
        local row = sdk.find_type_definition("app.btable.PlCommand.cNoGroundHighToRequestAction")

        -- Refusing the request instead would still end the table, and the dodge and sheathe rows come after this one.
        sdk.hook(row:get_method(API.fall_check), function(args)
            if in_move(args, NO_FALL) then
                thread.get_hook_storage().barred = true
            end
        end, function(retval)

            if wp03.host and thread.get_hook_storage().barred then
                return sdk.to_ptr(0)
            end

            return retval
        end)
    end
end

return commands
