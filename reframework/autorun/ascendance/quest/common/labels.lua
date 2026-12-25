local core = require("ascendance.core")
local labels = {}

local METHODS = {
    name = { "app.EnemyDef", "Name(app.EnemyDef.ID, app.EnemyDef.ROLE_ID, app.EnemyDef.LEGENDARY_ID)" },
    forced = { "app.EnemyDef", "NameForceDisp(app.EnemyDef.ID, app.EnemyDef.ROLE_ID, app.EnemyDef.LEGENDARY_ID)" },
    jp = { "app.EnemyDef", "JpName(app.EnemyDef.ID, app.EnemyDef.ROLE_ID, app.EnemyDef.LEGENDARY_ID)" },
    detail = { "app.EnemyDef", "Explain(app.EnemyDef.ID, app.EnemyDef.ROLE_ID, app.EnemyDef.LEGENDARY_ID)" },
    count_jp = { "app.EnemyDef", "CountJP(app.EnemyDef.ID)" },
    count_cn = { "app.EnemyDef", "CountCN(app.EnemyDef.ID)" },
    count_tw = { "app.EnemyDef", "CountTW(app.EnemyDef.ID)" },
    count_ko = { "app.EnemyDef", "CountKO(app.EnemyDef.ID)" },
    type_jp = { "app.user_data.EnemyCountData.cData", "get_CountTypeJP()" },
    type_cn = { "app.user_data.EnemyCountData.cData", "get_CountTypeCN()" },
    type_tw = { "app.user_data.EnemyCountData.cData", "get_CountTypeTW()" },
    type_ko = { "app.user_data.EnemyCountData.cData", "get_CountTypeKO()" },
    counter = { "app.MessageDef", "getCountTypeText(app.MessageDef.COUNT_TYPE)" },
    exists = { "via.gui.message", "isExistGuid(System.Guid)" },
    icon = { "app.user_data.EnemyData.cData", "get_BossIconType()" },
    set_icon = { "app.user_data.EnemyData.cData", "set_BossIconType(app.IconDef.ENEMY)" },
    setting = { "app.IconUtil", "getEnemyIconSettingData(app.EnemyDef.ID, System.Boolean)" },
}

local API = core.api(METHODS)
local INVALID = core.enum("app.EnemyDef.ID", "INVALID")
local NORMAL = core.enum("app.EnemyDef.ROLE_ID", "NORMAL")
local BOSS = core.enum("app.EnemyDef.ROLE_ID", "BOSS")
local CHILD = core.enum("app.EnemyDef.ROLE_ID", "CHILED")
local NONE = core.enum("app.EnemyDef.LEGENDARY_ID", "NONE")
local CATEGORY = core.enum("app.IconDef.CATEGORY", "ENEMY_BOSS")

local installed, guid, enemy, setting
local pending
local active = {}

local fields = { "mData1", "mData2", "mData3", "mData4_0", "mData4_1", "mData4_2", "mData4_3",
    "mData4_4", "mData4_5", "mData4_6", "mData4_7" }

