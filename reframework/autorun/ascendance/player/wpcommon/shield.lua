local core = require("ascendance.core")
local kit = require("ascendance.kit")
local motions = require("ascendance.motions")
local boost = require("ascendance.player.common.boost")
local weapon = require("ascendance.player.wpcommon.weapon")
local shield = {}
local block = "app.WpCommonActions.cGuardReaction_Block"
local guarding = "app.WpCommonActions.cGuard"
local single = "app.PlayerCommonAction.cHunterActionSingleMotionBase"

local API = core.api {
    judge = { "app.btable.PlCommand.cPlayerDamageJudgeCase",
        "judgeCase(app.cPlayerBTableCommandWork, app.btable.PlCommand.cDamageTypeJudgeArg)" },
    damage_type = { "app.btable.PlCommand.cDamageTypeJudgeArg", "get_DamageType()" },
    has_status = { "app.HunterCharacter", "checkHunterStatusFlag(app.HunterDef.STATUS_FLAG)" },
    on_status = { "app.HunterCharacter", "onHunterStatusFlag(app.HunterDef.STATUS_FLAG)" },
    hunter_status = { "app.cHunterContext", "get_HunterStatus()" },
    status_flags = { "app.cHunterStatus", "get_HunterStatusFlag()" },
    off_status = { "ace.cSafeContinueFlagGroup", "off(System.UInt32)" },
    is_on = { "ace.Bitset", "isOn(System.UInt32)" },
    reaction = { "app.cHunterStockDamage",
        "checkGuardReactionBlock(app.HitInfo, app.cAttackParamEm, app.HunterDef.GUARD_REACTION, app.cHunterDamageInfo)" },
    hunter = { "app.cHunterStockDamage", "get_Hunter()" },
    stock = { "app.user_data.WpActionParamBase",
        "getGuardBlockStockValueCore(app.user_data.WpActionParamBase.cGuardBlockStock[], System.Single)" },
}

local TECHNICAL_GUARD = core.enum("app.HunterDef.STATUS_FLAG", "TECHNICAL_GUARD")
local GUARD_POINT = core.enum("app.HunterDef.STATUS_FLAG", "GUARD_POINT")
local guarding_flag = core.enum("app.HunterDef.STATUS_FLAG", "GUARD")
local hyper_armor = core.enum("app.HunterDef.STATUS_FLAG", "HYPER_ARMOR")

local laser = kit.set("cGuardReaction_Laser", "cGuardLaserMoveL", "cGuardLaserMoveR",
    "cGuardWalk_Laser", "cGuardLaserCounter", "cGuardLaserCounterHit")
local short_sword = core.enum("app.WeaponDef.TYPE", "SHORT_SWORD")

local hold = kit.set("cGuardReaction_Small", "cGuardReaction_Middle", "cGuardReaction_Large", "cGuardReaction_Tech",
    "cGuardReaction_TechMiddle", "cGuardReaction_Block", "cBlockFinish", "cBlockEnd")
local draw_guard = kit.set(short_sword, core.enum("app.WeaponDef.TYPE", "LANCE"), core.enum("app.WeaponDef.TYPE", "GUN_LANCE"))
local heavy = core.enum("app.WeaponDef.TYPE", "HEAVY_BOWGUN")
local technical = core.enum("app.HunterDef.GUARD_REACTION", "TECHNICAL")
local technical_m = core.enum("app.HunterDef.GUARD_REACTION", "TECHNICAL_M")

