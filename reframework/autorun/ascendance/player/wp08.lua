local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local weapon = require("ascendance.player.wpcommon.weapon")
local axe = require("ascendance.player.wp08.axe")
local driver = require("ascendance.player.wp08.boost")
local discharge = require("ascendance.player.wp08.discharge")
local morph = require("ascendance.player.wp08.morph")
local phial = require("ascendance.player.wp08.shell")
local guide = require("ascendance.player.wp08.guide")
local data = require("ascendance.data.wp08")

local API = core.api {
    update = { "app.cHunterWp08Handling", "doUpdate()" },
    bank = { "via.motion.Motion", "findMotionBank(System.UInt32)" },
    list = { "via.motion.MotionBank", "get_MotionList()" },
    set_list = { "via.motion.MotionBank", "set_MotionList(via.motion.MotionListBaseResourceHolder)" },
    combo = { "app.user_data.cActionGuideDataSetting", "get_ActionGuideData_Wp08Cobmo()" },
    mode = { "app.cHunterWp08Handling", "get_Mode()" },
    awake = { "app.cHunterWp08Handling", "get_IsSwordAwaken()" },
    slash = { "app.cHunterWp08Handling", "get_SlashGauge()" },
    change = { "app.cHunterWp08Handling", "changeMode(app.Wp08Def.MODE)" },
    can = { "app.cHunterWp08Handling", "canTransformToSword()" },
    check = { "app.HunterCharacter", "checkWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    on = { "app.HunterCharacter", "onWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    arg = { "app.cHunterActionBase", "get_ActionArg()" },
    moving = { "app.cHunterActionArg", "get_IsEnableStartInputWorldDir()" },
    input = { "app.cHunterActionArg", "get_StartInputWorldDir()" },
    turn = { "app.cHunterActionBase",
        "startAngleYRotToTarget(via.vec3, System.Single, app.mcAngleYRotator.SET_TYPE, via.curve.EaseType)" },
}

local axe_carriers = { "cAxeVSlash", "cAxeSSlash" }

local wp = weapon.new(data, {
    type = core.enum("app.WeaponDef.TYPE", "SLASH_AXE"),
    guide_type = core.enum("app.ACTION_GUIDE_VIEW_PARAM_TYPE", "WP08"),
    owner = "app.cHunterWp08Handling",
    api = API,
    default = axe_carriers,
    axe_carriers = axe_carriers,
    sword_carriers = { "cSwordVSlashNoMove", "cSwordVSlash" },
    carriers = {
        cAxeBoostSwitchFollowAttack = "cAxeSSlash",
        cSwordBoostSwitchFollowAttack = "cSwordVSlashNoMove",
        cBoostDischargeFollowFinish = "cWpFlyOn",
        cBoostDischargeFollowFinishLand = "cSwordVSlashNoMove",
    },
    clips = {
        cBoostAction = 110,
        cBoostAction0Attack = 111,
        cAxeBoostSwitchFollowAttack = 41,
        cSwordBoostSwitchFollowAttack = 42,
        cBoostDischargeFollowFinish = 100,
        cBoostDischargeFollowFinishLand = 102,
    },
})

local hit = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP_ATTACK_HIT_ENEMY")
local aim_sub = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "WP_AIM_SUB_ACTION")
wp.guide_by_id = kit.set(data.guide.ids.WP08_EXP_TRIGGER_BOOST)
local sword = core.enum("app.Wp08Def.MODE", "SWORD")
local cubic = core.enum("via.curve.EaseType", "OutCubic")
local below = "attack aim walk step dodge sheathe slinger whetstone"
local after_dodge = "attack aim walk step sheathe slinger whetstone"

local passive = kit.set("cSwordCounterSlash", "cSwordDischargeStab", "cSwordDischargeStabShort",
    "cSwordDischargeConstFinish", "cSwordJumpDischargeStabLand", "cSwordAimSlashFinish")
local dodge = kit.set("cSwordDodgeFront", "cSwordDodgeBack", "cSwordDodgeLeft", "cSwordDodgeRight")
local axe_dodge = kit.set("cDodgeFront", "cDodgeBack", "cDodgeLeft", "cDodgeRight")
local direction = { [0] = "Front", "Back", "Left", "Right" }

local moving = kit.set("cChangeAxeToSword", "cSwordDischargeConstFinishWeak", "cSwordMove",
    "cIdle", "cIdleTurn", "cMoveStop", "cDamageEx00MoveStop", "cSlingerShoot", "cASkill004Dodge")

local aim_idle = kit.set("cIdle", "cMoveStop", "cDamageEx00MoveStop", "cSlingerShoot", "cSwordDischargeConstFinishWeak")

