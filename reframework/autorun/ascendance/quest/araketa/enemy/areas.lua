local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local refs = require("ascendance.enemy.refs")
local probe = require("ascendance.enemy.probe")
local areas = {}
local owners, actors, results, clocks = {}, {}, {}, {}
local method = {}
local installed, capsule

local bindings = {
    detector = { "app.EnemyCharacter", "get_AttackAreaDetctor()" },
    controller = { "app.CharacterBase", "get_BaseActionController()" },
    currentId = { "ace.cActionController", "get_CurrentActionID()" },
    capture = { "app.EnemyCharacter", "get_ActionCapture()" },
    axis = { "app.cCharacterActionCapture", "get_AxisZ()" },
    pos = { "app.CharacterBase", "get_Pos()" },
    rot = { "app.CharacterBase", "get_Rot()" },
    front = { "app.CharacterBase", "get_AxisZ()" },
    live = { "via.Component", "get_GameObject()" },
    actionSpeed = { "app.EnemyCharacter", "get_MotionSpeed_Action()" },
    coreSpeed = { "app.EnemyCharacter", "get_MotionSpeed_CoreState()" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    index = { "app.cEnemyContext", "get_SystemIndex()" },
    destination = { "app.cCharacterActionDestination", "get_Position()" },
    yaw = { "via.MathEx", "diffYaw(via.vec3, via.vec3)" },
    pitch = { "via.MathEx", "diffPitch(via.vec3, via.vec3)" },
    wrap = { "via.MathEx", "normalizeRad(System.Single)" },
    direction = { "ace.AceUtil", "calcDir4Rad_FBLR(System.Single, System.Single, System.Single)" },
    scene = { "via.SceneManager", "get_CurrentScene()" },
    scale = { "via.Scene", "get_TimeScale()" },
    elapsed = { "via.Application", "get_ElapsedSecond()" },
    delta = { "via.Application", "get_DeltaTime()" },
    frame = { "via.Application", "get_FrameCount()" },
    enter = { "app.mcEnemyAttackAreaDetector", "evActionEnter(ace.ACTION_ID)" },
    init = { "ace.minicomponent.cOrderedActionBase", ".ctor()" },
    tick = { "ace.minicomponent.cOrderedActionBase", "updateMain()" },
    activate = { "ace.minicomponent.cOrderedActionBase", "activate()" },
    append = { "ace.minicomponent.cMiniComponentContainerBase`1<ace.minicomponent.cOrderedActionBase>",
        "addMiniComponentBase(via.GameObject, ace.minicomponent.cOrderedActionBase)" },
    detach = { "ace.minicomponent.cMiniComponentContainerBase`1<ace.minicomponent.cOrderedActionBase>",
        "removeMiniComponentBase(ace.minicomponent.cOrderedActionBase)" },
    component = { "ace.minicomponent.cMiniComponentContainer_OrderedBase", "getMiniComponentBase(System.Int32)" },
    refresh = { "app.EmMotionTrackController.cTargetPosRefresh", "doTriggered(System.Int32)" },
    pack = { "app.mcEnemyAttackAreaDetector", "getAttackAreaDataPack(ace.ACTION_ID)" },
    areas = { "app.mcEnemyAttackAreaDetector", "getAttackAreaDataList(ace.ACTION_ID, app.AttackAreaDataPack.COPY_OPTION)" },
    current = { "app.mcEnemyAttackAreaDetector", "getCurrentAttackAreaResult(app.CharacterBase, System.Nullable`1<System.Single>, System.Nullable`1<System.Single>, System.Nullable`1<via.vec3>)" },
    list = { "app.AttackAreaDataList", ".ctor()" },
    originals = { "app.AttackAreaDataList", "copyAtkAreaOriginal(app.AttackAreaDataList)" },
    merged = { "app.AttackAreaDataList", "copyAtkAreaMerged(app.AttackAreaDataList)" },
    root = { "app.RootMoveData", "copy(app.RootMoveData)" },
    reset = { "app.RootMoveData", "reset(System.Single)" },
    count = { "System.Collections.Generic.List`1<app.AttackAreaData>", "get_Count()" },
    item = { "System.Collections.Generic.List`1<app.AttackAreaData>", "get_Item(System.Int32)" },
    samples = { "System.Collections.Generic.List`1<via.vec3>", "get_Count()" },
    point = { "System.Collections.Generic.List`1<via.vec3>", "get_Item(System.Int32)" },
    rotation = { "System.Collections.Generic.List`1<via.Quaternion>", "get_Item(System.Int32)" },
    setPoint = { "System.Collections.Generic.List`1<via.vec3>", "set_Item(System.Int32, via.vec3)" },
    setRotation = { "System.Collections.Generic.List`1<via.Quaternion>", "set_Item(System.Int32, via.Quaternion)" },
    update = { "app.AttackAreaResult", "update()" },
    target = { "app.AttackAreaResult", "get_TargetCharacter()" },
    source = { "app.AttackAreaResult", "get_EmSystemIndex()" },
    keep = { "app.AttackAreaResult", "get_KeepActionID()" },
    height = { "app.AttackAreaResult", "get_TargeCapsuletHeight()" },
    radius = { "app.AttackAreaResult", "get_TargetCapsuleRadius()" },
    offset = { "app.AttackAreaResult", "get_TargetCapsuleOffset()" },
    rootData = { "app.AttackAreaResult", "get_RootMove()" },
    mergedData = { "app.AttackAreaResult", "get_MergedAreaData()" },
    setResult = { "app.AttackAreaResult", "set_ResultType(app.AttackAreaResult.RESULT_TYPE)" },
    detected = { "app.AttackAreaResult", "get_DetectedDataList()" },
    resultCount = { "System.Collections.Generic.List`1<app.AttackAreaResult.DetectedData>", "get_Count()" },
    resultItem = { "System.Collections.Generic.List`1<app.AttackAreaResult.DetectedData>", "get_Item(System.Int32)" },
    clear = { "System.Collections.Generic.List`1<app.AttackAreaResult.DetectedData>", "Clear()" },
    add = { "System.Collections.Generic.List`1<app.AttackAreaResult.DetectedData>", "Add(app.AttackAreaResult.DetectedData)" },
    copy = { "app.AttackAreaData", "copy(app.AttackAreaData)" },
    begin = { "app.AttackAreaResult.DetectedData", "initData(app.EnemyCharacter, app.AttackAreaData, System.Single, via.Capsule, app.cEnemyStockAttackHit)" },
    startTime = { "app.AttackAreaResult.DetectedData", "set_HitStartRemainFrame(System.Single)" },
    endTime = { "app.AttackAreaResult.DetectedData", "set_HitEndRemainFrame(System.Single)" },
    check = { "app.AttackAreaResult.DetectedData", "update(System.Single, via.Capsule)" },
    status = { "app.AttackAreaResult.DetectedData", "get_ResultType()" },
}

local api = core.api(bindings)
local order = core.enum("app.EnemyDef.MINI_COMPONENT_CHARA_LATE_UPDATE_BEGIN", "MAX")
local mirror, continuous, update, offset, expand, hold = 2, 4, 64, 256, 512, 1024
local flags = {}

-- AttackAreaParam.OptionBit by ActionGuid. Four remaining GUIDs have no action.
for bit, ids in pairs({
    [0] = { 97, 148, 160, 161, 169, 250, 253 },
    [2] = { 149, 167, 174 },
    [64] = { 152, 153, 172, 173, 177, 178, 179, 180, 181, 184, 185, 186, 187, 188 },
    [66] = { 150, 151, 163, 164, 165, 166, 170, 171 },
    [832] = { 139, 140, 141, 142, 144, 145, 146, 147 },
    [1856] = { 155, 156, 157, 158 },
}) do

    for _, id in ipairs(ids) do
        flags[id] = bit
    end
end

local function multiply(a, b)
    return Quaternion.new(
        a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z,
        a.w * b.x + a.x * b.w + a.y * b.z - a.z * b.y,
        a.w * b.y + a.y * b.w + a.z * b.x - a.x * b.z,
        a.w * b.z + a.z * b.w + a.x * b.y - a.y * b.x)
end

local function rotate(q, x, y, z)
    local i = 2 * (q.y * z - q.z * y)
    local j = 2 * (q.z * x - q.x * z)
    local k = 2 * (q.x * y - q.y * x)
    return x + q.w * i + q.y * k - q.z * j, y + q.w * j + q.z * i - q.x * k, z + q.w * k + q.x * j - q.y * i
end

local function world(p, q, v, sign)
    local x, y, z = rotate(q, v.x * sign, v.y, v.z)
    return Vector3f.new(p.x + x, p.y + y, p.z + z)
end

local function destination(row)
    local arg = row.holder:call(api.em):get_field("ActionArgument")
    local point = arg:get_field("Destination"):call(api.destination)
    if point:get_field("_HasValue") then
        local v = point:get_field("_Value")
        return Vector3f.new(v.x, v.y, v.z)
    end
end

local function capture(row)
    local actor = row.character
    local saved = arrays.entry(actor:call(api.capture), 0)
    if saved then
        return saved:get_field("Pos"), saved:get_field("Rot"), saved:call(api.axis)
    end

    return actor:call(api.pos), actor:call(api.rot), actor:call(api.front)
end

local angle = { [0] = 0, math.pi, math.pi / 2, math.pi * 1.5 }

-- Beta 0x147b50 and 0x148b30. Wall and ceiling attacks lock pitch.
local function posture(origin, rot, axis, target, dir, option)
    local x, y, z = rotate(rot, 0, 1, 0)
    local ceiling = -y >= math.cos(0.001) * math.sqrt(x * x + y * y + z * z)
    local wall = math.abs(y) <= 0.001
    if wall then
        axis = Vector3f.new(x, y, z)
    end

    local v = Vector3f.new(target.x - origin.x, target.y - origin.y, target.z - origin.z)
    local yaw = method.yaw:call(nil, axis, v)
    dir = dir or method.direction:call(nil, yaw, math.pi / 3, math.pi * 2 / 3)
    yaw = yaw - angle[dir]
    local pitch = (wall or ceiling) and 0 or method.pitch:call(nil, axis, v)
    local half = math.max(-math.pi / 4, math.min(math.pi / 4, pitch)) / 2
    local norm = math.sqrt(v.x * v.x + v.z * v.z)
    local s = math.sin(half) / (norm < 2 ^ -23 and 1 or norm)
    local turn = Quaternion.new(math.cos(yaw / 2), 0, math.sin(yaw / 2), 0)
    local tilt = Quaternion.new(math.cos(half), v.z * s, 0, -v.x * s)
    local flip = option & mirror ~= 0 and (dir == 0 and yaw < 0 or dir == 1 and method.wrap:call(nil, yaw) >= 0)
    local length = math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z)
    return dir, multiply(tilt, multiply(turn, rot)), flip and -1 or 1, length
