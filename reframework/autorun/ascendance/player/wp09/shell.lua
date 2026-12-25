local core = require("ascendance.core")
local shell = require("ascendance.player.wpcommon.shell")
local weapon = require("ascendance.player.wpcommon.weapon")
local phial = {}

local API = core.api {
    before = { "app.cHunterWp09Handling", "doOnHit_AttackPre(app.HitInfo, System.Boolean, System.Boolean)" },
    after = { "app.cHunterWp09Handling", "doOnHit_AttackPost(app.HitInfo, System.Boolean)" },
    delay = { "app.cHunterWp09Handling", "createDelayHitShell(System.Int32, app.HitInfo, app.cAttackParamPl, System.Boolean)" },
    attack = { "app.HitInfo", "get_AttackData()" },
    target = { "app.HitInfo", "get_DamageObj()" },
    mark = { "app.mcShellCallChildShell", "setMarkedValue(System.Single)" },
    release = { "app.cHunterWp09Handling", "createSuperDischargeShell(System.Boolean)" },
    init = { "app.mcShellPlWp09SuperDischarge", "setChildShellInfo(app.Wp09Def.BIN_TYPE, System.Int32, System.Int32, System.Boolean)" },
    update = { "app.mcShellPlWp09SuperDischarge", "update(System.Single)" },
    object = { "ace.mcShellBase", "get_Shell()" },
    destroy = { "ace.ShellBase", "isRequestDestroy()" },
    children = { "ace.mcShellCallChildShellBase", "createAllChildShells(ace.ShellDef.ShellCallType, ace.cShellShootingInfoBase)" },
    cast = { "app.AppRaycastManager", "castRayImmediate(app.RAY_CAST_TYPE, via.vec3, via.vec3, System.Action`1<via.physics.CastRayResult>)" },
    points = { "via.physics.CastRayResult", "get_NumContactPoints()" },
    point = { "via.physics.CastRayResult", "getContactPoint(System.UInt32)" },
    make = { "app.AppMath", "safeMakeMatrixYZ(via.vec3, via.vec3, via.vec3)" },
    rotate = { "via.matrix", "rotateQuaternion(via.mat4)" },
    facing = { "via.Transform", "get_Rotation()" },
}

local delayed = "app.mcShellPlWp09DischargeConst"
local terrain = core.enum("app.RAY_CAST_TYPE", "SHELL_TO_TERRAIN_WATER_THROUGH")
local grenade = core.enum("app.Wp09Def.BIN_TYPE", "GRENADE")
local sword_hit = core.enum("app.Wp09Def.SHELL_CREATE_MODE", "SWORD_ENHANCED")
local make = sdk.find_type_definition("app.AppMath"):get_method(API.make)
local rotate = sdk.find_type_definition("via.matrix"):get_method(API.rotate)
local custom = sdk.find_type_definition("ace.ShellDef.ShellCallType"):get_field("CUSTOM")

local function mark(item, index)
    local part = item.part
    local over = index < item.over
    local value = part:get_field("_BinType") == grenade and 0 or 10
    local caller = part:get_field("_CallChildShellComponent")
    part:set_field("_IsOverCharged", over)
    caller:call(API.mark, value + (over and 100 or 0))
end

local function sword_blast(wp, p, s, hit, attack)
    local count = s.shell_mode
    local over = s.overcharged or p.handling:get_field("_ActionEnterOverChargedBinNum")
    local object = p.handling:call(API.delay, 12 + count, hit, attack, count == 1 and over > 0)
    if not object then
        return
    end

    s.shell_mode = nil

    if count == 1 then
        return
    end

    local part = shell.component(object, delayed)
    if not part then
        return
    end

    local param = wp.data.param
    part:set_field("_DelayTime", count == 2 and param.BoostSwordEnhance_2_DelayTime or param.BoostSwordEnhance_3_DelayTime)
    part:set_field("_ChildShellNum", count)
    s.overcharged = math.max(0, over - count)

    if over > 0 then
        local item = { shell = object:add_ref(), part = part:add_ref(), over = over, count = count, made = 0, last = 0 }
        mark(item, 0)
        wp.blasts = wp.blasts or {}
        table.insert(wp.blasts, item)
    end
