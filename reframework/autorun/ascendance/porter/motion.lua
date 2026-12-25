local core = require("ascendance.core")
local kit = require("ascendance.kit")
local motions = require("ascendance.motions")
local data = require("ascendance.data.seikret")
local handoff = {}

local API = core.api {
    forward = { "via.Transform", "get_AxisZ()" },
    porter_arg = { "app.PorterCharacter", "get_ActionArgument()" },
    direction = { "app.cCharacterActionDestination", "set_Direction(System.Nullable`1<via.vec3>)" },
    porter_request = { "app.PorterCharacter", "requestAction(ace.ACTION_ID, System.Boolean)" },
    mot = { "app.CharacterBase", "get_Mot()" },
    set_motion = { "ace.cCharacterMotionSupporter", "setMotion(System.UInt32, System.Int32)" },
    combat = { "app.cPorterContext", "isCombatRideOwner()" },
    turn = { "app.cHunterActionBase",
        "startAngleYRotToTarget(via.vec3, System.Single, app.mcAngleYRotator.SET_TYPE, via.curve.EaseType)" },
    bags = { "app.PorterCharacter", "get_WeaponBags()" },
    bag_state = { "app.mcPorterWeaponBags", "setState(app.mcPorterWeaponBags.STATE, System.Boolean, System.Int32)" },
    deform = { "app.cPorterWeaponBagsDeformer", "deform()" },
    swap = { "app.HunterCharacter", "changeWeaponFromReserve(System.Boolean)" },
    insect = { "app.HunterCharacter", "get_Wp10Insect()" },
    pending = { "ace.cActionController", "get_NextActionID()" },
    sub = { "app.HunterCharacter", "get_SubWeapon()" },
    reserve_sub = { "app.HunterCharacter", "get_ReserveSubWeapon()" },
    weapon_motion = { "app.Weapon", "get_WeaponMotion()" },
    flag = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    command = { "app.HunterCharacter", "onHunterBTableCommandFlag(app.HunterDef.BTABLE_COMMAND_FLAG)" },
    hunter_mot = { "app.HunterCharacter", "get_HunterMot()" },
    basic = { "app.HunterCharacter.cMotionSupporter", "get_Sub0BasicMotionSeq()" },
    locked = { "app.motion_track.HunterBasic", "get_ActionFlag1()" },
    ended = { "app.mcSubMotionWatcher.cLayerInfo", "get_IsMotionEndFrame()" },
    count = { "app.mcSubMotionWatcher", "get_LayerNum()" },
    nav_start = { "app.PlayerCommonActionComponent.acNavigate",
        "beginNavigate(app.PlayerCommonActionComponent.acNavigate.SETUP_DATA)" },
    nav_limit = { "app.PlayerCommonActionComponent.acNavigate", "get_NavigationTimeLimit()" },
    nav_set = { "app.PlayerCommonActionComponent.acNavigate", "set_NavigationTimeLimit(System.Single)" },
    goal = { "app.PlayerCommonActionComponent.acNavigate", "get_IsGoaled()" },
    reset_goal = { "app.PlayerCommonActionComponent.acNavigate", "set_IsGoaled(System.Boolean)" },
    init = { "app.PlayerCommonAction.cPorterRideConstAroundBase", "initializeConstWorker()" },
    ride_update = { "app.PlayerCommonAction.cPorterRideBase", "updateRideBase()" },
}

