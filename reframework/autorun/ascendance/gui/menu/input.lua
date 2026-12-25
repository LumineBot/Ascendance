local core = require("ascendance.core")
local menu = {}

local API = core.api {
    device = { "ace.GUIManagerBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "get_LastInputDevice()" },
    enabled = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "get_EnableCtrl()" },
    disabled = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "isDisableOtherSlot(ace.GUIDef.BUTTON_SLOT)" },
    bind = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "setButtonOtherSlot(ace.GUIDef.BUTTON_SLOT, app.GUIFunc.TYPE)" },
    unbind = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "clearButtonOtherSlot(ace.GUIDef.BUTTON_SLOT)" },
    -- isInputSuccessCore registers an unused function before reading it (0x5d4a31c).
    trigger = { "app.GUIBaseApp", "isInputSuccessCore(app.GUIFunc.TYPE)" },
    can_input = { "ace.GUIBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "canInput(System.Boolean)" },
    mouse = { "app.GUIBaseApp", "checkCanInputMouse()" },
    click = { "app.GUIBaseApp", "isMouseDecideCore()" },
    cursor = { "app.GUIBaseApp", "getMousePosCore()" },
    hit = { "via.gui.Control", "hitTest(via.Point)" },
    visible = { "via.gui.PlayObject", "set_Visible(System.Boolean)" },
    play = { "via.gui.Control", "set_PlayState(System.String)" },
    key = { "app.GUIManager", "createIconSettingFromGUIFunc(app.GUIFunc.TYPE)" },
    icons = { "app.GUIManager", "convertFuncToIconUVSequence(ace.GUIDef.INPUT_DEVICE)" },
    glyph = { "app.GUIManager", "convertFuncToIconUVPattern(ace.GUIDef.INPUT_DEVICE, ace.GUIDef.IconSetting)" },
    sequence = { "via.gui.Texture", "set_UVSequenceNo(System.UInt32)" },
    pattern = { "via.gui.Texture", "set_UVPatternNo(System.UInt32)" },
    text = { "via.gui.Text", "get_Message()" },
}

menu.API = API

local PAD = core.enum("ace.GUIDef.INPUT_DEVICE", "PAD")
local MOUSE = core.enum("ace.GUIDef.INPUT_DEVICE", "MOUSE")
local KEYBOARD = core.enum("ace.GUIDef.INPUT_DEVICE", "KEYBOARD")

function menu.vec(p)
    return Vector3f.new(p[1], p[2], p[3] or 0)
end

function menu.dims(cols, rows)
    local v = ValueType.new(sdk.find_type_definition("via.Uint2"))
    v:write_dword(0, cols)
    v:write_dword(4, rows)
    return v
end

function menu.extent(obj, api, size)
    if obj then
        local v = ValueType.new(sdk.find_type_definition("via.Size"))
        v:write_float(0, size[1])
        v:write_float(4, size[2])
        obj:call(api, v)
    end
end

function menu.key_icon(manager, device, panel, key, pad_icon)
    -- The key texture belongs to the inner panel. A null entry crashes IconInfo.updateTexture.
    local texture = core.find_control(panel, "PNL_Icon00/tex_key00")
    if not texture then
        return
    end

    device = (device == MOUSE or device == KEYBOARD) and KEYBOARD or PAD
    local setting = manager:call(API.key, key)
    local sequence = manager:call(API.icons, device)
    local pattern = device == PAD and pad_icon or manager:call(API.glyph, device, setting)
    local valid = sequence and sequence >= 0 and pattern and pattern >= 0
    texture:call(API.visible, not not valid)

    if valid then
        texture:call(API.sequence, sequence)
        texture:call(API.pattern, pattern)
    end
end

function menu.clicked(screen)
    if screen:call(API.mouse) and screen:call(API.can_input, false) and screen:call(API.click) then
        return screen:call(API.cursor)
    end
end

function menu.after(type_name, tick, draw)
    sdk.hook(sdk.find_type_definition(type_name):get_method(tick), function(args)
        thread.get_hook_storage().part = sdk.to_managed_object(args[2])
    end, function(ret)

        core.guard("menu controls", draw, thread.get_hook_storage().part)
        return ret
    end)
end

function menu.watch(type_name, tick, draw, action, handle)
    menu.after(type_name, tick, draw)

    sdk.hook(sdk.find_type_definition(type_name):get_method(action), function(args)
        return core.guard("menu input", handle, args)
    end)
end

return menu
