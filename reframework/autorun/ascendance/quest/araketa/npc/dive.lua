local dive = {}
local mt = { __index = dive }

local function f32(value)
    return (string.unpack("f", string.pack("f", value)))
end

local function action(id)
    return id and id.category == 0 and id.index or nil
end

function dive.new(data, validate, random, enums)
    local self = setmetatable({
        data = data,
        validate = validate,
        random = random,
        enums = enums,
        groups = {},
        active = {},
    }, mt)

    for _, group in ipairs(data.groups) do
        for _, id in ipairs(group.ids) do
            assert(not self.groups[id])
            self.groups[id] = group
        end
    end

    return self
end

function dive:forget(owner)
    for key, slot in pairs(self.active) do
        if slot.owner == owner then
            self.active[key] = nil
        end
    end
end

function dive:clear()
    self.active = {}
end

function dive:lookup(key)
    local slot = self.active[key]
    if slot and not self.validate(slot) then
        self.active[key] = nil
        return
    end

    return slot
end

-- 0x56531be and 0x488f50. The warmup and attack share one random draw.
function dive:detect(owner, key, target, current, previous)
    if not key or not target or not current then
        return
    end

    local slot = self:lookup(key)
    local candidate = { owner = owner, key = key, target = target }
    if not self.validate(candidate) then
        return
    end

    if current.category == -1 and current.index == -1 then
        current = previous
    end

    local group = owner.role == self.enums.boss and self.groups[action(current)]
    if not group then
        self.active[key] = nil
        return
    end

    if not slot or slot.owner ~= owner or slot.target ~= target then
        slot = candidate
        self.active[key] = slot
    end

    if not slot.attack or (slot.attack == self.data.emptyAction and slot.delay == 0) then
        local random = f32(self.random())
        slot.delay = f32(group.delay - f32(math.min(self.data.randomMax, group.delay) * random))
        slot.attack = group.attack
    end

    slot.ignoreRange = true
    slot.banRide = true
    return slot
end

-- 0x56532b1 clears the timing pair and ride ban without clearing the pending range check.
function dive:other(key)
    local slot = self:lookup(key)
    if slot then
        slot.attack, slot.delay, slot.banRide = self.data.emptyAction, 0, nil
    end
end

function dive:special(candidate, lastHit, bosses)
    if candidate.quest or candidate.key ~= lastHit or candidate.fly or candidate.role == self.enums.boss then
        return false
    end

    for _, boss in ipairs(bosses) do
        if boss.group == candidate.group then
            return not self.groups[action(boss.current)]
        end
    end

    return false
end

-- 0x82069a keeps the table selectable during the lead-in. Only the streak evaluator waits for the attack.
function dive:select(key, target, current, changed, seconds)
    local slot = self:lookup(key)
    if not slot or slot.target ~= target or not current then
        return false
    end

    if action(current) ~= slot.attack then
        return true
    end

    return seconds ~= nil and (changed and 0 or seconds) < f32(slot.delay + self.data.duration)
end

function dive:evaluate(key, target, current, changed, seconds, name)
    local slot, data = self:lookup(key), self.data.slots[name]
    if not slot or slot.target ~= target or action(current) ~= slot.attack or seconds == nil or not data or data.early == nil then
        return 0
    end

    local threshold = data.early and math.max(0, f32(slot.delay + self.data.lead)) or slot.delay
    return (changed and 0 or seconds) >= threshold and 1 or 0
end

local effects = require("ascendance.enemy.partner_effect")
dive.canJump = effects.canJump
dive.dismount = effects.dismount

return dive
