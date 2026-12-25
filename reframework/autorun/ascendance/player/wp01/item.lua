local core = require("ascendance.core")
local kit = require("ascendance.kit")
local motions = require("ascendance.motions")
local fx = require("ascendance.fx")
local sound = require("ascendance.sound")
local status = require("ascendance.player.wpcommon.status")
local data = require("ascendance.data.wp01")
local accessory = require("ascendance.player.wp01.accessory")
local item = {}

local API = core.api {
    weapon = { "app.HunterCharacter", "get_Weapon()" },
    reserve = { "app.HunterCharacter", "get_ReserveWeaponHandling()" },
    update_reserve = { "app.cHunterWp01Handling", "doUpdateReserve()" },
    setup = { "app.cHunterWp01Handling", "doSetup(System.Boolean)" },
    reset = { "app.cHunterWeaponHandlingBase", "resetForInit(System.Boolean)" },
    object = { "via.Component", "get_GameObject()" },
    extend = { "app.HunterCharacter", "get_HunterExtend()" },
    used = { "app.HunterCharacter", "get_UsedItemID()" },
    count = { "app.HunterCharacter.cHunterExtendBase", "getItemNum(app.ItemDef.ID, app.ItemUtil.STOCK_TYPE)" },
    item = { "app.ItemDef", "Data(app.ItemDef.ID)" },
    infinite = { "app.user_data.ItemData.cData", "get_Infinit()" },
    use = { "app.HunterCharacter.cHunterExtendBase", "useItem(app.ItemDef.ID, System.Boolean, app.ItemDef.ID)" },
    success = { "app.HunterCharacter.cHunterExtendBase", "successItem(app.ItemDef.ID, System.Int32, System.Boolean, ace.ShellBase, System.Single, System.Boolean, app.ItemDef.ID, System.Boolean)" },
    hit = { "app.cHunterWp01Handling", "doOnHit_AttackPre(app.HitInfo, System.Boolean, System.Boolean)" },
    attack = { "app.HitInfo", "get_AttackData()" },
    damage = { "app.HitInfo", "get_DamageData()" },
    target = { "app.HitInfo", "get_DamageObj()" },
    tag = { "via.GameObject", "get_TagValue()" },
    blocked = { "ace.Bitset", "isOn(System.Int32)" },
    critical = { "app.cHunterSkill", "getCalcCriticalAdd(app.HunterCharacter, System.Boolean)" },
    heal = { "app.cHunterSkill", "getSkillHealUpRate()" },
    level = { "app.cHunterSkill", "getSkillLevel(app.HunterDef.Skill, System.Boolean, System.Boolean)" },
    sharpness = { "app.cHunterWeaponHandlingBase", "get_Kireaji()" },
    restore = { "app.cWeaponKireaji", "resetKireaji()" },
    sharpen = { "app.cWeaponKireaji", "healKireaji(System.Int32)" },
    potion = { "app.cHunterHealth", "beginPotionHeal(app.PlayerDef.cContinuousHealParam, System.Int32, System.Single)" },
    timing = { "app.PlayerDef.cContinuousHealParam", "setOverwriteData(System.Single, System.Single, System.Single, System.Single, System.Single)" },
    finish = { "app.cHunterHealth", "endPotionHeal(System.Int32, app.HunterCharacter)" },
    flag = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    table_flag = { "app.HunterCharacter", "onHunterBTableCommandFlag(app.HunterDef.BTABLE_COMMAND_FLAG)" },
    set = { "System.Collections.BitArray", "Set(System.Int32, System.Boolean)" },
}

local param, ids = data.param, data.guide.ids
local pouch = core.enum("app.ItemUtil.STOCK_TYPE", "POUCH")
local dead = core.enum("app.cDamageParamEm.STATUS_BIT", "DEAD")
local enemy = core.enum("app.GameObjectTag.Value", "Enemy")
local animal = core.enum("app.GameObjectTag.Value", "Animal")
local definition = sdk.find_type_definition("app.ItemDef"):get_method(API.item)

local function available(p, id)
    if p.hunter:call(API.extend):call(API.count, id, pouch) > 0 then
        return true
    end

    local entry = definition:call(nil, id)
    return entry and entry:call(API.infinite)
