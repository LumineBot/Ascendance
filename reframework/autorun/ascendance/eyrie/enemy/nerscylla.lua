local core = require("ascendance.core")
local refs = require("ascendance.eyrie.refs")
local overview = require("ascendance.eyrie.gui.overview")
local data = require("ascendance.eyrie.data.eyrie").nerscylla
local nerscylla = {}

local API = core.api {
    request = { "app.ContextLayouter", "requestCreateContextEnemy()" },
    current = { "app.MasterFieldManager", "get_CurrentStage()" },
    quest = { "app.MissionManager", "get_IsActiveQuest()" },
    departing = { "app.MissionManager", "get_IsGoQuest()" },
    unlock = { "app.cQuestDirector", "checkQuestOpen(app.cQuestDirector.EM_STATE, app.cEnemyBrowser)" },
    browser_enemy = { "app.cEnemyBrowser", "get_EmContext()" },
    resident = { "app.EnemyManager", "getEnemyStageResident(app.EnemyDef.ID)" },
    package = { "app.EnemyManager", "getPackage(app.EnemyDef.ID)" },
    enemy = { "app.cEnemyContextHolder", "get_Em()" },
    species = { "app.cEnemyContext", "get_EmID()" },
    stage = { "app.cEmModuleArea", "get_CurrentStageNo()" },
    valid = { "ace.btable.user_data.BTable", "get_Valid()" },
    entrance = { "app.cEmModuleEntrance", "get_ParamEntrance()" },
    set_entrance = { "app.cEmModuleEntrance", "set_ParamEntrance(app.user_data.EmParamEntrance)" },
    settings = { "app.EnemyManager", "get_Setting()" },
    rewards = { "app.EnemyManager", "get_LastGetReward()" },
    cache = { "app.cLastGetReward.cLastGetRewardInfoNormal", ".ctor()" },
    various = { "app.VariousDataManager", "get_Setting()" },
    table = { "app.user_data.VariousDataManagerSetting", "get_EnemyRewardSettingData()" },
    difficulty = { "app.user_data.EmParamDifficulty2", "onLoad()" },
    layout = { "app.EnemyManager.cLayoutInfo", ".ctor(System.Int32)" },
    mode = { "app.EnemyManager.cLayoutInfo", "set_LayoutType(app.EnemyDef.LAYOUT_TYPE)" },
    holders = { "app.EnemyManager", "findEnemyContextList_EmID(app.EnemyDef.ID)" },
    browser = { "app.cEnemyContext", "get_Browser()" },
    context_valid = { "app.cEnemyBrowser", "get_IsContextValid()" },
    dead = { "app.cEnemyBrowser", "get_IsDie()" },
    captured = { "app.cEnemyBrowser", "get_IsCapture()" },
    zero = { "app.cEnemyContextHolder", "get_IsHealthZero()" },
    area_no = { "app.cEmModuleArea", "get_CurrentAreaNo()" },
    rates = { "ace.cInstanceGuidArray`1<app.user_data.EmParamDifficulty2.cDifficultyRate>", "get_DataArray()" },
}

local HOST = core.enum("app.FieldDef.STAGE", "ST405")
local BOSS = core.enum("app.ContextLayouter.ENEMY_LAYOUT_TYPE", "MISSION_BOSS")
local STORY = core.enum("app.EnemyDef.LAYOUT_TYPE", "STORY")
local ID = core.enum("app.EnemyDef.ID", "EM0070_00_0")
local AREA_MOVE = core.enum("app.EnemyDef.BTABLE_ID", "AREA_MOVE")
local TABLES = sdk.find_type_definition("app.user_data.EmParamBTableList"):get_field("_TableList")
local ROOT = "Ascendance/Skybound/Nerscylla/"
local travel, visit

local hold = refs.hold

local function prepare(state)
    state.manager = hold(state, sdk.get_managed_singleton("app.EnemyManager"))
    state.route = hold(state, sdk.create_userdata("app.user_data.EmParamAreaMove", ROOT .. "route.user"))
    local move = sdk.create_userdata("ace.btable.user_data.BTable", ROOT .. "areamove.user")
    if move then
        state.move = hold(state, move)
    end

    local entrance = sdk.create_userdata("app.user_data.EmParamEntrance", ROOT .. "entrance.user")
    if entrance then
        state.entrance = hold(state, entrance)
    end

    state.difficulty = hold(state, sdk.create_userdata("app.user_data.EmParamDifficulty2", ROOT .. "difficulty.user"))
    state.reward = hold(state, sdk.create_userdata("app.user_data.EnemyRewardData", ROOT .. "reward.user"))
    state.difficulty:call(API.difficulty)
    state.cache = hold(state, sdk.create_instance("app.cLastGetReward.cLastGetRewardInfoNormal"))
    state.cache:call(API.cache)
    state.info = hold(state, sdk.create_instance("app.EnemyManager.cLayoutInfo"))
    state.info:call(API.layout, HOST)
    state.info:call(API.mode, STORY)
    core.write_guid(state.info, "BossLayoutIDForMission", data.layout)
    return true
