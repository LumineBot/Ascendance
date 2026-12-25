local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local bracer = require("ascendance.player.common.bracer")
local weapon = require("ascendance.player.wpcommon.weapon")
local motions = require("ascendance.motions")
local shots = require("ascendance.player.wp12.shots")
local hud = require("ascendance.player.wp12.hud")
local ammo = {}

local API = core.api {
    moving = { "app.cHunterActionArg", "get_IsEnableInputWorldDir()" },
    direction = { "app.cHunterActionArg", "get_ActionInputWorldDir()" },
    dir4 = { "ace.AceUtil", "calcDir4_FBLR(via.vec3, via.vec3, System.Single, System.Single)" },
    setup = { "app.cHunterContext", "get_CreateInfo()" },
    visual = { "app.cHunterContext", "getVisualCreateInfo()" },
    id = { "app.cHunterCreateInfo", "get_WpID()" },
    performance = { "app.cHunterCreateInfo", "get_ArtianWpPerformanceType()" },
    bonuses = { "app.cHunterCreateInfo", "get_ArtianWpBonusId()" },
    weapon = { "app.WeaponUtil", "getWeaponData(System.Int32, app.WeaponDef.TYPE)" },
    artian = { "app.ArtianUtil", "isArtianWeapon(app.user_data.WeaponData.cData)" },
    numbers = { "app.user_data.WeaponData.cData", "get_ShellNum()" },
    stock = { "app.WeaponUtil",
        "getHeavyBowgunShellInfoArray(app.WeaponDef.HeavyBowgunId, app.CustomizeItemID.ID[], app.ArtianDef.PERFORMANCE_TYPE, app.ArtianDef.BONUS_ID[])" },
    shells = { "app.cHunterWpGunHandling", "get_EquipShellInfo()" },
    selected = { "app.cHunterWpGunHandling", "get_ShellType()" },
    level = { "app.EquipDef.BowgunShellInfo", "get_ShellLv()" },
    capacity = { "app.EquipDef.BowgunShellInfo", "get_Num()" },
    item = { "app.EquipDef.BowgunShellInfo", "get_ItemId()" },
    data = { "app.ItemDef", "Data(app.ItemDef.ID)" },
    unlimited = { "app.user_data.ItemData.cData", "get_Infinit()" },
    riding = { "app.HunterCharacter", "get_IsPorterRiding()" },
    extend = { "app.HunterCharacter", "get_HunterExtend()" },
    count = { "app.HunterCharacter.cHunterExtendBase", "getItemNum(app.ItemDef.ID, app.ItemUtil.STOCK_TYPE)" },
    spend = { "app.HunterCharacter.cHunterExtendBase", "changeItemNum(app.ItemDef.ID, System.Int16, app.ItemUtil.STOCK_TYPE)" },
    ammo = { "app.cHunterWpGunHandling", "getAmmo(System.Int32)" },
    full = { "app.cAmmo", "get_IsFullAmmo()" },
    spare = { "app.cAmmo", "get_HasBackupAmmo()" },
    reserve = { "app.cAmmo", "get_BackupAmmo()" },
    refresh = { "app.cHunterWpGunHandling", "updateAmmo()" },
    save = { "app.cHunterWpGunHandling", "saveReloadShellType(app.AppActionDef.LAYER)" },
    clear = { "app.cHunterWpGunHandling", "clearReloadShellType(app.AppActionDef.LAYER)" },
    reload = { "app.cHunterWpGunHandling", "reloadAmmo(app.AppActionDef.LAYER)" },
    all = { "app.cHunterWpGunHandling", "allReloadAmmo()" },
    energy = { "app.cHunterWp12Handling", "addEnergy(System.Single, System.Boolean)" },
    snipe = { "app.cHunterWp12Handling", "get_SnipeAmmo()" },
    secondary = { "app.HunterCharacter", "get_ReserveWeaponHandling()" },
    scene = { "app.cHunterStatus", "resetOnSceneLoad(app.HunterCharacter)" },
    retry = { "app.cHunterStatus", "resetOnRetryArenaQuest(app.HunterCharacter)" },
    training_in = { "app.cHunterStatus", "resetOnEnterTrainingArea(app.HunterCharacter)" },
    training_out = { "app.cHunterStatus", "resetOnLeaveTrainingArea(app.HunterCharacter)" },
    distance = { "app.cHunterSkill", "getDodgeDistRate(app.HunterDef.DODGE_TYPE)" },
    skill_level = { "app.cHunterSkill", "getSkillLevel(app.HunterDef.Skill, System.Boolean, System.Boolean)" },
    judge = { "app.btable.PlCommand.cWpGunReloadJudge",
        "judge(app.cPlayerBTableCommandWork, app.btable.PlCommand.cOptionArg)" },
    reload_start = { "app.WpGunActions.cReloadBase", "doEnter()" },
    sub_start = { "app.WpGunSubActions.cReloadBase", "doEnter()" },
    hunter = { "app.cHunterActionBase", "get_Chara()" },
    continuing = { "app.cHunterWpGunHandling", "get_IsContineReload()" },
    requested = { "app.cHunterWpGunHandling", "get_IsRequestedNoAmmoReload()" },
}

