local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local rock = {}
local actors = {}
local SETTING = "app.mcEnemySubMotionLayerCoordinator.SUB_MOTION_SETTING"
local unique = core.enum("app.EnemyDef.TARGET_POINT_CATEGORY", "UNIQUE")
local first = core.enum("app.cEmModuleTarget.TARGET_ORDER", "FIRST")
local die = core.enum("app.EnemyDef.AI_STATE_ID", "DIE")
local repop = core.enum("app.EnemyDef.AI_STATE_ID", "REPOP")

local api = core.api {
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    joint = { "via.Transform", "getJointByName(System.String)" },
    enemy = { "app.cEnemyContextHolder", "get_Em()" },
    species = { "app.cEnemyContext", "get_EmID()" },
    browser = { "app.cEnemyContext", "get_Browser()" },
    sleeping = { "app.cEnemyBrowser", "get_IsSleep()" },
    next = { "app.cEmAIStateManager", "get_NextAIStateID()" },
    current = { "app.cEmAIStateManager", "get_CurrentAIStateID()" },
    motion = { "app.EnemyCharacter", "get_EmMot()" },
    layer = { "app.EnemyCharacter", "get_SubMotionLayer()" },
    owner = { "app.mcEnemySubMotionLayerCoordinator", "get_MotionSupporter()" },
    sub = { "app.EnemyCharacter.cMotionSupporter", "setSubMotionUnique(System.Int32, System.UInt32, System.Boolean, System.Boolean, System.Boolean)" },
    empty = { "app.EnemyCharacter.cMotionSupporter", "setEmptySubMotionUnique(System.Int32, System.Int32)" },
    supporter = { "app.cEnemyActionBase", "get_Supporter()" },
    context = { "app.cEnemyActionSupporter", "get_Context()" },
    second = { "app.cEnemyActionSupporter", "getSecondDestPos()" },
    equal = { "via.vec3", "op_Equality(via.vec3, via.vec3)" },
    target = { "app.cEmModuleTarget",
        "setTarget(via.vec3, app.EnemyDef.TARGET_POINT_CATEGORY, System.Nullable`1<via.vec3>, System.Boolean, app.cEmModuleTarget.TARGET_ORDER, System.Nullable`1<System.UInt32>, System.Boolean)" },
    position = { "app.cCharacterActionDestination", "set_Position(System.Nullable`1<via.vec3>)" },
}

rock.virtual = {
    method = { "app.cEnemyExtendBase", "getUniqueSubMotionSettings()" },
    post = function(behavior, value)
        local actor = actors[behavior]
        if actor then
            assert(sdk.to_int64(value) == 0, "Teostra sub-motion settings already assigned")
            return sdk.to_ptr(actor.settings:get_address())
        end

        return value
    end,
}

local function checked(fn, ...)
    local ok, reason = pcall(fn, ...)
    if not ok then
        return nil, reason
    end

    return true
end

local function prepare(behavior)
    assert(behavior and not actors[behavior], "Invalid Teostra sub-motion owner")
    assert(unique == 18 and first == 0 and die == 0 and repop == 12, "Teostra AI constants changed")
    local vector = assert(sdk.find_type_definition("via.vec3"))
    local equal = assert(vector:get_method(api.equal))
    local uint = assert(sdk.find_type_definition("System.Nullable`1<System.UInt32>"))
    assert(sdk.find_type_definition("System.Nullable`1<via.vec3>"))

    -- cEm0027_00Extend..cctor 0xd0fc2c0, data at 0xf671640.
    local row = ValueType.new(sdk.find_type_definition("app.mcEnemySubMotionLayerCoordinator.SUB_MOTION_SETTING"))
    row:set_field("Category", 0)
    row:set_field("UpdateOrder", 0)
    row:set_field("GroupID", 100)
    row:set_field("LayerIndex", -1)
    local settings = assert(arrays.create(SETTING, 1))
    settings[0] = row
    local check = arrays.entry(settings, 0)
    assert(check and check:get_field("Category") == 0 and check:get_field("UpdateOrder") == 0
        and check:get_field("GroupID") == 100 and check:get_field("LayerIndex") == -1, "Teostra sub-motion settings changed")
    actors[behavior] = { settings = settings:add_ref(), equal = equal, uint = uint }
end

function rock.prepare(behavior)
    return checked(prepare, behavior)
end

