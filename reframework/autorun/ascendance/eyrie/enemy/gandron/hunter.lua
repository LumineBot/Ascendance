local core = require("ascendance.core")
local motions = require("ascendance.motions")
local refs = require("ascendance.eyrie.refs")
local move = require("ascendance.eyrie.enemy.gandron.move")
local sync = require("ascendance.eyrie.enemy.gandron.sync")
local commands = require("ascendance.eyrie.enemy.gandron.commands")
local config = require("ascendance.eyrie.data.eyrie").gimmick.gandron.hunter
local M = {}

local API = core.api {
    object = { "via.Component", "get_GameObject()" },
    valid = { "via.Component", "get_Valid()" },
    hunter = { "app.cHunterActionBase", "get_Chara()" },
    arg = { "app.cHunterActionBase", "get_ActionArg()" },
    aim = { "app.cHunterActionArg", "get_IsAimAttack()" },
    sight = { "app.cHunterActionArg", "get_StartSightPos()" },
    target = { "app.cHunterActionArg", "get_StartShootTargetPos()" },
    mark = { "app.cHunterActionArg", "setMarkedVec3(via.vec3, System.Int32)" },
    turn = { "app.HunterCharacter", "startAngleYRotator(System.Single, System.Single, app.mcAngleYRotator.SET_TYPE, via.curve.EaseType, System.Boolean)" },
    warp = { "app.HunterCharacter", "requestPhantomWarp(via.vec3, System.Nullable`1<via.Quaternion>, System.Single, "
        .. "System.Nullable`1<ace.mcPhantomWarp.OPTION>)" },
    cast = { "app.AppRaycastManager", "castRayImmediate(app.RAY_CAST_TYPE, via.vec3, via.vec3, System.Action`1<via.physics.CastRayResult>)" },
    ground = { "app.CharacterBase", "castRayGround(via.vec3, System.Single, System.Nullable`1<System.Single>, System.Nullable`1<app.RAY_CAST_TYPE>)" },
    count = { "via.physics.CastRayResult", "get_NumContactPoints()" },
    hit = { "via.physics.CastRayResult", "getContactPoint(System.UInt32)" },
    joint = { "via.Transform", "getJointByName(System.String)" },
    facing = { "via.Transform", "get_AxisZ()" },
    button = { "app.HunterCharacter", "get_ActBtnHit()" },
    current = { "app.ActBtnHitController", "get_CurrentBtnInfo()" },
    fail = { "app.ActBtnHitController", "failedBtn()" },
    decide = { "app.GUIManager", "playGUI020001Decide(via.GameObject)" },
    ending = { "app.GUIManager", "playGUI020001EndMotion(via.GameObject)" },
    dither = { "app.CameraManager", "get_Dither()" },
    request = { "app.mcCamSys_DitherDepth", "request(app.mcCamSys_DitherDepth.REQUEST_LAYER_PRIORITY, app.CameraDef.DITHER_SET_ID_Fixed)" },
    camera = { "app.cHunterContext", "get_CameraRequest()" },
    flag = { "app.cHunterCameraRequest", "onFlag(app.cHunterCameraRequest.FLAG)" },
    skill = { "app.HunterCharacter", "get_ASkillController()" },
    attack = { "app.mcActiveSkillController", "attackRequest()" },
    mot = { "app.HunterCharacter", "get_HunterMot()" },
    group = { "app.HunterCharacter.cMotionSupporter", "setHunterMotGroup_Stance(System.UInt64, ace.AceUtil.DIR2_LR, System.Int32, System.Int32)" },
    sequence = { "app.HunterCharacter.cMotionSupporter", "get_BaseBasicMotionSeq()" },
    trigger = { "app.motion_track.HunterBasic", "get_ActionTrg1()" },
}

local PICK = core.enum("app.ActBtnCategory.TYPE", "BARREL_PICK")
local NORMAL = core.enum("ace.ActionDef.ENTER_RESULT", "NORMAL")
local SKIP = core.enum("ace.ActionDef.ENTER_RESULT", "SKIP_UPDATE")
local CONTINUE = core.enum("ace.ActionDef.UPDATE_RESULT", "CONTINUE")
local END = core.enum("ace.ActionDef.UPDATE_RESULT", "END")
local TERRAIN = core.enum("app.RAY_CAST_TYPE", "TERRAIN_PLAYER")
local OVERWRITE = core.enum("app.mcAngleYRotator.SET_TYPE", "OVERWRITE")
local CUBIC = core.enum("via.curve.EaseType", "OutCubic")
local PLAYER = core.enum("app.mcCamSys_DitherDepth.REQUEST_LAYER_PRIORITY", "PLAYER_ACTION")
local WIDE = core.enum("app.CameraDef.DITHER_SET_ID_Fixed", "STAGE_WIDE")
local NO_DOF = core.enum("app.cHunterCameraRequest.FLAG", "DISABLE_AIM_DOF")
local lift, idle, put = 0x29f8bd3f71ea, 0x28061976ee65, 0x26354f7b66c3

