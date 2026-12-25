local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local catalog = require("ascendance.quest.common.catalog")
local idle = require("ascendance.quest.common.idle")
local otomo = require("ascendance.quest.common.partner_otomo")
local slinger = require("ascendance.quest.common.support.slinger")
local plan = require("ascendance.quest.common.support.plan")
local support = {}

local methods = {
    path = { "via.UserData", "get_Path()" },
    director = { "app.MissionManager", "get_QuestDirector()" },
    active = { "app.cQuestDirector", "get_QuestData()" },
    playing = { "app.cQuestDirector", "isPlayingQuest()" },
    departing = { "app.cQuestDirector", "isGoToPlayingQuest()" },
    mission = { "app.cActiveQuestData", "get_MissionId()" },
    data = { "app.cActiveQuestData", "get_QuestData()" },
    level = { "app.cActiveQuestData", "getQuestLv()" },
    partners = { "app.NpcManager", "get_PartnerManager()" },
    lottery = { "app.cNpcPartnerManager", "createLotteryTable()" },
    dismiss = { "app.cNpcPartnerManager", "clearLotteryTable()" },
    story = { "app.NpcPartnerUtil", "canCreatePartner_StoryFlag(app.NpcDef.ID_Fixed, app.MissionIDList.ID)" },
    create = { "app.cNpcPartnerManageControl", "updateCreate(app.cNpcManageInfo)" },
    rescue = { "app.cNpcPartnerManageControl", "get_IsRescure()" },
    id = { "app.cNpcPartnerManageControl", "get_NpcID()" },
    weapon = { "app.cNpcPartnerManageControl", "get_WeaponType()" },
    rank = { "app.cNpcPartnerManageControl", "get_RankType()" },
    holder = { "app.cNpcManageInfo", "get_ContextHolder()" },
    partner = { "app.cNpcContextHolder", "get_Partner()" },
    status = { "app.cNpcPartnerContext", "get_Status()" },
    profiles = { "app.NpcManager", "get_Catalog()" },
    profile = { "app.cNpcCatalogHolder", "getNpcPartnerData(System.Int32)" },
    setup = { "app.cNpcPartnerStatus", "setup(app.NpcPartnerDef.RANK_TYPE, app.WeaponDef.TYPE, app.cNpcPartnerStatusData, System.Single, System.Single)" },
}

local API = core.api(methods)
local rank = core.enum("app.NpcPartnerDef.RANK_TYPE", "RANK_1")
local fixed = core.enum("app.NpcPartnerDef.RANK_TYPE_Fixed", "RANK_1")
local base = "ascendance/quest/support/"

local quests = {
    [12] = {
        id = core.enum("app.MissionIDList.ID", "MISSION_4_19"),
        fixed = core.enum("app.MissionIDList.ID_Fixed", "MISSION_4_19"),
        folder = "m2/",
        defence = 520,
        bias = 1,
        guid = string.pack("<I4I4I4I4", 0x668ec1ba, 0x42679598, 0x2853df94, 0x706919a3),
    },
    [15] = {
        id = core.enum("app.MissionIDList.ID", "MISSION_5_29"),
        fixed = core.enum("app.MissionIDList.ID_Fixed", "MISSION_5_29"),
        folder = "m5/",
        defence = 640,
        bias = string.unpack("<f", string.pack("<f", 1.3)),
        guid = string.pack("<I4I4I4I4", 0x4937f962, 0x47f3fe53, 0x7059cd84, 0xc381a3ea),
    },
}

