local core = require("ascendance.core")
local boost = require("ascendance.player.common.boost")
local fx = require("ascendance.fx")
local sound = require("ascendance.sound")
local spec = require("ascendance.data.common").bracer

local bracer = { object = nil, owner = nil, layer = nil, state = nil, failed = false }
local glow, range, range_idle, range_on, range_keep, track_key, track_frame
local cue -- sparkles of the trigger window, see bracer.cue
local skipped = false -- no Boost effect in the frame of a new Boost
local guarding = false -- the hunter guards with Boost on
local hidden = false -- the bracer is not drawn
local faded = 1 -- the alpha in its materials
local aim_x, aim_y = 0, 0 -- degrees the wing's aim has reached, kept from one guard to the next
local RESTART = 10 -- a motion that jumps back this many frames was restarted

local API = core.api {
    create = { "via.GameObject", "create(System.String, via.Folder)" },
    destroy = { "via.GameObject", "destroy(via.GameObject)" },
    add = { "via.GameObject", "createComponent(System.Type)" },
    folder = { "via.GameObject", "get_Folder()" },
    transform = { "via.GameObject", "get_Transform()" },
    hunter_object = { "app.CharacterBase", "get_GameObject()" },
    weapon = { "app.HunterCharacter", "get_Weapon()" },
    component_object = { "via.Component", "get_GameObject()" },
    set_parent = { "via.Transform", "set_Parent(via.Transform)" },
    same_joints = { "via.Transform", "set_SameJointsConstraint(System.Boolean)" },
    set_mesh = { "via.render.Mesh", "setMesh(via.render.MeshResourceHolder)" },
    set_material = { "via.render.Mesh", "set_Material(via.render.MeshMaterialResourceHolder)" },
    set_bank = { "via.motion.Motion", "set_MotionBankAsset(via.motion.MotionBankResourceHolder)" },
    set_layers = { "via.motion.Motion", "setLayerCount(System.UInt32)" },
    skeleton_mask = { "via.motion.Motion", "set_EnabledSkeletonMask(System.Boolean)" },
    root_motion = { "via.motion.Motion", "set_RootMotion(via.motion.RootPlayMode)" },
    interval = { "via.motion.Motion", "setIntervalUpdateOption(via.motion.Motion.IntervalUpdateOption)" },
    constraint_layers = { "via.motion.JointConstraints", "setLayerCount(System.Int32)" },
    set_constraint_layer = { "via.motion.JointConstraints",
        "setLayer(System.Int32, via.motion.JointConstraintsLayer)" },
    set_constraints = { "via.motion.JointConstraintsLayer",
        "set_JointConstraintsAsset(via.motion.JointConstraintsResourceHolder)" },
    constraint_blend = { "via.motion.JointConstraintsLayer", "set_BlendRate(System.Single)" },
    joint = { "via.Transform", "getJointByName(System.String)" },
    child = { "via.Transform", "get_Child()" },
    next = { "via.Transform", "get_Next()" },
    valid = { "via.GameObject", "get_Valid()" },
    set_joint_rotation = { "via.Joint", "set_LocalRotation(via.Quaternion)" },
    joint_position = { "via.Joint", "get_Position()" },
    axis_x = { "via.Joint", "get_AxisX()" },
    axis_y = { "via.Joint", "get_AxisY()" },
    axis_z = { "via.Joint", "get_AxisZ()" },
    delta = { "via.Component", "get_DeltaTime()" }, -- in frames
    draw = { "via.GameObject", "set_DrawSelf(System.Boolean)" }, -- the object and everything below it
    meshes = { "app.HunterCharacter", "get_MeshCtrl()" },
    meshes_shown = { "ace.MeshSettingControllerCore`1<app.MeshSetting>", "get_IsVisible()" },
    dissolve = { "ace.MeshSettingCore", "get_VAR_HASH_AlphaController()" },
    mesh_ready = { "via.render.Mesh", "get_MeshReady()" },
    material_ready = { "via.render.Mesh", "get_MaterialReady()" },
    materials = { "via.render.Mesh", "get_MaterialNum()" },
    variable = { "via.render.Mesh", "getMaterialVariableIndex(System.UInt32, System.UInt32)" },
    variables = { "via.render.Mesh", "getMaterialVariableNum(System.UInt32)" },
    set_variable = { "via.render.Mesh", "setMaterialFloat(System.UInt32, System.UInt32, System.Single)" },
    alpha_test = { "via.render.Mesh", "set_ForceAlphaTest(System.Boolean)" },
    alpha_test_shadow = { "via.render.Mesh", "set_ForceAlphaTestShadow(System.Boolean)" },
    dynamic = { "via.render.Mesh", "set_ForceDynamicMesh(System.Boolean)" },
    set_parts = { "via.render.Mesh", "setPartsEnable(System.UInt64, System.Boolean)" },
    beauty_mask = { "via.render.Mesh", "set_BeautyMaskFlag(System.Boolean)" },
    settled = { "ace.MeshSettingCore", "get_IsRegistMeshSettingController()" },
    motion_ended = { "via.motion.TreeLayer", "get_StateEndOrNextEndOfMotion()" },
    context = { "app.HunterCharacter", "get_HunterContext()" },
    create_info = { "app.cHunterContext", "get_CreateInfo()" },
    component = { "via.GameObject", "getComponent(System.Type)" },
    emissive = { "app.CharacterEmissiveVisualManager", "get_EmissivePriorityManager()" },
    emissive_parts = { "app.cEmissiveVisualPriorityManager", "get_TargetPartsInfoManager()" },
    set_emissive_part = { "app.cTargetPartsInfoManager", "setPartsInfo(via.GameObject[], System.Int32)" },
    set_emissive_value = { "app.cTargetPartsInfoManager",
        "setTargetParamToMaterial(System.Int32, System.UInt32, System.Single)" },
}

