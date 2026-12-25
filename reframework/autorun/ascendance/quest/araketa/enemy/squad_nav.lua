local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local herd = require("ascendance.quest.araketa.enemy.herd")
local nav = {}
local actors = {}
local nullable, vector, offset, installed

local bindings = {
    em = { "app.cEnemyContextHolder", "get_Em()" },
    context = { "app.cEnemyManageInfo", "get_Context()" },
    base = { "app.cEnemyExtendHolder", "get_Base()" },
    position = { "app.cGameContextHolder", "get_Pos()" },
    area = { "app.cEmModuleArea", "get_CurrentAreaNo()" },
    stage = { "app.cEmModuleArea", "get_CurrentStageNo()" },
    field = { "app.EnemyManager", "get_FieldInfoManager()" },
    center = { "app.cEnemyFieldInfoManager", "getAreaMovePos(System.Int32, System.Int32)" },
    squad = { "app.EnemyManager", "findSquad(app.cEmModuleGroup)" },
    gather = { "app.cEmModuleGroup", "get_GatherSquad()" },
    leader = { "app.cEnemySquadManageInfo", "get_Leader()" },
    around = { "app.cEnemySquadManageInfo", "get_LeaderAroundCenterPos()" },
    voxels = { "app.VoxelManager2", "get_VoxelDataManager()" },
    query = { "app.VoxelDataManager", "getDataInfoEmNav(ace.voxel.cVoxelBufferBase.DATA_INFO, app.cEnemyContextHolder, via.vec3, System.Single, System.Single, System.Single, System.Func`2<ace.voxel.cVoxelBufferBase.DATA_INFO,System.Boolean>)" },
    near = { "ace.voxel.VoxelDataManagerCore`3<app.user_data.AppVoxelData,app.user_data.AppVoxelData.VOXEL_DATA,app.VOXEL_DATA_RW>",
        "getDataInfoNearY(ace.voxel.cVoxelBufferBase.DATA_INFO, via.vec3, System.Int32, System.Func`2<ace.voxel.cVoxelBufferBase.DATA_INFO,System.Boolean>)" },
    ground = { "app.VoxelDataManager", "getGroundAttr(ace.voxel.cVoxelBufferBase.DATA_INFO)" },
    react = { "app.EnemyUtil", "isInNoReactableArea(app.cEnemyContextHolder, app.cEnemyExtendHolder)" },
    selfSquad = { "app.cEnemySquadManageInfo", "isNeedGather_SelfSquadLeader(via.vec3, System.Int32)" },
    otherSquad = { "app.cEnemySquadManageInfo", "isNeedGather_Pos(via.vec3, System.Single)" },
    moving = { "app.cEmAIStateManager", "get_IsAreaMoveState()" },
}

local api = core.api(bindings)
local quicksand = core.enum("app.EnemyDef.Damage.ACTION_TYPE", "QUICKSAND")
local gather = core.enum("app.EnemyDef.BTABLE_ID", "GATHER_LEADER")
local life = core.enum("app.EnemyDef.AI_STATE_ID", "LIFE")
local caution = core.enum("app.EnemyDef.AI_STATE_ID", "CAUTION")

local function reference(value)
    local address = value:address()
    return type(address) == "number" and sdk.to_ptr(address) or address
end

local function live(row)
    return row and actors[row.navKey] == row and not row.detached and row.character and row.owns(row.character)
end

-- 0x158eff0 uses the lead squad's circle, then the current area's move point.
local function safe(row, result)
    if not live(row) or row.member.CurrentUniqueInterruptType ~= 2 then
        return result
    end

    local point = herd.navCircleCenter(row.herd, row.info)
    if not point then
        local area = row.holder:call(api.em):get_field("Area")
        point = row.herd.manager:call(api.field):call(api.center, area:call(api.stage), area:call(api.area))
    end

    local dest = sdk.to_ptr(sdk.to_int64(result) + offset)
    sdk.set_native_field(dest, vector, "x", point.x)
    sdk.set_native_field(dest, vector, "y", point.y)
    sdk.set_native_field(dest, vector, "z", point.z)
    sdk.set_native_field(result, nullable, "_HasValue", true)
    return result
end

nav.virtual = {
    method = { "app.cEnemyExtendBase", "getOverwriteNavSafePos()" },
    post = safe,
}

-- 0x57cbb9 queries 0x158f250. Base 0x563f9d6 always searches 50.
local function noReaction(row, args)
    local kind = row.member.CurrentUniqueInterruptType
    if kind ~= 2 and kind ~= 3 then
        return
    end

    local extension = sdk.to_managed_object(args[3])
    if not extension or not core.same(extension:call(api.base), row.active.actor) then
        return
    end

    local manager = sdk.get_managed_singleton("app.VoxelManager2"):call(api.voxels)
    local cell, callback = ValueType.new(row.herd.voxel), ValueType.new(row.herd.output)
    callback:write_qword(0, 0)
    local hit = row.holder:call(api.em):get_field("Hit")
    local extra = hit:get_field("DamageActionType") == quicksand and 15 or 5
    return not manager:call(api.query, reference(cell), row.holder, row.holder:call(api.position), 100, extra, 5, reference(callback))
