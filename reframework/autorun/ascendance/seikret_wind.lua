local core = require("ascendance.core")
local data = require("ascendance.data.seikret").air.wind
local input = require("ascendance.seikret_input")
local wind = { sealed = {} }

local API = core.api {
    scene = { "via.SceneManager", "get_CurrentScene()" },
    find = { "via.Scene", "findGameObject(System.Guid)" },
    get = { "via.GameObject", "getComponent(System.Type)" },
    ready = { "via.physics.ColliderSet", "get_Ready()" },
    count = { "via.physics.ColliderSet", "get_CollidersCount()" },
    collider = { "via.physics.ColliderSet", "getCollider(System.UInt32)" },
    enabled = { "via.physics.Collidable", "get_Enabled()" },
    controller = { "app.mcPorterCommunicator", "get_MasterController()" },
    mode = { "app.cMasterPorterControllerEntity", "getMoveMode()" },
    state = { "app.CharacterBase", "get_StandState()" },
    flag_on = { "app.CharacterBase", "checkContinueFlag(app.CharacterDef.CONTINUE_FLAG)" },
    enable = { "app.CharacterBase", "onContinueFlag(app.CharacterDef.CONTINUE_FLAG)" },
    argument = { "app.PorterCharacter", "get_ActionArgument()" },
    destination = { "app.cCharacterActionDestination", "set_Position(System.Nullable`1<via.vec3>)" },
    requested = { "app.cPorterMoveInfo", "get_IsDirectionRequested()" },
    heading = { "app.cPorterMoveInfo", "get_RequestDirection()" },
    direction = { "app.cPorterMoveInfo", "set_Direction(via.vec3)" },
    prev = { "app.PorterCharacter", "get_PosPrev()" },
    speed = { "app.PorterCharacter", "getMoveSpeed()" },
    basic = { "app.PorterCharacter", "get_BasicMotionSeq()" },
    request = { "app.PorterCharacter", "requestAction(ace.ACTION_ID, System.Boolean)" },
    applied = { "app.PorterCharacter", "updateMotionRootApplied(via.vec3, via.Quaternion)" },
    position = { "via.Transform", "set_Position(via.vec3)" },
    seconds = { "app.cCharacterActionBase", "get_CharaElapsedSecond()" },
    manual = { "app.cPorterContext", "isManualMoving()" },
    flag = { "app.cPorterContext", "checkPtContinueFlag(app.PorterDef.CONTINUE_FLAG)" },
    cast = { "app.AppRaycastManager", "castRayImmediate(app.RAY_CAST_TYPE, via.vec3, via.vec3, System.Action`1<via.physics.CastRayResult>)" },
    contacts = { "via.physics.CastRayResult", "get_NumContactPoints()" },
    contact = { "via.physics.CastRayResult", "getContactPoint(System.UInt32)" },
    scale = { "app.cPorterMoveInfo", "get_DirectionScale()" },
}

local GROUND = core.enum("app.CharacterDef.STAND_STATE", "GROUND")
local ZERO_G = core.enum("app.CharacterDef.CONTINUE_FLAG", "ZERO_GRAVITY")
local ROOT_OFF = core.enum("app.CharacterDef.CONTINUE_FLAG", "MOTION_ROOT_TRANS_OFF")
local TERRAIN = core.enum("app.RAY_CAST_TYPE", "TERRAIN_CHARACTER")
local AUTO = core.enum("app.PorterDef.MOVE_MODE", "AUTO")
local TOP = core.enum("app.PorterDef.TURN_TYPE", "TOP")
local NO_TURN = core.enum("app.PorterDef.CONTINUE_FLAG", "DISABLE_TURN")
local NO_90 = core.enum("app.PorterDef.CONTINUE_FLAG", "DISABLE_MOVING_TURN_90")
local NO_180 = core.enum("app.PorterDef.CONTINUE_FLAG", "DISABLE_MOVING_TURN_180")
local vec = Vector3f.new
local source, zones

