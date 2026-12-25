local core = require("ascendance.core")
local mission = require("ascendance.quest.araketa.mission")
local stats = require("ascendance.quest.araketa.mission.stats")
local predictions = require("ascendance.quest.araketa.enemy.nerscylla")
local text = require("ascendance.quest.araketa.mission.text")
local size = require("ascendance.enemy.size")
local presentation = require("ascendance.enemy.presentation")
local response = require("ascendance.enemy.response")
local range = require("ascendance.enemy.combat_range")
local statuses = require("ascendance.enemy.statuses")
local catalog = require("ascendance.quest.common.catalog")
local clear = require("ascendance.quest.common.clear")
local fixed = require("ascendance.quest.common.fixed")
local hunters = require("ascendance.quest.common.support")
local rewards = require("ascendance.quest.common.rewards")
local support = {}

local api = core.api {
    em = { "app.cEnemyContextHolder", "get_Em()" },
    id = { "app.cEnemyContext", "get_EmID()" },
    remove = { "app.EnemyManager", "requestRemove(app.cEnemyContextHolder, app.EnemyDef.SYNC_TYPE, System.Boolean)" },
}

local auto = core.enum("app.EnemyDef.SYNC_TYPE", "AUTO")
local spider = core.enum("app.EnemyDef.ID", "EM0070_00_0")
local current

local function ready(q)
    return q and current == q and q.open and not q.failure and not q.closing
        and text.ready(q.enemy) and size.owns(q.enemy) and presentation.owns(q.enemy)
        and clear.ready(q.ticket) and fixed.ready(q.ticket) and hunters.ready(q.ticket)
end

function support.ready(q)
    return core.guard("Araketa quest support", ready, q) == true
end

local function identify(q, owner, holder)
    if not q or q ~= current or q.enemy ~= owner or not q.ticket or not holder then
        return
    end

    local em = holder:call(api.em)
    local id = em and em:call(api.id)

    -- The layout hash reaches the context at 0x590165b, before registerEnemy and onInitialize.
    if id == owner.id or id == spider and em:get_field("AreaMoveRouteID") & 0xffffffff == q.route then
        return em
    end
end

local function prebind(q, ticket, holder)
    local em = q.ticket == ticket and identify(q, q.enemy, holder)
    if not em then
        return false
    end

    local story = em:get_field("StoryTargetID")

    if em:call(api.id) == spider then
        return story == 2
    end

    return story == 101 or story == 0 or story == 1
end

local function protect(q, holder, em)
    local actor = { em = em:get_address(), secondary = em:call(api.id) == spider and spider or nil }
    q.actors[holder:get_address()] = actor
    actor.rewards, actor.problem = rewards.bind(q.ticket, holder, actor.secondary)
    return actor
end

function support.before(q, owner, holder, pack, args)
    local em = identify(q, owner, holder)
    if not em then
        return false
    end

    if not q.open or q.closing or q.failure or not (q.ticket.visit or mission.layout(q.mission)) or not stats.match(q.ticket, holder)
        or q.actors[holder:get_address()] then
        return nil, q.failure or "unexpected Field monster"
    end

    -- The controller exists at 0x5cd3a74, before its native initialize at 0x5cd4af0.
    local actor = protect(q, holder, em)
    if not actor.rewards then
        return nil, actor.problem
    end

    actor.stats_started = true
    local ok, reason, payload = stats.before(q.ticket, holder, pack, args)
    if not ok then
        return nil, reason or "missing Field monster parameters"
    end

    actor.stats = payload

    if actor.secondary then
        actor.conditions, reason = statuses.bind(owner, holder, actor.secondary)
        if not actor.conditions then
            return nil, reason
        end
    end

    return true, nil, actor
end

