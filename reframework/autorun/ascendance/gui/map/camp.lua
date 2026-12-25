local core = require("ascendance.core")
local spec = require("ascendance.data.facility")
local ids = spec.maps
local camp_map = {}

local API = core.api {
    execute = { "app.GUI090001", "executeMenu(app.user_data.FacilityMenuData.cBaseData)" },
    id = { "app.user_data.FacilityMenuData.cBaseData", "get_MenuId()" },
    enable = { "app.cGUICommonMenu", "isEnable(app.Menu.ID, System.Guid, System.Boolean)" },
    controller = { "app.GUIManager", "get_MAP3D()" },
    accessor = { "app.GUIManager", "get_GUI090001Accessor()" },
    closing = { "app.GUI090001Accessor", "get_IsCloseRequest()" },
    info = { "app.GUI090001Accessor", "getCommonmenuInfo(app.FacilityMenu.TYPE)" },
    open = { "app.cGUIMapController", "requestOpen(app.GUIMapDef.MapViewMode, app.GUIMapDef.MapOpenType, app.FieldDef.STAGE)" },
    draw = { "app.cGUIMapController", "get_DrawParam()" },
    ready = { "app.cGUIMapController", "get_IsMapReady()" },
    idle = { "app.cGUIMapController", "isCanOpenFromPL()" },
    load = { "app.cGUIMapController", "isCanLoadAreaModel(app.FieldDef.STAGE)" },
    world = { "app.GUIUtilApp.MapUtil", "isCanOpenWorldMap()" },
    pending = { "ace.GUIManagerBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "hasOpenRequestGUI(app.GUIID.ID)" },
    closed = { "ace.GUIManagerBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "isClosedGUI(app.GUIID.ID)" },
    suspend = { "ace.GUIBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "requestClose(System.Boolean)" },
    resume = { "ace.GUIBase`2<app.GUIID.ID,app.GUIFunc.TYPE>", "requestOpen()" },
}

local DETAIL = core.enum("app.GUIMapDef.MapViewMode", "DETAIL")
local WORLD = core.enum("app.GUIMapDef.MapViewMode", "WORLD")
local NONE = core.enum("app.GUIMapDef.MapViewMode", "NONE")
local DEFAULT = core.enum("app.GUIMapDef.MapOpenType", "DEFAULT")
local INVALID = core.enum("app.FieldDef.STAGE", "INVALID")
local TENT = core.enum("app.FacilityMenu.TYPE", "TENT")
local SIMPLE = core.enum("app.FacilityMenu.TYPE", "SIMPLE_TENT")
local FACILITY = core.enum("app.GUIID.ID", "UI090001")
local DETAIL_UI = core.enum("app.GUIID.ID", "UI060000")
local WORLD_UI = core.enum("app.GUIID.ID", "UI060009")
local TRAVEL = core.enum("app.HunterDef.CONTINUE_FLAG", "FAST_TRAVELING")
local session

local function available(id)
    if session or not core.cfg.enabled then
        return
    end

    local manager = sdk.get_managed_singleton("app.GUIManager")
    local fields = sdk.get_managed_singleton("app.MasterFieldManager")
    local stage = fields and fields:call(core.API.stage)
    if not manager or not stage or stage == INVALID then
        return
    end

    local map = manager:call(API.controller)
    if not map or not map:call(API.ready) or not map:call(API.idle) then
        return
    end

    if id == ids.world then
        local world = sdk.find_type_definition("app.GUIUtilApp.MapUtil"):get_method(API.world)
        if not world:call(nil) then
            return
        end
    elseif not map:call(API.load, stage) then
        return
    end

    return { manager = manager, stage = stage, map = map }
end

local function current_menu(s)
    local manager = sdk.get_managed_singleton("app.GUIManager")
    local fields = sdk.get_managed_singleton("app.MasterFieldManager")
    local accessor = manager and manager:call(API.accessor)
    local info = accessor and accessor:call(API.info, s.kind)
    local hunter = core.player and core.player.hunter

    if not info or info:get_address() ~= s.info or accessor:call(API.closing)
        or not fields or fields:call(core.API.stage) ~= s.stage or s.menu:get_field("_Closed")
        or s.menu:get_field("_CurrentMenu") ~= s.kind or (hunter and hunter:call(core.API.continue_flag, TRAVEL))
    then
        return
    end

    return manager, accessor
end

local function open(args)
    local row = sdk.to_managed_object(args[3])
    local id = row and row:call(API.id)
    if id ~= ids.detail and id ~= ids.world then
        return
    end

    local menu = sdk.to_managed_object(args[2])
    local kind = menu:get_field("_CurrentMenu")

    if kind ~= TENT and kind ~= SIMPLE then
        return
    end

    local state = available(id)
    local accessor = state and state.manager:call(API.accessor)
    local info = accessor and accessor:call(API.info, kind)
    if info and not accessor:call(API.closing) and not menu:get_field("_Closed") then
        local mode = id == ids.detail and DETAIL or WORLD
        -- The beta's NoPlayerAction entries skip the hunter's map item.
        state.map:call(API.open, mode, DEFAULT, INVALID)

        if state.map:call(API.draw):get_field("NextViewMode") == mode then
            menu:call(API.suspend, false)
            session = { kind = kind, info = info:get_address(), menu = menu:add_ref(), stage = state.stage }
        end
    end

    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function resume()
    local s = session
    local manager = current_menu(s)
    if not manager then
        session = nil
        return
    end

    if not manager:call(API.closed, DETAIL_UI) or not manager:call(API.closed, WORLD_UI)
        or manager:call(API.pending, DETAIL_UI) or manager:call(API.pending, WORLD_UI)
    then
        return
    end

    -- World and detail can close each other before the next view opens.
    local map = manager:call(API.controller)
    if not map or map:call(API.draw):get_field("NextViewMode") ~= NONE or not map:call(API.idle) then
        return
    end

    if manager:call(API.closed, FACILITY) then
        session = nil

        if not manager:call(API.pending, FACILITY) then
            s.menu:call(API.resume)
        end
    end
end

function camp_map.update()
    if session then
        core.guard("camp map return", resume)
    end
end

function camp_map.install()
    local common = sdk.find_type_definition("app.cGUICommonMenu")
    sdk.hook(common:get_method(API.enable), function(args)
        local id = sdk.to_int64(args[3]) & 0xffffffff
        if id == ids.detail or id == ids.world then
            thread.get_hook_storage().map = id
        end
    end, function(ret)

        local id = thread.get_hook_storage().map
        if id and sdk.to_int64(ret) & 1 == 1 and not core.guard("camp map availability", available, id) then
            return sdk.to_ptr(0)
        end

        return ret
    end)

    local gui = sdk.find_type_definition("app.GUI090001")
    sdk.hook(gui:get_method(API.execute), function(args)
        return core.guard("camp map", open, args)
    end, function(ret)

        return ret
    end)
end

return camp_map
