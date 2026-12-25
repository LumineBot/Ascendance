local core = require("ascendance.core")
local shell = require("ascendance.player.wpcommon.shell")
local sound = require("ascendance.sound")
local data = require("ascendance.data.wp10")
local param = data.param
local powder = {}

local API = core.api {
    prepare = { "app.Wp10Insect", "evAttackPreProcess(app.HitInfo)" },
    hit = { "app.Wp10Insect", "evAttackPostProcess(app.HitInfo)" },
    dust = { "app.cHunterWp10Handling", "createDust(app.Wp10InsectDef.INSECT_DUST_TYPE, via.vec3, via.Quaternion)" },
    kind = { "app.Wp10Insect", "get_DustType()" },
    blast = { "app.Wp10Insect", "getGrowParam_ExplodeDust()" },
    heal = { "app.Wp10Insect", "getGrowParam_HealDust()" },
    paralysis = { "app.Wp10Insect", "getGrowParam_ParalysisDust()" },
    poison = { "app.Wp10Insect", "getGrowParam_PoisonDust()" },
    value = { "app.mcShellPlWp10Dust", "setDustValue(System.Single)" },
    attach = { "app.mcShellMeshAttach", "setupManualMeshConst(app.HitInfo)" },
    pos = { "app.HitInfo", "get_Position()" },
    owner = { "app.HitInfo", "get_DamageOwner()" },
    marks = { "app.PlayerManager",
        "getConstShellInfos(app.mcConstShellManager.SHELL_TYPE, System.Nullable`1<System.Int32>, System.Nullable`1<System.Int32>)" },
    shell = { "app.cConstShellInfo", "get_Shell()" },
    start_marking = { "app.mcShellPlWp10Marking", "onStart()" },
    marking = { "app.mcShellPlWp10Marking", "update(System.Single)" },
    mark_shell = { "ace.mcShellBase", "get_Shell()" },
    damage = { "app.HitInfo", "get_DamageData()" },
    has_status = { "app.cDamageParamEm", "isOnStatus(app.cDamageParamEm.STATUS_BIT)" },
    attack = { "app.HitInfo", "get_AttackData()" },
    attacker = { "app.HitInfo", "getActualAttackOwner()" },
    key = { "app.TargetAccessKeyUtil", "makeTargetAccessKey(via.GameObject)" },
    hunter = { "app.TargetAccessKeyUtil", "getHunterCharacter(app.TARGET_ACCESS_KEY)" },
    source = { "app.cAttackParamBase", "get_UserData()" },
    index = { "via.physics.RequestSetColliderUserData", "get_RequestSetIndex()" },
    pre = { "app.mcShellPlWp10Dust", "evDmgPreProcess(app.HitInfo)" },
    process = { "app.mcShellPlWp10Dust", "evDmgProcess(app.HitInfo)" },
    destroy = { "app.mcShellPlWp10Dust", "onDestroy()" },
    ignite = { "app.mcShellPlWp10DustIgnite", "evAtkPreProcess(app.HitInfo)" },
    end_ignite = { "app.mcShellPlWp10DustIgnite", "onDestroy()" },
    child = { "app.mcShellCallChildShell",
        "createCustomChildShell(ace.cShellShootingInfoBase, app.AppShellDef.CUSTOM_INDEX)" },
    mark = { "app.mcShellCallChildShell", "setMarkedValue(System.Single)" },
    level = { "app.mcShellCallChildShell", "setMarkedValueD(System.Int32)" },
    status = { "app.cHunterContext", "get_HunterStatus()" },
    power = { "app.cHunterStatus", "get_AttackPower()" },
    weapon = { "app.cHunterAttackPower", "get_WeaponAttackPower()" },
    object = { "via.Component", "get_GameObject()" },
    rotation = { "via.Transform", "get_Rotation()" },
    valid = { "via.GameObject", "get_Valid()" },
    finish = { "app.mcShellCallEffect", "finishLoopCommonEffect(app.AppShellDef.COMMON_EFFECT_TYPE)" },
    stop = { "via.effect.script.CreatedEffectContainer", "finishAll()" },
    extra = { "app.mcShellCallEffect",
        "callShellExEffect(app.AppShellDef.EX_EFFECT_TYPE, via.vec3, via.Quaternion, app.cEffectOverwriteParams, System.Boolean, System.UInt32)" },
}

