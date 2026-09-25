---@omw-context global
-- Morrowind Requiem v0.96z81hp6
-- Clean one-shot starter for the current Alteration Mage Armor test slice only.

local world = require('openmw.world')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')

local Player = types.Player
local cfg = (((balance.magic or {}).alteration or {}).testBootstrap or {})
local pending = nil
local DELAY = 0.75

local function valid(player)
    if not player then return false end
    local ok, result = pcall(player.isValid, player)
    return ok and result == true
end

local function onPlayerAdded(player)
    if cfg.enabled ~= true then return end
    pending = { player = player, elapsed = 0.0 }
end

local function onUpdate(dt)
    if not pending then return end
    if not valid(pending.player) then pending = nil return end
    pending.elapsed = pending.elapsed + math.max(0.0, tonumber(dt) or 0.0)
    if pending.elapsed < DELAY then return end

    local ready = true
    if Player and type(Player.isCharGenFinished) == 'function' then
        local ok, value = pcall(Player.isCharGenFinished, pending.player)
        ready = ok and value == true
    end
    if not ready then pending.elapsed = DELAY - 0.20 return end

    local player = pending.player
    pending = nil
    player:sendEvent('RequiemAlterationMageArmorTestSetup', {})
    local points = math.max(0, math.floor(tonumber(cfg.grantPerkPoints) or 0))
    if points > 0 then
        player:sendEvent('RequiemEnsurePerkPoints', { target = points, source = 'v0.96z81hp6 Mage Armor test' })
    end
end

return {
    engineHandlers = {
        onPlayerAdded = onPlayerAdded,
        onUpdate = onUpdate,
    },
}
