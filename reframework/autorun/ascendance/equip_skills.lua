local core = require("ascendance.core")
local labels = require("ascendance.data.facility").bracer
local skills = {}

local API = core.api {
    innate = { "app.EquipUtil", "getActivateSkillList(app.EquipDef.EquipSet, System.Boolean, System.Boolean)" },
    all = { "app.EquipUtil", "getActivateSkillList(System.Collections.Generic.List`1<app.EquipDef.EquipSet>, System.Boolean, System.Boolean)" },
    jewel = { "app.EquipUtil", "getAccessorySkillList(app.EquipDef.ACCESSORY_ID)" },
    count = { "System.Collections.Generic.List`1<app.EquipDef.EquipSet>", "get_Count()" },
    item = { "System.Collections.Generic.List`1<app.EquipDef.EquipSet>", "get_Item(System.Int32)" },
    skill = { "app.EquipDef.EquipSkillInfo", "get_Skill()" },
    level = { "app.EquipDef.EquipSkillInfo", "get_SkillLv()" },
    max = { "app.EquipDef.EquipSkillInfo", "get_SkillMaxLv()" },
    index = { "app.EquipDef.EquipSet", "get_EquipIndex()" },
    info = { "app.EquipDef.EquipSet", "get_WorkInfo()" },
    work = { "app.EquipDef.EquipWorkInfo", "get_Work()" },
    setup = { "app.GUI080000SkillPageBase", "setupSkill(System.Collections.Generic.List`1<app.EquipDef.EquipSet>)" },
    single = { "app.GUI080000SkillPageBase", "setupSkill(app.EquipDef.EquipSet)" },
    scroll = { "app.GUI080000SkillPageBase", "skillScrollListSetup(System.Int32, System.Int32)" },
    close = { "app.GUI080000", "onClose()" },
    row = { "app.GUI080000EquipSkillParts", ".ctor(via.gui.Panel, app.GUIBaseApp)" },
    status = { "app.GUI080000EquipSkillParts", "setSkill(app.EquipDef.EquipSkillInfo)" },
    compare = { "app.GUI080000EquipSkillParts", "setSkill(app.EquipDef.EquipSkillInfo, app.EquipDef.EquipSkillInfo)" },
    select = { "app.GUI080001EquipTypeSelect", "activateCallback()" },
    box = { "app.GUI080001EquipBoxController", "activateCallback()" },
    open = { "app.GUI080001AccessoryBoxParts", "activateCallback()" },
    leave = { "app.GUI080001AccessoryBoxParts", "deactivateCallback()" },
    target = { "app.cGUISkillListPartsBase", "setTargetSkillWork(app.EquipDef.EquipSet, System.Collections.Generic.List`1<app.EquipDef.EquipSet>, System.Boolean)" },
    extra = { "app.cGUISkillListPartsBase", "setTargetSkillWork(app.EquipDef.EquipSet, System.Collections.Generic.List`1<app.EquipDef.EquipSkillInfo>)" },
    swap = { "app.cGUISkillListPartsBase", "setTargetReplaceAccessory(app.EquipDef.EquipSet, app.EquipDef.ACCESSORY_ID[], System.Collections.Generic.List`1<app.EquipDef.EquipSet>, System.Boolean)" },
    series = { "app.cGUISkillListPartsBase", "setTargetSkillSeries(app.EquipDef.EquipSet[])" },
    names = { "app.cGUISkillListPartsBase", "setTargetSkill(System.Collections.Generic.List`1<app.HunterDef.Skill>, System.Boolean)" },
    decoration = { "app.cGUISkillListPartsBase", "setTargetAccessory(app.EquipDef.ACCESSORY_ID)" },
    list = { "app.cGUISkillListPartsBase", "getCurrentTargetSkillInfo()" },
    update = { "app.cGUISkillListPartsBase", "updateListItem(System.Int32, via.gui.SelectItem, System.Int32)" },
    screen = { "app.cGUIPartsBaseApp", "get_Owner()" },
    play = { "ace.GUIUtil", "setObjectPlayState(via.gui.Control, System.String, System.Boolean)" },
    format = { "app.GUIBaseApp", "setMessageApp(via.gui.Text, System.Guid, System.Func`2<System.String,System.String>, System.Int32[])" },
}

