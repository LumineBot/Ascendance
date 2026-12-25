local core = require("ascendance.core")
local creation = require("ascendance.enemy.creation")
local enemy_catalog = require("ascendance.enemy.catalog")
local size = require("ascendance.enemy.size")
local presentation = require("ascendance.enemy.presentation")
local catalog = require("ascendance.quest.common.catalog")
local badge = require("ascendance.quest.common.badge")
local rewards = require("ascendance.quest.common.rewards")
local results = require("ascendance.quest.common.results")
local rank = require("ascendance.quest.common.rank")
local clear = require("ascendance.quest.common.clear")
local fixed = require("ascendance.quest.common.fixed")
local support = require("ascendance.quest.common.support")
local music = require("ascendance.quest.teostra.mission.music")
local supplies = require("ascendance.quest.common.supplies")
local mission = require("ascendance.quest.teostra.mission")
local loot = require("ascendance.quest.teostra.mission.guards")
local lookup = require("ascendance.quest.common.lookup")
local labels = require("ascendance.quest.common.labels")

local adapter = {
    assets = mission.assets,
    resources = badge.resources,
    cancel = mission.cancel,
}

local current

local function preflight()
    assert(supplies.install() and loot.install(), "quest item hooks unavailable")
    assert(support.install())
    local armed, err = catalog.prepared()
    assert(armed ~= nil, err)
    local rows, reason = lookup.prepared()
    assert(rows ~= nil, reason)
    local names, problem = labels.prepared()
    assert(names ~= nil, problem)
    local loaded, why = mission.prepared()
    assert(loaded ~= nil, why)
    return armed == true and rows and names and loaded
end

function adapter.prepared()
    local ok, ready = pcall(preflight)
    if not ok then
        mission.cancel()
        return nil, ready
    end

    return ready
end

local function activated(s)
    local h = s and s.creation
    return h ~= nil and current == s and h.ticket == s.enemy and not h.closed and not h.error and not s.enemy.failure
end

function adapter.active(s)
    return activated(s) and mission.active(s)
end

function adapter.target(s, context)
    return activated(s) and mission.target(s, context)
end

local function fault(s, cause)
    s.creation.error, s.enemy.failure = cause, cause
    core.fail("Teostra quest", cause)
end

local function detach(s, actor)
    local problem

    if actor.unbind then
        local ok, result, reason = pcall(actor.unbind, s.enemy, actor.holder)
        if ok and (result == true or result == nil and reason == nil) then
            actor.unbind = nil
        else
            problem = not ok and result or reason or "actor cleanup failed"
        end
    end

    if actor.music then
        local ok, result = pcall(music.unbind, s.enemy, actor.holder)
        if ok and result then
            actor.music = nil
        else
            problem = not ok and result or "music cleanup failed"
        end
    end

    if actor.protected then
        local ok, result = pcall(rewards.unbind, s.ticket, actor.holder)
        if ok and result then
            actor.protected = nil
        else
            problem = not ok and result or "reward cleanup failed"
        end
    end

    if problem then
        return false, problem
    end

    s.actors[actor.holder:get_address()] = nil
    return true
end

local function observer(s, source)
    local callbacks = { retire = source.retire }

    function callbacks.before(enemy, holder, pack, args)
        if enemy ~= s.enemy or not adapter.active(s) or s.actors[holder:get_address()] then
            return false
        end

        return source.before(enemy, holder, pack, args)
    end

    local function protect(enemy, holder)
        local key = holder:get_address()
        if enemy ~= s.enemy or s.actors[key] or not holder:get_type_definition():is_a("app.cEnemyContextHolder") then
            return nil, "unexpected Teostra context"
        end

        local actor = { holder = holder, unbind = source.unbind }
        s.actors[key] = actor
        local ok, result, reason = pcall(rewards.bind, s.ticket, holder)
        if ok and result == true then
            actor.protected = true
        else
            fault(s, not ok and result or reason or "monster reward guard failed")
        end

        return actor
    end

    function callbacks.failed(enemy, holder)
        if enemy ~= s.enemy then
            return false
        end

        if s.actors[holder:get_address()] then
            return true
        end

        if not mission.target(s, holder:get_field("_Em")) then
            return false
        end

        return protect(enemy, holder) ~= nil
    end

    -- onInitialize has built the controller's empty arrays at 0x5cd4af0.
    function callbacks.after(enemy, holder, payload)
        local actor, reason = protect(enemy, holder)
        if not actor then
            return nil, reason
        end

        local ok, result

        if source.after then
            ok, result, reason = pcall(source.after, enemy, holder, payload)
            if not ok or result ~= true then
                fault(s, not ok and result or reason or "actor setup failed")
            end
        end

        if not s.enemy.failure then
            ok, result = pcall(function()
                return adapter.target(s, holder:get_field("_Em")) and music.bind(enemy, holder)
            end)

            if ok and result == true then
                actor.music = true
            else
                fault(s, not ok and result or "Teostra battle music unavailable")
            end
        end

        -- The creation hook must keep the onDestroy pair even on a setup error.
        return true
    end

    function callbacks.unbind(enemy, holder)
        local actor = s.actors[holder:get_address()]
        if not actor or enemy ~= s.enemy then
            return false
        end

        actor.disposed = true
        local ok, reason = detach(s, actor)
        if not ok then
            fault(s, reason)
        end

        return ok
    end

    return callbacks
