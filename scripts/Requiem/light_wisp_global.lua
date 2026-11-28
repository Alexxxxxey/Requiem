---@omw-context global
local world = require('openmw.world')
local Actor = require('openmw.types').Actor
local orb = require('scripts.Requiem.balance_config').magic.alteration.spells.requiem_alt_light.orb
local light

local function place(data)
    local player = world.players[1]
    if not player then return end
    if not data.position or Actor.isDead(player) or Actor.activeEffects(player):getEffect(orb.effectId).magnitude <= 0 then
        if light and light:isValid() then light:remove() end
        light = nil
        return
    end
    -- A door or teleport can land between sampling and event delivery.
    if player.cell.id ~= data.cellId or (player.position - data.origin):length() > orb.teleportDistance then return end
    if not light or not light:isValid() then light = world.createObject(orb.recordId) end
    light:teleport(player.cell, data.position)
end

-- Save the existing world reference; the native timed effect is the sole
-- lifetime owner. The first player update reconciles it after a load.
return {
    engineHandlers={
        onSave=function() return light end,
        onLoad=function(savedLight) light = savedLight end,
    },
    eventHandlers={RequiemLightWisp=place},
}
