local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local catalog = require('scripts.Requiem.enchantment_catalog')
local service = balance.npcCraftServices.enchanting
local masterEffects = {}
for _, key in ipairs(catalog.learnableKeys()) do masterEffects[key] = true end

local M = {}

function M.profile(artisan, customer)
    if not artisan or not artisan:isValid() or not types.NPC.objectIsInstance(artisan)
        or not artisan.enabled or not customer or not customer.cell or artisan.cell ~= customer.cell
        or types.Actor.isDead(artisan) or not types.NPC.record(artisan).servicesOffered.Enchanting then
        return nil, 'service-unavailable'
    end
    local profile = service.artisans[artisan.recordId:lower()]
    if not profile then return nil, 'service-unavailable' end
    if profile.factionId then
        if types.NPC.isExpelled(customer, profile.factionId) then return nil, 'service-expelled', profile end
        if types.NPC.getFactionRank(customer, profile.factionId) < profile.minimumFactionRank then
            return nil, 'service-rank', profile
        end
    end
    return profile
end

function M.knownEffects(profile)
    return profile.rank == 'master' and masterEffects or profile.effects
end

function M.status(profile)
    local tier = balance.perks.enchanting[profile.rank]
    return {
        fundamentals=true, canEnchant=true, canRecharge=true, canDisenchant=false,
        master=profile.rank=='master', maxEffects=tier.maxEffects or 1, maxSoulPower=tier.maxSoulPower,
    }
end

return M
