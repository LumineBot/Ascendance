local core = require("ascendance.core")
local hud = require("ascendance.gui.hud")
local seikret = require("ascendance.data.seikret")
local skill = require("ascendance.gui.skill_notice")
local texts = require("ascendance.data.settings").rows
local spec = seikret.notice
local notice = {}

local API = core.api {
    enter = { "app.PlayerCommonSubAction.cPorterRideWeaponChange", "doEnter()" },
    update = { "app.PlayerCommonSubAction.cPorterRideWeaponChange", "doUpdate()" },
    exit = { "app.PlayerCommonSubAction.cPorterRideWeaponChange", "doExit()" },
    hunter = { "app.cHunterActionBase", "get_Chara()" },
    info = { "app.cHunterContext", "get_CreateInfo()" },
    weapon = { "app.HunterCharacter", "get_WeaponID()" },
    reserve = { "app.HunterCharacter", "get_ReserveWeaponType()" },
    reserve_id = { "app.HunterCharacter", "get_ReserveWeaponID()" },
    performance = { "app.cHunterCreateInfo", "get_ArtianWpPerformanceType()" },
    reserve_performance = { "app.cHunterCreateInfo", "get_ReserveArtianWpPerformanceType()" },
    data = { "app.WeaponUtil", "getWeaponData(System.Int32, app.WeaponDef.TYPE)" },
    name = { "app.user_data.WeaponData.cData", "get_Name()" },
    attr = { "app.WeaponUtil", "getAttribute(System.Int32, app.WeaponDef.TYPE, app.ArtianDef.PERFORMANCE_TYPE, app.ArtianDef.BONUS_ID[])" },
    icon = { "app.IconUtil", "setWeaponIcon(via.gui.Panel, via.gui.Panel, app.user_data.WeaponData.cData, app.IconDef.OBJECT_TYPE)" },
    element = { "app.IconUtil", "setAttributeIcon(via.gui.Texture, app.WeaponDef.ATTR)" },
    text = { "via.gui.Text", "set_Message(System.String)" },
    resolve = { "via.gui.message", "get(System.Guid)" },
    log = { "app.ChatManager", "addSystemLog(System.String)" },
    destroy = { "via.GameObject", "destroy(via.GameObject)" },
    valid = { "via.GameObject", "get_Valid()" },
    draw = { "via.GameObject", "set_DrawSelf(System.Boolean)" },
    view = { "via.gui.GUI", "get_View()" },
    state = { "via.gui.Control", "get_PlayState()" },
    play = { "via.gui.Control", "set_PlayState(System.String)" },
    hidden = { "via.gui.PlayObject", "set_ForceInvisible(System.Boolean)" },
}

local NORMAL = core.enum("ace.ActionDef.ENTER_RESULT", "NORMAL")
local RESTORE = core.enum("app.PlayerCommonSubAction.cPorterRideWeaponChange.PHASE", "RESTORE")
local MATERIAL = core.enum("app.IconDef.OBJECT_TYPE", "MATERIAL")
local HIDDEN = core.enum("app.GUIHudDef.DISPLAY", "HIDDEN")
local util = sdk.find_type_definition("app.WeaponUtil")
local icons = sdk.find_type_definition("app.IconUtil")
local message = API.resolve and sdk.find_type_definition("via.gui.message"):get_method(API.resolve)
local screen, queue = {}, {}
local owner, ride, reserve

local function dispose()
    local object = screen.object
    skill.reset(screen)
    screen = {}

    if object and object:call(API.valid) then
        object:call(API.destroy, object)
    end
end

function notice.reset()
    if not owner and not ride and not screen.object and not skill.pending(screen) then
        return
    end

    owner, ride, reserve = nil, nil, nil
    queue = {}
    dispose()
end

local function weapon(hunter, info, sub)
    local kind = hunter:call(sub and API.reserve or core.API.weapon_type)
    local id = hunter:call(sub and API.reserve_id or API.weapon)
    if not seikret.take.weapons[kind] or not id or id < 0 then
        return
    end

    local data = util:get_method(API.data):call(nil, id, kind)
    if not data then
        return
    end

    local item = { data = data, name = message:call(nil, data:call(API.name)) }

    if info then
        local performance = info:call(sub and API.reserve_performance or API.performance)
        item.attr = util:get_method(API.attr):call(nil, id, kind, performance, nil)
    end

    return item
end

-- One of the beta's chat log texts. The base game has no log entry for them.
function notice.chat(words, name)
    local manager = sdk.get_managed_singleton("app.ChatManager")
    if not manager then
        return
    end

    local guid = ValueType.new(sdk.find_type_definition("System.Guid"))

    for i, word in ipairs(words) do
        guid:write_dword((i - 1) * 4, word)
    end

    local text = message:call(nil, guid)
    if text then
        local line = text:gsub("{0}", function() return name end)
        manager:call(API.log, line)
    end
end