local recovery = kit.set("cLandSmall", "cLandLarge", "cDamageSmall", "cDamageEx00Small",
    "cDownFaceDownStandUp", "cDownFaceUpStandUp", "cDownFaceDownToMove", "cDownFaceUpToMove")
local morph_slash = kit.set("cDodgeToMove", "cDodgeTurn180ToMove", "cMove", "cMoveTurn")
local focus = kit.set("cSwordDischargeStabAimFinish", "cSwordDischargeStabFinish", "cSwordDischargeStabFinishWeak")

local lateral = kit.set("cAimIdle", "cAimWalkStop", "cASkill004Dodge", "cAxeRecoverySlash",
    "cAxeUSlash", "cAxeUSlashHitS", "cAxeBackSlash")

local keep = {
    cAxeStepUpToSlash = 0, cSwordStepUpToSlash = 0,
    cAxeAimSlashFinish = 100,
    cAxeToSwordDoubleSlash = 200, cSwordJumpSlash = 200, cSwordJumpSlashLand = 200,
    cSwordToAxeBackSlash = 200, cSwordToAxeDoubleSlash = 200, cSwordToAxeForwardSlash = 200,
    cSwordToAxeForwardSlashFromDodge = 200, cSwordToAxeForwardVSlash = 200, cSwordToAxeSSlash = 200,
    cSwordToAxeStepUpToSlash = 200,
    cAxeJumpSlash = 300, cAxeJumpSlashLand = 300,
    cAxeParryCloseMove = 300, cAxeParryFinishSlash = 300, cAxeParryFinishSlashToSword = 300,
    cAxeToSwordVSlash = 300, cAxeToSwordVSlashMove = 300, cAxeUSlashHitL = 300, cSwordJumpDischargeStab = 300,
    cSwordDischargeStab = 400, cSwordDischargeStabShort = 400, cSwordDischargeStabAttack = 400,
    cSwordDischargeStabEnd = 400, cSwordDischargeStabFinish = 400,
    cSwordDischargeStabFinishWeak = 400, cSwordDischargeStabAimFinish = 400,
    cSwordJumpDischargeStabLand = 400, cSwordAimSlashFinish = 400,
    cSwordDischargeConst = 500, cSwordDischargeConstFinish = 500, cSwordDischargeConstFinishWeak = 500,
    cSwordDischargeSwitchFinishStart = 500,
}

for i = 1, 4 do
    keep["cAxeAimSlash" .. i], keep["cSwordAimSlash" .. i] = 100, 100
end

function wp.axe(p)
    return p.handling:call(API.mode) ~= sword
end

function wp.sword(p)
    if wp.axe(p) then
        p.handling:call(API.change, sword)
    end
end

function wp.awake(p)
    return p.handling:call(API.awake)
end

function wp.slash(p)
    return p.handling:call(API.slash)
end

function wp.hit(p)
    return p.hunter:call(API.check, hit)
end

function wp.flag(p, flag)
    p.hunter:call(API.on, flag)
end

-- cAxeDashStab 0x5ff2c70, cBoostAction 0x60c5cda, cBoostDischargeFollowFinish 0x8a40359.
function wp.turn(action, seconds, dir)
    if not dir then
        local arg = action:call(API.arg)
        if not arg or not arg:call(API.moving) then
            return
        end

        dir = arg:call(API.input)
    end

    action:call(API.turn, dir, seconds, 0, cubic)
end

function wp.morph_speed(p)
    morph.speed(wp, p)
end

wp.blast = phial.blast

function wp.can_trigger(p, s)
    return not s.name and passive[s.class]
end

local original

-- get_MotionList (0xc901ef0) creates a new holder on each call.
local function main_list(p, expected)
    local bank = p.motion:call(API.bank, data.main_bank)
    local list = bank and bank:call(API.list)
    local path = list and list:call("get_ResourcePath")
    if path and path:lower() == expected:lower() then
        return bank, list
    end
end

local function replace_main(p)
    local bank, list = main_list(p, "Motion/Player/Weapon/Wp08/wp08_00/wp08_00.motlist")
    local replacement = bank and core.resource("via.motion.MotionListResource", data.resource.main)
    if replacement then
        original = list:add_ref()
        bank:call(API.set_list, replacement)
    end
end

function wp.before_inputs(p)
    core.guard("Switch Axe motions", replace_main, p)
    driver.before_inputs(wp, p)
end

function wp.prepare(p, s)
    driver.prepare(wp, p, s)
    discharge.prepare(wp, p, s)
end

