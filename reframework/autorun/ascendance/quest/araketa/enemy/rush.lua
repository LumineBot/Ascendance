local core = require("ascendance.core")
local flags = require("ascendance.quest.araketa.enemy.continue")
local rush = {}
local active = {}
local types = {}
local installed, empty, none

local bindings = {
    em = { "app.cEnemyContextHolder", "get_Em()" },
    flags = { "app.cEnemyContext", "get_ContinueFlag()" },
    on = { "ace.cSafeContinueFlagGroup", "on(System.UInt32)" },
    flash = { "app.cEmModuleConditions", "get_Flash()" },
    hold = { "app.cEnemyActivateValueBase", "requestDisableDiactivate()" },
    support = { "app.cEnemyActionBase", "get_Supporter()" },
    direction = { "app.cCharacterActionSupporter", "get_Direction()" },
    side = { "app.cCharacterActionDirection", "get_DirLR()" },
    turn = { "app.cCharacterActionSupporter",
        "calcDiffRadYaw(System.Nullable`1<via.vec3>, System.Nullable`1<via.vec3>, app.cCharacterActionSupporter.DIFF_TYPE, System.Single)" },
    force = { "app.cEmMotionGroupSetID_2Way", "set_ForceDirLR(ace.AceUtil.DIR2_LR)" },
    group = { "app.cMotionGroupSetID_Single", "set_ID(System.UInt64)" },
    play = { "app.cMotionSetIDBase", "setMotion(app.cCharacterActionSupporter, System.Int32)" },
    mot = { "app.EnemyCharacter", "get_EmMot()" },
    over = { "app.EnemyCharacter.cMotionSupporter", "isMotionEnd(System.Int32)" },
    component = { "app.CharacterBase", "get_MotionComponent()" },
    layer = { "via.motion.Motion", "getLayer(System.UInt32)" },
    frame = { "via.motion.TreeLayer", "get_Frame()" },
    landed = { "app.CharacterBase", "get_Landed()" },
    lock = { "app.EmCommonActionComponent.acFlySetting", "set_IsNotChangeCharactrlOffset(System.Boolean)" },
    launch = { "app.EmCommonActionComponent.acFlySetting", "transitionToFly()" },
    land = { "app.EmCommonActionComponent.acFlySetting", "transitionToGround()" },
    control = { "app.CharacterBase", "get_CharaCtrl()" },
    radius = { "via.physics.CharacterController", "get_Radius()" },
    resize = { "app.EnemyCharacter",
        "activateCharaCtrlChanger(System.Nullable`1<System.Single>, System.Nullable`1<System.Single>, System.Nullable`1<via.vec3>, System.Nullable`1<System.Int32>, System.Single)" },
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    pos = { "via.Transform", "get_Position()" },
    voxels = { "app.VoxelManager2", "get_VoxelDataManager()" },
    down = { "ace.voxel.VoxelDataManagerCore`3<app.user_data.AppVoxelData,app.user_data.AppVoxelData.VOXEL_DATA,app.VOXEL_DATA_RW>",
        "getDataInfoRayY(ace.voxel.cVoxelBufferBase.DATA_INFO, via.vec3, System.Int32, System.Func`2<ace.voxel.cVoxelBufferBase.DATA_INFO,System.Boolean>)" },
    query = { "ace.RaycastManager`1<app.RAY_CAST_TYPE>", "createAppQueryInfo(System.Int32)" },
    cast = { "ace.RaycastManagerBase",
        "castRayImmediate(ace.RaycastManagerBase.cQueryInfo, via.vec3, via.vec3, System.Action`1<via.physics.CastRayResult>)" },
    count = { "via.physics.CastRayResult", "get_NumContactPoints()" },
    contact = { "via.physics.CastRayResult", "getContactPoint(System.UInt32)" },
    request = { "app.EmCommonActionComponent.acRequestAction", "setup(ace.ACTION_ID, System.Nullable`1<System.Int32>)" },
}

local api = core.api(bindings)
local normal = core.enum("ace.ActionDef.ENTER_RESULT", "NORMAL")
local done = core.enum("ace.ActionDef.UPDATE_RESULT", "END")
local ongoing = core.enum("ace.ActionDef.UPDATE_RESULT", "CONTINUE")
local terrain = core.enum("app.RAY_CAST_TYPE", "TERRAIN_CHARACTER_RAY_THROUGH")
local manual = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_MANUAL_TERRAIN_ADJUSTER")

local function float(value)
    return (string.unpack("<f", string.pack("<f", value)))
end