local pouch = core.enum("app.ItemUtil.STOCK_TYPE", "POUCH")
-- PlayerSkillParam02._DodgeDistWp12BoostReloadData matches _DodgeDistWp12DodgeData.
local dodge = core.enum("app.HunterDef.DODGE_TYPE", "WP12_DODGE")
local base = core.enum("app.AppActionDef.LAYER", "BASE")
local sub = core.enum("app.AppActionDef.LAYER", "SUB")
local item_data = sdk.find_type_definition("app.ItemDef"):get_method(API.data)
local stock_info = sdk.find_type_definition("app.WeaponUtil"):get_method(API.stock)
local weapon_data = sdk.find_type_definition("app.WeaponUtil"):get_method(API.weapon)
local is_artian = sdk.find_type_definition("app.ArtianUtil"):get_method(API.artian)
local dir4 = sdk.find_type_definition("ace.AceUtil"):get_method(API.dir4)
local first = kit.set("cCompressReload", "cCompressReloadContinuous")
local first_shot = core.enum("app.HunterDef.Skill", "HunterSkill_198")
local after = kit.set("cBoostActionEnd", "cBoostActionEndToMove")
local passive = kit.set("cReloadMiddle", "cReloadHigh", "cJumpAttackLand")
local just = kit.set("cGuardReaction_Tech", "cGuardReaction_TechMiddle", "cBlockFinish")
local guard = kit.set("cGuardReaction_Small", "cGuardReaction_Middle", "cGuardReaction_Large")
local stance = kit.set("cIdle", "cIdleTurn", "cMove", "cMoveStop", "cMoveTurn", "cAimIdle", "cAimWalk", "cAimWalkStop")
local directions = { [0] = 25, 28, 26, 27 }
local lock = "aim attack walk dodge sheathe slinger whetstone"

local function artian_rounds(stock)
    local enabled, start = {}, 0

    for _, last in ipairs({ 2, 6, 11 }) do
        local pick, level, capacity = nil, -1, 0

        for index = start, last do
            local row = stock:get_element(index)
            local count = row and row:call(API.capacity) or 0
            local rank = row and row:call(API.level)
            if count > 0 and (rank > level or rank == level and count > capacity) then
                pick, level, capacity = index, rank, count
            end
        end

        if pick then
            enabled[pick] = true
        end

        start = last + 1
    end

    return enabled
end

-- doSetup (0xedb10d) replaces the ammo objects. Swapping weapons keeps both sets.
local owner, active
local stores = {}

