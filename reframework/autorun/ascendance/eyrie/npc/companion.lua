local core = require("ascendance.core")
local refs = require("ascendance.eyrie.refs")
local data = require("ascendance.eyrie.data.eyrie").companion
local companion = {}

local API = core.api {
    stage = { "app.MasterFieldManager", "get_CurrentStage()" },
    partner = { "app.NpcAccessor", "get_PartnerContext()" },
    advisor = { "app.cNpcPartnerContext", "get_IsAdvisor()" },
    npc = { "app.NpcAccessor", "get_NpcContext()" },
    life = { "app.NpcUtil.AI", "isLifeState(app.NpcAccessor)" },
    request = { "app.NpcUtil.AI", "requestChangeState(app.NpcAccessor, app.NpcPartnerDef.AI_STATE_ID, System.Boolean)" },
    area = { "app.NpcPartnerUtil", "getMasterPlayerLifeAreaInfo()" },
    in_area = { "app.cLifeAreaInfo", "get_IsInLifeArea()" },
    table = { "app.user_data.NpcPartnerAITableSet_Advisor", "getAITable(app.NpcAccessor, app.NpcPartnerDef.AI_STATE_ID)" },
    destination = { "app.NpcPartnerUtil", "getLifeAreaDestination(app.NpcAccessor, app.NpcPartnerDef.LIFE_AREA_POINT_TYPE_Fixed)" },
    location = { "app.cNpcActionDestination", "get_Location()" },
    position = { "app.cCharacterActionDestination", "get_Position()" },
    set_location = { "app.cNpcActionDestination", "setLocation(via.vec3)" },
    character = { "app.OtomoAccessor", "get_Character()" },
    mine = { "app.OtomoCharacter", "get_IsMasterMyOtomo()" },
    space = { "app.OtomoAIStateLifeArea", "selectSpaceID()" },
    tent = { "app.OtomoAIStateWaitCamp", "selectState(app.GimmickBaseApp)" },
    tent_id = { "app.GimmickBaseApp", "get_ID()" },
    current = { "app.OtomoAIStateWaitCamp", "get_CurrentSpaceID()" },
    set_space = { "app.OtomoAIStateWaitCamp", "set_CurrentSpaceID(app.OtomoDef.FREE_ACT_SPACE_ID)" },
    camp_ctor = { "app.OtomoAIStateLifeArea.cST104_BaseCampState", ".ctor()" },
    camp_setup = { "app.OtomoAIStateLifeArea.cInternalStateBase", "setup(app.OtomoDef.FREE_ACT_SPACE_ID, app.user_data.OtomoFreeActParam, app.OtomoAccessor)" },
    camp_get = { "System.Collections.Generic.Dictionary`2<System.Int32,app.OtomoAIStateLifeArea.cInternalStateBase>", "get_Item(System.Int32)" },
    camp_set = { "System.Collections.Generic.Dictionary`2<System.Int32,app.OtomoAIStateLifeArea.cInternalStateBase>", "set_Item(System.Int32, app.OtomoAIStateLifeArea.cInternalStateBase)" },
    wait_ctor = { "app.OtomoAIStateWaitCamp.cFreeActState", ".ctor()" },
    wait_setup = { "app.OtomoAIStateWaitCamp.cFreeActState", "setup(app.user_data.OtomoFreeActParam, app.OtomoAccessor)" },
    wait_get = { "System.Collections.Generic.Dictionary`2<System.Int32,app.OtomoAIStateWaitCamp.cFreeActState>", "get_Item(System.Int32)" },
    wait_set = { "System.Collections.Generic.Dictionary`2<System.Int32,app.OtomoAIStateWaitCamp.cFreeActState>", "set_Item(System.Int32, app.OtomoAIStateWaitCamp.cFreeActState)" },
    action = { "ace.cActionController", "getAction(System.Int32, System.Int32)" },
    flag = { "ace.cSafeContinueFlag", "on(System.UInt32)" },
    otomo_flag = { "ace.cSafeContinueFlagGroup", "on(System.UInt32)" },
    motion = { "ace.cCharacterMotionSupporter", "get_MotionComponent()" },
    init_connect = { "ace.user_data.MotionConnectBank", "onLoad()" },
    init_extend = { "ace.user_data.MotionExtendBank", "onLoad()" },
    add_connect = { "ace.cCharacterMotionSupporter", "addMotionConnectBank(ace.user_data.MotionConnectBank)" },
    add_extend = { "ace.cCharacterMotionSupporter", "addMotionExtendBank(ace.user_data.MotionExtendBank)" },
    remove_connect = { "ace.cCharacterMotionSupporter", "removeMotionConnectBank(ace.user_data.MotionConnectBank)" },
    remove_extend = { "ace.cCharacterMotionSupporter", "removeMotionExtendBank(ace.user_data.MotionExtendBank)" },
    count = { "via.motion.Motion", "getDynamicMotionBankCount()" },
    set_count = { "via.motion.Motion", "setDynamicMotionBankCount(System.Int32)" },
    bank = { "via.motion.Motion", "getDynamicMotionBank(System.Int32)" },
    setup = { "via.motion.Motion", "setupMotionBank()" },
    tent_update = { "app.OtomoCommonAction.cOtomoFreeActStartToMainMotionBase", "doUpdate()" },
    luggage_update = { "app.OtomoCommonAction.cOtomoFreeActLoopMotionPlayBase", "doUpdate()" },
    finish_update = { "app.cOtomoSimpleMotionPlayBase", "doUpdate()" },
    accessory = { "app.OtomoCharacter", "get_Accessory()" },
    run = { "app.mcAccessory", "runDynamicAction(app.accessory.cDynamicAction, System.UInt32)" },
    object = { "app.accessory.cAccessoryAccessor", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    sequence = { "app.OtomoCharacter.cMotionSupporter", "get_AccessoryScaleControlSeq()" },
    scale = { "via.Transform", "get_LocalScale()" },
    set_scale = { "via.Transform", "set_LocalScale(via.vec3)" },
}

local HOST = core.enum("app.FieldDef.STAGE", "ST405")
local ALMA = core.enum("app.NpcDef.ID_Fixed", "NPC102_00_001")
local LIFE = core.enum("app.NpcPartnerDef.AI_STATE_ID", "LIFE")
local FOOT = core.enum("app.NpcPartnerDef.LIFE_AREA_POINT_TYPE_Fixed", "FAST_TRAVEL")
local RIDE = core.enum("app.NpcPartnerDef.LIFE_AREA_POINT_TYPE_Fixed", "RIDE")
local CAMP = core.enum("app.OtomoDef.FREE_ACT_SPACE_ID", "ST101_BASE_CAMP")
local WAIT = core.enum("app.OtomoDef.FREE_ACT_SPACE_ID", "ST405_BASE_CAMP_WAIT_CAMP")
local TENT = core.enum("app.GimmickDef.ID", "GM100_002_00")
local LOOP = core.enum("app.OtomoCommonAction.cOtomoFreeActStartToMainMotionBase.PHASE", "LOOP")
local STANCE = core.enum("app.cOtomoActionBase.cSetOtMotionID.MOTION_SET_TYPE", "GroupStance")
local NO_IK = core.enum("app.OtomoDef.CONTINUE_FLAG", "DISABLE_IKLEG")
local PRESS = core.enum("app.OtomoDef.CONTINUE_FLAG", "NO_HIT_PRESS")
local FIXED = core.enum("app.OtomoDef.CONTINUE_FLAG", "DISABLE_OVERWRITE_POSITION")
local DAMAGE = core.enum("app.OtomoDef.CONTINUE_FLAG", "NO_DAMAGE")
local FLOAT = core.enum("app.CharacterDef.CONTINUE_FLAG", "ZERO_GRAVITY")
local CONTROL = core.enum("app.CharacterDef.CONTINUE_FLAG", "DISABLE_CHARA_CTRL")
local DIR = "Ascendance/Skybound/Otomo/"
local state

local function hold(obj)
    return refs.hold(state, obj)
end

local function alma(arg)
    local manager = sdk.get_managed_singleton("app.MasterFieldManager")
    if not manager or manager:call(API.stage) ~= HOST then
        return false
    end

    local access = sdk.to_managed_object(arg)
    local partner = access and access:call(API.partner)
    if not partner or not partner:call(API.advisor) then
        return false
    end

    local npc = access:call(API.npc)
    return npc and npc:get_field("IsMaster") and npc:get_field("NpcID_Fixed") == ALMA
end

-- Both LIFE checks force ST405 to stay in camp. ST106 follows the hunter's life area.
local function outside(arg)
    if alma(arg) then
        local area = sdk.find_type_definition("app.NpcPartnerUtil"):get_method(API.area):call(nil)
        return not area or not area:call(API.in_area)
    end
end

local function check_life(args)
    if state and state.advisor and core.guard("Eyrie advisor", outside, args[2]) then
        thread.get_hook_storage().outside = true
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function life_result(ret)
    return state and thread.get_hook_storage().outside and sdk.to_ptr(0) or ret
end

-- getLifeAreaDestination prefers a scripted destination over the camp's point list.
local function camp_point(ret, point)
    local dest = sdk.to_managed_object(ret)
    local action = dest and dest:get_field("_ActionDestination")
    local pos = action and action:call(API.location):call(API.position)
    if not pos or not pos:get_field("_HasValue") then
        return
    end

    local v, host = pos:get_field("_Value"), data.advisor.host
    if v.x == host[1] and v.y == host[2] and v.z == host[3] then
        action:call(API.set_location, Vector3f.new(point[1], point[2], point[3]))
    end
end

local function install_advisor()
    local ai = sdk.find_type_definition("app.NpcUtil.AI")
    sdk.hook(ai:get_method(API.life), check_life, life_result)

    sdk.hook(ai:get_method(API.request), function(args)
        if state and sdk.to_int64(args[3]) & 0xffffffff == LIFE then
            return check_life(args)
        end
    end, life_result)

    sdk.hook(sdk.find_type_definition("app.user_data.NpcPartnerAITableSet_Advisor"):get_method(API.table), function(args)
        if state and state.advisor and sdk.to_int64(args[4]) & 0xffffffff == LIFE
            and core.guard("Eyrie advisor", alma, args[3]) then
            thread.get_hook_storage().table = state.advisor
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(ret)

        local root = state and thread.get_hook_storage().table
        return root and sdk.to_ptr(root:get_address()) or ret
    end)

    sdk.hook(sdk.find_type_definition("app.NpcPartnerUtil"):get_method(API.destination), function(args)
        if state and state.advisor and core.guard("Eyrie advisor", alma, args[2]) then
            local kind = sdk.to_int64(args[3]) & 0xffffffff
            thread.get_hook_storage().point = kind == FOOT and data.advisor.foot or kind == RIDE and data.advisor.ride
        end
    end, function(ret)

        local point = state and thread.get_hook_storage().point
        if point then
            core.guard("Eyrie advisor camp", camp_point, ret, point)
        end

        return ret
    end)
end

local function swap(obj, key, value)
    local old = obj:get_field(key)

    state.undo[#state.undo + 1] = function()
        obj:set_field(key, old)
    end

    obj:set_field(key, value)
end

local function motion(action, key, group)
    local id = assert(action:get_field(key))
    swap(id, "_MotionSetID", group)
    swap(id, "_SetType", STANCE)
end

local function banks(otomo)
    local supporter = hold(otomo:get_field("_OtomoMotionSupporter"))
    local component = hold(supporter:call(API.motion))
    local count = component:call(API.count)
    assert(core.attach_bank(component, DIR .. "camp.motbank", true))

    if component:call(API.count) == count + 1 then
        local bank = component:call(API.bank, count)
        refs.hold(state, bank)

        state.undo[#state.undo + 1] = function()
            if component:call(API.count) == count + 1 and core.same(component:call(API.bank, count), bank) then
                component:call(API.set_count, count)
                component:call(API.setup)
            end
        end
    end

    supporter:call(API.add_connect, state.connect)
    state.undo[#state.undo + 1] = function() supporter:call(API.remove_connect, state.connect) end
    supporter:call(API.add_extend, state.extend)
    state.undo[#state.undo + 1] = function() supporter:call(API.remove_extend, state.extend) end
    return supporter
end

local function actions(otomo)
    local controller = refs.entry(otomo:get_field("_ActionController"), 0)
    local list = {}

    for i, desc in ipairs(data.actions) do
        local action = controller:call(API.action, desc.index, 0)
        assert(action:get_type_definition():get_full_name() == desc.action)
        list[i] = hold(action)
    end

    local tent, luggage, finish = table.unpack(list)
    local group = data.groups
    local supporter = banks(otomo)
    motion(tent, "<_StartMotionID>k__BackingField", group[1])
    motion(tent, "<_LoopMotionID>k__BackingField", group[2])
    motion(tent, "<_EndMotionID>k__BackingField", group[3])
    swap(tent, "<HasEndMotion>k__BackingField", true)
    motion(luggage, "<_StartMotionID>k__BackingField", group[4])
    motion(finish, "_SetMotionID", group[5])
    local ending = ValueType.new(sdk.find_type_definition("ace.ACTION_ID"))
    ending:set_field("_Category", 0)
    ending:set_field("_Index", data.actions[3].index)
    swap(luggage, "<EndActionID>k__BackingField", ending)
    swap(luggage, "<IsOriginalEndActionRequired>k__BackingField", true)

    for i, action in ipairs(list) do
        state.actions[action:get_address()] = { index = i, otomo = otomo, action = action, supporter = supporter }
    end

    state.undo[#state.undo + 1] = function()
        for _, action in ipairs(list) do
            state.actions[action:get_address()] = nil
        end
    end
end

local function register(owner, waiting)
    local manager = sdk.get_managed_singleton("app.MasterFieldManager")
    if not manager or manager:call(API.stage) ~= HOST then
        return
    end

    local access = owner:get_field("_Accessor")
    local otomo = access and access:call(API.character)
    if not otomo or not otomo:call(API.mine) then
        return
    end

    local key = owner:get_address()
    state.owners[key] = false
    hold(owner)
    local holder = owner:get_field(waiting and "_FreeActStateHolder" or "_InternalStateHolder")
    local id = waiting and WAIT or CAMP
    local get = waiting and API.wait_get or API.camp_get
    local set = waiting and API.wait_set or API.camp_set
    local original = hold(holder:call(get, id))
    hold(holder)
    hold(otomo)

    local replacement

    if waiting then
        replacement = hold(sdk.create_instance("app.OtomoAIStateWaitCamp.cFreeActState"))
        replacement:call(API.wait_ctor)
        replacement:call(API.wait_setup, state.wait, access)
        local prior = owner:call(API.current)

        state.undo[#state.undo + 1] = function()
            if owner:call(API.current) == WAIT then
                owner:call(API.set_space, prior)
            end
        end
    else
        replacement = hold(sdk.create_instance("app.OtomoAIStateLifeArea.cST104_BaseCampState"))
        replacement:call(API.camp_ctor)
        replacement:call(API.camp_setup, CAMP, state.camp, access)
        actions(otomo)
    end

    state.undo[#state.undo + 1] = function()
        if core.same(holder:call(get, id), replacement) then
            holder:call(set, id, original)
        end
    end

    holder:call(set, id, replacement)
    state.owners[key] = owner
    return true
end

local function undo(after)
    for i = #state.undo, after + 1, -1 do
        core.guard("Palico restore", state.undo[i])
        state.undo[i] = nil
    end
end

-- GM100_002 only sets the space on stages 0 through 4 (0x9768245).
local function tent(owner, arg)
    local manager = sdk.get_managed_singleton("app.MasterFieldManager")
    if manager and manager:call(API.stage) == HOST then
        local gm = arg and sdk.to_int64(arg) ~= 0 and sdk.to_managed_object(arg)
        if not gm or gm:call(API.tent_id) == TENT then
            owner:call(API.set_space, WAIT)
        end
    end
end

local function select(args, waiting)
    if not state then
        return
    end

    local key = sdk.to_int64(args[2])
    if state.owners[key] == nil then
        local before = #state.undo

        if not core.guard("Palico camp", register, sdk.to_managed_object(args[2]), waiting) then
            undo(before)
        end
    end

    if waiting and state.owners[key] then
        core.guard("Palico tent", tent, state.owners[key], args[3])
    end
end

local function flags(row)
    local otomo = row.otomo
    local group = otomo:get_field("_OtomoContinueFlag")

    if row.index == 1 then
        group:call(API.otomo_flag, NO_IK)
    else
        local flags = otomo:get_field("_ContinueFlag")
        flags:call(API.flag, FLOAT)
        flags:call(API.flag, CONTROL)
        group:call(API.otomo_flag, FIXED)
        group:call(API.otomo_flag, PRESS)
        group:call(API.otomo_flag, DAMAGE)
    end
end

-- cFreeAct_ST106_BaseCamp_PlayerTent.doUpdate scales the first accessory during the loop.
local function scale(row)
    if row.action:get_field("<_Phase>k__BackingField") ~= LOOP then
        row.transform, row.origin = nil, nil
        return
    end

    if not row.accessor then
        row.accessor = hold(sdk.create_instance("app.accessory.cAccessoryAccessor"))
    end

    local accessory = row.otomo:call(API.accessory)
    accessory:call(API.run, row.accessor, 0)
    local object = row.accessor:call(API.object)
    local transform = object and object:call(API.transform)
    if transform then
        if not core.same(transform, row.transform) then
            row.transform, row.origin = transform, transform:call(API.scale)
        end

        local s = row.supporter:call(API.sequence):get_field("_ScaleValue")
        local v = row.origin
        transform:call(API.set_scale, Vector3f.new(v.x * s, v.y * s, v.z * s))
    end
end

local function advisor_table()
    local path = "GameDesign/NPC/Partner/AIThinkData/_Root_Advisor/AdvLifeU00001_st206_AITableRoot.user"
    return hold(sdk.create_userdata("app.user_data.NpcAITableRootData", path))
end

local function prepare()
    state = { owners = {}, actions = {}, refs = {}, undo = {} }
    state.advisor = core.guard("Eyrie advisor", advisor_table)
    state.camp = hold(sdk.create_userdata("app.user_data.OtomoFreeActParam", DIR .. "camp.user"))
    state.wait = hold(sdk.create_userdata("app.user_data.OtomoFreeActParam", DIR .. "wait.user"))
    state.connect = hold(sdk.create_userdata("ace.user_data.MotionConnectBank", DIR .. "mcb.user"))
    state.extend = hold(sdk.create_userdata("ace.user_data.MotionExtendBank", DIR .. "meb.user"))

    if not state.connect:get_field("_MotionConnectTable") then
        state.connect:call(API.init_connect)
    end

    if not state.extend:get_field("_Groups") then
        state.extend:call(API.init_extend)
    end

    return core.resource("via.motion.MotionBankResource", DIR .. "camp.motbank") ~= nil
end

function companion.prepare(on)
    if on and not core.guard("Palico resources", prepare) then
        companion.reset()
    end

    return true
end

function companion.reset()
    if state then
        undo(0)

        refs.release(state)

        state = nil
    end
end

function companion.install()
    install_advisor()

    sdk.hook(sdk.find_type_definition("app.OtomoAIStateLifeArea"):get_method(API.space), function(args)
        select(args, false)
    end)

    sdk.hook(sdk.find_type_definition("app.OtomoAIStateWaitCamp"):get_method(API.tent), function(args)
        select(args, true)
    end)

    -- Each update starts with setActionData (0x5f6a580, 0x8946dd3, 0x931539f).
    for name, method in pairs({
        ["app.OtomoCommonAction.cOtomoFreeActStartToMainMotionBase"] = API.tent_update,
        ["app.OtomoCommonAction.cOtomoFreeActLoopMotionPlayBase"] = API.luggage_update,
        ["app.cOtomoSimpleMotionPlayBase"] = API.finish_update,
    }) do

        sdk.hook(sdk.find_type_definition(name):get_method(method), function(args)
            local row = state and state.actions[sdk.to_int64(args[2])]
            if row then
                core.guard("Palico action", flags, row)

                if row.index == 1 then
                    core.guard("Palico accessory", scale, row)
                end
            end
        end)
    end
end

return companion