local function reference(value)
    local address = value:address()
    return type(address) == "number" and sdk.to_ptr(address) or address
end

local function nullable(td, value)
    local result = ValueType.new(td)

    if value ~= nil then
        result:set_field("_HasValue", true)
        result:set_field("_Value", value)
    end

    return result
end

local function frame(character)
    return math.floor(character:call(api.component):call(api.layer, 0):call(api.frame))
end

local function ended(character)
    return character:call(api.mot):call(api.over, 0)
end

local function selected(behavior, row, action)
    local state = behavior.rush[row.id]
    assert(state and state.action:get_address() == action:get_address(), "Wrong Araketa rush action")
    return state
end

local function result(code)
    thread.get_hook_storage().rushResult = code
    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function after(_, value)
    local code = thread.get_hook_storage().rushResult
    return code and sdk.to_ptr(code) or value
end

local function play(action, group)
    group:call(api.play, action:call(api.support), 0)
end

local function request(actor, id)
    local target = id and core.action_id(0, id) or empty
    actor._RequestAction:call(api.request, target, none)
end

local function flyMask(behavior)
    local holder = behavior.character:get_field("_MiniComponentHolder")
    local mask = holder and holder:get_field("_FlyMaskMoveBitActivater")
    if mask and mask:get_field("_Character"):get_address() == behavior.rushOwner
        and mask:get_field("_Context"):get_address() == behavior.holder:get_address() then
        return mask
    end
end

-- mcEnemyFlyMaskMoveBitActivater.onActionEnter runs at 0x944a396, before the extension's onEnterAction at 0x944a4be.
function rush.entered(behavior)
    if behavior.rushOwner and active[behavior.rushOwner] == behavior and flags.check(behavior, 97) then
        local mask = flyMask(behavior)
        if mask then
            flags.mask(behavior, mask, true)
        end
    end
end

local function attack(behavior, _, row)
    local em = behavior.holder:call(api.em)

    if row.id >= 150 and row.id <= 152 then
        em:get_field("Conditions"):call(api.flash):call(api.hold)
    end

    em:call(api.flags):call(api.on, manual)

    if row.id ~= 143 and row.id ~= 148 then
        flags.on(behavior, 97)
        local mask = flyMask(behavior)
        if mask then
            flags.mask(behavior, mask)
        end
    end
end

local function resize(character, radius, height, offset)
    character:call(api.resize, nullable(types.single, radius), nullable(types.single, height), core.nullable_vec3(offset),
        nullable(types.int, 3), 0.01)
end

local function clear(character)
    resize(character, nil, 0, Vector3f.new(0, 0, 0))
end

-- 0xc12bf0 refines the voxel floor with a short downward terrain ray.
local function adjust(behavior, actor)
    local character = behavior.character
    local root = character:call(api.object):call(api.transform)
    local manager = sdk.get_managed_singleton("app.VoxelManager2"):call(api.voxels)
    local cell = ValueType.new(behavior.herd.voxel)
    local callback = ValueType.new(behavior.herd.output)
    callback:write_qword(0, 0)

    if manager:call(api.down, reference(cell), root:call(api.pos), 20, reference(callback)) then
        local position = root:call(api.pos)
        local y = cell:get_field("_Pos").y
        local start = Vector3f.new(position.x, float(y + 1), position.z)
        local stop = Vector3f.new(position.x, float(y - 3), position.z)
        local rays = sdk.get_managed_singleton("app.AppRaycastManager")
        local hit = rays:call(api.cast, rays:call(api.query, terrain), start, stop, nil)
        if hit:call(api.count) > 0 then
            y = hit:call(api.contact, 0):get_field("Position").y
        end

        local height = math.max(0, float(2 * float(root:call(api.pos).y - y) - 2))
        actor._CharaCtrlHeight = height
        actor._CharaCtrlOffset = Vector3f.new(0, float(2 - height * 0.5), 0)
    end

    resize(character, character:call(api.control):call(api.radius), actor._CharaCtrlHeight, actor._CharaCtrlOffset)
end

local function enterJump(behavior, _, row, action)
    local actor = selected(behavior, row, action).actor
    actor._IsJumpUpped = false
    actor._CharaCtrlHeight = 0
    actor._CharaCtrlOffset = Vector3f.new(0, 0, 0)
    request(actor)
    actor._State = 0
    actor._FlyComp:call(api.lock, true)
    play(action, actor._StartMotionSetID)
    return result(normal)
end