-- { start sound, stop sound }. An id is the hash of "EFF_START_" or "EFF_STOP_" + the GUID of the effect's entry in
-- epvr_hm_gauntlet.
local EFFECT_SOUND = {
    PL_GAUNTLET_BOOSTING = { 2101543221, 2069489993 }, -- boost_start_loop, boost_end (also stops the loop)
    PL_GAUNTLET_BOOST_REINFORCE = { 1967292974, 1201306593 }, -- boost_strong_loop and its stop
    PL_GAUNTLET_BOOST_PASSIVE_TIMING = { 2376493024, 1783421180 }, -- boost_passive_loop and its stop
    PL_GAUNTLET_BOOST_TRIGGER = { 1279173042 }, -- boost_trigger
}

local sounding = {} -- loops that are playing
local RAD = math.pi / 180
local ANCHOR = "Slg_Base" -- slinger joint the bracer is attached to
local ROOT_CONTINUANCE = core.enum("via.motion.RootPlayMode", "Continuance")
local ROOT_INTERVAL = core.enum("via.motion.Motion.IntervalUpdateOption", "UpdateRootAndApplyRoot")
local ARROW = core.enum("app.CharacterEmissiveVisualManager.PriorigyGroup", "PriorityGroup_PlEmissive_Arrow")

-- Stops an effect's loop sound. Without a hunter, the next bracer.update sends the stop.
local owed = {}

local function hush(id, hunter)
    local stop = sounding[id] and EFFECT_SOUND[id][2]
    sounding[id] = nil

    if not stop then
        return
    end

    if hunter then
        core.guard("bracer sound", sound.trigger, hunter, stop)
    else
        owed[stop] = true
    end
end

bracer.hush = hush

local function stop_effects(hunter)
    fx.stop(glow)
    fx.stop(range)
    fx.stop(cue)

    for id in pairs(sounding) do
        hush(id, hunter)
    end

    glow, range, cue, range_idle, track_key, track_frame = nil, nil, nil, 0, nil, nil
end

