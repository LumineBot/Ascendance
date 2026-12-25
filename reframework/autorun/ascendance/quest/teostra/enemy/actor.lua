local arrays = require("ascendance.enemy.arrays")
local core = require("ascendance.core")
local creation = require("ascendance.enemy.creation")
local actions = require("ascendance.enemy.actions")
local host = require("ascendance.enemy.ai.host")
local dictionary = require("ascendance.enemy.ai.dictionary")
local bindings = require("ascendance.quest.teostra.data.bindings")
local root = require("ascendance.quest.teostra.data.root")
local lottery = require("ascendance.quest.teostra.data.lottery")
local common = require("ascendance.quest.teostra.data.common")
local data = require("ascendance.quest.teostra.data.state")
local moves = require("ascendance.quest.teostra.enemy.moves")
local special = require("ascendance.quest.teostra.enemy.special")
local dynamic = require("ascendance.quest.teostra.enemy.dynamic")
local damage = require("ascendance.quest.teostra.enemy.damage")
local heat = require("ascendance.quest.teostra.enemy.heat")
local roar = require("ascendance.quest.teostra.enemy.roar")
local camera = require("ascendance.quest.teostra.enemy.camera")
local grapple = require("ascendance.quest.teostra.enemy.grapple")
local barrier = require("ascendance.quest.teostra.enemy.barrier")
local effects = require("ascendance.quest.teostra.enemy.effects")
local tracks = require("ascendance.quest.teostra.enemy.tracks")
local sound = require("ascendance.quest.teostra.enemy.sound")
local shell = require("ascendance.quest.teostra.enemy.shell")
local pool = require("ascendance.enemy.shell_pool")
local rock = require("ascendance.quest.teostra.enemy.rock")
local actor = {}
local flying = core.enum("app.CharacterDef.STAND_STATE", "FLY")
local angry = core.enum("app.EnemyDef.CONDITION", "ANGRY")
local hold = core.enum("app.EnemyDef.DETECTOR_ATTRIBUTE_TYPE", "HOLD")
local installed, actionType, soundType, spec

