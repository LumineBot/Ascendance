local core = require("ascendance.core")
local catalog = require("ascendance.quest.common.catalog")
local idle = require("ascendance.quest.common.idle")
local messages = require("ascendance.quest.common.messages")
local assets = require("ascendance.quest.common.assets")
local support = require("ascendance.quest.common.support")
local startup = require("ascendance.quest.common.startup")
local loot = require("ascendance.quest.teostra.mission.guards")
local adapter = require("ascendance.quest.teostra.mission.adapter")
local mission = require("ascendance.quest.teostra.mission")
local stats = require("ascendance.quest.teostra.mission.stats")
local enemy = require("ascendance.enemy.catalog")
local actions = require("ascendance.enemy.actions")
local creation = require("ascendance.enemy.creation")
local camera = require("ascendance.enemy.camera")
local finish = require("ascendance.enemy.finish")
local danger = require("ascendance.enemy.danger")
local partners = require("ascendance.enemy.partners")
local response = require("ascendance.enemy.response")
local range = require("ascendance.enemy.combat_range")
local records = require("ascendance.enemy.records")
local residents = require("ascendance.enemy.residents")
local statuses = require("ascendance.enemy.statuses")
local weakness = require("ascendance.enemy.weakness")
local actor = require("ascendance.quest.teostra.enemy.actor")
local animals = require("ascendance.quest.teostra.stage.animals")
local npc = require("ascendance.quest.teostra.npc")
local sight = require("ascendance.quest.teostra.enemy.sight")
local basin = require("ascendance.quest.teostra.stage.field")
local trace = require("ascendance.quest.teostra.stage.trace")
local weather = require("ascendance.quest.teostra.stage.weather_host")
local profile = require("ascendance.quest.teostra.data.profile")
local control = {}
local installed

local users = support.inputs(mission.level)

