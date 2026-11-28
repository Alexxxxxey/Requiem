---@omw-context player
-- Morrowind Requiem v0.70b
-- Public read-only spell-cost API for Stats/Magic Window integration.

local self = require('openmw.self')
local types = require('openmw.types')
local rules = require('scripts.Requiem.magic_cost_rules')

local Actor = types.Actor

local function selectedBreakdown()
    local spell = Actor.getSelectedSpell(self)
    if not spell then return nil end
    return rules.getCostBreakdown(spell)
end

return {
    interfaceName = 'RequiemMagicCost',
    interface = {
        version = 6,
        getChannelCost = rules.getChannelCost,
        getCostBreakdown = function(spellOrId)
            return rules.getCostBreakdown(spellOrId)
        end,
        getSelectedSpellCostBreakdown = selectedBreakdown,
        getFinalCost = function(spellOrId)
            local b = rules.getCostBreakdown(spellOrId)
            return b and b.finalCost or nil
        end,
        getRank = function(spellOrId)
            local meta = select(1, rules.metaFrom(spellOrId))
            return meta and meta.rank or nil
        end,
        isImplementedSpell = rules.isImplementedSpell,
    },
}