local hunters = {
    {
        id = core.enum("app.NpcDef.ID", "NPC101_00_030"),
        name = "npc101_00_030",
        weapon = 12,
        field = "_Wp12Value",
        fixed = 2,
        item = 44,
        skills = 13,
        [12] = 175,
        [15] = 255,
    },
    {
        id = core.enum("app.NpcDef.ID", "NPC112_00_021"),
        name = "npc112_00_021",
        weapon = 6,
        field = "_Wp06Value",
        fixed = 8,
        item = 73,
        skills = 7,
        [12] = 305,
        [15] = 375,
    },
    {
        id = core.enum("app.NpcDef.ID", "NPC102_00_007"),
        name = "npc102_00_007",
        weapon = 4,
        field = "_Wp04Value",
        fixed = 10,
        item = 1,
        skills = 8,
        [12] = 260,
        [15] = 400,
    },
}

-- Trial story package 0 excludes these six before preference lookup (beta 0x5db82ca, 0x5db8340).
local unavailable = {
    core.enum("app.NpcDef.ID_Fixed", "NPC112_00_014"),
    core.enum("app.NpcDef.ID_Fixed", "NPC111_00_016"),
    core.enum("app.NpcDef.ID_Fixed", "NPC111_00_011"),
    core.enum("app.NpcDef.ID_Fixed", "NPC112_00_024"),
    core.enum("app.NpcDef.ID_Fixed", "NPC101_00_006"),
    core.enum("app.NpcDef.ID_Fixed", "NPC102_00_041"),
}

local owners, scopes, lotteries, hooks = {}, {}, {}, {}

