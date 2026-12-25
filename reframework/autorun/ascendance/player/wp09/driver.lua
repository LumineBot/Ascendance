local core = require("ascendance.core")
local kit = require("ascendance.kit")
local weapon = require("ascendance.player.wpcommon.weapon")
local motions = require("ascendance.motions")
local fx = require("ascendance.fx")
local sound = require("ascendance.sound")
local driver = {}

local API = core.api {
    sub = { "app.HunterCharacter", "get_SubWeapon()" },
    motion = { "app.HunterCharacter", "get_HunterMot()" },
    basic = { "app.HunterCharacter.cMotionSupporter", "get_BaseBasicMotionSeq()" },
    effects = { "app.HunterCharacter", "get_HunterEffect()" },
    loop = { "app.cHunterEffect", "playWpEffectLoop(app.EffectID_Common.ID, System.UInt64, via.GameObject, app.cEffectOverwriteParams)" },
    enhance = { "app.cHunterWp09Handling", "enhanceAxe()" },
    point = { "app.cHunterWp09Handling", "createGuardPointShell()" },
    reactivate = { "app.cHunterWp09Handling", "reactivateAxeSawHitCheck()" },
    damage = { "app.cHunterWp09Handling", "applyDamage(app.cHunterDamageInfo)" },
}

local power = core.enum("app.HunterDef.STATUS_FLAG", "POWER_GUARD")
local loop = core.enum("app.EffectID_Common.ID", "PL_WP09_GUARD_POINT_LOOP")
local guarding = core.enum("app.HunterDef.STATUS_FLAG", "GUARD")
local guard_point = core.enum("app.HunterDef.STATUS_FLAG", "GUARD_POINT")
local ally = core.enum("app.HunterDef.STATUS_FLAG", "FRIEND_NO_HIT")

local counter = kit.set(core.enum("app.HunterDef.DAMAGE_TYPE", "GUARD_POINT_S"),
    core.enum("app.HunterDef.DAMAGE_TYPE", "GUARD_POINT_M"), core.enum("app.HunterDef.DAMAGE_TYPE", "GUARD_POINT_L"))

function driver.effect(wp, p, name, sub)
    local effect = wp.data.effects[name]
    local source = p.hunter:call(sub and API.sub or wp.api.weapon)
    local object = source and source:call(wp.api.object)
    if not object or not effect then
        return
    end

    if effect.sound then
        sound.trigger(p.hunter, effect.sound)
    end

    return fx.play {
        parent = object:call(core.API.object_transform),
        kind = "weapon",
        path = effect.path,
        joint = effect.joint,
        group = effect.group,
        externs = effect.externs,
    }
end

function driver.stop(wp, p, name, handle)
    if handle then
        fx.stop(handle)
        local effect = wp.data.effects[name]
        if p and effect.stop then
            sound.trigger(p.hunter, effect.stop)
        end
    end
end

function driver.enter(wp, p, s, old)
    if s.name == "cBoostAction" then
        s.axe = s.motion == 40
        p.handling:call(wp.api.add, s.move.StartAddEnergyPoint)
        s.over = p.handling:call(wp.api.over)
        s.from_start = true

        if old and old.class == "cWpSlidingOn" then
            weapon.jump(p)
        end
    elseif s.name == "cBoostAxeActionGuardSuccess" then
        p.handling:call(API.enhance)
        p.handling:call(API.point)
    end
end

local function guard_effect(wp, p)
    local shield = p.hunter:call(API.sub)
    local target = shield and shield:call(wp.api.object)
    local effects = target and p.hunter:call(API.effects)
    if effects then
        effects:call(API.loop, loop, 0, target, nil)
    end
end

function driver.exit(wp, p, s)
    if s.name == "cBoostAction" and not s.reloaded and p.handling:get_field("_SwordEnergyState") ~= 0 then
        p.handling:call(wp.api.reload)
    end
end

-- cWp09ChargeToAttack01Judge.judge (0x1082770)
local function charge(wp, p, s, flags)
    local circle = core.keep(p, "KEEP_ATTACK_01")
    if not circle then
        s.shield_time = 0

        if s.kept and not s.from_start and kit.in_window(flags, "ActionFlag2", p.frame) then
            s.follow = "cAxeAttributeSlash1"
        end

        s.from_start, s.kept = false, false
        return
    end

    if kit.in_window(flags, "ActionFlag1", p.frame) then
        s.kept = true
        s.shield_time = (s.shield_time or 0) + p.seconds
    end

    if kit.in_window(flags, "ActionFlag2", p.frame) then
        s.kept = true
    end

    if kit.in_window(flags, "ActionFlag3", p.frame) then
        s.slash_time = (s.slash_time or 0) + p.seconds
    end

    if (s.slash_time or 0) > 0.3 then
        s.follow = "cSwordDoubleSlashCharge"
    elseif (s.shield_time or 0) > wp.data.param.ButtonKeepTime_ChargeToShieldEnhance then
        s.follow = "cSwordEnhanceShiled"
    end
end