local methods = {
    character = { "app.cEnemyExtendBase", "get_Character()" },
    fall = { "app.cEnemyExtendBase", "get_FallDamageEndActionIDs()" },
    holder = { "app.EnemyAccessor", "get_ContextHolder()" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    multi = { "app.cEmModuleParts", "get_DmgMultiParts()" },
    count = { "app.cEmModuleParts.cDamageParts", "get_Count()" },
    stance = { "app.EnemyCharacter", "get_StandState()" },
    detector = { "app.cEnemyNoticeDetectorAttribute", "get_AttributeType()" },
    object = { "via.Component", "get_GameObject()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
}

local api = core.api(methods)

local function current(b)
    local category, index = core.live_action(b.character)
    return category == 0 and index or -1
end

local function choice(extension, ground, air)
    local stance = extension:call(api.character):call(api.stance)
    return { category = 0, index = stance == flying and air or ground }
end

local function idle(extension)
    return choice(extension, 0, 1)
end

local function turn(extension)
    return choice(extension, 52, 54)
end

local function detector(_, source)
    return source and source:call(api.detector) == hold
end

local function cutscene(b, value)
    local output = thread.get_hook_storage().cutscene
    assert(output and sdk.to_int64(output) == sdk.to_int64(value))
    sdk.set_native_field(value, actionType, "_Category", 0)
    sdk.set_native_field(value, actionType, "_Index", 64)
    return value
end

local function setup(b, extension)
    assert(not b.character, "Duplicate Teostra actor")
    b.accessor = assert(extension:get_field("_Accessor"))
    b.holder = assert(b.accessor:call(api.holder))
    b.character = assert(extension:call(api.character))
    assert(b.control.owns(b), "Teostra owner changed")
    assert(pool.bind(b, b.character))
    b.state = barrier.new()
end

local function awake(b, extension)
    assert(core.same(extension:call(api.character), b.character))
    local ids = extension:call(api.fall)
    local count = arrays.length(ids)
    assert(count == 8 and #data.falls == 4)

    for i = 0, count - 1 do
        local index = data.falls[i + 1] or data.fall
        ids[i] = core.action_id(0, index)
        local id = arrays.entry(ids, i)
        assert(id:get_field("_Category") == 0 and id:get_field("_Index") == index)
    end
end

local function track(b, name, phase, props)
    if name == "BarrierSealedConditionEnd" then
        if damage.ended(b) then
            barrier.unseal(b)
            effects.cancel(b)
        end

        return true
    end

    return barrier.track(b, name, phase, props)
end

local function reacted(b, name, phase)
    damage.reacted(b, name, phase)

    if name == "BARRIER_SEALED" and phase == "activate" then
        barrier.seal(b)
    elseif name == "BARRIER_SEALED_END" and phase == "exit" and b.state.beforeSeal ~= nil then
        barrier.unseal(b)
    end
end

local function bindAI(b)
    local h, why = host.bind {
        bindings = bindings,
        accessor = b.accessor,
        holder = b.holder,
        character = b.character,
        id = b.control.id,
        root = root,
        lottery = lottery,
        common = common,
        allowed = b.allowed,
        ending = b.control.ending,
        fail = b.control.fail,
        state = function() return b.state end,
        reacted = function(name, phase) reacted(b, name, phase) end,
        resolve = function(id, guid)
            local row = b.moves.rows[id + 1]
            if row and row.guid == guid and not row.unavailable then
                return { category = row.category, index = row.id }
            end
        end,
    }

    b.host = assert(h, why)
end

local function stop(b)
    b.running = nil
    local failure

    for i = #b.attached, 1, -1 do
        local link = b.attached[i]
        local ok, result, why = pcall(link[1], link[2])
        if ok and result then
            table.remove(b.attached, i)
        else
            failure = failure or not ok and result or why or "Teostra actor in use"
        end
    end

    if failure then
        return nil, failure
    end

    b.host, b.object, b.sound = nil, nil, nil
    return true
end

local function attach(b, module)
    assert(module.bind(b, b.character))
    b.attached[#b.attached + 1] = { module.unbind, b }
end

-- EnemyCharacter.doStartBegin initializes damage at 0x943c972, then calls the extension at 0x943f42a.
local function start(b)
    assert(b.allowed() and #b.attached == 0, "Teostra actor unavailable")
    assert(core.same(b.holder, b.character:get_field("_Context")))
    b.object = assert(b.character:call(api.object))
    assert(pool.ready(b))
    attach(b, effects)
    attach(b, rock)
    attach(b, tracks)
    attach(b, shell)
    local emitter = assert(b.object:call(api.component, soundType))
    local soundState = assert(sound.prepare(emitter, b.allowed))
    b.sound = soundState
    b.attached[#b.attached + 1] = { sound.cleanup, soundState }
    bindAI(b)
    b.attached[#b.attached + 1] = { host.cleanup, b.host }
    attach(b, damage)
    attach(b, heat)
    attach(b, roar)
    attach(b, camera)
    attach(b, b.control)
    assert(barrier.start(b))
    b.running = true
end

local function begin(b)
    local ok, reason = pcall(start, b)
    if not ok then
        local finished, why = stop(b)
        b.control.fail(reason)
        error(finished and reason or tostring(reason) .. " / " .. tostring(why))
    end
end

local function update(b)
    if not b.running then
        return
    end

    sound.update(b.sound)

    if b.allowed() then
        damage.update(b)
        assert(barrier.begin(b))
        assert(rock.begin(b))
        assert(tracks.begin(b))
        assert(b.control.update(b))
    end
end

local function late(b)
    if b.running and b.allowed() then
        assert(tracks.update(b))
        assert(rock.late(b))
        assert(barrier.late(b))
        damage.late(b)
    end
end

local function destroy(b)
    assert(stop(b))
end

local function id(args)
    return sdk.to_int64(args[3]) & 0xffffffff
end

local function enter(b, args)
    damage.entered(b)
    local ptr = sdk.to_ptr(sdk.to_int64(args[3]) & 0x7fffffffffffffff)
    local action = sdk.to_valuetype(ptr, "ace.ACTION_ID")
    if action:get_field("_Category") == 0 then
        barrier.enterAction(b, action:get_field("_Index"))
    end
end

local function enterAI(b, args)
    barrier.enterAI(b, id(args))
end

local function broken(b, args)
    barrier.broken(b, id(args))
end

local function activate(b, args)
    if id(args) == angry then
        barrier.anger(b)
    end
end

local function finish(b, args)
    if id(args) == angry then
        barrier.calm(b)
    end
end

local function playing(callback)
    return function(b, args)
        if b.running and b.allowed() then
            callback(b, args)
        end
    end
end

local function grappleAllowed(b, value)
    if damage.sealed(b) then
        return sdk.to_ptr(0)
    end

    return value
end

local virtuals = {
    rock.virtual,
    { method = { "app.cEnemyBossZakoExtend", "doStartBegin()" }, pre = begin },
    { method = { "app.cEnemyBossZakoExtend", "doUpdateBegin()" }, pre = update },
    { method = { "app.cEnemyBossZakoExtend", "doLateUpdateEnd()" }, pre = late },
    { method = { "app.cEnemyBossZakoExtend", "doDestroy()" }, pre = destroy },
    { method = { "app.cEnemyBossZakoExtend", "doOnBreak_Parts(System.Int32)" }, pre = playing(broken) },
    { method = { "app.cEnemyExtendBase", "onEnterAIState(app.EnemyDef.AI_STATE_ID)" }, pre = playing(enterAI) },
    { method = { "app.cEnemyExtendBase", "onEnterAction(ace.ACTION_ID)" }, pre = playing(enter) },
    { method = { "app.cEnemyExtendBase", "onCondition_Activate(app.EnemyDef.CONDITION)" }, pre = playing(activate) },
    { method = { "app.cEnemyExtendBase", "onCondition_End(app.EnemyDef.CONDITION)" }, pre = playing(finish) },
    {
        method = { "app.cEnemyExtendBase", "get_CutSceneEndActionID()" },
        pre = function(b, args)
            assert(sdk.to_int64(args[3]) == b.active.actor:get_address())
            thread.get_hook_storage().cutscene = args[1]
        end,
        post = cutscene,
    },
    {
        method = { "app.cEnemyExtendBase", "isCanGrappleReceiver(app.cEnemyContextHolder)" },
        post = grappleAllowed,
    },
    {
        method = { "app.cEnemyExtendBase", "isCanGrappleAttacker(app.cEnemyContextHolder, app.user_data.EmParamGrapple.cPairData)" },
        post = grappleAllowed,
    },
}

for _, group in ipairs({ shell.virtuals, damage.virtuals, grapple.virtuals }) do
    for _, entry in ipairs(group) do
        virtuals[#virtuals + 1] = entry
    end
end

function actor.install(id)
    if installed ~= nil then
        return installed and spec.id == id
    end

    installed = false

    for key, pair in pairs(methods) do
        assert(api[key], pair[2])
    end

    assert(flying == 1 and angry == 0 and hold == 8)
    actionType = assert(sdk.find_type_definition("ace.ACTION_ID"))
    soundType = assert(sdk.typeof("app.SoundEnemyContainer"))
    assert(barrier.prepare())
    assert(effects.install())
    assert(tracks.install())
    assert(shell.install())
    assert(dynamic.install())
    assert(sound.install())
    assert(host.install(bindings, dictionary))
    assert(damage.install())
    assert(heat.install())
    assert(roar.install())
    assert(camera.install())
    assert(grapple.install())
    spec = moves.spec(id, special.overrides)
    assert(creation.prime(virtuals, 1))
    assert(actions.prime(spec, 1))
    installed = true
    return true
end

function actor.prepare(control)
    assert(control and control.id and control.owns and control.fail and control.bind and control.unbind and control.update)
    assert(installed and spec.id == control.id, "Teostra bindings unavailable")

    local b = {
        control = control,
        meshScale = 0.8500000238418579,
        idle = idle,
        turn = turn,
        detector = detector,
        virtuals = virtuals,
        current = current,
        dust = tracks.dust,
        track = track,
        effect = effects.id,
        onMoveSetup = special.setup,
        onMoveTeardown = special.teardown,
        attached = {},
        moves = spec,
    }

    for index, guid in pairs(bindings.guids) do
        assert(b.moves.rows[index + 1].guid == guid, "Teostra action mismatch " .. index)
    end

    b.allowed = function() return b.character ~= nil and not b.failure and control.owns(b) end

    b.condition = function(_, id)
        -- HEAD_DAMAGE_EVEN_NUM, beta 0x5bcc648 and 0xd0fa770.
        if id ~= 18639 or not b.allowed() then
            return false
        end

        local parts = b.holder:call(api.em):get_field("Parts")
        local head = arrays.entry(parts:call(api.multi), 2)
        return (head:call(api.count) & 1) == 0
    end

    b.setup = function(extension) setup(b, extension) end
    b.awake = function(extension) awake(b, extension) end
    assert(pool.prepare(b, shell.pool))
    local ready, why = rock.prepare(b)
    if not ready then
        assert(pool.cleanup(b))
        error(why)
    end

    return b
end

function actor.retire(b)
    local ok, why = stop(b)
    if not ok then
        return nil, why
    end

    ok, why = pool.unbind(b)
    if not ok then
        return nil, why
    end

    b.state, b.accessor, b.character, b.holder = nil, nil, nil, nil
    return true
end

function actor.cleanup(b)
    if b.active or b.pending or b.character or #b.attached > 0 then
        return nil, "Teostra actor still active"
    end

    local ok, why = pool.cleanup(b)
    if not ok then
        return nil, why
    end

    return rock.cleanup(b)
end

return actor
