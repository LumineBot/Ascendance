local core = require("ascendance.core")
local probe = {}
local hash, comparer, number
local copies = {}

local methods = {
    hash = { "System.Object", "GetHashCode()" },
    check = { "System.Collections.Generic.ObjectEqualityComparer`1<System.Object>", "GetHashCode(System.Object)" },
}

local api = core.api(methods)

-- Virtual indexes from the base type database.
local indexes = {
    GetHashCode = 3,
    adjustAttackParam = 91,
    checkActionDictionaryExtendCondition = 136,
    checkArrowFlipFromDamageInfo = 96,
    convertMultiPartsDamage = 152,
    doAwake = 188,
    doDestroy = 190,
    doEnter = 15,
    doExit = 18,
    doLateUpdateEnd = 193,
    doOnBreak_Parts = 204,
    doStartBegin = 189,
    doUpdate = 16,
    doUpdateBegin = 191,
    doUpdateEnd = 192,
    enter = 4,
    fixShellShootingInfo = 47,
    getDirectionVector = 37,
    getFeelAdjustRate = 146,
    getGatherSquad = 12,
    getGrappleCombatResult = 144,
    getMultiPartsStockType = 148,
    getOverrideConstraintInfoIndex_Predator = 113,
    getOverwriteAITransitionOption = 48,
    getOverwriteNavSafePos = 174,
    getUniqueSubMotionSettings = 100,
    get_ArrivalAdjustTurnActionID = 6,
    get_BreakHeadIndex = 182,
    get_ContextUniqueType = 7,
    get_CutSceneEndActionID = 5,
    get_IdleActionNo = 4,
    isAcceptBrockFlyState = 203,
    isCanGrappleAttacker = 140,
    isCanGrappleReceiver = 141,
    isCompleteInterruptedUniqueBtable = 65,
    isEnableDamageAction = 54,
    isEnablePredatorReady = 135,
    isEnablePredatorTakeOut = 131,
    isEnablePredatorTarget = 133,
    isEnableWarpAtCog = 147,
    isEscape_Feel = 117,
    isEscape_Unique = 120,
    isFinishArrival = 29,
    isGatherLeadSquad = 77,
    isLimitPartsDamage = 50,
    isReceiveDetector = 102,
    isSafeVoxelLimit = 169,
    isSendFriendCall = 128,
    isStockDamage_FriendlyEm = 52,
    isStockDamage_Gm = 53,
    isTransitionInterruptUnique = 49,
    makeAvoidCircle = 43,
    onAddMember = 8,
    onCondition_Activate = 36,
    onCondition_End = 37,
    onEnterAIInterrupt = 23,
    onEnterAIState = 21,
    onEnterAction = 25,
    onExitAIInterrupt = 24,
    onExitAIState = 22,
    onExitAction = 26,
    onExtensionSetup = 12,
    onRemoveMember = 9,
    onVitalZero_MultiParts = 201,
    overideAttackableMax = 17,
    overrideCheckAttackStay = 15,
    setAttackAreaAdditionalBit = 173,
    setupGrappleDynamicMotionInfo = 145,
    setupMotionTrackManager = 99,
    update = 5,
    updateLeadGroup = 11,
    updateLeader = 10,
    updateTurnLoopPhase = 40,
    updateTurnStartPhase = 38,
}

function probe.available()
    if hash then
        return true
    end

    if not (api.hash and api.check and sdk.create_instance and sdk.hook_vtable and sdk.to_valuetype and sdk.set_native_field) then
        return false
    end

    number = sdk.find_type_definition("System.UInt64")
    if not number or not number:get_field("m_value") then
        return false
    end

    hash = sdk.find_type_definition(methods.hash[1]):get_method(api.hash)
    return hash ~= nil
end

local function pointer(value)
    assert(math.type(value) == "integer" and value > 0, "Missing enemy virtual address")
    return value
end

function probe.capture(host)
    local original = pointer(host:read_qword(0))
    assert(not copies[original], "Enemy instance already bound")
    return original
end

local function read(at)
    return pointer(sdk.to_valuetype(sdk.to_ptr(at), "System.UInt64"):read_qword(0))
end

local components = {
    ["ace.minicomponent.cUpdatableBase"] = { update = 10, lateUpdate = 11 },
    ["ace.minicomponent.cOrderedActionBase"] = { updateMain = 12 },
    ["app.cMotionTrackControllerBase"] = {
        onMotionTransitionSetuped = 11,
        onMotionTransitionBegin = 12,
        updateAfterMotionEnd = 13,
        updateMotionSequence = 15,
    },
}

local function add(slots, list)
    for _, row in pairs(list) do
        local method = row.method or row
        local layout = components[method[1]] or indexes
        local index = layout[method[2]:match("^[^(]+")]
        assert(index and not slots[index], "Unknown or duplicate virtual method " .. method[2])
        slots[index] = true
    end
end

-- Native calls such as 0x4c3f2e9 use the inline copy. REFramework redirects the table at -0x10.
local function connect(host, original, slots)
    local private = pointer(host:read_qword(0))
    assert(math.abs(original - private) >= 0x1000 and not copies[private], "Expected a private enemy instance")
    local old, new = read(original - 0x10), read(private - 0x10)
    assert(old ~= new and new ~= original + 0x40 and not copies[new] and math.abs(old - private) >= 0x1000,
        "Shared enemy virtual table")
    local code = sdk.to_int64(hash:get_function())
    assert(read(original + 0x58) == code and read(old + 0x18) == code, "Unexpected enemy virtual layout")

    local pending = {}

    for index in pairs(slots) do
        local offset = index * 8
        local target = private + 0x40 + offset
        local direct, hook = read(old + offset), read(new + offset)
        local current = read(target)
        assert(read(original + 0x40 + offset) == direct and hook ~= direct and (current == direct or current == hook),
            "Invalid enemy virtual slot " .. index)

        if current ~= hook then
            pending[target] = hook
        end
    end

    copies[private], copies[new] = true, true

    for address, value in pairs(pending) do
        sdk.set_native_field(sdk.to_ptr(address), number, "m_value", value)
        assert(read(address) == value, "Enemy virtual slot was not bound")
    end

    assert(host:read_qword(0) == private, "Enemy instance changed during binding")
end

-- The comparer at 0x6bf8790 calls slot 3 through the redirected table.
function probe.attach(host, original, list, extra)
    local address = host:get_address()
    local slots = { [indexes.GetHashCode] = true }
    add(slots, list)

    if extra then
        add(slots, extra)
    end

    local testing, called, ready

    sdk.hook_vtable(host, hash, function(args)
        if testing and sdk.to_int64(args[2]) == address then
            called = true
        end
    end, function(value)

        return value
    end)

    return function()
        if not ready then
            if not comparer then
                comparer = assert(sdk.create_instance(methods.check[1]), "Enemy virtual probe unavailable"):add_ref()
            end

            testing = true
            comparer:call(api.check, host)
            testing = false

            if called then
                connect(host, pointer(original), slots)
                ready = true
            end
        end

        return ready == true
    end
end

-- Gives another instance of the class the bound tables. The result takes them away again.
function probe.adopt(host, original, object)
    local private = pointer(host:read_qword(0))
    local at = sdk.to_ptr(object:get_address())
    assert(copies[private] and object:read_qword(0) == original, "Unexpected enemy instance")
    sdk.set_native_field(at, number, "m_value", private)
    assert(object:read_qword(0) == private, "Enemy instance was not bound")

    return function()
        if object:read_qword(0) == private then
            sdk.set_native_field(at, number, "m_value", original)
        end
    end
end

return probe
