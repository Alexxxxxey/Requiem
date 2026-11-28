-- Caster-side adapter: resolve the public catalog identity before sending an
-- owned hit. Pure victim rules consume the resulting profile without looking
-- up PLAYER-only perk state.
local self=require('openmw.self')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local catalog=require('scripts.Requiem.spell_catalog')
local rules=require('scripts.Requiem.destruction_perk_rules')
local scrollRules=require('scripts.Requiem.channel_scroll_rules')
local pure=require('scripts.Requiem.pure_bonuses')
local M={}

local function publicId(spellId)
    -- Some public spell IDs already end in transport suffixes (Lightning Bolt
    -- and the Cloaks). Prefer the exact catalog identity before stripping the
    -- suffix of an owned payload.
    if catalog.get(spellId) then return spellId end
    for _,suffix in ipairs({'_empowered_segment','_segment','_empowered_bolt',
        '_bolt','_empowered_cloak','_cloak','_empowered_nova','_nova'}) do
        if spellId:sub(-#suffix)==suffix then
            return spellId:sub(1,-#suffix-1)
        end
    end
    return spellId
end

function M.profile(spellId, castSource, snapshot)
    local id=publicId(spellId)
    local meta=catalog.get(id)
    local element=meta and meta.tags and meta.tags.element
    if not element then return nil end
    local perks=I.RequiemActorPerks or I.RequiemPerks
    -- The channel owner already verified the paid staff. Its damage scales
    -- with the wielder's skill, just like a spell cast by that actor.
    if type(castSource)=='table' and castSource.kind=='staff' then castSource=nil end
    local skill=scrollRules.skillValue(id,castSource,function()
        if self.type and self.type==types.Creature then return types.Creature.record(self).magicSkill end
        local skills=types.NPC and types.NPC.stats and types.NPC.stats.skills
        local stat=skills and skills.destruction and skills.destruction(self)
        return stat and stat.base
    end)
    local profile=rules.profile(element,skill,function(id)
        return perks and perks.isActive and perks.isActive(id)==true
    end)
    if profile and element=='fire' then
        profile.fireSpellDamagePercent=snapshot and snapshot.element=='fire'
            and snapshot.fireSpellDamagePercent or pure.effectMagnitude(self,'fireSpellDamage')
    end
    return profile
end

function M.payload(spellId,damage,resource,castSource,snapshot)
    -- Keep the existing live perk/virtual-scroll skill policy. Only the worn
    -- Fire bonus belongs to the projectile's launch-time equipment snapshot.
    local profile=M.profile(spellId,castSource,snapshot)
    return (damage or 0)*rules.healthPowerMultiplier(profile),
        (resource or 0)*rules.powerMultiplier(profile),profile
end

return M