function support.after(q, owner, holder, actor)
    if not q or current ~= q or owner ~= q.enemy or not holder then
        return false
    end

    local bound = q.actors[holder:get_address()]
    if not bound then
        return false
    end

    if bound ~= actor or bound.em ~= holder:call(api.em):get_address() or not bound.rewards then
        return nil, "Field monster changed"
    end

    local ok, reason = stats.after(q.ticket, holder, bound.stats)
    if not ok then
        return nil, reason or "Field monster initialization incomplete"
    end

    if bound.secondary and not statuses.bound(owner, holder) then
        return nil, "Nerscylla condition presets incomplete"
    end

    local function active(h)
        return current == q and q.open and not q.closing and not q.failure and not bound.failed
            and q.actors[h:get_address()] == bound and q.spec.playing()
    end

    if bound.secondary then
        bound.predictions, reason = predictions.bind(holder, bound.stats.areas, active, function(_, why)
            q.failure = q.failure or why
            q.spec.fail(q.mission, q.failure)
        end)

        if not bound.predictions then
            return nil, reason
        end
    end

    bound.range, reason = range.bind(bound, holder, active)
    if not bound.range then
        return nil, reason
    end

    bound.response, reason = response.bind(q.ticket, holder, not bound.secondary)
    if not bound.response then
        return nil, reason
    end

    return true
end

function support.failed(q, owner, holder, reason)
    local em = identify(q, owner, holder)
    if not em then
        return false
    end

    local actor = q.actors[holder:get_address()] or protect(q, holder, em)
    if actor.em ~= em:get_address() then
        return false
    end

    if actor.failed then
        return true
    end

    actor.failed = true

    if not actor.rewards then
        actor.rewards, actor.problem = rewards.bind(q.ticket, holder, actor.secondary)
    end

    q.failure = q.failure or reason or actor.problem or "Field monster unavailable"

    -- Beta updateDispersion removes an uninitializable context at 0x66c841.
    if not em:get_field("IsRequestRemoveContext") then
        core.guard("Araketa context removal", function()
            owner.manager:call(api.remove, holder, auto, false)
            assert(em:get_field("IsRequestRemoveContext"), "context removal rejected")
        end)
    end

    core.guard("Araketa initialization", q.spec.fail, q.mission, q.failure)
    return true
end

function support.unbind(q, owner, holder)
    if not q or q ~= current or owner ~= q.enemy or not holder then
        return false
    end

    local key = holder:get_address()
    local actor = q.actors[key]
    if not actor then
        return false
    end

    if actor.response then
        if not response.unbind(q.ticket, holder) then
            return false, "Araketa hit response cleanup failed"
        end

        actor.response = nil
    end

    if actor.range then
        range.unbind(actor)
        actor.range = nil
    end

    if actor.predictions then
        if not predictions.unbind(actor.predictions) then
            return false, "Nerscylla attack prediction cleanup failed"
        end

        actor.predictions = nil
    end

    if actor.conditions then
        if not statuses.unbind(owner, holder) then
            return false, "Nerscylla condition cleanup failed"
        end

        actor.conditions = nil
    end

    if actor.stats_started then
        local ok, reason = stats.unbind(q.ticket, holder)
        if not ok and (actor.stats or reason) then
            return false, reason or "Field stats cleanup failed"
        end

        actor.stats, actor.stats_started = nil, nil
    end

    if actor.rewards and not rewards.unbind(q.ticket, holder) then
        return false, "Field reward cleanup failed"
    end

    q.actors[key] = nil
    return true
end

