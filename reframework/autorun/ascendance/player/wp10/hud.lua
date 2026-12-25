local core = require("ascendance.core")
local charge = require("ascendance.player.wp10.charge")
local duration = require("ascendance.data.wp10").param.BatonJHoldAttackConsumeTimerRed

local API = core.api {
    update = { "app.GUI020027", "updateExtract()" },
    start = { "app.GUI020027", "setExtract()" },
    param = { "ace.GUIBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "getParameterVariable(System.String)" },
    valid = { "via.gui.ParameterVariable", "IsValid()" },
    gauge = { "via.gui.ParameterVariable", "set_ValueFloat(System.Single)" },
    state = { "ace.cGUIParamState", "getValue()" },
    set = { "ace.cGUIParamState", "setValue(System.String)" },
    view = { "via.gui.GUI", "get_View()" },
    playing = { "via.gui.Control", "get_PlayState()" },
}

local function hidden(screen)
    local gui = screen:get_field("_GUI")
    local view = gui and gui:call(API.view)
    local signal = view and core.find_control(view, "RootWindow/PNL_All/PNL_Scale/PNL_Pat00/PNL_Signal/PNL_Signal1")
    return not signal or signal:call(API.playing) == "HIDDEN"
end

-- GUI020027.updateExtract (0x746b27) and cStateTrippleBonus.update (0x746cf0).
local function update(wp, screen, start)
    local p = wp.player()
    if not p or not screen or not core.same(screen:get_field("_WeaponHandling"), p.handling) then
        return
    end

    local id = p.handling:get_address()
    if wp.red_hud_hand ~= id then
        wp.red_hud_hand, wp.last_red_timer, wp.was_red_soon, wp.red_fading = id, nil, nil, nil
        start = true
    end

    local timer = charge.countdown(p) or 0
    local previous = wp.last_red_timer or 0
    wp.last_red_timer = timer

    if not start and timer == 0 and previous == 0 and not wp.red_fading then
        return
    end

    local gauge = screen:call(API.param, "Gauge_RED")
    if gauge and gauge:call(API.valid) then
        gauge:call(API.gauge, timer * 100 / duration)
    end

    local triple = screen:get_field("_StateTrippleBonus")
    local soon = triple:get_field("_StateSoon")
    local current = soon:call(API.state)

    if not start and previous > 0 and timer == 0 and not wp.red(p) then
        local red = screen:get_field("_StateExtractHunters"):get_element(0)
        if red and red:get_type_definition():is_a("app.GUI020027.cStateExtractBase") then
            red:get_field("_Color"):call(API.set, "FADE_OUT_RED")
        end

        wp.red_fading = current == "SOON_RED" or wp.was_red_soon
    end

    local enabled = triple:get_field("_Enabled")
    if start or enabled or wp.red_fading and hidden(screen) then
        wp.red_fading = nil
    end

    local show = enabled and timer > 0 or wp.red_fading
    if show and current ~= "SOON_RED" then
        soon:call(API.set, "SOON_RED")
    elseif not show and current == "SOON_RED" then
        soon:call(API.set, enabled and triple:get_field("_RemainingTime") <= 10 and "SOON" or "DEFAULT")
    end

    wp.was_red_soon = show
end

return function(wp)
    local td = sdk.find_type_definition("app.GUI020027")

    local function hook(method, start)
        local screen

        sdk.hook(td:get_method(method), function(args)
            screen = args[2]
        end, function(retval)

            core.guard("extract gauge", update, wp, sdk.to_managed_object(screen), start)
            return retval
        end)
    end

    hook(API.start, true)
    hook(API.update, false)
end
