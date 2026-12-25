local core = require("ascendance.core")
local arrays = require("ascendance.enemy.arrays")
local decor = require("ascendance.quest.teostra.stage.decor")
local animals = {}
local active, installed

local st103 = core.enum("app.FieldDef.STAGE", "ST103")
local preview = core.enum("app.EnemyDef.CREATE_OPTION_BIT", "PREVIEW_ANIMAL")
local force = core.enum("app.EnemyDef.FLAG_BIT", "FORCE_CONTEXT")
local life = core.enum("app.EnemyDef.AI_STATE_ID", "LIFE")
local caution = core.enum("app.EnemyDef.AI_STATE_ID", "CAUTION")
local escape = core.enum("app.EnemyDef.AI_STATE_ID", "ESCAPE")
local exit = core.enum("app.EnemyDef.AI_INTERRUPT_ID", "EXIT")
local caution_table = core.enum("app.EnemyDef.BTABLE_ID", "CAUTION")
local escape_table = core.enum("app.EnemyDef.BTABLE_ID", "ESCAPE")
local sign_table = core.enum("app.EnemyDef.BTABLE_ID", "STATE_SIGN")
local exit_table = core.enum("app.EnemyDef.BTABLE_ID", "ENTRY_EXIT")
local enemy_key = core.enum("app.TARGET_ACCESS_KEY.CATEGORY", "ENEMY")
local unique = core.enum("app.EnemyDef.ESCAPE_CAUSE", "UNIQUE")
local feel = core.enum("app.EnemyDef.ESCAPE_CAUSE", "FEEL")

-- ST103 pop areas and lotteries, EmParamBasicAnimal._ElderDragonReaction.
local remove, warn, warn_remove, flee, leave = 1, 2, 3, 4, 5

local reaction = {
    [core.enum("app.EnemyDef.ID", "EM5001_10_0")] = warn,
    [core.enum("app.EnemyDef.ID", "EM5001_20_0")] = warn,
    [core.enum("app.EnemyDef.ID", "EM5005_00_0")] = warn,
    [core.enum("app.EnemyDef.ID", "EM5005_10_0")] = warn,
    [core.enum("app.EnemyDef.ID", "EM5202_10_0")] = remove,
    [core.enum("app.EnemyDef.ID", "EM5221_00_0")] = warn_remove,
    [core.enum("app.EnemyDef.ID", "EM5221_09_0")] = warn_remove,
    [core.enum("app.EnemyDef.ID", "EM5204_10_0")] = flee,
    [core.enum("app.EnemyDef.ID", "EM5204_19_0")] = flee,
    [core.enum("app.EnemyDef.ID", "EM5205_00_0")] = flee,
    [core.enum("app.EnemyDef.ID", "EM5216_10_0")] = flee,
    [core.enum("app.EnemyDef.ID", "EM5217_10_0")] = flee,
    [core.enum("app.EnemyDef.ID", "EM5220_00_0")] = flee,
    [core.enum("app.EnemyDef.ID", "EM5308_00_0")] = leave,
    [core.enum("app.EnemyDef.ID", "EM5313_00_0")] = leave,
}

