local core = require("ascendance.core")
local shell = require("ascendance.shell")
local data = require("ascendance.data.wp07")

local shells = {}

local API = core.api {
    weapon = { "app.HunterCharacter", "get_Weapon()" },
    support = { "app.Weapon", "get_WeaponMotion()" },
    copy = { "System.Array", "Copy(System.Array, System.Array, System.Int32)" },
    game_object = { "app.Weapon", "get_GameObject()" },
    up = { "via.Transform", "get_AxisY()" },
    forward = { "via.Transform", "get_AxisZ()" },
    origin = { "ace.cShellShootingInfoBase", "get_StartPos()" },
    set_origin = { "ace.cShellShootingInfoBase", "set_StartPos(System.Nullable`1<via.vec3>)" },
    cast = { "app.AppRaycastManager",
        "castRayImmediate(app.RAY_CAST_TYPE, via.vec3, via.vec3, System.Action`1<via.physics.CastRayResult>)" },
    points = { "via.physics.CastRayResult", "get_NumContactPoints()" },
    point = { "via.physics.CastRayResult", "getContactPoint(System.UInt32)" },
    status = { "app.cHunterContext", "get_HunterStatus()" },
    attack = { "app.cHunterStatus", "get_AttackPower()" },
    attr = { "app.cHunterAttackPower", "get_CurrentAttrPower()" },
    artillery = { "app.cHunterSkill", "getSkillArtilleryFireAttackAddWp07Shot()" },
    kind = { "app.cHunterWp07Handling", "get_ShellType()" },
    shoot = { "app.cHunterWp07Handling", "shootShell(System.Boolean)" },
    pile = { "app.cHunterWp07Handling", "shootPileShell(System.Boolean, System.Boolean)" },
    burst = { "app.cHunterWp07Handling", "setupFullBurst(app.Wp07Def.cFullBurstInfo)" },
    init = { "app.Wp07Def.cFullBurstInfo", ".ctor()" },
    create = { "app.Weapon", "createShell(System.Int32, app.cShellShootingInfo, System.Action`1<ace.ShellBase>)" },
    post = { "app.cHunterWp07Handling", "onShell_PostShoot(app.AppShell)" },
    setup = { "app.mcShellPlWp07Shot", "onSetup()" },
    update = { "app.mcShellPlWp07Shot", "update(System.Single)" },
    life_end = { "app.mcShellPlWp07Shot", "onLifeEnd()" },
    destroy = { "app.mcShellPlWp07Shot", "onDestroy()" },
    mark = { "app.mcShellPlWp07Shot", "setMarkedValue(System.Single)" },
    parameter = { "app.mcShellCallEffect", "setCommonEffectExternParameter(app.AppShellDef.COMMON_EFFECT_TYPE, System.String, System.Single)" },
    extra = { "app.mcShellCallEffect", "setExEffectExternParameter(app.AppShellDef.EX_EFFECT_TYPE, System.String, System.Single)" },
    object = { "ace.mcShellBase", "get_Shell()" },
    parent = { "ace.ShellBase", "get_ParentShell()" },
    hash = { "ace.ShellBase", "get_NameHash()" },
    id = { "app.AppShell", "get_ShellUniqueIndex()" },
    hit = { "app.cHunterWp07Handling", "doOnHit_AttackPre(app.HitInfo, System.Boolean, System.Boolean)" },
    owner = { "app.HitInfo", "get_AttackOwner()" },
    param = { "app.HitInfo", "get_AttackData()" },
    count = { "app.HitInfo", "get_MultiHitCount()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
}

local burst_type = core.enum("app.Wp07Def.FULL_BURST_TYPE", "BF")
local enemy = core.enum("app.RAY_CAST_TYPE", "ATTACK_GET_ENEMY")
local failure = core.enum("app.Hit.RESULT", "FAILURE")
local no_attr = core.enum("app.HitDef.ATTR", "NONE")

local elements = {
    core.enum("app.HitDef.ATTR", "FIRE"),
    core.enum("app.HitDef.ATTR", "WATER"),
    core.enum("app.HitDef.ATTR", "ICE"),
    core.enum("app.HitDef.ATTR", "ELEC"),
    core.enum("app.HitDef.ATTR", "DRAGON"),
}

local conditions = {
    [6] = { core.enum("app.HitDef.CONDITION", "POISON"), "_PoisonDamage" },
    [7] = { core.enum("app.HitDef.CONDITION", "PARALYSE"), "_ParalyseDamage" },
    [8] = { core.enum("app.HitDef.CONDITION", "SLEEP"), "_SleepDamage" },
    [9] = { core.enum("app.HitDef.CONDITION", "BLAST"), "_BlastDamage" },
}

local copy = sdk.find_type_definition("System.Array"):get_method(API.copy)
local saved_layer
local patterns, indices = {}, {}
local stakes = {}

function shells.info(p)
    return data.param.ShellTypes[1 + p.handling:call(API.kind)]
end

function shells.attribute(p)
    local power = p.hunter:call(core.API.hunter_context):call(API.status):call(API.attack)
    return power:get_field("_WeaponAttrType"), power
end

local function active(row)
    return row and row.object:call(API.id) == row.id
end

-- mcShellPlWp07Shot.update (0x5c725be) and onLifeEnd (0x601cb86).
local function apply_heat(row, ending)
    local effect = row.shot:get_field("_CallEffectComponent")
    if not effect then
        return
    end

    if ending then
        effect:call(API.extra, 2, "HeatRate", row.rate)
    else
        for i = 0, 2 do
            effect:call(API.parameter, i, "HeatRate", row.rate)
            effect:call(API.extra, i, "HeatRate", row.rate)
        end
    end
end

local function mark(row, heat)
    if active(row) then
        row.heat = heat
        row.rate = math.min(1, heat / data.param.HeatPileMax)
        row.shot:call(API.mark, heat)
    end
end

function shells.heat(wp, p, kind)
    for _, entry in ipairs(shells.info(p).HeatIncrementInfos) do
        if entry.HeatIncrementType == kind then
            wp.heat = (wp.heat or 0) + entry.HeatIncrement
            break
        end
    end

    if kind == 1 then
        mark(wp.pile_shot, wp.heat)
        mark(wp.pile_const, wp.heat)
    end
end

local function save_layer(p)
    local layers = p.hunter:call(API.weapon):call(API.support):get_field("_LayerInfo")
    saved_layer = saved_layer or sdk.create_managed_array("app.Weapon.cWeaponMotionSupporter.LayerInfo", 1):add_ref()
    copy:call(nil, layers, saved_layer, 1)
    return layers
end

function shells.burst(wp, p)
    if not p.handling:call(wp.api.loaded) or p.handling:call(wp.api.dull) then
        return
    end

    local info = shells.info(p).BoostFinishFullBurstInfo
    if not patterns[info] then
        local pattern = sdk.create_instance("app.Wp07Def.cFullBurstInfo"):add_ref()
        pattern:call(API.init)
        pattern:set_field("_OffsetAngle", Vector2f.new(table.unpack(info.OffsetAngle)))
        pattern:set_field("_ConstOffsetAngle", Vector2f.new(table.unpack(info.ConstOffsetAngle)))
        pattern:set_field("_DelayTime", info.DelayTime)
        patterns[info] = pattern
    end

    -- setupFullBurst(true) skips the ordinary recoil request on layer 0 (0x5fa9c6d).
    local layers = core.guard("Full Burst motion", save_layer, p)
    p.handling:call(API.burst, patterns[info])
    p.handling:set_field("_FullBurstType", burst_type)
    wp.parry_burst = true

    if layers then
        copy:call(nil, saved_layer, layers, 1)
    end
end

function shells.pile(wp, p)
    wp.pile_shot, wp.pile_const = nil, nil
    wp.shot = 80

    core.guard("Wyrmstake", function()
        p.handling:call(API.pile, false, false)
    end)

    wp.shot = nil
end

-- ConstShoot.doUpdate (0x836df40) clears the active RS_PILE_CONST lifetime limit.
function shells.blast(wp)
    local row = wp.pile_const
    if row and stakes[row.shot:get_address()] == row and active(row) then
        shell.set_time(row.object, nil, 0.0)
    end
end

function shells.rapid(wp, p)
    if p.handling:call(wp.api.loaded) and not p.handling:call(wp.api.dull) then
        wp.shot = 83

        core.guard("Wyrmstake Rapid Burst", function()
            p.handling:call(API.shoot, false)
        end)

        wp.shot = nil
        shells.heat(wp, p, 0)
    end
end

local function muzzle(weapon, info, folded)
    local transform = weapon:call(API.game_object):call(core.API.object_transform)
    local start = transform:call(core.API.transform_position)

    if folded then
        local offset = data.param.ShotOffsetFolded
        start = start + transform:call(API.up) * offset[2]
        local dir, length = transform:call(API.forward), offset[3]
        local manager = sdk.get_managed_singleton("app.AppRaycastManager")
        local ray = manager and manager:call(API.cast, enemy, start, start + dir * length, nil)
        for i = 0, (ray and ray:call(API.points) or 0) - 1 do
            length = math.min(length, ray:call(API.point, i):get_field("Distance"))
        end

        info:call(API.set_origin, core.nullable_vec3(start + dir * length))
    else
        local pos = info:call(API.origin)
        if pos and pos:get_field("_HasValue") then
            -- requestBoostFinishFullBurst uses 2.5 instead of the base game's 2 (0x8188fcb).
            local delta = pos:get_field("_Value") - start
            info:call(API.set_origin, core.nullable_vec3(start + delta * (2.5 / 2)))
        end
    end
end

-- Wp07ShellList stores normal, wide and long, then the three child shells.
local function index(wp, p, id, args)
    if id >= 3 and id <= 8 then
        local attr = shells.attribute(p)
        if attr >= 2 and attr <= 9 then
            return 29 + (attr - 2) * 6 + id - 3
        end
    elseif id >= 9 and id <= 11 and wp.parry_burst then
        local weapon, info = sdk.to_managed_object(args[2]), sdk.to_managed_object(args[4])
        core.guard("Full Burst muzzle", muzzle, weapon, info, false)

        -- updateFullBurst fires the offset shell at 0x5c03f05, then the regular shell at 0x5c03cc5.
        weapon:call(API.create, 77 + id - 9, info, nil)
        shells.heat(wp, p, 3)
    elseif id == 15 and wp.shot == 80 then
        -- shootRevolvingSteakPileShell (0xbf74cc9).
        local info = sdk.to_managed_object(args[4])
        if info and info:get_type_definition():is_a("app.cShellShootingInfo") then
            -- shootPileShell borrows VFX_Fire (0x818ad00). set_field releases the old joint name.
            info:add_ref():set_field("StartJointName", sdk.create_managed_string("VFX_Pile"))
        end

        return 80
    elseif id >= 0 and id < 3 and wp.shot == 83 then
        core.guard("Rapid Burst muzzle", muzzle, sdk.to_managed_object(args[2]), sdk.to_managed_object(args[4]), true)
        return 83 + id
    end
end

local function setup(wp, shot)
    local key = shot:get_address()
    stakes[key] = nil
    local object = shot:call(API.object)
    if not object then
        return
    end

    local id = indices[object:call(API.hash)]
    local heat

    if id == 80 and wp.shot == 80 then
        heat = wp.heat or 0
    elseif id == 81 or id == 82 then
        local parent = object:call(API.parent)
        local row = id == 81 and wp.pile_shot or wp.pile_const
        if row and row.index == id - 1 and core.same(row.object, parent) then
            heat = row.heat
        end
    end

    if not heat then
        return
    end

    local row = { object = object, shot = shot, index = id, id = object:call(API.id) }
    mark(row, heat)
    stakes[key] = row

    if id == 80 then
        wp.pile_shot = row
    elseif id == 81 then
        wp.pile_const = row
    end
end

local function melee(s, hit, attack)
    if not s.move or not s.move.MaxHitCount then
        return
    end

    local count = hit:call(API.count)
    if count >= s.move.MaxHitCount then
        s.hitting = false

        return function()
            return sdk.to_ptr(failure)
        end
    end

    for _, entry in ipairs(s.move.OverrideHitStopInfos) do
        if count >= entry.HitCount then
            attack:set_field("_HitStopTypeFixed", entry.HitStopType)
        end
    end
end

local function charged(p, attack, info, level)
    local row = info.ShotAttackInfo.AttackInfoList[level]
    if not row then
        return
    end

    local attr, power = shells.attribute(p)
    if elements[attr] then
        attack:set_field("_AttackAttr", elements[attr])
        local add = power:call(API.attr) * info.EXP_ChargeShot_AttrRate

        -- Artillery applies to all five elements at 0x5ee389c. The base game handles fire at 0x81873fb.
        if elements[attr] ~= elements[1] then
            add = add + p.hunter:call(core.API.skill):call(API.artillery)
        end

        return function()
            attack:set_field("_AttrValue", attack:get_field("_AttrValue") + add + row.AttributeAttack - row.FireAttack)
        end
    end

    local status = conditions[attr]
    if status then
        local value = row.ConditionAttack + power:call(API.attr) * info.EXP_ChargeShot_ConditionRate
        attack:set_field("_AttackAttr", no_attr)
        attack:set_field("_AttackCond", status[1])
        attack:set_field(status[2], value)
    end
end

local function attack_power(attack, raw)
    attack:set_field("_Attack", raw)
    attack:set_field("_OriginalAttackAdjust", raw)
end

local function shell_hit(p, hit, attack)
    local owner = hit:call(API.owner)
    local object = owner and owner:call(API.component, sdk.typeof("app.AppShell"))
    local id = object and indices[object:call(API.hash)]
    if not id then
        return
    end

    local info = shells.info(p)
    local level = 1 + p.handling:get_field("_ShellLevel")

    if id >= 3 and id <= 8 or id >= 29 and id <= 76 then
        return charged(p, attack, info, level)
    elseif id == 82 then
        local shot = shell.component(object, "app.mcShellPlWp07Shot")
        local rate = 1 + (shot and shot:get_field("_MarkedValue") or 0)
        local row = info.ShotAttackInfo.PileBlastAttackInfoList[level]
        if row then
            return function()
                attack_power(attack, row.Attack * rate)
                attack:set_field("_AttrValue", attack:get_field("_AttrValue") + row.FireAttack * (rate - 1))
            end
        end
    elseif id >= 83 and id <= 85 then
        local row = info.ShotAttackInfo.AttackInfoList[level]
        if row then
            attack_power(attack, row.Attack * info.EXP_RevolivingSteak_AtackRate)
            attack:set_field("_AttrValue", row.FireAttack)
        end
    end
end

function shells.step(wp, p)
    if wp.parry_burst and not p.handling:get_field("_IsTriggerFullBurst") then
        wp.parry_burst = nil
    end
end

function shells.hooks(wp)
    for n, hash in ipairs(data.param.ShellHashes) do
        indices[hash] = n - 1
    end

    sdk.hook(sdk.find_type_definition("app.Weapon"):get_method(API.create), function(args)
        local p = wp.player()
        if p and core.same(p.hunter:call(API.weapon), sdk.to_managed_object(args[2])) then
            local target = core.guard("Gunlance shell", index, wp, p, sdk.to_int64(args[3]), args)
            if target then
                args[3] = sdk.to_ptr(target)
            end
        end
    end)

    -- onShell_PostShoot (0x5dadc83) selects ATTACK_PARRY_GET for FULL_BURST_PARRY.
    sdk.hook(sdk.find_type_definition(wp.owner):get_method(API.post), function(args)
        local p = wp.player()
        if p and core.same(p.handling, sdk.to_managed_object(args[2])) then
            local id = indices[sdk.to_managed_object(args[3]):call(API.hash)]
            thread.get_hook_storage().parry = id and id >= 77 and id <= 79
        end
    end, function(retval)

        return thread.get_hook_storage().parry and sdk.to_ptr(1) or retval
    end)

    local shot_type = sdk.find_type_definition("app.mcShellPlWp07Shot")
    sdk.hook(shot_type:get_method(API.setup), function(args)
        if wp.player() then
            thread.get_hook_storage().shot = sdk.to_managed_object(args[2])
        end
    end, function(retval)

        local shot = thread.get_hook_storage().shot
        if shot then
            core.guard("Wyrmstake heat", setup, wp, shot)
        end

        return retval
    end)

    sdk.hook(shot_type:get_method(API.update), function(args)
        local row = stakes[sdk.to_int64(args[2])]
        if row and wp.player() then
            core.guard("Wyrmstake effect", apply_heat, row)
        end
    end)

    sdk.hook(shot_type:get_method(API.life_end), function(args)
        local row = stakes[sdk.to_int64(args[2])]
        if row and row.index == 80 and wp.player() then
            thread.get_hook_storage().stake = row
        end
    end, function(retval)

        local row = thread.get_hook_storage().stake
        if row then
            core.guard("Wyrmstake end effect", apply_heat, row, true)
        end

        return retval
    end)

    sdk.hook(shot_type:get_method(API.destroy), function(args)
        stakes[sdk.to_int64(args[2])] = nil
    end)

    sdk.hook(sdk.find_type_definition(wp.owner):get_method(API.hit), function(args)
        local p = wp.player()
        if not p or not wp.state or not core.same(p.handling, sdk.to_managed_object(args[2])) then
            return
        end

        local hit = sdk.to_managed_object(args[3])
        local attack = hit and hit:call(API.param)
        if attack and attack:get_type_definition():is_a("app.cAttackParamPl") then
            local is_shell = sdk.to_int64(args[4]) & 1 == 1
            thread.get_hook_storage().after = core.guard("Gunlance hit", is_shell and shell_hit or melee,
                is_shell and p or wp.state, hit, attack)
        end
    end, function(retval)

        local after = thread.get_hook_storage().after
        return after and core.guard("Gunlance damage", after) or retval
    end)
end

function shells.reset(wp)
    stakes = {}
    wp.heat, wp.shot, wp.parry_burst, wp.pile_shot, wp.pile_const = nil, nil, nil, nil, nil
end

return shells
