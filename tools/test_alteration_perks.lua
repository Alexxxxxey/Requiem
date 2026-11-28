-- Mocked engine regression; not a gameplay test.
dofile('tools/test_knock.lua')
local I=package.loaded['openmw.interfaces']
local api=require('scripts.Requiem.magic_cost_rules')
local on=false
I.RequiemActorPerks=nil
I.RequiemPerks.isActive=function(id)return on and id=='requiem.alteration.stability'end
for _,id in ipairs({'requiem_alt_levitation','requiem_alt_water_walking','requiem_alt_water_breathing','requiem_alt_slowfall'})do
 on=false;local before=api.getChannelCost(id,10);local initial=api.getCostBreakdown(id).finalCost
 on=true;assert(math.abs(api.getChannelCost(id,10)-before*.75)<1e-9)
 assert(api.getCostBreakdown(id).finalCost==initial)
end
local alt=require('scripts.Requiem.alteration_perks')
for _,id in ipairs({'requiem_alt_jump','requiem_alt_knock_1','requiem_alt_knock_3','requiem_conj_summon_scamp'})do
 assert(alt.multiplier(id,'timed',function()return true end)==1)
 assert(alt.multiplier(id,'channelled',function()return true end)==1)
end
for _,id in ipairs({'requiem_alt_feather','requiem_alt_burden'})do
 assert(alt.duration(id,60,function()return true end)==90)
end
local armor=require('scripts.Requiem.mage_armor_duration')
for i=1,3 do for skill=0,100 do
 local id='requiem_alt_mage_armor_'..i
 local before=armor.preview(id,skill,function(p)return p~='requiem.alteration.stability'end)
 local after=armor.preview(id,skill,function()return true end)
 assert(after.normalDuration==math.floor(before.normalDuration*1.5+.5))
 assert(after.empoweredDuration==math.floor(before.empoweredDuration*1.5+.5))
 assert(armor.isArmorSpell(after.recordId) and armor.isArmorSpell(after.empoweredRecordId))
end end
print('PASS: Stability actual cost API, four channels, unchanged upfront cost; timed/mode isolation and all Mage Armor skill variants')

