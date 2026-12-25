local core = require("ascendance.core")

local API = core.api {
    outfit = { "app.user_data.PhysiqueCatalogue", "get_OutfitCatalogue()" },
    Hair = { "app.user_data.OutfitCatalogue", "get_HairStyleCatalogue()" },
    Beard = { "app.user_data.OutfitCatalogue", "get_BeardStyleCatalogue()" },
    Moustache = { "app.user_data.OutfitCatalogue", "get_MoustacheStyleCatalogue()" },
    Paint = { "app.user_data.OutfitCatalogue", "get_PaintStyleCatalogue()" },
    key = { "app.user_data.HairStyleCatalogue.cEntry", "get_Key()" },
    path = { "via.UserData", "get_Path()" },
    object = { "via.Component", "get_GameObject()" },
    context = { "app.characteredit.CharacterEditContext", "get_PhysiqueStyle()" },
    appearance = { "app.mcCharaMakeController", "get_HunterAppearance()" },
    paint = { "app.characteredit.cPaint", "load(app.cPaintStyleData)" },
    copy = { "app.characteredit.cPaint", "load(app.characteredit.cBaseEdit)" },
    fit = { "app.HairAdjustController", "setHairStyle(app.characteredit.Definition.HAIR_STYLE)" },
}

local types = {
    Hair = "app.characteredit.protagonist.cHairExchangablePartEdit",
    Beard = "app.characteredit.protagonist.cBeardExchangablePartEdit",
    Moustache = "app.characteredit.protagonist.cMoustacheExchangablePartEdit",
    Paint = "app.characteredit.basic.cPaintAExchangableEdit",
}

local lookups = {
    Hair = { "app.characteredit.protagonist.cHairExchangablePartEdit", "tryGet(app.characteredit.CharacterEditContext, via.Prefab)" },
    Beard = { "app.characteredit.protagonist.cBeardExchangablePartEdit", "tryGet(app.characteredit.CharacterEditContext, via.Prefab)" },
    Moustache = { "app.characteredit.protagonist.cMoustacheExchangablePartEdit", "tryGet(app.characteredit.CharacterEditContext, via.Prefab)" },
    Paint = { "app.characteredit.basic.cPaintExchangableEdit", "tryGet(app.characteredit.CharacterEditContext, app.cPaintStyleData)" },
}

local f
local lookup, proxies, contexts = {}, {}, {}
local fields = { Hair = "_HairStyle", Beard = "_BeardStyle", Moustache = "_MoustacheStyle" }

local function load_entry(kind, row)
    if not row then
        return
    end

    if not proxies[row] then
        local catalog = f.load("PhysiqueCatalogue")
        local outfit = catalog and catalog:call(API.outfit)
        local styles = outfit and outfit:call(API[kind])
        local entries = styles and styles:get_field("_Entries")
        local entry = entries and entries:get_element(row.ordinal - 1)
        if not entry or not styles:get_field("_Table") then
            return
        end

        local edit = sdk.create_instance(types[kind]):add_ref()
        edit:set_field("_Value", entry:call(API.key))
        proxies[row] = { edit = edit, style = entry:get_field("_Value") }
    end

    return proxies[row]
end

local function context_for(physique)
    if not contexts[physique] then
        local context = sdk.create_instance("app.characteredit.CharacterEditContext", true):add_ref()
        context:set_field("_Catalogue", f.load("PhysiqueCatalogue"))
        context:set_field("_PhysiqueStyle", physique)
        contexts[physique] = context
    end

    return contexts[physique]
end

local function current(context)
    local editor = f.editor
    if editor and f.same(editor.controller:get_field("_Context"), context) then
        return editor.choices, editor.controller
    end

    local profile = f.profile()
    if not profile or not profile.styles then
        return
    end

    local controller = f.controller(f.hunter())
    if controller and f.same(controller:get_field("_Context"), context) then
        return profile.styles, controller
    end

    local preview = f.preview and f.preview.controller
    if preview and f.same(preview:get_field("_Context"), context) then
        return profile.styles, preview
    end
end

local function paint_styles(appearance)
    local list = appearance and appearance:get_field("_PaintStyles")
    return list and list:get_field("_Styles")
end

local function paint_key(appearance, edit)
    local styles = paint_styles(appearance)
    if styles then
        for i = 0, styles:get_size() - 1 do
            if f.same(styles:get_element(i), edit) then
                return "Paint" .. i
            end
        end
    end
end

local function matches(edit, row)
    local value = edit and row and edit:get_field("_Value")
    return value and value:get_field("_Value") == row.fixed
end

local function prune(controller, choices)
    local appearance = controller:call(API.appearance)
    if not appearance then
        return
    end

    local styles = paint_styles(appearance)

    for key, id in pairs(choices) do
        local index = tonumber(key:match("^Paint(%d+)$"))
        local kind = index and "Paint" or key
        local row = lookup[kind] and lookup[kind][id]
        local edit

        if index then
            edit = styles and index < styles:get_size() and styles:get_element(index)
        elseif row and fields[key] then
            edit = appearance:get_field(fields[key])
        end

        if not matches(edit, row) then
            choices[key] = nil
        end
    end
