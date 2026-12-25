local delivery = require("ascendance.quest.common.peq").watch(19912, "2c367f0e-4086-41c7-a908-26c46cacb18d",
    "d6983c52-a572-5a26-abae-05c1f7aa30f0")
if not delivery then
    return
end

local core = require("ascendance.core")
local idle = require("ascendance.quest.common.idle")
local API = core.api({ stage = { "app.MasterFieldManager", "get_CurrentStage()" } })
local session, state, failed, messages, where
local book = {}

-- Eyrie loads after this script. The quest needs it.
local function skybound()
    local travel = package.loaded["ascendance.eyrie"]
    return type(travel) == "table" and travel.reserve and travel
end

local installed, reason = pcall(function()
    session = require("ascendance.quest.araketa.mission.session")
    assert(session.install())
end)

if not installed then
    core.fail("Araketa", reason)
    return
end

local function release()
    if messages then
        assert(messages.cleanup(book))
    end

    book.lastIdleCheck = nil
end

local function stage()
    local fields = sdk.get_managed_singleton("app.MasterFieldManager")
    return fields and API.stage and fields:call(API.stage)
end

local function update(enabled)
    if not state then
        if not enabled or not core.player or not skybound() then
            failed = nil
            release()
            return
        end

        -- A failed start gets another try on the next map.
        where = failed and (where or stage()) or nil
        if where and stage() ~= where then
            failed, where = nil, nil
        end

        if failed or not core.warmed() or not idle.due(book) then
            return
        end

        local safe, ready = idle.poll()
        if not safe or not delivery.ready then
            if book.messagePack then
                release()
            end

            return
        end

        if not ready then
            return
        end

        local manager = sdk.get_managed_singleton("app.EnemyManager")
        if not manager or not manager:get_field("_IsCatalogAllLoaded") then
            return
        end

        messages = messages or require("ascendance.quest.common.messages")
        local loaded, reason = messages.prepare(book, "ascendance/araketa/", "Mission810000_MR_100")
        if not loaded then
            if loaded == nil then
                failed = reason
                core.fail("Araketa", reason)
                release()
            end

            return
        end

        failed = true
        state = session.new(skybound())
        failed = nil
    end

    local keep = enabled and delivery.ready
    if keep and not state.reserved and state.quest and state.quest.open and idle.due(book) then
        keep = messages.owns(book)
    end

    session.update(state, keep)

    if not state.actors and not state.quest and not state.plains then
        failed = state.failure
        if failed or not keep or not idle.offline() then
            release()
            state = nil
        end
    end
end

re.on_pre_application_entry("UpdateBehavior", function()
    core.guard("Araketa", update, core.cfg and core.cfg.enabled == true)
end)

re.on_script_reset(function()
    if state or book.messagePack then
        core.guard("Araketa", update, false)
    end
end)
