local weather = {}

local OUT, FADE_IN, FADE_OUT, IN = 0, 1, 2, 3
local ZONE = 140
local SOUND_ZONE = ZONE + 50
local DELAY, DEATH_FADE = 30, 8

local function within(a, b, radius)
    local x, y, z = a.x - b.x, a.y - b.y, a.z - b.z
    return x * x + y * y + z * z < radius * radius
end

function weather.inZone(dragon, position)
    return within(dragon, position, ZONE)
end

-- Use the value sampled by cTransitionRate.reset for via.Range(4, 0.5).
function weather.new(duration)
    assert(duration >= 4 and duration <= 4.5)

    return {
        active = true,
        mode = OUT,
        duration = duration,
        elapsed = 0,
        speed = 1,
        rate = 0,
        sinceDeath = 0,
        triggered = false,
        near = false,
        timer = 0,
    }
end

local function transition(w, dt)
    w.elapsed = math.max(0, math.min(w.duration, w.elapsed + dt * w.speed))
    local t = w.elapsed / w.duration
    w.rate = t > 0.001 and (3 - 2 * t) * t * t or t
end

-- cElderDragonWeatherController 0x133d590, cElderDragonWeather_FixedTime 0xb32db0.
function weather.update(w, camera, dragon, dt, dead, sceneFade, sample)
    if not w.active then
        return
    end

    if dead then
        w.sinceDeath = w.sinceDeath + dt
        if w.rate <= 0 or w.sinceDeath >= DELAY + DEATH_FADE + 2 then
            w.active, w.mode, w.rate = false, OUT, 0
            return
        end

        if w.sinceDeath >= DELAY and w.mode ~= FADE_OUT then
            w.mode = FADE_OUT
            w.speed = math.max(0.001, w.duration / DEATH_FADE)
        end
    end

    w.inZone = weather.inZone(dragon, camera)

    -- updateWeatherCore 0x5bff16, during a visible scene transition.
    if sceneFade then
        if w.inZone and w.rate < 1 then
            w.elapsed, w.rate = w.duration, 1
        elseif not w.inZone and w.rate > 0 then
            w.mode, w.elapsed, w.rate, w.speed = OUT, 0, 0, 1
            w.duration = sample()
        end
    end

    if w.mode == OUT then
        if w.inZone then
            w.mode = FADE_IN
        end
    elseif w.mode == IN then
        if not w.inZone then
            w.mode = FADE_OUT
        end
    elseif w.mode == FADE_IN then
        transition(w, dt)

        if w.rate >= 1 then
            w.mode = IN
        end
    else
        transition(w, -dt)

        if w.rate <= 0 then
            w.mode, w.speed = OUT, 1
        end
    end
end

-- ElderDragonWeatherEffect.update 0x5d254b and 0x5d25bf.
function weather.effects(w)
    if not w.active then
        return
    end

    local camera = w.inZone and w.rate >= 0.001 and 50 or nil
    return camera, 49, w.rate
end

-- SoundElderDragon 0x7e7ce0 and 0x7e7e10.
function weather.sound(w, player, dragon, dt, dead)
    local trigger
    local enabled = w.rate >= 0.5
    if w.triggered ~= enabled then
        w.triggered = enabled
        trigger = enabled and 2464041410 or 1566293207
    end

    if w.timer > 0 then
        w.timer = w.timer - dt
        if w.timer > 0 then
            return trigger
        end
    end

    local near = false

    if not dead or enabled then
        if not player then
            return trigger
        end

        near = within(player, dragon, SOUND_ZONE)
    end

    if near == w.near then
        return trigger
    end

    w.near, w.timer = near, 0.5
    return trigger, 1716823845, near and 3553349781 or 438105790
end

function weather.destroy(w)
    w.active, w.mode, w.rate = false, OUT, 0

    if w.near then
        w.near = false
        return 1716823845, 438105790
    end
end

return weather