end

local function replace(kind, args)
    if not f.active() or not (f.editor or core.cfg.fashion) then
        return
    end

    local context = sdk.to_managed_object(args[3])
    local choices, owner = current(context)
    if not choices then
        return
    end

    local edit = sdk.to_managed_object(args[2])
    local key = kind

    if kind == "Paint" then
        key = paint_key(owner:call(API.appearance), edit)
    end

    local row = lookup[kind][choices[key]]
    if not matches(edit, row) then
        return
    end

    -- Only the lookup sees the private key. The editor and player retain their base game values.
    local proxy = load_entry(kind, row)
    if proxy then
        local private = context_for(context:call(API.context))
        args[2] = sdk.to_ptr(proxy.edit:get_address())
        args[3] = sdk.to_ptr(private:get_address())
    end
end

local function hair_for(controller)
    local owner = controller:get_field("_OwnerObj")
    local editor = f.editor
    if editor and f.same(owner, editor.doll:call(API.object)) then
        return lookup.Hair[editor.choices.Hair]
    end

    local profile = f.profile()
    local row = profile and profile.styles and lookup.Hair[profile.styles.Hair]
    if not row then
        return
    end

    local preview = f.preview
    if preview and preview.doll and f.same(owner, preview.doll:call(API.object)) then
        return row
    end

    if f.same(controller:get_field("_HunterCharacter"), f.hunter()) then
        return row
    end
end

local fitting, helmets = {}, {}

local function begin_fit(args, state)
    if not next(fitting) and not (f.editor or core.cfg.fashion) then
        return
    end

    local id = f.thread_id()
    state.id, state.old = id, fitting[id]
    fitting[id] = nil

    local controller = sdk.to_managed_object(args[2])
    local row = hair_for(controller)
    local list = controller:get_field("_AdjustList")
    local address = controller:get_address()

    if not row or not list or (sdk.to_int64(args[3]) & 0xffffffff) ~= row.carrier then
        helmets[address] = nil
        return
    end

    helmets[address] = controller

    if f.active() then
        fitting[id] = { row = row, list = list }
    end
end

local function end_fit(state)
    if state.id then
        fitting[state.id] = state.old
    end
end

local function adjust(args, state)
    local fit = next(fitting) and fitting[f.thread_id()]
    if not fit or fit.list:get_address() ~= sdk.to_int64(args[2]) or fit.row.carrier ~= (sdk.to_int64(args[3]) & 0xffffffff) then
        return
    end

    local path = fit.list:call(API.path)
    if path then
        path = path:lower():gsub("\\", "/"):gsub("^@", ""):gsub("^natives/stm/", ""):gsub("%.user%.3$", ".user")
        local params = f.data.adjust[path]
        local resource = params and params[fit.row.id]
        local wanted = resource and f.load("HairAdjustParam", resource)
        state.result = sdk.to_ptr(wanted and wanted:get_address() or 0)
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function refresh()
    for _, helmet in pairs(helmets) do
        helmet:call(API.fit, helmet:get_field("_HairStyle"))
    end
end

local function paint(controller, index)
    local appearance = controller:call(API.appearance)
    local edits = appearance and appearance:get_field("_Paints")
    local paints = edits and edits:get_field("_Paints")
    if paints and index >= 0 and index < paints:get_size() then
        return paints:get_element(index)
    end
end

local function capture(controller, index, saved)
    local target = paint(controller, index)
    if target then
        -- Both cPaint base classes are abstract. Keep the layer's concrete type.
        local copy = saved or sdk.create_instance(target:get_type_definition():get_full_name())
        if copy then
            copy:call(API.copy, target)
            return saved or copy:add_ref()
        end
    end
end

local function defaults(controller, index, row, saved)
    local target = paint(controller, index)
    if not target then
        return
    end

    if saved then
        target:call(API.copy, saved)
    elseif row then
        local entry = load_entry("Paint", row)
        if entry then
            target:call(API.paint, entry.style)
        end
    end
end

return function(fashion)
    f = fashion
    f.styles = { lookup = lookup, load = load_entry, capture = capture, defaults = defaults, prune = prune, refresh = refresh }

    for kind, rows in pairs(f.data.styles) do
        lookup[kind] = {}

        for i, row in ipairs(rows) do
            lookup[kind][row.id] = row
            row.ordinal = i
        end

        f.hook(lookups[kind], function(args)
            replace(kind, args)
        end)
    end

    f.hook({ "app.HairAdjustController", "setHairStyle(app.characteredit.Definition.HAIR_STYLE)" }, begin_fit, end_fit)

    f.hook({ "app.user_data.HairAdjustList", "getParam(app.characteredit.Definition.HAIR_STYLE)" }, adjust, function(state)
        return state.result
    end)

    f.hook({ "app.HairAdjustController", "doOnDestroy()" }, function(args)
        helmets[sdk.to_int64(args[2])] = nil
    end)
end