local success = core.enum("app.Hit.RESULT", "SUCCESS")
local failure = core.enum("app.Hit.RESULT", "FAILURE")
local pass = core.enum("app.Hit.RESULT", "PASS")
local target = sdk.find_type_definition("app.TargetAccessKeyUtil")
local key = API.key and target:get_method(API.key)
local hunter = API.hunter and target:get_method(API.hunter)
local dead = core.enum("app.cDamageParamEm.STATUS_BIT", "DEAD")
local marking = core.enum("app.mcConstShellManager.SHELL_TYPE", "WP10_MARKING")
local consumed = core.enum("ace.ShellDef.ShellDestroyRequestType", "NONE")
local loop = core.enum("app.AppShellDef.COMMON_EFFECT_TYPE", "BODY_LOOP")
local growth = { [0] = API.blast, API.heal, API.paralysis, API.poison }
local attr = { [0] = "_BlastDamage", "_HealValue", "_ParalyseDamage", "_PoisonDamage" }

local auto_rate = { [0] = "_ExplodeInsectAutoAttackDelay", "_HealInsectAutoAttackDelay",
    "_ParalysisInsectAutoAttackDelay", "_PoisonInsectAutoAttackDelay" }
local auto = data.actions.insect_cAutoAttack
local action_id = sdk.find_type_definition("ace.ACTION_ID")
local optional = sdk.find_type_definition("System.Nullable`1<System.Boolean>")
local clouds, ignitions, centers = {}, {}, {}
local caught = {}

local function transform(component)
    local object = component:call(API.object)
    if object and object:call(API.valid) then
        return object:call(core.API.object_transform)
    end
end

local function position(cloud)
    local at = transform(cloud.shell)
    return at and at:call(core.API.transform_position)
end

local function tier(level)
    if level >= param.DustFadeStartLv3 then
        return 2
    elseif level >= param.DustFadeStartLv2 then
        return 1
    elseif level >= param.DustFadeStartLv1 then
        return 0
    end
end

local function end_loop(cloud)
    if cloud.loop then
        cloud.loop:call(API.stop)
        cloud.loop = nil
    elseif cloud.effects and not cloud.tier then
        cloud.effects:call(API.finish, loop)
    end
end

local function extra(object, id, looping)
    local effects = object:get_field("_CallEffectComponent")
    local at = transform(object)
    if effects and at then
        return effects:call(API.extra, id, at:call(core.API.transform_position), at:call(API.rotation), nil, looping, 0)
    end
end

-- mcShellPlWp10Dust.onStart (0x607ce81) and addLv (0x5f52cf0).
local function add_level(cloud)
    cloud.level = cloud.level + 1
    shell.set_time(cloud.shell, 0, param.DustLifeSec + 5)
    local next = tier(cloud.level)
    if next ~= cloud.tier then
        end_loop(cloud)
        cloud.tier = next
        cloud.loop = extra(cloud.shell, next, true)
    end
end

local function nearest(kind, enemy, pos)
    local found, distance

    for _, cloud in pairs(clouds) do
        if cloud.kind == kind and not cloud.expired and core.same(cloud.enemy, enemy) then
            local at = position(cloud)
            local d = at and (at - pos):length()
            if d and d <= param.DustMergeLength and (not distance or d < distance) then
                found, distance = cloud, d
            end
        end
    end

    return found
end