function bracer.destroy(hunter)
    local object = bracer.object
    stop_effects(hunter)
    bracer.object, bracer.owner, bracer.layer, bracer.state = nil, nil, nil, nil
    bracer.render, bracer.motion, bracer.parts, bracer.turned = nil, nil, nil, nil
    bracer.waited, bracer.setting, bracer.boosted, bracer.group = nil, nil, nil, nil
    guarding, hidden, faded, aim_x, aim_y, skipped = false, false, 1, 0, 0, false

    if object and API.destroy then
        pcall(function() object:call(API.destroy, object) end)
    end
end

local function build(p)
    if not spec.mesh then
        return false
    end

    local mesh = core.resource("via.render.MeshResource", spec.mesh)
    local material = core.resource("via.render.MeshMaterialResource", spec.material)
    local bank = core.resource("via.motion.MotionBankResource", spec.bank)
    if not mesh or not material or not bank then
        return false
    end

    local owner = p.hunter:call(API.hunter_object)
    local part = owner:call(API.transform):call(API.child)
    while part and not part:call(API.joint, ANCHOR) do
        part = part:call(API.next)
    end

    if not part then
        bracer.waited = (bracer.waited or 0) + 1

        if bracer.waited < 600 then
            return nil
        end

        part = owner:call(API.transform) -- no slinger part after 600 frames: attach to the hunter
    end

    local create = sdk.find_type_definition("via.GameObject"):get_method(API.create)
    local object = create:call(nil, "AscendanceBoostBracer", owner:call(API.folder))
    if not object then
        return false
    end

    object = object:add_ref()
    local transform = object:call(API.transform)
    transform:call(API.set_parent, part)
    transform:call(API.same_joints, true)

    local render = object:call(API.add, sdk.typeof("via.render.Mesh"))
    render:call(API.set_mesh, mesh)
    render:call(API.set_material, material)

    if API.beauty_mask then -- every mesh of a hunter has it (setupMeshSettingOnEquipBuildEnd, beta 0x5f9e380)
        render:call(API.beauty_mask, true)
    end

    local motion = object:call(API.add, sdk.typeof("via.motion.Motion"))

    -- without the skeleton mask the motions move every joint, arm included, and the bracer comes off the arm
    if API.skeleton_mask then
        motion:call(API.skeleton_mask, true)
    end

    if API.root_motion and ROOT_CONTINUANCE then
        motion:call(API.root_motion, ROOT_CONTINUANCE)
    end

    if API.interval and ROOT_INTERVAL then
        motion:call(API.interval, ROOT_INTERVAL)
    end

    motion:call(API.set_bank, bank)
    motion:call(API.set_layers, 1)
    local constraints = core.resource("via.motion.JointConstraintsResource", spec.constraints)
    if constraints and API.set_constraint_layer and API.set_constraints then
        local component = object:call(API.add, sdk.typeof("via.motion.JointConstraints"))
        local layer = sdk.create_instance("via.motion.JointConstraintsLayer"):add_ref()

        layer:call(API.set_constraints, constraints)
        layer:call(API.constraint_blend, 1.0)

        component:call(API.constraint_layers, 1)
        component:call(API.set_constraint_layer, 0, layer)
    end

    bracer.setting = core.guard("bracer mesh setting", function()
        return object:call(API.add, sdk.typeof("app.MeshSetting"))
    end)

    bracer.object, bracer.owner, bracer.render, bracer.motion = object, p.hunter, render, motion
    bracer.layer, bracer.state, bracer.parts, bracer.boosted = nil, nil, nil, boost.active
    return true
end

-- 0 mini model, 1 old model, 2 none while closed: by the armor whose slinger the hunter wears, layered armor included
-- (HunterGauntlet.setPartsEnable, beta 0x335db0). Armor the beta does not know gets its default, the mini model.
local function style(hunter)
    local layer = bracer.slinger and bracer.slinger()
    if layer then
        local styles = spec.styles[layer.model]
        return styles and styles[layer.sub] or 0
    end

    local context = API.context and API.create_info and hunter:call(API.context)
    local info = context and context:call(API.create_info)
    local armor = info and info:get_field("ArmorSetID_WholeBody"):get_field("_Slinger")
    local sets = armor and spec.styles[armor:get_field("_ID")]
    return sets and sets[armor:get_field("_SubID")] or 0
