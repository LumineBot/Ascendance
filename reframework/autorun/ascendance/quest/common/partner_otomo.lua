local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local otomo = {}

local methods = {
    create = { "app.cNpcEntityExtendHunterBase", "createOtomo(app.OtomoDef.PARTNER_OTOMO_TYPE_Fixed, System.Boolean, System.Boolean, app.NpcPartnerDef.RANK_TYPE)" },
    hunter = { "app.cNpcEntityExtendHunterBase", "get_HunterCharacter()" },
    companion = { "app.cNpcPartnerManageControl", "get_OtomoID()" },
    init = { "app.OtomoManager.cOtomoManageControl.cInstancePartsController", "initCreateOtomo()" },
    otomo = { "app.cOtomoContextHolder", "get_Otomo()" },
    partner = { "app.cOtomoCreateInfo", "get_PartnerType()" },
    kind = { "app.cOtomoContext", "get_OtType()" },
    info = { "app.cOtomoContext", "get_CreateInfo()" },
    owner = { "app.cOtomoContext", "get_OwnerHunterCharacter()" },
    holder = { "app.OtomoAccessor", "get_ContextHolder()" },
    level = { "app.cOtomoStatusParamManager", "setupParam(System.Int32)" },
    health = { "app.cOtomoHealthManager", "setupParam(System.Int32)" },
    status = { "app.cOtomoStatusParamManager", "reflectPartnerOtomoParam()" },
    tool = { "app.cOtomoToolManagedBase", "refrectRestrictOtomoTool(app.OtomoDef.USE_OTOMO_TOOL_TYPE)" },
    find = { "app.user_data.PartnerOtomoStatusDatabase.cStatusPack", "findStatusParam(app.NpcPartnerDef.RANK_TYPE)" },
    equip = { "app.cOtomoLoader", "setLoadEquipData(System.Int32, via.Prefab, app.OtomoDef.PARTS_CATEGORY)" },
    path = { "via.Prefab", "get_Path()" },
    standby = { "via.Prefab", "get_Standby()" },
    duplicate = { "via.Prefab", "duplicate()" },
    weaponSound = { "app.snd_user_data.Otomo_Equip_SwitchAppData.Param_OtomoCharacter__WeaponId", "get_CurrentValue()" },
    helmSound = { "app.snd_user_data.Otomo_Equip_SwitchAppData.Param_OtomoCharacter__HeadId", "get_CurrentValue()" },
    bodySound = { "app.snd_user_data.Otomo_Equip_SwitchAppData.Param_OtomoCharacter__ArmorId", "get_CurrentValue()" },
    actorHolder = { "app.OtomoCharacter", "get_ContextHolder()" },
    findActor = { "app.OtomoManager", "findOtomoInfo_ContextHolder(app.cOtomoContextHolder)" },
    actorValid = { "app.cOtomoManageInfo", "get_CharacterValid()" },
    actor = { "app.cOtomoManageInfo", "get_Character()" },
    managedHolder = { "app.cOtomoManageInfo", "get_ContextHolder()" },
}

local API = core.api(methods)
local partner = core.enum("app.OtomoDef.OTOMO_TYPE_Fixed", "PARTNER")
local rank = core.enum("app.NpcPartnerDef.RANK_TYPE", "RANK_1")
local fixed = core.enum("app.NpcPartnerDef.RANK_TYPE_Fixed", "RANK_1")
local olivia = core.enum("app.OtomoDef.PARTNER_OTOMO_TYPE_Fixed", "PERTNER_OT_0600")
local none = core.enum("app.OtEquipDef.EQUIP_DATA_ID", "NONE")

