local core = require("ascendance.core")
local refs = require("ascendance.enemy.refs")
local arrays = require("ascendance.enemy.arrays")
local catalog = require("ascendance.enemy.catalog")
local residents = {}

local bindings = {
    get = { "app.EnemyManager", "getEnemyStageResident(app.EnemyDef.ID)" },
    add = { "app.EnemyManager", "registerEnemyStageResidentList(app.EnemyDef.ID, app.user_data.EnemyStageResident)" },
    remove = { "app.EnemyManager", "unregisterEnemyStageResidentList(app.EnemyDef.ID)" },
    change = { "app.EnemyManager", "changeLayout(app.EnemyManager.cLayoutChangeRequest)" },
    awake = { "app.ContextLayouter", "awake()" },
    scene = { "via.SceneManager", "get_CurrentScene()" },
    layouters = { "via.Scene", "findComponents(System.Type)" },
    combat = { "app.EnemyManager", "getEnemyCombatAreaMovePos(via.vec3, app.EnemyDef.ID, System.Int32)" },
    area = { "app.user_data.EnemyStageResident", "get_AreaMove()" },
    find = { "app.EnemyManager", "findEnemyList_EmID(app.EnemyDef.ID)" },
    context = { "app.cEnemyManageInfo", "get_Context()" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    requests = { "System.Collections.Generic.List`1<app.EnemyManager.cCreateRequest>", "get_Count()" },
    item = { "System.Collections.Generic.List`1<app.EnemyManager.cCreateRequest>", "get_Item(System.Int32)" },
    id = { "app.cContextCreateArg_Enemy", "get_EmID()" },
    route = { "app.cContextCreateArg_Enemy", "get_AreaMoveRouteID()" },
    queued = { "System.Collections.Generic.Queue`1<app.EnemyDef.INITIALIZE_PACK>", "get_Count()" },
    packs = { "System.Collections.Generic.Queue`1<app.EnemyDef.INITIALIZE_PACK>", "ToArray()" },
}

local packType = "app.EnemyDef.INITIALIZE_PACK"
local api = core.api(bindings)
local current, installed

local function managed(t)
    return t and t == current and core.same(t.manager, sdk.get_managed_singleton("app.EnemyManager"))
end

local function match(args)
    local t = current
    if t and t.active and t.manager:get_address() == sdk.to_int64(args[2]) then
        return t
    end
end

-- 0x499292e drops the last stage reference while a quest can still be loading.
local function hold(args)
    local t = match(args)
    if t and not t.closing then
        local row = t.entries[sdk.to_int64(args[3]) & 0xffffffff]
        if row and row.live and core.same(row.live, t.manager:call(api.get, row.id)) then
            row.remove = true
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end
end

local listeners = {}
local gateInstalled
local FLOW = "<CurrentLayoutChangeFlow>k__BackingField"
local LOADED = "<_IsEnemyLoaded>k__BackingField"
local WAIT_EXIT = 1

-- updateChangeLayout only acts on flows 0 to 2 (0xa020e30). Any other value makes it wait.
local WAIT = 3
local waiting, held

local function resume()
    local w = waiting
    waiting = nil

    if w and w.manager:get_field(FLOW) == WAIT then
        w.manager:set_field(FLOW, w.flow)
    end
end

-- A layouter marked as loaded returns at 0x7f26e1d without placing anything.
local function keep(layouter)
    if layouter:get_field("_StageNo") == held.stage and not layouter:get_field(LOADED) then
        held[#held + 1] = refs.hold(layouter)
        layouter:set_field(LOADED, true)
    end
end

local function hold_layouters(t)
    if held then
        return
    end

    held = { stage = t.stage }
    local scene = sdk.find_type_definition(bindings.scene[1]):get_method(api.scene):call(nil)
    local list = scene and scene:call(api.layouters, sdk.typeof(bindings.awake[1]))

    for i = 0, list and arrays.length(list) - 1 or -1 do
        keep(arrays.entry(list, i))
    end
end

local function drop_layouters()
    local list = held or {}
    held = nil

    for _, layouter in ipairs(list) do
        -- awake at 0x7f266c2 can still assign another stage.
        if layouter:get_field("_StageNo") == list.stage then
            layouter:set_field(LOADED, false)
        end

        refs.drop(layouter)
    end
end

local function canPlace(t)
    return t.applies() == false or t.ready() == true
end

local function closed(t)
    if not t.stage then
        return false
    end

    t.depth = t.depth + 1
    local open = core.guard("enemy layout", canPlace, t)
    t.depth = t.depth - 1
    return open ~= true
end

local function skipped(t)
    local args = { 0, sdk.to_ptr(t.manager:get_address()) }

    for _, listener in ipairs(listeners) do
        if core.guard("enemy layout", listener, args) == sdk.PreHookResult.SKIP_ORIGINAL then
            return true
        end
    end
end

local function gate(t)
    local flow, shut = t.manager:get_field(FLOW), closed(t)

    if shut then
        hold_layouters(t)
        -- WAIT_EXIT creates the target for the pending stage at 0xa020fe5, even during a scene change.
        local field = sdk.get_managed_singleton("app.MasterFieldManager")
        local stage = flow == WAIT_EXIT and t.manager:get_field("CurrentLayoutChangeStage") or field:get_field("_CurrentStage")
        shut = stage == t.stage
    else
        drop_layouters()
    end

    if shut or skipped(t) then
        waiting = { manager = t.manager, flow = flow }
        t.manager:set_field(FLOW, WAIT)
    end
end

-- Runs once before the frame's layout updates.
local function update()
    local t = current

    if waiting then
        resume()
    end

    if t and t.active and not t.closing then
        core.guard("enemy layout", gate, t)
    elseif held then
        drop_layouters()
    end
end

local function awake(args)
    if held then
        thread.get_hook_storage().layouter = sdk.to_managed_object(args[2])
    end
end

local function awakened(value)
    local layouter = held and thread.get_hook_storage().layouter
    if layouter then
        core.guard("enemy layout", keep, layouter)
    end

    return value
end

-- changeLayout writes the boss layout at 0xa0218b1. Layouters can still update in the same frame.
local function changed(value)
    local t = current
    if t and t.active and not t.closing and not held and closed(t) then
        core.guard("enemy layout", hold_layouters, t)
    end

    return value
end

local combat = {}

local function beforeCombat(args)
    for _, listener in ipairs(combat) do
        local ok, result, found = pcall(listener, args)
        if not ok then
            core.fail("enemy combat points", result)
        elseif result == sdk.PreHookResult.SKIP_ORIGINAL then
            thread.get_hook_storage().combat = found ~= false
            return result
        end
    end
end

local function afterCombat(value)
    local found = thread.get_hook_storage().combat
    if found ~= nil then
        return sdk.to_ptr(found and 1 or 0)
    end

    return value
end

local combatInstalled

local function installCombat()
    if not combatInstalled then
        local method = sdk.find_type_definition(bindings.combat[1]):get_method(assert(api.combat))
        sdk.hook(method, beforeCombat, afterCombat)
        combatInstalled = true
    end
end

function residents.beforeCombat(listener)
    assert(type(listener) == "function")
    installCombat()

    for _, fn in ipairs(combat) do
        if fn == listener then
            return true
        end
    end

    combat[#combat + 1] = listener
    return true
end

local function installGate()
    if gateInstalled then
        return
    end

    for _, key in ipairs({ "change", "awake", "scene", "layouters" }) do
        assert(api[key], "missing stage resident binding " .. key)
    end

    local function method(key)
        return assert(sdk.find_type_definition(bindings[key][1]):get_method(api[key]))
    end

    sdk.hook(method("change"), function() end, changed)
    sdk.hook(method("awake"), awake, awakened)
    re.on_pre_application_entry("UpdateBehavior", update)

    re.on_script_reset(function()
        resume()
        drop_layouters()
    end)

    gateInstalled = true
end

function residents.beforeLayout(listener)
    assert(type(listener) == "function")
    installGate()

    for _, fn in ipairs(listeners) do
        if fn == listener then
            return true
        end
    end

    listeners[#listeners + 1] = listener
    return true
end

function residents.gate(t, stage, applies, ready)
    if not t or t ~= current or t.active or t.stage or math.type(stage) ~= "integer"
        or type(applies) ~= "function" or type(ready) ~= "function" then
        return nil, "invalid stage readiness check"
    end

    local ok, reason = pcall(installGate)
    if not ok then
        return nil, reason
    end

    t.stage, t.applies, t.ready = stage, applies, ready
    return true
end

local function install()
    if installed then
        return
    end

    for key in pairs(bindings) do
        assert(api[key], "missing stage resident binding " .. key)
    end

    core.shared_pre(bindings.remove[1], api.remove, hold)
    installed = true
end

function residents.prime()
    installGate()
    installCombat()
    return residents.install()
end

function residents.install()
    local ok, reason = pcall(install)
    if not ok then
        return nil, reason
    end

    return true
end

local function blocked(row, holder)
    if not row.native then
        return true
    end

    local em = holder and holder:call(api.em)
    return not em or em:get_field("AreaMoveRouteID") & 0xffffffff == row.route
end

local function idle(t)
    if not t.active then
        return true
    end

    if t.depth > 0 or not managed(t) then
        return false
    end

    local requests = t.manager:get_field("_CreateRequestList")
    for i = 0, requests:call(api.requests) - 1 do
        local arg = requests:call(api.item, i):get_field("ContextArg")
        local row = t.entries[arg:call(api.id)]
        if row and (not row.native or arg:call(api.route) & 0xffffffff == row.route) then
            return false
        end
    end

    -- 0xa01fe38 counts the context before package load. 0xa01f672 drops it on removal.
    local counts = t.manager:get_field("_EnemyCounter")

    for id, row in pairs(t.entries) do
        local count = arrays.value(counts, id)
        if count ~= 0 then
            if not row.native then
                return false
            end

            local list = t.manager:call(api.find, id)
            if not list or count ~= arrays.length(list) then
                return false
            end

            for i = 0, count - 1 do
                if blocked(row, arrays.entry(list, i):call(api.context)) then
                    return false
                end
            end
        end
    end

    -- Both create and onLoadPackage enqueue a copy before updateDispersion rereads the registry.
    local queue = t.manager:get_field("_DispersionPackQueue")
    if queue:call(api.queued) ~= 0 then
        local packs = queue:call(api.packs)
        assert(packs:get_type_definition():get_full_name() == packType .. "[]", "invalid enemy queue")

        for i = 0, arrays.length(packs) - 1 do
            local pack = arrays.entry(packs, i)
            local data = pack:get_field("StageResident")

            for _, row in pairs(t.entries) do
                if core.same(data, row.live) and blocked(row, pack:get_field("Context")) then
                    return false
                end
            end
        end
    end

    return t.depth == 0
end

function residents.idle(t)
    return t ~= nil and t == current and core.guard("stage resident users", idle, t) == true
end

local function owns(t, check)
    if not managed(t) or not (check or catalog.owns)(t.enemy) then
        return false
    end

    for id, row in pairs(t.entries) do
        local data = t.manager:call(api.get, id)

        if t.active then
            if not core.same(row.live, data) then
                return false
            end
        elseif data and not row.native then
            return false
        end
    end

    return true
end

function residents.owns(t)
    return core.guard("stage resident ownership", owns, t) == true
end

function residents.bound(t)
    return core.guard("stage resident ownership", owns, t, catalog.bound) == true
end

local function attach(t)
    t.active = true

    for id, row in pairs(t.entries) do
        local data = t.manager:call(api.get, id)
        if data then
            assert(row.native and data:call(api.area), "stage resident in use")
            row.live = data
        else
            row.live, row.remove = row.data, true
            t.manager:call(api.add, id, row.data)
            assert(core.same(t.manager:call(api.get, id), row.data), "stage resident registration failed")
        end
    end

    assert(owns(t), "stage resident changed")
end

local function detach(t)
    resume()
    drop_layouters()

    for id, row in pairs(t.entries) do
        if row.remove and core.same(row.live, t.manager:call(api.get, id)) then
            t.manager:call(api.remove, id)
            -- 0xa02ae7d keeps native residents still used by another loaded stage.
            assert(row.native or not core.same(row.live, t.manager:call(api.get, id)), "private resident still in use")
        end

        row.live, row.remove = nil, nil
    end

    t.active = false
end

function residents.deactivate(t)
    if not residents.idle(t) then
        return false, "stage residents still in use"
    end

    if not t.active then
        return true
    end

    t.closing = true
    local ok, reason = pcall(detach, t)
    t.closing = nil
    return ok, reason
end

function residents.activate(t)
    if not residents.owns(t) then
        return false, "stage resident unavailable"
    end

    if t.active then
        return true
    end

    local ok, reason = pcall(attach, t)
    if not ok then
        local closed, why = residents.deactivate(t)
        if not closed then
            return false, tostring(reason) .. " (" .. tostring(why) .. ")"
        end
    end

    return ok, reason
end

local function release(t)
    for _, row in pairs(t.entries) do
        refs.drop(row.data)
    end

    current = nil
    return true
end

function residents.cleanup(t)
    local ok, reason = residents.deactivate(t)
    if not ok then
        return false, reason
    end

    return pcall(release, t)
end

local function prepare(t, specs)
    install()
    assert(managed(t) and catalog.owns(t.enemy), "enemy manager unavailable")
    assert(t.manager:get_field("_CreateRequestList") and t.manager:get_field("_DispersionPackQueue"), "enemy queues unavailable")

    for _, spec in ipairs(specs) do
        local id = spec.id
        assert(math.type(id) == "integer" and not t.entries[id], "invalid stage resident ID")

        if spec.native then
            assert(id >= 0 and id < t.enemy.id and math.type(spec.route) == "integer", "native resident route missing")
        else
            assert(id == t.enemy.id, "unowned stage resident")
        end

        local data = assert(sdk.create_userdata(bindings.area[1], spec.path), spec.path)
        assert(data:get_type_definition():is_a(bindings.area[1]) and data:call(api.area), "missing stage area data")
        t.entries[id] = { id = id, data = refs.hold(data), native = spec.native, route = spec.native and spec.route & 0xffffffff }
    end

    assert(t.entries[t.enemy.id] and owns(t), "stage resident unavailable")
end

function residents.prepare(enemy, specs)
    if current or not enemy or not specs then
        return nil, "stage residents unavailable"
    end

    local t = { enemy = enemy, manager = enemy.manager, entries = {}, depth = 0 }
    current = t
    local ok, reason = pcall(prepare, t, specs)
    if not ok then
        release(t)
        return nil, reason
    end

    return t
end

return residents