end

-- The model has four parts (closed or opened, mini or old model) and shows one of them.
local function parts(open)
    local kind = core.guard("bracer style", style, bracer.owner) or 0
    local want = open and (kind == 1 and 3 or 1) or (kind == 1 and 2 or kind == 2 and -1 or 0)
    if want == bracer.parts or not API.set_parts then
        return
    end

    for i = 0, 3 do
        bracer.render:call(API.set_parts, i, i == want)
    end

    bracer.parts = want
end

local function play(name)
    if bracer.state ~= name then
        bracer.layer:call(core.API.change_motion, 0, spec.motions[name], 0.0)
        bracer.state = name
    end
end

-- Names are passed as they are. The engine hashes the whole name (getExternParameter, beta 0x5437350), so $OptionA
-- on the Long Sword's 520/12 matches no parameter in the beta either.
local function switches(option)
    if option then
        return { [option] = true }
    end
end

-- Use the app.EffectID_Common.ID entry unless overridden. Missing bracer joints fall back to the hunter.
local function effect(id, on)
    on = on or {}
    local e = spec.effects[id]
    if not e or not bracer.object then
        return nil
    end

    local own = e.joint == nil or e.joint == "" or bracer.object:call(API.transform):call(API.joint, e.joint) ~= nil
    local base = (own or not bracer.owner) and bracer.object or bracer.owner:call(API.hunter_object)

    local handle = fx.play {
        path = e.path,
        externs = e.externs,
        switches = switches(on.option),
        detached = e.detached,
        parent = on.parent or base:call(API.transform),
        joint = on.joint or e.joint,
        offset = on.offset or e.offset,
        rotate = on.rotate or e.rotate,
        turned = on.turned,
        scale = on.scale or e.scale,
        kind = on.kind or "weapon",
    }

    local pair = EFFECT_SOUND[id]
    if handle and not on.quiet and pair and bracer.owner then
        core.guard("bracer sound", sound.trigger, bracer.owner, pair[1], true)

        if pair[2] then
            sounding[id] = true
        end
    end

    return handle
end

bracer.effect = effect

-- Call it every frame the loop is wanted. One that has ended starts again at once (playEffectLoop, beta 0x54e7310).
local function loop(handle, id, option, kind)
    if fx.alive(handle) then
        return handle
    end

    local made = effect(id, { option = option, kind = kind, quiet = handle ~= nil }) -- its sound is still playing

    if made then
        made.loop = true
    end

    return made
end

-- Sparkles while Boost can be triggered. Call it every frame with whether the trigger window is open. The entry's end
-- type is Finish, so the sparks in the air live on (cEffectItem.update, beta 0x54389f0).
function bracer.cue(open, hunter)
    if open and not (core.player and core.player.mute_weapon) then
        cue = loop(cue, "PL_GAUNTLET_BOOST_PASSIVE_TIMING")
        core.guard("bracer effect", fx.switch, cue, "IsBoost", boost.active) -- doBoostPassiveTiming, beta 0x8fd26e
    elseif cue then
        fx.stop(cue)
        hush("PL_GAUNTLET_BOOST_PASSIVE_TIMING", hunter)
        cue = nil
    end
end

-- Boost was switched on with the chord, or again while it was on. The beta removes the old effect at once and shows no
-- new one in that frame (_SkipBoostingEffect, updateBoostGauntletEffect beta 0x291f3f).
function bracer.reignite()
    fx.kill(glow)
    glow, skipped = nil, true
end

