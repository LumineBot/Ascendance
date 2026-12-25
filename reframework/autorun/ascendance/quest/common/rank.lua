local core = require("ascendance.core")
local rank = {}

local bindings = {
    result = { "app.cGUIPartsQuestResultTitle", "setQuestInfo()" },
    destroy = { "app.cGUIPartsQuestResultTitle", "onDestroy()" },
    title = { "app.cGUIPartsQuestResultTitle", "get__PathResultTitle()" },
    result_path = { "via.gui.asset.ui070001._PNL_result_title_", "get_PNL_level()" },
    result_owner = { "app.cGUIPartsQuestResultTitle", "get__MyOwner()" },
    result_level = { "app.cGUIQuestResultInfo", "get_QuestLevel()" },
    set_result_level = { "app.cGUIQuestResultInfo", "set_QuestLevel(System.Int32)" },
    path = { "via.gui.GUIPath", "op_Implicit(via.gui.GUIPath)" },
    find = { "via.gui.Control", "getObject(System.String, System.Type)" },
    object = { "via.gui.Control", "getObject(System.String)" },
    name = { "via.gui.PlayObject", "get_Name()" },
    copy = { "via.gui.Control", "duplicate(System.String)" },
    play = { "via.gui.Control", "set_Play(System.Boolean)" },
    parent = { "via.gui.PlayObject", "get_Parent()" },
    add = { "via.gui.TransformObject", "addChild(via.gui.PlayObject)" },
    remove = { "via.gui.PlayObject", "remove()" },
    hidden = { "via.gui.PlayObject", "get_ForceInvisible()" },
    hide = { "via.gui.PlayObject", "set_ForceInvisible(System.Boolean)" },
    show = { "via.gui.PlayObject", "set_Visible(System.Boolean)" },
    scale = { "via.gui.TransformObject", "set_Scale(via.vec3)" },
    move = { "via.gui.TransformObject", "set_Position(via.vec3)" },
    rotate = { "via.gui.TransformObject", "set_Rotation(via.vec3)" },
    tint = { "via.gui.Control", "set_ColorScale(via.Float4)" },
    color = { "via.gui.Rect", "set_Color(via.Color)" },
    position = { "via.gui.Rect", "set_Position(via.vec3)" },
    size = { "via.gui.Rect", "set_Size(via.Size)" },
    uv = { "via.gui.Texture", "set_UVSequence(via.uvsequence.UVSequenceResourceHolder)" },
    current = { "via.gui.Texture", "get_UVSequence()" },
    resource = { "via.ResourceHolder", "get_ResourcePath()" },
    sequence = { "via.gui.Texture", "set_UVSequenceNo(System.UInt32)" },
    pattern = { "via.gui.Texture", "set_UVPatternNo(System.UInt32)" },
    text_position = { "via.gui.Text", "set_Position(via.vec3)" },
    region = { "via.gui.Text", "set_RegionSize(via.Size)" },
    ruby = { "via.gui.Text", "set_RubyAutoCenter(System.Boolean)" },
    text_color = { "via.gui.Text", "set_Color(via.Color)" },
    distance = { "via.gui.Text", "set_DistanceFieldColor(via.Color)" },
    message = { "via.gui.Text", "set_Message(System.String)" },
    label = { "app.GUIBaseApp", "setMessageApp(via.gui.Text, System.Guid, System.Func`2<System.String,System.String>)" },
}

local API = core.api(bindings)
local color = sdk.find_type_definition("via.Color")
local size = sdk.find_type_definition("via.Size")
local float = sdk.find_type_definition("via.Float4")
local owners, rows, hooks = {}, {}, {}

local function value(ty, fields)
    local object = ValueType.new(ty)

    for key, part in pairs(fields) do
        object:set_field(key, part)
    end

    return object
end

local function method(key)
    return sdk.find_type_definition(bindings[key][1]):get_method(API[key])
end

local function panel(parts)
    local level = method("title"):call(nil):call(API.result_path)
    local path = method("path"):call(nil, level)
    local tag = parts:get_field("_Control"):call(API.find, path, sdk.typeof("via.gui.Panel"))
    assert(tag and tag:call(API.name) == "PNL_level", "missing rank panel")
    return tag
end

local function child(parent, name)
    return assert(parent:call(API.object, name), name)
end

local function add(parent, object)
    assert(parent:call(API.add, object) and core.same(object:call(API.parent), parent), "rank child unavailable")
end

local function release(row)
    for i = #row.hidden, 1, -1 do
        row.hidden[i]:call(API.hide, false)
        row.hidden[i] = nil
    end

    if row.donor then
        row.donor:call(API.remove)
        row.donor = nil
    end

    if row.base then
        row.base:call(API.remove)
        row.base = nil
    end
end

local function clear(key)
    local row = rows[key]
    if row then
        release(row)
        rows[key] = nil
    end
end

