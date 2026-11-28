-- Pure one-hit resolver for Requiem-owned elemental or Sun magic damage. Callers provide
-- the target's CURRENT effective native effect magnitudes (including Requiem's
-- independently capped Magic/Element composition and post-cap corrections) and one explicit random roll
-- per protection. This module does not mutate any actor or start a spell.
local M = {}

function M.magicMultiplier(actor)
    local effects=require('openmw.types').Actor.activeEffects(actor)
    local resistance=effects and effects:getEffect('resistmagicka')
    local weakness=effects and effects:getEffect('weaknesstomagicka')
    return math.max(0,1-((resistance and resistance.magnitude or 0)
        -(weakness and weakness.magnitude or 0))/100)
end

local function percent(value)
    return math.max(0, math.min(100, tonumber(value) or 0))
end

function M.resolve(baseHealth, baseResource, resistance, weakness, reflectChance, absorbChance, random, canReflect)
    random = random or math.random
    if canReflect and percent(reflectChance) > 0 and random() < percent(reflectChance) / 100 then
        return { outcome = 'reflect', health = 0, resource = 0 }
    end
    if percent(absorbChance) > 0 and random() < percent(absorbChance) / 100 then
        return { outcome = 'absorb', health = 0, resource = 0 }
    end
    local netResistance = (tonumber(resistance) or 0) - (tonumber(weakness) or 0)
    local multiplier = math.max(0, 1 - netResistance / 100)
    return {
        outcome = 'damage', multiplier = multiplier,
        health = math.max(0, tonumber(baseHealth) or 0) * multiplier,
        resource = math.max(0, tonumber(baseResource) or 0) * multiplier,
    }
end

-- A mixed elemental/physical projectile is still one incoming spell. Physical
-- mitigation runs only after that single magic-defense decision succeeds.
function M.resolvePayload(payload, resistance, weakness, reflectChance, absorbChance, random, canReflect, physicalMitigation)
    payload=payload or {}
    local result=M.resolve(payload.healthMagic or payload.healthElemental,payload.resourceDamage,resistance,weakness,
        reflectChance,absorbChance,random,canReflect)
    result.physical=0
    if result.outcome=='damage' and (tonumber(payload.healthPhysical) or 0)>0 then
        result.physical=math.max(0,tonumber(physicalMitigation(payload.healthPhysical)) or 0)
    end
    return result
end

return M
