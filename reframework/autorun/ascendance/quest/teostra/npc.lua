local arrays = require("ascendance.enemy.arrays")
local core = require("ascendance.core")
local response = require("ascendance.enemy.partner_response")
local data = require("ascendance.quest.teostra.data.npc")
local npc = {}

local service = response.new {
    label = "Teostra",
    state = require("ascendance.quest.teostra.npc.nova"),
    data = data,
    timed = { "single", "first", "between", "second" },
    move = { single = "run", first = "run", second = "run", guard = "guard" },
    jump = { single = true, first = true, second = true },
    down = { [138] = true, [139] = true, [140] = true },
}

local bindings = {
    context = { "app.cEnemyManageInfo", "get_Context()" },
    character = { "app.cEnemyManageInfo", "get_Character()" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    index = { "app.cEnemyContext", "get_UniqueIndex()" },
    find = { "app.EnemyManager", "findEnemy_UniqueIndex(System.Int32)" },
    path = { "via.UserData", "get_Path()" },
    controller = { "app.CharacterBase", "get_BaseActionController()" },
    action = { "ace.cActionController", "get_CurrentActionID()" },
    partner = { "app.NpcAccessor", "get_PartnerController()" },
    detector = { "app.NpcPartnerController", "get_CombatDetector()" },
    enemy = { "app.NpcPartnerUtil.Cache", "getTargetEnemyCharacter(app.NpcAccessor, System.Boolean)" },
    owner = { "ace.minicomponent.cMiniComponent", "get_Owner()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    npcController = { "app.NpcAccessor", "get_Controller()" },
    entity = { "app.NpcController", "get_ControllerEntity()" },
    pqs = { "app.cMasterNpcControllerEntity", "get_PQS()" },
    updater = { "app.cNpcPQSScoring", "get_PQSEntity()" },
    scoring = { "app.mcNpcPQSUpdater", "get_Scoring()" },
    center = { "app.mcNpcPQSUpdater", "get_Target()" },
    pos = { "app.cPQSTarget", "get_Pos()" },
    point = { "app.cNpcPQSScoring", "getPointPos(via.vec3, app.cNpcPQSScoring.cQueryInfo)" },
    score = { "app.cNpcPQSScoring.cQueryInfo", "set_Score(System.Single)" },
    object = { "via.Component", "get_GameObject()" },
    valid = { "via.Component", "get_Valid()" },
    transform = { "via.GameObject", "get_Transform()" },
    angle = { "via.MathEx", "diffAngleDeg(via.Transform, via.vec3)" },
    calculate = { "app.cNpcPQSScoring", "calcScore(app.cNpcPQSScoring.cQueryInfo)" },
    joint = { "app.NpcPartnerUtil", "<getUniqueTargetJointHash>g__getUniqueTargetJointHashTable|103_0(app.NpcPartnerUtil.<>c__DisplayClass103_0)" },
}

local api = core.api(bindings)
local teostra = core.enum("app.EnemyDef.ID", "EM0027_00_0")
local active, installed, failure, enemy, angle, accessType, jointType
npc.idle = service.idle

local function method(name)
    return assert(sdk.find_type_definition(bindings[name][1]):get_method(api[name]))
end

local function breath(row)
    if row and row.allowed() and row.owns(row.character) then
        local controller = row.character:call(api.controller)
        local action = controller and controller:call(api.action)
        return action and action:get_field("_Category") == 0 and action:get_field("_Index") == 69
    end
end

local function aiming(row, access)
    local partner = access and access:call(api.valid) and access:call(api.partner)
    local detector = partner and partner:call(api.valid) and partner:call(api.detector)
    local target = detector and detector:get_type_definition():is_a("app.mcNpcCombatDetector")
        and detector:get_field("_TargetState")
    return target and target:get_field("EmID") == teostra and core.same(row.info, target:get_field("EmInfo"))
        and core.same(row.character, enemy:call(nil, access, false))
end

-- checkUseBehindPQS uses the world query point before native ranking.
local function calculate(args)
    local row = active
    if not breath(row) then
        return
    end

    local scorer = sdk.to_managed_object(args[2])
    local updater = scorer and scorer:call(api.updater)
    if not updater or not updater:get_type_definition():is_a("app.mcNpcPQSUpdater") or not core.same(updater:call(api.scoring), scorer) then
        return
    end

    local object = updater:call(api.owner)
    local access = object and object:call(api.component, accessType)
    if not aiming(row, access) then
        return
    end

    local controller = access:call(api.npcController)
    local entity = controller and controller:call(api.entity)
    if not entity or not entity:get_type_definition():is_a("app.cMasterNpcControllerEntity")
        or not core.same(entity:call(api.pqs), updater) then
        return
    end

    local target = updater:call(api.center)
    local query = sdk.to_managed_object(args[3])
    local actor = row.character:call(api.object)
    local transform = actor and actor:call(api.transform)
    if target and query and transform then
        local position = scorer:call(api.point, target:call(api.pos), query)
        local degrees = angle:call(nil, transform, position)
        if degrees >= -90 and degrees <= 90 and active == row then
            query:call(api.score, 0.0)
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end
end

local function joint(args)
    local row = active
    if not breath(row) then
        return
    end

    local ptr = sdk.to_ptr(sdk.to_int64(args[2]) & 0x7fffffffffffffff)
    local target = sdk.to_valuetype(ptr, jointType)
    if core.same(target:get_field("emInfo"), row.info) and aiming(row, target:get_field("access")) and active == row then
        thread.get_hook_storage().cog = sdk.to_ptr(row.joints:get_address())
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function install()
    for name in pairs(bindings) do
        assert(api[name], "Missing Teostra Support Hunter binding " .. name)
    end

    assert(teostra)
    accessType = assert(sdk.typeof("app.NpcAccessor"))
    jointType = assert(sdk.find_type_definition("app.NpcPartnerUtil.<>c__DisplayClass103_0"))
    enemy, angle = method("enemy"), method("angle")
    core.shared_pre(bindings.calculate[1], api.calculate, calculate)

    sdk.hook(method("joint"), function(args)
        return core.guard("Teostra Support Hunter joint", joint, args)
    end, function(result) return thread.get_hook_storage().cog or result end)
end

function npc.install()
    if failure then
        return nil, failure
    end

    if not installed then
        local ok, why = service.install()
        if ok then
            ok, why = pcall(install)
        end

        if not ok then
            failure = tostring(why)
            return nil, failure
        end

        installed = true
    end

    return true
end

function npc.prepare(plan, assets, allowed, fail)
    assert(npc.install())
    local layer

    for i, entry in ipairs(plan) do
        if entry.path == data.layer then
            layer = assert(assets[i])
            assert(entry.type == "app.user_data.NpcAITableLayerData" and layer:call(api.path):gsub("\\", "/") == data.layer)
        end
    end

    assert(layer, "Missing Supernova response")
    local handler = assert(service.prepare(function() return layer end, allowed, fail))
    local owner

    local function bind(b)
        assert(not active and not owner and b.holder and b.character)
        local manager = assert(sdk.get_managed_singleton("app.EnemyManager"))
        local index = b.holder:call(api.em):call(api.index)
        local info = assert(manager:call(api.find, index))
        assert(core.same(b.holder, info:call(api.context)))
        local cog = assert(sdk.find_type_definition("app.EnemyDef.JointHash"):get_field("Cog"):get_data(nil))
        local joints = assert(arrays.create("System.UInt32", 1))
        joints[0] = cog
        assert(cog ~= 0 and arrays.value(joints, 0) == cog)
        local row = { character = b.character, holder = b.holder, info = info, allowed = allowed }
        row.owns = function(actor)
            return core.same(actor, b.character) and b.allowed() and core.same(info:call(api.character), actor)
        end

        assert(handler.bind(row))
        row.joints = joints:add_ref()
        owner, active = row, row
        return true
    end

    local function unbind(b)
        if owner then
            assert(core.same(b.holder, owner.holder) and core.same(b.character, owner.character))
            assert(handler.unbind(owner))
            owner.joints:release()
            owner, active = nil, nil
        end

        return true
    end

    return { bind = bind, unbind = unbind }
end

return npc
