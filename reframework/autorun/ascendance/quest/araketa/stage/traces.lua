local core = require("ascendance.core")
local refs = require("ascendance.enemy.refs")
local effects = require("ascendance.quest.araketa.enemy.tracks_fx")
local traces = {}

local bindings = {
    count = { "app.user_data.GimmickList", "get_DataCount()" },
    entry = { "app.user_data.GimmickList", "getData(System.Int32)" },
    prefab = { "app.user_data.GimmickList.cData", "get_Prefab()" },
    range = { "app.user_data.GimmickList.cData", "get_InstantiateRange()" },
    low = { "app.user_data.GimmickList.cData", "get_InstantiateRangeLowMode()" },
    option = { "app.OptionUtil", "getOptionValue(app.Option.ID)" },
    path = { "via.Prefab", "get_Path()" },
    standby = { "via.Prefab", "set_Standby(System.Boolean)" },
    ready = { "via.Prefab", "get_Ready()" },
    instantiate = { "via.Prefab", "instantiate(via.vec3, via.Quaternion, via.Folder)" },
    folder = { "app.AppInstantiateManager", "getSubFolder(app.SceneDef.INSTANTIATE_LAYER, app.SceneDef.INSTANTIATE_FOLDER)" },
    live = { "via.GameObject", "get_Valid()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    started = { "via.Behavior", "get_Started()" },
    remove = { "via.GameObject", "destroy(via.GameObject)" },
    drag = { "app.user_data.GimmickMcParamGroundForceBroken", "get_DragSpeed()" },
    immediate = { "app.user_data.GimmickMcParamGroundForceBroken", "get_IsImmediateBreakInQickSand()" },
    ground = { "app.mcGimmickGroundForceBroken", ".ctor()" },
    owner = { "ace.minicomponent.cMiniComponent", "setOwner(via.GameObject)" },
    initialize = { "ace.mcGimmickBase", "initialize(via.GameObject, ace.user_data.GimmickMcParam)" },
    param = { "ace.mcGimmickBase", "get_Param()" },
    voxel = { "app.mcGimmickGroundForceBroken", "get_VoxelCache()" },
    terrain = { "app.mcGimmickGroundForceBroken", "updateChangeGround()" },
    ride = { "app.mcGimmickGroundForceBroken", "isRideOnBrokenGimmick(app.GimmickDef.ID, System.Int32)" },
    changed = { "app.GimmickBaseApp",
        "notifyGroundChangeForEnemy(System.Collections.Generic.List`1<app.cEnemyManageInfo>, app.game_message.cGmGroundChange)" },
    id = { "app.GimmickBaseApp", "get_ID()" },
    unique = { "app.GimmickBaseApp", "get_UniqueIndex()" },
    common = { "app.GimmickBaseApp", "get_CommonParam()" },
    radius = { "app.user_data.GimmickCommonParam", "get_DistToSendGroundChangeMsg()" },
    distance = { "via.MathEx", "distanceSq(via.vec3, via.vec3)" },
    dispose = { "ace.minicomponent.cMiniComponent", "destroy()" },
    ctor = { "app.cEffectController", ".ctor(via.GameObject)" },
    loop = { "app.cEffectController",
        "playEffectLoop(app.EffectID_Common.ID, System.UInt64, via.GameObject, app.cEffectOverwriteParams)" },
    stop = { "app.cEffectController", "preDestroy()" },
    destroy = { "app.cEffectController", "destroy()" },
    environment = { "app.GimmickManager", "get_EnvironmentSetManager()" },
    due = { "app.cGimmickEnvironmentSetManager", "isEnableUpdateCount(System.Int32)" },
    system = { "app.cEnemyContext", "get_SystemIndex()" },
    find = { "app.EnemyManager", "findEnemy_SystemIndex(System.Int32)" },
    reserved = { "app.GimmickManager", "isExistSameUniqueIndex(System.Int32)" },
    counts = { "app.GimmickManager", "get_CountManager()" },
    groupCount = { "System.Collections.Generic.List`1<app.cGimmickCountManager.cGimmickCount>", "get_Count()" },
    traceCount = { "System.Collections.Generic.List`1<app.cGimmickContextHolder>", "get_Count()" },
    traceItem = { "System.Collections.Generic.List`1<app.cGimmickContextHolder>", "get_Item(System.Int32)" },
    countRow = { "System.Collections.Generic.List`1<app.cGimmickCountManager.cGimmickCount>", "get_Item(System.Int32)" },
    gimmick = { "app.cGimmickContextHolder", "get_Gimmick()" },
    gimmickIndex = { "app.cGimmickContext", "get_UniqueIndex()" },
    timer = { "app.cGimmickEnvironmentSetManager", "get_Timer()" },
    master = { "app.PlayerManager", "getMasterPlayerInfo()" },
    context = { "app.cPlayerManageInfo", "get_ContextHolder()" },
    pos = { "app.cGameContextHolder", "get_Pos()" },
    enemy = { "app.cEnemyContextHolder", "get_Em()" },
    extend = { "app.cEnemyManageInfo", "get_Extend()" },
    disabled = { "app.cEnemyContext", "checkContinueFlag(app.EnemyDef.CONTINUE_FLAG)" },
    host = { "app.cEnemyNetMemberInfo", "get_IsMaster()" },
    area = { "app.EnemyUtil", "isInNoReactableArea(app.cEnemyContextHolder, app.cEnemyExtendHolder)" },
    camp = { "app.EnemyUtil", "isInCampZone(app.cEnemyContextHolder)" },
    blocked = { "app.EnemyUtil", "isInNoDropItemAndDieZone(app.cEnemyContextHolder)" },
    sand = { "app.EnemyUtil", "isCheckVoxelRWAttr_QuickSand(app.cEnemyContextHolder)" },
    near = { "app.EmMotionTrackController.cCreateTraceGimmickBase`1<app.motion_track.EmMotionTrack.CreateTraceGimmick>",
        "<doTriggered>g__isThrereAnyTrace|1_0(via.vec3)" },
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    position = { "via.Transform", "get_Position()" },
    up = { "via.Transform", "get_AxisY()" },
    rotation = { "via.Transform", "get_Rotation()" },
    joint = { "via.Transform", "getJointByHash(System.UInt32)" },
    valid = { "via.Joint", "get_Valid()" },
    location = { "via.Joint", "get_Position()" },
    axis = { "via.Joint", "get_AxisY()" },
    pose = { "via.Joint", "get_Rotation()" },
    arc = { "via.quaternion", "makeRotationArc(via.vec3, via.vec3)" },
    multiply = { "via.Quaternion", "op_Multiply(via.Quaternion, via.Quaternion)" },
    cast = { "app.AppRaycastManager",
        "castRayImmediate(app.RAY_CAST_TYPE, via.vec3, via.vec3, System.Action`1<via.physics.CastRayResult>)" },
    finished = { "via.physics.CastRayResult", "get_Finished()" },
    contacts = { "via.physics.CastRayResult", "get_NumContactPoints()" },
    point = { "via.physics.CastRayResult", "getContactPoint(System.UInt32)" },
}

local API = core.api(bindings)
local disabled = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_CREATE_TRACE_GIMMICK")
local terrain = core.enum("app.RAY_CAST_TYPE", "TERRAIN_CHARACTER")
local loop = core.enum("app.EffectID_Common.ID", "GIMMICK_COMMON_LOOP")
local layer = core.enum("app.SceneDef.INSTANTIATE_LAYER", "HAS_CONTEXT")
local folder = core.enum("app.SceneDef.INSTANTIATE_FOLDER", "GIMMICK")
local culling = core.enum("app.Option.ID", "CULLING_SETTING")
local execute = core.enum("app.GimmickDef.GROUND_CHANGE_TYPE", "EXECUTE")
local set_camp = core.enum("app.GimmickDef.GROUND_CHANGE_TYPE", "SET_CAMP")
local traceGroup = core.enum("app.GimmickDef.COUNT_MANAGE_GROUP", "TRACE")
local enemy = core.enum("app.TARGET_ACCESS_KEY.CATEGORY", "ENEMY")
local directory = "Ascendance/Araketa/Trace/"
local names = { "Gm030_211_00", "Gm030_212_00" }
local slots = { [-406] = 1, [-407] = 2 }
local static, owners = {}, {}
local catalog, provider, groundParam, installed

-- Both ground changes notify nearby objects before enemies (0x78bf5e6, 0x78bf9f1).
local function changed(args)
    if not next(owners) then
        return
    end

    local sender = sdk.to_managed_object(args[2])
    local msg = sdk.to_managed_object(args[4])
    if not sender or not msg or not msg:get_type_definition():is_a("app.game_message.cGmGroundChange") then
        return
    end

    local id, unique = msg:get_field("GmID"), msg:get_field("GmUniqueIndex")
    if sender:call(API.id) ~= id or sender:call(API.unique) ~= unique then
        return
    end

    local origin = sender:call(API.object):call(API.transform):call(API.position)
    local range = sender:call(API.common):call(API.radius)
    local mode = msg:get_field("Type")

    for _, items in pairs(owners) do
        for _, item in ipairs(items) do
            if not items.suspended and item.ground and not item.broken and item.object:call(API.live) then
                local pos = item.object:call(API.transform):call(API.position)

                if static.distance:call(nil, origin, pos) < range * range then
                    -- Gm030 has no rolling bomb exception on SET_CAMP (beta 0xf45517).
                    local riding = item.ground:call(API.ride, id, unique)
                    item.broken = mode == set_camp or mode == execute and riding
                end
            end
        end
    end
end

-- Beta 0x27d5c0 and 0x27d655 match unique % 3 against the native 0..3 cycle (0x8a5d960).
local function time_kill(items)
    local manager = sdk.get_managed_singleton("app.GimmickManager")
    local env = manager and manager:call(API.environment)
    if not env then
        return
    end

    local now = env:call(API.timer)

    for _, item in ipairs(items) do
        if not item.broken and env:call(API.due, item.unique) then
            if not item.expires then
                item.expires = string.unpack("<f", string.pack("<f", now + 300))
            elseif now > item.expires then
                item.broken = true
            end
        end
    end
end

function traces.install()
    for key in pairs(bindings) do
        assert(API[key], "missing Araketa trace binding " .. key)
    end

    assert(disabled and terrain and loop and layer and folder and culling and execute and set_camp and traceGroup and enemy)

    for _, key in ipairs({ "area", "camp", "blocked", "sand", "near", "arc", "multiply", "remove", "option", "distance" }) do
        static[key] = assert(sdk.find_type_definition(bindings[key][1]):get_method(API[key]))
    end

    if not installed then
        core.shared_pre(bindings.changed[1], API.changed, changed)
        installed = true
    end

    return true
end

local function prepare()
    traces.install()
    provider = assert(sdk.typeof("app.EPVExpertCommon"))
    local data = assert(sdk.create_userdata("app.user_data.GimmickList", directory .. "catalog.user"))
    assert(data:call(API.count) == #names)
    local ground = assert(sdk.create_userdata("app.user_data.GimmickMcParamGroundForceBroken", directory .. "ground.user"))
    assert(ground:call(API.drag) == 6 and not ground:call(API.immediate))

    for i, name in ipairs(names) do
        local entry = data:call(API.entry, i - 1)
        local prefab = entry:call(API.prefab)
        assert(prefab:call(API.path) == directory .. name .. ".pfb", "wrong Araketa trace prefab")
    end

    for i = 0, #names - 1 do
        data:call(API.entry, i):call(API.prefab):call(API.standby, true)
    end

    catalog = refs.hold(data)
    groundParam = refs.hold(ground)
end

function traces.prepare()
    if not catalog then
        local ok, reason = pcall(prepare)
        if not ok then
            return nil, reason
        end
    end

    return true
end

function traces.begin(herd, policy)
    if not herd or policy ~= "plains_zero" then
        return nil, "unsupported Araketa trace policy"
    end

    local ok, reason = traces.prepare()
    if not ok then
        return nil, reason
    end

    owners[herd] = owners[herd] or {}
    return true
end

local function player_position()
    local manager = sdk.get_managed_singleton("app.PlayerManager")
    local player = manager and manager:call(API.master)
    local context = player and player:call(API.context)
    return context and context:call(API.pos)
end

local function eligible(behavior)
    local holder = behavior.holder
    local em = holder:call(API.enemy)

    return not em:call(API.disabled, disabled)
        and em:get_field("NetInfo"):call(API.host)
        and not static.area:call(nil, holder, behavior.info:call(API.extend))
        and not static.camp:call(nil, holder)
        and not static.blocked:call(nil, holder)
        and not static.sand:call(nil, holder)
end

local function nearby(items, pos)
    if static.near:call(nil, pos) then
        return true
    end

    -- 0x5f15c8 checks the instantiated transform, including movement on sand.
    for _, item in ipairs(items) do
        local object = item.object
        if not item.broken and object and object:call(API.live) then
            local transform = object:call(API.transform)
            if transform and static.distance:call(nil, transform:call(API.position), pos) < 4 then
                return true
            end
        end
    end

    return false
end

-- Beta 0x5e3b2f8 checks the impact point. A missed ray falls back to the root at 0x5e3bb02.
local function placement(items, actor, row)
    local root = actor:call(API.object):call(API.transform)
    local joint = root:call(API.joint, row.hash)
    if not joint or not joint:call(API.valid) then
        local pos = root:call(API.position)
        if not nearby(items, pos) then
            return pos, root:call(API.rotation)
        end

        return
    end

    local p = joint:call(API.location)
    local first = Vector3f.new(p.x, p.y + 1, p.z)
    local last = Vector3f.new(p.x, p.y - 15, p.z)
    local manager = sdk.get_managed_singleton("app.AppRaycastManager")
    local ray = manager:call(API.cast, terrain, first, last, nil)
    if not ray or not ray:call(API.finished) or ray:call(API.contacts) == 0 then
        return root:call(API.position), root:call(API.rotation)
    end

    local hit = ray:call(API.point, 0)
    local pos = hit:get_field("Position")
    if nearby(items, pos) then
        return
    end

    if not effects.voxel(pos) then
        return pos, root:call(API.rotation)
    end

    local normal = hit:get_field("Normal")

    if row.jointRotation then
        local arc = static.arc:call(nil, joint:call(API.axis), normal)
        return pos, static.multiply:call(nil, joint:call(API.pose), arc)
    end

    return pos, static.arc:call(nil, root:call(API.up), normal)
end

local function native_count(manager, system)
    local rows = manager:call(API.counts):get_field("_GimmickCountList")
    for i = 0, rows:call(API.groupCount) - 1 do
        local row = rows:call(API.countRow, i)
        if row:get_field("_Group") == traceGroup and row:get_field("_ID") == -1 then
            assert(row:get_field("_Limit") == 5 and row:get_field("_IsEnableCheckOwner"))
            local list = row:get_field("_GimmickList")
            local count = 0

            for j = 0, list:call(API.traceCount) - 1 do
                local unique = list:call(API.traceItem, j):call(API.gimmick):call(API.gimmickIndex)
                if (unique >> 5) & 0x3ff == system then
                    count = count + 1
                end
            end

            return count
        end
    end

    error("Missing Gm030 count group")
end

local function reserve(items, behavior, item)
    local em = behavior.holder:call(API.enemy)
    local system = em:call(API.system)
    local key = em:get_field("ThisKey")
    local owner = key:get_field("UniqueIndex")
    local enemies = sdk.get_managed_singleton("app.EnemyManager")

    if key:get_field("Category") ~= enemy or owner < 0 or owner & 0x3ff ~= system
        or not core.same(behavior.info, enemies:call(API.find, system)) then
        return
    end

    local manager = sdk.get_managed_singleton("app.GimmickManager")
    local used, count = 0, 0
    local first, match

    for _, mark in ipairs(items) do
        if mark.system == system then
            used = used | (1 << (mark.unique & 31))

            if not mark.broken then
                count = count + 1
                first = first or mark

                if mark.owner == owner then
                    match = match or mark
                end
            end
        end
    end

    -- Native probes use the base game prefix (0x8ac673d). The expiry phase uses the beta prefix (0x27e86d).
    local native = (1 << 23) | (0x7d << 15) | (system << 5)

    for slot = 1, 31 do
        if used & (1 << slot) == 0 and not manager:call(API.reserved, native | slot) then
            item.unique = (1 << 24) | (0xfd << 15) | (system << 5) | slot
            break
        end
    end

    if not item.unique then
        core.fail("Araketa trace", "Gm030 slots exhausted")
        return
    end

    -- Beta 0x142f16 counts by SystemIndex. Removal tries the full key first at 0xdb49629.
    local shared = native_count(manager, system)
    if count + shared >= 5 then
        if not match and shared > 0 then
            core.fail("Araketa trace", "Cannot evict another monster's native trace")
            return
        end

        local oldest = match or first
        oldest.broken = true
    end

    item.owner, item.system = owner, system
    items[#items + 1] = item
end

function traces.request(behavior, actor, row)
    local items = owners[behavior.herd]
    local slot = slots[row.gimmick]
    if not items or not slot then
        return false
    end

    if not items.suspended and eligible(behavior) then
        local pos, rotation = placement(items, actor, row)
        if pos then
            local entry = catalog:call(API.entry, slot - 1)
            local low = static.option:call(nil, culling) == 4

            reserve(items, behavior, {
                slot = slot,
                position = pos,
                rotation = rotation,
                range = entry:call(low and API.low or API.range),
            })
        end
    end

    return true
end

local function remove(item)
    local object = item.object
    if not object then
        return
    end

    if item.ground then
        item.ground:call(API.dispose)
        item.ground:release()
        item.ground = nil
    end

    local live = object:call(API.live)

    if item.controller then
        if live then
            item.controller:call(API.stop)
        end

        item.controller:call(API.destroy)
        item.controller:release()
        item.controller = nil
    end

    if live then
        static.remove:call(nil, object)
    end

    object:release()
    item.object = nil
end

local function show(item)
    local object = item.object
    if not object then
        local prefab = catalog:call(API.entry, item.slot - 1):call(API.prefab)
        if not prefab:call(API.ready) then
            return
        end

        local manager = sdk.get_managed_singleton("app.AppInstantiateManager")
        local parent = assert(manager:call(API.folder, layer, folder))
        object = assert(prefab:call(API.instantiate, item.position, item.rotation, parent))
        item.object = object:add_ref()
    end

    if not object:call(API.live) then
        remove(item)
        return
    end

    if not item.controller then
        local component = object:call(API.component, provider)
        if not component or not component:call(API.started) then
            return
        end

        item.controller = assert(sdk.create_instance("app.cEffectController", true)):add_ref()
        item.controller:call(API.ctor, object)
    end

    item.controller:call(API.loop, loop, 0, nil, nil)

    -- updateChangeGround only needs the object, voxel cache and parameters on these paths.
    if not item.ground then
        local ground = assert(sdk.create_instance("app.mcGimmickGroundForceBroken", true))
        ground:call(API.ground)
        ground:call(API.owner, object)
        ground:call(API.initialize, object, groundParam)
        assert(ground:call(API.voxel) and core.same(ground:call(API.param), groundParam))
        item.ground = ground:add_ref()
    end

    item.ground:call(API.terrain)
end

function traces.update(herd)
    local items = owners[herd]
    if not items then
        return true
    end

    items.suspended = nil

    if #items == 0 then
        return true
    end

    time_kill(items)
    local player = player_position()

    for i = #items, 1, -1 do
        local item = items[i]
        if item.broken then
            remove(item)
            table.remove(items, i)
        elseif player then
            local range = item.range + (item.object and 1 or 0)
            if static.distance:call(nil, item.position, player) <= range * range then
                show(item)
            else
                remove(item)
            end
        end
    end

    return true
end

function traces.clear(herd)
    local items = owners[herd]
    if items then
        items.suspended = true

        for i = #items, 1, -1 do
            remove(items[i])
            items[i] = nil
        end
    end

    return true
end

function traces.cleanup(herd)
    traces.clear(herd)
    owners[herd] = nil

    if not next(owners) and catalog then
        for i = 0, #names - 1 do
            catalog:call(API.entry, i):call(API.prefab):call(API.standby, false)
        end

        refs.drop(catalog)
        refs.drop(groundParam)
        catalog, groundParam = nil, nil
    end

    return true
end

return traces