local actions = {
    Pick = "app.PlayerCommonAction.cBarrelBombLPick",
    Lift = "app.PlayerCommonAction.cBarrelBombLLift",
    LiftPutAway = "app.PlayerCommonAction.cBarrelBombLLiftPutAway",
    LiftEnd = "app.PlayerCommonAction.cBarrelBombLLiftEnd",
    Throw = "app.PlayerCommonAction.cBarrelBombLThrow",
}

local callbacks, current, bank
local prepared
local owned = {}

local function transform(hunter)
    return hunter:call(core.API.character_object):call(core.API.object_transform)
end

local function pending(hunter)
    local buttons = hunter and hunter:call(API.button)
    local info = buttons and buttons:call(API.current)
    if not info or info:get_field("_Category") ~= PICK then
        return
    end

    local object = info:get_field("_TargetObject")
    local handle = object and callbacks.lookup(object)
    if not handle then
        return
    end

    if current or not info:get_field("_IsEnableAccess") or not hunter:call(core.API.is_master) or not hunter:call(core.API.is_user) then
        return nil, true
    end

    return handle, true
end

local function active(hunter)
    if current and core.same(hunter, current.hunter) then
        return current.handle
    end
end

local function unload_bank(s)
    local motion = s.motion
    if motion:call(API.valid) and motion:call(core.API.bank_count) == s.slot + 1 and core.same(motion:call(core.API.get_bank, s.slot), s.entry) then
        motion:call(core.API.set_bank_count, s.slot)
        motion:call(core.API.setup_banks)
    end
end

local function clear_bank()
    if bank then
        core.guard("Gandron motion bank", unload_bank, bank)
        refs.release(bank)
        bank = nil
    end
end

local function load_bank(hunter)
    local motion = hunter:call(core.API.motion_component)
    if not motion then
        return
    end

    if bank and not core.same(bank.motion, motion) then
        clear_bank()
    end

    local count = motion:call(core.API.bank_count)

    if not core.attach_bank(motion, config.bank, true) then
        return
    end

    if motion:call(core.API.bank_count) == count + 1 then
        if bank then
            refs.release(bank)
        end

        bank = { refs = {}, slot = count }
        bank.motion = refs.hold(bank, motion)
        bank.entry = refs.hold(bank, motion:call(core.API.get_bank, count))
    end

    return true
end

local function group(s, key)
    s.hunter:call(API.mot):call(API.group, key, -1, 0, -1)
end

local function trigger(s)
    local sequence = s.hunter:call(API.mot):call(API.sequence)
    return sequence and sequence:call(API.trigger)
end

local function nullable(name, value)
    local type_name = "System.Nullable`1<" .. name .. ">"
    local n = ValueType.new(sdk.find_type_definition(type_name))

    if value ~= nil then
        n:set_field("_HasValue", true)
        n:set_field("_Value", value)
    end

    return n
end

-- cGm043Pick.doEnter (0x93c5234) only moves the hunter if both rays allow it.
local function align(s)
    local t = transform(s.hunter)
    local from = t:call(core.API.transform_position)
    local origin = s.object:call(core.API.object_transform):call(core.API.transform_position)
    local dir = origin - from
    local length = dir.x * dir.x + dir.z * dir.z
    if length < 0.001 then
        dir = t:call(API.facing)
    else
        length = math.sqrt(length)
        dir = Vector3f.new(dir.x / length, 0, dir.z / length)
    end

    local x, y, z = table.unpack(config.offset)
    local horizontal = math.sqrt(dir.x * dir.x + dir.z * dir.z)
    local right = horizontal > 0 and x / horizontal or 0
    local to = origin + Vector3f.new(dir.z * right + dir.x * z, y + dir.y * z, dir.z * z - dir.x * right)
    local start = from + Vector3f.new(0, 1, 0)
    local manager = sdk.get_managed_singleton("app.AppRaycastManager")
    local ray = manager and manager:call(API.cast, TERRAIN, start, to, nil)
    local target = from

    if ray and ray:call(API.count) == 0 then
        local over = Vector3f.new(to.x, start.y, to.z)
        local ground = s.hunter:call(API.ground, over, 2.0, nullable("System.Single", 2.0), nullable("app.RAY_CAST_TYPE"))
        if ground and ground:call(API.count) > 0 then
            target = ground:call(API.hit, 0):get_field("Position")
        end
    end

    local scale = math.sqrt(2 * (1 + dir.z))
    local facing = dir.z >= -0.9998999834060669 and Quaternion.new(scale * 0.5, -dir.y / scale, dir.x / scale, 0) or Quaternion.new(0, 0, 1, 0)
    local option = nullable("ace.mcPhantomWarp.OPTION")
    option:write_byte(0, 1)
    option:write_byte(0x14, 1)
    option:write_dword(0x18, 1)
    option:write_byte(0x1c, 1)
    option:write_byte(0x1d, 1)
    s.hunter:call(API.warp, target, nullable("via.Quaternion", facing), config.adjust, option)
