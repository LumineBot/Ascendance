local core = require("ascendance.core")
local kit = require("ascendance.kit")
local weapon = require("ascendance.player.wpcommon.weapon")
local motions = require("ascendance.motions")
local coating = {}

local API = core.api {
    bottle = { "app.cEnumerableParam`2<app.Wp11Def.BOTTLE_TYPE,app.user_data.Wp11ActionParam.cBottleParam>", "getParam(System.Int32)" },
    bottle_type = { "app.Wp11Def", "getBottleTypeFromItemID(app.ItemDef.ID)" },
    current = { "app.cHunterWp11Handling", "get_BottleType()" },
    shots = { "app.cHunterWp11Handling", "get_BottleShotCount()" },
    set_shots = { "app.cHunterWp11Handling", "set_BottleShotCount(System.Int32)" },
    load = { "app.cHunterWp11Handling", "setBottle(app.ItemDef.ID)" },
    charge_effect = { "app.cHunterWp11Handling", "callChargeEffect()" },
    weapon_flag = { "app.HunterCharacter", "onWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    table_flag = { "app.HunterCharacter", "onHunterBTableCommandFlag(app.HunterDef.BTABLE_COMMAND_FLAG)" },
    init = { "app.btable.PlCommand.cWp11DodgeChargeStep", ".ctor()" },
    judge = { "app.btable.PlCommand.cWp11DodgeChargeStep", "judge(app.cPlayerBTableCommandWork, app.btable.PlCommand.cOptionArg)" },
}

local direction = sdk.find_type_definition("app.Wp11Action.cStepJumpShot"):get_field("_ShotDir")
local get_type = sdk.find_type_definition("app.Wp11Def"):get_method(API.bottle_type)
local none = core.enum("app.Wp11Def.BOTTLE_TYPE", "NONE")
local no_string = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP11_NO_CONST_BOWSTRING")
local no_arrow = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP11_NO_ARROW_DRAW")
local applying = core.enum("app.HunterDef.BTABLE_COMMAND_FLAG", "WP11_BOTTLE_ACTION")
local run = core.enum("app.PlayerCommand.TYPE", "RUN")
local draws = kit.set("cWpOnBottleCharge", "cWpMoveOnBottleCharge")

local steps = {
    [core.enum("app.btable.PlCommand.cWp11DodgeChargeStep.RESULT", "CS_FRONT")] = "cChargeStepFront",
    [core.enum("app.btable.PlCommand.cWp11DodgeChargeStep.RESULT", "CS_BACK")] = "cChargeStepBack",
    [core.enum("app.btable.PlCommand.cWp11DodgeChargeStep.RESULT", "CS_LEFT")] = "cChargeStepLeft",
    [core.enum("app.btable.PlCommand.cWp11DodgeChargeStep.RESULT", "CS_RIGHT")] = "cChargeStepRight",
    [core.enum("app.btable.PlCommand.cWp11DodgeChargeStep.RESULT", "CHARGE_BACK")] = "cChargeDodgeBack",
}

local landing = kit.set("cJumpSlashLand", "cStepJumpShotLand", "cDashClimbShotLand")
local land_motion = { [-1] = 52, [0] = 52, 55, 54, 53 } -- cStepJumpShotLand.doEnter, 0xf669a60
local profile = { changes = {} }

function coating.reset()
    weapon.restore(profile)
    profile.param, profile.hunter = nil, nil
end

-- isTetradShot (0xe84f52) repeats every ten shots. Only the first arrow advances the count.
function coating.tetrad(handling, first)
    local count = handling:call(API.shots)
    if count < 10 then
        return
    end

    local base = first and 0 or 1
    local shot = (count - base) % 10 + base
    local kind = handling:call(API.current)
    if shot == count or kind == none then
        return
    end

    local saved = { handling = handling, kind = kind, count = count, shot = shot }
    handling:call(API.set_shots, shot)
    return saved
end

function coating.restore_count(saved)
    local handling = saved.handling
    local spent = handling:call(API.shots) - saved.shot
    if (spent == 0 or spent == 1) and handling:call(API.current) == saved.kind then
        handling:call(API.set_shots, saved.count + spent)
    end
end

function coating.setup(wp, p)
    local param = p.handling:get_field("_ActionParam")
    if not param or profile.param and core.same(profile.param, param) and core.same(profile.hunter, p.hunter) then
        return
    end

    coating.reset()
    local values = wp.data.param
    local lock = param:get_field("_MultiLockonParam")
    local list = param:get_field("_BottleParamData")

    for _, bottle in ipairs(values.BottleParamData.ParamList) do
        local row = list:call(API.bottle, bottle.EnumValue)
        weapon.replace(profile, row, "_SetNum", bottle.SetNum)
    end

    weapon.replace(profile, lock, "_MaxDetectionDist", values.MultiLockonParam.MaxDetectionDist)
    weapon.replace(profile, lock, "_FirstTargetAddTime", values.MultiLockonParam.FirstTargetAddTime)

    local root = wp.data.sub_roots.cWpOnBottleCharge._RootSubActionId

    for class in pairs(landing) do
        weapon.replace(profile, wp.action(p, class), "_RootSubActionId", root)
    end

    profile.param, profile.hunter = param, p.hunter
end

-- cHunterWp11Handling.checkCanChangeBottle (0x5bee4c0)
function coating.selected(wp, p)
    local item = p.handling:get_field("SelectedBottleItem")
    local kind = get_type:call(nil, item)
    if not kind or kind == none then
        return
    end

    local current = p.handling:call(API.current)
    if wp.gauge(p) > 0 or current ~= none and current ~= kind then
        return item
    end
end

function coating.draw(wp, p, s)
    if s.name then
        return false
    end

    local special = s.class == "cWpSpOn" or s.class == "cWpMoveSpOn"
    if not special and s.class ~= "cWpOn" and s.class ~= "cWpMoveOn" and s.class ~= "cWpStepOn" then
        return false
    end

    if kit.phase_now(wp.tracks(p), p.frame) ~= "PHASE_2"
        or not core.keep(p, special and "KEEP_ATTACK_00" or "KEEP_ATTACK_SP") then
        return false
    end

    local item = coating.selected(wp, p)
    if item then
        local moving = s.class == "cWpMoveOn" or s.class == "cWpStepOn"
            or special and p.commands:call(core.API.check_keep, run)
        return wp.start(p, moving and "cWpMoveOnBottleCharge" or "cWpOnBottleCharge", wp.before, { item = item })
    end

    return false
end

-- Wp11.table_122b7ed9 checks cAimIdle before the dodge cases at 0xbc48d5.
function coating.dodge(wp, p, s, aiming)
    if not draws[s.name] then
        return
    end

    if s.name == "cWpOnBottleCharge" and aiming then
        return wp.parts.ask_for(p, "cAimIdle", wp.before)
    end

    local work = weapon.command_work(p)
    if work then
        local judge = sdk.create_instance("app.btable.PlCommand.cWp11DodgeChargeStep"):add_ref()
        judge:call(API.init)
        local target = steps[judge:call(API.judge, work, nil)]
        judge:release()
        return target and wp.parts.ask_for(p, target, wp.before)
    end
end

function coating.enter(wp, p, s, old)
    if draws[s.name] then
        s.bottle = s.options.item
    elseif s.class == "cStepJumpShotLand" and old and (old.class == "cStepJumpShot" or old.class == "cStepJumpShot_2") then
        local item = coating.selected(wp, p)
        if item then
            local dir = direction:get_data(wp.action(p, old.class))
            local motion = land_motion[dir]
            if motion then
                s.bottle, s.first_motion = item, wp.motion(motion)
                s.from = { id = p.bank << 12 | p.motion_id, frame = p.frame, class = old.class }
            end
        end
    end
end

function coating.step(wp, p, s)
    if draws[s.name] then
        p.hunter:call(API.weapon_flag, no_string)
        p.hunter:call(API.weapon_flag, no_arrow)

        if not motions.over(p) then
            p.hunter:call(API.table_flag, applying)
        end
    elseif not s.name and (s.class == "cStepJumpShotLand" or s.class == "cStepJumpShot" or s.class == "cStepJumpShot_2") then
        p.handling:call(API.charge_effect)
    end

    if s.bottle and p.bank == wp.data.bank and wp.fired(p, s, "UseItemTrg") then
        p.handling:call(API.load, s.bottle)
        s.bottle = nil
    end
end

return coating