end

local no_guard = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "DISABLE_GUARD_START")
local no_menu = core.enum("app.HunterDef.CONTINUE_FLAG", "DISABLE_START_MENU")
local show_edge = core.enum("app.HunterDef.CONTINUE_FLAG", "OPEN_KIREAJI_HUD")
local friends = core.enum("app.HunterDef.CONTINUE_FLAG", "ITEM_FRIEND_EFFECTIVE")
local tent = core.enum("app.HunterDef.CONTINUE_FLAG", "IN_TENT")
local temporary = core.enum("app.HunterDef.CONTINUE_FLAG", "IN_TEMP_TENT")

local finish = kit.set("cAimComboFinishLight", "cAimComboFinishStrong", "cAimComboFinishBash",
    "cAimComboFinishLightLand", "cAimComboFinishStrongLand")

-- Wp01ActionParam02.getItemAttackEnchantParamHeal / Critical (0x84f3190, 0x84f3210).
local heal = { [1] = "0000", [119] = "0000", [2] = "0001", [197] = "0001", [11] = "0010", [199] = "0010",
    [174] = "0201", [200] = "0201", [177] = "0204", [203] = "0204" }
local critical = { [167] = "0194", [168] = "0195", [169] = "0196", [125] = "0152", [175] = "0202", [201] = "0202" }
local whet = { [270] = param.ItemAttackKireajiFish_HealValue, [683] = param.ItemAttackKireajiFishGR_HealValue }
local draw = core.enum("app.motion_track.HunterCommonCancel.TYPE", "WP_ON")
local force_draw = core.enum("app.WeaponDef.CONTINUE_FLAG", "FORCE_WP_ON")
local sub, common = {}, {}

local function register(action, index, guide)
    local row = { guide = guide }
    sub[action[2]], common[index] = row, row
end

register(data.actions.sub_cUseDrinkItem, core.enum("app.PlayerCommonSubAction.ID", "USE_DRINK_ITEM"), ids.WP01_EXP_USE_DRINK_ITEM)
register(data.actions.sub_cNoUseDrinkItem, core.enum("app.PlayerCommonSubAction.ID", "NO_USE_DRINK_ITEM"), ids.WP01_EXP_NO_USE_DRINK_ITEM)
register(data.actions.sub_cUseTabletItem, core.enum("app.PlayerCommonSubAction.ID", "USE_TABLET_ITEM"), ids.WP01_EXP_USE_TABLET_ITEM)
register(data.actions.sub_cNoUseTabletItem, core.enum("app.PlayerCommonSubAction.ID", "NO_USE_TABLET_ITEM"), ids.WP01_EXP_NO_USE_TABLET_ITEM)
register(data.actions.sub_cUsePowderItem, core.enum("app.PlayerCommonSubAction.ID", "USE_POWDER_ITEM"), ids.WP01_EXP_USE_POWDER_ITEM)

local toishi = { guide = ids.WP01_EXP_USE_ITEM_TOISHI }

local function effect(p, name, id, multiple)
    local e = data.effects["ADD_ITEM_" .. name]
    local aura = name:sub(1, 8) == "ENCHANT_"
    local owner = aura and p.hunter:call(API.weapon) or p.hunter
    local parent = owner:call(API.object):call(core.API.object_transform)
    local externs = {}

    for i, v in ipairs(e.externs) do
        externs[i] = { name = v.name, type = v.type, value = v.name == "IsMultiple" and multiple or v.value, bool = v.bool,
            color = v.name == "Color" and param.ItemColor[id] or v.color }
    end

    if e.sound then
        sound.trigger(p.hunter, e.sound)
    end

    return fx.play { path = e.path, group = e.group, filter_group = true, joint = e.joint, parent = parent, externs = externs, kind = aura and "weapon" or "body" }
end

-- changeWeaponFromReserve swaps the handling objects even with two swords (base 0x8b04170).
local coatings = {}

local function hide(state)
    for _, v in pairs(state.coats) do
        fx.stop(v.handle)
        v.handle = nil
    end
end

local function clear(owner)
    local state = coatings[owner]
    if state then
        hide(state)
        coatings[owner] = nil
    end