-- Real source composer and shared equipment resolver, live transitions.
local types=package.loaded['openmw.types']
local self={}
package.loaded['openmw.self']=self
local equipment={}
local effects={}
local b=require('scripts.Requiem.balance_config')
local function eid(key)return b.pureBonuses.effects[key].id end
types.Actor.objectIsInstance=function()return true end
types.Actor.getEquipment=function()return equipment end
types.Actor.activeEffects=function()return {getEffect=function(_,id)return {magnitude=effects[id] or 0}end}end
types.Actor.activeSpells=function()return {}end
types.Actor.EQUIPMENT_SLOT.CarriedLeft=9
types.Armor.objectIsInstance=function(item)return item.armor==true end
local perk=true
I.RequiemPerks.isActive=function(id)return perk and id=='requiem.alteration.spell_armor'end
package.loaded['scripts.Requiem.pure_bonuses']=nil
package.loaded['scripts.Requiem.mage_armor_state']=nil
local pure=require('scripts.Requiem.pure_bonuses')
local qualification=require('scripts.Requiem.mage_armor_state')
local function near(a,b)assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b))end
for rank=1,3 do
 effects={};effects[eid('mageArmor'..rank)]=100
 for _,expected in ipairs({15,5,15})do
  equipment=expected==5 and {[1]={armor=true}} or {}
  assert(qualification.armored(self)==(expected==5))
  local snapshot=pure.getDamageTakenReductions(self)
  near(snapshot.sources.elemental.reductionPercent,expected)
  for _,element in ipairs({'fire','frost','shock'})do near(snapshot.effective[element],expected)end
  near(snapshot.effective.physical,0)
 end
 effects[eid('lessPhysicalDamage')]=50
 effects[eid('lessElementalDamage')]=20
 local combined=pure.getDamageTakenReductions(self)
 near(combined.effective.fire,32);near(combined.effective.physical,50)
 assert(#combined.sources.elemental.sources==2)
 effects[eid('mageArmor'..rank)]=0
 near(pure.getDamageTakenReductions(self).effective.fire,20)
end
-- Shield counts, clothing does not; EAW never participates.
equipment={[9]={armor=true}};assert(qualification.armored(self))
equipment={[1]={armor=false}};assert(not qualification.armored(self))
effects={[eid('mageArmor1')]=100};perk=false
near(pure.getDamageTakenReductions(self).effective.fire,0)
print('PASS: actual special-protection resolver 5/15/0, all ranks, dynamic equipment/shield, expiry, multiplicative sources, independent physical layer')
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local src=read('scripts/Requiem/attribute_effects.lua')
local fn=assert(src:match('(local function postCapReductionSnapshot%b().-)\nlocal function applyPostCapReduction'))
local loader=assert(loadstring(fn..'\nreturn postCapReductionSnapshot'))
setfenv(loader,setmetatable({number=function(v,f)return tonumber(v) or f end,clamp=function(v,a,b)return math.max(a,math.min(b,v))end},{__index=_G}))
local post=loader()
for _,resist in ipairs({0,50,90,-25})do for _,reduction in ipairs({5,15})do
 local result=post({ordinaryEffective=resist},reduction)
 near(100-result.finalProtectionPercent,(100-resist)*(1-reduction/100))
end end
-- Execute actual registration loop and graph metadata builder.
local src=read('scripts/Requiem/perk_framework_integration.lua')
local req=assert(src:match('(local function ownedPerkRequirement%b().-)\nlocal function minimumBaseSkillRequirement'))
local chunk=assert(src:match("(        for _, def in ipairs%({\n            {key='stability'.-)\n        if type%(framework.registerConstellation%)"))
local registered={}
local env=setmetatable({altCfg=b.perks.alteration,altTree={id='alteration'},framework={},
 minimumBaseSkillRequirement=function(_,value)return {skill=value}end,
 pointRequirement=function(id)return {id=id}end,
 registerTreePerk=function(_,perk)registered[perk.id]=perk end,
 normalizeState=function()end,stateData={funding={}},smithingCommon={byPerkId={}},
},{__index=_G})
local register=assert(loadstring(req..'\n'..chunk));setfenv(register,env);register()
local spell=registered['requiem.alteration.spell_armor']
assert(spell.requirements[1].skill==75)
assert(spell.requirements[2].graph.perkIds[1]=='requiem.alteration.improved_mage_armor')
assert(registered['requiem.alteration.stability'].requirements[1].skill==50)
assert(registered['requiem.alteration.stability'].requirements[2].graph.perkIds[1]=='requiem.alteration.adept')
assert(not registered['requiem.alteration.stability'].requirements[2].check())
env.stateData.funding['requiem.alteration.adept']=true
assert(registered['requiem.alteration.stability'].requirements[2].check())
io.write('PASS: Stability channels/timers/upfront; Spell Armor live 5/15/0, multiplicative elemental+physical separation; actual post-cap ordinary resistance combination; actual perk requirements and graph link\n')
-- Actual global payload selection keeps source IDs and potency unchanged.
local captured
package.loaded['scripts.Requiem.mobility_load']={kind=function()return 'feather'end,
 strength=function()return 0 end,instances=function()return {}end}
types.Actor.isDead=function()return false end
types.Actor.activeSpells=function()return {add=function(_,v)captured=v end}end
package.loaded['scripts.Requiem.mobility_spells']=nil
local mobility=require('scripts.Requiem.mobility_spells')
for _,emp in ipairs({false,true})do for _,stable in ipairs({false,true})do
 mobility.apply(self,'requiem_alt_feather',emp,{actor=self,stability=stable})
 assert(captured.id=='requiem_alt_feather')
 assert(captured.effects[1]==(emp and 1 or 0)+(stable and 2 or 0))
end end
io.write('PASS: actual targeted duration payload selection, unchanged public source ID and empowerment selection\n')
