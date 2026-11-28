---@omw-context local
-- Temporary actor setup for the Cure Poison on Touch gameplay test.
local self = require('openmw.self')
local types = require('openmw.types')
local cfg = require('scripts.Requiem.balance_config').restorationPoisonCure.testFixture

local function onInit()
    if cfg.enabled ~= true then return end
    local health = types.Actor.stats.dynamic.health(self)
    health.base = cfg.targetHealth
    health.current = cfg.targetHealth
    types.Actor.stats.ai.fight(self).base = 0
    types.Actor.stats.ai.flee(self).base = 0
    types.Actor.activeSpells(self):add({
        id=cfg.spellId,effects={0},caster=self,stackable=false,
        ignoreResistances=true,ignoreSpellAbsorption=true,ignoreReflect=true,
    })
    print('[Requiem:PoisonTest] READY | actor='..tostring(self.object.id)
        ..' | health='..tostring(cfg.targetHealth)..' | spell='..cfg.spellId)
end

return {engineHandlers={onInit=onInit}}