local INVALID = core.enum("app.EquipDef.ACCESSORY_ID", "INVALID")
local MAIN = core.enum("app.EquipDef.EQUIP_INDEX", "WEAPON")
local RESERVE = core.enum("app.EquipDef.EQUIP_INDEX", "RESERVE_WEAPON")
local SINGLE = core.enum("app.cGUISkillListPartsBase.DISP_SKILL_TYPE", "SINGLE")
local ALL = core.enum("app.cGUISkillListPartsBase.DISP_SKILL_TYPE", "ALL")

-- StatusUIData.IsDispSkillOver
local hidden = {
    [core.enum("app.GUIStatusDef.ViewType_Fixed", "START_MENU")] = true,
    [core.enum("app.GUIStatusDef.ViewType_Fixed", "HUNTER_MYSET")] = true,
    [core.enum("app.GUIStatusDef.ViewType_Fixed", "HUNTER_MYSET_VIEW")] = true,
    [core.enum("app.GUIStatusDef.ViewType_Fixed", "HUNTER_EQUIP_LIST")] = true,
}

local util = sdk.find_type_definition("app.EquipUtil")
local list_type = sdk.find_type_definition("System.Collections.Generic.List`1<app.EquipDef.EquipSet>")
local innate = util:get_method(API.innate)
local jewel = util:get_method(API.jewel)
local play = sdk.find_type_definition("ace.GUIUtil"):get_method(API.play)
local title = ValueType.new(sdk.find_type_definition("System.Guid"))

for i, word in ipairs(labels.over) do
    title:write_dword((i - 1) * 4, word)
end

local jewels, pages, drawing, collecting = {}, {}, {}, {}
local dialog, steady

local function add(totals, list)
    for i = 0, list:call("get_Count") - 1 do
        local info = list:call("get_Item", i)
        local id = info:call(API.skill)
        totals[id] = (totals[id] or 0) + info:call(API.level)
    end
end

-- The base game caps a piece's combined levels before summing the set (0x9a2d154).
local function piece(totals, eq)
    if not eq then
        return
    end

    add(totals, innate:call(nil, eq, false, false))
    local info = eq:call(API.info)
    local work = info and info:call(API.work)
    local ids = work and work:get_field("EquipmentAccessoryIdArray")
    if not ids then
        return
    end

    for i = 0, ids:get_size() - 1 do
        local id = ids:get_element(i)
        if id ~= INVALID then
            local levels = jewels[id]
            if not levels then
                levels = {}
                add(levels, jewel:call(nil, id))
                jewels[id] = levels
            end

            for skill, value in pairs(levels) do
                totals[skill] = (totals[skill] or 0) + value
            end
        end
    end
end

local function total(sets, main)
    local totals = {}
    local inactive = main and RESERVE or MAIN

    -- Previews can pass a stack list (0x4cbe534, 0x40f4b5e).
    for i = 0, sdk.call_native_func(sets, list_type, API.count) - 1 do
        local eq = sdk.call_native_func(sets, list_type, API.item, i)
        if eq and eq:call(API.index) ~= inactive then
            piece(totals, eq)
        end
    end

    return totals
end

local function overflow(totals, info)
    if totals and info and core.cfg.enabled then
        local raw = totals[info:call(API.skill)]
        local cap = info:call(API.max)
        if raw and raw > cap and info:call(API.level) == cap then
            return raw, cap
        end
    end
end

local function show(panel, state)
    if panel then
        play:call(nil, panel, state, false)
    end
end

local function collect(args, dest)
    local tid = sdk.to_int64(args[1])
    local storage = thread.get_hook_storage()
    storage.tid, storage.outer = tid, collecting[tid]
    collecting[tid] = dest
end

local function finish(ret)
    local storage = thread.get_hook_storage()
    if storage.tid then
        collecting[storage.tid] = storage.outer
    end

    return ret
end

local function status(row, info)
    local panel = row.panel
    local data = row.owner:get_field("_CurrentStatusUIData")
    local over = data and not hidden[data:get_field("ViewType")] and overflow(row.totals, info)
    local state = over and (steady and "DEFAULT" or "OVER") or "DISABLE"
    show(core.find_control(panel, "PNL_LevelOver"), state)
    show(core.find_control(panel, "PNL_s_Lv/PNL_LevelOver_point"), state)
end

