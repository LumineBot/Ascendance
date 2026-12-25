local core = require("ascendance.core")
local badge = {}

local atlas = "ascendance/quest/badge/atlas.uvs"
badge.resources = { { "via.uvsequence.UVSequenceResource", atlas } }

local bindings = {
    update = { "app.GUI050000QuestListParts.cQuestItemUpdater",
        "updateQuestItem(app.GUI050000, via.gui.SelectItem, app.cGUIQuestViewData)" },
    destroy = { "app.GUI050000QuestListParts", "onDestroy()" },
    detail = { "app.cGUIPartsGUI060102PageQuestBase", "setupCommonQuestInfo(app.cGUIQuestViewData)" },
    detail_owner = { "app.cGUIPartsGUI060102PageBase", "get__MyOwner()" },
    rank = { "app.cGUIPartsGUI060102PageQuestBase", "get__PathQuestRank()" },
    name = { "via.gui.GUIPath", "op_Implicit(via.gui.GUIPath)" },
    find = { "via.gui.Control", "getObject(System.String, System.Type)" },
    close = { "app.GUI060102", "onClose()" },
    active = { "app.cGUIQuestViewData", "get_ActiveQuestData()" },
    level = { "app.cGUIQuestViewData", "get_QuestLv()" },
    number = { "app.GUIBaseApp",
        "setMessageApp(via.gui.Text, app.MessageDef.DIRECT, System.Int32, System.Func`2<System.String,System.String>)" },
    language = { "via.gui.GUISystem", "get_MessageLanguage()" },
    copy = { "via.gui.Control", "duplicate(System.String)" },
    parent = { "via.gui.PlayObject", "get_Parent()" },
    add = { "via.gui.TransformObject", "addChild(via.gui.PlayObject)" },
    play = { "via.gui.Control", "set_Play(System.Boolean)" },
    remove = { "via.gui.PlayObject", "remove()" },
    hidden = { "via.gui.PlayObject", "get_ForceInvisible()" },
    hide = { "via.gui.PlayObject", "set_ForceInvisible(System.Boolean)" },
    visible = { "via.gui.PlayObject", "get_Visible()" },
    show = { "via.gui.PlayObject", "set_Visible(System.Boolean)" },
    move = { "via.gui.TransformObject", "set_Position(via.vec3)" },
    rotate = { "via.gui.TransformObject", "set_Rotation(via.vec3)" },
    position = { "via.gui.Rect", "set_Position(via.vec3)" },
    size = { "via.gui.Rect", "set_Size(via.Size)" },
    anchor = { "via.gui.Rect", "set_ControlPoint(via.gui.ControlPoint)" },
    uv = { "via.gui.Texture", "set_UVSequence(via.uvsequence.UVSequenceResourceHolder)" },
    sequence = { "via.gui.Texture", "set_UVSequenceNo(System.UInt32)" },
    pattern = { "via.gui.Texture", "set_UVPatternNo(System.UInt32)" },
    current = { "via.gui.Texture", "get_UVSequence()" },
    path = { "via.ResourceHolder", "get_ResourcePath()" },
    message = { "via.gui.Text", "set_Message(System.String)" },
    origin = { "via.gui.Text", "get_Position()" },
    alignment = { "via.gui.Text", "get_LetterAlignment()" },
    extent = { "via.gui.Text", "get_RegionSize()" },
    align = { "via.gui.Text", "set_LetterAlignment(via.gui.LetterAlignment)" },
    text_position = { "via.gui.Text", "set_Position(via.vec3)" },
    region = { "via.gui.Text", "set_RegionSize(via.Size)" },
    ruby = { "via.gui.Text", "set_RubyAutoCenter(System.Boolean)" },
    color = { "via.gui.Text", "set_Color(via.Color)" },
    distance = { "via.gui.Text", "set_DistanceFieldColor(via.Color)" },
}

local API = core.api(bindings)
local color = sdk.find_type_definition("via.Color")
local size = sdk.find_type_definition("via.Size")
local number = core.enum("app.MessageDef.DIRECT", "NUM_GENERAL")
local left = core.enum("via.gui.LetterAlignment", "LeftCenter")
local center = core.enum("via.gui.LetterAlignment", "CenterCenter")
local corner = core.enum("via.gui.ControlPoint", "LeftTop")
local russian = core.enum("via.Language", "Russian")
local arabic = core.enum("via.Language", "Arabic")
local texture, language, path_name, rank_path
local installed = {}
local owners, rows = {}, {}

local function dimensions(w, h)
    local value = ValueType.new(size)
    value:set_field("w", w)
    value:set_field("h", h)
    return value
end

