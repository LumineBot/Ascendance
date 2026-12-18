local core = require("ascendance.core")
local fx = require("ascendance.fx")
local boost = require("ascendance.boost")
local effects = {}

local API = core.api {
    weapon = { "app.HunterCharacter", "get_Weapon()" },
    object = { "via.Component", "get_GameObject()" },
    motion = { "app.Weapon", "get_MotionComponent()" },
    supporter = { "app.HunterCharacter", "get_HunterMot()" },
    basic = { "app.HunterCharacter.cMotionSupporter", "get_BaseBasicMotionSeq()" },
    scale = { "app.motion_track.HunterBasic", "get_ActionValue1()" },
}

local function play(wp, p, name)
    local effect = wp.data.effects[name]
    local source = p.hunter:call(API.weapon)
    local object = source and source:call(API.object)
    if object then
        return fx.play {
            parent = object:call(core.API.object_transform),
            kind = "weapon",
            path = effect.path:gsub("^@", ""),
            joint = effect.joint,
            group = effect.group,
            filter_group = true,
            externs = effect.externs,
        }
    end
end

function effects.stop(wp)
    fx.stop(wp.stake_loop)
    wp.stake_loop, wp.stake_effect = nil, nil
end

local function heat(wp)
    return math.min(1, (wp.heat or 0) / wp.data.param.HeatPileMax)
end

function effects.charge(wp, p, rate)
    local name = rate and "CHARGE_RYUUGEKI" or "ADD_DRILL"
    if wp.stake_effect ~= name then
        effects.stop(wp)
    end

    if not fx.alive(wp.stake_loop) then
        wp.stake_effect = name
        wp.stake_loop = play(wp, p, name)
    end

    if rate then
        fx.set_value(wp.stake_loop, "ChargeRate", rate)
    else
        fx.set_value(wp.stake_loop, "HeatRate", heat(wp))
        fx.switch(wp.stake_loop, "IsBoost", boost.active)
    end
end

-- cRevolvingStakeEffectUpdater.setup (0x5f552b0). ActionTrg1 advances the phase.
local windup = { phase = 0, advance = true, scaled = true }
local spinning = { phase = 1 }
local spinning_scaled = { phase = 1, advance = true, scaled = true }
local shoot = { phase = 1, advance = true, shoot = true }

local actions = {
    cAimStab = windup,
    cAimStabMove = spinning_scaled,
    cAimDrillMove = spinning,
    cAimDrillMoveStop = spinning,
    cAimDrillFinish = shoot,
    cBoostAction = windup,
    cBoostActionFinishStop = spinning_scaled,
    cBoostActionFinishStab = spinning_scaled,
    cBoostActionFinishParry = spinning_scaled,
    cBoostActionFinishParryJumpStart = spinning,
    cBoostActionFinishParryJump = spinning,
    cBoostActionFinishParryJumpAttack = spinning,
    cRevolvingSteakStart = { phase = 0, advance = true },
    cRevolvingSteakShoot = spinning,
    cRevolvingSteakEnd = shoot,
    cRevolvingSteakFullReloadAttack = {
        phase = 0, advance = true, scaled = true, shoot = true, effect = "ADD_BOOST_FULLRELOAD_DRILL",
    },
    cGuardReloadAttack = {
        phase = 0, advance = true, scaled = true, shoot = true, effect = "ADD_BOOST_GUARD_RELOAD_ATTACK_DRILL",
    },
}

function effects.enter(wp, s)
    local name = s.name or s.class
    local row = actions[name]

    if s.name == "cPileShoot" then
        row = shoot
    elseif name == "cRevolvingSteakStart" and s.motion == 63 then
        row = spinning
    elseif name == "cAimDrillHit" and wp.drill then
        s.drill = wp.drill
        return
    end

    if row then
        local previous = wp.drill

        s.drill = {
            row = row, phase = row.phase, scale = 0,
            name = previous and previous.name, handle = previous and previous.handle,
        }

        wp.drill = s.drill
    end
end

local function retracting(p)
    local weapon = p.hunter:call(API.weapon)
    local motion = weapon and weapon:call(API.motion)
    local layer = motion and motion:call(core.API.layer, 0)
    return layer and layer:call(core.API.layer_motion) < 4 and layer:call(core.API.layer_bank) & 0xffffffff ~= 0xffffffff
end

local function stop_drill(wp)
    fx.stop(wp.drill.handle)
    wp.drill = nil
end

-- cRevolvingStakeEffectUpdater.doUpdate (0xc72f00).
function effects.update(wp, p, s)
    local d = wp.drill
    if not d then
        return
    end

    if s.drill == d then
        if s.name == "cBoostActionFinishParryJumpAttack" and p.motion_id == 18 and d.row == spinning then
            d.row = spinning_scaled
        end

        if d.row.advance and wp.fired(p, s, "ActionTrg1") then
            d.phase = d.phase + 1
            if d.phase == 2 and d.row.shoot then
                d.phase = 3
            end
        end

        if d.row.scaled then
            local seq = p.hunter:call(API.supporter):call(API.basic)
            d.scale = seq and seq:call(API.scale) or 1
        else
            d.scale = 1
        end
    elseif d.phase == 0 or d.scale <= 0.25 then
        return stop_drill(wp)
    else
        d.phase = 2
    end

    if d.phase == 0 or d.phase >= 3 then
        fx.stop(d.handle)
        d.handle, d.name = nil, nil

        if d.phase >= 3 then
            wp.drill = nil
        end

        return
    end

    if d.phase == 2 then
        d.timer = math.max(0, (d.timer or 0.75) - p.seconds)
        if s.drill ~= d and (d.timer == 0 or retracting(p)) then
            d.scale = math.max(0.25, d.scale - 9 * p.seconds)
        end
    end

    local name = d.row.effect or (d.phase == 1 and "ADD_BOOST_ACTION_DRILL" or "ADD_BOOST_ACTION_DRILL_FINISH")
    if d.name ~= name then
        fx.stop(d.handle)
        d.name, d.handle = name, nil
    end

    if not fx.alive(d.handle) then
        d.handle = play(wp, p, name)
    end

    fx.scale(d.handle, d.scale)

    if name == "ADD_BOOST_ACTION_DRILL" then
        fx.set_value(d.handle, "HeatRate", heat(wp))
    end
end

function effects.reset(wp)
    effects.stop(wp)

    if wp.drill then
        stop_drill(wp)
    end
end

return effects
