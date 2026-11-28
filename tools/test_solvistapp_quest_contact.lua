-- Actual configured source, GLOBAL payment and LOCAL physical continuation.
-- Native HitOnMe/DoT scheduling was audited in OpenMW source; gameplay UNTESTED.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local prefix=assert(read('tools/test_bow_enchantments.lua'):match('^(.-)\nlocal a=attack%(%)'))
local run=assert(loadstring(prefix..'\n'..[=[
local rules=require('scripts.Requiem.bow_enchantments')
local cfg=balance.enchantingMvp.reviewedUniqueMelee
local solvi=assert(cfg.byKey.solvistapp)
assert(solvi.contactExcludedTargets.draugr_valbrandr==true)
local exclusions=0;for _ in pairs(solvi.contactExcludedTargets)do exclusions=exclusions+1 end
assert(exclusions==1,'quest exclusion widened beyond the exact target')
core.isWorldPaused=function()return false end
local function install(p)
 enchantments[p.enchantmentId]={id=p.enchantmentId,type=core.magic.ENCHANTMENT_TYPE.CastOnUse,
  isAutocalc=false,charge=p.charge,cost=p.cost,effects={}}
 local rows={};for _,e in ipairs(p.effects)do
  rows[#rows+1]={id=e.id,range=core.magic.RANGE.Touch,area=0,duration=e.duration,
   magnitudeMin=e.magnitude,magnitudeMax=e.magnitude}
 end
 enchantments[p.enchantmentId..'_payload']={id=p.enchantmentId..'_payload',
  type=core.magic.ENCHANTMENT_TYPE.CastOnUse,isAutocalc=false,charge=p.charge,cost=p.cost,effects=rows}
 f.records[p.recordId]={id=p.recordId,kind='weapon',type=p.sourceWeaponType,enchant=p.enchantmentId}
 local item=f.object(p.recordId);item.data.enchantmentCharge=p.charge;return item
end
local weapon=install(solvi)
local _,_,descriptor=rules.meleeSource(weapon)
assert(descriptor and descriptor.contactExcludedTargets.draugr_valbrandr)
local physical,requests,replies={},{},{}
I.Combat.onHit=function(a)
 assert(a.requiemMeleeEnchantment and not a.requiemMeleePending)
 physical[#physical+1]=a
end
world.createObject=function()error('quest contact must never spawn a carrier object')end
local function drain()
 while #queue>0 do
  local e=table.remove(queue,1)
  if e.name=='RequiemMeleeEnchantContact' then localBow.meleeContact(e.target,e.data)
  elseif e.name=='RequiemMeleeEnchantHit' then
   requests[#requests+1]=e.data;global.meleeHit(e.data)
  elseif e.name=='RequiemMeleeEnchantPrepared' then
   replies[#replies+1]=e.data;localBow.prepared(e.target,e.data)
  elseif e.name=='RequiemBowEnchantPayload' then localBow.payload(e.target,e.data)
  else error(e.name)end
 end
end
local serial=0
local function strike()
 serial=serial+1
 local a={successful=true,attacker=shooter,weapon=weapon,sourceType='melee',
  damage={health=20},hitPos=victim.position,requiemOwnedMelee=true,
  requiemContactId='owned-melee:quest:'..serial}
 assert(localBow.observeHit(victim,a)==false);return a
end
local function frame()localBow.update(victim,.016);drain()end
local function copyState(t)
 if type(t)~='table' or t.isActor or t.recordId and t.isValid then return t end
 local out={};for k,v in pairs(t)do out[k]=copyState(v)end;return out
end
localBow.load(nil);global.load(nil);victim.recordId='draugr_valbrandr'
local a=strike();drain()
assert(replies[#replies].paid==false,'Valbrandr exclusion must happen before payment')
near(weapon.data.enchantmentCharge,1200)
assert(#spells==0 and not global.save().meleeCarriers[solvi.enchantmentId..'_payload'],
 'excluded target reached native defenses/payload/carrier')
frame();assert(#physical==1 and physical[1]==a and a.weapon.recordId=='solvistapp')
assert(a.successful and a.damage.health==20,'quest exception changed ordinary physical contact')
-- Duplicate delivery is terminal, including after saving its unpaid receipt.
local request=requests[#requests]
local localState=copyState(localBow.save());local globalState=copyState(global.save())
localBow.load(localState);global.load(globalState)
global.meleeHit(request);drain();frame()
assert(#physical==1 and #spells==0);near(weapon.data.enchantmentCharge,1200)
-- Save before the first GLOBAL request executes: lost queue is reissued by
-- the existing local owner and remains the same free physical continuation.
a=strike();localState=copyState(localBow.save());globalState=copyState(global.save());queue={}
localBow.load(localState);global.load(globalState);frame();frame()
assert(#physical==2 and #spells==0 and replies[#replies].paid==false)
near(weapon.data.enchantmentCharge,1200)
-- Save after GLOBAL suppression but before its reply: restored retry must
-- reuse the terminal result rather than charge or block the physical hit.
a=strike()
while #queue>0 do
 local e=table.remove(queue,1)
 if e.name=='RequiemMeleeEnchantContact'then localBow.meleeContact(e.target,e.data)
 elseif e.name=='RequiemMeleeEnchantHit'then global.meleeHit(e.data)
 elseif e.name~='RequiemMeleeEnchantPrepared'then error(e.name)end
end
localState=copyState(localBow.save());globalState=copyState(global.save())
localBow.load(localState);global.load(globalState);frame();frame()
assert(#physical==3 and #spells==0);near(weapon.data.enchantmentCharge,1200)
-- Eligibility uses the actual actor record, never an untrusted packet field.
victim.recordId='draugr_valbrandr';a=strike()
while #queue>0 do
 local e=table.remove(queue,1)
 if e.name=='RequiemMeleeEnchantContact'then localBow.meleeContact(e.target,e.data)
 elseif e.name=='RequiemMeleeEnchantHit'then
  e.data.targetId='ordinary_draugr';e.data.targetRecordId='ordinary_draugr';global.meleeHit(e.data)
 elseif e.name=='RequiemMeleeEnchantPrepared'then localBow.prepared(e.target,e.data)
 else error(e.name)end
end
frame();assert(#physical==4 and #spells==0);near(weapon.data.enchantmentCharge,1200)
-- Ordinary targets retain both Frost and Slow, one debit and normal native
-- MR/absorption once; our actual activeSpells boundary asserts those flags.
victim.recordId='ordinary_draugr';a=strike();drain()
assert(replies[#replies].paid and #spells==1)
near(weapon.data.enchantmentCharge,1188)
local applied=spells[1].params
assert(applied.item==weapon and applied.caster==shooter and #applied.effects==2)
local payload=enchantments[f.records[applied.id].enchant]
assert(payload.effects[1].id=='frostdamage' and payload.effects[1].magnitudeMax==30
 and payload.effects[2].id=='requiem_slow_movement' and payload.effects[2].duration==3)
frame();frame();assert(#physical==5)
-- No general undead immunity: another approved weapon still pays/delivers
-- against Valbrandr through its existing source rules.
victim.recordId='draugr_valbrandr';weapon=install(cfg.byKey.sunder)
a=strike();drain();assert(replies[#replies].paid and #spells==2)
near(weapon.data.enchantmentCharge,1188);frame();frame();assert(#physical==6)
print('PASS Solvistapp exact quest-target exception: authenticated source, no cost/carrier/native defense, one physical hit, duplicate/lost receipt/current save; other targets/weapons unchanged; native quest gameplay UNTESTED')
]=]))
setfenv(run,setmetatable({read=read},{__index=_G}));run()
