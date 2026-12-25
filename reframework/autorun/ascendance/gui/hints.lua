local core = require("ascendance.core")
local boost = require("ascendance.player.common.boost")
local texts = require("ascendance.data.common").hints

local hints = {}

local API = core.api {
    add = { "app.ChatManager", "addTipsLog(app.TutorialDef.TIPS)" },
    on_screen = { "app.GUIManager", "isDispTipsID(app.TutorialDef.TIPS)" },
    setting = { "app.VariousDataManager", "get_Setting()" },
    tips = { "app.user_data.VariousDataManagerSetting", "get_TipsData()" },
    rows = { "app.user_data.TipsData", "get_Values()" },
}

local ROW = sdk.find_type_definition("app.user_data.TipsData.cData")

-- Reuse two unused hint slots. Counts live in the mod settings to avoid changing the save.
local HINTS = {
    hint_stocks = { tip = "TIPS_TUTORIAL_000098", count = "hint_stocks_shown" },
    hint_boosted = { tip = "TIPS_TUTORIAL_000172", count = "hint_boosted_shown" },
}

-- Gives the tip the hint's texts. The game loads its tips again at times, so this is done before every use.
local function prepare(hint, text)
    local manager = sdk.get_managed_singleton("app.VariousDataManager")
    local setting = manager and manager:call(API.setting)
    local rows = setting and setting:call(API.tips):call(API.rows)
    local fixed = core.enum("app.TutorialDef.TIPS_Fixed", hint.tip)

    for i = 0, rows and rows:get_size() - 1 or -1 do
        local row = rows:get_element(i)
        if row:get_field("_TipsId") == fixed then
            core.write_guid(row, "_Title", text.title)
            core.write_guid(row, "_Explain", text.explain)
            return true
        end
    end

    return false
end

local function show(kind)
    local hint, text = HINTS[kind], texts[kind]
    local tip = core.enum("app.TutorialDef.TIPS", hint.tip)
    local shown = core.cfg[hint.count]
    local chat = sdk.get_managed_singleton("app.ChatManager")
    local gui = sdk.get_managed_singleton("app.GUIManager")

    if shown >= text.times or not chat or not gui or gui:call(API.on_screen, tip) == true or not prepare(hint, text) then
        return
    end

    chat:call(API.add, tip)
    core.cfg[hint.count] = shown + 1
    core.save_config()
end

function hints.update()
    for i = #boost.events, 1, -1 do
        local kind = boost.events[i].kind
        if HINTS[kind] then
            table.remove(boost.events, i)

            if API.add and API.on_screen and API.setting and API.tips and API.rows and ROW then
                show(kind)
            end
        end
    end
end

return hints
