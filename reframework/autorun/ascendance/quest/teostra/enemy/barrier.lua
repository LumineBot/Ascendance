local arrays = require("ascendance.enemy.arrays")
local core = require("ascendance.core")
local data = require("ascendance.quest.teostra.data.state")
local barrier = {}

local methods = {
    random = { "via.random", "genF32()" },
    context = { "app.cEnemyContextHolder", "get_Em()" },
    browser = { "app.cEnemyContext", "get_Browser()" },
    flags = { "app.cEnemyContext", "get_ContinueFlag()" },
    angry = { "app.cEnemyContext", "get_IsAngry()" },
    condition = { "app.cEmModuleConditions", "get_Angry()" },
    sleeping = { "app.cEnemyBrowser", "get_IsSleep()" },
    selfSleep = { "app.cEnemyBrowser", "get_IsSleepSelf()" },
    index = { "app.cEnemyBrowser", "get_UniqueIndex()" },
    flag = { "ace.cSafeContinueFlagGroup", "on(System.UInt32)" },
    timeout = { "app.cEnemyActivateValueBase", "timeout()" },
    stop = { "app.cEnemyActivateValueBase", "requestTimerStop()" },
    keep = { "app.cEnemyActivateValueBase", "requestDisableDiactivate()" },
    block = { "app.cEnemyActivateValueBase", "requestDisableActivate_NoActivate()" },
    noStock = { "app.cEnemyActivateValueBase", "requestDisableActivate_NoStock()" },
    parts = { "app.cEmModuleParts", "get_DmgParts()" },
    multi = { "app.cEmModuleParts", "get_DmgMultiParts()" },
    meat = { "app.cEmModuleParts.cDamageParts", "get_MeatSlot()" },
    change = { "app.cEmModuleParts.cDamageParts", "changeMeat(app.user_data.EmParamParts.MEAT_SLOT)" },
    default = { "app.cValueHolderF_R", "get_DefaultValue()" },
    value = { "app.cValueHolderF_R", "get_Value()" },
    set = { "app.cValueHolderF_R", "set(System.Single, System.Boolean)" },
    controller = { "app.EnemyCharacter", "get_PartsController()" },
    enable = { "app.mcEnemyPartsController", "enableMultiParts(System.Int32)" },
    delta = { "via.Component", "get_DeltaTime()" },
    model = { "app.EnemyCharacter", "setModelCondition(app.EnemyDef.MCD_RESOURCE_ID, System.Guid, System.Boolean)" },
    effects = { "app.EnemyCharacter", "get_EffectController()" },
    play = { "app.cEffectController", "playEffect(app.EffectID_Common.ID, via.GameObject, app.cEffectOverwriteParams)" },
    loop = { "app.cEffectController", "playEffectLoop(app.EffectID_Common.ID, System.UInt64, via.GameObject, app.cEffectOverwriteParams)" },
    collider = { "app.EnemyCharacter", "get_RequestSetCollider()" },
    ignore = { "via.physics.RequestSetCollider", "addIgnoreTag(System.UInt32)" },
    use = { "via.physics.RequestSetCollider", "removeIgnoreTag(System.UInt32)" },
}

local api = core.api(methods)
local unique = core.enum("app.EnemyDef.MCD_RESOURCE_ID", "UNIQUE")
local hideAngry = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_ANGRY_EFFECT")
local noCancel = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_ACTION_CANCEL")
local noDamageAct = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_DAMAGE_ACTION")
local model, rng = {}, nil

local function single(value)
    return (string.unpack("<f", string.pack("<f", value)))
end

local frameSeconds = single(1 / 60)

function barrier.guid(words)
    local value = ValueType.new(sdk.find_type_definition("System.Guid"))

    for i, word in ipairs(words) do
        value:write_dword((i - 1) * 4, word)
    end

    return value
end

function barrier.prepare()
    for key in pairs(methods) do
        if not api[key] then
            return nil, "Teostra barrier binding missing " .. key
        end
    end

    if not (unique and hideAngry and noCancel and noDamageAct) then
        return nil, "Teostra barrier flags unavailable"
    end

    for name, words in pairs(data.model) do
        model[name] = barrier.guid(words)
    end

    rng = sdk.find_type_definition("via.random"):get_method(api.random)
    return true
end

function barrier.new()
    return {
        quest_rank = 3,
        barrier_level = 0,
        barrier_mode = 0,
        barrier_sealed = false,
        barrier_sealed_ready = false,
        barrier_sealed_end_ready = false,
        stay_extension = 0,
        success_dps_check = true,
        end_dps_check = false,
        enable_barrier_effect = false,
        enable_angry_effect = false,
        request_super_nova = false,
        request_level_one_barrier_act = false,
        acted_end_super_nova = false,
    }
end

local function context(b)
    return b.holder:call(api.context)
end

local function condition(ctx)
    return ctx:get_field("Conditions"):call(api.condition)
end

local function alive(ctx)
    local ai = ctx:get_field("AIStateManager")
    local current, nextState = ai:get_field("_CurrentAIStateID"), ai:get_field("_NextAIStateID")
    return current ~= 0 and current ~= 12 and nextState ~= 0 and nextState ~= 12
