---@omw-context global
-- Morrowind Requiem v0.96z81fw
-- Dedicated startup fixture for the Quick Cast input-authority regression test.
-- It prepares the same Conjuration character fixture as PART 2, but its log
-- marker is unique so a test log proves the z81fw build is actually loaded.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local world = require('openmw.world')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')

local Player = types.Player
local cfg = (((balance.magic or {}).conjuration or {}).testBootstrap or {})
local TAG = '[Requiem:CastingInputAuthorityStarter]'
local DELAY = 1.0
local pending = nil

local function valid(player)
    if not player then return false end
    local ok, result = pcall(player.isValid, player)
    return ok and result == true
end

local function onPlayerAdded(player)
    if cfg.enabled ~= true then return end
    pending = { player = player, elapsed = 0.0 }
    if requiemDebugEnabled() then print(TAG .. ' QUEUED | z81fw | dedicated Requiem Quick Cast action test | native OSSC binding must be unbound') end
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
    if not ready then
        pending.elapsed = DELAY - 0.25
        return
    end

    pending.player:sendEvent('RequiemConjurationTestSetup', {})
    local points = math.max(0, math.floor(tonumber(cfg.grantPerkPoints) or 0))
    if points > 0 then
        pending.player:sendEvent('RequiemEnsurePerkPoints', {
            target = points,
            source = 'v0.96z81fw Quick Cast input-authority starter',
        })
    end
    if requiemDebugEnabled() then print(string.format(TAG .. ' DISPATCH | grants curated summons + 1000 test Magicka | selects Scamp | perkPoints=%d | TEST: tap <0.45s must NOT summon', points)) end
    pending = nil
end

return {
    engineHandlers = {
        onPlayerAdded = onPlayerAdded,
        onUpdate = onUpdate,
    },
}
