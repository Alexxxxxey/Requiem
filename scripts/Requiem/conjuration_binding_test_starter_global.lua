---@omw-context global
-- Morrowind Requiem v0.96z81go
-- Dedicated startup fixture for the completed summon-perk branch.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local world = require('openmw.world')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')

local Player = types.Player
local cfg = (((balance.magic or {}).conjuration or {}).testBootstrap or {})
local TAG = '[Requiem:ConjurationBindingTest]'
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
    if requiemDebugEnabled() then print(TAG .. ' QUEUED | z81gm | summon perk branch: Elemental Binding -> potent Atronachs | Knowledge of Oblivion -> potent Daedra | Dominion over Oblivion -> superior Daedra') end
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
    if not ready then pending.elapsed = DELAY - 0.25 return end

    -- IMPORTANT: clear pending before sending any setup events or writing diagnostics.
    -- A failure below must never turn the startup fixture into an every-frame loop.
    local player = pending.player
    pending = nil

    player:sendEvent('RequiemConjurationTestSetup', {})
    local points = math.max(0, math.floor(tonumber(cfg.grantPerkPoints) or 20))
    player:sendEvent('RequiemEnsurePerkPoints', {
        target = points,
        source = 'v0.96z81go daedra rank test',
    })
    if requiemDebugEnabled() then print(TAG .. ' READY | one-shot=true | Conjuration=100 | curated summons | single +MaxMagicka test effect | perkPoints=' .. tostring(points) .. ' | TEST: base summon -> buy Elemental Binding -> Atronach variant=potent -> Knowledge of Oblivion -> non-elemental Daedra variant=potent -> Dominion -> variant=superior') end
end

return {
    engineHandlers = {
        onPlayerAdded = onPlayerAdded,
        onUpdate = onUpdate,
    },
}
