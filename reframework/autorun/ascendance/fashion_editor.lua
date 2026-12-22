local core = require("ascendance.core")
local API = core.api {
    scene = { "app.GUI010300", "get_CharaEditSceneInfo()" },
    owner = { "app.CharaEditGUIPartsBase", "get__MyOwner()" },
    item = { "System.Collections.Generic.List`1<app.CharaEditGUIDef.CharaEditItemInfo>", "get_Item(System.Int32)" },
    count = { "System.Collections.Generic.List`1<app.CharaEditGUIDef.CharaEditItemInfo>", "get_Count()" },
    layer = { "app.CharaEditGUIDef.CharaEditItemInfo", "getPaintListIndex()" },
    init = { "ace.Bitset", ".ctor(System.Int32)" },
    get = { "ace.Bitset", "isOn(System.Int32)" },
    on = { "ace.Bitset", "on(System.Int32)" },
    select = { "via.gui.FluentScrollGrid", "set_SelectedIndex1D(System.UInt32)" },
    texture = { "app.cGUICharaMakeIconBase", "setThumbnailTexture(via.render.TextureResourceHolder)" },
    show = { "app.cGUICharaMakeIconBase", "setThumbnailVisible(System.Boolean)" },
    number = { "app.cGUICharaMakeIconBase", "setNumber(System.Int32)" },
    fresh = { "app.cGUICharaMakeIconBase", "setNew(System.Boolean, System.Boolean)" },
    check = { "app.cGUICharaMakeIconBase", "setCheck(System.Boolean, System.Boolean, System.Boolean)" },
    active = { "app.CharaEditGUIPartsBase", "get__IsActive()" },
    cancel = { "app.CharaEditGUIThumbnailWindow", "callbackCancel(via.gui.Control, via.gui.SelectItem, System.UInt32)" },
}

local names = {
    [core.enum("app.CharaEditGUIThumbnailWindow.STYLE", "HAIR")] = "Hair",
    [core.enum("app.CharaEditGUIThumbnailWindow.STYLE", "BEARD")] = "Beard",
    [core.enum("app.CharaEditGUIThumbnailWindow.STYLE", "MOUSTACHE")] = "Moustache",
    [core.enum("app.CharaEditGUIThumbnailWindow.STYLE", "PAINT")] = "Paint",
}

local preset = core.enum("app.CharaEditGUIThumbnailWindow.STYLE", "HUNTER_PRESET")
local xx = core.enum("app.characteredit.Definition.PHYSIQUE_STYLE", "XX")
local f, grid, item_index

local function close_grid()
    if grid and grid.saved then
        grid.saved:release()
    end

    grid = nil
end

local function open(gui)
    local scene = gui:call(API.scene)
    local doll = scene and scene:get_field("HunterController")
    local controller = f.doll(doll)
    local slot = controller and f.slot(gui:get_field("_SaveIndex"))
    if not slot then
        return
    end

    local editor = f.editor
    if editor and f.same(editor.gui, gui) and f.same(editor.controller, controller) and slot == editor.slot then
        return editor
    end

    close_grid()
    local profile = f.profile(slot)

    editor = {
        gui = gui,
        doll = doll,
        slot = slot,
        controller = controller,
        choices = f.copy(profile and profile.styles),
    }

    f.editor = editor
    return editor
end

local function layer(gui)
    local select = gui:get_field("ItemSelect")
    local list = select and select:get_field("_NowInfos")
    local index = item_index or (select and select:get_field("_SelectedItemIndex"))
    if list and index and index >= 0 and index < list:call(API.count) then
        local info = list:call(API.item, index)
        local i = info and info:call(API.layer)
        if i and i >= 0 and i < 3 then
            return i
        end
    end
end

local function texture(row, controller)
    local context = controller:get_field("_Context")
    local path = context and context:get_field("_PhysiqueStyle") == xx and row.xx or row.xy
    return core.resource("via.render.TextureResource", path)
end

local function preload()
    f.load("PhysiqueCatalogue")

    for _, rows in pairs(f.data.styles) do
        for _, row in ipairs(rows) do
            core.resource("via.render.TextureResource", row.xy)

            if row.xx ~= row.xy then
                core.resource("via.render.TextureResource", row.xx)
            end
        end
    end
end

