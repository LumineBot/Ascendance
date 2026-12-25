local arrays = require("ascendance.enemy.arrays")
local core = require("ascendance.core")
local host = require("ascendance.enemy.ai.host")
local barrier = require("ascendance.quest.teostra.enemy.barrier")
local data = require("ascendance.quest.teostra.data.seals")
local damage = {}
local active, installed
local mask, player_key, make_key, player_info, multi_rate, shell, start_guid, finish_guid, option
local skip = sdk.PreHookResult.SKIP_ORIGINAL
local model = core.enum("app.EnemyDef.MCD_RESOURCE_ID", "COMMON")
local damage_interrupt = core.enum("app.EnemyDef.AI_INTERRUPT_ID", "DAMAGE")
local multi_parts = core.enum("app.cEnemyApplyDamageEntity.CHECK_TYPE", "MULTI_PARTS")
local block = core.enum("app.EnemyDef.Damage.ACTION_PRIORITY_CATEGORY", "BLOCK")
local comparison_type = core.enum("app.EnemyDef.Damage.ACTION_TYPE", "STAMINA")
local comparison_rank = core.enum("app.EnemyDef.Damage.ACTION_PRIORITY_CATEGORY", "STAMINA")
local no_damage = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_DAMAGE_ACTION")
local limit = core.enum("app.EnemyDef.CONTINUE_FLAG", "BAD_CONDITION_ACTIVATE_LIMIT")
local water = core.enum("app.HitDef.ATTR", "WATER")
local ice = core.enum("app.HitDef.ATTR", "ICE")
local capture = core.enum("app.EnemyDef.AI_STATE_ID", "CAPTURE")
local player = core.enum("app.TARGET_ACCESS_KEY.CATEGORY", "PLAYER")
local physical = core.enum("app.HitDef.HIT_EFFECT_DISABLE_TYPE", "PHYSICAL")
local object_hit
local pass = core.enum("app.Hit.RESULT", "PASS")
local no_number = core.enum("app.GUI020020.State", "NO_DAMAGE")
local gm003 = core.enum("app.GimmickDef.ID", "GM003_000_00")
local gm550 = core.enum("app.GimmickDef.ID", "GM550_000_00")
local gm556 = core.enum("app.GimmickDef.ID", "GM556_000_00")
local none = core.enum("app.EnemyDef.CONDITION", "NONE")
local combat = core.enum("app.EnemyDef.AI_STATE_ID", "COMBAT")
local combat_em = core.enum("app.EnemyDef.AI_STATE_ID", "COMBAT_EM")
local hit_effect = core.enum("app.Option.ID", "HIT_EFFECT")
local disable_condition = core.enum("app.HitDef.HIT_EFFECT_DISABLE_TYPE", "CONDITION")
local disable_main = core.enum("app.HitDef.HIT_EFFECT_DISABLE_TYPE", "MAIN_WP_HIT")
local disable_sub = core.enum("app.HitDef.HIT_EFFECT_DISABLE_TYPE", "SUB_WP_HIT")
local shot = core.enum("app.HitDef.HIT_EFFECT_TYPE_PL", "SHOT")
local arrow = core.enum("app.HitDef.HIT_EFFECT_TYPE_PL", "ARROW")
local frenzy = core.enum("app.EnemyDef.ROLE_ID", "FRENZY")
local boss = core.enum("app.EnemyDef.CATEGORY", "BOSS")

