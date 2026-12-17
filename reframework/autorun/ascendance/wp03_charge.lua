local core = require("ascendance.core")
local motions = require("ascendance.motions")
local kit = require("ascendance.kit")
local data = require("ascendance.data.wp03")
local base = require("ascendance.wp03_base")

local charge = {}

local wp03 = base.weapon
local parts = wp03.parts
local TACHI = wp03.type
local WP = base.API

local API = core.api {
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

-- The Spirit Charge's doEnter reads its charge speed type from the combo level if there is one, so the level is set for
-- the call only. At red, Crimson Slash II and III give the speed of Spirit Blade II and III.
local function charge_enter(p, action, level)
    if not level and WP.aura and p.handling:call(WP.aura) == base.RED then
        level = parts.on_action(p, "cSlash2") and COMBO_SECOND or parts.on_action(p, "cSlash3") and COMBO_THIRD
    end

    if not level or not base.mine(p, action) or not API.combo_lv or not API.set_combo_lv then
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

function charge.install()
    local charge_type = sdk.find_type_definition("app.Wp03Action.cKijinCharge")
    if charge_type and API.charge_enter then
        local function quick()
            local p = core.player
            return p and p.weapon == TACHI
                and (wp03.quick_charge or (wp03.short_until and os.clock() <= wp03.short_until)) and p or nil
        end

        local entering, before, short

        sdk.hook(charge_type:get_method(API.charge_enter), function(args)
            local p = core.player
            entering, before, short = nil, nil, quick() ~= nil

            if not p or p.weapon ~= TACHI then
                return
            end

            local action = sdk.to_managed_object(args[2])
            before = core.guard("charge speed", charge_enter, p, action, short and COMBO_THIRD or nil)
            entering = before ~= nil and action or nil
        end, function(retval)

            local action, p = entering, core.player
            entering = nil

            if action and p then
                core.guard("charge speed", short and quick_charge_entered or charge_entered, p, action, before)
            end

            return retval
        end)

        local sub = sdk.find_type_definition("app.Wp03SubAction.cKijinCharge")
        if sub and API.charge_sub_enter and API.charge_speed and CHARGE_FASTEST then
            local starting, quiet -- the sub action entering after the short Foresight, then its address

            sdk.hook(sub:get_method(API.charge_sub_enter), function(args)
                local p = quick()
                starting, quiet = false, nil

                if not p then
                    return
                end

                core.guard("quick charge", function()
                    local action = sdk.to_managed_object(args[2])
                    if base.mine(p, action) then
                        p.handling:call(API.charge_speed, CHARGE_FASTEST)
                        starting, quiet = true, action:get_address()
                    end
                end)
            end, function(retval)

                local p = core.player
                if starting and p then
                    core.guard("charge start filter", drop_charge_start, p)
                end

                starting = false
                return retval
            end)

            if API.sub_start and DETAIL then
                sdk.hook(sdk.find_type_definition("app.HunterCharacter.cMotionSupporter"):get_method(API.sub_start),
                    function(args)
                        if starting then
                            core.guard("charge upper body", quiet_sub_start, args)
                        end
                    end)
            end

            if API.charge_sub_update then
                local updating

                sdk.hook(sub:get_method(API.charge_sub_update), function(args)
                    updating = quiet ~= nil and sdk.to_managed_object(args[2]):get_address() == quiet
                end, function(retval)

                    local p = core.player
                    if updating and p then
                        core.guard("charge start filter", drop_charge_start, p)
                    end

                    updating = false
                    return retval
                end)
            end
        end
    end
end

return charge
