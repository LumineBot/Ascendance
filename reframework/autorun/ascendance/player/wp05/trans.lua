local core = require("ascendance.core")
local kit = require("ascendance.kit")
local data = require("ascendance.data.wp05")
local trans = {}

local API = core.api {
    result = { "app.cHunterContext", "get_CommandResult()" },
    local_user = { "app.cHunterContext", "get_IsUserControl()" },
    input = { "app.cPlayerCommandResult", "get_InputWorldDir()" },
    moving = { "app.cPlayerCommandResult", "get_IsEnableInputWorldDir()" },
    face = { "app.HunterCharacter", "onMoveDirToInputDir(System.Single)" },
    flag = { "app.CharacterBase", "onContinueFlag(app.CharacterDef.CONTINUE_FLAG)" },
    motion = { "app.HunterCharacter", "get_HunterMot()" },
    basic = { "app.HunterCharacter.cMotionSupporter", "get_BaseBasicMotionSeq()" },
    turn = { "app.motion_track.HunterBasic", "get_ActionFlag3()" },
    position = { "via.Transform", "set_Position(via.vec3)" },
    init = { "ace.cEaseRate", ".ctor()" },
    warp = { "ace.cEaseRate", "warp(System.Single)" },
    start = { "ace.cEaseRate", "start(System.Single, System.Single, System.Single)" },
    update = { "ace.cEaseRate", "update(System.Single)" },
    rate = { "ace.cEaseRate", "get_CurrentRate()" },
    target = { "ace.cEaseRate", "get_TargetRate()" },
}

local params = data.moves.cBoostFastPlaying
local root_off = core.enum("app.CharacterDef.CONTINUE_FLAG", "MOTION_ROOT_TRANS_OFF")

-- acInputAdditionalTrans.setMoveRate (0x5fb3000) and update (0xbf3549).
local function speed(s, moving, dt)
    local ease = s.ease
    if not ease then
        ease = sdk.create_instance("ace.cEaseRate"):add_ref()
        ease:call(API.init)
        ease:call(API.warp, params.TransRateMin)
        s.ease = ease
    end

    local target = moving and params.TransRateMax or params.TransRateMin
    if math.abs(ease:call(API.target) - target) > 0.001 then
        local current = ease:call(API.rate)
        local fade = moving and params.TransRateFadeInSecond or params.TransRateFadeOutSecond
        local duration = fade * math.abs((target - current) / (params.TransRateMax - params.TransRateMin))
        ease:call(API.start, current, target, duration)
    end

    local done = ease:call(API.update, dt)
    if not moving and done then
        s.last_input = nil
    end

    return moving and ease:call(API.rate) or 1.0
end

-- Wp05_ActionParam, acInputAdditionalTrans on cBoostFastPlaying and cNewAddBoostMClose.
local function distance(p, s, fast, dir, moving)
    local dt = p.seconds or 0

    if fast then
        return 4.0 * dt * speed(s, moving, dt)
    end

    local angle = math.abs(kit.angle_to(p, dir))
    if angle < 45 then
        return 2.0 * dt
    elseif angle <= 135 then
        return 0.5 * dt
    end

    return 0
end

function trans.update(p, s, enabled, fast)
    local turn = fast and p.hunter:call(API.motion):call(API.basic):call(API.turn)
    if not (turn or enabled) then
        return
    end

    local context = p.hunter:call(core.API.hunter_context)

    if turn then
        p.hunter:call(API.face, 1.0)

        if not context:call(core.API.action_arg):call(core.API.input_on) then
            p.hunter:call(API.flag, root_off)
        end
    end

    if not enabled or not context:call(API.local_user) then
        return
    end

    local result = context:call(API.result)
    local moving = result:call(API.moving)
    local input = moving and result:call(API.input) or fast and s.last_input
    if not input then
        return
    end

    local length = math.sqrt(input.x * input.x + input.z * input.z)
    if length < 2 ^ -23 then
        return
    end

    local dir = Vector3f.new(input.x / length, 0, input.z / length)

    if fast and moving then
        s.last_input = dir
    end

    local move = distance(p, s, fast, dir, moving)
    if move > 0 then
        local transform = p.hunter:call(core.API.character_object):call(core.API.object_transform)
        transform:call(API.position, transform:call(core.API.transform_position) + dir * move)
    end
end

function trans.clear(p, s)
    s.last_input, s.ease = nil, nil
end

return trans
