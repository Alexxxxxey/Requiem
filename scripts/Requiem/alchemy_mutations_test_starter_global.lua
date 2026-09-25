---@omw-context global
-- Dedicated v0.96z81cb mutation-perk test bootstrap.
-- Prepares only the skill/point prerequisites; mutation perks remain manual so
-- the constellation, parent edges and each onAdd gameplay transition are tested.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local balance = require('scripts.Requiem.balance_config')
local cfg = (((((balance.perks or {}).alchemy or {}).mutations or {}).testBootstrap) or {})
local TAG = '[Requiem:AlchemyMutationTest] '

local pending = nil

local function onPlayerAdded(player)
    if cfg.enabled ~= true or not player then return end
    pending = { player=player, elapsed=0.0 }
    if requiemDebugEnabled() then print(string.format('%sQUEUED | v0.96z81cb | Alchemy=%d | perkPoints>=%d | delay=%.2fs',
        TAG,
        math.max(0, math.floor(tonumber(cfg.setAlchemySkill) or 100)),
        math.max(0, math.floor(tonumber(cfg.ensurePerkPoints) or 12)),
        math.max(0.10, tonumber(cfg.dispatchDelaySeconds) or 0.55))) end
end

local function onUpdate(dt)
    if not pending or not pending.player then return end
    pending.elapsed = pending.elapsed + math.max(0.0, tonumber(dt) or 0.0)
    if pending.elapsed < math.max(0.10, tonumber(cfg.dispatchDelaySeconds) or 0.55) then return end

    local skill = math.max(0, math.floor(tonumber(cfg.setAlchemySkill) or 100))
    local points = math.max(0, math.floor(tonumber(cfg.ensurePerkPoints) or 12))
    pending.player:sendEvent('RequiemAlchemyMvpTestSetup', { skill=skill })
    pending.player:sendEvent('RequiemEnsurePerkPoints', { target=points, source='Alchemy mutation v0.96z81cb test' })
    if requiemDebugEnabled() then print(string.format('%sREADY | Alchemy=%d | perkPoints>=%d | buy mutation perks manually in Alchemy tree', TAG, skill, points)) end
    pending = nil
end

return { engineHandlers = { onPlayerAdded=onPlayerAdded, onUpdate=onUpdate } }
