local core = require("ascendance.core")
local scenes = {}

local API = core.api {
    fade_out = { "app.FadeManager", "beginApp(System.Single, System.Single, System.Single, ace.cFadeRequest.FADE_PRIORITY)" },
    fade_in = { "app.FadeManager", "endApp(System.Single, ace.cFadeRequest.FADE_PRIORITY)" },
    fade_clear = { "app.FadeManager", "resetApp()" },
    black = { "app.FadeManager", "get_IsVisibleStateApp()" },
    fading = { "app.FadeManager", "get_IsFadingAny()" },
    execute = { "app.FacilityDining", "execute(app.cMealEffect, System.Int32)" },
    invite = { "app.FacilityDining", "invokeInvitation(app.NpcDef.ID)" },
    invite_core = { "app.FacilityDining", "invokeInvitationCore(app.NpcDef.ID)" },
    lobby = { "app.FacilityDining", "executeLobby(app.DiningDef.LOBBY_MENU_ID, app.ItemDef.ID)" },
    lobby_effect = { "app.FacilityDining", "setMealEffectLobby(app.DiningDef.LOBBY_MENU_ID)" },
    lobby_end = { "app.FacilityDining", "<executeLobbyCore>b__106_0()" },
    update = { "app.FacilityDining", "update()" },
    effect = { "app.FacilityDining", "get_LifeAreaMealEffect()" },
    show = { "app.FacilityDining", "showMealEffect()" },
    shown = { "app.FacilityDining", "<showMealEffect>b__56_0(ace.GUIBaseCore)" },
    meal_end = { "app.FacilityDining.<>c__DisplayClass65_0", "<execute>g__end|3()" },
    accessor = { "app.GUIManager", "get_GUI090001Accessor()" },
    close = { "app.GUI090001Accessor", "requestCloseMenu(System.Boolean)" },
    play = { "app.DemoMediator", "requestPlay(ace.DemoMediatorBase.cParamBase)" },
    act = { "ace.DemoMediatorBase.cParamBase", "invokeAction(ace.DemoMediatorBase.ACTION_STATE)" },
    notify = { "app.mcEvTalk", "notifyDiningDemo()" },
    result = { "app.GUI090201", "onOpen()" },
    play_state = { "via.gui.Control", "set_PlayState(System.String)" },
    process = { "app.GUIFlowProcessing.Flow.Processing", "onUpdate()" },
    context = { "ace.cGUIFlowBase`1<app.GUIFlowProcessing.cContext>", "get_Context()" },
    prompt = { "app.ProcessingGUIBase",
        "requestEquipChangeCheckWindow(System.Int32, app.EquipDef.EQUIP_INDEX, System.Boolean)" },
    prompt_otomo = { "app.ProcessingGUIBase", "requestEquipChangeCheckWindow()" },
    armor_flags = { "app.GUI080100", "setupArmorStateFlag()" },
    enable = { "ace.cGUIInputCtrl`2<app.GUIID.ID,app.GUIFunc.TYPE>", "setEnableCtrl(System.Boolean)" },
    select = { "app.cGUIArmorSeriesListParts", "selectItemSetup(via.gui.SelectItem)" },
}

local PRIORITY = core.enum("ace.cFadeRequest.FADE_PRIORITY", "MIDDLE")
local PLAY_END = core.enum("ace.DemoMediatorBase.ACTION_STATE", "PLAY_END")
local DINING_MENU = core.enum("app.GUIID.ID", "UI090001")
local IN_TENT = core.enum("app.HunterDef.CONTINUE_FLAG", "IN_TENT")
local RESULT = core.enum("app.GUI090201.MODE", "RESULT")
local OTOMO_NONE = 3 -- ProcessingGUIContext..ctor (base 0xb6311f0)
local FADE = 0.3

local EFFECT = "<_LifeAreaMealEffect>k__BackingField"
local REQUEST = "<DemoRequestFlag>k__BackingField"

local finish, meal, showing -- the meal behind the fade, its effect, and the result popup
local capture

local function active()
    return core.cfg.enabled and core.cfg.skip_scenes == 0
end

local function fade()
    return sdk.get_managed_singleton("app.FadeManager")
end

local function int(value)
    return ((sdk.to_int64(value) & 0xffffffff) ~ 0x80000000) - 0x80000000
end

local function keep(effect)
    if meal then
        meal:release()
    end

    meal = effect and effect:add_ref()
end

local function begin(done)
    fade():call(API.fade_out, FADE, -1, FADE, PRIORITY)
    showing, finish = false, done
end

-- FacilityDining.execute (beta 0xa2ef6f0, at black 0x1ba57d0)
local function canteen(facility, effect, level)
    keep(effect)

    begin(function()
        local closure = sdk.create_instance("app.FacilityDining.<>c__DisplayClass65_0"):add_ref()
        closure:set_field("<>4__this", facility)
        closure:set_field("mealEffect", meal)
        closure:set_field("level", level)
        facility:set_field("_IsDamage", true) -- the popup opens after the fade
        closure:call(API.meal_end)
        closure:release()
    end)
end

-- FacilityDining.invokeInvitation (beta 0xa2f0210, at black 0x168dc10)
local function invitation(facility, npc)
    keep(nil)

    begin(function()
        capture = {}
        local ok, err = pcall(facility.call, facility, API.invite_core, npc)
        local param = capture.param
        capture = nil

        if not ok then
            error(err)
        end

        keep(facility:call(API.effect))

        if param then
            param:call(API.act, PLAY_END)
            param:release()
        end
    end)