function wp.enter(p, s, old)
    s.from_trigger = old and old.triggered

    -- beginActionStartTurn reads the previous action's turn type at 0x87471a0.
    if old and dodge[old.class] and not old.name and old.class ~= s.class then
        wp.replace(s, wp.action(p, old.class):get_field("_StartTurnInfo"), "_StartTurnType", 0)
    end

    if s.class == "cSwordAimSlashFinish" then
        s.aim_finish = wp.action(p, "cSwordAimSlashFinish")
    end

    driver.enter(wp, p, s, old)
    axe.enter(wp, p, s, old)
    discharge.enter(wp, p, s, old)
    morph.enter(wp, p, s, old)
end

function wp.step(p, s)
    phial.update()

    if not s.name then
        if s.class == "cSwordAimSlashStart" or s.class == "cAxeAimSlashStart" then
            weapon.aim_armor(p)
        end

        if s.aim_finish and s.aim_finish:get_field("_IsTransform") then
            boost.hold(100)
        end

        if keep[s.class] then
            boost.hold(keep[s.class])
        end
    end

    driver.step(wp, p, s)
    axe.step(wp, p, s)
    discharge.step(wp, p, s)
    morph.step(wp, p, s)
end

function wp.exit(p, s, next)
    driver.exit(wp, p, s, next)
end

-- Keep the direction reported with the press through the pre-cancel window.
local function directional(p, key, flag, stick, back)
    local pending = wp.kept[key]
    local ready = wp.input(p, key, flag)
    local press = wp.kept[key]
    if not ready and not (press and press.done) then
        return
    end

    local choice = pending and pending.direction_frame == kit.frame - 1 and pending.direction
    if not choice then
        choice = back and core.command(p, back) and back or core.command(p, stick) and stick or key
    end

    if ready then
        return choice
    end

    press.direction, press.direction_frame = choice, kit.frame
end

local function axe_morph(p, after_item)
    local key = directional(p, "ATTACK_SP", "MODE_CHANGE", after_item and "ATTACK_SP_LSTICK" or "ATTACK_SP_FRONT")
    if key then
        if not p.handling:call(API.can) then
            return "cReload"
        elseif key ~= "ATTACK_SP" then
            return "cAxeToSwordVSlashMove"
        end

        return after_item and "cChangeAxeToSword" or "cAxeToSwordVSlash"
    end
end

local function axe_slash(p)
    local key = directional(p, "ATTACK_00", "AXE_00_COMBO", "ATTACK_00_LSTICK")
    if key then
        return key == "ATTACK_00_LSTICK" and "cAxeDashStab" or "cAxeVSlash"
    end
end

local function axe_attack(p, after_item)
    if wp.input(p, "ATTACK_00_01", "AXE_U_SLASH") then
        return "cAxeUSlash"
    end

    local slash = after_item and axe_slash(p)
    if slash then
        return slash
    end

    local swing = directional(p, "ATTACK_01", "AXE_01_COMBO", "ATTACK_01_LSTICK", not after_item and "ATTACK_01_BACK")
    if swing == "ATTACK_01_BACK" then
        return "cAxeBackSlash"
    elseif swing then
        return swing == "ATTACK_01_LSTICK" and "cAxeDashSlash" or "cAxeDempsey"
    end
end

local function sword_morph(p)
    local _, cancel = wp.tracks(p)
    if wp.slash(p) <= 0 and wp.parts.open(p, cancel, "MODE_CHANGE") then
        return "cChangeSwordToAxe"
    end

    local key = directional(p, "ATTACK_SP", "MODE_CHANGE", "ATTACK_SP_LSTICK")
    if key then
        return key == "ATTACK_SP_LSTICK" and "cSwordToAxeForwardSlash" or "cChangeSwordToAxe"
    end
end

local function sword_attack(p, check)
    if check(p, "ATTACK_SP_00_01", "All") then
        return "cSwordDischargeSwitchFinishStart"
    elseif check(p, "ATTACK_00_01", "All") then
        return "cSwordDischargeStab"
    elseif check(p, "ATTACK_00", "All") then
        return core.command(p, "AIM") and "cSwordVSlash" or "cSwordVSlashNoMove"
    elseif check(p, "ATTACK_01", "All") then
        return "cSwordIdleToDoubleSlash"
    elseif check(p, "ATTACK_SP_00", "All") then
        return "cSwordCounterSlash"
    end
end

local function sharpen(p)
    local in_axe = wp.axe(p)
    local target = (in_axe and axe_morph or sword_morph)(p, true)

    if not target then
        if wp.boost_action(p, nil, after_dodge) then
            return
        elseif wp.input(p, "AIM_SP_B", "AIM_SLASH") then
            target = in_axe and "cAxeAimSlashStart" or "cSwordAimSlashStart"
        elseif in_axe then
            target = axe_attack(p, true)
        else
            target = sword_attack(p, wp.input)
        end
    end

    if not target and p.hunter:call(core.API.table_flag, aim_sub) then
        target = in_axe and "cAimIdle" or "cSwordAimIdle"
    end

    if target then
        return wp.parts.ask_for(p, target, after_dodge)
    end
