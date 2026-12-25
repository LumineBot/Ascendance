local core = require("ascendance.core")
local data = require("ascendance.data.fashion")
local fashion = { data = data }
local enabled, stopping
local resources = {}
local thread_id

local API = core.api {
    master = { "app.PlayerManager", "getMasterPlayer()" },
    character = { "app.cPlayerManageInfo", "get_Character()" },
    control = { "app.HunterCharacter", "get_CharaMakeController()" },
    doll = { "app.HunterDoll", "get_CharaMakeController()" },
    apply = { "app.mcCharaMakeController", "applyAppearance()" },
}

function fashion.active()
    return core.cfg.enabled and not stopping
end

function fashion.thread_id()
    return thread_id:call(nil)
end

function fashion.hook(binding, before, after)
    local td = sdk.find_type_definition(binding[1])
    local method = td and td:get_method(binding[2])
    if not method then
        error(binding[1] .. "." .. binding[2])
    end

    local label = "fashion " .. binding[2]

    sdk.hook(method, function(args)
        if before then
            return core.guard(label, before, args, thread.get_hook_storage())
        end
    end, function(ret)

        if after then
            return core.guard(label, after, thread.get_hook_storage(), ret) or ret
        end

        return ret
    end)
end

function fashion.load(name, path)
    path = path or "GameDesign/Ascendance/Fashion/" .. name .. ".user"
    if not resources[path] then
        local file = sdk.create_userdata("app.user_data." .. name, path)
        if file then
            resources[path] = file:add_ref()
        end
    end

    return resources[path]
end

fashion.same = core.same

function fashion.slot(index)
    if not index or index < 0 then
        local manager = sdk.get_managed_singleton("app.SaveDataManager")
        index = manager and manager:get_field("CurrentUserDataIndex")
    end

    if index and index >= 0 and index < core.enum("app.SaveDataManager", "MAX_USER_SAVEDATA") then
        return "slot_" .. index
    end
end

function fashion.profile(slot)
    return core.cfg.fashion and core.cfg.fashion[slot or fashion.slot()] or nil
end

function fashion.copy(source)
    local result = {}

    for key, value in pairs(source or {}) do
        result[key] = value
    end

    return result
end

function fashion.save(slot, category, choices)
    if slot and fashion.active() then
        core.cfg.fashion = core.cfg.fashion or {}
        local profile = core.cfg.fashion[slot] or {}
        core.cfg.fashion[slot] = profile
        profile[category] = fashion.copy(choices)
        core.save_config()
    end
end

function fashion.hunter()
    local manager = sdk.get_managed_singleton("app.PlayerManager")
    local info = manager and manager:call(API.master)
    return info and info:call(API.character)
end

function fashion.controller(hunter)
    return hunter and hunter:call(API.control)
end

function fashion.doll(doll)
    return doll and doll:call(API.doll)
end

function fashion.apply(controller)
    if controller and controller:get_field("_Context") and controller:get_field("_Appearance") then
        controller:call(API.apply)
    end
end

function fashion.refresh()
    local hunter = fashion.hunter()

    if fashion.styles then
        core.guard("helmet fit", fashion.styles.refresh)
    end

    core.guard("fashion refresh", fashion.apply, fashion.controller(hunter))

    if fashion.editor then
        core.guard("fashion editor", fashion.apply, fashion.editor.controller)
    end

    if fashion.refresh_armor then
        core.guard("layered armor", fashion.refresh_armor, hunter)
    end
end

function fashion.update()
    if enabled ~= core.cfg.enabled then
        enabled = core.cfg.enabled

        -- Title models can request all six parts before a save slot is active.
        if enabled then
            for _, profile in pairs(core.cfg.fashion or {}) do
                if profile.hunter and next(profile.hunter) then
                    fashion.load("PlayerArmorList")
                    break
                end
            end
        end

        if not enabled and fashion.editor and fashion.restore_editor then
            core.guard("fashion editor", fashion.restore_editor)
        end

        if fashion.preview and fashion.restore_layers then
            core.guard("layered list", fashion.restore_layers)
        end

        if fashion.profile() or fashion.editor or fashion.preview or fashion.selection then
            fashion.refresh()
        end
    end

    if fashion.update_layers then
        fashion.update_layers()
    end
end

function fashion.reset()
    stopping = true

    if fashion.restore_editor then
        core.guard("fashion editor", fashion.restore_editor)
    end

    if fashion.restore_layers then
        core.guard("layered list", fashion.restore_layers)
    end

    if fashion.profile() or fashion.editor or fashion.preview or fashion.selection then
        fashion.refresh()
    end
end

function fashion.install()
    thread_id = sdk.find_type_definition("System.Environment"):get_method("get_CurrentManagedThreadId()")
    require("ascendance.fashion.editor")(fashion)
    require("ascendance.fashion.equipment")(fashion)
    require("ascendance.fashion.loaders")(fashion)
    require("ascendance.fashion.armor")(fashion)

    re.on_script_reset(function()
        core.guard("fashion reset", fashion.reset)
    end)
end

return fashion
