local core = require("ascendance.core")
local ducking = {}

local bindings = {
    em = { "app.cEnemyContextHolder", "get_Em()" },
    live = { "app.EnemyCharacter", "get_ValidGameObject()" },
    object = { "via.Component", "get_GameObject()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    browser = { "app.cEnemyManageInfo", "get_Browser()" },
    valid = { "app.cEnemyBrowser", "get_IsCharacterValid()" },
    grouped = { "app.cEnemyBrowser", "get_IsGroupValid()" },
    index = { "app.cEnemyBrowser", "get_SquadUniqueIndex()" },
    dead = { "app.CorpsUtil", "checkDeadMemberCondition(app.cEnemyManageInfo)" },
    squad = { "app.EnemyManager", "findSquad_UniqueIndex(System.Int32)" },
    count = { "app.cEnemySquadManageInfo", "get_MemberCount()" },
    leader = { "app.cEnemySquadManageInfo", "get_Leader()" },
    container = { "soundlib.SoundManager.RequestInfo", "get_Container()" },
    emitter = { "soundlib.SoundManager.RequestInfo", "get_GameObjId()" },
    registered = { "soundlib.SoundManager.RequestInfo", "get_GameObjectRegistered()" },
    bypass = { "soundlib.SoundGameParameterManager", "get_BypassGameParameterInterpolationOnPlay()" },
    apply = { "soundlib.SoundGameParameterManager", "applyGameParameterApp(soundlib.SoundManager.RequestInfo)" },
    state = { "soundlib.SoundGameParameterManager",
        "setRtpcValue(System.UInt64, System.UInt32, System.Single, System.Boolean, System.Single, System.Boolean)" },
}

local api = core.api(bindings)
local boss = core.enum("app.EnemyDef.ROLE_ID", "BOSS")
local owners, slots = {}, {}
local container_type, dead, installed

-- Em0167_Ducking_GameParameterAppData action GUIDs resolved against the beta action list.
local actions = {}

for _, range in ipairs({
    { 0, 16 }, { 22, 71 }, { 74, 74 }, { 77, 81 }, { 83, 88 }, { 90, 116 }, { 119, 124 },
    { 139, 142 }, { 144, 150 }, { 152, 154 }, { 159, 174 }, { 194, 202 }, { 204, 253 },
}) do

    for i = range[1], range[2] do
        actions[i] = true
    end
end

local function send(slot, manager, request)
    local row = slot.actor
    if not row.owns(row.character) or not row.character:call(api.live) then
        return
    end

    local object = row.character:call(api.object)
    local container = object and object:call(api.component, container_type)
    if not container or container:get_address() ~= slot.key then
        return
    end

    local emitter = request:call(api.emitter)
    if not emitter or emitter == 0 or emitter == -1 then
        return
    end

    local value = 0

    if row.role ~= boss and not slot.leader then
        local em = row.holder:call(api.em)
        local id = em:get_field("ActionArgument"):get_field("ID")
        if actions[id:get_field("_Index")] then
            value = slot.count
        end
    end

    -- SetOnce on all joints, immediately before postEvent (base 0x584ba89, 0x960bd2b).
    local bypass = manager:call(api.bypass) and request:call(api.registered)
    manager:call(api.state, emitter, 3743808165, value, false, 0.0, bypass)
end

local function apply(args)
    if not next(owners) then
        return
    end

    local request = sdk.to_managed_object(args[3])
    local container = request and request:call(api.container)
    local slot = container and owners[container:get_address()]
    if slot then
        local ok, reason = pcall(send, slot, sdk.to_managed_object(args[2]), request)
        if not ok then
            slot.actor.services.ai.fail(slot.actor, reason)
        end
    end
end

function ducking.prepare()
    if installed then
        return true
    end

    for key in pairs(bindings) do
        assert(api[key], "Missing Araketa sound binding " .. key)
    end

    container_type = sdk.typeof("app.SoundEnemyContainer")
    dead = sdk.find_type_definition(bindings.dead[1]):get_method(api.dead)
    assert(container_type and dead and boss, "Araketa sound types unavailable")
    core.shared_pre(bindings.apply[1], api.apply, apply)
    installed = true
    return true
end

function ducking.bind(row)
    local object = installed and row.owns(row.character) and row.character:call(api.live) and row.character:call(api.object)
    local container = object and object:call(api.component, container_type)
    local key = container and container:get_address()
    if not key or owners[key] or slots[row] then
        return nil, "Araketa sound container unavailable"
    end

    local slot = { actor = row, key = key, count = 0 }
    owners[key], slots[row] = slot, slot
    return true
end

-- The beta retains the last sample when its group or character goes away (0x3eecc0).
function ducking.update(row)
    local slot = slots[row]
    if slot and row.owns(row.character) then
        local browser = row.info:call(api.browser)
        if browser and browser:call(api.valid) and browser:call(api.grouped) and not dead:call(nil, row.info) then
            local squad = row.herd.manager:call(api.squad, browser:call(api.index))
            if squad then
                slot.count = squad:call(api.count)
                slot.leader = core.same(squad:call(api.leader), row.info)
            end
        end
    end
end

function ducking.retire(row)
    local slot = slots[row]
    if slot then
        owners[slot.key], slots[row] = nil, nil
    end
end

return ducking
