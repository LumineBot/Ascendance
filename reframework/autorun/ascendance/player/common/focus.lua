local core = require("ascendance.core")

local HOLD_TIME = require("ascendance.data.settings").release_hold

local focus = {}

local API = core.api {
    director = { "app.MissionManager", "get_QuestDirector()" },
    param = { "app.cQuestDirector", "get_Param()" },
    zako = { "app.cActiveQuestData", "isTargetZako()" },
    boss = { "app.cActiveQuestData", "isTargetBoss()" },
    manage = { "app.TargetAccessKeyUtil", "getEnemyManageInfo(app.TARGET_ACCESS_KEY, System.Boolean)" },
    species = { "app.cQuestFlowParam.cTargetEnemyInfo", "get_EmID()" },
    search = { "app.StoryUtil",
        "findEnemyManageInfo(app.EnemyDef.ID, System.Int32, app.EnemyDef.ROLE_ID, System.Boolean, System.Int32[])" },
    browser = { "app.cEnemyManageInfo", "get_Browser()" },
    valid = { "app.cCameraLockTargetSelector", "isValidTarget(app.cEnemyBrowser)" },
    captured = { "app.cEnemyBrowser", "get_IsCapture()" },
    key = { "app.cEnemyBrowser", "get_ThisTargetAccessKey()" },
    place = { "app.cContextTransform", "get_Position()" },
    flag = { "app.PlayerCameraController", "checkContinueFlag(app.PlayerCameraController.CONTINUE_FLAG)" },
    lock = { "app.PlayerCameraController", "requestLock()" },
    lock_key = { "app.PlayerCameraController", "requestLock(app.TARGET_ACCESS_KEY, System.Boolean)" },
    release = { "app.PlayerCameraController", "requestLockRelease()" },
    icon = { "app.cGUI020012TargetIcon", "updateLockPreviewTarget()" },
}

local AIM = core.enum("app.PlayerCameraController.CONTINUE_FLAG", "AIM")
local MAX_TARGETS = 5
local NEAREST = 1
local app_seconds = sdk.find_type_definition("ace.WorkRate"):get_method(core.API.frame_seconds)
local KEY = sdk.find_type_definition("app.TARGET_ACCESS_KEY")
local manage = sdk.find_type_definition("app.TargetAccessKeyUtil"):get_method(API.manage)
local search = sdk.find_type_definition("app.StoryUtil"):get_method(API.search)

-- cCameraLockTargetSelector's _PreviewQuestTargets, _NextLockQuestTarget and _DisableUpadateNextLockQuestTarget
local targets = {}
local following, wrapped
local aiming = false
local left = HOLD_TIME

local function find(browser)
    for i, target in ipairs(targets) do
        if core.same(target, browser) then
            return i
        end
    end
end

-- isValidTarget (beta 0x7974e60) also refuses a captured monster.
local function usable(selector, browser)
    return selector:call(API.valid, browser) == true and browser:call(API.captured) ~= true
end