local no_reaction = kit.set(
    core.enum("app.HunterDef.DAMAGE_TYPE_Fixed", "GUARD_S"),
    core.enum("app.HunterDef.DAMAGE_TYPE_Fixed", "GUARD_M"),
    core.enum("app.HunterDef.DAMAGE_TYPE_Fixed", "GUARD_L"),
    core.enum("app.HunterDef.DAMAGE_TYPE_Fixed", "GUARD_TECH"),
    core.enum("app.HunterDef.DAMAGE_TYPE_Fixed", "GUARD_TECH_M"),
    core.enum("app.HunterDef.DAMAGE_TYPE_Fixed", "GUARD_CATCH_BLOCK"),
    core.enum("app.HunterDef.DAMAGE_TYPE_Fixed", "GUARD_LASER"),
    core.enum("app.HunterDef.DAMAGE_TYPE_Fixed", "GUARD_POINT_S"),
    core.enum("app.HunterDef.DAMAGE_TYPE_Fixed", "GUARD_POINT_M"),
    core.enum("app.HunterDef.DAMAGE_TYPE_Fixed", "GUARD_POINT_L"),
    core.enum("app.HunterDef.DAMAGE_TYPE_Fixed", "POWER_GUARD"))

local function skip_reaction(p, args)
    local work = sdk.to_managed_object(args[3])
    local arg = sdk.to_managed_object(args[4])
    return work and arg and core.same(work:get_field("_Character"), p.hunter)
        and no_reaction[arg:call(API.damage_type)]
end

-- cPlayerDamageJudgeCase.judgeCase, GUARD_NO_REACTION (0x6177bd).
local owners = {}

function shield.reactions(wp)
    local installed = next(owners)
    owners[wp.parts] = wp

    if installed or not API.judge or not API.damage_type then
        return
    end

    sdk.hook(sdk.find_type_definition("app.btable.PlCommand.cPlayerDamageJudgeCase"):get_method(API.judge), function(args)
        local owner = owners[kit.current]
        local p = owner and owner.ready and owner.state and owner.state.no_guard_reaction and owner.player()
        if p and core.guard("guard reaction", skip_reaction, p, args) then
            thread.get_hook_storage().blocked = true
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(result)

        return thread.get_hook_storage().blocked and sdk.to_ptr(0) or result
    end)
end

-- Clear the status on exit because it lasts another frame.
-- HunterCharacter.doLateUpdateEnd (beta 0x55a11f7).
function shield.perfect(wp, p)
    if not API.has_status or not API.on_status or not guarding_flag or not TECHNICAL_GUARD then
        return
    end

    local context = core.API.hunter_context and p.hunter:call(core.API.hunter_context)
    local status = context and API.hunter_status and context:call(API.hunter_status)
    local flags = status and API.status_flags and status:call(API.status_flags)

    -- checkKeep (0x28e720) reads the current frame from _KeepFlag.
    local read, raised = pcall(function()
        local slots, groups = flags:get_field("_GroupAccessTable"), flags:get_field("_Groups")
        local group, bit = slots:read_dword(0x20 + 8 * guarding_flag), slots:read_dword(0x24 + 8 * guarding_flag)
        local keep = sdk.to_managed_object(groups:read_qword(0x20 + 0x20 * group + 8))
        return keep:call(API.is_on, bit)
    end)

    local guarding = raised == true

    if not read or raised == nil then
        guarding = p.hunter:call(API.has_status, guarding_flag) == true
    end

    if guarding and boost.active and not (GUARD_POINT and p.hunter:call(API.has_status, GUARD_POINT) == true) then
        p.hunter:call(API.on_status, TECHNICAL_GUARD)
        wp.perfected = true
    elseif wp.perfected then
        wp.perfected = false

        if flags and not guarding and API.off_status then
            flags:call(API.off_status, TECHNICAL_GUARD)
        end
    end
end

local stock = {}

local function local_guard(args, p)
    local reaction = sdk.to_int64(args[5]) & 0xffffffff
    if reaction == technical or reaction == technical_m then
        local damage = sdk.to_managed_object(args[2])
        return damage and core.same(damage:call(API.hunter), p.hunter)
    end
end

local function stock_value(rows, power)
    local threshold, value = 0, 0

    for _, row in ipairs(rows) do
        if row.Power <= power and row.Power >= threshold then
            threshold, value = row.Power, row.Value
        end
    end

    return value
end

