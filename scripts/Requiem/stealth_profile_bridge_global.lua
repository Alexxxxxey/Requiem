---@omw-context global
-- Morrowind Requiem v0.96y
-- Broadcasts the player's resolved Sneak/perk profile to actor-local observers.

local world = require('openmw.world')
local theft = require('scripts.Requiem.property_theft_debug')
local cached = nil

local function sendTo(actor)
    if not cached or not actor then return end
    pcall(function() actor:sendEvent('RequiemPlayerStealthProfileSnapshot', cached) end)
end

local function broadcast()
    if not cached then return end
    for _, actor in ipairs(world.activeActors or {}) do sendTo(actor) end
end

return {
    engineHandlers = {onInit=theft.install,onLoad=function() cached=nil; theft.reset(); theft.install() end,onUpdate=theft.update},
    eventHandlers = {
        RequiemPropertyPickupConfirm = theft.confirm,
        RequiemPlayerStealthProfileUpdate = function(data)
            if type(data) ~= 'table' or tonumber(data.version) ~= 1 then return end
            cached = data
            broadcast()
        end,
        RequiemPlayerStealthProfileRequest = function(data)
            if type(data) ~= 'table' then return end
            sendTo(data.actor)
        end,
    },
}
