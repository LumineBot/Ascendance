local core = require("ascendance.core")
local data = require("ascendance.data.seikret").air
local input = {}

local API = core.api {
    pad = { "app.GameInputManager", "get_PlayerInput()" },
    keyboard = { "app.GameInputManager", "get_PcPlayerInput()" },
    result = { "app.cHunterContext", "get_CommandResult()" },
    normal = { "app.cPlayerCommandResult", "checkNormalCommand(System.Int32)" },
    world = { "app.cPlayerCommandResult", "get_InputWorldDir()" },
    stick = { "app.cPlayerCommandResult", "get_LStickMagnitude()" },
    moving = { "app.cPlayerCommandResult", "get_IsEnableInputWorldDir()" },
    magnitude = { "ace.cGameInput", "get_LStickMagnitude()" },
    success = { "ace.cGameInput", "success(System.UInt32)" },
    trigger = { "via.hid.MouseDevice", "isTrigger(via.hid.MouseButton)" },
    aim = { "app.cHunterContext", "get_IsAim()" },
    device = { "app.GUIManager", "get_LastInputDeviceIgnoreMouseMove()" },
    direction = { "app.cPorterMoveInfo", "get_Direction()" },
    scale = { "app.cPorterMoveInfo", "get_DirectionScale()" },
    flag = { "app.cPorterContext", "checkPtContinueFlag(app.PorterDef.CONTINUE_FLAG)" },
    forward = { "via.Transform", "get_AxisZ()" },
}

local DASH = core.enum("app.PlayerKey.PAD", "DASH")
local MAX_SPEED = core.enum("app.PlayerCommand.TYPE", "PT_SPEED_MAX")
local TOGGLE_DASH = core.enum("app.PlayerCommand.TYPE", "PT_TOGGLE_DASH")
local MIXED = core.enum("app.InputDef.DEVICE_STYLE", "MONGOLIAN")
local PAD = core.enum("app.InputDef.DEVICE_STYLE", "PAD")
local TOGGLE = core.enum("app.PlayerKey.PAD", "PT_TOGGLE_DASH")
local DASH_PC = core.enum("app.PlayerKey.MKB", "DASH")
local TOGGLE_PC = core.enum("app.PlayerKey.MKB", "PT_TOGGLE_DASH")
local FLAP = core.enum("app.PlayerKey.PAD", "PT_CALL_KEEP")
local RIGHT = core.enum("via.hid.MouseButton", "R")
local ALL = core.enum("app.PlayerDef.MASK_GROUP_BIT", "ALL_BUTTON")
local PORTER = core.enum("app.PlayerDef.MASK_GROUP_BIT", "PT_CMD")
local NO_REVERSE = core.enum("app.PorterDef.CONTINUE_FLAG", "DISABLE_MOVING_TURN_180")
local NO_TURN = core.enum("app.PorterDef.CONTINUE_FLAG", "DISABLE_TURN")
local KEYBOARD = core.enum("ace.GUIDef.INPUT_DEVICE", "KEYBOARD")
local MOUSE = core.enum("ace.GUIDef.INPUT_DEVICE", "MOUSE")
local mouse_type = sdk.find_type_definition("via.hid.Mouse")

function input.stick_only()
    local gui = sdk.get_managed_singleton("app.GUIManager")
    local device = gui and gui:call(API.device)
    if device == KEYBOARD or device == MOUSE then
        return core.cfg.glide_keyboard == 2
    end

    return core.cfg.glide_pad == 2
end

function input.forward(s)
    return s.porter:call(core.API.character_object):call(core.API.object_transform):call(API.forward)
end

local function yaw(a, b)
    return math.deg(math.atan(a.z * b.x - a.x * b.z, a.x * b.x + a.z * b.z))
end

input.yaw = yaw

function input.reverse(s)
    if s.context:call(API.flag, NO_TURN) or s.context:call(API.flag, NO_REVERSE)
        or s.move:call(API.scale) < data.turn.stick then
        return
    end

    local dir = s.move:call(API.direction)
    local angle = yaw(input.forward(s), dir)
    if math.abs(angle) >= data.turn.angle then
        return dir, angle < 0
    end
end

local function flap(ctx, manager, pad)
    if not ctx or ctx:call(API.aim) then
        return false
    end

    if manager and (manager:call(core.API.key_mask, ALL) or manager:call(core.API.key_mask, PORTER)) then
        return false
    end

    -- PT_GLIDE_JUMP has the same pad trigger and masks as PT_CALL_KEEP.
    if pad and pad:call(API.success, FLAP) then
        return true
    end

    local mouse = sdk.get_native_singleton("via.hid.Mouse")
    local device = mouse and sdk.call_native_func(mouse, mouse_type, "get_MergedDevice")
    return device and device:call(API.trigger, RIGHT) == true
end

local function device_dash(s, keys, mode, dash, toggle, triggers_only)
    if not keys then
        return false, false
    end

    local single = dash == nil
    local held = false

    if mode ~= 2 then
        local check = single and API.normal or API.success
        held = keys:call(check, dash or MAX_SPEED)
        if held then
            s.toggled = false
        end

        if keys:call(check, toggle or TOGGLE_DASH) then
            s.toggled = not s.toggled
        end
    end

    if triggers_only then
        return false, false
    end

    return held, mode ~= 0 and keys:call(single and API.stick or API.magnitude) > data.stick
end

function input.movement(p)
    local ctx = p.hunter:call(core.API.hunter_context)
    local result = ctx and ctx:call(API.result)
    if result then
        return result:call(API.stick), result:call(API.world), result:call(API.moving)
    end
end

-- mcPorterRideCommand.checkGlideDashCommand (0x60d960 and 0x5b43b00).
function input.read(s, p, glide, triggers_only, blocked)
    local manager = sdk.get_managed_singleton("app.GameInputManager")
    local ctx = p.hunter:call(core.API.hunter_context)
    local pad = manager and manager:call(API.pad)
    s.jump = glide and flap(ctx, manager, pad)

    if blocked or not manager or not ctx then
        s.toggled = false
        return false
    end

    local style = manager:get_field("_DeviceStyle")
    local result = ctx:call(API.result)
    local held, stick

    if style == MIXED then
        local pc = manager:call(API.keyboard)
        local pad_held, pad_stick = device_dash(s, pad, core.cfg.glide_pad, DASH, TOGGLE, triggers_only)
        local pc_held, pc_stick = device_dash(s, pc, core.cfg.glide_keyboard, DASH_PC, TOGGLE_PC, triggers_only)
        held, stick = pad_held or pc_held, pad_stick or pc_stick
    else
        local mode = style == PAD and core.cfg.glide_pad or core.cfg.glide_keyboard
        held, stick = device_dash(s, result, mode, nil, nil, triggers_only)
    end

    if held or s.toggled then
        return true
    end

    if stick and result then
        local dir = result:call(API.world)
        return dir and (dir.x ~= 0 or dir.z ~= 0) and math.abs(yaw(input.forward(s), dir)) <= data.yaw
    end

    return false
end

return input
