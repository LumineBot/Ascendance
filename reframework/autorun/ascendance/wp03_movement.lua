local core = require("ascendance.core")
local motions = require("ascendance.motions")
local kit = require("ascendance.kit")
local data = require("ascendance.data.wp03")
local base = require("ascendance.wp03_base")

local movement = {}

local wp03 = base.weapon
local P = data.params
local TACHI = wp03.type
local WP = base.API

local API = core.api {
    arg_aim = { "app.cHunterActionArg", "get_IsAim()" },
    start_look = { "app.cHunterActionArg", "get_StartCameraLookAtDir()" },
    camera_turn = { "app.cHunterCameraRequest",
        "requestRotateOverwrite(via.vec3, System.Nullable`1<System.Single>, System.Nullable`1<via.curve.EaseType>, System.Boolean, System.Boolean)" },
    look_dir = { "app.cHunterActionArg", "get_CameraLookAtDir()" },
    root_delta = { "app.HunterCharacter", "adjustMotionRootDelta(via.vec3, via.Quaternion)" },
    on_ground = { "app.CharacterBase", "get_Landed()" },
    slash_dir = { "app.Wp03Action.cSlash1", "judgeSlashDir()" },
    spirit_dir = { "app.Wp03Action.cKijinSlashBase", "judgeSlashDir()" },
    aim_attack = { "app.cHunterActionArg", "get_IsAimAttack()" },
    action_dir = { "app.cHunterActionArg", "get_StartActionInputWorldDir()" },
    set_action_dir = { "app.cHunterActionArg", "set_StartActionInputWorldDir(via.vec3)" },
}

local GROUND = core.api {
    updated = { "app.HunterCharacter", "doLateUpdateMiddle()" }, -- runs right after updateGround
    now = { "app.CharacterBase", "get_GroundInfo()" },
    before = { "app.CharacterBase", "get_GroundInfoPrev()" },
    height = { "app.CharacterBase", "get_GroundHeight()" },
    detect = { "app.CharacterBase", "detectGround()" },
    slope = { "app.CharacterBase", "updateSlopeInfo()" },
    is_landed = { "app.CharacterBase", "checkIsLanded(app.cGroundInfo)" },
    no_landing = { "app.CharacterBase", "get_IsLandIgnoreTime()" },
    set_landed = { "app.CharacterBase", "set_Landed(System.Boolean)" },
    stop_fall = { "app.cCharacterGravity", "land()" },
    move_to = { "via.Transform", "set_Position(via.vec3)" },
    info_object = { "app.cGroundInfo", "get_GameObject()" }, -- unused, lets lua_check see the type's fields
}

local LEDGE = 1.0 -- metres, constant in the beta's updateGround (0x52f5c6b)

local STEP = core.api {
    update = { "app.Wp03Action.cIaiWpOff", "doUpdate()" }, -- the finisher's carrier
    frames = { "app.cCharacterActionBase", "get_CharaDeltaTime()" },
    ask = { "app.HunterCharacter",
        "enabledFrontWallCheck(System.Single, System.Single, System.Single, System.Single)" },
    checker = { "app.HunterCharacter", "get_FrontWallChecker()" },
    set_reach = { "app.mcFrontWallChecker", "set_CheckDist(System.Single)" },
    has_top = { "app.mcFrontWallChecker", "get_IsUpperGroundDetect()" },
    wall = { "app.HunterCharacter", "get_FrontWallInfo()" },
    hit = { "app.cCharacterWallInfo", "get_Contact()" },
    distance = { "app.cCharacterWallInfo", "get_WallDist()" },
    top = { "app.HunterCharacter", "get_FrontUpperGroundInfo()" },
    height = { "app.cCharacterGroundInfo", "get_GroundHeight()" },
    flag = { "app.CharacterBase", "onContinueFlag(app.CharacterDef.CONTINUE_FLAG)" },
}

