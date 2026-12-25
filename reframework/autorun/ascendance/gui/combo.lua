local core = require("ascendance.core")
local guide = require("ascendance.gui.guide")

local combo = {}

local API = core.api {
    display = { "app.GUI600100",
        "updateTrainingRecommendComboDisplay(app.WeaponDef.TYPE, System.Boolean, System.Boolean)" },
    setting = { "app.VariousDataManager", "get_Setting()" },
    guide = { "app.user_data.VariousDataManagerSetting", "get_ActionGuideSetting()" },
    values = { "ace.user_data.ExcelUserData", "get_Values()" },
}

local ID, NAME = "_ComboID", "_ComboName" -- same fields in every weapon's combo row class

local shown = {} -- per weapon. true: Boost combos, false: the game's own, nil: not known yet
local broken = {}

local function select_rows(rules, data, values, boosted)
    local count = values:get_size()
    if count ~= #rules.original and count ~= #rules.rows then
        return false
    end

    local want = boosted and rules.rows or rules.original
    local row = values:get_element(0)
    if not row or row:get_type_definition():get_full_name() ~= rules.variant then
        return false
    end

    if not rules[count] then
        rules[count] = values:add_ref()
    end

    if not rules[#want] then
        local rows = core.new_array("ace.user_data.ExcelUserData.cData", #want):add_ref()
        local offset = row:get_type_definition():get_field(NAME):get_offset_from_base()

        for i, entry in ipairs(want) do
            local item = sdk.create_instance(rules.variant):add_ref()
            item:set_field("_Index", i - 1)
            item:set_field(ID, entry.id)

            for k, word in ipairs(entry.name) do
                item:write_dword(offset + 4 * (k - 1), word)
            end

            rows:call("Set", i - 1, item)
            item:release()
        end

        rules[#want] = rows
    end

    if values ~= rules[#want] then
        data:set_field("_Values", rules[#want])
    end

    return true
end

local function point(rules, boosted)
    local manager = sdk.get_managed_singleton("app.VariousDataManager")
    local setting = manager and manager:call(API.setting)
    local guide = setting and setting:call(API.guide)
    local data = guide and guide:call(rules.table)
    local values = data and data:call(API.values)

    if values and rules.variant then
        return select_rows(rules, data, values, boosted)
    end

    if not values or values:get_size() < #rules.rows then
        return false
    end

    local writes = {}

    for i, entry in ipairs(rules.rows) do
        local row = values:get_element(i - 1)
        local td = row and row:get_type_definition()
        local id, name = td and td:get_field(ID), td and td:get_field(NAME)

        if not id or not name then
            return false
        end

        local id_at, name_at = id:get_offset_from_base(), name:get_offset_from_base()
        local now, first = row:read_dword(id_at) & 0xFFFFFFFF, row:read_dword(name_at) & 0xFFFFFFFF
        if now ~= row:get_field(ID) or (now ~= entry.id and now ~= entry.base_id)
            or (first ~= entry.name[1] and first ~= entry.base_name[1]) then
            return false
        end

        writes[#writes + 1] = {
            row,
            id_at,
            name_at,
            boosted and entry.id or entry.base_id,
            boosted and entry.name or entry.base_name
        }
    end

    for _, w in ipairs(writes) do
        w[1]:write_dword(w[2], w[4])

        for k = 1, 4 do
            w[1]:write_dword(w[3] + 4 * (k - 1), w[5][k])
        end
    end

    return true
end

function combo.install(weapon_of)
    local gui = sdk.find_type_definition("app.GUI600100")
    if not gui or not API.display or not API.setting or not API.guide or not API.values then
        return
    end

    sdk.hook(gui:get_method(API.display), function(args)
        -- with the mod off there is no core.player, and the game's own rows have to come back
        local p = core.cfg.enabled and core.player or { weapon = sdk.to_int64(args[3]) & 0xFFFFFFFF }
        local weapon = weapon_of(p)
        local rules = weapon and weapon.combo_rules
        if not rules or broken[p.weapon] or sdk.to_int64(args[3]) & 0xFFFFFFFF ~= p.weapon then
            return
        end

        local want = core.cfg.enabled == true and guide.visible(weapon, "boost") == true
        if want == shown[p.weapon] then
            return
        end

        core.guard("training combos", function()
            if not point(rules, want) then
                broken[p.weapon] = true
                core.fail("training combos", "combo table not as expected; the lines stay the game's own")
                return
            end

            shown[p.weapon] = want
            -- forces the screen to rebuild its lines
            sdk.to_managed_object(args[2]):set_field("_ComboLastDispWeaponType", -1)
        end)
    end)
end

local LOG = core.api {
    update = { "app.cGUI600100ActionLogParts", "onUpdate()" },
    release = { "app.cGUI600100ActionLogParts", "partsRelease()" },
    add = { "app.cGUI600100ActionLogParts", "duplicateLogParts(app.ACTION_GUIDE_VIEW_PARAM, System.Boolean)" },
    full = { "app.cGUI600100ActionLogParts", "checkOverflowNextParts()" },
    count = { "System.Collections.Generic.List`1<app.cGUI600100ActionLogParts.cGUIActionGuideLogParts>",
        "get_Count()" },
    item = { "System.Collections.Generic.List`1<app.cGUI600100ActionLogParts.cGUIActionGuideLogParts>",
        "get_Item(System.Int32)" },
    device = { "app.GUIManager", "get_LastInputDeviceIgnoreMouseMove()" },
    guide = { "app.GUIManager", "get_ActionGuide()" },
    drop = { "app.cGUIActionGuideController", "firstRemoveActionGuideLog()" },
    lit = { "app.cGUI600100ActionLogParts.cGUIActionGuideLogParts", "setIsActive(System.Boolean)" },
    look = { "via.gui.Control", "get_PlayState()" },
}

local PAD = core.enum("ace.GUIDef.INPUT_DEVICE", "PAD")
local SLIDE = core.enum("app.cGUI600100ActionLogParts.STATE", "SLIDE")
local with_pad -- whether the lines of the training log show pad buttons

-- The base game keeps the icons a line was made with. The beta makes the lines again when the player changes between pad
-- and keyboard, one fewer if they no longer fit (cGUI600100ActionLogParts.partsInputUpdate, 0xc6f3510).
local function refresh_log(log)
    local manager = sdk.get_managed_singleton("app.GUIManager")
    local pad = manager and manager:call(LOG.device) == PAD
    if manager == nil or pad == with_pad or log:get_field("_CurrentState") >= SLIDE then
        return
    end

    local lines, params, looks = log:get_field("_ActionGuideLogParts"), {}, {}

    for i = 0, with_pad ~= nil and lines:call(LOG.count) - 1 or -1 do
        local line = lines:call(LOG.item, i)
        local back = line:get_field("_BackGround")
        params[#params + 1] = line:get_field("_ActionGuideViewParam"):add_ref()

        if back then
            looks[back:call(LOG.look) or ""] = true
        end
    end

    with_pad = pad

    if #params == 0 then
        return
    end

    local request = log:get_field("_CurrentLogRequestParam")
    local probe = sdk.create_instance("app.ACTION_GUIDE_LOG_REQUEST_PARAM"):add_ref()
    local first = 1
    log:call(LOG.release)
    log:set_field("_CurrentLogRequestParam", probe)

    for _, param in ipairs(params) do
        probe:set_field("ActionGuideLogViewParam", param)

        if log:call(LOG.full) == true then
            first = 2
            break
        end

        log:call(LOG.add, param, true)
    end

    log:set_field("_CurrentLogRequestParam", request)

    if first == 2 then
        log:call(LOG.release)
        manager:call(LOG.guide):call(LOG.drop)

        for i = first, #params do
            log:call(LOG.add, params[i], true)
        end
    end

    -- The last line added is lit. The beta keeps it lit only if a line was lit before (0xc6f384c).
    lines = log:get_field("_ActionGuideLogParts")
    local count = lines and lines:call(LOG.count) or 0
    local last = count > 0 and lines:call(LOG.item, count - 1) or nil
    local back = last and last:get_field("_BackGround")

    if back and not looks[back:call(LOG.look) or ""] then
        last:call(LOG.lit, false)
    end

    for _, param in ipairs(params) do
        param:release()
    end
end

function combo.install_log()
    if not sdk.find_type_definition("app.cGUI600100ActionLogParts.cGUIActionGuideLogParts") then
        return
    end

    for _, needed in ipairs({ "update", "release", "add", "full", "count", "item", "device", "guide", "drop", "lit", "look" }) do
        if not LOG[needed] then
            return
        end
    end

    sdk.hook(sdk.find_type_definition("app.cGUI600100ActionLogParts"):get_method(LOG.update), function(args)
        if core.cfg.enabled then
            core.guard("training log", refresh_log, sdk.to_managed_object(args[2]))
        end
    end)
end

return combo