-- checkGuardReactionBlock forwards its VM context to getGuardBlockStockValueCore (base game 0x6a00efc).
function shield.clash_stock(wp, rows)
    local installed = next(stock)
    stock[wp.parts] = { type = wp.type, rows = rows }

    if installed or not API.reaction or not API.hunter or not API.stock then
        return
    end

    local active = {}

    sdk.hook(sdk.find_type_definition("app.cHunterStockDamage"):get_method(API.reaction), function(args)
        local owner = boost.active and core.cfg.enabled and stock[kit.current]
        local p = owner and core.player
        local matched = p and p.weapon == owner.type and core.guard("clash guard", local_guard, args, p)
        if not matched and not next(active) then
            return
        end

        local context = sdk.to_int64(args[1])
        local scope = thread.get_hook_storage()
        scope.context, scope.previous = context, active[context]
        active[context] = matched and owner.rows or nil
    end, function(result)

        local scope = thread.get_hook_storage()
        if scope.context then
            active[scope.context] = scope.previous
        end

        return result
    end)

    sdk.hook(sdk.find_type_definition("app.user_data.WpActionParamBase"):get_method(API.stock), function(args)
        local current = active[sdk.to_int64(args[1])]
        if current then
            thread.get_hook_storage().clash = stock_value(current, sdk.to_float(args[4]))
        end
    end, function(result)

        local value = thread.get_hook_storage().clash
        return value and sdk.float_to_ptr(value) or result
    end)
end

local function clash(wp, p, s)
    local action = wp.action(p, s.class)
    if not action or not action:get_type_definition():is_a(block) then
        return false
    end

    local value = action:get_field("_MashingValue")
    local mashed = value > (s.mashed or 0)
    s.mashed = value

    if action:get_field("_Phase") == 0 then
        return false
    end

    local pressed = wp.parts.trigger_input()
    if pressed then
        boost.input("BOOST_TRIGGER")
    end

    local trigger = pressed and boost.available("GUARD_BLOCK_BOOST")
    if trigger or boost.active and (mashed or wp.switched) then
        if trigger then
            boost.request("GUARD_BLOCK_BOOST")
        end

        return wp.parts.ask_for(p, "cBlockFinish", "attack walk guard")
    end

    return false
end

function shield.command(wp, p, s)
    if s.class == "cGuardReaction_Block" then
        return clash(wp, p, s)
    end

    if wp.parts.boost_row() or not wp.row(p, "cBoostGuard") then
        return false
    end

    if kit.press("BOOST_GUARD").reported then
        boost.input("GUARD")
    end

    if not wp.input(p, "BOOST_GUARD", "BoostGuard", s.class == "cGuard" or s.class == "cGuardWalk")
        or not boost.available("GUARD") then
        return false
    end

    if s.class == "cGuard" then
        kit.boost_commands_off()
        s.raise_arm = boost.request("GUARD")
        return s.raise_arm
    end

    if wp.parts.ask_for(p, "cGuard", "attack aim walk sheathe guard") then
        wp.raise = kit.frame
        kit.boost_commands_off()
        return true
    end

    return false
end

local function guard_action(s)
    return s.class == "cGuard" or s.guard_variant == true
end

local function arm_motion(wp, p, s)
    local guard = wp.shield
    local root = s.class == "cGuard" or s.class == "cGuardWalk"
        or wp.type == short_sword and (s.class == "cWpSpOn" or s.class == "cWpMoveSpOn")
    if not boost.active or not guard.arm or not (root or s.guard_variant) then
        return
    end

    -- cGuardStart waits for the sub motion to end (base 0x38eb770).
    local start = wp.data.actions.sub_cGuardStart
    local category, index = core.live_action(p.hunter, true)
    if category == start[1] and index == start[2] then
        return guard.arm, true
    end

    -- The item sub-action can take the arm before the Guard base action ends.
    if wp.type == short_sword and category then
        local idle = wp.data.actions.sub_cNothing
        if category ~= idle[1] or index ~= idle[2] then
            wp.arm = nil
            return
        end
    end

    if not root then
        return
    end

    -- cGuardSub starts the loop on boosted entry, or raises the arm on activation (0x102abf9, 0x102aebf).
    if s.raise_arm or not wp.arm and not (s.fresh and s.boosted)
        or wp.arm == guard.arm and not wp.arm_native and not motions.sub_over(p, 0, wp.data.bank, guard.arm) then
        return guard.arm
    end

    return guard.hold
