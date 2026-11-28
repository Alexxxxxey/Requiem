-- Caster-owned Restoration power. Callers provide the caster's perk lookup;
-- actor-local interfaces are never inferred from a target or global player.
local config=require('scripts.Requiem.balance_config')
local balance=config.restorationPerks
local catalog=require('scripts.Requiem.spell_catalog')
local scrollRules=require('scripts.Requiem.channel_scroll_rules')
local M={}

M.ids={focusedMind='requiem.restoration.focused_mind',
    improvedHealing='requiem.restoration.improved_healing',
    respite='requiem.restoration.respite',
    exorcism='requiem.restoration.exorcism'}

function M.baseSkill(caster)
    if caster and caster.type then
        local creature=require('openmw.types').Creature
        if caster.type==creature then return creature.record(caster).magicSkill end
    end
    if not caster then return 0 end
    local ok,stat=pcall(function()
        return require('openmw.types').NPC.stats.skills.restoration(caster)
    end)
    return ok and stat and math.max(0,tonumber(stat.base) or 0) or 0
end

local function owns(hasPerk,id)
    return type(hasPerk)=='function' and hasPerk(id)==true
end

local function skillValue(caster,spellId,castSource)
    return scrollRules.skillValue(spellId,castSource,function()return M.baseSkill(caster)end)
end

local function skillMultiplier(caster,hasPerk,id,percentPerSkill,spellId,castSource)
    if not owns(hasPerk,id) then return 1 end
    return 1+skillValue(caster,spellId,castSource)*percentPerSkill/100
end

function M.focusedMindMultiplier(hasPerk)
    return owns(hasPerk,M.ids.focusedMind)
        and balance.focusedMind.percentMagickaRegenMultiplier or 1
end

function M.healingMultiplier(caster,hasPerk,spellId,castSource)
    return skillMultiplier(caster,hasPerk,M.ids.improvedHealing,
        balance.improvedHealing.healingPowerPerSkillPercent,spellId,castSource)
end

function M.sunMultiplier(caster,hasPerk)
    return skillMultiplier(caster,hasPerk,M.ids.exorcism,
        balance.exorcism.sunPowerPerSkillPercent)
end

function M.respiteEnabled(hasPerk)
    return owns(hasPerk,M.ids.respite)
end

function M.empoweredMultiplier(empowered)
    return empowered==true and config.restorationEmpowerment.magnitudeMultiplier or 1
end

-- Source authentication belongs to the release owner. The concrete power
-- snapshot may travel to a Touch recipient or persist after that receipt ends.
function M.snapshot(caster,hasPerk,spellId,castSource)
    return {baseRestoration=skillValue(caster,spellId,castSource),
        healingMultiplier=M.healingMultiplier(caster,hasPerk,spellId,castSource),
        respiteEnabled=M.respiteEnabled(hasPerk)}
end

function M.healingSpell(spellId)
    local meta=catalog.get(spellId)
    local tags=meta and meta.tags or {}
    return tags.restorationHealing==true or tags.restorationHealingInstant==true
        or tags.restorationHealingTouch==true or tags.restorationHealingAura==true
end

function M.sunSpell(spellId)
    local meta=catalog.get(spellId)
    return meta and meta.tags and meta.tags.restorationSunDamage==true
end

return M
