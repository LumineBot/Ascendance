local core = require("ascendance.core")
local kit = require("ascendance.kit")
local data = require("ascendance.data.wp00")

local SWORD = core.enum("app.WeaponDef.TYPE", "LONG_SWORD") -- the game's name for the Great Sword

-- wp00.class identifies the base action. wp00.move identifies the hosted move.
local wp00 = { type = SWORD, host = nil, ready = false, rest = {}, draw_frames = 0, charge = {} }

wp00.rules = data.boost
wp00.effects = { data.charge_effect.path }

wp00.sounds = {
    file = "11_TriggerInfoList/2_00_00/Weapon/HunterWp00_Effect_2_00_00_TriggerInfoListData.user",
    trigger = data.charge_effect.sounds[0], -- one id from that list
    media = "12_Bank/2_00_00/Weapon/Wp00/Wp00_2_00_00_m_BankListData.user",
    bank = "Wp00_Cmn_2_00_00_m",
}

local WP = core.api {
    just_timing = { "app.cHunterWp00Handling", "isJustChargeTiming()" },
    charge_rate = { "app.cHunterWp00Handling", "get_ChargeTimeRate()" },
    get_overheat = { "app.cHunterWp00Handling", "get_OverwriteChargeOverHeatTime()" },
    set_overheat = { "app.cHunterWp00Handling", "set_OverwriteChargeOverHeatTime(System.Nullable`1<System.Single>)" },
    seconds = { "app.cHunterWeaponHandlingBase", "get_ElapsedSecond()" }, -- get_DeltaTime() counts in frames
    parry_state = { "app.cHunterWeaponHandlingBase", "get_ParryState()" },
    parry_continue = { "app.cHunterWeaponHandlingBase", "set_IsParryInfoContinue(System.Boolean)" },
    on_status = { "app.HunterCharacter", "onHunterStatusFlag(app.HunterDef.STATUS_FLAG)" },
    stamina = { "app.HunterCharacter", "get_HunterStamina()" },
    context = { "app.HunterCharacter", "get_HunterContext()" },
    input_on = { "app.cHunterActionArg", "get_IsEnableInputWorldDir()" },
    input_dir = { "app.cHunterActionArg", "get_InputWorldDir()" },
    turn_to = { "app.cHunterActionBase",
        "startAngleYRotToTarget(via.vec3, System.Single, app.mcAngleYRotator.SET_TYPE, via.curve.EaseType)" },
}

local REQUEST_NONE = core.enum("app.Wp00Def.CHARGE_REQUEST_TYPE", "NONE")
local PARRY_HIT = core.enum("app.HunterDef.PARRY_STATE", "HIT")
local PARRY_SUCCESS = core.enum("app.HunterDef.PARRY_STATE", "SUCCESS")
local PARRY_RECOIL = core.enum("app.HunterDef.PARRY_STATE", "RECOIL")
local GUARD = core.enum("app.HunterDef.STATUS_FLAG", "GUARD")
local DRAWN_FOCUS_STRIKE = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP00_IS_WPON_PENETRATE_SLASH")
local PHASE_START, PHASE_LOOP = 0, 1 -- PHASE of cChargeBase, cGuard and cGuardReaction_Block

local function id(motion)
    return data.bank << 12 | motion
end

-- the base game's cChargeBase classes, all with the Boost Trigger
local CHARGES = kit.set("cCharge", "cStrongCharge", "cSpiritCharge", "cIdleToParryCharge", "cParryCharge",
    "cWpSlidingOn")

-- the standing hunter's Boost gestures: full body motion, { frame, trigger } of its sound
local STANDING = {
    boost_on = { motion = 30, sound = data.gesture_sounds[30] },
    boost_failed = { motion = 34, sound = data.gesture_sounds[34] },
}

-- Common actions with the beta's row that cuts them into the standing Boost on gesture (WpCommon_Pack 0x618c90), and
-- the weapon's own actions without it
local CUT_BY_BOOST = kit.set("cDodge", "cDodgeFront", "cDodgeBack", "cDodgeLeft", "cDodgeRight", "cRecoil",
    "cGuardReaction_Block", "cBlockFinish", "cBlockEnd", "cBattleRideFinishAttack", "cStealthAttack",
    "cStealthJumpAttack", "cPorterRideDismountAttackLand")

local NOT_CUT = kit.set("cIdleToCharge", "cCharge", "cStrongCharge", "cSpiritCharge", "cChargeFly", "cVerticalFly",
    "cSpiritVerticalSlash", "cIdleToParryCharge", "cParryCharge", "cCloseSlash", "cWallDashAttack", "cSlidingSlash",
    "cSlidingSlash2", "cAttackToWalk", "cAttackToWalkLater", "cGuardLaserMoveL", "cGuardLaserMoveR",
    "cGuardLaserMoveF", "cAimEnd")

local classes = {} -- class name by category * 1000 + index

for class, key in pairs(data.actions) do
    classes[key[1] * 1000 + key[2]] = class
end

local function met(state)
    return state == PARRY_HIT or state == PARRY_RECOIL
end

local function tracks(p)
    local entry

    if p.bank == data.bank then
        entry = data.motions[p.motion_id]
    elseif p.bank == data.main_bank then
        entry = data.base_windows[p.motion_id]
    end

    -- the weapon's windows the beta adds to the hunter's common motions (the Boost Action at the top of a wall run)
    local common = not entry and data.common_cancel and data.common_cancel[p.bank]
    return entry, entry and entry.cancel or common and common[p.motion_id], entry and entry.flags
end

local parts = kit.new(wp00, data, {
    tracks = tracks,
    action = "leap",
    upper = { boost_on = 31, boost_off = 33, boost_failed = 35 },
    sounds = { boost_on = STANDING.boost_on.sound, boost_failed = STANDING.boost_failed.sound },
    -- the slide's trigger ignores the Boost on keys (_IsCheckBoostOnCommand, acBoostPassiveTrigger 0x8fcde0)
    trigger = function(p) return wp00.class ~= "cWpSlidingOn" and wp00.pull(p, true, true) end,
    -- cChargeBase.doUpdate 0xcfd6a8, until the action ends
    after_trigger = function() return wp00.charge.quick == "trigger" end,
    recovery = function(p) -- attacks and dodges have a window for it, with the motion's own follow-ups
        local _, cancel = tracks(p)
        local busy = wp00.pending or (wp00.host and (not wp00.host.entered or wp00.host.standing))
        local own = p.category == 2 and (wp00.host ~= nil or not NOT_CUT[wp00.class])
        return p.drawn and not busy and (own or CUT_BY_BOOST[wp00.class] == true)
            and wp00.parts.open(p, cancel, "BoostOn")
    end,
    hosted = function() return wp00.host.entered == true end,
})

wp00.parts = parts

return {
    weapon = wp00,
    API = WP,
    id = id,
    met = met,
    tracks = tracks,
    classes = classes,
    STANDING = STANDING,
    CHARGES = CHARGES,
    PHASE_START = PHASE_START,
    PHASE_LOOP = PHASE_LOOP,
    REQUEST_NONE = REQUEST_NONE,
    PARRY_HIT = PARRY_HIT,
    PARRY_SUCCESS = PARRY_SUCCESS,
    DRAWN_FOCUS_STRIKE = DRAWN_FOCUS_STRIKE,
    GUARD = GUARD,
}
