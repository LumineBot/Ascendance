local core = require("ascendance.core")
local kit = require("ascendance.kit")
local data = require("ascendance.data.seikret").air
local input = require("ascendance.seikret_input")
local motion = require("ascendance.seikret_air_motion")
local terrain = require("ascendance.seikret_terrain")
local wall = require("ascendance.seikret_wall")
local wind = require("ascendance.seikret_wind")
local flight = { preload = motion.preload }

local API = core.api {
    riding = { "app.HunterCharacter", "get_IsPorterRiding()" },
    comm = { "app.HunterCharacter", "get_PorterComm()" },
    bound = { "app.mcPorterCommunicator", "get_Binding()" },
    porter = { "app.mcPorterCommunicator", "get_Character()" },
    context = { "app.mcPorterCommunicator", "get_Context()" },
    command = { "app.mcPorterCommunicator", "isContainsCommand(app.PorterDef.COMMUNICATOR_COMMAND)" },
    owner = { "app.cPorterContext", "get_IsRideOwnerPlayerUserControl()" },
    mounted = { "app.cPorterContext", "get_IsRiding()" },
    move = { "app.cPorterContext", "get_MoveInfo()" },
    info = { "app.cPorterContext", "get_CommInfo()" },
    master = { "app.PorterCharacter", "get_IsMaster()" },
    basic = { "app.PorterCharacter", "get_BasicMotionSeq()" },
    set_speed = { "app.cPorterMoveInfo", "setSpeedLv(app.PorterDef.SPEED_LV)" },
    previous = { "app.cPorterMoveInfo", "get_PrevSpeedLv()" },
    latest = { "app.cPorterCommunicateInfo", "set_RiderLatestSpeed(app.PorterDef.SPEED_LV)" },
    direction = { "app.cPorterMoveInfo", "set_Direction(via.vec3)" },
    request_dir = { "app.cPorterMoveInfo", "set_RequestDirection(via.vec3)" },
    set_rate = { "app.PorterCharacter", "set_ActionRootTransRate(via.vec3)" },
    rate = { "app.PorterCharacter", "get_ActionRootTransRate()" },
    chara = { "app.cPorterActionBase", "get_Chara()" },
    update = { "app.PorterCommonAction.cGlide", "doUpdate()" },
    exit = { "app.cPorterMainActionBase", "doExit()" },
    steer = { "app.PorterCommonAction.cDirectionTurnBase", "turn()" },
    turn = { "app.PorterCommonAction.cDirectionTurnBase", "getTurnSpeedDeg(System.Single)" },
    fall = { "app.PorterCommonAction.cToLanding", "doUpdate()" },
    enter_fall = { "app.PorterCommonAction.cToLanding", "doEnter()" },
    next = { "ace.cActionController", "get_NextActionID()" },
    attr = { "app.PorterCharacter", "isOnActionAttrBit(app.PorterDef.ACTION_ATTR_BIT)" },
}

local TOP = core.enum("app.PorterDef.SPEED_LV", "TOP")
local GLIDE = core.enum("app.PorterDef.ACTION_ATTR_BIT", "GLIDE")
local OPEN = core.enum("app.PlayerCommand.TYPE", "PT_GLIDE")
local CANCEL = core.enum("app.PorterDef.COMMUNICATOR_COMMAND", "CANCEL")
local START = core.enum("app.PorterCommonAction.cGlide.PHASE", "FALL_START")
local OPENING = core.enum("app.PorterCommonAction.cGlide.PHASE", "FALL_START2")
local LOOP = core.enum("app.PorterCommonAction.cGlide.PHASE", "FALL_LOOP")
local FLAP_PEAK = 86 -- the frame of the flap motion at its greatest height
local active, cooldown

local function gliding(index)
    return index == 37 or index == 38 or index == 39
end

local function dash(id)
    return id == 0 or id == 1 or id == 3 or id == 4
end

local function speed(s, level)
    s.move:call(API.set_speed, level)
    s.context:call(API.info):call(API.latest, level)
end

local function rate(s, enabled)
    if enabled then
        s.normal = s.normal or s.porter:call(API.rate)
        s.porter:call(API.set_rate, Vector3f.new(s.tuning.xz, s.tuning.y, s.tuning.xz))
    elseif s.normal then
        s.porter:call(API.set_rate, s.normal)
        s.normal = nil
    end
end

local function leave(s, id, landing)
    if dash(id) then
        rate(s, false)

        if not landing then
            speed(s, s.move:call(API.previous))
        end
    elseif id == 20 then
        cooldown = { porter = s.porter:get_address(), time = s.tuning.cooldown }
    end
end

