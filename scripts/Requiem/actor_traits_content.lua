-- Shared LOAD registration. Native Ability effects feed the existing actor
-- resistance owner; trait reconciliation never writes resistance modifiers.
local rules=require('scripts.Requiem.actor_trait_rules')
local M={}
local function effectId(content,def)
    if def.nativeSpellId then
        local spell=content.spells.records[def.nativeSpellId]
        if spell and spell.effects and spell.effects[1] then return spell.effects[1].id end
        local core=require('openmw.core')
        return core.magic and core.magic.EFFECT_TYPE and core.magic.EFFECT_TYPE[def.effectTypeKey]
    end
    return def.effectId
end
local function localized(L,key) return L and L(key) or key end
function M.registerPoisonSpells(content,L)
    if rules.config().enabled==false then return 0 end
    local count=0
    for _,def in pairs(rules.config().onHitProcs or {}) do
        if not content.spells.records[def.spellId] and content.magicEffects.records[def.effectId] then
            local effects={{id=def.effectId,range=content.RANGE.Touch,
                duration=def.durationSeconds,magnitudeMin=def.magnitude,magnitudeMax=def.magnitude}}
            if def.poisonWitness then
                effects=require('scripts.Requiem.poison_payload_rules').withParalysisWitness(effects)
            end
            content.spells.records[def.spellId]={
                name=localized(L,def.nameKey),type=content.spells.TYPE.Spell,
                cost=0,starterSpellFlag=false,isAutocalc=false,alwaysSucceedFlag=true,
                effects=effects,
            }
            count=count+1
        end
    end
    return count
end
function M.register(content,L)
    if rules.config().enabled==false then return 0 end
    local count=0
    for _,def in ipairs(rules.passiveDefinitions()) do
        local id=assert(effectId(content,def.effect),'Missing native actor trait effect '..def.key)
        content.spells.records[def.id]={
            name=localized(L,def.nameKey),type=content.spells.TYPE.Ability,
            cost=0,starterSpellFlag=false,isAutocalc=false,alwaysSucceedFlag=true,
            effects={{id=id,range=content.RANGE.Self,duration=0,
                magnitudeMin=def.magnitude,magnitudeMax=def.magnitude}},
        }
        count=count+1
    end
    return count+M.registerPoisonSpells(content,L)
end
return M
