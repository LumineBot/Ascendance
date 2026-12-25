local core = require("ascendance.core")
local kit = require("ascendance.kit")
local weapon = require("ascendance.player.wpcommon.weapon")
local motions = require("ascendance.motions")
local shells = require("ascendance.player.wp07.shell")

local charge = {}
local move = "cRyuugekiToMove"
local lower = { "cShootCharge_2", "cShootChargeFrontUp", "cShootChargeUp" }
local shot = { "cShoot", "cShootFrontUp", "cShootUp" }
local full = { "cChargeShoot", "cChargeShootFrontUp", "cChargeShootUp" }

local API = core.api {
    charge = { "app.cHunterWp07Handling", "chargeShotProcess()" },
    motion = { "app.HunterCharacter", "get_HunterMot()" },
    basic = { "app.HunterCharacter.cMotionSupporter", "get_BaseBasicMotionSeq()" },
    translate = { "app.PlayerCommonActionComponent.acInputAdditionalTrans", "update()" },
    sub = { "app.Wp07SubAction.cShootChargeBase", "doEnter()" },
    hunter = { "app.cHunterActionBase", "get_Chara()" },
    kind = { "app.cHunterWp07Handling", "get_ShellType()" },
    params = { "app.cPlayerCatalogHolder", "get_Wp07ActionParam()" },
    info = { "app.user_data.Wp07ActionParam", "getShellTypeInfo(app.Wp07Def.SHELL_TYPE)" },
    turn = { "app.cHunterActionBase", "turnDirectionInputDir(System.Single)" },
    speed = { "app.cHunterWeaponHandlingBase", "get_MoveTurnSpeed()" },
    moving = { "app.cHunterActionArg", "get_IsEnableInputWorldDir()" },
    direction = { "app.cHunterActionArg", "get_InputWorldDir()" },
    activate = { "app.HunterCharacter", "activateMiniComponent_AfterAction(app.HunterDef.MINI_COMPONENT_AFTER_ACTION)" },
    rotate = { "app.mcRootRotationRate", "start(System.UInt32, System.Single)" },
    camera = { "app.cHunterActionArg", "get_CameraLookAtDir()" },
    aim = { "app.cHunterContext", "get_IsAim()" },
    flag = { "app.CharacterBase", "onContinueFlag(app.CharacterDef.CONTINUE_FLAG)" },
    blend = { "app.CharacterUtil", "setVariableBlendRate(via.motion.Motion, System.Single, System.Nullable`1<System.UInt32>)" },
}

local rotation = core.enum("app.CharacterDef.CONTINUE_FLAG", "MOTION_ROOT_ROTATION_OFF")
local turn_rate = core.enum("app.HunterDef.MINI_COMPONENT_AFTER_ACTION", "TURN_ROTATION_RATE")
local walk = core.enum("app.PlayerCommand.TYPE", "WALK")
local phase = core.enum("app.Wp07Action.cShootChargeBase.PHASE", "CHARGE")
local set_blend = sdk.find_type_definition("app.CharacterUtil"):get_method(API.blend)
local blend_key = ValueType.new(sdk.find_type_definition("System.Nullable`1<System.UInt32>"))
blend_key:set_field("_HasValue", true)
blend_key:set_field("_Value", 0xF0FACA9D) -- CharacterCommonVariables.Blend_2 (cShootChargeBase.doUpdate, 0x5f1840a)

local function aim(p)
    return core.command(p, "AIM") or p.hunter:call(core.API.hunter_context):call(API.aim)
end

local function pitch(dir)
    local horizontal = math.sqrt(dir.x * dir.x + dir.z * dir.z)
    return math.max(0, math.min(89, math.deg(math.atan(dir.y, horizontal)))) / 90
end

local function direction(value)
    return value > 0.67 and 3 or value > 0.15 and 2 or 1
end

function charge.enter(wp, p, s, old)
    if s.name == move then
        -- cRyuugekiToMove (0xb227a97) enters from cRyuugekiShoot on the cSwing carrier.
        local arg = p.hunter:call(core.API.hunter_context):call(core.API.action_arg)
        local turn = arg:call(API.moving) and kit.angle_to(p, arg:call(API.direction)) or 0
        s.motion = math.abs(turn) <= 30 and 35 or turn < 0 and 36 or 37
        s.rate = math.abs(turn) / 180
        wp.replace(s, s.action, "_Motion", wp.motion(s.motion))
        return
    end

    if not s.name and s.class == "cRyuugekiShoot" and s.component then
        for key, value in pairs(wp.data.input_move[s.class]) do
            s.component:set_field(key, value)
        end
    end

    if s.name or s.category ~= 2 or s.index < 20 or s.index > 26 then
        return
    end

    s.charging = true

    s.quick = old and (old.quick or old.perfect or old.class == "cAimDrillFinish" or old.class == "cBlockFinish"
        or old.name == "cRevolvingSteakFullReloadAttack")
    s.walking = s.index >= 24
    s.aim = aim(p)
    local initial = s.index == 23 and 89 / 90 or s.index == 22 and 0.5 or 0
    s.target = old and old.charging and old.target or initial
    s.blend = old and old.charging and old.blend or initial

    if not s.walking then
        s.action = wp.action(p, s.class)
        s.start = 21 << 12 | (s.quick and 110 or 100)
        wp.replace(s, s.action, "_StartMotion", s.start)
        wp.replace(s, s.action, "_LoopMotion", s.start + 2)
    end
