-- Mocked OpenMW APIs; actual mass, armor-weight, impact and victim code.
local report=print
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local function read(p)local f=assert(io.open(p));local s=f:read('*a');f:close();return s end
local balance=require('scripts.Requiem.balance_config')
local slots={};for i,k in ipairs({'Helmet','Cuirass','Greaves','Boots','LeftPauldron','RightPauldron','LeftGauntlet','RightGauntlet','CarriedLeft'})do slots[k]=i end
local Player={objectIsInstance=function(a)return a and a.player end}
local Actor={EQUIPMENT_SLOT=slots,getEquipment=function(a)return a.equipment end,
 getPathfindingAgentBounds=function(a)return {halfExtents={x=1,y=1,z=55454*(a.size or 1)}}end,
 activeEffects=function(a)return {getEffect=function()return {magnitude=a.resBonus or 0}end}end,
 stats={dynamic={fatigue=function(a)return a.fatigue or {base=100,current=100,modifier=0}end}}}
local types={Actor=Actor,Player=Player,Armor={TYPE={Shield='shield'},objectIsInstance=function(i)return i.armor end,record=function(i)return i end},
 NPC={objectIsInstance=function()return true end,stats={skills={}}},Creature={},Weapon={}}
for _,id in ipairs({'lightarmor','mediumarmor','heavyarmor'})do types.NPC.stats.skills[id]=function(a)return {base=a.skill or 0,modified=a.skill or 0}end end
local eawMult=1
local I={RequiemPerks={armorWeightMultiplier=function()return eawMult end,isActive=function()return false end}}
package.loaded['openmw.types']=types;package.loaded['openmw.interfaces']=I
package.loaded['scripts.Requiem.armor_class']={getSkillId=function(i)return i.skill or 'heavyarmor' end}
package.loaded['scripts.Requiem.equipment_stats']={getLogicalWeight=function(i)return i.weight end}
package.loaded['scripts.Requiem.skill_model']={canonical=function(i)return i end}
local weight=require('scripts.Requiem.armor_weight')
local impact=require('scripts.Requiem.impact_model')
local function actor(armor,shield,size,bonus)
 local a={equipment={},size=size,resBonus=bonus,player=true,type=Player}
 if armor then a.equipment[slots.Cuirass]={armor=true,type='cuirass',weight=armor}end
 if shield then a.equipment[slots.CarriedLeft]={armor=true,type='shield',weight=shield}end
 return a
end
local a=actor(81.4,15);local t=actor(114,nil)
do
 local head=a.equipment[slots.Helmet]
 a.equipment[slots.Helmet]=a.equipment[slots.Cuirass]
 local previous=I.RequiemPerks.armorWeightMultiplier
 local perkReads=0
 I.RequiemPerks.armorWeightMultiplier=function()perkReads=perkReads+1;return .5 end
 near(weight.getEquippedRawWeight(a),96.4)
 assert(perkReads==0,'raw weight requested an armor perk')
 I.RequiemPerks.armorWeightMultiplier=previous
 a.equipment[slots.Helmet]=head
end
local am=impact.chargeMass(a);near(am.mass,156.4);near(am.rawShieldWeight,15)
local body=impact.calculateChargeKnockdown(t,a,'armorRush')
local shield=impact.calculateChargeKnockdown(t,a,'shieldCharge')
near(body.attackerMass,156.4);near(shield.attackerBaseMass,171.4);near(shield.attackerMass,214.25)
near(body.targetMass,189);assert(shield.force>body.force)
for _,r in ipairs({body,shield})do
 near(r.rawForce,1.5*r.ratio^1.5)
 near(r.force,r.rawForce*(1-r.impactResistance))
 near(r.staggerThreshold,1);near(r.knockdownThreshold,2)
 near(r.thresholds.stagger,r.staggerThreshold);near(r.thresholds.knockdown,r.knockdownThreshold)
 for key in pairs(r)do assert(not key:lower():find('chance') and not key:lower():find('roll'),'obsolete probability field '..key)end
end
-- Same physical mass, resistance alone can move the result below a threshold.
local naked=actor();local low=impact.calculateChargeKnockdown(naked,naked,'armorRush')
naked.resBonus=40;local high=impact.calculateChargeKnockdown(naked,naked,'armorRush')
near(low.force,1.5);near(high.force,.9);near(low.rawForce,high.rawForce)
assert(low.outcome=='STAGGER' and high.outcome=='NONE')
local light=actor(0);local heavy=actor(200)
assert(impact.calculateChargeKnockdown(heavy,light,'armorRush').force<impact.calculateChargeKnockdown(light,heavy,'armorRush').force)
local huge=actor(0,nil,6);assert(not impact.calculateChargeKnockdown(huge,a,'shieldCharge').allowed)
assert(impact.calculateChargeKnockdown(huge,a,'armorRush').allowed)
assert(not impact.calculateChargeKnockdown(t,actor(),'shieldCharge').hasShield)
-- Equality qualifies; no percentage cap/floor or random fallback remains.
local chargeCfg=balance.perks.armor.relentlessOnslaught.bullRush
local savedForce=chargeCfg.impactForce
for _,case in ipairs({{.999999,'NONE'},{1,'STAGGER'},{1.999999,'STAGGER'},{2,'KNOCKDOWN'}})do
 chargeCfg.impactForce=case[1]
 assert(impact.calculateChargeKnockdown(light,light,'armorRush').outcome==case[2])
