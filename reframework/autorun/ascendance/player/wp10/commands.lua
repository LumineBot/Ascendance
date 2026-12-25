local core = require("ascendance.core")
local kit = require("ascendance.kit")
local data = require("ascendance.data.wp10")
local focus = require("ascendance.player.wp10.focus")
local charge = require("ascendance.player.wp10.charge")
local commands = {}

local API = core.api {
    request = { "app.btable.PlCommand.cRequestAction",
        "success(app.cPlayerBTableCommandWork, app.btable.PlCommand.cRequestActionArg)" },
    full = { "app.btable.PlCommand.cRequestActionFull",
        "success(app.cPlayerBTableCommandWork, app.btable.PlCommand.cRequestActionFullArg)" },
    result = { "app.cHunterContext", "get_CommandResult()" },
    aim = { "app.cHunterContext", "get_IsAim()" },
    direction = { "app.cPlayerCommandResult", "get_ActionInputWorldDir()" },
    moving = { "app.cPlayerCommandResult", "get_IsEnableInputWorldDir()" },
    sight = { "app.HunterCharacter", "get_SightController()" },
    camera = { "app.cHunterSightController", "get_CameraLookAtDir()" },
    dir4 = { "app.HunterUtil", "judgeDir4Attack(app.HunterCharacter, System.Boolean, via.vec3, via.vec3, System.Single, System.Single)" },
    dir2 = { "app.HunterUtil", "judgeDir2Attack(app.HunterCharacter, System.Boolean, via.vec3, via.vec3, System.Single)" },
    layer = { "app.cPlayerBTableCommandWork", "get_ActionLayer()" },
}

local base = core.enum("app.AppActionDef.LAYER", "BASE")
local util = sdk.find_type_definition("app.HunterUtil")
local judge4 = API.dir4 and util:get_method(API.dir4)
local judge2 = API.dir2 and util:get_method(API.dir2)
local marks = { [0] = "mark_front", "mark_back", "mark_left", "mark_right" }
local first_mark = kit.set(31, 33, 57, 58, 59, 60)
local second_mark = kit.set(0, 1, 2, 5, 6, 7, 15, 16, 17, 18, 19, 20, 21, 22, 31, 33, 57, 58, 59, 60, 68)
local sweeping = kit.set(3, 4, 8, 9, 10, 11)
local rising = kit.set(0, 5, 15, 16, 17, 18)
local reaping = kit.set(1, 6, 19, 20)
local after_mark = "attack fall dodge sheathe slinger whetstone aim walk"

local late = {
    cUseItemToishi = { table.pack("sheathe", "slinger"), "walk" },
    cASkill004Dodge = { table.pack("sheathe", "whetstone"), "step walk" },
}

-- cWp10CheckInputDir4 (0xdc4d030) and cWp10MoveSlashDirJudge (0x6050430).
function commands.direction(p, two)
    local context = p.hunter:call(core.API.hunter_context)
    local result = context:call(API.result)
    if not result:call(API.moving) then
        return -1
    end

    local aim = context:call(API.aim)
    local dir = result:call(API.direction)
    local camera = p.hunter:call(API.sight):call(API.camera)

    if two then
        return judge2:call(nil, p.hunter, aim, dir, camera, 135.0)
    end

    return judge4:call(nil, p.hunter, aim, dir, camera, 45.0, 135.0)
end

local function action_index(state)
    if state.second then
        return state.index == 22 and 70 or 69
    elseif state.name == "spiral" then
        return nil
    elseif state.move then
        return state.move.index
    end

    return state.category == 2 and state.index or nil
end

local function window(wp, p, cancel, flag)
    return wp.parts.pre_open(p, cancel, flag), wp.parts.open(p, cancel, flag)
end

-- cWp10BatonMarkingInput (0xbb8610) and cWp10BatonMarkingSecondInput (0xbbb0c0).
local function mark_input(wp, p, state, cancel, aerial)
    local pre, open = window(wp, p, cancel, aerial and "AIR_ATTACK" or "BATON_MARKING_SECOND")
    local category, index = core.live_action(p.hunter, true)
    if not (pre or open) or category == 2 and (index == 0 or index == 1) then
        state.mark = nil
        return false
    end

    local key = state.mark or { timer = 0 }
    state.mark = key

    if core.keep(p, "KEEP_ATTACK_SP") then
        key.timer = key.timer + p.clock
        key.pressed = key.released and key.timer <= 0.2
    else
        key.released = true

        if key.pressed and key.timer > 0 and core.command(p, "ATTACK_SP_RELEASE") then
            key.buffered = true
        end

        key.pressed, key.timer = false, 0
    end

    if key.buffered and open then
        state.mark = nil

        if aerial then
            return wp.parts.ask_for(p, "cBatonMarkingAir", "attack aim walk")
        end

        return wp.start(p, "mark_second", after_mark)
    end
end

