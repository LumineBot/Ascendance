local core = require("ascendance.core")
local motions = require("ascendance.motions")
local kit = require("ascendance.kit")
local data = require("ascendance.data.wp03")
local base = require("ascendance.player.wp03.base")
local movement = require("ascendance.player.wp03.movement")
local actions = require("ascendance.player.wp03.actions")

local boost_moves = {}

local wp03 = base.weapon
local parts = wp03.parts
local P = data.params
local TACHI = wp03.type
local WP = base.API

local API = core.api {
    turn = { "app.CharacterBase", "turnDirection(via.vec3, System.Single, ace.AceUtil.DIR4_FBLR)" },
    warp = { "app.HunterCharacter", "requestPhantomWarp(via.vec3, System.Nullable`1<via.Quaternion>, System.Single, "
        .. "System.Nullable`1<ace.mcPhantomWarp.OPTION>)" },
    sheathe_rate = { "app.cHunterSkill", "getSkillWpOffIaiMotionSpeedRate()" },
    aim_type = { "app.cHunterContext", "get_AimType()" },
    aim_dir = { "app.HunterCharacter", "getAimTurnWpOffsetDir(app.WeaponDef.TYPE)" },
    y_rotator = { "app.HunterCharacter", "startAngleYRotator(System.Single, System.Single, "
        .. "app.mcAngleYRotator.SET_TYPE, via.curve.EaseType, System.Boolean)" },
    dash_through = { "app.cHunterBaseActionBase", "throughCollision_Dash()" },
    start_on = { "app.cHunterActionArg", "get_IsEnableStartInputWorldDir()" },
}

local FRONT = core.enum("ace.AceUtil.DIR4_FBLR", "F")
local HOMING_TURN, FAST_TURN, INPUT_TURN = P.homing_turn, P.fast_turn, P.input_turn -- degrees per second
local DASH_SCALE_FROM = P.dash_scale_from -- motion 520/25 reads its dash target at this frame
local STAMINA_STOP = core.enum("app.HunterDef.STATUS_FLAG", "STAMINA_STOP_AUTO_RECOVER")
local STANCE_TURN = P.stance_turn -- degrees per second
local RUSH_TIME, RUSH_COUNT = P.rush_time, P.rush_count -- cBoostRenzokuSlash._RushInputTime, _RushNeedCount
local FROM_STANCE = { below = "fall dodge walk" }

-- Boosted Sheathe switches to a fast turn past 90 degrees.
local STANCE_STEP = { L = 16, R = 17, SUDDEN_L = 18, SUDDEN_R = 19 }
local POINT_ATTACK = core.enum("app.HunterDef.AIM_TYPE", "POINT_ATTACK") -- aiming in Focus Mode

local FINISH_FLAGS = {} -- set on every frame of the finisher

