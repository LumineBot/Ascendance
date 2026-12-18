local core = require("ascendance.core")
local data = require("ascendance.data.wp01")
local accessory = {}

local API = core.api {
    update = { "app.HunterCharacter", "updateAccessory()" },
    items = { "app.motion_track.Accessory", "get_AccessoryStateTable()" },
    joints = { "app.motion_track.Accessory", "get_AccessoryJointConstTable()" },
    access = { "app.HunterCharacter", "runDynamicAccessoryAction(app.accessory.cDynamicAction, System.UInt32)" },
    ready = { "app.accessory.cAccessoryAccessor", "get_Ready()" },
    object = { "app.accessory.cAccessoryAccessor", "get_GameObject()" },
    init = { "app.accessory.cAccessoryAccessor", "init()" },
    ctor = { "app.accessory.cAccessoryAccessor", ".ctor()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
}

local states = data.param.ItemAccessory
local empty = { 0, 0, 0, 0 }
local alternate = { [6] = true, [125] = true, [126] = true }

local function vacant(array, offset)
    for i = 0, 12, 4 do
        if array:read_dword(offset + i) ~= 0 then
            return false
        end
    end

    return true
end

local function write(array, offset, guid)
    for i = 1, 4 do
        array:write_dword(offset + 4 * (i - 1), guid[i])
    end
end

local function animate(p, use, slot)
    if use.animated or use.kind ~= "DRINK" and use.kind ~= "TABLET" then
        return
    end

    if not use.accessor then
        local a = sdk.create_instance("app.accessory.cAccessoryAccessor"):add_ref()
        a:call(API.ctor)
        use.accessor = a
    end

    local a = use.accessor
    p.hunter:call(API.access, a, slot)
    local object = a:call(API.ready) and a:call(API.object)
    local motion = object and object:call(API.component, sdk.typeof("via.motion.Motion"))
    local layer = motion and motion:call(core.API.layer, 0)

    if layer then
        layer:call(core.API.change_motion, 0, use.kind == "DRINK" and 11 or 0, 0.0)
        use.animated = true
    end

    a:call(API.init)
end

-- HunterCharacter.updateAccessory (0x5642166, 0x5642f07) uses the first vacant layer.
local function select_item(p, s)
    if p.layer:call(core.API.layer_bank) ~= data.bank or p.layer:call(core.API.layer_motion) ~= s.motion then
        return
    end

    local frame = p.layer:call(core.API.layer_frame)
    local window = data.motions[s.motion].flags.Basic02_BoostItemVisible[1]
    if frame < window[1] or frame >= window[2] then
        return
    end

    local use = s.use
    local kind = use.kind == "DISPERSANT" and "POWDER" or use.kind
    local guid = states[kind == "TABLET" and alternate[use.id] and "TABLET_ALT" or kind]
    local support = p.hunter:get_field("_HunterMotionSupporter")
    local main = support:get_field("_AccessoryMotionSeq")
    local sub = support:get_field("_SubAccessoryMotionSeq")
    local items, joints = main:call(API.items), main:call(API.joints)
    local other, anchors = sub:call(API.items), sub:call(API.joints)

    for slot = 0, 2 do
        local at = 0x20 + 16 * slot
        if vacant(items, at) and vacant(other, at) then
            local joint = vacant(joints, at) and vacant(anchors, at)

            write(items, at, guid)

            if joint then
                write(joints, at, states.JOINT)
            end

            return { player = p, use = use, items = items, joints = joint and joints, at = at, slot = slot }
        end
    end
end

local function restore(row)
    write(row.items, row.at, empty)

    if row.joints then
        write(row.joints, row.at, empty)
    end

    animate(row.player, row.use, row.slot)
end

function accessory.install(wp)
    sdk.hook(sdk.find_type_definition("app.HunterCharacter"):get_method(API.update), function(args)
        local s = wp.state
        if s and s.use then
            local p = wp.player()
            if p and core.same(p.hunter, sdk.to_managed_object(args[2])) then
                thread.get_hook_storage().bladecoating = core.guard("Bladecoating item", select_item, p, s)
            end
        end
    end, function(retval)

        if not wp.state or not wp.state.use then
            return retval
        end

        local row = thread.get_hook_storage().bladecoating
        if row then
            core.guard("Bladecoating motion", restore, row)
        end

        return retval
    end)
end

return accessory