end

local function keep_equipped(p, held)
    if not next(coatings) then
        return
    end

    local hunter = p and core.cfg.enabled and p.hunter
    local id = hunter and hunter:get_address()
    local reserve = hunter and hunter:call(API.reserve)
    local spare = reserve and reserve:get_address()

    for owner, state in pairs(coatings) do
        if owner == spare and state.hunter == id then
            hide(state)
        elseif owner ~= held or state.hunter ~= id then
            clear(owner)
        end
    end
end

local function active(p)
    local state = p and coatings[p.handling:get_address()]
    if state and state.hunter == p.hunter:get_address() then
        return state
    end
end

-- PlayerSkillParam._PowerProlongeWp01Data, getSkillPowerProlongeTimeRate (0xaac4bd).
local prolong = core.enum("app.HunterDef.Skill", "HunterSkill_023")

local function coat(p, use)
    local id = use.id
    local key = heal[id] or critical[id]
    if not key then
        return
    end

    local owner = p.handling:get_address()
    keep_equipped(p, owner)

    local state = coatings[owner] or {
        hunter = p.hunter:get_address(),
        coats = {},
        both = false,
        fade = param.ItemAttack_MultipleEffectFadeTime,
    }

    coatings[owner] = state
    local rule = param["ItemAttackEnchant_" .. key]
    local name = heal[id] and "HEAL" or "CRITICAL"
    local old = state.coats[name]
    local level = p.hunter:call(core.API.skill):call(API.level, prolong, false, true)
    local duration = (param.PowerProlonge[level] or 1.0) * rule.ValidTime
    state.coats[name] = { rule = rule, id = id, time = math.max(old and old.time or 0, duration),
        duration = old and old.time >= duration and old.duration or duration, handle = old and old.handle,
        flash = param.ItemAttack_HitHealEffectInterval }
end

local function current(p, s)
    if p.drawn and s.class == "cUseItemToishi" or not p.drawn and s.category == 0 and s.index == 179 then
        return toishi, p.hunter:call(core.API.base_controller):call(core.API.action_object)
    end

    local category, index = core.live_action(p.hunter, true)
    local row = p.drawn and category == 2 and sub[index] or not p.drawn and category == 0 and common[index]
    if row then
        return row, p.hunter:call(core.API.sub_controller):call(core.API.action_object)
    end
end

-- checkItemAttackOnUpdate (0xd3d3150). The sublayer's _Wp01ItemAttack windows match _BOOST_ITEM_ATTACK.
local function draw_window(p)
    local layer = motions.sub_layer(p, 0)
    if not layer or layer:call(core.API.layer_bank) ~= 2 then
        return false
    end

    local motion = layer:call(core.API.layer_motion)
    local frame = layer:call(core.API.layer_frame)
    local cancel = data.common_cancel[2][motion]
    local span = cancel and cancel.BOOST_ITEM_ATTACK and cancel.BOOST_ITEM_ATTACK[1]
    if not span or frame < span[1] or frame > span[2] or frame == span[2] and frame < layer:call(core.API.layer_end) then
        return false
    end

    -- plc_ItemUse_202 opens draw at frame 0. The base game opens pre-draw at 19 and draw at 34.
    if motion >= 202 and motion <= 204 and frame < 34 then
        local tracks = p.hunter:get_field("_HunterMotionSupporter"):get_field("_CommonCancelMotionSeq")
        local seq = tracks and tracks:get_size() > 1 and tracks:get_element(1)
        if seq and seq:get_type_definition():is_a("app.motion_track.HunterCommonCancel") then
            if frame < 19 then
                seq:get_field("_PreCancelFlags"):call(API.set, draw, true)
            end

            seq:get_field("_CancelFlags"):call(API.set, draw, true)
        end
    end

    return true
end

local function start(wp, p, use, sheathed)
    if not use.spent and available(p, use.id) then
        if sheathed then
            p.hunter:call(wp.api.flag, force_draw)
        end

        return wp.start(p, "cBoostItemAttack", "attack guard aim walk whetstone", { use = use })
    end
end