end

local function attack_before(wp, s, hit)
    local attack = hit:call(API.attack)
    local object = hit:call(API.target)
    if attack and attack:get_type_definition():is_a("app.cAttackParamPl") and object and object:read_dword(0x30) & 0x4000 == 0 then
        local rate = wp.data.param.SwordEnhance_AttackRateByBinNum[s.bins + 1]
        attack:set_field("_Attack", attack:get_field("_Attack") * rate)
    end
end

local function attack_after(wp, p, s, hit, is_shell)
    local object = hit:call(API.target)
    if not object or object:read_dword(0x30) & 0x444000 ~= 0x40000 or p.handling:get_field("_Mode") ~= wp.sword then
        return
    end

    local attack = hit:call(API.attack)
    if not attack or not attack:get_type_definition():is_a("app.cAttackParamPl") then
        return
    end

    -- 0xeabb93..0xeabc0d add the phial burst before the ordinary enhanced sword hit.
    if s.shell_mode and not is_shell and p.handling:get_field("_ShellCreateMode") == sword_hit then
        sword_blast(wp, p, s, hit, attack)
    end

    local gain = attack:get_field("_GeneralValue1")
    if wp.enhancement and gain > 0 then
        local storage = thread.get_hook_storage()
        storage.source, storage.gain = attack, gain
        attack:set_field("_GeneralValue1", gain * wp.data.param.SwordEnhance_AddGaugeRate)
    end
end

local function ground(param, at, facing)
    local up = Vector3f.new(0, 1, 0)
    local manager = sdk.get_managed_singleton("app.AppRaycastManager")
    local ray = manager and manager:call(API.cast, terrain, at + up * param.SuperDischarge_TerrainCheckOfsUp,
        at - up * param.SuperDischarge_TerrainCheckOfsDown, nil)
    if ray and ray:call(API.points) > 0 then
        local point = ray:call(API.point, 0)
        at, up = point:get_field("Position"), point:get_field("Normal")
    end

    return at, rotate:call(nil, make:call(nil, up, facing, at))
end

local function remember(wp, part)
    local item = wp.creating
    item.shell = part:call(API.object):add_ref()
    item.part = part:add_ref()
    item.over = part:get_field("_OverChargedShellNum")
    item.kind = part:get_field("_BinType") == grenade and 0 or 10
    item.count = part:get_field("_ChildShellNum")
    item.offsets = wp.data.param["BoostSuperDischarge_" .. item.count .. "_Offset"]
    item.interval = wp.data.param.BoostSuperDischarge_Timer[item.count]
    item.caller = part:get_field("_CallChildShellComponent"):add_ref()
    part:set_field("_CreateTimer", 0.0)
    wp.releases = wp.releases or {}
    wp.releases[part:get_address()] = item
end

-- createBoostSuperDischargeShell (0x6a6bf90) uses shell 12 for the impact and shell 7 for the phials.
function phial.release(wp, p)
    local transform = p.hunter:call(core.API.character_object):call(core.API.object_transform)
    local origin = transform:call(core.API.transform_position)
    local dir = weapon.forward(p)
    local pos, rot = ground(wp.data.param, origin + dir * 3.0, dir)
    shell.create(p, 12, pos, rot)

    wp.creating = { position = origin, rotation = transform:call(API.facing), made = 0, last = 0, time = 0 }
    core.guard("Full Release Discharge", function() p.handling:call(API.release, true) end)
    wp.creating = nil
end