-- cHunterWp10Handling.createDustOrIncrementDustLv (0x5f52970).
local function spawn(wp, p, info)
    local enemy = info:call(API.owner)
    local insect = wp.insect
    local kind = insect:call(API.kind)
    local pos = info:call(API.pos)
    if not enemy or not growth[kind] or not pos then
        return
    end

    local cloud = nearest(kind, enemy, pos)
    if not cloud then
        local at = transform(insect)
        local object = at and shell.create(p, 2 + kind * 2, pos, at:call(API.rotation))
        local part = object and shell.component(object, "app.mcShellPlWp10Dust")
        if not part then
            return
        end

        local value = insect:call(growth[kind])
        part:call(API.value, value)
        local mesh = shell.component(object, "app.mcShellMeshAttach")
        if mesh then
            mesh:call(API.attach, info)
        end

        cloud = { part = part, shell = object, kind = kind, level = 0, value = value, enemy = enemy,
            effects = object:get_field("_CallEffectComponent") }
        clouds[part:get_address()] = cloud
    end

    add_level(cloud)
    return true
end

local function insect_hit(wp, p, info)
    local state = wp.drill
    if not state or state.delay > 0 or state.hits >= param.InsectTornadoMaxCount then
        return
    end

    local damage = info:call(API.damage)
    if damage and damage:get_type_definition():is_a("app.cDamageParamEm")
        and not damage:call(API.has_status, dead) and spawn(wp, p, info) then
        state.hits = state.hits + 1
        state.delay = param.InsectTornadoInterval
    end
end

-- evAttackPreProcess (0xea4e34, 0xea4f87) scales marked attacks by the time between hits.
local function auto_attack(insect, info)
    local id = insect:get_field("_ActionController"):call(core.API.current_action)
    if not id or sdk.get_native_field(id, action_id, "_Category") ~= auto[1]
        or sdk.get_native_field(id, action_id, "_Index") ~= auto[2] then
        return
    end

    local hit = info:call(API.attack)
    if not hit or not hit:get_type_definition():is_a("app.cAttackParamPl") then
        return
    end

    local apart = hit:get_field("_IsHitDiffArenaArea")
    if apart and sdk.get_native_field(apart, optional, "_HasValue") and sdk.get_native_field(apart, optional, "_Value") then
        return
    end

    local field = auto_rate[insect:call(API.kind)]
    local rate = field and insect:get_field("_ActionParam"):get_field(field)
    if rate and rate ~= 1 then
        hit:set_field("_Attack", hit:get_field("_Attack") * rate)
    end
end

local function install_hits(wp)
    local hit

    if API.prepare then
        sdk.hook(sdk.find_type_definition("app.Wp10Insect"):get_method(API.prepare), function(args)
            local p = wp.player()
            if p then
                local insect = sdk.to_managed_object(args[2])
                if core.same(wp.get_insect(p), insect) then
                    local storage = thread.get_hook_storage()
                    storage.insect, storage.info = insect, sdk.to_managed_object(args[3])
                end
            end
        end, function(retval)

            local storage = thread.get_hook_storage()
            if storage.info and sdk.to_int64(retval) & 0xffffffff == success then
                core.guard("Kinsect auto attack", auto_attack, storage.insect, storage.info)
            end

            return retval
        end)
    end

    if API.hit then
        sdk.hook(sdk.find_type_definition("app.Wp10Insect"):get_method(API.hit), function(args)
            hit = nil

            if wp.insect and wp.player() and core.same(wp.insect, sdk.to_managed_object(args[2])) then
                hit = sdk.to_managed_object(args[3])
            end
        end, function(retval)

            if hit and wp.drill then
                core.guard("Kinsect powder", insect_hit, wp, wp.player(), hit)
            end

            hit = nil
            return retval
        end)
    end

    if API.dust then
        sdk.hook(sdk.find_type_definition("app.cHunterWp10Handling"):get_method(API.dust), function(args)
            local p = wp.player()
            if hit and p and core.same(p.handling, sdk.to_managed_object(args[2]))
                and core.guard("Kinsect dust", spawn, wp, p, hit) then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end)
    end
