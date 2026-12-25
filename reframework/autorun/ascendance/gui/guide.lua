local core = require("ascendance.core")
local boost = require("ascendance.player.common.boost")
local common = require("ascendance.data.common").guide

local guide = {}

local API = core.api {
    update = { "app.cGUIActionGuideController", "update()" },
    guide = { "app.user_data.VariousDataManagerSetting", "get_ActionGuideSetting()" },
    refresh = { "app.GUIActionGuideParamGetter", "updateCommonFilterDataList()" },
    view = { "app.cGUIActionGuideController", "updateActionGuideViewParam()" },
    training_refresh = { "app.GUI600100", "updateDispActionName()" },
    hud_refresh = { "app.GUI020014", "updateDispActionName(app.ACTION_GUIDE_PL_PARAM)" },
    red = { "app.cActionGuideUniqueParam_Wp03", "get_IsRedAura()" },
    info = { "app.HunterCharacter", "get_CurrentActionInfo()" },
    sub_info = { "app.HunterCharacter", "get_CurrentSubActionInfo()" },
    prev_info = { "app.HunterCharacter", "get_PrevActionInfo()" },
    prev_id = { "app.HunterCharacter.cPrevActionInfo", "get_ActionGuideID()" },
    prev_set = { "app.HunterCharacter.cPrevActionInfo", "set_ActionGuideID(System.Int32)" },
    sub_get = { "app.HunterCharacter.cCurSubActionInfo", "get_ActionGuideID()" },
    sub_set = { "app.HunterCharacter.cCurSubActionInfo", "set_ActionGuideID(System.Int32)" },
    get_id = { "app.HunterCharacter.cCurActionInfo", "get_ActionGuideID()" },
    set_id = { "app.HunterCharacter.cCurActionInfo", "set_ActionGuideID(System.Int32)" },
    own_id = { "app.cHunterBaseActionBase", "get_ActionGuideID()" },
    action = { "ace.cActionController", "get_CurrentAction()" },
    previous = { "ace.cActionController", "get_PrevAction()" },
    lit = { "app.GUI020014", "isSelectActionGuide(app.ACTION_GUIDE_PL_PARAM, app.ACTION_GUIDE_VIEW_PARAM)" },
    play_guide_tab = { "app.GUI600200PartsContentsList", "setupTab(System.Int32, System.Int32)" },
    action_exit = { "app.HunterCharacter", "doBaseActionExit(ace.ACTION_ID, System.Boolean)" },
    weapon_change = { "app.HunterCharacter", "changeWeaponResetPrevActionID()" },
    flag_off = { "app.HunterCharacter", "offHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
}

local PLAY = core.api {
    setup = { "app.GUI600200", "setupList(app.user_data.WeaponTutorial)" },
    close = { "app.GUI600200", "onClose()" },
    entries = { "app.user_data.WeaponTutorial", "get_Values()" },
    caption = { "app.GUI600200PartsCaption", "setCaption(app.user_data.WeaponTutorial.cData)" },
    set_gauge = { "app.user_data.WeaponTutorial.cData", "set_IconPicture(app.ActionGuidanceGaugeTexture.ID)" },
    gauge_id = { "app.user_data.ActionGuidanceGaugeTextureData.cData", "set_Id(app.ActionGuidanceGaugeTexture.ID)" },
    gauges = { "app.user_data.VariousDataManagerSetting", "get_ActionGuidanceGaugeTextureData()" },
    set_picture = { "app.user_data.WeaponTutorial.cData", "set_CaptionPicture(app.ActionGuidanceTexture.ID)" },
    picture_id = { "app.user_data.ActionGuidanceTextureData.cData", "set_Id(app.ActionGuidanceTexture.ID)" },
    pictures = { "app.user_data.VariousDataManagerSetting", "get_ActionGuidanceTextureData()" },
    set_movie = { "app.user_data.WeaponTutorial.cData", "set_CaptionMovie(app.ActionGuidanceMovie.ID)" },
    movie_id = { "app.user_data.ActionGuidanceMovieData.cData", "set_Id(app.ActionGuidanceMovie.ID)" },
    settings = { "app.VariousDataManager", "get_Setting()" },
    movies = { "app.user_data.VariousDataManagerSetting", "get_ActionGuidanceMovieData()" },
    tabs = { "app.GUI600200PartsContentsList", "setupCategory()" },
    page = { "app.GUI600200PartsContentsList", "updateListItem(System.Int32, via.gui.SelectItem, System.Int32)" },
    pages_owner = { "app.GUI600200PartsContentsList", "get_MyOwner()" },
    dots = { "app.GUI600200PartsContentsList", "get__PartsDotTab()" },
    category = { "app.GUI600200PartsCategoryList", "updateListItem(System.Int32, via.gui.SelectItem, System.Int32)" },
    categories_owner = { "app.GUI600200PartsCategoryList", "get_MyOwner()" },
    mode = { "app.GUI600200", "get_Mode()" },
    data = { "app.GUI600200", "get_DataLists()" },
    selected = { "app.GUI600200", "get_CurrentCategoryIndex()" },
    steps = { "app.GUI600200.WPTData", "get_Datas()" },
    id = { "app.user_data.WeaponTutorial.cData", "get_DataId()" },
    dot_color = { "app.cGUIDotTab", "setColor(System.Int32, app.cGUIDotTab.DotColorType)" },
    pattern = { "via.gui.Control", "set_StatePattern(System.UInt32)" },
}

local WEAPON_PAGES = core.enum("app.GUI600200.MODE", "WEAPON")
local USE_PREV = core.enum("app.HunterDef.CONTINUE_FLAG", "USE_PREV_ACTION_GUIDE_ID")
local YELLOW = core.enum("app.cGUIDotTab.DotColorType", "YELLOW")
local BLUE = core.enum("app.cGUIDotTab.DotColorType", "BLUE")
local light = core.enum("app.WeaponDef.TYPE", "LIGHT_BOWGUN")
local heavy = core.enum("app.WeaponDef.TYPE", "HEAVY_BOWGUN")

-- The mouse and keyboard keys of the player's functions, and the game's list of all keys.
local KEYS = core.api {
    rows = { "ace.user_data.GameKeyDefinition", "get_Values()" },
    keys = { "ace.user_data.GameKeyDefinition.cData", "get_Key()" },
    all = { "app.user_data.GameInputManagerSetting", "get_RawKeyDefinitonMkb()" },
    all_keys = { "ace.user_data.RawKeyDefinition", "get_Values()" },
}

local COMMON = core.enum("app.ACTION_GUIDE_VIEW_PARAM_TYPE", "COMMON")
local GUID_SIZE = 16
local ARRAY_DATA = 0x20 -- offset of the first element in a managed array

local swapped -- address of the action whose guide id was replaced
local hunter_out -- the player's hunter while one of its actions ends

local guid_offset

local function bind_key(keys, all, slot, name)
    local number = name and core.mouse_keys()[name]
    local key = number and all:get_element(number)
    local to = ARRAY_DATA + slot * GUID_SIZE

    for k = 0, GUID_SIZE - 8, 8 do
        local value = key and key:read_qword(guid_offset + k) or 0
        if keys:read_qword(to + k) ~= value then
            keys:write_qword(to + k, value)
        end
    end
end

-- Puts the player's Boost keys into the spare rows (core.KEY_ROW). Resetting the key settings empties them.
function guide.bind_keys()
    local inputs = sdk.get_managed_singleton("app.GameInputManager")
    local functions = inputs and inputs:get_field("_UserMkbPlayerGameKeyDefData")
    local rows = functions and KEYS.rows and KEYS.keys and functions:call(KEYS.rows)
    local setting = inputs and KEYS.all and KEYS.all_keys and inputs:get_field("_Setting")
    local all = setting and core.array(setting:call(KEYS.all):call(KEYS.all_keys))

    if not rows or not all or rows:call("get_Count") <= core.KEY_ROW.toggle then
        return
    end

    local cfg = core.cfg
    guid_offset = guid_offset or sdk.find_type_definition("ace.user_data.RawKeyDefinition.cData"):get_field("_InstanceGuid")
        :get_offset_from_base()

    local action = rows:call("get_Item", core.KEY_ROW.action):call(KEYS.keys)
    local toggle = rows:call("get_Item", core.KEY_ROW.toggle):call(KEYS.keys)
    bind_key(action, all, 0, cfg.key_boost_action)
    bind_key(action, all, 1, cfg.key_boost_action_2)
    bind_key(toggle, all, 0, cfg.key_boost_toggle)
    bind_key(toggle, all, 1, cfg.key_boost_toggle_2)
end

-- With enough gauge the beta's guide of a sheathed hunter has a row for Boost in place of crouching
-- (cHunterExtendPlayer.updateActionGuide, beta 0x1c196e0).
local function sheathed(controller, info, sub)
    local state = API.get_id and common.sheathed[info:call(API.get_id)]
    local called = controller:get_field("_ProgramCallActionGuideID")

    if state and (called == -1 or called == common.replaced) and boost.available("BOOST")
        and (not sub or sub:call(API.sub_get) == -1) then
        controller:set_field("_ProgramCallActionGuideID", state)
        controller:set_field("_RequestGuideIDType", COMMON)
    end
end

local cache
local refresh_common = API.refresh and sdk.find_type_definition("app.GUIActionGuideParamGetter"):get_method(API.refresh)

local function restore_ids(p)
    for _, entry in pairs(cache.moves) do
        local action, ids = entry.action, entry.ids
        if action:call(API.own_id) == ids[2] then
            action:set_field("_ActionGuideID", ids[1])
        end

        action:release()
    end

    if not p or p.hunter:get_address() ~= cache.hunter then
        return
    end

    local hunter = p.hunter
    local controller = hunter:call(core.API.base_controller)
    local action = controller and controller:call(API.action)
    local current = action and hunter:call(API.info)
    local id = current and current:call(API.get_id)
    local move = action and cache.moves[action:get_address()]
    if id and (move and move.ids[2] == id or swapped == action:get_address() and id == cache.current
        or cache.carrier == action:get_address() and id == cache.carrier_id) then
        current:call(API.set_id, action:call(API.own_id))
    end

    local previous = hunter:call(API.prev_info)
    local prior = previous and previous:call(API.prev_id)
    local last = controller and controller:call(API.previous)
    local entry = last and cache.moves[last:get_address()]
    local saved = prior == cache.written and cache.previous or prior
    if entry and saved == entry.ids[2] then
        saved = entry.ids[1]
    end

    if saved and saved ~= prior then
        previous:call(API.prev_set, saved)
    end
end

function guide.reset()
    if not cache then
        return
    end

    core.guard("button guide ids", restore_ids, core.player)
    swapped = nil

    for _, entry in ipairs(cache.tables) do
        if core.same(cache.owner:get_field(entry.field), entry.rows) then
            cache.owner:set_field(entry.field, entry.base)

            if entry.field == "_ActionGuideData_Common" then
                refresh_common:call(nil)
            end
        end

        entry.base:release()
        entry.rows:release()
    end

    cache.owner:release()

    for id, lists in pairs(cache.actions) do
        cache.dict:call("set_Item", id, lists.original)

        for _, list in pairs(lists) do
            list:release()
        end
    end

    cache.dict:release()
    cache = nil
end

local function load_rows(owner, rules)
    local name = string.format("app.user_data.ActionGuideData_%s", rules.kind)
    local field = "_ActionGuideName_" .. rules.kind
    local names = owner:get_field(field)
    local rows = names and sdk.create_userdata(name, rules.resource)
    if rows and rows:get_field("_Values") then
        rows:call("init(" .. name .. "Name)", names)
        return rows
    end
end

local function prepare(rules, hunter)
    local manager = sdk.get_managed_singleton("app.VariousDataManager")
    local setting = manager and manager:call(PLAY.settings)
    local owner = setting and setting:call(API.guide)
    if not owner or not refresh_common then
        return
    end

    local tables = {}

    local function add(field, rows)
        local base = owner:get_field(field)
        if base and rows and rows:get_field("_Values") then
            tables[#tables + 1] = { field = field, base = base, rows = rows }
            return true
        end
    end

    local data = load_rows(owner, rules)
    local dict = data and data:get_field("ActionGuideIDToTransitionActionList")
    if not dict or dict:call("get_Count") == 0 or not add("_ActionGuideData_" .. rules.kind, data)
        or not add("_ActionGuideData_Common", load_rows(owner, common)) then
        return
    end

    if rules.aim_resource then
        local aim = sdk.create_userdata("app.user_data.ActionGuideData_Wp10MarkingShellAim", rules.aim_resource)
        if not add("_ActionGuideMarkingShellAim_Wp10", aim) then
            return
        end
    end

    for _, entry in ipairs(tables) do
        entry.base:add_ref()
        entry.rows:add_ref()
    end

    cache = {
        owner = owner:add_ref(),
        hunter = hunter:get_address(),
        tables = tables,
        rules = rules,
        dict = dict:add_ref(),
        actions = {},
        moves = {},
    }
end

local function activate(hunter)
    for _, entry in ipairs(cache.tables) do
        cache.owner:set_field(entry.field, entry.rows)
    end

    -- getTransitionActions_Common (0x5d0069d) reads a filtered copy.
    refresh_common:call(nil)
    local controller = hunter:call(core.API.base_controller)
    local current = controller and controller:call(API.action)
    local info = current and hunter:call(API.info)

    for key, ids in pairs(cache.rules.actions) do
        local action = core.action(hunter, key // 1000, key % 1000)
        if action and action:call(API.own_id) == ids[1] then
            cache.moves[action:get_address()] = { action = action:add_ref(), ids = ids }
            action:set_field("_ActionGuideID", ids[2])

            if info and core.same(current, action) and info:call(API.get_id) == ids[1] then
                info:call(API.set_id, ids[2])
            end
        end
    end
end

-- getTransitionActions_TWIN_SWORD (base 0x5d02b0d) skips invalid stance actions before numbering views.
local function select_rows(weapon, hunter)
    local rules = weapon.guide_rules
    if not cache or cache.stale or cache.rules ~= rules or cache.hunter ~= hunter:get_address() then
        guide.reset()
        prepare(rules, hunter)

        if not cache then
            return
        end
    end

    local bit = weapon.trigger_row and 4 or boost.active and 2 or 1
    if cache.bit == bit then
        return true
    end

    for id, masks in pairs(rules.row_masks or {}) do
        local lists = cache.actions[id]
        if not lists then
            local original = cache.dict:call("get_Item", id)
            assert(original and original:call("get_Count") == #masks, "action guide row count " .. id)
            lists = { original = original:add_ref() }
            cache.actions[id] = lists
        end

        if not lists[bit] then
            local selected = lists.original:call("GetRange", 0, #masks):add_ref()

            for i = #masks, 1, -1 do
                if masks[i] & bit == 0 then
                    selected:call("RemoveAt", i - 1)
                end
            end

            lists[bit] = selected
        end

        cache.dict:call("set_Item", id, lists[bit])
    end

    if not cache.bit then
        activate(hunter)
    end

    cache.bit = bit
    return true
end

local air_guide

-- Read the live action. Even one frame of the carrier's id adds a training log entry.
local function swap(controller, p, weapon)
    if not core.guard("guide rows", select_rows, weapon, p.hunter) then
        guide.reset()
        return
    end

    local hunter = p.hunter
    local info = hunter:call(API.info)
    local action = hunter:call(core.API.base_controller):call(API.action)
    if not info or not action then
        return
    end

    local state = weapon.state
    if state and state.move and core.same(state.action, action) then
        cache.carrier, cache.carrier_id = action:get_address(), state.move.ActionGuideID
    end

    local sub = API.sub_info and API.sub_get and API.sub_set and hunter:call(API.sub_info)
    local category, index = core.live_action(hunter)
    local want, call, sub_guide

    if air_guide then
        want, call = air_guide(p, category, index, common.air)
    end

    local riding = want ~= nil
    if not riding then
        want, call, sub_guide = weapon.guide_id(p, category, index)
    end

    local replacement = want and -1 or sub_guide
    if sub and replacement then
        local id = sub:call(API.sub_get)
        if id ~= replacement then
            local saved = thread.get_hook_storage()
            saved.sub, saved.id, saved.written = sub, id, replacement
            sub:call(API.sub_set, replacement)
        end
    end

    if want then
        cache.current = want
        info:call(API.set_id, want)
        local previous = API.prev_info and API.prev_set and hunter:call(API.prev_info)
        if previous then
            local id = not riding and weapon.guide_prev and weapon.guide_prev() or want

            local prior = previous:call(API.prev_id)
            if prior ~= cache.written then
                cache.previous = prior
            end

            cache.written = id
            previous:call(API.prev_set, id)
        end

        controller:set_field("_ProgramCallActionGuideID", call or -1)

        if call then
            controller:set_field("_RequestGuideIDType", riding and COMMON or weapon.guide_type)
        end

        swapped = action:get_address()
    elseif swapped then
        if swapped == action:get_address() and API.own_id then
            info:call(API.set_id, action:call(API.own_id))
        end

        swapped = nil
    else
        sheathed(controller, info, sub)
    end
end

local function restore_sub(saved)
    if saved.sub:call(API.sub_get) == saved.written then
        saved.sub:call(API.sub_set, saved.id)
    end
end

local function number(x)
    if type(x) == "number" then
        return x
    end

    local ok, value = pcall(function() return x:get_field("value__") end)
    return ok and type(value) == "number" and value or nil
end

local function same_keys(keys, wanted, invalid)
    keys = core.array(keys)
    if not keys then
        return false
    end

    local n = 0

    for i = 0, keys:get_size() - 1 do
        local key = number(keys:get_element(i))
        if key ~= invalid and not (key == 0xFFFFFFFF and invalid == -1) then
            n = n + 1
            if key ~= nil and key ~= wanted[n] then
                return false
            end
        end
    end

    return n == #wanted
end

-- Two rows can differ only in how the button is pressed (mashed or once).
local function same_press(view, input)
    local types = input and core.array(view:get_field("PadKeyInputTypes"))
    return not types or types:get_size() == 0 or number(types:get_element(0)) == input
end

-- updateCommonInfo (beta 0x6b433) gives the trigger priority on the frame Boost turns on.
function guide.visible(weapon, when)
    if when == "trigger" then
        return weapon.trigger_row == true
    elseif when == "notrigger" then
        return weapon.trigger_row ~= true
    end

    local boosted = boost.active and not weapon.trigger_row

    if when == "normal" then
        return not boosted and not weapon.trigger_row
    elseif when == "notnormal" then
        return boosted or weapon.trigger_row
    elseif when == "noboost" then
        return not boosted
    end

    return boosted
end

local function matches_variant(param, view, row)
    if row.view and number(view:get_field("ViewType")) ~= row.view then
        return false
    end

    if row.red ~= nil then
        local unique = param:get_field("UniqueParam")
        return API.red and unique and unique:get_type_definition():is_a("app.cActionGuideUniqueParam_Wp03")
            and unique:call(API.red) == row.red
    end

    return true
end

-- param is an app.ACTION_GUIDE_PL_PARAM, its rows are app.ACTION_GUIDE_VIEW_PARAM
local function hide(param, weapon, rules)
    local rows = param and rules.conditional[param:get_field("ActionGuideID")]
    local views = rows and core.array(param:get_field("TransitionActionParams"))
    local hidden, shown = {}, {}

    for i = 0, views and views:get_size() - 1 or -1 do
        local view = views:get_element(i)
        for _, row in ipairs(view and rows or {}) do
            if (not row.index or row.index == i) and view:get_field("ActionGuideID") == row.transition and not guide.visible(weapon, row.when)
                and matches_variant(param, view, row)
                and (weapon.guide_by_id and weapon.guide_by_id[row.transition]
                    or same_keys(view:get_field("PadKeys"), row.keys, rules.pad_invalid))
                and same_press(view, row.input) then
                view:set_field("ViewType", 0) -- only hidden for this frame, the game refills it
                hidden[#hidden + 1] = view
            end
        end

        if view and number(view:get_field("ViewType")) ~= 0 then
            shown[view:get_field("ActionGuideID")] = true
        end
    end

    -- The log takes the first matching id, even on a hidden row. Keep the id if no visible row can replace it.
    for _, view in ipairs(hidden) do
        if shown[view:get_field("ActionGuideID")] then
            view:set_field("ActionGuideID", -1)
        end
    end
end

-- The base game turns the pad keys of a row without a keyboard key into keyboard keys. The Boost row has the key of
-- Boost on there, which no base game function stands for.
local function toggle_keys(param)
    local views = param and common.toggle_rows[param:get_field("ActionGuideID")]
        and core.array(param:get_field("TransitionActionParams"))

    for i = 0, views and views:get_size() - 1 or -1 do
        local view = views:get_element(i)
        local keys = view and view:get_field("ActionGuideID") == common.toggle and core.array(view:get_field("MkbKeys"))

        for k = 0, keys and keys:get_size() - 1 or -1 do
            keys:write_dword(ARRAY_DATA + 4 * k, k == 0 and core.KEY_ROW.toggle or 0xFFFFFFFF)
        end
    end
end

local function adjust_rows(controller, p, rules, param, program)
    local adjusted = false
    local views = param and core.array(param:get_field("TransitionActionParams"))
    for i = 0, views and views:get_size() - 1 or -1 do
        local view = views:get_element(i)
        if not view then
            break
        end

        local adjust = rules[view:get_field("ActionGuideID")]
        if adjust then
            adjusted = true
            local visibility, replacement, use_program = adjust(p, param:get_field("ActionGuideID"), controller, view)
            if visibility then
                view:set_field("ViewType", visibility)
            end

            if replacement then
                view:set_field("ActionGuideID", replacement)
            end

            if program and use_program then
                views:get_element(0):set_field("IsProgramCall", true)
            end
        end
    end

    return adjusted
end

-- Older installations can still override the base game's guide tables.
local function hide_added(param, added)
    local views = param and param:get_field("ActionGuideID") ~= -1 and core.array(param:get_field("TransitionActionParams"))
    for i = 0, views and views:get_size() - 1 or -1 do
        local view = views:get_element(i)
        local id = view and view:get_field("ActionGuideID")
        if id and id ~= -1 then
            local ids = added[number(view:get_field("ParamType"))]
            if ids and ids[id] then
                view:set_field("ViewType", 0)
            end
        end
    end
end

function guide.install(weapon_of, weapons, flight)
    air_guide = flight
    local controller = sdk.find_type_definition("app.cGUIActionGuideController")
    local shapes = sdk.find_type_definition("app.ACTION_GUIDE_PL_PARAM")
        and sdk.find_type_definition("app.ACTION_GUIDE_VIEW_PARAM") and sdk.find_type_definition("app.PlayerKey.PAD")

    if not controller or not API.update or not API.info or not API.set_id or not API.action then
        return
    end

    local added = { [COMMON] = { [common.toggle] = true } }

    for _, id in pairs(common.air or {}) do
        added[COMMON][id] = true
    end

    for _, rows in pairs(common.conditional) do
        for _, row in ipairs(rows) do
            if row.when == "boost" then
                added[COMMON][row.transition] = true
            end
        end
    end

    for _, weapon in ipairs(weapons) do
        local ids = {}

        for _, id in pairs(weapon.guide_rules.ids) do
            ids[id] = true
        end

        added[weapon.guide_type] = ids
    end

    local function disabled(object)
        hide_added(object:get_field("_CurrentActionGuideParam"), added)
        hide_added(object:get_field("_CurrentProgramCallActionGuideParam"), added)
    end

    local function hook(method, fn, post)
        sdk.hook(controller:get_method(method), function(args)
            local p = core.cfg.enabled and core.player
            local weapon = p and weapon_of(p)
            if weapon and weapon.guide_id then
                core.guard("button guide", fn, sdk.to_managed_object(args[2]), p, weapon)
            elseif method == API.view and not core.cfg.enabled then
                core.guard("button guide", disabled, sdk.to_managed_object(args[2]))
            end
        end, post)
    end

    hook(API.update, swap, function(retval)
        local saved = thread.get_hook_storage()

        if saved.sub then
            core.guard("sub guide", restore_sub, saved)
        end

        return retval
    end)

    -- updateRegularWp (0x8b056d1) also rebuilds actions for two weapons of the same type.
    if API.weapon_change then
        sdk.hook(sdk.find_type_definition("app.HunterCharacter"):get_method(API.weapon_change), function(args)
            if cache and cache.hunter == sdk.to_managed_object(args[2]):get_address() then
                cache.stale = true
            end
        end)
    end

    -- The beta turns the use-previous-id flags off when an action ends, right after it becomes the previous action
    -- (doBaseActionExit, beta 0x8503e2 to 0x85041c). The base game keeps the flag to the end of the frame.
    if API.action_exit and API.flag_off and USE_PREV then
        sdk.hook(sdk.find_type_definition("app.HunterCharacter"):get_method(API.action_exit), function(args)
            local p = core.cfg.enabled and core.player
            local weapon = p and weapon_of(p)
            hunter_out = weapon and core.same(sdk.to_managed_object(args[2]), p.hunter) and p.hunter or nil
            if hunter_out and cache and cache.hunter == hunter_out:get_address() then
                swapped, cache.previous, cache.written, cache.carrier = nil, nil, nil, nil
                local state = weapon.state
                if state and state.move and state.changes then
                    for _, change in ipairs(state.changes) do
                        if change[2] == "_ActionGuideID" then
                            cache.previous, cache.written = change[3], state.move.ActionGuideID
                            break
                        end
                    end
                end
            end
        end, function(retval)

            if hunter_out then
                core.guard("previous guide id", function()
                    hunter_out:call(API.flag_off, USE_PREV)
                end)

                hunter_out = nil
            end

            return retval
        end)
    end

    if API.view and shapes then
        -- Unchanged bowgun rows get rebuilt from raw slots (0x72f77e5), bypassing the filtered program.
        local preserve

        if API.training_refresh then
            sdk.hook(sdk.find_type_definition("app.GUI600100"):get_method(API.training_refresh), function()
                local p = core.cfg.enabled and core.player
                if p and preserve and p.weapon == preserve then
                    return sdk.PreHookResult.SKIP_ORIGINAL
                end
            end)
        end

        -- 0x877efbe does the same for the Long Sword and the bowguns, so a hidden row shifts the names. Nothing is
        -- lost without it: checkChangePattern (0x52ff110) compares the names and redraws the lines that changed.
        if API.hud_refresh then
            sdk.hook(sdk.find_type_definition("app.GUI020014"):get_method(API.hud_refresh), function()
                if core.cfg.enabled and core.player then
                    return sdk.PreHookResult.SKIP_ORIGINAL
                end
            end)
        end

        hook(API.view, function(object, p, weapon)
            preserve = nil
            local current = object:get_field("_CurrentActionGuideParam")
            local program = object:get_field("_CurrentProgramCallActionGuideParam")
            toggle_keys(program)

            if weapon.guide_views then
                local edited = adjust_rows(object, p, weapon.guide_views, current, false)
                local called = adjust_rows(object, p, weapon.guide_views, program, true)

                if (p.weapon == light or p.weapon == heavy) and current and current:get_field("IsWeaponOnAction")
                    and (edited or called or program and program:get_field("ActionGuideID") ~= -1
                        or weapon.guide_rules and weapon.guide_rules.conditional[current:get_field("ActionGuideID")]) then
                    preserve = p.weapon
                end
            end


            if not weapon.guide_rules then
                return
            end

            local function hide_rows(param)
                local drawn = param and param:get_field("IsWeaponOnAction")
                if drawn == false then
                    hide(param, weapon, common)
                elseif not weapon.guide_rules.row_masks then
                    hide(param, weapon, weapon.guide_rules)
                end
            end

            hide_rows(current)
            hide_rows(program)
        end)
    end
end

-- The guide asks for each row whether it belongs to the current action.
function guide.light_rows(weapon_of)
    if not API.lit then
        return
    end

    local current, row

    sdk.hook(sdk.find_type_definition("app.GUI020014"):get_method(API.lit), function(args)
        current, row = args[3], args[4]
    end, function(retval)

        local p = core.cfg.enabled and core.player
        local weapon = p and weapon_of(p)
        local lit = weapon and weapon.guide_lit
        if not lit or sdk.to_int64(retval) & 1 == 1 then
            return retval
        end

        local yes = core.guard("guide rows", function()
            local view, param = sdk.to_managed_object(row), sdk.to_managed_object(current)
            local ids = view and param and lit[view:get_field("ActionGuideID")]
            return ids and param:get_field("IsWeaponOnAction") == true and param:get_field("WeaponType") == p.weapon
                and ids[param:get_field("ActionGuideID")] == true
        end)

        return yes and sdk.to_ptr(1) or retval
    end)
end

local selected_pages = {}

local function set_text(page, field, words)
    local guid = ValueType.new(sdk.find_type_definition("System.Guid"))

    for k = 1, 4 do
        guid:write_dword(4 * (k - 1), words[k])
    end

    page:set_field(field, guid)
end

function guide.restore_controls()
    for i, entry in ipairs(selected_pages) do
        set_text(entry.page, entry.field, entry.default)
        selected_pages[i] = nil
    end
end

-- The base game's fixed ID maps don't include appended Play Guide media.
local function bind_media(page, entries, field, data_get, row_set, page_set, table_type, id_type)
    if not (page and entries and PLAY.settings and data_get and row_set and page_set) then
        return
    end

    local fixed = number(page:get_field(field))
    local entry = entries[fixed]
    if not entry then
        return
    end

    local manager = sdk.get_managed_singleton("app.VariousDataManager")
    local settings = manager and manager:call(PLAY.settings)
    local data = settings and settings:call(data_get)
    local list = data and data:get_type_definition():is_a(table_type) and core.array(data:get_field("_DataList"))
    local row = list and entry.index < list:get_size() and list:get_element(entry.index)
    local id = row and row:get_field("_IDSerializable")
    if id and id:get_type_definition():is_a(id_type) and number(id:get_field("_Value")) == fixed then
        row:call(row_set, entry.id)
        page:call(page_set, entry.id)
    end
end

function guide.weapon_pages(play)
    if not PLAY.setup or not PLAY.entries or not PLAY.close then
        return
    end

    local function setup(view, tutorial)
        guide.restore_controls()

        if not core.cfg.enabled or view:call(PLAY.mode) ~= WEAPON_PAGES or not tutorial then
            return
        end

        local values = core.array(tutorial:call(PLAY.entries))
        for i = 0, values and values:get_size() - 1 or -1 do
            local page = values:get_element(i)
            bind_media(page, play.gauges, "_IconPicture", PLAY.gauges, PLAY.gauge_id, PLAY.set_gauge,
                "app.user_data.ActionGuidanceGaugeTextureData", "app.ActionGuidanceGaugeTexture.ID_Serializable")

            local fields = page and play.options[page:call(PLAY.id)]
            if fields then
                for field, option in pairs(fields) do
                    local choice = core.cfg[option.key] or 0
                    local words = option.guids[choice + 1]
                    if words and choice ~= 0 then
                        selected_pages[#selected_pages + 1] = { page = page, field = field, default = option.guids[1] }
                        set_text(page, field, words)
                    end
                end
            end
        end
    end

    local view = sdk.find_type_definition("app.GUI600200")
    sdk.hook(view:get_method(PLAY.setup), function(args)
        core.guard("play guide controls", setup, sdk.to_managed_object(args[2]), sdk.to_managed_object(args[3]))
    end)

    sdk.hook(view:get_method(PLAY.close), function()
        core.guard("play guide controls", guide.restore_controls)
    end)
end

function guide.caption_media(play)
    if not (PLAY.caption and PLAY.settings and (play.movies or play.pictures)) then
        return
    end

    local function caption(page)
        bind_media(page, play.movies, "_CaptionMovie", PLAY.movies, PLAY.movie_id, PLAY.set_movie,
            "app.user_data.ActionGuidanceMovieData", "app.ActionGuidanceMovie.ID_Serializable")

        bind_media(page, play.pictures, "_CaptionPicture", PLAY.pictures, PLAY.picture_id, PLAY.set_picture,
            "app.user_data.ActionGuidanceTextureData", "app.ActionGuidanceTexture.ID_Serializable")
    end

    sdk.hook(sdk.find_type_definition("app.GUI600200PartsCaption"):get_method(PLAY.caption), function(args)
        if core.cfg.enabled then
            core.guard("play guide caption", caption, sdk.to_managed_object(args[3]))
        end
    end)
end

function guide.label_tabs(tabs)
    local list = sdk.find_type_definition("app.GUI600200PartsContentsList")
    local labels = list and list:get_field("_TabMsgs")
    if not labels or not API.play_guide_tab then
        return
    end

    sdk.hook(list:get_method(API.play_guide_tab), function()
        core.guard("play guide", function()
            local guids = core.array(labels:get_data(nil))

            for _, tab in ipairs(tabs) do
                if guids and tab.index < guids:get_size() then
                    for k = 1, 4 do
                        guids:write_dword(ARRAY_DATA + tab.index * GUID_SIZE + 4 * (k - 1), tab.name[k])
                    end
                end
            end
        end)
    end)
end

local function at(list, i)
    return list and i >= 0 and i < list:call("get_Count") and list:call("get_Item", i) or nil
end

-- Runs fn(list part, index, item) after a method of the play guide, with the method's own arguments.
local function after(type_name, method, fn)
    local part, index, item

    sdk.hook(sdk.find_type_definition(type_name):get_method(method), function(args)
        part, index, item = args[2], args[3], args[4]
    end, function(retval)

        core.guard("play guide", fn, sdk.to_managed_object(part), index, item)
        return retval
    end)
end

-- The first page identifies each tab and category. The beta marks new pages and their parents in blue.
function guide.mark_new(new)
    if not (PLAY.tabs and PLAY.page and PLAY.category and PLAY.pattern and PLAY.dot_color) then
        return
    end

    local function marks(owner)
        return owner:call(PLAY.mode) == WEAPON_PAGES and new.weapon or new.general
    end

    local function first_page(tab)
        local row = at(tab, 0)
        local page = row and at(row:call(PLAY.steps), 0)
        return page and page:call(PLAY.id)
    end

    local function paint(control, blue)
        if control then
            control:call(PLAY.pattern, blue and 1 or 0)
        end
    end

    after("app.GUI600200PartsContentsList", PLAY.tabs, function(part)
        local owner = part:call(PLAY.pages_owner)
        local tabs = at(owner:call(PLAY.data), owner:call(PLAY.selected))
        local count = tabs and tabs:call("get_Count") or 0

        -- a single tab has no dots
        for i = 0, count > 1 and count - 1 or -1 do
            local blue = marks(owner).tabs[first_page(at(tabs, i))]
            part:call(PLAY.dots):call(PLAY.dot_color, i, blue and BLUE or YELLOW)
        end
    end)

    after("app.GUI600200PartsContentsList", PLAY.page, function(part, index, item)
        local owner = part:call(PLAY.pages_owner)
        local tabs = at(owner:call(PLAY.data), owner:call(PLAY.selected))
        local row = at(at(tabs, part:get_field("_LoaderTabIndex")), sdk.to_int64(index) & 0xFFFFFFFF)
        local steps = row and row:call(PLAY.steps)
        local box = core.find_control(sdk.to_managed_object(item), "PNL_List00")
        if not steps or not box then
            return
        end

        -- a page without follow-ups may use either kind of box
        for i = 0, steps:call("get_Count") - 1 do
            local blue = marks(owner).pages[at(steps, i):call(PLAY.id)]
            paint(core.find_control(box, "PNL_List_2line/PNL_List_2line_" .. i + 1), blue)

            if i == 0 then
                paint(core.find_control(box, "PNL_List_1line"), blue)
            end
        end
    end)

    after("app.GUI600200PartsCategoryList", PLAY.category, function(part, index, item)
        local owner = part:call(PLAY.categories_owner)
        local tabs = at(owner:call(PLAY.data), sdk.to_int64(index) & 0xFFFFFFFF)
        paint(sdk.to_managed_object(item), marks(owner).categories[first_page(at(tabs, 0))])
    end)
end

return guide