local function split(value)
    local parts = {}
    local words = {}

    for i = 1, 4 do
        words[i] = value:read_dword((i - 1) * 4) & 0xffffffff
    end

    parts[1], parts[2], parts[3] = words[1], words[2] & 0xffff, words[2] >> 16

    for i = 0, 7 do
        parts[i + 4] = (words[3 + i // 4] >> (8 * (i % 4))) & 0xff
    end

    return parts
end

local function write(dest, parts)
    for i, key in ipairs(fields) do
        sdk.set_native_field(dest, guid, key, parts[i])
    end
end

local function same(value, parts)
    local actual = split(value)

    for i = 1, #parts do
        if actual[i] ~= parts[i] then
            return false
        end
    end

    return true
end

local function check_buffer()
    local sample = ValueType.new(guid)

    for i = 0, 3 do
        sample:write_dword(i * 4, 0xfedcba98 - i)
    end

    local ptr = sample:address()
    local dest = type(ptr) == "number" and sdk.to_ptr(ptr) or ptr
    local parts = split(sample)

    for i, key in ipairs(fields) do
        if sdk.get_native_field(dest, guid, key) ~= parts[i] then
            return false
        end
    end

    for i = 0, 3 do
        sample:write_dword(i * 4, 0)
    end

    write(dest, parts)
    return same(sample, parts)
end

local function value(s, key, args)
    if key:sub(1, 6) == "count_" then
        return s.text[key]
    end

    if sdk.to_int64(args[5]) & 0xffffffff ~= NONE then
        return nil
    end

    local role = sdk.to_int64(args[4]) & 0xffffffff
    if role == BOSS or role == CHILD then
        if key == "jp" then
            return s.text.jp
        end

        return s.text[key == "detail" and "boss_exp" or "extra"]
    end

    if role == NORMAL then
        return s.text[key == "forced" and "name" or key]
    end
end

local function begin(key, args)
    if pending then
        pending[key] = nil
    end

    -- System.Guid uses a caller-owned result buffer. The ID is in R8.
    local s = active[sdk.to_int64(args[3]) & 0xffffffff]
    if not s or s.failure then
        return
    end

    local parts = value(s, key, args)
    if parts then
        local storage = thread.get_hook_storage()
        storage.dest, storage.fields, storage.owner = sdk.to_int64(args[1]), parts, s
    end
end

local function finish(result)
    local storage = thread.get_hook_storage()
    local s = storage.owner
    if not s or active[s.ticket.id] ~= s then
        return result
    end

    if storage.dest == 0 or storage.dest ~= sdk.to_int64(result) then
        s.failure = "GUID result buffer changed"
        core.fail("quest enemy labels", s.failure)
        return result
    end

    local ok, err = pcall(write, result, storage.fields)
    if not ok then
        s.failure = err
        core.fail("quest enemy labels", err)
    end

    return result
end

-- The beta reads the boss row directly (0x4f7ef3). The base game checks saved discovery at 0x3e8bc30.
local function icon_setting(args)
    if pending then
        pending.setting = nil
    end

    local owner = active[sdk.to_int64(args[3]) & 0xffffffff]
    if owner and not owner.failure then
        args[4] = sdk.to_ptr(0)
    end
end

function labels.install()
    if installed ~= nil then
        return installed
    end

    installed = false

    for key in pairs(METHODS) do
        if not API[key] then
            return false
        end
    end

    guid = sdk.find_type_definition("System.Guid")
    enemy = sdk.find_type_definition("app.EnemyDef")
    setting = sdk.find_type_definition("app.IconUtil"):get_method(API.setting)
    if not (guid and enemy and setting and CATEGORY and NORMAL and BOSS and CHILD and NONE
        and core.guard("GUID buffer", check_buffer)) then
        return false
    end

    pending = { forced = true, setting = true }

    for k, pair in pairs(METHODS) do
        if pair[1] == "app.EnemyDef" then
            sdk.hook(enemy:get_method(API[k]), function(args)
                core.guard("quest enemy labels", begin, k, args)
            end, finish)
        end
    end

    sdk.hook(setting, icon_setting)
    installed = true
    return true
end

-- INVALID takes the empty return paths at 0xa2bfe32 and 0x3e8bbef.
function labels.prepared()
    if not labels.install() or INVALID ~= -1 then
        return nil, "enemy label hooks unavailable"
    end

    if pending then
        if pending.forced then
            enemy:get_method(API.forced):call(nil, INVALID, NORMAL, NONE)
        end

        if pending.setting then
            setting:call(nil, INVALID, false)
        end

        if next(pending) then
            return false
        end

        pending = nil
    end

    return true
end

function labels.ready(ticket)
    local s = active[ticket.id]
    return s and s.ticket == ticket and not s.failure and s.rows.data:call(API.icon) == s.icon
end

function labels.cleanup(ticket)
    local s = active[ticket.id]
    if s and s.ticket == ticket then
        if s.rows.data:call(API.icon) == s.icon then
            s.rows.data:call(API.set_icon, s.old_icon)
        end

        active[ticket.id] = nil
    end
end

local function prepare(ticket, rows, icon)
    assert(rows.data:get_field("_enemyId") == ticket.fixed and rows.count:get_field("_EnemyId") == ticket.fixed)
    assert((icon == 47 or icon == 57) and rows.data:get_field("_BossIconType") == icon)
    local text = {}
    local exists = sdk.find_type_definition("via.gui.message"):get_method(API.exists)
    local counter = sdk.find_type_definition("app.MessageDef"):get_method(API.counter)

    for key, field in pairs({ name = "_EnemyName", jp = "_JpEnemyName", detail = "_EnemyExp",
        extra = "_EnemyExtraName", boss_exp = "_EnemyBossExp" }) do
        local id = rows.data:get_field(field)
        if id and exists:call(nil, id) then
            text[key] = split(id)
        end
    end

    assert(text.name and text.jp and text.detail, "private enemy messages unavailable")

    for _, lang in ipairs({ "jp", "cn", "tw", "ko" }) do
        local id = counter:call(nil, rows.count:call(API["type_" .. lang]))
        assert(id and exists:call(nil, id), "counter unavailable")
        text["count_" .. lang] = split(id)
    end

    active[ticket.id] = {
        ticket = ticket,
        rows = rows,
        icon = icon,
        old_icon = rows.data:call(API.icon),
        text = text,
    }

    rows.data:call(API.set_icon, icon)
    assert(labels.ready(ticket), "private boss icon unavailable")
    local display = setting:call(nil, ticket.id, true)
    assert(display and display:get_field("category") == CATEGORY
        and display:get_field("iconType") == icon, "private boss icon hidden")
    local probe = enemy:get_method(API.forced):call(nil, ticket.id, NORMAL, NONE)
    assert(probe and labels.ready(ticket) and same(probe, text.name), "private name unavailable")
end

function labels.prepare(ticket, rows, icon)
    if not installed or not ticket or type(ticket.id) ~= "number" or ticket.id < 150 or not rows then
        return false
    end

    if active[ticket.id] then
        return labels.ready(ticket) and active[ticket.id].rows == rows and active[ticket.id].icon == icon
    end

    local ok, err = pcall(prepare, ticket, rows, icon)
    if not ok then
        labels.cleanup(ticket)
        return false, err
    end

    return true
end

return labels
