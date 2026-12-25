local core = require("ascendance.core")
local flags = require("ascendance.quest.araketa.enemy.continue")
local attack = {}
local owners = {}
local installed

local bindings = {
    em = { "app.cEnemyContextHolder", "get_Em()" },
    flags = { "app.cEnemyContext", "get_ContinueFlag()" },
    on = { "ace.cSafeContinueFlagGroup", "on(System.UInt32)" },
    off = { "ace.cSafeContinueFlagGroup", "off(System.UInt32)" },
    character = { "app.CharacterBase", "offContinueFlag(app.CharacterDef.CONTINUE_FLAG)" },
    update = { "app.cEmModuleArea", "updateCurrentAreaNo(app.cEnemyContextHolder)" },
    check = { "app.cEmModuleArea", "isUpdateCurrentAreaNo(System.Boolean, app.cEnemyContextHolder)" },
}

local api = core.api(bindings)

local disable = {
    core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_ACTION_CANCEL"),
    core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_DAMAGE_ACTION"),
    core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_DIE"),
    core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_PRESS_ONLY_EM"),
    core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_CONST_CHARACTER"),
    core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_AREA_MOVE"),
}

local control = core.enum("app.EnemyDef.CONTINUE_FLAG", "DISABLE_CHARA_CTRL")
local character = core.enum("app.CharacterDef.CONTINUE_FLAG", "DISABLE_CHARA_CTRL")

-- acSpecialAttack.postUpdate, beta 0xa1a5f0.
local function update(behavior, value, row)
    local setting = behavior.actors[row.id].actor._AcSpAttack
    local group = behavior.holder:call(api.em):call(api.flags)

    if behavior.member.CurrentUniqueInterruptType == 2 then
        flags.on(behavior, 18)
    end

    if setting.IsDisableOther then
        for _, bit in ipairs(disable) do
            group:call(api.on, bit)
        end
    end

    if setting.IsDisableCharaCtrl then
        group:call(api.on, control)
    else
        group:call(api.off, control)
        behavior.character:call(api.character, character)
    end

    return value
end

attack.virtual = {
    method = { "app.cCharacterActionBase", "update()" },
    post = update,
}

local function locked(holder)
    local owner = next(owners) and owners[sdk.to_int64(holder)]
    return owner and flags.check(owner, 18)
end

local function updateArea(args)
    if locked(args[3]) then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function checkArea(args)
    if locked(args[4]) then
        thread.get_hook_storage().blocked = true
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end

local function checked(value)
    if thread.get_hook_storage().blocked then
        return sdk.to_ptr(0)
    end

    return value
end

function attack.prepare()
    if installed then
        return true
    end

    for key in pairs(bindings) do
        if not api[key] then
            return nil, "Missing Araketa attack binding " .. key
        end
    end

    for i = 1, 6 do
        if not disable[i] then
            return nil, "Missing Araketa attack flag"
        end
    end

    if not (control and character and thread.get_hook_storage) then
        return nil, "Missing Araketa controller flag"
    end

    -- The area update inlines the same check at 0x7c98d7 as isUpdateCurrentAreaNo at 0xd46d2aa.
    core.shared_pre(bindings.update[1], api.update, updateArea)
    sdk.hook(sdk.find_type_definition(bindings.check[1]):get_method(api.check), checkArea, checked)
    installed = true
    return true
end

function attack.initialize(behavior, row, state)
    local key = behavior.holder:get_address()
    assert(installed and (not owners[key] or owners[key] == behavior), "Araketa attack owner changed")
    owners[key] = behavior
    behavior.attackKey = key
    state.actor._AcSpAttack = { IsDisableCharaCtrl = row.special, IsDisableOther = true }
end

function attack.retire(behavior)
    local key = behavior.attackKey
    if key and owners[key] == behavior then
        owners[key] = nil
    end

    behavior.attackKey = nil
    flags.retire(behavior)
end

return attack