local function bind(behavior, character)
    local actor = actors[behavior]
    local holder = behavior.holder
    assert(actor and not actor.character and holder and character and character:get_type_definition():is_a("app.EnemyCharacter")
        and core.same(character:get_field("_Context"), holder), "Teostra sub-motion owner mismatch")
    local enemy = holder:call(api.enemy)
    assert(enemy and enemy:call(api.species) == 161, "Teostra sub-motion context unavailable")
    local object = character:call(api.object)
    local transform = object and object:call(api.transform)
    local motion = character:call(api.motion)
    assert(motion and transform, "Teostra motion unavailable")

    local joints = {}

    for i, name in ipairs({ "Hip", "MOT_EatRock_0", "MOT_EatRock_1", "MOT_EatRock_2" }) do
        joints[i] = assert(transform:call(api.joint, name), "Missing Teostra joint " .. name)
    end

    actor.character, actor.holder, actor.enemy = character, holder, enemy
    actor.motion, actor.joints = motion, joints
end

function rock.bind(behavior, character)
    return checked(bind, behavior, character)
end

local function owned(behavior)
    local actor = actors[behavior]
    local character = actor and actor.character
    assert(character and core.same(behavior.holder, actor.holder) and core.same(character:get_field("_Context"), actor.holder)
        and core.same(actor.holder:call(api.enemy), actor.enemy), "Teostra sub-motion owner changed")
    return actor
end

local function layer_owned(actor)
    local layer = actor.character:call(api.layer)
    return layer and layer:get_type_definition():is_a("app.mcEnemySubMotionLayerCoordinator")
        and core.same(layer:get_field("_UniqueSettings"), actor.settings)
        and core.same(layer:call(api.owner), actor.motion) and core.same(actor.character:call(api.motion), actor.motion)
end

local function alive(state)
    return state ~= die and state ~= repop
end

-- doUpdateBegin 0x7dea77 checks both AI states before the sleep flag.
local function begin(behavior)
    local actor = owned(behavior)
    assert(layer_owned(actor), "Teostra sub-motion layer unavailable")
    local enemy = actor.enemy
    assert(enemy:get_type_definition():is_a("app.cEnemyContext"))
    local ai = enemy:get_field("AIStateManager")
    if behavior.state.barrier_level == 2 and alive(ai:call(api.next)) and alive(ai:call(api.current))
        and enemy:call(api.browser):call(api.sleeping) == false then
        if actor.motion:call(api.sub, 0, 0x808f, false, true, false) then
            actor.playing = true
        end
    else
        actor.motion:call(api.empty, 0, -1)
        actor.playing = nil
    end
end

function rock.begin(behavior)
    return checked(begin, behavior)
end

function rock.late(behavior)
    -- Only EatRockGroundContact.doActive (0x79ca7ce) registers joint rotation. The beta has no such track.
    return checked(owned, behavior)
end

-- cEatRock.doEnter 0xc59b050 reads the destination again after setTarget.
local function enter(behavior, action)
    local actor = owned(behavior)
    local support = action and action:call(api.supporter)
    assert(support and core.same(support:call(api.context), actor.holder), "Teostra rock action owner changed")

    if actor.equal:call(nil, support:call(api.second), Vector3f.new(0, 0, 0)) then
        return
    end

    local enemy = actor.enemy
    assert(enemy:get_type_definition():is_a("app.cEnemyContext"))
    local target = assert(enemy:get_field("Target"))
    local argument = enemy:get_field("ActionArgument")
    assert(argument and argument:get_type_definition():is_a("app.cEmModuleActionArgument") and argument:get_field("Destination"))
    target:call(api.target, support:call(api.second), unique, core.nullable_vec3(), false, first, ValueType.new(actor.uint), false)
    argument:get_field("Destination"):call(api.position, core.nullable_vec3(support:call(api.second)))
end

function rock.enter(behavior, action)
    return checked(enter, behavior, action)
end

local function unbind(behavior)
    local actor = actors[behavior]
    if actor and actor.character then
        if actor.playing and core.same(actor.character:get_field("_Context"), actor.holder) and layer_owned(actor) then
            actor.motion:call(api.empty, 0, -1)
        end

        actor.character, actor.holder, actor.enemy = nil, nil, nil
        actor.motion, actor.joints, actor.playing = nil, nil, nil
    end
end

function rock.unbind(behavior)
    return checked(unbind, behavior)
end

local function cleanup(behavior)
    local actor = actors[behavior]
    if actor then
        unbind(behavior)
        actor.settings:release()
        actors[behavior] = nil
    end
end

function rock.cleanup(behavior)
    return checked(cleanup, behavior)
end

return rock