local function image(rect, pattern, x, y, w, h)
    rect:call(API.show, true)
    rect:call(API.pattern, 0)
    rect:call(API.sequence, 0)
    rect:call(API.uv, texture)
    local current = rect:call(API.current)
    assert(current and current:call(API.path):lower() == atlas, "badge texture unavailable")
    rect:call(API.pattern, pattern)
    rect:call(API.position, Vector3f.new(x, y, 0))
    rect:call(API.size, dimensions(w, h))
end

local function remove_badge(row)
    if row.position then
        row.num:call(API.text_position, row.position)

        if not row.detail then
            row.num:call(API.align, row.align)
            row.num:call(API.region, row.region)
        end
    end

    for _, child in ipairs(row.hidden) do
        child.object:call(API.hide, child.hidden)
        child.object:call(API.show, child.visible)
    end

    if row.panel then
        row.panel:call(API.remove)
    end
end

local grid = { "PNL_QuestRank", "tex_tag" }
local detail = { "tex_Rank", "PNL_Rank_high", "tex_tag", "s9g_blurMaskLR_lib" }

local function draw(row, gui)
    -- updateQuestItem and setupCommonQuestInfo both rewrite the original number.
    gui:call(API.number, row.num, number, row.level - 10, nil)
    row.num:call(API.text_position, row.offset)

    for _, child in ipairs(row.hidden) do
        child.object:call(API.hide, true)
        child.object:call(API.show, false)
    end
end

local function attach(row)
    local panel = row.panel

    for _, name in ipairs(row.detail and detail or grid) do
        local child = assert(core.find_control(row.tag, name))

        row.hidden[#row.hidden + 1] = {
            object = child,
            hidden = child:call(API.hidden),
            visible = child:call(API.visible),
        }
    end

    panel:call(API.play, false)
    panel:call(API.move, Vector3f.new(0, 0, 0))
    panel:call(API.rotate, Vector3f.new(0, 0, row.detail and 0 or -1))
    panel:call(API.hide, false)
    panel:call(API.show, true)

    assert(row.tag:call(API.add, panel) and core.same(panel:call(API.parent), row.tag), "rank panel unavailable")
end

local function tint(rgba)
    local value = ValueType.new(color)
    value:set_field("rgba", rgba)
    return value
end

local function initial(lang)
    return lang == russian and "М" or lang == arabic and "م" or "M"
end

function badge.atlas()
    return texture
end

function badge.initial()
    return initial(language:call(nil))
end

-- UI050000 PNL_LevelTag state 1. txt_M shares the style of txt_Num.
local function render_grid(panel, text)
    local find = core.find_control
    local rank = find(panel, "PNL_QuestRank")
    rank:call(API.play, false)
    rank:call(API.show, true)
    rank:call(API.move, Vector3f.new(-12, 1, 0))
    find(rank, "tex_QuestRank_00"):call(API.hide, true)
    image(find(rank, "tex_QuestRank_01"), 0, 11, 0, 23, 23)
    local ribbon = find(panel, "tex_tag")
    ribbon:call(API.anchor, corner)
    image(ribbon, 1, -58, -19, 109, 40)

    text:call(API.align, center)
    text:call(API.color, tint(0xff1dc2f2))
    text:call(API.text_position, Vector3f.new(-27, 1, 0))
    text:call(API.region, dimensions(22, 33))
end

-- UI060102 PNL_QuestRank pattern 1 (beta 0xd12f383).
local function render_detail(panel, text)
    local find = core.find_control
    find(panel, "PNL_Rank_high"):call(API.hide, true)
    find(panel, "s9g_blurMaskLR_lib"):call(API.hide, true)
    image(find(panel, "tex_Rank"), 0, 4, 0, 28, 28)
    image(find(panel, "tex_tag"), 2, 0, 0, 104, 44)
    text:call(API.color, tint(0xfffdfdfd))
    text:call(API.distance, tint(0xff0000ff))
    text:call(API.text_position, Vector3f.new(-24, 0, 0))
    text:call(API.region, dimensions(25, 33))
end

local function render(row, gui)
    local label = row.detail and "txt_QuestRank" or "txt_Num"
    row.num = assert(core.find_control(row.tag, label))
    row.panel = assert(row.tag:call(API.copy, row.detail and "AscendanceDetailRank" or "AscendanceRank"))
    attach(row)

    local text = assert(core.find_control(row.panel, label))

    if row.detail then
        render_detail(row.panel, text)
        row.offset = Vector3f.new(30, 0, 0)
    else
        render_grid(row.panel, text)
        row.offset = Vector3f.new(20, 1, 0)
        row.align = row.num:call(API.alignment)
        row.region = row.num:call(API.extent)
    end

    text:call(API.show, true)
    text:call(API.ruby, true)
    text:call(API.message, initial(row.lang))

    row.position = row.num:call(API.origin)

    if not row.detail then
        row.num:call(API.align, left)
        row.num:call(API.region, dimensions(23, 33))
    end

    draw(row, gui)