end

-- 0x149190 reflects both sides of the local OBB matrix before rotating the three basis vectors.
local function orient(data, origin, rotation, sign)
    local box = data:get_field("Obb")

    for i = 0, 32, 16 do
        local scale = i == 0 and sign or 1
        local x, y, z = rotate(rotation, box:read_float(i) * sign * scale, box:read_float(i + 4) * scale, box:read_float(i + 8) * scale)
        box:write_float(i, x)
        box:write_float(i + 4, y)
        box:write_float(i + 8, z)
    end

    local v = data:get_field("OffsetLen")
    local pos = world(origin, rotation, v, sign)

    if sign < 0 then
        data:set_field("OffsetLen", Vector3f.new(-v.x, v.y, v.z))
    end

    box:write_float(48, pos.x)
    box:write_float(52, pos.y)
    box:write_float(56, pos.z)
    box:write_float(60, 1)
    data:set_field("Obb", box)
end

local function sample(points, count, frame, interval)
    local index = math.min(count - 1, math.floor(math.max(0, frame) / interval))
    local a = points:call(api.point, index)

    if index == count - 1 then
        return a
    end

    local t = frame / interval - index
    local b = points:call(api.point, index + 1)
    return Vector3f.new(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t)
end

-- 0x149a30 takes the farthest horizontal displacement from sample zero, preferring the last tie.
local function expandMove(points, n, length)
    local first = points:call(api.point, 0)
    local dx, dz, far = 0, 0, 0

    for i = 1, n - 1 do
        local p = points:call(api.point, i)
        local x, z = p.x - first.x, p.z - first.z
        local size = x * x + z * z
        if size >= far then
            dx, dz, far = x, z, size
        end
    end

    far = math.sqrt(far)
    if far <= 0.001 or length <= 0.001 then
        return
    end

    local k = length / far

    for i = 0, n - 1 do
        local p = points:call(api.point, i)
        if p.x * dx + p.z * dz > 0 then
            points:call(api.setPoint, i, Vector3f.new(p.x * k, p.y, p.z * k))
        end
    end
