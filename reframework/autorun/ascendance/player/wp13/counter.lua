local core = require("ascendance.core")
local kit = require("ascendance.kit")
local weapon = require("ascendance.player.wpcommon.weapon")
local motions = require("ascendance.motions")
local shot = require("ascendance.player.wp13.counter_shot")
local counter = {}

local API = core.api {
    judge = { "app.btable.PlCommand.cWp13CheckAttack00_01Judge", "judge(app.cPlayerBTableCommandWork, app.btable.PlCommand.cOptionArg)" },
    charge = { "app.Wp13_Export", "table_5e705c28_acdf_7120_e635_25fe8686d9ed(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    fire = { "app.Wp13_Export", "table_c0057255_ba88_8109_d0d7_7a14ac68e3b2(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    dodge = { "app.Wp13_Pack_Export", "table_cd1d5407_4a6e_43df_b73f_2c31daeca3ae(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    follow = { "app.Wp13_Export", "table_7f4f24b4_1b36_7334_dcd8_6ebe1f541bed(ace.btable.cCommandWork, ace.btable.cOperatorWork)" },
    owner = { "app.cPlayerBTableCommandWork", "get_Character()" },
    execute = { "app.cPlayerBTableCommandWork", "get_ExecuteMode()" },
    reload_enter = { "app.Wp13Action.cCatchAmmoReload", "doEnter()" },
    reload_tick = { "app.Wp13Action.cCatchAmmoReload", "doUpdate()" },
    start = { "app.PlayerCommonAction.cHunterActionSingleMotionBase", "doEnter()" },
    carrier_enter = { "app.Wp13Action.cShootBase", "doEnter()" },
    carrier_tick = { "app.Wp13Action.cShootBase", "doUpdate()" },
    shoot_enter = { "app.WpGunActions.cShootBase", "doEnter()" },
    shoot_tick = { "app.WpGunActions.cShootBase", "doUpdate()" },
    launch = { "app.WpGunActions.cShootBase", "shootShell()" },
    target = { "app.cHunterActionArg", "get_StartShootTargetPos()" },
    sight = { "app.cHunterActionArg", "get_SightPos()" },
    muzzle = { "app.cHunterWpGunHandling", "getMazzlePos()" },
    dir = { "app.cHunterActionBase", "calcSightDir(System.Boolean, System.Nullable`1<System.UInt32>, System.Single)" },
    motion = { "app.HunterCharacter", "get_HunterMot()" },
    basic = { "app.HunterCharacter.cMotionSupporter", "get_BaseBasicMotionSeq()" },
    phase = { "app.motion_track.HunterBasic", "get_MotionPhase()" },
    state = { "app.cHunterWeaponHandlingBase", "get_ParryState()" },
    hit = { "app.cHunterWeaponHandlingBase", "onParryHit(app.HunterDef.PARRY_STATE, via.GameObject, via.vec3)" },
    success = { "app.cHunterWeaponHandlingBase", "onParrySuccess(app.HunterDef.PARRY_STATE)" },
    master = { "app.cHunterWp13Handling", "doUpdateMaster()" },
    reserve = { "app.cHunterWp13Handling", "doUpdateReserve()" },
    init = { "app.cHunterWp13Handling", "resetForInit(System.Boolean)" },
    mission = { "app.cHunterWp13Handling", "resetForMission()" },
    equip = { "app.cHunterWp13Handling", "setUpEquipAmmo(System.Int32, app.ArtianDef.PERFORMANCE_TYPE, app.ArtianDef.BONUS_ID[])" },
}

local normal = core.enum("app.HunterDef.BTABLE_EXECUTE_MODE", "NORMAL")
local ready = core.enum("app.btable.PlCommand.cWp13CheckAttack00_01Judge.ATTACK00_01_TYPE", "CATCH_AMMO")
local empty = core.enum("app.btable.PlCommand.cWp13CheckAttack00_01Judge.ATTACK00_01_TYPE", "ARERE")
local ended = core.enum("ace.ActionDef.UPDATE_RESULT", "END")
local second = core.enum("app.HunterDef.ACTION_PHASE", "PHASE_2")
local hit = core.enum("app.HunterDef.PARRY_STATE", "HIT")
local success = core.enum("app.HunterDef.PARRY_STATE", "SUCCESS")
local recoil = core.enum("app.HunterDef.PARRY_STATE", "RECOIL")
local critical = core.enum("app.GunnerTargetRange.TYPE", "CRITICAL")
local outside = core.enum("app.GunnerTargetRange.TYPE", "OUT")
local vec3 = sdk.find_type_definition("via.vec3")
local filter = ValueType.new(sdk.find_type_definition("System.Nullable`1<System.UInt32>"))
local clock = sdk.find_type_definition("ace.WorkRate"):get_method(core.API.frame_seconds)
local single = sdk.find_type_definition("app.PlayerCommonAction.cHunterActionSingleMotionBase"):get_method(API.start)
local shoot = sdk.find_type_definition("app.WpGunActions.cShootBase")
local enter, update = shoot:get_method(API.shoot_enter), shoot:get_method(API.shoot_tick)
local stance = kit.set("cIdle", "cMove", "cMoveTurn", "cMoveStop", "cAimIdle", "cAimWalk", "cAimWalkStop")
local start, fire = "cParryShotStart", "cParryShot"
local capacity_part = core.enum("app.CustomizeItemID.ID", "CI_006")
local recovery_part = core.enum("app.CustomizeItemID.ID", "CI_007")
local waiting = {}

-- BowgunCustomizeItemData and setUpEquipAmmo (0xaf79632, 0xaf79659).
local function magazine(gun, param)
    local max, rate = param.MaxParryAmmo, 1
    local parts = gun:get_field("_CustomizeID")
    for i = 0, (parts and parts:get_size() or 0) - 1 do
        local id = parts:read_dword(0x20 + 4 * i)
        if id == capacity_part then
            max = max + 1
        elseif id == recovery_part then
            rate = 1.2
        end
    end

    return { ammo = max, max = max, time = param.ReloadParryAmmoTime, reload = param.ReloadParryAmmoTime, rate = rate }
end

local function ammo(wp, p)
    local current = wp.counter
    if current and core.same(current.handling, p.handling) then
        return current
    end

    wp.counter = {
        handling = p.handling,
        stock = waiting[p.handling:get_address()] or magazine(p.handling, wp.data.param),
        state = 0,
    }

    return wp.counter
end

-- cTimeChargeAmmoBase.addReloadTime (0x8f3780), doUpdateMaster and doUpdateReserve.
local function recharge(id, rate)
    local stock = waiting[id]
    stock.time = stock.time + clock:call(nil) * stock.rate * rate
    if stock.time >= stock.reload then
        stock.ammo = stock.ammo + 1
        if stock.ammo == stock.max then
            stock.time = stock.reload
            waiting[id] = nil
        else
            stock.time = 0
        end
    end
end

-- cWp13CheckAttack00_01Judge (0xf56044). The base game's loaded case selects our startup carrier.
local function judge(wp, p, args)
    local work = sdk.to_managed_object(args[3])
    if work:call(API.execute) ~= normal or not core.same(work:call(API.owner), p.hunter) or not wp.counter_enabled(p) then
        return
    end

    local now = core.look(p)
    if not wp.row(now, start) then
        return 0
    end

    local _, cancel = wp.tracks(now)
    local pre = wp.parts.pre_open(now, cancel, "PARRY_SHOT_START")
    local open = not wp.state.name and stance[wp.state.class] or wp.parts.open(now, cancel, "PARRY_SHOT_START")

    if wp.burst or wp.upper_chaser then
        pre, open = wp.shot_window(now, "PARRY_SHOT_START", pre, open)
    end

    local command = sdk.to_managed_object(args[2])
    local pressed = core.command(p, "ATTACK_00_01")
    command:set_field("isPreCancel", pre and pressed)

    if open and pressed then
        return ammo(wp, p).stock.ammo > 0 and ready or empty
    end

    return 0
end

function counter.select(wp, p, class)
    if class == "cCatchAmmoReload" and wp.counter_enabled(p) then
        return start, { motion = 120 }
    end
end

-- Wp13.table_401ad2a4 and the cParryShot branch at 0xa24dcd both give dodge first priority.
local function route(wp, p, args, s)
    local work = sdk.to_managed_object(args[3])
    if work:call(API.execute) ~= normal or not core.same(work:call(API.owner), p.hunter) then
        return
    end

    local owner, op = sdk.to_managed_object(args[2]), sdk.to_managed_object(args[4])
    if owner:get_field("_ImportTable_2"):call(API.dodge, work, op) then
        return 1
    elseif s.name == fire then
        return owner:call(API.follow, work, op) and 1 or 0
    elseif s.release and not wp.pending then
        return wp.start(core.look(p), fire, wp.below, { carrier = "cShootMiddle", motion = 122 }) and 1 or 0
    end

    return 0
end

-- cParryShotStart.doUpdate (0xa916820). Either attack button holds the loop.
local function charge(wp, p, s)
    if wp.dash and wp.dash.starting then
        return 0
    end

    if wp.arg(p):call(wp.api.aim) then
        wp.adjust(p, s.action:call(API.dir, false, filter, 0.5))
        p.hunter:call(wp.api.turn, 1.0)
    end

    if s.motion == 120 then
        if motions.over(p) then
            wp.play(p, s, 121)
        end

        return 0
    end

    s.charge = math.max(0, s.charge - p.seconds)
    s.release = s.charge <= 0 or not core.keep(p, "KEEP_ATTACK_00") and not core.keep(p, "KEEP_ATTACK_01")
    return s.release and ended or 0
end

local function launch(wp, p, s)
    local stock = wp.counter and wp.counter.stock
    if not stock or stock.ammo == 0 or s.launched then
        return 0
    end

    local target = wp.arg(p):call(API.target)
    if not target:get_field("_HasValue") then
        return 0
    end

    local object = wp.counter_fire(p, target:get_field("_Value"), s.action:get_field("_UseAimAdjust"))
    if not object then
        return 0
    end

    s.launched = true

    if stock.ammo == stock.max then
        stock.time = 0
    end

    stock.ammo = stock.ammo - 1
    waiting[p.handling:get_address()] = stock
    return object:get_address()
end

-- cParryShot.doUpdate (0xb22def0) delegates rotation, ShootTrg and recovery to cShootBase.
local function shoot_tick(wp, p, s)
    kit.armor(p)
    local c = wp.counter
    if c then
        c.state = p.handling:call(API.state)
        if c.state > 0 and c.state <= recoil then
            local phase = p.hunter:call(API.motion):call(API.basic):call(API.phase)
            weapon.speed(p, phase == second and wp.data.param.ParryHitMotSpeedRate or 1.0)
        end
    end

    if motions.over(p) then
        return ended
    end

    return update:call(s.action)
end

local function action(wp, p, args, s, method)
    if method == API.launch then
        return launch(wp, p, s)
    elseif method == API.carrier_enter then
        return (s.name == start and single or enter):call(s.action)
    elseif s.name == start then
        return charge(wp, p, s)
    end

    return shoot_tick(wp, p, s)
end

function counter.enter(wp, p, s)
    if s.name == start then
        s.charge = wp.data.param.ParryChargeLimitTime
    elseif s.name == fire then
        wp.replace(s, s.action, "_UseCustomShellType", true)
    end
end

function counter.exit(wp, p, s)
    if s.name == fire and wp.counter then
        wp.counter.state, wp.counter.enemy, wp.counter.pos = 0, nil, nil
    end
end

function counter.commands(wp, p, s)
    return s.name == start
end

function counter.step(wp, p, s)
    if wp.counter_enabled(p) or s.name == fire or s.name == start then
        ammo(wp, p)
    elseif wp.counter then
        counter.reset(wp)
    end
end

-- doUpdateMaster (0x8f36e5).
local function aim(wp, p)
    local gun, s = p.handling, wp.state
    local from, to = gun:call(API.muzzle), wp.arg(p):call(API.sight)
    local x, y, z = to.x - from.x, to.y - from.y, to.z - from.z
    local range = wp.data.param.ParryBulletRange

    if not s.sight then
        s.sight = true
        s.changes[#s.changes + 1] = { gun, "_UseUIShellType", gun:get_field("_UseUIShellType") }
        s.changes[#s.changes + 1] = { gun, "_AimRangeType", gun:get_field("_AimRangeType") }
    end

    gun:set_field("_UseUIShellType", false)
    gun:set_field("_AimRangeType", x * x + y * y + z * z < range * range and critical or outside)
end

-- The local hunter receives the final hit state through onParrySuccess (0xaf78280).
local function parry(wp, p, args, first)
    local c = wp.counter
    local state = sdk.to_int64(args[3]) & 0xffffffff
    c.state = state

    if first then
        c.enemy = sdk.to_managed_object(args[4])

        c.pos = Vector3f.new(sdk.get_native_field(args[5], vec3, "x"), sdk.get_native_field(args[5], vec3, "y"),
            sdk.get_native_field(args[5], vec3, "z"))

        if state ~= recoil then
            return
        end
    elseif c.pos and (state == hit or state == success) then
        local param = wp.data.param
        wp.energy(p, state == success and param.ParryBulletSuccessAddEnergy or param.ParryBulletHitAddEnergy)
    else
        return
    end

    wp.counter_event(p, state, c.enemy, c.pos)
end

function counter.reset(wp)
    shot.reset(wp)
    wp.counter = nil

    if not core.cfg.enabled then
        waiting = {}
    end
end

function counter.install(wp)
    shot.install(wp)

    local function hook(owner, method, name, fn, direct)
        sdk.hook(owner:get_method(method), function(args)
            local s = wp.state
            if not s or name and s.name ~= name then
                return
            end

            local p = wp.ready and wp.player()
            if p and (fn ~= action or core.same(s.action, sdk.to_managed_object(args[2]))) then
                local result = core.guard("Countershot", fn, wp, p, args, s, method)
                if result ~= nil or fn == action then
                    thread.get_hook_storage().result = result or (method == API.carrier_tick and ended or 0)
                    return sdk.PreHookResult.SKIP_ORIGINAL
                end
            end
        end, function(retval)

            local result = thread.get_hook_storage().result
            return result and sdk.to_ptr(result) or retval
        end, direct == true)
    end

    local tables = sdk.find_type_definition("app.Wp13_Export")
    local reload = sdk.find_type_definition("app.Wp13Action.cCatchAmmoReload")
    local carrier = sdk.find_type_definition("app.Wp13Action.cShootBase")
    hook(sdk.find_type_definition("app.btable.PlCommand.cWp13CheckAttack00_01Judge"), API.judge, nil, judge)
    hook(tables, API.charge, start, route)
    hook(tables, API.fire, fire, route)
    -- 0x38f6036 jumps to the single-motion entry that action() calls.
    hook(reload, API.reload_enter, start, action, true)
    hook(reload, API.reload_tick, start, action)
    hook(carrier, API.carrier_enter, fire, action)
    hook(carrier, API.carrier_tick, fire, action)
    hook(shoot, API.launch, fire, action)

    local base = sdk.find_type_definition("app.cHunterWeaponHandlingBase")

    for _, method in ipairs({ API.hit, API.success }) do
        sdk.hook(base:get_method(method), function(args)
            local c = wp.counter
            local p = c and wp.player()
            if p and wp.state and wp.state.launched and wp.state.name == fire and core.same(c.handling, sdk.to_managed_object(args[2])) then
                core.guard("Countershot parry", parry, wp, p, args, method == API.hit)
            end
        end)
    end

    local gun = sdk.find_type_definition(wp.owner)

    for _, method in ipairs({ API.init, API.mission, API.equip }) do
        sdk.hook(gun:get_method(method), function(args)
            local id = sdk.to_int64(args[2])
            waiting[id] = nil

            if wp.counter and wp.counter.handling:get_address() == id then
                wp.counter = nil
            end
        end)
    end

    local function tick(args, rate)
        local id = sdk.to_int64(args[2])
        if core.cfg.enabled and waiting[id] then
            core.guard("Countershot reload", recharge, id, rate)
        end
    end

    sdk.hook(gun:get_method(API.reserve), function(args)
        tick(args, wp.data.param.ReserveReloadParryAmmoTimeSpeedRate)
    end)

    sdk.hook(gun:get_method(API.master), function(args)
        tick(args, 1)
        local c = wp.counter
        if c and wp.state and wp.state.name == fire and core.same(c.handling, sdk.to_managed_object(args[2])) then
            thread.get_hook_storage().current = c
        end
    end, function(retval)

        local c = thread.get_hook_storage().current
        local p = c and wp.player()
        if p and core.same(p.handling, c.handling) and wp.state and wp.state.name == fire then
            core.guard("Countershot sight", aim, wp, p)
        end

        return retval
    end)
end

return counter
