local core = require("ascendance.core")
local shell = require("ascendance.player.wpcommon.shell")
local weapon = require("ascendance.player.wpcommon.weapon")
local data = require("ascendance.data.wp08")
local phial = {}

local API = core.api {
    pre = { "app.cHunterWp08Handling", "doOnHit_AttackPre(app.HitInfo, System.Boolean, System.Boolean)" },
    flag = { "app.cAttackParamBase", "checkFlag(app.col_user_data.AttackParam.FLAG)" },
    hit = { "app.cHunterWp08Handling", "doOnHit_AttackPost(app.HitInfo, System.Boolean)" },
    attribute = { "app.cHunterWp08Handling", "getOnHitOriginalAttrAttack(app.HitInfo, System.Boolean, app.WeaponDef.ATTR, System.Single)" },
    source = { "app.HitInfo", "get_AttackOwner()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    catalog = { "app.PlayerManager", "get_Catalog()" },
    params = { "app.cPlayerCatalogHolder", "getWeaponActionParam(app.WeaponDef.TYPE)" },
    delay = { "app.cHunterWp08Handling", "createDelayHitShell(System.Int32, app.HitInfo, app.cAttackParamPl)" },
    check = { "app.HunterCharacter", "checkWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    off = { "app.HunterCharacter", "offWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    object = { "app.HitInfo", "get_DamageObj()" },
    attack = { "app.HitInfo", "get_AttackData()" },
    damage = { "app.HitInfo", "get_DamageData()" },
    tag = { "via.GameObject", "get_TagValue()" },
    find = { "app.EnemyManager", "findEnemy_UniqueIndex(System.Int32)" },
    valid = { "app.cEnemyManageInfo", "get_ContextValid()" },
    browser = { "app.cEnemyManageInfo", "get_Browser()" },
    status = { "ace.Bitset", "isOn(System.Int32)" },
    zero = { "app.cEnemyBrowser", "get_IsHealthZero()" },
    boss = { "app.cEnemyBrowser", "get_IsBoss()" },
    set_tag = { "app.cHunterWp08Handling", "setShellEffectEpvTagNameHash(ace.ShellBase)" },
    tag_hash = { "app.mcShellCallEffect", "get_TagNameHash()" },
    effect = { "app.mcShellPlWp08", "setEpvTagNameHash(System.UInt32)" },
    hash = { "ace.ShellBase", "get_NameHash()" },
    destroy = { "ace.ShellBase", "isRequestDestroy()" },
    child = { "ace.mcShellCallChildShellBase", "createAllChildShells(ace.ShellDef.ShellCallType, ace.cShellShootingInfoBase)" },
    custom = { "app.mcShellCallEffect", "callCustomFx(via.vec3, via.Quaternion)" },
    go = { "via.Component", "get_GameObject()" },
    rotation = { "via.Transform", "get_Rotation()" },
}

local skip = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP08_DISABLE_SWORD_ADD_HIT")
local dead = core.enum("app.cDamageParamEm.STATUS_BIT", "DEAD")
local custom = core.enum("ace.ShellDef.ShellCallType", "CUSTOM")
local param = data.param
local pending = {}

local rate = {
    [1] = { "_Bin_Element_AwakeShellElementRate", param.Bin_Element_Sword_SwitchFollowShellElementRate },
    [2] = { "_Bin_Dragon_AwakeShellElementRate", param.Bin_Dragon_Sword_SwitchFollowShellElementRate },
    [4] = { "_Bin_Paralyse_AwakeShellParalyseRate", param.Bin_Paralyse_Sword_SwitchFollowShellParalyseRate },
    [5] = { "_Bin_Poison_AwakeShellPoisonRate", param.Bin_Poison_Sword_SwitchFollowShellPoisonRate },
}

-- getOnHitOriginalAttrAttack (0x635e880). Slot 19 shares the base game's additional-hit type.
local function attribute(wp, p, info)
    local kind = p.handling:get_field("_BinType")
    local field = rate[kind]
    if not field then
        return
    end

    local source = info:call(API.source)
    local object = source and source:call(API.component, sdk.typeof("app.AppShell"))
    local follow = object and object:call(API.hash) == param.ShellHashes[20]
    if not follow and kind ~= 2 then
        return
    end

    local catalog = sdk.get_managed_singleton("app.PlayerManager"):call(API.catalog)
    local settings = catalog:call(API.params, wp.type)
    if not settings or not settings:get_type_definition():is_a("app.user_data.Wp08ActionParam") then
        return
    end

    local state = { changes = {} }
    thread.get_hook_storage().phial = state

    if follow then
        weapon.replace(state, settings, field[1], field[2])
    else
        weapon.replace(state, settings, "_Bin_Dragon_AwakeShellElementRate", param.Bin_Dragon_AwakeShellElementRate)
        weapon.replace(state, settings, "_Bin_Dragon_DischargeSwitchShellElementRate", param.Bin_Dragon_DischargeSwitchShellElementRate)
    end
end

-- setShellEffectEpvTagNameHash (0x5e21785) selects the phial on the SWITCH_FOLLOW_SLASH_BLAST child.
local function follow_effect(object)
    local hash = object:call(API.hash)
    if hash ~= param.ShellHashes[18] and hash ~= param.ShellHashes[20] then
        return
    end

    local mini = shell.component(object, "app.mcShellPlWp08")
    local caller = mini and mini:get_field("_CallEffectComponent")
    local tag = caller and param.SwitchFollowTags[caller:call(API.tag_hash)]
    if tag then
        mini:call(API.effect, tag)
    end
end

local function contact(wp, p, s, info)
    local object = info:call(API.object)
    if not object or object:call(API.tag) & 0x444000 ~= 0x40000 then
        return
    end

    if s.name == "cBoostAction" then
        s.hit = true
    end

    if wp.axe(p) then
        return
    end

    local attack, damage = info:call(API.attack), info:call(API.damage)
    if not attack or not attack:get_type_definition():is_a("app.cAttackParamPl")
        or not damage or not damage:get_type_definition():is_a("app.cDamageParamEm") then
        return
    end

    local manager = sdk.get_managed_singleton("app.EnemyManager")
    local enemy = manager and manager:call(API.find, damage:get_field("UniqueIndex"))
    local browser = enemy and enemy:call(API.valid) and enemy:call(API.browser)
    if not browser then
        return
    end

    -- The stab checks the hit's DEAD bit (0x5e202f7). Shells check current health (0x5d2abd5).
    if s.dash then
        if not damage:get_field("StatusBit"):call(API.status, dead) and browser:call(API.boss) then
            s.dash_hit = true
        end

        return
    elseif browser:call(API.zero) then
        return
    end

    return { p = p, state = s, info = info, attack = attack }
end

-- cHunterWp08Handling.doOnHit_AttackPost (0x5e20601)
local function spawn(wp, hit)
    local p, s = hit.p, hit.state
    local index

    if s.name == "cBoostAction" then
        index = 20
    elseif not wp.awake(p) then
        return
    elseif s.name == "cSwordBoostSwitchFollowAttack" then
        index = 18
    elseif p.handling:get_field("_SwordAddConstShellNum") == 0 then
        index = 22
        p.handling:set_field("_SwordAddConstShellNum", 1)
    else
        return
    end

    s.shell_hit = true
    local object = p.handling:call(API.delay, index, hit.info, hit.attack)
    local mini = index == 20 and object and shell.component(object, "app.mcShellPlWp08")
    if mini then
        pending[#pending + 1] = { object = object:add_ref(), mini = mini:add_ref(), mark = -1, last = 0 }
    end
end

function phial.blast()
    for _, burst in ipairs(pending) do
        if burst.mark < 0 then
            burst.mark = 0.01
        end
    end
end

-- mcShellPlWp08.update (0xe89b21). The final hit is a lifespan child.
local function tick(burst)
    local object = burst.object
    if object:call(API.destroy) or object:call(API.hash) ~= param.ShellHashes[21] then
        return true
    end

    if burst.mark < 0 then
        shell.set_time(object, 0)
        return false
    end

    local elapsed, limit = shell.timing(object)
    if elapsed < burst.last or elapsed >= limit then
        return true
    end

    burst.last = elapsed
    local delay, count = param.SwordBoostActionShell_DelayTime, param.SwordBoostActionShell_ShellHitNum
    local step = (limit - delay) / count
    while burst.mark < count - 1 and elapsed - delay >= (burst.mark + 1) * step do
        burst.mark = burst.mark + 1
        local caller = burst.mini:get_field("_CallChildShellComponent")
        if caller then
            caller:call(API.child, custom, nil)
        end

        local fx = burst.mini:get_field("_CallEffectComponent")
        if fx and burst.mark < 2 then
            local transform = object:call(API.go):call(core.API.object_transform)
            fx:call(API.custom, transform:call(core.API.transform_position), transform:call(API.rotation))
        end
    end

    return burst.mark >= count - 1
end

function phial.update()
    for i = #pending, 1, -1 do
        if tick(pending[i]) then
            table.remove(pending, i)
        end
    end
end

function phial.reset()
    pending = {}
end

local multi = core.enum("app.col_user_data.AttackParam.FLAG", "USE_MULTI_HIT")
local float = core.enum("app.Hit.HIT_MARK_EXTERN_PARAMETER_TYPE", "FLOAT")

-- doOnHit_AttackPre, beta 0x5fec638
local function multi_hit(info)
    local attack = weapon.player_attack(info)
    if not attack or not attack:call(API.flag, multi) then
        return
    end

    weapon.hit_mark(attack, "IsMultiple", float, 1.0)
end

function phial.hooks(wp)
    local owner = sdk.find_type_definition(wp.owner)
    sdk.hook(owner:get_method(API.pre), function(args)
        local p, s = wp.player(), wp.state
        if p and s and (s.name == "cBoostAction" or s.name == "cBoostAction0Attack")
            and core.same(p.handling, sdk.to_managed_object(args[2])) then
            core.guard("Switch Axe hit effect", multi_hit, sdk.to_managed_object(args[3]))
        end
    end)

    sdk.hook(owner:get_method(API.set_tag), function(args)
        local p = wp.player()
        if p and wp.ready and core.same(p.handling, sdk.to_managed_object(args[2])) then
            thread.get_hook_storage().shell = sdk.to_managed_object(args[3])
        end
    end, function(result)

        local object = thread.get_hook_storage().shell
        if object then
            core.guard("Switch Axe follow-up effect", follow_effect, object)
        end

        return result
    end)

    sdk.hook(owner:get_method(API.attribute), function(args)
        local p = wp.player()
        if p and sdk.to_int64(args[4]) & 1 ~= 0 and core.same(p.handling, sdk.to_managed_object(args[2])) then
            core.guard("Switch Axe element", attribute, wp, p, sdk.to_managed_object(args[3]))
        end
    end, function(result)

        weapon.restore(thread.get_hook_storage().phial)
        return result
    end)

    sdk.hook(owner:get_method(API.hit), function(args)
        local p, s = wp.player(), wp.state
        if not p or not s or sdk.to_int64(args[4]) & 1 ~= 0 or not core.same(p.handling, sdk.to_managed_object(args[2])) then
            return
        end

        if s.name ~= "cBoostAction" and s.name ~= "cSwordBoostSwitchFollowAttack"
            and s.name ~= "cBoostDischargeFollowFinishLand" and s.dash ~= "cSwordBoostDischargeStab" then
            return
        end

        local storage = thread.get_hook_storage()

        if not s.shell_hit then
            storage.hit = core.guard("Switch Axe contact", contact, wp, p, s, sdk.to_managed_object(args[3]))
        end

        if not s.dash and not s.axe and not p.hunter:call(API.check, skip) then
            storage.restore = p.hunter
            wp.flag(p, skip)
        end
    end, function(result)

        local storage = thread.get_hook_storage()
        if storage.restore then
            storage.restore:call(API.off, skip)
        end

        if storage.hit then
            core.guard("Switch Axe phial", spawn, wp, storage.hit)
        end

        return result
    end)
end

return phial