local function play(s, p, id, right, opening)
    local previous = s.id

    if not motion.play(s, p, id, right, opening) then
        return false
    end

    if id then
        s.action:set_field("_Phase", LOOP)
        s.action:set_field("_IsJumped", true)
    elseif opening then
        s.action:set_field("_Phase", OPENING)
        s.action:set_field("_IsJumped", true)
    end

    if not (dash(previous) and dash(id)) then
        leave(s, previous)
    end

    if dash(id) then
        if not dash(previous) then
            speed(s, TOP)
        end

        rate(s, id == 0 or id == 1)
    elseif id == 20 then
        local forward = input.forward(s)
        s.move:call(API.direction, forward)
        s.move:call(API.request_dir, forward)
    end

    return true
end

local function clear(s, p, resume, landing)
    leave(s, s.id, landing)
    terrain.clear(s)
    wind.clear(s)

    if s.layer then
        motion.clear(s, p, resume)
    end

    s.action, s.toggled, s.accelerate, s.jump, s.launch = nil, nil, nil, nil, nil
end

function flight.reset(p)
    local s = active
    active, cooldown = nil, nil

    if s then
        wall.clear(s)
    end

    if s and p and core.same(s.hunter, p.hunter) and s.comm:call(API.bound)
        and core.same(s.porter, s.comm:call(API.porter)) then
        clear(s, p, true)
    elseif s then
        motion.stop(s)
    end
end

local function mount(p)
    if p.event or p.hurt or not p.hunter:call(API.riding) then
        return
    end

    local comm = p.hunter:call(API.comm)
    local porter = comm and comm:call(API.bound) and comm:call(API.porter)
    local ctx = porter and comm:call(API.context)
    if not ctx or not porter:call(API.master) or not ctx:call(API.mounted) or not ctx:call(API.owner) then
        return
    end

    if active and core.same(active.porter, porter) and core.same(active.hunter, p.hunter) then
        return active
    end

    local move = ctx:call(API.move)
    if move then
        return { hunter = p.hunter, porter = porter, comm = comm, move = move, context = ctx }
    end
end

function flight.input(p)
    if p.paused then
        return
    end

    if cooldown then
        cooldown.time = cooldown.time - (p.seconds or p.clock)
        if cooldown.time <= 0 then
            cooldown = nil
        end
    end

    local s = mount(p)
    if s ~= active then
        local timer = cooldown
        flight.reset(p)
        cooldown, active = timer, s
    end

    if not s then
        return
    end

    local category, index = core.live_action(s.porter)
    local glide = category == 0 and gliding(index)
    local open = p.commands and p.commands:call(core.API.check_normal, OPEN)
    s.jump, s.cancel = false, glide and (open or s.comm:call(API.command, CANCEL))

    if not glide then
        s.toggled, s.accelerate, s.launch = false, false, false

        if category == 0 and not data.auto.frame[index] and index ~= 40 then
            wind.ground(s, index)
        end
    end

    if not p.commands or not (glide or open) then
        s.accelerate = false
        return
    end

    local trigger, blocked = false, false

    if s.flow then
        blocked = true
    elseif s.id == 110 or s.id == 20 or s.id == 55 or s.id == 2 then
        local window, frame = motion.read(s)
        local early = not window or frame < (s.id == 2 and window.release or window.cancel)
        trigger = early and s.id == 110
        blocked = early and not trigger
    elseif not s.id and glide and index == 37 then
        blocked = s.porter:call(API.basic):get_field("_RequestGlideActionDisable")
    end

    s.accelerate = input.read(s, p, glide, trigger, blocked)

    if open and not glide then
        s.launch = s.accelerate
    end
end

local function can_flap(s, id, frame)
    if core.cfg.flap_no_cooldown then
        return id ~= 20 or frame >= FLAP_PEAK
    end

    return id ~= 20 and (not cooldown or cooldown.porter ~= s.porter:get_address())
end

local function glide_update(s, p, action)
    s.wind_dt = nil

    if action:get_field("_Phase") == START then
        return
    end

    local category, index = core.live_action(s.porter)
    if category ~= 0 or not gliding(index) or not s.porter:call(API.attr, GLIDE) then
        return
    end

    if not s.action then
        terrain.clear(s)

        if not motion.prepare(s) then
            return
        end

        s.action = action
        s.sky = wind.active()
        s.tuning = s.sky and data.st106 or data.normal
    end

    local window, frame, ended = motion.read(s)
    if not window then
        return
    end

    if s.sky and not wind.active() then
        local streaming = s.flow or s.id == 55
        wind.clear(s)
        s.sky, s.tuning = false, data.normal

        if streaming and s.id then
            play(s, p, nil)
            return
        end
    end

    local basic = s.porter:call(API.basic)
    local locked = basic:get_field("_RequestGlideActionDisable")
    local cancel = window.cancel and frame >= window.cancel
    local id = s.id

    if s.cancel and not locked then
        return
    end

    local launch, flapped = s.launch, false
    s.launch = nil

    if s.sky and wind.glide(s, p, window, frame, ended, play, locked) then
        return
    end

    if launch and not id and index ~= 39 then
        play(s, p, index == 37 and 4 or 3)
    elseif s.jump and can_flap(s, id, frame) and (id ~= 110 or cancel) then
        flapped = play(s, p, 20)
    elseif window.turn and frame >= window.turn then
        local dir, right = input.reverse(s)
        if dir then
            play(s, p, 110, right)
            return
        end
    end

    if s.id == id and not flapped then
        if dash(id) then
            if not s.accelerate and window.release and frame >= window.release then
                play(s, p, 2)
            elseif ended and id ~= 1 then
                play(s, p, 1)
            elseif not window.speed or frame >= window.speed then
                rate(s, true)
            end
        elseif s.accelerate and (not id and (index ~= 37 or not locked) or id and cancel) then
            play(s, p, 0)
        elseif ended then
            play(s, p, nil)
        end
    end

    if s.id == 20 and s.sky then
        kit.filter({ hunter = s.porter }, 28, 0)
    end
