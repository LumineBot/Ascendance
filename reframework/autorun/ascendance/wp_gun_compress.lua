local core = require("ascendance.core")
local kit = require("ascendance.kit")
local compress = {}
local owners = {}

local API = core.api {
    layer = { "app.cPlayerBTableCommandWork", "get_ActionLayer()" },
    selected = { "app.cHunterWpGunHandling", "get_ShellType()" },
    riding = { "app.HunterCharacter", "get_IsPorterRiding()" },
    attack = { "app.mcShellPlGun", "evAtkPreProcess(app.HitInfo)" },
    shell = { "ace.mcShellBase", "get_Shell()" },
    hash = { "ace.ShellBase", "get_NameHash()" },
    split = { "app.mcShellPlGunMortar", "createShellMortarChild(app.cShellShootingInfo)" },
    mark = { "app.mcShellPlGun", "setMarkedValue(System.Single)" },
    children = { "ace.mcShellCallChildShellBase", "createAllChildShells(ace.ShellDef.ShellCallType, ace.cShellShootingInfoBase)" },
    launch = { "app.mcShellPlGunMortarChild", "createChildShellFromHit(via.vec3)" },
    hit = { "app.cShellPassingInfo", "get_HitInfo()" },
    normal = { "app.cShellPassingInfo", "get_HitTerrainNormal()" },
    target = { "ace.mcShellMoveBase", "getOriginalTargetPos()" },
    object = { "via.Component", "get_GameObject()" },
    speed = { "app.mcShellMoveAccel", "setCurrentSpeed(via.vec3)" },
    random = { "ace.cDefaultRandom", "genF32()" },
}

local heavy = core.enum("app.WeaponDef.TYPE", "HEAVY_BOWGUN")
local base = core.enum("app.AppActionDef.LAYER", "BASE")
local middle = core.enum("app.WeaponGunDef.SHOOT_ACT_TYPE", "BUST_MIDDLE")
local triple = core.enum("app.WeaponGunDef.SHOOT_ACT_TYPE", "BUST_RAPID_MIDDLE")
local high = core.enum("app.WeaponGunDef.SHOOT_ACT_TYPE", "BUST_HIGH")

local airborne = kit.set("cWpSlidingOn", "cWpSlidingSpOn", "cStepUpCancelJump", "cWallDashSlipDown", "cFall", "cJump",
    "cDamageSmashUpperFront_2", "cDamageSmashUpperBack_2", "cDamageSmashUpperLeft_2", "cDamageSmashUpperRight_2",
    "cPorterDismountJumpOff", "cSlidingDodge")
local custom = core.enum("ace.ShellDef.ShellCallType", "CUSTOM")
local generator = sdk.find_type_definition("ace.cDefaultRandom"):get_field("Generator")

-- Wp12 airborne rows send EXTRA_HEAVY (0x3f33a9) and BUST_HIGH to cShootHighFly.
function compress.airborne(wp, work, retval)
    local result = sdk.to_int64(retval) & 0xffffffff
    if result ~= middle and result ~= triple then
        return
    end

    local p = wp.ready and wp.player()
    work = sdk.to_managed_object(work)
    if not p or not core.same(p.hunter, work:get_field("_Character")) or work:call(API.layer) ~= base then
        return
    end

    local mag = wp.magazines[p.handling:call(API.selected)]
    if mag and mag.loaded > 0 and not p.handling:call(wp.api.energy) and not p.hunter:call(API.riding)
        and airborne[wp.class(core.live_action(p.hunter))] then
        return sdk.to_ptr(high)
    end
end

local function projectile(args)
    local part = sdk.to_managed_object(args[2])
    if part and part:get_field("_IsMaster") and part:get_field("_IsUserControl") then
        local shell = part:call(API.shell)
        if shell then
            return part, shell:call(API.hash) & 0xffffffff
        end
    end
end

-- evAtkPreProcess tests > for elemental ammo in the beta and >= in the base game.
local function element(owner, args, storage)
    local part, hash = projectile(args)
    local extra = owner.extra[hash]
    if not extra then
        return
    end

    local mark = part:get_field("_MarkedValue")
    if not mark:get_field("_HasValue") then
        return
    end

    local count = mark:get_field("_Value")
    local shift = math.min(count, extra)
    if shift > 0 then
        mark:set_field("_Value", count - shift)
        part:set_field("_MarkedValue", mark)
        storage.part, storage.shift = part, shift
    end
end

local function restore(storage)
    local part = storage.part
    local mark = part:get_field("_MarkedValue")
    if mark:get_field("_HasValue") then
        mark:set_field("_Value", mark:get_field("_Value") + storage.shift)
        part:set_field("_MarkedValue", mark)
    end
end

