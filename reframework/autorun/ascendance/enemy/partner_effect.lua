local core = require("ascendance.core")
local effects = {}
local mt = { __index = effects }

local dodge = "app.NpcStreakEffects.cSetDodge_Action"
local dismount = "app.NpcStreakEffects.cDismountPorter_Action"
local center = "app.NpcStreakEffects.cSetTargetCenter_Aim"
local neutral = "app.NpcStreakEffects.cRequestSpeech"

local bindings = {
    access = { "app.cNpcStreakEffect", "get_Access()" },
    entity = { "app.cNpcStreakEffect", "get_HunterEntity()" },
    partner = { "app.NpcAccessor", "get_PartnerController()" },
    holders = { "app.NpcAccessor", "get_HunterEntityHolders()" },
    npc = { "app.cNpcEntityExtendHunterHolders", "get_HunterNpcEntity()" },
    hunter = { "app.cNpcEntityExtendHunter", "get_HunterCharacter()" },
    target = { "app.NpcPartnerController", "get_TargetHolder()" },
    detector = { "app.NpcPartnerController", "get_CombatDetector()" },
    destination = { "app.mcNpcPartnerTargetHolder", "get_Destination()" },
    point = { "app.cEnemyBrowser", "get_ContextPos()" },
    valid = { "app.cEnemyBrowser", "get_IsCharacterValid()" },
    key = { "app.cNpcActionTargetObject", "get_ObjectKey()" },
    getObject = { "app.TargetAccessKeyUtil", "getGameObject(app.TARGET_ACCESS_KEY)" },
    object = { "app.NpcAccessor", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    position = { "via.Transform", "get_Position()" },
    angle = { "via.MathEx", "diffAngleDeg(via.Transform, via.vec3)" },
    obstacle = { "app.NpcPartnerUtil", "isInsideObstacleRange(app.NpcAccessor, app.NPC_OBSTACLE_INFO)" },
    stick = { "app.cNpcEntityExtendHunter", "setLStickFromWorldVec(via.vec3, System.Single, System.Boolean)" },
    press = { "app.cNpcEntityExtendHunter", "onButton(app.PlayerKey.PAD)" },
    camera = { "app.cNpcInputController", "get_Camera()" },
    requestSight = { "app.cNpcInputController.cNpcCamera", "get_RequestSightPos()" },
    sight = { "app.cNpcInputController.cNpcCamera", "get_SightPos()" },
    stand = { "app.CharacterBase", "get_StandState()" },
    isRiding = { "app.NpcUtil", "isPorterRiding(app.NpcAccessor)" },
    weapon = { "app.HunterCharacter", "get_IsWeaponOn()" },
    transition = { "app.NpcPartnerUtil", "isWpOnAction(app.HunterCharacter)" },
    controller = { "app.CharacterBase", "get_BaseActionController()" },
    action = { "ace.cActionController", "get_CurrentActionID()" },
    jump = { "app.cNpcEntityExtendHunter", "requestBaseAction(ace.ACTION_ID, System.Nullable`1<via.vec3>)" },
    commandHunter = { "app.cPlayerBTableCommandWork", "get_Character()" },
    flag = { "app.HunterCharacter", "checkHunterContinueFlag(app.HunterDef.CONTINUE_FLAG)" },
    porter = { "app.HunterCharacter", "get_PorterComm()" },
    context = { "app.mcPorterCommunicator", "get_Context()" },
    movement = { "app.cPorterContext", "get_MoveInfo()" },
    speed = { "app.cPorterMoveInfo", "get_SpeedLv()" },
    previous = { "app.cPorterMoveInfo", "get_PrevSpeedLv()" },
    stop = { "app.cPorterMoveInfo", "get_RequestStopType()" },
    storage = { "ace.GAElement`1<app.HunterActionDataStorage>", "get_Instance()" },
    cancelIndex = { "app.HunterActionDataStorage", "actionToCancelIndex(app.AppActionDef.LAYER, app.HunterDef.ACTION_CATEGORY, System.Int32, app.WeaponDef.TYPE)" },
    cancel = { "app.HunterCharacter", "checkCancelMotion(app.ACTION_CANCEL_INDEX, System.Boolean)" },
    forbid = { "app.cPorterContext", "checkPtContinueFlag(app.PorterDef.CONTINUE_FLAG)" },
}

local api = core.api(bindings)

local function method(key)
    return sdk.find_type_definition(bindings[key][1]):get_method(api[key])
end

local function id(value)
    return value and { category = value:get_field("_Category"), index = value:get_field("_Index") }
end

local function newValue(name)
    return ValueType.new(assert(sdk.find_type_definition(name)))
end

local function action(name)
    local td = assert(sdk.find_type_definition("app.PlayerCommonAction.SetID"))
    return assert(td:get_field(name)):get_data(nil)
end

function effects.prepare(data)
    for name in pairs(bindings) do
        assert(api[name], "Support Hunter binding " .. name)
    end

    local e = {
        boss = core.enum("app.EnemyDef.ROLE_ID", "BOSS"),
        dash = core.enum("app.PlayerKey.PAD", "DASH"),
        flying = core.enum("app.CharacterDef.STAND_STATE", "FLY"),
        stick = core.enum("app.NpcStreakEffects.cSetDodge_Action.DODGE_TYPE", "LSTICK"),
        ongoing = core.enum("app.cNpcStreakEffect.EFFECT_STATE", "CONTINUE"),
        combatFlag = core.enum("app.HunterDef.CONTINUE_FLAG", "COMBAT"),
        disabled = core.enum("app.PorterDef.CONTINUE_FLAG", "DISABLE_DISMOUNT"),
        stopped = core.enum("app.PorterDef.SPEED_LV", "STOP"),
        top = core.enum("app.PorterDef.SPEED_LV", "TOP"),
        walk = core.enum("app.PorterDef.SPEED_LV", "WALK"),
        sudden = core.enum("app.PorterDef.STOP_TYPE", "SUDDEN"),
        combat = core.enum("app.btable.PlCommand.cPorterRideDismountJudge.RESULT", "COMBAT"),
        stay = core.enum("app.btable.PlCommand.cPorterRideDismountJudge.RESULT", "STAY"),
        move = core.enum("app.btable.PlCommand.cPorterRideDismountJudge.RESULT", "MOVE"),
        jump = core.enum("app.btable.PlCommand.cPorterRideDismountJudge.RESULT", "JUMPOFF"),
        suddenStop = core.enum("app.btable.PlCommand.cPorterRideDismountJudge.RESULT", "TOPS_SUDDEN_STOP"),
        gun = core.enum("app.btable.PlCommand.cPorterRideDismountJudge.RESULT", "BOWGUN_WP_ON"),
        gunJump = core.enum("app.btable.PlCommand.cPorterRideDismountJudge.RESULT", "BOWGUN_WP_ON_JUMP"),
        base = core.enum("app.AppActionDef.LAYER", "BASE"),
        invalid = core.enum("app.WeaponDef.TYPE", "INVALID"),
        stopping = core.enum("app.NpcStreakEffects.cDismountPorter_Action.ACTION_STATE", "STOP_PORTER"),
        cancel = core.enum("app.NpcStreakEffects.cDismountPorter_Action.ACTION_STATE", "CHECK_CANCEL"),
        escape = {},
    }

    for _, key in ipairs(data.escape) do
        e.escape[#e.escape + 1] = assert(id(action(key)))
    end

    assert(#e.escape == #data.escape)
    return e
end

function effects.new(state)
    return setmetatable({ state = state, camera = {}, commands = {}, flags = {} }, mt)
end

function effects:forget(slot)
    slot.flagArm, slot.flagHunter, slot.keep, slot.noJump = nil, nil, nil, nil

    for _, map in ipairs({ self.commands, self.flags, self.camera }) do
        for key, existing in pairs(map) do
            if existing == slot then
                map[key] = nil
            end
        end
    end
end

local function role(self, slot, instance, name)
    if self.state:lookup(slot.key) ~= slot or instance:get_type_definition():get_full_name() ~= name then
        return
    end

    local access = instance:call(api.access)
    if not access or access:get_address() ~= slot.key then
        return
    end

    local entity = instance:call(api.entity)
    if entity and core.same(entity, access:call(api.holders):call(api.npc)) then
        return access, entity
    end
end

function effects:move(slot, instance, kind)
    local access, entity = role(self, slot, instance, neutral)
    if not access then
        return
    end

    local point

    if kind == "shell" or kind == "guard" then
        local obstacle = newValue("app.NPC_OBSTACLE_INFO")
        if method("obstacle"):call(nil, access, obstacle) then
            point = obstacle:get_field("Pos")
        end
    elseif kind == "run" then
        local destination = access:call(api.partner):call(api.target):call(api.destination)
        local target = destination and destination:get_field("_TargetObject")
        local object = target and method("getObject"):call(nil, target:call(api.key))
        local transform = object and object:call(api.transform)
        if not transform then
            return nil, "Support Hunter destination missing"
        end

        point = transform:call(api.position)
    else
        return
    end

    if point then
        local origin = access:call(api.object):call(api.transform):call(api.position)
        entity:call(api.stick, origin - point, 1, true)
    end

    entity:call(api.press, self.state.enums.dash)
    return self.state.enums.ongoing
end

function effects:jump(slot, instance, direction)
    local access, entity = role(self, slot, instance, dodge)
    local e = self.state.enums
    if not access or not direction or instance:get_field("_DodgeType") ~= e.stick then
        return
    end

    entity:call(api.press, e.dash)
    entity:call(api.stick, direction, 1, true)

    -- The 208-byte TARGET_STATE exceeds the SDK's method return buffer.
    local detector = access:call(api.partner):call(api.detector)
    local target = detector and detector:get_type_definition():is_a("app.mcNpcCombatDetector")
        and detector:get_field("_TargetState")
    local browser = target and target:get_field("EmBrowser")
    local hunter = entity:call(api.hunter)
    if not hunter or not browser or not browser:call(api.valid) then
        return
    end

    local transform = access:call(api.object):call(api.transform)
    local angle = method("angle"):call(nil, transform, browser:call(api.point))
    local ride = method("isRiding"):call(nil, access)
    local fire = method("transition"):call(nil, hunter)
    local current = id(hunter:call(api.controller):call(api.action))

    if self.state:canJump(slot.key, slot.target, ride, hunter:call(api.stand) == e.flying, angle,
        hunter:call(api.weapon), fire, current) then
        entity:call(api.jump, action(self.state.data.escape[1]), newValue("System.Nullable`1<via.vec3>"))
        return true
    end
end

function effects:porter(slot, instance)
    local access, entity = role(self, slot, instance, dismount)
    if not access then
        return
    end

    local phase = instance:get_field("_ActionState")
    local e = self.state.enums
    if phase ~= e.stopping and phase ~= e.cancel then
        return
    end

    local hunter = entity:call(api.hunter)
    local ik = hunter and hunter:get_field("_ArmIk")
    local arm = ik and ik:get_address()
    local address = hunter and hunter:get_address()
    if slot.flagArm and (slot.flagArm ~= arm or slot.flagHunter ~= address) then
        self:forget(slot)
    end

    local context = arm and hunter:call(api.porter):call(api.context)
    if not context then
        return
    end

    instance:set_field("_ActionState", e.cancel)
    slot.flagArm, slot.flagHunter = arm, address
    self.flags[arm] = slot
    self.commands[address] = slot
    slot.noJump = true
    slot.keep = true

    if context:call(api.forbid, e.disabled) then
        return e.ongoing
    end

    local storage = assert(method("storage"):call(nil))
    local dismount = assert(id(action("PorterDismount")))
    local index = storage:call(api.cancelIndex, e.base, dismount.category, dismount.index, e.invalid)
    if not hunter:call(api.cancel, index, false) then
        return e.ongoing
    end
end

function effects:execute(arm, phase)
    local slot = self.flags[arm]
    if slot and phase == self.state.data.keepGroup then
        slot.noJump, slot.keep = slot.keep, nil
    end
end

function effects:command(work)
    local hunter = work and work:call(api.commandHunter)
    return hunter and self.commands[hunter:get_address()]
end

function effects:judge(work, result)
    local hunter = work:call(api.commandHunter)
    local slot = hunter and self.commands[hunter:get_address()]
    local e = self.state.enums
    if not slot or not slot.noJump or self.state:lookup(slot.key) ~= slot or (result ~= e.jump and result ~= e.gunJump) then
        return result
    end

    local context = hunter:call(api.porter):call(api.context)
    local move = context and context:call(api.movement)
    if move then
        return self.state:dismount(slot.key, slot.target, result, hunter:call(api.flag, e.combatFlag),
            move:call(api.speed), move:call(api.previous), move:call(api.stop))
    end

    return result
end

local function f32(v)
    return (string.unpack("f", string.pack("f", v)))
end

function effects:aim(slot, instance)
    local access, entity = role(self, slot, instance, center)
    if access then
        instance:set_field("_IsFlickAim", false)
        local camera = entity:get_field("_InputController"):call(api.camera)
        self.camera[camera:get_address()] = slot
    end
end

function effects:aimBefore(camera)
    local slot = self.camera[camera:get_address()]
    self.camera[camera:get_address()] = nil

    if slot and self.state:lookup(slot.key) == slot then
        local request = camera:call(api.requestSight)
        if request and request:get_field("_HasValue") then
            return request:get_field("_Value")
        end
    end
end

function effects:aimAfter(camera, requested)
    if not requested then
        return
    end

    local sight = camera:call(api.sight)
    if sight and sight:get_field("_HasValue") then
        local offset = sight:get_field("_Value") - requested
        local sq = f32(f32(f32(offset.x * offset.x) + f32(offset.y * offset.y)) + f32(offset.z * offset.z))
        camera:set_field("_IsAimIn", sq <= self.state.data.aimRange ^ 2)
    end
end

function effects.canJump(self, key, target, riding, flying, angle, weaponOn, weaponTransition, current)
    local slot = self:lookup(key)
    if not slot or slot.target ~= target or riding or flying or not angle or weaponOn or weaponTransition or not current then
        return false
    end

    if not (angle < self.data.minAngle or angle > self.data.maxAngle) then
        return false
    end

    for _, id in ipairs(self.enums.escape) do
        if id.category == current.category and id.index == current.index then
            return false
        end
    end

    return true
end

function effects.dismount(self, key, target, result, combat, speed, previous, stop)
    local slot, e = self:lookup(key), self.enums
    if not slot or slot.target ~= target or not slot.noJump then
        return result
    end

    if result == e.gunJump then
        return e.gun
    end

    if result ~= e.jump then
        return result
    end

    if combat then
        return e.combat
    end

    if speed == e.stopped then
        if previous == e.top and stop == e.sudden then
            return e.suddenStop
        end

        return e.stay
    end

    return speed == e.walk and e.stay or e.move
end

return effects
