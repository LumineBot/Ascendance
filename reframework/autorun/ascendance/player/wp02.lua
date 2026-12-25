local core = require("ascendance.core")
local kit = require("ascendance.kit")
local boost = require("ascendance.player.common.boost")
local motions = require("ascendance.motions")
local weapon = require("ascendance.player.wpcommon.weapon")
local gauge = require("ascendance.player.wp02.gauge")
local evade = require("ascendance.player.wp02.evade")
local data = require("ascendance.data.wp02")

local API = core.api {
    update = { "app.cHunterWp02Handling", "doUpdate()" },
    combo = { "app.user_data.cActionGuideDataSetting", "get_ActionGuideData_Wp02Cobmo()" },
    demon = { "app.cHunterWp02Handling", "startKijinMode(System.Boolean, System.Boolean)" },
    empower = { "app.cHunterWp02Handling", "doMikiriSuccess(System.Boolean)" },
    buff = { "app.cHunterWp02Handling", "get_IsMikiriBuff()" },
    aim = { "app.cHunterContext", "get_IsAim()" },
    input = { "app.cHunterActionArg", "get_InputWorldDir()" },
    camera = { "app.cHunterActionArg", "get_CameraLookAtDir()" },
    judge = { "app.HunterUtil", "judgeDir4Attack(app.HunterCharacter, System.Boolean, via.vec3, via.vec3, System.Single, System.Single)" },
    sub_weapon = { "app.HunterCharacter", "get_SubWeapon()" },
    visual = { "app.Weapon", "get_VisualParamByType()" },
    attach = { "app.Weapon", "attatchToWpParent(via.Joint, via.vec3, via.vec3, via.vec3, System.Boolean)" },
    joint = { "via.Transform", "getJointByName(System.String)" },
    valid = { "via.Joint", "get_Valid()" },
    joint_name = { "via.Joint", "get_Name()" },
}

local judge = API.judge and sdk.find_type_definition("app.HunterUtil"):get_method(API.judge)
local dodge = { "cJustDodgeFront", "cJustDodgeBack" }

local wp = weapon.new(data, {
    type = core.enum("app.WeaponDef.TYPE", "TWIN_SWORD"),
    guide_type = core.enum("app.ACTION_GUIDE_VIEW_PARAM_TYPE", "WP02"),
    owner = "app.cHunterWp02Handling",
    api = API,
    default = { "cTwiceSlash", "cTwiceSlashReverse" },
    carriers = {
        cBoostKijinJustDodge = dodge,
        cBoostKijinJustDodge2 = dodge,
    },
    clips = {
        cBoostAction = 20,
        cBoostKijinJustDodge = 30,
        cBoostKijinJustDodge2 = 22,
        cBoostKijinJustDodgeLand = 31,
        cBoostRanbu1 = 41,
        cBoostRanbu2 = 42,
        cBoostRanbu3 = 40,
    },
})

local ids = data.guide.ids
local parts = wp.parts
local dodge_attack = core.enum("app.ActionGuideID.WP02_Fixed", "WP02_JUST_DODGE_ATTACK")
local before = "attack fall dodge aim sheathe slinger step walk"
local dance = { cRanbu1 = "cBoostRanbu1", cRanbu2 = "cBoostRanbu2", cRanbu3 = "cBoostRanbu3" }

local spin = {
    cKijinRush = ids.WP02_EXP_BOOST_KIJIN_RUSH,
    cSpinSlash = ids.WP02_EXP_BOOST_SPIN_SLASH,
}

local chain = kit.set("cKijinChain1", "cKijinChain1NoCombo", "cKijinChain2")

local slash = {
    cKijinReverseSlash = { [-1] = 50, [0] = 51, 56, 55, 54 },
    cKijinTwiceSlash = { [-1] = 52, [0] = 53, 59, 58, 57 },
}

wp.guide_by_id = kit.set(ids.WP02_EXP_TRIGGER_BOOST)

local function modes(p)
    return p.handling:get_field("_IsKijinOn"), p.handling:get_field("_IsKijinEnhancement")
end

function wp.before_inputs(p)
    local first = modes(p) and 6 or 0
    wp.gesture_clips.boost_on = first
    wp.gesture_clips.boost_failed = first + 4
    wp.gesture_upper.boost_on = first + 1
    wp.gesture_upper.boost_off = first + 3
    wp.gesture_upper.boost_failed = first + 5
end

function wp.select(p, class)
    return evade.select(wp, p, class)
end

function wp.prepare(p, s)
    evade.prepare(wp, s)
end

function wp.can_trigger(p, s)
    return not s.name and (dance[s.class] ~= nil or evade.just[s.class])
end

function wp.direction(p, arg, dir, aim, low, high)
    return judge:call(nil, p.hunter, aim, dir, arg:call(API.camera), low, high)
