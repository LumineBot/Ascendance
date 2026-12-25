local delivery = require("ascendance.quest.common.peq").watch(11670, "9a370676-2f30-41e6-8be3-030697c504f7", "507341d8-01a4-4136-a8f6-50bdf89e088c")
if not delivery then
    return
end

local core = require("ascendance.core")
local idle = require("ascendance.quest.common.idle")
local book = {}
local state, failed

local ok, control = pcall(function()
    local module = require("ascendance.quest.teostra.mission.session")
    assert(module.install())
    return module
end)

if not ok then
    core.fail("Teostra", control)
    return
end

local function update(enabled)
    if not state then
        if not enabled or not core.player then
            failed = nil
            return
        end

        if failed or not core.warmed() or not idle.due(book) or not idle.available() or not delivery.ready then
            return
        end

        local manager = sdk.get_managed_singleton("app.EnemyManager")
        if not manager or not manager:get_field("_IsCatalogAllLoaded") then
            return
        end

        failed = true
    end

    state, failed = control.update(state, enabled and delivery.ready == true)
end

re.on_pre_application_entry("UpdateBehavior", function()
    core.guard("Teostra", update, core.cfg and core.cfg.enabled == true)
end)

re.on_script_reset(function()
    if state then
        core.guard("Teostra", update, false)
    end
end)