end

local function shell(b, ctx)
    if not alive(ctx) then
        return
    end

    local s = b.state
    local first = s.barrier_level == 1 and s.barrier_mode == 0
    local both = s.barrier_level == 2
    local collider = b.character:call(api.collider)
    collider:call(first and api.use or api.ignore, data.tags[1])
    collider:call(both and api.use or api.ignore, data.tags[2])
    collider:call((both or first) and api.use or api.ignore, data.tags[3])
end

local function meat(b, ctx)
    local s = b.state
    local slot = data.meats[s.barrier_mode + 1][s.barrier_level + 1]
    local list = ctx:get_field("Parts"):call(api.parts)
    for i = 0, arrays.length(list) - 1 do
        local part = arrays.entry(list, i)
        if part:call(api.meat) ~= 1 then
            part:call(api.change, slot)
        end
    end
end

local function change(b, name)
    b.character:call(api.model, unique, model[name], false)
end

function barrier.cool(b)
    change(b, "RED_HEAT_END")
end

local heat = { [0] = "RED_HEAT_END", "RED_HEAT", "RED_HEAT_STRONGER" }

function barrier.level(b, level)
    local s = b.state
    if s.barrier_level == level then
        return
    end

    local ctx = context(b)
    s.barrier_level = level
    meat(b, ctx)

    if level == 0 then
        s.elapsed, s.wait = 0, s.success_dps_check and data.successWait or data.wait
    end

    change(b, heat[level])
    shell(b, ctx)
end

function barrier.start(b)
    local s = b.state
    s.barrier_mode = rng:call(nil) < data.probability and 0 or 1
    barrier.level(b, data.initial)
    s.enable_barrier_effect = true
    return true
end

local breaks = { [0] = "BREAK_HEAD", "BREAK_WINGS", "BREAK_TAIL_LOST" }

function barrier.broken(b, part)
    if breaks[part] then
        change(b, breaks[part])

        if part == 2 then
            b.character:call(api.collider):call(api.ignore, data.tags[4])
        end
    end
end

local function remaining(angry)
    local timer = angry:get_field("_Timer")
    local limit = timer:get_field("_Limit")
    return single(limit - timer:get_field("_Timer")), limit, timer
end

local function adjust(angry, timer, elapsed, limit)
    timer:set_field("_Timer", elapsed)
    timer:set_field("_IsTimeOut", elapsed >= limit)
    angry:set_field("_Timer", timer)
end

function barrier.timeout(b, angryOnly)
    local ctx = context(b)
    if not angryOnly or ctx:call(api.angry) then
        local angry = condition(ctx)
        angry:call(api.timeout)
        angry:set_field("_IsSkipStateSignEnd", true)
    end
end

function barrier.enterAI(b, id)
    if id == 0 then
        barrier.cool(b)
    elseif id >= 7 and id <= 9 then
        local ctx = context(b)
        if ctx:call(api.angry) then
            local angry = condition(ctx)
            local _, limit, timer = remaining(angry)
            if limit - timer:get_field("_Timer") <= data.areaTime then
                adjust(angry, timer, single(limit - math.min(limit, data.areaTime)), limit)
                b.state.request_super_nova = false
            end
        end
    end
end

function barrier.enterAction(b, id)
    if id == 92 or id == 94 or id == 138 or id == 139 then
        local s = b.state
        s.acted_end_super_nova = true
        s.request_super_nova = false

        if id == 138 or id == 139 then
            s.success_dps_check = true
            barrier.timeout(b)
        end
    end
end

local function gauge(ctx)
    local holder = arrays.entry(ctx:get_field("Parts"):call(api.multi), 0)
    return holder, holder:call(api.default), holder:call(api.value)
end

function barrier.anger(b)
    local s = b.state
    local holder, total, value = gauge(context(b))
    local damaged = single(total - value)

    if s.success_dps_check then
        holder:call(api.set, total, false)
        s.success_dps_check = false
    else
        local rate = damaged ~= 0 and math.floor(damaged / total * 100) >= data.carry and data.reset or 100
        holder:call(api.set, single(rate / 100 * total), false)
    end

    barrier.level(b, data.angry)
    s.acted_end_super_nova = false
    s.enable_barrier_effect = true
    s.end_dps_check = false
end

function barrier.calm(b)
    local s = b.state
    barrier.level(b, s.success_dps_check and 0 or 1)
    s.barrier_mode = 1 - s.barrier_mode
    local ctx = context(b)
    meat(b, ctx)
    shell(b, ctx)

    if not s.success_dps_check then
        s.enable_barrier_effect = true
        local fx = s.barrier_mode == 1 and data.effects.blastStart or data.effects.flameStart
        b.character:call(api.effects):call(api.play, fx, nil, nil)
    end
end

function barrier.seal(b)
    local s = b.state
    if s.beforeSeal ~= nil then
        return
    end

    s.beforeSeal = s.barrier_level
    s.barrier_sealed = true
    barrier.level(b, 0)
    s.request_super_nova = false
end

