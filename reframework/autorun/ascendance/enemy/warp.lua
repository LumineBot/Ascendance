local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local refs = require("ascendance.enemy.refs")
local probe = require("ascendance.enemy.probe")
local warp = {}
local drivers = {}
local actors = {}
local installed, live

local bindings = {
    transition = { "app.EnemyCharacter", "warpAtCog(System.UInt32, via.motion.TransitionState)" },
    init = { "ace.minicomponent.cOrderedActionBase", ".ctor()" },
    activate = { "ace.minicomponent.cOrderedActionBase", "activate()" },
    append = { "ace.minicomponent.cMiniComponentContainerBase`1<ace.minicomponent.cOrderedActionBase>",
        "addMiniComponentBase(via.GameObject, ace.minicomponent.cOrderedActionBase)" },
    detach = { "ace.minicomponent.cMiniComponentContainerBase`1<ace.minicomponent.cOrderedActionBase>",
        "removeMiniComponentBase(ace.minicomponent.cOrderedActionBase)" },
    component = { "ace.minicomponent.cMiniComponentContainer_OrderedBase", "getMiniComponentBase(System.Int32)" },
    extend = { "app.EnemyCharacter", "get_Extend()" },
    boss = { "app.cEnemyExtendHolder", "get_BossZako()" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    hash = { "app.cEnemyContext", "get_CogJointHash()" },
    live = { "via.Component", "op_Inequality(via.Component, via.Component)" },
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    joints = { "via.Transform", "get_Joints()" },
    joint = { "via.Joint", "set_LocalPosition(via.vec3)" },
    motion = { "ace.cCharacterMotionSupporter", "get_MotionComponent()" },
    primary = { "via.motion.Motion", "getLayer(System.UInt32)" },
    output = { "via.motion.Motion", "setLocalPosition(System.Int32, via.vec3)" },
    layers = { "via.motion.Motion", "get_PrivateLayer()" },
    add = { "via.motion.Motion.WrappedArrayContainer_PrivateLayer", "Add(via.motion.TreeLayer)" },
    remove = { "via.motion.Motion.WrappedArrayContainer_PrivateLayer", "Remove(via.motion.TreeLayer)" },
    contains = { "via.motion.Motion.WrappedArrayContainer_PrivateLayer", "Contains(via.motion.TreeLayer)" },
    blending = { "via.motion.TreeLayer", "get_Interpolating()" },
    extended = { "via.motion.TreeLayer", "get_AnyExtendInterpolating()" },
    frame = { "via.motion.TreeLayer", "get_Frame()" },
    bank = { "via.motion.TreeLayer", "get_MotionBankID()" },
    id = { "via.motion.TreeLayer", "get_MotionID()" },
    change = { "via.motion.TreeLayer",
        "changeMotion(System.UInt32, System.UInt32, System.Single, System.Single, via.motion.InterpolationMode, via.motion.InterpolationCurve)" },
    update = { "via.motion.TreeLayer", "privateUpdate(System.Single)" },
    index = { "via.motion.TreeLayer", "getJointIndexByNameHash(System.UInt32)" },
    position = { "via.motion.TreeLayer", "getLocalPosition(System.Int32)" },
    set = { "via.motion.TreeLayer", "setLocalPosition(System.Int32, via.vec3)" },
}

local api = core.api(bindings)
local begin = core.enum("via.motion.TransitionState", "Begin")
local order = 2 -- beta MINI_COMPONENT_MOTION_END.ENEMY_WARP_AT_COG
local addComponent, removeComponent
local none = core.enum("via.motion.InterpolationMode", "None")
local smooth = core.enum("via.motion.InterpolationCurve", "Smooth")

local function release(slot)
    local layers, sample = slot.layers, slot.sample
    if sample then
        if layers:call(api.contains, sample) then
            layers:call(api.remove, sample)
            assert(not layers:call(api.contains, sample), "Motion sample still attached")
        end

        sample:release()
        slot.layers, slot.sample = nil, nil
    end

    return true
end

-- Beta 0x5cb98b0 samples the unblended center of gravity on a private layer.
local function sample(slot, motion, layer, frame)
    local layers = motion:call(api.layers)
    local track = assert(sdk.create_instance("via.motion.TreeLayer")):add_ref()
    slot.layers, slot.sample = layers, track
    layers:call(api.add, track)
    assert(layers:call(api.contains, track), "Motion sample unavailable")
    track:call(api.change, layer:call(api.bank), layer:call(api.id), 0.0, 0.0, none, smooth)
    track:call(api.update, frame)
    local hash = slot.holder:call(api.em):call(api.hash)
    local index = track:call(api.index, hash)
    local joints = motion:call(api.object):call(api.transform):call(api.joints)
    assert(index >= 0 and index < arrays.length(joints), "Center of gravity joint unavailable")
    local position = assert(track:call(api.position, index))
    arrays.entry(joints, index):call(api.joint, position)
    motion:call(api.output, index, position)
    layer:call(api.set, index, position)
end

local function update(slot, initial)
    local actor = slot.actor
    local supporter = actor:get_field("_EmMotionSupporter")
    local motion = supporter and supporter:call(api.motion)
    if not motion or not live:call(nil, motion, nil) then
        return false
    end

    local layer = motion:call(api.primary, 0)
    if not layer or not layer:call(api.extended) and not layer:call(api.blending) then
        return false
    end

    local ok, reason = pcall(sample, slot, motion, layer, initial and 0.0 or layer:call(api.frame))
    release(slot)
    assert(ok, reason)
    return true
end

local function advance(slot)
    if not core.same(slot.holder, slot.actor:get_field("_Context")) or not slot.allowed() then
        return false
    end

    local extend = slot.actor:call(api.extend)
    if not extend or not extend:call(api.boss) then
        return false
    end

    -- Ordered action 2 runs updateBegin and updateMain in its first MotionEnd (0x52b2890).
    if slot.first then
        slot.first = false

        if not update(slot, true) then
            return false
        end
    end

    return update(slot, false)
end

-- From the extension's onEnterAction, which doBaseActionEnter calls at 0x944a4be.
function warp.entered(actor, args)
    local slot = actors[actor:get_address()]
    if slot and slot.active then
        local ok, keep = pcall(slot.keep, args)
        if not ok or not keep then
            slot.active = false
        end

        if not ok then
            slot.failed = true
            core.guard("Enemy motion entry", slot.fail, keep)
        end
    end
end

local function tick(driver, value)
    local slot = driver.slot
    if not slot or not slot.active or slot.busy or actors[slot.key] ~= slot then
        return value
    end

    slot.busy = true
    local ok, result = pcall(advance, slot)
    slot.busy = nil
    slot.active = ok and result

    if not ok then
        slot.failed = true
        core.guard("Enemy motion end", slot.fail, result)
    end

    return sdk.to_ptr(slot.active and 0 or 1)
end

local function prime()
    assert(probe.available())
    local methods = { { "ace.minicomponent.cOrderedActionBase", "updateMain()" } }
    local method = assert(sdk.find_type_definition(methods[1][1]):get_method(methods[1][2]))

    for i = #drivers + 1, 3 do
        local host = assert(sdk.create_instance("ace.minicomponent.cOrderedActionBase", true)):add_ref()
        local driver = { host = host }
        local original = probe.capture(host)
        sdk.hook_vtable(host, method, function() end, function(value) return tick(driver, value) end)
        driver.ready = probe.attach(host, original, methods)
        drivers[i] = driver
    end
end

function warp.ready()
    for _, driver in ipairs(drivers) do
        if not driver.ready() then
            return false
        end
    end

    return #drivers == 3
end

local function detach(slot)
    local driver = slot.driver
    if driver then
        local host, container = driver.host, slot.container
        if not host:get_field("_IsDestroy") and core.same(container:call(api.component, order), host) then
            removeComponent:call(container, host)
            assert(not core.same(container:call(api.component, order), host))
        end

        host:set_field("_Owner", nil)
        host:set_field("_UpdateState", 0)
        refs.drop(container)
        slot.container, slot.driver, driver.slot = nil, nil, nil
    end
end

-- The base game runs orders 0 and 1 before the beta's extra motion-end slot (0x9477466, 0x6227022).
local function attach(slot)
    local container = assert(slot.actor:get_field("_MiniCompUpdater_MotionEnd"))
    assert(not container:call(api.component, order), "Motion end component in use")

    for _, driver in ipairs(drivers) do
        if not driver.slot and driver.ready() then
            local host = driver.host
            host:call(api.init)
            host:set_field("_IsDestroy", false)
            host:set_field("_IsRemove", false)
            host:set_field("_Order", order)
            slot.container = refs.hold(container)
            slot.driver, driver.slot = driver, slot
            addComponent:call(container, assert(slot.actor:call(api.object)), host)
            assert(core.same(container:call(api.component, order), host), "Missing motion end component")
            return
        end
    end

    error("Enemy motion components unavailable")
end

local function start(slot)
    if not slot.driver then
        attach(slot)
    end

    slot.driver.host:call(api.activate)
    slot.active, slot.first = true, true
end

local function activate(args)
    local slot = actors[sdk.to_int64(args[2])]
    if slot and not slot.active and not slot.failed and sdk.to_int64(args[3]) & 0xffffffff == 0
        and sdk.to_int64(args[4]) & 0xffffffff == begin then
        local ok, reason = pcall(start, slot)
        if not ok then
            slot.failed = true
            core.guard("Enemy motion transition", slot.fail, reason)
        end
    end
end

function warp.install()
    if not installed then
        for key in pairs(bindings) do
            assert(api[key], "Missing enemy motion binding " .. key)
        end

        assert(begin and none and smooth, "Missing enemy motion enums")
        local container = sdk.find_type_definition(bindings.append[1])
        addComponent = assert(container:get_method(api.append))
        removeComponent = assert(container:get_method(api.detach))
        prime()
        live = assert(sdk.find_type_definition("via.Component"):get_method(api.live))
        local td = sdk.find_type_definition("app.EnemyCharacter")
        sdk.hook(td:get_method(api.transition), activate)
        installed = true
    end

    return true
end

function warp.bind(actor, holder, allowed, fail, keep)
    local key = actor:get_address()
    if not installed or actors[key] or not holder or not allowed or not fail or not keep then
        return nil, "Invalid enemy motion owner"
    end

    actors[key] = { key = key, actor = actor, holder = holder, allowed = allowed, fail = fail, keep = keep }
    return true
end

function warp.unbind(actor, holder)
    local key = actor and actor:get_address()
    local slot = actors[key]
    if slot then
        if slot.busy or holder and not core.same(slot.holder, holder) then
            return nil, "Enemy motion still owned"
        end

        local ok, reason = pcall(function()
            release(slot)
            detach(slot)
        end)

        if not ok then
            return nil, reason
        end

        actors[key] = nil
    end

    return true
end

return warp