end

local function turn(wp, p, s, dir)
    p.hunter:call(API.flag, rotation)

    if s.turning and not motions.over(p) then
        return
    end

    -- cShootChargeAim.getAimDiffDeg (0x5f181d3) measures from the camera to the hunter.
    local delta = kit.angle_to(p, weapon.forward(p), dir)
    if math.abs(delta) >= wp.data.moves.cShootChargeAim.TurnBeginDeg then
        motions.set(p, wp.data.main_bank << 12 | (delta > 0 and 306 or 307))
        s.action:set_field("_Phase", phase)
        s.turning = true
    elseif s.turning then
        motions.set(p, s.start + 2)
        s.turning = false
    end
end

function charge.step(wp, p, s)
    if s.name == move then
        if s.fresh and s.motion ~= 35 then
            p.hunter:call(API.activate, turn_rate)
            p.hunter:get_field("_MiniComponents"):get_field("_TurnRotationRate"):call(API.rotate, wp.motion(s.motion), s.rate)
        end

        s.action:call(API.turn, p.handling:call(API.speed))
        local _, _, flags = wp.tracks(p)
        if kit.in_window(flags, "ActionFlag1", p.frame, wp.filters) then
            wp.short(p)
        end
    elseif not s.name and s.class == "cRyuugekiShoot" and s.component then
        -- cRyuugekiShoot.doUpdate (0x7075025).
        local seq = p.hunter:call(API.motion):call(API.basic)
        if seq and seq:get_field("_ActionFlag2") then
            s.component:call(API.translate)
        end
    elseif s.charging then
        if s.aim and not s.walking then
            local dir = p.hunter:call(core.API.hunter_context):call(core.API.action_arg):call(API.camera)
            s.target = pitch(dir)
            turn(wp, p, s, dir)
        elseif not s.walking then
            s.target = s.index == 23 and 89 / 90 or s.index == 22 and 0.5 or 0
        end

        -- cHunterWp07Handling.doSetup, setDampingParamByReachTime(0.3, 0.99).
        s.blend = s.target + (s.blend - s.target) * 0.01 ^ ((p.seconds or 0) / 0.3)
        set_blend:call(nil, p.motion, s.blend, blend_key)
    end
end

local function moving(wp, p)
    local entry, cancel = wp.tracks(p)
    return entry and kit.in_window(cancel, "Move", p.frame) and kit.key_at(entry.phase, p.frame) == "PHASE_1"
end

function charge.commands(wp, p, s)
    if s.class == "cRyuugekiShoot" and moving(wp, p) and p.commands and p.commands:call(core.API.check_normal, walk) then
        return wp.start(p, move, wp.priority)
    end

    if not s.charging then
        return
    end

    local active = aim(p)
    if s.aim and not active then
        local name = lower[direction(s.target)]
        if name ~= s.class and core.keep(p, "KEEP_ATTACK_01") then
            return wp.parts.ask_for(p, name, wp.priority)
        elseif s.turning then
            motions.set(p, s.start + 2)
            s.turning = false
        end
    end

    s.aim = active

    if active and s.walking and core.keep(p, "KEEP_ATTACK_01") then
        return wp.parts.ask_for(p, lower[direction(s.target)], wp.priority)
    end
end

function charge.redirect(wp, p, s, name, category, index)
    if not s.charging or not s.aim or category ~= 2 then
        return
    end

    if index >= 24 and index <= 26 then
        return true
    end

    local options = index >= 16 and index <= 19 and shot or index >= 27 and index <= 29 and full
    if options then
        local target = options[direction(s.target)]
        if target ~= name then
            return wp.parts.ask_for(p, target, wp.priority)
        end
    end
end

local function shorten(wp, p, edit)
    local params = sdk.get_managed_singleton("app.PlayerManager"):call(core.API.catalog):call(API.params)
    local info = params:call(API.info, p.handling:call(API.kind))
    local row = shells.info(p)
    wp.replace(edit, info, "_ChargeShot_MinChargeTime", row.ChargeShortShot_MinChargeTime)
    wp.replace(edit, info, "_ChargeShot_ChargeTime", row.ChargeShortShot_ChargeTime)
end

local function upper(wp, p, s, sub)
    if core.same(sub:call(API.hunter), p.hunter) then
        wp.replace(s, sub, "_StartUpperMotionGrpSetID", s.quick and 0x2afed654aae2c or 0x2ad288a97e526)
        wp.replace(s, sub, "_LoopUpperMotionGrpSetID", s.quick and 0x2ac93520fa0b9 or 0x2a5894f82dca9)
    end
end

function charge.hooks(wp)
    sdk.hook(sdk.find_type_definition("app.Wp07SubAction.cShootChargeBase"):get_method(API.sub), function(args)
        local p, s = wp.player(), wp.state
        if p and s and s.charging then
            core.guard("Charged Shelling", upper, wp, p, s, sdk.to_managed_object(args[2]))
        end
    end)

    sdk.hook(sdk.find_type_definition(wp.owner):get_method(API.charge), function(args)
        local p, s = wp.player(), wp.state
        if p and s and s.quick and core.same(p.handling, sdk.to_managed_object(args[2])) then
            local edit = { changes = {} }
            thread.get_hook_storage().charge = edit
            core.guard("Charged Shelling", shorten, wp, p, edit)
        end
    end, function(retval)

        weapon.restore(thread.get_hook_storage().charge)
        return retval
    end)
end

return charge
