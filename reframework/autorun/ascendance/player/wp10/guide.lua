local core = require("ascendance.core")
local boost = require("ascendance.player.common.boost")
local data = require("ascendance.data.wp10")
local rules = data.guide
local ids = rules.ids

local API = core.api {
    normal = { "app.GUIActionGuideParamGetter", "getTransitionActions_ROD_Normal(app.ACTION_GUIDE_PL_PARAM)" },
    marking = { "app.GUIActionGuideParamGetter", "getTransitionActions_ROD_MarkingShellAim(app.ACTION_GUIDE_PL_PARAM)" },
    always = { "app.GUIActionGuideParamGetter", "getTransitionActionsAlways_ROD(app.ACTION_GUIDE_PL_PARAM)" },
    log = { "app.cGUIActionGuideController", "getCamouflageViewParam_Wp10(app.ACTION_GUIDE_PL_PARAM)" },
    timer = { "app.cHunterWp10Handling", "get_ChargeTimer()" },
    combo = { "app.user_data.cActionGuideDataSetting", "get_ActionGuideData_Wp10Cobmo()" },
}

-- getTransitionActions_ROD returns a managed array through the hook (base 0x5d0a182).
local function count(rows)
    return rows and rows:read_dword(0x1c) or 0
end

local function install_slots(wp)
    local getter = sdk.find_type_definition("app.GUIActionGuideParamGetter")
    if not (getter and API.normal and API.marking and API.timer) then
        return
    end

    -- getTransitionActions_ROD (beta 0x804f0) applies charge and triple-up after the Boost row selection.
    local function filter(p, param, views, marking)
        if not views or not param or not p.handling or not param:get_type_definition():is_a("app.ACTION_GUIDE_PL_PARAM") then
            return
        end

        local slots = marking and rules.marking or rules.slots[param:get_field("ActionGuideID")]
        if not slots then
            return
        end

        local mode = wp.trigger_row and 2 or boost.active and 1 or 0
        local charge = wp.red(p) and (p.handling:call(API.timer) > 0 and 2 or 1) or 0
        local bit = 1 << (3 * mode + charge)
        local size = count(views)

        if marking then
            local seen = {}

            for i = 0, size - 1 do
                local view = views:call("Get", i)
                local id = view and view:get_field("ActionGuideID")
                local group = slots[id]
                if group then
                    seen[id] = (seen[id] or 0) + 1
                    local mask = group[seen[id]]
                    if mask and mask & bit == 0 then
                        views:call("Set", i, nil)
                    end
                end
            end
        else
            for index, mask in pairs(slots) do
                if mask & bit == 0 and index < size then
                    views:call("Set", index, nil)
                end
            end
        end
    end

    local function bind(method, marking)
        local param

        sdk.hook(getter:get_method(method), function(args)
            param = args[2]
        end, function(retval)

            local p = core.cfg.enabled and core.player
            if p and p.weapon == wp.type then
                core.guard("Insect Glaive guide", filter, p, sdk.to_managed_object(param),
                    sdk.to_managed_object(retval), marking)
            end

            return retval
        end)
    end

    bind(API.normal, false)
    bind(API.marking, true)
end

local moves = {
    spiral = ids.WP10_EXP_BOOST_ACTION,
    combo = ids.WP10_EXP_BOOST_EXTRA_NEUTRAL_TRI_ATTACK,
    mark_front = ids.WP10_EXP_BATON_MARKING,
    mark_back = ids.WP10_EXP_BATON_MARKING,
    mark_left = ids.WP10_EXP_BATON_MARKING,
    mark_right = ids.WP10_EXP_BATON_MARKING,
    mark_second = ids.WP10_EXP_BATON_MARKING_SECOND,
    inverted = ids.WP10_EXP_BATON_SPIN_SLASH_SUPER_SECOND,
    tornado = ids.WP10_EXP_BOOST_BATON_SPIN_SLASH_SUPER,
    charge = ids.WP10_EXP_BOOST_INSECT_ATTACK_PENETRATE,
    shoot = ids.WP10_EXP_BOOST_INSECT_ATTACK_PENETRATE,
    rise = ids.WP10_EXP_BATON_J_HOLD_ATTACK,
    rise_land = ids.WP10_EXP_BATON_J_HOLD_ATTACK_LAND,
    descend = ids.WP10_EXP_BOOST_HOLD_ATTACK,
    strong_descend = ids.WP10_EXP_BOOST_HOLD_ATTACK_SUPER,
    boost_on = -1,
    boost_failed = -1,
}

