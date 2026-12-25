local core = require("ascendance.core")
local fx = require("ascendance.fx")
local kit = require("ascendance.kit")
local sound = require("ascendance.sound")
local shells = require("ascendance.player.wpcommon.shell")
local data = require("ascendance.data.wp03")
local base = require("ascendance.player.wp03.base")

local hits = {}

local wp03 = base.weapon
local P = data.params
local WP = base.API

local API = core.api {
    add_aura = { "app.cHunterWp03Handling", "addAuraLevel()" },
    parry_success = { "app.cHunterWeaponHandlingBase", "onParrySuccess(app.HunterDef.PARRY_STATE)" },
    parry_hit = { "app.cHunterWeaponHandlingBase", "onParryHit(app.HunterDef.PARRY_STATE, via.GameObject, via.vec3)" },
    hit = { "app.HunterCharacter", "evHit_AttackPostProcess(app.HitInfo)" },
    use_sharpness = { "app.cHunterWeaponHandlingBase", "consumeKireajiFromAttack(app.HitInfo)" },
    weapon_flag = { "app.HunterCharacter", "checkWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    damage_owner = { "app.HitInfo", "get_DamageOwner()" },
    body_effect = { "app.cHunterEffect", "playBodyEffect(app.EffectID_Common.ID, app.cEffectOverwriteParams)" },
    aura_gauge = { "app.cHunterWp03Handling", "get_AuraGauge()" },
    reserve = { "app.HunterCharacter", "get_ReserveWeaponHandling()" },
    handling_reset = { "app.cHunterWp03Handling", "reset()" },
    holder_add = { "app.cValueHolderF", "add(System.Single, System.Boolean)" },
    delay_info = { "app.cHunterWp03Handling", "makeDelayShellInfo(app.HitInfo, System.Boolean)" },
    iai_success = { "app.cHunterWp03Handling", "doOnIaiKijinMikiriSuccessed()" },
}

local BURST = core.api {
    hit_position = { "app.HitInfo", "get_Position()" },
    near_joint = { "app.HitInfo", "getNearJoint()" },
    attack_data = { "app.HitInfo", "get_AttackData()" },
    damage_data = { "app.HitInfo", "get_DamageData()" },
    damage_object = { "app.HitInfo", "get_DamageObj()" },
    effect_params = { "app.cEffectOverwriteParams", ".ctor()" },
    effect_at = { "app.cEffectOverwriteParams", "set_Pos(via.vec3)" },
    effect_placed = { "app.cEffectOverwriteParams", "set_IsUpdatePos(System.Boolean)" },
    joint_valid = { "via.Joint", "get_Valid()" },
    joint_position = { "via.Joint", "get_Position()" },
    joint_rotation = { "via.Joint", "get_Rotation()" },
    valid = { "via.GameObject", "get_Valid()" },
    weapon = { "app.HunterCharacter", "get_Weapon()" },
    create_shell = { "app.Weapon",
        "createShell(System.Int32, app.cShellShootingInfo, System.Action`1<ace.ShellBase>)" },
    attach = { "app.mcShellAttach", "setupAttachInfoForHitShell(via.Joint, via.mat4)" },
    find_enemy = { "app.EnemyManager", "findEnemy_UniqueIndex(System.Int32)" },
    enemy_object = { "app.cEnemyManageInfo", "get_Object()" },
    enemy_context = { "app.cEnemyManageInfo", "get_Context()" },
    enemy_browser = { "app.cEnemyManageInfo", "get_Browser()" },
    enemy = { "app.cEnemyContextHolder", "get_Em()" },
    enemy_flag = { "app.cEnemyContext", "checkFlagBit(app.EnemyDef.FLAG_BIT)" },
    enemy_spent = { "app.cEnemyBrowser", "get_IsHealthZero()" },
    weapon_hits = { "app.Weapon", "get_HitController()" },
    hunter_hits = { "app.CharacterBase", "get_HitComponent()" },
    share_groups = { "app.HitController", "setRefGroupHitIDs(app.HitController)" },
    own_groups = { "app.HitController", "clearRefGroupHitIDs()" },
}

local ENEMY_READY = core.enum("app.EnemyDef.FLAG_BIT", "DONE_CONTEXT_SETUP_END")
local BURST_FILTER = { 19, 1 } -- Wp03_MotSeqFilter.Vfx_BoostRenzokuFinishDelayShell: { filter, page }
local KEEP_SHARP = core.enum("app.WeaponDef.CONTINUE_FLAG", "DISABLE_KIREAJI_CONSUME")
local RED_RECOVER = P.red_recover -- spirit gauge seconds, less for each offset while the level stays red
local MIKIRI = core.enum("app.EffectID_Common.ID", "PL_WP03_MIKIRI")
local IAI_HIT = core.enum("app.EffectID_Common.ID", "PL_WP03_IAI_KIJIN_SLASH")
local BURST_SOUND = data.burst.sound -- the multislash's delayed bursts

-- delayed slash shell per spirit level (updateIaiDelayHit, beta 0xa2ca61)
local INSTANT_SHELL = { [8] = 25, [9] = 26, [10] = 27 }

local turned, product = core.turned, core.product

-- A via.mat4 with the axes turned by quaternion q as rows.
local function rotation_matrix(q)
    local m = ValueType.new(sdk.find_type_definition("via.mat4"))
    local x, y, z, w = q.x, q.y, q.z, q.w
    local cells = { 1 - 2 * (y * y + z * z), 2 * (x * y + w * z), 2 * (x * z - w * y), 0,
        2 * (x * y - w * z), 1 - 2 * (x * x + z * z), 2 * (y * z + w * x), 0,
        2 * (x * z + w * y), 2 * (y * z - w * x), 1 - 2 * (x * x + y * y), 0,
        0, 0, 0, 1 }
    for i, cell in ipairs(cells) do
        m:write_dword((i - 1) * 4, string.unpack("<I4", string.pack("<f", cell)))
    end

    return m
end

-- Store each target's hit point relative to the nearest joint for the delayed slash.
local records, pending = {}, nil

local function reset_hits()
    records, pending = {}, nil
    wp03.phase, wp03.owed, wp03.burst_filter = nil, nil, nil
    wp03.instant, wp03.mikiri = nil, nil
end

-- parryAddAuraGauge (0x635b83b) counts offsets on each Long Sword while its gauge is red.
local owner, active
local parries = {}

function hits.update_aura(p, aura)
    local hunter, id = p.hunter:get_address(), p.handling:get_address()
    if hunter ~= owner then
        owner, active, parries = hunter, nil, {}
    end

    if id ~= active then
        reset_hits()
        active = id

        if next(parries) then
            local reserve = API.reserve and p.hunter:call(API.reserve)

            for hand in pairs(parries) do
                if hand ~= id and not (reserve and reserve:get_address() == hand) then
                    parries[hand] = nil
                end
            end
        end
    end

    if aura ~= base.RED then
        parries[id] = nil
    end
end

-- Flags of the object a hit struck (a word of the native GameObject). The game's hit handler only counts a hit with bit
-- 18 and without bit 22, and stores no delayed slash for one with bit 14 (base game 0x40f9544, 0x40f9b3b).
local function struck_flags(info)
    local object = BURST.damage_object and info:call(BURST.damage_object)
    return object and object:read_dword(0x30) or 0
end

-- A hit of the body's own collision uses up sharpness too, which the base game never does (beta 0xac8110, 0x5bcaca0).
local function use_sharpness(p, info)
    local attack = info:call(BURST.attack_data)
    if attack and attack:get_type_definition():is_a("app.cAttackParamPl") and attack:get_field("_IsWpPhysicalAttack") == true
        and struck_flags(info) & 0x440000 == 0x40000
        and not (API.weapon_flag and KEEP_SHARP and p.hunter:call(API.weapon_flag, KEEP_SHARP) == true) then
        p.handling:call(API.use_sharpness, info)
    end
end

local function remember(info)
    local damage = info:call(BURST.damage_data)
    if not damage or not damage:get_type_definition():is_a("app.cDamageParamEm")
        or struck_flags(info) & 0x440000 ~= 0x40000 then
        return
    end

    -- getNearJoint (0x3b5728d) reads the damage data without a null check.
    local joint = info:call(BURST.near_joint)
    if not joint or joint:call(BURST.joint_valid) ~= true then
        return
    end

    local attack = info:call(BURST.attack_data)
    local angle = attack and attack:get_type_definition():is_a("app.cAttackParamPl")
        and attack:get_field("_HitEffectAngle")
    local q = joint:call(BURST.joint_rotation)

    -- the monster's scale cancels out: the burst goes back through the same joint
    records[damage:get_field("UniqueIndex")] = { joint = joint:add_ref(), angle = angle and angle.z or 0.0,
        point = turned({ x = -q.x, y = -q.y, z = -q.z, w = q.w },
            info:call(BURST.hit_position) - joint:call(BURST.joint_position)) }
end

-- True if the record's monster still exists, is set up and is alive.
local function alive(index, record)
    local manager = sdk.get_managed_singleton("app.EnemyManager")
    local found = index ~= -1 and manager and manager:call(BURST.find_enemy, index)
    if not found then
        return false
    end

    local object, holder, browser = found:call(BURST.enemy_object), found:call(BURST.enemy_context),
        found:call(BURST.enemy_browser)
    local em = holder and holder:call(BURST.enemy)
    if not em or not object or not browser then
        return false
    end

    return object:call(BURST.valid) == true and record.joint:call(BURST.joint_valid) == true
        and em:call(BURST.enemy_flag, ENEMY_READY) == true and browser:call(BURST.enemy_spent) ~= true
end

-- One delayed slash: created at the recorded hit point, rotated by the hit's effect angle, then attached to the
-- joint. mcShellAttach places a hit shell only once, on its first update.
local function shoot(p, weapon, record, at)
    local roll = math.rad(data.burst.roll + 180 + data.burst.roll_spread * (math.random(2) == 1 and -1 or 1)) / 2
    local front = base.forward_of(p)
    local half = math.rad(record.angle) / 2
    local s = -math.sin(half)
    local q = product({ x = front.x * s, y = front.y * s, z = front.z * s, w = math.cos(half) },
        { x = 0, y = 0, z = math.sin(roll), w = math.cos(roll) })
    local info = shells.info(at, q)
    local shell = weapon:call(BURST.create_shell, data.burst.shell + pending.phase, info, nil)
    local attach = shell and shells.component(shell, "app.mcShellAttach")
    if attach then
        attach:call(BURST.attach, record.joint, rotation_matrix(q))
    end
end

local function burst(p)
    local weapon = p.hunter:call(BURST.weapon)
    local points = {}

    for index, record in pairs(records) do
        if alive(index, record) then
            local at = record.joint:call(BURST.joint_position)
                + turned(record.joint:call(BURST.joint_rotation), record.point)
            points[#points + 1] = at

            if weapon then
                shoot(p, weapon, record, at)
            end
        end
    end

    local transform = p.hunter:call(WP.object):call(WP.transform)

    for _, at in ipairs(points) do -- PL_WP03_ADD_BOOST_RENZOKU at every hit point, it moves with the hunter
        if fx.play { path = data.burst.effect, parent = transform, position = at, offset = data.burst.offset } then
            sound.trigger_at(p.hunter, BURST_SOUND, at)
        end
    end
end

local function single(value)
    return (string.unpack("f", string.pack("f", value)))
end

local DELAY, INTERVAL = single(data.burst.delay), single(data.burst.interval)

function hits.update_burst(p, dt)
    local host = wp03.host
    local name = host and host.name

    if not pending and name == "renzoku_finish" then
        local trigger = data.motions[22].trigger
        if host.applied and not host.reserved and p.bank == data.bank and p.motion_id == 22 and trigger
            and p.frame >= trigger.ActionTrg1[1] then
            host.reserved = true
            pending = { phase = wp03.phase or 0, time = 0, interval = INTERVAL }
        end
    end

    -- updateRenzokuDelayHit (0xa2d798, 0xa2d8d6) advances one single-precision timer per tick.
    if pending then
        if pending.time <= DELAY then
            pending.time = single(pending.time + dt)
        else
            pending.interval = single(pending.interval - dt)
            if pending.interval <= 0 then
                core.guard("multislash burst", burst, p)
                records, pending = {}, nil
            end
        end
    elseif name ~= "renzoku" and name ~= "renzoku_finish" and not wp03.owed and next(records) then
        records = {} -- after the multislash only its finisher needs them
    end
end

function hits.burst_filter(p, host)
    -- The finisher's effects for the burst: from the first record on, and after the burst until the finisher ends
    -- (_HasBoostRenzokuAddShellInAction, resetRenzokuDelayAttackInfo 0x5bb51c0 leaves it on).
    wp03.burst_filter = next(records) ~= nil
        or (wp03.burst_filter == true and host ~= nil and host.name == "renzoku_finish")

    if wp03.burst_filter then
        kit.filter(p, BURST_FILTER[1], BURST_FILTER[2])
    end
end

-- _UseBodyHitGroup: the blade's hits share hit ids with the body collision, so a monster in both is hit once. A
-- collision takes its hit id when it turns on, so this stays on for the whole move.
local sharing

function hits.share_hits(p)
    local host = wp03.host
    local m = host and (not host.applied or host.bank == data.bank) and data.motions[host.motion]
    local want = m ~= nil and m ~= false and m.body_group == true
    if want == (sharing ~= nil) then
        return
    end

    if sharing then
        pcall(sharing.call, sharing, BURST.own_groups) -- the weapon may be gone
        sharing = nil
        return
    end

    local weapon = p.hunter:call(BURST.weapon)
    local blade, body = weapon and weapon:call(BURST.weapon_hits), p.hunter:call(BURST.hunter_hits)
    if not blade or not body then
        return
    end

    blade:call(BURST.share_groups, body)
    sharing = blade:add_ref()
end

function hits.leave()
    active = nil
    reset_hits()

    if sharing then
        pcall(sharing.call, sharing, BURST.own_groups)
        sharing = nil
    end
end

-- A successful Offset Slash raises the spirit level. The beta does it in onParrySuccess for HIT and SUCCESS, and in
-- onParryHit for RECOIL.
local function parried(args, states)
    local host, p = wp03.host, core.player
    if not host or host.name ~= "finish" or not p or not states[sdk.to_int64(args[3]) & 0xFFFFFFFF] then
        return
    end

    if sdk.to_managed_object(args[2]):get_address() ~= p.handling:get_address() then
        return
    end

    -- every attack that meets the slash reports its result, and the last one counts
    host.parried = sdk.to_int64(args[3]) & 0xFFFFFFFF

    core.guard("offset reward", function()
        if not WP.aura then
            return
        end

        local id = p.handling:get_address()

        if p.handling:call(WP.aura) ~= base.RED then
            parries[id] = nil

            if API.add_aura then
                p.handling:call(API.add_aura) -- the game raises the level only once per action
                p.handling:set_field("_IsAuraStop", true) -- holds the new level's gauge for _AuraStopTime
            end
        elseif not host.refilled and API.aura_gauge and API.holder_add then
            -- at red it refills the spirit gauge instead, once per Offset Slash, less each time while the level lasts
            host.refilled = true
            local count = parries[id] or 0
            local amount = RED_RECOVER[math.min(count, 3) + 1]
            parries[id] = count + 1
            local gauge = p.handling:call(API.aura_gauge)
            if gauge and amount > 0 then
                gauge:call(API.holder_add, amount, false)
            end
        end
    end)
end

-- The Iai Spirit Slash's effect at the point of a hit. The game sends its sound.
local function iai_effect(p, info)
    local effects = p.hunter:get_field("_HunterEffect")
    if not (effects and IAI_HIT and API.body_effect and BURST.effect_params and BURST.effect_at
        and BURST.effect_placed) then
        return
    end

    local params = sdk.create_instance("app.cEffectOverwriteParams"):add_ref()
    params:call(BURST.effect_params)
    params:call(BURST.effect_at, info:call(BURST.hit_position))
    params:call(BURST.effect_placed, true)
    effects:call(API.body_effect, IAI_HIT, params)
end

-- Hits of the Instant are stored for the delayed slashes, same as the normal Iai Spirit Slash. The slashes start
-- once the counter succeeded.
local function instant_hit(p, hit)
    local wp = p.handling
    local list = wp:get_field("_IaiDelayHitInfo")
    local flags = struck_flags(hit.info)

    -- the game's own handler ignored the hit
    if not list or wp:get_field("_IsHit") ~= true or flags & 0x440000 ~= 0x40000 then
        return
    end

    if list:call("get_Count") == hit.count and flags & 0x4000 == 0 then
        local record = wp:call(API.delay_info, hit.info, true)
        if record then
            list:call("Add", record)
            wp03.instant = true -- these use the stronger delayed slashes
        end
    end

    if wp:get_field("IsIaiKijinSlashHitted") ~= true then
        wp:set_field("IsIaiKijinSlashHitted", true)

        if wp:get_field("IsIaiKijinMikiriSuccessed") == true and API.iai_success then
            wp:call(API.iai_success)
        end
    end

    iai_effect(p, hit.info)
end

function hits.install_reset()
    -- the beta's reset (faint and setup) also clears the red Offset count and the multislash's delayed slashes
    if API.handling_reset then
        sdk.hook(sdk.find_type_definition("app.cHunterWp03Handling"):get_method(API.handling_reset), function(args)
            core.guard("handling reset", function()
                local id = sdk.to_managed_object(args[2]):get_address()
                parries[id] = nil

                if id == active then
                    reset_hits()
                end
            end)
        end)
    end
end

function hits.install()
    local handling = sdk.find_type_definition("app.cHunterWeaponHandlingBase")
    if handling and API.parry_success and base.PARRY_HIT and base.PARRY_SUCCESS then
        local states = { [base.PARRY_HIT] = true, [base.PARRY_SUCCESS] = true }
        sdk.hook(handling:get_method(API.parry_success), function(args) parried(args, states) end)
    end

    if handling and API.parry_hit and base.PARRY_RECOIL then
        local states = { [base.PARRY_RECOIL] = true }
        sdk.hook(handling:get_method(API.parry_hit), function(args) parried(args, states) end)
    end

    if API.hit then
        -- the beta marks some hits with _ActionIntValue, which the base game's hit data does not have
        sdk.hook(sdk.find_type_definition("app.HunterCharacter"):get_method(API.hit), function(args)
            local host, p = wp03.host, core.player
            if not host or not p or sdk.to_managed_object(args[2]):get_address() ~= p.hunter:get_address() then
                return
            end

            if host.name == "close_slash" then
                -- 2: the second Follow-up Crescent Slash needs the first one to hit the monster it offset
                core.guard("crescent slash hit", function()
                    local info = sdk.to_managed_object(args[3])
                    local target = WP.parry_target and p.handling:call(WP.parry_target)
                    local owner = API.damage_owner and info:call(API.damage_owner)
                    if target and owner and WP.valid and target:call(WP.valid) == true
                        and owner:get_address() == target:get_address()
                        and struck_flags(info) & 0x440000 == 0x40000 then
                        host.struck = true
                    end
                end)
            elseif host.name == "renzoku" then
                -- 1: multislash hits (request set 952)
                core.guard("multislash record", remember, sdk.to_managed_object(args[3]))
            elseif host.name == "iai_instant" and API.delay_info then
                -- 3: handled after the game's own handler
                core.guard("instant hit", function()
                    local list = p.handling:get_field("_IaiDelayHitInfo")

                    thread.get_hook_storage().instant = { hunter = p.hunter:get_address(), hand = p.handling:get_address(),
                        info = sdk.to_managed_object(args[3]):add_ref(),
                        count = list and list:call("get_Count") }
                end)
            elseif host.name == "finish" and API.use_sharpness then
                core.guard("offset slash sharpness", use_sharpness, p, sdk.to_managed_object(args[3]))
            end
        end, function(retval)

            local hit, p = wp03.host and thread.get_hook_storage().instant, core.player
            if hit and p and p.handling and p.hunter:get_address() == hit.hunter and p.handling:get_address() == hit.hand then
                core.guard("instant hit", instant_hit, p, hit)
            end

            return retval
        end)
    end

    if API.body_effect and MIKIRI then
        core.shared_pre("app.cHunterEffect", API.body_effect, function(args)
            local p = core.player
            if not p or (sdk.to_int64(args[3]) & 0xFFFFFFFF) ~= MIKIRI then
                return
            end

            local own = p.hunter:get_field("_HunterEffect")
            if own and own:get_address() == sdk.to_managed_object(args[2]):get_address() then
                wp03.mikiri = true
            end
        end)
    end

    if BURST.create_shell and BURST.weapon then
        -- the Instant's delayed slashes have their own shells
        core.shared_pre("app.Weapon", BURST.create_shell, function(args)
            local p = core.player
            local to = wp03.instant and p and INSTANT_SHELL[sdk.to_int64(args[3]) & 0xFFFFFFFF]
            if not to then
                return
            end

            local ok, own = pcall(function()
                local weapon = p.hunter:call(BURST.weapon)
                return weapon and weapon:get_address() == sdk.to_managed_object(args[2]):get_address()
                    and p.handling:get_field("_IsIaiDelayHitStart") == true
            end)

            if ok and own then
                args[3] = sdk.to_ptr(to)
            end
        end)
    end
end

hits.BURST_FILTER = BURST_FILTER

return hits
