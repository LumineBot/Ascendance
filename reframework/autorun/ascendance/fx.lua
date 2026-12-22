local core = require("ascendance.core")

local fx = { live = {} }

local API = core.api {
    create = { "via.GameObject", "create(System.String)" },
    destroy = { "via.GameObject", "destroy(via.GameObject)" },
    add = { "via.GameObject", "createComponent(System.Type)" },
    creator = { "via.effect.script.EffectInfoHolder", "set_creator(via.GameObject)" },
    transform = { "via.GameObject", "get_Transform()" },
    set_parent = { "via.Transform", "set_Parent(via.Transform)" },
    set_joint = { "via.Transform", "set_ParentJoint(System.String)" },
    set_position = { "via.Transform", "set_LocalPosition(via.vec3)" },
    set_world = { "via.Transform", "set_Position(via.vec3)" },
    world = { "via.Transform", "get_Position()" },
    rotation = { "via.Transform", "get_Rotation()" },
    set_rotation = { "via.Transform", "set_Rotation(via.Quaternion)" },
    set_local_rotation = { "via.Transform", "set_LocalRotation(via.Quaternion)" },
    set_scale = { "via.Transform", "set_LocalScale(via.vec3)" },
    joint = { "via.Transform", "getJointByName(System.String)" },
    joint_position = { "via.Joint", "get_Position()" },
    joint_rotation = { "via.Joint", "get_Rotation()" },
    set_resource = { "via.effect.EffectPlayer", "set_Resource(via.effect.EffectResourceHolder)" },
    set_action = { "via.effect.EffectPlayer", "set_Action(via.effect.PlayerAction)" },
    auto_start = { "via.effect.EffectPlayer", "set_AutoStart(System.Boolean)" },
    groups = { "via.effect.EffectPlayer", "set_GroupEnabled(System.Boolean)" },
    group_count = { "via.effect.EffectPlayer", "setGroupNamesCount(System.UInt64)" },
    group = { "via.effect.EffectPlayer", "setGroupNames(System.UInt64, via.effect.GroupName)" },
    group_name = { "via.effect.GroupName", "set_Name(System.String)" },
    state = { "via.effect.EffectPlayer", "get_State()" },
    add_extern = { "via.effect.EffectPlayer", "addExternParameter(via.effect.ExternParameter)" },
    get_extern = { "via.effect.EffectPlayer", "getExternParameter(System.String)" },
    extern_name = { "via.effect.ExternParameter", "set_Name(System.String)" },
    extern_color = { "via.effect.ExternParameter", "set_Color(via.Color)" },
}

local START = core.enum("via.effect.PlayerAction", "Start")
local FINISH = core.enum("via.effect.PlayerAction", "Finish")
local KILL = core.enum("via.effect.PlayerAction", "Kill")
local FINISHED = core.enum("via.effect.PlayerState", "Finished")
local IDLE = core.enum("via.effect.PlayerState", "Idle")
local RAD = math.pi / 180
local COLOR = sdk.find_type_definition("via.Color")

-- A parameter's type (0 float, 1 color, 2 ranged float, 3 bool, 4 string) has no setter, so type and value are
-- written straight into the native object. The offsets are from the base game's code and checked once.
local TYPE, VALUE, BOOL_VALUE, COLOR_AT = 0x2d, 0x10, 0x14, 0x28
local typed

local function can_type()
    if typed == nil then
        local probe = sdk.create_instance("via.effect.ExternParameter"):add_ref()
        local color = ValueType.new(COLOR)

        color:set_field("rgba", 0x12345678)
        probe:call(API.extern_color, color)
        typed = probe:read_dword(COLOR_AT) == 0x12345678

        if not typed then
            core.fail("effect parameters", "parameter layout not as expected; colors and switches are not passed")
        end
    end

    return typed
end

-- Applies the parameters of the effect's entry. `switches` overrides bools by name.
local function externs(player, list, switches, values)
    -- without a type it would count as float 0 and replace the effect's default, so set none
    if not can_type() then
        return
    end

    for _, e in ipairs(list) do
        if e.type then
            local parameter = sdk.create_instance("via.effect.ExternParameter"):add_ref()
            local on = switches and switches[e.name]
            parameter:call(API.extern_name, e.name)
            parameter:write_byte(TYPE, e.type)
            parameter:write_float(VALUE, values and values[e.name] or e.value)
            parameter:write_float(BOOL_VALUE, on == nil and e.bool or (on and 1.0 or 0.0))
            parameter:write_dword(COLOR_AT, e.color)
            player:call(API.add_extern, parameter)
        end
    end
