local core = require("ascendance.core")
local refs = require("ascendance.enemy.refs")
local arrays = require("ascendance.enemy.arrays")
local circling = {}
local active, resolve
local hooks = {}
local settingType = "app.mcCam_OfsCombat.cSetting"

local bindings = {
    score = { "app.cCombatCameraSelector", "getScore(app.cEnemyBrowser, app.mcCam_OfsCombat.cSetting)" },
    distance = { "app.mcCam_OfsCombat", "getDistanceEm()" },
    pack = { "app.user_data.EmCameraParamPackList", "getParam(System.Guid)" },
    combat = { "app.cEmCameraParamPack", "get_CombatOffsetParam()" },
    rate = { "app.mcCam_OfsCombat.cSetting", "getDistanceRate(System.Single, System.Int32)" },
    target = { "app.cEnemyBrowser", "get_ThisTargetAccessKey()" },
    resolve = { "app.TargetAccessKeyUtil", "getEnemyManageInfo(app.TARGET_ACCESS_KEY, System.Boolean)" },
    valid = { "app.cEnemyManageInfo", "get_ContextValid()" },
    browser = { "app.cEnemyManageInfo", "get_Browser()" },
    context = { "app.cEnemyManageInfo", "get_Context()" },
    enemy = { "app.cEnemyContextHolder", "get_Chara()" },
    player = { "app.CharacterBase", "get_CharaContext()" },
    area = { "app.cCharacterContext", "get_FieldAreaInfo()" },
    overlap = { "app.cFieldAreaInfo", "checkInSameArea(app.cFieldAreaInfo)" },
}

local api = core.api(bindings)

-- CameraUtil.isForceInRange at 0x3d40e0 checks SPECIAL_CIRCLING and the merged combat areas.
local function forced(s, browser, hunter)
    local holder = browser and browser:get_field("_Context")
    local row = holder and s.byHolder[holder:get_address()]
    if not hunter or not row or not row.member or row.member.CurrentUniqueInterruptType ~= 2
        or not row.info or not row.character or not core.same(row.holder, holder) or not row.owns(row.character)
        or not s.spec.playing() or not s.spec.owns(holder) then
        return false
    end

    local info = resolve:call(nil, browser:call(api.target), false)
    if not info or not core.same(row.info, info) or not info:call(api.valid)
        or not core.same(info:call(api.context), holder) or not core.same(info:call(api.browser), browser) then
        return false
    end

    local enemy = holder:call(api.enemy)
    local player = hunter:call(api.player)
    local here = player and player:call(api.area)
    local there = enemy and enemy:call(api.area)
    return here and there and here:call(api.overlap, there)
end

local function begin(t, args, score)
    local camera = sdk.to_managed_object(args[2])
    if not score and not camera:get_field("_IsAdjustRange") then
        return
    end

    local browser, hunter, setting

    if score then
        browser = sdk.to_managed_object(args[3])
        hunter = camera:get_field("_Hunter")
        setting = sdk.to_managed_object(args[4])
    else
        browser = camera:get_field("_TargetEnemy")
        hunter = camera:get_field("_OwnerCharacter")
        setting = camera:get_field("_Setting")
    end

    if not setting or not forced(t.owner, browser, hunter) or setting:get_field("FinishDistance") ~= t.finish
        or setting:get_field("StartDistance") ~= t.start or active ~= t then
        return
    end

    thread.get_hook_storage().circling = t
    t.depth = t.depth + 1

    if score then
        -- Only getScore sees this argument. The selector keeps the original at 0xa2d130b.
        args[4] = sdk.to_ptr(t.copy:get_address())
    end
end

function circling.install()
    if resolve then
        return true
    end

    assert(sdk.to_float and sdk.float_to_ptr and thread.get_hook_storage)

    for name in pairs(bindings) do
        assert(api[name], "Missing circling camera binding " .. name)
    end

    local resolver = assert(sdk.find_type_definition(bindings.resolve[1]):get_method(api.resolve))

    local function bind(name)
        if hooks[name] then
            return
        end

        local score = name == "score"
        local method = sdk.find_type_definition(bindings[name][1]):get_method(api[name])
        sdk.hook(method, function(args)
            local s = active and active.owner
            if s and s.live and not s.retiring and not s.unloading then
                core.guard("Araketa circling camera", begin, active, args, score)
            end
        end, function(value)

            local t = thread.get_hook_storage().circling
            if t then
                t.depth = t.depth - 1

                -- 0x915e894 compares the distance, then 0x915e970 uses its already saturated rate.
                if not score and sdk.to_float(value) > t.finish then
                    return sdk.float_to_ptr(t.finish)
                end
            end

            return value
        end)

        hooks[name] = true
    end

    bind("score")
    bind("distance")
    resolve = resolver
    return true
end

function circling.prepare(s, camera)
    circling.install()
    assert(not s.circling and camera, "Missing Araketa combat camera")
    local rows = camera:get_field("_Data"):get_field("_DataArray")
    assert(arrays.length(rows) == 1)
    local pack = arrays.entry(rows, 0)
    assert(core.same(pack, camera:call(api.pack, pack:get_field("_InstanceGuid"))))
    local original = pack:call(api.combat)
    local start = original:get_field("StartDistance")
    local finish = original:get_field("FinishDistance")
    local patterns = original:get_field("_Patterns")
    assert(start == 40 and finish == 60 and arrays.length(patterns) == 2)

    for i = 0, 1 do
        assert(original:call(api.rate, finish, i) == 0 and original:call(api.rate, 0, i) == 1)
    end

    local copy = refs.hold(assert(sdk.create_instance(settingType, true)))
    s.circling = { owner = s, copy = copy, start = start, finish = finish, depth = 0 }
    copy:set_field("_Patterns", patterns)
    copy:set_field("_Insides", original:get_field("_Insides"))
    copy:set_field("_InsidePatterns", original:get_field("_InsidePatterns"))
    copy:set_field("InsideOffset", original:get_field("InsideOffset"))
    copy:set_field("StartDistance", start)
    copy:set_field("FinishDistance", math.huge)
    assert(copy:get_field("FinishDistance") == math.huge and core.same(patterns, copy:get_field("_Patterns")))
    s.circling.ready = true
    return true
end

function circling.activate(s)
    if active or not s.camera or not s.circling or not s.circling.ready then
        return false
    end

    active = s.circling
    return true
end

function circling.owns(s)
    return active and active == s.circling
end

function circling.idle(s)
    return not s.circling or s.circling.depth == 0
end

function circling.deactivate(s)
    if not circling.idle(s) then
        return false
    end

    if active == s.circling then
        active = nil
    end

    return true
end

function circling.cleanup(s)
    if not circling.deactivate(s) then
        return false
    end

    if s.circling then
        refs.drop(s.circling.copy)
        s.circling = nil
    end

    return true
end

return circling