function support.inputs(level)
    local prefix = base .. assert(quests[level], "Unknown Support Hunter rank").folder

    local entries = {
        { type = "app.user_data.NpcPartnerStatusParam", path = prefix .. "status.user" },
        { type = "app.user_data.NpcPartnerWeaponParam", path = prefix .. "weapon.user" },
        { type = "app.user_data.NpcPartnerSkillParam", path = base .. "skill.user" },
        { type = "app.user_data.NpcPartnerDifficultyBiasParam", path = base .. "bias.user" },
    }

    for _, hunter in ipairs(hunters) do
        entries[#entries + 1] = { type = "app.user_data.NpcPartnerEquipParam", path = prefix .. hunter.name .. ".user" }
    end

    entries[#entries + 1] = { type = "app.user_data.PartnerOtomoStatusDatabase", path = base .. "otomo.user" }
    entries[#entries + 1] = { type = "app.user_data.OtomoEquipList", path = base .. "otomo_gear.user" }
    entries[#entries + 1] = slinger.input()
    entries[#entries + 1] = slinger.combat()
    plan.inputs(entries)
    return entries
end

local function owner(departing)
    if not next(owners) then
        return
    end

    local manager = sdk.get_managed_singleton("app.MissionManager")
    local director = manager and manager:call(API.director)
    local active = director and director:call(API.active)
    local row = active and owners[active:call(API.mission)]
    if row and catalog.accepted(row.ticket, active)
        and core.same(row.ticket.quest, active:call(API.data)) and active:call(API.level) == row.level
        and (departing and idle.offline() and director:call(API.departing) and catalog.matches(row.ticket, active)
            or not departing and idle.playing() and director:call(API.playing) and row.eligible(active) == true) then
        return row
    end
end

local function begin(args, stack)
    if not next(owners) and not next(stack) then
        return
    end

    local saved, ctx = thread.get_hook_storage(), sdk.to_int64(args[1])
    saved.stack, saved.ctx, saved.previous = stack, ctx, stack[ctx]
    stack[ctx] = saved

    if stack == lotteries then
        local manager = sdk.get_managed_singleton("app.NpcManager")
        local partners = manager and manager:call(API.partners)
        if partners and partners:get_address() == sdk.to_int64(args[2]) then
            saved.row = owner(true)
            if saved.row then
                saved.row.depth = saved.row.depth + 1
            end
        end

        return
    end

    saved.control, saved.info = sdk.to_managed_object(args[2]), sdk.to_managed_object(args[3])
end

local function finish(value)
    local saved = thread.get_hook_storage()
    if saved.ctx then
        saved.stack[saved.ctx] = saved.previous

        if saved.row then
            saved.row.depth = saved.row.depth - 1
        end
    end

    return value
end

-- The order screen also calls this method. Only the lottery passes -1 inside createLotteryTable.
local function filter(args)
    local saved = lotteries[sdk.to_int64(args[1])]
    if not saved or not saved.row or sdk.to_int64(args[3]) & 0xffffffff ~= 0xffffffff then
        return
    end

    local id = sdk.to_int64(args[2]) & 0xffffffff

    for _, fixed_id in ipairs(unavailable) do
        if id == fixed_id & 0xffffffff then
            thread.get_hook_storage().exclude = true
            return
        end
    end
end

-- Base game 0x59330bc passes the partner status, rank, weapon, data and two request-specific rates.
local function redirect(args)
    local saved = scopes[sdk.to_int64(args[1])]
    if not saved or saved.row or not saved.control or not saved.info then
        return
    end

    local control = saved.control
    if not control:call(API.rescue) or not control:get_field("_CreateArg") then
        return
    end

    local row = owner()
    local id = control:call(API.id)
    local choice = row and row.profiles[id]
    if not choice or control:call(API.weapon) ~= choice.weapon or sdk.to_int64(args[4]) ~= choice.weapon
        or control:call(API.rank) ~= sdk.to_int64(args[3]) then
        return
    end

    local holder = saved.info:call(API.holder)
    local partner = holder and holder:call(API.partner)
    local status = partner and partner:call(API.status)
    if not status or status:get_address() ~= sdk.to_int64(args[2]) then
        return
    end

    local manager = sdk.get_managed_singleton("app.NpcManager")
    local profiles = manager and manager:call(API.profiles)
    local profile = profiles and profiles:call(API.profile, id)
    local original = profile and profile:get_field("_StatusOverwriteParam")
    if not original or original:get_address() ~= sdk.to_int64(args[5]) then
        return
    end

    saved.row = row
    row.depth = row.depth + 1
    assert(slinger.bind(row, holder, id))
    choice.status, choice.control = status:get_address(), control:get_address()
    args[3], args[5] = sdk.to_ptr(rank), sdk.to_ptr(choice.data:get_address())
end

local function current(ctx)
    local saved = scopes[ctx]
    local control = saved and saved.control
    if not control or not saved.info or not control:call(API.rescue) then
        return
    end

    local row = owner()
    local choice = row and row.profiles[control:call(API.id)]
    if not choice or control:get_address() ~= choice.control then
        return
    end

    local holder = saved.info:call(API.holder)
    local partner = holder and holder:call(API.partner)
    local status = partner and partner:call(API.status)
    if status and status:get_address() == choice.status then
        return row, choice, control
    end
end

-- cCheckSceneJump clears the old party after replay acceptance (base 0x4d18a52).
local function dismiss(args)
    for _, row in pairs(owners) do
        if catalog.claimed(row.ticket) then
            local manager = sdk.get_managed_singleton("app.NpcManager")
            local partners = manager and manager:call(API.partners)
            if partners and partners:get_address() == sdk.to_int64(args[2]) then
                assert(support.retire(row.ticket), "Support Hunter setup pending")
            end

            return
        end
    end
end

local function hook(key, before, after)
    if not hooks[key] then
        local method = assert(sdk.find_type_definition(methods[key][1]):get_method(API[key]))
        sdk.hook(method, before, after)
        hooks[key] = true
    end
end

function support.install()
    for key in pairs(methods) do
        assert(API[key], "Missing Support Hunter binding " .. key)
    end

    assert(rank == 1 and fixed and thread.get_hook_storage, "Missing Support Hunter rank")

    for i = 1, 6 do
        assert(unavailable[i], "Missing Support Hunter ID")
    end

    hook("lottery", function(args) core.guard("Support Hunter lottery", begin, args, lotteries) end, finish)
    hook("dismiss", function(args) core.guard("Support Hunter departure", dismiss, args) end)

    hook("story", function(args) core.guard("Support Hunter pool", filter, args) end,
        function(value) return thread.get_hook_storage().exclude and sdk.to_ptr(0) or value end)
    hook("create", function(args) core.guard("Support Hunter creation", begin, args, scopes) end, finish)
    hook("setup", function(args) core.guard("Support Hunter status", redirect, args) end)
    otomo.install(owner, current)
    assert(plan.install())
    return true
end

local function guid(value)
    return string.pack("<I4I4I4I4", value:read_dword(0) & 0xffffffff, value:read_dword(4) & 0xffffffff,
        value:read_dword(8) & 0xffffffff, value:read_dword(12) & 0xffffffff)
end

local function bias_valid(bias, quest)
    if not bias or not bias:get_type_definition():is_a("app.user_data.NpcPartnerDifficultyBiasParam")
        or bias:call(API.path):lower():gsub("\\", "/") ~= base .. "bias.user" then
        return false
    end

    local rows = bias:get_field("_BiasDataList")
    for index = 0, arrays.length(rows) - 1 do
        local entry = arrays.entry(rows, index)
        if entry:get_type_definition():is_a("app.user_data.NpcPartnerDifficultyBiasParam.cBiasData")
            and guid(entry:get_field("_DifficultyGuid")) == quest.guid then
            return entry:get_field("_AttackBias") == 1 and entry:get_field("_DefenceBias") == quest.bias
                and entry:get_field("_RandomDamageProbabilityBias") == 50
        end
    end

    return false
end

local function release(row)
    assert(plan.cleanup(row))
    assert(slinger.cleanup(row))

    for id, choice in pairs(row.profiles) do
        local data = choice.data
        data:set_field("_StatusParam", nil)
        data:set_field("_WeaponParam", nil)
        data:set_field("_SkillParam", nil)
        data:set_field("_EquipParam", nil)
        data:release()
        row.profiles[id] = nil
    end
end

local function build(row, assets)
    support.install()
    assert(assets and not assets.closed and assets.cursor > #assets, "Support Hunter resources pending")
    local inputs = support.inputs(row.level)
    local files = {}

    for _, user in ipairs(assets) do
        local path = user:call(API.path):lower():gsub("\\", "/")

        for i, input in ipairs(inputs) do
            if path == input.path then
                assert(not files[i] and user:get_type_definition():get_full_name() == input.type, path)
                files[i] = user
            end
        end
    end

    for i, input in ipairs(inputs) do
        assert(files[i], input.path)
    end

    local status, weapon, skill, bias = files[1], files[2], files[3], files[4]
    local quest = quests[row.level]
    local stats = status:get_field("_DataList")
    local rates = weapon:get_field("_DataList")
    local values = arrays.length(stats) == 2 and arrays.entry(stats, rank)
    local rate = arrays.length(rates) == 2 and arrays.entry(rates, rank)
    local weapons = rate and rate:get_type_definition():is_a("app.user_data.NpcPartnerWeaponParam.cData")
        and rate:get_field("_Weapons")
    local skills = skill:get_field("_Data")
    local sharpness = values and values:get_type_definition():is_a("app.user_data.NpcPartnerStatusParam.cData")
        and values:get_field("_Sharpness")
    assert(sharpness and sharpness:get_type_definition():is_a("app.WeaponDef.KIREAJI_TYPE_Serializable")
        and weapons and weapons:get_type_definition():is_a("app.user_data.NpcPartnerWeaponParam.cWeaponsData")
        and skills and skills:get_type_definition():is_a("app.user_data.NpcPartnerSkillParam.cData")
        and values:get_field("_MaxHealth") == 150 and values:get_field("_Defence") == quest.defence
        and sharpness:get_field("_Value") == 1 and bias_valid(values:get_field("_BiasParam"), quest)
        and bias_valid(weapons:get_field("_BiasParam"), quest)
        and bias_valid(bias, quest), "Wrong Support Hunter stats")

    local resists = values:get_field("_ElementResists")
    assert(arrays.length(resists) == 5, "Wrong Support Hunter resistance count")

    for index = 0, 4 do
        assert(arrays.value(resists, index) == 10, "Wrong Support Hunter resistance")
    end

    for i, hunter in ipairs(hunters) do
        local equip = files[4 + i]
        local list = equip:get_field("_DataList")
        local item = arrays.length(list) == 1 and arrays.entry(list, 0)
        local attack = weapons:get_field(hunter.field)
        local ammo = item and item:get_type_definition():is_a("app.user_data.NpcPartnerEquipParam.cData")
            and item:get_field("_SlingerDefaultSetAmmo")
        assert(hunter.id and not row.profiles[hunter.id] and ammo
            and ammo:get_type_definition():is_a("app.HunterDef.SLINGER_AMMO_TYPE_Serializable")
            and item:get_field("_RankType") == fixed
            and item:get_field("_WeaponType") == hunter.fixed and item:get_field("_WeaponId") == hunter.item
            and item:get_field("_ActiveSkill_0") == 1 and item:get_field("_ActiveSkill_1") == -1
            and ammo:get_field("_Value") == -513505248
            and attack and attack:get_type_definition():is_a("app.user_data.NpcPartnerWeaponParam.cWeaponData")
            and attack:get_field("Attack") == hunter[row.level]
            and arrays.length(skills:get_field(hunter.field)) == hunter.skills, "Wrong Support Hunter " .. hunter.name)

        local data = assert(sdk.create_instance("app.cNpcPartnerStatusData")):add_ref()
        row.profiles[hunter.id] = { data = data, weapon = hunter.weapon }
        data:set_field("_StatusParam", status)
        data:set_field("_WeaponParam", weapon)
        data:set_field("_SkillParam", skill)
        data:set_field("_EquipParam", equip)

        assert(core.same(data:get_field("_StatusParam"), status) and core.same(data:get_field("_WeaponParam"), weapon)
            and core.same(data:get_field("_SkillParam"), skill) and core.same(data:get_field("_EquipParam"), equip),
            "Support Hunter profile unavailable")
    end

    otomo.prepare(row, files[8], files[9])
    assert(slinger.prepare(row, files[10], owner, files[11]))
    assert(plan.prepare(row, files, owner))
end

function support.prepare(ticket, eligible, assets)
    local level = ticket and ticket.quest and ticket.quest:get_field("_QuestLv")
    local quest = quests[level]
    if not quest or not ticket.id or ticket.id ~= quest.id or not ticket.fixed or ticket.fixed ~= quest.fixed
        or owners[ticket.id] or type(eligible) ~= "function" then
        return nil, "Invalid Support Hunter owner"
    end

    local row = { ticket = ticket, eligible = eligible, level = level, depth = 0, profiles = {} }
    local ok, reason = pcall(build, row, assets)
    if not ok then
        release(row)
        return nil, reason
    end

    owners[ticket.id] = row
    return true
end

function support.ready(ticket)
    local row = ticket and owners[ticket.id]
    return row ~= nil and row.ticket == ticket and ticket.quest:get_field("_QuestLv") == row.level
end

function support.can_cleanup(ticket)
    local row = ticket and owners[ticket.id]
    return row ~= nil and row.ticket == ticket and row.depth == 0
end

function support.retire(ticket)
    local row = ticket and owners[ticket.id]
    if not row or row.ticket ~= ticket or not slinger.retire(row) or not plan.retire(row) then
        return false
    end

    for _, choice in pairs(row.profiles) do
        choice.status, choice.control = nil, nil
    end

    for _, slot in pairs(row.companions) do
        slot.hunter, slot.holder, slot.loader, slot.request = nil, nil, nil, nil
    end

    return true
end

function support.cleanup(ticket)
    if not support.can_cleanup(ticket) then
        return false
    end

    release(owners[ticket.id])
    owners[ticket.id] = nil
    return true
end

return support