end

-- doBaseActionEnter copies these inputs into the start fields after the hook (0x87272a6).
local function slash_direction(p)
    local context = p.hunter:call(core.API.hunter_context)
    local arg = context:call(core.API.action_arg)
    if not arg or not arg:call(core.API.input_on) then
        return -1
    end

    local param = p.handling:get_field("_ActionParam")

    return wp.direction(p, arg, arg:call(API.input), context:call(API.aim),
        param:get_field("_MoveSlashMinHorizontalInputDeg"), param:get_field("_MoveSlashMaxHorizontalInputDeg"))
end

-- cKijinReverseSlash and cKijinTwiceSlash, beta 0x5d0d460 and 0x60ff370
local function directional(p, s, demon, arch)
    local choices = slash[s.class]
    if choices then
        return choices[slash_direction(p)] + (arch and not demon and 10 or 0)
    end

    if s.class == "cKijinSixTimeSlash" and arch and not demon then
        return 70
    end
end

function wp.slide_start(p)
    local action = wp.action(p, "cSlidingSlash")
    return action and action:get_field("_Phase") == 0
end

function wp.enter(p, s, old)
    local demon, arch = modes(p)
    local id = directional(p, s, demon, arch)
    if id then
        s.directed = id
        wp.replace(s, wp.action(p, s.class), "_Motion", wp.motion(id))
    end

    evade.enter(wp, p, s, old)

    -- updateBoostKijinRanbuDodgeCountOnActionEnter, beta 0xd8bb70
    local landing = s.name == "cBoostKijinJustDodgeLand"
    s.evade = s.dive ~= nil or landing
    if boost.condition == 2 and p.drawn and old and (s.evade or dance[s.class]) then
        s.exchanges = old.exchanges or 0

        if old.evade and (dance[s.class] or landing) or s.evade and dance[old.class] then
            s.exchanges = s.exchanges + 1
        end

        if landing and s.exchanges >= 2 then
            boost.broken, s.exchanges = true, 0
        end
    end

    if s.name == "cBoostAction" and old and old.class == "cWpSlidingOn" then
        weapon.jump(p)
    end
end

function wp.exit(p, old)
    evade.exit(p, old)
end

local function cleave(p, s, name)
    local boosted = s.name or s.boosted or s.triggered
    if boosted or s.class ~= "cRanbu3" then
        boost.hold(300)
    end

    if not s.name and boosted then
        if s.class == "cRanbu1" and p.bank == data.main_bank and p.motion_id == 320 then
            return
        end

        -- Keep the current dance's payment and its native follow-up table.
        s.name, s.move = name, data.moves[name]
        s.action, s.motion = wp.action(p, s.class), wp.clips[name]
        wp.host = s
        motions.set_after(p, wp.motion(s.motion), { id = p.bank << 12 | p.motion_id, frame = p.frame })
        wp.trigger_row = false
    end
end

function wp.step(p, s)
    if not s.name and chain[s.class] then
        boost.hold(300)
    end

    if s.name == "cBoostAction" then
        kit.armor(p)

        if wp.fired(p, s, "ActionTrg1") then
            p.handling:call(API.demon, false, false)
            p.handling:call(API.empower, false)
        end
    elseif dance[s.class] then
        cleave(p, s, dance[s.class])
    elseif s.directed and s.fresh and (p.bank ~= data.bank or p.motion_id ~= s.directed) then
        wp.play(p, s, s.directed)
    end

    evade.step(wp, p, s)
end

function wp.handling(p)
    local demon, arch = modes(p)
    local filters = wp.filters
    filters[10], filters[11] = demon, arch
    filters[12], filters[13] = arch and not demon, arch and demon
    filters[14] = not boost.active

    for index = 10, 14 do
        if filters[index] then
            kit.filter(p, index, 0)
        end
    end
end

local function next_dance(p)
    if wp.input(p, "ATTACK_00_01", "RANBU") then
        local next_action = gauge.follow(p)
        if next_action then
            return parts.ask_for(p, next_action, before)
        end
    end
end