end

-- 0x6083b00 checks the small-monster map at the squad center and leader.
local function canGather(state, manager, position)
    local cell, callback = ValueType.new(state.voxel), ValueType.new(state.output)
    callback:write_qword(0, 0)

    return manager:call(api.near, reference(cell), position, 20, reference(callback))
        and manager:call(api.ground, reference(cell)) & 4 ~= 0
end

local function rejected(row, em, squad)
    local state = row.herd
    local leader = squad:call(api.leader)
    local manager = sdk.get_managed_singleton("app.VoxelManager2"):call(api.voxels)
    if not canGather(state, manager, squad:call(api.around)) then
        return true
    end

    local holder = leader and leader:call(api.context)
    if not holder then
        return false
    end

    if not canGather(state, manager, holder:call(api.position)) then
        return true
    end

    local areas = state.locale.areas
    local nest = assert(areas[4])
    local other = holder:call(api.em):get_field("Area"):call(api.area)

    return (other == nest) ~= (em:get_field("Area"):call(api.area) == nest)
end

-- The checks before the squad test at 0x6082364 or 0x608239a, which passes 2.
local function gathering(row, em, manager)
    local group = em:get_field("Group")
    if group:get_field("_IsNeedGatherAreaMove") or manager:get_field("_AnyInterruptResult")
        or manager:get_field("_NextAIInterruptID") ~= -1 or manager:call(api.moving) then
        return
    end

    local current, coming = manager:get_field("_CurrentAIStateID"), manager:get_field("_NextAIStateID")
    if current ~= life and current ~= caution and coming ~= life and coming ~= caution then
        return
    end

    local position = row.holder:call(api.position)
    local squad

    if group:get_field("_GatherReadGroupUniqueIndex") ~= -1 then
        squad = group:call(api.gather)
        return squad and squad:call(api.otherSquad, position, 2) and squad
    end

    if group:get_field("IsLeader") then
        return
    end

    squad = row.herd.manager:call(api.squad, group)
    return squad and squad:call(api.selfSquad, position, group:get_field("<SquadMemberIndex>k__BackingField")) and squad
end

-- GATHER_LEADER fails without its table (0x6081b0f), as it does after a failed squad test.
function nav.hide(row)
    if not live(row) then
        return
    end

    local em = row.holder:call(api.em)
    local tables = em:get_field("BTable"):get_field("_ExistBTableArray")
    if not arrays.value(tables, gather) then
        return
    end

    local squad = gathering(row, em, em:get_field("AIStateManager"))
    if squad and rejected(row, em, squad) then
        tables:write_byte(0x20 + gather, 0)
        row.gatherTables = tables
    end
end

function nav.show(row)
    if row.gatherTables then
        row.gatherTables:write_byte(0x20 + gather, 1)
        row.gatherTables = nil
    end
end

local function reaction()
    local key = "react"
    local method = sdk.find_type_definition(bindings[key][1]):get_method(api[key])

    sdk.hook(method, function(args)
        if not next(actors) then
            return
        end

        local row = actors[sdk.to_int64(args[2])]
        if row and core.guard("Araketa navigation owner", live, row) then
            local ok, result = pcall(noReaction, row, args)
            if not ok then
                core.fail("Araketa navigation " .. key, result)
            elseif result ~= nil then
                thread.get_hook_storage().result = result
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end
    end, function(value)

        if next(actors) then
            local result = thread.get_hook_storage().result
            if result ~= nil then
                return sdk.to_ptr(result and 1 or 0)
            end
        end

        return value
    end)
end

function nav.prepare()
    if installed then
        return true
    end

    for key in pairs(bindings) do
        assert(api[key], "Missing Araketa navigation method " .. key)
    end

    vector = sdk.find_type_definition("via.vec3")
    nullable = sdk.find_type_definition("System.Nullable`1<via.vec3>")
    offset = nullable:get_field("_Value"):get_offset_from_fieldptr()
    assert(quicksand and gather and life and caution)
    assert(vector and nullable:get_field("_HasValue") and offset == 0x10)
    reaction()
    installed = true
    return true
end

function nav.bind(row)
    local key = row.holder:get_address()
    assert(not actors[key] or actors[key] == row, "Araketa navigation owner changed")
    actors[key], row.navKey = row, key
    return true
end

function nav.unbind(row)
    nav.show(row)

    if row.navKey and actors[row.navKey] == row then
        actors[row.navKey] = nil
    end

    row.navKey = nil
end

return nav