end
chargeCfg.impactForce=savedForce
local massive=actor(10000,15)
local uncapped=impact.calculateChargeKnockdown(light,massive,'armorRush')
assert(uncapped.rawForce>95 and uncapped.outcome=='KNOCKDOWN')
local oversized=impact.calculateChargeKnockdown(huge,massive,'shieldCharge')
assert(not oversized.allowed and oversized.force>=2 and oversized.outcome=='STAGGER')
assert(impact.calculateChargeKnockdown(huge,massive,'armorRush').outcome=='KNOCKDOWN')
local original=impact.calculateImpactResistance
impact.calculateImpactResistance=function()return {resistance=1}end
local immune=impact.calculateChargeKnockdown(light,heavy,'armorRush')
near(immune.force,0);assert(immune.outcome=='NONE')
impact.calculateImpactResistance=function()return {resistance=-1}end
local clamped=impact.calculateChargeKnockdown(light,heavy,'armorRush')
near(clamped.force,clamped.rawForce)
impact.calculateImpactResistance=original
-- Mobility magic never enters actual armor/mass/Impact Resistance resolvers.
local mobilitySpells={}
Actor.activeSpells=function()return mobilitySpells end
local mobility=require('scripts.Requiem.mobility_load')
local beforeMass=impact.chargeMass(a)
local beforeIR=impact.calculateImpactResistance(a).resistance
local beforeWeight=weight.getEquippedTotals(a).effectiveWeight
for _,kind in ipairs({'feather','burden'})do
 local id='requiem_alt_'..kind
 mobilitySpells={{id=id,activeSpellId=kind,effects={{id=id..'_mobility',magnitudeThisFrame=60,durationLeft=60}}}}
 assert(mobility.get(a,beforeWeight).load~=beforeWeight)
 near(weight.getEquippedTotals(a).effectiveWeight,beforeWeight)
 local now=impact.chargeMass(a)
 for _,key in ipairs({'mass','bodyMass','rawArmorWeight','rawShieldWeight'})do near(now[key],beforeMass[key])end
 near(impact.calculateImpactResistance(a).resistance,beforeIR)
 near(impact.calculateChargeKnockdown(t,a,'armorRush').force,body.force)
 near(impact.calculateChargeKnockdown(t,a,'shieldCharge').force,shield.force)
end
mobilitySpells={}
report('PASS: deterministic charge thresholds/boundaries/no probability fields/no percentage cap; Feather and Burden preserve raw mass, both forces and Impact Resistance')
-- Raw logical armor source, not AR, inventory load, or EAW. Duplicate item counts once.
a.equipment[slots.Boots]=a.equipment[slots.Cuirass]
a.inventoryWeight=99999;a.armorRating=99999;near(impact.chargeMass(a).mass,156.4)
local oldIR=impact.calculateImpactResistance(a).resistance
local oldForce=impact.calculateChargeKnockdown(t,a,'shieldCharge').force
local oldEaw=weight.getEquippedTotals(a).effectiveWeight
eawMult=.5
local newEaw=weight.getEquippedTotals(a).effectiveWeight
near(newEaw,oldEaw*.5);near(impact.chargeMass(a).mass,156.4)
near(impact.calculateImpactResistance(a).resistance,oldIR)
near(impact.calculateChargeKnockdown(t,a,'shieldCharge').force,oldForce)
local move=read('scripts/Requiem/movement.lua')
local fn=assert(loadstring(assert(move:match('(local function armorSpeedPenaltyPercent.-)\nlocal function armorSpeedMultiplier'))..'\nreturn armorSpeedPenaltyPercent'))
setfenv(fn,setmetatable({cfg=balance.movement,number=function(x,d)return tonumber(x) or d end,clamp=function(x,l,h)return math.max(l,math.min(h,x))end},{__index=_G}))
local penalty=fn();assert(penalty(newEaw,false)<penalty(oldEaw,false))
report(string.format('PASS: body force %.4f vs shield %.4f on same target; effective masses %.2f vs %.2f; EAW %.2f->%.2f changes land penalty %.2f->%.2f but not mass/force/IR',body.force,shield.force,body.attackerMass,shield.attackerMass,oldEaw,newEaw,penalty(oldEaw,false),penalty(newEaw,false)))
