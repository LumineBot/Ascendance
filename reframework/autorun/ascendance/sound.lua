local core = require("ascendance.core")
local hud = require("ascendance.data.common").hud

local sound = { checked = nil }
local _, gauge = next(hud and hud.sounds or {})

local API = core.api {
    object = { "app.CharacterBase", "get_GameObject()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    lists = { "soundlib.SoundContainer", "get_AllTriggerInfoListData()" },
    triggers = { "soundlib.SoundTriggerInfoListData", "get_TriggerInfoList()" },
    id = { "soundlib.SoundTriggerInfo", "get_TriggerId()" },
    play = { "soundlib.SoundContainer", "trigger(soundlib.SoundTriggerInfo)" },
    contains = { "System.Collections.Generic.Dictionary`2<System.UInt32,soundlib.SoundManager.RequestInfo>", "ContainsKey(System.UInt32)" },
    request = { "System.Collections.Generic.Dictionary`2<System.UInt32,soundlib.SoundManager.RequestInfo>", "get_Item(System.UInt32)" },
    emitter = { "soundlib.SoundManager.RequestInfo", "get_GameObjId()" },
    ended = { "soundlib.SoundManager.RequestInfo", "get_PlayEnded()" },
    load = { "soundlib.SoundContainer", "dynamicLoadContainerList(soundlib.SoundContainableUserData)" },
    call = { "app.HunterCharacter", "callSoundTrigger(System.UInt32)" },
    call_at = { "soundlib.SoundContainer", "trigger(System.UInt32, via.vec3, via.GameObject, System.UInt32, "
        .. "via.simplewwise.CallbackType, System.Action`1<soundlib.SoundManager.RequestInfo>, "
        .. "System.Action`1<soundlib.SoundManager.RequestInfo>, System.Action`1<soundlib.SoundManager.RequestInfo>, "
        .. "System.Action`1<soundlib.SoundManager.RequestInfo>)" },
    banks = { "soundlib.SoundContainer", "get_BankResourceList()" },
    bank_path = { "via.simplewwise.BankResourceHolder", "get_ResourcePath()" },
    junction = { "soundlib.SoundContainer",
        "junctionTrigger(System.UInt32, via.GameObject, via.GameObject, System.UInt32, System.Boolean)" },
    parameters = { "soundlib.SoundSubManager`1<soundlib.SoundGameParameterManager>", "get_Instance()" },
    set_parameter = { "soundlib.SoundGameParameterManager",
        "setRtpcValue(System.UInt64, System.UInt32, System.Single, System.Boolean, System.Single, System.Boolean)" },
}

local CURVES = core.api {
    controller = { "app.SoundActionSequenceBase`1<app.SoundUserCurveController>", "get_BaseActionUserCurveController()" },
    init = { "app.snd_user_data.UserCurveResourceInfo", ".ctor()" },
    clear = { "app.SoundUserCurveController", "clearCurrentData()" },
    set = { "app.SoundUserCurveController", "setUserCurve(app.snd_user_data.UserCurveResourceInfo)" },
    set_end = { "app.SoundUserCurveController", "setUserCurve(via.timeline.UserCurveResourceHolder)" },
}

local PARAMETERS = "soundlib.SoundSubManager`1<soundlib.SoundGameParameterManager>"
local requests = sdk.find_type_definition("soundlib.SoundManager"):get_field("_RequestInfoDict")

-- Sets a global sound parameter for a while, then back to its default. The beta has SoundApplyRtpcByTriggerParam
-- for this, the base game does not.
local timed = {}

local function parameter(id, value)
    if not API.parameters or not API.set_parameter then
        return false
    end

    local manager = sdk.find_type_definition(PARAMETERS):get_method(API.parameters):call(nil)
    if not manager then
        return false
    end

    manager:call(API.set_parameter, 0, id, value, true, 0.0, false)
    return true
end

function sound.parameter(id, value, seconds, after)
    if parameter(id, value) then
        timed[id] = { ends = os.clock() + seconds, after = after }
    end
end

local function item(list, index)
    return list and index >= 0 and index < list:get_size() and list:get_element(index) or nil
end

local PAIR = "app.snd_user_data.ActionUserCurvePair"
local CONDITION = "app.snd_user_data.SoundActionUserCurveCondition"

-- The conditions of an action's row, `category` and `index` as in its ACTION_ID.
local function conditions_of(lists, category, index)
    local pair = item(item(lists, category), index)
    return pair and pair:get_type_definition():is_a(PAIR) and pair:get_field("_UserCurveConditionList") or nil
end

local function infos_of(condition)
    return condition and condition:get_type_definition():is_a(CONDITION) and condition:get_field("_UserCurveInfoList")
        or nil
end

local function curve_lists(hunter)
    local object = API.object and API.component and hunter:call(API.object)
    local sequence = object and object:call(API.component, sdk.typeof("app.SoundActionSequence"))
    local controller = sequence and sequence:call(CURVES.controller)
    local lists = controller and sequence:get_field("_BaseActionUserCurvePairList")
    return sequence, controller, lists
end

-- The curves of a base game action from the loaded lists: { own = { resource infos }, ending = { holders } }.
local function row(lists, id)
    local conditions = id and conditions_of(lists, id:get_field("_Category"), id:get_field("_Index"))
    local out = { own = {}, ending = {} }

    for c = 0, conditions and conditions:get_size() - 1 or -1 do
        local infos = infos_of(conditions:get_element(c))
        for i = 0, infos and infos:get_size() - 1 or -1 do
            local info = infos:get_element(i)

            for key, field in pairs({ own = "_UserCurveResourceInfoList", ending = "_OnEndUserCurveList" }) do
                local list = info:get_field(field)
                for r = 0, list and list:get_size() - 1 or -1 do
                    table.insert(out[key], list:get_element(r))
                end
            end
        end
    end

    return out
end

local function curve_at(lists, place, field)
    if place.asset then
        if not place.info then
            local holder = core.resource("via.timeline.UserCurveResource", place.asset)
            if holder then
                local info = sdk.create_instance("app.snd_user_data.UserCurveResourceInfo"):add_ref()
                info:call(CURVES.init)
                info:set_field("_UserCurveAsset", holder)
                info:set_field("_LoopFrame", place.loop)
                place.info = info
            end
        end

        return place.info
    end

    local condition = item(conditions_of(lists, place[1], place[2]), place[3])
    local info = item(infos_of(condition), place[4])
    return info and item(info:get_field(field), place[5])
end

local function at(lists, places, field)
    local out = {}

    for _, place in ipairs(places) do
        local curve = curve_at(lists, place, field)

        if curve then
            out[#out + 1] = curve
        end
    end

    return out
end

-- the beta action a hosted move stands for: its curves, the hunter, the game's action then and what its end adds
local playing

-- Use the beta's swing, gear and footstep curves between onBaseActionEnter and onBaseActionExit.
-- On carrier entry the engine already has the previous action's curves.
function sound.curves(hunter, curves, entered)
    if not CURVES.controller or not CURVES.clear or not CURVES.set or not CURVES.set_end then
        return
    end

    local sequence, controller, lists = curve_lists(hunter)
    if not lists then
        return
    end

    local now = sequence:get_field("_BaseCurrentAction")
    local key = now and now:get_field("_Category") * 100000 + now:get_field("_Index")
    local before = playing and core.same(playing.hunter, hunter) and playing or nil

    if not curves and not before then
        return
    end

    local ending

    if before then
        ending = at(lists, before.curves.ending, "_OnEndUserCurveList")
    else
        ending = row(lists, sequence:get_field(entered and "_BasePrevAction" or "_BaseCurrentAction")).ending
    end

    -- The game has changed its action since. If neither end adds a curve, it has done the same as the beta.
    if not curves and before.key ~= key and #ending == 0 and #before.carrier == 0 then
        playing = nil
        return
    end

    controller:call(CURVES.clear)

    for _, holder in ipairs(ending) do
        controller:call(CURVES.set_end, holder)
    end

    for _, info in ipairs(curves and at(lists, curves.own, "_UserCurveResourceInfoList") or row(lists, now).own) do
        controller:call(CURVES.set, info)
    end

    playing = curves and { curves = curves, key = key, hunter = hunter, carrier = row(lists, now).ending } or nil
end

-- With `junction`, the container's junction list picks the variant from the state set by the motion's
-- SoundJunctionTracks. Without it, this is HunterCharacter.callSoundTrigger.
function sound.trigger(hunter, id, junction)
    if junction and API.junction and API.object and API.component then
        local object = hunter:call(API.object)
        local container = object and object:call(API.component, sdk.typeof("soundlib.SoundContainer"))
        if container then
            container:call(API.junction, id, object, nil, 0xFFFFFFFF, false)
            return
        end
    end

    if API.call then
        hunter:call(API.call, id)
    end
end

-- The same from a fixed point in the world.
function sound.trigger_at(hunter, id, position)
    local object = API.call_at and API.object and API.component and hunter:call(API.object)
    local container = object and object:call(API.component, sdk.typeof("soundlib.SoundContainer"))
    if container then
        container:call(API.call_at, id, position, object, 0, 1, nil, nil, nil, nil) -- 1: CallbackType.EndOfEvent
    end
end

local ROOT = "Sound/UserData/"

-- { user file, type, one trigger id from the list }
local LISTS = {
    { ROOT .. "11_TriggerInfoList/2_00_00/Hunter/HunterCmnGauntlet_TriggerInfoListData.user",
        "soundlib.SoundTriggerInfoListData", 2101543221 },
    { ROOT .. "11_TriggerInfoList/2_00_00/GUI/GUICmn_2_00_00_TriggerInfoListData.user",
        "soundlib.SoundTriggerInfoListData", gauge },
}

local function has_bank(container, name)
    local list = container:call(API.banks)
    for i = 0, list and list:call("get_Count") - 1 or -1 do
        local holder = list:call("get_Item", i)
        local path = holder and holder:call(API.bank_path)
        if type(path) == "string" and path:find(name, 1, true) then
            return true
        end
    end

    return false
end

-- Which of the wanted trigger ids the container already has.
local function known(container, wanted)
    local found, lists = {}, container:call(API.lists)
    for i = 0, lists and lists:call("get_Count") - 1 or -1 do
        local infos = lists:call("get_Item", i):call(API.triggers)
        for j = 0, infos and infos:get_size() - 1 or -1 do
            local info = infos:get_element(j)
            local id = info:call(API.id)
            if wanted[id] then
                found[id] = info
            end
        end
    end

    return found
end

-- trigger(SoundTriggerInfo) returns the request id (base game 0x584daa4).
function sound.loop(hunter, id)
    local object = hunter:call(API.object)
    local container = object and object:call(API.component, sdk.typeof("soundlib.SoundContainer"))
    if not container then
        return
    end

    local cache = core.same(hunter, sound.checked) and sound.infos
    local info = cache and cache[id] or known(container, { [id] = true })[id]
    if info then
        if cache then
            cache[id] = info
        end

        local request = container:call(API.play, info)
        if request ~= 0xffffffff and request ~= -1 then
            return request
        end
    end
end

function sound.loop_value(request, id, value)
    local live = requests:get_data(nil)
    local info = live and live:call(API.contains, request) and live:call(API.request, request)
    if not info or info:call(API.ended) then
        return
    end

    local emitter = info:call(API.emitter)
    local manager = sdk.find_type_definition(PARAMETERS):get_method(API.parameters):call(nil)
    if manager and emitter and emitter ~= 0 and emitter ~= -1 then
        manager:call(API.set_parameter, emitter, id, value, false, 0.0, false)
    end
end

-- `weapon` is the weapon's own list, { file, trigger }, and the bank list with its wave data, { media, bank }. The
-- weapons' effect banks hold events only, they are silent without the second bank.
function sound.update(p, weapon)
    for id, t in pairs(timed) do
        if os.clock() >= t.ends then
            timed[id] = nil
            parameter(id, t.after)
        end
    end

    if not core.warmed() or (core.same(sound.checked, p.hunter) and sound.weapon == weapon) then
        return
    end

    if not API.component or not API.lists or not API.triggers or not API.id or not API.load then
        return
    end

    local container = p.hunter:call(API.object):call(API.component, sdk.typeof("soundlib.SoundContainer"))
    if not container then
        return
    end

    sound.checked, sound.weapon = p.hunter, weapon
    local wanted, lists = {}, { { ROOT .. weapon.file, "soundlib.SoundTriggerInfoListData", weapon.trigger } }

    local extra = weapon.insect or weapon.bowgun
    if extra then
        lists[#lists + 1] = { ROOT .. extra.file, "soundlib.SoundTriggerInfoListData", extra.trigger }
    end

    for _, list in ipairs(LISTS) do
        lists[#lists + 1] = list
    end

    for _, list in ipairs(lists) do
        if list[3] then
            wanted[list[3]] = true
        end
    end

    local found = known(container, wanted)
    sound.infos = found

    for _, list in ipairs(lists) do
        if list[3] and not found[list[3]] then
            local data = sdk.create_userdata(list[2], list[1])
            if data then
                container:call(API.load, data:add_ref())
            end
        end
    end

    if API.banks and API.bank_path then
        for _, bank in ipairs({ weapon, extra }) do
            if not has_bank(container, bank.bank) then
                local data = sdk.create_userdata("soundlib.SoundBankListData", ROOT .. bank.media)
                if data then
                    container:call(API.load, data:add_ref())
                end
            end
        end
    end
end

return sound
