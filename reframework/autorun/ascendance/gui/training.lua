local core = require("ascendance.core")
local boost = require("ascendance.player.common.boost")
local menu = require("ascendance.data.common").training_menu

local training = {}

local API = core.api {
    awake = { "app.GUI600101", "guiAwake()" },
    apply = { "app.GUI600101", "setEmExtendState(app.GUI600101.OPTION_DEF, System.Int32)" },
    defaults = { "app.GUI600101", "<setDefaultValueAll>g__execute|67_1()" },
    rows = { "app.GUI600101", "get_AllDataDictionary()" },
    add_row = { "System.Collections.Generic.Dictionary`2<System.Int32,app.GUI600101.cAllData>",
        "TryAdd(System.Int32, app.GUI600101.cAllData)" },
    new_choices = { "System.Collections.Generic.List`1<app.GUI600101.cContentsData>", ".ctor()" },
    add_choice = { "System.Collections.Generic.List`1<app.GUI600101.cContentsData>",
        "Add(app.GUI600101.cContentsData)" },
}

local ROW = core.enum("app.GUI600101.OPTION_DEF", "MAX") -- the beta's BOOST, the first number the base game leaves free
local MODES = { [0] = false, "full", "available" }
local row -- the menu's own data of the added row

local function state()
    for number, mode in pairs(MODES) do
        if mode == boost.training then
            return number
        end
    end

    return 0
end

-- The menu reads its rows from a dictionary, so one more entry is one more row (guiAwake, base game 0x847bd80).
local function add_row(owner)
    local rows = owner:call(API.rows)
    local category = sdk.create_instance("app.GUI600101.cCategoryData", true):add_ref()
    core.write_guid(category, "_TitleMsgID", menu.title)
    core.write_guid(category, "_HelpMsgID", menu.help)
    local choices = sdk.create_instance("System.Collections.Generic.List`1<app.GUI600101.cContentsData>"):add_ref()
    choices:call(API.new_choices)

    for i, text in ipairs(menu.choices) do
        local choice = sdk.create_instance("app.GUI600101.cContentsData", true):add_ref()
        core.write_guid(choice, "<_MsgID>k__BackingField", text)
        choice:set_field("<_State>k__BackingField", i - 1)
        choice:set_field("<_ListIndex>k__BackingField", i - 1)
        choices:call(API.add_choice, choice)
    end

    row = sdk.create_instance("app.GUI600101.cAllData", true):add_ref()
    row:set_field("_OptionDef", ROW)
    row:set_field("_CategoryData", category)
    row:set_field("_ContentsData", choices)
    row:set_field("_OriginalState", state())
    row:set_field("_State", state())
    rows:call(API.add_row, ROW, row)
end

function training.install()
    for _, needed in ipairs({ "awake", "apply", "defaults", "rows", "add_row", "new_choices", "add_choice" }) do
        if not API[needed] then
            return
        end
    end

    local owner = sdk.find_type_definition("app.GUI600101")

    sdk.hook(owner:get_method(API.awake), function(args)
        core.guard("training menu", add_row, sdk.to_managed_object(args[2]))
    end)

    sdk.hook(owner:get_method(API.apply), function(args)
        if sdk.to_int64(args[3]) & 0xFFFFFFFF == ROW then
            boost.training = MODES[sdk.to_int64(args[4]) & 0xFFFFFFFF] or nil
        end
    end)

    -- the menu's own reset stops at the base game's rows
    sdk.hook(owner:get_method(API.defaults), function()
        if row then
            row:set_field("_State", 0)
        end
    end)
end

return training