local function provider()
    if not package or not package.loaded then
        return
    end

    local map = package.loaded["ascendance.eyrie"]
    local config = package.loaded["ascendance.eyrie.data.eyrie"]
    if type(map) == "table" and type(config) == "table" and type(config.wind) == "table"
        and type(map.active) == "function" and type(map.busy) == "function" and map.active() and not map.busy() then
        return config.wind
    end
end

function wind.active()
    return provider() ~= nil
end

local function prepare(sets)
    zones = {}
    source = sets

    for _, set in ipairs(sets) do
        local guid = ValueType.new(sdk.find_type_definition("System.Guid"))

        for i = 1, 4 do
            guid:write_dword((i - 1) * 4, set.guid[i])
        end

        for i, row in ipairs(set.currents) do
            local a, b = vec(table.unpack(row._P0)), vec(table.unpack(row._P1))
            local axis = b - a
            local length = axis:length()
            if length > 0 then
                local dir = axis:normalized()
                local r = row.radius

                zones[#zones + 1] = {
                    guid = guid, count = #set.currents, index = i - 1, row = row,
                    x1 = math.min(a.x,b.x) - r, x2 = math.max(a.x,b.x) + r,
                    y1 = math.min(a.y,b.y) - r, y2 = math.max(a.y,b.y) + r,
                    z1 = math.min(a.z,b.z) - r, z2 = math.max(a.z,b.z) + r,
                    start = a, dir = dir, length = length, radius2 = r * r,
                    up = row._IsUseInjectionDirection,
                    facing = row._IsUseInjectionDirection and vec(table.unpack(row._InjectionDirection)) or dir,
                }
            end
        end
    end
end

local function enabled(zone)
    local scene = sdk.find_type_definition("via.SceneManager"):get_method(API.scene):call(nil)
    local obj = scene and scene:call(API.find, zone.guid)
    local body = obj and obj:call(API.get, sdk.typeof("via.physics.ColliderSet"))
    if body and body:call(API.ready) and body:call(API.count) == zone.count then
        local collider = body:call(API.collider, zone.index)
        return collider and collider:call(API.enabled)
    end
end

local function closest(zone, pos, length)
    local t = math.max(0, math.min(length, (pos - zone.start):dot(zone.dir)))
    return zone.start + zone.dir * t
end

local function inside(zone, pos)
    local x, y, z = pos.x, pos.y, pos.z
    if x >= zone.x1 and x <= zone.x2 and y >= zone.y1 and y <= zone.y2 and z >= zone.z1 and z <= zone.z2 then
        local offset = pos - closest(zone, pos, zone.length)
        if offset:dot(offset) <= zone.radius2 then
            return true
        end
    end

    local b = zone.row.box
    if b then
        x, y, z = x - b[10], y - b[11], z - b[12]
        return math.abs(x * b[1] + y * b[2] + z * b[3]) <= b[13]
            and math.abs(x * b[4] + y * b[5] + z * b[6]) <= b[14]
            and math.abs(x * b[7] + y * b[8] + z * b[9]) <= b[15]
    end
end

-- The add-on owns the colliders and their weather and story conditions.
local function current(s, pos)
    local sets = provider()
    if not sets then
        s.touching = nil
        return
    end

    if sets ~= source then
        prepare(sets)
        s.touching = nil
    end

    local best

    for _, zone in ipairs(zones) do
        if (not best or zone.row._Priority < best.row._Priority) and inside(zone, pos) and enabled(zone) then
            best = zone
        end
    end

    -- PorterZoneController also processes SEPARATE after the live contacts (0x5444a6f, 0x56d2d7e).
    local last = s.touching
    s.touching = best

    if last and (not best or last.row._Priority < best.row._Priority) and enabled(last) then
        return last
    end

    return best
end

local function auto(s)
    if core.cfg.seikret_auto_glide == 0 or not s.comm then
        return true
    end

    local controller = s.comm:call(API.controller)
    return controller and controller:call(API.mode) == AUTO
