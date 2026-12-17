local core = require("ascendance.core")
local fx = require("ascendance.fx")
local shell = require("ascendance.shell")
local sound = require("ascendance.sound")
local data = require("ascendance.data.wp10")
local param = data.param
local powder = {}

local DUST_STYLES = {
    [0] = { group = "Group_3", color = 0xff004aff }, -- Blast
    [1] = { group = "Group_2", color = 0xff4fff89 }, -- Heal
    [2] = { group = "Group_1", color = 0xff55e3ff }, -- Paralysis
    [3] = { group = "Group_0", color = 0xffd7435c }, -- Poison
}

local DUST_LOOP_EFX = {
    [0] = "Art/VFX/EffectEditor/Weapon/it10/11_it10_520.efx",
    [1] = "Art/VFX/EffectEditor/Weapon/it10/11_it10_521.efx",
    [2] = "Art/VFX/EffectEditor/Weapon/it10/11_it10_522.efx",
}

local DUST_IGNITE_EFX = {
    [0] = "Art/VFX/EffectEditor/Weapon/it10/11_it10_530.efx",
    [1] = "Art/VFX/EffectEditor/Weapon/it10/11_it10_531.efx",
    [2] = "Art/VFX/EffectEditor/Weapon/it10/11_it10_532.efx",
}