end

local function swap(state, target, field, value)
    local old = hold(state, target:get_field(field))
    state.changes[#state.changes + 1] = { owner = hold(state, target), field = field, before = old, after = value }
    target:set_field(field, value)
    assert(core.same(target:get_field(field), value))
end

local function restore(change)
    if change.index then
        if core.same(refs.entry(change.owner, change.index), change.after) then
            change.owner:call("Set", change.index, change.before)
        end
    elseif core.same(change.owner:get_field(change.field), change.after) then
        change.owner:set_field(change.field, change.before)
    end
end

local function restore_rewards(state)
    if state.items and core.same(refs.entry(state.items, ID), state.reward) then
        state.items:call("Set", ID, state.original)
    end
end

function nerscylla.reset()
    local state = visit
    visit = nil

    if state then
        core.guard("Eyrie Nerscylla rewards", restore_rewards, state)

        for i = #state.changes, 1, -1 do
            core.guard("Eyrie Nerscylla release", restore, state.changes[i])
        end

        refs.release(state)
    end
end

function nerscylla.prepare(enabled)
    if not enabled then
        nerscylla.reset()
    elseif not visit then
        visit = { changes = {}, refs = {} }
        if not core.guard("Eyrie Nerscylla resources", prepare, visit) then
            nerscylla.reset()
        end
    end

    return true
end

local function free()
    local mission = sdk.get_managed_singleton("app.MissionManager")
    return mission and not mission:call(API.quest) and not mission:call(API.departing)
end

-- EnemyManager can unload the resident while CurrentStage is still ST405.
function nerscylla.unloading()
    nerscylla.reset()
end

function nerscylla.loading()
    if not visit and travel and travel.active() and free() then
        nerscylla.prepare(true)
    end
end

local function activate(state)
    -- registerEnemyStageResidentList keeps an existing resident (0xa02acd2).
    local resident = state.manager:call(API.resident, ID)
    if not core.same(resident, state.resident) then
        swap(state, resident, "_AreaMove", state.route)
        state.resident = resident
    end

    if not state.items then
        swap(state, state.manager:call(API.settings), "_Difficulty2", state.difficulty)
        local settings = sdk.get_managed_singleton("app.VariousDataManager"):call(API.various)
        local items = settings:call(API.table):get_field("_RewardTableCache")
        state.items = hold(state, items)
        state.original = hold(state, refs.entry(items, ID))
        swap(state, state.manager:call(API.rewards), "_NormalInfo", state.cache)
        items:call("Set", ID, state.reward)
        assert(core.same(refs.entry(items, ID), state.reward))
    end
end

-- The native subboss GUID check at 0x7f27494 runs before createContextEnemy.
local function select_layout(state, storage)
    if state.manager:get_field("CurrentLayoutChangeStage") ~= HOST or not free() then
        return true
    end

    activate(state)
    local array = state.manager:get_field("_LayoutInfoArray")
    storage.layout = { array = array, original = refs.entry(array, HOST):add_ref(), temporary = state.info }
    array:call("Set", HOST, state.info)
    return true
end

local function release_layout(layout)
    if core.same(refs.entry(layout.array, HOST), layout.temporary) then
        layout.array:call("Set", HOST, layout.original)
    end
end

local function skybound_boss(enemy)
    local area = enemy and enemy:call(API.species) == ID and enemy:get_field("Area")
    return area and area:call(API.stage) == HOST
end

local function local_boss(context)
    local enemy = context and context:call(API.enemy)
    if skybound_boss(enemy) and free() then
        return enemy
    end
end

local function preview_rate(state)
    if state.nerscylla_rate then
        return state.nerscylla_rate
    end

    if not state.difficulty then
        local settings = sdk.create_userdata("app.user_data.EmParamDifficulty2", ROOT .. "difficulty.user")
        if not settings then
            return
        end

        state.difficulty = hold(state, settings)
    end

    local rates = state.difficulty:get_field("_DifficultyRateArray")
    local rows = rates and rates:call(API.rates)
    local count = rows and refs.length(rows) or 0
    local rate = count > 0 and refs.entry(rows, count - 1)
    if rate then
        state.nerscylla_rate = hold(state, rate)
        return state.nerscylla_rate
    end
end

local function sighting(preview)
    if not free() then
        return
    end

    if not travel.active() then
        -- ms810000 places its subboss in area 5. Its rate is appended to the private table.
        return 5, preview and preview_rate(preview)
    end

    local holders = visit and visit.manager and visit.manager:call(API.holders, ID)
    if not holders then
        return
    end

    for i = 0, refs.length(holders) - 1 do
        local holder = refs.entry(holders, i)
        local enemy = holder and holder:call(API.enemy)
        local browser = skybound_boss(enemy) and enemy:call(API.browser)
        if browser and browser:call(API.context_valid) and not browser:call(API.dead)
            and not browser:call(API.captured) and not holder:call(API.zero) then
            return enemy:get_field("Area"):call(API.area_no), enemy:get_field("_DifficultyRate")
        end
    end
end

local function sightings(add, preview)
    local area, rate = sighting(preview)
    if area then
        add({ id = ID, index = 2, area = area, rate = rate })
    end
end

local function hunt(args)
    local browser = sdk.to_managed_object(args[4])
    return skybound_boss(browser and browser:call(API.browser_enemy))
end

-- getBTable (0x5d46190) reads this array for every AI step. The package can load after the layout.
local function area_move(state)
    local package = state.manager:call(API.package, ID)
    local params = package and package:get_field("_ParamPack")
    local list = params and params:get_field("_BTableList")
    local tables = list and TABLES:get_data(list)
    local old = tables and refs.length(tables) > AREA_MOVE and refs.entry(tables, AREA_MOVE)

    if old and not core.same(old, state.move) and state.move:call(API.valid) then
        state.changes[#state.changes + 1] = {
            owner = hold(state, tables),
            index = AREA_MOVE,
            before = hold(state, old),
            after = state.move,
        }

        tables:call("Set", AREA_MOVE, state.move)
        assert(core.same(refs.entry(tables, AREA_MOVE), state.move))
    end
end

-- setupEntranceRoute copies ParamEntrance from this enemy's module (0x590772d).
function nerscylla.entrance(args)
    if not visit or not visit.resident or not visit.entrance or not travel.active() then
        return
    end

    local enemy = local_boss(sdk.to_managed_object(args[2]))
    local module = enemy and enemy:get_field("Entrance")
    local original = module and module:call(API.entrance)
    if original and not core.same(original, visit.entrance) then
        thread.get_hook_storage().nerscylla = {
            owner = module:add_ref(),
            original = original:add_ref(),
            temporary = visit.entrance,
        }

        module:call(API.set_entrance, visit.entrance)
    end
end

local function restore_entrance(route)
    if core.same(route.owner:call(API.entrance), route.temporary) then
        route.owner:call(API.set_entrance, route.original)
    end
end

function nerscylla.release_entrance(route)
    core.guard("Eyrie Nerscylla entrance release", restore_entrance, route)
    route.original:release()
    route.owner:release()
end

function nerscylla.update()
    if visit and visit.items then
        local manager = sdk.get_managed_singleton("app.MasterFieldManager")
        local stage = manager and manager:call(API.current)
        if stage == HOST then
            visit.arrived = true
        end

        if visit.arrived and (stage ~= HOST or not free()) then
            nerscylla.reset()
        elseif visit.move and visit.resident and (not visit.checked or os.clock() - visit.checked >= 0.25) then
            visit.checked = os.clock()
            core.guard("Eyrie Nerscylla movement", area_move, visit)
        end
    end
end

function nerscylla.install(callbacks)
    if travel then
        return
    end

    travel = callbacks
    overview.register(sightings)
end

function nerscylla.install_field()
    if not travel then
        return
    end

    -- QuestOpenData accepts rank INVALID and unlocks mission 104006 at 0x603422d.
    sdk.hook(sdk.find_type_definition("app.cQuestDirector"):get_method(API.unlock), function(args)
        if travel.active() and core.guard("Eyrie Nerscylla quest", hunt, args) then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)

    sdk.hook(sdk.find_type_definition("app.ContextLayouter"):get_method(API.request), function(args)
        if not visit or not travel.active() then
            return
        end

        local owner = sdk.to_managed_object(args[2])
        if owner:get_field("_StageNo") == HOST and owner:get_field("_LayoutTypeEm") == BOSS then
            local ok = core.guard("Eyrie Nerscylla layout", select_layout, visit, thread.get_hook_storage())
            if ok == nil then
                nerscylla.reset()
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end
    end, function(ret)

        local layout = thread.get_hook_storage().layout
        if layout then
            core.guard("Eyrie Nerscylla layout release", release_layout, layout)
            layout.original:release()
        end

        return ret
    end)
end

return nerscylla
