local core = require("ascendance.core")
local refs = require("ascendance.eyrie.refs")
local icon = {}

local API = core.api {
    set_icon = { "app.GUI020001PanelParams", "setIcon(via.gui.Panel, via.gui.Panel, via.gui.Panel)" },
    category = { "app.GUI020001PanelParams", "get_ObjectCategory()" },
    id = { "app.GUI020001PanelParams", "get_GimmickID()" },
    set_nearby = { "app.GUI020200PartsItem", "setIcon(app.GUI020200Info, via.gui.Panel, via.gui.Panel, via.gui.Panel)" },
    nearby_id = { "app.GUI020200Info", "getGimmickID()" },
    count = { "via.gui.Material", "get_MaterialParamsCount()" },
    sequence = { "via.gui.Material", "get_VariableFloat0()" },
    pattern = { "via.gui.Material", "get_VariableFloat1()" },
    set_pattern = { "via.gui.Material", "set_VariableFloat1(System.Single)" },
    texture = { "via.gui.Material", "get_VariableTexture4()" },
    set_texture = { "via.gui.Material", "set_VariableTexture4(via.render.TextureResourceHolder)" },
    path = { "via.ResourceHolder", "get_ResourcePath()" },
}

local GIMMICK = core.enum("app.GUIAccessIconControl.OBJECT_CATEGORY", "GIMMICK")
local HELD = core.enum("app.GUIAccessIconControl.OBJECT_CATEGORY", "GIMMICK_ACTION")
local SENSOR = core.enum("app.GimmickDef.ID", "GM037_000_00")
local MAP = core.enum("app.IconDef.CATEGORY", "MAP")
local PATTERN = 91.0 -- GM043, IconDef.MAP.MAP_0091
local shown = {}
local atlas

function icon.prefetch()
    atlas = atlas or core.resource("via.render.TextureResource", "Ascendance/Skybound/gimmick/gandron_icon.tex")
end

local function ours(mat)
    local texture = mat:call(API.texture)
    local path = texture and texture:call(API.path)
    return path and path ~= "" and path == atlas:call(API.path)
end

local function unbind(entry)
    local mat = entry.mat
    if mat and ours(mat) then
        mat:call(API.set_texture, entry.texture)

        if mat:call(API.sequence) == MAP and mat:call(API.pattern) == PATTERN then
            mat:call(API.set_pattern, entry.pattern)
        end
    end
end

local function clear(key)
    local entry = shown[key]
    if entry then
        shown[key] = nil
        core.guard("Gandron icon", unbind, entry)
        refs.release(entry)
    end
end

function icon.reset()
    for key in pairs(shown) do
        clear(key)
    end

    atlas = nil
end

-- The base game places no GM037_000_00. updateGimmickAction (0x7c87d90) opens the throw prompt on the hunter by id alone.
local function prompt(params)
    local category = params:call(API.category)
    return (category == GIMMICK or category == HELD) and params:call(API.id) == SENSOR
end

local function nearby(info)
    return info:call(API.nearby_id) == SENSOR
end

local function target(args, active, match)
    clear(sdk.to_int64(args[3]))

    if active() and match(sdk.to_managed_object(args[2])) then
        return sdk.to_managed_object(args[3])
    end
end

local function show(panel)
    local mat = core.find_control(panel, "PNL_icon/mat_icon")
    if not mat or mat:call(API.count) ~= 5 or mat:call(API.sequence) ~= MAP then
        return
    end

    local previous = mat:call(API.texture)
    if not previous then
        return
    end

    icon.prefetch()

    if not atlas then
        return
    end

    local key = panel:get_address()
    local entry = { refs = {}, pattern = mat:call(API.pattern) }
    shown[key] = entry
    entry.texture = refs.hold(entry, previous)
    entry.mat = refs.hold(entry, mat)
    mat:call(API.set_texture, atlas)

    if ours(mat) then
        mat:call(API.set_pattern, PATTERN)
    else
        clear(key)
    end
end

local function bind(method, active, match)
    sdk.hook(method, function(args)
        if next(shown) or active() then
            thread.get_hook_storage().gandron_icon = core.guard("Gandron icon", target, args, active, match)
        end
    end, function(ret)

        local panel = thread.get_hook_storage().gandron_icon
        if panel then
            core.guard("Gandron icon", show, panel)
        end

        return ret
    end)
end

function icon.install(active)
    local params = sdk.find_type_definition("app.GUI020001PanelParams")
    local items = sdk.find_type_definition("app.GUI020200PartsItem")
    bind(params:get_method(API.set_icon), active, prompt)
    bind(items:get_method(API.set_nearby), active, nearby)
end

return icon