local function updateJump(behavior, args, row, action)
    attack(behavior, args, row)
    local actor = selected(behavior, row, action).actor
    local character = behavior.character
    local data = row.params[-1]

    if actor._State == 0 then
        if ended(character) then
            actor._State = 1
            play(action, actor._AttackMotionSetID)
        end
    elseif actor._State == 1 then
        if ended(character) then
            actor._State = 2
            play(action, actor._LoopMotionSetID)
        end
    elseif actor._State == 2 then
        if actor._IsJumpUpped and character:call(api.landed) then
            actor._State = 3
            request(actor, data._IsPlayEndAction and (row.id <= 142 and 143 or 148))
        end
    end

    if actor._State == 3 then
        clear(character)
        return result(done)
    end

    if actor._State == 0 then
        clear(character)
    elseif actor._IsJumpUpped or frame(character) >= data._JumpUpFrame then
        actor._IsJumpUpped = true
        clear(character)
    else
        adjust(behavior, actor)
    end

    return result(ongoing)
end

local function exitJump(behavior)
    clear(behavior.character)
    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function enterCurve(behavior, _, row, action)
    local actor = selected(behavior, row, action).actor
    request(actor)
    actor._State = 0
    play(action, actor._StartMotionSetID)
    return result(normal)
end

local function updateCurve(behavior, _, row, action)
    local state = selected(behavior, row, action)
    local actor, character = state.actor, behavior.character
    if actor._State == 0 then
        if ended(character) then
            actor._State = 1
            play(action, actor._AttackMotionSetID)
        end
    elseif actor._State == 1 then
        if ended(character) then
            actor._State = 2
            play(action, actor._FallMotionSetID)
        end
    elseif actor._State == 2 then
        local data = row.params[state.branch or -1]
        if ended(character) or frame(character) >= data._CheckLandedStartFrame and character:call(api.landed) then
            request(actor, data._IsPlayEndAction and 159)
            return result(done)
        end
    end

    return result(ongoing)
end

local function rotate(behavior, value, row, action)
    if sdk.to_int64(value) & 0xffffffff ~= 0 then
        local state = selected(behavior, row, action)
        request(state.actor, row.params[state.branch or -1]._IsPlaySlipAction and 162)
    end

    return value
end

local function same(a, b)
    return a and b and a:get_address() == b:get_address()
end

local function turn(behavior, state, motion)
    local support = state.action:call(api.support)
    local actor = state.actor
    if same(actor._StartMotion, motion) then
        local side = support:call(api.direction):call(api.side)
        local yaw = support:call(api.turn, core.nullable_vec3(), core.nullable_vec3(), 0, -1)

        if side == 1 then
            motion:call(api.group, yaw > 0 and 0x24edbe9ddb0e or 0x2aa43ee6a347)
        elseif side == 0 then
            motion:call(api.group, yaw > 0 and 0x272bf71f247c or 0x298f515de8c0)
        end

        actor._DirLR = yaw > 0 and 1 or 0
    elseif same(actor._AttackMotion, motion) then
        motion:call(api.force, actor._DirLR)
    end
end

local function beforeMotion(behavior, state, motion)
    local row = state.rushRow
    local actor = state.actor
    local id = row.id
    assert(behavior.rush[id] == state)

    if id == 152 then
        turn(behavior, state, motion)
    elseif id == 143 or id == 148 or id == 159 then
        local side = state.action:call(api.support):call(api.direction):call(api.side)

        if id == 159 then
            motion:call(api.group, side == 0 and 0x2e7f29cd72a1 or 0x2487c1621052)
        else
            motion:call(api.group, side == 0 and 0x250f76a9d016 or 0x2f2daf9c7242)
        end
    elseif id == 150 or id == 151 then
        if row.params[state.branch or -1]._IsUseDirInfo then
            motion:call(api.force, state.action:call(api.support):call(api.direction):call(api.side))
        end
    elseif same(actor._AttackMotionSetID, motion) then
        actor._FlyComp:call(api.launch)
    elseif same(actor._StartMotionSetID, motion) then
        actor._FlyComp:call(api.land)
    elseif same(actor._FallMotionSetID, motion) then
        actor._FlyComp:call(api.land)
        local side = state.action:call(api.support):call(api.direction):call(api.side)
        motion:call(api.group, side == 0 and 0x2174c3d1ee41 or 0x2a0c0a0b3740)
    end
end

local function punch(id)
    return id >= 139 and id <= 147 and id ~= 143
end

