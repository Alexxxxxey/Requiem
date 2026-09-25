-- Morrowind Requiem v0.96z79
-- Focused Health Regeneration test bootstrap.
-- Lowers the player's current Health once and ensures the technical +50%
-- regeneration spell is available, so the new pipeline can be tested quickly.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local ui = require('openmw.ui')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local cfg = ((balance.healthRegen or {}).testBootstrap or {})
local testSpell = (((balance.pureBonuses or {}).testSpells or {}).healthRegeneration or {})
local L = core.l10n('Requiem')

local elapsed = 0.0
local done = false

local function setup()
    if done or cfg.enabled ~= true then return end
    done = true

    local spells = Actor.spells(self)
    if testSpell.id and not spells[testSpell.id] then
        spells:add(testSpell.id)
    end

    local health = Actor.stats.dynamic.health(self)
    local maximum = math.max(0.0, (tonumber(health.base) or 0.0) + (tonumber(health.modifier) or 0.0))
    local fraction = math.max(0.05, math.min(0.95, tonumber(cfg.initialHealthFraction) or 0.50))
    if maximum > 1.0 then
        health.current = math.max(1.0, maximum * fraction)
    end

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:HealthRegenTest] v0.96z79 READY | health=%.2f/%.2f | testSpell=%s | magnitude=%s%% | expectedRate=%.3f%% Max Health/s',
        tonumber(health.current) or 0.0,
        maximum,
        tostring(testSpell.id),
        tostring(testSpell.magnitude or 0),
        (tonumber((balance.healthRegen or {}).basePercentMaxHealthPerSecond) or 0.20) * ((tonumber(testSpell.magnitude) or 0.0) / 100.0)
    )) end
    ui.showMessage(L('HealthRegenTestReady'))
end

return {
    engineHandlers = {
        onUpdate = function(dt)
            if done or cfg.enabled ~= true then return end
            elapsed = elapsed + math.max(0.0, tonumber(dt) or 0.0)
            if elapsed >= math.max(0.0, tonumber(cfg.delaySeconds) or 3.0) then
                setup()
            end
        end,
    },
}