local API = core.api {
    hit = { "app.Wp10Insect", "evAttackPostProcess(app.HitInfo)" },
    dust = { "app.cHunterWp10Handling", "createDust(app.Wp10InsectDef.INSECT_DUST_TYPE, via.vec3, via.Quaternion)" },
    kind = { "app.Wp10Insect", "get_DustType()" },
    blast = { "app.Wp10Insect", "getGrowParam_ExplodeDust()" },
    heal = { "app.Wp10Insect", "getGrowParam_HealDust()" },
    paralysis = { "app.Wp10Insect", "getGrowParam_ParalysisDust()" },
    poison = { "app.Wp10Insect", "getGrowParam_PoisonDust()" },
    value = { "app.mcShellPlWp10Dust", "setDustValue(System.Single)" },
    attach = { "app.mcShellMeshAttach", "setupManualMeshConst(app.HitInfo)" },
    attach_update = { "app.mcShellMeshAttach", "update" },
    attach_late = { "app.mcShellMeshAttach", "lateUpdate" },
    attach_invisible = { "app.mcShellMeshAttachBase", "invisible" },
    pos = { "app.HitInfo", "get_Position()" },
    owner = { "app.HitInfo", "get_DamageOwner()" },
    actual_owner = { "app.HitInfo", "getActualDamageOwner()" },
    damage_obj = { "app.HitInfo", "get_DamageObj()" },
    damage_joint_a = { "app.HitInfo", "get_DamageJointA()" },
    obj_name = { "via.GameObject", "get_Name()" },
    set_draw_self = { "via.GameObject", "set_DrawSelf(System.Boolean)" },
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
    set_position = { "via.Transform", "set_Position(via.vec3)" },
    joints = { "via.Transform", "get_Joints()" },
    joint_pos = { "via.Joint", "get_Position()" },
    joint_rot = { "via.Joint", "get_Rotation()" },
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
local clouds, ignitions, centers = {}, {}, {}
local mesh_clouds = {}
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

local function inv_turned(q, v)
    return core.turned({ x = -q.x, y = -q.y, z = -q.z, w = q.w }, v)
end

local function nearest_joint(enemy, pos)
    if not enemy or not API.joints or not API.joint_pos or not API.joint_rot then
        return nil
    end

    local ok, valid = pcall(function() return enemy:call(API.valid) end)
    if not ok or not valid then
        return nil
    end

    local tf = enemy:call(core.API.object_transform)
    local list = tf and tf:call(API.joints)
    if not list then
        return nil
    end

    local best, best_d
    local count = (list.get_size and list:get_size()) or (list.call and list:call("get_Count")) or 0
    for i = 0, count - 1 do
        local j = (list.get_element and list:get_element(i)) or (list.call and list:call("get_Item", i))
        local jp = j and j:call(API.joint_pos)
        if jp then
            local d = (jp - pos):length()
            if not best_d or d < best_d then
                best, best_d = j, d
            end
        end
    end

    return best
end

-- When Kinsect hits an EnemyScarCollider, HitInfo.DamageJointA is nil and mcShellMeshAttach's
-- MeshIntersectionQuery either pulls the dust ~1m inside the monster mesh or leaves _IsSetupSuccessed=false
-- so mcShellMeshAttachBase.invisible() hides the cloud every frame. Anchor directly to the nearest monster
-- skeleton joint (with dmg_obj Transform fallback) and bypass mcShellMeshAttach update/invisible.
local function make_scar_anchor(enemy, dmg_obj, pos)
    local anchor = {}

    local joint = nearest_joint(enemy, pos)
    if joint then
        local jp = joint:call(API.joint_pos)
        local jr = joint:call(API.joint_rot)
        if jp and jr then
            anchor.joint = joint
            anchor.joint_offset = inv_turned(jr, pos - jp)
        end
    end

    if dmg_obj and dmg_obj:call(API.valid) then
        local tf = dmg_obj:call(core.API.object_transform)
        if tf then
            local p0 = tf:call(core.API.transform_position)
            local r0 = tf:call(API.rotation)
            if p0 and r0 then
                anchor.obj = dmg_obj
                anchor.obj_offset = inv_turned(r0, pos - p0)
            end
        end
    end

    return (anchor.joint or anchor.obj) and anchor or nil
end

local function sync_anchor(cloud)
    local anchor = cloud.anchor
    if not anchor or not API.set_position then
        return
    end

    local shell_tf = transform(cloud.shell)
    if not shell_tf then
        return
    end

    if anchor.joint then
        local ok, jp = pcall(function() return anchor.joint:call(API.joint_pos) end)
        local ok2, jr = pcall(function() return anchor.joint:call(API.joint_rot) end)
        if ok and ok2 and jp and jr then
            shell_tf:call(API.set_position, jp + core.turned(jr, anchor.joint_offset))
            return
        end
    end

    if anchor.obj then
        local ok, valid = pcall(function() return anchor.obj:call(API.valid) end)
        if ok and valid then
            local tf = anchor.obj:call(core.API.object_transform)
            if tf then
                local p0 = tf:call(core.API.transform_position)
                local r0 = tf:call(API.rotation)
                if p0 and r0 then
                    shell_tf:call(API.set_position, p0 + core.turned(r0, anchor.obj_offset))
                    return
                end
            end
        else
            anchor.obj = nil
        end
    end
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
    if cloud.fx_loop then
        fx.kill(cloud.fx_loop)
        cloud.fx_loop = nil
    end

    if cloud.loop then
        cloud.loop:call(API.stop)
        cloud.loop = nil
    elseif cloud.effects and not cloud.tier then
        cloud.effects:call(API.finish, loop)
    end
end

local function play_dust_fx(object, kind, path, looping)
    local style = DUST_STYLES[kind]
    local at = style and path and transform(object)
    if not at then
        return nil
    end

    local externs = {
        { name = "COLOR", type = 1, value = 1.0, bool = 1.0, color = style.color },
    }
    if looping then
        externs[#externs + 1] = { name = "FadeRate", type = 2, value = 1.0, bool = 1.0, color = 0xffffffff }
    end

    local handle = fx.play {
        path = path,
        group = style.group,
        parent = at,
        detached = not looping,
        kind = "weapon",
        externs = externs,
    }
    if handle and looping then
        handle.loop = true
    end
    return handle
end

-- mcShellPlWp10Dust.onStart (0x607ce81) and addLv (0x5f52cf0).
-- Base game EffectParam/Wp10Dust*.user lacks EX_A/B/C entries, so callShellExEffect plays nothing for merged tiers;
-- render the mod's 11_it10_520/521/522.efx directly via fx.play parented to the dust shell Transform.
local function add_level(cloud)
    cloud.level = cloud.level + 1
    shell.set_time(cloud.shell, 0, param.DustLifeSec + 5)
    local next = tier(cloud.level)
    if next ~= cloud.tier then
        end_loop(cloud)
        cloud.tier = next
        cloud.fx_loop = play_dust_fx(cloud.shell, cloud.kind, DUST_LOOP_EFX[next], true)
    elseif cloud.fx_loop then
        fx.set_value(cloud.fx_loop, "FadeRate", 1.0)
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
    local enemy = (API.actual_owner and info:call(API.actual_owner)) or info:call(API.owner)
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

        local joint_a = API.damage_joint_a and info:call(API.damage_joint_a)
        local dmg_obj = API.damage_obj and info:call(API.damage_obj)
        local dmg_name = dmg_obj and API.obj_name and dmg_obj:call(API.obj_name)
        local is_scar = not joint_a or (type(dmg_name) == "string" and dmg_name:find("Scar", 1, true) ~= nil)
        local anchor = is_scar and make_scar_anchor(enemy, dmg_obj, pos) or nil
        local mesh = shell.component(object, "app.mcShellMeshAttach")

        if not anchor and mesh then
            mesh:call(API.attach, info)
        end

        local mesh_addr = mesh and mesh:get_address() or nil
        cloud = { part = part, shell = object, kind = kind, level = 0, value = value, enemy = enemy,
            effects = object:get_field("_CallEffectComponent"), anchor = anchor, mesh_addr = mesh_addr }
        clouds[part:get_address()] = cloud
        if mesh_addr then
            mesh_clouds[mesh_addr] = cloud
        end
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

local function install_hits(wp)
    local hit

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

            play_dust_fx(child, cloud.kind, DUST_IGNITE_EFX[id], false)
        end
    end

    end_loop(cloud)
    if cloud.mesh_addr then
        mesh_clouds[cloud.mesh_addr] = nil
    end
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
function powder.update()
    for id, cloud in pairs(clouds) do
        if not cloud.expired then
            sync_anchor(cloud)
            if cloud.hit or reached(cloud) then
                clouds[id] = nil
                detonate(cloud)
            else
                local elapsed = shell.timing(cloud.shell)
                if elapsed >= param.DustLifeSec then
                    end_loop(cloud)
                    cloud.expired = true
                elseif cloud.fx_loop and param.DustFadeStartSec and param.DustFadeStartSec > 0 then
                    local left = param.DustLifeSec - elapsed
                    if left < param.DustFadeStartSec then
                        fx.set_value(cloud.fx_loop, "FadeRate", math.max(0, left / param.DustFadeStartSec))
                    end
                end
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

local function install_mesh_attach_guards()
    local function skip_anchored(owner, method)
        if not method then
            return
        end

        local td = sdk.find_type_definition(owner)
        local m = td and td:get_method(method)
        if not m then
            return
        end

        sdk.hook(m, function(args)
            local cloud = mesh_clouds[sdk.to_int64(args[2])]
            if cloud and cloud.anchor then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end)
    end

    skip_anchored("app.mcShellMeshAttach", API.attach_update)
    skip_anchored("app.mcShellMeshAttach", API.attach_late)

    if API.attach_invisible then
        local td = sdk.find_type_definition("app.mcShellMeshAttachBase")
        local m = td and td:get_method(API.attach_invisible)
        if m then
            sdk.hook(m, function(args)
                local cloud = mesh_clouds[sdk.to_int64(args[2])]
                if not cloud then
                    return
                end

                if cloud.anchor then
                    return sdk.PreHookResult.SKIP_ORIGINAL
                end

                local mesh = sdk.to_managed_object(args[2])
                if mesh and (mesh:get_field("_MeshQueryFrameCount") or 0) >= 6 then
                    local at = position(cloud)
                    local rescued = at and make_scar_anchor(cloud.enemy, nil, at)
                    if rescued then
                        cloud.anchor = rescued
                        local obj = cloud.shell and cloud.shell:call(API.object)
                        if obj and API.set_draw_self then
                            obj:call(API.set_draw_self, true)
                        end
                        return sdk.PreHookResult.SKIP_ORIGINAL
                    end
                end
            end)
        end
    end
end

function powder.install(wp)
    install_hits(wp)
    install_mesh_attach_guards()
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
    if API.destroy then
        sdk.hook(sdk.find_type_definition("app.mcShellPlWp10Dust"):get_method(API.destroy), function(args)
            local id = sdk.to_int64(args[2])
            local cloud = clouds[id]
            if cloud then
                end_loop(cloud)
                if cloud.mesh_addr then
                    mesh_clouds[cloud.mesh_addr] = nil
                end
            end
            clouds[id] = nil
        end)
    end
    forget("app.mcShellPlWp10DustIgnite", API.end_ignite, ignitions)
end

function powder.leave()
    for id in pairs(caught) do
        caught[id] = nil
    end

    for id, cloud in pairs(clouds) do
        clouds[id] = nil
        if cloud.mesh_addr then
            mesh_clouds[cloud.mesh_addr] = nil
        end
        end_loop(cloud)
        shell.destroy(cloud.shell)
    end

    for id in pairs(mesh_clouds) do
        mesh_clouds[id] = nil
    end

    for id in pairs(ignitions) do
        ignitions[id] = nil
    end

    centers = {}
end

return powder
