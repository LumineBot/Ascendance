local core = require("ascendance.core")
local controls = {}

local API = core.api {
    editor = { "app.cGUICommonMenu_CustomShortcut", "get_OpenGUIID()" },
    execute = { "app.cGUICommonMenu_CustomShortcut", "execute(app.MenuDef.ExecuteFrom, System.Object, app.cGUICommonMenuItemExecuteOptionBase, ace.IGUIFlowHandle)" },
    can_return = { "app.cGUICommonMenu_CustomShortcut", "canReturnMenu(ace.GUIBaseCore)" },
    open_editor = { "ace.GUIManagerBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "openGUI(app.GUIID.ID, System.Object, ace.GUIDef.CtrlGUIFunc`2<app.GUIID.ID,app.GUIFunc.TYPE>, ace.GUIDef.CtrlGUICheckFunc`2<app.GUIID.ID,app.GUIFunc.TYPE>)" },
    closing = { "ace.GUIManagerBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "isClosedOpenGUI(app.GUIID.ID)" },
    requested = { "ace.GUIManagerBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "hasOpenRequestGUI(app.GUIID.ID)" },
    keyboard = { "app.CustomShortcutUtil", "isOpenPCCustomShortcut()" },
    option = { "app.OptionUtil", "getOptionValue(app.Option.ID)" },
    hunter = { "app.cPlayerBTableCommandWork", "get_Character()" },
    result = { "app.cPlayerBTableCommandWork", "get_CommandResult()" },
    active = { "app.HunterPrepare", "get_ActiveSkillController()" },
    skills = { "app.mcActiveSkillController", "get_ActiveSkills()" },
    worn = { "app.mcActiveSkillController.cActiveSkill", "get_IsUse()" },
    check = { "ace.Bitset", "isOn(System.Int32)" },
    off = { "ace.Bitset", "off(System.Int32)" },
    on = { "ace.Bitset", "on(System.Int32)" },
    target = { "app.cPlayerCameraAutoRotator", "getTargetDegree()" },
    pattern = { "app.cCameraTargetAttachParam", "getPattern(System.Int32)" },
    start = { "app.cGUIPartsReward", "start(app.cGUIPartsRewardInfo, app.cGUIPartsReward.MODE, System.Boolean, System.Boolean)" },
    update = { "app.cGUIPartsReward", "onVisibleUpdate()" },
    receive = { "app.GUI090002PartsItemReceive", "start(app.cGUIPartsRecieveItemsInfo, System.Collections.Generic.List`1<app.cReceiveItemInfo>)" },
    animate = { "app.GUI090002PartsItemReceive", "onVisibleUpdate()" },
    clear = { "app.GUI090800", "endClearAnimation()" },
    open = { "app.GUI090601PartsRewardItems", "onOpen()" },
    fluent = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "get_FicLink()" },
    fic_count = { "via.gui.FluentItemsControlLink", "get_FicCount()" },
    fic = { "via.gui.FluentItemsControlLink", "getFicByIndex(System.UInt32)" },
    request = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "requestSelectIndex(System.Int32, System.Int32)" },
    fic_index = { "via.gui.FluentItemsControlLink", "changeFicIndexAndRelativeIndexToItemIndex(System.UInt32, System.UInt32)" },
    fic_select = { "via.gui.FluentItemsControlLink", "set_SelectedItemIndex(System.Int32)" },
    grids = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "get_ItemLink()" },
    grid_count = { "via.gui.ItemsControlLink", "get_GridCount()" },
    grid_index = { "via.gui.ItemsControlLink", "changeToItemIndexByGridIndexAndRelativeIndex(System.Int32, System.Int32)" },
    grid_select = { "via.gui.ItemsControlLink", "setSelectedItemIndex(System.Int32, System.Boolean)" },
}

local PAD = core.enum("app.GUIID.ID", "UI030200")
local PC = core.enum("app.GUIID.ID", "UI030213")
local PAD_CHILD = core.enum("app.GUIID.ID", "UI030208")
local PC_CHILD = core.enum("app.GUIID.ID", "UI030214")
local KEYBOARD = core.enum("app.Option.ID", "KEYBOARD_SETTINGS")

