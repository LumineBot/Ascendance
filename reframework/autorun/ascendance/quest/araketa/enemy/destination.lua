local core = require("ascendance.core")
local components = require("ascendance.enemy.components")
local herd = require("ascendance.quest.araketa.enemy.herd")
local destination = {}
local owners = {}
local installed

local bindings = {
    em = { "app.cEnemyContextHolder", "get_Em()" },
    direction = { "app.cEmModuleTarget", "getTargetPointDir(app.EnemyDef.TARGET_POINT_CATEGORY, System.Boolean, app.cEmModuleTarget.TARGET_ORDER)" },
    notify = { "app.cEmModuleTarget", "onUpdateTarget(app.cEmModuleTarget.TARGET_ORDER)" },
    get = { "app.cCharacterActionDestination", "get_Position()" },
    set = { "app.cCharacterActionDestination", "set_Position(System.Nullable`1<via.vec3>)" },
}

local api = core.api(bindings)

local function position(dest)
    local value = dest:call(api.get)
    if value:get_field("_HasValue") then
        local p = value:get_field("_Value")
        return Vector3f.new(p.x, p.y, p.z)
    end
end

-- Beta 0x93159d only retries a rejected direction, never a distance or area failure.
local function circling(state, info, point, previous)
    local ok, candidate, _, direction = herd.convertSpecialAttackCirclingTargetPos(state, info, point)
    if ok ~= false or not direction or not previous then
        return ok, candidate
    end

    ok, candidate, _, direction = herd.convertSpecialAttackCirclingTargetPos(state, info, previous)
    if ok == nil then
        return nil, candidate
    end

    if ok or not direction then
        return false
    end

    ok, candidate, _, direction = herd.convertSpecialAttackCirclingTargetPos_Insurance(state, info)
    if ok ~= false or not direction then
        return ok, candidate
    end

    return true, assert(herd.getSpecialAttackCirclingInsurancePos(state, info, previous))
end

local function convert(owner, offset, dest, previous)
    local state, info = owner.herd, owner.info
    local point = assert(position(dest), "Missing Araketa attack target")

    if offset == 10 then
        return true, assert(herd.convertAssistAttackTargetPos(state, info, point))
    end

    local kind = owner.member.CurrentUniqueInterruptType
    if kind == 3 then
        return herd.convertSpecialAttackDiveTargetPos(state, info, point)
    elseif kind == 2 then
        return circling(state, info, point, previous)
    end

    return false
end

-- getTargetPointDir runs at 0x9a00878 for a live target, before updateDestinationCore writes the position.
-- Its returned struct comes first, so the target module is the third argument.
local function direction(args)
    local owner = next(owners) and owners[sdk.to_int64(args[3])]
    if not owner or owner.aim or not owner.active then
        return
    end

    local arg = owner.holder:call(api.em):get_field("ActionArgument")
    local id = arg:get_field("ID")
    local offset = id:get_field("_Category") == 0 and owner.offsets[id:get_field("_Index")]
    if offset then
        local first, second = arg:get_field("Destination"), arg:get_field("SecondDestination")

        owner.aim = {
            offset = offset,
            [0] = { dest = first, previous = position(first) },
            { dest = second, previous = position(second) },
        }
    end
end

-- 0x9a01ff7 ends every update that reached getTargetPointDir. The LastAlive branch at 0x9a007d2 has no aim.
local function notify(args)
    local owner = next(owners) and owners[sdk.to_int64(args[2])]
    local aim = owner and owner.aim
    if not aim then
        return
    end

    owner.aim = nil
    local row = aim[sdk.to_int64(args[3]) & 0xffffffff]
    local ok, accept, point = pcall(convert, owner, aim.offset, row.dest, row.previous)
    if ok and accept and point then
        row.dest:call(api.set, core.nullable_vec3(point))
        return
    end

    row.dest:call(api.set, core.nullable_vec3(row.previous))

    if not ok or accept ~= false then
        owner.services.ai.fail(owner, ok and (point or "Missing Araketa attack position") or accept)
    end

    return sdk.PreHookResult.SKIP_ORIGINAL
end

function destination.prepare()
    if installed then
        return true
    end

    for name in pairs(bindings) do
        assert(api[name], "Missing Araketa target binding " .. name)
    end

    core.shared_pre(bindings.direction[1], api.direction, direction)
    core.shared_pre(bindings.notify[1], api.notify, notify)
    installed = true
    return true
end

function destination.initialize(owner, row, state)
    local key = owner.holder:call(api.em):get_field("Target"):get_address()
    assert(installed and (not owners[key] or owners[key] == owner))
    local arg = assert(components.find(state.list, "app.EmCommonActionComponent.acActionArgumentSetting"))
    assert(arg:get_field("<PositionType>k__BackingField") == 1 and (row.argumentOffset == 9 or row.argumentOffset == 10))
    -- The base switch at 0x9a00ca0 passes the unmodified position for both beta offsets.
    arg:set_field("<OffsetType>k__BackingField", row.argumentOffset)
    assert(arg:get_field("<OffsetType>k__BackingField") == row.argumentOffset)
    owners[key], owner.offsetKey = owner, key
    owner.offsets = owner.offsets or {}
    owner.offsets[row.id] = row.argumentOffset
end

function destination.retire(owner)
    if owner.offsetKey and owners[owner.offsetKey] == owner then
        owners[owner.offsetKey] = nil
    end

    owner.offsetKey, owner.offsets, owner.aim = nil, nil, nil
end

return destination
