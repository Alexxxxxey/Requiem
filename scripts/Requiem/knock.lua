-- Knock effect only. Casting, payment, aiming, noise and XP belong to shared paths.
local balance = require('scripts.Requiem.balance_config')
local catalog = require('scripts.Requiem.spell_catalog')
local profiles = require('scripts.Requiem.spell_cast_profiles')
local security = require('scripts.Requiem.security_rules')
local scrollRules = require('scripts.Requiem.channel_scroll_rules')
local M = {}

function M.definition(spellId)
    local spell = catalog.get(spellId)
    if not spell or not catalog.hasTag(spell, 'knock') then return nil end
    return balance.magic.alteration.spells[spell.id], spell
end

function M.maxTier(spellId, empowered, castSource)
    if castSource ~= nil then
        -- The GLOBAL receipt authenticates this record. Its ceiling comes only
        -- from our catalog, never from a numeric field supplied in a cast event.
        local kind=type(castSource)=='table' and castSource.kind
        local scroll = kind=='scroll' and scrollRules.byRecord(castSource.recordId)
            or kind=='enchantedItem' and require('scripts.Requiem.channel_item_profiles').byRecord(castSource.recordId)
        local profile = profiles.get(spellId)
        if not scroll or scroll.castType ~= 'release'
            or scroll.recordId ~= castSource.recordId or scroll.spellId ~= spellId
            or not profile or profile.targetEffect ~= 'knock' then return nil end
        local ceiling = scroll.knockMaxTier
        if type(ceiling) ~= 'number' or ceiling ~= ceiling or ceiling < 1
            or ceiling >= math.huge or ceiling ~= math.floor(ceiling) then return nil end
        for _, row in ipairs(security.config().lockTiers) do
            if row.tier == ceiling then return ceiling end
        end
        return nil
    end
    local def = M.definition(spellId)
    if not def then return nil end
    local boost = profiles.empoweredDefinition(profiles.get(spellId))
    return empowered and boost and boost.maxTier or def.maxTier
end

function M.tierNameKey(tier)
    for _, row in ipairs(security.config().lockTiers) do
        if row.tier == tier then return security.tierNameKey(row) end
    end
end

function M.apply(target, spellId, empowered, data)
    local maxTier = M.maxTier(spellId, empowered, data and data.castSource)
    if not maxTier then return { result = 'INVALID_SPELL' } end
    local state = security.resolveLock(target)
    state.maxTier = maxTier
    if state.result ~= 'LOCKED' then return state end
    if state.tier > maxTier then state.result = 'TOO_STRONG'; return state end
    -- Do not activate: trap, ownership and crime state are deliberately untouched.
    require('openmw.types').Lockable.unlock(target)
    state.result = 'OPEN'
    return state
end

return M
