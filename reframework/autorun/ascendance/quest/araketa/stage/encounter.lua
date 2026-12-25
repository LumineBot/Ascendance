local core = require("ascendance.core")
local identity = require("ascendance.enemy.identity")
local catalog = require("ascendance.enemy.catalog")
local creation = require("ascendance.enemy.creation")
local actions = require("ascendance.enemy.actions")
local assets = require("ascendance.quest.common.assets")
local pool = require("ascendance.enemy.shell_pool")
local resources = require("ascendance.quest.araketa.data.resources")
local partners = require("ascendance.enemy.partners")
local npc = require("ascendance.quest.araketa.npc")
local camera = require("ascendance.enemy.camera")
local finish = require("ascendance.enemy.finish")
local records = require("ascendance.enemy.records")
local residents = require("ascendance.enemy.residents")
local owners = require("ascendance.enemy.owners")
local danger = require("ascendance.enemy.danger")
local weakness = require("ascendance.enemy.weakness")
local statuses = require("ascendance.enemy.statuses")
local behavior = require("ascendance.quest.araketa.enemy.behavior")
local actor = require("ascendance.quest.araketa.enemy.actor")
local ai = require("ascendance.quest.araketa.enemy.ai")
local prey = require("ascendance.quest.araketa.enemy.prey")
local herd = require("ascendance.quest.araketa.enemy.herd")
local corps = require("ascendance.quest.araketa.enemy.corps")
local combat = require("ascendance.quest.araketa.enemy.combat")
local tracks = require("ascendance.quest.araketa.enemy.tracks")
local shots = require("ascendance.quest.araketa.enemy.camera")
local guard = require("ascendance.quest.araketa.enemy.guard")
local circling = require("ascendance.quest.araketa.enemy.circling_camera")
local escape = require("ascendance.quest.araketa.enemy.escape")
local traces = require("ascendance.quest.araketa.stage.traces")
local encounter = {}

local api = core.api {
    context = { "app.cEnemyManageInfo", "get_Context()" },
    object = { "via.Component", "get_GameObject()" },
    params = { "app.user_data.IReadOnlyPackage", "get_ParamPack()" },
    targets = { "app.user_data.EmParamRelation.cData", "setupCache()" },
}

local id, fixed = corps.id, identity.fixed
local root = "ascendance/araketa/enemy/"
local param = "gamedesign/enemy/em0167/00/data/araketa/"
local signals = require("ascendance.quest.araketa.enemy.signals")

local ranges = {
    { 0, 39, signals },
    { 40, 99, require("ascendance.quest.araketa.enemy.movement") },
    { 100, 124, require("ascendance.quest.araketa.enemy.predation") },
    { 125, 138, {} },
    { 139, 174, require("ascendance.quest.araketa.enemy.rush") },
    { 175, 188, require("ascendance.quest.araketa.enemy.special") },
    { 189, 192, signals },
    { 193, 253, require("ascendance.quest.araketa.enemy.reaction") },
}

function encounter.install()
    assert(identity.install())
    assert(combat.install())
    assert(behavior.prepare())
    assert(tracks.prepare(require("ascendance.quest.araketa.data.tracks")))
    assert(escape.prepare())
    assert(shots.prepare())
    assert(guard.install())
    assert(circling.install())
    assert(npc.install())
    assert(traces.install())
    assert(ai.prepare(require("ascendance.enemy.ai.host"), require("ascendance.quest.araketa.data.bindings")))
    assert(actions.prime(assert(actor.prepare(id, ranges)), 3))
    assert(creation.prime(behavior.virtuals, 3))
    return herd.prime()
end

local function services(s)
    assert(behavior.prepare())
    assert(tracks.prepare(require("ascendance.quest.araketa.data.tracks")))
    assert(escape.prepare())
    assert(shots.prepare())
    assert(guard.prepare(s, s.assets[resources.guard], s.assets[resources.camera]))
    assert(circling.prepare(s, s.assets[resources.camera]))
    local brain = assert(ai.prepare(require("ascendance.enemy.ai.host"), require("ascendance.quest.araketa.data.bindings")))
    brain.rank = s.spec.rank
    brain.ending = s.spec.ending
    brain.resolve = actor.resolve
    brain.fail = function(_, reason) s.spec.fail(reason) end

    brain.allowed = function(row)
        return s.live and not s.retiring and row.character ~= nil and row.owns(row.character)
            and s.spec.playing() and s.spec.owns(row.holder)
    end

    local support = assert(npc.prepare(function() return s.assets[resources.partners] end, brain.allowed, s.spec.fail))

    return {
        ai = brain,
        npc = support,
        pool = pool,
        tracks = tracks,
        escape = escape,
        camera = shots,
        lime = require("ascendance.quest.araketa.stage.lime"),
        myenmao = prey.myenmao(s.spec.myenmao),
    }
