local core = require("ascendance.core")
local boost = require("ascendance.boost")
local kit = require("ascendance.kit")
local data = require("ascendance.data.wp00")
local training_log = require("ascendance.data.common").training_log
local base = require("ascendance.wp00_base")

local guide = {}

local wp00 = base.weapon
local parts = wp00.parts
local WP = base.API

local API = core.api {
    action_info = { "app.HunterCharacter", "get_CurrentActionInfo()" },
    guide_id = { "app.HunterCharacter.cCurActionInfo", "get_ActionGuideID()" },
    combo_table = { "app.user_data.cActionGuideDataSetting",
        "get_ActionGuideData_Wp00Cobmo()" }, -- the typo is the game's
    weapon_flag = { "app.HunterCharacter", "checkWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    own_guide = { "app.cHunterBaseActionBase", "get_ActionGuideID()" },
    camouflage = { "app.cGUIActionGuideController", "getCamouflageViewParam_Wp00(app.ACTION_GUIDE_PL_PARAM)" },
    camouflage_always = { "app.cGUIActionGuideController",
        "getCamouflageViewParamAlways_Wp00(app.ACTION_GUIDE_PL_PARAM)" },
    log_buttons = { "app.cGUI600100ActionLogParts.cGUIActionGuideLogParts",
        "updateButtonDisp(app.ACTION_GUIDE_VIEW_PARAM)" },
    key_icon = { "app.cGUITripleGuideIcon",
        "setPLButtonIconTex(via.gui.Panel, app.PlayerKey.PAD, app.PlayerKey.MKB, app.ActionGuideInputType.TYPE, app.ActionGuideInputType.TYPE)" },
    play_state = { "via.gui.Control", "set_PlayState(System.String)" },
    plus_icon = { "app.cGUITripleGuideIcon",
        "setMultiInputIcon(via.gui.Panel, app.ActionGuideMultiInputType.TYPE, System.Boolean, System.Boolean)" },
    log_add = { "app.cGUI600100ActionLogParts", "duplicateLogParts(app.ACTION_GUIDE_VIEW_PARAM, System.Boolean)" },
    log_lines = { "System.Collections.Generic.List`1<app.cGUI600100ActionLogParts.cGUIActionGuideLogParts>",
        "get_Count()" },
    log_line = { "System.Collections.Generic.List`1<app.cGUI600100ActionLogParts.cGUIActionGuideLogParts>",
        "get_Item(System.Int32)" },
    log_width = { "app.cGUI600100ActionLogParts.cGUIActionGuideLogParts", "getSize_X()" },
    log_size = { "app.cGUI600100ActionLogParts.cGUIActionGuideLogParts", "setSize_X(System.Single)" },
    log_position = { "app.cGUI600100ActionLogParts.cGUIActionGuideLogParts", "getPosition()" },
    log_place = { "app.cGUI600100ActionLogParts.cGUIActionGuideLogParts", "setPosition_X(System.Single)" },
    combo_param = { "app.cGUIActionGuideController", "getCurrentShortActionParamToCombo()" },
    action_enter = { "app.HunterCharacter", "doBaseActionEnter(ace.ACTION_ID)" },
    prev_info = { "app.HunterCharacter", "get_PrevActionInfo()" },
    prev_id = { "app.HunterCharacter.cPrevActionInfo", "get_ActionGuideID()" },
    prev_set = { "app.HunterCharacter.cPrevActionInfo", "set_ActionGuideID(System.Int32)" },
}

local ACTION_ID = sdk.find_type_definition("ace.ACTION_ID")

-- guide ids of the Focus Strike from the draw, and its keys in the beta: R2, R1, the draw button and a fourth, Circle
local GUIDE_STRIKE = core.enum("app.ActionGuideID.WP00_Fixed", "WP00_PENETRATE_SLASH")
local GUIDE_STRIKE_AIR = core.enum("app.ActionGuideID.WP00_Fixed", "WP00_PENETRATE_SLASH_AIR")

local STRIKE_PAD = {
    core.enum("app.PlayerKey.PAD", "ATTACK_SP"),
    core.enum("app.PlayerKey.PAD", "ATTACK_SP_B"),
    core.enum("app.PlayerKey.PAD", "WEAPON_ON"),
}

local STRIKE_MKB = {
    core.enum("app.PlayerKey.MKB", "ATTACK_SP"),
    core.enum("app.PlayerKey.MKB", "ATTACK_SP_B"),
    core.enum("app.PlayerKey.MKB", "WEAPON_ON"),
}

local FOURTH_PAD = core.enum("app.PlayerKey.PAD", "ATTACK_01")
local FOURTH_MKB = core.enum("app.PlayerKey.MKB", "ATTACK_01")
local ELEMENTS = 0x20 -- first element of a managed array

-- Before a charge, these put back the guide id of the action before them (doExit: cWpMoveOn 0x603b940, cIdleToCharge
-- 0x60bb1f0, cWpOn 0x787de50 only before the walking charge), so a charge at level 0 does not show theirs.
local LEAD_INS = kit.set("cWpOn", "cWpMoveOn", "cIdleToCharge")

local function action_entered(hunter, action_id)
    local class = base.classes[sdk.get_native_field(action_id, ACTION_ID, "_Category") * 1000
        + sdk.get_native_field(action_id, ACTION_ID, "_Index")]
    local info = hunter:call(API.prev_info)
    if not info then
        return
    end

    local walking = class == "cParryCharge" and wp00.host ~= nil and wp00.host.name == "walk_charge"

    if LEAD_INS[class] then
        wp00.before_draw, wp00.after_draw = info:call(API.prev_id), nil
    elseif LEAD_INS[wp00.game_class] and base.CHARGES[class] and wp00.before_draw
        and (wp00.game_class ~= "cWpOn" or walking) then
        info:call(API.prev_set, wp00.before_draw)
        wp00.after_draw = wp00.before_draw
    else
        wp00.after_draw = nil
    end

    wp00.game_class = class
end

-- the previous action's id the guide may write while it swaps ids
function wp00.guide_prev()
    return wp00.after_draw
end

-- ponytail: play reports say the moving draw ends the combo while aiming.
-- ActionIgnoreComboEndIDList only accounts for the standing draw.
local function draw_ends_combo(retval)
    local p = core.player
    local param = p and sdk.to_managed_object(retval)
    if not param or not param:get_type_definition():is_a("app.ACTION_GUIDE_PL_PARAM") then
        return
    end

    local category, index = core.live_action(p.hunter)
    if category and base.classes[category * 1000 + index] == "cWpMoveOn" then
        param:set_field("IsComboEnd", true)
    end
end

wp00.guide_rules = data.guide
wp00.guide_type = core.enum("app.ACTION_GUIDE_VIEW_PARAM_TYPE", "WP00")

-- states of the game's own moves with Boost on
local BOOSTED_NAME = {
    [core.enum("app.ActionGuideID.WP00_Fixed", "WP00_CHARGE")] = "WP00_EXP_BOOST_CHARGE",
    [core.enum("app.ActionGuideID.WP00_Fixed", "WP00_STORNG_CHARGE")] = "WP00_EXP_BOOST_STORNG_CHARGE",
    [core.enum("app.ActionGuideID.WP00_Fixed", "WP00_SPIRIT_CHARGE")] = "WP00_EXP_SPIRIT_CHARGE",
    [core.enum("app.ActionGuideID.WP00_Fixed", "WP00_CHARGE_VERTICAL_SLASH")] = "WP00_EXP_BOOST_CHARGE_VERTICAL_SLASH",
    [core.enum("app.ActionGuideID.WP00_Fixed", "WP00_STRONG_VERTICAL_SLASH")] = "WP00_EXP_BOOST_STRONG_VERTICAL_SLASH",
    [core.enum("app.ActionGuideID.WP00_Fixed", "WP00_PARRY_CHARGE")] = "WP00_EXP_PARRY_CHARGE",
    [core.enum("app.ActionGuideID.WP00_Fixed", "WP00_CLOSE_MOVE")] = "WP00_EXP_CLOSE_MOVE",
    [core.enum("app.ActionGuideID.WP00_Fixed", "WP00_GUARD")] = "WP00_EXP_BOOST_GUARD",
    [core.enum("app.ActionGuideID.WP00_Fixed", "WP00_JUMP_CHARGE_VERTICAL_SLASH")] =
        "WP00_EXP_BOOST_JUMP_CHARGE_VERTICAL_SLASH",
    [core.enum("app.ActionGuideID.WP00_Fixed", "WP00_CHARGE_UP_SLASH")] = "WP00_EXP_BOOST_CHARGE_UP_SLASH",
}

-- Started with Boost on, these keep the Boost id until they end (initializeCurrentActionInfo, beta 0x1054300), with a
-- program call back to the plain id while Boost is off (doUpdateActionGuide, 0xb67ac0).
local AT_START = {
    [core.enum("app.ActionGuideID.WP00_Fixed", "WP00_CHARGE")] = "WP00_EXP_BOOST_CHARGE",
    [core.enum("app.ActionGuideID.WP00_Fixed", "WP00_PARRY_CHARGE")] = "WP00_EXP_PARRY_CHARGE",
}

-- The beta raises USE_PREV_ACTION_GUIDE_ID_IGNORE_PGCALL in all of cIdleToCharge (doUpdate 0x101fa50) and in the
-- charges of types 0, 5, 7 and 8 at level 0 (cChargeBase.doUpdate 0xcfd39a): the previous action's id, no program call.
local LEVEL_0_PREVIOUS = kit.set("cCharge", "cIdleToParryCharge", "cParryCharge")

local NO_GUIDE = core.enum("app.ActionGuideID.WP00_Fixed", "INVALID")
local SIDE_SLASH = core.enum("app.ActionGuideID.WP00_Fixed", "WP00_SPIRIT_SIDE_SLASH")
local OVERHEAD = core.enum("app.ActionGuideID.WP00_Fixed", "WP00_VERTICAL_SLASH")
local shown -- last ids returned, and the action they were for

local function guide_now(p, class, key)
    -- nil leaves it to the base game's own flag: the previous action showed its own id
    if class == "cIdleToCharge" or (LEVEL_0_PREVIOUS[class] and p.handling:get_field("_ChargeLevel") == 0) then
        return wp00.after_draw or (shown and shown.id) or nil
    end

    local ids, host = data.guide.ids, wp00.host
    local parry = WP.parry_state and p.handling:call(WP.parry_state)
    local move = host and not host.standing and host.class == class and host.move
    if move and move.guide == "INVALID" then
        return NO_GUIDE
    elseif move and move.guide then
        return ids[move.guide], move.met and base.met(parry) and ids[move.met] or nil
    end

    -- The beta's moving draw raises USE_PREV_ACTION_GUIDE_ID_IGNORE_PGCALL every frame (doUpdate 0xfa79f0): the guide
    -- keeps the previous action's id and shows no program call. The base game's version keeps program calls.
    if class == "cWpMoveOn" then
        return nil
    end

    -- the guide can run before the weapon update has seen the action start
    local boosted = boost.active

    if key == wp00.key then
        boosted = wp00.entry_boost == true
    end

    -- the action's own id: the current action info holds the id last shown
    local action = API.own_guide and core.API.action_object
        and p.hunter:call(core.API.base_controller):call(core.API.action_object)
    local action_id = action and action:get_type_definition():is_a("app.cHunterBaseActionBase")
        and action:call(API.own_guide)
    if boosted and AT_START[action_id] then
        return ids[AT_START[action_id]], not boost.active and action_id or nil
    end

    local info = API.action_info and API.guide_id and p.hunter:call(API.action_info)
    local own = info and info:call(API.guide_id)
    if own == SIDE_SLASH and base.met(parry) then
        return own, ids.WP00_EXP_SPIRIT_SIDE_SLASH_MIDDLE_SUCCESS
    end

    -- a Charged Slash has the id of the Overhead Slash
    if boost.active and own == OVERHEAD and p.handling:get_field("_ChargeLevel") ~= 0 then
        return own, ids.WP00_EXP_BOOST_CHARGE_VERTICAL_SLASH
    end

    if boost.active and BOOSTED_NAME[own] then
        return own, ids[BOOSTED_NAME[own]]
    end
end

function wp00.guide_id(p, category, index)
    if not data.guide or not wp00.class then
        return nil
    end

    local key = (category or p.category) * 1000 + (index or p.index)
    local class = base.classes[key]
    local guide_id, call = guide_now(p, class, key)
    local host = wp00.host

    if guide_id then
        shown = { id = guide_id, call = call, class = class }
    elseif host and not host.entered and not host.standing and shown and shown.class == class then
        -- the next move's carrier has not started yet, so keep the ids: the training log takes the next name from them
        return shown.id, shown.call
    elseif not host then
        shown = nil
    end

    return guide_id, call
end

-- Rows lit while the hunter does what they lead to: { [row's id] = ids of the actions }. The base game lights the plain
-- Charged Slash by the same two (isSelectActionGuideParamTypeClassic_Wp00, beta 0x598870, base game 0x877fde0).
wp00.guide_lit = data.guide and {
    [data.guide.ids.WP00_EXP_BOOST_CHARGE_VERTICAL_SLASH] = kit.set(
        core.enum("app.ActionGuideID.WP00_Fixed", "WP00_CHARGE"),
        core.enum("app.ActionGuideID.WP00_Fixed", "WP00_VERTICAL_SLASH")),
}

wp00.combo_rules = data.combo and API.combo_table and { table = API.combo_table, rows = data.combo.rows }

local function strike_rows(param)
    local guide_id = param and param:get_type_definition():is_a("app.ACTION_GUIDE_VIEW_PARAM")
        and param:get_field("ActionGuideID")
    if guide_id ~= GUIDE_STRIKE and guide_id ~= GUIDE_STRIKE_AIR then
        return nil
    end

    local rows = {
        { param:get_field("PadKeys"), param:get_field("PadKeyInputTypes"), STRIKE_PAD },
        { param:get_field("MkbKeys"), param:get_field("MkbKeyInputTypes"), STRIKE_MKB },
    }

    for _, row in ipairs(rows) do
        if not row[1] or not row[2] or row[1]:get_size() < 3 or row[2]:get_size() < 3 then
            return nil
        end
    end

    return rows
end

-- A Focus Strike from the draw gets the beta's keys in the guide and the training log (getCamouflageViewParam_Wp00 and
-- getCamouflageViewParamAlways_Wp00). The base game writes R1, Triangle and Circle into the same row.
local function strike_keys(param)
    local p = core.player
    local rows = strike_rows(param)
    if not rows or not p or p.hunter:call(API.weapon_flag, base.DRAWN_FOCUS_STRIKE) ~= true then
        return
    end

    for _, row in ipairs(rows) do
        for i, key in ipairs(row[3]) do
            row[1]:write_dword(ELEMENTS + (i - 1) * 4, key)
            row[2]:write_dword(ELEMENTS + (i - 1) * 4, 0)
        end
    end
end

-- The base game's row holds three keys. A log line with the beta's keys draws the fourth in the slot the beta adds to
-- ui600100.gui, and plays the beta's FOUR_BTN on its key and name panels.
local function fourth_key(line, param)
    local rows = strike_rows(param)
    if not rows then
        return
    end

    for i, key in ipairs(STRIKE_PAD) do
        if rows[1][1]:read_dword(ELEMENTS + (i - 1) * 4) ~= key then
            return
        end
    end

    local icon, keys, name = line:get_field("_GuideIcon"), line:get_field("_GuideBtn"), line:get_field("_GuideText")
    local slot = keys and keys:call(core.API.gui_child, "PNL_ref_Key_S03")
    local plus = keys and keys:call(core.API.gui_child, "PNL_ref_Key_S_add_02")
    if not icon or not slot or not plus or not name then
        return
    end

    icon:call(API.key_icon, slot, FOURTH_PAD, FOURTH_MKB, 0, 0)
    icon:call(API.plus_icon, plus, param:get_field("MultiInputType"), true, false)
    icon:set_field("ValidInputPanelNum", 4)
    line:set_field("_DispBtnNum", 4)
    keys:call(API.play_state, "FOUR_BTN")
    name:call(API.play_state, "FOUR_BTN")
end

-- duplicateLogParts widens a new line by _ComHis_BtnPlusParam01_02 or _03 for its keys, and places it after the line
-- before by the same rule. The beta adds _ComHis_BtnPlusParam01_04 for four keys, which the base game lacks.
local function four_key_width(list, line)
    local lines = list:get_field("_ActionGuideLogParts")
    local count = lines and lines:call(API.log_lines) or 0
    local before = count > 0 and lines:call(API.log_line, count - 1)

    -- the overflow check measures a line without adding it to the list
    if before and before:get_address() == line:get_address() then
        before = count > 1 and lines:call(API.log_line, count - 2)
    end

    if line:get_field("_DispBtnNum") == 4 then
        line:call(API.log_size, line:call(API.log_width) + training_log.four_keys)
    end

    local position = before and before:get_field("_DispBtnNum") == 4 and line:call(API.log_position)
    if position then
        line:call(API.log_place, position.x + training_log.four_keys)
    end
end

function guide.install_combo()
    if API.combo_param then
        sdk.hook(sdk.find_type_definition("app.cGUIActionGuideController"):get_method(API.combo_param), function() end,
            function(retval)
                if kit.current == parts and core.cfg.enabled then
                    core.guard("combo end", draw_ends_combo, retval)
                end

                return retval
            end)
    end

    if API.action_enter and API.prev_info and API.prev_id and API.prev_set and ACTION_ID then
        sdk.hook(sdk.find_type_definition("app.HunterCharacter"):get_method(API.action_enter), function(args)
            local p = core.player
            if p and kit.current == parts and core.cfg.enabled
                and sdk.to_managed_object(args[2]):get_address() == p.hunter:get_address() then
                core.guard("previous guide id", action_entered, p.hunter, args[3])
            end
        end)
    end
end

function guide.install_log()
    for _, method in pairs({ API.camouflage, API.camouflage_always }) do
        if API.weapon_flag and base.DRAWN_FOCUS_STRIKE then
            sdk.hook(sdk.find_type_definition("app.cGUIActionGuideController"):get_method(method), function() end,
                function(retval)
                    if kit.current == parts and core.cfg.enabled then
                        core.guard("guide keys", strike_keys, sdk.to_managed_object(retval))
                    end

                    return retval
                end)
        end
    end

    if API.log_buttons and API.key_icon and API.play_state and core.API.gui_child then
        local log_parts = sdk.find_type_definition("app.cGUI600100ActionLogParts.cGUIActionGuideLogParts")
        local line, param

        sdk.hook(log_parts:get_method(API.log_buttons), function(args)
            line, param = nil, nil

            if kit.current == parts and core.cfg.enabled then
                line, param = sdk.to_managed_object(args[2]), sdk.to_managed_object(args[3])
            end
        end, function(retval)

            if line and param then
                core.guard("training log keys", fourth_key, line, param)
            end

            line, param = nil, nil
            return retval
        end)
    end

    if API.log_add and API.log_lines and API.log_line and API.log_width and API.log_size
        and API.log_position and API.log_place and training_log then
        local list

        sdk.hook(sdk.find_type_definition("app.cGUI600100ActionLogParts"):get_method(API.log_add), function(args)
            list = sdk.to_managed_object(args[2])
        end, function(retval)

            local line = list and sdk.to_managed_object(retval)
            if line then
                core.guard("training log width", four_key_width, list, line)
            end

            list = nil
            return retval
        end)
    end
end

return guide
