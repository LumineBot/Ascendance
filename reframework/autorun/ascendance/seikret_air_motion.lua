local core = require("ascendance.core")
local motions = require("ascendance.motions")
local fx = require("ascendance.fx")
local sound = require("ascendance.sound")
local seikret = require("ascendance.data.seikret")
local data = seikret.air
local motion = {}

local API = core.api {
    supporter = { "app.PorterCharacter", "get_PtMot()" },
    rider = { "app.HunterCharacter", "get_HunterMot()" },
    ended = { "app.PorterCharacter.cMotionSupporter", "isMotionEnd(System.Int32)" },
    set = { "ace.cCharacterMotionSupporter", "setMotion(System.UInt32, System.Int32)" },
    empty = { "ace.cCharacterMotionSupporter", "setEmptyMotion(System.Int32, System.Int32)" },
    mount_bank = { "app.PorterCharacter", "get_MoveBank()" },
    rider_bank = { "app.HunterCharacter", "get_MoveBank()" },
    lean = { "ace.mcCharacterMoveBank", "setMoveBankParam(ace.user_data.CharacterMoveBank)" },
    parts = { "app.PorterCommonSubAction.c2WayPartsLayerMotionPlay", "getMotionSetID(System.Int32)" },
    rein = { "app.PorterCharacter", "get_Rein()" },
    attach = { "app.mcPorterRein", "getAttachParam()" },
    base_view = { "app.cPorterContext", "get_BaseActionCameraAttachParamGuid()" },
    set_base_view = { "app.cPorterContext", "set_BaseActionCameraAttachParamGuid(System.Guid)" },
    override = { "app.cPorterContext", "get_OverrideActionCameraAttachParamGuid()" },
    set_override = { "app.cPorterContext", "set_OverrideActionCameraAttachParamGuid(System.Guid)" },
    effects = { "app.PorterCharacter", "get_PorterEquipEffectController()" },
    visible = { "app.mcPorterEquipEffectController", "isEnablePlayEffect()" },
    delta = { "app.cCharacterActionBase", "get_CharaDeltaTime()" },
    transform = { "via.GameObject", "get_Transform()" },
}

local params = {}
local views = {}
local REIN = "app.user_data.PorterReinData"
local equip_015 = { [401] = 102, [402] = 101, [403] = 103 }
local start_view = sdk.find_type_definition("app.CameraCommonAttachParam.Guid"):get_field("PorterRideGlideStart")

local function parameter(key)
    if not params[key] then
        local kind = key == "ropes" and REIN or "ace.user_data.CharacterMoveBank"
        local param = sdk.create_userdata(kind, data[key .. "_param"])
        params[key] = param and param:add_ref()
    end

    return params[key]
end

