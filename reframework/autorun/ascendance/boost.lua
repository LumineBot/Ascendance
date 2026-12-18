local core = require("ascendance.core")

local OFF, ON, ON_EMPTY = 0, 1, 2 -- cHunterBoostAbility.BoostCondition

local boost = {
    rules = nil,
    gauge = 0,
    condition = OFF,
    active = false, -- condition ~= OFF
    timer = 0, -- counts up to limit
    limit = 0,
    enabled = false,
    timeout = false,
    add_count = 0, -- timer extensions used
    interval = -1, -- cooldown before the next Boost
    armor = -1, -- hyper armor time left
    angry = false, -- already got the gain for an enraged monster
    -- while one of these runs, a refused input does not flash the gauge
    refused = -1,
    decided = -1,
    -- set by the weapon module every frame, cleared after each update
    keep = false, -- the current action keeps Boost on
    held = false, -- the same with a priority, see boost.hold
    broken = false,
    priority = -1,
    motion_rate = 1, -- how fast the current motion drains the timer
    -- "Boost Gauge" of the Training Settings: nil (normal), "full" or "available". It lasts until the title screen.
    training = nil,
    mode = nil, -- the same while the hunter is in the training area
    stocks = -1, -- full stocks at the last update, -1 before the first
    events = {}, -- { kind, gauge, timer } for the HUD, which clears the list
    ran_out = false, -- the last end of Boost came from its timer or keep, not from a request
}

boost.OFF, boost.ON, boost.ON_EMPTY = OFF, ON, ON_EMPTY

local STATUS = core.api {
    on_status = { "app.HunterCharacter", "onHunterStatusFlag(app.HunterDef.STATUS_FLAG)" },
}

local HYPER_ARMOR = core.enum("app.HunterDef.STATUS_FLAG", "HYPER_ARMOR")

-- Guid of app.PlCommonPadVibration.BOOST_ON
local BOOST_ON = { 0x0afb6ffc, 0xa45b, 0x4fc8, 0x82, 0xd4, 0x75, 0x40, 0x18, 0x33, 0x47, 0x7e }

local function vibrate()
    local guid = ValueType.new(sdk.find_type_definition("System.Guid"))
    guid:set_field("mData1", BOOST_ON[1])
    guid:set_field("mData2", BOOST_ON[2])
    guid:set_field("mData3", BOOST_ON[3])
    guid:set_field("mData4_0", BOOST_ON[4])
    guid:set_field("mData4_1", BOOST_ON[5])
    guid:set_field("mData4_2", BOOST_ON[6])
    guid:set_field("mData4_3", BOOST_ON[7])
    guid:set_field("mData4_4", BOOST_ON[8])
    guid:set_field("mData4_5", BOOST_ON[9])
    guid:set_field("mData4_6", BOOST_ON[10])
    guid:set_field("mData4_7", BOOST_ON[11])
    core.vibrate(guid)
end

