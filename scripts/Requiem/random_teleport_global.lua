---@omw-context global
-- Morrowind Requiem v0.96z81fk
-- Global authority for Random Teleport. GameObject:teleport is global-only.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local balance = require('scripts.Requiem.balance_config')
local cfg = balance.randomTeleport or {}
local TAG = '[Requiem:RandomTeleport]'

local function validObject(obj)
    if not obj then return false end
    local ok, valid = pcall(function() return obj:isValid() end)
    return ok and valid == true
end

local function teleportPlayer(data)
    if cfg.enabled == false or type(data) ~= 'table' then return end
    local player = data.player
    local destination = data.destination
    if not validObject(player) or not destination or not player.cell then return end

    local from = player.position
    local cell = player.cell
    local rotation = player.rotation
    local ok, err = pcall(player.teleport, player, cell, destination, rotation)

    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format(
            '%s EXECUTE | ok=%s | method=%s | distance=%.1f | cell=%s | from=(%.1f,%.1f,%.1f) | to=(%.1f,%.1f,%.1f) | err=%s',
            TAG, tostring(ok), tostring(data.method or '?'), tonumber(data.distance) or 0.0,
            tostring(cell.name or cell.id or '?'),
            from.x, from.y, from.z,
            destination.x, destination.y, destination.z,
            ok and '' or tostring(err)
        )) end
    end
end

return {
    eventHandlers = {
        RequiemRandomTeleportRequest = teleportPlayer,
    },
}