local function setup(args, state)
    close_grid()
    local kind = names[sdk.to_int64(args[3]) & 0xffffffff]
    if not kind or not f.active() then
        return
    end

    local window = sdk.to_managed_object(args[2])
    local gui = window:call(API.owner)
    local editor = gui and open(gui)
    if not editor then
        return
    end

    local key, slot = kind

    if kind == "Paint" then
        slot = layer(gui)
        if not slot then
            return
        end

        key = kind .. slot
    end

    local field = "_Owned" .. kind .. "StylesBitset"
    local original = gui:get_field(field)
    local available_field = "_Available" .. kind .. "Styles"
    local available = gui:get_field(available_field)
    local count = available and available:get_size()
    local entries = f.data.styles[kind]
    if not original or count ~= #f.data.available[kind] or not f.styles.load(kind, entries[1]) then
        return
    end

    for _, row in ipairs(entries) do
        local value = available:read_dword(0x20 + 4 * row.index)
        if value ~= row.carrier or not original:call(API.get, row.index) then
            return
        end

        texture(row, editor.controller)
    end

    local saved = slot and f.styles.capture(editor.controller, slot)
    if slot and not saved then
        return
    end

    local bits = sdk.create_instance("ace.Bitset"):add_ref()
    bits:call(API.init, count + #entries)
    local first = 0

    for i = 0, count - 1 do
        if original:call(API.get, i) then
            bits:call(API.on, i)
            first = first + 1
        end
    end

    for i = 1, #entries do
        bits:call(API.on, count + i - 1)
    end

    local selected = f.styles.lookup[kind][editor.choices[key]]
    if selected and selected.index ~= (sdk.to_int64(args[4]) & 0xffffffff) then
        editor.choices[key] = nil
        selected = nil
    end

    grid = {
        window = window,
        editor = editor,
        kind = kind,
        slot = slot,
        key = key,
        count = count,
        first = first,
        entries = entries,
        opening = true,
        selected = selected,
        saved = saved,
    }

    state.grid, state.bits, state.field = grid, bits, field
    state.old = original:add_ref()
    gui:set_field(field, bits)
end

local function after_setup(state)
    local g = state.grid
    if not g then
        return
    end

    g.editor.gui:set_field(state.field, state.old)
    state.old:release()
    state.bits:release()

    if g.selected then
        local scroll = g.window:get_field("_Grid")
        if scroll then
            scroll:call(API.select, g.first + g.selected.ordinal - 1)
        end
    end

    g.opening = false
end

local function current(args)
    return grid and grid.window:get_address() == sdk.to_int64(args[2]) and grid
end

local function map_items(args, state)
    local g = current(args)
    if not g then
        return
    end

    -- The game uses this array for both the grid and the editor callback.
    local indexes = g.window:get_field("_OwnedStyleIndexes")
    if indexes and indexes:get_size() == g.first + #g.entries then
        for i, row in ipairs(g.entries) do
            indexes:write_dword(0x20 + 4 * (g.first + i - 1), row.index)
        end
    end

    if g.selected then
        state.window, state.value = g.window, g.window:get_field("_SelectValue")
        g.window:set_field("_SelectValue", g.count + g.selected.ordinal - 1)
    end
end

local function icon(args)
    local g = current(args)
    if not g then
        return
    end

    local index = sdk.to_int64(args[3]) & 0xffffffff
    local row = g.entries[index - g.first + 1]
    if not row then
        return
    end

    local icons = g.window:get_field("_Icons")
    local item = icons and index < icons:get_size() and icons:get_element(index)
    if item then
        local file = texture(row, g.editor.controller)
        if file then
            item:call(API.texture, file)
            item:call(API.show, true)
        end

        item:call(API.number, g.count + row.ordinal - 1)
        item:call(API.check, row == g.selected, true, false)
        item:call(API.fresh, true, false)
    end

    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function check(args, state)
    local g = current(args)
    if g and g.selected then
        state.window, state.value = g.window, g.window:get_field("_SelectValue")
        g.window:set_field("_SelectValue", g.count + g.selected.ordinal - 1)
    end
end

local function after_check(state)
    if state.window then
        state.window:set_field("_SelectValue", state.value)
    end
end

local function choose(action, args, state)
    local g = current(args)
    if not g then
        return
    end

    if g.opening then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end

    local row

    if action == "cancel" then
        row = g.selected
    else
        local index = sdk.to_int64(args[5]) & 0xffffffff
        row = g.entries[index - g.first + 1]
        if row and not f.active() then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end

    local editor = g.editor
    local previous = editor.choices[g.key]
    state.grid, state.row, state.action = g, row, action
    state.changed = previous ~= (row and row.id)
    editor.choices[g.key] = row and row.id

    if action == "decide" then
        state.confirmed = g.selected ~= row
        g.selected = row
        editor.dirty = editor.dirty or state.confirmed
    elseif action == "select" and row then
        -- Preset selection emits the same event without marking a base style as checked.
        state.style = g.window:get_field("_Style")
        g.window:set_field("_Style", preset)
    end
end

local function after_choice(state)
    local g = state.grid
    if not g then
        return
    end

    if state.style then
        g.window:set_field("_Style", state.style)
    end

    if not f.active() and state.action ~= "cancel" then
        return
    end

    local controller = g.editor.controller

    if g.slot and (state.changed or state.confirmed or state.action == "cancel") then
        local saved = state.action == "cancel" and g.saved or nil
        f.styles.defaults(controller, g.slot, state.row, saved)
    end

    if state.changed or state.confirmed or state.row then
        f.apply(controller)
    end

    if state.action == "decide" and g.saved then
        f.styles.capture(controller, g.slot, g.saved)
    end
end

local function priority(args, state)
    local editor = f.editor
    if not f.active() or not editor then
        return
    end

    local dialog = sdk.to_managed_object(args[2])
    local source = dialog:get_field("currentPaintIndex")
    local target = sdk.to_int64(args[3]) & 0xffffffff
    if source < 0 or source > 2 or target > 1 or not f.same(dialog:get_field("<>4__this"), editor.gui:get_field("ItemSelect")) then
        return
    end

    -- The dialog omits the current layer (0x530bdee).
    if target >= source then
        target = target + 1
    end

    local a, b = "Paint" .. source, "Paint" .. target
    local choices = editor.choices
    if choices[a] ~= choices[b] then
        close_grid()
        choices[a], choices[b] = choices[b], choices[a]
        editor.dirty = true
        state.controller = editor.controller
    end
end

local function confirm(args, state)
    local editor = f.editor
    if f.active() and editor and editor.controller:get_address() == sdk.to_int64(args[2]) then
        state.editor = editor
    end
end

local function after_confirm(state)
    local editor = state.editor
    if editor then
        local choices = f.copy(editor.choices)

        if grid and grid.editor == editor then
            choices[grid.key] = grid.selected and grid.selected.id
        end

        f.styles.prune(editor.controller, choices)
        local profile = f.profile(editor.slot)
        for key, id in pairs(profile and profile.styles or {}) do
            if choices[key] ~= id then
                editor.dirty = true
            end
        end

        if editor.dirty then
            f.save(editor.slot, "styles", choices)
            editor.choices = choices
            editor.confirmed = true
            editor.dirty = false
        end
    end
end

return function(fashion)
    f = fashion
    require("ascendance.fashion_styles")(f)

    f.restore_editor = function()
        if grid and grid.window:call(API.active) then
            grid.window:call(API.cancel, nil, nil, 0)
        end

        close_grid()
    end

    f.hook({ "app.GUI010300", "onOpen()" }, function(args, state)
        state.gui = sdk.to_managed_object(args[2])

        if f.active() then
            preload()
        end
    end, function(state)

        if f.active() and state.gui then
            local editor = open(state.gui)
            if editor and next(editor.choices) then
                f.apply(editor.controller)
            end
        end
    end)

    f.hook({ "app.GUI010300", "onClose()" }, function(args)
        if f.editor and f.editor.gui:get_address() == sdk.to_int64(args[2]) then
            local editor = f.editor
            close_grid()
            f.editor = nil

            if editor.confirmed and editor.slot == f.slot() then
                f.apply(f.controller(f.hunter()))
            end
        end
    end)

    f.hook({ "app.CharaEditGUIItemSelect", "callbackCharacterEditDecide(via.gui.Control, via.gui.SelectItem, System.UInt32)" }, function(args)
        item_index = sdk.to_int64(args[5]) & 0xffffffff
    end, function()

        item_index = nil
    end)

    f.hook({
        "app.CharaEditGUIThumbnailWindow",
        "setupAfterOpened(app.CharaEditGUIThumbnailWindow.STYLE, System.Int32, System.Int32, System.Action`2<System.Int32,app.CharaEditGUIThumbnailWindow.SELECT_TYPE>, System.Func`2<System.Int32,System.Int32>)"
    }, setup, after_setup)

    f.hook({ "app.CharaEditGUIThumbnailWindow", "updateItems(via.gui.SelectItem[])" }, map_items, after_check)
    f.hook({ "app.CharaEditGUIThumbnailWindow", "updateIconNewMark(System.Int32)" }, icon)
    f.hook({ "app.CharaEditGUIThumbnailWindow", "updateIconChecks()" }, check, after_check)

    f.hook({ "app.CharaEditGUIThumbnailWindow", "callbackSelect(via.gui.Control, via.gui.SelectItem, System.UInt32, System.Int32)" }, function(args, state)
        return choose("select", args, state)
    end, after_choice)

    f.hook({ "app.CharaEditGUIThumbnailWindow", "callbackDecide(via.gui.Control, via.gui.SelectItem, System.UInt32)" }, function(args, state)
        return choose("decide", args, state)
    end, after_choice)

    f.hook({ "app.CharaEditGUIThumbnailWindow", "callbackCancel(via.gui.Control, via.gui.SelectItem, System.UInt32)" }, function(args, state)
        return choose("cancel", args, state)
    end, after_choice)

    f.hook({ "app.CharaEditGUIItemSelect.<>c__DisplayClass134_0", "<requestHunterPaintPriorityDialog>b__0(System.Int32)" }, priority, function(state)
        f.apply(state.controller)
    end)

    f.hook({ "app.mcCharaMakeController", "saveSaveData(System.Int32, System.Int32)" }, confirm, after_confirm)
end
