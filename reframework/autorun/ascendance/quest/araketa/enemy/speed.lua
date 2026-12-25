local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local speed = {}
local flag = core.enum("app.EnemyDef.CONTINUE_FLAG", "ENABLE_SCALE_ADJUSTED_MOTION_SPEED")

local API = core.api {
    flags = { "app.cEnemyContext", "get_ContinueFlag()" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    check = { "ace.Bitset", "isOn(System.Int32)" },
    on = { "ace.Bitset", "on(System.Int32)" },
    off = { "ace.Bitset", "off(System.Int32)" },
}

local function bits(flags)
    local slots = flags:get_field("_GroupAccessTable")
    local groups = flags:get_field("_Groups")
    assert(slots and groups and flag < arrays.length(slots), "Missing motion speed flag")

    -- 0x19bf37 resolves (group, bit) before loading the active and keep bitsets.
    local slot = arrays.entry(slots, flag)
    local group, bit = slot:get_field("Item1"), slot:get_field("Item2")
    assert(group >= 0 and group < arrays.length(groups) and bit >= 0, "Invalid motion speed group")
    local entry = arrays.entry(groups, group)
    local active, keep = entry:get_field("_Flags"), entry:get_field("_KeepFlag")
    assert(active and keep and (bit >> 5) < arrays.length(active:get_field("_Value"))
        and (bit >> 5) < arrays.length(keep:get_field("_Value")), "Invalid motion speed bit")

    return active, keep, bit
end

local function enter(behavior, args, row, action)
    if row.scaleAdjustedMotion ~= false or sdk.to_int64(args[2]) ~= action:get_address() then
        return
    end

    local flags = behavior.holder:call(API.em):call(API.flags)
    local active, keep, bit = bits(flags)
    local raised = active:call(API.check, bit)
    local kept = keep:call(API.check, bit)
    assert(raised ~= nil and kept ~= nil, "Missing motion speed state")
    local saved = thread.get_hook_storage()
    saved.speedBit = bit

    if not kept then
        saved.speedKeep = keep
    end

    -- Base 0x5f500e6 calls on first. Suppress the rising edge at 0x19bf90 for the beta 0x4b3d1a branch.
    if not raised then
        saved.speedActive = active
        active:call(API.on, bit)
    end
end

local function leave(_, value)
    local saved = thread.get_hook_storage()
    if saved.speedActive then
        saved.speedActive:call(API.off, saved.speedBit)
    end

    if saved.speedKeep then
        saved.speedKeep:call(API.off, saved.speedBit)
    end

    return value
end

speed.virtual = {
    method = { "app.EmCommonAction.cMoveNaviBase", "doUpdate()" },
    pre = enter,
    post = leave,
}

function speed.prepare()
    local slot = sdk.find_type_definition("System.ValueTuple`2<System.UInt32,System.UInt32>")
    local group = sdk.find_type_definition("ace.cSafeContinueFlagGroup.GROUP")

    if not slot or not slot:get_field("Item1") or not slot:get_field("Item2")
        or not group or not group:get_field("_Flags") or not group:get_field("_KeepFlag") then
        return nil, "Missing motion speed flag fields"
    end

    if not flag or not API.em or not API.flags or not API.check or not API.on or not API.off or not thread.get_hook_storage then
        return nil, "Missing scale-adjusted speed bindings"
    end

    return true
end

return speed