local function row_skill(args)
    local row = drawing[sdk.to_int64(args[1])]
    if row and row.parts == sdk.to_int64(args[2]) then
        row.parts = nil
        core.guard("skill warning", status, row, sdk.to_managed_object(args[3]))
    end
end

local function active_rows()
    local page = sdk.find_type_definition("app.GUI080000SkillPageBase")
    local entry = sdk.find_type_definition("app.GUI080000EquipSkillParts")

    sdk.hook(page:get_method(API.setup), function(args)
        local target = {}
        pages[sdk.to_int64(args[2])] = target
        collect(args, target)
    end, finish)

    sdk.hook(page:get_method(API.single), function(args)
        pages[sdk.to_int64(args[2])] = nil
    end)

    sdk.hook(page:get_method(API.scroll), function(args)
        local tid = sdk.to_int64(args[1])
        thread.get_hook_storage().tid = tid
        local target = pages[sdk.to_int64(args[2])]
        drawing[tid] = { totals = target and target[ALL] }
    end, function(ret)

        drawing[thread.get_hook_storage().tid] = nil
        return ret
    end)

    -- skillScrollListSetup constructs the row on the stack (0x6a5595d).
    sdk.hook(entry:get_method(API.row), function(args)
        local row = drawing[sdk.to_int64(args[1])]
        if row then
            row.parts = sdk.to_int64(args[2])
            row.panel = sdk.to_managed_object(args[3])
            row.owner = sdk.to_managed_object(args[4])
        end
    end)

    sdk.hook(entry:get_method(API.status), row_skill)
    sdk.hook(entry:get_method(API.compare), row_skill)

    sdk.hook(sdk.find_type_definition("app.GUI080000"):get_method(API.close), function()
        pages = {}
    end)
end

local function target(args, method)
    dialog = { owner = sdk.to_int64(args[2]) }
    collect(args, dialog)

    if core.cfg.enabled and (method == API.target or method == API.extra or method == API.swap) then
        dialog[SINGLE] = {}
        piece(dialog[SINGLE], sdk.to_managed_object(args[3]))
    end
end

local function update(parts, index, item)
    local panel = core.find_control(item, "PNL_LevelOver")
    if not panel then
        return
    end

    local totals = dialog and dialog.owner == parts:get_address() and dialog[parts:get_field("_CurrentDispSkillType")]
    local list = totals and parts:call(API.list)
    local info = list and index < list:call("get_Count") and list:call("get_Item", index)
    local raw, cap = overflow(totals, info)
    show(panel, raw and "DEFAULT" or "DISABLE")

    if raw then
        local params = sdk.create_managed_array("System.Int32", 2)
        params[0], params[1] = raw, cap
        parts:call(API.screen):call(API.format, core.find_control(panel, "txt_lvNum_over"), title, nil, params)
    end
end

local function info_rows()
    local parts = sdk.find_type_definition("app.cGUISkillListPartsBase")

    for _, method in ipairs({ API.target, API.extra, API.swap, API.series, API.names, API.decoration }) do
        sdk.hook(parts:get_method(method), function(args)
            core.guard("skill target", target, args, method)
        end, finish)
    end

    sdk.hook(parts:get_method(API.update), function(args)
        core.guard("skill count", update, sdk.to_managed_object(args[2]), sdk.to_int64(args[3]) & 0xffffffff,
            sdk.to_managed_object(args[4]))
    end)
end

function skills.close()
    steady, dialog = nil, nil
end

function skills.install()
    -- Both panels pass the selected weapon and any pending substitutions here.
    sdk.hook(util:get_method(API.all), function(args)
        local current = collecting[sdk.to_int64(args[1])]
        if current and core.cfg.enabled and sdk.to_int64(args[2]) ~= 0 then
            current[ALL] = core.guard("skill preview", total, args[2], sdk.to_int64(args[4]) & 1 ~= 0)
        end
    end)

    active_rows()
    info_rows()

    local function animation(kind, method, disabled)
        sdk.hook(sdk.find_type_definition(kind):get_method(method), function()
            steady = disabled
        end)
    end

    animation("app.GUI080001EquipTypeSelect", API.select, true)
    animation("app.GUI080001EquipBoxController", API.box, false)
    animation("app.GUI080001AccessoryBoxParts", API.open, false)
    animation("app.GUI080001AccessoryBoxParts", API.leave, true)
end

return skills
