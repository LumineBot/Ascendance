local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local components = require("ascendance.enemy.components")
local barrier = require("ascendance.quest.teostra.enemy.barrier")
local dynamic = require("ascendance.quest.teostra.enemy.dynamic")
local landing = require("ascendance.quest.teostra.enemy.landing")
local rock = require("ascendance.quest.teostra.enemy.rock")
local tracks = require("ascendance.quest.teostra.enemy.tracks")
local data = require("ascendance.quest.teostra.data.state")
local special = {}
local strictArrival

local api = core.api {
    controller = { "app.CharacterBase", "get_BaseActionController()" },
    strict = { "app.EmCommonAction.cMoveNaviBase", "set_IsStrictArrival(System.Boolean)" },
}

local function items(list, index)
    assert(index >= 0 and index < list:get_field("_size"))
    return list:get_field("_items")
end

local function walk(_, _, row, action)
    local actor = action:get_field("<Chara>k__BackingField")
    local applied = actor:call(api.controller):get_field("_LatestBranchedParamIndex")
    local branches = arrays.entry(items(applied, row.category), row.category)
    local branch = arrays.value(items(branches, row.id), row.id)
    if assert(row.params[branch]).acStrictArrival then
        strictArrival:call(action, true)
    end
end

local function enter(b, _, row, action)
    if row.id == 63 then
        assert(rock.enter(b, action))
    else
        b.state.request_level_one_barrier_act = false
        barrier.level(b, 1)
    end
end

local function update(b, _, row)
    if row.id == 43 then
        assert(tracks.roar(b))
    else
        barrier.refresh(b)
    end
end

local function cool(b)
    barrier.cool(b)
    b.state.enable_barrier_effect = false
end

local function exit(b, value, row)
    local id = row.id
    if id == 38 or id == 39 then
        b.state.enable_barrier_effect = true
    elseif id == 40 or id == 41 then
        b.state.enable_angry_effect = true
    elseif id == 43 then
        barrier.timeout(b, true)
    elseif id == 92 or id == 96 then
        cool(b)

        if id == 92 then
            b.state.enable_angry_effect = false
        end
    end

    return value
end

local function rush(_, _, _, action)
    action:get_field("_MoveSetting"):set_field("IsSuccess", true)
end

local function arrival(_, _, _, action)
    if action:get_field("_Phase") < 3 then
        thread.get_hook_storage().running = true
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function finished(_, value)
    if thread.get_hook_storage().running then
        return sdk.to_ptr(0)
    end

    return value
end

local start = { method = { "app.cCharacterActionBase", "doEnter()" }, pre = enter }
local finish = { method = { "app.cCharacterActionBase", "doExit()" }, post = exit }
local tick = { method = { "app.EmCommonAction.cMotionSequenceBase", "doUpdate()" }, pre = update }

local charge = {
    { method = { "app.EmCommonAction.cMoveBase", "doUpdate()" }, pre = rush },
    { method = { "app.EmCommonAction.cRushBase", "isFinishArrival()" }, pre = arrival, post = finished },
}

special.overrides = {
    [10] = { { method = { "app.EmCommonAction.cMoveNaviBase", "doEnter()" }, pre = walk } },
    [38] = { start, finish },
    [39] = { start, finish },
    [40] = { finish },
    [41] = { finish },
    [43] = { tick, finish },
    [46] = { tick },
    [63] = { start },
    [75] = landing.virtuals,
    [92] = { finish },
    [96] = { finish },
    [104] = charge,
    [106] = charge,
    [107] = charge,
    [138] = { { method = { "app.EmCommonAction.cDamageDownBase", "doEnter()" }, pre = cool } },
}

function special.setup(b, action, row, state)
    if row.id == 75 then
        return landing.setup(b, action, row, state)
    elseif row.id == 154 or row.id == 155 then
        local parts = assert(components.find(state.list, "app.EmCommonActionComponent.acPartsLost"))
        parts:set_field("<PartsGuid>k__BackingField", barrier.guid(data.partsLost))
    elseif row.id == 10 then
        assert(api.controller and api.strict and row.params[-1].acStrictArrival == false and row.params[0].acStrictArrival == true)
        -- cMoveNaviBase uses +0x206. cMoveBase has a separate flag at +0x14c.
        local owner = sdk.find_type_definition("app.EmCommonAction.cMoveNaviBase")
        strictArrival = assert(owner:get_method(api.strict))
        strictArrival:call(action, false)
    elseif row.id == 20 then
        assert(action:get_type_definition():is_a("app.EmCommonAction.cMoveNaviFlyDyingBase"))
        action:set_field("_IsPlaingDyingVariation", false)
    end

    if row.params then
        for _, param in pairs(row.params) do
            local up = param.acBarrierUpOnEnter
            assert(not up or up._DeltaValue == 0, "Unknown Teostra barrier increment")
        end
    end

    return dynamic.setup(b, action, row, state)
end

function special.teardown(b, action, row)
    if row.id == 75 then
        landing.teardown(b, action, row)
    else
        dynamic.teardown(b, action, row)
    end
end

return special
