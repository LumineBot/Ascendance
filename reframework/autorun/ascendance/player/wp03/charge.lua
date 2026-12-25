local core = require("ascendance.core")
local motions = require("ascendance.motions")
local kit = require("ascendance.kit")
local data = require("ascendance.data.wp03")
local base = require("ascendance.player.wp03.base")

local charge = {}

local wp03 = base.weapon
local parts = wp03.parts
local TACHI = wp03.type
local WP = base.API

local API = core.api {
    previous = { "ace.cActionController", "get_PrevActionID()" },
    hunter_mot = { "app.HunterCharacter", "get_HunterMot()" },
    charge_speed = { "app.cHunterWp03Handling", "set_KijinChargeSpeedType(app.Wp03Def.KIJIN_CHARGE_SPEED_TYPE)" },
    charge_enter = { "app.Wp03Action.cKijinCharge", "doEnter()" },
    charge_sub_enter = { "app.Wp03SubAction.cKijinCharge", "doEnter()" },
    combo_lv = { "app.cHunterWp03Handling", "get_KijinComboLv()" },
    set_combo_lv = { "app.cHunterWp03Handling", "set_KijinComboLv(app.Wp03Def.KIJIN_COMBO_LV)" },
    sub_start = { "app.HunterCharacter.cMotionSupporter",
        "startLinkedMotion_HunterSubActionCore(app.HUNTER_MOTION_SUB_SET_DETAIL, app.PlayerSubMotionUtil.BlendRatePack, System.Boolean)" },
    charge_sub_update = { "app.Wp03SubAction.cKijinCharge", "doUpdate()" },
}

local CHARGE_FASTEST = core.enum("app.Wp03Def.KIJIN_CHARGE_SPEED_TYPE", "FROM_KIJIN3")
local COMBO_SECOND = core.enum("app.Wp03Def.KIJIN_COMBO_LV", "FROM_KIJIN2")
local COMBO_THIRD = core.enum("app.Wp03Def.KIJIN_COMBO_LV", "FROM_KIJIN3")
local CHARGE_LOOP = 0x14119 -- cKijinCharge's loop (20/281)
local CHARGE_TURN = core.enum("app.Wp03Action.cKijinCharge.PHASE", "TURN")
local ACTION_ID = sdk.find_type_definition("ace.ACTION_ID")

local function key(id)
    return id[1] * 1000 + id[2]
end

local ENTER = key(data.actions.cKijinCharge)
local CHARGING = kit.set(ENTER, key(data.actions.cKijinChargeWalk), key(data.actions.cKijinChargeWalkStop))
local RED_SPEED = { [key(data.actions.cSlash2)] = COMBO_SECOND, [key(data.actions.cSlash3)] = COMBO_THIRD }

-- cMikiriSlash.doExit (0xb621f65) marks only the next charge. Its upper body carries through the walk.
local action_started = parts.action_started

function parts.action_started(id)
    wp03.quick_charge = id == ENTER and wp03.short_source == kit.actions - 1
    wp03.short_source, wp03.charge_loop = nil, nil

    if wp03.quick_charge then
        wp03.short_chain = true
    elseif not CHARGING[id] then
        wp03.short_chain, wp03.quiet_charge = nil, nil
    end

    action_started(id)
end

function charge.leave()
    wp03.charge_loop, wp03.quick_charge, wp03.short_source = nil, nil, nil
    wp03.short_chain, wp03.quiet_charge, wp03.charge_supporter = nil, nil, nil
end

-- The Spirit Charge's doEnter reads its charge speed type from the combo level if there is one, so the level is set for
-- the call only. At red, Crimson Slash II and III give the speed of Spirit Blade II and III.
local function charge_enter(p, action, short)
    if not base.mine(p, action) or not API.combo_lv or not API.set_combo_lv then
        return nil
    end

    local level = short and COMBO_THIRD
    if not level and API.previous and ACTION_ID and WP.aura and p.handling:call(WP.aura) == base.RED then
        local controller = p.hunter:call(core.API.base_controller)
        local prev = controller and controller:call(API.previous)
        if prev then
            level = RED_SPEED[sdk.get_native_field(prev, ACTION_ID, "_Category") * 1000
                + sdk.get_native_field(prev, ACTION_ID, "_Index")]
        end
    end

    if not level then
        return nil
    end

    local before = p.handling:call(API.combo_lv)
    p.handling:call(API.set_combo_lv, level)
    return before
end

local function charge_entered(p, _, before)
    p.handling:call(API.set_combo_lv, before)
end

