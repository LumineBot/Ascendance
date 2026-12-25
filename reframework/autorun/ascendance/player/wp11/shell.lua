local core = require("ascendance.core")
local shell = require("ascendance.player.wpcommon.shell")
local ranged = require("ascendance.player.wpcommon.ranged_shells")
local arrows = {}

local API = core.api {
    setup = { "app.mcShellPlWp11Arrow", "onSetup()" },
    attach = { "app.mcShellPlWp11ArrowTsugiyaAttach", "onSetup()" },
    parent = { "ace.ShellBase", "get_ParentShell()" },
    start = { "app.mcShellPlWp11Arrow", "onStart()" },
    step = { "app.mcShellPlWp11Arrow", "update(System.Single)" },
    finish = { "app.mcShellPlWp11Arrow", "onDestroy()" },
    before = { "app.mcShellPlWp11Arrow", "evAtkPreProcess(app.HitInfo)" },
    after = { "app.mcShellPlWp11Arrow", "evAtkPostProcess(app.HitInfo)" },
    handling = { "app.mcShellPlWp11Arrow", "getWp11(System.Boolean)" },
    kind = { "app.mcShellPlWp11Arrow", "get_ArrowType()" },
    set_kind = { "app.mcShellPlWp11Arrow", "set_ArrowType(app.Wp11Def.ARROW_TYPE)" },
    hit = { "app.cHunterWp11Handling", "doOnHit_AttackPre(app.HitInfo, System.Boolean, System.Boolean)" },
    source = { "app.HitInfo", "get_AttackOwner()" },
    level = { "app.mcShellPlWp11Arrow", "get_ArrowLv()" },
    bottle = { "app.mcShellPlWp11Arrow", "get_BottleType()" },
    home = { "app.mcShellPlWp11Arrow", "setTsugiyaHoming(app.mcShellPlWp11ArrowTsugiyaAttach.cAttachInfo, System.Boolean)" },
    piercing = { "app.mcShellPlWp11Arrow", "get_IsPenetrateHoming()" },
    homing = { "app.user_data.Wp11ActionParam", "getTsugiyaHitParam(app.Wp11Def.ARROW_TYPE)" },
    refresh = { "app.HitController", "refreshHitID(System.UInt32, app.Hit.HIT_ID_GROUP, System.UInt32)" },
    create = { "app.mcShellCallChildShell",
        "createCustomChildShell(ace.cShellShootingInfoBase, app.AppShellDef.CUSTOM_INDEX)" },
    pass = { "app.mcShellCallChildShell", "setMarkedValue(System.Single)" },
    passing = { "ace.mcShellCallChildShellBase", "get_PassingInfo()" },
    normal = { "app.cShellPassingInfo", "get_HitTerrainNormal()" },
    shell = { "ace.mcShellBase", "get_Shell()" },
    destroying = { "ace.ShellBase", "isRequestDestroy()" },
    object = { "via.Component", "get_GameObject()" },
    delta = { "via.Component", "get_DeltaTime()" },
    front = { "via.Transform", "get_AxisZ()" },
    rotation = { "via.Transform", "get_Rotation()" },
    cast = { "app.mcShellColHit", "castRayToStockResult(via.vec3, via.vec3, via.vec3)" },
    speed = { "app.mcShellMove", "setMoveSpeedRate(System.Single)" },
    base_speed = { "ace.cShellminiParamMoveCommon", "get_MoveSpeed()" },
    start_quat = { "ace.mcShellMoveBase", "get_StartQuat()" },
    acceleration = { "app.cShellminiParamMoveAccel", "get_Acceleration()" },
    effect = { "app.mcShellCallEffect",
        "callShellExEffect(app.AppShellDef.EX_EFFECT_TYPE, via.vec3, via.Quaternion, app.cEffectOverwriteParams, System.Boolean, System.UInt32)" },
    common = { "app.mcShellCallEffect",
        "setCommonEffectExternParameter(app.AppShellDef.COMMON_EFFECT_TYPE, System.String, System.Single)" },
    extra = { "app.mcShellCallEffect",
        "setExEffectExternParameter(app.AppShellDef.EX_EFFECT_TYPE, System.String, System.Single)" },
    color = { "app.EffectUtil", "setHitmarkColor(via.effect.script.CreatedEffectContainer, System.Int32, System.Boolean)" },
    owner = { "app.HitInfo", "get_DamageOwner()" },
    body = { "app.HitInfo", "get_DamageObj()" },
    damage = { "app.HitInfo", "get_DamageData()" },
    attack = { "app.HitInfo", "get_AttackData()" },
    attacker = { "app.HitInfo", "getActualAttackOwner()" },
    layer = { "app.HitInfo", "get_CollisionLayer()" },
    pos = { "app.HitInfo", "get_Position()" },
    tag = { "via.GameObject", "get_TagValue()" },
    valid = { "via.GameObject", "get_Valid()" },
    find = { "app.EnemyManager", "findEnemy_UniqueIndex(System.Int32)" },
    enemy = { "app.cEnemyManageInfo", "get_Object()" },
    holder = { "app.cEnemyManageInfo", "get_Context()" },
    context = { "app.cEnemyContextHolder", "get_Em()" },
    ready = { "app.cEnemyContext", "checkFlagBit(app.EnemyDef.FLAG_BIT)" },
    id = { "app.cEnemyContext", "get_EmID()" },
    add_layer = { "app.HitController", "addCollisionLayer(app.CollisionFilter.LAYER)" },
    use_layer = { "ace.ColliderPool", "useLayer(System.Int32)" },
    receive = { "app.mcShellColHit", "evDamageProcess(app.HitInfo)" },
    message = { "app.HunterCharacter", "receiveGameMessage(ace.cGameMessage)" },
    result = { "app.game_message.cMsgParrySuccess", "get_State()" },
    sender = { "ace.cGameMessage", "get_SendGameObject()" },
    flag = { "app.HunterCharacter", "checkWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    state = { "app.cHunterWeaponHandlingBase", "get_ParryState()" },
    key = { "app.TargetAccessKeyUtil", "makeTargetAccessKey(via.GameObject)" },
}

local fuse, phoenix, offset, ground = 110, 111, 112, 113
local mini = core.enum("app.Wp11Def.ARROW_TYPE", "TSUGIYA_MINI")

-- doOnHit_AttackPre (0x5d36610) selects skill and hit effects by arrow type.
local hit_kind = {
    [fuse] = mini,
    [phoenix] = core.enum("app.Wp11Def.ARROW_TYPE", "GOSHA_RAPID"),
    [offset] = core.enum("app.Wp11Def.ARROW_TYPE", "MULTI_LOCKON_DERIVATION"),
    [ground] = mini,
}

local pierce = core.enum("app.Wp11Def.BOTTLE_TYPE", "PENETRATE")
local homing = core.enum("app.Wp11Def.CHARGE_LV", "HOMING")
local uncharged = core.enum("app.Wp11Def.CHARGE_LV", "NONE")
local hit = core.enum("app.HunterDef.PARRY_STATE", "HIT")
local success = core.enum("app.HunterDef.PARRY_STATE", "SUCCESS")
local recoil = core.enum("app.HunterDef.PARRY_STATE", "RECOIL")
local emote = core.enum("app.WeaponDef.CONTINUE_FLAG", "EXEMOTE00_SAVE_IMPACT_CONST_MESH")
local parry_layer = core.enum("app.CollisionFilter.LAYER", "ATTACK_PARRY_GET")
local ready = core.enum("app.EnemyDef.FLAG_BIT", "DONE_CONTEXT_SETUP_END")
local none = core.enum("app.Hit.HIT_ID_GROUP", "NONE")
local destroy = core.enum("ace.ShellDef.ShellDestroyRequestType", "OBJECT_HIT")
local color = sdk.find_type_definition("app.EffectUtil"):get_method(API.color)
local key = sdk.find_type_definition("app.TargetAccessKeyUtil"):get_method(API.key)
local active, children, guards, projectiles = {}, {}, {}, {}
local homing_param

local function setup(p, arrow)
    local kind = arrow:call(API.kind)
    if not hit_kind[kind] or not core.same(arrow:call(API.handling, false), p.handling) then
        return
    end

    local object = arrow:call(API.shell)
    local owner = object:call(API.object)

    local row = {
        source = owner:get_address(),
        arrow = arrow,
        kind = kind,
        object = object,
        transform = owner:call(core.API.object_transform),
        col = arrow:get_field("_ShellColHitComponent"),
        move = arrow:get_field("_ShellAccelComponent"),
        param = arrow:get_field("_ParamArrow"),
        child = arrow:get_field("_CallChildShellComponent"),
    }

    active[arrow:get_address()] = row
    projectiles[row.source] = row

    if kind == phoenix then
        row.rate = 1
        row.count = 0

        if row.move and arrow:call(API.level) == homing then
            local speed = row.move:get_field("_ParamMoveAccel"):call(API.base_speed)
            row.rate = row.param:get_field("_HomingSpecialShot_Speed") / speed
        end

        if row.child then
            children[row.child:get_address()] = row
        end
    elseif kind == ground and row.col then
        -- mcShellPlWp11ArrowParryGroundHit.onSetup, 0x6009ded
        row.handling = p.handling
        row.parries = {}
        guards[row.col:get_address()] = row
        row.col:get_field("_HitController"):call(API.add_layer, parry_layer)
        row.col:get_field("_ColliderPool"):call(API.use_layer, parry_layer)
    end
end

-- TsugiyaAttach.onSetup (0xbff7cbe) skips _TsugiyaAtkRate[level - 1] at level zero.
local function fuse_rate(arrow, rate)
    if arrow:get_field("_ChargeLv") ~= uncharged then
        return
    end

    local parent = arrow:call(API.shell):call(API.parent)
    local owner = parent and parent:call(API.object)
    local row = owner and projectiles[owner:get_address()]
    if row and row.kind == fuse and core.same(row.object, parent) then
        arrow:set_field("_AtkRate", rate)
    end
end

local function effect(row, index, point, em)
    local fx = row.arrow:get_field("_CallEffectComponent")
    if not fx then
        return
    end

    local rotation = row.transform:call(API.rotation)
    local handle = fx:call(API.effect, index, point, rotation, nil, false, 0)
    if handle and em then
        color:call(nil, handle, em, false)
    end
end

-- The base game's stock ray calls shellCastRay and also stores the impact.
local function terrain(col, pos, target)
    local hit = col:get_field("_IsHitTerrain")
    local object = col:get_field("_HitGameObject")
    local point = col:get_field("_HitTerrainPos")
    local normal = col:get_field("_HitTerrainNormal")

    if not col:call(API.cast, pos, target, Vector3f.new(0, 0, 0)) then
        return false
    end

    col:set_field("_IsHitTerrain", hit)
    col:set_field("_HitGameObject", object)
    col:set_field("_HitTerrainPos", point)
    col:set_field("_HitTerrainNormal", normal)
    return true
end

-- cWp11ArrowParryMiniParam..ctor and mcShellPlWp11ArrowParry.onStart, 0xdfd5e80 / 0x5ff9ab0
local function start(row)
    local pos = row.transform:call(core.API.transform_position)

    if row.kind == offset and row.move and row.col then
        -- Wp11ParryLv1–4 use the full launch rotation (mcShellMoveAccel.onSetup, 0xeee05a).
        local param = row.move:get_field("_ParamMoveAccel")
        row.move:set_field("_Acceleration", core.turned(row.move:call(API.start_quat), param:call(API.acceleration)))
        local target = pos + row.transform:call(API.front) * 3
        if not terrain(row.col, pos, target) then
            local speed = param:call(API.base_speed)
            shell.set_time(row.object, nil, 0.1)
            row.move:call(API.speed, 1 / (speed * math.max(0.1, row.object:call(API.delta) / 60)))
        end
    elseif row.kind == ground then
        local child = row.child or shell.component(row.object, "app.mcShellCallChildShell")
        local passing = child and child:call(API.passing)
        local air = passing and passing:get_type_definition():is_a("app.cShellPassingInfo")
            and not passing:call(API.normal):get_field("_HasValue")
        effect(row, air and 4 or 3, pos)
    end
end

-- mcShellPlWp11ArrowGoshaRapidAdditional.evAttackHitPreProcess, 0x5fefb50
local function before(row, info)
    local owner = info:call(API.owner)
    if row.object:call(API.destroying) or not owner or owner:call(API.tag) & 0x2490040 ~= 0 then
        return
    end

    row.count = row.count + 1
    if row.count == 1 and row.move then
        ranged.timing(row.arrow, row.move:get_field("_MovedDistance"), row.arrow:get_field("_CriticalBeginDist"),
            row.arrow:get_field("_CriticalEndDist"))
    end

    if row.arrow:call(API.bottle) ~= pierce or row.count >= 5 then
        shell.destroy(row.object, destroy)
    end
end

local function mark(row, point)
    if row.kind == ground then
        effect(row, 0, point, -1)
    else
        local pos = row.transform:call(core.API.transform_position)
        local front = row.transform:call(API.front)
        effect(row, 0, pos + front * (point - pos):dot(front), row.enemy)
    end

    row.marked = true
end

local function after(row, info)
    local body = info:call(API.body)
    if not body or body:call(API.tag) & 0x40000 == 0 then
        return
    end

    if row.kind == phoenix and row.move then
        row.timer = 0
        row.move:call(API.speed, row.rate * row.param:get_field("_SpecialShot_HitSlowSpeedRate"))
    end

    local damage = info:call(API.damage)
    if not damage or not damage:get_type_definition():is_a("app.cDamageParamEm") then
        return
    end

    local manager = sdk.get_managed_singleton("app.EnemyManager")
    local found = manager and manager:call(API.find, damage:get_field("UniqueIndex"))
    local holder = found and found:call(API.holder)
    local em = holder and holder:call(API.context)
    local object = found and found:call(API.enemy)
    if not em or not em:call(API.ready, ready) or not object or not object:call(API.valid) then
        return
    end

    row.contact = info:call(API.pos)

    if row.kind == phoenix then
        if not row.marked then
            mark(row, row.contact)
        end
    elseif row.kind == offset then
        row.enemy = em:call(API.id)
    end
end

-- mcShellPlWp11Arrow.updateEffectExtern (0xd28a60), tables 0xf7200f0 and 0xf720100.
local arrow_rates = { 0.0, 0.3, 0.6, 1.0 }
local burst_rates = { 0.0, 0.5, 1.0, 1.0 }

local function offset_effects(row)
    local fx = row.arrow:get_field("_CallEffectComponent")
    if not fx then
        return
    end

    local level = row.arrow:call(API.level)

    if row.kind == ground then
        local rate = burst_rates[level] or -1.0
        fx:call(API.extra, 3, "LvRate", rate)
        fx:call(API.extra, 4, "LvRate", rate)
        fx:call(API.common, 1, "LvRate", rate)
        fx:call(API.common, 2, "LvRate", rate)
    elseif arrow_rates[level] then
        fx:call(API.common, 1, "LvRate", arrow_rates[level])
        fx:call(API.common, 0, "LvRate", arrow_rates[level])
    end
end

local function step(row, dt)
    row.timer = row.timer + dt
    if row.timer > row.param:get_field("_SpecialShot_HitSlowTime") then
        row.move:call(API.speed, row.rate)
        row.timer = nil
    end
end

local function target_key(target)
    local id = key:call(nil, target)
    return id:get_field("Category") << 32 | (id:get_field("UniqueIndex") & 0xffffffff)
end

-- cHunterWp11Handling.registerParryShell / ParryShell_evHit_Damage, 0x5f53f90 / 0x79b6a90
local function damage(wp, row, info)
    local attack = info:call(API.attack)
    if not attack then
        return
    end

    local s = wp.state
    if s and s.name == "cBoostActionShot" and info:call(API.layer) == parry_layer
        and attack:get_type_definition():is_a("app.cAttackParamEm") and attack:get_field("_IsParryBreak") then
        s.parry_recoil = true
    end

    local owner = info:call(API.attacker)
    if owner and math.max(attack:get_field("_Attack"), attack:get_field("_FixAttack")) >= 2 ^ -23 then
        local id = target_key(owner)
        if row.parries[id] == nil then
            row.parries[id] = info:call(API.pos)
        end
    end
end

-- receiveGameMessage passes the sender to onParrySuccess only in the beta (0xef3962, base game 0x87464d6).
local function parry(p, message)
    if not message:get_type_definition():is_a("app.game_message.cMsgParrySuccess") then
        return
    end

    local state = message:call(API.result)
    if state ~= hit and state ~= success or p.hunter:call(API.flag, emote) or p.handling:call(API.state) == recoil then
        return
    end

    -- mcShellPlWp11ArrowParryGroundHit.onParryEvent, 0x5fad340
    local sender = message:call(API.sender)
    local id = sender and target_key(sender)

    for _, row in pairs(guards) do
        if core.same(row.handling, p.handling) then
            local point = row.parries[id] or row.transform:call(core.API.transform_position)
            effect(row, state == success and 2 or 1, point, -1)

            if row.contact then
                mark(row, point)
            end
        end
    end
end

local function finish(row)
    active[row.arrow:get_address()] = nil
    projectiles[row.source] = nil

    if row.kind == phoenix and row.child then
        children[row.child:get_address()] = nil
    elseif row.kind == ground and row.col then
        guards[row.col:get_address()] = nil
    end

    if row.contact and not row.marked then
        mark(row, row.contact)
    end
end

-- getTsugiyaHomingSingleHitColliderIndex, 0x9d759af. Both callers inline the switch in the base game.
local function home(row)
    if not row.col or row.arrow:call(API.piercing) then
        return
    end

    local index = row.arrow:get_field("_OverwriteColliderIndex")
    index:set_field("_HasValue", true)
    index:set_field("_Value", 215)
    row.arrow:set_field("_OverwriteColliderIndex", index)
    row.col:get_field("_HitController"):call(API.refresh, 215, none, 0)
end

local function child(row)
    local value = row.child:get_field("_MarkedValue")
    if value:get_field("_HasValue") then
        local mark = value:get_field("_Value")
        if mark % 1000 == 999 then
            row.child:call(API.pass, mark + 1 + 507)
        end
    end
end

local function tracer()
    if not homing_param then
        -- Wp11GlobalActionParam._GoshaRapidAdditionalHoming
        local value = sdk.create_instance("app.user_data.Wp11ActionParam.cHomingParam"):add_ref()
        value:set_field("_HitAddTimer", 0.5)
        value:set_field("_HitAddAtkRate", 0.01)
        value:set_field("_BreakRate", 2)
        homing_param = value
    end

    return sdk.to_ptr(homing_param:get_address())
end

function arrows.reset()
    active, children, guards, projectiles = {}, {}, {}, {}
    homing_param = nil
end

local function projectile(info)
    local owner = info and info:call(API.source)
    return owner and projectiles[owner:get_address()]
end

-- isSkill_048_ValidAttack (0x602e7f0) sees the arrow after doOnHit_AttackPre.
function arrows.charge_master(_, args)
    if next(projectiles) and sdk.to_int64(args[4]) & 1 ~= 0 then
        local row = projectile(sdk.to_managed_object(args[3]))
        if row and (row.kind == phoenix or row.kind == ground) then
            return 1
        end
    end
end

local function attack(info)
    local row = projectile(info)
    if row and row.arrow:call(API.kind) == row.kind then
        thread.get_hook_storage().hit = row
        row.arrow:call(API.set_kind, hit_kind[row.kind])
    end
end

function arrows.hooks(wp)
    sdk.hook(sdk.find_type_definition(wp.owner):get_method(API.hit), function(args)
        if next(projectiles) and sdk.to_int64(args[4]) & 1 ~= 0 then
            local p = wp.player()
            if p and core.same(p.handling, sdk.to_managed_object(args[2])) then
                core.guard("Bow hit type", attack, sdk.to_managed_object(args[3]))
            end
        end
    end, function(retval)

        local row = thread.get_hook_storage().hit
        if row then
            row.arrow:call(API.set_kind, row.kind)
        end

        return retval
    end)

    sdk.hook(sdk.find_type_definition("app.mcShellPlWp11ArrowTsugiyaAttach"):get_method(API.attach), function(args)
        if next(projectiles) and wp.player() then
            local store = thread.get_hook_storage()
            store.attach = sdk.to_managed_object(args[2])
            store.rate = store.attach:get_field("_AtkRate")
        end
    end, function(retval)

        local store = thread.get_hook_storage()
        if store.attach then
            core.guard("Fuse Arrow", fuse_rate, store.attach, store.rate)
        end

        return retval
    end)

    local arrow = sdk.find_type_definition("app.mcShellPlWp11Arrow")
    sdk.hook(arrow:get_method(API.setup), function(args)
        if wp.player() then
            thread.get_hook_storage().arrow = sdk.to_managed_object(args[2])
        end
    end, function(retval)

        local a = thread.get_hook_storage().arrow
        if a and wp.player() then
            core.guard("Bow shell setup", setup, wp.player(), a)
        end

        return retval
    end)

    sdk.hook(arrow:get_method(API.start), function(args)
        thread.get_hook_storage().row = active[sdk.to_int64(args[2])]
    end, function(retval)

        local row = thread.get_hook_storage().row
        if row and (row.kind == offset or row.kind == ground) then
            core.guard("Offset Evade Shot", start, row)
        end

        return retval
    end)

    sdk.hook(arrow:get_method(API.before), function(args)
        local row = active[sdk.to_int64(args[2])]
        if row and row.kind == phoenix then
            thread.get_hook_storage().row = row
            thread.get_hook_storage().info = sdk.to_managed_object(args[3])
        end
    end, function(retval)

        local store = thread.get_hook_storage()
        if store.row and sdk.to_int64(retval) & 0xffffffff == 0 then
            core.guard("Power Phoenix Shot hit", before, store.row, store.info)
        end

        return retval
    end)

    sdk.hook(arrow:get_method(API.after), function(args)
        local row = active[sdk.to_int64(args[2])]
        if row and row.kind ~= fuse then
            thread.get_hook_storage().row = row
            thread.get_hook_storage().info = sdk.to_managed_object(args[3])
        end
    end, function(retval)

        local store = thread.get_hook_storage()
        if store.row then
            core.guard("Bow hit mark", after, store.row, store.info)
        end

        return retval
    end)

    sdk.hook(arrow:get_method(API.step), function(args)
        local row = active[sdk.to_int64(args[2])]
        if row and (row.kind == offset or row.kind == ground) then
            thread.get_hook_storage().offset = row
        elseif row and row.timer then
            thread.get_hook_storage().row = row
            thread.get_hook_storage().dt = sdk.to_float(args[3])
        end
    end, function(retval)

        local store = thread.get_hook_storage()
        if store.offset then
            core.guard("Offset Evade Shot effects", offset_effects, store.offset)
        elseif store.row then
            core.guard("Power Phoenix Shot speed", step, store.row, store.dt)
        end

        return retval
    end)

    sdk.hook(arrow:get_method(API.finish), function(args)
        local row = active[sdk.to_int64(args[2])]
        if row then
            core.guard("Bow shell end", finish, row)
        end
    end)

    sdk.hook(arrow:get_method(API.home), function(args)
        local row = active[sdk.to_int64(args[2])]
        if row and row.kind == phoenix and sdk.to_int64(args[4]) & 1 == 0 then
            thread.get_hook_storage().row = row
        end
    end, function(retval)

        local row = thread.get_hook_storage().row
        if row then
            core.guard("Power Phoenix Shot homing", home, row)
        end

        return retval
    end)

    sdk.hook(sdk.find_type_definition("app.mcShellCallChildShell"):get_method(API.create), function(args)
        local row = children[sdk.to_int64(args[2])]
        if row then
            core.guard("Power Phoenix Shot follow-up", child, row)
        end
    end)

    sdk.hook(sdk.find_type_definition("app.user_data.Wp11ActionParam"):get_method(API.homing), function(args)
        if sdk.to_int64(args[3]) & 0xffffffff == phoenix then
            local p = wp.player()
            if p and core.same(p.handling:get_field("_ActionParam"), sdk.to_managed_object(args[2])) then
                thread.get_hook_storage().param = core.guard("Power Phoenix Shot tracer", tracer)
            end
        end
    end, function(retval)

        return thread.get_hook_storage().param or retval
    end)

    sdk.hook(sdk.find_type_definition("app.mcShellColHit"):get_method(API.receive), function(args)
        local row = guards[sdk.to_int64(args[2])]
        if row and wp.player() then
            core.guard("Offset Evade Shot contact", damage, wp, row, sdk.to_managed_object(args[3]))
        end
    end)

    sdk.hook(sdk.find_type_definition("app.HunterCharacter"):get_method(API.message), function(args)
        local p = next(guards) and wp.player()
        if p and core.same(p.hunter, sdk.to_managed_object(args[2])) then
            core.guard("Offset Evade Shot effect", parry, p, sdk.to_managed_object(args[3]))
        end
    end)
end

return arrows
