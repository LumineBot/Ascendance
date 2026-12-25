local core = require("ascendance.core")
local weapon = require("ascendance.player.wpcommon.weapon")
local shell = require("ascendance.player.wpcommon.shell")
local counter = {}

local API = core.api {
    hit = { "app.cHunterWp06Handling", "doOnHit_AttackPost(app.HitInfo, System.Boolean)" },
    target = { "app.HitInfo", "get_DamageObj()" },
    damage = { "app.HitInfo", "get_DamageData()" },
    near = { "app.HitInfo", "getNearJoint()" },
    impact = { "app.HitInfo", "get_Position()" },
    valid = { "via.GameObject", "get_Valid()" },
    joint = { "via.Transform", "getJointByHash(System.UInt32)" },
    rotation = { "via.Transform", "get_Rotation()" },
    world = { "via.Transform", "get_WorldMatrix()" },
    attached = { "via.Joint", "get_Valid()" },
    position = { "via.Joint", "get_Position()" },
    facing = { "via.Joint", "get_Rotation()" },
    matrix = { "via.Joint", "get_WorldMatrix()" },
    make = { "app.AppMath", "safeMakeMatrixYZ(via.vec3, via.vec3, via.vec3)" },
    inverse = { "via.matrix", "inverse(via.mat4)" },
    multiply = { "via.matrix", "mul(via.mat4, via.mat4)" },
    find = { "app.EnemyManager", "findEnemy_UniqueIndex(System.Int32)" },
    context = { "app.cEnemyManageInfo", "get_Context()" },
    browser = { "app.cEnemyManageInfo", "get_Browser()" },
    object = { "app.cEnemyBrowser", "get_GameObject()" },
    enemy = { "app.cEnemyContextHolder", "get_Em()" },
    flag = { "app.cEnemyContext", "checkFlagBit(app.EnemyDef.FLAG_BIT)" },
    weapon = { "app.HunterCharacter", "get_Weapon()" },
    init = { "app.cShellShootingInfo", ".ctor()" },
    create = { "app.Weapon", "createShell(System.Int32, app.cShellShootingInfo, System.Action`1<ace.ShellBase>)" },
    attach = { "app.mcShellAttach", "setupManualConst(via.Joint, via.mat4, via.GameObject)" },
    child = { "app.mcShellCallChildShell", "createCustomChildShell(ace.cShellShootingInfoBase, app.AppShellDef.CUSTOM_INDEX)" },
    destroy = { "ace.ShellBase", "isRequestDestroy()" },
}

local recoil = core.enum("app.Hit.HIT_RESPONSE", "RECOIL")
local ready = core.enum("app.EnemyDef.FLAG_BIT", "DONE_CONTEXT_SETUP_END")
local root = sdk.find_type_definition("app.EnemyDef.JointHash"):get_field("Root"):get_data(nil)
local cog = sdk.find_type_definition("app.HunterDef.JointHash"):get_field("Cog"):get_data(nil)
local make = sdk.find_type_definition("app.AppMath"):get_method(API.make)
local matrix = sdk.find_type_definition("via.matrix")
local inverse, multiply = matrix:get_method(API.inverse), matrix:get_method(API.multiply)
local children = 3 -- Wp06_BoostFinishCounter[Const]._ChildShellNumChargeLv0..3

-- doOnHit_AttackPost (0xaca015) stores the last non-recoiling contact in joint space.
local function remember(p, s, info)
    local object = info:call(API.target)
    if not object or object:read_dword(0x30) & 0x40000 == 0 then
        return
    end

    local damage = info:call(API.damage)
    if not damage or not damage:get_type_definition():is_a("app.cDamageParamEm") or damage:get_field("HitResponse") == recoil then
        return
    end

    local joint = info:call(API.near)
    local world = make:call(nil, Vector3f.new(0, 1, 0), weapon.forward(p), info:call(API.impact))
    local frame

    if joint and joint:call(API.attached) then
        frame = joint:call(API.matrix)
    else
        local transform = object:call(core.API.object_transform)
        joint = transform:call(API.joint, root)
        frame = transform:call(API.world)
    end

    s.contact = {
        index = damage:get_field("UniqueIndex"),
        joint = joint and joint:add_ref(),
        offset = multiply:call(nil, world, inverse:call(nil, frame)),
    }
end

local function target_object(contact)
    local manager = sdk.get_managed_singleton("app.EnemyManager")
    local record = manager and manager:call(API.find, contact.index)
    if not record or not contact.joint or not contact.joint:call(API.attached) then
        return
    end

    local holder = record:call(API.context)
    local enemy = holder and holder:call(API.enemy)
    local browser = record:call(API.browser)
    local object = browser and browser:call(API.object)
    if object and object:call(API.valid) and enemy and enemy:call(API.flag, ready) then
        return object
    end
end

-- cHunterWp06Handling.createBoostFinishCounterConstShell (0x5fbc6a0).
local function fire(p, contact)
    if not contact or contact.index < 0 then
        local transform = p.hunter:call(core.API.character_object):call(core.API.object_transform)
        local joint = transform:call(API.joint, cog)
        if joint and joint:call(API.attached) then
            return shell.create(p, 4, joint:call(API.position), joint:call(API.facing))
        end

        return shell.create(p, 4, transform:call(core.API.transform_position), transform:call(API.rotation))
    end

    local object = target_object(contact)
    if object then
        local info = sdk.create_instance("app.cShellShootingInfo"):add_ref()
        info:call(API.init)
        local parent = p.hunter:call(API.weapon):call(API.create, 2, info, nil)
        local attach = parent and shell.component(parent, "app.mcShellAttach")
        if attach then
            attach:call(API.attach, contact.joint, contact.offset, object)
        end

        return parent
    end
end

-- mcShellPlWp06.update (0xf7a6c0) fires all intervals reached since the previous update.
local function tick(pending)
    if pending.shell:call(API.destroy) then
        return true
    end

    local elapsed, limit = shell.timing(pending.shell)
    if elapsed < pending.last or elapsed >= limit then
        return true
    end

    pending.last = elapsed

    while elapsed > 0 and pending.count < children and elapsed >= (limit / children) * pending.count do
        pending.count = pending.count + 1
        pending.caller:call(API.child, nil, 0)
    end

    return pending.count == children
end

function counter.update(wp, p, s)
    local pending = wp.bursts
    if pending then
        for i = #pending, 1, -1 do
            if tick(pending[i]) then
                table.remove(pending, i)
            end
        end
    end

    if s.overdrive and wp.fired(p, s, "ShootTrg") then
        local parent = fire(p, s.contact)
        local caller = parent and shell.component(parent, "app.mcShellCallChildShell")
        if caller then
            wp.bursts = pending or {}
            table.insert(wp.bursts, { shell = parent:add_ref(), caller = caller:add_ref(), count = 0, last = 0 })
        end
    end
end

function counter.install(wp)
    sdk.hook(sdk.find_type_definition(wp.owner):get_method(API.hit), function(args)
        local p, s = wp.player(), wp.state
        if p and s and s.overdrive and core.same(p.handling, sdk.to_managed_object(args[2])) then
            core.guard("counter contact", remember, p, s, sdk.to_managed_object(args[3]))
        end
    end)
end

return counter