-- mcShellPlGunMortar.createShellMortarChild (0x5f3f990) packs level, child count and index into the mark.
local function split(parent, levels, args, storage)
    local part, hash = projectile(args)
    if hash ~= parent then
        return
    end

    local mark = part:get_field("_MarkedValue")
    local caller = part:get_field("_CallChildShellComponent")
    if not caller or not mark:get_field("_HasValue") then
        return
    end

    local level = math.floor(mark:get_field("_Value"))
    local count = levels[level] or levels[0]
    local code = (level == -1 and 1 or level + 1) * 100 + count * 10
    local info = sdk.to_managed_object(args[3])
    storage.split = true

    for index = 0, count - 1 do
        part:call(API.mark, code + index)
        caller:call(API.children, custom, info)
    end
end

local function impact(passing)
    if passing:call(API.hit) then
        return Vector3f.new(0, 1, 0)
    end

    local normal = passing:call(API.normal)
    if normal and normal:get_field("_HasValue") then
        return normal:get_field("_Value")
    end
end

local function sample(rng, range, upper)
    return range[1] + rng:call(API.random) * ((upper or range[2]) - range[1])
end

-- mcShellPlGunMortarChild.createChildShellFromHit (0x5f6bed6).
local function launch(child, param, args)
    local part, hash = projectile(args)
    if hash ~= child then
        return
    end

    local move = part:get_field("_ShellMoveComponent")
    local passing = part:get_field("_PassingInfo")
    local count, index = part:get_field("_MortarChildNum"), part:get_field("_ChildIndex")
    if not passing or not move or not move:get_type_definition():is_a("app.mcShellMoveAccel") or count <= 0 then
        return
    end

    local normal = impact(passing)
    if not normal then
        return
    end

    local x, z = normal.x, normal.z
    if x * x + z * z <= 0.001 then
        local target = move:call(API.target)
        local here = core.position(part:call(API.shell):call(API.object))
        x, z = target.x - here.x, target.z - here.z
    end

    local length = math.sqrt(x * x + z * z)
    local half = math.rad(param.CompressMortarChildAngleHit) * 0.5
    local tilt = math.sin(half) / (length < 1.1920928955078125e-7 and 1 or length)
    local direction = core.turned({ x = z * tilt, y = 0, z = -x * tilt, w = math.cos(half) }, normal)
    local speed = move:get_field("_ParamMoveAccel"):get_field("_MoveSpeed")
    local rng = generator:get_data(nil)
    local rate = sample(rng, param.CompressMortarChildAngleHitRate)

    if index == count - 1 then
        rate = sample(rng, param.CompressMortarChildAngleHitRate, 1)
    end

    local spin = math.pi * index / count * rate
    local s = math.sin(spin)
    local rotated = core.turned({ x = normal.x * s, y = normal.y * s, z = normal.z * s, w = math.cos(spin) }, direction)
    local vertical = sample(rng, param.CompressMortarChildSpeedRate)
    move:call(API.speed, Vector3f.new(rotated.x * speed, rotated.y * vertical * speed, rotated.z * speed))
    return sdk.PreHookResult.SKIP_ORIGINAL
end

local function cluster(wp, hashes, param)
    local parent, child = hashes[74 + 1] & 0xffffffff, hashes[75 + 1] & 0xffffffff
    local levels = { [0] = param.CompressMortarLv1, param.CompressMortarLv2, param.CompressMortarLv3 }
    local source = sdk.find_type_definition("app.mcShellPlGunMortar")
    local pellet = sdk.find_type_definition("app.mcShellPlGunMortarChild")

    sdk.hook(source:get_method(API.split), function(args)
        if wp.player() then
            local storage = thread.get_hook_storage()
            core.guard("Compressed Cluster", split, parent, levels, args, storage)

            if storage.split then
                return sdk.PreHookResult.SKIP_ORIGINAL
            end
        end
    end, function(retval) return retval end)

    sdk.hook(pellet:get_method(API.launch), function(args)
        if wp.player() then
            return core.guard("Compressed Cluster child", launch, child, param, args)
        end
    end, function(retval) return retval end)
end

function compress.install(wp)
    local hashes = wp.data.param.ShellHashes
    local param = wp.data.param.GunCommonParam02
    local extra = {}

    for slot = 5, 8 do
        extra[hashes[slot + 1] & 0xffffffff] = 1
    end

    if wp.type == heavy then
        for slot = 58, 61 do
            extra[hashes[slot + 1] & 0xffffffff] = param.CompressElement_MaxHitNum - param.Element_MaxHitNum + 1
        end

        cluster(wp, hashes, param)
    end

    local first = not next(owners)
    owners[wp.type] = { wp = wp, extra = extra }

    if not first then
        return
    end

    local gun = sdk.find_type_definition("app.mcShellPlGun")
    sdk.hook(gun:get_method(API.attack), function(args)
        local owner = core.player and owners[core.player.weapon]
        if owner and owner.wp.player() then
            core.guard("Bowgun element", element, owner, args, thread.get_hook_storage())
        end
    end, function(retval)

        local storage = thread.get_hook_storage()
        if storage.part then
            core.guard("Bowgun hit count", restore, storage)
        end

        return retval
    end)
end

return compress