-- constants of the finisher's stepUp and checkStartStepUp (beta 0xeda960, 0x5debfc0)
local STEP_REACH = 3.0 -- metres, length of the wall check
local STEP_NEAR, STEP_HIGHEST = 1.0, 1.0 -- metres, distance and height of a step
local LIFT_OVER = -0.5 -- frames, the lift ends when its timer is down to this
local ZERO_GRAVITY = core.enum("app.CharacterDef.CONTINUE_FLAG", "ZERO_GRAVITY")

local CAMERA_TIME = P.camera_time -- the Follow-up Crescent dash turns the camera to the monster in this time
local NO_STAND_FALL = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_STAND_FALL")

-- shared by Double Slash, the multislash finisher and the knockdown sheathe
local AIM_TURN_START, AIM_TURN_STOP = P.aim_turn.start, P.aim_turn.stop -- degrees
local AIM_TURN_STEP = { L = 54, R = 55 }    -- stepping motions, on sub layer 4
local AIM_TURN_ADD = 56

local VEC3 = sdk.find_type_definition("via.vec3")
local EPSILON = 2 ^ -23 -- FLT_EPSILON, adjustMotionRootDelta (beta 0x5a803e)

local function rush_move(args)
    local stick, back, p = wp03.rush or wp03.slide, wp03.back, core.player
    if not p or sdk.to_managed_object(args[2]):get_address() ~= p.hunter:get_address() then
        return
    end

    local x, z = sdk.get_native_field(args[3], VEC3, "x"), sdk.get_native_field(args[3], VEC3, "z")

    if back then
        -- the finisher scales its forward movement (_RootTransRate.z)
        local more = (back.rate - 1) * (x * back.axis.x + z * back.axis.z)
        sdk.set_native_field(args[3], VEC3, "x", x + more * back.axis.x)
        sdk.set_native_field(args[3], VEC3, "z", z + more * back.axis.z)
        return
    end

    if not stick then
        return
    end

    local distance2 = x * x + z * z
    local tilt2 = stick.x * stick.x + stick.z * stick.z

    if not wp03.rush then
        local tilt = math.sqrt(tilt2)
        if math.sqrt(distance2) < 1e-6 or tilt < 1e-6 then
            return
        end

        -- Double Slash projects the full distance onto the initial stick direction.
        local y = sdk.get_native_field(args[3], VEC3, "y")
        local all = math.sqrt(distance2 + y * y)
        sdk.set_native_field(args[3], VEC3, "x", stick.x / tilt * all)
        sdk.set_native_field(args[3], VEC3, "y", 0.0)
        sdk.set_native_field(args[3], VEC3, "z", stick.z / tilt * all)
        return
    end

    tilt2 = tilt2 + stick.y * stick.y
    if distance2 <= EPSILON or tilt2 < EPSILON then
        return
    end

    local length, tilt = math.sqrt(distance2), math.sqrt(tilt2)
    local sx, sz = x / length + stick.x / tilt, z / length + stick.z / tilt
    local sy = stick.y / tilt
    local sum = math.sqrt(sx * sx + sy * sy + sz * sz)
    local scale = sum < EPSILON and 0 or math.min(sum, length) * P.rush_move_rate
    sdk.set_native_field(args[3], VEC3, "x", sx * scale)
    sdk.set_native_field(args[3], VEC3, "z", sz * scale)
end

function movement.dash_target(host)
    local target = host.target
    if target and WP.valid and target:call(WP.valid) == true then
        return core.position(target)
    end
end

-- In Focus Mode the multislash finisher starts by turning to where the camera looked.
function movement.aim_start_turn(p)
    local arg = WP.context and WP.action_arg and p.hunter:call(WP.context):call(WP.action_arg)
    local look = arg and arg:call(API.arg_aim) == true and arg:call(API.start_look)
    local action = look and look:get_field("_HasValue") == true and WP.turn_to and WP.action_object
        and base.current_action(p)
    if action then
        action:call(WP.turn_to, look:get_field("_Value"), P.finish_start_turn, 0, 8)
    end