-- ChatLogUtil.addWeaponChangeLog (beta 0xd7f9eb0). IsReserve_MR alternates on every exchange.
function notice.swapped(hunter)
    if not core.cfg.enabled or not core.player or not core.same(hunter, core.player.hunter) then
        return
    end

    if owner and not core.same(owner, hunter) then
        notice.reset()
    end

    owner = hunter

    reserve = not reserve
    local mode = core.cfg.weapon_switch_notice
    if mode == 1 then
        local item = weapon(hunter)

        if item and item.name then
            notice.chat(texts[461].chat, item.name)
        end

        return
    end

    if mode ~= 0 or core.cfg.floating_text_size == HIDDEN then
        return
    end

    local context = hunter:call(core.API.hunter_context)
    local info = context and context:call(API.info)
    local main = info and weapon(hunter, info, false)
    if not main or not main.name then
        return
    end

    local sub = weapon(hunter, info, true)
    if sub and sub.name then
        queue[#queue + 1] = { main = reserve and sub or main, sub = reserve and main or sub, reserve = reserve }
    end
end

local function row(name, item)
    local group = core.find_control(screen.panel, name)
    local icon = core.find_control(group, "PNL_ref_icon00")
    local attr = core.find_control(group, "PNL_iconAddLB/PNL_icon/tex_icon_LB")
    local label = core.find_control(group, "txt_Weapon")
    if not icon or not attr or not label then
        error("missing weapon panel " .. name)
    end

    icons:get_method(API.icon):call(nil, icon, nil, item.data, MATERIAL)
    icons:get_method(API.element):call(nil, attr, item.attr)
    label:call(API.text, item.name)
end

local function ready(dt)
    if not screen.object then
        if not hud.create_screen(screen, spec.asset, "AscendanceWeaponChange") then
            error("weapon change panel unavailable")
        end

        screen.object:call(API.draw, false)
    end

    if not screen.panel then
        if not hud.view_ready(screen, dt) then
            if screen.waited > 20 then
                error("weapon change view was not built")
            end

            return false
        end

        local view = screen.gui:call(API.view)
        screen.scale = core.find_control(view, "RootWindow/PNL_All/PNL_Scale")
        screen.panel = core.find_control(screen.scale, "PNL_Pat00")
        screen.template = core.find_control(screen.scale, "PNL_Pat01")
        screen.template:call(API.hidden, true)
        screen.panel:call(API.play, "HIDDEN")
    end

    return true
end

-- GUI025008PartsWeaponChange.DisplayPanelInfo.update (beta 0x4aee70).
local function display(dt)
    if not ready(dt) then
        return
    end

    local panel = screen.panel
    local state = panel:call(API.state)

    if screen.active and core.cfg.weapon_switch_notice ~= 0 then
        panel:call(API.play, "HIDDEN")
        screen.active = false
    elseif screen.active and state == "HIDDEN" then
        screen.active = false
    end

    if not screen.active and queue[1] then
        local event = table.remove(queue, 1)
        row("PNL_Main", event.main)
        row("PNL_Sub", event.sub)
        panel:call(API.play, event.reserve and "SUB_FADE_IN" or "FADE_IN")
        screen.active, screen.time = true, 0
    elseif screen.active then
        screen.time = screen.time + dt
        if queue[1] or screen.time >= spec.duration then
            if state == "DEFAULT" or state == "SUB_DEFAULT" then
                panel:call(API.play, state == "DEFAULT" and "FADE_OUT" or "SUB_FADE_OUT")
            end
        end
    end

    local size = core.cfg.floating_text_size
    if screen.size ~= size then
        screen.size = hud.scale_panel(screen.scale, size)
    end

    local logs = skill.update(screen, dt)
    local draw = (screen.active or logs) and hud.visible()
    if screen.drawn ~= draw then
        screen.object:call(API.draw, draw)
        screen.drawn = draw
    end
end

function notice.update(p)
    if owner and not core.same(owner, p.hunter) then
        notice.reset()
    elseif screen.object and not screen.object:call(API.valid) then
        skill.reset(screen)
        screen = {}
    end

    if not screen.active and not queue[1] and not skill.pending(screen) then
        return
    end

    owner = p.hunter

    if core.cfg.weapon_switch_notice ~= 0 then
        queue = {}
    end

    if core.cfg.floating_text_size == HIDDEN or core.cfg.weapon_switch_notice ~= 0 and not skill.pending(screen) then
        queue = {}
        dispose()
    else
        local ok, err = pcall(display, p.paused and 0 or p.clock or 0)
        if not ok then
            queue = {}
            dispose()
            core.fail("floating text", err)
        end
    end
end

local function mounted(action)
    local player = core.cfg.enabled and core.player
    if player and core.same(action:call(API.hunter), player.hunter) then
        ride = action
    end
end

local function finish(action, exiting)
    if core.same(action, ride) and (exiting or action:get_field("_Phase") == RESTORE) then
        ride = nil

        if not exiting or action:get_field("_IsDeformed") then
            notice.swapped(action:call(API.hunter))
        end
    end
end

-- Mounted exchanges notify on RESTORE or an earlier deformed exit (beta 0xa1a6a06, 0xa1a6ba4).
function notice.install()
    core.guard("skill notifications", skill.install)

    local td = sdk.find_type_definition("app.PlayerCommonSubAction.cPorterRideWeaponChange")
    sdk.hook(td:get_method(API.enter), function(args)
        thread.get_hook_storage().enter = sdk.to_managed_object(args[2])
    end, function(ret)

        if sdk.to_int64(ret) & 0xFFFFFFFF == NORMAL then
            core.guard("weapon change start", mounted, thread.get_hook_storage().enter)
        end

        return ret
    end)

    sdk.hook(td:get_method(API.update), function(args)
        if ride then
            thread.get_hook_storage().action = sdk.to_managed_object(args[2])
        end
    end, function(ret)

        local action = thread.get_hook_storage().action
        if action then
            core.guard("weapon change", finish, action, false)
        end

        return ret
    end)

    sdk.hook(td:get_method(API.exit), function(args)
        if ride then
            core.guard("weapon change exit", finish, sdk.to_managed_object(args[2]), true)
        end
    end)
end

return notice