local function rise_input(wp, p, state, cancel)
    if not wp.red(p) then
        charge.unbuffer(state)
        return
    end

    local direct = wp.parts.taken(p, "ATTACK_00_01", window(wp, p, cancel, "BATON_J_HOLD_ATTACK"))
    local open = wp.parts.open(p, cancel, "CHARGE")

    if direct or charge.released(p, state, open, data.param.FollowUp.ChargePressTime) then
        return wp.start(p, "rise", after_mark)
    end
end

local function finish(wp, p)
    if not wp.triple(p) then
        return wp.parts.ask_for(p, "cBatonFinish", "attack aim walk")
    elseif wp.parts.boost_row() then
        return wp.start(p, "tornado")
    end

    return wp.parts.ask_for(p, "cBatonSpinSlashSuper", "attack aim walk")
end

local function spiral_follow(wp, p, state, cancel)
    local harvest = wp.parts.taken(p, "ATTACK_SP_00", window(wp, p, cancel, "INSECT_ORDER"))
    local slash = wp.parts.taken(p, "ATTACK_00", window(wp, p, cancel, "ATTACK_00_COMBO"))
    local circle = charge.once(wp, p, state, cancel)

    if harvest then
        return wp.start(p, "charge")
    elseif slash and not core.keep(p, "KEEP_ATTACK_SP") then
        return wp.start(p, "combo")
    elseif circle and not core.keep(p, "KEEP_ATTACK_SP") then
        return finish(wp, p)
    end
end

local function descending(wp, p, state, cancel)
    if rise_input(wp, p, state, cancel) then
        return true
    end

    if not state.second and state.boost_motion and wp.parts.boost_row() then
        local circle = charge.once(wp, p, state, cancel)
        local slash = wp.parts.taken(p, "ATTACK_00", window(wp, p, cancel, "ATTACK_00_COMBO"))

        if circle then
            return finish(wp, p)
        elseif slash then
            return wp.parts.ask_for(p, wp.triple(p) and "cBatonUSlashSuper" or "cBatonUSlash", "attack aim walk")
        end
    end
end

local function invert(wp, p, state, cancel)
    if charge.once(wp, p, state, cancel) and wp.triple(p) and not core.keep(p, "KEEP_ATTACK_SP") then
        return wp.start(p, "inverted", after_mark)
    end
end

function commands.update(wp, p, state)
    local parts = wp.parts
    local index = action_index(state)
    local _, cancel, flags = wp.tracks(p)

    if state.triggered and index == 11 and state.phase2 then
        return wp.start(p, "tornado", after_mark)
    end

    if (state.name == "spiral" or second_mark[index] and (index ~= 21 and index ~= 22 or state.boost_motion and parts.boost_row()))
        and mark_input(wp, p, state, cancel) then
        return
    end

    if index == 21 or index == 22 or index == 69 or index == 70 then
        if descending(wp, p, state, cancel) then
            return
        end
    elseif state.name == "spiral" then
        return spiral_follow(wp, p, state, cancel)
    elseif index == 11 or index == 63 then
        if invert(wp, p, state, cancel) then
            return
        end
    end

    if index ~= 62 and index ~= 66 then
        if parts.boost_idle(p, nil) or parts.boost_window(p, cancel, flags) then
            return wp.start(p, "spiral", state.move and "aim walk" or parts.below_boost(p))
        elseif parts.chord_first(p, cancel) then
            return
        end
    end

    local rows = late[state.class]
    if rows and parts.late_rows(p, rows[1], false, rows[2]) then
        return
    end

    if index == 51 or index == 52 then
        return rise_input(wp, p, state, cancel)
    elseif index == 61 then
        return invert(wp, p, state, cancel)
    end

    focus.commands(wp, p, state, index, cancel, mark_input)
end

local function follow_mark(wp, p, target)
    if rising[target] then
        local moving = target >= 15
        local class

        if moving then
            class = wp.triple(p) and "cBatonMoveAttack2_2" or "cBatonMoveAttack2"
        else
            class = wp.triple(p) and "cBatonVSlashSuper" or "cBatonVSlash"
        end

        return wp.parts.ask_for(p, class)
    elseif target == 8 and commands.direction(p, true) == 1 then
        return wp.parts.ask_for(p, "cBatonBSlash")
    elseif target == 4 or target == 11 then
        local dir = commands.direction(p, true)
        if dir >= 0 then
            return wp.parts.ask_for(p, dir == 1 and "cBatonBSlash" or "cBatonFSlash")
        end

        return wp.parts.ask_for(p, wp.triple(p) and "cBatonSSlashSuper" or "cBatonSSlash")
    end
end

-- Wp10_Pack and WpCommon_Pack check these attacks before BOOST_ACTION_SINGLE.
local hold_first = kit.set(0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 15, 16, 17, 18, 19, 20, 21, 22, 27, 29, 31, 33,
    43, 54, 55, 56, 57, 58, 59, 60, 61, 63, 64, 65, 68, 69, 70)