local bindings = {
    spawn = { "app.cAnimalPopArea", "checkPopPositionInCullingDistance(app.EnemyDef.ID, via.vec3)" },
    destroy = { "app.cEnemyAnimalExtend", "destroy()" },
    start = { "app.cEnemyAnimalExtend", "startBegin()" },
    extend = { "app.cEnemyManageInfo", "get_Extend()" },
    animal = { "app.cEnemyExtendHolder", "get_Animal()" },
    updating = { "via.GameObject", "get_Update()" },
    skip = { "via.Transform", "get_FrameSkip()" },
    frame = { "via.Application", "get_FrameCount()" },
    context = { "app.cEnemyExtendBase", "get_Context()" },
    enemy = { "app.cEnemyContextHolder", "get_Em()" },
    species = { "app.cEnemyContext", "get_EmID()" },
    option = { "app.cEnemyContext", "checkCreateOptionBit(app.EnemyDef.CREATE_OPTION_BIT)" },
    stage = { "app.cEmModuleArea", "get_CurrentStageNo()" },
    field = { "app.MasterFieldManager", "get_CurrentStage()" },
    object = { "app.cGameContextHolder", "get_Object()" },
    transform = { "via.GameObject", "get_Transform()" },
    position = { "via.Transform", "get_Position()" },
    context_transform = { "app.cGameContextHolder", "get_Transform()" },
    context_position = { "app.cContextTransform", "get_Position()" },
    elapsed = { "ace.WorkRate", "getAppElapsedSecond()" },
    interrupt = { "app.cEmAIStateManager", "isExistInterrupt(app.EnemyDef.AI_INTERRUPT_ID, System.Boolean)" },
    state = { "app.cEmAIStateManager", "isExistState(app.EnemyDef.AI_STATE_ID, System.Boolean)" },
    previous = { "app.cEmAIStateManager", "get_PrevAIStateID()" },
    change = { "app.cEmAIStateManager", "requestChangeState(app.EnemyDef.AI_STATE_ID)" },
    request = { "app.cEmAIStateManager", "requestInterrupt(app.EnemyDef.AI_INTERRUPT_ID)" },
    table = { "app.cEmModuleBTable", "isExistBTable(app.EnemyDef.BTABLE_ID)" },
    fish = { "app.AnimalUtil", "isFish(app.EnemyDef.ID)" },
    leave = { "app.cEmModuleFishing", "requestExit()" },
    behind = { "app.AnimalUtil", "checkBackSideOfCamera(via.vec3)" },
    far = { "app.AnimalUtil", "checkDistanceOutOfCamera(via.vec3, System.Single)" },
    flag = { "app.cEnemyContext", "onFlagBit(app.EnemyDef.FLAG_BIT)" },
    repop = { "app.cEnemyContext", "requestChangeRepopState()" },
    unique = { "app.cEnemyExtendBase", "isEscape_Unique(app.cEnemyNoticeEscapeDetectorAttribute)" },
    em5205 = { "app.cEm5205_00Extend", "isEscape_Unique(app.cEnemyNoticeEscapeDetectorAttribute)" },
    em5217 = { "app.cEm5217Extend", "isEscape_Unique(app.cEnemyNoticeEscapeDetectorAttribute)" },
    cause = { "app.cEmModuleEscape",
        "requestCause(app.EnemyDef.ESCAPE_CAUSE, app.TARGET_ACCESS_KEY, System.Nullable`1<via.vec3>, System.Nullable`1<via.vec3>)" },
    nearby = { "app.EnemyManager", "findEnemyList_CharacterValid_Range(via.vec3, System.Single)" },
    holder = { "app.cEnemyManageInfo", "get_Context()" },
    key = { "app.TargetAccessKeyUtil", "makeTargetAccessKey(via.GameObject)" },
    result = { "app.cEnemyUniqueEscapeResult_Target", ".ctor(app.TARGET_ACCESS_KEY)" },
}

local api = core.api(bindings)
local methods = {}

local function admitted(s)
    if active ~= s or s.failure or not core.same(s.behavior.holder, s.holder) or s.current() ~= true
        or s.field:call(api.field) ~= st103 then
        return false
    end

    local enemy = s.holder:call(api.enemy)
    if not core.same(enemy, s.enemy) or not enemy:get_type_definition():is_a("app.cEnemyContext") then
        return false
    end

    local area = enemy:get_field("Area")
    return area ~= nil and area:call(api.stage) == st103
end

local function target(holder)
    local enemy = holder and holder:call(api.enemy)
    if not (enemy and enemy:get_type_definition():is_a("app.cEnemyContext")) then
        return
    end

    local id = enemy:call(api.species)
    local mode = reaction[id]
    local area = mode and enemy:get_field("Area")
    if area and not enemy:call(api.option, preview) and area:call(api.stage) == st103 then
        return enemy, id, mode
    end
