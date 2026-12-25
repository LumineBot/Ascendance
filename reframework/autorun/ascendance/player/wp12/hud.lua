local core = require("ascendance.core")
local hud = {}

local API = core.api {
    show = { "app.GUI020007", "isDisp(app.savedata.cItemWork)" },
    item_id = { "app.savedata.cItemWork", "get_ItemId()" },
    weapon = { "app.GUI020007", "get_PlayerWeaponType()" },
    fishing = { "app.GUI020007", "get_FishingMode()" },
    owner = { "app.GUI020007PanelItem", "get__MyOwner()" },
    panel = { "app.GUI020007PanelItem", "get__BasePanel()" },
    item = { "app.GUI020007PanelItem", "getItem()" },
    text = { "app.GUI020007PanelItem", "get__TextName()" },
    name = { "app.GUI020007PanelItem", "setItemName(app.ItemDef.ID, System.Boolean, System.Boolean)" },
    skill = { "app.GUI020007PanelItem", "setSkill218Item(app.ItemDef.ID, System.Boolean, System.Boolean, System.Boolean)" },
    destroy = { "app.GUI020007", "guiHudDestroy()" },
    close = { "app.GUI020019", "guiHudDestroy()" },
    item_name = { "app.ItemDef", "Name(app.ItemDef.ID)" },
    message = { "via.gui.message", "get(System.Guid)" },
    label = { "app.GUIBaseApp", "setMessageApp(via.gui.Text, System.Guid, System.String, System.Func`2<System.String,System.String>)" },
    count = { "app.GUIBaseApp", "setMessageApp(via.gui.Text, System.Guid, System.Int32, System.Func`2<System.String,System.String>)" },
    visible = { "via.gui.PlayObject", "set_Visible(System.Boolean)" },
    play = { "ace.GUIUtil", "setObjectPlayState(via.gui.Control, System.String, System.Boolean)" },
    empty = { "app.GUI020019", "updateEmpty(System.Boolean)" },
    additional = { "app.GUI020019", "updateAdditionalBullet(System.Boolean, app.cHunterWp12Handling, app.cHunterWp13Handling)" },
    reload = { "app.GUI020019", "reloadAdditionalBullet(System.Int32, System.Int32)" },
    refresh = { "app.GUI020019", "updateAdditionalBulletState(System.Int32)" },
    items = { "via.gui.FluentScrollList", "get_ItemInstTbl()" },
    value = { "ace.cGUIParamFloat", "setValue(System.Single)" },
    view = { "via.gui.GUI", "get_View()" },
    selected = { "app.cHunterWpGunHandling", "get_ShellType()" },
    update_energy = { "app.GUI020007PartsEnergyGauge", "onVisibleUpdateWp12(app.cHunterWp12Handling)" },
    gauge_owner = { "app.GUI020007PartsEnergyGauge", "get__MyOwner()" },
    gauge = { "app.GUI020007PartsEnergyGauge", "get_ParamGauge_Energy()" },
    cost = { "app.GUI020007PartsEnergyGauge", "get_ParamGauge_EnergyCost()" },
    charge = { "app.GUI020007PartsEnergyGauge", "get_ParamState_Charge()" },
    loading = { "app.GUI020007PartsEnergyGauge", "get_ParamState_ENLoading()" },
    full = { "app.GUI020007PartsEnergyGauge", "get_ParamState_LightLoading()" },
    previous = { "app.GUI020007PartsEnergyGauge", "get__CurrentEnergy()" },
    remember = { "app.GUI020007PartsEnergyGauge", "set__CurrentEnergy(System.Single)" },
    duration = { "app.GUI020007PartsEnergyGauge", "get_ParamTime_gaugeDown()" },
    ease = { "app.GUI020007PartsEnergyGauge", "get__EnergyReduceProgress()" },
    reducing = { "app.GUI020007PartsEnergyGauge", "get__IsInProgress()" },
    reduce = { "app.GUI020007PartsEnergyGauge", "set__IsInProgress(System.Boolean)" },
    start = { "app.GUI020007PartsEnergyGauge", "get__EnergyFrom()" },
    set_start = { "app.GUI020007PartsEnergyGauge", "set__EnergyFrom(System.Int32)" },
    delta = { "app.GUI020007PartsEnergyGauge", "get__EnergyMove()" },
    set_delta = { "app.GUI020007PartsEnergyGauge", "set__EnergyMove(System.Int32)" },
    skill_count = { "app.cHunterWpGunHandling", "get_Skill218AdditionalShellNum()" },
    skill_update = { "app.GUI020007PartsEnergyGauge", "updateSkill218(System.Int32)" },
    info = { "app.cHunterWp12Handling", "get_EnergyBulletInfo()" },
    current = { "app.Wp12Def.cEnergyBulletInfo", "get_CurrentEnergy()" },
    rate = { "app.Wp12Def.cEnergyBulletInfo", "get_CurrentEnergyRate()" },
    using = { "app.Wp12Def.cEnergyBulletInfo", "get_UsingEnergy()" },
    flag = { "app.HunterCharacter", "checkWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    seconds = { "ace.WorkRate", "getRawElapsedSecond()" },
    begin = { "ace.cEaseProgress", "start(System.Single)" },
    tick = { "ace.cEaseProgress", "update(System.Single)" },
    progress = { "ace.cEaseProgress", "get_CurrentProgress()" },
    amount = { "ace.cGUIParamFloat", "getValue()" },
    mode = { "ace.cGUIParamState", "getValue()" },
    set_mode = { "ace.cGUIParamState", "setValue(System.String)" },
    param = { "ace.GUIBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "getParameterVariable(System.String)" },
    valid = { "via.gui.ParameterVariable", "IsValid()" },
    state = { "via.gui.ParameterVariable", "get_ValueState()" },
    set_state = { "via.gui.ParameterVariable", "set_ValueState(System.String)" },
    set_cost = { "via.gui.ParameterVariable", "set_ValueFloat(System.Single)" },
}

local message = sdk.find_type_definition("via.gui.message"):get_method(API.message)
local item_name = sdk.find_type_definition("app.ItemDef"):get_method(API.item_name)
local play = sdk.find_type_definition("ace.GUIUtil"):get_method(API.play)
local elapsed = sdk.find_type_definition("ace.WorkRate"):get_method(API.seconds)
local weak = core.enum("app.GunnerAim.TYPE", "WEAK")
local keep_energy = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP12_KEEP_USING_ENERGY")
local rows, scope = {}, nil
local rail_bar, rail_ring

local function guid(a, b, c, d)
    local id = ValueType.new(sdk.find_type_definition("System.Guid"))
    id:write_dword(0, a)
    id:write_dword(4, b)
    id:write_dword(8, c)
    id:write_dword(12, d)
    return id
end

-- MsgGUI020007_MR_Heavy_000 and MsgGUI020007_0001
local compressed = guid(0xa3f05cf5, 0x4e3b7c14, 0xe1bc8884, 0x90151cdf)
local quantity = guid(0x794a09fa, 0x4e7031c6, 0x32fe29a3, 0xd7bcac10)

local function hide(slot)
    slot.icon:call(API.visible, false)
    slot.ammo:call(API.visible, false)
end

local function bind(panel)
    local ammo = core.find_control(panel, "PNL_EXPHAmmo")
    local icon = core.find_control(panel, "PNL_EXPHAmmoIcon")
    local value = ammo and core.find_control(ammo, "txt_EXPHAmmo")
    if value and icon then
        return { ammo = ammo, icon = icon, value = value, loaded = 0 }
    end
end

-- GUI020007PanelItem.setItemGunner and updateGunner both call setSkill218Item.
local function update_slot(wp, row, direct)
    local id = row:get_address()
    local slot = rows[id]
    local owner = row:call(API.owner)
    local mag = owner and owner:call(API.weapon) == wp.type and not owner:call(API.fishing)
        and wp.ammo_items[row:call(API.item)]
    if not mag then
        if slot then
            hide(slot)
            rows[id] = nil
            return true
        end

        return
    end

    if slot and slot.mag == mag and slot.loaded == mag.loaded then
        return
    end

    slot = slot or bind(row:call(API.panel))
    if not slot then
        return
    end

    rows[id] = slot
    local active = mag.loaded > 0
    local changed = slot.mag ~= mag or (slot.loaded > 0) ~= active
    if changed then
        local instant = direct or slot.mag ~= mag
        local state = active and (instant and "DEFAULT" or "FADE_IN") or (instant and "HIDDEN" or "FADE_OUT")
        slot.icon:call(API.visible, true)
        slot.ammo:call(API.visible, true)
        play:call(nil, slot.icon, state, false)
        play:call(nil, slot.ammo, state, false)
    end

    if active then
        owner:call(API.count, slot.value, quantity, mag.loaded, nil)
    end

    slot.mag, slot.loaded = mag, mag.loaded
    return changed
end

local function label(row, item)
    local name = message:call(nil, item_name:call(nil, item))
    local text = row:call(API.text)
    if text and name then
        row:call(API.owner):call(API.label, text, compressed, name, nil)
        return true
    end
end

local function current_rail(wp, p)
    local rail = wp.rail
    if rail and core.same(rail.handling, p.handling) and wp.rail_enabled(p) then
        return rail
    end
end

local function rail_params(screen, name, cached)
    if cached and core.same(cached.screen, screen) then
        return cached
    end

    local cost = screen:call(API.param, name)
    local state = screen:call(API.param, "State_CostRailMAX")
    if cost and cost:call(API.valid) and state and state:call(API.valid) then
        return { screen = screen, cost = cost, state = state }
    end
end

local function draw_rail(params, cost, enhanced, reset)
    params.cost:call(API.set_cost, cost + 0.0)
    local old = params.state:call(API.state)

    if reset then
        params.state:call(API.set_state, "HIDDEN")

        if params.charge and params.charge:call(API.mode) == "FADE_IN" then
            params.charge:call(API.set_mode, "FADE_OUT")
        end
    elseif enhanced and old ~= "FADE_IN" then
        params.state:call(API.set_state, "FADE_IN")
    elseif not enhanced and (params == rail_ring or cost == 0) and old ~= "FADE_OUT" and old ~= "HIDDEN" then
        params.state:call(API.set_state, "FADE_OUT")
    end
end

-- GUI020019.updateHeavyBowgunAmmo (0x81a831). The reticle uses the full reservation.
local function rail_reticle(screen, wp, p)
    local rail = current_rail(wp, p)
    rail_ring = rail_params(screen, "enelgyAmmo_GaugeCost2", rail_ring)
    if rail_ring then
        draw_rail(rail_ring, rail and rail.cost or 0, rail and rail.enhanced)

        if not rail then
            rail_ring = nil
        end
    end
end

local function mode(param, state)
    if param:call(API.mode) ~= state then
        param:call(API.set_mode, state)
    end
end

-- Continue the native gauge animation across the start and end of the reservation.
local function energy_level(parts, rate)
    local gauge = parts:call(API.gauge)
    local target = math.floor(rate * 100)
    local shown = math.floor(gauge:call(API.amount))

    if parts:call(API.reducing) then
        local ease = parts:call(API.ease)
        if ease:call(API.tick, elapsed:call(nil)) then
            parts:call(API.reduce, false)
        else
            gauge:call(API.value, parts:call(API.start) + parts:call(API.delta) * ease:call(API.progress))
        end
    elseif target < shown then
        parts:call(API.set_start, shown)
        parts:call(API.set_delta, target - shown)
        parts:call(API.reduce, true)
        parts:call(API.ease):call(API.begin, parts:call(API.duration):call(API.amount))
    else
        gauge:call(API.value, target + 0.0)
    end

    return gauge:call(API.amount)
end

-- onVisibleUpdateWp12 (0x8741e2). The base game hides State_Charge without KEEP_USING_ENERGY.
local function rail_gauge(parts, wp, p)
    local screen = parts:call(API.gauge_owner)
    if not screen or screen:call(API.weapon) ~= wp.type then
        return
    end

    local rail = current_rail(wp, p)
    if not rail or rail.cost <= 0 then
        if rail_bar then
            draw_rail(rail_bar, 0, false)
            rail_bar = nil
        end

        return
    end

    rail_bar = rail_params(screen, "Gauge_EnergyCost1", rail_bar)
    if not rail_bar then
        return
    end

    parts:call(API.skill_update, p.handling:call(API.skill_count))
    local info = p.handling:call(API.info)
    local current = info:call(API.current)
    local rate = info:call(API.rate)
    local shown = energy_level(parts, rate)
    parts:call(API.cost):call(API.value, math.min(shown, info:call(API.using)) + 0.0)
    local cost = math.min(shown, rail.cost)
    draw_rail(rail_bar, cost, cost > 0 and rail.enhanced)
    local charge = parts:call(API.charge)

    if cost > 0 or p.hunter:call(API.flag, keep_energy) then
        mode(charge, "FADE_IN")
        rail_bar.charge = charge
    elseif charge:call(API.mode) == "FADE_IN" then
        charge:call(API.set_mode, "FADE_OUT")
    end

    local loading = current > parts:call(API.previous)
    mode(parts:call(API.loading), loading and "LOADING" or "DEFAULT")

    if loading and rate >= 1 then
        parts:call(API.full):call(API.set_mode, "MAX")
    end

    parts:call(API.remember, current)
    return true
end

local function slider(wp)
    local gui = sdk.find_type_definition("app.GUI020007")
    local item = sdk.find_type_definition("app.GUI020007PanelItem")

    sdk.hook(gui:get_method(API.destroy), function()
        rows = {}
        rail_bar = nil
    end)

    local parts = sdk.find_type_definition("app.GUI020007PartsEnergyGauge")
    sdk.hook(parts:get_method(API.update_energy), function(args)
        local p = (wp.rail or rail_bar) and wp.player()
        if p and core.same(p.handling, sdk.to_managed_object(args[3]))
            and core.guard("Wyvernrail gauge", rail_gauge, sdk.to_managed_object(args[2]), wp, p) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    sdk.hook(gui:get_method(API.show), function(args)
        if wp.ammo_items and wp.player() then
            local work = sdk.to_managed_object(args[3])
            local mag = work and wp.ammo_items[work:call(API.item_id)]
            if mag and mag.loaded > 0 then
                local screen = sdk.to_managed_object(args[2])
                thread.get_hook_storage().loaded = screen:call(API.weapon) == wp.type and not screen:call(API.fishing)
            end
        end
    end, function(retval)

        return thread.get_hook_storage().loaded and sdk.to_ptr(1) or retval
    end)

    sdk.hook(item:get_method(API.skill), function(args)
        if wp.ammo_items and wp.player() then
            local row = sdk.to_managed_object(args[2])
            local direct = (sdk.to_int64(args[5]) & 0xff) ~= 0
            thread.get_hook_storage().changed = core.guard("Compressed ammo", update_slot, wp, row, direct)
            local slot = rows[row:get_address()]
            if slot and slot.loaded > 0 then
                args[4] = sdk.to_ptr(0)
            end
        end
    end, function(retval)

        return thread.get_hook_storage().changed and sdk.to_ptr(1) or retval
    end)

    sdk.hook(item:get_method(API.name), function(args)
        local slot = rows[sdk.to_int64(args[2])]
        if slot and slot.loaded > 0 and slot.mag.item == sdk.to_int64(args[3]) & 0xffffffff
            and core.guard("Compressed ammo name", label, sdk.to_managed_object(args[2]), slot.mag.item) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)
end

local function clear_scope(screen)
    if scope and core.same(scope.screen, screen) then
        play:call(nil, scope.panel, "DEFAULT", false)
        scope.gauge:call(API.value, 0.0)
        screen:set_field("_LastAdditionalBulletCount", 0)
        screen:set_field("_oldIsSupportedAdditonalBulletType", false)
    end

    scope = nil
end

-- GUI020019.updateAdditionalBullet (0x137bd75). Compressed rounds take precedence over Bladescale ammo.
local function reticle(wp, screen, gun, direct)
    local mag = gun and wp.magazines and wp.magazines[gun:call(API.selected)]
    if not mag or mag.loaded == 0 or gun:call(wp.api.energy) or gun:get_field("_AimUIType") == weak then
        clear_scope(screen)
        return
    end

    if not scope or not core.same(scope.screen, screen) then
        local gui = screen:get_field("_GUI")
        local panel = gui and core.find_control(gui:call(API.view), "RootWindow/PNL_ParamSetter/PNL_Ps_addNormalAmmo_Gauge")
        local gauge = screen:get_field("_additionalBulletCount")
        if not panel or not gauge then
            return
        end

        scope = { screen = screen, panel = panel, gauge = gauge }
    end

    local previous = scope.loaded or 0

    if scope.mag ~= mag then
        direct = direct or scope.mag ~= nil
        previous = 0
        play:call(nil, scope.panel, "COMP_RELOAD", false)
        scope.gauge:call(API.value, mag.limit + 0.0)
    end

    if mag.loaded ~= previous then
        local list = not direct and screen:get_field("_additionalBulletList")
        local items = list and list:call(API.items)

        if direct then
            screen:call(API.refresh, mag.loaded)
        elseif mag.loaded > previous then
            local effect = screen:get_field("_ChangeAmmoEffectPanel")
            if effect then
                play:call(nil, effect, "ADD_NORMAL00", false)
            end

            if items and items:read_dword(0x1c) >= mag.limit then
                screen:call(API.reload, mag.loaded, mag.limit)
            else
                screen:call(API.refresh, mag.loaded)
            end
        elseif items then
            -- 0x137c029–0x137c122. The Int32 overload looks for Bow coating icons.
            for i = mag.loaded, math.min(previous, items:read_dword(0x1c)) - 1 do
                local panel = core.find_control(items:call("Get", i), "PNL_add_nAmmo00")
                if panel then
                    play:call(nil, panel, "USED_FADE_IN", false)
                end
            end
        end

        screen:set_field("_LastAdditionalBulletCount", mag.loaded)
        scope.mag, scope.loaded = mag, mag.loaded
    end

    return true
end

function hud.install(wp)
    slider(wp)
    local gui = sdk.find_type_definition("app.GUI020019")
    sdk.hook(gui:get_method(API.close), function(args)
        rail_ring = nil

        if scope and scope.screen:get_address() == sdk.to_int64(args[2]) then
            scope = nil
        end
    end)

    sdk.hook(gui:get_method(API.empty), function(args)
        local p = wp.ammo_items and wp.player()
        if p and core.same(sdk.to_managed_object(args[2]):get_field("_GunHandling"), p.handling) then
            local mag = wp.magazines[p.handling:call(API.selected)]
            if mag and mag.loaded > 0 and not p.handling:call(wp.api.energy) and p.handling:get_field("_AimUIType") ~= weak then
                args[3] = sdk.to_ptr(0)
            end
        end
    end)

    sdk.hook(gui:get_method(API.additional), function(args)
        local p = (wp.ammo_items or wp.rail or rail_ring) and wp.player()
        if p and core.same(p.handling, sdk.to_managed_object(args[4])) then
            if wp.rail or rail_ring then
                core.guard("Wyvernrail reticle", rail_reticle, sdk.to_managed_object(args[2]), wp, p)
            end

            if core.guard("Compressed ammo reticle", reticle, wp, sdk.to_managed_object(args[2]),
                p.handling, (sdk.to_int64(args[3]) & 0xff) ~= 0) then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        elseif scope then
            core.guard("Compressed ammo reticle", clear_scope, sdk.to_managed_object(args[2]))
        end
    end)
end

function hud.reset()
    if rail_bar then
        core.guard("Wyvernrail gauge", draw_rail, rail_bar, 0, false, true)
        rail_bar = nil
    end

    if rail_ring then
        core.guard("Wyvernrail reticle", draw_rail, rail_ring, 0, false, true)
        rail_ring = nil
    end

    if scope then
        core.guard("Compressed ammo reticle", clear_scope, scope.screen)
    end

    for _, slot in pairs(rows) do
        core.guard("Compressed ammo", hide, slot)
    end

    rows = {}
end

return hud