end

-- The finisher stops at an edge with a drop of more than LEDGE: the hunter goes back to where the ground was a frame
-- earlier (flag STAY_PREV_GROUND_POS in the beta's updateGround, 0x52f5711).
local function stay_on_ground(p, host)
    local hunter = p.hunter
    local category, index = core.live_action(hunter)
    if host.bank == data.main_bank or category ~= host.action[1] or index ~= host.action[2] then
        return
    end

    local now, before = hunter:call(GROUND.now), hunter:call(GROUND.before)
    local contact = now:get_field("Contact") == true
    if contact and (hunter:call(GROUND.height) <= LEDGE or hunter:call(GROUND.is_landed, now) == true) then
        return
    end

    if before:get_field("Contact") ~= true then
        return
    end

    hunter:call(WP.object):call(WP.transform):call(GROUND.move_to, before:get_field("Pos"))

    -- updateGround has already run for this frame, so check the ground again from there
    if hunter:call(GROUND.detect) ~= true then
        return
    end

    hunter:call(GROUND.slope)

    if hunter:call(GROUND.is_landed, now) == true and hunter:call(GROUND.no_landing) ~= true then
        hunter:call(GROUND.set_landed, true)
        hunter:get_field("_GravityController"):call(GROUND.stop_fall)
    end
end

local function step_height(hunter)
    local wall = hunter:call(STEP.wall)
    if wall:call(STEP.hit) ~= true or hunter:call(STEP.checker):call(STEP.has_top) ~= true
        or wall:call(STEP.distance) > STEP_NEAR then
        return nil
    end

    local height = hunter:call(STEP.top):call(STEP.height)
    return height >= P.step_up.lowest and height <= STEP_HIGHEST and height or nil
end

-- The finisher lifts the hunter onto a step in its way, ahead in the dash and behind in the slide back. This has to run
-- inside the carrier's update: a gravity flag raised before the game's update is dropped before anything reads it.
local function step_up(p, host, action)
    local hunter, lift = p.hunter, host.lift
    hunter:call(STEP.ask, STEP_REACH, P.step_up.ray_height, P.step_up.ray_up, P.step_up.ray_offset)

    if host.motion == 22 then
        -- enabledFrontWallCheck ignores a negative length
        hunter:call(STEP.checker):call(STEP.set_reach, -STEP_REACH)
    end

    local motion = p.bank == data.bank and (p.motion_id == 21 or p.motion_id == 22) and data.motions[p.motion_id]

    if not lift or lift.time <= LIFT_OVER then
        local height = motion and kit.in_window(motion.flags, "ActionFlag3", p.frame) and step_height(hunter)
        host.lift = height and { motion = p.motion_id, time = P.step_up.time, rise = height / P.step_up.time } or nil
        return
    end

    if not motion or p.motion_id ~= lift.motion or p.frame >= motion.trigger.ActionTrg2[1] then
        host.lift = nil
        return
    end

    local frames = action:call(STEP.frames)

    if lift.time > 0 then
        local at = core.position(hunter)
        at.y = at.y + lift.rise * frames
        hunter:call(WP.object):call(WP.transform):call(GROUND.move_to, at)
    end

    lift.time = lift.time - frames

    if hunter:call(GROUND.now):get_field("Contact") == true and hunter:call(GROUND.height) <= P.step_up.hold then
        hunter:call(STEP.flag, ZERO_GRAVITY)
    end
end

-- The Follow-up Crescent dash turns the camera to the offset monster and keeps its pitch (cParryCloseMove.doEnter,
-- base 0x9c4a561).
function movement.camera_to_target(p, host)
    local at = movement.dash_target(host)
    local request = at and WP.context and WP.camera_request and API.camera_turn
        and p.hunter:call(WP.context):call(WP.camera_request)
    if not request then
        return
    end

    local time = ValueType.new(sdk.find_type_definition("System.Nullable`1<System.Single>"))
    time:set_field("_HasValue", true)
    time:set_field("_Value", CAMERA_TIME)
    local ease = ValueType.new(sdk.find_type_definition("System.Nullable`1<via.curve.EaseType>"))
    request:call(API.camera_turn, at - core.position(p.hunter), time, ease, true, false)
    request:write_byte(0xc2, 1) -- _AutoRot.IgnorePitch
end

-- A dodge out of the Boosted Sheathe stance does not turn into a jump before the hunter has been on the ground once
-- (cBoostAction's attribute NEXT_DODGE_NO_JUMP, read by cDodge, beta 0xf36d54 and 0xd4deba).
function movement.dodge_no_jump(p)
    local action = WP.action_object and base.current_action(p)
    local dodging = action and action:get_type_definition():is_a("app.PlayerCommonAction.cDodge")

    if not dodging or not API.on_ground or p.hunter:call(API.on_ground) == true then
        wp03.no_jump = false
    elseif WP.flag_on and NO_STAND_FALL then
        p.hunter:call(WP.flag_on, NO_STAND_FALL)
    end
end

-- Start turning at AIM_TURN_START and stop within AIM_TURN_STOP.
local function aim_turn_state(p, turning)
    local context = WP.context and p.hunter:call(WP.context)
    local arg = context and WP.action_arg and context:call(WP.action_arg)
    local angle = kit.angle_to(p, arg and API.look_dir and arg:call(API.look_dir))
    if not angle then
        return nil
    end

    if angle > AIM_TURN_START and turning ~= "L" then
        return "L"
    end

    if angle < -AIM_TURN_START and turning ~= "R" then
        return "R"
    end

    if turning == "L" then
        return angle <= AIM_TURN_STOP and "STOP" or "KEEP"
    end

    if turning == "R" then
        return angle >= -AIM_TURN_STOP and "STOP" or "KEEP"
    end

    return turning and "KEEP" or nil
end

-- Turn window: _ActionFlag2 for Double Slash and the knockdown sheathe, PHASE_3 of motion 22 for the finisher.
local function aim_turn_window(p)
    local host = wp03.host
    if not (host and host.applied and not host.stale and host.bank == data.bank
        and p.bank == data.bank and p.motion_id == host.motion) then
        return false
    end

    local m, _, flags = base.tracks(p)
    local sheathe = host.name == "double_slash" or host.name == "down_sheathe"
    local finish = host.name == "renzoku_finish" and p.motion_id == 22
    if not (m and (sheathe or finish)) then
        return false
    end

    -- cIaiMoveWpOffSlash.doUpdate (0x74cdf9b) consumes Trg3 even when the hunter isn't turning.
    local keys = m.trigger and m.trigger.ActionTrg3
    local fire = keys and not host.turn_triggered and p.frame >= keys[1]
    if fire then
        host.turn_triggered = true
    end

    local context = WP.is_aim and WP.context and p.hunter:call(WP.context)
    if not (context and context:call(WP.is_aim) == true) then
        return false
    end

    if sheathe then
        return kit.in_window(flags, "ActionFlag2", p.frame), fire
    end

    return kit.key_at(m.motion_phase, p.frame) == "PHASE_3", fire
end

function movement.end_turn(p)
    local step, overlay = AIM_TURN_STEP[wp03.turning], wp03.turn_overlay
    wp03.turning, wp03.turn_overlay = nil, nil

    if (step or overlay) and p and core.same(p.motion, wp03.motion) then
        if overlay then
            motions.sub_end(p, 1, data.bank, AIM_TURN_ADD, true)
        end

        if step then
            motions.sub_end(p, 4, data.bank, step)
        end
    end
end

function movement.aim_turn(p)
    local open, fire = aim_turn_window(p)
    if not open then
        movement.end_turn(p)
        return
    end

    local turning = wp03.turning
    local stepping = turning == "L" or turning == "R"
    local state = aim_turn_state(p, turning)
    if state == "L" or state == "R" then
        local motion = AIM_TURN_STEP[state]

        motions.set_sub(p, 4, data.bank, motion, {
            moving = 1.0,
            speed = 1.0,
            observe = true,
            connect = data.sub_connect and data.sub_connect[motion],
        })

        wp03.turning = state
        stepping = true
    elseif state ~= "KEEP" then
        if stepping then
            motions.sub_end(p, 4, data.bank, AIM_TURN_STEP[turning])
        end

        wp03.turning = state
        return
    end

    if stepping and WP.aim_look then
        p.hunter:call(WP.aim_look, P.aim_turn.rate)
    end

    if stepping and fire then
        wp03.turn_overlay = motions.set_sub(p, 1, data.bank, AIM_TURN_ADD, {
            moving = 1.0,
            speed = 1.0,
            observe = true,
            add = true,
            zero_start = false,
            connect = data.sub_connect and data.sub_connect[AIM_TURN_ADD],
        })
    end
end

function movement.install()
    if API.root_delta and VEC3 then
        sdk.hook(sdk.find_type_definition("app.HunterCharacter"):get_method(API.root_delta), function(args)
            if wp03.rush or wp03.slide or wp03.back then
                pcall(rush_move, args)
            end
        end)
    end

    if GROUND.updated then
        -- 0x8723f00 forwards to the shared component update at 0x9bfcf30.
        sdk.hook(sdk.find_type_definition("app.HunterCharacter"):get_method(GROUND.updated), function(args)
            local host, p = wp03.host, core.player
            if host and host.name == "renzoku_finish" and p
                and sdk.to_managed_object(args[2]):get_address() == p.hunter:get_address() then
                core.guard("finisher ground", stay_on_ground, p, host)
            end
        end, nil, true)
    end

    if STEP.update then
        sdk.hook(sdk.find_type_definition("app.Wp03Action.cIaiWpOff"):get_method(STEP.update), function(args)
            local host, p = wp03.host, core.player
            if host and host.name == "renzoku_finish" and host.applied and host.bank == data.bank and p then
                local action = sdk.to_managed_object(args[2])

                if base.mine(p, action) then
                    core.guard("finisher step up", step_up, p, host, action)
                end
            end
        end)
    end
end

function movement.install_aim()
    -- In Focus Mode the beta judges the direction from the stick at the slash's start (cSlash1 beta 0x7072f84,
    -- cKijinSlashBase 0x5d8d144), the base game from the command's.
    local function aimed_direction(type_name, key)
        local slash = sdk.find_type_definition(type_name)
        if not (slash and API[key] and API.aim_attack and WP.start_dir and API.action_dir and API.set_action_dir) then
            return
        end

        sdk.hook(slash:get_method(API[key]), function(args)
            local p = core.player

            if not p or p.weapon ~= TACHI or not WP.context or not WP.action_arg then
                return
            end

            core.guard("aimed slash direction", function()
                local now = p.hunter:call(WP.context):call(WP.action_arg)
                if now and now:call(API.aim_attack) == true and base.mine(p, sdk.to_managed_object(args[2])) then
                    local saved = thread.get_hook_storage()
                    saved.arg, saved.dir = now, now:call(API.action_dir)
                    now:call(API.set_action_dir, now:call(WP.start_dir))
                end
            end)
        end, function(retval)

            local saved = thread.get_hook_storage()
            if saved.arg then
                core.guard("aimed slash direction", function() saved.arg:call(API.set_action_dir, saved.dir) end)
            end

            return retval
        end)
    end

    aimed_direction("app.Wp03Action.cSlash1", "slash_dir")
    aimed_direction("app.Wp03Action.cKijinSlashBase", "spirit_dir")
end

movement.LIFT_OVER = LIFT_OVER

return movement
