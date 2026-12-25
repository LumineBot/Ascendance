local core = require("ascendance.core")
local catalog = require("ascendance.quest.common.catalog")
local fixed = {}

local bindings = {
    director = { "app.MissionManager", "get_QuestDirector()" },
    active = { "app.cQuestDirector", "get_QuestData()" },
    playing = { "app.cQuestDirector", "isPlayingQuest()" },
    id = { "app.cActiveQuestData", "get_MissionId()" },
    data = { "app.cActiveQuestData", "get_QuestData()" },
    hunter = { "app.HunterUtil", "getFixingRateFromQuestLv(app.HunterDef.FIXING_ATTTACK_TYPE, app.mcShellPlSlinger)" },
    otomo = { "app.OtomoUtil", "getFixingRateFromQuestLv()" },
    param = { "app.mcShellPlSlinger", "get_ParamSlinger()" },
    kind = { "app.mcShellPlSlinger", "get_SlingerType()" },
    shell = { "ace.mcShellBase", "get_Shell()" },
    hash = { "ace.ShellBase", "get_NameHash()" },
}

local API = core.api(bindings)
local SMALL = core.enum("app.HunterDef.FIXING_ATTTACK_TYPE", "BARREL_BOMB_S")
local LARGE = core.enum("app.HunterDef.FIXING_ATTTACK_TYPE", "BARREL_BOMB_L")
local MEGA = core.enum("app.HunterDef.FIXING_ATTTACK_TYPE", "BARREL_BOMB_L_G")
local SLINGER = core.enum("app.HunterDef.FIXING_ATTTACK_TYPE", "SLINGER")
local owners, hooks = {}, {}

-- PlayerCommonShellList name hash to slinger type, EX and MR rates. Types 61 and 86 share several shells.
local shells = {
    [0x5e2980c8] = { 3, 2.0, 5.0 },
    [0x294e5529] = { 4, 2.0, 5.0 },
    [0x71678b01] = { 5, 2.0, 5.0 },
    [0x4f0c9d75] = { 6, 2.0, 5.0 },
    [0x704c9286] = { 7, 2.0, 5.0 },
    [0x4026030c] = { 8, 2.0, 2.0 },
    [0x9c663e72] = { 9, 2.0, 2.0 },
    [0x7eac5531] = { 17, 2.0, 2.0 },
    [0x57ccb3b2] = { 18, 2.0, 2.0 },
    [0x931e9820] = { 19, 2.0, 5.0 },
    [0xc3a98b8c] = { 20, 2.0, 5.0 },
    [0x559ebbc5] = { 21, 2.0, 5.0 },
    [0x622f7c2a] = { 22, 2.0, 2.0 },
    [0xb06724b8] = { 24, 2.0, 5.0 },
    [0x5940afeb] = { 27, 2.0, 5.0 },
    [0x5495ad29] = { 28, 2.0, 5.0 },
    [0x747e2cc4] = { 33, 2.0, 5.0 },
    [0x1fcc9e40] = { 33, 2.0, 5.0 },
    [0x393c872e] = { 33, 2.0, 5.0 },
    [0x9aa238b3] = { 33, 2.0, 5.0 },
    [0xf8defa24] = { 18, 2.0, 2.0 },
    [0x6295d6e5] = { 17, 2.0, 2.0 },
    [0xde08b6c9] = { 46, 2.0, 2.0 },
    [0x8893e579] = { 60, 2.0, 4.0 },
    [0x6a23793f] = { 61, 2.0, 4.0 },
    [0x47eea3db] = { 62, 2.0, 5.0 },
    [0xbc3e8ae2] = { 63, 2.0, 5.0 },
    [0x2d62c6e1] = { 64, 2.0, 5.0 },
    [0xdef64934] = { 7, 2.0, 5.0 },
    [0x521954f2] = { 66, 2.0, 5.0 },
    [0x212506be] = { 21, 2.0, 5.0 },
    [0xcca8aa16] = { 64, 2.0, 5.0 },
    [0x133c9634] = { 66, 2.0, 5.0 },
    [0x4aac472c] = { 61, 2.0, 5.0 },
    [0x8bd20b4d] = { 72, 2.0, 2.0 },
    [0xaa94c389] = { 83, 2.0, 5.0 },
    [0x1c8848a6] = { 86, 2.0, 2.0 },
    [0x4cff0a59] = { 86, 2.0, 2.0 },
    [0x3f24ce1e] = { 86, 2.0, 5.0 },
    [0x4828f5eb] = { 91, 2.0, 5.0 },
    [0x738f8c0f] = { 92, 2.0, 5.0 },
    [0x72bc2ecb] = { 93, 2.0, 5.0 },
    [0xbfee2875] = { 94, 2.0, 5.0 },
    [0x6e4b1e26] = { 95, 2.0, 5.0 },
    [0xfc5ccca2] = { 96, 2.0, 5.0 },
    [0xbcb5ded2] = { 97, 2.0, 5.0 },
    [0xa93d8d08] = { 98, 2.0, 5.0 },
    [0x447bd1f2] = { 99, 2.0, 5.0 },
    [0x37a8470d] = { 100, 2.0, 5.0 },
    [0x836e6852] = { 101, 2.0, 5.0 },
    [0xa6a0d961] = { 102, 2.0, 5.0 },
    [0x53d306aa] = { 103, 2.0, 5.0 },
    [0x7a779c6d] = { 106, 2.0, 5.0 },
    [0x0f8e369e] = { 106, 2.0, 5.0 },
    [0x348e5a79] = { 106, 2.0, 5.0 },
    [0x8cf8e922] = { 107, 2.0, 5.0 },
    [0x084cf066] = { 108, 2.5, 5.0 },
    [0x7fe6cf63] = { 111, 2.5, 5.0 },
    [0x7311100a] = { 112, 2.5, 2.0 },
    [0xfc75b5ad] = { 113, 2.5, 4.5 },
    [0x1f8b0d75] = { 116, 2.5, 5.0 },
    [0xfe4e4f51] = { 116, 2.5, 5.0 },
    [0x25ecbb36] = { 33, 2.0, 5.0 },
    [0xeb797a14] = { 126, 2.0, 5.0 },
    [0xdaef5ea1] = { 127, 2.0, 5.0 },
    [0x457501b0] = { 131, 2.0, 5.0 },
    [0xe5539e1c] = { 86, 2.0, 2.0 },
    [0xd4d8fad1] = { 133, 2.0, 5.0 },
    [0xfe1ef7a3] = { 136, 2.0, 5.0 },
    [0xfce8b06e] = { 136, 2.0, 5.0 },
    [0x5b9bc77e] = { 136, 2.0, 5.0 },
    [0xfaa04499] = { 137, 2.0, 2.0 },
    [0x72064a40] = { 138, 2.0, 2.0 },
    [0x4608eb43] = { 139, 2.0, 2.0 },
    [0x9b0eee58] = { 86, 2.0, 2.0 },
    [0xa961363d] = { 147, 2.5, 5.0 },
    [0xc63c0b28] = { 148, 1.0, 4.0 },
    [0xd3354080] = { 149, 1.0, 4.0 },
    [0xec967a07] = { 150, 1.0, 4.0 },
    [0x7b273d6f] = { 151, 1.0, 10.0 },
    [0xd1cdf923] = { 152, 1.0, 2.0 },
    [0xa6e2bf3d] = { 153, 2.0, 2.0 },
    [0xab0d5ce9] = { 159, 2.0, 4.0 },
}