end

function shield.enter(wp, p, s)
    if not stock[wp.parts] then
        shield.clash_stock(wp, wp.data.param.GuardBlockStock_Boost)
    end

    if s.class == "cGuard" and wp.raise == kit.frame then
        s.raise_arm = boost.request("GUARD")
    end

    wp.raise = nil

    if not boost.active then
        return
    end

    local guard = wp.shield
    if guard_action(s) and guard.start then
        local action = wp.action(p, s.class)
        if not action or not action:get_type_definition():is_a(guarding) then
            return
        end

        wp.replace(s, action, "_StartMotionID", wp.motion(s.guard_start or guard.start))
        wp.replace(s, action, "_LoopMotionID", wp.motion(guard.loop))
        s.raised = true
    elseif s.class == "cBlockFinish" and guard.finish or s.class == "cGuardEnd" and guard.ending then
        local action = wp.action(p, s.class)
        if not action or not action:get_type_definition():is_a(single) then
            return
        end

        local motion = s.class == "cGuardEnd" and guard.ending or guard.finish
        wp.replace(s, action:get_field("_SetMotionID"), "_MotionSetID", wp.motion(motion))
    end
end

function shield.update(wp, p, s)
    if not s.name and hold[s.class] and not s.wild_finish then
        boost.hold(0)
    end

    -- cGuard, cGuardWalk and cGuardReaction_Block set BOOST_TRIGGER_INPUT_CHECK without a passive trigger.
    if not s.name and not boost.active and (s.class == "cGuardReaction_Block"
        or wp.type ~= heavy and (guard_action(s) or s.class == "cGuardWalk")
        or draw_guard[wp.type] and (s.class == "cWpSpOn" or s.class == "cWpMoveSpOn")) then
        wp.trigger_row = boost.gauge >= boost.need()
    end

    if not s.name and laser[s.class] and wp.data.param.GuardDamageReduceRate_LaserSlip then
        p.hunter:call(API.on_status, hyper_armor)
        kit.armor(p, wp.data.param.GuardDamageReduceRate_LaserSlip)
    end

    local guard = wp.shield
    local active = guard_action(s) and boost.active
    if guard_action(s) and guard.start and active ~= (s.raised == true) then
        local action = wp.action(p, s.class)

        if active then
            shield.enter(wp, p, s)
        else
            weapon.restore(s)
            s.raised = false
        end

        action:set_field("_Phase", 0)
        action:set_field("_CurrentAimTurnState", 0)
        motions.set(p, action:get_field("_StartMotionID"))
    end

    -- cBoostGuard.doUpdate (0x5fa5d7c) checks the start phase only.
    if active and s.raised and (s.raise_arm or s.guard_kept) and wp.action(p, s.class):get_field("_Phase") == 0 then
        s.guard_kept = true
        boost.hold(0)
    else
        s.guard_kept = nil
    end

    local motion, native = arm_motion(wp, p, s)
    if motion then
        if (wp.arm ~= motion or s.raise_arm or native and not wp.arm_native) and motions.set_sub(p, 0, wp.data.bank, motion,
            { moving = 1.0, speed = 1.0, observe = true, connect = wp.data.sub_connect[motion] }) then
            wp.arm = motion
        end
    elseif wp.arm then
        motions.sub_end(p, 0, wp.data.bank, wp.arm)
        wp.arm = nil
    end

    wp.arm_native, s.raise_arm = native, nil

    if boost.active or wp.perfected then
        shield.perfect(wp, p)
    end
end

function shield.reset(wp, p)
    if wp.arm and p then
        motions.sub_end(p, 0, wp.data.bank, wp.arm)
    end

    wp.arm, wp.arm_native, wp.perfected, wp.raise = nil, nil, nil, nil
end

return shield
