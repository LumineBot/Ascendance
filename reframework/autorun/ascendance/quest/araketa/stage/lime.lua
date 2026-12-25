local core = require("ascendance.core")
local herd = require("ascendance.quest.araketa.enemy.herd")
local lime = {}

local api = core.api({
    pools = { "app.GimmickManager", "findGimmick_ID(app.GimmickDef.ID)" },
    count = { "System.Collections.Generic.List`1<app.GimmickBaseApp>", "get_Count()" },
    item = { "System.Collections.Generic.List`1<app.GimmickBaseApp>", "get_Item(System.Int32)" },
    holder = { "app.GimmickBaseApp", "get_ContextHolder()" },
    context = { "app.GimmickBaseApp", "get_GimmickContext()" },
    enabled = { "app.cGimmickContext", "get_IsEnableState()" },
    diameter = { "app.Gm650", "get_PoolDiamater()" },
    scale = { "app.cEnemyContext", "get_MeshScale()" },
    actor = { "app.cEnemyManageInfo", "get_Character()" },
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    pos = { "via.Transform", "get_Position()" },
    axis = { "via.Transform", "get_AxisZ()" },
})

local POOL = core.enum("app.GimmickDef.ID", "GM650_000_00")
local MOUTH_WATHER = 1
local distance = 5.5 -- EmParamMouthPositioning[22696].Distance

local function float(v)
    return (string.unpack("<f", string.pack("<f", v)))
end

local function square(a, b)
    local delta = float(a - b)
    return float(delta * delta)
end

-- 0x5db50a5 rounds the size product before applying RoleSize.
local function mouth(em, actor)
    local scale = em:call(api.scale)
    local size = float(scale:get_field("Random_Size") * scale:get_field("Random_Individual_Size") * scale:get_field("Animal_Preview_Size"))
    local reach = float(distance * size * scale:get_field("RoleSize"))
    local transform = actor:call(api.object):call(api.transform)
    local pos, axis = transform:call(api.pos), transform:call(api.axis)
    return float(pos.x + float(axis.x * reach)), float(pos.y + float(axis.y * reach)), float(pos.z + float(axis.z * reach))
end

-- 0x858307 accepts Gm650 and its subclasses. The base game has only GM650_000_00.
local function contains(pool, x, y, z, margin)
    if not pool or not pool:get_type_definition():is_a("app.Gm650") then
        return false
    end

    local obj = pool:call(api.object)
    local context = obj and pool:call(api.holder) and pool:call(api.context)
    if not context or not context:call(api.enabled) then
        return false
    end

    local pos = obj:call(api.transform):call(api.pos)
    local radius = float(float(pool:call(api.diameter) * 0.5) + margin)
    local dist = float(float(square(x, pos.x) + square(y, pos.y)) + square(z, pos.z))
    return float(radius * radius) > dist
end

function lime.check(row, arg)
    assert(arg and arg._PositionMode == MOUTH_WATHER and type(arg._EditType) == "number", "Unknown Araketa pool argument")
    local member, em, _, holder = herd.context(row.herd, row.info)
    assert(member and member == row.member and core.same(holder,row.holder)
        and core.same(row.character,row.info:call(api.actor)), "Stale Araketa pool check")
    local manager = assert(sdk.get_managed_singleton("app.GimmickManager"), "Missing gimmick manager")
    local pools = manager:call(api.pools, POOL)
    local count = pools and pools:call(api.count) or 0
    if count == 0 then
        return false
    end

    local x, y, z = mouth(em, row.character)

    for i = 0, count - 1 do
        if contains(pools:call(api.item, i), x, y, z, arg._EditType) then
            return true
        end
    end

    return false
end

return lime
