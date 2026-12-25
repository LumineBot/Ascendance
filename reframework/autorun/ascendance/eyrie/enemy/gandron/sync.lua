local core = require("ascendance.core")
local refs = require("ascendance.eyrie.refs")
local M = {}

local API = core.api {
    flag = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    holder = { "app.HunterCharacter", "get_HunterInfoHolder()" },
    lifting = { "app.HunterCharacter.cHunterInfoHolder", "get_LiftingBombInfo()" },
    id = { "app.HunterCharacter.cLiftingBombInfo", "get_BombGimmickID()" },
    item = { "app.HunterCharacter.cLiftingBombInfo", "get_BombItemID()" },
    index = { "app.HunterCharacter.cLiftingBombInfo", "get_BombUniqueIndex()" },
    set = { "app.HunterCharacter.cLiftingBombInfo", "setBombGimmickInfo(app.GimmickDef.ID, app.ItemDef.ID, System.Int32)" },
    clear = { "app.HunterCharacter.cLiftingBombInfo", "clearBombGimmickID()" },
    sensor = { "app.GimmickBaseApp", "get_ID()" },
    unique = { "app.GimmickBaseApp", "get_UniqueIndex()" },
    context = { "app.GimmickBaseApp", "get_ContextHolder()" },
    data = { "app.cGimmickContextHolder", "get_Gimmick()" },
    source = { "app.cGimmickContext", "get_ItemID()" },
}

local SENSOR = core.enum("app.GimmickDef.ID", "GM037_000_00")
local INVALID = core.enum("app.GimmickDef.ID", "INVALID")
local EMPTY = core.enum("app.ItemDef.ID", "INVALID")
local COMMUNICATION = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_COMMUNICATION")
local KEEP = core.enum("app.HunterDef.CONTINUE_FLAG", "BOMB_L_NO_PUT_AWAY")

local holding = {
    core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_LOOK_AT"),
    core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_PORTER_CALL"),
    core.enum("app.HunterDef.CONTINUE_FLAG", "BOMB_L_HOLDING"),
    core.enum("app.HunterDef.CONTINUE_FLAG", "ENABLE_SLINGER_AIM"),
    core.enum("app.HunterDef.CONTINUE_FLAG", "ENABLE_AIM_IN_LIFE_AREA"),
    core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_STEALTH_ATTACK"),
}

local function local_player(hunter)
    return hunter:call(core.API.is_master) and hunter:call(core.API.is_user)
end

-- acGm043UserSync.preUpdate (0xb454510) runs before the action checks the motion trigger.
function M.update(s)
    local hunter = s.hunter
    if not local_player(hunter) then
        return
    end

    hunter:call(API.flag, COMMUNICATION)
    hunter:call(API.flag, KEEP)

    if s.lifting and s.handle.held and not s.released then
        for _, flag in ipairs(holding) do
            hunter:call(API.flag, flag)
        end
    end
end

-- activeConst (0xb454f8a) records the held object for the sight and map pin.
function M.attach(s)
    local sensor = s.handle.gimmick
    if s.released or not s.handle.held or not sensor or not local_player(s.hunter) or sensor:call(API.sensor) ~= SENSOR then
        return false
    end

    local context = sensor:call(API.context)
    local data = context and context:call(API.data)
    local holder = s.hunter:call(API.holder)
    local info = holder and holder:call(API.lifting)
    if not data or not info or info:call(API.id) ~= INVALID or info:call(API.item) ~= EMPTY or info:call(API.index) ~= -1 then
        return false
    end

    local item, index = data:call(API.source), sensor:call(API.unique)
    s.lifting = { info = refs.hold(s, info), item = item, index = index }
    info:call(API.set, SENSOR, item, index)
    return true
end

function M.release(s)
    local held = s.lifting
    if not held then
        return
    end

    local info = held.info
    if info:call(API.id) == SENSOR and info:call(API.item) == held.item and info:call(API.index) == held.index then
        info:call(API.clear)
    end

    s.lifting = nil
end

return M
