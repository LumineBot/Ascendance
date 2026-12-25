local core = require("ascendance.core")
local menu = require("ascendance.gui.menu.input")
local labels = require("ascendance.data.facility").bracer.box
local details = {}
local M, find = menu.API, core.find_control

local API = core.api {
    hide = { "via.gui.PlayObject", "set_ForceInvisible(System.Boolean)" },
    caption = { "via.gui.Text", "set_Message(System.String)" },
    message = { "app.GUIBaseApp", "setMessageApp(via.gui.Text, System.Guid, System.Func`2<System.String,System.String>)" },
    format = { "app.GUIBaseApp", "setMessageApp(via.gui.Text, System.Guid, System.Int32, System.Func`2<System.String,System.String>)" },
    pet_set = { "app.EquipBoxController.OtEquipInfo", "get_EquipSet()" },
    pet_weapon = { "app.EquipDef.OtEquipSet", "get_WeaponData()" },
    pet_armor = { "app.EquipDef.OtEquipSet", "get_ArmorData()" },
    pet_weapon_name = { "app.user_data.OtWeaponData.cData", "get_Name()" },
    pet_melee = { "app.user_data.OtWeaponData.cData", "get_MeleeAttack()" },
    pet_range = { "app.user_data.OtWeaponData.cData", "get_RangeAttack()" },
    pet_critical = { "app.user_data.OtWeaponData.cData", "get_Critical()" },
    pet_power = { "app.user_data.OtWeaponData.cData", "get_AttributeValue()" },
    pet_element = { "app.WeaponUtil", "getAttribute(app.user_data.OtWeaponData.cData)" },
    pet_type = { "app.EquipUtil_Otomo", "getAttackType(app.user_data.OtWeaponData.cData)" },
    pet_armor_name = { "app.user_data.OtArmorData.cData", "get_Name()" },
    pet_def = { "app.user_data.OtArmorData.cData", "get_Defense()" },
    pet_resist = { "app.user_data.OtArmorData.cData", "get_AttributeResist()" },
    set = { "app.EquipBoxController.EquipInfo", "get_EquipSet()" },
    mantle = { "app.EquipBoxController.EquipInfo", "get_ActiveSkill()" },
    outer = { "app.EquipBoxController.EquipInfo", "get_OuterWeapon()" },
    standalone = { "app.EquipBoxController.EquipInfo", "get_WeaponData()" },
    weapon = { "app.EquipDef.EquipSet", "get_WeaponData()" },
    armor = { "app.EquipDef.EquipSet", "get_ArmorData()" },
    charm = { "app.EquipDef.EquipSet", "get_AmuletData()" },
    insect = { "app.EquipDef.EquipSet", "get_RodInsectData()" },
    work = { "app.EquipDef.EquipSet", "get_WorkInfo()" },
    equip_work = { "app.EquipDef.EquipWorkInfo", "get_Work()" },
    weapon_type = { "app.user_data.WeaponData.cData", "get_Type()" },
    weapon_name = { "app.user_data.WeaponData.cData", "get_Name()" },
    outer_name = { "app.user_data.OuterWeaponData.cData", "get_Name()" },
    armor_name = { "app.user_data.ArmorData.cData", "get_Name()" },
    charm_name = { "app.user_data.AmuletData.cData", "get_Name()" },
    insect_name = { "app.user_data.RodInsectData.cData", "get_Name()" },
    attack = { "app.EquipUtil", "getEquipAttackValue(app.EquipDef.EquipSet, app.cHunterSkill)" },
    critical = { "app.WeaponUtil", "getCritical(app.EquipDef.EquipSet)" },
    element = { "app.WeaponUtil", "getAttribute(app.EquipDef.EquipSet)" },
    secondary = { "app.WeaponUtil", "getSubAttribute(app.user_data.WeaponData.cData)" },
    power = { "app.WeaponUtil", "getAttributeValue(app.EquipDef.EquipSet)" },
    secondary_power = { "app.EquipUtil", "getEquipSubAttrAttackValue(app.EquipDef.EquipSet, app.cHunterSkill)" },
    attr_icon = { "app.IconUtil", "setAttributeIcon(via.gui.Texture, app.WeaponDef.ATTR)" },
    gauge = { "app.cGUISharpnessParts", ".ctor()" },
    gauge_init = { "app.cGUISharpnessParts", "init(via.gui.Panel)" },
    gauge_update = { "app.cGUISharpnessParts", "setWeapon(app.EquipDef.EquipSet, app.cHunterSkill)" },
    defense = { "app.EquipUtil", "getEquipDefValue(app.EquipDef.EquipSet, app.cHunterSkill)" },
    resist = { "app.EquipUtil", "getEquipAttrResistValue(app.EquipDef.EquipSet, app.cHunterSkill)" },
    deco = { "app.cGUIAccessoryParts", ".ctor()" },
    deco_init = { "app.cGUIAccessoryParts", "init(via.gui.Panel, app.cGUIAccessoryParts.AccessoryIconType)" },
    deco_set = { "app.cGUIAccessoryParts", "setAccessoryInfo(app.EquipDef.EquipSet, System.Int32)" },
    skills = { "app.EquipUtil", "getActivateSkillList(app.EquipDef.EquipSet, System.Boolean, System.Boolean)" },
    skill = { "app.EquipDef.EquipSkillInfo", "get_Skill()" },
    data = { "app.EquipDef.EquipSkillInfo", "get_SkillData()" },
    category = { "app.EquipDef.EquipSkillInfo", "get_SkillCategory()" },
    level = { "app.EquipDef.EquipSkillInfo", "get_SkillLv()" },
    max = { "app.EquipDef.EquipSkillInfo", "get_SkillMaxLv()" },
    skill_name = { "app.user_data.SkillCommonData.cData", "get_skillName()" },
    skill_icon = { "app.IconUtil", "setSkillIcon(via.gui.Panel, app.HunterDef.Skill, app.IconDef.OBJECT_TYPE)" },
    hit = { "app.WeaponUtil", "getInsectAttackTypeGuid(app.user_data.RodInsectData.cData)" },
    dust = { "app.WeaponUtil", "getInsectDustTypeGuid(app.user_data.RodInsectData.cData)" },
    kin_skill = { "app.WeaponUtil", "getInsectSkillTypeGuid(app.user_data.RodInsectData.cData)" },
    kin_extra = { "app.WeaponUtil", "getInsectSkillGTypeGuid(app.user_data.RodInsectData.cData)" },
    extra = { "app.user_data.RodInsectData.cData", "get_InsectSkillGType()" },
    item = { "app.user_data.HunterActiveSkillData.cData", "get_ItemId()" },
    item_name = { "app.ItemDef", "Name(app.ItemDef.ID)" },
    id = { "app.user_data.HunterActiveSkillData.cData", "get_ActiveSkillID()" },
    fixed = { "app.HunterDef.ACTIVE_SKILL_Serializable", "get_Value()" },
    player = { "app.PlayerManager", "getMasterPlayer()" },
    hunter = { "app.cPlayerManageInfo", "get_Character()" },
    controller = { "app.HunterCharacter", "get_ASkillController()" },
    active = { "app.mcActiveSkillController", "get_ActiveSkills()" },
    duration = { "app.mcActiveSkillController.cActiveSkill", "get_MaxEffectiveTime()" },
    cooldown = { "app.mcActiveSkillController.cActiveSkill", "get_MaxCDTime()" },
}

