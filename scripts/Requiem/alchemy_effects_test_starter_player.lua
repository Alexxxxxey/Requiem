-- Morrowind Requiem v0.96z79b
-- Developer-only starter for the Alchemy Magic Effect foundation.
-- Grants only technical self-test spells; no skills, perks, inventory, or world state are changed.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local ui = require('openmw.ui')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local L = core.l10n('Requiem')
local cfg = balance.alchemyEffectFoundationTest or {}
local tests = ((balance.pureBonuses or {}).testSpells or {})
local done = false

local function grant()
    if done or cfg.enabled ~= true or cfg.grantTestSpells ~= true then return end
    done = true
    local spells = Actor.spells(self)
    local granted = 0
    for _, def in pairs(tests) do
        if def.alchemyFoundation == true and def.id and not spells[def.id] then
            spells:add(def.id)
            granted = granted + 1
        end
    end
    if requiemDebugEnabled() then print(string.format('[Requiem:AlchemyEffectsTest] v0.96z79b READY | granted=%d | foundationOnly=true', granted)) end
    ui.showMessage(L('AlchemyEffectFoundationTestReady'))
end

return {
    engineHandlers = {
        onUpdate = function()
            grant()
        end,
    },
}
