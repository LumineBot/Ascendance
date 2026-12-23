local core = require("ascendance.core")
local motions = {}

local API = core.api {
    blend_rate = { "via.motion.TreeLayer", "set_BlendRate(System.Single)" },
    blend_mode = { "via.motion.TreeLayer", "set_BlendMode(via.motion.BlendMode)" },
    hunter_motion = { "app.HunterCharacter", "get_HunterMot()" },
    set_motion = { "ace.cCharacterMotionSupporter", "setMotion(System.UInt32, System.Int32)" },
    set_motion_ex = { "ace.cCharacterMotionSupporter",
        "setMotionEx(System.UInt32, ace.MOTION_SET_DETAIL, System.Int32)" },
    motion_extend = { "ace.cCharacterMotionSupporter", "getMotionExtendFromMotionSetID(System.UInt32)" },
    customizer = { "app.HunterCharacter", "get_SubMotionWatcherCustomizer()" },
    activate = { "app.HunterCharacter",
        "activateMiniComponent_AfterAction(app.HunterDef.MINI_COMPONENT_AFTER_ACTION)" },
    watch_layers = { "app.mcSubMotionWatcher", "get_LayerNum()" },
    watch_begin = { "app.mcSubMotionWatcher", "preStartWatchingSubMotion(System.Int32, via.motion.BlendMode)" },
    watch_start = { "app.mcSubMotionWatcher",
        "startWatchingSubMotion(System.Int32, app.mcSubMotionWatcher.cRegisterInfo)" },
    watch_finish = { "app.mcSubMotionWatcher", "finishSubMotion(System.Int32)" },
    custom_change = { "app.cHunterSubMotionWatcherCustomizer",
        "checkBlendModeChanged(System.Int32, app.cHunterSubMotionWatcherCustomizer.cRegisterInfo)" },
    custom_layer = { "app.cHunterSubMotionWatcherCustomizer", "convertMotionLayerIndex(System.Int32)" },
    custom_start = { "app.cHunterSubMotionWatcherCustomizer",
        "startWatchingCustom(System.Int32, app.cHunterSubMotionWatcherCustomizer.cRegisterInfo)" },
    custom_external = { "app.cHunterSubMotionWatcherCustomizer", "setExternalBlendRate(System.Int32, System.Single)" },
    rates_new = { "app.HUNTER_MOVING_BLEND_RATE", ".ctor(System.Single)" },
    sub_over = { "app.HunterCharacter.cMotionSupporter", "isMotionEnd_HunterSub(System.Int32)" },
    motion_over = { "app.HunterCharacter.cMotionSupporter", "isMotionEnd(System.Int32)" },
    set_frame = { "via.motion.TreeLayer", "set_Frame(System.Single)" },
    link_element = { "ace.cCharacterMotionSupporter",
        "findMotionConnectLinkElement(System.UInt32, System.UInt32, System.Single)" },
    connect_data = { "ace.cCharacterMotionSupporter", "findMotionConnectData(System.UInt32)" },
    change_param = { "ace.cCharacterMotionSupporter",
        "findChangeParamElement(ace.user_data.MotionConnect.cOneMotionData, System.UInt32, System.Single)" },
    connect = { "ace.cCharacterMotionSupporter", "get__MotionConnectSupporter()" },
    link_motion = { "ace.cMotionConnectSupporter",
        "convertMotionSetID(ace.user_data.MotionConnect.cLinkMotionElement.cLinkMotion)" },
    link_list = { "ace.user_data.MotionConnect.cLinkMotionElement", "get_LinkMotionList()" },
    link_first = { "System.Collections.Generic.List`1<ace.user_data.MotionConnect.cLinkMotionElement.cLinkMotion>",
        "get_Item(System.Int32)" },
    link_start = { "ace.user_data.MotionConnect.cLinkMotionElement.cLinkMotion", "get_StartFrame()" },
    layer_info = { "ace.cMotionLayerCoordinator`1<ace.cMotionConnectSupporter.cLayerInfo>", "get_Item(System.Int32)" },
    change_start = { "ace.user_data.MotionConnect.cChangeParamElement", "get_StartFrame()" },
    change_frames = { "ace.user_data.MotionConnect.cChangeParamElement", "get_InterpolationFrame()" },
    change_mode = { "ace.user_data.MotionConnect.cChangeParamElement", "get_InterpolationMode()" },
    change_curve = { "ace.user_data.MotionConnect.cChangeParamElement", "get_InterpolationCurve()" },
}

