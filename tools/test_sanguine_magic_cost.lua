-- Actual shared cost owner with mocked OpenMW APIs; native gameplay UNTESTED.
local function near(a,b)assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b))end
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local actor={}
local defs=balance.pureBonuses.effects
local magnitude={}
local function applyProfile(profile,copies)
 magnitude={}
 for _,effect in ipairs(profile.effects)do
  local id=effect.key and assert(defs[effect.key]).id or effect.id
  magnitude[id]=(magnitude[id]or 0)+effect.magnitude*(copies or 1)
 end
end
local intelligence={modified=30}
local mastery=false
local actorPerks={hasMagicMastery=function()return mastery end,isActive=function()return false end}
local records={}
for _,meta in ipairs(catalog.spells)do records[meta.id]={id=meta.id,name=meta.id,cost=100}end
local Actor={objectIsInstance=function(target)return target==actor end,
    activeEffects=function(target)assert(target==actor);return{getEffect=function(_,id)return{magnitude=magnitude[id]or 0}end}end,
    activeSpells=function()return{}end,EQUIPMENT_SLOT={Helmet=1,Cuirass=2,Greaves=3,Boots=4,LeftPauldron=5,
    RightPauldron=6,LeftGauntlet=7,RightGauntlet=8},getEquipment=function()return {}end,
    stats={attributes={intelligence=function(target)assert(target==actor);return intelligence end}}}
package.loaded['openmw.self']=actor
package.loaded['openmw.core']={magic={spells={records=records}}}
package.loaded['openmw.types']={Actor=Actor,Armor={objectIsInstance=function()return false end}}
package.loaded['openmw.interfaces']={RequiemActorPerks=actorPerks}
package.loaded['scripts.Requiem.armor_weight']={}
local pure=require('scripts.Requiem.pure_bonuses')
local function effect(key,value)magnitude[assert(defs[key]).id]=value end
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
local costs=require('scripts.Requiem.magic_cost_rules')
local api=dofile('scripts/Requiem/magic_cost_api.lua').interface
local schools={
    alteration={'requiem_alt_jump','spellCostReductionAlteration'},
    restoration={'requiem_rest_heal_self_1','spellCostReductionRestoration'},
    destruction={'requiem_firebolt','spellCostReductionDestruction'},
    illusion={'requiem_illusion_night_eye','spellCostReductionIllusion'},
    conjuration={'requiem_conj_summon_scamp','spellCostReductionConjuration'},
    mysticism={'requiem_absorb_magicka','spellCostReductionMysticism'},
}
local byKey={}
for _,profile in ipairs(balance.enchantingMvp.sanguineArtifacts.profiles)do
 for _,e in ipairs(profile.effects)do if schools[profile.sourceSkill]and e.key then byKey[e.key]=profile end end
end
for school,row in pairs(schools)do
    local id,key=row[1],row[2]
    assert(catalog.get(id).school==school)
    for otherSchool,otherRow in pairs(schools)do
        applyProfile(assert(byKey[otherRow[2]]))
        local b=assert(costs.getCostBreakdown(id))
        local reduction=school==otherSchool and 20 or 0
        near(b.spellCostReductionEffectPercent,reduction)
        near(b.finalCostRaw,100-reduction)
        near(b.finalCost,100-reduction)
        near(api.getFinalCost(id),100-reduction)
        near(api.getCostBreakdown(id).spellCostReductionEffectPercent,reduction)
        -- Same common consumer supplies continuous payment and UI quotes;
        -- channel rates remain fractional and below the one-shot minimum.
        near(costs.getChannelCost(id,.2),.2*(1-reduction/100))
        near(api.getChannelCost(id,.2),.2*(1-reduction/100))
    end
    applyProfile(assert(byKey[key]));effect('spellCostReduction',20)
    near(costs.getCostBreakdown(id).spellCostReductionEffectPercent,40)
    near(costs.getCostBreakdown(id).finalCostRaw,60)
    near(costs.getChannelCost(id,.2),.12)
    -- School reduction joins generic reduction before the existing shared cap.
    applyProfile(assert(byKey[key]));effect('spellCostReduction',70)
    near(costs.getCostBreakdown(id).spellCostReductionEffectPercent,80)
    near(costs.getCostBreakdown(id).finalCostRaw,20)
    near(costs.getChannelCost(id,.2),.04)
    -- Both positive sources are bounded independently; invalid negative input
    -- must not remove the other source's benefit.
    applyProfile(assert(byKey[key]));effect('spellCostReduction',-10)
    near(costs.getCostBreakdown(id).spellCostReductionEffectPercent,20)
    magnitude={};effect('spellCostReduction',20);effect(key,-20)
    near(costs.getCostBreakdown(id).spellCostReductionEffectPercent,20)
    -- Matching mastery stays multiplicative with the combined explicit bonus.
    mastery=true;applyProfile(assert(byKey[key]));effect('spellCostReduction',20)
    local expected=100*.60*assert(costs.getCostBreakdown(id).masteryMultiplier)
    near(costs.getCostBreakdown(id).finalCostRaw,expected)
    near(costs.getChannelCost(id,.2),expected*.002)
    mastery=false
    applyProfile(assert(byKey[key]),2)
    near(pure.effectMagnitude(actor,key),40)
    near(costs.getCostBreakdown(id).spellCostReductionEffectPercent,40)
    near(costs.getChannelCost(id,.2),.12)
    magnitude={} -- taking the item off restores this same owner immediately
    near(costs.getCostBreakdown(id).finalCostRaw,100)
end
magnitude={};effect('spellCostReductionAlteration',20);effect('spellCostReductionDestruction',20)
near(costs.getCostBreakdown('requiem_alt_jump').spellCostReductionEffectPercent,20)
near(costs.getCostBreakdown('requiem_firebolt').spellCostReductionEffectPercent,20)
near(costs.getCostBreakdown('requiem_rest_heal_self_1').spellCostReductionEffectPercent,0)
assert(costs.getCostBreakdown('missing')==nil and costs.getChannelCost('missing',1)==nil)
print('PASS: actual six Sanguine school profiles20/40 through real pure reader affect only their own school, generic+school additive before shared80 cap, ordinary/channel/UI rates, mastery ordering, two rings, immediate removal and unavailable records')