local LIGHT = core.enum("app.WeaponDef.TYPE_Fixed", "LIGHT_BOWGUN")
local HEAVY = core.enum("app.WeaponDef.TYPE_Fixed", "HEAVY_BOWGUN")
local BOW = core.enum("app.WeaponDef.TYPE_Fixed", "BOW")
local NONE = core.enum("app.WeaponDef.ATTR", "NONE")
local SMALL = core.enum("app.cGUIAccessoryParts.AccessoryIconType", "SMALL")
local AUTO = core.enum("app.IconDef.OBJECT_TYPE", "UNKNOWN")
local SERIES = core.enum("app.HunterDef.SkillCategory", "SERIES")
local GROUP = core.enum("app.HunterDef.SkillCategory", "GROUP")
local INVALID = core.enum("app.Wp10InsectDef.INSECT_SKILL_G_TYPE", "INVALID")

local SLASH = core.enum("app.OtEquipDef.WEAPON_ATTACK_TYPE", "SLASH")
local RESIST = { "fire", "water", "thunder", "ice", "dragon" }

local function convert(words)
    local id = ValueType.new(sdk.find_type_definition("System.Guid"))

    for i, v in ipairs(words) do
        id:write_dword((i - 1) * 4, v)
    end

    return id
end

local affinity, seconds = convert(labels.affinity), convert(labels.time)
local slash, blow = convert(labels.slash), convert(labels.blow)