-- Opens or closes the bracer when a request turns Boost on or off, before this frame's motions (requestBoost, beta
-- 0xdc2ea0). Boost that runs out closes it after the motions, in bracer.update (updateGauntletVisual 0x3359e9).
function bracer.switched()
    if not bracer.layer or boost.active == bracer.boosted then
        return
    end

    bracer.boosted = boost.active

    if not boost.active then
        if not boost.ran_out then
            play("close")
        end
    elseif bracer.state ~= "loop" then
        play("open")
    end
end

local function trigger(p, t)
    local parent

    if t.parent == "PL" then
        parent = p.hunter:call(API.hunter_object):call(API.transform)
    else
        local weapon = p.hunter:call(API.weapon)
        parent = weapon and weapon:call(API.component_object):call(API.transform)
    end

    if parent then
        effect(t.id, { option = t.option, parent = parent, joint = t.joint, offset = t.offset, rotate = t.rotate,
            turned = not t.after_rotation, scale = t.scale, kind = t.parent == "PL" and "body" or nil })
    end
end

-- A guard with Boost on loops REINFORCE with IsGuard on, in the range tracks' effect (weapon flag 24,
-- updateBoostGauntletEffect beta 0x291131).
local GUARD = { id = "PL_GAUNTLET_BOOST_REINFORCE" }
local range_guard -- the range handle IsGuard was turned on in

function bracer.tracks(p, entry, filters, guard, reinforce)
    guarding = guard == true

    if not bracer.object then
        return
    end

    local key = entry and (p.bank * 4096 + p.motion_id) or nil
    -- A trigger fires once, until the motion changes or jumps back. A motion first seen late catches up RESTART
    -- frames at most.
    local from = (key ~= nil and key == track_key and p.frame >= track_frame - RESTART) and track_frame
        or math.max(p.frame - RESTART, -1)
    local inside

    if entry then
        for _, t in ipairs(entry.bracer_fx or {}) do
            if core.met(t, filters) and t.at > from and t.at <= p.frame and not (p.hidden or p.grill) then
                core.guard("bracer effect", trigger, p, t)
            end
        end

        for _, r in ipairs(entry.bracer_fx_range or {}) do
            if r.to > r.from and p.frame >= r.from and p.frame <= r.to and core.met(r, filters) then
                inside = r
            end
        end
    end

    if (guard or reinforce) and not inside then
        inside = GUARD
    end

    if inside then
        range_idle, range_keep = 0, inside.keep
        local running = range
        range = loop(range, inside.id, inside.on and inside.option or nil, "bracer")

        if range ~= running then
            range_on = inside.on == true
        elseif inside.option and inside.on ~= range_on then -- a motion without the switch leaves it as it is
            core.guard("bracer effect", fx.switch, range, inside.option, inside.on)
            range_on = inside.on
        end

        if guard and range and range_guard ~= range then
            core.guard("bracer effect", fx.switch, range, "IsGuard", true)
            range_guard = range
        end
    elseif range then
        range_idle = range_idle + 1

        -- the effect may stay for continue_frames after its track ends
        if not range_keep or range_idle > spec.continue_frames then
            fx.stop(range)
            hush("PL_GAUNTLET_BOOST_REINFORCE", p.hunter)
            range = nil
        end
    end

    track_key, track_frame = key, math.max(p.frame, from)
end

-- Rotates the bracer's wing joint, in degrees: x in -90..90, y in -45..80, applied as qY * qX * qZ (beta 0x336512).
-- Must run after the motions (late update).
local function wing(x, y, z)
    local joint = bracer.object:call(API.transform):call(API.joint, spec.control_joint)
    if not joint then
        return
    end

    x, y = math.max(-90, math.min(90, x)) * RAD / 2, math.max(-45, math.min(80, y)) * RAD / 2
    z = z * RAD / 2
    local sx, cx, sy, cy, sz, cz = math.sin(x), math.cos(x), math.sin(y), math.cos(y), math.sin(z), math.cos(z)
    joint:call(API.set_joint_rotation, Quaternion.new(cx * cy * cz + sx * sy * sz, sx * cy * cz + cx * sy * sz,
        cx * sy * cz - sx * cy * sz, cx * cy * sz - sx * sy * cz))