end

-- Puts an effect where EPVExpertCommon.getRequestInfo does (base game 0x66dae20).
local function place(transform, spec)
    local o, r, s = spec.offset or { 0, 0, 0 }, spec.rotate or { 0, 0, 0 }, spec.scale or 1
    -- the beta rotates z, then x, then y on the parent's axes: qY * qX * qZ
    local x, y, z = r[1] * RAD / 2, r[2] * RAD / 2, r[3] * RAD / 2
    local sx, cx, sy, cy, sz, cz = math.sin(x), math.cos(x), math.sin(y), math.cos(y), math.sin(z), math.cos(z)
    local turn = Quaternion.new(cy * cx * cz + sy * sx * sz, cy * sx * cz + sy * cx * sz, sy * cx * cz - cy * sx * sz,
        cy * cx * sz - sy * sx * cz)
    local offset = Vector3f.new(o[1], o[2], o[3])

    if spec.turned then
        offset = core.turned(turn, offset)
    end

    transform:call(API.set_scale, Vector3f.new(s, s, s))

    if spec.detached then
        local joint = spec.joint and spec.joint ~= "" and spec.parent:call(API.joint, spec.joint)
        local at = joint and joint:call(API.joint_position) or spec.parent:call(API.world)
        local facing = joint and joint:call(API.joint_rotation) or spec.parent:call(API.rotation)
        local q = core.product(facing, turn)

        transform:call(API.set_world, at + core.turned(facing, offset))
        transform:call(API.set_rotation, Quaternion.new(q.w, q.x, q.y, q.z))
        return
    end

    transform:call(API.set_parent, spec.parent)

    if spec.joint and spec.joint ~= "" then
        transform:call(API.set_joint, spec.joint)
    end

    transform:call(API.set_position, offset)
    transform:call(API.set_local_rotation, turn)

    if spec.position then
        transform:call(API.set_world, spec.position + core.turned(spec.parent:call(API.rotation), offset))
    end
end

