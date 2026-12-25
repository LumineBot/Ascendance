local core = require("ascendance.core")
local identity = require("ascendance.enemy.identity")
local text = {}

local path = "ascendance/araketa/messages.msg"

local bindings = {
    path = { "via.ResourceHolder", "get_ResourcePath()" },
    messages = { "app.user_data.QuestData", "get_QuestMsg()" },
    title = { "app.user_data.QuestData.cQuestMsg", "get_TitleMsg()" },
    client = { "app.user_data.QuestData.cQuestMsg", "get_ClientNameMsg()" },
    detail = { "app.user_data.QuestData.cQuestMsg", "get_DetailMsg()" },
    exists = { "via.gui.message", "isExistGuid(System.Guid)" },
    named = { "via.gui.message", "getGuidByName(System.String)" },
    available = { "via.gui.message", "isExistName(System.String)" },
    data = { "app.EnemyDef", "Data(app.EnemyDef.ID)" },
    quest = { "app.EnemyDef", "QuestData(app.EnemyDef.ID)" },
    name = { "app.EnemyDef", "Name(app.EnemyDef.ID, app.EnemyDef.ROLE_ID, app.EnemyDef.LEGENDARY_ID)" },
    explain = { "app.EnemyDef", "Explain(app.EnemyDef.ID, app.EnemyDef.ROLE_ID, app.EnemyDef.LEGENDARY_ID)" },
}

local API = core.api(bindings)
local normal = core.enum("app.EnemyDef.ROLE_ID", "NORMAL")
local boss = core.enum("app.EnemyDef.ROLE_ID", "BOSS")
local none = core.enum("app.EnemyDef.LEGENDARY_ID", "NONE")

local fields = {
    _JpEnemyName = "JP_NAME",
    _EnemyName = "NAME",
    _EnemyExp = "EXP",
    _EnemyExtraName = "EXTRA_NAME",
    _EnemyBossExp = "BOSS_EXP",
}

local current

local function same(a, b)
    if not a or not b then
        return false
    end

    for offset = 0, 12, 4 do
        if a:read_dword(offset) ~= b:read_dword(offset) then
            return false
        end
    end

    return true
end

local function load(s)
    for k, pair in pairs(bindings) do
        assert(API[k], "missing text binding " .. k)
        s[k] = sdk.find_type_definition(pair[1]):get_method(API[k])
    end

    assert(normal and boss and none, "missing enemy roles")
    s.resource = assert(sdk.create_resource("via.gui.MessageResource", path), path):add_ref()
    s.holder = assert(s.resource:create_holder("via.gui.MessageResourceHolder"), path):add_ref()
    local actual = assert(s.holder:call(API.path))
    assert(actual:lower():gsub("\\", "/"):gsub("^natives/stm/", ""):gsub("%.23$", "") == path, actual)
end

local function resolves(s, name, id)
    return id and s.available:call(nil, name) and s.exists:call(nil, id) and same(id, s.named:call(nil, name))
end

local function check_roles(s)
    local id, row = s.ticket.id, s.rows.data
    return core.same(s.data:call(nil, id), row) and core.same(s.quest:call(nil, id), s.rows.quest)
        and same(s.name:call(nil, id, normal, none), row:get_field("_EnemyName"))
        and same(s.name:call(nil, id, boss, none), row:get_field("_EnemyExtraName"))
        and same(s.explain:call(nil, id, normal, none), row:get_field("_EnemyExp"))
        and same(s.explain:call(nil, id, boss, none), row:get_field("_EnemyBossExp"))
end

local function prepare(s)
    if not s.holder then
        load(s)
    end

    for key, label in pairs(fields) do
        local name = "EnemyText_MR_" .. label .. "_EM0167_00_0"
        local id = s.rows.data:get_field(key)
        if not resolves(s, name, id) then
            local pending = id ~= nil and (not s.available:call(nil, name) or not s.exists:call(nil, id))
            return false, "Araketa message unavailable " .. key, pending
        end
    end

    assert(s.lookup.install() and s.labels.install(), "private enemy bindings unavailable")
    assert(s.lookup.prepare(s.ticket, s.rows), "Araketa lookup unavailable")
    s.bound = true
    assert(s.labels.prepare(s.ticket, s.rows, 57))
    s.labeled = true
    assert(check_roles(s), "Araketa name or explanation mismatch")
    return true
end

function text.cleanup(ticket)
    local s = current
    if not s or s.ticket ~= ticket then
        return false
    end

    if s.labeled then
        s.labels.cleanup(ticket)
    end

    if s.bound then
        s.lookup.cleanup(ticket)
    end

    if s.holder then
        s.holder:release()
    end

    if s.resource then
        s.resource:release()
    end

    current = nil
    return true
end

function text.ready(ticket)
    local s = current
    return s ~= nil and s.ticket == ticket and s.rows == ticket.rows and s.labeled == true and s.labels.ready(ticket) == true
end

function text.prepare(ticket, labels, lookup)
    if not ticket or ticket.fixed ~= identity.fixed or not ticket.rows or not ticket.rows.data or not labels or not lookup then
        return false, "missing Araketa text owner"
    end

    if current then
        if current.ticket ~= ticket or current.rows ~= ticket.rows or current.lookup ~= lookup or current.labels ~= labels then
            return false, "Araketa messages in use"
        end

        if current.labeled then
            return text.ready(ticket)
        end
    else
        current = { ticket = ticket, rows = ticket.rows, labels = labels, lookup = lookup }
    end

    -- Message registration can finish after the resource holder is created.
    local ok, ready, reason, pending = pcall(prepare, current)
    if not ok then
        text.cleanup(ticket)
        return false, ready
    end

    return ready, reason, pending
end

function text.validate(ticket, quest)
    local s = current
    if not text.ready(ticket) or not quest or not check_roles(s) then
        return false, "Araketa text unavailable"
    end

    local messages = quest:call(API.messages)

    for key, suffix in pairs({ title = "100", client = "101", detail = "102" }) do
        if not messages or not resolves(s, "Mission810000_MR_" .. suffix, messages:call(API[key])) then
            return false, "quest message unavailable " .. key
        end
    end

    for _, name in ipairs({ "Mission_Quest4100", "Mission_Quest5200", "NpcName_NN_86" }) do
        if not s.available:call(nil, name) then
            return false, "missing message reference " .. name
        end
    end

    return true
end

return text