end

function wind.fall(s, pos)
    local zone = current(s, pos)
    local prev = s.contact
    s.contact = zone

    if zone and not prev and auto(s) then
        s.porter:call(API.request, core.action_id(0, 38), true)
        s.lift = zone.up and 52 or nil
        return true
    end
end

function wind.ground(s, index)
    s.lift = nil

    if not wind.active() or index < 0 or index > 15 and index ~= 27 or s.porter:call(API.state) ~= GROUND then
        s.contact, s.touching = nil, nil
        return
    end

    local pos = core.position(s.porter)
    local zone = current(s, pos)
    s.contact = zone

    if not zone or not zone.up or not auto(s) or s.porter:call(API.flag_on, ZERO_G) then
        return
    end

    local dir = s.move:call(API.requested) and s.move:call(API.heading) or input.forward(s)
    if not zone.row._IsNotCheckAngle and math.abs(input.yaw(dir, zone.start - pos)) > data.up then
        return
    end

    local dest = s.porter:call(API.argument):get_field("Destination")
    dest:call(API.destination, core.nullable_vec3(zone.start))
    s.lift = 50
    s.porter:call(API.request, core.action_id(0, 37), true)
end

local function look(dir)
    local yaw = math.atan(dir.x, dir.z) * 0.5
    local pitch = -math.atan(dir.y, math.sqrt(dir.x * dir.x + dir.z * dir.z)) * 0.5
    local x, y, c, d = math.sin(pitch), math.sin(yaw), math.cos(pitch), math.cos(yaw)
    return { x = x * d, y = y * c, z = -x * y, w = c * d }
end

local function bend(from, to)
    local a, b = look(from), look(to)
    local dot = a.x * b.x + a.y * b.y + a.z * b.z + a.w * b.w
    local angle = math.acos(math.min(1, math.abs(dot)))
    if angle > 0 then
        return { a = a, b = b, angle = angle, sign = dot < 0 and -1 or 1, step = 0 }
    end
end

-- cAirStreamMove.getDirection (0xb83150) keeps both rotations fixed through the bend.
local function direction(flow, dt)
    local curve = flow.bend
    if not curve then
        return flow.zone.dir
    end

    local step = curve.step + math.rad(data.next_turn) * dt
    local a, b, angle = curve.a, curve.b, curve.angle
    if step >= angle then
        flow.bend = nil
        return flow.zone.dir
    end

    curve.step = step
    local left = math.sin(angle - step) / math.sin(angle)
    local right = math.sin(step) / math.sin(angle) * curve.sign

    return core.turned({
        x = a.x * left + b.x * right, y = a.y * left + b.y * right,
        z = a.z * left + b.z * right, w = a.w * left + b.w * right,
    }, vec(0, 0, 1))
end

local function advance(flow, target, accel, dt)
    local start = flow.speed
    if start == target then
        return target * dt
    end

    local duration = math.min(dt, math.abs(target - start) / accel)
    flow.speed = start + (target > start and 1 or -1) * accel * duration
    return (start + flow.speed) * 0.5 * duration + target * (dt - duration)
end

-- StoryUtil.calcShortestPos (0xb84040) projects the center line onto nearby terrain.
local function center_offset(zone, pos)
    local point = closest(zone, pos, zone.length * 2)
    local rays = sdk.get_managed_singleton("app.AppRaycastManager")
    local hit = rays and rays:call(API.cast, TERRAIN, point + vec(0,2,0), point - vec(0,3,0), nil)
    if hit and hit:call(API.contacts) > 0 then
        point = hit:call(API.contact, 0):get_field("Position")
    end

    if zone.up and point.y < pos.y then
        point = vec(point.x, pos.y, point.z)
    end

    return point - pos
end