local vault_first = kit.set("cWpSpOn", "cWpMoveSpOn", "cWpSlidingSpOn", "cIdle", "cMove", "cMoveStop",
    "cDownFaceDownToMove", "cDownFaceUpToMove", "cDamageEx00MoveStop", "cSlingerShoot")
local back_first = kit.set("cAimIdle", "cAimWalk", "cAimWalkStop")

local function before_spiral(class, index, target)
    if index then
        if target == 21 or target == 22 then
            return hold_first[index]
        elseif index == 21 or index == 22 or index == 69 or index == 70 then
            return target <= 12 or target == 17 or target == 18
        elseif index == 4 or index == 11 or index == 63 then
            return rising[target]
        elseif index == 23 or index == 24 then
            return target == 27 or target == 38
        end

        return index == 49 and target == 53
    elseif vault_first[class] then
        return target == 34 or target == 35
    elseif back_first[class] then
        return target == 9
    elseif class == "cStealthAttack" or class == "cPorterRideDismountAttackLand" then
        return target == 21 or target == 22 or class == "cStealthAttack" and rising[target]
    elseif class == "cASkill004Dodge" then
        return target == 23 or target == 28 or target == 31 or target == 35 or target == 54
    end

    return class == "cStealthJumpAttack" and target == 50
end

local function redirect(wp, p, category, target, arg_type, full_arg)
    local state = wp.state
    local index = action_index(state)
    if category == 2 and target == 36 and (index == 25 or index == 26) then
        return false
    end

    if wp.parts.outranked(category, target) then
        return true
    end

    local spiral = wp.pending and wp.pending.name == "spiral"

    if category ~= 2 then
        if full_arg and (state.name == "spiral" or spiral and state.class ~= "cASkill004Dodge") then
            local sub, index = core.optional_action(full_arg:get_field("_SubActionIDCache"))
            return sub == 2 and index <= 1
        end

        return false
    end

    if spiral and not before_spiral(state.class, index, target) then
        return true
    elseif state.air_dodge == kit.frame and (target == 49 or target == 53) then
        return true
    elseif state.name == "spiral" then
        return reaping[target] or sweeping[target] or target == 54
    elseif target == 31 then
        local mark = marks[commands.direction(p)]
        return mark and wp.start(p, mark)
    elseif target == 26 or target == 25 then
        return target == 25 and wp.aim_locked
    elseif target == 36 and index == 66 then
        return wp.start(p, "rise_land")
    elseif target == 54 and wp.parts.boost_row() then
        return wp.start(p, "charge")
    elseif first_mark[index] then
        return follow_mark(wp, p, target)
    elseif target == 11 and wp.parts.boost_row() and index ~= 63 then
        return wp.start(p, "tornado")
    elseif index and index >= 15 and index <= 18 and target == 10 then
        return wp.parts.ask_for(p, "cBatonSSlash")
    elseif index == 61 and sweeping[target] then
        return wp.triple(p) and wp.start(p, "inverted") or finish(wp, p)
    elseif index == 67 then
        if target == 21 or target == 22 then
            -- Wp10_Pack 25/26 consume the charged release. 22/23 are Triangle + Circle.
            return not arg_type:is_a("app.btable.PlCommand.cRequestActionArg")
        elseif sweeping[target] then
            if wp.triple(p) and kit.aiming(p) then
                return wp.parts.ask_for(p, "cBatonUpSlashSuper")
            end

            if target ~= 9 then
                return finish(wp, p)
            end
        end
    elseif state.name == "combo" and target == 9 then
        return finish(wp, p)
    end
end

local function request(wp, p, args, full)
    if kit.not_ours(p, args[3]) then
        return
    end

    local arg = sdk.to_managed_object(args[4])
    local td = arg:get_type_definition()
    if full and not td:is_a("app.btable.PlCommand.cSelectActionArgFullBase")
        or not full and not td:is_a("app.btable.AppBTableUtil.cSelectActionArgBase") then
        return
    end

    local category, index = core.optional_action(arg:get_field(full and "_BaseActionIDCache" or "_ActionID"))

    if not full and sdk.to_managed_object(args[3]):call(API.layer) ~= base then
        if wp.state.category == 2 and wp.state.index == 37 and category == 2 and index <= 1 and not wp.pending then
            wp.parts.ask_for(p, "cIdle")
        end

        return
    end

    if category then
        return redirect(wp, p, category, index, td, full and arg)
    end
end

function commands.install(wp)
    wp.direction = commands.direction

    local function bind(owner, method, full)
        if method then
            core.shared_pre(owner, method, function(args)
                local p = wp.player()
                if p and wp.ready and wp.state and core.guard("glaive follow-up", request, wp, p, args, full) then
                    return sdk.PreHookResult.SKIP_ORIGINAL
                end
            end)
        end
    end

    bind("app.btable.PlCommand.cRequestAction", API.request, false)
    bind("app.btable.PlCommand.cRequestActionFull", API.full, true)
end

function commands.leave(wp)
    wp.aim_locked, wp.air_aims = nil, nil
end

return commands
