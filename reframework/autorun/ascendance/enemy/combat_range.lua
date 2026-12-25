local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local range = {}
local actors, byHolder, byCombat = {}, {}, {}
local installed, keyType
local static = {}

local bindings = {
    outside = { "app.cEmModuleCombat", "isOutAreaAll()" },
    damage = { "app.cEmModuleCombat.mcUpdaterHate", "addHateValueByDamage(app.EnemyDef.Damage.cApplyEventParam)" },
    initial = { "app.cEmModuleCombat.mcUpdaterHate", "<setDefaultHateValue>b__25_0(app.cEmModuleCombat.cTargetState, app.TARGET_ACCESS_KEY)" },
    holder = { "app.mcEmModuleUpdater_IntervalUpdateBase", "get_Context()" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    origin = { "app.cGameContextHolder", "get_Pos()" },
    category = { "app.cEnemyContext", "get_Category()" },
    enabled = { "app.cEmModuleBase", "get_Enable()" },
    targets = { "app.cEmModuleCombat", "get_TargetList_State()" },
    fighting = { "app.cEmModuleCombat.cTargetState", "checkStateCategory(app.EnemyDef.AI_TARGET_STATE_CATEGORY)" },
    player = { "app.TargetAccessKeyUtil", "getHunterCharacter(app.TARGET_ACCESS_KEY)" },
    palico = { "app.TargetAccessKeyUtil", "getOtomoManageInfo(app.TARGET_ACCESS_KEY)" },
    valid = { "app.cOtomoManageInfo", "get_CharacterValid()" },
    character = { "app.cOtomoManageInfo", "get_Character()" },
    partners = { "app.NpcManager", "get_PartnerManager()" },
    quest = { "app.cNpcPartnerManager", "getQuestMember(System.Int32)" },
    npcContext = { "app.cNpcManageInfo", "get_ContextHolder()" },
    npcKey = { "app.TargetAccessKeyUtil", "makeTargetAccessKey(app.cNpcContextHolder)" },
    npc = { "app.TargetAccessKeyUtil", "getNpcHunterCharacter(app.TARGET_ACCESS_KEY, System.Boolean)" },
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    position = { "via.Transform", "get_Position()" },
    square = { "via.vector", "lengthSq(via.vec3)" },
}

local api = core.api(bindings)
local boss = core.enum("app.EnemyDef.CATEGORY", "BOSS")
local combat = core.enum("app.EnemyDef.AI_TARGET_STATE_CATEGORY", "COMBAT")
local player = core.enum("app.TARGET_ACCESS_KEY.CATEGORY", "PLAYER")
local palico = core.enum("app.TARGET_ACCESS_KEY.CATEGORY", "OTOMO")
local npc = core.enum("app.TARGET_ACCESS_KEY.CATEGORY", "NPC")
local limit = 100 * 100 -- EmParamCommon.Combat.DamageHateDistanceLimit

local function memberKey(category, index)
    if category == npc then
        local manager = sdk.get_managed_singleton("app.NpcManager")
        local partners = manager and manager:call(api.partners)
        local member = partners and partners:call(api.quest, index)
        local holder = member and member:call(api.npcContext)
        return holder and static.npcKey:call(nil, holder)
    end

    local key = ValueType.new(keyType)
    key:set_field("Category", category)
    key:set_field("UniqueIndex", index)
    return key
end

local function character(key, damage)
    local category = key:get_field("Category")
    if category == player or category == npc and damage then
        return static.player:call(nil, key)
    elseif category == npc then
        return static.npc:call(nil, key, false)
    elseif category == palico then
        local info = static.palico:call(nil, key)
        if info and info:call(api.valid) then
            return info:call(api.character)
        end
    end
end

local function distance(holder, key, damage)
    local actor = key and character(key, damage)
    local object = actor and actor:call(api.object)
    local transform = object and object:call(api.transform)
    local pos = transform and transform:call(api.position)
    if not pos or not damage and pos.x == 0 and pos.y == 0 and pos.z == 0 then
        return
    end

    local origin = holder:call(api.origin)
    return static.square:call(nil, Vector3f.new(origin.x - pos.x, origin.y - pos.y, origin.z - pos.z))
end

-- 0x5501560 visits hunter and Palico slots directly. NPC slots use quest membership.
local function outsideGroup(holder, group, category)
    local array = group:get_field("_Array")
    local found = false

    for i = 0, arrays.length(array) - 1 do
        local state = arrays.entry(array, i)
        if state and state:call(api.fighting, combat) then
            local d = distance(holder, memberKey(category, i))
            if d then
                if d < limit then
                    return false
                end

                found = true
            end
        end
    end

    if found then
        return true
    end
end

local function owned(item)
    if not item or actors[item.actor] ~= item or not item.allowed(item.holder) then
        return
    end

    local em = item.holder:call(api.em)
    if core.same(em, item.em) and core.same(em:get_field("Combat"), item.combat) then
        return item.holder
    end
end

-- 0x6b4312 reaches RETURN_CENTER at equality. The two hate gates use strict greater-than.
local function outside(item)
    local holder = owned(item)
    if not holder or not item.combat:call(api.enabled) then
        return false
    end

    local list = item.combat:call(api.targets)
    if not list then
        return false
    end

    local hunters = outsideGroup(holder, list:get_field("_DataEveryPl"), player)
    if hunters == false then
        return false
    end

    local cats = outsideGroup(holder, list:get_field("_DataEveryOt"), palico)
    if cats == false then
        return false
    end

    local partners = outsideGroup(holder, list:get_field("_DataEveryNpc"), npc)
    return partners ~= false and (hunters or cats or partners) == true
end

local function block(args, damage)
    if not next(actors) then
        return
    end

    local updater = sdk.to_managed_object(args[2])
    local holder = updater and updater:call(api.holder)
    local item = holder and byHolder[holder:get_address()]
    if not owned(item) then
        return
    end

    local key

    if damage then
        local event = sdk.to_managed_object(args[3])
        key = event and event:get_field("Target")
    else
        local state = sdk.to_managed_object(args[3])
        if not state or not state:call(api.fighting, combat) then
            return
        end

        key = sdk.to_valuetype(args[4], "app.TARGET_ACCESS_KEY")
    end

    local d = distance(holder, key, damage)
    if d and d > limit then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

function range.prepare()
    if installed then
        return true
    end

    for key in pairs(bindings) do
        assert(api[key], "Missing combat range method " .. key)
    end

    keyType = assert(sdk.find_type_definition("app.TARGET_ACCESS_KEY"))
    assert(boss and combat and player and palico and npc)

    for _, key in ipairs({ "player", "palico", "npc", "npcKey", "square" }) do
        static[key] = sdk.find_type_definition(bindings[key][1]):get_method(api[key])
    end

    core.shared_pre(bindings.initial[1], api.initial, function(args) return block(args, false) end)
    core.shared_pre(bindings.damage[1], api.damage, function(args) return block(args, true) end)

    -- The only base game call to isOutAreaAll is the RETURN_CENTER branch at 0x5cc88d0.
    sdk.hook(sdk.find_type_definition(bindings.outside[1]):get_method(api.outside), function(args)
        local item = byCombat[sdk.to_int64(args[2])]
        if item then
            thread.get_hook_storage().item = item
        end
    end, function(value)

        local item = thread.get_hook_storage().item
        if item and sdk.to_int64(value) & 0xff == 0 and core.guard("Enemy combat range", outside, item) then
            return sdk.to_ptr(1)
        end

        return value
    end)

    installed = true
    return true
end

function range.bind(actor, holder, allowed)
    local em = holder and holder:call(api.em)
    local module = em and em:get_field("Combat")
    if not installed or not actor or not module or em:call(api.category) ~= boss or type(allowed) ~= "function" then
        return nil, "Invalid combat range owner"
    end

    local h, c = holder:get_address(), module:get_address()
    if actors[actor] or byHolder[h] or byCombat[c] then
        return nil, "Combat range owner already bound"
    end

    local item = { actor = actor, holder = holder, em = em, combat = module, allowed = allowed, h = h, c = c }
    actors[actor], byHolder[h], byCombat[c] = item, item, item
    return true
end

function range.unbind(actor)
    local item = actors[actor]
    if item then
        actors[actor], byHolder[item.h], byCombat[item.c] = nil, nil, nil
    end

    return true
end

return range
