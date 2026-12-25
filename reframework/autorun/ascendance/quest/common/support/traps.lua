local core = require("ascendance.core")
local slinger = require("ascendance.quest.common.support.slinger")
local predict = require("ascendance.quest.common.support.predict")
local traps = {}

local bindings = {
    check = { "app.NpcAITableConditions.cCheckNearApproachTrap", "doEvaluate()" },
    access = { "app.cNpcAITableCondition", "get_Access()" },
    controller = { "app.NpcAccessor", "get_PartnerController()" },
    detector = { "app.NpcPartnerController", "get_CombatDetector()" },
    valid = { "app.cEnemyBrowser", "get_IsCharacterValid()" },
    args = { "app.cNpcPartnerContext", "get_AITableArg()" },
    key = { "app.cNpcPartnerContext.cNpcAITableArg", "get_NearApproachTrap()" },
    set = { "app.cNpcPartnerContext.cNpcAITableArg", "set_NearApproachTrap(app.TARGET_ACCESS_KEY)" },
    object = { "app.TargetAccessKeyUtil", "getGameObject(app.TARGET_ACCESS_KEY)" },
    transform = { "via.GameObject", "get_Transform()" },
    pos = { "via.Transform", "get_Position()" },
    game = { "via.Component", "get_GameObject()" },
    players = { "app.PlayerManager", "getMasterPlayer()" },
    character = { "app.cPlayerManageInfo", "get_Character()" },
    manager = { "app.NpcManager", "get_PartnerManager()" },
    byId = { "app.cNpcPartnerManager", "getQuestMember(app.NpcDef.ID, System.Boolean)" },
    member = { "app.cNpcPartnerManager", "getQuestMember(System.Int32)" },
    accessor = { "app.cNpcManageInfo", "get_NpcAccessor()" },
}

local api = core.api(bindings)
local states, methods = {}, {}
local none = core.enum("app.NpcDef.COMBAT_STATE", "NONE")

local ids = {
    [core.enum("app.NpcDef.ID", "NPC102_00_007")] = 4,
    [core.enum("app.NpcDef.ID", "NPC112_00_021")] = 6,
    [core.enum("app.NpcDef.ID", "NPC101_00_030")] = 12,
}

local invalid, installed

local function owned(actor)
    local profile = actor and states[actor.row] and actor.row.profiles[actor.id]
    return profile and ids[actor.id] and profile.weapon == ids[actor.id]
        and slinger.current(actor.holder:get_address()) == actor
end

local function member(info)
    local access = info and info:call(api.accessor)
    return access and access:call(api.game) and slinger.actor(access)
end

function traps.active(actor, token)
    if not owned(actor) or token and token ~= states[actor.row] then
        return false
    end

    local npcs = sdk.get_managed_singleton("app.NpcManager")
    local manager = npcs and npcs:call(api.manager)
    return manager and member(manager:call(api.byId, actor.id, false)) == actor
end

local function argsFor(actor)
    local args = actor.partner:call(api.args)
    local key = args and args:call(api.key)
    if key and key:read_qword(0) ~= invalid:read_qword(0) then
        return args, key
    end
end

local function reset(actor, args, key)
    if traps.active(actor) and core.same(args, actor.partner:call(api.args))
        and args:call(api.key):read_qword(0) == key:read_qword(0) then
        args:call(api.set, invalid)
    end
end

local function target(access)
    local controller = access:call(api.controller)
    local detector = controller and controller:call(api.detector)
    local state = detector and detector:get_type_definition():is_a("app.mcNpcCombatDetector")
        and detector:get_field("_TargetState")
    local browser = state and state:get_field("EmBrowser")
    return browser and browser:call(api.valid) and state
end

local function position(object)
    local transform = object and object:call(api.transform)
    return transform and transform:call(api.pos)
end

local function single(value)
    return (string.unpack("<f", string.pack("<f", value)))
end

-- Beta 4f2de7..4f2e85 tests the two directions from the trap.
local function opposite(hunter, enemy, trap)
    local a, b = hunter - trap, enemy - trap
    local xy = single(single(a.x * b.x) + single(a.y * b.y))
    return not (single(xy + single(a.z * b.z)) > 0)
end

local function check(args)
    if next(states) then
        local access = sdk.to_managed_object(args[2]):call(api.access)
        local actor = access and slinger.actor(access)
        if traps.active(actor) then
            local saved = thread.get_hook_storage()
            actor.row.depth = actor.row.depth + 1
            saved.trapActor, saved.trapAccess = actor, access
        end
    end
end

local function allowed(saved, value)
    local actor, access = saved.trapActor, saved.trapAccess
    if not traps.active(actor) or slinger.actor(access) ~= actor then
        return value
    end

    local args, key = argsFor(actor)
    if not key then
        return value
    end

    local state = target(access)
    local trap = position(methods.object:call(nil, key))
    local players = sdk.get_managed_singleton("app.PlayerManager")
    local info = players and players:call(api.players)
    local player = info and info:call(api.character)
    local hunter = player and position(player:call(api.game))
    if state and hunter and trap and opposite(hunter, state:get_field("Pos"), trap) then
        return value
    end

    reset(actor, args, key)
    return sdk.to_ptr(0)
end

local function finish(value)
    local saved = thread.get_hook_storage()
    local actor = saved.trapActor
    if actor then
        if sdk.to_int64(value) & 0xff ~= 0 then
            value = core.guard("Support Hunter trap direction", allowed, saved, value) or value
        end

        actor.row.depth = actor.row.depth - 1
    end

    return value
end

function traps.select(actor, access)
    if not traps.active(actor) or slinger.actor(access) ~= actor then
        return false
    end

    local args, key = argsFor(actor)
    if not key then
        return false
    end

    local state = target(access)
    if not state or state:get_field("CombatState") == none then
        reset(actor, args, key)
        return false
    end

    return states[actor.row]
end

-- Beta 439673 uses the first active trap in member order. Base 9701459 and 72b4a70 agree.
function traps.position(actor)
    if not traps.active(actor) then
        return
    end

    local npcs = sdk.get_managed_singleton("app.NpcManager")
    local manager = npcs and npcs:call(api.manager)
    if manager then
        for i = 0, 7 do
            local other = member(manager:call(api.member, i))
            if owned(other) and other.row == actor.row then
                local _, key = argsFor(other)
                local pos = key and position(methods.object:call(nil, key))
                if pos then
                    return pos
                end
            end
        end
    end
end

function traps.install()
    if installed then
        return true
    end

    for key, spec in pairs(bindings) do
        methods[key] = assert(sdk.find_type_definition(spec[1]):get_method(assert(api[key])), "Missing Support Hunter trap " .. key)
    end

    invalid = ValueType.new(assert(sdk.find_type_definition("app.TARGET_ACCESS_KEY")))
    invalid:write_qword(0, -1) -- Base 0x3aba1e0
    assert(none and thread.get_hook_storage)
    assert(predict.install(traps))
    sdk.hook(methods.check, function(args) core.guard("Support Hunter trap", check, args) end, finish)
    installed = true
    return true
end

function traps.prepare(row, inputs)
    assert(installed and not states[row] and row.profiles and inputs)
    states[row] = {}
    return true
end

function traps.cleanup(row)
    if states[row] and row.depth ~= 0 then
        return false
    end

    states[row] = nil
    return true
end

return traps