local companions = {
    {
        hunter = core.enum("app.NpcDef.ID", "NPC112_00_021"),
        id = core.enum("app.OtomoDef.PARTNER_OTOMO_TYPE_Fixed", "PERTNER_OT_0100"),
        early = core.enum("app.OtEquipDef.EQUIP_DATA_ID", "ID_001"),
        gear = core.enum("app.OtEquipDef.EQUIP_DATA_ID", "ID_005"),
        model = core.enum("app.OtEquipDef.EQUIP_SERIES_ID", "SERIES_ID_013"),
    },
    {
        hunter = core.enum("app.NpcDef.ID", "NPC101_00_030"),
        id = core.enum("app.OtomoDef.PARTNER_OTOMO_TYPE_Fixed", "PERTNER_OT_0700"),
        early = core.enum("app.OtEquipDef.EQUIP_DATA_ID", "ID_004"),
        gear = core.enum("app.OtEquipDef.EQUIP_DATA_ID", "ID_003"),
        model = core.enum("app.OtEquipDef.EQUIP_SERIES_ID", "SERIES_ID_011"),
    },
    {
        hunter = core.enum("app.NpcDef.ID", "NPC102_00_007"),
        id = olivia,
        gear = core.enum("app.OtEquipDef.EQUIP_DATA_ID", "ID_021"),
        model = core.enum("app.OtEquipDef.EQUIP_SERIES_ID", "SERIES_ID_506"),
    },
}

local parts = { "2000", "1000", "0000" }
local scopes, hooks = {}, {}

-- otomo_equip_switchappdata.user, series 506 and 135.
local switches = {
    weaponSound = { 0x0fc211b0, 0x96b8589a },
    helmSound = { 0xc3d88735, 0x5ce2720f },
    bodySound = { 0xd50bc7f9, 0x5e02122b },
}

local function pack_id(pack)
    local value = pack and pack:get_type_definition():is_a("app.user_data.PartnerOtomoStatusDatabase.cStatusPack")
        and pack:get_field("_PartnerOtomoType")
    return value and value:get_type_definition():is_a("app.OtomoDef.PARTNER_OTOMO_TYPE_Serializable")
        and value:get_field("_Value")
end

-- prefabStandby enables the copies after assigning every part (base 0x50273e0).
local function equipment(prefab, suffix)
    local path = prefab and prefab:call(API.path)
    return path and prefab:call(API.standby) == false
        and path:lower():gsub("\\", "/") == "ascendance/quest/support/otomo/ch05_135_" .. suffix .. ".pfb"
end

local function validate(pack)
    local entries = pack:get_field("_StatusParams")
    local data = arrays.length(entries) == 1 and arrays.entry(entries, 0)
    local key = data and data:get_type_definition():is_a("app.user_data.PartnerOtomoStatusDatabase.cStatusParam")
        and data:get_field("_RankType")
    return key and key:get_type_definition():is_a("app.NpcPartnerDef.RANK_TYPE_Serializable")
        and key:get_field("_Value") == fixed and data:get_field("_MaxHealth") == 150
        and data:get_field("_MeleeAttack") == 230 and data:get_field("_RangeAttack") == 230
        and data:get_field("_DefensePower") == 350 and data:get_field("_GuardProbability") == 60
        and data:get_field("_FireResistance") == 2 and data:get_field("_WaterResistance") == 2
        and data:get_field("_ElecResistance") == 2 and data:get_field("_IceResistance") == 2
        and data:get_field("_DragonResistance") == 2 and data:get_field("_InstantHealEnabled")
        and data:get_field("_HateShieldEnabled") and data:get_field("_AbnormalConditionEnabled")
        and data:get_field("_ShockTrapEnabled") and data:get_field("_OtomoThornSlingerEnabled")
        and data:get_field("_AttackWhistleEnabled") and data:get_field("_DefenseWhistleEnabled")
        and data:get_field("_GroundedHealEnabled") == false and data:get_field("_GroundedFlashEnabled") == false
        and data:get_field("_CaptureEnabled") == false
end