-- Sub layer motions start the way the game starts them (startLinkedMotion_HunterSubActionCore), but by motion id. Set
-- any other way, they freeze. NO_GROUP: the blend customizer skips the layer and does not put a group's motion back.
local NO_GROUP = 0xFFFFFFFF
local SUB_MOTION = core.enum("app.HunterDef.MINI_COMPONENT_AFTER_ACTION", "SUB_MOTION")

-- same mapping as mcSubMotionWatcher.convertMotionLayerIndex
local function layer_index(sub, add)
    return sub + (add and 8 or 3)
end

local function sub_parts(p)
    if not (API.hunter_motion and API.customizer) then
        return nil
    end

    local ok, watcher = pcall(function() return p.hunter:get_field("_MiniComponents"):get_field("_SubMotion") end)
    if not ok or not watcher then
        return nil
    end

    return watcher, p.hunter:call(API.hunter_motion), p.hunter:call(API.customizer)
end

function motions.sub_layer(p, sub, add)
    return p.motion:call(core.API.layer, layer_index(sub, add))
end

-- An ace.MOTION_SET_DETAIL from a motion's connect data; without it the game cuts straight to the motion. Layout: four
-- Nullables (start frame, interpolation frames, mode, curve), each a flag with its value 4 bytes later.
local DETAIL = sdk.find_type_definition("ace.MOTION_SET_DETAIL")

local function motion_detail(c, start)
    local detail = ValueType.new(DETAIL)
    detail:write_byte(0x0, 1)
    detail:write_dword(0x4, string.unpack("<I4", string.pack("<f", start or c.start)))

    for i, value in ipairs({ c.frames, c.mode, c.curve }) do
        detail:write_byte(i * 8, 1)
        detail:write_dword(i * 8 + 4, value)
    end

    return detail
end

function motions.connected(supporter, id, change, layer, start)
    supporter:call(API.set_motion_ex, id, motion_detail(change, start), layer or 0)
end

function motions.set(p, id, start, cut)
    local supporter = API.hunter_motion and API.set_motion and p.hunter:call(API.hunter_motion)
    if not supporter then
        return
    end

    if not start or not API.set_motion_ex or not DETAIL then
        supporter:call(API.set_motion, id, 0)
        return
    end

    local detail = ValueType.new(DETAIL)
    detail:write_byte(0x0, 1)
    detail:write_dword(0x4, string.unpack("<I4", string.pack("<f", start)))

    if cut then -- InterpolationMode None
        detail:write_byte(0x10, 1)
        detail:write_dword(0x14, 0)
    end

    supporter:call(API.set_motion_ex, id, detail, 0)
end

-- The check the game's own actions make: the base layer's motion has reached its _MotionEnd key or its last frame.
function motions.over(p)
    return p.hunter:call(API.hunter_motion):call(API.motion_over, 0) == true
end

-- Keep the last frame through the action update (cBoostOnOff.doUpdate 0x69a899c, cActionEndToRequestAction
-- 0x13105f0). Rewind half a tick to prevent cIdle.doUpdate (base game 0x9f2b4e8) from ending it early.
function motions.hold_last_frame(p, seconds)
    local frame = p.layer:call(core.API.layer_frame)
    local back = math.min(frame, (seconds or 0) * 30)
    if not API.set_frame or back <= 0 then
        return false
    end

    p.layer:call(API.set_frame, frame - back)

    if motions.over(p) then
        p.layer:call(API.set_frame, frame)
        return false
    end

    return true