function item.commands(wp, p, s)
    if s.name or wp.pending then
        return
    end

    -- checkItemAttackOnWpOn (0x5cf2010) runs after the normal or moving draw starts.
    if s.draw_item then
        return start(wp, p, s.draw_item, true)
    end

    local row, action = current(p, s)
    if not action then
        wp.using = nil
        return
    end

    local id

    if row == toishi then
        id = action:get_field("_ItemId")
    elseif action:get_type_definition():get_field("_ItemID") then
        id = action:get_field("_ItemID")
    end

    if not id or id < 0 then
        id = p.hunter:call(API.used)
    end

    local kind = param.ItemAction[id]
    if not kind or wp.used_action and core.same(action, wp.used_action) then
        wp.using = nil
        return
    end

    if (action:get_type_definition():is_a("app.PlayerCommonAction.cUseItemToishi")
        or action:get_type_definition():is_a("app.PlayerCommonSubAction.cUsePowderItem")) and action:get_field("_IsSuccess") then
        wp.using = nil
        return
    end

    local use = wp.using
    if not use or use.id ~= id or not core.same(action, use.action) then
        use = { row = row, kind = kind, id = id, action = action }
        wp.using = use
    end

    if not p.drawn then
        if row == toishi then
            -- checkItemAttackCommand (0xd490cc0), _Wp01ItemAttack spans plc_ItemUse_330 only.
            if p.bank == 2 and p.motion_id == 330 and p.frame >= 0 and p.frame <= 77
                and action:get_field("_Phase") == 0 and core.command(p, "ATTACK_00_DELAY") then
                return start(wp, p, use, true)
            end
        else
            use.decided = available(p, id) and draw_window(p)
        end

        return
    end

    -- cWp01CanItemAttack.executeNormal (0x1a2eed0).
    local _, cancel = wp.tracks(p)
    local open = wp.parts.open(p, cancel, "BOOST_ITEM_ATTACK")

    if open or wp.parts.pre_open(p, cancel, "BOOST_ITEM_ATTACK") then
        use.pushed = use.pushed or core.command(p, "ATTACK_00") or core.command(p, "ATTACK_SP_00")
    end

    if open and use.pushed then
        return start(wp, p, use)
    end
end

function item.guide(wp)
    return wp.using and wp.using.row.guide
end

function item.enter(wp, p, s)
    if s.name == "cBoostItemAttack" then
        s.use = s.options.use
        wp.using = nil
    elseif wp.using and wp.using.decided then
        -- checkItemAttackOnExit (0xd3d32b0) discards the item on every other transition.
        if s.class == "cWpOn" or s.class == "cWpMoveOn" then
            s.draw_item = wp.using
        else
            wp.using = nil
        end
    end
end

function item.step(wp, p, s)
    local use = s.use
    if not use then
        return
    end

    if not use.spent then
        p.hunter:call(API.table_flag, no_guard)
    end

    p.hunter:call(API.flag, no_menu)

    if use.row == toishi then
        p.hunter:call(API.flag, show_edge)
    end

    if wp.fired(p, s, "ActionTrg2") then
        if use.row == toishi then
            -- cBoostItemAttack.doUpdate (0xa597a2f) requests both effects.
            effect(p, "ATTACK_USE_TABLET", use.id)
            use.sparks = effect(p, "ATTACK_USE_TOISHI", use.id)
        else
            local kind = use.kind == "DISPERSANT" and "POWDER" or use.kind
            effect(p, "ATTACK_USE_" .. kind, use.id)
        end
    end

    if not use.spent and wp.fired(p, s, "ActionTrg1") and available(p, use.id) then
        if use.kind == "POWDER" then
            p.hunter:call(API.flag, friends)
        end

        wp.consuming = use

        core.guard("Bladecoating", function()
            p.hunter:call(API.extend):call(API.use, use.id, true, -1)
        end)

        wp.consuming = nil

        if use.spent then
            coat(p, use)
        end
    end
end

