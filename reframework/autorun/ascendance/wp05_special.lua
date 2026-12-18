local core = require("ascendance.core")
local special = {}

local API = core.api {
    check = { "app.Wp05Def.cMusic", "updateIsPlayableMusic(ace.cFixedRingBuffer`1<app.Wp05Def.TONE_TYPE>)" },
    play = { "app.cHunterWp05Handling", "playSpMusic()" },
    exit = { "app.Wp05Action.cSpParrySoundAttack", "doExit()" },
    reset = { "app.cHunterWp05Handling", "resetForInit(System.Boolean)" },
}

local parry = core.enum("app.Wp05Def.WP05_MUSIC_SKILL_TYPE", "SP_PARRY_SOUND_ATTACK")
local empty = core.enum("app.Wp05Def.WP05_MUSIC_SKILL_TYPE", "INVALID")
local spare = {}

function special.count(p)
    local h = p.handling
    local skill = h:get_field("_SpMusicStockBuff")
    if skill == empty then
        return 0
    end

    return skill == parry and spare[h:get_address()] and 2 or 1
end

-- playTone (0xeb1f02) gives Offset Melody two uses. The HUD previews notes on a separate buffer.
local function stock(h, song)
    if song:get_field("_IsPlayable") then
        spare[h:get_address()] = song:get_field("_MusicSkillID") == parry or nil
    end
end

local function before_use(wp, receiver, exit)
    local p = wp.player()
    if not p or not spare[p.handling:get_address()] then
        return
    end

    local h = p.handling
    local owner = exit and wp.action(p, "cSpParrySoundAttack") or h
    if core.same(owner, receiver) and h:get_field("_SpMusicStockBuff") == parry then
        local state = thread.get_hook_storage()
        state.horn = h
        state.row = h:get_field("_SpMusicStockBuff_MusicDataIdBuff")
    end
end

-- playSpMusic (0x8dd0247) and a dodge out of the wind-up (0xde58170) each spend one use.
local function after_use(state)
    local h = state.horn
    if h and h:get_field("_SpMusicStockBuff") == empty then
        h:set_field("_SpMusicStockBuff_MusicDataIdBuff", state.row)
        h:set_field("_SpMusicStockBuff", parry)
        spare[h:get_address()] = nil
    end
end

function special.install(wp)
    local handling = sdk.find_type_definition("app.cHunterWp05Handling")
    local song = sdk.find_type_definition("app.Wp05Def.cMusic")
    local attack = sdk.find_type_definition("app.Wp05Action.cSpParrySoundAttack")

    sdk.hook(song:get_method(API.check), function(args)
        local p = wp.player()
        if p and core.same(p.handling:get_field("_ToneBuffer"), sdk.to_managed_object(args[3])) then
            local current = sdk.to_managed_object(args[2])
            if current:get_field("_IsSp") then
                local state = thread.get_hook_storage()
                state.horn, state.song = p.handling, current
            end
        end
    end, function(result)

        local state = thread.get_hook_storage()
        if state.song then
            core.guard("Special melody stock", stock, state.horn, state.song)
        end

        return result
    end)

    local function consumed(result)
        core.guard("Special melody use", after_use, thread.get_hook_storage())
        return result
    end

    sdk.hook(handling:get_method(API.play), function(args)
        core.guard("Special performance", before_use, wp, sdk.to_managed_object(args[2]), false)
    end, consumed)

    sdk.hook(attack:get_method(API.exit), function(args)
        core.guard("Offset Melody", before_use, wp, sdk.to_managed_object(args[2]), true)
    end, consumed)

    sdk.hook(handling:get_method(API.reset), function(args)
        spare[sdk.to_int64(args[2])] = nil
    end)
end

function special.reset()
    if not core.cfg.enabled then
        spare = {}
    end
end

return special