function motion.preload(list)
    list[#list + 1] = { "via.motion.MotionBankResource", data.rider.path }

    for _, key in ipairs({ "mount", "rider", "ropes" }) do
        parameter(key)
    end

    for _, e in pairs(data.effects) do
        list[#list + 1] = { "via.effect.EffectResource", e.path }
    end
end

local function upward_grip()
    local ropes = parameter("ropes")
    local presets = ropes and ropes:get_field("_RiderConstData")
    if presets then
        for i = 0, presets:get_size() - 1 do
            local row = presets:get_element(i)
            if row and row:get_type_definition():is_a("app.user_data.PorterRopesData`1.RiderConstInfo<app.PorterReinGripType.TYPE_Fixed>")
                and row:get_field("_PresetType") == data.grip then
                return row:get_field("_RiderConstData")
            end
        end
    end
end

local function view(key)
    if not views[key] then
        local id = ValueType.new(sdk.find_type_definition("System.Guid"))

        for i, value in ipairs(data.camera[key]) do
            id:write_dword((i - 1) * 4, value)
        end

        views[key] = id
    end

    return views[key]
end

-- cGlide writes the camera override every update, including its loop phase.
function motion.camera(s)
    local id = s.id
    if id == 20 then
        s.view = s.view or s.context:call(API.base_view)
        s.context:call(API.set_base_view, view("jump"))
    elseif s.view then
        s.context:call(API.set_base_view, s.view)
        s.view = nil
    end

    if id and id ~= 51 then
        s.override = s.context:call(API.override)
        local camera

        if id == 0 or id == 1 or id == 3 or id == 4 then
            camera = view(id == 1 and "loop" or "start")
        else
            camera = start_view:get_data(nil)
        end

        s.context:call(API.set_override, camera)
    elseif s.override then
        s.context:call(API.set_override, s.override)
        s.override = nil
    end
end

local function effect(s, kind)
    if s.effect ~= kind then
        fx.stop(s.handle)
        s.handle, s.effect, s.elapsed = nil, kind, 0
    end

    if not kind then
        return
    end

    local info = data.effects[kind]
    s.elapsed = s.elapsed + s.action:call(API.delta)
    if s.elapsed < info.delay then
        return
    end

    local controller = s.porter:call(API.effects)
    local body = controller and controller:call(API.visible) and controller:get_field("_EquipBody")
    if not body then
        fx.stop(s.handle)
        s.handle = nil
    elseif not fx.alive(s.handle) then
        s.handle = fx.play { path = info.path, parent = body:call(API.transform), joint = info.joint, creator = body }
        if s.handle then
            s.handle.loop = true

            if info.sound then
                sound.loop(s.porter, info.sound)
            end
        end
    end
end

local function layer_id(layer)
    return layer:call(core.API.layer_bank), layer:call(core.API.layer_motion), layer:call(core.API.layer_frame)
end

local function play(supporter, layer, set, id, start, index)
    local bank, from = layer_id(layer)
    local change = set.connect[id]
    local special = change[from]
    if special and bank == (special.bank or set.bank) then
        change = special
    end

    motions.connected(supporter, set.bank << 12 | id, change, index, start)
end

local function glide_action(hunter)
    local category, idx = core.live_action(hunter)
    return category == 0 and idx >= 469 and idx <= 471
end

local function ride_layer(supporter, layer, index, set, id, frame, mirrored)
    local bank, current = layer_id(layer)
    if frame and set and bank == set.bank and current == id then
        return
    end

    if set then
        play(supporter, layer, set, id, frame, index)
    elseif bank == data.rider.bank or bank == data.rider_mirror.bank then
        if index == 0 or mirrored then
            supporter:call(API.set, (50 + index) << 12 | 101, index)
        else
            supporter:call(API.empty, index, -1)
        end
    end
end

-- cPorterRidingBase.playMotionCore (0x4444e0) plays the second stance on layer 1.
local function rider(s, p, sync)
    if not glide_action(p.hunter) then
        return
    end

    local supporter = p.hunter:call(API.rider)
    local id = s.id == 110 and 102 or s.id
    if id and s.right then
        id = id + 1
    end

    local frame = sync and s.layer:call(core.API.layer_frame) or nil
    ride_layer(supporter, p.layer, 0, id and data.rider, id, frame)

    local second = p.motion:call(core.API.layer, 1)
    if second then
        local set

        if id and s.second then
            set = data.rider_mirror.stance[id].first == 1 and data.rider_mirror or data.rider
        end

        ride_layer(supporter, second, 1, set, id, frame, not id and s.loop and s.loop >> 12 == 1)
    end
end

-- cGlideFlapping uses the two-way group resolver even for a single part.
local function gesture(s)
    if s.id == 1 then
        local ctrl = s.porter:call(core.API.sub_controller)
        local action = ctrl and ctrl:call(core.API.get_action, core.action_id(0, 16))
        if action and action:get_type_definition():is_a("app.PorterCommonSubAction.cGlideFlapping") then
            return action:get_field("_PartsMotion")
        end
    end
end

local function active(key, layer)
    local bank, id, frame = layer_id(layer)
    local set = data[key]
    if bank == set.bank or key == "mount" and bank == data.mirror.bank then
        local windows = set.windows[id]
        local range = windows and windows.lean
        return range == true or range and frame < range, windows and windows.rein
    end
end

local function lean(s, key, owner, layer)
    local enabled, rein = active(key, layer)
    local saved = s[key]

    if enabled and s.id then
        local component = owner:call(key == "mount" and API.mount_bank or API.rider_bank)
        local param = component and parameter(key)
        local current = component and component:get_field("_MoveBankParam")
        if current and param and not core.same(current, param) then
            s[key] = { component = component, param = current }
            component:call(API.lean, param)
        end
    elseif saved then
        if core.same(saved.component:get_field("_MoveBankParam"), params[key]) then
            saved.component:call(API.lean, saved.param)
        end

        s[key] = nil
    end

    return rein
end

function motion.prepare(s)
    s.component = s.porter:call(core.API.motion_component)
    s.layer = s.component and s.component:call(core.API.layer, 0)
    s.supporter = s.porter:call(API.supporter)
    return s.layer and s.supporter
end

function motion.play(s, p, id, right, opening)
    if id then
        if not core.attach_bank(s.component, seikret.porter.path, true)
            or not core.attach_bank(p.motion, data.rider.path, true) then
            return false
        end

        local mirror = right or right == nil and s.loop >> 12 == 1 and data.mirror.stance[id].first == 1
        local set = mirror and data.mirror or data.mount
        local stance = set.stance[id]
        play(s.supporter, s.layer, set, id)
        s.loop = (stance.last == 1 and 1 or 0) << 12 | (s.loop & 0xfff)
        s.second = stance.first ~= 0
    else
        local base = opening and (s.loop & ~0xfff) | 103 or s.loop
        s.supporter:call(API.set, base, 0)
    end

    s.id, s.right = id, right
    s.flap = gesture(s)
    rider(s, p, false)
    return true
end

function motion.read(s)
    local bank, id, frame = layer_id(s.layer)

    if s.id then
        if (bank == data.mount.bank or bank == data.mirror.bank) and id == s.id then
            return data.mount.windows[id] or {}, frame, s.supporter:call(API.ended, 0)
        end
    elseif bank == 0 or bank == 1 then
        s.loop = bank << 12 | (equip_015[id] and 401 or 102)
        return data.base[equip_015[id] or id], frame, false
    end
end

function motion.sync(s, p, kind)
    effect(s, kind)

    if s.id then
        rider(s, p, true)
    end

    if s.id or s.mount or s.rider then
        lean(s, "mount", s.porter, s.layer)
        local rein = lean(s, "rider", p.hunter, p.layer)
        if s.id and rein then
            s.rein = s.porter:call(API.rein)
            s.attach = s.attach or upward_grip()
        else
            s.rein, s.attach = nil, nil
        end
    end
end

function motion.clear(s, p, resume)
    local bank, id = layer_id(s.layer)
    if resume and s.id and id == s.id and (bank == data.mount.bank or bank == data.mirror.bank) then
        s.supporter:call(API.set, s.loop, 0)
    end

    s.id, s.right, s.flap, s.rein, s.attach = nil, nil, nil, nil, nil
    motion.camera(s)

    if resume then
        rider(s, p, true)
    end

    motion.sync(s, p)
end

function motion.stop(s)
    effect(s, nil)
end

function motion.install(active)
    local parts = sdk.find_type_definition("app.PorterCommonSubAction.c2WayPartsLayerMotionPlay")
    sdk.hook(parts:get_method(API.parts), function(args)
        local s = active()
        if s and s.flap and sdk.to_int64(args[2]) == s.flap:get_address() and sdk.to_int64(args[3]) == 0 then
            thread.get_hook_storage().dash_flap = true
        end
    end, function(ret)

        return thread.get_hook_storage().dash_flap and sdk.to_ptr(data.gesture.bank << 12) or ret
    end)

    sdk.hook(sdk.find_type_definition("app.mcPorterRein"):get_method(API.attach), function(args)
        local s = active()
        if s and s.rein and s.attach and sdk.to_int64(args[2]) == s.rein:get_address() then
            thread.get_hook_storage().upward_grip = s.attach
        end
    end, function(ret)

        local grip = thread.get_hook_storage().upward_grip
        return grip and sdk.to_ptr(grip:get_address()) or ret
    end)
end

return motion