end

local function link_state(supporter)
    local work = supporter:call(API.connect):get_field("_LayerCoordinator"):call(API.layer_info, 0)
        :get_field("<LinkCtrlWork>k__BackingField")
    return work:get_type_definition():is_a("ace.cMotionConnectSupporter.cLinkControlWork") and work
end

function motions.linking(p)
    return link_state(p.hunter:call(API.hunter_motion)):get_field("_LinkElement") ~= nil
end

-- The same as set_motion after `from` = { id, frame }, with the link motion and the blend the beta's connect data has from
-- there. For an action whose doEnter has just set a motion of its own, which nobody has seen yet.
function motions.set_after(p, id, from)
    local supporter = p.hunter:call(API.hunter_motion)
    local link = supporter:call(API.link_element, id, from.id, from.frame)
    local step = link and link:call(API.link_list):call(API.link_first, 0)
    local first = step and supporter:call(API.connect):call(API.link_motion, step) or id

    local one = supporter:call(API.connect_data, first)
    local change = one and supporter:call(API.change_param, one, from.id, from.frame)
    local detail

    if change then
        local start = step and step:call(API.link_start) or -1

        detail = motion_detail({
            start = start >= 0 and start or change:call(API.change_start),
            frames = change:call(API.change_frames),
            mode = change:call(API.change_mode),
            curve = change:call(API.change_curve),
        })
    else
        detail = ValueType.new(DETAIL)
    end

    supporter:call(API.set_motion_ex, first, detail, 0)

    if step then -- what startLinkedMotion notes (base game 0x809bab0); the game goes on to `id` when the link is over
        local work = link_state(supporter)
        work:set_field("_FromMotionSetID", from.id)
        work:set_field("_TargetMotionSetID", id)
        work:set_field("_CurrentIndex", 0)
        work:set_field("_LinkElement", link)
    end
end