local methods = {
    params = { "app.EnemyAccessor", "get_ParamHolder()" },
    holder = { "app.EnemyAccessor", "get_ContextHolder()" },
    character = { "app.EnemyAccessor", "get_Character()" },
    parts = { "app.EnemyParamHolder", "get_Parts()" },
    meats = { "app.user_data.EmParamParts", "get_MeatList()" },
    meat = { "app.user_data.EmParamParts.cMeat", "getAttrMeat(app.HitDef.ATTR)" },
    health = { "app.EnemyCharacter", "get_HealthMgr()" },
    normalized = { "app.cHealthManager", "get_HealthNormalized()" },
    gm = { "app.cGimmickContext", "get_GmID()" },
    attack = { "app.HitInfo", "get_AttackData()" },
    damage = { "app.HitInfo", "get_DamageData()" },
    collision = { "app.HitInfo", "get_AttackHit()" },
    precheck = { "app.EnemyCharacter", "evHit_DamagePreProcess(app.HitInfo)" },
    user = { "app.cAttackParamBase", "get_UserData()" },
    index = { "via.physics.RequestSetColliderUserData", "get_RequestSetIndex()" },
    runtime = { "app.HitController", "getRequestSetRuntimeDataFromIndex(System.UInt32, System.UInt32)" },
    groups = { "via.physics.RequestSetCollider", "getRequestSetGroupsCount()" },
    group = { "via.physics.RequestSetCollider", "getRequestSetGroups(System.UInt32)" },
    resource = { "via.physics.RequestSetCollider.RequestSetGroup", "get_Resource()" },
    path = { "via.ResourceHolder", "get_ResourcePath()" },
    hit_owner = { "app.HitInfo", "getActualAttackOwner()" },
    owner = { "app.HitInfo", "get_AttackOwner()" },
    position = { "app.HitInfo", "get_Position()" },
    key = { "app.TargetAccessKeyUtil", "makeTargetAccessKey(via.GameObject)" },
    info = { "app.TargetAccessKeyUtil", "getPlayerManageInfo(app.TARGET_ACCESS_KEY, System.Boolean, System.Boolean)" },
    hunter = { "app.cPlayerManageInfo", "get_Character()" },
    master = { "app.HunterCharacter", "get_IsMaster()" },
    object = { "via.Component", "get_GameObject()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    destroy = { "ace.ShellBase", "requestDestroy(ace.ShellDef.ShellDestroyRequestType)" },
    ui = { "app.EnemyCharacter", "requestDamage(System.Single, System.Boolean, System.Nullable`1<via.vec3>, System.Boolean, app.GUI020020.State, System.Boolean, System.Nullable`1<app.TARGET_ACCESS_KEY>, System.Boolean, System.Boolean)" },
    effects = { "app.EnemyCharacter", "get_EffectController()" },
    play = { "app.cEffectController", "playEffect(app.EffectID_Common.ID, via.GameObject, app.cEffectOverwriteParams)" },
    loop = { "app.cEffectController", "playEffectLoop(app.EffectID_Common.ID, System.UInt64, via.GameObject, app.cEffectOverwriteParams)" },
    model = { "app.EnemyCharacter", "setModelCondition(app.EnemyDef.MCD_RESOURCE_ID, System.Guid, System.Boolean)" },
    on = { "ace.Bitset", "on(System.Int32)" },
    is_on = { "ace.Bitset", "isOn(System.Int32)" },
    hit_mark = { "app.cEnemyStockDamage.mcEnemyHitMarkManager", "playHitMarkEffect(app.cEnemyStockDamage.cCalcDamage, app.HitInfo)" },
    near = { "app.cEnemyStockDamage.mcEnemyHitMarkManager", "getNearJointName(app.HitInfo)" },
    attack_obj = { "app.HitInfo", "get_AttackObj()" },
    damage_owner = { "app.HitInfo", "get_DamageOwner()" },
    option = { "app.OptionUtil", "getOptionValue(app.Option.ID)" },
    overwrite = { "app.cEffectOverwriteParams", ".ctor(via.vec3, via.GameObject, System.String)" },
    effect_em = { "app.cEffectOverwriteParams", "set_EM_ID(app.EnemyDef.ID)" },
    frenzy = { "app.cEffectOverwriteParams", "set_IsFrenzy(System.Boolean)" },
    main = { "app.cEffectOverwriteParams", "set_DisableMain(System.Boolean)" },
    sub = { "app.cEffectOverwriteParams", "set_DisableSub(System.Boolean)" },
    effect_damage = { "app.cEffectController", "playEffect(app.EffectID_Damage.ID, via.GameObject, app.cEffectOverwriteParams)" },
    stock = { "app.EnemyCharacter", "get_StockDamage()" },
    entity = { "app.EnemyCharacter", "get_ApplyDamageEntity()" },
    is_damaged = { "app.cStockDamageBase", "get_IsDamaged()" },
    calculate = { "app.cEnemyStockDamage", "calcPreStockDamage(app.cEnemyStockDamage.cPreCalcDamage, app.cEnemyStockDamage.cPreStockInfo, app.HitInfo)" },
    collect = { "app.cEnemyStockDamage", "stockLocal(app.cEnemyStockDamage.cCalcDamage)" },
    processed = { "app.cEnemyApplyDamageEntity", "sendPacket_PartsBreak(ace.Bitset`1<System.Int32>)" },
    apply = { "app.cEnemyApplyDamageEntity", "isHitOnlyEm()" },
    compare = { "app.cEnemyApplyDamageEntity",
        "decideMultiPartsActionType(app.EnemyDef.Damage.ACTION_TYPE, System.Int32, ace.Bitset`1<System.Int32>, app.EnemyDef.Damage.ACTION_TYPE, ace.ACTION_ID)" },
    rate = { "app.EnemyUtil", "getDifficultyRateMulti2(app.cEnemyContextHolder, System.Boolean)" },
    flag = { "app.cEnemyContext", "checkContinueFlag(app.EnemyDef.CONTINUE_FLAG)" },
    delta = { "via.Component", "get_DeltaTime()" },
    speed = { "app.EnemyCharacter", "get_MotionSpeed_Action()" },
    set_speed = { "app.EnemyCharacter", "set_MotionSpeed_Action(System.Single)" },
}

local api = core.api(methods)

local function single(value)
    return (string.unpack("f", string.pack("f", value)))
end

local frame = single(1 / 60)

local function same(a, b)
    return a and b and a:get_address() == b:get_address()
end

local function master(ctx)
    local net = ctx:get_field("NetInfo")
    if not net then
        return true
    end

    local owner = net:get_field("_HostMemberIndex")
    return owner == -1 or owner == net:get_field("_SelfMemberIndex")
end

local function owned(lease)
    local b = lease.b
    local h = b.host
    return not b.failure and h and not h.error and not h.closed and h.spec.allowed()
        and same(lease.character, b.accessor:call(api.character)) and same(b.holder, b.accessor:call(api.holder))
        and same(lease.ctx, b.holder:get_field("_Em")) and master(lease.ctx)
end

local function safe(lease, fn, ...)
    if lease == active then
        local ok, result = pcall(fn, lease, ...)
        if not ok then
            lease.b.failure = tostring(result)
            core.fail("Teostra damage", result)
        else
            return result
        end
    end
end

local function indirect(ptr)
    local ref = sdk.to_valuetype(sdk.to_ptr(sdk.to_int64(ptr) & 0x7fffffffffffffff), "System.UInt64")
    local address = ref and ref:read_qword(0)
    if address and address ~= 0 then
        return sdk.to_managed_object(address)
    end
end

local function answer(value)
    thread.get_hook_storage().answer = value
    return skip
end

local function answered(_, result)
    local value = thread.get_hook_storage().answer
    if value ~= nil then
        return sdk.to_ptr(value and 1 or 0)
    end

    return result
end

-- Beta 0x107c0c0 leaves all other part checks to cEnemyBossZakoExtend.
local function part_limit(b, args)
    local lease = active
    if not lease or lease.b ~= b or sdk.to_int64(args[4]) & 0xffffffff ~= multi_parts or not owned(lease) then
        return
    end

    local index = sdk.to_int64(args[5]) & 0xffffffff
    if index == 0 then
        local ai = lease.ai
        local state = ai:get_field("_CurrentAIStateID")

        if ai:get_field("_CurrentAIInterruptID") == damage_interrupt or ai:get_field("_NextAIInterruptID") == damage_interrupt
            or state >= 7 and state <= 9 then
            return answer(true)
        end
    elseif index == 3 then
        local part = sdk.to_managed_object(args[3])
        assert(part:get_type_definition():is_a("app.cEmModuleParts.cDamageParts"))

        if part:get_field("_Count") >= part:get_field("_MaxCount") - 1
            and lease.character:call(api.health):call(api.normalized) > data.head then
            return answer(true)
        end
    end
end

local function gimmick(b, args)
    local lease = active
    if lease and lease.b == b and owned(lease) then
        local id = sdk.to_managed_object(args[3]):call(api.gm)
        return answer(id ~= gm003 and id ~= gm550 and id ~= gm556)
    end
end

-- Beta 0x351260 uses bits 24 to 26. The base game passes a four-byte reference.
local function extra_bits(b, args)
    local lease = active
    if not lease or lease.b ~= b or not owned(lease) then
        return
    end

    local s = b.state
    local mode, level = s.barrier_mode, s.barrier_level
    if (mode == 0 or mode == 1) and (level == 1 or level == 2) then
        local bit = level == 2 and 26 or 24 + mode
        local ptr = sdk.to_ptr(sdk.to_int64(args[3]) & 0x7fffffffffffffff)
        local value = sdk.get_native_field(ptr, mask, "value__")
        sdk.set_native_field(ptr, mask, "value__", value | (1 << bit))
    end

    return skip
end

local function meat_pre(args)
    local lease = active
    if lease and lease.sealed and lease.meat[sdk.to_int64(args[2])] then
        local attr = sdk.to_int64(args[3]) & 0xffffffff
        if (attr == water or attr == ice) and safe(lease, owned) then
            thread.get_hook_storage().adjust = true
        end
    end
end

local function meat_post(result)
    if thread.get_hook_storage().adjust then
        return sdk.float_to_ptr(sdk.to_float(result) + data.meat)
    end

    return result
end

-- HitController assigns each runtime record to its collider group and request index at 0x3b52b6b.
local function source(hit, attack)
    local param = attack:call(api.user)
    local runtime = attack:get_field("_RuntimeData")
    local controller = hit:call(api.collision)
    local collider = controller and controller:get_field("_ReqSetCollider")
    if not (param and runtime and collider and runtime:get_type_definition():is_a("app.cRequestSetAttackParamRuntimeData")) then
        return
    end

    local index = param:call(api.index)
    local id = runtime:get_field("_CollisionDataID")
    local resource = id:get_field("_Resource")
    if index ~= id:get_field("_Index") or resource < 0 or resource >= collider:call(api.groups)
        or not same(runtime, controller:call(api.runtime, resource, index)) then
        return
    end

    local group = collider:call(api.group, resource)
    local holder = group and group:call(api.resource)
    local path = holder and holder:call(api.path)
    if path then
        local key = path:lower():gsub("\\", "/"):gsub("^natives/stm/", ""):gsub("%.38$", "")
        local values = data.sources[key]
        return values and values[index]
    end
end

-- Beta HunterDef.SHELL_REFLECTION_FLAG
local reflect_enabled, barrier_penetrate, dragon_element = 0, 2, 10

local function reflection(attack)
    local flags = attack:get_field("_ShellReflectionFlag")
    return flags and flags:get_field("_Value") and flags
end

local function penetrate(lease, hit)
    local damage_data = hit:call(api.damage)
    if not (damage_data and damage_data:get_type_definition():is_a("app.cDamageParamEm")
        and damage_data:get_field("IsArrowFlipCollision")) then
        return false
    end

    local attack = hit:call(api.attack)
    if not attack or attack:get_type_definition():get_full_name() ~= "app.cAttackParamPl" or not owned(lease) then
        return false
    end

    local flags = reflection(attack)
    return flags and flags:call(api.is_on, barrier_penetrate) or source(hit, attack) == true
end

local function precheck_pre(args)
    local lease = active
    if lease and sdk.to_int64(args[2]) == lease.actor then
        thread.get_hook_storage().hit = sdk.to_managed_object(args[3])
    end
end

-- 0x1b3fa2f calls the extra virtual only after earlier rejection paths.
local function precheck_post(result)
    local hit = thread.get_hook_storage().hit
    if hit and active and sdk.to_int64(result) & 0xffffffff == 0 and safe(active, penetrate, hit) then
        return sdk.to_ptr(pass)
    end

    return result
end

local function flip(b, args)
    local lease = active
    if not lease or lease.b ~= b or not owned(lease) then
        return
    end

    local attack = indirect(args[4])
    local flags = attack and attack:get_type_definition():get_full_name() == "app.cAttackParamPl" and reflection(attack)
    if not flags or not flags:call(api.is_on, reflect_enabled) or flags:call(api.is_on, dragon_element) then
        return answer(false)
    end

    local hit = assert(indirect(args[3]))
    assert(same(attack, hit:call(api.attack)), "Projectile source changed")
    attack:get_field("_DisableHitEffect"):call(api.on, physical)
    local key = make_key:call(nil, hit:call(api.hit_owner))
    if key:get_field("Category") == player then
        local info = player_info:call(nil, key, false, false)
        local hunter = info and info:call(api.hunter)
        if hunter and hunter:call(api.object) and hunter:call(api.master) then
            local who = ValueType.new(player_key)
            who:set_field("_HasValue", true)
            who:set_field("_Value", key)
            lease.character:call(api.ui, 0.0, false, core.nullable_vec3(hit:call(api.position)), false, no_number, true, who, false, true)
        end
    end

    local owner = hit:call(api.owner)
    local projectile = owner and owner:call(api.component, shell)
    local obj = projectile and projectile:call(api.object)
    if obj then
        lease.character:call(api.effects):call(api.play, 0x33e030c, obj, nil)
        projectile:call(api.destroy, assert(object_hit:get_data(nil)))
    end

    return answer(true)
end

local function enabled(lease)
    return lease.ctx:get_field("Conditions"):get_field("_Enable")
end

-- 0x43ce65 scales only the physical hit, between anger and difficulty.
local function scale_hit(lease, hit)
    local attack = hit:call(api.attack)
    if attack and attack:get_type_definition():get_full_name() == "app.cAttackParamEm" and owned(lease) and enabled(lease) then
        attack:set_field("_Attack", single(attack:get_field("_Attack") * data.attack))
    end
end

-- applyPreCalcAttack calls this slot once per hit (0x55c6c00).
local function strike(b, args)
    local lease = active
    if lease and lease.b == b and lease.sealed then
        safe(lease, scale_hit, indirect(args[3]))
    end
end

-- calcMotionSpeedTotal 0x944c370 multiplies Action and CoreState. Action keeps its value between frames.
local function pace(lease)
    local value = lease.character:call(api.speed)
    if value ~= lease.paced then
        lease.raw = value
    end

    local on = lease.sealed and owned(lease) and enabled(lease)
    local speed = on and single(lease.raw * data.motion) or lease.raw
    if speed ~= value then
        lease.character:call(api.set_speed, speed)
    end

    lease.paced = on and speed or nil
end

-- The extension runs before the character computes the total at 0x94477b4.
local function update_end(b)
    local lease = active
    if lease and lease.b == b and (lease.sealed or lease.paced) then
        safe(lease, pace)
    end
end

-- doBaseActionEnter rewrites Action at 0x944a3bb, then calls onEnterAction at 0x944a4be.
function damage.entered(b)
    local lease = active
    if lease and lease.b == b and lease.paced then
        lease.raw = lease.character:call(api.speed)
        lease.paced = single(lease.raw * data.motion)
        lease.character:call(api.set_speed, lease.paced)
    end
end

damage.virtuals = {
    {
        method = { "app.cEnemyExtendBase", "isLimitPartsDamage(app.cEmModuleParts.cDamageParts, app.cEnemyApplyDamageEntity.CHECK_TYPE, System.Int32)" },
        pre = part_limit,
        post = answered,
    },
    {
        method = { "app.cEnemyExtendBase", "isStockDamage_Gm(app.cGimmickContext)" },
        pre = gimmick,
        post = answered,
    },
    {
        method = { "app.cEnemyExtendBase", "setAttackAreaAdditionalBit(app.ATTACK_AREA_ADDITIONAL_BIT)" },
        pre = extra_bits,
    },
    {
        method = { "app.cEnemyExtendBase", "checkArrowFlipFromDamageInfo(app.HitInfo, app.cAttackParamBase, app.cDamageParamEm)" },
        pre = flip,
        post = answered,
    },
    {
        method = { "app.cEnemyBossZakoExtend", "doUpdateEnd()" },
        pre = update_end,
    },
    {
        method = { "app.cEnemyExtendBase", "adjustAttackParam(app.HitInfo, app.cAttackParamEm)" },
        pre = strike,
    },
}

-- Add increments both counters (0x5ff9efd). A discarded stock only reaches Clear (0x5ff47a7).
local function sync_hits(lease)
    local ids = lease.stock:get_field("_NoCacheHitIDs")
    local batch = (ids:get_field("_version") - ids:get_field("_size")) & 0xffffffff
    if lease.generation ~= batch then
        lease.generation, lease.batch = batch, 0

        if next(lease.queued) then
            lease.queued = {}
        end
    end
end

local function candidate(lease, args)
    if not owned(lease) then
        return
    end

    sync_hits(lease)
    local hit = indirect(args[5])
    local attack = hit and hit:call(api.attack)
    local value = attack and source(hit, attack)
    if type(value) == "number" then
        local call = thread.get_hook_storage()
        call.lease, call.output, call.value = lease, args[3], value
    end
end

local function calculate_pre(args)
    local lease = active
    if lease and sdk.to_int64(args[2]) == lease.stock:get_address() then
        safe(lease, candidate, args)
    end
end

-- 0x89aef5 gives earlier conditions priority. Both calculation records share Common at base 0x5ffc7bb.
local function calculated(lease, call)
    local pre = indirect(call.output)
    if not pre or not pre:get_type_definition():is_a("app.cEnemyStockDamage.cPreCalcDamage") then
        return
    end

    local common = pre:get_field("Common")
    if common and pre:get_field("AttackCond") == none and pre:get_field("CondValue") <= 0 then
        lease.queued[common:get_address()] = { common = common, value = call.value }
    end
end

local function calculate_post(result)
    local call = thread.get_hook_storage()
    if call.lease then
        safe(call.lease, calculated, call)
    end

    return result
end

local function collect(lease, arg)
    local calc = indirect(arg)
    if not calc or not calc:get_type_definition():is_a("app.cEnemyStockDamage.cCalcDamage") then
        return
    end

    local common = calc:get_field("Common")
    local item = common and lease.queued[common:get_address()]
    if item and not item.collected then
        item.collected = true

        if not lease.sealed and same(item.common, common) and owned(lease) then
            lease.batch = single(lease.batch + item.value)
        end
    end
end

local function collect_pre(args)
    local lease = active
    if lease and next(lease.queued) and sdk.to_int64(args[2]) == lease.stock:get_address() then
        safe(lease, collect, args[3])
    end
end

local function visible(common)
    local key = common:get_field("Attacker")
    if key:get_field("Category") == player then
        local info = player_info:call(nil, key, false, false)
        local hunter = info and info:call(api.hunter)
        if not hunter or not hunter:call(api.object) or hunter:call(api.master) then
            return true
        end
    end

    return option:call(nil, hit_effect) == 0
end

-- 0x9b2444 adds the damage effect for player hits on elder dragons.
local function marker(lease, args)
    local manager = sdk.to_managed_object(args[2])
    if not same(manager:get_field("_Context"), lease.b.holder) then
        return
    end

    local calc = sdk.to_managed_object(args[3])
    local common = calc:get_field("Common")
    local item = common and lease.queued[common:get_address()]
    if not item or not item.collected or not same(item.common, common) then
        return
    end

    lease.queued[common:get_address()] = nil
    local hit = sdk.to_managed_object(args[4])
    local attack = hit:call(api.attack)
    local basic = lease.ctx:get_field("Basic")

    if not attack or attack:get_type_definition():get_full_name() ~= "app.cAttackParamPl"
        or basic:get_field("Category") ~= boss or not owned(lease) or not visible(common) then
        return
    end

    local flags = attack:get_field("_DisableHitEffect")
    if flags:call(api.is_on, disable_condition) then
        return
    end

    local kind = attack:get_field("_HitEffectType")
    local owner = hit:call((kind == shot or kind == arrow) and api.attack_obj or api.owner)
    local joint = manager:call(api.near, hit)
    local effects = manager:get_field("_EffectController")
    assert(same(effects, lease.character:call(api.effects)))
    local params = sdk.create_instance("app.cEffectOverwriteParams"):add_ref()

    local ok, reason = pcall(function()
        params:call(api.overwrite, hit:call(api.position), hit:call(api.damage_owner), joint)
        params:call(api.effect_em, basic:get_field("EmID"))
        params:call(api.frenzy, basic:get_field("RoleID") == frenzy)
        params:call(api.main, flags:call(api.is_on, disable_main))
        params:call(api.sub, flags:call(api.is_on, disable_sub))
        effects:call(api.effect_damage, lease.b.effect("EM_COMMON_RYUHU_STOCK"), owner, params)
    end)

    params:release()
    assert(ok, reason)
end

local function marker_pre(args)
    local lease = active
    if lease and next(lease.queued) then
        safe(lease, marker, args)
    end
end

-- The base game uses the beta seal slots for other conditions.
local function apply(lease, key)
    sync_hits(lease)
    local batch = lease.batch
    lease.batch = 0

    if batch <= 0 or lease.sealed or not owned(lease) or not enabled(lease) or not lease.stock:call(api.is_damaged)
        or lease.character:call(api.health):call(api.normalized) <= 0
        or not same(lease.entity:get_field("_Stock"), lease.stock) then
        return
    end

    local rate = lease.restrained and data.resist or 1
    local value = single(lease.value + single(batch * rate))
    local cap = lease.cap

    if lease.ctx:call(api.flag, no_damage) or lease.ctx:call(api.flag, limit) then
        cap = single(cap - 1)
    end

    lease.value = math.min(value, cap)
    if lease.value == lease.cap then
        local h = lease.b.host
        if h.reactions.can_seal(h, lease.stock) then
            lease.pending = key
        else
            lease.value = single(lease.cap - 1)
        end
    end
end

-- 0x6685785 follows the stock and health checks. subHealth repeats it after the batch is consumed.
local function apply_pre(args)
    local lease = active
    if lease and not lease.applied and sdk.to_int64(args[2]) == lease.entity:get_address() then
        lease.applied = true

        if lease.batch > 0 then
            safe(lease, apply, sdk.to_int64(args[1]))
        end
    end
end

local function compare_pre(args)
    local lease = active
    if not lease or not lease.pending or lease.pending ~= sdk.to_int64(args[1])
        or sdk.to_int64(args[2]) ~= lease.entity:get_address() or (sdk.to_int64(args[4]) & 0xffffffff) <= block then
        return
    end

    if owned(lease) and enabled(lease) and lease.character:call(api.health):call(api.normalized) > 0 then
        -- Only head group 2 beats either key. STAMINA stays inside this comparison (0x66907af, beta 0x5b940e4).
        args[3], args[4] = sdk.to_ptr(comparison_type), sdk.to_ptr(comparison_rank)
    end
end

local function select_reaction(lease)
    if owned(lease) and enabled(lease) and lease.character:call(api.health):call(api.normalized) > 0 then
        local b = lease.b
        b.state.barrier_sealed_ready = true
        assert(host.mark(b.host, "BARRIER_SEALED", lease.stock))
    end
end

-- 0x6688bb7 runs once per applied batch after the damage callbacks and before stock flags clear.
local function processed_pre(args)
    local lease = active
    if lease and lease.applied and sdk.to_int64(args[2]) == lease.entity:get_address() then
        local call = thread.get_hook_storage()
        call.lease, call.key = lease, sdk.to_int64(args[1])
    end
end

local function processed_post(result)
    local call = thread.get_hook_storage()
    local lease = call.lease
    if lease and lease == active then
        local pending = lease.pending
        lease.queued, lease.batch, lease.pending, lease.applied = {}, 0, nil, nil

        if pending and pending == call.key then
            safe(lease, select_reaction)
        end
    end

    return result
end

local function finish(lease)
    local s = lease.b.state
    s.barrier_sealed, s.barrier_sealed_entered, s.barrier_sealed_end_ready = false, false, false
    lease.character:call(api.model, model, finish_guid, false)
    lease.sealed, lease.value, lease.elapsed = false, 0, 0
    local rate = multi_rate:call(nil, lease.b.holder, true)
    local scale = data.multi[rate:get_field("_Count")] or 1
    lease.cap = math.min(single(data.max * scale), single(lease.cap + single(data.add * scale)))
    lease.restrained = data.restrain[math.min(lease.activations, #data.restrain)]
    lease.count = lease.count + 1
    local count = data.count[lease.level]
    if count > 0 and lease.count >= count then
        lease.level = math.min(lease.level + 1, #data.time)
        lease.count = 0
    end
end

function damage.reacted(b, name, phase)
    local lease = assert(active)
    assert(b == lease.b)
    local s = b.state

    if name == "BARRIER_SEALED" then
        assert(s.barrier_sealed_ready)
        s.barrier_sealed_ready = false

        if phase == "limit" then
            lease.value = single(lease.cap - 1)
            return
        end

        assert(phase == "activate" and not lease.sealed)
        lease.sealed, lease.ended, lease.elapsed = true, false, 0
        lease.activations = lease.activations + 1
        local effect = b.effect("EM_STATE_ELDERSEAL_IMP")
        lease.character:call(api.effects):call(api.play, effect, nil, nil)
        lease.character:call(api.model, model, start_guid, false)
    elseif name == "BARRIER_SEALED_END" then
        assert(lease.sealed and s.barrier_sealed_end_ready)

        if phase == "enter" then
            s.barrier_sealed_entered = true
        elseif phase == "exit" then
            finish(lease)
        end
    end
end

function damage.sealed(b)
    return active ~= nil and active.b == b and active.sealed == true
end

function damage.ended(b)
    local lease = active
    if lease and lease.b == b and lease.sealed and not lease.ended and b.state.barrier_sealed_entered then
        lease.ended = true
        return true
    end

    return false
end

function damage.update(b)
    local lease = active
    if not lease or lease.b ~= b or not owned(lease) or not enabled(lease) then
        return
    end

    local delta = single(lease.character:call(api.delta) * frame)

    if not lease.sealed then
        if lease.restrained then
            lease.elapsed = single(lease.elapsed + delta)
            if lease.elapsed >= lease.restrained then
                lease.restrained = nil
            end
        end

        return
    end

    local current = lease.ai:get_field("_CurrentAIStateID")
    local next_id = lease.ai:get_field("_NextAIStateID")
    if current == combat or current == combat_em or next_id == combat or next_id == combat_em then
        if b.state.barrier_sealed_end_ready then
            -- onUpdateActive 0xca77e40 applies to both grounded and airborne signs.
            barrier.refresh(b)
            return
        end

        lease.elapsed = single(lease.elapsed + delta)
        if lease.elapsed >= data.time[lease.level] then
            b.state.barrier_sealed_end_ready = true
            assert(host.mark(b.host, "BARRIER_SEALED_END"))
        end
    end
end

function damage.late(b)
    local lease = active
    if not lease or lease.b ~= b then
        return
    end

    if lease.sealed and owned(lease)
        and lease.ai:get_field("_CurrentAIStateID") ~= capture and lease.ai:get_field("_NextAIStateID") ~= capture then
        lease.character:call(api.effects):call(api.loop, b.effect("EM_STATE_ELDERSEAL_LOOP"), 0, nil, nil)
    end
end

function damage.bind(b, character)
    assert(installed and not active and same(character, b.accessor:call(api.character)))
    assert(same(b.holder, b.accessor:call(api.holder)))
    local ctx = assert(b.holder:get_field("_Em"))
    assert(master(ctx))
    local stock = assert(character:call(api.stock))
    local entity = assert(character:call(api.entity))
    assert(same(entity:get_field("_Stock"), stock) and same(entity:get_field("_Character"), character))
    assert(same(stock:get_field("_Accessor"), b.accessor) and same(entity:get_field("_Accessor"), b.accessor))
    local meats = b.accessor:call(api.params):call(api.parts):call(api.meats)
    local meat = {}

    for i = 0, arrays.length(meats) - 1 do
        local item = arrays.entry(meats, i)
        if item then
            meat[item:get_address()] = true
        end
    end

    assert(next(meat))

    active = {
        b = b,
        character = character,
        actor = character:get_address(),
        ctx = ctx,
        ai = assert(ctx:get_field("AIStateManager")),
        entity = entity,
        stock = stock,
        meat = meat,
        queued = {},
        batch = 0,
        value = 0,
        cap = data.initial,
        activations = 0,
        level = 1,
        count = 0,
        elapsed = 0,
    }

    return true
end

function damage.unbind(b)
    if not active or b ~= active.b then
        return false
    end

    local lease = active
    active = nil
    b.state.barrier_sealed = false
    b.state.barrier_sealed_ready = false
    b.state.barrier_sealed_end_ready = false
    b.state.barrier_sealed_entered = false

    if lease.paced and same(lease.character, b.accessor:call(api.character)) and lease.character:call(api.speed) == lease.paced then
        lease.character:call(api.set_speed, lease.raw)
    end

    return true
end

function damage.install()
    if installed then
        return true
    end

    local bound = {}

    for name, pair in pairs(methods) do
        local td = assert(sdk.find_type_definition(pair[1]), pair[1])
        bound[name] = assert(td:get_method(assert(api[name], pair[2])), pair[2])
    end

    assert(model and damage_interrupt and multi_parts and no_damage and limit and water and ice and capture)
    assert(player and physical and pass and no_number and gm003 and gm550 and gm556)
    assert(none and combat and combat_em and hit_effect and disable_condition and disable_main and disable_sub)
    assert(shot and arrow and frenzy and boss)
    player_key = assert(sdk.find_type_definition("System.Nullable`1<app.TARGET_ACCESS_KEY>"))
    mask = assert(sdk.find_type_definition("app.ATTACK_AREA_ADDITIONAL_BIT"))
    shell = assert(sdk.typeof("ace.ShellBase"))
    object_hit = assert(sdk.find_type_definition("ace.ShellDef.ShellDestroyRequestType"):get_field("OBJECT_HIT"))
    start_guid, finish_guid = barrier.guid(data.start), barrier.guid(data.finish)
    make_key, player_info, multi_rate, option = bound.key, bound.info, bound.rate, bound.option
    sdk.hook(bound.precheck, precheck_pre, precheck_post)
    sdk.hook(bound.meat, meat_pre, meat_post)
    sdk.hook(bound.calculate, calculate_pre, calculate_post)
    core.shared_pre(methods.collect[1], api.collect, collect_pre)
    core.shared_pre(methods.hit_mark[1], api.hit_mark, marker_pre)
    sdk.hook(bound.processed, processed_pre, processed_post)
    core.shared_pre(methods.apply[1], api.apply, apply_pre)
    core.shared_pre(methods.compare[1], api.compare, compare_pre)
    installed = true
    return true
end

return damage