end

local function copyRoot(out, source)
    out:call(api.reset, source:get_field("_Interval"))
    out:call(api.root, source)
end

local function transformRoot(root, origin, q, sign, length, option)
    local pos, rot = root:get_field("_PosList"), root:get_field("_RotList")
    local count = pos:call(api.samples)

    if option & expand ~= 0 then
        expandMove(pos, count, length)
    end

    for i = 0, count - 1 do
        local v, r = pos:call(api.point, i), rot:call(api.rotation, i)

        if sign < 0 then
            r = Quaternion.new(r.w, r.x, -r.y, -r.z)
        end

        pos:call(api.setPoint, i, world(origin, q, v, sign))
        rot:call(api.setRotation, i, multiply(r, q))
    end
end

local function predict(slot, id, mode, out, fixed)
    local option = slot.flags[id]
    local pack = assert(slot.detector:call(api.pack, core.action_id(0, id)))
    local data = pack:get_field("DataPack")
    assert(arrays.length(data) == 4 and pack:get_field("ObbRotateType") == 0, "Araketa prediction layout changed")
    local p, r, axis = capture(slot.row)
    local target = destination(slot.row) or Vector3f.new(p.x + axis.x, p.y + axis.y, p.z + axis.z)
    local dir, q, sign, length = posture(p, r, axis, target, fixed, option)
    local source = arrays.entry(data, dir)
    local root = source:get_field("_RootMove")

    if mode & 4 ~= 0 then
        local dst = out:get_field("_RootMove")
        copyRoot(dst, root)
        local move, flip, distance = q, sign, length
        local start = slot.start
        if option & hold ~= 0 and start
            and (math.abs(target.x - start.x) > 1 or math.abs(target.y - start.y) > 1 or math.abs(target.z - start.z) > 1) then
            local ignored
            ignored, move, flip, distance = posture(p, r, axis, start, fixed, option)
        end

        transformRoot(dst, p, move, flip, distance, option)
        root = dst
    end

    -- 0x1463ac shifts XZ to the first strike before selecting the final direction.
    if option & offset ~= 0 and mode & 3 ~= 0 then
        local points = root:get_field("_PosList")
        local frame = source:get_field("_MergedData"):get_field("AttackStartFrame")
        local hit = sample(points, points:call(api.samples), frame, root:get_field("_Interval"))

        if mode & 4 == 0 then
            hit = world(p, q, hit, sign)
        end

        p = Vector3f.new(hit.x, p.y, hit.z)
        dir, q, sign = posture(p, r, axis, target, fixed, option)
        source = arrays.entry(data, dir)
    end

    if mode & 1 ~= 0 then
        out:call(api.originals, source)
        local list = out:get_field("_DataList")
        for i = 0, list:call(api.count) - 1 do
            orient(list:call(api.item, i), p, q, sign)
        end
    end

    if mode & 2 ~= 0 then
        out:call(api.merged, source)
        orient(out:get_field("_MergedData"), p, q, sign)
    end

    return dir
