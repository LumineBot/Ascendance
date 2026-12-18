local core = require("ascendance.core")
local menu = require("ascendance.data.settings")
local effects = {}

local API = core.api {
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
