local effects = require("ascendance.enemy.partner_effect")
local nova = {}
local mt = { __index = nova }

nova.canJump = effects.canJump
nova.dismount = effects.dismount

function nova.new(data, validate, _, enums)
    local attacks = {}

    for _, index in ipairs(data.attacks) do
        attacks[index] = true
    end

    return setmetatable({
        data = data,
        validate = validate,
        enums = enums,
        attacks = attacks,
        active = {},
    }, mt)
end

function nova:lookup(key)
    local slot = self.active[key]
    if slot and not self.validate(slot) then
        self.active[key] = nil
        return
    end

    return slot
end

function nova:forget(owner)
    for key, slot in pairs(self.active) do
        if slot.owner == owner then
            self.active[key] = nil
        end
    end
end

-- 0x565336e uses the previous action only for an empty current ID.
local function detected(self, current, previous, elapsed)
    if current and current.category == -1 and current.index == -1 then
        current = previous
    end

    if not current or current.category ~= 0 then
        return false
    end

    if current.index == self.data.ending then
        local seconds = elapsed()
        return seconds and seconds < self.data.duration
    end

    return self.attacks[current.index]
end

function nova:detect(owner, key, target, current, previous, elapsed)
    if not key or not target then
        return
    end

    local slot = self:lookup(key)
    if not slot or slot.owner ~= owner or slot.target ~= target then
        slot = { owner = owner, key = key, target = target }
    end

    if not self.validate(slot) or not detected(self, current, previous, elapsed) then
        self.active[key] = nil
        return
    end

    slot.banRide = true
    self.active[key] = slot
    return slot
end

function nova:select(key, target)
    local slot = self:lookup(key)
    return slot and slot.target == target
end

-- Beta 0x107869d reads zero on the change frame. All four windows start later.
function nova:evaluate(key, target, current, changed, _, name)
    local rule = self.data.slots[name]
    if changed and self:select(key, target) and rule and rule.minimum and rule.minimum > 0 then
        return 0
    end
end

return nova