for _, name in ipairs({ "DISABLE_PRESS", "DISABLE_FLOW", "MOVING", "ADJUST_ROOT_DELTA_Y_ZERO" }) do
    FINISH_FLAGS[#FINISH_FLAGS + 1] = core.enum("app.HunterDef.CONTINUE_FLAG", name)
end

-- The stance's turn rate by how far off the aim is (_TurnCurve). All keys have flat tangents, so this is a
-- smoothstep between them.
local function stance_turn_rate(angle)
    local keys = data.stance_aim.curve

    for i = 1, #keys - 1 do
        local from, to = keys[i], keys[i + 1]

        if angle < to[1] then
            local s = (angle - from[1]) / (to[1] - from[1])
            return from[2] + (to[2] - from[2]) * (3 - 2 * s) * s * s
        end
    end

    return keys[#keys][2]
end

-- host.aim_turn is the current turn. Returns a key of STANCE_STEP to start a turn, "KEEP", or nil to end.
local function stance_turn_state(p, host)
    local context = WP.context and p.hunter:call(WP.context)
    if not (context and API.aim_type and API.aim_dir and context:call(API.aim_type) == POINT_ATTACK) then
        return nil
    end

    local angle = kit.angle_to(p, p.hunter:call(API.aim_dir, TACHI))
    if not angle then
        return nil
    end

    local aim, turning = data.stance_aim, host.aim_turn
    host.aim_angle = angle

    if angle > aim.sudden and turning ~= "SUDDEN_L" then
        host.aim_extra = angle - aim.sudden
        return "SUDDEN_L"
    end

    if angle < -aim.sudden and turning ~= "SUDDEN_R" then
        host.aim_extra = angle + aim.sudden
        return "SUDDEN_R"
    end

    if angle > aim.turn and turning ~= "L" and turning ~= "SUDDEN_L" then
        return "L"
    end

    if angle < -aim.turn and turning ~= "R" and turning ~= "SUDDEN_R" then
        return "R"
    end

    if turning == "SUDDEN_L" or turning == "SUDDEN_R" then
        -- a fast turn ends with its motion
        if p.bank == data.bank and p.motion_id == STANCE_STEP[turning] and motions.over(p) then
            return nil
        end

        return "KEEP"
    end

    -- a slow turn ends once the hunter has turned past the aim
    if (turning == "L" and angle <= 0) or (turning == "R" and angle >= 0) then
        return nil
    end

    return "KEEP"
end

-- Turns the standing stance toward the aim in Focus Mode: slowly from stance_aim.turn degrees off, fast from
-- stance_aim.sudden.
local function stance_turn(p, host, flags, frame)
    local turning = host.aim_turn

    -- only in the standing loop, late in the standing start, and while turning
    if not turning and not (p.bank == data.bank
        and (p.motion_id == 14 or (p.motion_id == 13 and kit.in_window(flags, "ActionFlag3", frame)))) then
        return
    end

    local state = stance_turn_state(p, host)
    local motion = STANCE_STEP[state]

    if motion then
        host.aim_turn, host.aim_rotate = state, false
        actions.apply(p, host, data.bank, motion)

        if (state == "SUDDEN_L" or state == "SUDDEN_R") and API.y_rotator then
            -- also rotate the body by the angle beyond stance_aim.sudden, over one second (SET_TYPE OVERWRITE,
            -- EaseType InOutSine)
            p.hunter:call(API.y_rotator, host.aim_extra, 1.0, 0, 3, true)
        end
    elseif state == "KEEP" then
        -- once the aim was more than stance_aim.rate degrees off, rotate the body too until the turn ends
        if math.abs(host.aim_angle) > data.stance_aim.rate then
            host.aim_rotate = true
        end

        if (turning == "L" or turning == "R") and host.aim_rotate and WP.aim_look then
            p.hunter:call(WP.aim_look, stance_turn_rate(math.abs(host.aim_angle)))
        end
    elseif turning then
        host.aim_turn = nil
        actions.apply(p, host, data.bank, 14)
    end
end

function boost_moves.stance_input(p, host, dt, cancel, flags)
    local frame = p.frame
    -- the stance drains stamina and from PHASE_2 goes to the Offset Slash at zero
    kit.armor(p)
    local ours = p.bank == data.bank -- not in the frame the start motion is set
    local phase2 = ours and kit.phase_reached(data.motions[p.motion_id], "PHASE_2", frame)
    local stamina = phase2 and WP.stamina and p.hunter:call(WP.stamina)
    if stamina and WP.stamina_left and stamina:call(WP.stamina_left) <= 0 then
        return wp03.start(p, "finish", p.motion_id, FROM_STANCE)
    end

    -- the stick steers the dash and turns the standing hunter
    kit.steer(p, STANCE_TURN * dt)

    -- releasing the stick stops the dash for good
    if ours and (p.motion_id == 11 or (p.motion_id == 10 and kit.in_window(flags, "ActionFlag1", frame)))
        and not core.stick(p) then
        actions.apply(p, host, data.bank, 14)
    end

    stance_turn(p, host, flags, frame)

    -- from PHASE_2: Offset Slash when ATTACK_SP_B is released, or on ATTACK_01 in the cancel window
    local pre, open = kit.window(cancel, "BOOST_ACTION_FINISH", frame)
    local slash = parts.taken(p, "ATTACK_01", pre, open or kit.in_window(cancel, "All", frame))

    if phase2 and (not kit.boost_action_held(p) or slash) then
        return wp03.start(p, "finish", p.motion_id, FROM_STANCE)
    end
end

function boost_moves.multislash_input(p, host, dt, cancel, flags)
    local frame = p.frame
    local m = data.motions[20]

    -- a motion change is visible one frame late
    if p.bank ~= data.bank then
        return
    end

    if host.ended then -- the action ended in its last update
        return actions.finish_renzoku(p, host.ended)
    end

    if parts.taken(p, "DODGE", kit.window(cancel, "BOOST_RENZOKU_SLASH_FINISH", frame)) then
        return actions.finish_renzoku(p, p.motion_id == 20 and frame or 0)
    end

    -- still on the link motion (61 / 62), which is its first slash
    if p.motion_id ~= 20 then
        return
    end

    if kit.in_window(flags, "ActionFlag1", frame) then
        wp03.rush = kit.input_dir(p)
    end

    -- the attack buttons have to be pressed again every _RushInputTime to keep going
    local sp, at = core.keep(p, "KEEP_ATTACK_SP"), core.keep(p, "KEEP_ATTACK_00")

    -- the held state is only read in this phase, so a button held into it counts as a press
    if not host.missed and kit.key_at(m.motion_phase, frame) == "PHASE_2" then
        if (sp and not host.sp) or (at and not host.at) then
            host.edges = host.edges + 1
        end

        host.sp, host.at = sp, at
        host.rush = host.rush + dt
        if host.rush >= RUSH_TIME then
            -- from the previous frame, so an _ActionTrg1 in this update also ends the rush
            if host.edges < RUSH_COUNT then
                host.missed = host.seen or frame
            end

            host.rush, host.edges = 0, 0
        end
    end

    host.seen = frame
end

function boost_moves.crescent_dash(p, host, dt, cancel, flags)
    local frame = p.frame
    -- The dash has armor and turns toward the offset monster. The motion's own track sets the distance, from
    -- the marked position in the action argument.
    kit.armor(p)

    if WP.on_status and base.HYPER_ARMOR then
        p.hunter:call(WP.on_status, base.HYPER_ARMOR)
    end

    local at = movement.dash_target(host)
    if at then
        if frame < DASH_SCALE_FROM then
            kit.mark(p, at, false)
        end

        local way = at - core.position(p.hunter)
        way.y = 0

        if API.turn and FRONT and way:length() > 0.01 then
            way = way:normalized()
            local facing = WP.object and base.forward_of(p)

            -- Within 90 degrees of the target the stick can steer. Once it does, homing is off for the rest of
            -- the dash.
            if facing and facing:dot(way) >= 0 then
                host.facing_target = true
            end

            if host.facing_target and kit.in_window(flags, "ActionFlag1", frame)
                and kit.steer(p, INPUT_TURN * dt) then
                host.steered = true
            end

            if not host.steered then
                local speed = kit.in_window(flags, "ActionFlag2", frame) and FAST_TURN or HOMING_TURN
                p.hunter:call(API.turn, way, speed * dt, FRONT)
            end
        end
    end

    local pre, open = kit.window(cancel, "CLOSE_SLASH", frame)
    local spirit, slash = parts.taken(p, "ATTACK_SP", pre, open), parts.taken(p, "ATTACK_00", pre, open)

    if spirit or slash then
        if not wp03.start(p, "close_slash") then
            return false
        end

        -- the slash turns to the offset monster over _StartTurnTime
        if at and WP.turn_to and WP.action_object then
            core.guard("crescent slash turn", function()
                local action = base.current_action(p)
                if action then
                    action:call(WP.turn_to, at - core.position(p.hunter), P.close_slash_turn, 0, 8)
                end
            end)
        end

        return true
    end

    if parts.boost_window(p, cancel, flags) then
        return wp03.start(p, "boost_action")
    end

    parts.chord_first(p, cancel)
end

function boost_moves.sheathe_motion(p, host, name, dt, flags)
    local frame = p.frame

    -- first phase of Double Slash and the knockdown sheathe, turn phase of the finisher
    if name == "double_slash" and WP.on_status and STAMINA_STOP then
        p.hunter:call(WP.on_status, STAMINA_STOP) -- no stamina recovery during the slash
    end

    -- the knockdown sheathe turns to the aim during its whole motion
    if name == "down_sheathe" and WP.is_aim and WP.aim_look and WP.context then
        local context = p.hunter:call(WP.context)
        if context and context:call(WP.is_aim) == true then
            p.hunter:call(WP.aim_look, P.aim_turn.rate)
        end
    end

    -- not aiming, it turns once toward the stick held when it started, at _ActionTrg1 (beta 0x5f94a7a)
    local trigger = name == "down_sheathe" and p.bank == data.bank and p.motion_id == host.motion
        and (data.motions[p.motion_id] or {}).trigger
    if trigger and trigger.ActionTrg1 and not host.stick_turned and p.frame >= trigger.ActionTrg1[1] then
        host.stick_turned = true
        local context = WP.context and p.hunter:call(WP.context)
        local arg = context and WP.action_arg and context:call(WP.action_arg)
        local action = arg and base.current_action(p)

        if action and context:call(WP.is_aim) ~= true and arg:call(API.start_on) == true then
            action:call(WP.turn_to, arg:call(WP.start_dir), P.down_sheathe_turn, 0, 8)
        end
    end

    if name == "renzoku_finish" and WP.flag_on then
        -- the dash goes through its target: no pushing against characters, and root motion stays level
        for _, flag in ipairs(FINISH_FLAGS) do
            p.hunter:call(WP.flag_on, flag)
        end

        local action = API.dash_through and actions.sheathe_action(p)
        if action then
            action:call(API.dash_through) -- the objects a roll passes through do not stop it
        end
    end

    if name == "renzoku_finish" and p.motion_id == 22 and host.from and host.rate then
        -- Scale the slide to the dash distance. _ActionTrg2 starts the return warp and restores facing.
        local way = core.position(p.hunter) - host.from
        way.y = 0

        if kit.in_window(flags, "ActionFlag2", frame) and way:length() > 0.01 and API.turn and FRONT then
            p.hunter:call(API.turn, way:normalized(), P.finish_turn_speed * dt, FRONT)
        end

        if kit.in_window(flags, "ActionFlag3", frame) and WP.object and WP.forward then
            wp03.back = { rate = host.rate, axis = base.forward_of(p) }
        end

        local at = data.motions[22].trigger and data.motions[22].trigger.ActionTrg2
        if at and frame >= at[1] and host.lift and host.lift.time > movement.LIFT_OVER then
            host.returned = true -- a lift that is still on uses this trigger up, then there is no warp
        end

        if not host.returned and at and frame >= at[1] then
            host.returned = true

            core.guard("finisher return", function()
                local turn = sdk.find_type_definition("System.Nullable`1<via.Quaternion>")
                local option = sdk.find_type_definition("System.Nullable`1<ace.mcPhantomWarp.OPTION>")
                local how = option and ValueType.new(option)
                if API.warp and turn and how and how.write_byte then
                    -- same option as the beta (Nullable<OPTION>, value at +4): TargetMode IGNORE_BLEND, with
                    -- ApplyMotionDiffPosition and ApplyMotionDiffRotation on
                    how:write_byte(0x0, 1)
                    how:write_byte(0x14, 1)
                    how:write_dword(0x18, 1)
                    how:write_dword(0x1c, 0x01010101)
                    p.hunter:call(API.warp, host.from, ValueType.new(turn), 0.2, how)
                end

                local action = WP.turn_to and WP.action_object and base.current_action(p)
                if action then
                    action:call(WP.turn_to, host.facing, 0.4, 0, 8)
                end
            end)
        end
    end

    if name ~= "renzoku_finish" or p.motion_id == 22 then
        -- the motion speed is set every frame, with the Quick Sheathe rate during _ActionFlag1
        local skill = kit.in_window(flags, "ActionFlag1", frame) and WP.skill and API.sheathe_rate
            and p.hunter:call(WP.skill)
        wp03.speed_now = skill and skill:call(API.sheathe_rate) or 1.0
    end

    local context = name == "double_slash" and WP.is_aim and WP.context and p.hunter:call(WP.context)
    if context and context:call(WP.is_aim) == true and kit.in_window(flags, "AimTurn", frame) then
        -- Focus Mode: while the body turns to the aim, the slide keeps the direction of the start
        wp03.slide = host.way
    end
end

return boost_moves