local function static(class, fn, ...)
    return sdk.find_type_definition(class):get_method(fn):call(nil, ...)
end

local function label(screen, panel, path, value)
    local target = find(panel, path)
    if target and value then
        screen:call(API.message, target, value, nil)
    end
end

local function number(panel, name, value)
    find(panel, "PNL_status_" .. name .. "/txt_num"):call(API.caption, tostring(value))
end

local function use(row, key, class, ctor, init, ...)
    if not row[key] then
        local object = sdk.create_instance(class, true):add_ref()
        row[key] = object
        object:call(ctor)
        object:call(init, ...)
    end

    return row[key]
end

local function icon(panel, skill)
    static("app.IconUtil", API.skill_icon, panel, skill:call(API.skill), AUTO)
end

local function skills(screen, panel, eq)
    local entries = static("app.EquipUtil", API.skills, eq, false, true)
    local normal, special = {}, {}

    for i = 0, entries:call("get_Count") - 1 do
        local entry = entries:call("get_Item", i)
        if entry and entry:call(API.data) then
            local category = entry:call(API.category)
            if category == SERIES or category == GROUP then
                special[category] = entry
            else
                normal[#normal + 1] = entry
            end
        end
    end

    local group = find(panel, "PNL_skillPanel_SG")
    local series, bonus = special[SERIES], special[GROUP]
    group:call(API.hide, not (series or bonus))
    group:call(M.visible, not not (series or bonus))

    if series or bonus then
        group:call(M.play, series and bonus and "DOUBLE" or series and "SERIES" or "GROUP")

        if series then
            icon(find(group, "PNL_ref_icon00"), series)
        end

        if bonus then
            icon(find(group, "PNL_ref_icon01"), bonus)
        end
    end

    local list = find(panel, "PNL_skillPanel")
    list:call(M.play, #normal >= 4 and "SKILL_DOUBLE" or "SKILL_SIMPLE")

    for i = 0, 5 do
        local slot = find(list, "PNL_skillPanel_0" .. i)
        local entry = normal[i + 1]
        slot:call(API.hide, not entry)

        if entry then
            slot:call(M.visible, true)
            icon(find(slot, "PNL_ref_icon00"), entry)
            label(screen, slot, "txt_Name", entry:call(API.data):call(API.skill_name))
            local gauge = find(slot, "PNL_s_Lv")
            local level, max = entry:call(API.level), entry:call(API.max)
            gauge:call(API.hide, max < 1 or max > 7)

            if max >= 1 and max <= 7 then
                gauge:call(M.play, "LV0" .. max)

                for n = 0, max - 1 do
                    find(gauge, "PNL_point0" .. n):call(M.play, n < level and "SET" or "DEFAULT")
                end
            end
        end
    end
end

local function decorations(row, eq)
    local set = find(row.panel, "PNL_decoIconSet")
    local info = eq:call(API.work)
    local work = info and info:call(API.equip_work)
    set:call(API.hide, not work)

    if not work then
        return
    end

    for i = 0, 2 do
        local panel = find(set, "PNL_ref_decoIconS0" .. i)
        local deco = use(row, "slot" .. i, "app.cGUIAccessoryParts", API.deco, API.deco_init, panel, SMALL)
        deco:call(API.deco_set, eq, i)
    end
end

local function attribute(panel, name, attr, power)
    local area = find(panel, "PNL_status_" .. name)
    area:call(API.hide, attr == NONE)

    if attr ~= NONE then
        static("app.IconUtil", API.attr_icon, find(area, "tex_elementIcon"), attr)
        number(panel, name, power)
    end
end

local function weapon(screen, row, eq, data)
    local panel = row.panel
    local kind = data:call(API.weapon_type)
    local gun = kind == LIGHT or kind == HEAVY
    panel:call(M.play, gun and "LAYOUT_PAT01" or kind == BOW and "LAYOUT_PAT02" or "LAYOUT_PAT00")
    number(panel, "attack", static("app.EquipUtil", API.attack, eq, nil))
    local critical = static("app.WeaponUtil", API.critical, eq)
    screen:call(API.format, find(panel, "PNL_status_affinity/txt_num"), affinity, critical, nil)

    if gun then
        return
    end

    attribute(panel, "element", static("app.WeaponUtil", API.element, eq), static("app.WeaponUtil", API.power, eq))

    if kind ~= BOW then
        attribute(panel, "element1", static("app.WeaponUtil", API.secondary, data), static("app.EquipUtil", API.secondary_power, eq, nil))
        local gauge = use(row, "gauge", "app.cGUISharpnessParts", API.gauge, API.gauge_init, find(panel, "PNL_ref_shrapnessGauge"))
        gauge:call(API.gauge_update, eq, nil)
    end
end

local function armor(panel, defense, values, pet)
    panel:call(M.play, pet and "LAYOUT_PAT21" or "LAYOUT_PAT04")
    number(panel, "Def", defense)

    -- ListStyle reads signed Int32s at 0xdb53b93 and 0xdb4f95d.
    local base = pet and 0 or 1
    if not values or values:get_size() < base + #RESIST then
        error("missing armor resistances")
    end

    for i, key in ipairs(RESIST) do
        local index = base + i - 1
        local n = values:read_dword(0x20 + index * 4)
        number(panel, "Def_" .. key, n >= 0x80000000 and n - 0x100000000 or n)
    end
end

local function pet_weapon(screen, panel, data)
    panel:call(M.play, "LAYOUT_PAT20")
    number(panel, "otomoAttack", data:call(API.pet_melee))
    find(panel, "PNL_status_otomoAttack/txt_num1"):call(API.caption, tostring(data:call(API.pet_range)))
    local kind = static("app.EquipUtil_Otomo", API.pet_type, data)
    label(screen, panel, "PNL_status_attackSys/txt_num", kind == SLASH and slash or blow)
    screen:call(API.format, find(panel, "PNL_status_affinity/txt_num"), affinity, data:call(API.pet_critical), nil)
    attribute(panel, "element", static("app.WeaponUtil", API.pet_element, data), data:call(API.pet_power))
end

local function insect(screen, panel, data)
    panel:call(M.play, "LAYOUT_PAT07")
    label(screen, panel, "PNL_status_insect00/txt_num", static("app.WeaponUtil", API.hit, data))
    label(screen, panel, "PNL_status_insect01/txt_num", static("app.WeaponUtil", API.dust, data))
    local skill = find(panel, "PNL_status_insect02")
    local second = data:call(API.extra) ~= INVALID
    skill:call(M.play, second and "TWO" or "ONE")
    label(screen, skill, "txt_num", static("app.WeaponUtil", API.kin_skill, data))

    if second then
        label(screen, skill, "txt_num1", static("app.WeaponUtil", API.kin_extra, data))
    end
end

local first_fixed = core.enum("app.HunterDef.ACTIVE_SKILL_Fixed", "A_SKILL_001")
local first_skill = core.enum("app.HunterDef.ACTIVE_SKILL", "A_SKILL_001")

local function mantle(screen, panel, data)
    panel:call(M.play, "LAYOUT_PAT06")
    local manager = sdk.get_managed_singleton("app.PlayerManager")
    local player = manager and manager:call(API.player)
    local hunter = player and player:call(API.hunter)
    local ctrl = hunter and hunter:call(API.controller)
    local active = ctrl and ctrl:call(API.active)
    local id = data:call(API.id)
    local index = id and id:call(API.fixed) - first_fixed + first_skill
    local skill = active and index and index >= 0 and index < active:get_size() and active:get_element(index)

    for i, method in ipairs({ API.duration, API.cooldown }) do
        local slot = find(panel, "PNL_mantle0" .. (i - 1))
        slot:call(API.hide, not skill)

        if skill then
            screen:call(API.format, find(slot, "txt_num"), seconds, math.floor(skill:call(method)), nil)
        end
    end
end

local function entry(info, pet)
    if pet then
        local eq = info:call(API.pet_set)
        local weapon = eq and eq:call(API.pet_weapon)
        if weapon then
            return "pet_weapon", weapon, weapon:call(API.pet_weapon_name)
        end

        local armor = eq and eq:call(API.pet_armor)
        if armor then
            return "pet_armor", armor, armor:call(API.pet_armor_name)
        end

        return
    end

    local eq = info:call(API.set)
    local data = info:call(API.mantle)
    if data then
        return "mantle", data, static("app.ItemDef", API.item_name, data:call(API.item))
    end

    data = info:call(API.outer)
    if data then
        return "outer", data, data:call(API.outer_name)
    end

    if eq then
        data = eq:call(API.weapon)
        if data then
            return "weapon", data, data:call(API.weapon_name), eq
        end

        data = eq:call(API.armor)
        if data then
            return "armor", data, data:call(API.armor_name), eq
        end

        data = eq:call(API.charm)
        if data then
            return "charm", data, data:call(API.charm_name), eq
        end

        data = eq:call(API.insect)
        if data then
            return "insect", data, data:call(API.insect_name)
        end
    end

    data = info:call(API.standalone)
    if data then
        return "outer", data, data:call(API.weapon_name)
    end
end

function details.name(info, pet)
    local _, _, guid = entry(info, pet)
    return guid
end

function details.new(panel)
    for _, name in ipairs({ "PNL_ref_newMark", "PNL_ref_MultiCheckBox", "PNL_ref_FavoriteIcon", "PNL_ref_iconAdd",
        "PNL_genderIcon", "PNL_ref_ef_rare_equipment", "PNL_ref_icon00", "tex_iconFrame00" }) do
        find(panel, name):call(API.hide, true)
    end

    return { panel = panel }
end

function details.draw(screen, row, info, pet)
    local panel = row.panel
    local kind, data, guid, eq = entry(info, pet)
    if not kind then
        return false
    end

    label(screen, panel, "txt_PartName", guid)

    if kind == "weapon" then
        weapon(screen, row, eq, data)
    elseif kind == "armor" then
        armor(panel, static("app.EquipUtil", API.defense, eq, nil), static("app.EquipUtil", API.resist, eq, nil), false)
    elseif kind == "pet_armor" then
        armor(panel, data:call(API.pet_def), data:call(API.pet_resist), true)
    elseif kind == "pet_weapon" then
        pet_weapon(screen, panel, data)
    elseif kind == "charm" then
        panel:call(M.play, "LAYOUT_PAT05")
    elseif kind == "mantle" then
        mantle(screen, panel, data)
    elseif kind == "insect" then
        insect(screen, panel, data)
    else
        panel:call(M.play, "LAYOUT_PAT03")
    end

    if eq then
        skills(screen, panel, eq)
        decorations(row, eq)
    end

    return true
end

function details.release(row)
    for _, key in ipairs({ "gauge", "slot0", "slot1", "slot2" }) do
        if row[key] then
            row[key]:release()
            row[key] = nil
        end
    end
end

return details