end

local function choose(s, holder, rows)
    assert(s.live and not s.retiring and s.spec.owns(holder), "Unowned Araketa context")
    local row = assert(rows[s.spec.slot(holder)], "Unexpected Araketa placement")
    local key = holder:get_address()

    if s.byHolder[key] then
        assert(s.byHolder[key] == row and row.herd == s.herd and core.same(row.holder, holder) and not row.disposed,
            "Araketa placement changed")
    else
        assert(behavior.assign(row, s.herd, holder))
        s.byHolder[key] = row
    end

    return row
end

local function member(s, info)
    local holder = info:call(api.context)
    local row = creation.behavior(s.creation, holder)
    if row then
        return row.member, row.active and row.active.actor
    end

    if holder and s.live and not s.retiring and s.spec.owns(holder) then
        row = s.byHolder[holder:get_address()]
        if row and row.herd == s.herd and core.same(row.holder, holder) and not row.disposed
            and row == s.rows[s.spec.slot(holder)] then
            return row.member
        end
    end
end

-- The converted prey list has no bit for the base game id.
local function admit(s, pack)
    if not s.spec.myenmao or s.hunt then
        return
    end

    local list = pack:get_field("Package"):call(api.params):get_field("_Relation"):get_field("_PredationTarget")
    s.hunt = { list = list, grant = owners.grant(list:get_field("_EnemyInfo"), s.spec.myenmao.id) }
    list:call(api.targets)
end

local function dismiss(s)
    local hunt = s.hunt
    s.hunt = nil

    if hunt then
        s.spec.myenmao.release()
        owners.revoke(hunt.grant)
        hunt.list:call(api.targets)
    end
end

local function observer(s)
    local events = s.spec.observer

    return {
        before = function(ticket, holder, pack, args)
            if not s.live or s.retiring or ticket ~= s.enemy then
                return false
            end

            local ok, reason, actor = events.before(ticket, holder, pack, args)

            -- addGroup at 0x5cd4b8f runs before the unique module at 0x5cd4bd9.
            if ok and not actor.secondary then
                choose(s, holder, s.rows)
                core.guard("Araketa prey list", admit, s, pack)
            end

            return ok, reason, actor
        end,
        after = events.after,
        failed = events.failed,
        unbind = function(ticket, holder)
            local row = s.byHolder[holder:get_address()]
            local ok, reason = events.unbind(ticket, holder)
            if not ok then
                return false, reason
            end

            if row then
                behavior.unbind(row)
                s.byHolder[holder:get_address()] = nil
            end

            return true
        end,
        retire = function(ticket, row)
            if ticket ~= s.enemy or not actions.retire(s.actions, row) then
                return false
            end

            shots.cleanup(row)
            return behavior.retire(row)
        end,
    }
end

function encounter.prepared()
    assert(catalog.install() and camera.install() and records.install() and statuses.install())
    assert(residents.install() and npc.install())
    assert(finish.install())
    return identity.prepared(id, fixed)
end

