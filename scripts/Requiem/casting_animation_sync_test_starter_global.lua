---@omw-context global
-- Morrowind Requiem v0.96z81gf
-- Focused startup fixture for frame-synced preparation + preparation-time Magicka reservation + preparation audio.
-- Golden Saint is selected because Quick Cast is intentionally disabled for it,
-- proving that the timing layer is shared by Ready/Empowered casting as well.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local world = require('openmw.world')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')

local Player = types.Player
local cfg = (((balance.magic or {}).conjuration or {}).testBootstrap or {})
local TAG = '[Requiem:CastingAnimationSyncStarter]'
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
    if requiemDebugEnabled() then print(TAG .. ' QUEUED | z81gc | frame-synced preparation + PRECAST MAGICKA RESERVATION + PREPARATION AUDIO | compare Scamp=0.45s and Golden Saint=1.60s') end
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
            source = 'v0.96z81gf silent ready hold starter',
        })
    end
    if requiemDebugEnabled() then print(string.format(TAG .. ' DISPATCH | curated summons + 1000 test Magicka | selected=%s | TEST both: Scamp Quick Cast 0.45s and Golden Saint Ready 1.60s; Magicka must be deducted when preparation STARTS; early cancel must refund it; insufficient Magicka must block preparation before animation; READY release must summon immediately with no second cost check; preparation cast sound must keep looping through READY until release/cancel; release must stop the loop and play a distinct school hit sound; buy Empowered Casting to verify x1.5 reservation | perkPoints=%d', tostring(cfg.selectSpellId), points)) end
    pending = nil
end

return {
    engineHandlers = {
        onPlayerAdded = onPlayerAdded,
        onUpdate = onUpdate,
    },
}