end

local function targetCapsule(result, target, plain)
    local pos = target:call(api.pos)
    local top = Vector3f.new(pos.x, pos.y + result:call(api.height), pos.z)

    if not plain then
        local q = target:call(api.rot)
        local v = result:call(api.offset)
        pos, top = world(pos, q, v, 1), world(top, q, v, 1)
    end

    local value = ValueType.new(capsule)
    value:set_field("p0", pos)
    value:set_field("p1", top)
    value:set_field("r", result:call(api.radius))
    return value
end

local function motionSpeed(slot)
    local actor = slot.row.character
    return actor:call(api.actionSpeed) * actor:call(api.coreSpeed)
end

local function addHit(hit, hits, slot, source, body, dummy)
    hit:call(api.begin, slot.row.character, source, slot.time * 60, body, dummy)
    hits:call(api.add, hit)
    return hit:call(api.status)
end

local function refreshResult(slot, record, result, target)
    local out = slot.scratch
    predict(slot, record.id, 7, out, record.dir)
    local list = out:get_field("_DataList")
    local hits = result:call(api.detected)
    local body = targetCapsule(result, target, true)
    local dummy = slot.detector:get_field("_DummyStockAttackHit")
    local status = 0
    hits:call(api.clear)

    for i = 0, list:call(api.count) - 1 do
        local source = list:call(api.item, i)
        local hit = assert(sdk.create_instance("app.AttackAreaResult.DetectedData")):add_ref()
        local ok, value = pcall(addHit, hit, hits, slot, source, body, dummy)
        hit:release()
        assert(ok, value)
        status = math.max(status, value)
    end

    result:call(api.mergedData):call(api.copy, out:get_field("_MergedData"))

    if slot.flags[record.id] & hold == 0 then
        copyRoot(result:call(api.rootData), out:get_field("_RootMove"))
    end

    return status