local function attach(state, row)
    local actor, id = state.actor, row.id
    if punch(id) then
        assert(actor._FlyComp and actor._RequestAction and actor._StartMotionSetID and actor._AttackMotionSetID and actor._LoopMotionSetID)

        if id == 139 or id == 140 or id == 144 or id == 145 then
            state.beforeMotionGroups = {actor._StartMotionSetID, actor._AttackMotionSetID}
        else
            state.beforeMotionGroup = actor._AttackMotionSetID
        end
    elseif id == 143 or id == 148 or id == 159 then
        state.beforeMotionGroup = assert(actor._EndMotionSetID)
    elseif id == 150 or id == 151 then
        state.beforeMotionGroup = assert(actor._StartMotionSetID)
    elseif id == 152 then
        assert(actor._StartMotion and actor._AttackMotion)
        state.beforeMotionGroups = {actor._StartMotion, actor._AttackMotion}
    elseif id >= 155 and id <= 158 then
        assert(actor._FlyComp and actor._RequestAction and actor._StartMotionSetID and actor._AttackMotionSetID and actor._FallMotionSetID)
        state.beforeMotionGroups = {actor._AttackMotionSetID, actor._FallMotionSetID}
    elseif id == 160 or id == 161 then
        assert(actor._RequestAction)
    end

    if state.beforeMotionGroups or state.beforeMotionGroup then
        state.beforeMotion = beforeMotion
    end
end

function rush.initialize(behavior, action, row, _, state)
    assert(row.id >= 139 and row.id <= 174 and state and state.actor and same(state.action, action), "Invalid Araketa rush")
    local key = behavior.character:get_address()
    assert(not active[key] or active[key] == behavior, "Duplicate Araketa rush actor")
    behavior.rush = behavior.rush or {}
    assert(not behavior.rush[row.id], "Duplicate Araketa rush action")
    attach(state, row)
    state.rushRow = row
    behavior.rush[row.id] = state
    active[key] = behavior
    behavior.rushOwner = key
    return true
end

function rush.retire(behavior)
    local owner = behavior.rushOwner
    if owner and active[owner] == behavior then
        active[owner] = nil
    end

    for _, state in pairs(behavior.rush or {}) do
        state.rushRow, state.beforeMotion = nil, nil
        state.beforeMotionGroup, state.beforeMotionGroups = nil, nil
    end

    behavior.rush, behavior.rushOwner = nil, nil
end

local jumpEnter = { method = { "app.cCharacterActionBase", "doEnter()" }, pre = enterJump, post = after }
local jumpUpdate = { method = { "app.cCharacterActionBase", "doUpdate()" }, pre = updateJump, post = after }
local jumpExit = { method = { "app.cCharacterActionBase", "doExit()" }, pre = exitJump }
local curveEnter = { method = { "app.cCharacterActionBase", "doEnter()" }, pre = enterCurve, post = after }
local curveUpdate = { method = { "app.cCharacterActionBase", "doUpdate()" }, pre = updateCurve, post = after }
local sequence = { method = { "app.EmCommonAction.cMotionSequenceBase", "doUpdate()" }, pre = attack }
local spin = { method = { "app.EmCommonAction.cMotionSequenceBase", "doUpdate()" }, post = rotate }

function rush.virtuals(id)
    if punch(id) then
        return {jumpEnter, jumpUpdate, jumpExit}
    elseif id == 143 or id == 148 or id >= 150 and id <= 154 then
        return {sequence}
    elseif id >= 155 and id <= 158 then
        return {curveEnter, curveUpdate}
    elseif id == 160 or id == 161 then
        return {spin}
    end

    return {}
end

function rush.prepare()
    if installed then
        return true
    end

    for key in pairs(bindings) do
        if not api[key] then
            return nil, "Missing Araketa rush binding " .. key
        end
    end

    types.int = sdk.find_type_definition("System.Nullable`1<System.Int32>")
    types.single = sdk.find_type_definition("System.Nullable`1<System.Single>")
    local voxel = sdk.find_type_definition("ace.voxel.cVoxelBufferBase.DATA_INFO")
    local group = flags.maskType()

    if not (normal and done and ongoing and terrain and manual and types.int and types.single and voxel and voxel:get_field("_Pos")
        and group
        and sdk.find_type_definition("app.EnemyCharacter"):get_field("_MiniComponentHolder")
        and sdk.find_type_definition("app.EnemyCharacter.MINI_COMPONENT_HOLDER"):get_field("_FlyMaskMoveBitActivater")) then
        return nil, "Missing Araketa rush metadata"
    end

    empty, none = core.action_id(-1, -1), nullable(types.int)

    installed = true
    return true
end

return rush