-- cMoveToCenter.getMoveValue (0xb83290) finishes the slowdown along its original offset.
local function drift(flow, pos, dt, steering)
    if not flow.center then
        return vec(0,0,0)
    end

    local zone = flow.zone
    flow.ramp = math.min(1, flow.ramp + dt)
    local scale = flow.reverse and 0.2 or 1

    if flow.remaining then
        local diff = flow.offset or center_offset(zone, pos)
        local t = math.max(0, flow.remaining - dt)
        local change = math.cos(t * math.pi / 2) - math.cos(flow.remaining * math.pi / 2)
        flow.remaining, flow.offset = t, diff

        if t == 0 then
            flow.remaining, flow.offset, flow.center = nil, nil, false
        end

        return diff * (change * scale)
    end

    local diff = center_offset(zone, pos)
    local distance = diff:length()
    local step = data.center * zone.row._ToCenterSpeedRate * flow.ramp * dt
    if step > distance or distance == 0 then
        flow.center = false
        return diff * scale
    elseif distance - step <= 2 or steering then
        flow.remaining, flow.offset = 1, diff
    end

    return diff * (step * scale / distance)
end

local function steer(s, p, flow, dt)
    local zone = flow.zone
    local row = zone.row
    local magnitude, dir, enabled

    if not s.companion then
        magnitude, dir, enabled = input.movement(p)
    end

    local moving = not row._IsProhibitsMoveAndRotation and magnitude and magnitude >= data.stick
    local angle = moving and dir and math.abs(input.yaw(zone.facing, dir))
    local reverse = row._IsPossibleReverseGlide and enabled and angle and angle >= data.reverse
    if flow.reverse and not reverse then
        flow.ramp, flow.remaining, flow.offset = 0, nil, nil
    end

    flow.reverse = reverse
    flow.time = flow.time + dt
    local steering = angle and s.context:call(API.manual)
        and (row._IsPossibleReverseGlide or flow.time >= data.delay and angle <= data.limit)
    if steering and (dir.x ~= 0 or dir.z ~= 0) then
        flow.target = dir
    else
        flow.target = zone.facing
    end

    return moving, steering
end

local function moving_turn(s, flow, forward, target, play, p)
    if flow.zone.row._IsProhibitsMoveAndRotation or s.context:call(API.flag, NO_TURN) then
        return
    end

    local angle = input.yaw(forward, target)
    local turn = math.abs(angle)
    local range = s.context:call(API.manual) and data.manual or data.auto

    if turn >= data.about and not s.context:call(API.flag, NO_180) then
        play(s, p, flow.up and 106 or 102, angle < 0)
    elseif turn >= range[1] and turn <= range[2] and not s.context:call(API.flag, NO_90) then
        play(s, p, flow.up and 104 or 100, angle < 0)
    end
end

local function slope(forward, pitch)
    local yaw = math.atan(forward.x, forward.z)
    return vec(math.sin(yaw) * math.cos(pitch), math.sin(pitch), math.cos(yaw) * math.cos(pitch))
end

local function move(s, p, flow, pos, dt)
    local zone = flow.zone
    local row = zone.row
    local moving, steering = steer(s, p, flow, dt)
    flow.dir = direction(flow, dt)
    local distance = advance(flow, row._SpeedRate * data.speed, flow.accel, dt)
    flow.rate = flow.reverse and row._ReverseSpeedRate or 1
    local delta = flow.dir * (distance * flow.rate) + drift(flow, pos, dt, steering)

    if not zone.up or moving and not flow.launch then
        local speed = data.move * (flow.reverse and row._ReversePorterSpeedRate or 1)
        local dir = input.forward(s)

        if zone.up then
            speed = speed * s.move:call(API.scale)
        else
            local pitch = math.atan(zone.dir.y, math.sqrt(zone.dir.x ^ 2 + zone.dir.z ^ 2))
            dir = slope(dir, flow.reverse and -pitch or pitch)
        end

        delta = delta + dir * (speed * dt)
    end

    return delta
end

local function leave(s)
    local flow = s.flow
    if flow then
        s.action:set_field("_OverwiteTurnType", flow.turn_type)
        s.action:set_field("_OverwriteDirection", flow.direction)
        s.flow = nil
    end
