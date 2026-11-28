---@omw-context load
-- Defense abilities for the automatic Icewind test targets. Spell Absorption
-- enters Requiem's canonical pool; no spell is granted by this LOAD script.
local content = require('openmw.content')
local core = require('openmw.core')
local cfg = require('scripts.Requiem.balance_config').destructionStreams.ownedDelivery.testHarness
local L = core.l10n('Requiem')

local cases = {
    resist50 = {effect='resistfrost',name='IcewindTestResist50'},
    resist90 = {effect='resistfrost',name='IcewindTestResist90'},
    weak50 = {effect='weaknesstofrost',name='IcewindTestWeak50'},
    -- This is the same custom source used by migrated content and Mysticism.
    -- The actor-local derived-effects owner pools it into one capped native
    -- spellabsorption magnitude for both engine spells and the owned resolver.
    absorb80 = {effect='requiem_spell_absorption',name='IcewindTestAbsorb80'},
}

local function onContentFilesLoaded()
    if cfg.enabled ~= true then return end
    for key, def in pairs(cases) do
        assert(content.magicEffects.records[def.effect], 'Missing Icewind test effect: '..def.effect)
        local magnitude = cfg.defenses[key]
        content.spells.records['requiem_icewind_test_'..key] = {
            name=L(def.name),type=content.spells.TYPE.Ability,cost=0,
            starterSpellFlag=false,isAutocalc=false,alwaysSucceedFlag=true,
            effects={{id=def.effect,range=content.RANGE.Self,duration=0,
                magnitudeMin=magnitude,magnitudeMax=magnitude}},
        }
    end
end

return {engineHandlers={onContentFilesLoaded=onContentFilesLoaded}}