end

-- cGm043Throw.startThrow (0xa5cf631).
local function start_throw(s, action)
    motions.set(s, config.motion)
    local arg = action:call(API.arg)
    if arg and arg:call(API.aim) then
        local sight, target = arg:call(API.sight), arg:call(API.target)
        if sight and sight:get_field("_HasValue") and target and target:get_field("_HasValue") then
            local dir = sight:get_field("_Value") - s.object:call(core.API.object_transform):call(core.API.transform_position)
            arg:call(API.mark, dir, 0)
            arg:call(API.mark, target:get_field("_Value"), 1)
            local angle = require("ascendance.kit").angle_to(s, dir)
            s.hunter:call(API.turn, angle, 0.5, OVERWRITE, CUBIC, false)
        end
    end

    local gui = sdk.get_managed_singleton("app.GUIManager")
    if gui then
        gui:call(API.decide, s.hunter:call(core.API.character_object))
    end
end

local function finish(s)
    if current ~= s then
        return
    end

    current = nil
    commands.reset()
    move.reset()
    core.guard("Gandron carry", sync.release, s)

    if s.root ~= nil then
        core.guard("Gandron sub action", core.set_root_sub, s.throw, s.root)
    end

    if s.claimed and not s.released then
        core.guard("Gandron cancel", callbacks.cancel, s.handle, s.hunter)
    end

    refs.release(s)
end

local function valid(s)
    return current == s and s.claimed and not s.released and callbacks.valid(s.handle, s.hunter)
end

local function drop(s, how)
    if valid(s) and s.handle.held then
        if how == config.thrown then
            local skill = s.hunter:call(API.skill)
            if skill then
                skill:call(API.attack)
            end
        end

        s.released = callbacks.release(s.handle, s.hunter, how, nil, nil) == true
        if s.released then
            sync.release(s)
        end

        if s.released and how == config.thrown and s.hunter:call(core.API.is_user) then
            local gui = sdk.get_managed_singleton("app.GUIManager")
            if gui then
                gui:call(API.ending, s.hunter:call(core.API.character_object))
            end
        end
    end
end

local function pickup(s)
    if not callbacks.claim(s.handle, s.hunter) then
        return SKIP
    end

    s.claimed = true
    s.object = refs.hold(s, s.handle.gimmick:call(API.object))
    s.throw = refs.hold(s, core.action(s.hunter, 0, config.actions.Throw))
    s.root = core.root_sub(s.throw)
    if s.root == nil or not load_bank(s.hunter) or not core.set_root_sub(s.throw, 0) then
        return SKIP
    end

    align(s)
    group(s, lift)
    return NORMAL
end

local function enter(s, kind, action)
    if kind == "Pick" then
        return pickup(s)
    end

    if not valid(s) or not s.handle.held then
        return SKIP
    end

    if kind == "Lift" then
        group(s, idle)
    elseif kind == "Throw" then
        start_throw(s, action)
    elseif kind == "LiftEnd" then
        group(s, put)
    else
        drop(s, config.placed)
        return SKIP
    end

    return NORMAL
end

local function pickup_camera(hunter)
    if hunter:call(core.API.is_user) then
        local manager = sdk.get_managed_singleton("app.CameraManager")
        local dither = manager and manager:call(API.dither)
        if dither then
            dither:call(API.request, PLAYER, WIDE)
        end

        local context = hunter:call(core.API.hunter_context)
        local request = context and context:call(API.camera)
        if request then
            request:call(API.flag, NO_DOF)
        end
    end
end