-- updateItemEnchant (0xb10eca) uses the world clock. Only the duration scales in reserve.
local function tick(state, owner, dt, rate, visible)
    for key, value in pairs(state.coats) do
        value.time = value.time - dt * rate
        value.flash = math.max(0, value.flash - dt)

        if value.time <= 0 or not visible then
            fx.stop(value.handle)
            value.handle = nil

            if value.time <= 0 then
                state.coats[key] = nil
            end
        end
    end

    if not next(state.coats) then
        coatings[owner] = nil
    end

    -- updateItemEnchant (0xb11229) fades IsMultiple on both weapon effects.
    local both = state.coats.HEAL ~= nil and state.coats.CRITICAL ~= nil
    local fade = param.ItemAttack_MultipleEffectFadeTime

    if both ~= state.both then
        state.both, state.fade = both, 0
    end

    state.fade = math.min(fade, state.fade + dt)
    return both and state.fade / fade or 1 - state.fade / fade
end

function item.update(wp, p, s)
    if wp.used_action then
        local _, a = current(p, s)
        if not core.same(a, wp.used_action) then
            wp.used_action = nil
        end
    end

    wp.filters[37], wp.filters[38] = false, false
    local state = active(p)
    if not state then
        return
    end

    local visible = p.drawn and not p.hunter:call(core.API.continue_flag, tent)
        and not p.hunter:call(core.API.continue_flag, temporary)
    local multiple = tick(state, p.handling:get_address(), p.clock or 0, 1, visible)

    if visible then
        for key, value in pairs(state.coats) do
            local n = key == "HEAL" and 5 or 6
            wp.filters[32+n] = true
            kit.filter(p, n, 1)

            if not fx.alive(value.handle) then
                value.handle = effect(p, "ENCHANT_" .. key, value.id, multiple)
            elseif value.multiple ~= multiple then
                fx.set_value(value.handle, "IsMultiple", multiple)
            end

            value.multiple = multiple
        end
    end
end

function item.exit(wp, p, s)
    if s.use then
        fx.kill(s.use.sparks)
    end

    if s.use and s.use.potion then
        p.hunter:call(core.API.health):call(API.finish, s.use.potion, p.hunter)
    end
end

-- cHunterWp01Handling.doOnHit_AttackPre (0xec8101) routes scar breaks away from healing.
local function hit(wp, p, info, healing)
    local target = info:call(API.target)
    local tags = target and target:call(API.tag)
    if not tags or tags & enemy == 0 or tags & animal ~= 0 then
        return
    end

    local damage = info:call(API.damage)
    if not damage or not damage:get_type_definition():is_a("app.cDamageParamEm") or damage:get_field("StatusBit"):call(API.blocked, dead) then
        return
    end

    local a = info:call(API.attack)
    if not a or not a:get_type_definition():is_a("app.cAttackParamPl") or a:get_field("_GeneralValue1") > 0 then
        return
    end

    -- onHitItemEnchantAttack (0x5d92180).
    local rule = healing.rule
    local rate = finish[wp.state.class] and rule.HitConstFinishHealRate or rule.HitHealRate
    local raw, fixed = a:get_field("_OriginalAttackAdjust"), a:get_field("_OriginalFixAttack")
    if raw <= 0 and fixed <= 0 and a:get_field("_AttrValue") <= 0 then
        return
    end

    local amount = (raw + fixed) * rate
    local hp = p.hunter:call(core.API.health)
    local add = (amount > 0 and amount or param.ItemAttack_LowestHealValue) * p.hunter:call(core.API.skill):call(API.heal)
    hp:set_field("_RequestedTotalHealValue", hp:get_field("_RequestedTotalHealValue") + add)

    if healing.flash <= 0 then
        effect(p, "HEAL", healing.id)
        healing.flash = param.ItemAttack_HitHealEffectInterval
    end
end

local function reserve_tick(owner)
    local state = coatings[owner]
    local p = core.player

    if not p or not core.cfg.enabled or state.hunter ~= p.hunter:get_address() then
        clear(owner)
        return
    end

    tick(state, owner, p.clock or 0, param.ItemAttackReserveTimerRate, false)
end

