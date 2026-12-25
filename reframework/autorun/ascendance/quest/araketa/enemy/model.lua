local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local model = {}

local bindings = {
    em = { "app.cEnemyContextHolder", "get_Em()" },
    role = { "app.cEnemyContext", "get_RoleID()" },
    setting = { "app.EnemyCharacter", "get_MeshSetting()" },
    ready = { "ace.MeshSettingCore", "get_IsMeshReady()" },
    mesh = { "ace.MeshSettingCore", "get_Mesh()" },
    material = { "via.render.Mesh", "get_Material()" },
    path = { "via.ResourceHolder", "get_ResourcePath()" },
    materials = { "ace.model_material_manager.ModelMaterialManager", "getHolder(System.UInt32)" },
    parts = { "ace.model_parts_manager.ModelPartsManager2", "getHolder(System.Int32)" },
    guid = { "ace.model_parts_manager.cConditionInfo", "get_ConditionId()" },
    mask = { "ace.model_parts_manager.ModelPartsManager2", "get_PartsDispSetting()" },
    visible = { "app.EnemyCharacter", "getPartsDispSetting(System.Int32)" },
    condition = { "app.EnemyCharacter", "setModelCondition(app.EnemyDef.MCD_RESOURCE_ID, System.Guid, System.Boolean)" },
}

local API = core.api(bindings)
local NORMAL = core.enum("app.EnemyDef.ROLE_ID", "NORMAL")
local BOSS = core.enum("app.EnemyDef.ROLE_ID", "BOSS")
local COMMON = core.enum("app.EnemyDef.MCD_RESOURCE_ID", "COMMON")
local UNIQUE = core.enum("app.EnemyDef.MCD_RESOURCE_ID", "UNIQUE")
local MATERIAL = "ascendance/araketa/model/ch90/167/ch90_167_0000.mdf2"

local function parts_manager(actor, owns)
    if not actor or type(owns) ~= "function" or owns(actor) ~= true
        or not actor:get_type_definition():is_a("app.EnemyCharacter") then
        return
    end

    for key in pairs(bindings) do
        if not API[key] then
            return
        end
    end

    local setting = actor:call(API.setting)
    local mesh = setting and setting:call(API.ready) == true and setting:call(API.mesh)
    local material = mesh and mesh:call(API.material)
    local path = material and material:call(API.path)
    if type(path) ~= "string" or path:lower() ~= MATERIAL then
        return
    end

    local components = actor:get_field("_ComponentHolder")
    local parts = components and components:get_field("_ModelPartsManager2")
    local materials = components and components:get_field("_ModelMaterialManager")
    local holder = materials and COMMON and materials:call(API.materials, COMMON)
    if parts and parts:call(API.mask) and holder and holder:get_field("_Data") then
        return parts
    end
end

local function condition(parts, slot, index)
    local holder = slot and parts:call(API.parts, slot)
    local data = holder and holder:get_field("_Data")
    local rows = data and data:get_field("_Conditions")
    local row = rows and index < arrays.length(rows) and arrays.entry(rows, index)
    return row and row:call(API.guid)
end

local function matches(actor, boss)
    local a, b = actor:call(API.visible, 0), actor:call(API.visible, 2)
    local c, d = actor:call(API.visible, 14), actor:call(API.visible, 15)
    if a == nil or b == nil or c == nil or d == nil then
        return nil
    end

    return a == boss and b == boss and c == not boss and d == not boss
end

-- Both doStartBegin implementations select the same COMMON conditions (base 0x943c460, beta 0xa82059).
local function start(actor, owns)
    local parts = parts_manager(actor, owns)
    local holder = parts and actor:get_field("_Context")
    local context = holder and holder:call(API.em)
    local role = context and context:get_field("Basic") and context:call(API.role)
    if not role or (role ~= NORMAL and role ~= BOSS) then
        return false
    end

    local boss = role == BOSS
    local guid = condition(parts, COMMON, boss and 1 or 0)
    if not guid then
        return false
    end

    local current = matches(actor, boss)
    if current == false then
        actor:call(API.condition, COMMON, guid, true)
        return matches(actor, boss)
    end

    return current
end

-- cEm0167_00Extend.doOnBreak_Parts 0x6083cf0 maps break indices to different UNIQUE rows.
local broken = { [0] = 2, [1] = 0, [2] = 1 }

local function on_break(actor, index, owns)
    local row = broken[index]
    local parts = row and parts_manager(actor, owns)
    local guid = parts and condition(parts, UNIQUE, row)
    if not guid then
        return false
    end

    local part = 201 + index
    local current = actor:call(API.visible, part)
    if current == false then
        actor:call(API.condition, UNIQUE, guid, false)
        return actor:call(API.visible, part)
    end

    return current
end

function model.start(actor, owns)
    return core.guard("Araketa role", start, actor, owns) == true
end

function model.on_break(actor, index, owns)
    return core.guard("Araketa part", on_break, actor, index, owns) == true
end

return model
