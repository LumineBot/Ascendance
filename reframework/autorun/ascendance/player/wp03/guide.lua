local core = require("ascendance.core")
local boost = require("ascendance.player.common.boost")
local kit = require("ascendance.kit")
local data = require("ascendance.data.wp03")
local base = require("ascendance.player.wp03.base")

local wp03 = base.weapon
local WP = base.API

local API = core.api {
    own_guide = { "app.cHunterBaseActionBase", "get_ActionGuideID()" },
    -- the typo is the game's
    combo_table = { "app.user_data.cActionGuideDataSetting", "get_ActionGuideData_Wp03Cobmo()" },
}

wp03.guide_rules = data.guide
wp03.guide_type = core.enum("app.ACTION_GUIDE_VIEW_PARAM_TYPE", "WP03")
wp03.guide_by_id = kit.set(data.guide.ids.WP03_EXP_TRIGGER_BOOST, data.guide.ids.WP03_EXP_BOOST_RENZOKU_SLASH_GUIDE)

local function guide_now(p, category, index)
    local ids, host = data.guide and data.guide.ids, wp03.host
    -- a move counts from the first frame of its carrier, before its motion is set
    local name = host and category == host.action[1] and index == host.action[2] and host.name
    local wp = p.handling

    if name == "double_slash" or name == "renzoku_finish" or name == "down_sheathe" then
        -- Special Sheathe offers the Instant only during PHASE_2 of the move before it. Right after a start the
        -- snapshot still has the previous motion, so check that it is this move's.
        local phase = not host.stale and host.bank == data.bank and p.bank == data.bank and p.motion_id == host.motion
            and kit.phase_now(data.motions[p.motion_id], p.frame)
        local state

        if host.applied and (host.bank ~= data.bank or phase == "PHASE_3") then
            state = ids.WP03_IAI_WP_OFF_MISS
        elseif phase == "PHASE_2" then
            state = ids.WP03_IAI_WP_OFF_TRUE
        end

        -- the knockdown sheathe has no name, it uses the sheathe's id
        if name == "down_sheathe" then
            return ids.WP03_IAI_WP_OFF_TRUE, state ~= ids.WP03_IAI_WP_OFF_TRUE and state or nil
        end

        return name == "double_slash" and ids.WP03_EXP_IAI_MOVE_WP_OFF_SLASH or ids.WP03_EXP_BOOST_RENZOKU_SLASH_FINISH,
            state
    elseif name == "finish" then
        if not host.charged then
            return ids.WP03_EXP_BOOST_ACTION_FINISH
        end

        local met = host.parried == base.PARRY_HIT or host.parried == base.PARRY_RECOIL
        return ids.WP03_EXP_BOOST_ACTION_FINISH_VIA_KIJIN_CHARGE,
            met and ids.WP03_EXP_BOOST_ACTION_FINISH_MIDDLE_SUCCESS or nil
    elseif name == "iai_instant" then
        local countered = wp:get_field("IsIaiKijinMikiriSuccessed") == true
        return ids.WP03_EXP_IAI_KIJIN_SLASH2, countered and ids.WP03_EXP_IAI_KIJIN_SLASH2_HIT or nil
    elseif name then
        return ids[({ boost_action = "WP03_EXP_BOOST_ACTION", close_move = "WP03_EXP_BOOST_ACTION_FINISH_SUCCESS",
            close_slash = "WP03_EXP_CLOSE_SLASH", close_hit = "WP03_EXP_CLOSE_SLASH_HIT",
            renzoku = "WP03_EXP_BOOST_RENZOKU_SLASH" })[name]]
    end

    if host or not boost.active then
        return nil
    end

    local function on(class)
        local id = data.actions[class]
        return id ~= nil and category == id[1] and index == id[2]
    end

    local red = WP.aura and wp:call(WP.aura) == base.RED

    -- with Boost on, the second and third slash have Boost versions, and red is a state of those
    if on("cSlash2") then
        return ids.WP03_EXP_BOOST_SLASH_TWO, red and ids.WP03_EXP_BOOST_SLASH_TWO_REDMODE or nil
    end

    if on("cSlash3") then
        return ids.WP03_EXP_BOOST_BESIDE, red and ids.WP03_EXP_BOOST_BESIDE_REDMODE or nil
    end

    if on("cMikiriSlash") then -- boosted Foresight: the results are states of the action's own id
        local state

        if wp:get_field("IsMikiriHitSuccessed") == true then
            state = red and ids.WP03_EXP_BOOST_MIKIRI_SLASH or ids.WP03_EXP_BOOST_MIKIRI_SLASH_HIT
        elseif not red and wp:get_field("IsMikiriSuccessed") == true then
            state = ids.WP03_EXP_BOOST_MIKIRI_SLASH_SUCCESS
        end

        local action = state and WP.action_object and API.own_guide and base.current_action(p)
        if action and action:get_type_definition():is_a("app.cHunterBaseActionBase") then
            return action:call(API.own_guide), state
        end

        return state
    end
end

local shown -- last ids returned, and the action they were for

local function guide_id(p, category, index)
    if not data.guide or not data.guide.ids then
        return nil
    end

    if not category then
        category, index = p.category, p.index
    end

    local id, call = guide_now(p, category, index)
    local host = wp03.host

    if id then
        shown = { id = id, call = call, category = category, index = index }
    elseif host and not host.applied and shown and shown.category == category and shown.index == index then
        -- The next move's carrier has not started yet, so keep the same ids. Without the state, the old move's
        -- plain name shows for a frame and the training log records that as the next move.
        return shown.id, shown.call
    elseif not host then
        shown = nil
    end

    return id, call
end

wp03.combo_rules = data.combo and API.combo_table and { table = API.combo_table, rows = data.combo.rows }

return guide_id