local shortcuts = {
    core.enum("app.PlayerCommand.TYPE", "WP_ON_ACTIVE_SKILL"),
    core.enum("app.PlayerCommand.TYPE", "PC_WP_ON_ACTIVE_SKILL"),
}

local function selected_editor()
    local mode = core.cfg.enabled and core.cfg.radial_editor
    if mode == 1 or mode == 2 then
        return mode == 1 and PAD or PC
    end
end

-- The base game inlines the device check in execute and canReturnMenu (0x94b46b0, 0x94b4770).
local opening_editor

local function open_editor(args)
    if opening_editor then
        local id = sdk.to_int64(args[3]) & 0xFFFFFFFF
        if id == PAD or id == PC then
            args[3] = sdk.to_ptr(opening_editor)
            opening_editor = nil
        end
    end
end

local function can_return(id)
    local manager = sdk.get_managed_singleton("app.GUIManager")
    if manager then
        local busy = manager:call(API.closing, id) or manager:call(API.requested, id)
            or manager:call(core.API.open_gui, id == PAD and PAD_CHILD or PC_CHILD)
        return sdk.to_ptr(busy and 0 or 1)
    end
end

local function keyboard(ret)
    -- The base game's true result already covers the forced keyboard path (0x5321dc0).
    if core.cfg.enabled and core.cfg.radial_editor == 2 then
        local option = sdk.find_type_definition("app.OptionUtil"):get_method(API.option)
        if option:call(nil, KEYBOARD) ~= 1 then
            return sdk.to_ptr(1)
        end
    end

    return ret
end

local function wearing(hunter)
    local components = hunter:get_field("_HunterComp")
    local prepare = components and components:get_field("Prepare")
    local active = prepare and prepare:call(API.active)
    local skills = active and active:call(API.skills)
    if not skills then
        return
    end

    for i = 0, skills:get_size() - 1 do
        local skill = skills:get_element(i)
        if skill and skill:call(API.worn) then
            return true
        end
    end

    return false
end

-- Only the shortcut consults these two commands. Item requests take their own branch.
local commands = { "_CommandResultNormal", "_CommandResultCancel" }

local function filter(work, mode)
    local p = core.player
    if not p or not core.same(p.hunter, work:call(API.hunter)) then
        return
    end

    local result = work:call(API.result)
    if not result then
        return
    end

    local storage = thread.get_hook_storage()

    for _, field in ipairs(commands) do
        local bits = result:get_field(field)

        for _, command in ipairs(shortcuts) do
            if bits and bits:call(API.check, command) then
                if not storage.mask then
                    if mode ~= 3 then
                        local worn = wearing(p.hunter)
                        if worn == nil or mode == 1 and not worn or mode == 2 and worn then
                            return
                        end
                    end

                    storage.mask = {}
                end

                table.insert(storage.mask, { bits, command })
                bits:call(API.off, command)
            end
        end
    end
end

function controls.mask_mantle(work)
    local mode = core.cfg.enabled and core.cfg.mantle_shortcut
    if mode and mode > 0 and mode <= 3 then
        core.guard("mantle shortcut", filter, sdk.to_managed_object(work), mode)
    end
end

function controls.restore_mantle()
    local mask = thread.get_hook_storage().mask
    if mask then
        for _, pair in ipairs(mask) do
            pair[1]:call(API.on, pair[2])
        end
    end
end

-- Type 2 skips the part search and takes the initial point (0x5b0314e, 0x5b02de7).
local targeting

local function center(pattern)
    local points = pattern and pattern:get_field("_Points")
    if not points or points:get_size() < 2 then
        return
    end

    local first = points:get_element(0)
    if first then
        local copy = sdk.create_instance("app.cCameraTargetAttachParam.cPattern", true):add_ref()
        local single = core.new_array("app.cCameraTargetAttachParam.cPoint", 1)
        single:call("Set", 0, first)
        copy:set_field("_Points", single)
        targeting.pattern = copy
        return sdk.to_ptr(copy:get_address())
    end
end

