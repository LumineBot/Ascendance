local core = require("ascendance.core")
local mode = require("ascendance.player.wpgun.mode")
local data = require("ascendance.data.wp12")
local slinger = require("ascendance.quest.common.support.slinger")
local effectHook = require("ascendance.quest.common.support.effect")
local switch = {}

local bindings = {
    finish = { "app.NpcStreakEffects.cSetHunterActionBase", "doEffectExit()" },
    state = { "app.NpcStreakEffects.cSetHunterActionBase", "get_ActionState()" },
    current = { "app.NpcStreakEffects.cHunterActionBase", "getCurActionID(System.Boolean)" },
    param = { "app.NpcStreakEffects.cSetWeaponOn_Action", "get_Param()" },
    kind = { "app.NpcStreakEffects.cSetWeaponOn_ActionParam", "get_Type()" },
    action = { "app.user_data.NpcStreakActionData", "get_ActionEffectParam()" },
    value = { "app.user_data.NpcStreakActionData.cNpcStreakEffectHolder", "get_Param()" },
    access = { "app.cNpcStreakEffect", "get_Access()" },
    entity = { "app.cNpcStreakEffect", "get_HunterEntity()" },
    hunter = { "app.cNpcEntityExtendHunterBase", "get_HunterCharacter()" },
    keep = { "app.cNpcEntityExtendHunter", "enableKeepCommand(app.PlayerCommand.TYPE)" },
    cancel = { "app.cNpcEntityExtendHunter", "enableCancelCommand(app.PlayerCommand.TYPE)" },
    object = { "via.Component", "get_GameObject()" },
    transform = { "via.GameObject", "get_Transform()" },
    delta = { "via.Component", "get_DeltaTime()" },
    enter = { "app.WpCommonActions.cWpSpOn", "doEnter()" },
    update = { "app.WpCommonActions.cWpSpOn", "doUpdate()" },
    leave = { "app.HunterCharacter", "doBaseActionExit(ace.ACTION_ID, System.Boolean)" },
    prev = { "ace.cActionController", "get_PrevAction()" },
    next = { "ace.cActionController", "get_NextActionID()" },
    owner = { "app.cHunterActionBase", "get_Chara()" },
    gun = { "app.HunterCharacter", "get_Weapon()" },
    flag = { "app.HunterCharacter", "onWeaponContinueFlag(app.WeaponDef.CONTINUE_FLAG)" },
    take = { "app.Weapon", "moveAccessoryToHunter()" },
    place = { "app.Weapon", "moveAccessoryFromHunter(System.UInt32, System.UInt32)" },
    energy = { "app.cHunterWp12Handling", "get_IsEnergyMode()" },
    begin = { "app.cHunterWp12Handling", "beginEnergyMode()" },
    parts = { "app.cHunterWp12Handling", "requestEnergyPartsState(app.Wp12Def.ENERGY_PARTS_STATE, System.Boolean)" },
    info = { "ace.MotionUtil", "getMotionInfo(via.motion.Motion, System.UInt32, System.UInt32)" },
    bank = { "via.motion.MotionInfo", "get_BankID()" },
    id = { "via.motion.MotionInfo", "get_MotionID()" },
    frames = { "via.motion.MotionInfo", "get_MotionEndFrame()" },
    name = { "via.motion.MotionInfo", "get_MotionName()" },
}

local api = core.api(bindings)
local rosso = core.enum("app.NpcDef.ID", "NPC101_00_030")
local hbg = core.enum("app.WeaponDef.TYPE", "HEAVY_BOWGUN")
local sp = core.enum("app.NpcStreakEffects.cSetWeaponOn_ActionParam.TYPE", "SP_ON")
local wp = core.enum("app.HunterDef.ACTION_CATEGORY", "WEAPON_COMMON")
local draw = core.enum("app.WpCommonAction.ID", "WP_SP_ON")
local held = core.enum("app.PlayerCommand.TYPE", "KEEP_ATTACK_01")
local special = core.enum("app.PlayerCommand.TYPE", "WEAPON_SP_ON")
local category = core.enum("app.HunterDef.ACTION_CATEGORY", "WEAPON")
local toggle = core.enum("app.Wp12SubAction.ID", "CHANGE_ENERGY_MODE")
local idle = core.enum("app.Wp12Def.ENERGY_PARTS_STATE", "IDLE")
local lock = core.enum("app.WeaponDef.CONTINUE_FLAG", "WPGUN_DISABLE_SHOOT")
local block = core.enum("app.WeaponDef.CONTINUE_FLAG", "WP12_DISABLE_AUTO_GUARD")
local check = core.enum("app.NpcStreakEffects.cSetHunterActionBase.ACTION_STATE", "CHECK_COMMAND")
local errorState = core.enum("app.NpcStreakEffects.cSetHunterActionBase.ACTION_STATE", "ERROR")
local ended = core.enum("ace.ActionDef.UPDATE_RESULT", "END")
local running = core.enum("app.cNpcStreakEffect.EFFECT_STATE", "CONTINUE")
local failed = core.enum("app.cNpcStreakEffect.EFFECT_STATE", "ERROR")
local slots, hooks = {}, {}
local claims = setmetatable({}, { __mode = "k" })
local target, clip = 60, data.motions[60]
local motionInfo

