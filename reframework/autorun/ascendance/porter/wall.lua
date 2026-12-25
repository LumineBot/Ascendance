local core = require("ascendance.core")
local data = require("ascendance.data.seikret").air.wall
local wall = {}

local API = core.api {
    check = { "app.PorterCommonActionCondition", "judgeClimbWallStartFromJump(ace.ACTION_ID, app.cMasterPorterControllerEntity, app.PorterCharacter)" },
    ground = { "app.PorterCharacter", "get_GroundInfoFront()" },
    attr = { "app.PorterCharacter", "isOnActionAttrBit(app.PorterDef.ACTION_ATTR_BIT)" },
    enter = { "app.PorterCommonAction.cClimbWallStartFromJump", "doEnter()" },
    exit = { "app.PorterCommonAction.cClimbWallStart", "doExit()" },
    attach = { "app.PorterCommonAction.cClimbWallStartFromJump", "getAttachMotion()" },
    start = { "app.PlayerCommonAction.cPorterRideClimbingFromJump", "getStartMot()" },
    loop = { "app.PlayerCommonAction.cPorterRideClimbingFromJump", "getAttachMot()" },
    mount = { "app.cPorterActionBase", "get_Chara()" },
    rider = { "app.cHunterActionBase", "get_Chara()" },
}

local GLIDE = core.enum("app.PorterDef.ACTION_ATTR_BIT", "GLIDE")
local UINT64 = sdk.find_type_definition("System.UInt64")

-- The base game (0xa092890) makes the same wall checks as 0x13afc0 after the front ground test.
local function check(s, ref)
    if not s or not s.action or s.flow or not core.cfg.enabled then
        return
    end

    local ptr = sdk.to_ptr(sdk.to_int64(ref) & 0x7fffffffffffffff)
    if sdk.get_native_field(ptr, UINT64, "m_value") ~= s.porter:get_address() or not s.porter:call(API.attr, GLIDE) then
        return
    end

    local front = s.porter:call(API.ground)
    local storage = thread.get_hook_storage()

    if front:get_field("Contact") then
        local height = core.position(s.porter).y - front:get_field("Pos").y
        if height < data.height then
            return
        end

        if height < data.jump_height then
            storage.front = front
            front:set_field("Contact", false)
        end
    end

    storage.glide = s
end

function wall.clear(s)
    local saved = s.climb
    if saved then
        saved.action:set_field("_ClimbLoopMotion0A", saved.a)
        saved.action:set_field("_ClimbLoopMotion0B", saved.b)
        saved.action:set_field("_FallLoopSafeWarpMaxTime", saved.timeout)
    end

    s.climb, s.catch = nil, nil
end

local function enter(s, action)
    if not s.catch or not core.same(action:call(API.mount), s.porter) then
        return
    end

    s.catch = nil

    s.climb = {
        action = action,
        a = action:get_field("_ClimbLoopMotion0A"),
        b = action:get_field("_ClimbLoopMotion0B"),
        timeout = action:get_field("_FallLoopSafeWarpMaxTime"),
    }

    action:set_field("_ClimbLoopMotion0A", data.mount[0])
    action:set_field("_ClimbLoopMotion0B", data.mount[1])
    action:set_field("_FallLoopSafeWarpMaxTime", data.timeout)
end

local function rider(s, action, start)
    if not core.same(action:call(API.rider), s.hunter) or s.layer:call(core.API.layer_bank) ~= data.bank then
        return
    end

    local id = s.layer:call(core.API.layer_motion)
    if start and (id == 2 or id == 3) then
        return data.rider[298 + id]
    elseif not start and (id == 0 or id == 1) then
        return data.rider[302 + id]
    end
end

function wall.install(active)
    local condition = sdk.find_type_definition("app.PorterCommonActionCondition")
    sdk.hook(condition:get_method(API.check), function(args)
        core.guard("Seikret wall", check, active(), args[4])
    end, function(ret)

        local storage = thread.get_hook_storage()
        if storage.front then
            storage.front:set_field("Contact", true)
        end

        if storage.glide then
            storage.glide.catch = sdk.to_int64(ret) & 1 == 1
        end

        return ret
    end)

    local owner = "app.PorterCommonAction.cClimbWallStartFromJump"
    core.shared_pre(owner, API.enter, function(args)
        local s = active()
        if s and s.catch then
            enter(s, sdk.to_managed_object(args[2]))
        end
    end)

    core.shared_pre("app.PorterCommonAction.cClimbWallStart", API.exit, function(args)
        local s = active()
        if s and s.climb and sdk.to_int64(args[2]) == s.climb.action:get_address() then
            wall.clear(s)
        end
    end)

    local function group(ret)
        local id = thread.get_hook_storage().group
        return id and sdk.to_ptr(id) or ret
    end

    sdk.hook(sdk.find_type_definition(owner):get_method(API.attach), function(args)
        local s = active()
        if s and s.climb and sdk.to_int64(args[2]) == s.climb.action:get_address() then
            thread.get_hook_storage().group = data.mount[s.climb.action:get_field("_IsLeft") and 2 or 3]
        end
    end, group)

    local hunter = sdk.find_type_definition("app.PlayerCommonAction.cPorterRideClimbingFromJump")

    for _, key in ipairs({ API.start, API.loop }) do
        sdk.hook(hunter:get_method(key), function(args)
            local s = active()
            if s and s.climb then
                thread.get_hook_storage().group = core.guard("Seikret rider climb", rider, s,
                    sdk.to_managed_object(args[2]), key == API.start)
            end
        end, group)
    end
end

return wall