end

local function idle(s)
    local h = s.creation
    return (not s.support_owner or support.can_cleanup(s.support_owner))
        and (not h or not (next(s.actors) or next(h.bound) or next(h.starting) or next(h.entities) or next(h.byHolder)))
end

local function release_quest(s)
    if s.support_owner then
        assert(support.cleanup(s.support_owner), "Support Hunter setup pending")
        s.support_owner = nil
    end

    if s.fixed_owner then
        assert(fixed.cleanup(s.fixed_owner), "quest fixed damage still in use")
        s.fixed_owner = nil
    end

    if s.clear_owner then
        assert(clear.cleanup(s.clear_owner), "quest clear music still in use")
        s.clear_owner = nil
    end

    if s.music then
        assert(music.cleanup(s.enemy), "Teostra music still in use")
        s.music = nil
    end
end

local function drain(s)
    if not s or s ~= current then
        return false, "unknown Teostra quest"
    end

    for _, actor in pairs(s.actors) do
        if actor.disposed then
            if s.creation and s.creation.releasing and next(s.creation.releasing) then
                return false, "Teostra actor cleanup pending"
            end

            local ok, reason = detach(s, actor)
            if not ok then
                return false, reason
            end
        end
    end

    return true
end

function adapter.settled(s)
    return drain(s) and idle(s) and (not s.music or music.idle(s.enemy))
        and (not s.rewards or rewards.can_cleanup(s.rewards))
        and (not s.support_owner or support.retire(s.support_owner))
end

function adapter.cleanup(s)
    local ok, cause = drain(s)
    if not ok then
        return false, cause
    end

    if not s.mission_released then
        local ok, reason = mission.cleanup(s)
        if not ok then
            return false, reason
        end

        s.mission_released = true
    end

    local ok, reason = pcall(release_quest, s)
    if not ok then
        return false, reason
    end

    if s.creation and not creation.cleanup(s.creation) then
        return false, "Teostra creation still in use"
    end

    current = nil
    return true
end

local function activate(s, handle, source, assets)
    local ok, reason = music.prepare(s.enemy)
    assert(ok, reason)
    s.music = true

    ok, reason = clear.prepare(s.ticket, function(active)
        return active:get_address() == s.admitted and mission.matches(s, active)
    end)

    assert(ok, reason)
    s.clear_owner = s.ticket
    assert(music.ready(s.enemy) and clear.ready(s.ticket), "quest music unavailable")

    local function eligible(active)
        return active:get_address() == s.admitted and s.enemy.offline() and adapter.active(s)
    end

    ok, reason = fixed.prepare(s.ticket, eligible)
    assert(ok, reason)
    s.fixed_owner = s.ticket
    assert(fixed.ready(s.ticket), "quest fixed damage unavailable")

    ok, reason = support.prepare(s.ticket, eligible, assets)
    assert(ok, reason)
    s.support_owner = s.ticket
    assert(support.ready(s.ticket), "Support Hunter profile unavailable")
    return creation.activate(handle, s.enemy, observer(s, source))
end

function adapter.prepare(spec)
    local source = spec and spec.observer
    if current or not source or type(source.before) ~= "function"
        or source.after ~= nil and type(source.after) ~= "function"
        or source.unbind ~= nil and type(source.unbind) ~= "function"
        or source.retire ~= nil and type(source.retire) ~= "function"
        or spec.reject ~= nil and type(spec.reject) ~= "function"
        or type(spec.ready) ~= "function" or type(spec.admit) ~= "function" or type(spec.idle) ~= "function" then
        return nil, "Teostra quest controls unavailable"
    end

    local handle, enemy = spec.creation, spec.enemy
    if not handle or not enemy or handle.id ~= enemy.id or not creation.ready(handle) then
        return nil, "Teostra creation unavailable"
    end

    local state, reason, pending = mission.prepare({
        enemy = enemy,
        enemy_catalog = enemy_catalog,
        size = size,
        presentation = presentation,
        catalog = catalog,
        rewards = rewards,
        results = results,
        badge = badge,
        rank = rank,
        supplies = supplies,
        loot = loot,
        lookup = lookup,
        labels = labels,
        visible = activated,
        ready = function(s)
            return spec.ready(s) == true and (not s.creation
                or music.ready(s.enemy) and clear.ready(s.ticket) and fixed.ready(s.ticket) and support.ready(s.ticket))
        end,
        admit = function(s, active, arg) return activated(s) and spec.admit(s, active, arg) end,
        reject = spec.reject,
        idle = function(s)
            return idle(s) and (not s.creation or spec.idle(s)) and (not s.music or music.idle(s.enemy))
        end,
    })

    current = state or pending
    if current then
        current.actors = {}
    end

    if not state then
        return nil, reason, pending
    end

    local ok, result, detail = pcall(activate, state, handle, source, spec.assets)
    if ok and result == true then
        state.creation = handle
        return state
    end

    local closed, problem = adapter.cleanup(state)
    if not closed then
        return nil, problem, state
    end

    return nil, not ok and result or detail or "Teostra creation activation failed"
end

return adapter
