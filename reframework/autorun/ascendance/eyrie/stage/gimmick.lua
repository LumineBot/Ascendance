local core = require("ascendance.core")
local refs = require("ascendance.eyrie.refs")
local data = require("ascendance.eyrie.data.eyrie").gimmick
local gimmick = {}

local API = core.api {
    manager = { "app.VariousDataManager", "get_Setting()" },
    catalog = { "app.GimmickManager", "get_Catalog()" },
    count = { "app.user_data.GimmickList", "get_DataCount()" },
    row = { "app.user_data.GimmickList", "getData(System.Int32)" },
    source = { "app.user_data.GimmickList.cData", "get_Prefab()" },
    prefab = { "app.cGimmickCatalogHolder", "getPrefab(app.GimmickDef.ID)" },
    set = { "app.cGimmickCatalogHolder", "setPrefab(app.GimmickDef.ID, via.Prefab, System.Boolean, System.Boolean, System.Single, ace.GimmickDef.BASE_STATE, System.Boolean, System.Boolean, System.Boolean, System.Single, System.Boolean)" },
    current = { "app.MasterFieldManager", "get_CurrentStage()" },
    gm_id = { "app.GimmickBaseApp", "get_ID()" },
    context = { "app.GimmickBaseApp", "get_GimmickContext()" },
    base = { "app.cGimmickContext", "get_BaseParam()" },
    phase = { "ace.cGimmickBaseParam", "get_BaseState()" },
    change = { "app.Gm001_015", "doChangeState(ace.GimmickDef.BASE_STATE)" },
    force = { "app.Gm001_015", "onForceChangeState(ace.GimmickDef.BASE_STATE, app.GimmickDef.FORCE_CHANGE_STATE_TYPE)" },
    present = { "via.Component", "get_Valid()" },
    material = { "app.GimmickBaseApp", "setMaterialParam(System.UInt32, System.Single, System.Nullable`1<System.UInt32>, via.GameObject)" },
    sensor = { "app.HunterCharacter", "evSeonsorHit_PassiveHitPreProcess(app.SensorHitInfo)" },
    param = { "app.SensorHitInfo", "get_UserData()" },
    owner = { "app.col_user_data.SensorParamGm", "get_OwnerGimmickID()" },
    object = { "app.SensorHitInfo", "get_PutObj()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    info = { "app.HunterCharacter", "get_HunterInfoHolder()" },
    ammo = { "app.HunterCharacter.cHunterInfoHolder", "get_SupportAmmoHitInfo()" },
    seen = { "app.HunterCharacter.cSupportAmmoHitInfo", "checkSameSupportShell(ace.ShellBase)" },
    master = { "app.HunterCharacter", "get_IsMaster()" },
    user = { "app.HunterCharacter", "get_IsUserControl()" },
    status = { "app.HunterCharacter", "get_HunterStatus()" },
    buff = { "app.cHunterStatus", "get_ItemBuff()" },
    timer = { "app.cHunterItemBuff", "get_KijinPowder_Timer()" },
    apply = { "app.cHunterItemBuff", "activateItemBuff(app.HunterDef.ITEM_BUFF_TYPE, System.Single, System.Single)" },
    effect = { "app.HunterCharacter", "get_HunterEffect()" },
    play = { "app.cHunterEffect", "playBodyEffect(app.EffectID_Common.ID, app.cEffectOverwriteParams)" },
    setup = { "app.cEm5216Extend", "onExtensionSetup()" },
    update = { "app.cEm5216Extend", "doUpdateEnd()" },
    state = { "app.cEm5216Extend", "get_State()" },
    enable = { "app.cEmModuleCollect", "enableCollect()" },
    disable = { "app.cEmModuleCollect", "disableCollect()" },
    flag = { "app.cEnemyContext", "onFlagBit(app.EnemyDef.FLAG_BIT)" },
    clear = { "app.cEnemyContext", "offFlagBit(app.EnemyDef.FLAG_BIT)" },
    collect = { "app.cEmModuleCollect.mcInteract", "onInteractButtonSuccess()" },
    slinger = { "app.cEmModuleCollect.mcInteract", "onInteractSlingerReturn()" },
    net = { "app.cEmModuleCaptureNet", "notifyCaptureNetHit()" },
    extend_context = { "app.cEnemyExtendBase", "get_Context()" },
    collect_context = { "app.mcEmModuleUpdaterBase", "get_Context()" },
    net_context = { "app.cEmModuleCaptureNet", "getContext()" },
    enemy = { "app.cEnemyContextHolder", "get_Em()" },
    id = { "app.cEnemyContext", "get_EmID()" },
    character = { "app.cEnemyExtendBase", "get_Character()" },
    valid = { "app.EnemyCharacter", "get_ValidGameObject()" },
    interact = { "app.EnemyCharacter", "get_InteractManager()" },
    controller = { "app.cEnemyInteractManager", "get_InteractController()" },
    type = { "app.InteractController", "get_AmmoType()" },
    set_count = { "app.InteractController", "setItemNum(System.Int32)" },
    go = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    joint = { "via.Transform", "getJointByName(System.String)" },
    delta = { "via.Component", "get_DeltaTime()" },
    key = { "app.TargetAccessKeyUtil", "makeTargetAccessKey(app.CharacterBase)" },
    init = { "app.cEmModuleControlGm.cDropRewardRequestInfo", ".ctor()" },
    set_type = { "app.cEmModuleControlGm.cDropRewardRequestInfo", "set_Type(app.cEmModuleControlGm.DROP_REWARD_REQUEST_TYPE)" },
    set_key = { "app.cEmModuleControlGm.cDropRewardRequestInfo", "set_This(app.TARGET_ACCESS_KEY)" },
    set_owner = { "app.cEmModuleControlGm.cDropRewardRequestInfo", "set_Chara(app.EnemyCharacter)" },
    set_table = { "app.cEmModuleControlGm.cDropRewardRequestInfo", "set_TableIndex(System.Int32)" },
    set_joint = { "app.cEmModuleControlGm.cDropRewardRequestInfo", "set_CreateJoint(via.Joint)" },
    use_velocity = { "app.cEmModuleControlGm.cDropRewardRequestInfo", "set_IsStartSpeed(System.Boolean)" },
    set_velocity = { "app.cEmModuleControlGm.cDropRewardRequestInfo", "set_StartSpeed(via.vec3)" },
    drop = { "app.cEmModuleControlGm", "requestDropReward(app.cEmModuleControlGm.cDropRewardRequestInfo)" },
}

local STAGE = core.enum("app.FieldDef.STAGE", "ST405")
local FLOWER = core.enum("app.GimmickDef.ID", "GM001_015_01")
local ENABLE = core.enum("ace.GimmickDef.BASE_STATE", "ENABLE")
local DISABLE = core.enum("ace.GimmickDef.BASE_STATE", "DISABLE")
local TO_ENABLE = core.enum("ace.GimmickDef.BASE_STATE", "TO_ENABLE")
local TO_DISABLE = core.enum("ace.GimmickDef.BASE_STATE", "TO_DISABLE")
local BUFF = core.enum("app.HunterDef.ITEM_BUFF_TYPE", "KIJIN_POWDER")
local EFFECT = core.enum("app.EffectID_Common.ID", "PL_BUF_ATTACK_UP")
local SUCCESS = core.enum("app.Hit.RESULT", "SUCCESS")
local DRAGON = core.enum("app.HunterDef.SLINGER_AMMO_TYPE", "DRAGON")
local UNIQUE = core.enum("app.cEmModuleControlGm.DROP_REWARD_REQUEST_TYPE", "UNIQUE")
local GROUND = core.enum("app.cEm5216Extend.STATE", "GOUNRD")
local NO_SLINGER_DAMAGE = core.enum("app.EnemyDef.FLAG_BIT", "DISABLE_CATCH_SLINGER_DAMAGE")
local FRAME_SECONDS = 0.01666666753590107 -- beta 0x7a0b5b
local ROOT = "Ascendance/Skybound/Gimmick/"
local state

local fields = {
    "_IsFixInstantiate",
    "_IsNetActive",
    "_InstantiateRange",
    "_DefalutState",
    "_IsSetSync",
    "_IsLateJoinSetSync",
    "_IsResident",
    "_InstantiateRangeLowMode",
    "_IsFadeView",
}

local function hold(value)
    return refs.hold(state, value)
end

local function prepare()
    state.settings = hold(sdk.get_managed_singleton("app.VariousDataManager"):call(API.manager))
    state.catalog = hold(sdk.get_managed_singleton("app.GimmickManager"):call(API.catalog))
    local list = hold(sdk.create_userdata("app.user_data.GimmickList", ROOT .. "catalog.user"))
    assert(list:call(API.count) == #data.slots)

    for _, name in ipairs({ "GimmickBasicData", "GimmickControlData", "GimmickTextData", "GimmickRewardData" }) do
        local key = name == "GimmickRewardData" and "_GimmickRewardSettingData" or "_" .. name
        local value = hold(sdk.create_userdata("app.user_data." .. name, ROOT .. name .. ".user"))
        state.tables[key] = { old = hold(state.settings:get_field(key)), new = value }
        state.settings:set_field(key, value)
        assert(core.same(state.settings:get_field(key), value))
    end

    for i, id in ipairs(data.slots) do
        local row = list:call(API.row, i - 1)
        local old = { hold(state.catalog:call(API.prefab, id)) }
        local new = { hold(row:call(API.source)) }

        for j, key in ipairs(fields) do
            old[j + 1] = refs.entry(state.catalog:get_field(key), id)
            new[j + 1] = row:get_field(key)
            assert(old[j + 1] ~= nil and new[j + 1] ~= nil)
        end

        state.entries[id] = { old = old, new = new }
        state.catalog:call(API.set, id, table.unpack(new))
        assert(core.same(state.catalog:call(API.prefab, id), new[1]))
    end
end

local function restore(id, entry)
    if core.same(state.catalog:call(API.prefab, id), entry.new[1]) then
        state.catalog:call(API.set, id, table.unpack(entry.old))
    end
end

local function release(key, swap)
    if core.same(state.settings:get_field(key), swap.new) then
        state.settings:set_field(key, swap.old)
    end
end

function gimmick.prepare(on)
    if state then
        for id, entry in pairs(state.entries) do
            core.guard("Eyrie gimmick", restore, id, entry)
        end

        for key, swap in pairs(state.tables) do
            core.guard("Eyrie gimmick data", release, key, swap)
        end

        for _, flower in pairs(state.flowers) do
            flower.plant:release()
        end

        refs.release(state)

        state = nil
    end

    if on then
        state = { refs = {}, entries = {}, tables = {}, crabs = {}, flowers = {} }
        prepare()
    end

    return true
end

-- Gm001_021.cRottenParamController (beta 0x497a30, 0x5fbb250).
local function fade(args, forced)
    local plant = sdk.to_managed_object(args[2])
    if plant:call(API.gm_id) ~= FLOWER or sdk.get_managed_singleton("app.MasterFieldManager"):call(API.current) ~= STAGE then
        return
    end

    local next_state = sdk.to_int64(args[3]) & 0xffffffff

    if forced then
        local old = plant:call(API.context):call(API.base):call(API.phase)
        if next_state == ENABLE and old ~= TO_ENABLE then
            next_state = TO_ENABLE
        elseif next_state == DISABLE and old ~= TO_DISABLE then
            next_state = TO_DISABLE
        else
            return
        end
    end

    if next_state ~= TO_ENABLE and next_state ~= TO_DISABLE then
        return
    end

    if not state.material then
        local slot = ValueType.new(sdk.find_type_definition("System.Nullable`1<System.UInt32>"))
        slot:set_field("_HasValue", true)
        slot:set_field("_Value", data.flower.material)
        state.material = slot
    end

    local key = plant:get_address()
    local flower = state.flowers[key] or { plant = plant:add_ref(), value = 0 }
    flower.from = flower.value
    flower.target = next_state == TO_DISABLE and 1 or 0
    flower.elapsed = 0
    state.flowers[key] = flower
end

function gimmick.update()
    if not state then
        return
    end

    for key, flower in pairs(state.flowers) do
        local plant = flower.plant
        if not plant:call(API.present) then
            plant:release()
            state.flowers[key] = nil
        elseif flower.elapsed < data.flower.time then
            local transform = plant:call(API.go):call(API.transform)
            flower.elapsed = flower.elapsed + transform:call(API.delta) * FRAME_SECONDS
            local t = math.min(flower.elapsed / data.flower.time, 1)
            flower.value = flower.from + (flower.target - flower.from) * t
            plant:call(API.material, data.flower.param, flower.value, state.material, nil)
        end
    end
end

local function pollen(stored)
    local hit = sdk.to_managed_object(stored.hit)
    local param = hit and hit:call(API.param)
    if not param or not param:get_type_definition():is_a("app.col_user_data.SensorParamGm") or param:call(API.owner) ~= FLOWER then
        return
    end

    local hunter = sdk.to_managed_object(stored.hunter)
    local manager = sdk.get_managed_singleton("app.MasterFieldManager")
    if not manager or manager:call(API.current) ~= STAGE or not hunter:call(API.master) or not hunter:call(API.user) then
        return
    end

    local source = hit:call(API.object)
    local shell = source and source:call(API.component, sdk.typeof("ace.ShellBase"))
    local ammo = shell and hunter:call(API.info):call(API.ammo)
    if not ammo or ammo:call(API.seen, shell) then
        return
    end

    -- GM_KIJIN and KIJIN_POWDER share the same maximum in calcCurrentAttackPower (beta 0x49cb1d).
    local buff = hunter:call(API.status):call(API.buff)
    if buff:call(API.timer) < data.duration then
        buff:call(API.apply, BUFF, 1.0, 1.0)
    end

    hunter:call(API.effect):call(API.play, EFFECT, nil)
end

local function setup_crab(extend)
    local holder = extend:call(API.extend_context)
    local params = data.helmcrabs[holder:call(API.enemy):call(API.id)]
    state.crabs[holder:get_address()] = params and { params = params }
end

local function active_crab(holder)
    local crab = holder and state.crabs[holder:get_address()]
    if crab and not crab.done and data.helmcrabs[holder:call(API.enemy):call(API.id)] == crab.params then
        local manager = sdk.get_managed_singleton("app.MasterFieldManager")
        if manager and manager:call(API.current) == STAGE then
            return crab
        end
    end
end

-- EM5012 onCollected and onCaptured (beta 0x6a21b10 and 0x6a21b80).
local function collect_crab(module, event)
    local holder = module:call(event == "net" and API.net_context or API.collect_context)
    local crab = active_crab(holder)
    if not crab then
        return
    end

    if event == "slinger" then
        crab.done = true
    elseif not crab.remaining then
        crab.remaining = event == "net" and 0 or crab.params.delay
    end
end

-- EM5012 dropReward (beta 0x6a21d80).
local function drop_pod(enemy, character, transform, speed)
    local control = assert(enemy:get_field("ControlGm"))
    local joint = assert(transform:call(API.joint, "root"))
    local key = sdk.find_type_definition("app.TargetAccessKeyUtil"):get_method(API.key):call(nil, character)
    local request = sdk.create_instance("app.cEmModuleControlGm.cDropRewardRequestInfo")
    request:call(API.init)
    request:call(API.set_type, UNIQUE)
    request:call(API.set_key, key)
    request:call(API.set_owner, character)
    request:call(API.set_table, 0)
    request:call(API.set_joint, joint)
    request:call(API.use_velocity, true)
    request:call(API.set_velocity, Vector3f.new(table.unpack(speed)))
    control:call(API.drop, request)
end

local function update_crab(extend)
    local holder = extend:call(API.extend_context)
    local crab = active_crab(holder)
    if not crab then
        return
    end

    -- Em5012Action.cEntrance enables collection when the crab surfaces (beta 0x5cce37f).
    local ground = extend:call(API.state) == GROUND
    if not crab.remaining and ground ~= crab.ground then
        local enemy = holder:call(API.enemy)
        enemy:get_field("Collect"):call(ground and API.enable or API.disable)
        enemy:call(ground and API.flag or API.clear, NO_SLINGER_DAMAGE)
        crab.ground = ground
    end

    if crab.ready and not crab.remaining then
        return
    end

    local character = extend:call(API.character)
    if not character or not character:call(API.valid) then
        return
    end

    -- InteractController.initializeSlinger reads the beta count override at 0x9bbe1d.
    if not crab.ready then
        local manager = character:call(API.interact)
        local controller = manager and manager:call(API.controller)
        if controller and controller:call(API.type) == DRAGON then
            controller:call(API.set_count, crab.params.count)
            crab.ready = true
        end
    end

    if crab.remaining then
        local transform = character:call(API.go):call(API.transform)
        crab.remaining = crab.remaining - transform:call(API.delta) * FRAME_SECONDS
        if crab.remaining <= 0 then
            crab.done = true
            drop_pod(holder:call(API.enemy), character, transform, crab.params.speed)
        end
    end
end

local function crab_hook(owner, event, callback)
    sdk.hook(sdk.find_type_definition(owner):get_method(API[event]), function(args)
        if state then
            core.guard("Eyrie Helmcrab", callback, sdk.to_managed_object(args[2]), event)
        end
    end)
end

function gimmick.install()
    local plant = sdk.find_type_definition("app.Gm001_015")

    for _, method in ipairs({ API.change, API.force }) do
        sdk.hook(plant:get_method(method), function(args)
            if state then
                core.guard("Eyrie Demonflower", fade, args, method == API.force)
            end
        end)
    end

    crab_hook("app.cEm5216Extend", "setup", setup_crab)
    crab_hook("app.cEm5216Extend", "update", update_crab)
    crab_hook("app.cEmModuleCollect.mcInteract", "collect", collect_crab)
    crab_hook("app.cEmModuleCollect.mcInteract", "slinger", collect_crab)
    crab_hook("app.cEmModuleCaptureNet", "net", collect_crab)

    -- notifyHitProc dispatches the passive hit only after SUCCESS (0x87dcf30).
    sdk.hook(sdk.find_type_definition("app.HunterCharacter"):get_method(API.sensor), function(args)
        if state then
            local stored = thread.get_hook_storage()
            stored.hunter, stored.hit = args[2], args[3]
        end
    end, function(ret)

        if state and sdk.to_int64(ret) & 0xffffffff == SUCCESS then
            local stored = thread.get_hook_storage()
            if stored.hit then
                core.guard("Eyrie Demonflower", pollen, stored)
            end
        end

        return ret
    end)
end

return gimmick
