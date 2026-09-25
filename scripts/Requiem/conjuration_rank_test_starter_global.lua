---@omw-context global
-- Morrowind Requiem v0.96z81fv
-- Dedicated startup fixture for CAST PROFILES PART 2 / Ready-Magic empowerment.
-- It delegates character/spell setup to the PLAYER Conjuration authority and
-- also ensures enough Requiem perk points to buy the test branch.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local world = require('openmw.world')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')

local Player = types.Player
local cfg = (((balance.magic or {}).conjuration or {}).testBootstrap or {})
local TAG = '[Requiem:ConjurationRankStarter]'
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
    if requiemDebugEnabled() then print(TAG .. ' QUEUED | z81fv | Ready Magic empowerment test | Quick Cast remains normal') end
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
        pending.player:sendEvent('RequiemEnsurePerkPoints', { target = points, source = 'v0.96z81fv Conjuration cast-profile starter' })
    end
    if requiemDebugEnabled() then print(string.format(TAG .. ' DISPATCH | grants all curated summons + 1000 test Magicka | selects Scamp | ensures perkPoints=%d', points)) end
    pending = nil
end

return {
    engineHandlers = {
        onPlayerAdded = onPlayerAdded,
        onUpdate = onUpdate,
    },
}
