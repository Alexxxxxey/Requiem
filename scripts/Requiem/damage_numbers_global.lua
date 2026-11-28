---@omw-context global
-- Relays nearby actual Health changes to the current player's debug HUD.
local world = require('openmw.world')
local print = require('scripts.Requiem.debug_log').print
local cfg = require('scripts.Requiem.balance_config').damageNumbers
if not cfg or cfg.enabled ~= true then return {} end
local diagnostics = 0

local function valid(actor)
    local ok, value = pcall(function() return actor and actor:isValid() end)
    return ok and value == true
end

local function onDamage(data)
    if type(data) ~= 'table' or not valid(data.target) then return end
    local amount = tonumber(data.amount) or 0
    local kind=data.kind=='heal' and 'heal' or 'damage'
    if amount < (kind=='heal' and cfg.minHealthGain or cfg.minHealthLoss) then return end
    local player = world.players and world.players[1]
    if not valid(player) then return end
    local delta = data.target.position - player.position
    local distance2 = delta.x*delta.x + delta.y*delta.y + delta.z*delta.z
    if distance2 > cfg.maxDistance*cfg.maxDistance then return end
    if cfg.debugLogging and diagnostics < 8 then
        diagnostics = diagnostics + 1
        print(string.format('[Requiem:DamageNumbers] RELAY | target=%s | kind=%s | amount=%.2f | distance=%.0f',
            tostring(data.target.recordId),kind,amount,math.sqrt(distance2)))
    end
    player:sendEvent('RequiemDamageNumberDisplay', {target=data.target,kind=kind,amount=amount})
end

return {eventHandlers={RequiemDamageNumber=onDamage}}
