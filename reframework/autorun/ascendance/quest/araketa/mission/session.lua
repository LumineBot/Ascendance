local core = require("ascendance.core")
local idle = require("ascendance.quest.common.idle")
local catalog = require("ascendance.quest.common.catalog")
local lookup = require("ascendance.quest.common.lookup")
local labels = require("ascendance.quest.common.labels")
local party = require("ascendance.enemy.party")
local identity = require("ascendance.enemy.identity")
local rewards = require("ascendance.quest.common.rewards")
local hunters = require("ascendance.quest.common.support")
local mission = require("ascendance.quest.araketa.mission")
local stats = require("ascendance.quest.araketa.mission.stats")
local support = require("ascendance.quest.araketa.mission.support")
local quest = require("ascendance.quest.araketa.mission.definition")
local encounter = require("ascendance.quest.araketa.stage.encounter")
local plains = require("ascendance.quest.araketa.stage.field")
local session = {}

local api = core.api {
    director = { "app.MissionManager", "get_QuestDirector()" },
    current = { "app.cQuestDirector", "get_QuestData()" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    zero = { "app.cEnemyContextHolder", "get_IsHealthZero()" },
    browser = { "app.cEnemyContext", "get_Browser()" },
    valid = { "app.cEnemyBrowser", "get_IsContextValid()" },
    dead = { "app.cEnemyBrowser", "get_IsDie()" },
    captured = { "app.cEnemyBrowser", "get_IsCapture()" },
    area = { "app.cEmModuleArea", "get_CurrentAreaNo()" },
}

local BOSS = core.enum("app.EnemyDef.ROLE_ID", "BOSS")
local NORMAL = core.enum("app.EnemyDef.ROLE_ID", "NORMAL")

local function locale()
    local data = require("ascendance.quest.araketa.data.eyrie")

    return {
        stage = data.terrain.stage,
        areas = data.areas,
        action_anchors = data.action_anchors,
        unique = require("ascendance.quest.araketa.data.unique"),
    }
end

local function fault(s, reason)
    if not s.failure then
        s.failure = reason or "Encounter unavailable"
        core.fail("Araketa", s.failure)
    end
end

local function actor(s, holder)
    local row = holder and s.quest and s.quest.actors[holder:get_address()]
    if row and row.rewards and row.stats and not row.failed then
        local em = holder:call(api.em)
        if em and em:get_address() == row.em then
            return row
        end
    end
end

local function slot(s, holder)
    local row = actor(s, holder)
    if row and not row.secondary then
        local story = row.stats.story
        if story == 101 then
            return 1
        elseif story == 0 or story == 1 then
            return story + 2
        end
    end
end

local function selected(s)
    if not s.admitted or s.releasing then
        return
    end

    local manager = sdk.get_managed_singleton("app.MissionManager")
    local director = manager and manager:call(api.director)
    local active = director and director:call(api.current)
    if active and active:get_address() == s.admitted and catalog.accepted(s.quest.ticket, active) then
        return active, manager
    end
end

local function visiting(s)
    return s.visit ~= nil and not s.failure and s.travel.active()
end

local function playing(s, full)
    if s.visit then
        return visiting(s) and idle.playing(full)
    end

    local active, manager = selected(s)
    return active ~= nil and mission.playing(s.quest.mission, active, full, manager)
end

local function drained(s)
    return (not s.actors or encounter.idle(s.actors)) and (not s.quest or not next(s.quest.actors))
        and (not s.plains or plains.idle(s.plains))
end

local function depart(s)
    s.visit, s.quest.ticket.visit = nil, nil
end

local function deactivate(s)
    if not drained(s) then
        return false
    end

    s.releasing = true

    if s.map then
        local ok, reason = plains.deactivate(s.plains)
        if not ok then
            core.fail("Araketa departure cleanup", reason)
            return false, reason
        end

        s.map = nil
    end

    if s.reserved then
        local ok, reason = encounter.deactivate(s.actors)
        if not ok then
            core.fail("Araketa departure cleanup", reason)
            return false, reason
        end

        s.reserved = nil
    end

    if s.visit then
        depart(s)
    end

    s.admitted, s.releasing = nil, nil
    return true
end

local function reject(s, state, active)
    if state ~= s.quest.mission or s.admitted and (not active or active:get_address() ~= s.admitted) then
        return false
    end

    if state.ticket.live then
        return false
    end

    if s.visit then
        s.admitted = nil
        return true
    end

    return deactivate(s)
end

local function ready(s, state)
    if state ~= s.quest.mission or s.failure or s.releasing or s.closing or not s.enabled and not s.admitted then
        return false
    end

    if not encounter.ready(s.actors) then
        return false
    end

    if s.admitted and not catalog.claimed(state.ticket) or s.visit and not visiting(s) then
        return false
    end

    if s.admitted or s.visit then
        return plains.owns(s.plains, s.actors.enemy)
    end

    return not s.reserved and plains.ready(s.plains) == true and s.travel.reserve() == true
end

local function reserve(s)
    s.reserved = true
    local ok, reason = encounter.activate(s.actors)
    if not ok then
        fault(s, reason)
        return false
    end

    s.map = true

    ok, reason = plains.activate(s.plains, s.actors.enemy, {
        selected = function() return visiting(s) or selected(s) ~= nil end,
        visiting = function() return visiting(s) end,
        late = s.visit and s.late,
        active = function(full) return playing(s, full) end,
        onUnload = function() return encounter.unload(s.actors) end,
        owns = function(holder) return actor(s, holder) ~= nil end,
    })

    if not ok then
        fault(s, reason)
    end

    return ok == true
end

local function admit(s, state, active)
    if not s.enabled or not active or s.admitted or not catalog.claimed(state.ticket)
        or not state.ticket.pending or not ready(s, state) then
        return false
    end

    s.admitted = active:get_address()
    local ok = (s.visit or reserve(s)) and ready(s, state)
    s.retryAfterClose = not ok
    return ok
end

local function complete(s)
    local count = 0

    for _, row in pairs(s.actors.byHolder) do
        count = count + (slot(s, row.holder) and 1 or 0)
    end

    return count == 3
end

-- The scene loads after the departure, so its first layout already finds the herd's data.
local function arrive(s)
    local travel, q = s.travel, s.quest
    if not travel.active() then
        s.late, s.placed = nil, nil
        return
    end

    if (travel.arriving() or s.late) and travel.open() and not s.reserved and not catalog.claimed(q.ticket)
        and ready(s, q.mission) and idle.playing(true) then
        s.visit, q.ticket.visit = os.clock(), true
        reserve(s)
        s.late = s.late and false
    end
end

local function present(holder)
    local browser = holder:call(api.em):call(api.browser)
    return browser and browser:call(api.valid) and not browser:call(api.dead) and not browser:call(api.captured)
        and not holder:call(api.zero)
end

-- Row 2 of the overview is Nerscylla.
local function sightings(s, add, preview)
    if s.failure or not s.quest or not s.quest.open then
        return
    end

    if not s.travel.active() then
        for i = 1, s.enabled and s.actors.warm and 3 or 0 do
            add({
                id = identity.id,
                index = i + 2,
                area = quest.area,
                role = i == 1 and BOSS or NORMAL,
                rate = preview and stats.rate(s.quest.ticket),
            })
        end

        return
    end

    local herd = {}

    for _, row in pairs(s.visit and s.actors.byHolder or {}) do
        local i = slot(s, row.holder)
        if i and present(row.holder) then
            herd[i] = row.holder:call(api.em)
        end
    end

    for i = 1, 3 do
        local em = herd[i]
        if em then
            add({
                id = identity.id,
                index = i + 2,
                area = em:get_field("Area"):call(api.area),
                role = i == 1 and BOSS or NORMAL,
                rate = em:get_field("_DifficultyRate"),
            })
        end
    end
end

local function prepare(s)
    assert(api.current and api.director and api.em, "Missing Araketa session bindings")
    local root = quest.shared .. "enemy/"
    local plan = { table.unpack(require("ascendance.quest.araketa.data.resources").eyrie) }

    for _, item in ipairs(hunters.inputs(quest.level)) do
        plan[#plan + 1] = item
    end

    local a, reason, partial = encounter.prepare({
        common = root .. "common.user",
        package = root .. "package.user",
        latePackage = root .. "character.user",
        quest = root .. "quest.user",
        locale = locale(),
        placements = 3,
        resources = plan,
        rank = 3,
        tracePolicy = "plains_zero",
        blocks_record = rewards.blocks_record,
        myenmao = s.travel.myenmao and s.travel.myenmao(identity.id),
        offline = function()
            if s.admitted or s.visit then
                return idle.playing()
            end

            return idle.offline()
        end,
        available = idle.available,
        playing = function() return playing(s) end,
        ending = function() return s.quest ~= nil and catalog.ending(s.quest.ticket) end,
        owns = function(holder) return actor(s, holder) ~= nil end,
        slot = function(holder) return slot(s, holder) end,
        fail = function(why) fault(s, why) end,
        observer = {
            before = function(...)
                if not s.reserved or not s.visit and not catalog.claimed(s.quest.ticket) then
                    return false
                end

                return support.before(s.quest, ...)
            end,
            after = function(...) return support.after(s.quest, ...) end,
            failed = function(...) return support.failed(s.quest, ...) end,
            unbind = function(...) return support.unbind(s.quest, ...) end,
        },
    })

    s.actors = a or partial
    assert(a, reason)
end

local function prepare_map(s)
    local p, why, held = plains.prepare(s.actors.manager)
    s.plains = p or held
    assert(p, why)
end

local function start(s)
    local q, reason, partial = support.prepare({
        enemy = s.actors.enemy,
        assets = s.actors.assets,
        route = s.plains.route,
        labels = labels,
        lookup = lookup,
        rank = require("ascendance.quest.common.rank"),
        supplies = require("ascendance.quest.common.supplies"),
        ready = function(state) return ready(s, state) end,
        playing = function() return playing(s) end,
        admit = function(state, active) return admit(s, state, active) end,
        reject = function(state, active) return reject(s, state, active) end,
        idle = function() return drained(s) end,
        fail = function(_, why) fault(s, why) end,
    })

    s.quest = q or partial
    assert(q, reason)

    s.travel.quest(function() return s.admitted ~= nil end, quest.id, function(...) return sightings(s, ...) end)
end

local function prepared()
    local guarded, why = catalog.prepared()
    assert(guarded ~= nil, why)
    local rows, problem = lookup.prepared()
    assert(rows ~= nil, problem)
    local names, reason = labels.prepared()
    assert(names ~= nil, reason)
    assert(party.install())
    assert(hunters.install())

    return encounter.prepared() and guarded and rows and names
end

local function warm(s)
    if not s.actors then
        if not prepared() then
            return false
        end

        prepare(s)
    end

    if not s.plains then
        if not encounter.loaded(s.actors) then
            return false
        end

        prepare_map(s)
    end

    local ok, reason = plains.ready(s.plains)
    assert(ok ~= nil, reason)

    if not ok then
        return false
    end

    ok, reason = encounter.step(s.actors)
    assert(ok ~= nil, reason)

    if not ok or not idle.available() then
        return false
    end

    local field = s.travel.reserve()
    assert(field ~= nil, "Skybound Eyrie could not load")

    if not field then
        return false
    end

    if not s.quest then
        start(s)
    end

    ok, reason = support.step(s.quest)
    assert(ok ~= nil, reason)
    return ok
end

local function close(s)
    local q = s.quest
    local ticket = q and q.mission and q.mission.ticket
    s.closing = true

    if ticket and not catalog.can_unregister(ticket) then
        return false
    end

    if s.actors and not encounter.can_cleanup(s.actors) or not drained(s) then
        return false
    end

    if q then
        if not support.idle(q) then
            return false
        end

        s.travel.quest(nil)

        assert(support.cleanup(q))
        s.quest = nil
    end

    if s.plains then
        assert(plains.cleanup(s.plains))
        s.plains = nil
    end

    if s.actors then
        assert(encounter.cleanup(s.actors))
        s.actors = nil
    end

    s.closing = nil
    return true
end

local function inspect(s)
    local problem = encounter.problem(s.actors)
    if problem then
        fault(s, problem)
    end
end

local function advance(s)
    if s.failure or not s.map or s.plains.failure then
        return
    end

    local ok, reason = plains.update(s.plains, true)
    if ok then
        ok, reason = encounter.update(s.actors)
        if not ok then
            fault(s, reason)
        end
    elseif ok == nil and not s.plains.failure then
        fault(s, reason)
    end
end

local function claimed(s)
    local q = s.quest
    if not q or not catalog.claimed(q.ticket) then
        return false
    end

    -- Leaving for the quest reloads the scene with the quest's own placement.
    if s.visit and s.admitted and (s.travel.arriving() or not s.travel.active()) then
        depart(s)
    end

    if s.admitted and q.ticket.live then
        s.hunt = q.ticket
    end

    inspect(s)

    if mission.can_release(q.mission) then
        if s.visit then
            if hunters.retire(q.ticket) then
                assert(mission.release(q.mission))
                s.admitted, s.hunt = nil, nil
            end

            return false
        end

        local ok = deactivate(s)
        if ok and hunters.retire(q.ticket) then
            assert(mission.release(q.mission))
            s.retryAfterClose = s.hunt == q.ticket and s.failure or nil
            s.hunt = nil
            return false
        end
    elseif s.visit then
        return false
    elseif s.admitted and not s.releasing then
        advance(s)
    end

    return true
end

-- A quest or field shared with other hunters ends the visit's encounter.
local function stay(s)
    if visiting(s) then
        local now = os.clock()

        if idle.playing() then
            s.visit = now
        elseif now - s.visit > 5 then
            s.failure = s.failure or "The field is shared with other hunters"
        end

        inspect(s)
        advance(s)
        s.placed = s.placed or complete(s)
    end

    local failure = s.failure or s.plains.failure
    if visiting(s) and not failure then
        return s.quest.open
    end

    if failure then
        for _, row in pairs(s.actors.byHolder) do
            support.failed(s.quest, s.actors.enemy, row.holder, failure)
        end
    end

    -- An accepted quest keeps its field until it is cancelled or departs.
    if not s.admitted and deactivate(s) and failure then
        -- A herd that never stood complete gets one more try during the same visit.
        s.late = s.late == nil and not s.placed
        s.failure, s.retryAfterClose = failure, true
    end
end

local function update(s)
    if claimed(s) then
        return
    end

    if s.visit then
        return stay(s)
    end

    if s.reserved and not deactivate(s) then
        return
    end

    if s.actors and (not s.enabled or s.closing or s.failure) then
        if not close(s) then
            return
        end

        if s.retryAfterClose then
            s.retryAfterClose, s.failure = nil, nil
            return
        end
    end

    if not s.enabled then
        s.failure = nil
        return
    end

    if s.failure then
        return
    end

    if s.quest and s.quest.open and s.actors.warm then
        if not core.same(s.actors.manager, sdk.get_managed_singleton("app.EnemyManager"))
            or idle.due(s.quest) and not catalog.maintain(s.quest.ticket, true) then
            close(s)
            return
        end

        arrive(s)
        return true
    end

    if s.actors and s.actors.warm and s.quest and not s.quest.ticket and not idle.due(s) then
        if not idle.offline() then
            close(s)
        end

        return
    end

    local safe, ready = idle.poll()
    if not safe and s.actors then
        close(s)
    elseif ready then
        return warm(s)
    end
end

function session.install()
    assert(require("ascendance.quest.common.startup").install())
    assert(require("ascendance.quest.araketa.mission.stats").install())
    assert(require("ascendance.quest.araketa.enemy.nerscylla").prepare())
    assert(require("ascendance.quest.araketa.stage.terrain").install())
    assert(require("ascendance.quest.araketa.stage.routes").install())
    return encounter.install()
end

function session.new(travel)
    return { travel = travel }
end

function session.update(s, enabled)
    s.enabled = enabled == true
    local ok, result = pcall(update, s)
    if not ok then
        fault(s, result)
    end

    return ok and result == true, s.failure or s.plains and s.plains.failure
end

return session
