local core = require("ascendance.core")
local heat = {}
local active, installed
local put, get, param

local methods = {
    hit = { "app.HunterCharacter", "evSeonsorHit_PassiveHitProcess(app.SensorHitInfo)" },
    update = { "app.cHunterSlipDamage", "update(System.Single, app.HunterCharacter, app.cHunterStatus)" },
    reset = { "app.cHunterSlipDamage", "reset()" },
    object = { "via.Component", "get_GameObject()" },
    index = { "via.physics.RequestSetColliderUserData", "get_RequestSetIndex()" },
    status = { "app.HunterCharacter", "get_HunterStatus()" },
    slip = { "app.cHunterStatus", "get_SlipDamage()" },
    master = { "app.cHunterStatus", "get_IsMaster()" },
    health = { "app.cHunterStatus", "get_Health()" },
    manager = { "app.cHunterHealth", "get_HealthMgr()" },
    hp = { "app.cHealthManager", "get_Health()" },
    skill = { "app.cHunterStatus", "get_HunterSkill()" },
    level = { "app.cHunterSkill", "getSkillLevel(app.HunterDef.Skill, System.Boolean, System.Boolean)" },
    music = { "app.cHunterSkill", "get_Wp05MusicSkill()" },
    timer = { "app.cWp05MusicSkill", "getSkillTimer(app.Wp05Def.WP05_MUSIC_SKILL_TYPE)" },
    check = { "app.HunterCharacter", "checkHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    riding = { "app.HunterCharacter", "get_IsPorterRiding()" },
    flag = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    rider = { "app.HunterCharacter", "get_RiderMotionCtrl()" },
    posture = { "app.mcPorterRiderMotionControl", "setOnContinueFlag(app.PorterRideDef.POSTURE_STATE)" },
    stop = { "app.HunterCharacter", "onHunterStatusFlag(app.HunterDef.STATUS_FLAG)" },
    damage = {
        "app.cHunterHealth",
        "requestDamage(app.HunterCharacter, System.Single, System.Single, System.Boolean, System.Boolean, System.Boolean, System.Boolean, System.Boolean, System.Boolean)",
    },
}

local api = core.api(methods)
local noHit = core.enum("app.HunterDef.CONTINUE_FLAG", "NO_HIT")
local advisor = core.enum("app.HunterDef.CONTINUE_FLAG", "IS_ADVISOR")
local storm = core.enum("app.HunterDef.CONTINUE_FLAG", "SAND_STORM")
local pose = core.enum("app.PorterRideDef.POSTURE_STATE", "SAND_STORM")
local stop = core.enum("app.HunterDef.STATUS_FLAG", "HEALTH_STOP_AUTO_RECOVER")
local adaptability = core.enum("app.HunterDef.Skill", "HunterSkill_144")
local terrain = core.enum("app.Wp05Def.WP05_MUSIC_SKILL_TYPE", "DISABLE_TERRAIN_DMG")

local function single(x)
    return (string.unpack("<f", string.pack("<f", x)))
end

local function allowed(lease)
    local b = lease.b
    return b.running and not b.failure and b.character == lease.character and b.object == lease.object and b.allowed()
end

-- SensorHitInfo lives on the stack at 0x87dce00. Read its three references in the callback.
local function pointer(address, field)
    return sdk.to_valuetype(sdk.to_ptr(address + field), "System.UInt64"):read_qword(0)
end

local function collect(lease, args)
    local info = sdk.to_int64(args[3])
    if pointer(info, put) ~= lease.source then
        return
    end

    local user = sdk.to_managed_object(pointer(info, param))
    if not user or user:get_type_definition():get_full_name() ~= "app.col_user_data.SensorParamPlSlipDamage"
        or user:get_field("_Type") ~= 303 then
        return
    end

    local index = user:call(api.index)
    if (index ~= 15 and index ~= 16) or not allowed(lease) then
        return
    end

    local hunter = sdk.to_managed_object(args[2])
    local target = hunter:call(api.object)
    if not target or pointer(info, get) ~= target:get_address() then
        return
    end

    local status = hunter:call(api.status)
    local slip = status:call(api.slip)
    local key = slip:get_address()
    local entry = lease.hits[key]
    if not entry or entry.hunter ~= hunter:get_address() or entry.status ~= status:get_address() then
        entry = { hunter = hunter:get_address(), status = status:get_address(), elapsed = 0 }
        lease.hits[key] = entry
    end

    -- 0xb5ab19 and 0xb5d288 share one timer across both barrier levels.
    entry.damage = user:get_field("_DamageValue") * user:get_field("_DamageExRate")
    entry.interval = user:get_field("_DamageInterval")
    entry.request = true
end

local function blocked(hunter, status, health)
    if health:call(api.manager):call(api.hp) <= 0 or hunter:call(api.check, advisor)
        or not hunter:call(api.riding) and hunter:call(api.check, noHit) then
        return true
    end

    -- 0x55fa7c5 checks the horn song and skills. Cool Drink is checked separately at 0x55fb283.
    local skill = status:call(api.skill)
    return skill:call(api.level, adaptability, true, true) > 2
        or skill:call(api.music):call(api.timer, terrain) > 0
end

local function apply(lease, key, entry, args)
    if not entry.request or sdk.to_int64(args[4]) ~= entry.hunter or sdk.to_int64(args[5]) ~= entry.status or not allowed(lease) then
        lease.hits[key] = nil
        return
    end

    entry.request = false
    local hunter, status = sdk.to_managed_object(args[4]), sdk.to_managed_object(args[5])
    local health = status:call(api.health)
    if blocked(hunter, status, health) then
        entry.elapsed = 0
        return
    end

    local master = status:call(api.master)
    if master then
        entry.elapsed = single(entry.elapsed + sdk.to_float(args[3]))
        if entry.elapsed >= entry.interval then
            entry.elapsed = single(entry.elapsed - entry.interval)
            health:call(api.damage, hunter, entry.damage, 1.0, false, false, false, false, true, false)
        end
    end

    -- Both paths set SAND_STORM at 0x55fa822 and 0x55fcc75.
    hunter:call(api.flag, storm)
    hunter:call(api.rider):call(api.posture, pose)

    if master then
        hunter:call(api.stop, stop)
    end
end

local function run(lease, fn, ...)
    local ok, reason = pcall(fn, lease, ...)
    if not ok then
        lease.b.failure = tostring(reason)
        lease.hits = {}
        core.fail("Teostra heat", reason)
    end
end

local function hit(args)
    local lease = active
    if lease and lease.b.running then
        run(lease, collect, args)
    end
end

local function update(args)
    local lease = active
    if lease then
        local key = sdk.to_int64(args[2])
        local entry = lease.hits[key]
        if entry then
            run(lease, apply, key, entry, args)
        end
    end
end

local function reset(args)
    local lease = active
    local entry = lease and lease.hits[sdk.to_int64(args[2])]
    if entry then
        entry.request = false
    end
end

function heat.install()
    if installed then
        return true
    end

    for name, pair in pairs(methods) do
        assert(api[name], pair[2])
    end

    assert(noHit and advisor and storm and pose and stop and adaptability and terrain)
    local info = assert(sdk.find_type_definition("app.SensorHitInfo"))
    put = info:get_field("<PutObj>k__BackingField"):get_offset_from_base()
    get = info:get_field("<GetObj>k__BackingField"):get_offset_from_base()
    param = info:get_field("<UserData>k__BackingField"):get_offset_from_base()
    assert(put == 0x20 and get == 0x28 and param == 0x40)
    core.shared_pre(methods.hit[1], api.hit, hit)
    core.shared_pre(methods.update[1], api.update, update)
    core.shared_pre(methods.reset[1], api.reset, reset)
    installed = true
    return true
end

function heat.bind(b, character)
    assert(installed and not active and b.character == character and b.object)
    active = { b = b, character = character, object = b.object, source = b.object:get_address(), hits = {} }
    return true
end

function heat.unbind(b)
    if active and active.b == b then
        active = nil
        return true
    end

    return false
end

return heat