end

local function reset_stuck(s, threshold)
    local timer = s.action:get_field("_StuckTimer")
    if timer:get_field("_Timer") == 0 and not timer:get_field("_IsTimeOut") then
        return
    end

    if threshold and s.porter:call(API.speed) < threshold then
        return
    end

    timer:set_field("_Timer", 0)
    timer:set_field("_IsTimeOut", false)
    s.action:set_field("_StuckTimer", timer)
end

-- cGlide.doEnter (0xd9d00c, 0xd9d08e) also runs when the motion stays the same.
local function enter(s)
    reset_stuck(s)
    s.action:get_field("_AcThroughWall"):set_field("_IsThroughWallFilter", true)
end

local function turning(id)
    return id and id >= 100 and id <= 106
end

-- mcPorterAirStreamFlow.setInertiaMoveParam and getAddInertiaPorterMove (0x5be4250, 0xb83770).
local function inertia(s, dt)
    local flow = s.inertia
    local delta = flow.dir * advance(flow, 0, flow.accel, dt)

    if s.id == 55 then
        local dir = slope(input.forward(s), -math.rad(35) * flow.time / data.inertia)
        delta = delta + dir * advance(flow.glide, 9.11, flow.glide.accel, dt)
    end

    flow.time = flow.time + dt
    if flow.time >= data.inertia then
        s.inertia = nil
    end

    return delta
end

local function exit(s, p, pos, dt, play)
    local flow = s.flow
    if flow then
        local speed = flow.speed * flow.rate
        local duration = math.min(data.duration, data.inertia)

        s.inertia = {
            time = 0, dir = flow.dir, speed = speed, accel = speed / duration,
            glide = { speed = data.move, accel = (9.11 - data.move) / duration },
        }

        local dir = flow.zone.up and flow.zone.facing or pos - s.porter:call(API.prev)
        if not flow.zone.up and dir:length() >= 2 ^ -23 then
            dir = dir:normalized()
        end

        local dest = s.porter:call(API.argument):get_field("Destination")
        dest:call(API.destination, core.nullable_vec3(pos + dir * 100))
        local flat = vec(dir.x, 0, dir.z)
        if flat:length() <= 1e-8 then
            flat = input.forward(s)
        end

        s.move:call(API.direction, flat:normalized())
        leave(s)

        if play(s, p, 55) then
            enter(s)
        end
    end

    if s.inertia then
        s.wind_dt = dt
    end

    return flow ~= nil
end

-- mcAirStreamFlow.setParam (0x5be3c30) samples the actual displacement at every handoff.
local function section(s, flow, zone, forward)
    local previous = flow.zone
    local from = flow.previous and previous.dir or forward
    flow.bend = previous and not zone.up and bend(from, zone.dir) or nil
    flow.speed = s.porter:call(API.speed)
    flow.accel = previous and data.next_accel or data.accel
    flow.dir, flow.target, flow.reverse, flow.rate = zone.dir, zone.facing, false, 1

    if not previous or zone.row._Priority ~= previous.row._Priority then
        flow.ramp = 0
    end

    flow.center, flow.offset = true, nil
    flow.time, flow.zone, flow.previous = 0, zone, previous
end

-- The action can lag the collider while _RequestGlideActionDisable is set (0x139a27, 0x13a0b4).
local function transition(s, p, flow, locked, play)
    local up = flow.zone.up
    local turn = turning(s.id)
    if up == flow.up or flow.up ~= nil and locked and not turn then
        return false
    end

    local id, opening

    if up then
        id = turn and 51 or s.lift or (flow.up == false and 50 or 53)
    elseif flow.up then
        id = 55
    elseif not turn then
        local current_id = s.layer:call(core.API.layer_motion)
        opening = s.id ~= nil or current_id ~= 102 and current_id ~= 103
    end

    if (id or s.id or opening) and not play(s, p, id, nil, opening) then
        return true
    end

    enter(s)
    flow.up, flow.launch = up, up and s.lift == 50
    s.lift = nil
    return true
