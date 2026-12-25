local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local refs = require("ascendance.enemy.refs")
local guard = {}
local active, installed
local patternType = "app.CameraMainAction.cWpGuardBlock.cSizePattern"

local forbidden = {
    [core.enum("app.WeaponDef.TYPE", "SHORT_SWORD")] = "ascendance.player.wp01",
    [core.enum("app.WeaponDef.TYPE", "GUN_LANCE")] = "ascendance.player.wp07",
    [core.enum("app.WeaponDef.TYPE", "CHARGE_AXE")] = "ascendance.player.wp09",
}

local bindings = {
    clash = { "app.cHunterStockDamage",
        "checkGuardReactionBlock(app.HitInfo, app.cAttackParamEm, app.HunterDef.GUARD_REACTION, app.cHunterDamageInfo)" },
    player = { "app.cHunterStockDamage", "get_Hunter()" },
    source = { "app.HitInfo", "getActualAttackOwner()" },
    object = { "via.Component", "get_GameObject()" },
    enter = { "app.CameraMainAction.cWpGuardBlock", "enter()" },
    hunter = { "app.cCameraActionBase", "get_Character()" },
    data = { "app.HunterCharacter", "get_HunterInfoHolder()" },
    catch = { "app.HunterCharacter.cHunterInfoHolder", "get_CatchEmInfo()" },
    resolve = { "app.HunterCharacter.cCatchEmInfo", "getValidEmInfo()" },
    context = { "app.cEnemyManageInfo", "get_Context()" },
    pattern = { "app.CameraMainAction.cWpGuardBlock.cSizePattern", ".ctor()" },
    value = { "app.CameraDef.GUARD_BLOCK_TYPE_Serializable", "get_Value()" },
    group = { "ace.user_data.CameraWorkData", "getCameraWorkGroup(System.Int32)" },
    find = { "ace.user_data.CameraWorkData", "findCameraWorkGroup(System.Guid)" },
    pack = { "app.user_data.EmCameraParamPackList", "getParam(System.Guid)" },
    weapon = { "app.cEmCameraParamPack", "get_WpActionParam()" },
}

local api = core.api(bindings)

local function key(guid)
    return string.pack("<I4I4I4I4", guid:read_dword(0) & 0xffffffff, guid:read_dword(4) & 0xffffffff,
        guid:read_dword(8) & 0xffffffff, guid:read_dword(12) & 0xffffffff)
end

-- 0x4b89d74 and 0x99e6314 resolve the catch key on this camera's hunter.
local function owned(s, action)
    if not s.live or s.retiring or s.unloading or not s.spec.playing() then
        return false
    end

    local hunter = action:call(api.hunter)
    local data = hunter and hunter:call(api.data)
    local catch = data and data:call(api.catch)
    local info = catch and catch:call(api.resolve)
    local holder = info and info:call(api.context)
    local row = holder and s.byHolder[holder:get_address()]
    return row and row.character and core.same(row.info, info) and core.same(row.holder, holder)
        and row.owns(row.character) and s.spec.owns(holder)
end

local function enter(t, args)
    local action = sdk.to_managed_object(args[2])
    if not owned(t.owner, action) then
        return
    end

    local id = sdk.to_int64(args[1])
    local frame = { t = t, id = id, action = action, previous = t.frames[id] }
    frame.original = refs.hold(assert(action:get_field("_SizePatterns")))
    thread.get_hook_storage().clash = frame
    t.frames[id] = frame
    t.depth = t.depth + 1
    action:set_field("_SizePatterns", t.patterns)
end

local function done(frame)
    local t = frame.t
    t.frames[frame.id] = frame.previous

    if core.same(frame.action:get_field("_SizePatterns"), t.patterns) then
        frame.action:set_field("_SizePatterns", frame.original)
    end

    refs.drop(frame.original)
    t.depth = t.depth - 1
end

local function leave(value)
    local frame = thread.get_hook_storage().clash
    if frame then
        core.guard("Araketa clash camera", done, frame)
    end

    return value
end

-- The two GUIDs are read only while cWpGuardBlock.enter calls findCameraWorkGroup at 0x4b89f2b.
local function selectWork(args)
    local t = active
    if not t or t.depth == 0 or not t.frames[sdk.to_int64(args[1])] then
        return
    end

    local guid = sdk.to_valuetype(args[3], "System.Guid")
    if guid and t.keys[key(guid)] then
        args[2] = sdk.to_ptr(t.work:get_address())
    end
end