local function level()
    local levels = boost.rules.levels
    return levels[math.max(1, math.min(core.cfg.bracer_level or 1, #levels))]
end

local function clamp(value)
    return math.max(0, math.min(level().max, value))
end

local function emit(kind, gauge, timer)
    boost.events[#boost.events + 1] = { kind = kind, gauge = gauge or 0, timer = timer or 0 }
end

function boost.setup(rules)
    boost.rules = rules
    boost.gauge = math.min(level().init, level().max)
    boost.condition, boost.active = OFF, false
    boost.timer, boost.limit, boost.enabled, boost.timeout = 0, 0, false, false
    boost.add_count, boost.interval, boost.armor, boost.angry = 0, -1, -1, false
    boost.refused, boost.decided, boost.stocks = -1, -1, -1
end

function boost.use(rules)
    boost.rules = rules
end

function boost.reset()
    if not boost.rules then
        return
    end

    boost.gauge = clamp(level().init)
    boost.request("BOOST_OFF")
end

function boost.max()
    return level().max
end

function boost.need()
    return level().need
end

local requested = false -- inside a request, which ends Boost at once

local function set_condition(value)
    if boost.condition ~= OFF and value == OFF then
        emit("off")
        boost.ran_out = not requested
    end

    boost.condition, boost.active = value, value ~= OFF
end

-- The current action keeps Boost on. Call it every frame. A lower priority than the last one breaks the hold, so Boost
-- outlives its timer only along a combo whose priorities rise.
function boost.hold(priority)
    boost.held = true

    if boost.priority > priority then
        boost.broken = true
    else
        boost.priority = priority
    end
end

local function kept()
    return boost.keep or (boost.held and not boost.broken)
end

-- Boost ends when its timer runs out, unless the current action keeps it on.
local function expire()
    if boost.condition ~= OFF and (boost.timeout or not boost.enabled) then
        set_condition(kept() and ON_EMPTY or OFF)
    end
end

local function row(usage)
    return boost.rules.usage[usage]
end

function boost.cost(usage)
    local u = row(usage)
    if not u then
        return 0
    end

    return boost.active and u.cost_boosted or u.cost
end

function boost.available(usage)
    if not boost.active and boost.gauge < level().need then
        return false
    end

    if boost.gauge < boost.cost(usage) then
        return false
    end

    return usage ~= "BOOST" or boost.interval < 0
end

-- A Boost on or off gesture starts. Boost on also starts the cooldown here, before its trigger turns Boost on whatever
-- the cooldown (cBoostOnOffSubBase.doEnter, beta 0x5cb66a9 and 0x5cb66f4; the sheathed cBoostOn, 0x60ac948, 0xadbc76f).
function boost.gesture_started(on)
    boost.decided = boost.rules.param.ErrorInputIntervalTime

    if on then
        boost.interval = boost.rules.param.ActivateIntervalTime
    end
end

local asked, due = {}, {} -- usages pressed in this frame and in the last

-- Check presses on the next status update and flash in late update.
-- Beta updateGlobalCommandCheck 0x2fc280, lateUpdateGlobalCommandCheck 0x62dec0.
function boost.input(usage)
    asked[#asked + 1] = usage
end

function boost.late()
    for _, usage in ipairs(due) do
        if boost.rules and boost.refused < 0 and boost.decided < 0 and boost.gauge < boost.cost(usage) then
            emit("invalid")
            boost.refused = boost.rules.param.ErrorInputIntervalTime
        end
    end

    due, asked = asked, {}
end

-- Spending time moves the timer forward. boost.add_timer gives time back, and anything beyond the elapsed time
-- extends the limit.
local function consume_timer(amount)
    if not boost.enabled or amount == 0 then
        return
    end

    boost.timer = boost.timer + amount
    boost.timeout = boost.timer >= boost.limit
end

function boost.add_timer(amount)
    if boost.add_count >= boost.rules.param.TimerIncreaseCountMax then
        return 0
    end

    boost.add_count = boost.add_count + 1

    if boost.timer >= amount then
        boost.timer = boost.timer - amount
    else
        boost.limit = boost.limit + amount - boost.timer
        boost.timer = 0
    end

    boost.timeout = boost.timer >= boost.limit
    return amount
end

local function raise_armor(p)
    if p and STATUS.on_status and HYPER_ARMOR then
        p.hunter:call(STATUS.on_status, HYPER_ARMOR)
    end
end

-- requestBoost (0xdc3429) also runs for usages without a consumption row.
function boost.confirm()
    boost.decided = boost.rules.param.ErrorInputIntervalTime
    set_condition(ON)
end

-- Check boost.available first. `quiet` skips the rumble, for motions that have their own.
function boost.request(usage, quiet)
    local u = row(usage)

    if usage == "BOOST_OFF" or usage == "BOOST_EMPTY" then
        if boost.active then
            boost.timer, boost.timeout = boost.limit, true
        end

        requested = true
        expire()
        requested = false
        return true
    end

    if not u then
        return false
    end

    local boosting = boost.active
    local cost = boosting and u.cost_boosted or u.cost
    consume_timer(u.timer_cost_boosted)
    local time = (not boosting) and u.time or (u.extend and u.time_boosted or 0)
    time = time * level().timer_add_rate
    if time ~= 0 and boost.gauge > 0.01 then
        local rate = (boosting and boost.gauge < cost) and boost.gauge / cost or 1
        boost.enabled, boost.timeout, boost.timer, boost.limit = true, false, 0, time * rate

        if u.hyper_armor_frames > 0 then
            boost.armor = math.max(u.hyper_armor_frames / 60, boost.armor)
            raise_armor(core.player) -- useBoost raises it at once, the updates after it keep it on
        end

        if u.reset_add_count then
            boost.add_count = 0
        end
    end

    boost.interval = boost.rules.param.ActivateIntervalTime

    if not boost.mode then -- useGaugeValue, beta 0xdc3e10
        boost.gauge = clamp(boost.gauge - cost)
    end

    if not boosting then
        emit("on")

        if core.player and not core.player.camp then
            emit("hint_boosted") -- requestBoost, beta 0xdc3518
        end
    end

    -- Boost on in an action rumbles every time, also while Boost is on (updateBoostOnInAction, beta 0x2df8f7). The
    -- other usages only when Boost comes on (requestBoost, beta 0xdc2ea0).
    if not quiet and (usage == "BOOST" or (not boosting and (usage == "BOOST_TRIGGER" or usage == "GUARD"
        or usage == "GUARD_BLOCK_BOOST"))) then
        core.guard("boost vibration", vibrate)
    end

    boost.confirm()
    return true
end

local function seconds_left() -- get_BoostTimerSecond
    return boost.enabled and math.max(boost.limit - boost.timer, 0) or 0
end

-- Fixed gains (part breaks, wounds). The gauge is told both changes rounded to 0.001 (beta 0x914590).
function boost.add(kind)
    local a = boost.rules.add[kind]
    if not a then
        return
    end

    local before, left = boost.gauge, seconds_left()
    boost.gauge = clamp(boost.gauge + a.gauge)

    if boost.active then
        boost.add_timer(a.timer)
    end

    emit("gain", math.floor((boost.gauge - before) * 1000 + 0.5) / 1000,
        math.floor((seconds_left() - left) * 1000 + 0.5) / 1000)
end

-- evHit_AttackPostProcess (0xac749f) adds _FixAttack after the projectile multipliers.
function boost.on_hit(attack, is_boss, weak_part, weak_scar, hit_rate)
    local rules = boost.rules
    local param, per_attack = rules.param, rules.attack
    local rate = weak_part and param.WeakHitDamageRate_Parts or weak_scar and param.WeakHitDamageRate_Scar
        or param.BaseDamageRate
    local gain = attack * (hit_rate or per_attack.gauge_add_rate) * rate
        * (is_boss and param.BossEnemyGaugeRate or param.ZakoEnemyGaugeRate)

    if boost.active then
        gain = gain * param.BoostingDamageRate
    end

    gain = gain * per_attack.weapon_rate * level().damage_rate
    if gain > 0 then
        boost.gauge = clamp(boost.gauge + gain)
    end
end

local HIT = core.api {
    post = { "app.cHunterWeaponHandlingBase", "evHit_AttackPostProcess(app.HitInfo, System.Boolean)" },
    attack_data = { "app.HitInfo", "get_AttackData()" },
    source = { "app.cAttackParamBase", "get_UserData()" },
    index = { "via.physics.RequestSetColliderUserData", "get_RequestSetIndex()" },
    power = { "app.col_user_data.AttackParam", "get_Attack()" },
    damage_data = { "app.HitInfo", "get_DamageData()" },
    damage_owner = { "app.HitInfo", "get_DamageOwner()" },
    attack_owner = { "app.HitInfo", "get_AttackOwner()" },
    shell_name = { "ace.ShellBase", "get_NameHash()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    em = { "app.cEnemyContextHolder", "get_Em()" },
    is_boss = { "app.cEnemyContext", "get_IsBoss()" },
    is_zako = { "app.cEnemyContext", "get_IsZako()" },
    scar_state = { "app.cEmModuleScar.cScarParts", "get_State()" },
    scar_change = { "app.cEmModuleScar.cScarParts",
        "changeState(app.cEmModuleScar.cScarParts.STATE, app.TARGET_ACCESS_KEY, System.Boolean)" },
    key_player = { "app.TargetAccessKeyUtil",
        "getPlayerManageInfo(app.TARGET_ACCESS_KEY, System.Boolean, System.Boolean)" },
    key_npc = { "app.TargetAccessKeyUtil", "getNpcHunterCharacter(app.TARGET_ACCESS_KEY, System.Boolean)" },
    info_character = { "app.cPlayerManageInfo", "get_Character()" },
    is_user = { "app.HunterCharacter", "get_IsUserControl()" },
}

local KEY = sdk.find_type_definition("app.TARGET_ACCESS_KEY")
local KEY_UTIL = sdk.find_type_definition("app.TargetAccessKeyUtil")
local KEY_PLAYER = core.enum("app.TARGET_ACCESS_KEY.CATEGORY", "PLAYER")
local KEY_NPC = core.enum("app.TARGET_ACCESS_KEY.CATEGORY", "NPC")

-- Returns "" if the local hunter made the wound, "_NOT_USERCONTROL" for another hunter in range, and nil if nobody
-- gets credit (palico, monster, trap).
local function scar_owner(p, category, index)
    if (category ~= KEY_PLAYER and category ~= KEY_NPC) or index < 0 then
        return nil
    end

    local key = ValueType.new(KEY)
    key:set_field("Category", category)
    key:set_field("UniqueIndex", index)
    local info = KEY_UTIL:get_method(HIT.key_player):call(nil, key, false, false)
    local attacker = info and info:call(HIT.info_character) or KEY_UTIL:get_method(HIT.key_npc):call(nil, key, false)
    if not attacker then
        return nil
    end

    if attacker:call(HIT.is_user) == true then
        return ""
    end

    local apart = (core.position(attacker) - core.position(p.hunter)):length()
    return apart <= boost.rules.param.OtherPlayerAddGaugeRange and "_NOT_USERCONTROL" or nil
end

local OPTIONAL = sdk.find_type_definition("System.Nullable`1<System.Boolean>")

-- A hit into another part of a split arena does not count (beta 0xac6c4e).
local function other_arena(attack)
    local other = attack:get_field("_IsHitDiffArenaArea")
    return other ~= nil and OPTIONAL ~= nil and sdk.get_native_field(other, OPTIONAL, "_HasValue") == true
        and sdk.get_native_field(other, OPTIONAL, "_Value") == true
end

local SCAR = { [0] = "NORMAL", "TEAR", "RAW", "OLD", "HEAL" } -- cScarParts.STATE

local RESET = core.api {
    scene = { "app.cHunterStatus", "resetOnSceneLoad(app.HunterCharacter)" },
    training = { "app.cHunterStatus", "resetOnCommonTrainingArea(app.HunterCharacter)" },
}

local START = core.api {
    player = { "app.cMasterPlayerControllerEntity", "entityStart()" },
    title = { "app.GUIManager", "resetTitleApp()" },
}

local EVENT = core.api {
    bind = { "app.CharacterTimelineEventActorPlayer", "motionBindStart()" },
    character = { "app.CharacterTimelineEventActorPlayer", "get_CmpCharacter()" },
    playing = { "app.DemoMediator", "checkEventPlaying(app.TimelineEventDefine.ID, System.Boolean)" },
}

-- Boost stays on in these. The beta has a fourth, evc2004, which the base game does not have.
local KEPT_IN = { core.enum("app.TimelineEventDefine.ID", "evc2001"),
    core.enum("app.TimelineEventDefine.ID", "evc2002"), core.enum("app.TimelineEventDefine.ID", "evc2003") }

-- A cutscene with the hunter in it ends Boost (CharacterTimelineEventActorPlayer.motionBindStart, beta 0xdb601d1).
local function event_started(actor)
    local p, events = core.player, sdk.get_managed_singleton("app.DemoMediator")
    if not p or not events or not boost.active or not core.same(actor:call(EVENT.character), p.hunter) then
        return
    end

    for _, id in ipairs(KEPT_IN) do
        if events:call(EVENT.playing, id, true) == true then
            return
        end
    end

    boost.request("BOOST_OFF")
end

local function hit_values(info, attack, shell_type, shell_hit)
    local rates = boost.rules.attack
    local power = attack:get_field("_OriginalAttack")

    if rates.shot_rates then
        local owner = info:call(HIT.attack_owner)
        local projectile = owner and owner:call(HIT.component, shell_type)
        local group = projectile and rates.shot_rates.lookup[projectile:call(HIT.shell_name) & 0xffffffff]
        local source = group and attack:call(HIT.source)

        if rates.gun_rate and (sdk.to_int64(shell_hit) & 0xff) ~= 0 then
            power = power * rates.gun_rate(info, attack:get_field("_HitTiming"), projectile)
        end

        return power, source and rates.shot_rates.groups[group][source:call(HIT.index)]
    end

    local source = rates.shell_rates and attack:call(HIT.source)
    local row = source and rates.shell_rates[source:call(HIT.index)]
    return power, row and row[1] == source:call(HIT.power) and row[2]
end

function boost.install(usable)
    local function hunter()
        local p = core.player
        return p and core.cfg.enabled and usable(p) and p or nil
    end

    if HIT.post and HIT.attack_data and HIT.damage_owner and HIT.em then
        local enemy_type = sdk.typeof("app.EnemyCharacter")
        local shell_type = sdk.typeof("app.AppShell")

        -- Only the blade and the weapon's shells come through here. Tackles, kicks and the slinger give no gauge, they go
        -- to the hunter's own handler (beta 0xac7017, 0xac7a80).
        sdk.hook(sdk.find_type_definition("app.cHunterWeaponHandlingBase"):get_method(HIT.post), function(args)
            local p = hunter()
            if not p then
                return
            end

            core.guard("hit gauge", function()
                if not core.same(sdk.to_managed_object(args[2]), p.handling) then
                    return
                end

                local info = sdk.to_managed_object(args[3])
                local attack, owner = info:call(HIT.attack_data), info:call(HIT.damage_owner)
                local enemy = owner and owner:call(HIT.component, enemy_type)
                local holder = enemy and enemy:get_field("_Context")
                local em = holder and holder:call(HIT.em)
                if not attack or not attack:get_type_definition():is_a("app.cAttackParamPl") or not em then
                    return
                end

                local boss = em:call(HIT.is_boss) == true

                -- endemic life gives nothing
                if not boss and em:call(HIT.is_zako) ~= true then
                    return
                end

                local damage = info:call(HIT.damage_data)
                if not damage or not damage:get_type_definition():is_a("app.cDamageParamEm")
                    or other_arena(attack) then
                    return
                end

                local power, rate = hit_values(info, attack, shell_type, args[4])
                boost.on_hit(attack:get_field("_FixAttack") + power, boss,
                    damage:get_field("IsHitWeakPoint_Parts") == true, damage:get_field("IsHitWeakPoint_Scar") == true, rate)
            end)
        end)
    end

    if HIT.scar_change and HIT.scar_state then
        local before, suffix
        local keyed = KEY and KEY_UTIL and HIT.key_player and HIT.key_npc and KEY_PLAYER and KEY_NPC

        sdk.hook(sdk.find_type_definition("app.cEmModuleScar.cScarParts"):get_method(HIT.scar_change),
            function(args)
                local p = hunter()
                before = p and core.guard("wound state", function()
                    return sdk.to_managed_object(args[2]):call(HIT.scar_state)
                end)

                suffix = ""

                if before and keyed then
                    -- the attacker key is passed by reference. If it cannot be read, count the wound as the
                    -- hunter's own
                    local ok, owner = pcall(function()
                        return scar_owner(p, sdk.get_native_field(args[4], KEY, "Category"),
                            sdk.get_native_field(args[4], KEY, "UniqueIndex")) or false
                    end)

                    if ok then
                        suffix = owner
                    else
                        core.fail("wound owner", owner)
                    end
                end
            end,
            function(retval)
                if before and suffix and SCAR[before] and boost.rules then
                    core.guard("wound gauge", boost.add, "SCAR_BREAK_" .. SCAR[before] .. suffix)
                end

                before = nil
                return retval
            end)
    end

    for _, method in pairs(HIT.is_user and RESET or {}) do
        sdk.hook(sdk.find_type_definition("app.cHunterStatus"):get_method(method), function(args)
            core.guard("boost reset", function()
                if sdk.to_managed_object(args[3]):call(HIT.is_user) == true then
                    boost.reset()
                end
            end)
        end)
    end

    -- new hunter status, e.g. after loading a save from the title screen
    if START.player then
        sdk.hook(sdk.find_type_definition("app.cMasterPlayerControllerEntity"):get_method(START.player), function()
            core.guard("boost setup", boost.setup, boost.rules)
        end)
    end

    if START.title then
        sdk.hook(sdk.find_type_definition("app.GUIManager"):get_method(START.title), function()
            boost.training = nil
        end)
    end

    if EVENT.bind and EVENT.character and EVENT.playing then
        local actor

        sdk.hook(sdk.find_type_definition("app.CharacterTimelineEventActorPlayer"):get_method(EVENT.bind),
            function(args)
                actor = sdk.to_managed_object(args[2])
            end, function(retval)

                core.guard("event start", event_started, actor)
                return retval
            end)
    end
end

-- updateHealth (beta 0x14293f0) and Update (beta 0x2fb181): both settings keep the gauge full, "full" the timer too.
local function train(p)
    -- Normal outside the area (beta 0x1429464); the menu's choice applies again on the next visit (0x877f3f3)
    local mode = p.training and boost.training or nil

    if boost.mode and not mode then
        boost.request("BOOST_OFF")
    end

    boost.mode = mode

    if mode then
        boost.gauge = level().max
    end

    if mode == "full" and boost.active then
        boost.timer, boost.timeout = 0, boost.limit <= 0
    end

    return mode == "full"
end

-- The beta counts in the hunter's own seconds (updateBoostAbillity, beta 0x30ff42).
function boost.update(dt, p)
    local rules = boost.rules
    if not rules or p.paused then
        return
    end

    dt = p.seconds or dt

    local param = rules.param
    boost.halted = p.halt

    if p.halt and boost.active then
        boost.request("BOOST_EMPTY")
    end

    local rest = train(p) or p.rest

    if boost.condition == OFF then
        if not rest then
            local fighting = p.combat and not p.stealth -- beta 0x142a184
            local rate = fighting and param.GaugeAutoIncreaseCombatValue or param.GaugeAutoIncreaseValue

            if p.angry then
                rate = rate * param.GaugeAutoIncreaseAngryRate
            end

            -- given once per enraged boss, cleared here only and by the hunter's flag alone (beta 0x2fb377, 0x2fb4f6)
            if not boost.angry and p.angry then
                boost.angry = true
                boost.gauge = clamp(boost.gauge + param.GaugeIncreaseAngryTriggerValue)
            elseif boost.angry and not p.angry_boss then
                boost.angry = false
            end

            boost.gauge = clamp(boost.gauge + rate * level().auto_rate * dt)
        end
    else
        if not rest then
            consume_timer(dt * boost.motion_rate)
        end

        expire()

        if boost.active and boost.armor >= 0 then
            boost.armor = boost.armor - dt

            raise_armor(p)
        end

        if boost.condition == ON_EMPTY and not kept() then
            set_condition(boost.gauge <= 0 and OFF or ON)
        end
    end

    local stocks = boost.gauge // level().need

    if (boost.stocks == 0 or boost.stocks == 1) and stocks >= 2 and not p.camp then
        emit("hint_stocks") -- Update, beta 0x2fb610
    end

    boost.stocks = stocks

    if boost.interval >= 0 then
        boost.interval = boost.interval - dt
    end

    if boost.refused >= 0 then
        boost.refused = boost.refused - dt
    end

    if boost.decided >= 0 then
        boost.decided = boost.decided - dt
    end

    if not kept() then
        boost.priority = -1
    end

    boost.keep, boost.held, boost.broken, boost.motion_rate = false, false, false, 1
end

return boost