-- cQuestDirector's targets (beta 0x33e580)
local function quest_targets()
    local found = {}
    local manager = sdk.get_managed_singleton("app.MissionManager")
    local director = manager and manager:call(API.director)
    local quest = director and director:get_field("_QuestData")
    local param = quest and director:call(API.param)
    if not param or param:get_field("IsSetup") ~= true then
        return found
    end

    local function add(info)
        local browser = info and info:call(API.browser)
        if browser then
            found[#found + 1] = browser
        end
    end

    if quest:call(API.zako) then
        local infos = param:get_field("TargetEmInfos")

        for i = 0, infos and infos:get_size() - 1 or -1 do
            local monsters = search:call(nil, infos:get_element(i):call(API.species), -1, 0, false, nil)

            for n = 0, monsters and monsters:get_size() - 1 or -1 do
                add(monsters:get_element(n))
            end
        end
    elseif quest:call(API.boss) then
        local keys = param:get_field("TargetEmAccessKeys")
        local count = keys and keys:get_size() or 0

        -- one target never makes a list of two, the only thing the list decides
        for i = 0, count > 1 and count - 1 or -1 do
            -- the array returns a boxed copy, which a call would read from its header
            local boxed, key = keys:get_element(i), ValueType.new(KEY)
            key:set_field("Category", boxed:get_field("Category"))
            key:set_field("UniqueIndex", boxed:get_field("UniqueIndex"))
            add(manage:call(nil, key, false))
        end
    end

    return found
end

-- setPreviewQuestTargets (beta 0x33cc60). New targets go last.
local function update_targets(selector)
    local found = quest_targets()
    local present = {}

    for _, browser in ipairs(found) do
        local at = find(browser)
        present[browser:get_address()] = true

        if at or #targets < MAX_TARGETS then
            local valid = usable(selector, browser)
            if at and not valid then
                table.remove(targets, at)
            elseif valid and not at then
                targets[#targets + 1] = browser
            end
        end
    end

    for i = #targets, 1, -1 do
        if not present[targets[i]:get_address()] then
            table.remove(targets, i)
        end
    end
end

local function nearest(hunter)
    local from = core.position(hunter)
    local best, distance

    for _, browser in ipairs(targets) do
        local at = browser:get_field("_Context"):get_field("<Transform>k__BackingField"):call(API.place)
        local x, z = from.x - at.x, from.z - at.z

        if not distance or x * x + z * z < distance then
            best, distance = browser, x * x + z * z
        end
    end

    return best
end

-- The monster R3 locks while several quest targets are present and none is locked.
local function next_target(p)
    if wrapped then
        return find(wrapped) and wrapped or targets[1]
    end

    return core.cfg.camera_retarget == NEAREST and nearest(p.hunter) or following or targets[1]
end

-- updatePreviewTarget and updateNextLockQuestTarget (beta 0x33c850 and 0x33d210)
function focus.update(camera)
    local selector = camera:get_field("_LockTargetSelector")
    local current = selector:get_field("_CurrentTarget")
    update_targets(selector)
    aiming = #targets > 1 and camera:call(API.flag, AIM) == true

    if current then
        wrapped = nil

        if find(current) then
            following = current
        end
    end

    if following and not find(following) and not usable(selector, following) then
        following = nil
    end
end

-- Type 3 and several quest targets need a held R3 to release (updateCameraLock, beta 0x691df0, and 0x33c8c2).
function focus.held(camera)
    left = math.max(left - app_seconds:call(nil), 0)

    if left > 0 or not core.cfg.focus_hold and #targets < 2 then
        return false
    end

    if camera:get_field("_LockTargetSelector"):get_field("_CurrentTarget") then
        camera:call(API.release)
    end

    return true
end

function focus.up()
    left = HOLD_TIME
end

-- cPlayerCameraCommandOperator.update (beta 0x55c210) and requestLockQuestTarget (0x8e6d7d0). False leaves the tap to
-- the base game's toggle.
function focus.tap(camera, p)
    local several = #targets > 1
    if not several and not core.cfg.focus_hold then
        return false
    end

    local current = camera:get_field("_LockTargetSelector"):get_field("_CurrentTarget")
    local target

    if camera:call(API.flag, AIM) or not several and not current then
        camera:call(API.lock)
        return true
    elseif not several then
        return true
    elseif not current then
        target = next_target(p)
    else
        local at = find(current)
        target = at and targets[at + 1]

        if not target then
            wrapped = at and targets[1]
            camera:call(API.release)
            return true
        end
    end

    camera:call(API.lock_key, target:call(API.key), true)
    return true
end

function focus.reset()
    if targets[1] or following or wrapped then
        targets, following, wrapped = {}, nil, nil
    end

    left = HOLD_TIME
end

function focus.install()
    local icon = sdk.find_type_definition("app.cGUI020012TargetIcon")
    local offset = icon:get_field("_LockPreviewTarget"):get_offset_from_base()

    -- The icon shows what R3 locks (updateEmSelectState, beta 0x213a90).
    sdk.hook(icon:get_method(API.icon), function(args)
        if core.cfg.enabled and core.player and #targets > 1 then
            core.guard("next target icon", function()
                local at = sdk.to_managed_object(args[2])

                if aiming then
                    local category = at:read_dword(offset) & 0xFFFFFFFF
                    local index = at:read_dword(offset + 4) & 0xFFFFFFFF

                    for _, target in ipairs(targets) do
                        local key = target:call(API.key)
                        if key:get_field("Category") & 0xFFFFFFFF == category
                            and key:get_field("UniqueIndex") & 0xFFFFFFFF == index then
                            return
                        end
                    end
                end

                local key = next_target(core.player):call(API.key)
                at:write_dword(offset, key:get_field("Category") & 0xFFFFFFFF)
                at:write_dword(offset + 4, key:get_field("UniqueIndex") & 0xFFFFFFFF)
            end)
        end
    end)
end

return focus