for _, entry in ipairs(require("ascendance.quest.teostra.data.users")) do
    users[#users + 1] = entry
end

local api = core.api({
    master = { "app.PlayerManager", "getMasterPlayer()" },
    character = { "app.cPlayerManageInfo", "get_Character()" },
    object = { "via.Component", "get_GameObject()" },
    dead = { "app.cEnemyContextHolder", "get_IsHealthZero()" },
    context = { "app.cEnemyContextHolder", "get_Em()" },
    species = { "app.cEnemyContext", "get_EmID()" },
})

local id = core.enum("app.EnemyDef.ID", "EM0027_00_0")
local fixed = core.enum("app.EnemyDef.ID_Fixed", "EM0027_00_0")
local resident = "GameDesign/Mission/Mission810001/Em0027/Em0027_00_0_StageResident.user"

local ailments = {
    settings = "gamedesign/enemy/em0027/00/data/teostra/emparambadcondition2.user",
    preset = "gamedesign/enemy/em0027/00/data/teostra/emparambadconditionpreset.user",
}

local partnerData = {
    parts = "gamedesign/npc/partner/commondata/emparts/em0027_00_empartsdata.user",
    common = "gamedesign/npc/partner/commondata/emcommon/em0027_00_emcommondata.user",
}

local shot = {
    path = "ascendance/teostra/enemy/camera.user",
    guid = string.pack("<I4I4I4I4", table.unpack(profile.camera)),
}

local function fail(t, reason)
    if not t.failure then
        t.failure = reason or "Teostra unavailable"
        core.fail("Teostra", t.failure)
    end
end

local function owned(t, s)
    return t.hunt and s == t.quest and catalog.claimed(s.ticket) and not t.failure
        and t.hunt.active and actions.owns(t.actions, t.enemy) and stats.owns(s)
end

local function solo(t, full)
    if t.hunt and t.hunt.active then
        return idle.playing(full)
    end

    return idle.offline()
end

local function playing(t)
    return owned(t, t.quest) and t.enemy.offline() and adapter.active(t.quest)
end

local function unbind(t, b)
    if t.senses then
        assert(sight.unbind(b))
        t.senses = nil
    end

    if t.hunters then
        assert(t.support.unbind(b))
        t.hunters = nil
    end

    if t.traces then
        assert(trace.deactivate(t.enemy, b))
        t.traces = nil
    end

    if t.wildlife then
        assert(animals.unbind(b))
        t.wildlife = nil
    end

    if t.weather then
        assert(basin.unbind(t.basin, b.object))
        t.weather = nil
    end

    return true
end

local function bind(t, b, character)
    assert(playing(t) and not t.weather and not t.traces and not t.wildlife and not t.hunters and not t.senses)

    local ok, why = pcall(function()
        assert(basin.bind(t.basin, b.object, b.holder))
        t.weather = true
        assert(animals.bind(b, weather.inZone, function() return playing(t) end))
        t.wildlife = true
        assert(trace.activate(t.enemy, b, character))
        t.traces = true
        assert(t.support.bind(b))
        t.hunters = true
        assert(sight.bind(b, t.preset))
        t.senses = true
    end)

    if not ok then
        unbind(t, b)
        return nil, why
    end

    return true
end

local function update(t, b)
    local manager = sdk.get_managed_singleton("app.PlayerManager")
    local master = manager and manager:call(api.master)
    local player = master and master:call(api.character)
    local body = player and player:call(api.object)
    -- ElderDragonWeatherRegister.update reads health before updateDragon at 0x7cf6e1.
    assert(basin.update(t.basin, body, b.holder:call(api.dead)))
    return animals.update(b)
end

local function controls(t)
    return {
        id = id,
        fail = function(reason) fail(t, reason) end,
        ending = function() return t.hunt and t.hunt.active and t.quest and catalog.ending(t.quest.ticket) end,
        owns = function(b)
            return b == t.actor and b.holder and b.character and not t.enemy.failure and not t.creation.error
                and owned(t, t.quest) and creation.behavior(t.creation, b.holder) == b
                and creation.character(t.creation, b.character) == b and t.enemy.offline()
                and (not t.weather or basin.attached(t.basin, b.object))
        end,
        bind = function(b, character) return bind(t, b, character) end,
        unbind = function(b) return unbind(t, b) end,
        update = function(b) return update(t, b) end,
    }
end

local function observer(t)
    return {
        before = function(ticket, holder, pack, args)
            if ticket ~= t.enemy or not owned(t, t.quest) then
                return false
            end

            local context = holder:call(api.context)
            if not context or context:call(api.species) ~= id then
                return false
            end

            if not basin.ready(t.basin) then
                return nil, "Oilwell Basin not ready at Teostra creation"
            end

            return stats.before(t.quest, holder, pack, args)
        end,
        after = function(ticket, holder, token)
            assert(ticket == t.enemy)
            local ok, why = stats.after(t.quest, holder, token)
            if not ok then
                return nil, why
            end

            local hunt = t.hunt
            assert(hunt.response and not hunt.target)
            assert(response.bind(t.quest.ticket, holder, true))
            hunt.target = holder

            assert(range.bind(hunt, holder, function(candidate)
                return t.hunt == hunt and core.same(hunt.target, candidate) and playing(t)
            end))

            hunt.range = true
            return true
        end,
        unbind = function(ticket, holder)
            assert(ticket == t.enemy)
            local hunt = t.hunt
            if hunt and hunt.target and core.same(hunt.target, holder) then
                if hunt.range then
                    assert(range.unbind(hunt))
                    hunt.range = nil
                end

                assert(response.unbind(t.quest.ticket, holder))
                hunt.target = nil
            end

            return stats.unbind(t.quest, holder)
        end,
        retire = function(ticket, b)
            assert(ticket == t.enemy and b == t.actor)
            assert(actions.retire(t.actions, b))
            return actor.retire(b)
        end,
    }
end

local function attached(t, s)
    local h = t.hunt
    return owned(t, s) and residents.owns(h.residents) and partners.ready(t.enemy)
        and records.owns(t.enemy) and camera.owns(t.enemy) and finish.owns(t.enemy) and trace.owns(t.enemy)
end

local function cameraSpec(t)
    local spec = {}

    for key, value in pairs(profile.finish) do
        spec[key] = value
    end

    spec.owns = function(holder, object)
        local b = t.actor
        return b and b.holder and b.object and core.same(b.holder, holder) and core.same(b.object, object)
            and creation.behavior(t.creation, holder) == b and owned(t, t.quest) and t.enemy.offline()
    end

    return spec
end

local function ready(t, s)
    return not t.closing and not t.failure and (t.enabled or t.hunt ~= nil)
        and not t.actions.error and not t.creation.error and not t.actor.failure and t.enemy.offline()
        and weakness.owns(t.enemy) and danger.owns(t.enemy) and statuses.owns(t.enemy)
        and basin.preflight(t.basin, s) and (not t.hunt or attached(t, s))
end

local function enter(t, s)
    assert(s == t.quest and catalog.claimed(s.ticket) and ready(t, s), "Teostra order unavailable")

    if t.hunt then
        assert(attached(t, s), "Teostra retry unavailable")
        return true
    end

    local h, e = {}, t.enemy
    t.hunt = h

    local function acquire(name, result, reason, pending)
        h[name] = result or pending
        assert(result, reason or name)
    end

    acquire("residents", residents.prepare(e, { { id = id, path = resident } }))
    assert(residents.activate(h.residents))
    acquire("camera", camera.activate(e, shot))
    acquire("finish", finish.prepare(e, cameraSpec(t)))
    acquire("partners", partners.prepare(e, partnerData))
    acquire("records", records.activate(e))
    acquire("stats", stats.prepare(s))
    acquire("response", response.prepare(s.ticket))
    acquire("trace", trace.prepare(e))
    acquire("actions", actions.activate(t.actions, e, function(ch) return creation.character(t.creation, ch) end))
    h.active = true
    assert(attached(t, s), "Teostra admission changed")
    return true
end

local function drained(t)
    return creation.idle(t.creation) and not t.weather and not t.wildlife and not t.traces and not t.hunters and not t.senses and npc.idle()
        and basin.drain(t.basin) and enemy.idle(t.enemy) and adapter.settled(t.quest)
end

local function unload(t)
    local h = t.hunt
    if h and h.finish then
        h.unloading = not core.guard("Teostra hunt camera", finish.unload, t.enemy)
    end
end

local function leave(t)
    local h, e = t.hunt, t.enemy
    if not h then
        return true
    end

    if not drained(t) or h.residents and not residents.idle(h.residents) then
        return false
    end

    h.active = false

    if h.trace and not trace.idle(e) or h.finish and not finish.idle(e) then
        return false
    end

    local function release(name, fn, owner)
        if h[name] then
            local ok, why = fn(owner)
            assert(ok, why or "Teostra cleanup " .. name)
            h[name] = nil
        end
    end

    release("actions", actions.deactivate, t.actions)
    release("trace", trace.cleanup, e)
    release("response", response.cleanup, t.quest.ticket)
    release("stats", stats.cleanup, t.quest)
    release("records", records.cleanup, e)
    release("partners", partners.cleanup, e)
    release("finish", finish.cleanup, e)
    release("camera", camera.cleanup, e)
    release("residents", residents.cleanup, h.residents)
    t.hunt = nil
    return true
end

local function publish(t)
    local quest, reason, pending = adapter.prepare {
        enemy = t.enemy,
        assets = t.assets,
        creation = t.creation,
        observer = observer(t),
        ready = function(s) return ready(t, s) end,
        admit = function(s) return enter(t, s) end,
        reject = function(s) return t.quest == s and leave(t) end,
        idle = function(s) return t.quest == s and not t.hunt and creation.idle(t.creation) and enemy.idle(t.enemy) end,
    }

    t.quest = quest or pending
    assert(quest, reason)
end

function control.install()
    if installed ~= nil then
        return installed
    end

    installed = false

    assert(id == 161 and fixed == 18117 and api.master and api.character and api.object and api.dead and api.context
        and api.species, "Teostra bindings unavailable")
    assert(startup.install())
    assert(animals.install())
    assert(npc.install())
    assert(sight.install())
    assert(trace.install())
    assert(basin.install())
    assert(loot.install())
    assert(actor.install(id))
    installed = true
    return true
end

local function start(t)
    t.support = assert(npc.prepare(users, t.assets, function() return playing(t) end, function(why) fail(t, why) end))

    for _, entry in ipairs(adapter.resources) do
        assert(core.resource(entry[1], entry[2]), entry[2])
    end

    assert(core.resource("via.motion.MotionCameraListResource", profile.finish.list), profile.finish.list)

    local e, reason, pending = enemy.prepare {
        id = id,
        fixed = fixed,
        common = "ascendance/teostra/enemy/common.user",
        package = "gamedesign/mission/mission810001/em0027/enemypackagelist.user",
        latePackage = "gamedesign/mission/mission810001/em0027/em0027_00_0_pkg.user",
        data = adapter.assets.data,
        quest = adapter.assets.quest,
        count = adapter.assets.count,
        offline = function() return solo(t) end,
        authorize = function(ticket)
            return id == ticket.id and fixed == ticket.fixed and idle.available()
        end,
    }

    t.enemy = e or pending
    assert(e, reason)
    t.preset = assert(sight.prepare(users, t.assets))
    t.weakness = assert(weakness.prepare(e, profile.weakness))
    t.danger = assert(danger.prepare(e, profile.danger))
    t.statuses = assert(statuses.activate(e, ailments))
    local area, problem, waiting = basin.prepare(e, 1716823845, function() return playing(t) end, function() unload(t) end)
    t.basin = area or waiting
    assert(area, problem)
    t.actor = actor.prepare(controls(t))
    t.creation = assert(creation.prepare(id, { t.actor }))
    t.actions = assert(actions.prepare(t.actor.moves, { t.actor }))
end

local function close(t)
    if t.quest and t.quest.ticket and not catalog.can_unregister(t.quest.ticket) then
        return false
    end

    if t.enemy and not enemy.can_cleanup(t.enemy) then
        return false
    end

    if t.hunt and not leave(t) then
        return false
    end

    if t.quest then
        if not adapter.cleanup(t.quest) then
            return false
        end

        t.quest = nil
    end

    assert(adapter.cancel())

    if t.creation and not t.creation.closed then
        assert(creation.cleanup(t.creation))
    end

    t.creation = nil

    local function release(name, fn, owner)
        if t[name] then
            local ok, why = fn(owner or t[name])
            assert(ok, why or "Teostra cleanup " .. name)
            t[name] = nil
        end
    end

    release("actions", actions.cleanup)
    release("actor", actor.cleanup)
    release("basin", basin.cleanup)
    release("statuses", statuses.cleanup, t.enemy)
    release("danger", danger.cleanup, t.enemy)
    release("weakness", weakness.cleanup, t.enemy)
    release("enemy", enemy.cleanup)
    release("assets", assets.cleanup)
    return true
end

local function prepared(ready, reason, waiting)
    assert(ready or waiting, reason or "Teostra actor not ready")
    return ready
end

local function advance(t)
    local s = t.quest
    if s and s.ticket and catalog.claimed(s.ticket) then
        if t.hunt and t.hunt.unloading then
            unload(t)
        end

        if t.basin and not t.basin.failure and not t.failure and solo(t, true) then
            local ok, why = basin.step(t.basin)
            if not ok then
                fail(t, why)
            end
        end

        animals.step()

        if mission.busy(s) or not catalog.can_release(s.ticket) or not leave(t) then
            return false
        end

        assert(catalog.release(s.ticket))
    end

    if t.failure or not t.enabled or t.enemy and t.enemy.failure
        or t.creation and t.creation.error or t.actions and t.actions.error or t.actor and t.actor.failure then
        t.closing = true
    end

    if t.closing then
        return close(t)
    end

    if s then
        if idle.due(s) and (not catalog.maintain(s.ticket) or not messages.owns(s)) then
            t.closing = true
            return close(t)
        end

        return false
    end

    -- Until actor setup, a text wait holds only private resources.
    if not idle.due(t) and (t.enemy or t.pendingText) then
        if t.enemy and not idle.offline() then
            t.closing = true
            return close(t)
        end

        return false
    end

    local safe, available = idle.poll()
    if not safe then
        t.closing = true
        return close(t)
    end

    if not available then
        return false
    end

    if not t.enemy then
        if not t.assets then
            local handle, reason, pending = assets.prepare(users)
            t.assets = handle or pending
            assert(handle, reason)
        end

        if prepared(assets.ready(t.assets)) then
            local loaded, reason = mission.prepared()
            assert(loaded ~= nil, reason)
            t.pendingText = reason

            if loaded then
                start(t)
            end
        end
    elseif basin.prepared(t.basin)
        and prepared(creation.ready(t.creation)) and prepared(actions.ready(t.actions)) then
        local loaded, reason = adapter.prepared()
        assert(loaded ~= nil, reason)

        if loaded then
            publish(t)
        end
    end

    return false
end

function control.update(t, enabled)
    assert(installed, "Teostra hooks unavailable")

    if not t then
        if not enabled or not core.warmed() or not idle.available() then
            return
        end

        t = {}
    end

    t.enabled = enabled
    local ok, closed = pcall(advance, t)
    if not ok then
        fail(t, closed)
    elseif closed then
        return nil, t.failure
    end

    return t
end

return control