end

-- mcShellPlWp10Dust.evDmgProcess (0x91bb690). The fourth mark is a sensor.
local function check(wp, cloud, info, before)
    if cloud.expired or cloud.hit then
        return failure
    end

    local attack = info:call(API.attack)
    if not attack or not attack:get_type_definition():is_a("app.cAttackParamPl") or attack:get_field("_WeaponType") ~= wp.type then
        if not before then
            return pass
        end

        return
    end

    local source = attack:call(API.source)
    local row = source and data.powder_hits[source:call(API.index)]
    local mark = row and row[2] == attack:get_field("_GeneralValue1") and row[1]

    if before then
        if mark == 4 and attack:get_field("_IsSensor") then
            return success
        end

        return
    end

    if not mark or mark < 1 or mark > 4 then
        return pass
    end

    local object = info:call(API.attacker)
    local owner = object and hunter:call(nil, key:call(nil, object))
    local at = owner and owner:call(core.API.handling) and position(cloud)
    if at then
        centers[#centers + 1] = at
        cloud.hit = true
    end

    return success
end

local function damage_hook(wp, method, before)
    if not method then
        return
    end

    local result

    sdk.hook(sdk.find_type_definition("app.mcShellPlWp10Dust"):get_method(method), function(args)
        result = nil
        local cloud = clouds[sdk.to_int64(args[2])]
        if cloud and wp.player() then
            result = core.guard("powder hit", check, wp, cloud, sdk.to_managed_object(args[3]), before)
            if result and not (before and result == success) then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end
    end, function(retval)

        if before and result == success and sdk.to_int64(retval) & 0xffffffff ~= pass then
            return retval
        end

        return result and sdk.to_ptr(result) or retval
    end)
end

-- mcShellPlWp10DustIgnite.onStart (0x99e20ef). Marks use a strict distance check.
local function catch_marks(pos)
    local manager = sdk.get_managed_singleton("app.PlayerManager")
    local empty = ValueType.new(sdk.find_type_definition("System.Nullable`1<System.Int32>"))
    local marks = manager and manager:call(API.marks, marking, empty, empty)
    local items = marks and marks:get_field("_items")
    if not items then
        return
    end

    for i = 0, marks:get_field("_size") - 1 do
        local entry = items:get_element(i)
        local mark = entry and entry:call(API.shell)
        local at = mark and transform(mark)
        if at and (at:call(core.API.transform_position) - pos):length() < param.DustBreakLength then
            local part = shell.component(mark, "app.mcShellPlWp10Marking")
            if part then
                caught[part:get_address()] = true
            end
        end
    end
end

local function clear_mark(args)
    local key = sdk.to_int64(args[2])
    local part = caught[key] and sdk.to_managed_object(args[2])
    if part and part:get_field("_IsSetupSuccessed") then
        caught[key] = nil
        shell.destroy(part:call(API.mark_shell), consumed)
    end
end

-- mcShellPlWp10Dust.createChildIgniteShell (0x91bb8a0).
local function detonate(cloud)
    local parent = cloud.part:get_field("_CallChildShellComponent")
    local at = transform(cloud.shell)
    if not at or not parent then
        return
    end

    parent:call(API.mark, cloud.value)
    parent:call(API.level, cloud.level)
    local id = tier(cloud.level)

    -- Mask 4 suppresses callBodyFx for the higher tiers (0x91bb9c7, 0x99e2389, base 0x4a108ec).
    local info = shell.info(at:call(core.API.transform_position), at:call(API.rotation), id and 4)
    local child = parent:call(API.child, info, 0)
    local ignition = child and shell.component(child, "app.mcShellPlWp10DustIgnite")
    if ignition then
        ignitions[ignition:get_address()] = { kind = cloud.kind, level = cloud.level, value = cloud.value }
        core.guard("powder marks", catch_marks, at:call(core.API.transform_position))

        if id then
            if id == 2 then
                local cue = data.powder_sound
                sound.parameter(cue.id, cue.value, cue.duration, cue.reset)
            end

            extra(child, id, false)
        end
    end

    end_loop(cloud)
    shell.destroy(cloud.shell, consumed)
end

-- mcShellPlWp10DustIgnite.evAtkPreProcess (0x99e25a0).
local function scale(p, ignition, info)
    local hit = info:call(API.attack)
    if not hit or not hit:get_type_definition():is_a("app.cAttackParamPl") then
        return
    end

    local status = p.hunter:call(core.API.hunter_context):call(API.status)
    local weapon = status:call(API.power):call(API.weapon)
    local list = param.DustAddAttackInfoList
    local row = list[math.min(ignition.level, #list)]
    hit:set_field("_Attack", hit:get_field("_Attack") + weapon * row.AddValue * 0.01)
    hit:set_field(attr[ignition.kind], ignition.value * row.AttrValueRate)
end

local function ignite_hook(wp)
    if not API.ignite then
        return
    end

    local ignition, info

    sdk.hook(sdk.find_type_definition("app.mcShellPlWp10DustIgnite"):get_method(API.ignite), function(args)
        ignition = ignitions[sdk.to_int64(args[2])]
        info = ignition and sdk.to_managed_object(args[3])
    end, function(retval)

        if ignition and info and wp.player() then
            core.guard("powder effect", scale, wp.player(), ignition, info)
        end

        ignition, info = nil, nil
        return retval
    end)
end

local function reached(cloud)
    if #centers == 0 then
        return false
    end

    local at = position(cloud)

    for _, pos in ipairs(centers) do
        if at and (pos - at):length() <= param.DustBreakLength then
            return true
        end
    end
end

-- The dust timer expires at 0xc8270b. FadeRate reads the shell timer paused at 0x607cef8.
-- cEffectItem.update (base game 0x99bdde0) ends a loop that was not requested again this frame.
function powder.update()
    for id, cloud in pairs(clouds) do
        if not cloud.expired then
            if cloud.hit or reached(cloud) then
                clouds[id] = nil
                detonate(cloud)
            elseif shell.timing(cloud.shell) >= param.DustLifeSec then
                end_loop(cloud)
                cloud.expired = true
            elseif cloud.tier then
                cloud.loop = extra(cloud.shell, cloud.tier, true)
            end
        end
    end

    if #centers > 0 then
        centers = {}
    end
end

local function forget(owner, method, entries)
    if method then
        sdk.hook(sdk.find_type_definition(owner):get_method(method), function(args)
            entries[sdk.to_int64(args[2])] = nil
        end)
    end
end

function powder.install(wp)
    install_hits(wp)
    damage_hook(wp, API.pre, true)
    damage_hook(wp, API.process, false)
    ignite_hook(wp)

    if API.marking then
        sdk.hook(sdk.find_type_definition("app.mcShellPlWp10Marking"):get_method(API.marking), function(args)
            if next(caught) then
                core.guard("powder mark", clear_mark, args)
            end
        end)
    end

    -- mcShellPlWp10Marking.onStart resets the caught flag (beta 0x606369f). onDestroy is a shared ret.
    forget("app.mcShellPlWp10Marking", API.start_marking, caught)
    forget("app.mcShellPlWp10Dust", API.destroy, clouds)
    forget("app.mcShellPlWp10DustIgnite", API.end_ignite, ignitions)
end

function powder.leave()
    for id in pairs(caught) do
        caught[id] = nil
    end

    for id, cloud in pairs(clouds) do
        clouds[id] = nil
        end_loop(cloud)
        shell.destroy(cloud.shell)
    end

    for id in pairs(ignitions) do
        ignitions[id] = nil
    end

    centers = {}
end

return powder
