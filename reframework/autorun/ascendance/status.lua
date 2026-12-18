local core = require("ascendance.core")
local kit = require("ascendance.kit")
local status = {}

local API = core.api {
    check = { "app.StatusIconManager", "checkHunterSkillIcon(app.HunterCharacter, System.Boolean)" },
    activate = { "app.StatusIconManagerBase", "activateStateIcon(app.IconDef.STATUS)" },
    deactivate = { "app.StatusIconManagerBase", "deactivateStateIcon(app.IconDef.STATUS)" },
    timer = { "app.StatusIconManager", "gaugeTimerUpdate(System.Single, System.Single, app.IconDef.STATUS, System.Boolean)" },
    copy = { "System.Array", "Copy(System.Array, System.Array, System.Int32)" },
}

local copy = sdk.find_type_definition("System.Array"):get_method(API.copy)
local base_count, count = 103, 116
local providers, icons = {}, {}
local view

-- Only the two display arrays use the icon ID directly (base 0x8420ea8, 0x8421290, 0x9d9d3d3).
local function bind(manager)
    if not manager:get_type_definition():is_a("app.StatusIconManager") then
        return
    end

    local active = manager:get_field("_IsActiveStatusIcon")
    local bad = manager:get_field("_IsBadConditionTable")
    if not active or not bad or active:read_dword(0x1c) ~= base_count or bad:read_dword(0x1c) ~= base_count then
        return
    end

    view = {
        manager = manager:add_ref(),
        active = active:add_ref(),
        bad = bad:add_ref(),
        states = sdk.create_managed_array("app.StatusIconInfo.DispState", count):add_ref(),
        flags = sdk.create_managed_array("System.Boolean", count):add_ref(),
    }

    if view.states:read_dword(0x1c) ~= count or view.flags:read_dword(0x1c) ~= count then
        return
    end

    copy:call(nil, active, view.states, base_count)
    copy:call(nil, bad, view.flags, base_count)
    manager:set_field("_IsActiveStatusIcon", view.states)
    manager:set_field("_IsBadConditionTable", view.flags)
end

local function bound(manager)
    return view and core.same(manager:get_field("_IsActiveStatusIcon"), view.states)
        and core.same(manager:get_field("_IsBadConditionTable"), view.flags)
end

function status.reset()
    if view then
        local manager = view.manager
        local active = core.same(manager:get_field("_IsActiveStatusIcon"), view.states)
        local bad = core.same(manager:get_field("_IsBadConditionTable"), view.flags)
        if active and bad then
            for id in pairs(icons) do
                manager:call(API.deactivate, id)
            end
        end

        if active then
            copy:call(nil, view.states, view.active, base_count)
            manager:set_field("_IsActiveStatusIcon", view.active)
        end

        if bad then
            manager:set_field("_IsBadConditionTable", view.bad)
        end

        for _, obj in pairs(view) do
            obj:release()
        end

        view = nil
    end

    icons = {}
end

local function show(id, time, duration)
    local icon = icons[id] or {}
    icon.time, icon.duration = time, duration
    icons[id] = icon
end

local function update(manager, provider, preview)
    if view and not core.same(view.manager, manager) then
        status.reset()
    end

    provider(core.player, show)

    if not next(icons) then
        return
    end

    if not view then
        bind(manager)
    end

    if not bound(manager) then
        status.reset()
        return
    end

    for id = 110, count - 1 do
        local icon = icons[id]
        if icon then
            if icon.time then
                manager:call(API.activate, id)
                manager:call(API.timer, icon.time, icon.duration, id, preview)
                icon.time = nil
            else
                manager:call(API.deactivate, id)
                icons[id] = nil
            end
        end
    end
end

function status.install(wp, provider)
    local installed = next(providers)
    providers[wp.parts] = provider

    if installed then
        return
    end

    -- updateStatusIcon calls checkHunterSkillIcon at 0x9d9bf59 before paging the visible slots.
    sdk.hook(sdk.find_type_definition("app.StatusIconManager"):get_method(API.check), function(args)
        local read, p = providers[kit.current], core.player
        if read and p and p.handling and core.cfg.enabled and core.same(p.hunter, sdk.to_managed_object(args[3])) then
            local storage = thread.get_hook_storage()
            storage.manager = sdk.to_managed_object(args[2])
            storage.preview = sdk.to_int64(args[4]) & 1 ~= 0
            storage.provider = read
        end
    end, function(retval)

        local storage = thread.get_hook_storage()
        if storage.manager then
            core.guard("weapon status", update, storage.manager, storage.provider, storage.preview)
        end

        return retval
    end)
end

return status