-- Beta 0xc434bd checks attribute 98 after crediting the guard. The stock carriers lack that bit.
local function blocked(s, args)
    local p = core.player
    local name = p and forbidden[p.weapon]
    if not name or not s.live or s.retiring or s.unloading then
        return false
    end

    local wp = require(name)
    local host = wp.host
    if not host or host ~= wp.state or not host.entered or host.name ~= "cBoostAction"
        or not wp.ready or wp.player() ~= p or not s.spec.playing() then
        return false
    end

    local damage = sdk.to_managed_object(args[2])
    if not damage or not core.same(damage:call(api.player), p.hunter) then
        return false
    end

    local category, index = core.live_action(p.hunter)
    if category ~= host.category or index ~= host.index then
        return false
    end

    local hit = sdk.to_managed_object(args[3])
    local source = hit and hit:call(api.source)
    if source then
        for _, row in pairs(s.byHolder) do
            if row.character and row.owns(row.character) and s.spec.owns(row.holder)
                and core.same(source, row.character:call(api.object)) then
                return true
            end
        end
    end

    return false
end

function guard.install()
    if installed then
        return true
    end

    for name in pairs(bindings) do
        assert(api[name], "Missing clash camera binding " .. name)
    end

    sdk.hook(sdk.find_type_definition(bindings.clash[1]):get_method(api.clash), function(args)
        if active and core.guard("Araketa guard", blocked, active.owner, args) then
            thread.get_hook_storage().araketaGuard = true
        end
    end, function(value)

        return thread.get_hook_storage().araketaGuard and sdk.to_ptr(0) or value
    end)

    core.shared_pre(bindings.find[1], api.find, selectWork)

    sdk.hook(sdk.find_type_definition(bindings.enter[1]):get_method(api.enter), function(args)
        if active then
            core.guard("Araketa clash camera", enter, active, args)
        end
    end, leave)

    installed = true
    return true
end

local function populate(t, camera)
    local rows = camera:get_field("_Data"):get_field("_DataArray")
    assert(arrays.length(rows) == 1)
    local pack = arrays.entry(rows, 0)
    assert(core.same(pack, camera:call(api.pack, pack:get_field("_InstanceGuid"))), "Invalid Araketa camera")
    local kind = pack:call(api.weapon):get_field("_GuardBlockType")
    assert(kind:call(api.value) == 10388, "Unexpected Araketa clash type")

    -- The constructor at 0xb574689 assigns a shared default. Use the private pack's type object.
    local pattern = refs.hold(assert(sdk.create_instance(patternType, true)))
    t.pattern = pattern
    pattern:call(api.pattern)
    pattern:set_field("_Type", kind)
    assert(core.same(pattern:get_field("_Type"), kind))

    for i, name in ipairs({ "_LeftParamGuid", "_RightParamGuid" }) do
        local group = assert(t.work:call(api.group, i - 1))
        local guid = group:get_field("_Guid")
        local id = key(guid)
        assert(not t.keys[id] and core.same(t.work:call(api.find, guid), group), "Invalid clash camera pair")
        t.keys[id] = true
        pattern:set_field(name, guid)
        assert(key(pattern:get_field(name)) == id)
    end

    assert(not t.work:call(api.group, 2))
    t.patterns = refs.hold(assert(arrays.create(patternType, 1)))
    t.patterns:call("Set", 0, pattern)
    assert(core.same(arrays.entry(t.patterns, 0), pattern))
end

function guard.prepare(s, work, camera)
    guard.install()
    assert(not s.guard and work and camera, "Missing clash camera data")
    s.guard = { owner = s, work = work, frames = {}, depth = 0, keys = {} }
    populate(s.guard, camera)
    return true
end

function guard.activate(s)
    if active or not s.guard or not s.guard.patterns or not s.camera then
        return false
    end

    active = s.guard
    return true
end

function guard.owns(s)
    return active and active == s.guard
end

function guard.idle(s)
    return not s.guard or s.guard.depth == 0
end

function guard.deactivate(s)
    if not guard.idle(s) then
        return false
    end

    if active == s.guard then
        active = nil
    end

    return true
end

function guard.cleanup(s)
    if not guard.deactivate(s) then
        return false
    end

    local t = s.guard
    if t then
        if t.patterns then
            refs.drop(t.patterns)
            t.patterns = nil
        end

        if t.pattern then
            refs.drop(t.pattern)
            t.pattern = nil
        end

        s.guard = nil
    end

    return true
end

return guard
