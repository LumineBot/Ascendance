local core = require("ascendance.core")
local orders = require("ascendance.quest.araketa.enemy.orders")
local prey = require("ascendance.quest.araketa.enemy.prey")
local decision = require("ascendance.quest.araketa.enemy.decision")
local tables = require("ascendance.quest.araketa.data.decisions")
local lottery = require("ascendance.quest.araketa.data.lottery")
local ai = {}

local bindings = {
    valid = { "app.cEnemyExtendBase", "isValidAccessor()" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    stage = { "app.cEmModuleArea", "get_CurrentStageNo()" },
    area = { "app.cEmModuleArea", "get_CurrentAreaNo()" },
    voxels = { "app.VoxelManager2", "get_VoxelDataManager()" },
    cell = { "app.VoxelDataManager", "getDataInfoEm(ace.voxel.cVoxelBufferBase.DATA_INFO, app.cEnemyContextHolder, System.Boolean, System.Single, System.Single, System.Boolean, System.Func`2<ace.voxel.cVoxelBufferBase.DATA_INFO,System.Boolean>)" },
    wall = { "app.VoxelDataManager", "getWallInfoNearest(app.VoxelDataManager.WALL_INFO, ace.voxel.cVoxelBufferBase.DATA_INFO)" },
    enable = { "app.cEnemyBTableCommandWork", "setIfBlockProcessRunning(app.cEnemyBTableCommandWork, app.cEnemyBTableCommandWork.IF_BLOCK_COMMAND_PROCESSING_BLOCK_END)" },
    disable = { "app.cEnemyBTableCommandWork", "resetIfBlockProcessRunning(app.cEnemyBTableCommandWork, app.cEnemyBTableCommandWork.IF_BLOCK_COMMAND_PROCESSING_BLOCK_END)" },
    block = { "app.cEnemyContext", "onPermanentFlag(app.EnemyDef.CONTINUE_FLAG)" },
    reset = { "app.cEnemyContext", "offPermanentFlag(app.EnemyDef.CONTINUE_FLAG)" },
}

local api = core.api(bindings)
local noCancel = core.enum("app.cEnemyBTableCommandWork.IF_BLOCK_COMMAND_PROCESSING_BLOCK_END", "APPLY_NO_CANCEL")
local flag = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_ACTION_CANCEL")
local enable, disable

local function reference(value)
    local address = value:address()
    return type(address) == "number" and sdk.to_ptr(address) or address
end

-- isNearWallSelf at 0x5c19690 queries the current voxel before comparing the nearest wall.
local function nearWall(row, arg)
    assert(arg._EditCheckType == 2)
    local manager = sdk.get_managed_singleton("app.VoxelManager2"):call(api.voxels)
    local cell = ValueType.new(row.herd.voxel)
    local wall = ValueType.new(row.herd.wall)
    local callback = ValueType.new(row.herd.output)
    callback:write_qword(0, 0)

    if not manager:call(api.cell, reference(cell), row.holder, false, 50, 5, true, reference(callback))
        or not manager:call(api.wall, reference(wall), reference(cell)) then
        return false
    end

    local distance = wall:get_field("_Data"):get_field("_Dist")
    return distance >= 0 and distance <= arg._EditWallRange
end

-- CheckStatus.execute_IsInSameStage accepts an unassigned stage at 0x603acfe.
local function inArea(row, stage)
    local area = row.holder:call(api.em):get_field("Area")
    local current = area:call(api.stage)
    if current == -1 then
        return true
    end

    if stage._CheckStage == 17 then
        local locale = row.herd.locale
        local expected = assert(locale.areas[stage._CheckAreaNo])
        return current == locale.stage and area:call(api.area) == expected
    end

    assert(not stage._IsCheckAreaNo)
    return current == stage._CheckStage
end

local function command(row, side, order, slot, arg, owner)
    if order == 13 and arg then
        return prey.check(row, arg)
    elseif order == 14 and arg then
        return inArea(row, arg.Stage)
    elseif order == 103 then
        return nearWall(row, arg)
    elseif order == 117 then
        return row.services.lime.check(row, arg)
    end

    return orders.command(row, side, order, slot, arg, owner)
end

local function cancel(side, active)
    if active then
        enable:call(nil, side.command, noCancel)
        side.noCancel = true
        side.h.em:call(api.block, flag)
    else
        side.h.em:call(api.reset, flag)
        disable:call(nil, side.command, noCancel)
        side.noCancel = nil
    end

    return true
end

local function clear(side)
    if side.noCancel then
        cancel(side, false)
    end
end

function ai.prepare(host, data)
    for name in pairs(bindings) do
        assert(api[name], "missing Araketa AI method " .. name)
    end

    local wall = sdk.find_type_definition("app.VoxelDataManager.WALL_INFO")
    local dataType = sdk.find_type_definition("app.user_data.AppVoxelData.WALL_DATA")
    assert(wall and wall:get_field("_Data") and dataType and dataType:get_field("_Dist"))
    local work = sdk.find_type_definition(bindings.enable[1])
    enable, disable = work:get_method(api.enable), work:get_method(api.disable)
    assert(flag and noCancel and enable and disable and prey.prepare())
    assert(host.install(data))
    return { host = host, data = data }
end

function ai.bind(row, extension)
    local support = row.services.ai
    local actor, holder = row.character, row.holder
    assert(not row.ai and support and actor and holder and extension:call(api.valid))

    local h, why = support.host.bind({
        bindings = support.data,
        accessor = extension:get_field("_Accessor"),
        character = actor,
        holder = holder,
        id = row.herd.id,
        root = decision,
        ending = support.ending,
        common = tables,
        lottery = lottery,
        allowed = function()
            return not row.detached and not row.disposed and core.same(row.character, actor)
                and core.same(row.holder, holder) and support.allowed(row)
        end,
        resolve = function(id, guid)
            return support.resolve(row, id, guid)
        end,
        fail = function(reason) support.fail(row, reason) end,
        command = function(...) return command(row, ...) end,
        state = function(side)
            return { quest_rank = support.rank, cancel = function(active) return cancel(side, active) end }
        end,
        clear = clear,
    })

    assert(h, why)
    row.ai = h
    return true
end

function ai.unbind(row)
    if row.ai then
        assert(row.services.ai.host.cleanup(row.ai))
        row.ai = nil
    end

    return true
end

return ai
