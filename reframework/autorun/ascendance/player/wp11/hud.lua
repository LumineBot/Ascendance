local core = require("ascendance.core")
local data = require("ascendance.data.wp11")
local wp
local hud = {}

local API = core.api {
    update = { "app.GUI020031", "updateBottleList(System.Boolean)" },
    close = { "app.GUI020031", "onHudClose()" },
    bottle = { "app.GUI020031", "updateBottleListItem(via.gui.Panel, app.GUI020031.BOTTLE_STATE, System.Boolean)" },
    item = { "app.GUI020007", "get_CurrentSelectItem()" },
    parts = { "app.GUI020007", "get__PartsEnergyGauge()" },
    fire = { "app.GUI020007", "fireSPAmmo()" },
    reload = { "app.GUI020007", "reloadSPAmmo()" },
    charge = { "app.GUI020007PartsEnergyGauge", "setStateBottleCharge()" },
    owner = { "app.GUI020007PartsEnergyGauge", "get__MyOwner()" },
    arrow_states = { "app.GUI020007PartsEnergyGauge", "get_ParamState_BowApArrow()" },
    selected = { "app.Wp11Def", "getBottleTypeFromItemID(app.ItemDef.ID)" },
    type = { "app.cHunterWp11Handling", "get_BottleType()" },
    count = { "app.cHunterWp11Handling", "get_BottleNum()" },
    maximum = { "app.cHunterWp11Handling", "getCurrentBottleMaxSetNum()" },
    available = { "app.cHunterWp11Handling", "getBottleSetNumByCurrentGauge(app.Wp11Def.BOTTLE_TYPE)" },
    energy = { "app.cHunterWp11Handling", "get_ArrowGauge()" },
    amount = { "app.cValueHolderF", "get_Value()" },
    ammo = { "ace.GUIManagerBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "getGUI(app.GUIID.ID)" },
    param = { "ace.GUIBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "getParameterVariable(System.String)" },
    text = { "app.GUIBaseApp", "setMessageApp(via.gui.Text, System.Guid, System.Int32, System.Func`2<System.String,System.String>)" },
    get_value = { "ace.cGUIParamFloat", "getValue()" },
    value = { "ace.cGUIParamFloat", "setValue(System.Single)" },
    get = { "ace.cGUIParamState", "getValue()" },
    index = { "via.gui.SelectItem", "get_ListIndex()" },
    items = { "via.gui.FluentScrollList", "get_ItemInstTbl()" },
    show = { "via.gui.PlayObject", "set_Visible(System.Boolean)" },
    play = { "ace.GUIUtil", "setObjectPlayState(via.gui.Control, System.String, System.Boolean)" },
    playing = { "via.gui.Control", "get_PlayState()" },
    valid = { "via.gui.ParameterVariable", "IsValid()" },
    state = { "via.gui.ParameterVariable", "get_ValueState()" },
    set = { "via.gui.ParameterVariable", "set_ValueState(System.String)" },
    level = { "via.gui.ParameterVariable", "set_ValueFloat(System.Single)" },
    seconds = { "ace.WorkRate", "getRawElapsedSecond()" },
    new = { "ace.cEaseProgress", ".ctor()" },
    begin = { "ace.cEaseProgress", "start(System.Single)" },
    tick = { "ace.cEaseProgress", "update(System.Single)" },
    progress = { "ace.cEaseProgress", "get_CurrentProgress()" },
}

local get_type = sdk.find_type_definition("app.Wp11Def"):get_method(API.selected)
local play = sdk.find_type_definition("ace.GUIUtil"):get_method(API.play)
local elapsed = sdk.find_type_definition("ace.WorkRate"):get_method(API.seconds)
local ammo_id = core.enum("app.GUIID.ID", "UI020007")
local none = core.enum("app.Wp11Def.BOTTLE_TYPE", "NONE")
local full = core.enum("app.GUI020031.BOTTLE_STATE", "DEFAULT")
local used = core.enum("app.GUI020031.BOTTLE_STATE", "USED")
local loaded = core.enum("app.GUI020031.BOTTLE_STATE", "RELOADED")
local bottle_params = {}
local view

for _, row in ipairs(data.param.BottleParamData.ParamList) do
    bottle_params[row.EnumValue] = row
end

local function guid(a, b, c, d)
    local id = ValueType.new(sdk.find_type_definition("System.Guid"))
    id:write_dword(0, a)
    id:write_dword(4, b)
    id:write_dword(8, c)
    id:write_dword(12, d)
    return id
end

-- RefGeneral_0000_005_Num and MsgGUI020007_0001
local stock_text = guid(0x4421e213, 0x4eb46089, 0xcfaa4491, 0xf197e917)
local gain_text = guid(0x794a09fa, 0x4e7031c6, 0x32fe29a3, 0xd7bcac10)

local function param(screen, name)
    local value = screen:call(API.param, name)
    return value and value:call(API.valid) and value or nil
end

local function bind(screen, handling)
    local base = screen:get_field("_PanelPat00")
    local stock = core.find_control(base, "PNL_Ammo/PNL_bottle/PNL_bottleStock")
    local label = core.find_control(stock, "txt_bottleStock")
    local mode = param(screen, "State_bottleStock_Active")
    local gauge = core.find_control(base, "PNL_BowGauge")
    if not label or not mode or not gauge then
        return
    end

    return {
        screen = screen:get_address(),
        handling = handling:get_address(),
        stock = stock,
        label = label,
        mode = mode,
        root = gauge,
    }
end


-- GUI020031.updateBottleList (0xa596d0). The last icon fades before the next row appears.
local function update_row(screen, s, visible, reload, direct)
    local list = screen:get_field("_BottleList")
    local items = list and list:call(API.items)
    if not items then
        return false
    end

    local animating = false
    s.reload = s.reload or reload
    local size = items:read_dword(0x1c)

    for i = 0, size - 1 do
        local item = items:call("Get", i)
        local panel = core.find_control(item, "PNL_nAmmo00")
        if panel then
            local spent = item:call(API.index) >= visible

            if i == 0 and s.exhausted and not spent then
                screen:call(API.bottle, panel, used, direct)

                if panel:call(API.playing) == "USED" then
                    s.exhausted = nil
                end

                animating = true
                break
            else
                local state = spent and used or reload and loaded or full
                screen:call(API.bottle, panel, state, direct or (spent and s.reload) or false)
                local now = panel:call(API.playing)
                animating = animating or now == "RELOAD" or now == "USED_FADE_IN"
            end
        end
    end

    s.animate = animating or size == 0

    if not animating then
        s.reload = nil
    end

    return true
end

local function coatings(screen, handling, s, direct)
    local kind = handling:call(API.type)
    local count = handling:call(API.count)
    local last = s.count or screen:get_field("_LastBottleCount")

    if not direct and not s.animate and count == s.count and kind == s.kind then
        return true
    end

    local visible = count > 0 and (count - 1) % 10 + 1 or 0
    local stock = (count - visible) // 10
    if stock ~= s.packs then
        s.mode:call(API.set, stock > 0 and "DEFAULT" or "DISABLE")
        screen:call(API.text, s.label, stock_text, stock, nil)
        s.packs = stock
    end

    if count >= 10 and count % 10 == 0 and last % 10 == 1 then
        s.exhausted = true
    end

    local previous = s.kind or screen:get_field("_LastBottleType")
    local capacity = screen:get_field("_BottleCount")

    if kind == none and previous == none then
        if capacity:call(API.get_value) ~= 0 then
            capacity:call(API.value, 0.0)
        end

        s.animate = false
    else
        if kind ~= none then
            local max = handling:call(API.maximum)
            if capacity:call(API.get_value) ~= max then
                capacity:call(API.value, max + 0.0)
            end

            screen:set_field("_LastBottleCountMax", max)
        end

        local reload = kind ~= none and not direct and (count > last or kind ~= previous)
        if not update_row(screen, s, visible, reload, direct) then
            return false
        end

        s.animate = s.animate or kind == none
    end

    screen:set_field("_LastBottleType", kind)
    screen:set_field("_LastBottleCount", count)
    s.kind, s.count = kind, count
    return true
end


local function close()
    if view and view.gauge then
        view.gauge.ease:release()
    end

    view = nil
end

-- GUI020031.setupBowGauge (0x63ae600) copies the states from the ammo HUD.
local function setup(screen, root, handling, amount)
    local s = {
        bar = param(screen, "Gauge_Energy"),
        cost = param(screen, "Gauge_EnergyCost"),
        refund = param(screen, "Gauge_PlusGauge"),
        plus = param(screen, "State_PlusGauge"),
        mode = param(screen, "State_BowGauge"),
        gain = core.find_control(root, "PNL_BowBottlePlus"),
        unit = handling:get_field("_ActionParam"):get_field("_TsugiyaUseGauge"),
        arrows = {},
    }

    s.label = core.find_control(s.gain, "PNL_BowBottleAnim/txt_numPlusBow")
    if not s.bar or not s.cost or not s.refund or not s.plus or not s.mode or not s.label then
        return
    end

    local manager = sdk.get_managed_singleton("app.GUIManager")
    local slider = manager and manager:call(API.ammo, ammo_id)
    local parts = slider and slider:call(API.parts)
    local states = parts and parts:call(API.arrow_states)
    if not states or states:read_dword(0x1c) < 3 then
        return
    end

    local path = "PNL_energyAmmo_All/PNL_Arrow/PNL_bowSepa0"

    -- GUI020031..ctor (0x63af354) lists the reticle slots in descending order.
    for i = 0, 2 do
        local slot = 2 - i
        local panel = core.find_control(root, path .. slot .. "/PNL_BowSP00")
        local state = param(screen, "State_BowAPArrow0" .. slot)
        local source = states:call("Get", i)
        if not panel or not state or not source then
            return
        end

        local initial = source:call(API.get)
        state:call(API.set, initial)
        s.arrows[i] = { panel = panel, state = state, queued = initial == "FOCUS" and "SET" or nil }
    end

    s.ease = sdk.create_instance("ace.cEaseProgress"):add_ref()
    s.ease:call(API.new)
    s.unit = s.unit ~= 0 and s.unit or 1
    s.available = math.floor(amount / s.unit)
    s.last = amount
    s.display = math.floor(amount)
    s.bar:call(API.level, s.display + 0.0)
    play:call(nil, s.gain, "HIDDEN", false)
    s.mode:call(API.set, "DEFAULT")
    root:call(API.show, true)
    return s
end

local function meter(s, amount)
    local target = math.floor(amount)

    if s.from then
        if s.ease:call(API.tick, elapsed:call(nil)) then
            s.from = nil
            return
        end

        s.display = s.from + s.delta * s.ease:call(API.progress)
    elseif target < math.floor(s.display) then
        s.from = math.floor(s.display)
        s.delta = target - s.from
        s.ease:call(API.begin, 0.1)
        return
    else
        s.display = target
    end

    s.bar:call(API.level, s.display + 0.0)
end

local function preview(screen, handling, s, setting)
    local selected = get_type:call(nil, handling:get_field("SelectedBottleItem"))
    local current = handling:call(API.type)
    local row = bottle_params[selected]
    local active = bottle_params[current]
    local count = handling:call(API.count)
    local refund = active and count * active.Gauge / active.SetNum or 0.0
    local plus = s.plus:call(API.state)

    if not row and active then
        s.cost:call(API.level, 0.0)

        if plus ~= "FADE_IN" then
            s.plus:call(API.set, "FADE_IN")
        end

        s.refund:call(API.level, s.display + refund)
        return
    end

    if plus == "FADE_IN" or plus == "DEFAULT" then
        s.plus:call(API.set, "FADE_OUT")
    end

    if not row then
        s.cost:call(API.level, 0.0)
        return
    end

    -- getSetBottleUseGauge (0x875d70) credits the old coating only when changing types.
    local capacity = row.SetNum - (selected == current and count or 0)
    local gain = math.min(capacity, handling:call(API.available, selected))
    local cost = gain * row.Gauge / row.SetNum - (selected ~= current and refund or 0.0)
    s.cost:call(API.level, setting and 0.0 or math.min(s.display, cost) + 0.0)

    local state = s.gain:call(API.playing)

    if gain > 0 then
        if gain ~= s.gained then
            screen:call(API.text, s.label, gain_text, gain, nil)
            s.gained = gain
        end

        if state == "HIDDEN" then
            play:call(nil, s.gain, "FADE_IN", false)
        end
    elseif state == "DEFAULT" then
        play:call(nil, s.gain, "FADE_OUT", false)
    end
end


local function set(arrow, state)
    if not arrow then
        return
    end

    local current = arrow.panel:call(API.playing)
    if current == state then
        return
    end

    if current == "FIRE" or current == "FOCUS" then
        arrow.queued = state
    else
        arrow.state:call(API.set, state)
        arrow.queued = nil
    end
end

-- GUI020031.updateBowGauge (0x63aea02) and its animation completion callback (0x8145b20).
local function arrows(s, amount, setting)
    local count = math.floor(amount / s.unit)
    local icons = s.arrows

    for i = 0, 2 do
        local arrow = icons[i]
        if arrow.queued then
            local current = arrow.panel:call(API.playing)
            if current ~= "FIRE" and current ~= "FOCUS" then
                arrow.state:call(API.set, arrow.queued)
                arrow.queued = nil
            end
        end
    end

    local last = count

    if s.fire then
        last = s.fire
        set(icons[last], "FIRE")
        s.fire, s.cancel = nil, false
    elseif s.reload then
        last = s.reload
        set(icons[last], "SET")
        s.reload, s.cancel, s.minus = nil, false, false
    elseif setting then
        local empty = count == 0

        for i = 0, count - 1 do
            if icons[i].state:call(API.state) == "SET" then
                empty = true
                break
            end
        end

        if empty then
            set(icons[0], "SET")
        end

        local next_arrow = icons[s.available]

        if count > s.available then
            set(next_arrow, "FOCUS")
        end

        if next_arrow and next_arrow.state:call(API.state) == "FOCUS" then
            set(next_arrow, "SET")
        end

        s.cancel = false
    elseif s.last - amount == data.param.StepTsugiyaUseGauge and not s.changed then
        for i = 0, 2 do
            set(icons[i], i < count and "SELECT" or "DEFAULT")
        end
    else
        if s.cancel then
            if s.available > count and not s.changed then
                s.minus = true
            end

            for i = 0, 2 do
                if not (s.minus and i == count) and icons[i].state:call(API.state) ~= "SET" then
                    set(icons[i], i < count and "SELECT" or "DEFAULT")
                end
            end
        end

        s.cancel = true

        if s.available < count then
            set(icons[s.available], "FOCUS")
        end
    end

    for i = 0, last - 2 do
        set(icons[i], "SELECT")
    end

    s.last, s.available, s.changed = amount, count, false
end

local function update_gauge(screen, handling)
    if core.cfg.gunner_gauge_display ~= 0 then
        if view.gauge then
            view.gauge.mode:call(API.set, "HIDDEN")
            view.gauge.ease:release()
            view.gauge = nil
        end

        if not view.hidden then
            view.root:call(API.show, false)
            view.hidden = true
        end

        return
    end

    local amount = handling:call(API.energy):call(API.amount)
    local s = view.gauge or setup(screen, view.root, handling, amount)
    if s then
        view.gauge, view.hidden = s, false
        local setting = handling:get_field("IsTsugiyaSetting")
        meter(s, amount)
        preview(screen, handling, s, setting)
        arrows(s, amount, setting)
    end
end

local function update(args)
    local screen = sdk.to_managed_object(args[2])
    local handling = screen:get_field("_WeaponHandling")
    local p = wp.player()
    local direct = (sdk.to_int64(args[3]) & 1) ~= 0

    if not handling or not p or not core.same(p.handling, handling) then
        if view or direct then
            close()
            local base = screen:get_field("_PanelPat00")
            local stock = core.find_control(base, "PNL_Ammo/PNL_bottle/PNL_bottleStock")
            local gauge = core.find_control(base, "PNL_BowGauge")

            if stock then
                stock:call(API.show, false)
            end

            if gauge then
                gauge:call(API.show, false)
            end
        end

        return
    end

    if direct or not view or view.screen ~= screen:get_address() or view.handling ~= handling:get_address() then
        close()
        view = bind(screen, handling)
        if not view then
            return
        end

        view.stock:call(API.show, true)
    end

    local override = coatings(screen, handling, view, direct)
    core.guard("Trick Arrow gauge", update_gauge, screen, handling)
    return override
end

local function event(handler, args)
    local s = view and view.gauge
    local p = s and wp.player()
    if p and p.handling:get_address() == view.handling then
        core.guard("Trick Arrow event", handler, s, p, args)
    end
end

local function fire(s)
    for i = 2, 0, -1 do
        if s.arrows[i].state:call(API.state) == "SET" then
            s.fire = i
            return
        end
    end

    s.fire = s.available > 0 and s.available - 1 or nil
end

local function reload(s)
    s.reload = s.available
end

-- GUI020031.setStateBottleCharge (0xe05050) tests the same commands as the ammo HUD.
local function charge(s, p, args)
    local slider = sdk.to_managed_object(args[2]):call(API.owner)
    local kind = slider and get_type:call(nil, slider:call(API.item))
    if not kind or kind == none then
        return
    end

    local category, index = core.live_action(p.hunter, true)
    local sub = data.actions.sub_cBottleChange
    local a = wp.state
    if category == sub[1] and index == sub[2] or a and (a.name == "cWpOnBottleCharge" or a.name == "cWpMoveOnBottleCharge"
        or not a.name and a.class == "cStepJumpShotLand" and a.from) then
        play:call(nil, s.gain, "DECIDE", false)
    end

    s.minus, s.changed = false, true
end

function hud.install(weapon)
    wp = weapon
    local reticle = sdk.find_type_definition("app.GUI020031")
    sdk.hook(reticle:get_method(API.update), function(args)
        if core.guard("Bow coating stock", update, args) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    sdk.hook(reticle:get_method(API.close), function() core.guard("Bow HUD closed", close) end)

    local slider = sdk.find_type_definition("app.GUI020007")
    local parts = sdk.find_type_definition("app.GUI020007PartsEnergyGauge")
    sdk.hook(slider:get_method(API.fire), function(args) event(fire, args) end)
    sdk.hook(slider:get_method(API.reload), function(args) event(reload, args) end)
    sdk.hook(parts:get_method(API.charge), function(args) event(charge, args) end)
end

return hud