end

local function action(key)
    return key:get_field("_Category") == 0 and key:get_field("_Index")
end

local function forget(key)
    local record = results[key]
    if record then
        record.slot.results[key] = nil
        results[key] = nil
    end
end

local function remember(slot, query, result)
    if not result then
        return
    end

    local key = result:get_address()
    forget(key)
    local target = result:call(api.target)
    if not target or not query.list or result:call(api.source) ~= slot.index or action(result:call(api.keep)) ~= query.id then
        return
    end

    local hits = result:call(api.detected)
    local data = query.list:get_field("_DataList")
    if hits:call(api.resultCount) ~= data:call(api.count) then
        return
    end

    local body = targetCapsule(result, target)
    local status = 0

    for i = 0, hits:call(api.resultCount) - 1 do
        local hit = hits:call(api.resultItem, i)
        local row = data:call(api.item, i)
        hit:call(api.startTime, row:get_field("AttackStartFrame") - slot.time * 60)
        hit:call(api.endTime, row:get_field("AttackEndFrame") - slot.time * 60)
        status = math.max(status, hit:call(api.check, 0, body))
    end

    result:call(api.setResult, status)

    if status ~= 0 then
        results[key] = {
            slot = slot,
            id = query.id,
            dir = query.dir,
            target = target:get_address(),
            continuous = slot.flags[query.id] & continuous ~= 0,
        }

        slot.results[key] = true
    end
end

local function tick(slot, record, result)
    local target = result:call(api.target)
    if not target or target:get_address() ~= record.target or not target:call(api.live)
        or result:call(api.source) ~= slot.index or action(result:call(api.keep)) ~= record.id then
        return
    end

    local controller = slot.row.character:call(api.controller)

    -- Beta 0x34fd97 lets a shell prediction outlive the firing action.
    if not controller or not record.continuous and action(controller:call(api.currentId)) ~= record.id then
        return
    end

    local status = 0

    if slot.flags[record.id] & update ~= 0 and slot.trigger and (method.frame:call(nil) - slot.trigger) & 0xffffffff < 2 then
        status = refreshResult(slot, record, result, target)
    end

    local dt = method.delta:call(nil) * method.scene:call(nil):call(api.scale) * motionSpeed(slot)
    local hits = result:call(api.detected)
    local body = targetCapsule(result, target)

    for i = 0, hits:call(api.resultCount) - 1 do
        status = math.max(status, hits:call(api.resultItem, i):call(api.check, dt, body))
    end

    result:call(api.setResult, status)

    if status == 0 then
        forget(result:get_address())
    end

    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function drop(slot, entering)
    for key in pairs(slot.results) do
        if not entering or not results[key].continuous then
            forget(key)
        end
    end
end