local function load(s)
    local spec = s.spec
    assert(api.context and api.object and spec.locale and spec.rank and spec.observer and spec.placements > 0)
    assert(encounter.prepared(), "Enemy lookups pending")
    s.identity = assert(identity.prepare(id, fixed))
    s.manager = assert(sdk.get_managed_singleton("app.EnemyManager"))
    local plan = { table.unpack(resources.shared) }

    for _, item in ipairs(spec.resources) do
        plan[#plan + 1] = item
    end

    local handle, reason, partial = assets.prepare(plan)
    s.assets = handle or partial
    assert(handle, reason)
end

function encounter.loaded(s)
    if s.creation then
        return true
    end

    local ok, reason, waiting = assets.ready(s.assets)
    if not ok and waiting then
        return false
    end

    assert(ok, reason)

    assert(identity.owns(s.identity) and core.same(s.manager, sdk.get_managed_singleton("app.EnemyManager")),
        "Araketa catalog changed during loading")
    local modules = services(s)
    local classes = assert(actor.prepare(id, ranges))
    s.rows = {}

    for i = 1, s.spec.placements do
        local row = actor.attach(behavior.new(modules))
        s.rows[i] = row
        assert(pool.prepare(row, resources.shell))
    end

    s.actions = assert(actions.prepare(classes, s.rows))
    s.creation = assert(creation.prepare(id, s.rows, function(...) return choose(s, ...) end))
    return true
end

local function register(s)
    assert(partners.available(id), "Araketa partner entry in use")
    local spec = s.spec

    local ticket, reason, held = catalog.prepare({
        id = id,
        fixed = fixed,
        corpsCategory = assert(corps.categoryFor(s.manager)),
        common = spec.common,
        package = spec.package,
        latePackage = spec.latePackage,
        data = root .. "data.user",
        count = root .. "count.user",
        quest = spec.quest,
        offline = spec.offline,
        authorize = function(t)
            return core.same(t.manager, s.manager) and identity.owns(s.identity) and spec.available()
        end,
    })

    s.enemy = ticket or held
    assert(ticket, reason)
    ticket.blocks_record = spec.blocks_record
    assert(weakness.prepare(ticket, { 4 }))
    s.weakness = true
    assert(danger.prepare(ticket, { value = 650, add = 100, max = 800, radius = 12.5, top = 5, bottom = 2 }))
    s.danger = true

    assert(statuses.activate(ticket, {
        settings = param .. "emparambadcondition2.user",
        preset = param .. "emparambadconditionpreset.user",
    }))

    s.statuses = true
    assert(creation.activate(s.creation, ticket, observer(s)), "Araketa context unavailable")
    s.registered = true
end

local function warm(s)
    local problem = encounter.problem(s)
    assert(not problem, problem)

    if not s.herd then
        local function lookup(info)
            return member(s, info)
        end

        s.herd = assert(herd.prepare(s.manager, id, lookup, s.spec.locale))
        assert(traces.prepare())
    end

    local ready, why, waiting = herd.ready(s.herd)
    if not ready and waiting then
        return false, why
    end

    assert(ready, why)

    if not tracks.ready() or not behavior.motionReady() then
        return false, "Preparing Araketa motion"
    end

    ready, why, waiting = actions.ready(s.actions)
    if not ready then
        assert(waiting, why or "Araketa actions unavailable")
        return false, why
    end

    if not s.registered then
        ready, why, waiting = creation.ready(s.creation)
        if not ready then
            assert(waiting, why or "Araketa extensions unavailable")
            return false, why
        end

        if not s.spec.available() then
            return false
        end

        register(s)
    end

    s.warm = true
    return true
end

function encounter.prepare(spec)
    local s = { spec = spec, byHolder = {} }
    local ok, err = pcall(load, s)
    if not ok then
        if not encounter.cleanup(s) then
            return nil, err, s
        end

        return nil, err
    end

    return s
end

function encounter.step(s)
    if s.warm or s.live then
        return true
    end

    local ok, result, reason = pcall(warm, s)
    if not ok then
        return nil, result
    end

    return result, reason
end

function encounter.problem(s)
    if s.live and not s.retiring then
        for _, row in pairs(s.byHolder) do
            if row.failure then
                return row.failure
            end
        end
    end

    return s.enemy and s.enemy.failure or s.creation and s.creation.error or s.actions and s.actions.error
        or s.herd and s.herd.error
end

function encounter.ready(s)
    if not s or not s.registered or s.retiring or s.unloading or not (s.live or s.warm) or encounter.problem(s) then
        return false
    end

    local t = s.enemy
    if not (identity.owns(s.identity) and core.same(t.manager, sdk.get_managed_singleton("app.EnemyManager"))
        and catalog.owns(t) and weakness.owns(t) and danger.owns(t) and statuses.owns(t)) then
        return false
    end

    if s.live then
        return herd.owns(s.herd) and records.owns(t) and camera.owns(t) and guard.owns(s) and circling.owns(s) and partners.ready(t)
            and combat.owns(t) and finish.owns(t) and actions.owns(s.actions, t)
    end

    return creation.idle(s.creation) and catalog.idle(t)
end

local function owner(s, holder, object)
    local row = creation.behavior(s.creation, holder)
    return row and row.character and core.same(row.character:call(api.object), object)
        and s.spec.owns(holder) and s.spec.playing()
end

local function activate(s)
    local t = s.enemy
    assert(not s.live and encounter.ready(s), "Araketa not ready")
    s.group = assert(corps.begin(t))
    s.warm = false
    assert(records.activate(t))
    s.records = true

    assert(camera.activate(t, {
        path = root .. "camera.user",
        guid = string.pack("<I4I4I4I4", 0xb0c3b4a4, 0x45796595, 0xb4e14f9b, 0xb184e1d3),
    }))

    s.camera = true
    assert(guard.activate(s))
    assert(circling.activate(s))
    local ok, reason, held = partners.prepare(t, { parts = root .. "partners/parts.user", common = root .. "partners/common.user" })
    s.partners = ok or held
    assert(ok, reason)
    ok, reason, held = combat.prepare(t)
    s.combat = ok or held
    assert(ok, reason)

    assert(finish.prepare(t, {
        list = "gamedesign/camera/cameraworkdata/huntcomplete/em0167/motion_list/em0167huntcompletemotioncameralist.mcamlist",
        height = 4.5,
        distance = 4,
        radius = 3,
        joint = 2879905340,
        motion = 0,
        owns = function(holder, object) return owner(s, holder, object) end,
    }))

    s.finish = true
    assert(herd.activate(s.herd))
    assert(traces.begin(s.herd, s.spec.tracePolicy))

    assert(actions.activate(s.actions, t, function(character) return creation.character(s.creation, character) end),
        "Araketa action table busy")
    s.bound = true
    s.live = true
    assert(encounter.ready(s), "Araketa admission changed")
end

function encounter.activate(s)
    if not s or s.live or s.retiring or not s.warm then
        return nil, "Araketa in use"
    end

    local ok, reason = pcall(activate, s)
    if not ok then
        encounter.deactivate(s)
        return nil, reason
    end

    return true
end

function encounter.unload(s)
    s.unloading = true

    for _, row in pairs(s.byHolder) do
        shots.cleanup(row)
    end

    if s.herd then
        local ok, reason = traces.clear(s.herd)
        if not ok then
            return false, reason
        end
    end

    if s.finish then
        local ok, reason = finish.unload(s.enemy)
        if not ok then
            return false, reason
        end
    end

    s.unloading = nil
    return true
end

function encounter.update(s)
    local problem = encounter.problem(s)
    if problem then
        return nil, problem
    end

    if s.live and not s.retiring then
        return traces.update(s.herd)
    end

    return true
end

function encounter.idle(s)
    return (not s.creation or creation.idle(s.creation)) and not next(s.byHolder) and npc.idle() and guard.idle(s) and circling.idle(s)
        and (not s.unloading or encounter.unload(s))
        and (not s.finish or finish.idle(s.enemy))
        and (not s.registered or catalog.idle(s.enemy))
        and (not s.group or corps.drained(s.enemy, s.group))
end

local function deactivate(s)
    local t = s.enemy
    s.retiring = true
    s.warm, s.live = false, false
    dismiss(s)
    assert(guard.deactivate(s))
    assert(circling.deactivate(s))

    if s.group then
        assert(corps.release(t, s.group), "Araketa corps cleanup pending")
        s.group = nil
    end

    if s.bound then
        assert(actions.deactivate(s.actions))
        s.bound = nil
    end

    if s.herd then
        assert(traces.cleanup(s.herd))
        assert(herd.release(s.herd))
        s.herd = nil
    end

    for _, pair in ipairs({
        { "finish", finish }, { "combat", combat }, { "partners", partners },
        { "camera", camera }, { "records", records },
    }) do

        local key = pair[1]
        if s[key] then
            assert(pair[2].cleanup(t))
            s[key] = nil
        end
    end

    s.retiring = nil
end

function encounter.deactivate(s)
    if not encounter.idle(s) then
        return false, "Araketa still loaded"
    end

    return pcall(deactivate, s)
end

function encounter.can_cleanup(s)
    return (not s.enemy or catalog.can_cleanup(s.enemy)) and encounter.idle(s)
end

local function close(s)
    deactivate(s)

    if s.spec.myenmao then
        s.spec.myenmao.close()
    end

    assert(guard.cleanup(s))
    assert(circling.cleanup(s))

    if s.creation then
        assert(creation.cleanup(s.creation))
        s.creation = nil
    end

    if s.actions then
        assert(actions.cleanup(s.actions))
        s.actions = nil
    end

    if s.rows then
        for i = #s.rows, 1, -1 do
            assert(pool.cleanup(s.rows[i]))
            s.rows[i] = nil
        end

        s.rows = nil
    end

    if s.statuses then
        assert(statuses.cleanup(s.enemy))
        s.statuses = nil
    end

    if s.danger then
        assert(danger.cleanup(s.enemy))
        s.danger = nil
    end

    if s.weakness then
        assert(weakness.cleanup(s.enemy))
        s.weakness = nil
    end

    if s.enemy then
        s.registered = nil
        assert(catalog.cleanup(s.enemy))
        s.enemy = nil
    end

    if s.assets then
        assert(assets.cleanup(s.assets))
        s.assets = nil
    end

    if s.identity then
        assert(identity.cleanup(s.identity))
        s.identity = nil
    end
end

function encounter.cleanup(s)
    if not encounter.can_cleanup(s) then
        return false, "Araketa catalog in use"
    end

    return pcall(close, s)
end

return encounter