local function owner()
    if not next(owners) then
        return
    end

    local manager = sdk.get_managed_singleton("app.MissionManager")
    local director = manager and manager:call(API.director)
    local active = director and director:call(API.active)
    local row = active and owners[active:call(API.id)]
    if row and catalog.accepted(row.ticket, active) and director:call(API.playing)
        and core.same(row.ticket.quest, active:call(API.data)) and row.eligible(active) == true then
        return row
    end
end

-- HunterUtil 0x5b1165f and OtomoUtil 0xc00d660 select the MR fields before the skill bonus.
local function rates(args, otomo)
    if otomo then
        return 3.0, 5.0
    end

    local kind = sdk.to_int64(args[2]) & 0xffffffff
    if kind == SMALL or kind == LARGE then
        return 1.5, 5.0
    elseif kind == MEGA then
        return 1.5, 4.0
    elseif kind == SLINGER then
        local component = sdk.to_managed_object(args[3])
        local shell = component and component:call(API.shell)
        local row = shell and shells[shell:call(API.hash) & 0xffffffff]
        if row and component:call(API.param) and component:call(API.kind) == row[1] then
            return row[2], row[3]
        end
    end
end

local function capture(args, otomo)
    local row = owner()
    if row then
        local base, master = rates(args, otomo)
        if master and master ~= base then
            local saved = thread.get_hook_storage()
            saved.row, saved.base, saved.master = row, base, master
        end
    end
end

local function apply(value)
    local saved = thread.get_hook_storage()
    local row = saved.row
    if row and owners[row.ticket.id] == row and sdk.to_float(value) == saved.base then
        return sdk.float_to_ptr(saved.master)
    end

    return value
end

function fixed.install()
    for key in pairs(bindings) do
        assert(API[key], "missing fixed damage binding " .. key)
    end

    assert(SMALL and LARGE and MEGA and SLINGER and sdk.to_float and sdk.float_to_ptr and thread.get_hook_storage,
        "fixed damage unavailable")

    for _, key in ipairs({ "hunter", "otomo" }) do
        if not hooks[key] then
            local method = sdk.find_type_definition(bindings[key][1]):get_method(API[key])
            sdk.hook(method, function(args)
                core.guard("quest fixed damage", capture, args, key == "otomo")
            end, apply)

            hooks[key] = true
        end
    end

    return true
end

local function master(ticket)
    local level = ticket and ticket.quest and ticket.quest:get_field("_QuestLv")
    return level and level >= 11 and level <= 20
end

function fixed.prepare(ticket, eligible)
    if not (master(ticket) and ticket.id and not owners[ticket.id] and type(eligible) == "function") then
        return nil, "invalid fixed damage owner"
    end

    local ok, reason = pcall(fixed.install)
    if not ok then
        return nil, reason
    end

    owners[ticket.id] = { ticket = ticket, eligible = eligible }
    return true
end

function fixed.ready(ticket)
    local row = ticket and owners[ticket.id]
    return row ~= nil and row.ticket == ticket and master(ticket) == true
end

function fixed.cleanup(ticket)
    local row = ticket and owners[ticket.id]
    if not row or row.ticket ~= ticket then
        return false
    end

    owners[ticket.id] = nil
    return true
end

return fixed