local boosted = {
    cSelfJump = ids.WP10_EXP_BOOST_SELF_JUMP,
    cSelfJumpNoCombo = ids.WP10_EXP_BOOST_SELF_JUMP,
    cInsectAttackPenetrate = ids.WP10_EXP_BOOST_INSECT_ATTACK,
    cBatonJDiveAttack = ids.WP10_EXP_BOOST_BATON_J_DIVE_ATTACK,
    cHoldAttack = ids.WP10_EXP_BOOST_HOLD_ATTACK_PROGRESS,
    cHoldAttackSuper = ids.WP10_EXP_BOOST_HOLD_ATTACK_SUPER_PROGRESS,
}

local jump = core.enum("app.ActionGuideID.WP10_Fixed", "WP10_BATON_J_SLASH_SUPER")
local advance = core.enum("app.ActionGuideID.WP10_Fixed", "WP10_BATON_J_MOVE_SLASH_SUPER")
local hold = core.enum("app.ActionGuideID.WP10_Fixed", "WP10_HOLD_ATTACK")
local strong = core.enum("app.ActionGuideID.WP10_Fixed", "WP10_HOLD_ATTACK_SUPER")

-- getCamouflageViewParam_Wp10 (0x5ab7048) picks the direct input when ActionStartChargeLv is zero.
local function install_log(wp)
    if not (API.log and API.always) then
        return
    end

    local direct = {
        [hold] = core.enum("app.ActionGuideID.WP10_Fixed", "WP10_HOLD_ATTACK_ANOTHER"),
        [strong] = core.enum("app.ActionGuideID.WP10_Fixed", "WP10_HOLD_ATTACK_SUPER_ANOTHER"),
        [core.enum("app.ActionGuideID.WP10_Fixed", "WP10_BATON_J_DIVE_ATTACK")] =
            core.enum("app.ActionGuideID.WP10_Fixed", "WP10_BATON_J_DIVE_ATTACK_ANOTHER"),
        [core.enum("app.ActionGuideID.WP10_Fixed", "WP10_BATON_J_DIVE_ATTACK_SUPER")] =
            core.enum("app.ActionGuideID.WP10_Fixed", "WP10_BATON_J_DIVE_ATTACK_SUPER_ANOTHER"),
        [ids.WP10_EXP_BOOST_HOLD_ATTACK_PROGRESS] = ids.WP10_EXP_BOOST_HOLD_ATTACK_ANOTHER_PROGRESS,
        [ids.WP10_EXP_BOOST_HOLD_ATTACK_SUPER_PROGRESS] = ids.WP10_EXP_BOOST_HOLD_ATTACK_SUPER_ANOTHER_PROGRESS,
        [ids.WP10_EXP_BOOST_BATON_J_DIVE_ATTACK] = ids.WP10_EXP_BOOST_BATON_J_DIVE_ATTACK_ANOTHER,
        [ids.WP10_EXP_BOOST_BATON_J_DIVE_ATTACK_SUPER] = ids.WP10_EXP_BOOST_BATON_J_DIVE_ATTACK_SUPER_ANOTHER,
        [ids.WP10_EXP_BATON_J_HOLD_ATTACK] = ids.WP10_EXP_BATON_J_HOLD_ATTACK_ANOTHER,
        [ids.WP10_EXP_BOOST_BATON_J_HOLD_ATTACK] = ids.WP10_EXP_BOOST_BATON_J_HOLD_ATTACK_ANOTHER,
    }

    local always = sdk.find_type_definition("app.GUIActionGuideParamGetter"):get_method(API.always)
    local lookup, selected

    local function select_input(param, result, level)
        local id = param and param:get_field("ActionGuideID")
        local alternate = direct[id]
        if not alternate or not result then
            return
        end

        local current = result:get_field("ActionGuideID")

        if level ~= 0 then
            if current == alternate then
                result:set_field("ActionGuideID", -1)
            end
        elseif current ~= alternate then
            -- getTransitionActionsAlways_ROD filters by the requested ID (base 0x5d12b9d).
            lookup = lookup or sdk.create_instance("app.ACTION_GUIDE_PL_PARAM"):add_ref()
            lookup:set_field("IsWeaponOnAction", true)
            lookup:set_field("WeaponType", wp.type)
            lookup:set_field("ActionGuideID", alternate)
            local rows = always:call(nil, lookup)
            for i = 0, count(rows) - 1 do
                local row = rows:call("Get", i)
                if row and row:get_field("ActionGuideID") == alternate then
                    selected = row:add_ref()
                    return sdk.to_ptr(selected:get_address())
                end
            end
        end
    end

    local param

    sdk.hook(sdk.find_type_definition("app.cGUIActionGuideController"):get_method(API.log), function(args)
        param = args[3]
    end, function(retval)

        local state = wp.player() and wp.state
        if state and state.start_charge ~= nil then
            return core.guard("glaive training input", select_input, sdk.to_managed_object(param),
                sdk.to_managed_object(retval), state.start_charge) or retval
        end

        return retval
    end)