local function hide(row, object)
    if object:call(API.hidden) == false then
        row.hidden[#row.hidden + 1] = object
        object:call(API.hide, true)
    end
end

local function star(image, spec, x, w, h)
    image:call(API.pattern, 0)
    image:call(API.sequence, 0)
    image:call(API.uv, spec.texture)
    local current = image:call(API.current)
    assert(current and current:call(API.resource) == spec.texture:call(API.resource), "rank atlas unavailable")
    image:call(API.sequence, spec.sequence or 12)
    image:call(API.pattern, spec.pattern or 2)
    image:call(API.position, Vector3f.new(x, 0, 0))
    image:call(API.size, value(size, { w = w, h = h }))
    image:call(API.color, value(color, { rgba = 0xffffffff }))
    image:call(API.show, true)
end

local function marker(row, gui, source, name, x, w, rgba)
    row.donor = assert(source:call(API.copy, "AscendanceRankText"))
    row.donor:call(API.play, false)
    local text = child(row.donor, name)
    add(row.base, text)
    row.donor:call(API.remove)
    row.donor = nil
    text:call(API.text_position, Vector3f.new(x, 0, 0))
    text:call(API.region, value(size, { w = w, h = 33 }))
    text:call(API.ruby, true)
    text:call(API.distance, value(color, { rgba = 0xff0000ff }))
    text:call(API.text_color, value(color, { rgba = rgba }))

    if row.spec.initial then
        assert(type(row.initial) == "string" and #row.initial > 0, "rank initial unavailable")
        text:call(API.message, row.initial)
    else
        gui:call(API.label, text, row.spec.marker, nil)
    end

    text:call(API.show, true)
end

-- UI070001 PNL_level, pattern 1. txt_M interpolates between frames 1 and 10.
local function result(row, gui, level)
    local tag, base = row.tag, row.base
    local title = tag:call(API.parent)
    assert(title:call(API.name) == "PNL_result_title", "unexpected quest title")
    child(base, "tex_QuestRank_00"):call(API.hide, true)
    star(child(base, "tex_QuestRank_01"), row.spec, 13, 26 * level, 26)
    marker(row, gui, title, "txt_result_info", -13 - 118 * (level - 1) / 9, 26, 0xff1dc2f2)
    hide(row, child(tag, "tex_QuestRank_00"))
    hide(row, child(tag, "tex_QuestRank_01"))
end

local function render(row, gui)
    local base = assert(row.tag:call(API.copy, "AscendanceQuestRank"))
    row.base = base
    base:call(API.play, false)
    base:call(API.move, Vector3f.new(0, 0, 0))
    base:call(API.rotate, Vector3f.new(0, 0, 0))
    base:call(API.scale, Vector3f.new(1, 1, 1))
    base:call(API.tint, value(float, { x = 1, y = 1, z = 1, w = 1 }))
    base:call(API.show, true)
    result(row, gui, row.spec.level - 10)
    add(row.tag, base)
end

local function resolve(parts)
    local info = parts:get_field("_QuestResultInfo")
    if info then
        for ticket, spec in pairs(owners) do
            if spec.results.matches(ticket, info) and info:call(API.result_level) == spec.nativeLevel then
                return spec, info
            end
        end
    end
end

local function update(parts)
    if not parts then
        return
    end

    local key = parts:get_address()
    local spec = resolve(parts)
    local initial = spec and spec.initial and spec.initial()
    if rows[key] and rows[key].spec == spec and rows[key].initial == initial then
        return
    end

    clear(key)

    if not spec then
        return
    end

    local gui = parts:call(API.result_owner)
    local tag = panel(parts)
    if not gui or tag:call(API.hidden) ~= false then
        return
    end

    local row = { spec = spec, tag = tag, initial = initial, hidden = {} }
    rows[key] = row
    local ok, reason = pcall(render, row, gui)
    if not ok then
        clear(key)
        error(reason)
    end
end

local function forget(args)
    if next(rows) then
        local parts = sdk.to_managed_object(args[2])
        if parts then
            core.guard("remove quest rank", clear, parts:get_address())
        end
    end
end

local function install(key, before, after)
    if not hooks[key] then
        sdk.hook(method(key), before, after)
        hooks[key] = true
    end
end

local function capture(args)
    if next(owners) or next(rows) then
        local saved = thread.get_hook_storage()
        saved.parts = sdk.to_managed_object(args[2])
        if saved.parts then
            local spec, info = resolve(saved.parts)

            -- Base 0x4c6c9a3 seeks the 10-frame PNL_level before the badge is drawn.
            if spec and spec.nativeLevel > 10 then
                saved.info, saved.level, saved.frame = info, spec.nativeLevel, spec.level - 10
                info:call(API.set_result_level, saved.frame)
            end
        end
    end
end

local function draw(retval)
    local saved = thread.get_hook_storage()
    if saved.info and saved.info:call(API.result_level) == saved.frame then
        saved.info:call(API.set_result_level, saved.level)
    end

    core.guard("quest rank", update, saved.parts)
    return retval
end

local function index(value)
    return value == nil or math.type(value) == "integer" and value >= 0 and value <= 0xffffffff
end

function rank.install()
    install("destroy", forget)
    install("result", capture, draw)
    return true
end

function rank.prepare(ticket, spec)
    for key in pairs(bindings) do
        if not API[key] then
            return nil, "missing rank binding " .. key
        end
    end

    if not (ticket and not owners[ticket] and spec and spec.texture and color and size and float
        and (spec.marker and spec.initial == nil or not spec.marker and type(spec.initial) == "function")
        and index(spec.sequence) and index(spec.pattern)
        and spec.results and type(spec.results.matches) == "function"
        and math.type(spec.nativeLevel) == "integer" and math.type(spec.level) == "integer"
        and spec.level >= 11 and spec.level <= 20) then
        return nil, "invalid rank owner"
    end

    rank.install()
    owners[ticket] = spec
    return true
end

function rank.cleanup(ticket)
    local spec = owners[ticket]
    if not spec then
        return false
    end

    for key, row in pairs(rows) do
        if row.spec == spec then
            clear(key)
        end
    end

    owners[ticket] = nil
    return true
end

return rank