function driver.step(wp, p, s)
    if not s.name and s.class == "cAxeEnhanceAttack" then
        -- cAxeEnhanceAttack.doUpdate (0xd3d858c)
        local seq = p.hunter:call(API.motion):call(API.basic)
        if seq and seq:get_field("_ActionFlag1") then
            p.hunter:call(wp.api.status, power)
            guard_effect(wp, p)
        end

        return
    elseif s.name == "cBoostAction" then
        wp.reload(p, s)
        local _, _, flags = wp.tracks(p)
        s.branch = wp.fired(p, s, "ActionBTableTrg")

        if not s.axe then
            charge(wp, p, s, flags)
            return
        end

        local seq = p.hunter:call(API.motion):call(API.basic)
        s.guarding = seq and seq:get_field("_ActionFlag2")
        if s.guarding then
            p.hunter:call(wp.api.status, guarding)
            p.hunter:call(wp.api.status, guard_point)
            p.hunter:call(wp.api.status, ally)
            guard_effect(wp, p)
        end
    elseif s.name ~= "cBoostAxeActionGuardSuccess" then
        return
    end

    if wp.fired(p, s, "ActionTrg2") then
        p.handling:call(API.reactivate)
    end
end

local function axe(wp, p, s)
    if s.counter then
        return wp.begin(p, "cBoostAxeActionGuardSuccess")
    end

    local success = s.name == "cBoostAxeActionGuardSuccess"

    if wp.input(p, "ATTACK_00_01", "AXE_DISCHARGE_START") then
        if p.handling:call(wp.api.shield) then
            if success and not wp.parts.boost_row() then
                return wp.ask(p, "cAxeFinishDischargeSlash")
            end

            return wp.begin(p, "cBoostSuperDischargeSlash")
        end

        return success and wp.begin(p, "cAxeDischargeSlash2Start") or wp.ask(p, "cAxeDischargeStart")
    end

    if s.branch then
        local triangle, circle = core.keep(p, "KEEP_ATTACK_00"), core.keep(p, "KEEP_ATTACK_01")
        if circle and not triangle then
            return wp.ask(p, "cSwordEnhanceShiled")
        elseif triangle and not circle then
            return wp.charge(p)
        end
    end

    if success then
        local _, cancel = wp.tracks(p)
        if not wp.parts.open(p, cancel, "AXE_01_COMBO") and wp.input(p, "ATTACK_01_DELAY", "AXE_DISCHARGE_SLASH_2") then
            return wp.begin(p, "cAxeDischargeSlash2Start")
        end
    end
end

function driver.commands(wp, p, s)
    if s.name == "cBoostAxeActionGuardSuccess" or s.axe then
        return axe(wp, p, s)
    end

    if s.name ~= "cBoostAction" then
        return
    end

    if wp.input(p, "ATTACK_SP_00_01", "SWORD_SHIELD_ATTACK") or wp.input(p, "ATTACK_00_01", "SWORD_SHIELD_ATTACK") then
        return wp.ask(p, "cSwordShieldAttack")
    end

    if s.branch and core.keep(p, "KEEP_ATTACK_00") and not core.keep(p, "KEEP_ATTACK_01") then
        return wp.charge(p)
    end

    if s.follow then
        return wp.ask(p, s.follow)
    end

    if kit.phase_now(wp.tracks(p), p.frame) ~= "PHASE_2" then
        if wp.input(p, "ATTACK_00_DELAY", "SWORD_00_COMBO") then
            return wp.charge(p)
        end
    elseif wp.input(p, "ATTACK_00", "SWORD_00_COMBO") then
        return wp.ask(p, "cSwordSlash1")
    end

    if motions.over(p) and core.keep(p, "KEEP_ATTACK_01") then
        return wp.ask(p, "cSwordDoubleSlashCharge")
    end
end

local blocked = kit.set("cSwordMoveSlash", "cSwordEnergyCharge", "cSwordEnergyChargeFail", "cSwordDoubleSlashCharge")

function driver.redirect(wp, p, s, target)
    if s.name == "cBoostAxeActionGuardSuccess" or s.axe then
        if s.counter then
            return wp.begin(p, "cBoostAxeActionGuardSuccess")
        elseif target == "cAxeVSlash" then
            return wp.ask(p, "cAxeUSlash")
        elseif target == "cAxeDischargeStart" then
            if p.handling:call(wp.api.shield) then
                return wp.begin(p, "cBoostSuperDischargeSlash")
            elseif not s.axe then
                return wp.begin(p, "cAxeDischargeSlash2Start")
            end
        end
    elseif s.name == "cBoostAction" then
        if target == "cSwordSlash2" or target == "cSwordRoundSlash" then
            return wp.ask(p, "cSwordSlash1")
        end

        return blocked[target]
    end
end

function driver.install(wp)
    local handling = sdk.find_type_definition("app.cHunterWp09Handling")
    sdk.hook(handling:get_method(API.damage), function(args)
        local p = wp.player()
        local s = wp.state
        if p and wp.ready and s and s.guarding and core.same(p.handling, sdk.to_managed_object(args[2])) then
            local info = sdk.to_managed_object(args[3])
            if info and counter[info:get_field("_DamageType")] then
                s.counter = true
            end
        end
    end)
end

return driver