function barrier.unseal(b)
    local s = b.state
    if s.beforeSeal == nil then
        return
    end

    -- The motion changes the barrier at 0x95540ea. endCore runs on sign exit (0xca78233).
    s.barrier_sealed = s.barrier_sealed_entered == true
    barrier.level(b, s.beforeSeal)

    if s.beforeSeal ~= 0 then
        s.enable_barrier_effect = true
    end

    s.beforeSeal = nil
    local ctx = context(b)
    if ctx:call(api.angry) then
        s.enable_angry_effect = false
        local holder, total, value = gauge(ctx)
        if math.floor(value / total * 100) <= data.dpsCutoff then
            value = single(value + single(data.addDps / 100 * total))
        end

        holder:call(api.set, value, false)
        local angry = condition(ctx)
        local left, limit, timer = remaining(angry)
        if left <= data.timerCutoff and limit > 0 then
            local percent = single((left + data.addTime) / limit * 100)
            local elapsed = single(limit * math.max(0, single(single(100 - percent) / 100)))
            adjust(angry, timer, elapsed, limit)
        end
    end
end

function barrier.refresh(b)
    if b.state.barrier_sealed_end_ready and b.state.barrier_sealed_entered then
        local flags = context(b):call(api.flags)
        flags:call(api.flag, noDamageAct)
        flags:call(api.flag, noCancel)
    end
end

function barrier.track(b, name, phase, props)
    local s = b.state

    if name == "AngryEffectStopTrack" then
        if phase ~= "exit" then
            if props.isAngryEffect then
                context(b):call(api.flags):call(api.flag, hideAngry)
            end

            if props.isLevel2Effect then
                s.stopLevelTwo = true
            end
        end
    elseif name == "BarrierEffectEnable" then
        if props.isAngryEffect then
            s.enable_angry_effect = props.EnableEffect
        end

        if not props.EnableEffect then
            barrier.cool(b)
        end

        s.enable_barrier_effect = props.EnableEffect
    elseif name == "AngryEnd" then
        barrier.timeout(b)
    elseif name == "EndDpsCheck" then
        s.end_dps_check = true
    else
        return nil, "Unknown Teostra barrier event " .. tostring(name)
    end

    return true
end

-- getAreaStayTimeLimit (beta 0x46ee90) adds the angry extension while condition 45 is active too.
-- setSchedule (0x493ff30) writes a new limit for each stay.
local function extend(s, ctx, extra)
    local schedule = ctx:get_field("Area"):get_field("_AreaMoveSchedule")
    local limit = schedule:get_field("_AreaStayTimeLimit")
    if limit ~= s.stay_limit then
        s.stay_extension = 0
    end

    if extra ~= s.stay_extension then
        schedule:set_field("_AreaStayTimeLimit", limit - s.stay_extension + extra)
        s.stay_extension = extra
    end

    s.stay_limit = schedule:get_field("_AreaStayTimeLimit")
end

function barrier.begin(b)
    local s, ctx = b.state, context(b)
    local angry = condition(ctx)

    if s.barrier_sealed then
        angry:call(api.block)
        angry:call(api.stop)
        ctx:call(api.flags):call(api.flag, hideAngry)
    end

    local active = ctx:call(api.angry)
    extend(s, ctx, s.barrier_sealed and not active and angry:get_field("_ExtentionAreaStayTime") or 0)

    if active and not s.acted_end_super_nova then
        local ai = ctx:get_field("AIStateManager")
        local browser = ctx:call(api.browser)
        if ai:get_field("_CurrentAIStateID") ~= 2 or browser:call(api.sleeping) or browser:call(api.selfSleep) then
            angry:call(api.stop)
        end

        angry:call(api.keep)

        if not s.request_super_nova and not s.barrier_sealed and remaining(angry) <= 0 then
            s.request_super_nova = true
        end
    end

    if not s.enable_barrier_effect then
        ctx:call(api.flags):call(api.flag, hideAngry)
    end

    if active and not s.success_dps_check and not s.end_dps_check and not s.barrier_sealed then
        b.character:call(api.controller):call(api.enable, 0)
    end

    if s.barrier_level == 0 and not s.barrier_sealed then
        angry:call(api.noStock)

        if s.wait then
            s.elapsed = single(s.elapsed + single(b.character:call(api.delta) * frameSeconds))
            if s.elapsed >= s.wait then
                s.wait = nil
                s.request_level_one_barrier_act = true
            end
        end
    end

    return true
end

function barrier.late(b)
    local s, ctx = b.state, context(b)
    local blocked = s.barrier_level == 2 and s.stopLevelTwo
    s.stopLevelTwo = false

    if blocked or s.barrier_sealed or not s.enable_barrier_effect or s.barrier_level == 0 or not alive(ctx) then
        return true
    end

    local effect = s.barrier_mode == 1 and data.effects.blast or data.effects.flame

    if s.barrier_level == 2 and s.enable_angry_effect then
        effect = data.effects.levelTwo
    end

    local index = ctx:call(api.browser):call(api.index)
    b.character:call(api.effects):call(api.loop, effect, index, nil, nil)
    return true
end

return barrier