local function setup(wp, p, info, hunter, hand)
    if hunter ~= owner then
        owner, stores = hunter, {}
    elseif next(stores) then
        local reserve = p.hunter:call(API.secondary)

        for key in pairs(stores) do
            if key ~= hand and not (reserve and reserve:get_address() == key) then
                stores[key] = nil
            end
        end
    end

    local context = p.hunter:call(core.API.hunter_context)
    local create = context:call(API.setup)
    local id = create and create:call(API.id)
    local enabled = wp.data.compression[id]
    local visual = enabled and context:call(API.visual)
    -- getShellNum (0x3ea823) and getShellLv (0x3e9eca) precede the ordinary magazine and powder bonuses.
    local performance = visual and visual:call(API.performance)
    local stock = visual and stock_info:call(nil, id, nil, performance, visual:call(API.bonuses))
    local data = stock and performance >= 0 and weapon_data:call(nil, id, wp.type)
    local crafted, numbers

    if data and is_artian:call(nil, data) then
        crafted = stock_info:call(nil, id, nil, performance, nil)
        enabled = artian_rounds(crafted)
        numbers = data:call(API.numbers)
    end

    local previous = stores[hand]
    hud.reset()
    wp.magazines, wp.ammo_items = {}, {}

    for index in pairs(enabled or {}) do
        local row = info:get_element(index)
        local raw = stock and stock:get_element(index)
        if raw and raw:call(API.capacity) > 0 and row and row:call(API.capacity) > 0 then
            local item = row:call(API.item)
            local entry = item_data:call(nil, item)
            local box = p.handling:call(API.ammo, index)
            local address = box and box:get_address()
            local old = previous and previous.weapon == id and previous.slots[index]
            local count = raw:call(API.capacity)

            if crafted then
                -- getShellNum (0x3ea93a, 0x3eaaa3) adds reinforcement but skips the ordinary round's performance bonus.
                local pair = numbers:read_dword(0x20 + (index // 2) * 4)
                local base_count = (pair >> ((index % 2) * 16)) & 0xffff
                count = base_count + count - crafted:get_element(index):call(API.capacity)
            end

            local limit = (count + 1) // 2
            local level = raw:call(API.level)
            local keep = old and address and old.address == address and old.item == item

            wp.magazines[index] = {
                index = index,
                item = item,
                address = address,
                unlimited = entry and entry:call(API.unlimited),
                level = level,
                shell = level ~= row:call(API.level) and row or nil,
                limit = limit,
                loaded = keep and math.min(old.loaded, limit) or 0,
            }

            wp.ammo_items[item] = wp.magazines[index]
        end
    end

    if not next(wp.ammo_items) then
        wp.ammo_items = nil
    end

    stores[hand] = { weapon = id, slots = wp.magazines }
    active, wp.shell_info = hand, info:get_address()
end

local function available(p, mag, cost)
    if not mag or mag.loaded >= mag.limit then
        return 0
    end

    local left = mag.limit - mag.loaded

    if p.training or mag.unlimited then
        return left
    end

    local box = p.handling:call(API.ammo, mag.index)
    return box and math.min(left, box:call(API.reserve) // cost) or 0
end

-- cHunterWpGunHandling.reloadCompressAmmo, 0x5bd3530
local function load(wp, p, mag)
    local param = wp.data.param
    local cost = param.NeedCompressReloadAmmo
    local rounds = math.min(param.CompressReloadAmmo, available(p, mag, cost))
    if rounds <= 0 then
        return
    end

    if not p.training and not mag.unlimited then
        local player = p.hunter:call(API.extend)
        local before = player:call(API.count, mag.item, pouch)
        rounds = math.min(rounds, before // cost)
        if rounds <= 0 then
            return
        end

        player:call(API.spend, mag.item, -rounds * cost, pouch)
        rounds = math.min(rounds, (before - player:call(API.count, mag.item, pouch)) // cost)
        p.handling:call(API.refresh)
    end

    mag.loaded = mag.loaded + math.max(0, rounds)
end

-- cHunterWp12Handling.boostReloadAmmo, 0x5c11e50
local function accelerated(wp, p, s)
    local param, handling = wp.data.param, p.handling
    boost.confirm()

    if not s.options.just then
        handling:call(API.reload, base)
        handling:call(API.energy, param.BoostReloadAddEnergy, true)
        handling:call(API.refresh)
        return
    end

    handling:call(API.all)

    for _, mag in pairs(wp.magazines) do
        mag.loaded = math.min(mag.limit, mag.loaded + param.BoostReloadJustAddCompressAmmo)
    end

    handling:call(API.energy, param.BoostReloadJustAddEnergy, true)
    local snipe = handling:call(API.snipe)
    local loaded = snipe and snipe:get_field("_CurrentAmmo")
    if loaded and loaded < snipe:get_field("_MaxAmmo") then
        snipe:set_field("_CurrentAmmo", math.min(loaded + param.BoostReloadJustAddSnipeAmmo, snipe:get_field("_MaxAmmo")))
    end
end

local function held(p)
    return core.keep(p, "KEEP_ATTACK_00") and not core.keep(p, "KEEP_ATTACK_01")
end

local function compress_input(p)
    local mode = core.cfg.hb_reload or 0
    return mode == 2 or (mode == 0) == core.keep(p, "AIM")
end

local function open(wp, p, s, flag)
    local _, cancel = wp.tracks(p)
    return stance[s.class] or wp.parts.open(p, cancel, flag)
end

local function can_reload(wp, p)
    local normal = p.handling:call(API.ammo, wp.ammo_type)
    return normal and not normal:call(API.full) and normal:call(API.spare)
end

local function charging(wp, p, s)
    if not (wp.can_compress and wp.magazine and p.drawn and wp.row(p, "cCompressReload") and held(p)
        and compress_input(p)) or p.handling:call(wp.api.energy) or p.hunter:call(API.riding)
        or p.handling:call(API.continuing) or p.handling:call(API.requested)
        or available(p, wp.magazine, wp.data.param.NeedCompressReloadAmmo) == 0 then
        return
    end

    local _, cancel = wp.tracks(p)
    return stance[s.class] or wp.parts.open(p, cancel, "COMPRESS_RELOAD") or wp.parts.pre_open(p, cancel, "COMPRESS_RELOAD")
end

-- cChangeEnergyMode.doUpdate (0x788907, 0x788937) checks both base-layer cancels.
local function reload_locked(wp, p)
    local _, shoot = kit.game_window(p, "CancelIndex_Shoot", "app.motion_track.Wp12Cancel")
    if shoot then
        return false
    end

    local _, cancel = wp.tracks(p)
    if not (cancel and cancel.COMPRESS_RELOAD) then
        return true
    end

    -- applyFilter (0x90fdbe3). WpOnReload and BadConditionEx00 both use page 0.
    local manager = p.hunter:get_field("_MotionSequenceFilterManager")
    local filters = manager and manager:get_field("_Filters")
    local once = manager and manager:get_field("_Filters_OneMotion")
    local mask = (filters and filters:read_dword(0x20) or 0) | (once and once:read_dword(0x20) or 0)

    return not kit.in_window(cancel, "COMPRESS_RELOAD", p.frame, {
        [1] = mask & (1 << 1) ~= 0,
        [22] = mask & (1 << 22) ~= 0,
    })
end

local function update_sub(wp, p, s)
    local category, index = core.live_action(p.hunter, true)
    local change = wp.data.actions.sub_cChangeEnergyMode
    s.reload_locked = category == change[1] and index == change[2] and reload_locked(wp, p)

    local light, middle = wp.data.actions.sub_cReloadLight, wp.data.actions.sub_cReloadMiddle
    wp.sub_reload = p.handling:get_field("_ReloadShellTypeLayer") == sub
        and (category == light[1] and index == light[2] or category == middle[1] and index == middle[2])
end

-- acBoostPassiveTrigger._IsCheckBoostOnCommand is false on both reload layers and JumpAttackLand.
local function reload_window(wp, p, s)
    if boost.active or s.name then
        return false
    end

    local layer = passive[s.class] and p.layer or wp.sub_reload and motions.sub_layer(p, 0)
    if not layer or layer:call(core.API.layer_bank) ~= wp.data.main_bank then
        return false
    end

    local row = wp.data.base_windows[layer:call(core.API.layer_motion)]
    local frame = layer:call(core.API.layer_frame)
    return row and kit.in_window(row.flags, "Basic02_BoostTriggerTiming", frame)
        and kit.in_window(row.cancel, "BOOST_RELOAD", frame)
end

function ammo.update(wp, p, s)
    local info = p.handling:call(API.shells)
    local hunter, hand = p.hunter:get_address(), p.handling:get_address()
    if info and (active ~= hand or hunter ~= owner or info:get_address() ~= wp.shell_info) then
        setup(wp, p, info, hunter, hand)
    elseif not info and active then
        ammo.reset(wp)
    end

    wp.magazines = wp.magazines or {}
    wp.ammo_type = p.handling:call(API.selected)
    wp.magazine = wp.magazines[wp.ammo_type]
    update_sub(wp, p, s)

    local hold = s.compress
    s.tap = nil

    if s.reload_locked then
        if hold and hold.magazine ~= wp.magazine then
            s.compress = nil
        end
    elseif charging(wp, p, s) then
        if not hold or hold.magazine ~= wp.magazine then
            hold = { magazine = wp.magazine, time = 0 }
            s.compress = hold
        end

        hold.time = hold.time + (p.seconds or 0)
    else
        if hold and hold.magazine == wp.magazine and not core.keep(p, "KEEP_ATTACK_00")
            and not core.keep(p, "KEEP_ATTACK_01") and p.drawn and not p.handling:call(wp.api.energy)
            and not p.hunter:call(API.riding) and can_reload(wp, p) then
            s.tap = hold
        end

        s.compress = nil
    end

    shots.update(wp, p, s)
end

function ammo.prepare(wp, p, s)
    if s.name == "cShootExtraHeavy" then
        shots.prepare(wp, p, s)
    end
end

function ammo.enter(wp, p, s, old)
    if s.name == "cBoostReload" then
        -- Base 0x872732f saves this input after the hook. Beta 0x60f7517 uses hunter forward even when aiming.
        local arg = wp.arg(p)
        local dir = arg:call(API.moving) and dir4:call(nil, weapon.forward(p), arg:call(API.direction), 45.0, 135.0)
        s.motion = directions[dir] or 29
        wp.replace(s, s.action:get_field("_SetMotionID"), "_MotionSetID", wp.motion(s.motion))

        if s.options.passive and not boost.active and boost.request("BOOST_TRIGGER") then
            bracer.effect("PL_GAUNTLET_BOOST_TRIGGER")
        end

        p.handling:call(API.save, base)
    elseif first[s.name] then
        s.magazine = s.name == "cCompressReload" and wp.magazine or old and old.magazine
        s.hold_time, s.more = 0, s.name == "cCompressReloadContinuous"
    end

    shots.enter(wp, p, s, old)
end

function ammo.exit(wp, p, old, s)
    if old.name == "cBoostReload" then
        p.handling:call(API.clear, base)
    elseif old.faster_reload then
        weapon.speed(p, 1.0)
    end
end

function ammo.step(wp, p, s)
    if s.fresh and (first[s.name] or s.name == "cCompressReloadEnd") then
        local level = p.hunter:call(core.API.skill):call(API.skill_level, first_shot, false, true)
        -- getSkillFirstShotCompressReloadSpeedRate (0xaab4500).
        local rate = wp.data.param.FirstShotCompressReload[level]
        if rate then
            weapon.multiply(p, rate)
            s.faster_reload = true
        end
    end

    if reload_window(wp, p, s) and boost.available("BOOST_TRIGGER") then
        wp.trigger_row, wp.window = true, true
    end

    if p.bank ~= wp.data.bank or p.motion_id ~= s.motion then
        return
    end

    if s.name == "cBoostReload" then
        boost.hold(0)

        if not s.scaled then
            local skill = p.hunter:call(core.API.skill)
            wp.scale(p, skill:call(API.distance, dodge))
            s.scaled = true
        end

        if not s.loaded and wp.fired(p, s, "ReloadTrg") then
            s.loaded = true
            accelerated(wp, p, s)
        end
    elseif first[s.name] then
        local param = wp.data.param

        if wp.fired(p, s, "ReloadTrg") and (s.more or not s.loaded) then
            load(wp, p, s.magazine)
            s.loaded = true
        end

        local _, _, flags = wp.tracks(p)
        local active = kit.in_window(flags, "ActionFlag1", p.frame)
        if s.name == "cCompressReload" and not s.more and active then
            s.hold_time = held(p) and s.hold_time + (p.seconds or 0) or 0
            s.more = s.hold_time >= param.ContinuousCompressReloadTime
        elseif s.name == "cCompressReloadContinuous" and s.loaded then
            s.more = s.more and held(p) and available(p, s.magazine, param.NeedCompressReloadAmmo) > 0
            s.ending = not s.more and not active
        end
    end
end

local function special(wp, p, s)
    if boost.active and (just[s.class] or guard[s.class] or after[s.name]) and wp.row(p, "cBoostReload")
        and wp.input(p, "ATTACK_00_DELAY", "BOOST_RELOAD") then
        return wp.start(p, "cBoostReload", lock, { just = not guard[s.class] })
    end
end

function ammo.transitions(wp, p, s)
    -- cHunterWp12Handling.checkBoostReloadTrigger (0xb279b0)
    if kit.press("BOOST_TRIGGER").pushed and not wp.parts.chord() and reload_window(wp, p, s) then
        boost.input("BOOST_TRIGGER")

        if boost.available("BOOST_TRIGGER") then
            return wp.start(p, "cBoostReload", lock, { passive = true })
        end
    end

    if first[s.name] then
        wp.parts.claim(lock)

        if p.bank == wp.data.bank and p.motion_id == s.motion then
            if s.name == "cCompressReload" and motions.over(p) then
                local more = s.more and available(p, s.magazine, wp.data.param.NeedCompressReloadAmmo) > 0
                wp.start(p, more and "cCompressReloadContinuous" or "cCompressReloadEnd", lock)
            elseif s.ending then
                wp.start(p, "cCompressReloadEnd", lock)
            end
        end

        return true
    end

    return special(wp, p, s)
end

function ammo.commands(wp, p, s)
    if not s.reload_locked and s.compress and s.compress.time >= wp.data.param.CompressReloadTime
        and open(wp, p, s, "COMPRESS_RELOAD") then
        return wp.start(p, "cCompressReload", lock)
    end

    if boost.active and wp.row(p, "cBoostReload") and not (just[s.class] or guard[s.class] or after[s.name])
        and not p.handling:call(wp.api.energy) and not p.hunter:call(API.riding)
        and (wp.input(p, "ATTACK_00_DELAY", "BOOST_RELOAD", stance[s.class]) or s.tap and s.tap.boost)
        and not s.reload_locked and can_reload(wp, p) then
        if s.compress then
            s.compress.boost = true
        elseif open(wp, p, s, "BOOST_RELOAD") then
            s.tap = nil
            return wp.start(p, "cBoostReload", lock)
        end
    end

    return shots.commands(wp, p, s)
end

function ammo.select(wp, p, class, old)
    return shots.select(wp, p, class, old)
end

function ammo.redirect(wp, p, s, target, category)
    if first[s.name] and category == 2 then
        return true
    end

    return shots.redirect(wp, p, s, target)
end

function ammo.reset(wp)
    active = nil
    wp.shell_info, wp.magazines, wp.ammo_items, wp.magazine, wp.sub_reload = nil, {}, nil, nil, false
    hud.reset()
    shots.reset(wp)
end

-- cWpGunReloadJudge (0x1a2f1f8, 0x1a2f744) keeps a valid tap while the compression timer runs.
local function reload_hooks(wp)
    sdk.hook(sdk.find_type_definition("app.btable.PlCommand.cWpGunReloadJudge"):get_method(API.judge), function(args)
        local p, s = wp.player(), wp.state
        if p and wp.ready and s and (s.reload_locked or s.compress or s.tap) then
            local work = sdk.to_managed_object(args[3])
            if work and core.same(work:get_field("_Character"), p.hunter) then
                thread.get_hook_storage().reload = s
            end
        end
    end, function(retval)

        local s = thread.get_hook_storage().reload
        if s and s.reload_locked then
            return sdk.to_ptr(0)
        end

        if s and s.compress then
            local kind = sdk.to_int64(retval) & 0xffffffff
            if kind ~= 0 then
                s.compress.kind = kind
            end

            return sdk.to_ptr(0)
        end

        return s and s.tap and s.tap.kind and sdk.to_ptr(s.tap.kind) or retval
    end)

    -- WpGunActions and WpGunSubActions cReloadBase.doUpdate, 0xe71ed1 and 0xb27c68.
    local function start(owner, method)
        sdk.hook(sdk.find_type_definition(owner):get_method(method), function(args)
            local p = wp.player()
            if p and wp.ready and compress_input(p) and not p.handling:call(API.continuing) then
                local action = sdk.to_managed_object(args[2])
                if core.same(action:call(API.hunter), p.hunter) then
                    thread.get_hook_storage().reload = action
                end
            end
        end, function(retval)

            local action = thread.get_hook_storage().reload
            if action then
                action:set_field("_IsContinueReload", false)
            end

            return retval
        end)
    end

    start("app.WpGunActions.cReloadBase", API.reload_start)
    start("app.WpGunSubActions.cReloadBase", API.sub_start)
end

local function reset_hooks(wp)
    local status = sdk.find_type_definition("app.cHunterStatus")
    local retry = 0

    local function ours(args)
        local hunter = owner and sdk.to_managed_object(args[3])
        return hunter and hunter:get_address() == owner
    end

    local function clear(args)
        if ours(args) then
            owner, stores = nil, {}
            ammo.reset(wp)
        end
    end

    -- Arena retry calls resetOnSceneLoad without checkClearLoadedCompressAmmo (0x877f7a5).
    sdk.hook(status:get_method(API.retry), function(args)
        if core.guard("Compressed ammo retry", ours, args) then
            thread.get_hook_storage().retry = true
            retry = retry + 1
        end
    end, function(retval)

        if thread.get_hook_storage().retry then
            retry = retry - 1
        end

        return retval
    end)

    sdk.hook(status:get_method(API.scene), function(args)
        if retry == 0 then
            core.guard("Compressed ammo scene", clear, args)
        end
    end)

    for _, method in ipairs({ API.training_in, API.training_out }) do
        sdk.hook(status:get_method(method), function(args)
            core.guard("Compressed ammo training", clear, args)
        end)
    end
end

function ammo.install(wp)
    local start = wp.data.motions[wp.clips.cCompressReload].trigger
    local loop = wp.data.motions[wp.clips.cCompressReloadContinuous].trigger
    wp.can_compress = start and start.ReloadTrg and loop and loop.ReloadTrg

    reset_hooks(wp)
    reload_hooks(wp)
    shots.install(wp)
    hud.install(wp)
end

return ammo
