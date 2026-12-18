local core = require("ascendance.core")
local support = {}

local API = core.api {
    sensor = { "app.HunterCharacter", "evSeonsorHit_PassiveHitProcess(app.SensorHitInfo)" },
    data = { "app.SensorHitInfo", "get_UserData()" },
    contact = { "app.SensorHitInfo", "get_ContactType()" },
    sender = { "app.SensorHitInfo", "get_PutObj()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    hash = { "ace.ShellBase", "get_NameHash()" },
    source = { "ace.ShellBase", "get_ShellOwner()" },
    owner = { "app.Weapon", "get_Owner()" },
    status = { "app.cHunterHealth", "get_Status()" },
    npc = { "app.cHunterStatus", "get_IsNpc()" },
    heal = { "app.cHunterHealth", "get_SkillHealUpRate()" },
    effects = { "app.HunterCharacter", "get_HunterEffect()" },
    disabled = { "app.cHunterEffect", "isDisableEffect()" },
    body = { "app.cHunterEffect", "playBodyEffect(app.EffectID_Common.ID, app.cEffectOverwriteParams)" },
    loop = { "app.cHunterEffect",
        "playEffectLoop(app.EffectID_Common.ID, System.UInt64, via.GameObject, app.cEffectOverwriteParams)" },
    flash = { "app.GUIManager", "requestHPHealFlag()" },
}

local ammo = core.enum("app.HunterDef.SENSOR_COLLIDER_TYPE_Fixed", "SUPPORT_SHELL")
local contact = core.enum("app.SensorDef.CONTACT_TYPE", "CONTACT")
local burst = core.enum("app.EffectID_Common.ID", "PL_BUF_HEAL")
local loop = core.enum("app.EffectID_Common.ID", "PL_BUF_HEAL_LOOP")

-- HunterCharacter.evSeonsorHit_PassiveHitProcess, 0xb5b025 (overlap) and 0xb5b476 (contact).
local function capture(p, target, hit, hash, storage)
    local data = hit:call(API.data)
    if not data or not data:get_type_definition():is_a("app.col_user_data.SensorParamPl") or data:get_field("_Type") ~= ammo then
        return
    end

    local sender = hit:call(API.sender)
    local shell = sender and sender:call(API.component, sdk.typeof("app.AppShell"))
    if not shell or (shell:call(API.hash) & 0xffffffff) ~= hash then
        return
    end

    local hunter = p.hunter
    if hunter:get_address() ~= sdk.to_int64(target) then
        hunter = sdk.to_managed_object(target)
        if not hunter or not hunter:call(core.API.is_master) then
            return
        end

        local source = shell:call(API.source)
        local weapon = source and source:call(API.component, sdk.typeof("app.Weapon"))
        if not weapon or not core.same(weapon:call(API.owner), p.hunter:call(core.API.character_object))
            or not hunter:call(core.API.health):call(API.status):call(API.npc) then
            return
        end
    end

    local effect

    if hit:call(API.contact) == contact then
        storage.before = hunter:call(core.API.health):get_field("_RequestedTotalHealValue")
        effect = hunter:call(API.effects)
    end

    storage.recovery, storage.hunter = p, hunter
    return effect
end

-- cHunterHealth.requestHealAmmoHeal (0xb5da30) accepts one request per update across overlapping clouds.
local function apply(p, hunter, before, rate)
    local health = hunter:call(core.API.health)
    local total = health:get_field("_RequestedTotalHealValue")

    if before then
        if total == before then
            return
        end

        -- The base game adds a single heal on first contact (0x874500b).
        total = before
    end

    local key = health:get_address()
    p.heal_ammo = p.heal_ammo or {}
    if p.heal_ammo[key] then
        if before then
            health:set_field("_RequestedTotalHealValue", before)
        end

        return
    end

    p.heal_ammo[key] = true
    health:set_field("_RequestedTotalHealValue", total + rate * p.clock * health:call(API.heal))
    local effects = hunter:call(API.effects)
    if not effects:call(API.disabled) then
        effects:call(API.loop, loop, 0, nil, nil)
    end

    sdk.get_managed_singleton("app.GUIManager"):call(API.flash)
end

function support.install(param)
    local hash = param.ShellHashes[31 + 1] & 0xffffffff
    local effect

    sdk.hook(sdk.find_type_definition("app.HunterCharacter"):get_method(API.sensor), function(args)
        local p = core.cfg.enabled and core.player
        if p and p.clock then
            local storage = thread.get_hook_storage()
            storage.effect = core.guard("Recovery Ammo", capture, p, args[2], sdk.to_managed_object(args[3]), hash, storage)
            if storage.effect then
                effect = storage.effect
            end
        end
    end, function(retval)

        local storage = thread.get_hook_storage()
        if storage.effect then
            effect = nil
        end

        if storage.recovery then
            core.guard("Recovery Ammo", apply, storage.recovery, storage.hunter, storage.before, param.HealAmmo_AddHeal)
        end

        return retval
    end)

    sdk.hook(sdk.find_type_definition("app.cHunterEffect"):get_method(API.body), function(args)
        if effect and effect:get_address() == sdk.to_int64(args[2]) and (sdk.to_int64(args[3]) & 0xffffffff) == burst then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)
end

return support