end

local function forget(s, args)
    s.records[sdk.to_int64(args[2])] = nil
end

-- Base 0x93d8dbf is the sole caller, immediately before the beta zone check at 0x460b7b.
local function spawn(s, args)
    local area = sdk.to_managed_object(args[2])
    if area and area:get_type_definition():is_a("app.cAnimalPopArea") and area:get_field("_StageId") == st103 then
        local vector = sdk.to_valuetype(args[4], "via.vec3")
        local position = Vector3f.new(vector:read_float(0), vector:read_float(4), vector:read_float(8))
        if s.inZone(position) then
            thread.get_hook_storage().blocked = s
        end
    end
end

local function spawned(s, value)
    if thread.get_hook_storage().blocked == s and admitted(s) then
        return sdk.to_ptr(0)
    end

    return value
end

local function visible_position(holder)
    return holder:call(api.context_transform):call(api.context_position)
end

local function vanish(s, holder, enemy)
    local pos = visible_position(holder)
    if (methods.behind:call(nil, pos) or methods.far:call(nil, pos, 50)) and admitted(s) then
        enemy:call(api.flag, force)
        enemy:call(api.repop)
        return true
    end
end

local function ready(list, id)
    return list and id < arrays.length(list) and arrays.entry(list, id) ~= nil
end

local function react(s, record, mode, holder, enemy)
    assert(enemy:get_type_definition():is_a("app.cEnemyContext"))
    local ai = enemy:get_field("AIStateManager")
    if not ai or ai:call(api.interrupt, exit, true) then
        return
    end

    assert(ai:get_type_definition():is_a("app.cEmAIStateManager"))
    local tables = enemy:get_field("BTable")

    if mode == warn or mode == warn_remove then
        if tables:call(api.table, caution_table) and ai:call(api.state, life, true)
            and ready(ai:get_field("_AIStates"), caution) and admitted(s) then
            ai:call(api.change, caution)
            record.pending = false
        end

        if mode == warn_remove and ai:call(api.state, caution, true) and vanish(s, holder, enemy) then
            record.pending = false
        end
    elseif mode == remove then
        vanish(s, holder, enemy)
    elseif mode == flee then
        if ai:call(api.previous) == escape and tables:call(api.table, escape_table) and vanish(s, holder, enemy) then
            record.pending = false
        end
    elseif mode == leave and (tables:call(api.table, sign_table) or tables:call(api.table, exit_table)) and admitted(s) then
        if methods.fish:call(nil, record.id) then
            enemy:get_field("Fishing"):call(api.leave)
        elseif ready(ai:get_field("_AIInterrputs"), exit) then
            ai:call(api.request, exit)
            record.pending = false
        end
    end
end

-- via.TransformFrameSkip names the frames left out: Odd 1, Even 2.
local function updated(holder, frame)
    local obj = holder:call(api.object)
    if not obj or not obj:call(api.updating) then
        return false
    end

    local skip = obj:call(api.transform):call(api.skip)
    return skip == 0 or frame & 1 ~= skip & 1
end

-- cEnemyAnimalExtend.updateEnd 0x54ffb7c samples once a second, then retries pending reactions each frame.
local function update(s, actor, frame)
    local holder = actor:call(api.context)
    local enemy, id, mode = target(holder)
    local key = actor:get_address()

    if not (enemy or s.records[key]) or not updated(holder, frame) then
        return
    end

    if not enemy then
        s.records[key] = nil
        return
    end

    local record = s.records[key]
    if not record or record.id ~= id or record.holder ~= holder:get_address() then
        record = { id = id, holder = holder:get_address(), elapsed = 0 }
        s.records[key] = record
    end

    record.elapsed = string.unpack("f", string.pack("f", record.elapsed + methods.elapsed:call(nil)))
    if record.elapsed >= 1 then
        record.elapsed = 0
        local obj = holder:call(api.object)
        local transform = obj and obj:call(api.transform)
        if transform and s.inZone(transform:call(api.position)) then
            record.pending = true
        end
    end

    if record.pending then
        react(s, record, mode, holder, enemy)
    end
