local core = require("ascendance.core")
local music = {}

local API = core.api {
    skill = { "app.Wp05Def.cMusic", "get_MusicSkillID()" },
    align = { "app.cHunterWp05Handling", "changeMusicStockAlignment(app.Wp05Def.MUSIC_STOCK_TYPE)" },
    play = { "app.cHunterWp05Handling", "beginMusicSkillForOwner(app.Wp05Def.WP05_MUSIC_SKILL_TYPE, app.Wp05Def.MULTI_MUSIC_LEVEL, System.Boolean)" },
    songs = { "app.cHunterSkill", "get_Wp05MusicSkill()" },
    level = { "app.cHunterSkill", "getSkillLevel(app.HunterDef.Skill, System.Boolean, System.Boolean)" },
    data = { "app.Wp05Def", "Data(app.Wp05Def.WP05_MUSIC_SKILL_TYPE)" },
    param = { "app.cWp05MusicSkill", "getMusicParamData(app.Wp05Def.WP05_MUSIC_SKILL_TYPE_Fixed)" },
    echo = { "app.cHunterWp05Handling", "beginHibikiCreateDamageShell(System.Boolean)" },
    size = { "ace.cFixedRingBuffer`1<app.Wp05Def.WP05_MUSIC_SKILL_TYPE>", "get_Size()" },
    remove = { "ace.cFixedRingBuffer`1<app.Wp05Def.WP05_MUSIC_SKILL_TYPE>", "popFront()" },
    pop_id = { "ace.cFixedRingBuffer`1<System.UInt32>", "popFront()" },
    hud = { "app.GUIManager", "get_GUI020030Accessor()" },
    show = { "app.GUI020030Accessor", "requestPushMusicStock(app.Wp05Def.WP05_MUSIC_SKILL_TYPE)" },
}

local wave = core.enum("app.Wp05Def.WP05_MUSIC_SKILL_TYPE", "HIGH_FREQ")
local top = core.enum("app.Wp05Def.MUSIC_STOCK_TYPE", "TOP")
local medium = core.enum("app.Wp05Def.MULTI_MUSIC_LEVEL", "M")
local extend = core.enum("app.Wp05Def.WP05_MUSIC_SKILL_TYPE", "ALL_MUSIC_SKILL_EXTENSION")
local maestro = core.enum("app.HunterDef.Skill", "HunterSkill_034")
local mastery = { "Master_1", "Master_2" }

-- cFixedRingBuffer<T>.pushFront (base 0x7dbd2f0) takes a pointer even for four-byte values.
local function push(ring, value)
    local buffer = ring:get_field("_Buffer")
    local capacity, size = buffer:get_size(), ring:get_field("_Size")
    local first = (ring:get_field("_Top") - 1) % capacity
    buffer:write_dword(0x20 + 4 * first, value)
    ring:set_field("_Top", first)

    if size == capacity then
        ring:set_field("_Bottom", first)
    else
        ring:set_field("_Size", size + 1)
    end
end

function music.stocked(p)
    return p.handling:get_field("_MusicStockBuff"):call(API.size) > 0
end

-- Echoing Blow sets the overlap flag on the first play (beginMusicSkill 0x5d14697, 0x5d1489b).
local function play_song(p, skill)
    local timed = skill > 0 and skill ~= extend and (0x800000000007c & (1 << skill)) == 0
    local skills = timed and p.hunter:call(core.API.skill)
    local songs = skills and skills:call(API.songs)
    local timer = songs and songs:get_field("_SkillTimer")
    local offset = 0x20 + 4 * skill
    local old = timer and skill < timer:get_size() and timer:read_float(offset)

    p.handling:call(API.play, skill, medium, true)

    if not old then
        return
    end

    local current = timer:read_float(offset)
    if current <= 0 or current == old then
        return
    end

    local row = sdk.find_type_definition("app.Wp05Def"):get_method(API.data):call(nil, skill)
    local param = row and songs:call(API.param, row:get_field("_MusicSkillType"):get_field("_Value"))
    if not param then
        return
    end

    local level = skills:call(API.level, maestro, true, true)
    local suffix = mastery[level] or ""
    local time = param:get_field("_Time" .. suffix)
    local extra = param:get_field("_WTime" .. suffix)
    local cap = time + extra
    if time > 0 and old <= cap then
        timer:write_float(offset, extra > 0 and math.min(time + old + extra, cap) or cap)
        songs:get_field("_SkillMaxTimer"):write_float(offset, cap)
        songs:get_field("_SkillOverlap"):write_byte(0x20 + skill, 1)
    end
end

-- cHunterWp05Handling.playMusicBoost (0x5fade90).
function music.play(p, s)
    if s.checked then
        return
    end

    s.checked = true

    if not s.released or not music.stocked(p) then
        return
    end

    local h = p.handling
    h:call(API.align, h:get_field("_FirstPlayMusicStock"))
    h:set_field("_FirstPlayMusicStock", top)
    local stock = h:get_field("_MusicStockBuff")
    local ids = h:get_field("_MusicStockBuff_MusicDataIdBuff")
    local last = h:get_field("_LastPlayedMusic")
    local buffer = stock:get_field("_Buffer")
    local waves = 0

    for i = 0, stock:call(API.size) - 1 do
        local skill = buffer:read_dword(0x20 + 4 * stock:get_field("_Top"))
        if skill == wave then
            waves = waves + 1
        else
            play_song(p, skill)
        end

        last:write_dword(0x20 + 4 * i, skill)
        stock:call(API.remove)
        ids:call(API.pop_id)
    end

    if waves > 0 then
        h:call(API.play, wave, waves - 1, false)
    end

    h:call(API.echo, false)
end

-- pushMusicDirect00 / pushMusicDirect01 (0x5f1cc20).
function music.stock_wave(p)
    local h = p.handling
    local songs = h:get_field("_MusicDatas")
    local row, count = 0, 2

    for i = 0, songs:get_size() - 1 do
        if songs:get_element(i):call(API.skill) == wave then
            row, count = i, 1
            break
        end
    end

    local gui = sdk.get_managed_singleton("app.GUIManager")
    local hud = gui and gui:call(API.hud)

    for _ = 1, count do
        push(h:get_field("_MusicStockBuff"), wave)
        push(h:get_field("_MusicStockBuff_MusicDataIdBuff"), row)

        if hud then
            hud:call(API.show, wave)
        end
    end

    h:set_field("_IsStockMusic", true)
end

return music