local OVERWRITE = core.enum("app.mcAngleYRotator.SET_TYPE", "OVERWRITE")
local OUT_CUBIC = core.enum("via.curve.EaseType", "OutCubic")
local BAGS = core.enum("app.mcPorterWeaponBags.STATE", "WEAPON_CHANGE")
local ROD = core.enum("app.WeaponDef.TYPE", "ROD")
local STATE = core.enum("app.WeaponDef.MOTION_SET_USER", "MOTION_SEQUENCE_STATE")
local FORCE_ROOT = core.enum("app.HunterDef.SUB_MOTION_INFLUENCE", "FORCE_ROOT")
local LOOK = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_LOOK_AT")
local ATTACH = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_WP_ATTACH_INTERPOLATE")
local GIVE_UP = core.enum("app.HunterDef.CONTINUE_FLAG", "PORTER_CALL_GIVE_UP")
local STOP = core.enum("app.HunterDef.CONTINUE_FLAG", "IDLE_ACTION_REQUEST")
local STANCE = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_B_STANCE")
local SHORT = core.enum("app.HunterDef.CONTINUE_FLAG", "MOVE_STOP_SHORT")
local LOCK = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_PORTER_WP_CHANGE")
local MOVE = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_MOVE_ACTION")
local FLOW = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_FLOW")
local CHANGE = core.enum("app.HunterDef.CONTINUE_FLAG", "PORTER_WP_CHANGE")
local SQUAT = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "DISABLE_SQUAT")
local SLIDE = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "FORCE_SLIDING_MOVE_STOP")