end

local function ordinary(p, s)
    local class = s.class
    if class == "cAxeDempsey" or class == "cAxeDempseyEnd" then
        local ready = wp.input(p, "ATTACK_00_01", "AXE_U_SLASH")
        if not ready and not wp.kept.ATTACK_00_01 and core.command(p, "ATTACK_00_01") then
            local _, cancel = wp.tracks(p)
            ready = wp.parts.open(p, cancel, "AXE_U_SLASH")
            if not ready and wp.parts.pre_open(p, cancel, "AXE_U_SLASH") then
                wp.kept.ATTACK_00_01 = { section = 1, done = true }
            end
        end

        -- The base game lacks the pair row that masks the earlier single-button window (0x54cc9ac).
        if ready or wp.kept.ATTACK_00_01 then
            kit.pair_hides()
            return ready and wp.parts.ask_for(p, "cAxeUSlash", below)
        end

        local target = class == "cAxeDempseyEnd" and axe_slash(p)
        if target then
            return wp.parts.ask_for(p, target, below)
        end
    elseif class == "cReload" or class == "cJumpReloadLand" or class == "cRecoil" then
        local recoil = class == "cRecoil"
        if recoil and wp.input(p, "AIM_SP_B", "AIM_SLASH") then
            return wp.parts.ask_for(p, "cAxeAimSlashStart", below)
        end

        local target = axe_morph(p) or recoil and axe_attack(p)
        if target then
            return wp.parts.ask_for(p, target, below)
        end
    elseif class == "cSwordAimSlashStart" and wp.input(p, "ATTACK_01", "SWORD_01_COMBO") then
        return wp.parts.ask_for(p, "cSwordDoubleSlash", below)
    elseif focus[class] and wp.input(p, "AIM_SP_B", "AIM_SLASH") then
        return wp.parts.ask_for(p, "cAxeAimSlashStart", below)
    end
end

function wp.commands(p, s)
    if driver.commands(wp, p, s) or discharge.commands(wp, p, s) or morph.commands(wp, p, s) then
        return
    end

    if not s.name and s.class == "cUseItemToishi" then
        sharpen(p)
    elseif not wp.boost_action(p) and not s.name then
        ordinary(p, s)
    end
end

function wp.redirect(p, s, target)
    if driver.redirect(wp, p, s, target) or discharge.redirect(wp, p, s, target) then
        return true
    end

    if s.name then
        return
    end

    local class = s.class

    if s.offset and axe_dodge[target] then
        return wp.parts.ask_for(p, "cDodge", below)
    elseif class == "cUseItemToishi" and target == "cDodge" and core.command(p, "AIM") then
        local prefix = wp.axe(p) and "cDodge" or "cSwordDodge"
        return wp.parts.ask_for(p, prefix .. (direction[weapon.direction(p)] or "Front"), below)
    elseif target == "cChangeAxeToSword" and (morph_slash[class] or recovery[class]) then
        return wp.parts.ask_for(p, "cAxeToSwordVSlash", below)
    elseif target == "cAxeVSlash" and lateral[class] and (core.command(p, "ATTACK_00_LSTICK") or core.stick(p)) then
        return wp.parts.ask_for(p, "cAxeDashStab", below)
    elseif target == "cSwordAimIdle" and aim_idle[class] then
        local next_attack = core.command(p, "AIM_SP_B") and "cSwordAimSlashStart" or sword_attack(p, core.command)
        if next_attack then
            return wp.parts.ask_for(p, next_attack, below)
        end
    elseif target == "cSwordVSlashNoMove" and (moving[class] or recovery[class]) and core.command(p, "AIM") then
        return wp.parts.ask_for(p, "cSwordVSlash", below)
    elseif target == "cSwordVSlash" and dodge[class] and not core.command(p, "AIM") then
        return wp.parts.ask_for(p, "cSwordVSlashNoMove", below)
    end
end

function wp.guide(p, s)
    return guide.id(wp, p, s, axe.guide(s) or discharge.guide(s))
end

function wp.reset(p)
    if original and p and core.same(p.motion, wp.motion_component) then
        local bank = main_list(p, data.resource.main)
        if bank then
            bank:call(API.set_list, original)
        end
    end

    original = nil
    wp.free_camera = nil
    wp.reinforce = false
    phial.reset()
end

function wp.hooks()
    axe.hooks(wp)
    discharge.hooks(wp)
    phial.hooks(wp)
end

return wp