-- The player takes its file and its Start action in this frame's native update. While the file is still loading, the
-- action waits (base game 0xa572a90, the same code the beta's effects go through).
local function make(handle, spec)
    local holder = core.resource("via.effect.EffectResource", spec.path)
    local create = sdk.find_type_definition("via.GameObject"):get_method(API.create)
    local object = holder and create:call(nil, "AscendanceEffect")
    if not object then
        return
    end

    handle.object = object:add_ref()
    place(object:call(API.transform), spec)

    -- SoundEffectEvent.OnStart reads the holder's creator without a null check (0x8633ee5).
    if spec.creator then
        local info = object:call(API.add, sdk.typeof("via.effect.script.EffectInfoHolder"))
        if not info then
            return
        end

        info:call(API.creator, spec.creator)
    end

    local player = object:call(API.add, sdk.typeof("via.effect.EffectPlayer"))

    -- Started by itself and by the action, an effect registers its radial blur twice and releases it once (base game
    -- 0x38abe20, 0x38abd70). The leftover keeps the blur on screen and outranks the game's own blurs.
    if API.auto_start then
        player:call(API.auto_start, false)
    end

    player:call(API.set_resource, holder)

    if spec.group and API.group and API.group_count and API.group_name then
        local group = sdk.create_instance("via.effect.GroupName"):add_ref()
        group:call(API.group_name, spec.group)
        player:call(API.group_count, 1)
        player:call(API.group, 0, group)

        if spec.filter_group and API.groups then
            player:call(API.groups, true)
        end
    end

    if spec.externs and API.add_extern and API.extern_name and API.extern_color and COLOR then
        core.guard("effect parameters", externs, player, spec.externs, spec.switches, spec.values)
    end

    player:call(API.set_action, START)
    handle.player, handle.started = player, true
end

-- Queue from hooks. Only fx.update creates objects. Detached effects inherit the initial transform once.
-- Angles are in degrees. Set turned to rotate the offset as well.
function fx.play(spec)
    local p = core.player
    local mute = p and spec.kind ~= "bracer" and (spec.kind == "weapon" and p.mute_weapon or p.mute_body)
    if mute or not API.create or not API.set_resource then
        return nil
    end

    local handle = { spec = spec, age = 0, wait_idle = spec.wait_idle }
    fx.live[#fx.live + 1] = handle
    return handle
end

-- Until it has ended. One that was just asked for counts.
function fx.alive(handle)
    return handle ~= nil and (handle.player ~= nil or handle.spec ~= nil)
end

function fx.scale(handle, value)
    if handle and handle.spec then
        handle.spec.scale = value
    elseif handle and handle.object then
        handle.object:call(API.transform):call(API.set_scale, Vector3f.new(value, value, value))
    end
end

function fx.set_value(handle, name, value)
    if handle and handle.spec then
        handle.spec.values = handle.spec.values or {}
        handle.spec.values[name] = value
        return
    end

    if handle and handle.player and API.get_extern and can_type() then
        local parameter = handle.player:call(API.get_extern, name)
        if parameter then
            parameter:write_float(VALUE, value)
        end
    end
end

-- Turns a switch of a running effect on or off, the way the game does it (base game 0x9c2a339).
function fx.switch(handle, name, on)
    if handle and handle.spec then
        handle.spec.switches = handle.spec.switches or {}
        handle.spec.switches[name] = on
        return
    end

    if not handle or not handle.player or not API.get_extern or not can_type() then
        return
    end

    local parameter = handle.player:call(API.get_extern, name)
    if parameter then
        parameter:write_float(BOOL_VALUE, on and 1.0 or 0.0)
    end
end

-- The player keeps one action until its update takes it, so a stop sent before it took the Start would replace the Start
-- and the effect would never show. Such a stop waits for fx.update.
local function send(handle, action)
    local ok, state = pcall(function() return handle.player:call(API.state) end)
    if ok and state == IDLE then
        handle.waiting = action
        return
    end

    handle.waiting = nil
    pcall(function() handle.player:call(API.set_action, action) end)
end

function fx.stop(handle)
    if not handle or handle.stopping then
        return
    end

    handle.spec = nil

    if handle.player then
        handle.stopping = true
        send(handle, FINISH)
    end
end

-- Removes the effect immediately. Use fx.stop to let a loop finish its cycle.
function fx.kill(handle)
    if not handle then
        return
    end

    handle.spec = nil

    if handle.player then
        handle.stopping, handle.stopped = true, 10
        send(handle, KILL)
    end
end

local function destroy(handle)
    if handle.object then
        pcall(function() handle.object:call(API.destroy, handle.object) end)
    end

    handle.object, handle.player, handle.spec = nil, nil, nil
end

-- Makes the effects asked for in this frame and removes finished ones. Stopped ones that never report their end are
-- dropped after 5 seconds, one-shots after 60. A handle marked `loop` lives until it is stopped.
function fx.update(dt)
    for i = #fx.live, 1, -1 do
        local handle = fx.live[i]
        local spec = handle.spec
        handle.age = handle.age + dt

        if handle.stopping then
            handle.stopped = (handle.stopped or 0) + dt
        end

        local fresh = spec ~= nil
        if fresh then
            handle.spec = nil
            core.guard("effect", make, handle, spec)
        end

        if handle.waiting then
            send(handle, handle.waiting)
        end

        local ok, state = pcall(function() return handle.player:call(API.state) end)
        local done = state == FINISHED

        if handle.wait_idle and handle.stopping then
            -- Finished ends emission. CreatedEffectContainer waits for Idle (base game 0x9c26970, beta 0x54346f9).
            done = state == IDLE and not handle.waiting
        end

        if not ok or (not fresh and done) or (handle.stopped or 0) > 5
            or (handle.age > 60 and not handle.loop) then
            destroy(handle)
            table.remove(fx.live, i)
        end
    end
end

function fx.clear()
    for i, handle in ipairs(fx.live) do
        destroy(handle)
        fx.live[i] = nil
    end
end

return fx