end

-- FacilityDining.executeLobby (beta 0xa2f03a0, at black 0x1a5f7a0)
local function lobby(facility, menu, ticket)
    facility:set_field("<TicketItem>k__BackingField", ticket)
    facility:set_field("_IsDamage", false)
    facility:call(API.lobby_effect, menu)
    sdk.get_managed_singleton("app.GUIManager"):call(API.accessor):call(API.close, false)
    keep(facility:call(API.effect))

    begin(function()
        facility:call(API.lobby_end)
    end)
end

-- FacilityDining.update (beta 0x2b6ea0)
local function update(facility)
    if finish and fade():call(API.black) then
        local done = finish
        finish = nil

        core.guard("skipped meal", function()
            done()
            showing = meal ~= nil
        end)

        fade():call(API.fade_in, FADE, PRIORITY)
    elseif showing and not fade():call(API.fading) then
        showing = false
        facility:set_field(EFFECT, meal)
        facility:call(API.show)
    end
end

-- The popup callback of showMealEffectSkipType (beta 0xce38ed0). In a tent the popup is already open.
local function shown(facility, screen)
    facility:set_field(EFFECT, nil)
    keep(nil)

    if not screen then
        return
    end

    screen:set_field("_Mode", RESULT)
    local info = sdk.get_managed_singleton("app.PlayerManager"):call(core.API.master)
    local hunter = info and info:call(core.API.info_character)

    if hunter and hunter:call(core.API.continue_flag, IN_TENT)
        and sdk.get_managed_singleton("app.GUIManager"):call(core.API.open_gui, DINING_MENU) then
        core.find_control(screen:get_field("_Root"), "RootWindow"):call(API.play_state, "FADE_IN")
        screen:call(API.result) -- with the line above, skipModeTentMealEffect (beta 0xa6be6b0)
    end
end

-- The purchase callbacks (beta 0x6e2547a and seven more) ask to equip the item instead of requesting the scene.
local function forge(flow)
    local context = flow:call(API.context)
    if not context:get_field(REQUEST) then
        return
    end

    local screen = context:get_field("CurrentEquipUI")
    local bought = screen and screen:get_field("ProcessingContext")
    if not bought then
        return
    end

    context:set_field(REQUEST, false)

    if bought:get_field("BuyEquipIndexOtomo") ~= OTOMO_NONE then
        screen:call(API.prompt_otomo)
    else
        -- The beta's wishlist passes slot 0 for armor (0x6e25bf2), which would equip it as a weapon.
        screen:call(API.prompt, bought:get_field("BuyEquipBoxIndex"), bought:get_field("BuyEquipIndex"), true)
    end

    if screen:get_type_definition():get_full_name() == "app.GUI080100" then
        local list = screen:get_field("<_ArmorList>k__BackingField")
        local item = list:get_field("_CurrentSelectItem")
        list:get_field("_MainInputControl"):call(API.enable, true)
        screen:call(API.armor_flags)

        if item then
            list:call(API.select, item)
        end
    end
end

function scenes.reset()
    if finish then
        core.guard("skipped meal", finish)
        fade():call(API.fade_clear) -- endApp ignores a fade that is still going out (0x773be50)
    end

    finish, showing = nil, false
    keep(nil)
end

function scenes.install()
    local dining = sdk.find_type_definition("app.FacilityDining")

    local function skip(method, name, start)
        sdk.hook(dining:get_method(method), function(args)
            keep(nil) -- a popup that never opened

            if active() and core.guard(name, start, sdk.to_managed_object(args[2]), args) then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end)
    end

    skip(API.execute, "canteen meal", function(facility, args)
        canteen(facility, sdk.to_managed_object(args[3]), int(args[4]))
        return true
    end)

    skip(API.invite, "meal invitation", function(facility, args)
        invitation(facility, int(args[3]))
        return true
    end)

    skip(API.lobby, "Grand Hub meal", function(facility, args)
        lobby(facility, int(args[3]), int(args[4]))
        return true
    end)

    sdk.hook(dining:get_method(API.update), function(args)
        if finish or showing then
            core.guard("skipped meal", update, sdk.to_managed_object(args[2]))
        end
    end)

    sdk.hook(dining:get_method(API.shown), function(args)
        if meal then
            thread.get_hook_storage().skipped_meal = { sdk.to_managed_object(args[2]), sdk.to_managed_object(args[3]) }
        end
    end, function(ret)

        local opened = thread.get_hook_storage().skipped_meal
        if opened then
            core.guard("meal result", shown, opened[1], opened[2])
        end

        return ret
    end)

    sdk.hook(sdk.find_type_definition("app.DemoMediator"):get_method(API.play), function(args)
        if capture then
            capture.param = sdk.to_managed_object(args[3]):add_ref()
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    sdk.hook(sdk.find_type_definition("app.mcEvTalk"):get_method(API.notify), function()
        if capture then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    sdk.hook(sdk.find_type_definition("app.GUIFlowProcessing.Flow.Processing"):get_method(API.process), function(args)
        if active() then
            core.guard("forged equipment", forge, sdk.to_managed_object(args[2]))
        end
    end)
end

return scenes