local function exact(id, category, index)
    return id and id:get_field("_Category") == category and id:get_field("_Index") == index
end

local function changing(hunter)
    local sub = hunter:call(core.API.sub_controller)
    return sub and (exact(sub:call(core.API.current_action), category, toggle)
        or exact(sub:call(api.next), category, toggle))
end

local function checkMotion(motion)
    local info = motion and motionInfo:call(nil, motion, data.bank, target)
    return info and info:call(api.bank) == data.bank and info:call(api.id) == target
        and info:call(api.name) == clip.name and info:call(api.frames) == clip.frames
end

local function match(effect)
    if not next(slots) or effect:get_type_definition():get_full_name() ~= bindings.param[1] then
        return
    end

    local param = effect:call(api.param)
    local access = param and effect:call(api.access)
    local actor = slinger.actor(access)
    if actor and actor.id == rosso and core.same(slots[actor.row], param) then
        local entity = effect:call(api.entity)
        local hunter = entity and entity:call(api.hunter)
        if hunter and hunter:call(core.API.is_user) == false and hunter:call(core.API.weapon_type) == hbg then
            return actor, hunter, entity, access
        end
    end
end

local function valid(s, hunter)
    if not s or slinger.current(s.address) ~= s.actor or not core.same(slots[s.actor.row], s.param)
        or s.hunter ~= hunter:get_address() or hunter:call(core.API.is_user) ~= false
        or hunter:call(core.API.weapon_type) ~= hbg then
        return
    end

    local handling, gun = hunter:call(core.API.handling), hunter:call(api.gun)
    if handling and handling:get_address() == s.handling and gun and gun:get_address() == s.gun then
        return handling, gun
    end
end

local function f32(n)
    return (string.unpack("<f", string.pack("<f", n)))
end

local tick = f32(1 / 60)

-- Beta 0x61113d6 keeps both commands. The base game also sets both cancel bits.
local function input(s, entity, access)
    if access then
        local transform = access:call(api.object):call(api.transform)
        s.time = f32(s.time + f32(transform:call(api.delta) * tick))
    end

    if s.time < 1 then
        entity:call(api.keep, special)
        entity:call(api.keep, held)
        entity:call(api.cancel, special)
        entity:call(api.cancel, held)
    end
end

local function stop(effect)
    effect:set_field("_ActionState", errorState)
    return failed
end

local function advance(effect, actor, hunter, entity, access, saved)
    local key = hunter:get_address()
    local s = claims[actor]
    if s and not valid(s, hunter) then
        claims[actor], s = nil, nil
    end

    local state = effect:call(api.state)
    if state > check then
        return
    end

    if state < check then
        if s and s.action then
            return
        end

        local motion = hunter:call(core.API.motion_component)
        local handling, gun = hunter:call(core.API.handling), hunter:call(api.gun)
        if not (handling and handling:get_type_definition():is_a(bindings.begin[1]) and gun and checkMotion(motion)) then
            return stop(effect)
        end

        saved.request = { actor = actor, hunter = key, address = actor.holder:get_address(), param = slots[actor.row],
            effect = effect:get_address(), handling = handling:get_address(), gun = gun:get_address(), time = 0 }
        saved.effect, saved.entity = effect, entity
        return
    end

    if not s or s.actor ~= actor or s.effect ~= effect:get_address() then
        return stop(effect)
    end

    -- Beta 0x4cc91a and 0x4cc938 require both the right action and energy mode.
    local id = effect:call(api.current, true)
    if exact(id, wp, draw) then
        if hunter:call(core.API.handling):call(api.energy) then
            return
        end

        effect:set_field("_CompareActionID", id)
    else
        local prior = effect:get_field("_CompareActionID")
        if not exact(id, prior:get_field("_Category"), prior:get_field("_Index")) then
            if not s.action then
                claims[actor] = nil
            end

            return stop(effect)
        end
    end

    input(s, entity, access)
    return running
end

local function complete(s, handling, gun, leaving)
    if not s.changed then
        handling:call(api.begin)
        s.changed = true
    end

    if not leaving then
        handling:call(api.parts, idle, false)
    end

    if s.detached then
        gun:call(api.place, 0, 0)
        s.detached = false
    end

    if leaving then
        handling:call(api.parts, idle, false)
    end
end

local function start(action, hunter, s, saved)
    if s.action or not mode.drawing({ hunter = hunter })
        or not checkMotion(hunter:call(core.API.motion_component)) then
        return
    end

    saved.action = action
    saved.original = action:get_field("_WpOnSp_StartMotionID")
    action:set_field("_WpOnSp_StartMotionID", data.bank << 12 | target)
    s.action = action:get_address()
end

