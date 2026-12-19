local core = require("ascendance.core")

-- Other players see which action a hunter runs, but not its motion. The moves of this mod change the motion of a base
-- game action, so without this they show as that action's own motion for everybody else. The sending copy names the
-- motion in the action's sync message, the receiving copy plays it on that hunter while the action runs.
local online = {}

local API = core.api {
    network = { "app.cMasterPlayerControllerEntity", "get_Network()" },
    send = { "app.cMasterHunterNetwork", "sendPacket_ActionInternalSync(System.Boolean, System.UInt32)" },
    receive = { "app.cReplicaHunterNetwork", "receivePacket_ActionInternalSync(app.net_packet.cPlActionInternalSync)" },
    character = { "app.cReplicaHunterNetwork", "get_Character()" },
}

-- The marked value: this mark, the version, the motion, half its start frame. Other mods use the same message with
-- marks of their own (0xB5 Great Sword Boost, 0x5E Surge Slash Combo).
local MARK, VERSION = 0xA5, 1
local HEADER = MARK << 8 | VERSION
local START_WAIT = 0.5 -- seconds in which the replica may still start the action that belongs to the motion
local BLEND = 10       -- frames
local FRONT_FADE = core.enum("via.motion.InterpolationMode", "FrontFade")
local LINEAR = core.enum("via.motion.InterpolationCurve", "Linear")

local weapons = {} -- weapon type -> the weapon's online table, see wp00.online
local sent = {}    -- the local hunter's last motion: { motion, frame }
local others = {}  -- by address of another player's hunter

local function key(category, index)
    return category * 1000 + index
end

-- A later start frame is sent as the last one the value can hold, the receiver then plays the motion from there.
local function pack(motion, frame)
    return HEADER << 16 | (motion & 0xFF) << 8 | math.min(math.floor(frame / 2), 0x7F) << 1
end

local function unpack(value)
    return value >> 8 & 0xFF, (value >> 1 & 0x7F) * 2
end

-- Called after the weapon's update. The game sends the action that runs at this moment, so a motion goes out in the
-- frame its action has really started.
function online.send(p, weapon)
    local w = weapons[weapon.type]
    if not w then
        return
    end

    local bank, motion = p.layer:call(core.API.layer_bank), p.layer:call(core.API.layer_motion)
    local frame = p.layer:call(core.API.layer_frame)
    if bank ~= w.bank then
        sent.motion = nil
        return
    end

    local new = motion ~= sent.motion or frame < sent.frame
    sent.motion, sent.frame = motion, frame

    -- Some actions read the marked value themselves (the idle, the guard, the tackle), so only these carry it.
    if not new or not w.carriers[key(p.category, p.index)] or not p.entity then
        return
    end

    local network = p.entity:call(API.network)
    if network then
        network:call(API.send, true, pack(motion, frame))
    end
end

local function layer_of(hunter, w)
    local motion = hunter:call(core.API.motion_component)
    if not motion or not core.attach_bank(motion, w.resource, true) then
        return nil
    end

    return motion:call(core.API.layer, 0)
end

-- The game can switch between the two actions of a pair while one motion plays.
local function runs_carrier(other)
    local category, index = core.live_action(other.hunter)
    local now = category and key(category, index)
    return now ~= nil and (now == other.action or other.w.pairs[now] == other.action)
end

local function play(layer, other, frame, blend)
    layer:call(core.API.change_motion_blend, other.w.bank, other.motion, frame + 0.0, blend + 0.0,
        FRONT_FADE, LINEAR)
    other.frame = frame
end

local function step(address, other)
    local w = other.w
    if other.hunter:call(core.API.weapon_type) ~= other.weapon then
        others[address] = nil
        return
    end

    -- the bank is found one frame after it was added
    local layer = layer_of(other.hunter, w)
    if not layer then
        if os.clock() - other.since > START_WAIT then
            others[address] = nil
        end

        return
    end

    if not runs_carrier(other) then
        if other.started or os.clock() - other.since > START_WAIT then
            others[address] = nil
        end

        return
    end

    if not other.started then
        other.started = true
        play(layer, other, other.frame, BLEND)
        return
    end

    local length = w.motions[other.motion].frames
    local loops = w.loops[other.motion]

    if layer:call(core.API.layer_bank) == w.bank and layer:call(core.API.layer_motion) == other.motion then
        other.frame = layer:call(core.API.layer_frame)
    elseif other.frame >= length - 2 and not loops then
        others[address] = nil
    else
        -- the replica's action set its own motion again
        play(layer, other, (other.frame + 1) % length, 0)
    end
end

local function receive(args)
    -- the mark uses the top bit, so the value must not count as negative
    local value = sdk.to_managed_object(args[3]):get_field("MarkedValue") & 0xFFFFFFFF
    if value >> 16 ~= HEADER then
        return
    end

    local packet, network = sdk.to_managed_object(args[3]), sdk.to_managed_object(args[2])
    local hunter = network:call(API.character)
    local weapon = hunter and hunter:call(core.API.weapon_type)
    local w = weapon and weapons[weapon]
    local motion, frame = unpack(value)

    if core.cfg.enabled and w and w.motions[motion] then
        others[hunter:get_address()] = { hunter = hunter:add_ref(), w = w, weapon = weapon, motion = motion,
            frame = frame, since = os.clock(), action = key(packet:get_field("ActionCategory"),
            packet:get_field("ActionIndex")) }
    end

    return sdk.PreHookResult.SKIP_ORIGINAL -- the value means nothing to the game
end

function online.install(list)
    for _, weapon in ipairs(list) do
        local w = weapon.online
        if w then
            w.carriers, w.pairs, w.loops = {}, {}, {}

            for motion, entry in pairs(w.motions) do
                w.loops[motion] = entry.name ~= nil and entry.name:find("_Loop$") ~= nil
            end

            for _, class in ipairs(w.carrier_classes) do
                local at = w.actions[class]
                w.carriers[key(at[1], at[2])] = true
            end

            for _, pair in ipairs(w.pair_classes) do
                local first, second = w.actions[pair[1]], w.actions[pair[2]]
                w.pairs[key(second[1], second[2])] = key(first[1], first[2])
                w.pairs[key(first[1], first[2])] = key(second[1], second[2])
            end

            weapons[weapon.type] = w
        end
    end

    if API.receive and API.character then
        sdk.hook(sdk.find_type_definition("app.cReplicaHunterNetwork"):get_method(API.receive), function(args)
            local ok, result = pcall(receive, args)
            if not ok then
                core.fail("online receive", result)
                return
            end

            return result
        end, function(retval) return retval end)
    end

    -- before the skeletons move, so the replica's own motion never shows for a frame
    re.on_pre_application_entry("UpdateMotion", function()
        for address, other in pairs(others) do
            local ok, err = pcall(step, address, other)
            if not ok then
                others[address] = nil
                core.fail("online motion", err)
            end
        end
    end)
end

return online