local function target()
    if core.cfg.enabled and core.cfg.target_focus == 1 and core.player then
        local storage = thread.get_hook_storage()
        storage.previous = targeting
        storage.active = true
        targeting = storage
    end
end

local function end_target(ret)
    local storage = thread.get_hook_storage()
    if storage.active then
        targeting = storage.previous

        if storage.pattern then
            storage.pattern:release()
        end
    end

    return ret
end

-- Grid 1 begins immediately after the item grid. Selecting its first entry never calls receiveAll.
local function focus(part, field)
    local ctrl = part:get_field(field)
    if not ctrl then
        return
    end

    if field == "<_CtrlList>k__BackingField" then
        local link = ctrl:call(API.grids)
        if link and link:call(API.grid_count) > 1 then
            local index = link:call(API.grid_index, 1, 0)
            if index > 0 then
                link:call(API.grid_select, index, false)
            end
        end

        return
    end

    local link = ctrl:call(API.fluent)
    if not link or link:call(API.fic_count) < 2 then
        return
    end

    local index = link:call(API.fic_index, 1, 0)
    if index <= 0 then
        return
    end

    if field == "_InputCtrl" then
        local grid = link:call(API.fic, 0)
        if grid and grid:get_type_definition():is_a("via.gui.FluentScrollGrid") then
            link:call(API.fic_select, index)
        end
    else
        ctrl:call(API.request, index, -1)
    end
end

local function reward(owner, method, field, delayed)
    sdk.hook(sdk.find_type_definition(owner):get_method(method), function(args)
        if core.cfg.enabled and core.cfg.reward_cursor == 1 then
            local part = sdk.to_managed_object(args[2])
            if not delayed or part:get_field("<_WaitControlTime>k__BackingField") > 0 then
                thread.get_hook_storage().part = part
            end
        end
    end, function(ret)

        local part = thread.get_hook_storage().part
        if part and (not delayed or part:get_field("<_WaitControlTime>k__BackingField") == 0) then
            if field or (part:get_field("<_Mode>k__BackingField") ~= 0) == delayed then
                core.guard("reward cursor", focus, part, field or "_InputCtrl")
            end
        end

        return ret
    end, method == API.open) -- onOpen jumps to updateDisp, which also runs while browsing.
end

local function before() end

function controls.install()
    local menu = sdk.find_type_definition("app.cGUICommonMenu_CustomShortcut")
    sdk.hook(menu:get_method(API.editor), before, function(ret)
        local id = selected_editor()
        return id and sdk.to_ptr(id) or ret
    end)

    sdk.hook(menu:get_method(API.execute), function()
        thread.get_hook_storage().previous = opening_editor
        opening_editor = selected_editor()
    end, function(ret)

        opening_editor = thread.get_hook_storage().previous
        return ret
    end)

    sdk.hook(sdk.find_type_definition("ace.GUIManagerBase`2<app.GUIID.ID,app.GUIFunc.TYPE>"):get_method(API.open_editor), open_editor)

    sdk.hook(menu:get_method(API.can_return), before, function(ret)
        local id = selected_editor()
        return id and core.guard("radial menu return", can_return, id) or ret
    end)

    sdk.hook(sdk.find_type_definition("app.CustomShortcutUtil"):get_method(API.keyboard), before, keyboard)
    sdk.hook(sdk.find_type_definition("app.cPlayerCameraAutoRotator"):get_method(API.target), target, end_target)

    sdk.hook(sdk.find_type_definition("app.cCameraTargetAttachParam"):get_method(API.pattern), before, function(ret)
        if targeting then
            return core.guard("camera focus", center, sdk.to_managed_object(ret)) or ret
        end

        return ret
    end)

    reward("app.cGUIPartsReward", API.start, nil, false)
    reward("app.cGUIPartsReward", API.update, nil, true)
    reward("app.GUI090002PartsItemReceive", API.receive, nil, false)
    reward("app.GUI090002PartsItemReceive", API.animate, nil, true)
    reward("app.GUI090800", API.clear, "<_CtrlICL>k__BackingField")
    reward("app.GUI090601PartsRewardItems", API.open, "<_CtrlList>k__BackingField")
end

return controls
