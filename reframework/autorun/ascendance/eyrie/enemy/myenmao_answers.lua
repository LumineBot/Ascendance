local core = require("ascendance.core")
local probe = require("ascendance.enemy.probe")
local refs = require("ascendance.eyrie.refs")
local answers = {}

local methods = {
    receive = { "app.cEnemyExtendBase", "isReceiveDetector(app.cEnemyNoticeDetectorAttribute)" },
    flee = { "app.cEnemyExtendBase", "isEscape_Feel(app.TARGET_ACCESS_KEY, System.Boolean)" },
    entered = { "app.cEnemyExtendBase", "onEnterAIInterrupt(app.EnemyDef.AI_INTERRUPT_ID)" },
    ended = { "app.cEnemyExtendBase", "onExitAIInterrupt(app.EnemyDef.AI_INTERRUPT_ID)" },
    gather = { "app.cEnemyExtendBase", "isGatherLeadSquad()" },
    safe = { "app.cEnemyExtendBase", "isSafeVoxelLimit()" },
    react = { "app.cEnemyExtendBase", "isEnableDamageAction(app.EnemyDef.Damage.ACTION_TYPE)" },
    feel = { "app.cEnemyExtendBase", "getFeelAdjustRate()" },
    damage = { "app.cEnemyExtendBase", "convertMultiPartsDamage(app.HitDef.DAMAGE_TYPE, app.HitDef.DAMAGE_TYPE_CUSTOM, System.Int32, System.Single, app.TARGET_ACCESS_KEY)" },
}

local FLOATS = { feel = true, damage = true }
local API = core.api(methods)
local donor
local bound = {}

-- One Myenmao made at load carries the answers. A virtual hook on a live one would be installed during play.
-- Each function in run gets the hook's arguments and returns a number, or nil for the game's own answer.
function answers.install(run)
    assert(probe.available())
    local made = { refs = {} }
    made.host = refs.hold(made, assert(sdk.create_instance("app.cEm1154_00Extend", true)))
    made.original = probe.capture(made.host)

    for key, pair in pairs(methods) do
        local method = assert(sdk.find_type_definition(pair[1]):get_method(API[key]))
        local ask = assert(run[key])

        sdk.hook_vtable(made.host, method, function(args)
            local answer = core.guard("Myenmao " .. key, ask, args)
            if answer then
                thread.get_hook_storage().answer = answer
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end, function(value)

            local answer = thread.get_hook_storage().answer
            if not answer then
                return value
            elseif FLOATS[key] then
                return sdk.float_to_ptr(answer)
            end

            return sdk.to_ptr(answer)
        end)
    end

    made.ready = probe.attach(made.host, made.original, methods)
    donor = made
end

function answers.attach(owner)
    local key = owner:get_address()
    if bound[key] ~= nil or not donor then
        return
    end

    local known, ready = pcall(donor.ready)
    if not known then
        donor = nil
        error(ready)
    elseif not ready then
        return
    end

    bound[key] = false
    local state = { refs = {} }
    refs.hold(state, owner)
    local adopted, undo = pcall(probe.adopt, donor.host, donor.original, owner)

    if not adopted then
        refs.release(state)
        error(undo)
    end

    state.undo = undo
    bound[key] = state
end

function answers.detach(key)
    local state = bound[key]
    bound[key] = nil

    if state then
        core.guard("Myenmao answers", state.undo)
        refs.release(state)
    end
end

function answers.reset()
    for key in pairs(bound) do
        answers.detach(key)
    end
end

return answers