-- Beta 0x102bb1a consumes ActionTrg1 and ReloadTrg on this motion.
local function update(s, hunter, handling, gun)
    if changing(hunter) then
        return ended
    end

    hunter:call(api.flag, block)
    local layer = hunter:call(core.API.motion_component):call(core.API.layer, 0)
    if layer:call(core.API.layer_bank) == data.bank and layer:call(core.API.layer_motion) == target then
        local frame = layer:call(core.API.layer_frame)
        if not s.taken and frame >= clip.trigger.ActionTrg1[1] then
            gun:call(api.take)
            s.taken, s.detached = true, true
        end

        if not s.changed and frame >= clip.trigger.ReloadTrg[1] then
            complete(s, handling, gun)
        end
    end

    if not s.changed then
        hunter:call(api.flag, lock)
    end
end

local function find(hunter)
    if hunter then
        local key = hunter:get_address()

        for _, claim in pairs(claims) do
            if claim.hunter == key then
                local handling, gun = valid(claim, hunter)
                if handling then
                    return claim, handling, gun
                end
            end
        end
    end
end

local function before(key, args)
    if not next(slots) or key ~= "effect" and not next(claims) then
        return
    end

    local obj = sdk.to_managed_object(args[2])
    local saved = thread.get_hook_storage()

    if key == "effect" or key == "finish" then
        local actor, hunter, entity, access = match(obj)
        if not actor then
            return
        end

        if key == "finish" then
            local s = claims[actor]
            if s and s.hunter == hunter:get_address() and s.effect == obj:get_address() and not s.action then
                claims[actor] = nil
            end

            return
        end

        saved.row = actor.row
        saved.row.depth = saved.row.depth + 1
        local ok, value = pcall(advance, obj, actor, hunter, entity, access, saved)
        if not ok then
            saved.request = nil
            core.fail("Rosso energy draw", value)
            value = stop(obj)
        end

        saved.value = value
        if saved.value ~= nil then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end

        return
    end

    local exit = key == "leave"
    if not exit and obj:get_type_definition():get_full_name() ~= "app.Wp12Action.cWpSpOn" then
        return
    end

    local hunter = exit and obj or obj:call(api.owner)
    local s, handling, gun = find(hunter)
    if not handling then
        return
    end

    saved.row = s.actor.row
    saved.row.depth = saved.row.depth + 1

    if exit then
        local prev = hunter:call(core.API.base_controller):call(api.prev)
        if s.action and prev and s.action == prev:get_address() then
            claims[s.actor] = nil

            if not changing(hunter) then
                complete(s, handling, gun, true)
            end
        end
    elseif key == "enter" then
        start(obj, hunter, s, saved)
    elseif s.action == obj:get_address() then
        saved.value = update(s, hunter, handling, gun)
        if saved.value ~= nil then
            return sdk.PreHookResult.SKIP_ORIGINAL
        end
    end
end

local function after(saved, value)
    if saved.action then
        saved.action:set_field("_WpOnSp_StartMotionID", saved.original)
    elseif saved.request and saved.effect:call(api.state) == check then
        local s = saved.request
        claims[s.actor] = s
        input(s, saved.entity)
    elseif saved.value ~= nil then
        return sdk.to_ptr(saved.value)
    end

    return value
end

local function post(value)
    local saved = thread.get_hook_storage()
    if saved.row then
        local result = core.guard("Rosso energy draw", after, saved, value)
        saved.row.depth = saved.row.depth - 1
        return result or value
    end

    return value
end

function switch.install()
    assert(rosso and hbg and sp and wp and draw and held and special and category and toggle and idle and lock and block)
    assert(ended and check and errorState and running and failed)
    assert(data.bank == 520 and clip.name == "wpEX12_00_060" and clip.frames == 124)
    assert(clip.trigger.ActionTrg1[1] == 0 and clip.trigger.ReloadTrg[1] == 62)

    for key in pairs(bindings) do
        assert(api[key], key)
    end

    motionInfo = assert(sdk.find_type_definition(bindings.info[1]):get_method(api.info))

    if not hooks.effect then
        hooks.effect = assert(effectHook.register({ [bindings.param[1]] = true }, slots, function(args)
            return before("effect", args)
        end, post))
    end

    for _, key in ipairs({ "finish", "enter", "update", "leave" }) do
        if not hooks[key] then
            local method = assert(sdk.find_type_definition(bindings[key][1]):get_method(api[key]))
            sdk.hook(method, function(args) return core.guard("Rosso energy draw", before, key, args) end, post)
            hooks[key] = true
        end
    end

    return true
end

function switch.prepare(row, inputs)
    assert(hooks.leave and not slots[row] and row.depth == 0)
    local param = inputs.cbtwp12_wpswitchon_streakaction:call(api.action):call(api.value)
    assert(param:get_type_definition():is_a(bindings.kind[1]) and param:call(api.kind) == sp)
    slots[row] = param
    return true
end

function switch.cleanup(row)
    if row.depth ~= 0 then
        return false
    end

    for key, s in pairs(claims) do
        if s.actor.row == row then
            claims[key] = nil
        end
    end

    slots[row] = nil
    return true
end

return switch