end

local function elevation(x, y, z)
    return math.atan(y, math.sqrt(x * x + z * z)) / RAD
end

-- Turns the wing (-Z of its base joint) toward a point behind the hunter (checkAutoWingCtrl, beta 0x3367f0).
local function aim(p)
    local base = bracer.object:call(API.transform):call(API.joint, spec.base_joint)
    local root = p.hunter:call(API.hunter_object):call(API.transform):call(API.joint, "root")
    if not base or not root then
        return
    end

    local to, from, back = root:call(API.joint_position), base:call(API.joint_position), base:call(API.axis_z)
    local x, y, z = to.x - from.x, to.y - from.y, to.z - from.z

    for i, name in ipairs { "axis_x", "axis_y", "axis_z" } do
        local axis, offset = root:call(API[name]), spec.guard_aim[i]
        x, y, z = x + axis.x * offset, y + axis.y * offset, z + axis.z * offset
    end

    -- heading of the wing minus heading of the point, in this order
    local turn = math.atan(back.z * x - back.x * z, -back.x * x - back.z * z) / RAD
    local lift = elevation(x, y, z) - elevation(-back.x, -back.y, -back.z)
    local left = 0.01 ^ (bracer.render:call(API.delta) / 60 / spec.guard_aim_seconds) -- 99% done after that time
    aim_x, aim_y = turn + (aim_x - turn) * left, lift + (aim_y - lift) * left

    -- the plates' angle jumps between 80 and -45 where the lift crosses zero (converCtrlWingDegY, beta 0xd462710)
    wing(aim_x, aim_y >= 0 and math.min(aim_y - 45, 29) or math.max(aim_y + 80, 30), 0)
end

-- Before bracer.update: the beta turns the wing of a bracer that was open in the frame before (updateGauntletVisual
-- 0x335820). A closed one is left alone (checkWingCtrl 0x335aae).
function bracer.late(p, entry, filters)
    if not bracer.object or not API.joint or not API.set_joint_rotation or (bracer.parts ~= 1 and bracer.parts ~= 3)
        or (API.valid and bracer.object:call(API.valid) == false) then
        return
    end

    -- rows of { from, to, x, y, z, angles at `to` if they change, needs Boost }
    for _, r in ipairs(entry and entry.bracer_rot or {}) do
        if p.frame >= r[1] and p.frame < r[2] and (not r[7] or boost.active) and (not r[8] or core.met(r[8], filters)) then
            local done = r[6] and (p.frame - r[1]) / (r[2] - r[1]) or 0
            local to = r[6] or r

            wing(r[3] + (to[1] - r[3]) * done, r[4] + (to[2] - r[4]) * done, r[5] + (to[3] - r[5]) * done)
            bracer.turned = true
            return
        end
    end

    if guarding then
        aim(p)
        bracer.turned = true
    elseif bracer.turned then
        bracer.turned = false
        wing(0, 0, 0)
    end
end

-- Fades with the hunter when the camera comes close, if the bracer's own app.MeshSetting does not.
local function fade(meshes)
    local alpha = meshes:get_field("_Alpha") * meshes:get_field("_AlphaFade")
    local mesh = bracer.render

    if alpha == faded or mesh:call(API.mesh_ready) ~= true or mesh:call(API.material_ready) ~= true then
        return
    end

    local dissolve = sdk.find_type_definition("ace.MeshSettingCore"):get_method(API.dissolve):call(nil)

    for i = 0, mesh:call(API.materials) - 1 do
        local variable = mesh:call(API.variable, i, dissolve)
        if variable < mesh:call(API.variables, i) then
            mesh:call(API.set_variable, i, variable, alpha)
        end
    end

    mesh:call(API.alpha_test, alpha < 1)
    mesh:call(API.alpha_test_shadow, alpha < 1)
    mesh:call(API.dynamic, alpha < 1)
    faded = alpha