function item.install(wp)
    accessory.install(wp)

    -- updateItemEnchant (0xb10fe3, 0xb11168) publishes both timers for the equipped sword.
    status.install(wp, function(p, show)
        local state = active(p)
        local coats = state and state.coats
        if coats and coats.HEAL then
            show(110, coats.HEAL.time, coats.HEAL.duration)
        end

        if coats and coats.CRITICAL then
            show(111, coats.CRITICAL.time, coats.CRITICAL.duration)
        end
    end)

    local handling = sdk.find_type_definition("app.cHunterWp01Handling")

    local function reset(args)
        clear(sdk.to_int64(args[2]))
    end

    sdk.hook(handling:get_method(API.setup), reset)
    sdk.hook(sdk.find_type_definition("app.cHunterWeaponHandlingBase"):get_method(API.reset), reset)

    sdk.hook(handling:get_method(API.update_reserve), function(args)
        local owner = sdk.to_int64(args[2])
        if coatings[owner] then
            core.guard("Bladecoating reserve", reserve_tick, owner)
        end
    end)

    sdk.hook(handling:get_method(API.hit), function(args)
        local p = wp.player()
        local state = active(p)
        if state and state.coats.HEAL and core.same(p.handling, sdk.to_managed_object(args[2])) then
            core.guard("Bladecoating heal", hit, wp, p, sdk.to_managed_object(args[3]), state.coats.HEAL)
        end
    end)

    local bonus

    sdk.hook(sdk.find_type_definition("app.cHunterSkill"):get_method(API.critical), function(args)
        local p = wp.player()
        local state = active(p)
        bonus = state and state.coats.CRITICAL and core.same(p.hunter, sdk.to_managed_object(args[3]))
            and state.coats.CRITICAL.rule.Critical
    end, function(retval)

        return bonus and sdk.to_ptr(sdk.to_int64(retval) + bonus) or retval
    end)

    sdk.hook(sdk.find_type_definition("app.HunterCharacter.cHunterExtendBase"):get_method(API.success), function(args)
        local p = wp.player()
        local use = wp.consuming or wp.using or wp.pending and wp.pending.options.use
        if p and use and sdk.to_int64(args[3]) == use.id and core.same(p.hunter:call(API.extend), sdk.to_managed_object(args[2])) then
            -- Whetstone skips resetKireaji (base game 0x8a8dad5). The beta heals directly at 0xcddefb.
            if use == wp.consuming and not use.spent and use.row == toishi and use.id == 20 then
                p.handling:call(API.sharpness):call(API.sharpen, param.ItemAttackToishi_HealValue)
            end

            use.spent = true
            wp.used_action = use.action
        end
    end)

    sdk.hook(sdk.find_type_definition("app.cHunterHealth"):get_method(API.potion), function(args)
        local p, use = wp.player(), wp.consuming
        if p and use and use.kind == "DRINK" and heal[use.id]
            and core.same(p.hunter:call(core.API.health), sdk.to_managed_object(args[2])) then
            use.potion = sdk.to_int64(args[4])
            local ratio = param["ItemAttackEnchant_" .. heal[use.id]].UseHealRate
            args[5] = sdk.float_to_ptr(sdk.to_float(args[5]) * ratio)
            use.potion_context = sdk.to_int64(args[1])
        end
    end)

    -- Zero both stage times after Speed Eating for the instant heal (base game 0x4696882, beta 0x5c1eda6).
    sdk.hook(sdk.find_type_definition("app.PlayerDef.cContinuousHealParam"):get_method(API.timing), function(args)
        local use = wp.consuming
        if use and use.potion_context == sdk.to_int64(args[1]) then
            use.potion_context = nil
            args[6] = sdk.float_to_ptr(0.0)
            args[7] = sdk.float_to_ptr(0.0)
        end
    end)

    sdk.hook(sdk.find_type_definition("app.cWeaponKireaji"):get_method(API.restore), function(args)
        local p, use = wp.player(), wp.consuming
        if p and use and whet[use.id] and core.same(p.handling:call(API.sharpness), sdk.to_managed_object(args[2])) then
            p.handling:call(API.sharpness):call(API.sharpen, whet[use.id])
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end)
end

function item.reset(wp, p)
    status.reset()

    if wp.state and wp.state.use then
        fx.kill(wp.state.use.sparks)
    end

    keep_equipped(p)
    wp.using, wp.used_action, wp.consuming = nil, nil, nil
end

return item
