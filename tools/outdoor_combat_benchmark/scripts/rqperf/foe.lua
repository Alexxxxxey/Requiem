local self = require('openmw.self')
local AI = require('openmw.interfaces').AI
local nearby = require('openmw.nearby')
local Actor = require('openmw.types').Actor
local maintainHealth = require('scripts.rqperf.health')
local elapsed = 2
local guard, wanted, equipRequested, started
local right = Actor.EQUIPMENT_SLOT.CarriedRight

local function setupGuard()
    if not equipRequested then
        local item = Actor.inventory(self):find(wanted)
        if not item then return end
        local slots = Actor.getEquipment(self)
        if not slots[right] or slots[right].recordId ~= wanted then
            slots[right] = item
            Actor.setEquipment(self, slots)
        end
        equipRequested = true
    elseif nearby.players[1] then
        AI.startPackage({type='Combat', target=nearby.players[1]})
        started = true
    end
end

local function observe(dt)
    maintainHealth(self)
    if guard and not started then setupGuard() end
    elapsed = elapsed + dt
    if elapsed < 2 then return end
    elapsed = 0

    local engaged = false
    for _, target in ipairs(AI.getTargets('Combat')) do
        if target == nearby.players[1] then engaged = true end
    end
    local detail = ''
    if guard then
        local hand = Actor.getEquipment(self, right)
        detail = ' guard=' .. guard .. ' hand=' .. (hand and hand.recordId or 'empty')
    end
    print('RQFOE ' .. self.id .. ' engaged=' .. tostring(engaged) .. detail)
end

local function onInit(data)
    if data then guard, wanted = data.guard, data.weapon end
end

return {engineHandlers={onInit=onInit, onUpdate=observe}}
