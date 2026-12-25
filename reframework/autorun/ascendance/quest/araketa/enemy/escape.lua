local core = require("ascendance.core")
local partner = require("ascendance.enemy.partner_response")
local escape = {}

local bindings = {
    object = { "via.Component", "get_GameObject()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    valid = { "via.Component", "get_Valid()" },
    activate = { "app.ColliderSwitcher", "activateSensor(System.UInt32, System.Nullable`1<System.Boolean>)" },
    deactivate = { "app.ColliderSwitcher", "deactivateSensor(System.UInt32)" },
    sensor = { "app.HunterCharacter", "evSeonsorHit_PassiveHitProcess(app.SensorHitInfo)" },
    sender = { "app.SensorHitInfo", "get_PutObj()" },
    receiver = { "app.SensorHitInfo", "get_GetObj()" },
    data = { "app.SensorHitInfo", "get_UserData()" },
    kind = { "app.col_user_data.SensorParamEm", "get_Type()" },
    index = { "via.physics.RequestSetColliderUserData", "get_RequestSetIndex()" },
    master = { "app.HunterCharacter", "get_IsMaster()" },
    ready = { "app.HunterCharacter", "doUpdateBegin()" },
    sheathe = { "app.Wp03Action.cIaiWpOff", "doUpdate()" },
    hunter = { "app.Wp03Action.cIaiWpOff", "get_Chara()" },
    local_player = { "app.PlayerManager", "getMasterPlayer()" },
    character = { "app.cPlayerManageInfo", "get_Character()" },
    context = { "app.CharacterBase", "get_CharaContext()" },
    field = { "app.cCharacterContext", "get_FieldAreaInfo()" },
    frame = { "via.Application", "get_FrameCount()" },
    condition = { "app.HunterUtil",
        "isEscapeDashCondition(via.vec3, via.vec3, app.cFieldAreaInfo, app.cEnemyManageInfo, System.Boolean)" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    flag = { "app.cEnemyContext", "checkFlagBit(app.EnemyDef.FLAG_BIT)" },
    browser = { "app.cEnemyContext", "get_Browser()" },
    action = { "app.EnemyCharacter", "getActionFromID(ace.ACTION_ID)" },
    area = { "app.cEmModuleArea", "get_TargetAreaNo()" },
    catalog = { "app.PlayerManager", "get_Catalog()" },
    param = { "app.cPlayerCatalogHolder", "get_GlobalParam()" },
    range = { "app.user_data.PlayerGlobalParam", "get_EscapeDashCheckDist()" },
    large = { "app.user_data.PlayerGlobalParam", "get_EscapeDashCheckDist_L()" },
    size = { "app.EnemyUtil", "isSuperLargeSize(app.cEnemyContextHolder)" },
    transform = { "via.GameObject", "get_Transform()" },
    position = { "via.Transform", "get_Position()" },
    length = { "via.vector", "length(via.vec3)" },
}

local API = core.api(bindings)
local boss = core.enum("app.EnemyDef.CATEGORY", "BOSS")
local started = core.enum("app.EnemyDef.FLAG_BIT", "DONE_CHARA_START_END")
local sensors = { 201, 202 }
local disable, always = 1, 2
local hooks, byObject, byInfo, bound = {}, {}, {}, {}
local switcherType, optional, vector, size, length, frame
local player

local function owns(state)
    local row = state.row
    return bound[row] == state and row.owns(row.character)
end

local function flags(hunter)
    if not hunter or not hunter:call(API.master) then
        return
    end

    local address = hunter:get_address()
    local arm = hunter:get_field("_ArmIk"):get_address()
    local weapon = hunter:get_field("_HunterWeaponFlag"):get_address()
    if not player or player.address ~= address or player.arm ~= arm or player.weapon ~= weapon then
        player = { address = address, arm = arm, weapon = weapon, active = 0, keep = 0 }
    end

    return player
end

-- Hunter flags 406 and 407 use group 2. The Iai flag uses weapon group 5 (beta 0x160d561 and 0x166b272).
local function ready(args)
    if player and player.address == sdk.to_int64(args[2]) then
        player.keep = 0
    end
end

-- doLateUpdateEnd advances all 16 weapon groups at 0x87245ad. Nothing reads the Iai flag before the next frame.
local function settle()
    if player.late and player.late ~= frame:call(nil) then
        player.iai, player.hold, player.late = player.hold, nil, nil
    end
end

local function finishHunter(arm)
    if player and player.arm == arm then
        player.active = player.active & player.keep
        settle()

        if player.iai then
            player.late = frame:call(nil)
        end
    end
end

local function sheathe(args)
    local action = sdk.to_managed_object(args[2])
    local state = flags(action:call(API.hunter))
    if state then
        settle()
        state.iai, state.hold = true, true
    end
end

local function sensor(args)
    local info = sdk.to_managed_object(args[3])
    local sender = info and info:call(API.sender)
    local state = sender and byObject[sender:get_address()]
    if not state or not owns(state) then
        return
    end

    local data = info:call(API.data)
    if not data or not data:get_type_definition():is_a("app.col_user_data.SensorParamEm") then
        return
    end

    local kind = data:call(API.kind)
    local index = data:call(API.index)
    local bit = kind == 9 and index == 3 and disable or kind == 10 and index == 4 and always
    local hunter = bit and sdk.to_managed_object(args[2])
    if hunter and core.same(hunter:call(API.object), info:call(API.receiver)) then
        local target = flags(hunter)
        if target then
            target.active = target.active | bit
            target.keep = target.keep | bit
        end
    end
end

-- The base game omitted HunterCharacter from isEscapeDashCondition.
-- Both callers (0xa07d570 and 0xa0ab10d) pass the hunter's own field area information.
local function mine(area)
    local info = sdk.get_managed_singleton("app.PlayerManager"):call(API.local_player)
    local hunter = info and info:call(API.character)
    if not hunter or hunter:get_address() ~= player.address then
        return false
    end

    local field = hunter:call(API.context):call(API.field)
    return field and field:get_address() == sdk.to_int64(area)
end

local function in_range(row, em, origin, area)
    local pos = row.character:call(API.object):call(API.transform):call(API.position)

    local source = Vector3f.new(sdk.get_native_field(origin, vector, "x"), sdk.get_native_field(origin, vector, "y"),
        sdk.get_native_field(origin, vector, "z"))
    local manager = sdk.get_managed_singleton("app.PlayerManager")
    local param = manager:call(API.catalog):call(API.param)
    local distance = param:call(size:call(nil, row.holder) and API.large or API.range)
    if length:call(nil, pos - source) <= distance then
        return true
    end

    local target = em:get_field("Area"):call(API.area)
    if target >= 0 and target < 64 then
        local field = sdk.to_managed_object(area)
        return field and field:get_type_definition():is_a("app.cFieldAreaInfo")
            and field:get_field("_MergedAreaBit_EnemyCombatArea"):get_field("_Value") & (1 << target) ~= 0
    end

    return false
end

local function decision(state, args)
    if not owns(state) then
        return
    end

    local row = state.row
    local em = row.holder:call(API.em)
    if em:get_field("Basic"):get_field("Category") ~= boss then
        return
    end

    settle()

    if player.iai then
        return 0
    end

    if sdk.to_int64(args[6]) & 0xff ~= 0 or player.active == 0 or not em:call(API.flag, started) then
        return
    end

    local browser = em:call(API.browser)
    local current = row.character:call(API.action, browser:get_field("_CurrentActionID"))
    if current and row.escapeDash(row, current) and in_range(row, em, args[2], args[4]) then
        return player.active & always ~= 0 and 1 or 0
    end
end

local function before_condition(args)
    local state = player and byInfo[sdk.to_int64(args[5])]
    if state and mine(args[4]) then
        thread.get_hook_storage().override = decision(state, args)
    end
end

local function after_condition(value)
    local override = thread.get_hook_storage().override
    return override and sdk.to_ptr(override) or value
end

local function method(key)
    return sdk.find_type_definition(bindings[key][1]):get_method(API[key])
end

local function install()
    for key in pairs(bindings) do
        assert(API[key], "missing Araketa escape binding " .. key)
    end

    assert(thread.get_hook_storage and ValueType.new and sdk.get_native_field and started and boss)
    switcherType = assert(sdk.typeof("app.ColliderSwitcher"))
    vector = assert(sdk.find_type_definition("via.vec3"))
    size, length, frame = method("size"), method("length"), method("frame")
    optional = ValueType.new(assert(sdk.find_type_definition("System.Nullable`1<System.Boolean>")))
    optional:set_field("_HasValue", false)
    optional:set_field("_Value", false)

    local function hook(key, before, after)
        if not hooks[key] then
            sdk.hook(method(key), function(args)
                if next(bound) then
                    core.guard("Araketa escape " .. key, before, args)
                end
            end, after)

            hooks[key] = true
        end
    end

    hook("ready", ready)

    if not hooks.arm then
        hooks.arm = assert(partner.beforeGroup2(finishHunter))
    end

    hook("sheathe", sheathe)
    hook("sensor", sensor)
    hook("condition", before_condition, after_condition)
end

function escape.prepare()
    local ok, reason = pcall(install)
    if not ok then
        return nil, reason
    end

    return true
end

function escape.bind(row)
    if not switcherType or not row.escapeDash or not row.character or not row.owns(row.character) then
        return nil, "unowned Araketa escape sensor"
    end

    local object = row.character:call(API.object)
    local switcher = object and object:call(API.component, switcherType)
    if not switcher then
        return nil, "missing Araketa collider switcher"
    end

    local key, info = object:get_address(), row.info:get_address()
    if bound[row] and byObject[key] == bound[row] and byInfo[info] == bound[row] then
        return true
    end

    if bound[row] or byObject[key] or byInfo[info] then
        return nil, "Araketa sensor already bound"
    end

    local state = { row = row, object = key, info = info, switcher = switcher, active = 0, keep = 0 }
    bound[row], byObject[key], byInfo[info] = state, state, state
    return true
end

function escape.request(row, flag)
    local state = bound[row]
    if not state or flag ~= 0 and flag ~= 1 then
        return false
    end

    local bit = 1 << flag
    state.active = state.active | bit
    state.keep = state.keep | bit
    return true
end

function escape.update(row)
    local state = bound[row]
    if not state or not owns(state) then
        return false
    end

    for i, id in ipairs(sensors) do
        if state.active & (1 << (i - 1)) ~= 0 then
            state.switcher:call(API.activate, id, optional)
        else
            state.switcher:call(API.deactivate, id)
        end
    end

    return true
end

function escape.finish(row)
    local state = bound[row]
    if state then
        state.active, state.keep = state.active & state.keep, 0
    end

    return true
end

function escape.unbind(row)
    local state = bound[row]
    if not state then
        return true
    end

    bound[row], byObject[state.object], byInfo[state.info] = nil, nil, nil

    if not next(bound) then
        player = nil
    end

    if state.switcher:call(API.valid) then
        for _, id in ipairs(sensors) do
            state.switcher:call(API.deactivate, id)
        end
    end

    return true
end

return escape