function wp.commands(p, s)
    if evade.commands(wp, p, s) or wp.boost_action(p) then
        return
    end

    if s.name == "cBoostAction" or s.name == "cBoostKijinJustDodgeLand" then
        if next_dance(p) or s.name == "cBoostKijinJustDodgeLand" then
            return
        end

        local demon, arch = modes(p)
        if (demon and gauge.stamina(p) or arch) and wp.input(p, "ATTACK_00", "ATTACK_00_COMBO") then
            return parts.ask_for(p, "cKijinReverseSlash", before)
        elseif (demon or arch) and wp.input(p, "ATTACK_01", "ATTACK_01_COMBO") then
            return parts.ask_for(p, "cKijinRush", before)
        end
    elseif slash[s.class] and p.handling:get_field("_IsKijinEnhancement") then
        if wp.input(p, "ATTACK_00", "ATTACK_00_COMBO") then
            local next_action = s.class == "cKijinReverseSlash" and "cKijinTwiceSlash" or "cKijinSixTimeSlash"
            return parts.ask_for(p, next_action, before)
        end
    elseif chain[s.class] or s.class == "cUpperSlash" or s.class == "cSpinSlash" then
        local demon, arch = modes(p)
        if (arch or demon and gauge.stamina(p)) and wp.input(p, "ATTACK_00", "ATTACK_00_COMBO") then
            return parts.ask_for(p, "cKijinReverseSlash", before)
        end
    end
end

function wp.redirect(p, s, target, category)
    if s.name == "cBoostAction" or s.name == "cBoostKijinJustDodgeLand" then
        local landing = s.name == "cBoostKijinJustDodgeLand"
        if landing and (target == "cKijinRush" or target == "cSweepSlash" or target == "cSweepSlashNoCombo") then
            return true
        end

        if target == "cRanbu1" or target == "cKijinChain1" then
            local follow = gauge.follow(p)
            if follow then
                return parts.ask_for(p, follow, before)
            end

            return landing
        end

        if target == "cTwiceSlashReverse" or target == "cWheelSlash" then
            local first = s.name == "cBoostAction" and "cKijinReverseSlash" or "cJustDodgeAttack"
            return parts.ask_for(p, first, before)
        end
    end

    if target == "cTwiceSlash" and not s.dive and s.name ~= "cBoostKijinJustDodgeLand" then
        local demon, arch = modes(p)
        if arch and not demon then
            return parts.ask_for(p, "cKijinReverseSlash", before)
        end
    end

    if target == "cKijinMoveSlashL" or target == "cKijinMoveSlashR" then
        local next_action = s.class == "cKijinReverseSlash" and "cKijinTwiceSlash" or "cKijinSixTimeSlash"
        return parts.ask_for(p, next_action, before)
    end

    return evade.redirect(wp, p, s, target, category)
end

function wp.guide(p, s)
    if s.name then
        return
    end

    local call

    if evade.just[s.class] then
        return ids.WP02_EXP_JUST_DODGE, gauge.guide(p) and ids.WP02_EXP_JUST_DODGE_RANBU2 or nil
    elseif s.spin then
        call = ids.WP02_EXP_BOOST_JUST_AIR_SPIN
    elseif s.finish then
        call = dodge_attack
    elseif s.class == "cKijinReverseSlash" then
        local demon, arch = modes(p)
        if arch and not demon then
            call = ids.WP02_EXP_KIJIN_KYOUKA_SLASH
        end
    elseif boost.active and s.class == "cKijinSpinSlash" then
        call = ids.WP02_EXP_BOOST_KIJIN_SPIN_SLASH
    elseif boost.active and s.class == "cKijinTwiceSpinSlash" then
        call = p.handling:call(API.buff) and ids.WP02_EXP_BOOST_KIJIN_TWICE_SPIN_SLASH_JUST
            or ids.WP02_EXP_BOOST_KIJIN_TWICE_SPIN_SLASH
    elseif s.boosted and (s.class ~= "cSpinSlash" or p.handling:get_field("_IsKijinOn") or p.handling:get_field("_IsKijinEnhancement")) then
        call = spin[s.class]
    end

    return weapon.program(p, call)
end

-- WP02_ONE_HAND_L selects R_Forearm on custom sub-weapons (Weapon.constraint, beta 0x1d7c55).
local function cleave_joint(p, args)
    local blade = p.hunter:call(API.sub_weapon)
    if not blade or blade:get_address() ~= sdk.to_int64(args[2]) then
        return
    end

    local joint = sdk.to_managed_object(args[3])
    if not joint or not joint:call(API.valid) or joint:call(API.joint_name) ~= "L_Forearm" then
        return
    end

    local visual = blade:call(API.visual)
    if visual and visual:get_field("_CustomBool") then
        local transform = p.hunter:call(core.API.character_object):call(core.API.object_transform)
        local right = transform:call(API.joint, "R_Forearm")
        if right and right:call(API.valid) then
            args[3] = sdk.to_ptr(right:get_address())
        end
    end
end

function wp.hooks()
    gauge.hooks(wp)
    evade.hooks(wp)

    sdk.hook(sdk.find_type_definition("app.Weapon"):get_method(API.attach), function(args)
        local s = wp.state
        local p = s and s.name and dance[s.class] == s.name and wp.player()
        if p then
            core.guard("Cleave attachment", cleave_joint, p, args)
        end
    end)
end

return wp