end

local function owner(active)
    for matches in pairs(owners) do
        if core.guard("rank badge ownership", matches, active) == true then
            return matches
        end
    end
end

local function update(saved)
    local item, view = saved.item, saved.view
    if not item then
        return
    end

    local key = item:get_address()
    local previous = rows[key]
    local active = view and view:call(API.active)
    local matches = active and owner(active)
    local level = matches and (owners[matches] or view:call(API.level))

    -- GUI050000QuestListParts.cQuestItemUpdater.updateQuestItem (beta 0x63bd3b8, 0x63bdeb3).
    if not level or level < 11 then
        matches = nil
    end

    local screen = saved.detail
    if matches and not screen then
        local gui = saved.gui
        local parts = gui and gui:get_type_definition():is_a("app.GUI050000") and gui:get_field("_QuestListParts")
        if parts then
            screen = parts:get_address()
        else
            matches = nil
        end
    end

    local lang = matches and language:call(nil)
    local tag = matches and (saved.detail and item or core.find_control(item, "PNL_icon/PNL_Level/PNL_LevelTag"))

    if previous then
        if previous.owner == matches and previous.screen == screen and previous.level == level and previous.lang == lang
            and core.same(previous.tag, tag) and core.same(previous.panel:call(API.parent), tag) then
            draw(previous, saved.gui)
            return
        end

        remove_badge(previous)
        rows[key] = nil
    end

    if matches then
        if tag then
            local row = { tag = tag, owner = matches, level = level, lang = lang, detail = saved.detail, screen = screen, hidden = {} }
            local ok, reason = pcall(render, row, saved.gui)
            if not ok then
                remove_badge(row)
                error(reason)
            end

            rows[key] = row
        end
    end
end

local function clear(matches, screen)
    for key, row in pairs(rows) do
        if (matches and row.owner == matches) or (screen and row.screen == screen) then
            core.guard("remove rank badge", remove_badge, row)
            rows[key] = nil
        end
    end
end

local function draw_detail(saved)
    local page = saved.page
    if not page or not page:get_type_definition():is_a("ace.cGUIPartsBase") then
        return
    end

    local gui = page:call(API.detail_owner)
    local root = page:get_field("_Control")
    if gui and root then
        local path = path_name:call(nil, rank_path:call(nil))
        local tag = path and root:call(API.find, path, sdk.typeof("via.gui.Panel"))
        assert(tag, "detail rank panel unavailable")
        update({ item = tag, gui = gui, view = saved.view, detail = gui:get_address() })
    end
end

local function method(key)
    return sdk.find_type_definition(bindings[key][1]):get_method(API[key])
end

local function hook(key, before, after)
    if not installed[key] then
        -- 0x9d5a620 forwards to the shared event detach at 0x5f07910.
        sdk.hook(method(key), before, after, key == "destroy")
        installed[key] = true
    end
end

function badge.install()
    if not installed.update then
        language, path_name, rank_path = method("language"), method("name"), method("rank")

        hook("destroy", function(args)
            clear(nil, sdk.to_int64(args[2]))
        end)

        hook("close", function(args)
            clear(nil, sdk.to_int64(args[2]))
        end)

        hook("detail", function(args)
            if next(owners) then
                local saved = thread.get_hook_storage()
                saved.page = sdk.to_managed_object(args[2])
                saved.view = sdk.to_managed_object(args[3])
            end
        end, function(retval)

            core.guard("quest detail badge", draw_detail, thread.get_hook_storage())
            return retval
        end)

        hook("update", function(args)
            if next(owners) then
                local saved = thread.get_hook_storage()
                saved.gui = sdk.to_managed_object(args[2])
                saved.item = sdk.to_managed_object(args[3])
                saved.view = sdk.to_managed_object(args[4])
            end
        end, function(retval)

            core.guard("quest rank badge", update, thread.get_hook_storage())
            return retval
        end)

    end

    return true
end

function badge.prepare(matches, displayLevel)
    for key in pairs(bindings) do
        if not API[key] then
            return nil, "missing badge binding " .. key
        end
    end

    if not (type(matches) == "function" and color and size and number and left and center and corner and russian and arabic) then
        return nil, "missing rank badge settings"
    end

    if displayLevel ~= nil and (math.type(displayLevel) ~= "integer" or displayLevel < 11) then
        return nil, "invalid master quest level"
    end

    if not installed.ready then
        texture = core.resource(badge.resources[1][1], atlas)
        local path = texture and texture:call(API.path)
        if not path or path:lower() ~= atlas then
            return nil, "rank badge unavailable"
        end

        badge.install()
        installed.ready = true
    end

    owners[matches] = displayLevel or false
    return true
end

function badge.cleanup(matches)
    if matches then
        owners[matches] = nil
        clear(matches)
    end
end

return badge