end

-- initializeCurrentActionInfo (0xf80630) picks the name at entry. doUpdateActionGuide (0xd3be20) can override it.
local function current(wp, p, state)
    if state.second then
        return state.index == 22 and moves.strong_descend or moves.descend
    end

    if state.name then
        if state.name == "rise" and state.boosted then
            return ids.WP10_EXP_BOOST_BATON_J_HOLD_ATTACK
        end

        return moves[state.name]
    end

    local class = state.class
    local initial = state.boosted and boosted[class]

    if class == "cSelfJump" or class == "cSelfJumpNoCombo" then
        return state.triple and initial or nil
    elseif class == "cBatonJDiveAttack" and initial then
        return initial, wp.triple(p) and ids.WP10_EXP_BOOST_BATON_J_DIVE_ATTACK_SUPER or nil
    elseif class == "cHoldAttack" and state.triggered and not initial then
        return hold, ids.WP10_EXP_BOOST_HOLD_ATTACK_PROGRESS
    elseif class == "cHoldAttackSuper" and state.triggered and not initial then
        return strong, ids.WP10_EXP_BOOST_HOLD_ATTACK_SUPER_PROGRESS
    elseif boost.active and class == "cBatonJSlashSuper" then
        return jump, ids.WP10_EXP_BOOST_BATON_J_SLASH_SUPER
    elseif boost.active and class == "cBatonJMoveSlashSuper" then
        return advance, ids.WP10_EXP_BOOST_BATON_J_MOVE_SLASH_SUPER
    end

    return initial or nil
end

return function(wp)
    wp.guide_rules = rules
    wp.guide_type = core.enum("app.ACTION_GUIDE_VIEW_PARAM_TYPE", "WP10")
    wp.combo_rules = API.combo and { table = API.combo, rows = data.combo.rows }

    function wp.guide_id(p, category, index)
        local state = wp.state
        if not state or category ~= state.category or index ~= state.index then
            return nil
        end

        local id, call = current(wp, p, state)
        return id, call, wp.sub_boost and ids.WP10_EXP_BOOST_INSECT_ATTACK or nil
    end

    install_slots(wp)
    install_log(wp)
end