end

-- An animal joins this list in its first doUpdateBegin (0x9445a59), before any updateEnd (0x780b920).
local function sweep(s)
    local list = s.manager:get_field("_EnemyCharacterValidList")
    local rows, frame = list:get_field("_Array"), methods.frame:call(nil)

    for i = 0, list:get_field("_Count") - 1 do
        local info = arrays.entry(rows, i)
        local extend = info and info:call(api.extend)
        local actor = extend and extend:call(api.animal)

        if actor then
            update(s, actor, frame)
        end
    end
end

function animals.step()
    local s = active
    if s and s.ready and not s.failure then
        local ok, reason = pcall(sweep, s)
        if not ok then
            s.failure = reason
            core.fail("Teostra wildlife", reason)
        end
    end
end

-- Only mcAccept.updateMain passes no detector (0x99bf4dd). Em5217 calls the base method again.
local function query(s, args)
    local key = sdk.to_int64(args[1])
    if s.frames[key] or sdk.to_int64(args[3]) ~= 0 then
        return
    end

    local actor = sdk.to_managed_object(args[2])
    if not actor:get_type_definition():is_a("app.cEnemyAnimalExtend") then
        return
    end

    local holder = actor:call(api.context)
    local enemy, _, mode = target(holder)
    if mode == flee and enemy:get_type_definition():is_a("app.cEnemyContext") then
        local module = enemy:get_field("Escape")
        if module and module:get_type_definition():is_a("app.cEmModuleEscape") then
            local frame = { key = key, holder = holder, module = module }
            thread.get_hook_storage().query = frame
            s.frames[key] = frame
        end
    end
end

local function nearby(s, position)
    local list = s.manager:call(api.nearby, position, 50)
    local count = list and arrays.length(list) or 0
    for i = 0, count - 1 do
        local info = arrays.entry(list, i)
        if info and core.same(info:call(api.holder), s.holder) then
            return true
        end
    end
end

-- mcAccept.updateMain 0x5649776 checks the elder only after the native unique result is empty.
local function queried(s, value)
    local frame = thread.get_hook_storage().query
    if not frame or s.frames[frame.key] ~= frame then
        return value
    end

    s.frames[frame.key] = nil

    if not s.ready or s.failure or sdk.to_int64(value) ~= 0 then
        return value
    end

    local position = visible_position(frame.holder)
    if not nearby(s, position) or not admitted(s) then
        return value
    end

    local object = s.holder:call(api.object)
    local key = object and methods.key:call(nil, object)
    if not key or key:get_field("Category") ~= enemy_key or key:get_field("UniqueIndex") < 0 then
        return value
    end

    local dest = visible_position(s.holder)
    local offset = Vector3f.new(dest.x - position.x, dest.y - position.y, dest.z - position.z)
    local result = assert(sdk.create_instance("app.cEnemyUniqueEscapeResult_Target", true))
    assert(result:get_type_definition():is_a("app.cEnemyUniqueEscapeResult_Base"))
    result:call(api.result, key)
    result:set_field("_TargetPos", core.nullable_vec3(dest))
    result:set_field("_ToTargetDirection", core.nullable_vec3(offset))
    frame.result, frame.index = result:add_ref(), key:get_field("UniqueIndex")
    s.frames[frame.key] = frame
    return sdk.to_ptr(result:get_address())
end