end

-- The beta hides the whole object only with an effect on it (updateBoostGauntletEffect, beta 0x290e97). The rest is done
-- by the app.MeshSetting, or here if the bracer has none.
local function show(p)
    local hide = (p.hidden or p.grill) and (glow ~= nil or range ~= nil)

    if not bracer.setting or not API.settled or bracer.setting:call(API.settled) ~= true then
        local meshes = API.meshes and p.hunter:call(API.meshes)
        if meshes then
            core.guard("bracer fade", fade, meshes)
        end

        hide = hide or p.hidden or (meshes ~= nil and API.meshes_shown ~= nil and meshes:call(API.meshes_shown) == false)
    end

    if hide ~= hidden and API.draw then
        bracer.object:call(API.draw, not hide)
        hidden = hide
    end
end

-- The bracer shares the arrow group for app.EffectPlEmissiveControl.
-- The game clears unused groups in updateMaterialParam (base game 0x83faf00).
local function rim_light(hunter)
    if not API.component or not API.emissive or not API.emissive_parts or not API.set_emissive_part or not ARROW then
        return
    end

    local manager = hunter:call(API.hunter_object):call(API.component,
        sdk.typeof("app.CharacterEmissiveVisualManager"))
    local visual = manager and manager:call(API.emissive)
    local groups = visual and visual:call(API.emissive_parts)
    if not groups then
        return
    end

    if not bracer.group then
        bracer.group = core.new_array("via.GameObject", 1):add_ref()
        bracer.group:call("Set", 0, bracer.object)
    end

    if groups:call(API.set_emissive_part, bracer.group, ARROW) == true and API.set_emissive_value then
        local hash = sdk.find_type_definition("app.cEmissiveVisualPriorityManager")
            :get_field("Enable_VFXMaterialBlend_Name_Hash"):get_data(nil)
        groups:call(API.set_emissive_value, ARROW, hash, 1.0)
    end
end

-- A loop counts as playing, anything else until its last frame (isPlayAnyGauntletMotion, beta 0x335c50).
local function moving(layer)
    return bracer.state == "loop" or (bracer.state ~= nil and layer:call(API.motion_ended) ~= true)
end

-- The bracer is open while Boost is on (updateGauntletVisual, beta 0x335820).
function bracer.update(p)
    if bracer.failed then
        return
    end

    for stop in pairs(owed) do
        owed[stop] = nil
        core.guard("bracer sound", sound.trigger, p.hunter, stop)
    end

    -- changing armor destroys the slinger part and the bracer with it, so build it again
    if bracer.object and (not core.same(bracer.owner, p.hunter)
        or (API.valid and bracer.object:call(API.valid) ~= true)) then
        bracer.destroy(p.hunter)
    end

    if not bracer.object then
        if not core.warmed() then
            return
        end

        local ok, built = pcall(build, p)

        if ok and built == nil then
            return
        end

        if not ok or not built then
            bracer.failed = true
            core.fail("bracer", ok and "model not available (not shipped, or the Loose File Loader is off)" or built)
            return
        end
    end

    -- the Motion component has no layer for a few frames after it is added
    local layer = bracer.layer or bracer.motion:call(core.API.layer, 0)
    bracer.layer = layer

    if boost.active then
        parts(true)

        if layer and not moving(layer) then
            play("loop")
        end
    elseif layer and (bracer.parts == 1 or bracer.parts == 3) and moving(layer) then
        play("close") -- the opened parts stay until it is done
    else
        parts(false)
    end

    if boost.active and not skipped then
        glow = loop(glow, "PL_GAUNTLET_BOOSTING", nil, "bracer")
    else
        fx.stop(glow)
        glow = nil
        hush("PL_GAUNTLET_BOOSTING", p.hunter) -- plays "boost end", which also stops the loop
    end

    skipped = false

    if range or cue then
        core.guard("bracer rim light", rim_light, p.hunter)
    end

    show(p)
end

return bracer