local function start(q)
    if q.ticket then
        if not catalog.ticket_ready(q.ticket) then
            return false
        end

        q.open = true
        assert(ready(q), "Araketa support changed")
        return true
    end

    if not catalog.prepared() then
        return false
    end

    local spec = q.spec
    local loaded, problem, pending = text.prepare(q.enemy, spec.labels, spec.lookup)
    q.text = loaded or pending ~= nil

    if pending then
        return false, problem
    end

    assert(loaded, problem)

    local state, reason, held = mission.prepare({
        enemy = q.enemy,
        supplies = spec.supplies,
        rank = spec.rank,
        ready = function(s) return support.ready(q) and spec.ready(s) == true end,
        prebind = function(ticket, holder) return prebind(q, ticket, holder) end,
        admit = spec.admit,
        reject = spec.reject,
        idle = spec.idle,
    })

    q.mission = state or held
    assert(state, reason)
    q.ticket = state.ticket
    assert(stats.prepare(q.ticket, q.enemy.id))
    q.stats = true
    assert(response.prepare(q.ticket))
    q.response = true
    assert(clear.prepare(q.ticket, state.matches))
    q.clear = true

    local function eligible(active)
        return mission.playing(q.mission, active)
    end

    assert(fixed.prepare(q.ticket, eligible))
    q.fixed = true
    assert(hunters.prepare(q.ticket, state.matches, spec.assets))
    q.hunters = true
    return false
end

function support.step(q)
    if not q or current ~= q or q.closing then
        return nil, "unknown Araketa quest"
    end

    if q.failure then
        return nil, q.failure
    end

    if q.open then
        return true
    end

    local ok, result, detail = pcall(start, q)
    if not ok then
        q.failure = result
        return nil, result
    end

    return result, detail
end

function support.idle(q)
    if not q or current ~= q or next(q.actors) then
        return false
    end

    if q.hunters and not hunters.can_cleanup(q.ticket) then
        return false
    end

    local s = q.mission
    return not s or not mission.busy(s) and (not s.rewards or rewards.can_cleanup(s.rewards))
end

local function close(q)
    q.closing = true

    if q.mission then
        assert(mission.cleanup(q.mission))
        q.mission = nil
    end

    if q.hunters then
        assert(hunters.cleanup(q.ticket))
        q.hunters = nil
    end

    if q.fixed then
        assert(fixed.cleanup(q.ticket))
        q.fixed = nil
    end

    if q.clear then
        assert(clear.cleanup(q.ticket))
        q.clear = nil
    end

    if q.response then
        assert(response.cleanup(q.ticket))
        q.response = nil
    end

    if q.stats then
        assert(stats.cleanup(q.ticket))
        q.stats = nil
    end

    if q.text then
        assert(text.cleanup(q.enemy))
        q.text = nil
    end

    if q.presentation then
        assert(presentation.cleanup(q.enemy))
        q.presentation = nil
    end

    if q.size then
        assert(size.cleanup(q.enemy))
        q.size = nil
    end

    current = nil
    return true
end

function support.cleanup(q)
    if not support.idle(q) then
        return false, "Araketa support still in use"
    end

    return pcall(close, q)
end

local function prepare(q)
    local spec = q.spec
    assert(api.em and api.id and api.remove and auto and spider, "missing enemy context bindings")
    assert(spec.labels and spec.lookup and spec.rank and spec.supplies, "missing Araketa quest modules")

    for _, name in ipairs({ "ready", "playing", "admit", "reject", "idle", "fail" }) do
        assert(type(spec[name]) == "function", "missing Araketa callback " .. name)
    end

    assert(math.type(spec.route) == "integer", "missing Nerscylla route")
    q.route = spec.route & 0xffffffff
    assert(q.route ~= 0, "invalid Nerscylla route")
    assert(range.prepare())
    assert(predictions.prepare())
    assert(size.prepare(q.enemy, "ascendance/araketa/emcommonsize.user"))
    q.size = true
    assert(presentation.prepare(q.enemy, "ascendance/araketa/ui/"))
    q.presentation = true
end

function support.prepare(spec)
    if current or not spec or not spec.enemy then
        return nil, "Araketa support unavailable"
    end

    local q = { spec = spec, enemy = spec.enemy, actors = {} }
    current = q
    local ok, reason = pcall(prepare, q)
    if not ok then
        local closed, problem = support.cleanup(q)
        if not closed then
            return nil, tostring(reason) .. " (" .. tostring(problem) .. ")", q
        end

        return nil, reason
    end

    return q
end

return support