-- 0xc0c77c and 0xc0c84e use FEEL times when both elder overrides are negative, as in all six species.
local function cause(s, args)
    local frame = s.frames[sdk.to_int64(args[1])]
    if frame and frame.result and sdk.to_int64(args[3]) == unique and frame.module:get_address() == sdk.to_int64(args[2]) then
        local key = sdk.to_valuetype(args[4], "app.TARGET_ACCESS_KEY")
        if key:get_field("Category") == enemy_key and key:get_field("UniqueIndex") == frame.index then
            -- The caller has copied the entire result onto its stack by 0x99bf57e.
            s.frames[frame.key] = nil
            frame.result:release()

            if s.ready and not s.failure then
                args[3] = sdk.to_ptr(feel)
            end
        end
    end
end

local function hook(key, before, after)
    sdk.hook(methods[key], function(args)
        local s = active
        if s and (before == cause or (s.ready and not s.failure)) then
            local ok, reason = pcall(before, s, args)
            if not ok then
                s.failure = reason
                core.fail("Teostra wildlife", reason)
            end
        end
    end, after and function(value)

        local s = active
        if s and (after == queried or (s.ready and not s.failure)) then
            local ok, result = pcall(after, s, value)
            if ok then
                return result
            end

            s.failure = result
            core.fail("Teostra wildlife", result)
        end

        return value
    end)
end

local function install()
    for key, pair in pairs(bindings) do
        assert(api[key], "Missing Teostra wildlife binding " .. key)
        methods[key] = assert(sdk.find_type_definition(pair[1]):get_method(api[key]))
    end

    assert(st103 == 2 and preview == 11 and force == 40 and life == 1 and caution == 4 and escape == 6 and exit == 25)
    assert(caution_table == 17 and escape_table == 13 and sign_table == 25 and exit_table == 12)
    assert(unique == 7 and feel == 4 and enemy_key)
    decor.install()
    hook("spawn", spawn, spawned)
    hook("start", forget)
    hook("destroy", forget)
    hook("unique", query, queried)
    hook("em5205", query, queried)
    hook("em5217", query, queried)
    hook("cause", cause)
end

function animals.install()
    if installed == nil then
        local ok, reason = pcall(install)
        installed = ok or reason
    end

    if installed ~= true then
        return nil, installed
    end

    return true
end

function animals.bind(behavior, inZone, current)
    if installed ~= true or active or not behavior or not behavior.holder or type(inZone) ~= "function" or type(current) ~= "function" then
        return nil, "Invalid Teostra wildlife owner"
    end

    local manager = sdk.get_managed_singleton("app.EnemyManager")
    local field = sdk.get_managed_singleton("app.MasterFieldManager")
    local enemy = behavior.holder:call(api.enemy)
    if not manager or not field or not enemy or enemy:call(api.species) ~= 161 then
        return nil, "Teostra wildlife context unavailable"
    end

    active = {
        behavior = behavior,
        holder = behavior.holder,
        enemy = enemy,
        inZone = inZone,
        current = current,
        manager = manager,
        field = field,
        records = {},
        frames = {},
    }

    local ok, reason = pcall(decor.bind, active, admitted)
    if ok then
        ok, reason = animals.update(behavior)
    end

    if not ok then
        local clean, problem = animals.unbind(behavior)
        return nil, clean and reason or problem
    end

    return true
end

local function refresh(s)
    s.ready = admitted(s)
    if not s.ready then
        s.records = {}
    end

    decor.update(s)
end

function animals.update(behavior)
    local s = active
    if not s or s.behavior ~= behavior or s.failure then
        return nil, s and s.failure or "Teostra wildlife owner changed"
    end

    local ok, reason = pcall(refresh, s)
    if not ok then
        s.ready, s.failure = false, reason
        return nil, reason
    end

    return true
end

function animals.unbind(behavior)
    local s = active
    if s then
        if s.behavior ~= behavior then
            return nil, "Teostra wildlife owner changed"
        end

        s.ready = false
        local ok, reason = pcall(decor.unbind, s)
        if not ok then
            return nil, reason
        end

        active = nil

        for _, frame in pairs(s.frames) do
            if frame.result then
                frame.result:release()
            end
        end
    end

    return true
end

return animals