end

function wind.glide(s, p, window, frame, ended, play, locked)
    local pos = core.position(s.porter)
    local zone = current(s, pos)
    wind.sealed[s.porter:get_address()] = zone and zone.row._IsProhibitFall
    local dt = s.action:call(API.seconds)
    s.contact = zone

    if dt <= 0 then
        return zone ~= nil or s.flow ~= nil
    end

    if not zone then
        s.lift = nil
        return exit(s, p, pos, dt, play)
    end

    local flow = s.flow
    if not flow then
        if not s.action:get_type_definition():is_a("app.PorterCommonAction.cGlide") then
            return false
        end

        flow = {
            turn_type = s.action:get_field("_OverwiteTurnType"),
            direction = s.action:get_field("_OverwriteDirection"),
        }

        s.flow, s.inertia = flow, nil
    end

    local forward = input.forward(s)
    local target = flow.target or forward

    if zone ~= flow.zone then
        section(s, flow, zone, forward)
    end

    if target.x == 0 and target.z == 0 then
        target = forward
    end

    s.action:set_field("_OverwiteTurnType", TOP)
    s.action:set_field("_OverwriteDirection", core.nullable_vec3(target))

    if not transition(s, p, flow, locked, play) then
        if ended and s.id ~= 51 then
            local restart = flow.launch or turning(s.id)

            if play(s, p, flow.up and 51 or nil) then
                flow.launch = false

                if restart then
                    enter(s)
                end
            end
        elseif not s.id or s.id == 51 or window.cancel and frame >= window.cancel then
            moving_turn(s, flow, forward, target, play, p)
        end
    end

    s.wind_dt = dt
    return true
end

function wind.upward(s)
    return s.flow and s.flow.up
end

function wind.clear(s)
    leave(s)
    s.wind_dt, s.lift, s.inertia = nil, nil, nil
    wind.sealed[s.porter:get_address()] = nil
end

function wind.suppress_root(s)
    if s.wind_dt and (s.flow and not s.flow.launch or s.inertia and s.id == 55) then
        s.porter:call(API.enable, ROOT_OFF)
    end
end

-- cGlide.doUpdate (0x8fa7b8) excludes upward movement from the stuck timer in a current.
function wind.after_glide(s)
    if not s.porter:call(API.basic):get_field("_GlideStuck") then
        return
    end

    local threshold

    if not turning(s.id) then
        threshold = s.flow and s.flow.up == false and data.stuck or s.action:get_field("_StuckThresholdSpeed")
    end

    reset_stuck(s, threshold)
end

-- PORTER_AIRSTREAM_FLOW runs after root motion, just before gravity (0xfba6df, 0xb82490).
local function apply(s, p)
    local dt = s.wind_dt
    s.wind_dt = nil

    if not dt or not s.action or not core.cfg.enabled or not wind.active() then
        return
    end

    if not s.companion and (not p or p.paused or not core.same(p.hunter, s.hunter)) then
        return
    end

    local transform = s.porter:call(core.API.character_object):call(core.API.object_transform)
    local pos = transform:call(core.API.transform_position)
    local delta = s.flow and move(s, p, s.flow, pos, dt) or inertia(s, dt)
    transform:call(API.position, pos + delta)
end

function wind.install(find, scout)
    sdk.hook(sdk.find_type_definition("app.PorterCharacter"):get_method(API.applied), function(args)
        local s = find("porter", sdk.to_int64(args[2]))
        if s and s.wind_dt then
            thread.get_hook_storage().wind = s
        elseif not s or s.companion and not s.action then
            core.guard("Seikret updraft start", scout, args[2])
        end
    end, function(ret)

        local s = thread.get_hook_storage().wind
        if s and s == find("porter", s.porter:get_address()) then
            core.guard("Seikret current", apply, s, core.player)
        end

        return ret
    end)
end

return wind
