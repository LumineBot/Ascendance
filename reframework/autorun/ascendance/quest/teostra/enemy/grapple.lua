local arrays = require("ascendance.enemy.arrays")
local core = require("ascendance.core")
local grapple = {}
local ready = core.enum("app.EnemyDef.DYNAMIC_MOTION_ID", "GRAPPLE_TARGET_READY")

local methods = {
    holder = { "app.EnemyAccessor", "get_ContextHolder()" },
    enemy = { "app.cEnemyContextHolder", "get_Em()" },
    character = { "app.cEnemyExtendBase", "get_Character()" },
    convert = { "app.cEnemyExtendBase", "convertMotionGroupSetIDListToMotionSetIDList(System.UInt64[])" },
    init = { "app.mcEnemyDynamicMotionPool.cMotionInfo", ".ctor(app.EnemyDef.DYNAMIC_MOTION_ID, System.UInt32[])" },
    set = { "app.cEmModuleGrapple", "set_TargetReadyLoadMotionInfo(app.mcEnemyDynamicMotionPool.cMotionInfo)" },
    get = { "app.cEmModuleGrapple", "get_TargetReadyLoadMotionInfo()" },
    others = { "app.cEnemyExtendBase", "setupGrappleOtherDynamicMotionInfo(app.cEmModuleGrapple)" },
}

local api = core.api(methods)

-- cEm0027_00Extend.setupGrappleDynamicMotionInfo 0xd0f9ed2.
local groups = {
    0x577ebe535391,
    0x32b2f60abc971,
    0x32c662e3de5e6,
    0x3289c875a7513,
    0x32ab50ad0127c,
    0x32f57e7c893cd,
    0x32561453b244b,
    0x32c29a9b7b5d5,
    0x32095b9ca7873,
    0x3228b67ed4bcb,
    0x3236b91e525eb,
    0x59a682363500,
    0x5b308efad5c0,
    0x32df144b2e35e,
    0x32fffea2a9db3,
    0x3297b8996e464,
    0x32f3271c91fb2,
}

local function configure(extension, module, refs)
    local ids = assert(arrays.create("System.UInt64", #groups)):add_ref()
    refs[1] = ids

    for i, group in ipairs(groups) do
        ids[i - 1] = group
        assert(arrays.value(ids, i - 1) == group, "Teostra grapple group mismatch")
    end

    local list = assert(extension:call(api.convert, ids)):add_ref()
    refs[2] = list
    -- getMotionSetIDListFromMotionGroupSetID_All requests both sides even for a shared motion.
    assert(arrays.length(list) == #groups * 2, "Missing Teostra grapple motion")
    local info = assert(sdk.create_instance("app.mcEnemyDynamicMotionPool.cMotionInfo", true)):add_ref()
    refs[3] = info
    info:call(api.init, ready, list)
    assert(info:get_field("Identifier") == ready and core.same(info:get_field("MotionSetIDList"), list))
    module:call(api.set, info)
    assert(core.same(module:call(api.get), info))
    return extension:call(api.others, module)
end

local function setup(b, args)
    local extension = b.active and b.active.actor
    if not extension or not b.allowed() or not core.same(extension, sdk.to_managed_object(args[2])) then
        return
    end

    assert(core.same(extension:get_field("_Accessor"), b.accessor) and core.same(b.accessor:call(api.holder), b.holder))
    assert(core.same(extension:call(api.character), b.character) and core.same(b.character:get_field("_Context"), b.holder))
    local module = assert(b.holder:call(api.enemy):get_field("Grapple"))
    local refs = {}
    local ok, result = pcall(configure, extension, module, refs)

    for i = #refs, 1, -1 do
        refs[i]:release()
    end

    assert(ok, result)
    thread.get_hook_storage().grapple = result
    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function result(_, original)
    local value = thread.get_hook_storage().grapple
    if value ~= nil then
        return sdk.to_ptr(value and 1 or 0)
    end

    return original
end

grapple.virtuals = {
    {
        method = { "app.cEnemyExtendBase", "setupGrappleDynamicMotionInfo()" },
        pre = setup,
        post = result,
    },
}

function grapple.install()
    for key, pair in pairs(methods) do
        assert(api[key], pair[2])
    end

    assert(ready == 2 and #groups == 17)
    return true
end

return grapple