local function onEnter(slot, key)
    drop(slot, true)
    slot.id = action(sdk.to_valuetype(key, "ace.ACTION_ID"))
    slot.time = 0
    slot.start = slot.flags[slot.id] and destination(slot.row) or nil

    if slot.flags[slot.id] then
        slot.clock.host:call(api.activate)
    end
end

local function advance(slot)
    local speed = motionSpeed(slot)
    slot.time = slot.time + method.elapsed:call(nil) / (speed == 0 and 1 or speed)
end

local function active(slot)
    local row = slot.row
    return owners[slot.key] == slot and row.owns(row.character)
        and core.same(row.character:call(api.detector), slot.detector) and (not row.areaActive or row.areaActive())
end

local function guarded(slot, fn, ...)
    if not slot or not active(slot) then
        return
    end

    local ok, value = pcall(fn, slot, ...)
    if not ok then
        local row = slot.row
        local fail = row.failArea or row.services.ai.fail
        fail(row, value)
        return
    end

    return value
end

local function entered(args)
    guarded(owners[sdk.to_int64(args[2])], onEnter, args[3])
end

-- Runs in the detector's container after ATTACK_AREA_DETECTOR (8). State 2 is an update that returned false (0x6227007).
local function tock(clock)
    local slot = clock.slot
    if not slot or not slot.flags[slot.id] then
        return sdk.to_ptr(1)
    end

    local detector = slot.detector
    if detector:get_field("_UpdateState") == 2
        and detector:get_field("_UpdateIntervalCount") >= detector:get_field("_UpdateInterval") then
        guarded(slot, advance)
    end

    return sdk.to_ptr(0)
end

local function prime()
    assert(order and probe.available(), "Araketa attack area clock unavailable")

    -- Three squad members and Nerscylla.
    for i = #clocks + 1, 4 do
        local host = assert(sdk.create_instance(bindings.tick[1], true)):add_ref()
        local clock = { host = host }
        local original = probe.capture(host)
        sdk.hook_vtable(host, method.tick, function() end, function() return tock(clock) end)
        clock.ready = probe.attach(host, original, { bindings.tick })
        clocks[i] = clock
    end
end

local function detach(slot)
    local clock = slot.clock
    local host, container = clock.host, clock.container
    if not host:get_field("_IsDestroy") and core.same(container:call(api.component, order), host) then
        method.detach:call(container, host)
    end

    host:set_field("_Owner", nil)
    host:set_field("_UpdateState", 0)
    refs.drop(container)
    clock.slot, clock.container, slot.clock = nil, nil, nil
end

local function attach(slot)
    local container = assert(slot.row.character:get_field("_MiniCompUpdater_LateUpdateBegin"))
    assert(not container:call(api.component, order), "Attack area clock in use")

    for _, clock in ipairs(clocks) do
        if not clock.slot and clock.ready() then
            local host = clock.host
            host:call(api.init)
            host:set_field("_IsDestroy", false)
            host:set_field("_IsRemove", false)
            host:set_field("_Order", order)
            clock.slot, clock.container, slot.clock = slot, refs.hold(container), clock
            method.append:call(container, assert(slot.row.character:call(api.live)), host)
            assert(core.same(container:call(api.component, order), host), "Missing attack area clock")
            return
        end
    end

    error("Attack area clocks unavailable")
end

local function beforeRefresh(args)
    if not next(actors) then
        return
    end

    local actor = sdk.to_managed_object(args[2]):get_field("_Character")
    local slot = actor and actors[actor:get_address()]
    if slot and slot.flags[slot.id] and active(slot) then
        thread.get_hook_storage().slot = slot
    end
end

local function afterRefresh(value)
    local slot = thread.get_hook_storage().slot
    if slot and active(slot) and slot.detector:get_field("_IsOnTargetPosRefresh") then
        -- 0xc1ace0 writes the trigger frame. This pack uses only IMMEDIATE entries.
        slot.trigger = method.frame:call(nil)
        slot.detector:set_field("_IsOnTargetPosRefresh", false)
    end

    return value
end

