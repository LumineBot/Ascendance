local core = require("ascendance.core")
local kit = require("ascendance.kit")
local notice = require("ascendance.seikret_notice")
local HOLD = require("ascendance.data.seikret").hold
local EMPTY_LOG = require("ascendance.data.settings").rows[405].chat
local supplies = {}

local API = core.api {
    option = { "app.OptionUtil", "getOptionValue(app.Option.ID)" },
    dkey = { "app.PlayerUtil", "isPorterCallButtonOptionSucess(app.HunterCharacter, System.Boolean)" },
    result = { "app.cHunterContext", "get_CommandResult()" },
    bit_on = { "ace.Bitset", "isOn(System.Int32)" },
    set = { "ace.Bitset", "set(System.Int32, System.Boolean)" },
    flag = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    flag_off = { "app.HunterCharacter", "offHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    motion = { "app.HunterCharacter", "get_HunterMot()" },
    track = { "app.HunterCharacter.cMotionSupporter", "get_Sub0BasicMotionSeq()" },
    player = { "app.cPlayerBTableCommandWork", "get_Character()" },
    hunter = { "app.cHunterActionBase", "get_Chara()" },
    call = { "app.btable.PlCommand.cItemReplenishCallPorterInputCheck", "executeNormal(app.cPlayerBTableCommandWork)" },
    judge = { "app.btable.PlCommand.cItemReplenishCallPorterJudge",
        "judge(app.cPlayerBTableCommandWork, app.btable.PlCommand.cOptionArg)" },
    whistle = { "app.PlayerCommonSubAction.cCallPorter", "overwriteCallType()" },
    enter = { "app.PlayerCommonSubAction.cPorterRideItemReplenish", "doEnter()" },
    update = { "app.PlayerCommonSubAction.cPorterRideItemReplenish", "doUpdate()" },
    supplies = { "app.FacilityManager", "get_SupplyItems()" },
    lists = { "app.FacilitySupplyItems", "get_SuppliedLists()" },
    -- REFramework cannot match a signature with an array of a generic type.
    clone = { "app.FacilitySupplyItems", "cloneSuppliedLists" },
    count = { "System.Collections.Generic.List`1<app.cSupplyInfo>", "get_Count()" },
    item = { "System.Collections.Generic.List`1<app.cSupplyInfo>", "get_Item(System.Int32)" },
    move = { "app.GUI030210PartsBox", "moveItemAll()" },
    setup = { "app.GUI030210PartsBox", "setupItemListAll()" },
    show = { "app.GUI030210PartsBox", "updateItemList(app.GUIPartsItemBox.FILTER_TYPE)" },
    window = { "app.GUIManager", "getNotifyWindowInfo(System.Object, app.GUINotifyWindowDef.ID, "
        .. "System.Action`1<app.cGUINotifyWindowInfoApp>, System.Action`1<System.Int32>)" },
    item_log = { "app.ChatLogUtil",
        "addItemLog(app.ItemDef.ID, System.Int16, app.ItemUtil.STOCK_TYPE, app.EnemyDef.ID)" },
    tips_log = { "app.ChatLogUtil", "addTipsLog(app.TutorialDef.TIPS, System.Boolean)" },
}

local ACCESS = core.enum("app.PlayerCommand.TYPE", "ACCESS_ITEM_BAG")
local KEY = core.enum("app.PlayerKey.PAD", "ACCESS_ITEM_BAG")
local SLIDER = core.enum("app.HunterDef.CONTINUE_FLAG", "OPEN_ITEM_SLIDER")
local L1_CALL = core.enum("app.HunterDef.CONTINUE_FLAG", "ENABLE_L1_PT_CALL")
local NO_SPLINE = core.enum("app.HunterDef.CONTINUE_FLAG", "PORTER_RIDE_NO_SPLINT")
local LONG_PRESS = core.enum("app.Option.ID", "LONG_PRESS_TO_CONFIRM")
local DKEY = core.enum("app.Option.ID", "DKEY_AND_BUTTON_OP")
local POUCH = core.enum("app.ItemUtil.STOCK_TYPE", "POUCH")
local TIPS = core.enum("app.TutorialDef.TIPS", "TIPS_TUTORIAL_000149")

local TIPS_ITEMS = {
    [core.enum("app.ItemDef.ID", "ITEM_0189")] = true,
    [core.enum("app.ItemDef.ID", "ITEM_0205")] = true,
    [core.enum("app.ItemDef.ID", "ITEM_0238")] = true,
}

local LIST = "System.Collections.Generic.List`1<app.cSupplyInfo>"
local OWNER_SIZE = 0x248 -- moveItemAll writes one byte of its owner, GUI030210.<RequestTutorial> at +0x248

local option, dkey, logs
-- cButtonKeepTimerInfo's slot ITEM_REPLENISH
local time, counted, waiting, pressed = 0, false, false, false
local direct, riding, collecting = false, nil, false
local sliding = false

function supplies.reset()
    if riding then
        core.guard("supply end", riding.set_field, riding, "_IsActionEnd", true)
    end

    time, counted, waiting, pressed, sliding = 0, false, false, false, false
    direct, riding = false, nil
end

local function results(p)
    return p.hunter:call(core.API.hunter_context):call(API.result)
end

-- updateKeepTime (beta 0x28e0c0)
function supplies.input(p)
    if p.paused then
        return
    end

    if not counted then
        time = 0
    end

    counted = false

    local slider = p.hunter:call(core.API.continue_flag, SLIDER) == true
    local closed = sliding and not slider
    sliding = slider

    if not kit.key_down(p, KEY) then
        waiting, pressed = false, false
    elseif closed then
        pressed = false -- the press ends with the slider (updateItemSlider, beta 0x17c320)
    elseif results(p):get_field("_CommandResultNormal"):call(API.bit_on, ACCESS) then
        pressed = true
    end
end

-- PlayerUtil.checkPorterItemReplenish (beta 0x3845b0)
local function check(p, down, windowed)
    local before, open = true, true

    if windowed then
        before, open = kit.game_window(p, "CancelIndex_PorterCall", "app.motion_track.HunterCommonCancel")
    end

    if waiting or not before and not open then
        return false
    end

    if p.hunter:call(core.API.continue_flag, SLIDER) then
        local style = option:call(nil, DKEY)
        if style ~= 1 and style ~= 3 then
            return false
        end
    end

    local length = HOLD[option:call(nil, LONG_PRESS) + 1]

    if down and pressed then
        if time <= 0 and not dkey:call(nil, p.hunter, false) then
            return false
        end

        if not counted then
            time = time + (p.seconds or p.clock)
            counted = true
        end

        if time < length then
            return false
        end
    end

    if not open or time <= 0 then
        return false
    end

    direct = (time >= length) ~= (core.cfg.seikret_supply == 1)
    return true
end

-- The base game's readers of the press get the result of the check instead.
local function reader(type_name, method, owner, windowed)
    sdk.hook(sdk.find_type_definition(type_name):get_method(method), function(args)
        local p = core.cfg.enabled and core.player
        if not p then
            return
        end

        core.guard("Seikret supplies", function()
            if not core.same(owner(args), p.hunter) then
                return
            end

            local down = kit.key_down(p, KEY)
            if down == nil then
                return
            end

            local store = thread.get_hook_storage()
            local bits = results(p):get_field(windowed and "_CommandResultCancel" or "_CommandResultNormal")
            local fired = check(p, down, windowed)

            -- The base game asks for L1 again on delivery. The beta only asks when the press starts.
            if fired and not dkey:call(nil, p.hunter, false) then
                p.hunter:call(API.flag, L1_CALL)
            end

            store.supply_raw = bits:call(API.bit_on, ACCESS)
            store.supply_bits = bits
            bits:call(API.set, ACCESS, fired)
        end)
    end, function(ret)

        local store = thread.get_hook_storage()

        if store.supply_bits then
            store.supply_bits:call(API.set, ACCESS, store.supply_raw)
        end

        return ret
    end)
end

local function snapshot(lists)
    local out = {}

    for row = 0, 1 do
        local list, items = lists:get_element(row), {}

        for i = 0, list:call(API.count) - 1 do
            local info = list:call(API.item, i)
            items[#items + 1] = { id = info:get_field("ItemId"), count = info:get_field("Count") }
        end

        out[row] = items
    end

    return out
end

local function log_items(before, after)
    local moved = false

    for row = 0, 1 do
        local left = {}

        for _, item in ipairs(after[row]) do
            left[item.id] = item.count
        end

        for _, item in ipairs(before[row]) do
            local count = item.count - (left[item.id] or 0)

            if count > 0 then
                moved = true

                if TIPS_ITEMS[item.id] then
                    logs:get_method(API.tips_log):call(nil, TIPS, false)
                end

                logs:get_method(API.item_log):call(nil, item.id, count, POUCH, -1)
            end
        end
    end

    if not moved then
        notice.chat(EMPTY_LOG)
    end
end

-- FacilitySupplyItems.moveItemAll (beta 0x5c5d280) has the loop of the supply screen's Take All (base 0x4cad240).
local function collect()
    local facility = sdk.get_managed_singleton("app.FacilityManager"):call(API.supplies)
    local before = snapshot(facility:call(API.lists))
    if #before[0] + #before[1] == 0 then
        return true
    end

    local parts = sdk.create_instance("app.GUI030210PartsBox"):add_ref()
    local lists = core.new_array(LIST, 2):add_ref()
    local owner = core.new_array("System.Byte", OWNER_SIZE):add_ref()
    lists:call("Set", 0, parts:get_field("_UpperRowSuppliedList"))
    lists:call("Set", 1, parts:get_field("_LowerRowSuppliedList"))
    parts:set_field("_SuppliedLists", lists)
    parts:set_field("_MyOwner", owner)
    facility:call(API.clone, lists)

    collecting = true

    local ok, err = pcall(function()
        parts:call(API.move)
    end)

    collecting = false
    parts:release()
    lists:release()
    owner:release()

    if not ok then
        error(err)
    end

    core.guard("supply log", log_items, before, snapshot(facility:call(API.lists)))
    return true
end

-- cPorterRideItemReplenish.doUpdate (beta 0xdd7370)
local function ride(action, p)
    local track = p.hunter:call(API.motion):call(API.track)

    if action:get_field("_Phase") ~= 0 then
        action:set_field("_IsActionEnd", true)
    elseif track:get_field("_ActionTrg1") then
        if core.guard("supply collection", collect) then
            track:set_field("_ActionTrg1", false)
        else
            riding = nil -- the action opens the supply screen
        end
    elseif track:get_field("_ActionTrg2") then
        track:set_field("_ActionTrg2", false)
        action:set_field("_IsActionEnd", true)
    end
end

local function skip()
    if collecting then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

function supplies.install()
    option = sdk.find_type_definition("app.OptionUtil"):get_method(API.option)
    dkey = sdk.find_type_definition("app.PlayerUtil"):get_method(API.dkey)
    logs = sdk.find_type_definition("app.ChatLogUtil")

    local function worker(args)
        return sdk.to_managed_object(args[3]):call(API.player)
    end

    local function actor(args)
        return sdk.to_managed_object(args[2]):call(API.hunter)
    end

    reader("app.btable.PlCommand.cItemReplenishCallPorterInputCheck", API.call, worker)
    reader("app.btable.PlCommand.cItemReplenishCallPorterJudge", API.judge, worker, true)
    reader("app.PlayerCommonSubAction.cCallPorter", API.whistle, actor)
    reader("app.WpCommonSubAction.cCallPorter", API.whistle, actor)
    reader("app.PlayerCommonAction.cPorterRideStart", API.update, actor)
    reader("app.PlayerCommonAction.cPorterRideStartJumpOnto", API.update, actor)

    local action_type = sdk.find_type_definition("app.PlayerCommonSubAction.cPorterRideItemReplenish")

    sdk.hook(action_type:get_method(API.enter), function(args)
        thread.get_hook_storage().supply_action = sdk.to_managed_object(args[2])
    end, function(ret)

        core.guard("supply start", function()
            local action, p = thread.get_hook_storage().supply_action, core.cfg.enabled and core.player

            if p and core.same(action:call(API.hunter), p.hunter) then
                waiting = true
                riding = direct and action or nil
            end
        end)

        return ret
    end)

    sdk.hook(action_type:get_method(API.update), function(args)
        local p = riding and core.player
        local action = p and sdk.to_managed_object(args[2])

        if action and core.same(action, riding) then
            core.guard("supply collection", ride, action, p)
            thread.get_hook_storage().supply_hunter = riding and p.hunter
        end
    end, function(ret)

        local hunter = thread.get_hook_storage().supply_hunter
        if hunter then
            hunter:call(API.flag_off, NO_SPLINE)
        end

        return ret
    end)

    local parts_type = sdk.find_type_definition("app.GUI030210PartsBox")
    sdk.hook(parts_type:get_method(API.setup), skip)
    sdk.hook(parts_type:get_method(API.show), skip)

    sdk.hook(sdk.find_type_definition("app.GUIManager"):get_method(API.window), skip, function(ret)
        return collecting and sdk.to_ptr(0) or ret
    end)
end

return supplies