-- cKijinCharge.doEnter checks the aim turn before starting the loop (beta 0x5fba557).
local function quick_charge_entered(p, action, before)
    p.handling:call(API.set_combo_lv, before)
    wp03.charge_loop = nil

    if action:get_field("_Phase") == CHARGE_TURN then
        return
    end

    action:set_field("_Phase", 1)

    -- doEnter just set the start motion, so put the loop over it. The next update checks that it stayed.
    local from = { id = data.bank << 12 | base.MIKIRI_SHORT,
        frame = p.motion_id == base.MIKIRI_SHORT and p.frame or 0.0 }
    motions.set_after(p, CHARGE_LOOP, from)
    wp03.charge_loop = { from = from, tries = 3 }
end

-- After the short Foresight the beta starts the charge's two upper body motions at blend rate 0 and never adds the
-- KijinChargeStart filter.
local DETAIL = sdk.find_type_definition("app.HUNTER_MOTION_SUB_SET_DETAIL")

local function quiet_sub_start(args)
    if sdk.to_managed_object(args[2]):get_address() ~= wp03.charge_supporter then
        return
    end

    sdk.set_native_field(args[3], DETAIL, "<BlendRate>k__BackingField", 0.0)
    sdk.set_native_field(args[3], DETAIL, "<BlendZeroStartWhenMotionEmpty>k__BackingField", true)
end

-- The base game's sub action adds that filter on enter and on every update, so remove it again here.
local start_filter

local function drop_charge_start(p)
    if start_filter == nil then
        start_filter = kit.find_filter("app.Wp03_MotSeqFilter", "KijinChargeStart") or false
    end

    if start_filter then
        kit.drop_filter(p, start_filter.page, start_filter.number)
    end
end

function charge.update(p)
    local loop = wp03.charge_loop
    if loop then -- full Spirit Charge after the short Foresight: its loop, after the link motion
        loop.tries = loop.tries - 1

        if parts.on_action(p, "cKijinCharge") then
            local action = base.current_action(p)
            if action and action:get_field("_Phase") ~= CHARGE_TURN
                and p.bank << 12 | p.motion_id ~= CHARGE_LOOP and not motions.linking(p) then
                motions.set_after(p, CHARGE_LOOP, loop.from) -- the start motion won
            end

            wp03.charge_loop = nil
        elseif loop.tries <= 0 then
            wp03.charge_loop = nil
        end
    end
end

local function enter_sub(p, action)
    if not base.mine(p, action) then
        return
    end

    wp03.quiet_charge, wp03.charge_supporter = nil, nil

    if wp03.short_chain then
        p.handling:call(API.charge_speed, CHARGE_FASTEST)
        local supporter = API.hunter_mot and p.hunter:call(API.hunter_mot)
        wp03.charge_supporter = supporter and supporter:get_address()
        wp03.quiet_charge = action:get_address()
        thread.get_hook_storage().charge = p
    end
end

function charge.install()
    local charge_type = sdk.find_type_definition("app.Wp03Action.cKijinCharge")
    if charge_type and API.charge_enter then
        sdk.hook(charge_type:get_method(API.charge_enter), function(args)
            local p = core.player
            if not p or p.weapon ~= TACHI then
                return
            end

            local action, short = sdk.to_managed_object(args[2]), wp03.quick_charge
            local before = core.guard("charge speed", charge_enter, p, action, short)
            if before ~= nil then
                thread.get_hook_storage().after = function()
                    local restore = short and quick_charge_entered or charge_entered
                    restore(p, action, before)
                end
            end
        end, function(retval)

            local after = thread.get_hook_storage().after
            if after then
                core.guard("charge speed", after)
            end

            return retval
        end)

        local sub = sdk.find_type_definition("app.Wp03SubAction.cKijinCharge")
        if sub and API.charge_sub_enter and API.charge_speed and CHARGE_FASTEST then
            sdk.hook(sub:get_method(API.charge_sub_enter), function(args)
                local p = core.player
                if p and p.weapon == TACHI then
                    core.guard("quick charge", enter_sub, p, sdk.to_managed_object(args[2]))
                end
            end, function(retval)

                local p = thread.get_hook_storage().charge
                if p then
                    wp03.charge_supporter = nil
                    core.guard("charge start filter", drop_charge_start, p)
                end

                return retval
            end)

            if API.sub_start and DETAIL then
                sdk.hook(sdk.find_type_definition("app.HunterCharacter.cMotionSupporter"):get_method(API.sub_start),
                    function(args)
                        if wp03.charge_supporter then
                            core.guard("charge upper body", quiet_sub_start, args)
                        end
                    end)
            end

            if API.charge_sub_update then
                sdk.hook(sub:get_method(API.charge_sub_update), function(args)
                    if wp03.quiet_charge and sdk.to_managed_object(args[2]):get_address() == wp03.quiet_charge then
                        thread.get_hook_storage().charge = core.player
                    end
                end, function(retval)

                    local p = thread.get_hook_storage().charge
                    if p then
                        core.guard("charge start filter", drop_charge_start, p)
                    end

                    return retval
                end)
            end
        end
    end
end

return charge