local function update(s, kind)
    if not s.released and not valid(s) then
        return END
    end

    sync.update(s)

    if kind ~= "Pick" and not s.released then
        move.update(s.hunter)
    end

    if kind == "Pick" then
        pickup_camera(s.hunter)

        if not s.handle.held and trigger(s) then
            local joint = transform(s.hunter):call(API.joint, "R_Wep")
            if not joint or not callbacks.attach(s.handle, s.hunter, joint, nil) or not sync.attach(s) then
                finish(s)
                return END
            end
        end

        if not s.loop and motions.over(s) then
            if not s.handle.held then
                return END
            end

            group(s, idle)
            s.loop = true
        end
    elseif kind == "Throw" or kind == "LiftEnd" then
        if not s.released and trigger(s) then
            drop(s, kind == "Throw" and config.thrown or config.placed)
        end

        if motions.over(s) then
            return END
        end
    end

    return CONTINUE
end

local function exit(s, kind)
    if s ~= current then
        return
    end

    if kind == "Pick" or kind == "Lift" then
        if s.handle.held and valid(s) then
            return
        end

        local hit = s.hunter:call(API.button)
        if kind == "Lift" and hit and s.hunter:call(core.API.is_master) then
            hit:call(API.fail)
        end
    elseif kind == "Throw" or kind == "LiftEnd" then
        -- Both doExit paths release even when interrupted before ActionTrg1.
        drop(s, kind == "Throw" and config.thrown or config.placed)
    end

    finish(s)
end

local function begin(kind, action)
    local hunter = action:call(API.hunter)
    if not hunter then
        return
    end

    if kind == "Pick" then
        local handle = commands.pick(hunter)
        if handle then
            local s = { handle = handle, refs = {} }
            s.hunter = refs.hold(s, hunter)
            current = s
            return s
        end
    elseif active(hunter) then
        return current
    end
end

local function dispatch(kind, phase, action)
    local id = action:get_address()
    local s = owned[id]

    if phase == "enter" then
        s = begin(kind, action)
        owned[id] = s

        if not s then
            return
        end

        local result = core.guard("Gandron " .. kind, enter, s, kind, action)
        if result ~= NORMAL then
            finish(s)
            return SKIP
        end

        return NORMAL
    end

    if s == nil then
        return
    end

    if phase == "exit" then
        owned[id] = nil

        if s and s == current then
            exit(s, kind)
        end

        return true
    end

    return s and s == current and update(s, kind) or END
end

local function hook(kind, phase, method)
    local action_type = sdk.find_type_definition(actions[kind])
    sdk.hook(action_type:get_method(method), function(args)
        if not current and not next(owned) and not commands.pending() then
            return
        end

        local action = sdk.to_managed_object(args[2])
        local id = action:get_address()
        local taken = owned[id] ~= nil and phase ~= "enter"
        local result = core.guard("Gandron " .. phase, dispatch, kind, phase, action)
        if result ~= nil or taken or owned[id] ~= nil then
            if phase ~= "exit" then
                thread.get_hook_storage().result = result or (phase == "enter" and SKIP or END)
            end

            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end, function(ret)

        if not next(owned) then
            return ret
        end

        local result = thread.get_hook_storage().result
        return result and sdk.to_ptr(result) or ret
    end)
end

local function owner(action)
    if current then
        local hunter = action:call(API.hunter)
        return active(hunter) and hunter
    end
end

local function moving(_, hunter)
    return active(hunter) ~= nil and valid(current) and current.handle.held == true
end

local function update_move(action, hunter)
    if not moving(action, hunter) then
        return false
    end

    sync.update(current)
    return true
end

function M.install(handlers)
    callbacks = handlers

    for kind in pairs(actions) do
        hook(kind, "enter", "doEnter()")
        hook(kind, "update", "doUpdate()")
        hook(kind, "exit", "doExit()")
    end

    move.install(config.movement, {
        carrying = function() return current ~= nil end,
        claim = owner,
        enter = moving,
        update = update_move,
        exit = function() end,
    })

    commands.install(pending, active, handlers.has_target)
end

function M.update()
    if not prepared then
        prepared = true
        core.resource("via.motion.MotionBankResource", config.bank)
    end

    if not current then
        return
    end

    local player = core.player
    if not player or not active(player.hunter) then
        return M.reset()
    end

    local category, id = core.live_action(player.hunter)
    if category == 0 then
        for _, index in pairs(config.actions) do
            if id == index then
                return
            end
        end
    end

    finish(current)
end

function M.reset()
    prepared = nil

    if current then
        finish(current)
    else
        commands.reset()
        move.reset()
    end

    for id in pairs(owned) do
        owned[id] = false
    end

    clear_bank()
end

return M