function otomo.prepare(row, database, gear)
    local packs = database:get_type_definition():is_a("app.user_data.PartnerOtomoStatusDatabase")
        and database:get_field("_StatusPacks")
    assert(packs and arrays.length(packs) == #companions, "Missing Support Hunter Palicoes")
    row.companions = {}

    for index = 0, arrays.length(packs) - 1 do
        local pack = arrays.entry(packs, index)
        local id = pack_id(pack)
        assert(id and not row.companions[id] and validate(pack), "Wrong Support Hunter Palico stats")
        row.companions[id] = { pack = pack, id = id }
    end

    for _, spec in ipairs(companions) do
        local slot = assert(row.companions[spec.id], "Wrong Support Hunter Palico ID")
        slot.spec = spec
        slot.profile = assert(row.profiles[spec.hunter])
    end

    local list = gear:get_type_definition():is_a("app.user_data.OtomoEquipList") and gear:get_field("_DataList")
    local entry = list and arrays.length(list) == 1 and arrays.entry(list, 0)
    local prefabs = entry and entry:get_type_definition():is_a("app.user_data.OtomoEquipList.cData")
        and entry:get_field("_SeriesID") == 135 and entry:get_field("_PartsPrefabs")
    assert(prefabs and arrays.length(prefabs) == #parts, "Missing Palico equipment")
    row.parts = {}

    for index, suffix in ipairs(parts) do
        local prefab = arrays.entry(prefabs, index - 1)
        assert(equipment(prefab, suffix), "Wrong Palico equipment " .. suffix)
        row.parts[index] = prefab
    end
end

-- updateCreate can yield between the hunter's setup at 0x59330bc and createOtomo at 0x5933328.
local function create(args, current)
    local row, profile, control = current(sdk.to_int64(args[1]))
    if not row or sdk.to_int64(args[5]) & 0xff ~= 0 then
        return
    end

    local id = control:call(API.companion)
    local slot = row.companions[id]
    if not slot or slot.profile ~= profile or sdk.to_int64(args[3]) & 0xffffffff ~= id & 0xffffffff then
        return
    end

    local hunter = sdk.to_managed_object(args[2]):call(API.hunter)
    slot.hunter = hunter and hunter:get_address()
    slot.holder, slot.loader, slot.request = nil, nil, nil
end

-- The trial selects the second outfit for both ranks. Only the controller's request copy is edited.
local function equip(info, spec)
    local weapon = info:get_field("_WeaponDataId")
    local helm = info:get_field("_HeadDataId")
    local armor = info:get_field("_ArmorDataId")
    if spec.early and weapon == spec.early and armor == weapon and helm == none then
        info:set_field("_WeaponDataId", spec.gear)
        info:set_field("_HeadDataId", spec.gear)
        info:set_field("_ArmorDataId", spec.gear)
        info:set_field("_WeaponId", spec.model)
        info:set_field("_HeadId", spec.model)
        info:set_field("_ArmorId", spec.model)
        return true
    end

    return weapon == spec.gear and helm == weapon and armor == weapon
        and info:get_field("_WeaponId") == spec.model and info:get_field("_HeadId") == spec.model
        and info:get_field("_ArmorId") == spec.model
end

local function init(args, active)
    local row = active()
    if not row then
        return
    end

    local controller = sdk.to_managed_object(args[2])
    local holder = controller:get_field("_ContextHolder")
    local context = holder and holder:call(API.otomo)
    if not context or context:call(API.kind) ~= partner then
        return
    end

    local request = controller:get_field("_RequestCreateOtomoData")
    local hunter = request and request:get_type_definition():is_a("app.OtomoManager.cOtomoManageControl.cRequestCreateOtomoData")
        and request:get_field("_OwnerHanterCharacter")
    local info = hunter and request:get_field("_CreateInfo")
    local slot = info and row.companions[info:call(API.partner)]
    if not slot or slot.hunter ~= hunter:get_address() or request:get_field("_IsMasterMyOtomo")
        or not equip(info, slot.spec) then
        return
    end

    slot.holder = holder:get_address()
    slot.loader = controller:get_field("_OtomoLoader"):get_address()
    slot.request = info:get_address()
end

local function load(args, active)
    local index = sdk.to_int64(args[5]) & 0xffffffff
    if not parts[index] then
        return
    end

    local row = active()
    local slot = row and row.companions[olivia]
    if not slot or slot.loader ~= sdk.to_int64(args[2]) then
        return
    end

    local pending = sdk.to_managed_object(args[2]):get_field("_LoadInfo")
    local info = pending and pending:get_type_definition():is_a("app.cOtomoLoader.cLoadInfo")
        and pending:get_field("_CreateInfo")
    if not info or info:get_address() ~= slot.request or info:call(API.partner) ~= olivia then
        return
    end

    local source = row.parts[index]
    assert(equipment(source, parts[index]), "Palico equipment changed")
    local copy = source:call(API.duplicate)
    assert(not core.same(copy, source) and equipment(copy, parts[index]), "Invalid Palico equipment")
    local saved = thread.get_hook_storage()
    saved.copy = copy:add_ref()
    saved.row = row
    row.depth = row.depth + 1
    args[4] = sdk.to_ptr(copy:get_address())
end

local function owned(row, holder)
    local context = holder and holder:call(API.otomo)
    if not context or context:call(API.kind) ~= partner then
        return
    end

    local info = context:call(API.info)
    local slot = info and row.companions[info:call(API.partner)]
    if slot and slot.holder == holder:get_address() then
        local hunter = context:call(API.owner)
        if hunter and hunter:get_address() == slot.hunter then
            return slot
        end
    end
end

local function sound(active, switch)
    local row = active()
    local slot = row and row.companions[olivia]
    if not slot or not slot.holder then
        return
    end

    local param = sdk.to_managed_object(thread.get_hook_storage().param)
    local actor = param and param:get_field("_OtomoCharacter")
    local holder = actor and actor:call(API.actorHolder)
    if not holder or owned(row, holder) ~= slot then
        return
    end

    local manager = sdk.get_managed_singleton("app.OtomoManager")
    local info = manager and manager:call(API.findActor, holder)
    if info and core.same(info:call(API.managedHolder), holder) and info:call(API.actorValid)
        and core.same(info:call(API.actor), actor) then
        return sdk.to_ptr(switch[2])
    end
end

local function enter(args, active, key)
    local saved = thread.get_hook_storage()
    local ctx = sdk.to_int64(args[1])
    saved.ctx, saved.previous = ctx, scopes[ctx]
    scopes[ctx] = saved

    local row = active()
    if not row then
        return
    end

    local target = sdk.to_managed_object(args[2])
    local holder

    if key == "tool" then
        local access = target:get_field("_Access")
        holder = access and access:call(API.holder)
    else
        holder = target:get_field("_ContextHolder")
    end

    local slot = owned(row, holder)
    if not slot then
        return
    end

    saved.slot, saved.row = slot, row
    row.depth = row.depth + 1

    if key == "level" then
        -- Only the tool-upgrade loop uses this argument for a partner (0x9414ed3). MR2 and MR5 have none.
        args[3] = sdk.to_ptr(rank)
    end
end

local function finish(value)
    local saved = thread.get_hook_storage()
    if saved.ctx then
        scopes[saved.ctx] = saved.previous
    end

    if saved.row then
        saved.row.depth = saved.row.depth - 1
    end

    if saved.copy then
        saved.copy:release()
    end

    return value
end

local function find(args)
    local saved = scopes[sdk.to_int64(args[1])]
    local slot = saved and saved.slot
    if slot and pack_id(sdk.to_managed_object(args[2])) == slot.id then
        args[2], args[3] = sdk.to_ptr(slot.pack:get_address()), sdk.to_ptr(rank)
    end
end

local function hook(key, before, after)
    if not hooks[key] then
        local method = assert(sdk.find_type_definition(methods[key][1]):get_method(API[key]))
        sdk.hook(method, before, after)
        hooks[key] = true
    end
end

function otomo.install(active, current)
    for key in pairs(methods) do
        assert(API[key], "Missing Palico binding " .. key)
    end

    assert(partner and rank == 1 and fixed and none and olivia)

    for _, spec in ipairs(companions) do
        assert(spec.hunter and spec.id and spec.gear and spec.model and (spec.id == olivia or spec.early))
    end

    hook("create", function(args) core.guard("Palico owner", create, args, current) end)
    hook("init", function(args) core.guard("Palico creation", init, args, active) end)
    hook("equip", function(args) core.guard("Palico equipment", load, args, active) end, finish)
    hook("find", function(args) core.guard("Palico status lookup", find, args) end)

    for _, key in ipairs({ "health", "status", "tool", "level" }) do
        hook(key, function(args) core.guard("Palico " .. key, enter, args, active, key) end, finish)
    end

    for key, switch in pairs(switches) do
        hook(key, function(args) thread.get_hook_storage().param = args[2] end, function(value)
            if sdk.to_int64(value) & 0xffffffff == switch[1] then
                return core.guard("Palico equipment sound", sound, active, switch) or value
            end

            return value
        end)
    end
end

return otomo
