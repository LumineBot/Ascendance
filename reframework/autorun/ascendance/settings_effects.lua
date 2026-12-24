local core = require("ascendance.core")
local menu = require("ascendance.data.settings")
local effects = {}

local API = core.api {
    option = { "app.OptionUtil", "getOptionValue(app.Option.ID)" },
    buff = { "app.cHunterEffect", "updateBuffEffect(app.HunterCharacter)" },
    skill = { "app.cHunterSkill", "updateEffect(app.HunterCharacter)" },
    extract = { "app.cHunterWp10Handling", "playExtractEffect(app.EffectID_Common.ID)" },
    weapon_owner = { "app.cHunterWeaponHandlingBase", "get_Hunter()" },
    otomo = { "app.cOtomoConditionEffectController", "update(System.Single)" },
    otomo_hidden = { "app.cOtomoConditionEffectController", "isDrawOffBuffEffectState()" },
    owner = { "app.OtomoAccessor", "get_OwnerHunterCharacter()" },
    system_log = { "app.ChatManager", "pushBackSystemLog(app.ChatDef.SystemMessage, System.Boolean)" },
    log_id = { "app.ChatDef.MessageElement", "get_ChatLogId()" },
    director = { "app.MissionManager", "get_QuestDirector()" },
    flow = { "app.cQuestDirector", "get_CurFlow()" },
    charm_update = { "app.WeaponCharm", "lateUpdateForPlayer()" },
    hunter = { "app.WeaponCharm", "get_Hunter()" },
    mesh = { "app.WeaponCharm", "get_MeshControl()" },
    holder = { "app.CharacterBase", "get_GameContextHolder()" },
    master = { "app.HunterCharacter", "get_IsMaster()" },
    area = { "app.HunterCharacter", "get_LifeArea()" },
    in_town = { "app.HunterCharacter", "get_IsInLifeArea()" },
    hide = { "ace.MeshSettingControllerCore`1<app.MeshSetting>", "set_VisibleOffTrigger(System.Boolean)" },
}

-- chatlogidgroupdata_mr uses fixed IDs. ChatLogId holds the runtime enum.
local notices = {
    [core.enum("app.ChatDef.LOG_ID", "LOG_0058")] = 415,
    [core.enum("app.ChatDef.LOG_ID", "LOG_0106")] = 416,
    [core.enum("app.ChatDef.LOG_ID", "LOG_0176")] = 417,
    [core.enum("app.ChatDef.LOG_ID", "LOG_0177")] = 418,
    [core.enum("app.ChatDef.LOG_ID", "LOG_0178")] = 418,
    [core.enum("app.ChatDef.LOG_ID", "LOG_0029")] = 419,
    [core.enum("app.ChatDef.LOG_ID", "LOG_0185")] = 420,
    [core.enum("app.ChatDef.LOG_ID", "LOG_0186")] = 420,
    [core.enum("app.ChatDef.LOG_ID", "LOG_0187")] = 420,
}

local function suppress_notice(message)
    local id = message and notices[message:call(API.log_id)]
    if not id then
        return
    end

    local mode = core.cfg[menu.rows[id].key]
    if mode == 2 then
        return true
    end

    if mode == 1 then
        -- The beta checks both quest flow branches (pushBackSystemLog, 0xe39681).
        local manager = sdk.get_managed_singleton("app.MissionManager")
        local director = manager and manager:call(API.director)
        return director and director:call(API.flow) ~= nil
    end
end

-- lateUpdateForPlayer 0x7e1919e. The base game clears the mesh trigger at 0x7318ae0.
local function hide_pendant(charm)
    local hunter = charm:call(API.hunter)
    if not hunter or not hunter:call(API.holder) or hunter:call(API.master) ~= false then
        return
    end

    local mesh = charm:call(API.mesh)
    if mesh and hunter:call(API.area) and hunter:call(API.in_town) == false then
        mesh:call(API.hide, true)
    end
end

local SKILL_EFFECT = core.enum("app.Option.ID", "SKILL_EFFECT")
local CAMERA_LOCK = core.enum("app.Option.ID", "CAMERA_LOCK_ON")
local option = sdk.find_type_definition("app.OptionUtil"):get_method(API.option)
local visibility

local function effect_option(method, args)
    local hunter

    if method == API.extract then
        hunter = sdk.to_managed_object(args[2]):call(API.weapon_owner)
    elseif method == API.otomo or method == API.otomo_hidden then
        local manager = sdk.to_managed_object(args[2]):get_field("_ConditionManager")
        local access = manager and manager:get_field("_Access")
        hunter = access and access:call(API.owner)
    else
        hunter = sdk.to_managed_object(args[3])
    end

    if hunter and hunter:call(API.area) then
        return hunter:call(API.in_town) and 1 or 0
    end
end

-- Scope the native show/hide value to the hunter whose effects are being updated.
local function effect_hook(type_name, method)
    sdk.hook(sdk.find_type_definition(type_name):get_method(method), function(args)
        if core.cfg.enabled and core.cfg.locale_effects then
            local storage = thread.get_hook_storage()
            storage.previous = visibility
            storage.active = true
            visibility = core.guard("skill effects", effect_option, method, args)
        end
    end, function(ret)

        local storage = thread.get_hook_storage()
        if storage.active then
            visibility = storage.previous
        end

        return ret
    end)
end

function effects.install_locale()
    effect_hook("app.cHunterEffect", API.buff)
    effect_hook("app.cHunterSkill", API.skill)
    effect_hook("app.cHunterWp10Handling", API.extract)
    effect_hook("app.cOtomoConditionEffectController", API.otomo)
    effect_hook("app.cOtomoConditionEffectController", API.otomo_hidden)

    sdk.hook(option, function(args)
        if visibility and sdk.to_int64(args[2]) & 0xFFFFFFFF == SKILL_EFFECT then
            thread.get_hook_storage().value = visibility
        end
    end, function(ret)

        local value = visibility and thread.get_hook_storage().value
        return value and sdk.to_ptr(value) or ret
    end)
end

function effects.focus_off()
    return option:call(nil, CAMERA_LOCK) ~= 0
end

-- Type 3 over a disabled Focus Camera: the base game reads it as Type 1, its saved value stays.
function effects.install_focus()
    sdk.hook(option, function(args)
        if core.cfg.enabled and core.cfg.focus_hold and sdk.to_int64(args[2]) & 0xFFFFFFFF == CAMERA_LOCK then
            thread.get_hook_storage().focus = true
        end
    end, function(ret)

        return thread.get_hook_storage().focus and sdk.to_ptr(0) or ret
    end)
end

function effects.install(available)
    if API.charm_update and API.hunter and API.mesh and API.holder and API.master and API.area and API.in_town and API.hide then
        sdk.hook(sdk.find_type_definition("app.WeaponCharm"):get_method(API.charm_update), function(args)
            if core.cfg and core.cfg.enabled and core.cfg.other_player_pendants == 1 then
                core.guard("other players' pendants", hide_pendant, sdk.to_managed_object(args[2]))
            end
        end)

        available[407] = true
    end

    if API.system_log and API.log_id and API.director and API.flow then
        sdk.hook(sdk.find_type_definition("app.ChatManager"):get_method(API.system_log), function(args)
            if core.cfg and core.cfg.enabled and core.guard("notification", suppress_notice, sdk.to_managed_object(args[3])) then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end)

        for _, id in pairs(notices) do
            available[id] = true
        end
    end
end

return effects