function handoff.preload(list)
    for _, set in ipairs({ data.hunter, data.porter }) do
        list[#list + 1] = { "via.motion.MotionBankResource", set.path }
    end
end

local function to_porter(s)
    local at, goal = core.position(s.hunter), core.position(s.porter)
    local x, y, z = goal.x - at.x, goal.y - at.y, goal.z - at.z
    local length = math.sqrt(x * x + y * y + z * z)
    if length * length >= 1e-8 then
        return Vector3f.new(x / length, y / length, z / length), goal
    end
end

-- TurnQuick and cWeaponChangeTurn run the same update until the motion ends (base 0x7b0b5d0, beta 0x60bf330).
function handoff.turn(s, called)
    if called then
        if not s.context:call(API.combat) then
            return
        end

        local action = core.action(s.porter, 0, 12)
        if not action or not action:get_type_definition():is_a("app.PorterCommonAction.cTurnQuick")
            or not core.attach_bank(s.porter:call(core.API.motion_component), data.porter.path, true) then
            return
        end

        s.turn_action = action
    else
        local dir = to_porter(s)
        if not dir then
            return
        end

        local dest = s.porter:call(API.porter_arg):get_field("Destination")
        dest:call(API.direction, core.nullable_vec3(Vector3f.new(-dir.z, dir.y, dir.x)))
    end

    s.porter:call(API.porter_request, core.action_id(0, 12), true)
end

function handoff.combat_turn(s)
    s.turn_action = nil
    local mot = s.porter:call(API.mot)
    mot:call(API.set_motion, data.porter.bank << 12 | data.porter.motion, 0)
    return true
end

local function optional(name, value)
    local arg = ValueType.new(sdk.find_type_definition(name))
    arg:set_field("_HasValue", true)
    arg:set_field("_Value", value)
    return arg
end

-- cPorterOffWeaponChangeMove (0xc9d5930) stops one unit from the Seikret, facing it.
function handoff.walk(s)
    s.carrier:call(API.init)
    local dir, at = to_porter(s)
    if not dir then
        return false
    end

    local nav = s.carrier:get_field("_AcNav")
    local goal = ValueType.new(sdk.find_type_definition("app.PlayerCommonActionComponent.acNavigate.COORD"))
    goal:set_field("Pos", Vector3f.new(at.x - dir.x, at.y - dir.y, at.z - dir.z))
    goal:set_field("Dir", core.nullable_vec3(dir))
    local setup = ValueType.new(sdk.find_type_definition("app.PlayerCommonActionComponent.acNavigate.SETUP_DATA"))
    setup:set_field("GoalCoord", goal)
    setup:set_field("MotionType", optional("System.Nullable`1<app.PlayerCommonActionComponent.acNavigate.MOTION_TYPE>", data.move.type))
    setup:set_field("GoalThreshold", optional("System.Nullable`1<System.Single>", data.move.threshold))
    s.limit = nav:call(API.nav_limit)
    -- A previous ride leaves a moving target on 452. The on-foot goal is in world coordinates.
    s.target = nav:get_field("_TargetTransform")
    s.nav = nav

    if s.target then
        nav:set_field("_TargetTransform", nil)
    end

    nav:call(API.reset_goal, false)
    nav:call(API.nav_set, data.move.limit)
    nav:call(API.nav_start, setup)
    return true
end

function handoff.prepare(s, action)
    if not action:get_type_definition():is_a("app.PlayerCommonAction.cPorterRideStart") then
        return false
    end

    s.carrier = action
    s.root = core.root_sub(action)
    s.influence = action:get_field("_SubMotionInfluence")

    if s.root == nil or not core.set_root_sub(action, 1) then
        return false
    end

    action:set_field("_SubMotionInfluence", FORCE_ROOT)
    return true
end

function handoff.release(s)
    if s.nav then
        if s.target then
            s.nav:set_field("_TargetTransform", s.target)
            s.target = nil
        end

        s.nav:call(API.nav_set, s.limit)
        s.nav = nil
    end

    if s.carrier then
        if s.root ~= nil then
            core.set_root_sub(s.carrier, s.root)
        end

        if s.influence then
            s.carrier:set_field("_SubMotionInfluence", s.influence)
        end

        s.carrier = nil
    end
end

function handoff.arrived(s)
    local hunter = s.hunter
    s.carrier:call(API.ride_update)
    hunter:call(API.flag, LOOK)

    if hunter:call(core.API.continue_flag, STOP) or hunter:call(core.API.continue_flag, GIVE_UP) then
        return false
    end

    if s.nav:call(API.goal) then
        if hunter:call(core.API.weapon_on) then
            hunter:call(API.flag, ATTACH)
        end

        return true
    end
end

local function face(s)
    local dir = to_porter(s)
    if not dir then
        return
    end

    local transform = s.porter:call(core.API.character_object):call(core.API.object_transform)
    local front = transform:call(API.forward)
    local side = dir.x * front.z - dir.z * front.x >= 0 and 1 or -1
    local current = s.hunter:call(core.API.base_controller):call(core.API.action_object)
    current:call(API.turn, Vector3f.new(side * front.z, front.y, -side * front.x), 0.3, OVERWRITE, OUT_CUBIC)
end

local function playing(p, s)
    local layer = motions.sub_layer(p, 0)
    return layer and layer:call(core.API.layer_bank) == data.hunter.bank
        and layer:call(core.API.layer_motion) == s.layers[1]
end

-- doSubWeaponVisualTrack always requests bank 1. The beta can explicitly select 0 (0x1fe015, 0x1fe164).
function handoff.sub_state(s, args)
    local states = data.hunter.sub_states[s.layers[1]]
    if not states or sdk.to_int64(args[3]) & 0xFFFFFFFF ~= STATE
        or sdk.to_int64(args[5]) & 0xFFFFFFFF ~= 1 or sdk.to_int64(args[7]) & 0xFFFFFFFF ~= 0 then
        return
    end

    local id = sdk.to_int64(args[4]) & 0xFFFFFFFF
    local slot = id == states.current and API.sub or id == states.reserve and API.reserve_sub
    local p = core.cfg.enabled and core.player
    if not slot or not p or not core.same(s.hunter, p.hunter) or not playing(p, s) then
        return
    end

    local weapon = p.hunter:call(slot)
    if weapon and core.same(weapon:call(API.weapon_motion), sdk.to_managed_object(args[2])) then
        args[5] = sdk.to_ptr(0)
    end
end

local function layers(p, s, set, weapon)
    local watcher = p.hunter:get_field("_MiniComponents"):get_field("_SubMotion")
    local ids = set.weapons[weapon]
    if not watcher or watcher:call(API.count) < #ids or not core.attach_bank(p.motion, data.hunter.path, true) then
        return false
    end

    s.watched = watcher:get_field("_Layers"):get_element(0)
    s.layers, s.ticks, s.actions = ids, 0, kit.actions
    for i, id in ipairs(s.layers) do
        local started = motions.set_sub(p, i - 1, data.hunter.bank, id, {
            moving = set.moving[i],
            speed = set.speed,
            special = set.special[i],
            forced = set.forced,
            gesture = true,
            connect = data.connect[data.link[id]],
        })

        if not started then
            return false
        end
    end

    s.played = playing(p, s)
    return true
end

local function valid_action(id)
    return id and id:get_field("_Category") >= 0 and id:get_field("_Index") >= 0
end

-- Only the beta recognizes the on-foot swap in cChangeWpToMain (0x6d449a4).
local function kinsect_swap(s, finished)
    if not s.swapped or s.reserve ~= ROD or s.hunter:call(core.API.weapon_type) ~= ROD then
        return
    end

    local insect = s.hunter:call(API.insect)
    local controller = insect and insect:get_field("_ActionController")
    if not controller then
        return
    end

    local id = controller:call(API.pending)
    if not valid_action(id) then
        id = controller:call(core.API.current_action)
    end

    local action = valid_action(id) and controller:call(core.API.get_action, id)
    if action and action:get_type_definition():is_a("app.Wp10InsectAction.cChangeWpToMain") then
        action:set_field("_IsOnceWpChange", finished)
    end
end

function handoff.finish(p, s)
    local parts = s.layers
    s.layers = nil
    kinsect_swap(s, true)

    for i, id in ipairs(parts or {}) do
        motions.sub_end(p, i - 1, data.hunter.bank, id)
    end
end

function handoff.begin(p, s)
    face(s)
    return layers(p, s, data.put_away, s.weapon)
end

-- cPorterOffWeaponChange.doEnter (0x97f211c) changes equipment at the boundary between the two sets.
function handoff.swap(p, s)
    s.swapped = true
    p.hunter:call(API.swap, true)
    kinsect_swap(s, false)
    local bags = s.porter:call(API.bags)
    if bags then
        bags:call(API.bag_state, BAGS, false, -1)
        local deformer = bags:get_field("_Deformer")
        if deformer then
            deformer:call(API.deform)
        end
    end

    return layers(p, s, data.take, s.reserve)
end

function handoff.flags(p, s)
    local hunter = p.hunter
    kit.adjust_body(p, true)
    hunter:call(API.flag, SHORT)
    hunter:call(API.flag, STANCE)

    if s.swapped then
        local seq = hunter:call(API.hunter_mot):call(API.basic)
        if seq and seq:call(API.locked) then
            hunter:call(API.flag, LOCK)
        end

        hunter:call(API.flag, CHANGE)
    else
        hunter:call(API.flag, LOCK)
        hunter:call(API.flag, MOVE)
        hunter:call(API.command, SQUAT)
        hunter:call(API.flag, FLOW)
        hunter:call(API.command, SLIDE)
    end
end

function handoff.progress(p, s)
    if s.actions ~= kit.actions then
        if not kit.keeps_sub_action(p) then
            return "interrupted"
        end

        s.actions = kit.actions
    end

    s.ticks = s.ticks + 1

    if s.played and not playing(p, s) then
        return "interrupted"
    end

    if s.ticks == 3 then
        for i, id in ipairs(s.layers) do
            motions.sub_ensure(p, i - 1, data.hunter.bank, id)
        end
    end

    if playing(p, s) then
        s.played = true
        -- The watcher clears the layer on the update after its last frame (0x82141d0).
        local over = motions.sub_over(p, 0, data.hunter.bank, s.layers[1]) or s.watched:call(API.ended)
        return over and "done" or "playing"
    end

    return s.ticks > 3 and "interrupted" or "starting"
end

return handoff
