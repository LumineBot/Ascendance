local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local parts = {}
local pending = {}
local installed, actors, restrict
local actionType, groupType, integer
local groupName = "app.cEnemyApplyDamageEntity.<>c__DisplayClass66_0"
local bitset = "ace.Bitset`1<System.Int32>"

local display = {
    decide = { "app.cEnemyApplyDamageEntity",
        "decideActionType(ace.Bitset`1<System.Int32>, ace.Bitset`1<System.Int32>, ace.Bitset`1<System.Int32>, ace.Bitset`1<System.Int32>, ace.Bitset`1<System.Int32>, app.cEnemyApplyDamageEntity.cDecideActionArg_Ride, app.EnemyDef.Damage.GIMMICK_REACTION_TYPE)" },
    group = { "app.cEnemyApplyDamageEntity",
        "<decideActionType>g__checkCheckGroup|66_2(app.EnemyDef.Damage.ACTION_CHECK_GROUP, app.EnemyDef.Damage.ACTION_TYPE, System.Int32, ace.ACTION_ID, app.cEnemyApplyDamageEntity.<>c__DisplayClass66_0)" },
    lookup = { "app.cEnemyApplyDamageEntity", "tryGetDamageAction(app.EnemyDef.Damage.ACTION_TYPE, ace.ACTION_ID)" },
    context = { "app.cEnemyApplyDamageEntity", "get__Context()" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    attribute = { "app.cEnemyActionBase", "isAttr(app.EnemyDef.ACT_ATTR)" },
    test = { "ace.Bitset", "isOn(System.Int32)" },
    on = { "ace.Bitset", "on(System.Int32)" },
    init = { "ace.Bitset`1<System.Int32>", ".ctor(System.Int32)" },
}

local api = core.api(display)
local down = core.enum("app.EnemyDef.ACT_ATTR", "DOWN")
local fall = core.enum("app.EnemyDef.ACT_ATTR", "DAMAGE_FALL")
local broken = core.enum("app.EnemyDef.Damage.ACTION_CHECK_GROUP", "PARTS_BREAK")
local normal = core.enum("app.EnemyDef.Damage.ACTION_CHECK_GROUP", "PARTS")
local breakAction = core.enum("app.EnemyDef.Damage.ACTION_TYPE", "PARTS_BREAK_00")
local damageAction = core.enum("app.EnemyDef.Damage.ACTION_TYPE", "PARTS_GRP_00")
local regular = core.enum("app.EnemyDef.Damage.ACTION_PRIORITY_CATEGORY", "PARTS_BREAK")
local before = core.enum("app.EnemyDef.Damage.ACTION_PRIORITY_CATEGORY", "SCAR_POINT_DOWN")
local following = core.enum("app.EnemyDef.Damage.ACTION_PRIORITY_CATEGORY", "WEAK_ATTR_BOOST")

local function address(arg)
    return sdk.to_int64(arg) & 0x7fffffffffffffff
end

local function read(ptr)
    return sdk.to_valuetype(sdk.to_ptr(ptr), "System.Int32"):read_dword(0)
end

local function element(array, index)
    if array and index >= 0 and index < arrays.length(array) then
        return arrays.entry(array, index)
    end
end

local function knockdown(frame, id)
    local rows = frame.character:get_field("_EnemyActionArray")
    local list = element(rows, id:get_field("_Category"))
    local action = element(list, id:get_field("_Index"))
    return action and (action:call(api.attribute, down) or action:call(api.attribute, fall))
end

-- Base 0x6685d2a builds the bitsets on the stack. Read the first word without retaining the object.
local function mask(group, breaking)
    local bits = group:read_qword(breaking and 0x10 or 0x18)
    if bits == 0 then
        return 0
    end

    local count = read(bits + 0x18)
    if count == 0 or count > 16 then
        return 0
    end

    local words = sdk.to_valuetype(sdk.to_ptr(bits + 0x10), "System.UInt64"):read_qword(0)
    if words == 0 or read(words + 0x1c) ~= 1 then
        return 0
    end

    return read(words + 0x20) & ((1 << count) - 1), count
end

-- Beta 0x910238 and 0x911228 retain the first matching down or fall. Detachment wins either way.
local function preferred(frame, flags, count, breaking)
    if flags & (flags - 1) == 0 then
        return
    end

    local first, winner
    local base = breaking and breakAction or damageAction
    local rows = breaking and frame.em:get_field("Parts"):get_field("_BreakParts")
    local id = ValueType.new(actionType)

    for i = 0, count - 1 do
        if flags & (1 << i) ~= 0 and frame.source:call(api.lookup, base + i, id) then
            if breaking and assert(element(rows, i)):get_field("_IsDetachParts") then
                return
            end

            first = first or i

            if not winner and knockdown(frame, id) then
                if i == first then
                    return
                end

                winner = i
            end
        end
    end

    return winner
end

local function choose(frame, args, breaking)
    local field = breaking and "breakBit" or "dmgBit"
    local group = sdk.to_valuetype(sdk.to_ptr(address(args[7])), groupName)
    local flags, count = mask(group, breaking)
    if flags == 0 then
        return
    end

    local state = thread.get_hook_storage()

    if breaking then
        state.frame = frame
        state.kind, state.priority, state.action = address(args[4]), address(args[5]), address(args[6])
    end

    local pick = preferred(frame, flags, count, breaking)
    if pick then
        -- The base game selects the attacker using the winning part at 0x668ff67 and 0x668fe1c.
        local selected = assert(sdk.create_instance(bitset))
        selected:call(api.init, count)
        selected:call(api.on, pick)
        assert(selected:call(api.test, pick))

        local copy = ValueType.new(groupType)
        state.copy, state.field = copy, field
        copy:set_field(field, selected)
        assert(copy:get_field(field):get_address() == selected:get_address())
        args[7] = sdk.to_ptr(copy:get_address())
    end
end

local function group(args)
    if restrict then
        restrict(args)
    end

    local frame = next(pending) and pending[sdk.to_int64(args[2])]
    if frame and actors[frame.owner.ptr] == frame.owner then
        local category = sdk.to_int64(args[3]) & 0xffffffff
        if category == broken or category == normal then
            core.guard("monster damage parts", choose, frame, args, category == broken)
        end
    end
end

local function raise(state)
    if read(state.priority) ~= regular then
        return
    end

    local kind = read(state.kind)
    if kind >= breakAction and kind < breakAction + 16
        and knockdown(state.frame, sdk.to_valuetype(sdk.to_ptr(state.action), "ace.ACTION_ID")) then
        -- Beta 22 lies between base 19 and 20. On a tie the earlier group wins at 0x668d43b.
        sdk.set_native_field(sdk.to_ptr(state.priority), integer, "m_value", following)
        state.frame.raised = kind
    end
end

local function afterGroup(value)
    local state = thread.get_hook_storage()
    if state.copy then
        state.copy:set_field(state.field, nil)
    end

    local frame = state.frame
    if frame and actors[frame.owner.ptr] == frame.owner and sdk.to_int64(value) & 0xff ~= 0 then
        core.guard("monster break priority", raise, state)
    end

    return value
end

local function begin(args)
    local source = sdk.to_managed_object(args[3])
    local holder = source and source:call(api.context)
    local owner = holder and actors[holder:get_address()]
    local em = owner and owner.ranked and holder:call(api.em)
    if not em or em:get_address() ~= owner.em then
        return
    end

    local character = source:get_field("_Character")
    if not character then
        return
    end

    local key = source:get_address()

    local frame = {
        key = key, previous = pending[key], source = source, owner = owner,
        character = character, em = em, output = address(args[1]),
    }

    thread.get_hook_storage().decision = frame
    pending[key] = frame
end

local function decide(args)
    if actors and next(actors) then
        core.guard("monster damage selection", begin, args)
    end
end

local function finish(frame)
    local ptr = frame.output
    if read(ptr) == frame.raised and read(ptr + 4) == following then
        -- A running break rejects another break on equality at 0x668791e. Scar hits still interrupt it.
        sdk.set_native_field(sdk.to_ptr(ptr + 4), integer, "m_value", before)
    end
end

local function afterDecision(value)
    local frame = thread.get_hook_storage().decision
    if frame then
        pending[frame.key] = frame.previous

        if frame.raised and actors[frame.owner.ptr] == frame.owner and address(value) == frame.output then
            core.guard("monster damage priority", finish, frame)
        end
    end

    return value
end

function parts.install(holders, filter)
    assert(not actors or not holders or actors == holders)
    assert(not restrict or not filter or restrict == filter)
    actors, restrict = holders or actors, filter or restrict

    if installed then
        return true
    end

    for key in pairs(display) do
        assert(api[key], "Missing part reaction method " .. key)
    end

    local entity = sdk.find_type_definition("app.cEnemyApplyDamageEntity")
    actionType = sdk.find_type_definition("ace.ACTION_ID")
    groupType = sdk.find_type_definition("app.cEnemyApplyDamageEntity.<>c__DisplayClass66_0")
    integer = sdk.find_type_definition("System.Int32")
    assert(down and fall and broken and normal and breakAction and damageAction and regular and before and following == before + 1)
    assert(entity:get_field("_Character") and groupType:get_field("breakBit") and groupType:get_field("dmgBit"))
    assert(sdk.find_type_definition("app.EnemyCharacter"):get_field("_EnemyActionArray"))
    assert(sdk.find_type_definition("app.cEmModuleParts.cBreakParts"):get_field("_IsDetachParts"))
    assert(sdk.find_type_definition("app.cEmModuleParts"):get_field("_BreakParts"))
    assert(integer:get_field("m_value") and actionType:get_field("_Index"))
    assert(sdk.to_valuetype and sdk.set_native_field and thread.get_hook_storage)
    sdk.hook(entity:get_method(api.group), group, afterGroup)
    sdk.hook(entity:get_method(api.decide), decide, afterDecision)
    installed = true
    return true
end

return parts
