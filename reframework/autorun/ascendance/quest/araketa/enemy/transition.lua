local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local dictionary = require("ascendance.enemy.ai.dictionary")
local navigation = require("ascendance.quest.araketa.enemy.squad_nav")
local transition = {}
local installed, timing, request

local bindings = {
    action = { "app.CharacterBase", "get_BaseActionController()" },
    current = { "ace.cActionController", "get_CurrentActionID()" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    overwrite = { "app.cEnemyContext", "get_OverwriteAITransitionOption()" },
    set = { "app.cEnemyContext", "set_OverwriteAITransitionOption(app.EnemyDef.AI_TRANSITION_OPTION)" },
    pending = { "app.cEmAIStateManager", "isExistInterrupt(app.EnemyDef.AI_INTERRUPT_ID, System.Boolean)" },
    request = { "app.cEmAIStateManager", "requestInterrupt(app.EnemyDef.AI_INTERRUPT_ID)" },
    interrupt = { "app.EnemyUtil.AI", "requestInterrupt(app.cEnemyContextHolder, app.EnemyDef.AI_INTERRUPT_ID, System.Nullable`1<app.EnemyDef.AI_TRANSITION_TIMING>)" },
    resist = { "app.cEnemyBadConditionFlash", "get_FlashResistLevel()" },
}

local api = core.api(bindings)
local ordinary = core.enum("app.EnemyDef.AI_TRANSITION_OPTION", "OW_NONE")
local flight = core.enum("app.EnemyDef.AI_TRANSITION_OPTION", "DISABLE_ALL_IGNORE_IMPORTANT_TRAP")
local important = core.enum("app.EnemyDef.AI_TRANSITION_OPTION", "DISABLE_ALL_IGNORE_IMPORTANT")
local flash = core.enum("app.EnemyDef.BTABLE_ID", "FLASH")
local unique = core.enum("app.EnemyDef.AI_INTERRUPT_ID", "UNIQUE")
local blinded = core.enum("app.EnemyDef.AI_INTERRUPT_ID", "FLASH")
local jacked = core.enum("app.EnemyDef.AI_INTERRUPT_ID", "NPC_JACK")
local damaged = core.enum("app.EnemyDef.AI_INTERRUPT_ID", "DAMAGE")
local life = core.enum("app.EnemyDef.AI_STATE_ID", "LIFE")
local caution = core.enum("app.EnemyDef.AI_STATE_ID", "CAUTION")

local function special(row)
    local current = row.member.CurrentUniqueInterruptType
    if current == 2 or current == 3 then
        return true
    end

    local id = row.character:call(api.action):call(api.current)
    local index = id:get_field("_Index")
    return id:get_field("_Category") == 0 and (index == 190 or index == 191)
end

local function owned(row)
    return not row.detached and row.character and row.owns(row.character)
end

-- GATHER_LEADER needs one of these states or another group to join (0x6081ab1, 0x40d32ee).
local function gathers(em)
    local manager = em:get_field("AIStateManager")
    local current, coming = manager:get_field("_CurrentAIStateID"), manager:get_field("_NextAIStateID")
    return current == life or current == caution or coming == life or coming == caution
        or em:get_field("Group"):get_field("_GatherReadGroupUniqueIndex") ~= -1
end

-- At 0x99fe711, a flash with a table and resistance below 2 is tried with option 2. NPC_JACK and DAMAGE come first.
local function flashed(row)
    local em = row.holder:call(api.em)
    if not row.flying or em:call(api.overwrite) ~= flight then
        return false
    end

    local active = dictionary.flash(em:get_field("Conditions"))
    if not active or em:get_field("AIStateManager"):call(api.pending, blinded, true)
        or not arrays.value(em:get_field("BTable"):get_field("_ExistBTableArray"), flash) or active:call(api.resist) == 2 then
        return false
    end

    local normal = ValueType.new(timing)
    if request:call(nil, row.holder, jacked, normal) or request:call(nil, row.holder, damaged, normal) then
        return true
    end

    em:call(api.set, important)
    local ok, accepted = pcall(request.call, request, nil, row.holder, blinded, normal)
    em:call(api.set, flight)
    assert(ok, accepted)
    return accepted
end

local function interrupts(row)
    if core.guard("Araketa interrupt owner", owned, row) then
        if core.guard("Araketa flash", flashed, row) then
            return true
        end

        core.guard("Araketa squad navigation", navigation.hide, row)
    end

    return false
end

local function watch(row)
    if row.interrupts then
        dictionary.arm(row.interrupts)
    else
        row.interrupts = dictionary.watch(row.holder:call(api.em), function() return interrupts(row) end)
    end
end

local function unwatch(row)
    if row.interrupts then
        dictionary.unwatch(row.interrupts)
        row.interrupts = nil
    end
end

function transition.unbind(row)
    navigation.show(row)
    unwatch(row)
    row.flying = nil
end

-- entityUpdate asks the extension at 0x758cd0f before checking any transitions.
-- Base game option 4 uses the same state branch as beta option 7 (0x6080f0c, 0x994bf1d).
function transition.option(row)
    if not owned(row) then
        transition.unbind(row)
        return ordinary
    end

    navigation.show(row)
    row.flying = special(row)

    if row.flying or gathers(row.holder:call(api.em)) then
        watch(row)
    else
        unwatch(row)
    end

    return row.flying and flight or ordinary
end

-- entityUpdate can check interrupts again in the same frame after either change.
function transition.entered(row)
    navigation.show(row)

    if owned(row) then
        watch(row)
    end
end

-- 0xfc018d and 0xfc0226 map 2 to action end and 3 to table end. UNIQUE goes straight to 0x54d9df1.
function transition.unique(row, id, result)
    navigation.show(row)

    if result == 0 or not row.flying then
        return result
    end

    local em = row.holder:call(api.em)
    if em:call(api.overwrite) ~= flight or not owned(row) then
        return result
    end

    local manager = em:get_field("AIStateManager")
    if manager:call(api.pending, unique, true) then
        return 0
    end

    local data = em:get_field("BTable")
    if result == 2 and not data:get_field("_IsReuqestUpdateBTable") or result == 3 and not data:get_field("_IsBTableEnd") then
        return 0
    end

    manager:call(api.request, unique)
    em:set_field("RequestInterruptUniqueID", id)
    return 0
end

function transition.prepare()
    if installed then
        return true
    end

    for key in pairs(bindings) do
        assert(api[key], "Missing Araketa transition method " .. key)
    end

    assert(ordinary and flight and important and flash and unique and blinded and jacked and damaged and life and caution)
    timing = assert(sdk.find_type_definition("System.Nullable`1<app.EnemyDef.AI_TRANSITION_TIMING>"))
    request = assert(sdk.find_type_definition(bindings.interrupt[1]):get_method(api.interrupt))
    assert(dictionary.prepare())
    installed = true
    return true
end

return transition
