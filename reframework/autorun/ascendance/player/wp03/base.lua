local core = require("ascendance.core")
local kit = require("ascendance.kit")
local data = require("ascendance.data.wp03")

local API = core.API

local TACHI = core.enum("app.WeaponDef.TYPE", "TACHI")
local wp03 = { type = TACHI, host = nil, ready = false, rest = {}, turns = {}, roots = {} }

wp03.rules = data.boost
wp03.effects = { data.burst.effect, data.burst.instant.path }

wp03.sounds = {
    file = "11_TriggerInfoList/2_00_00/Weapon/HunterWp03_Effect_2_00_00_TriggerInfoListData.user",
    trigger = 1113993379, -- one id from that list
    media = "12_Bank/2_00_00/Weapon/Wp03/Wp03_2_00_00_m_BankListData.user",
    bank = "Wp03_Cmn_2_00_00_m",
}

local WP = core.api {
    aura = { "app.cHunterWp03Handling", "get_AuraLevel()" },
    stamina = { "app.HunterCharacter", "get_HunterStamina()" },
    stamina_left = { "app.cHunterStamina", "get_Stamina()" },
    on_status = { "app.HunterCharacter", "onHunterStatusFlag(app.HunterDef.STATUS_FLAG)" },
    context = { "app.HunterCharacter", "get_HunterContext()" },
    camera_request = { "app.cHunterContext", "get_CameraRequest()" },
    action_arg = { "app.cHunterContext", "get_ActionArg()" },
    parry_target = { "app.cHunterWeaponHandlingBase", "get_ParryTarget()" },
    object = { "app.CharacterBase", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    forward = { "via.Transform", "get_AxisZ()" },
    valid = { "via.GameObject", "get_Valid()" },
    motion_speed = { "app.HunterCharacter", "set_ActionMotionSpeed(System.Single)" },
    action_object = { "ace.cActionController", "get_CurrentAction()" },
    turn_to = { "app.cHunterActionBase",
        "startAngleYRotToTarget(via.vec3, System.Single, app.mcAngleYRotator.SET_TYPE, via.curve.EaseType)" },
    skill = { "app.HunterCharacter", "get_HunterSkill()" },
    is_aim = { "app.cHunterContext", "get_IsAim()" },
    aim_look = { "app.HunterCharacter", "rotateAimTurnLook(System.Single)" },
    flag_on = { "app.HunterCharacter", "onHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    action_owner = { "app.cHunterActionBase", "get_Chara()" },
    start_dir = { "app.cHunterActionArg", "get_StartInputWorldDir()" },
}

local RED = core.enum("app.Wp03Def.AURA_LEVEL", "RED")
local AURA_NONE = core.enum("app.Wp03Def.AURA_LEVEL", "NONE")
local PARRY_HIT = core.enum("app.HunterDef.PARRY_STATE", "HIT")
local PARRY_SUCCESS = core.enum("app.HunterDef.PARRY_STATE", "SUCCESS")
local PARRY_RECOIL = core.enum("app.HunterDef.PARRY_STATE", "RECOIL")
local HYPER_ARMOR = core.enum("app.HunterDef.STATUS_FLAG", "HYPER_ARMOR")
local VIA_CHARGE = 12                -- Wp03_MotSeqFilter.BoostActionFinishViaKijinCharge
local MIKIRI_RED, MIKIRI_SHORT = 290, 32 -- Foresight Slash at red (bank 20) and its short version (bank 520)

-- { frame, trigger } from the motions' sound tracks
local GESTURE_SOUND = { boost_on = data.gesture_sounds[0], boost_failed = data.gesture_sounds[4] }
local UPPER = { boost_on = 1, boost_off = 3, boost_failed = 5 } -- upper body versions of the gesture motions

function wp03.level(p)
    local level = WP.aura and p.handling:call(WP.aura) or AURA_NONE
    return math.max(0, math.min(3, level - AURA_NONE))
end

local function forward_of(p)
    return p.hunter:call(WP.object):call(WP.transform):call(WP.forward)
end

local function current_action(p)
    return p.hunter:call(API.base_controller):call(WP.action_object)
end

local function foresight_success(p)
    local action = wp03.parts.on_action(p, "cMikiriSlash") and WP.action_object and current_action(p)
    return action and action:get_type_definition():is_a("app.Wp03Action.cMikiriSlash")
        and action:get_field("_IsSuccess") == true
end

local function tracks(p)
    if p.bank == data.bank then
        local m = data.motions[p.motion_id]
        -- from a Spirit Charge the Offset Slash uses another cancel track
        local via = m and m.cancel_when and wp03.host and wp03.host.charged and m.cancel_when[VIA_CHARGE]
        return m, via or (m and m.cancel), m and m.flags
    elseif p.bank == data.main_bank then
        local w = data.base_windows[p.motion_id]
        return w, w, w
    end
end

local parts = kit.new(wp03, data, {
    tracks = tracks,
    action = "boost_action",
    upper = UPPER,
    sounds = GESTURE_SOUND,
    -- until the Foresight ends (acBoostPassiveTrigger 0x8fcf9c), or through the charges that pass it on (0x1832fec)
    after_trigger = function(p)
        return wp03.foresight_triggered
            or (wp03.triggered and wp03.parts.on_action(p, "cKijinCharge", "cKijinChargeWalk", "cKijinChargeWalkStop"))
    end,
    hosted = function(p)
        local host = wp03.host
        return host.applied and not host.stale and p.bank == data.bank and p.motion_id == host.motion
    end,
})

wp03.parts = parts

local function mine(p, action)
    local owner = WP.action_owner and action:call(WP.action_owner)
    return owner ~= nil and owner:get_address() == p.hunter:get_address()
end

return {
    weapon = wp03,
    API = WP,
    current_action = current_action,
    foresight_success = foresight_success,
    forward_of = forward_of,
    tracks = tracks,
    mine = mine,
    RED = RED,
    PARRY_HIT = PARRY_HIT,
    PARRY_RECOIL = PARRY_RECOIL,
    PARRY_SUCCESS = PARRY_SUCCESS,
    HYPER_ARMOR = HYPER_ARMOR,
    VIA_CHARGE = VIA_CHARGE,
    MIKIRI_RED = MIKIRI_RED,
    MIKIRI_SHORT = MIKIRI_SHORT,
    GESTURE_SOUND = GESTURE_SOUND,
}