-- mcShellPlWp09SuperDischarge.update (0x87fbab8) advances along the terrain from the preceding explosion.
local function discharge(wp, item, dt)
    item.time = item.time + dt
    local param = wp.data.param
    local elapsed = item.time - param.BoostSuperDischarge_DelayTime
    if elapsed < 0 then
        return true
    end

    local due = item.interval > 0 and math.min(math.floor(elapsed / item.interval), item.count) or item.count
    while item.made < due do
        local offset = Vector3f.new(table.unpack(item.offsets[item.made + 1]))

        if item.made > 0 then
            offset = offset - Vector3f.new(table.unpack(item.offsets[item.made]))
        end

        local at = item.position + core.turned(item.rotation, offset)
        local dir = core.turned(item.rotation, Vector3f.new(0, 0, 1))
        item.position, item.rotation = ground(param, at, dir)
        item.caller:call(API.mark, 1000 + item.kind + (item.over > item.made and 100 or 0))
        item.caller:call(API.children, custom:get_data(nil), shell.info(item.position, item.rotation))
        item.made = item.made + 1
    end

    item.part:set_field("_CreatedShellNum", item.made)

    if item.made == item.count then
        wp.releases[item.part:get_address()] = nil
        shell.destroy(item.shell)
    end

    return true
end

local function done(item)
    if item.shell:call(API.destroy) then
        return true
    end

    local elapsed, limit = shell.timing(item.shell)
    if elapsed < item.last or elapsed >= limit then
        return true
    end

    item.last = elapsed
end

function phial.update(wp)
    if wp.releases then
        for id, item in pairs(wp.releases) do
            if done(item) then
                wp.releases[id] = nil
            end
        end
    end

    local blasts = wp.blasts
    if blasts then
        for i = #blasts, 1, -1 do
            local item = blasts[i]
            local made = item.part:get_field("_CreatedShellNum")
            if done(item) or made >= item.count then
                table.remove(blasts, i)
            elseif made ~= item.made then
                item.made = made
                mark(item, made)
            end
        end
    end
end

function phial.install(wp)
    local handling = sdk.find_type_definition(wp.owner)

    -- cAxeFinishDischargeSlash.doUpdate (0xc2007e3) passes !_IsTransform as the combo flag.
    sdk.hook(handling:get_method(API.release), function(args)
        local s = wp.state
        if s and not s.name and s.class == "cAxeFinishDischargeSlash" and s.transform then
            local p = wp.player()
            if p and wp.ready and core.same(p.handling, sdk.to_managed_object(args[2])) then
                args[3] = sdk.to_ptr(0)
            end
        end
    end)

    sdk.hook(handling:get_method(API.before), function(args)
        local s = wp.state
        if s and s.name == "cBoostSwordEnergySlash" and s.enhanced and s.bins > 0 and sdk.to_int64(args[4]) & 1 == 0 then
            local p = wp.player()
            if p and wp.ready and core.same(p.handling, sdk.to_managed_object(args[2])) then
                core.guard("Mega-condensed Element Slash", attack_before, wp, s, sdk.to_managed_object(args[3]))
            end
        end
    end)

    sdk.hook(handling:get_method(API.after), function(args)
        local s = wp.state
        if s and (s.shell_mode or wp.enhancement) then
            local p = wp.player()
            if p and wp.ready and core.same(p.handling, sdk.to_managed_object(args[2])) then
                core.guard("Charge Blade phial", attack_after, wp, p, s, sdk.to_managed_object(args[3]), sdk.to_int64(args[4]) & 1 ~= 0)
            end
        end
    end, function(retval)

        local storage = thread.get_hook_storage()
        if storage.source then
            storage.source:set_field("_GeneralValue1", storage.gain)
        end

        return retval
    end)

    local super = sdk.find_type_definition("app.mcShellPlWp09SuperDischarge")
    sdk.hook(super:get_method(API.init), function(args)
        if wp.creating then
            thread.get_hook_storage().parent = sdk.to_managed_object(args[2])
        end
    end, function(retval)

        local part = thread.get_hook_storage().parent
        if part and wp.creating then
            core.guard("Charge Blade discharge", remember, wp, part)
        end

        return retval
    end)

    sdk.hook(super:get_method(API.update), function(args)
        local item = wp.releases and wp.releases[sdk.to_int64(args[2])]
        if item and core.guard("Charge Blade discharge", discharge, wp, item, sdk.to_float(args[3])) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)
end

function phial.reset(wp)
    for _, item in pairs(wp.releases or {}) do
        shell.destroy(item.shell)
    end

    wp.creating, wp.releases, wp.blasts = nil, nil, nil
end

return phial
