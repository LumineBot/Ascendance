local flags = {}
local bits = { [18] = 1, [97] = 2, [8] = 4, [108] = 8 }

function flags.maskType()
    local group = sdk.find_type_definition("app.mcEnemyFlyMaskMoveBitActivater")
    if group and group:get_field("_Character") and group:get_field("_Context") and group:get_field("_IsEnableRelation") then
        return group
    end
end

local function releaseMask(behavior, state)
    local component = state.mask
    if component then
        local character, context = component:get_field("_Character"), component:get_field("_Context")
        if character and context and character:get_address() == behavior.character:get_address()
            and context:get_address() == behavior.holder:get_address() and not component:get_field("_IsEnableRelation") then
            component:set_field("_IsEnableRelation", true)
        end

        state.mask = nil
    end
end

-- EnemyCharacter.doUpdateBegin advances group 3 at 0x944578f before the extension at 0x94460c5.
function flags.advance(behavior)
    local state = behavior.continueFlags
    if state then
        state.active = state.active & state.keep
        state.keep = 0

        if state.mask and state.active & bits[97] == 0 then
            releaseMask(behavior, state)
        end
    end
end

function flags.on(behavior, id)
    local bit = assert(bits[id], "Unknown Araketa continue flag")
    local state = behavior.continueFlags
    if not state then
        state = { active = 0, keep = 0 }
        behavior.continueFlags = state
    end

    state.active = state.active | bit
    state.keep = state.keep | bit
    return true
end

function flags.check(behavior, id)
    local state = behavior.continueFlags
    return state ~= nil and state.active & bits[id] ~= 0
end

-- 0x60c6f08 recomputes the relation on every action entry.
function flags.mask(behavior, component, entered)
    local state = behavior.continueFlags

    if entered then
        state.mask = nil
    end

    if component and component:get_field("_IsEnableRelation") then
        state.mask = component
        component:set_field("_IsEnableRelation", false)
    end
end

function flags.retire(behavior)
    if behavior.continueFlags then
        releaseMask(behavior, behavior.continueFlags)
    end

    behavior.continueFlags = nil
end

return flags