local function beforeCurrent(args)
    local slot = owners[sdk.to_int64(args[2])]
    if slot and slot.flags[slot.id] and active(slot) then
        local key = sdk.to_int64(args[1])
        local storage = thread.get_hook_storage()
        storage.slot, storage.key, storage.previous = slot, key, slot.calls[key]
        slot.calls[key] = { id = slot.id }
    end
end

local function afterCurrent(value)
    local storage = thread.get_hook_storage()
    local slot, key = storage.slot, storage.key
    if slot then
        local query = slot.calls[key]
        slot.calls[key] = storage.previous

        if query and query.id == slot.id then
            guarded(slot, remember, query, sdk.to_managed_object(value))
        end
    end

    return value
end

local function beforeList(args)
    local slot = owners[sdk.to_int64(args[2])]
    if not slot then
        return
    end

    local id = action(sdk.to_valuetype(args[3], "ace.ACTION_ID"))
    if slot.flags[id] then
        local storage = thread.get_hook_storage()
        local mode = sdk.to_int64(args[4]) & 0xffffffff
        storage.slot, storage.id, storage.mode = slot, id, mode == 0 and 7 or mode
        storage.query = slot.calls[sdk.to_int64(args[1])]
    end
end

local function afterList(value)
    local storage = thread.get_hook_storage()
    if storage.slot then
        local out = sdk.to_managed_object(value)
        if out then
            local dir = guarded(storage.slot, predict, storage.id, storage.mode, out)
            local query = storage.query
            if dir and query and query.id == storage.id then
                query.dir, query.list = dir, out
            end
        end
    end

    return value
end

local function beforeUpdate(args)
    local key = sdk.to_int64(args[2])
    local record = results[key]
    if record then
        if record.continuous or record.id == record.slot.id then
            local handled = guarded(record.slot, tick, record, sdk.to_managed_object(args[2]))
            if handled then
                return handled
            end
        end

        if results[key] == record then
            forget(key)
        end
    end
end

function areas.prepare()
    if installed then
        return true
    end

    for name, pair in pairs(bindings) do
        local ty = sdk.find_type_definition(pair[1])
        method[name] = assert(api[name] and ty and ty:get_method(api[name]), "Missing Araketa attack area method " .. name)
    end

    capsule = assert(sdk.find_type_definition("via.Capsule"))
    assert(sdk.to_valuetype and thread.get_hook_storage and sdk.create_instance)
    prime()
    core.shared_pre(bindings.enter[1], api.enter, entered)
    core.shared_pre(bindings.update[1], api.update, beforeUpdate)
    sdk.hook(method.refresh, beforeRefresh, afterRefresh)
    sdk.hook(method.current, beforeCurrent, afterCurrent)
    sdk.hook(method.areas, beforeList, afterList)
    installed = true
    return true
end

function areas.ready()
    for _, clock in ipairs(clocks) do
        if not clock.ready() then
            return false
        end
    end

    return installed == true
end

function areas.bind(row)
    local actor = row.character
    local detector = installed and actor and row.owns(actor) and actor:call(api.detector)
    local key = detector and detector:get_address()
    if not key or owners[key] or actors[actor:get_address()] then
        return nil, "Araketa attack area detector unavailable"
    end

    local index = row.holder:call(api.em):call(api.index)
    local scratch = assert(sdk.create_instance("app.AttackAreaDataList", true)):add_ref()
    local ok, why = pcall(scratch.call, scratch, api.list)
    if not ok then
        scratch:release()
        return nil, why
    end

    local slot = {
        row = row,
        flags = row.areaFlags or flags,
        key = key,
        detector = detector,
        index = index,
        scratch = scratch,
        time = 0,
        calls = {},
        results = {},
    }

    ok, why = pcall(attach, slot)
    if not ok then
        if slot.clock then
            detach(slot)
        end

        scratch:release()
        return nil, why
    end

    owners[key], actors[actor:get_address()] = slot, slot
    return true
end

function areas.unbind(row)
    local key = row.character and row.character:get_address()
    local slot = actors[key]
    if slot and slot.row == row then
        drop(slot)
        detach(slot)
        slot.scratch:release()
        owners[slot.key], actors[key] = nil, nil
    end
end

return areas