-- observe ends the layer on action change. special sets the blend during idle variations.
function motions.set_sub(p, sub, bank, motion, o)
    if not (core.API.layer and API.blend_mode and API.blend_rate and API.set_motion and API.watch_layers
        and API.watch_begin and API.watch_start and API.watch_finish and API.custom_start and API.custom_change
        and API.custom_layer and API.activate and API.rates_new and SUB_MOTION) then
        return false
    end

    local watcher, supporter, customizer = sub_parts(p)
    local layer = watcher and sub < watcher:call(API.watch_layers) and motions.sub_layer(p, sub, o.add)
    if not layer or not supporter or not customizer then
        return false
    end

    local mode, id = o.add and 1 or 0, bank << 12 | motion -- motion set id, same as ace.MotionUtil
    local c = o.connect or {}

    local made, info, custom = pcall(function()
        local linked = sdk.create_managed_array("System.UInt32", 1):add_ref()
        linked:write_dword(0x20, id) -- its only element
        local info = sdk.create_instance("app.mcSubMotionWatcher.cRegisterInfo"):add_ref()
        local group = NO_GROUP

        if o.gesture and API.motion_extend and (c.fade_out or 0) > 0 then
            -- updateLayer matches the full group id for fades, or UInt64 -1 without a group (0x8213ff5, 0x8214468).
            local extend = supporter:call(API.motion_extend, id)
            group = extend and extend:get_field("_MotionGroupSetID") or -1
        end

        for field, value in pairs({
            _MotionGroupSetID = group,
            _LinkMotionSetIDList = linked,
            _BaseBlendRate = 1.0,
            _FadeOutFrame = c.fade_out or 0,
            _FadeInFrame = c.fade_in or 0,
            _ToEmptyFrame = c.to_empty or 10,
            _OverwriteDir = -1,
        }) do

            info:set_field(field, value)
        end

        local blend_rates = sdk.create_instance("app.HUNTER_MOVING_BLEND_RATE"):add_ref()
        blend_rates:call(API.rates_new, o.moving)
        local custom = sdk.create_instance("app.cHunterSubMotionWatcherCustomizer.cRegisterInfo"):add_ref()

        for field, value in pairs({
            BlendRate = 1.0,
            BlendRateMoveSpeed = o.speed,
            MovingBlendRate = blend_rates,
            NormalMotionGroupSetID = NO_GROUP,
            ObserveActionChange = o.observe == true,
            BlendZeroStartWhenMotionEmpty = o.zero_start ~= false,
            UseForcedStartBlendRate = o.forced == true,
            OverwriteForcedStartBlendRate = 1.0,
            MotEndNotToEmpty = false,
            OverwriteDir = -1,
            BlendMode = mode,
        }) do

            custom:set_field(field, value)
        end

        if o.special then -- SpecialIdleBlendRate, a Nullable
            custom:write_byte(0x30, 1)
            custom:write_float(0x34, o.special)
        end

        return info, custom
    end)

    if not made then
        core.fail("sub motion", info)
        return false
    end

    local started, err = pcall(function()
        layer:call(API.blend_mode, mode)
        layer:call(API.blend_rate, 1.0)
        watcher:call(API.watch_begin, sub, mode)

        if c.frames and API.set_motion_ex and DETAIL then
            supporter:call(API.set_motion_ex, id, motion_detail(c, o.start), layer_index(sub, o.add))
        else
            supporter:call(API.set_motion, id, layer_index(sub, o.add))
        end

        -- The two blend modes share a watcher slot (startLinkedMotion_HunterSubActionCore, beta 0xb22d08).
        if customizer:call(API.custom_change, sub, custom) then
            watcher:call(API.watch_finish, sub)
        end

        p.hunter:call(API.activate, SUB_MOTION)
        watcher:call(API.watch_start, sub, info)

        -- Without a group the watcher cannot read the loop flag (base game 0x8213bc1).
        if o.loop then
            watcher:get_field("_Layers"):get_element(sub):set_field("<IsLoopMotion>k__BackingField", true)
        end

        customizer:call(API.custom_start, sub, custom)
    end)

    if not started then -- a motion left on the layer with nothing running it freezes that part of the body
        core.fail("sub motion", err)
        pcall(layer.call, layer, API.blend_rate, 0.0)
        return false
    end

    return true
end

local function watched_layer(p, sub, add)
    local watcher, supporter, customizer = sub_parts(p)
    if watcher and customizer and API.watch_layers and sub < watcher:call(API.watch_layers)
        and API.custom_layer and customizer:call(API.custom_layer, sub) == layer_index(sub, add) then
        return motions.sub_layer(p, sub, add), watcher, supporter
    end
end

-- Call it three frames after sub_motion. Sets the motion directly if the layer did not take it.
function motions.sub_ensure(p, sub, bank, motion, add)
    local layer, _, supporter = watched_layer(p, sub, add)
    if layer and supporter and not (layer:call(core.API.layer_bank) == bank and layer:call(core.API.layer_motion) == motion) then
        supporter:call(API.set_motion, bank << 12 | motion, layer_index(sub, add))
    end
end

function motions.sub_over(p, sub, bank, motion)
    local layer = motions.sub_layer(p, sub)
    return layer and layer:call(core.API.layer_bank) == bank and layer:call(core.API.layer_motion) == motion
        and p.hunter:call(API.hunter_motion):call(API.sub_over, sub) == true
end

-- Ends the motion early with its registered blend to empty.
function motions.sub_end(p, sub, bank, motion, add)
    local layer, watcher = watched_layer(p, sub, add)
    if layer and API.watch_finish and layer:call(core.API.layer_bank) == bank and layer:call(core.API.layer_motion) == motion then
        watcher:call(API.watch_finish, sub)
    end
end

-- Scales a running sub layer (the customizer's external blend rate). The game resets it on the next start.
function motions.sub_rate(p, sub, rate)
    local _, _, customizer = sub_parts(p)
    if customizer and API.custom_external then
        customizer:call(API.custom_external, sub, rate)
    end
end

return motions