end

function flight.late(p)
    local s = active
    if not s or p.paused then
        return
    end

    if not core.same(p.hunter, s.hunter) or not s.comm:call(API.bound) or not core.same(s.comm:call(API.porter), s.porter) then
        wall.clear(s)
        motion.stop(s)
        active = nil
        return
    end

    local category, index = core.live_action(s.porter)
    if (s.catch or s.climb) and (category ~= 0 or index ~= 35 and not gliding(index)) then
        wall.clear(s)
    end

    if s.action then
        if category ~= 0 or not gliding(index) then
            clear(s, p, false, category == 0 and index == 27)
        else
            motion.sync(s, p, dash(s.id) and "dash" or wind.upward(s) and "up" or nil)
        end
    end

    if s.fall and (category ~= 0 or s.fall.index ~= index) then
        terrain.clear(s)
    end
end

function flight.guide(p, category, index, ids)
    local s = active
    if not s or category ~= 0 or not ids or not core.same(s.hunter, p.hunter) then
        return
    end

    if index == 472 then
        return ids.fall
    end

    if index >= 469 and index <= 471 then
        if wind.upward(s) then
            return ids.up, ids.up
        elseif s.id == 20 then
            return ids.jump
        end

        return ids.glide, input.stick_only() and ids.stick or nil
    end
end

local function local_action(args)
    local s, p = active, core.player
    if s and p and not p.paused and core.cfg.enabled and core.same(s.hunter, p.hunter) then
        local action = sdk.to_managed_object(args[2])
        if action and core.same(action:call(API.chara), s.porter) then
            return s, p, action
        end
    end
end

function flight.install()
    local function hook(owner, method, fn)
        core.shared_pre(owner, method, function(args)
            local s, p, action = local_action(args)
            if s then
                fn(s, p, action)
            end
        end)
    end

    local function update(args)
        local s, p, action = local_action(args)
        if s then
            glide_update(s, p, action)

            if s.action then
                wind.suppress_root(s)
                thread.get_hook_storage().glide = s
            end
        end
    end

    sdk.hook(sdk.find_type_definition("app.PorterCommonAction.cGlide"):get_method(API.update), function(args)
        core.guard("Seikret glide", update, args)
    end, function(ret)

        local s = thread.get_hook_storage().glide
        if s and s == active and s.action then
            if s.flow or s.id == 55 then
                core.guard("Seikret current", wind.after_glide, s)
            end

            core.guard("Seikret camera", motion.camera, s)
        end

        return ret
    end)

    hook("app.PorterCommonAction.cToLanding", API.enter_fall, terrain.enter)
    hook("app.PorterCommonAction.cToLanding", API.fall, terrain.update)

    hook("app.cPorterMainActionBase", API.exit, function(s, p, action)
        if core.same(action, s.action) then
            local next_id = s.porter:call(core.API.base_controller):call(API.next)
            clear(s, p, false, next_id and next_id:get_field("_Index") == 27)
        end
    end)

    -- cGlideTurn180 and cAirStreamGlideTurnBase both gate steering on _CancelEnable (0x6094b30).
    core.shared_pre("app.PorterCommonAction.cDirectionTurnBase", API.steer, function(args)
        local s = active
        if s and s.action and s.id and s.id >= 100 and sdk.to_int64(args[2]) == s.action:get_address()
            and not s.porter:call(API.basic):get_field("_CancelEnable") then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    sdk.hook(sdk.find_type_definition("app.PorterCommonAction.cDirectionTurnBase"):get_method(API.turn), function(args)
        local s = active
        if s and s.action and s.id and sdk.to_int64(args[2]) == s.action:get_address() then
            thread.get_hook_storage().flight_turn = dash(s.id) and data.turn.dash or nil
        end
    end, function(ret)

        local turn = thread.get_hook_storage().flight_turn
        return turn and sdk.float_to_ptr(turn) or ret
    end)

    local function state()
        return active
    end

    wind.install(state)
    motion.install(state)
    wall.install(state)
end

return flight
