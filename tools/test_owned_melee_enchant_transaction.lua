-- Actual Combat admission, existing charge owner and queued native payload model.
-- Native engine scheduling/capture are represented explicitly; gameplay UNTESTED.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local fixture=assert(read('tools/test_bow_enchantments.lua'):match('^(.-)\nlocal a=attack%(%)'))
local run=assert(loadstring(fixture..'\n'..[=[
local rules=require('scripts.Requiem.bow_enchantments')
local cfg=balance.combat.meleeContact
local paused=false;core.isWorldPaused=function()return paused end
local rows=balance.enchantingMvp.remainingMeleeOnStrike.profiles
local reviewed={}
for _,p in ipairs(balance.enchantingMvp.reviewedUniqueMelee.profiles)do reviewed[p.recordId]=true end
local source
for _,p in ipairs(rows)do
 -- Build a controlled mixed real payload on a fixed-cost owned source. The
 -- separate all-source LOAD model verifies original payload/cost preservation.
 if not p.isAutocalc and not reviewed[p.recordId] then source=p end
 if source then break end
end
assert(source,'fixed-cost generic source')
local generic={id=source.enchantmentId..'_payload',type=core.magic.ENCHANTMENT_TYPE.CastOnUse,
 isAutocalc=false,charge=100,cost=10,effects={effect('firedamage',core.magic.RANGE.Touch,100),effect('soultrap')}}
enchantments[generic.id]=generic
enchantments[source.enchantmentId]={id=source.enchantmentId,type=generic.type,
 isAutocalc=false,charge=100,cost=10,
 effects=require('scripts.Requiem.equipment_display_effects').contactEffects(generic.effects)}
f.records[source.recordId]={id=source.recordId,kind='weapon',type=1,enchant=source.enchantmentId}
world.createObject=function()error('melee payload carrier must remain record-only')end
local weapon=f.object(source.recordId);weapon.data.enchantmentCharge=100
local nativeQueue,applied,physical,transitions={},{},{},{}
local hp,soul,captured=100,false,0
local admissions,poisons,xp=0,0,0
local actualAvoidance=require('scripts.Requiem.physical_avoidance')
local originalApply=actualAvoidance.apply
actualAvoidance.apply=function(target,a)admissions=admissions+1;return originalApply(target,a)end
balance.combat.avoidance.enabled=false
local tables={RequiemBoundWeaponRecords={records={}},RequiemEnchantingOrigins={origins={},kinds={}},
 RequiemSmithingUpgradeCache={entries={},variants={}},RequiemWeaponPoisonCache={items={},origins={},coats={},recordTokens={}}}
package.loaded['openmw.storage']={globalSection=function(name)
 local data=assert(tables[name],name);return {get=function(_,k)return data[k]end,getCopy=function(_,k)return data[k]end}
end}
package.loaded['scripts.Requiem.smithing_upgrade_cache']=nil
package.loaded['scripts.Requiem.weapon_poison_cache']=nil
package.loaded['scripts.Requiem.bound_weapon_records']=nil
local function preserve(t)
 if type(t)~='table' or t.isActor or t.recordId and t.isValid then return t end
 local out={};for k,v in pairs(t)do out[k]=preserve(v)end;return out
end
localBow.load(nil);global.load(nil)
types.Actor.activeSpells=function(target)
 return {add=function(_,params)
  assert(params.ignoreReflect and params.ignoreResistances==false and params.ignoreSpellAbsorption==false)
  nativeQueue[#nativeQueue+1]={target=target,params=params}
 end}
end
local function nativeUpdate()
 local current=nativeQueue;nativeQueue={}
 for _,row in ipairs(current)do
  applied[#applied+1]=row
  local record=assert(f.records[row.params.id]);local en=assert(enchantments[record.enchant])
  for _,index in ipairs(row.params.effects)do
   local e=en.effects[index+1]
   transitions[#transitions+1]='magic:'..e.id
   if row.target==victim and e.id=='soultrap' then soul=true end
   if row.target==victim and e.id=='firedamage' then
    hp=hp-e.magnitudeMax
    if hp<=0 then captured=captured+(soul and 1 or 0);victim.dead=true end
   end
  end
 end
end
local combat=read('scripts/Requiem/combat.lua')
local hookBody=assert(combat:match("I.Combat.addOnHitHandler%(function%(attack%)\n(    if not attack.requiemAvoidanceResolved then.-)\nend%)"))
local chunk=assert(loadstring('return function(attack)\n'..hookBody..'\nend'))
setfenv(chunk,setmetatable({self=victim,I=I,Weapon=types.Weapon,
 WEAPON_PROFILES={[1]={skill='longblade'}},
 sendConvertedContactSkillUse=function(_,skill,scale,outcome)
  assert(skill=='longblade' and scale==1 and outcome=='OWNED_CONTACT');xp=xp+1
 end},{__index=_G}))
local hook=chunk()
I.RequiemWeaponPoisonHit={observeHit=function()poisons=poisons+1;transitions[#transitions+1]='poison' end}
I.Combat.onHit=function(a)
 if hook(a)==false then return end
 physical[#physical+1]=a;transitions[#transitions+1]='physical'
 if a.successful and hp>0 then hp=hp-(a.damage.health or 0);if hp<=0 then captured=captured+(soul and 1 or 0);victim.dead=true end end
end
local latest
local custom={}
local function drain()
 while #queue>0 do
  local e=table.remove(queue,1)
  if e.name=='RequiemMeleeEnchantContact' then latest=e.data;localBow.meleeContact(e.target,e.data)
  elseif e.name=='RequiemMeleeEnchantHit' then global.meleeHit(e.data)
  elseif e.name=='RequiemMeleeEnchantPrepared' then localBow.prepared(e.target,e.data)
  elseif e.name=='RequiemBowEnchantPayload' then localBow.payload(e.target,e.data)
  elseif e.name=='RequiemElementalStreamHit' then custom[#custom+1]=e.data
  else error(e.name)end
 end
end
local serial=0
local function strike(options)
 serial=serial+1
 local a={successful=true,attacker=shooter,weapon=weapon,sourceType='melee',
  damage={health=100},hitPos=victim.position,strength=.5,requiemOwnedMelee=true,requiemMeleeMode='NORMAL',
  requiemContactId='owned-melee:player:'..serial}
 for k,v in pairs(options or {})do a[k]=v end
 I.Combat.onHit(a);return a
end
local function frame()
 nativeUpdate();localBow.update(victim,.016);drain()
end
local a=strike();I.Combat.onHit(a);assert(admissions==1 and xp==1 and #physical==0 and poisons==0)
drain();assert(#nativeQueue==1 and #physical==0);near(weapon.data.enchantmentCharge,90)
local carrier=nativeQueue[1].params.id
assert(carrier~=source.recordId and f.records[carrier].enchant==generic.id)
assert(nativeQueue[1].params.item==weapon,'hidden record lost exact real source item')
assert(global.save().meleeCarriers[generic.id]==carrier)
assert(nativeQueue[1].params.effects[1]==1 and nativeQueue[1].params.effects[2]==0,'Soultrap must precede native magic death')
frame();assert(captured==1 and soul and #physical==0)
frame();assert(#physical==1 and physical[1]==a and poisons==1 and xp==1 and admissions==1)
I.Combat.onHit(a);assert(#physical==1,'same completed attack physically replayed')
-- Replayed payment/Prepared never repeats native magic or charge.
local request=latest;localBow.meleeContact(shooter,request);drain();assert(#nativeQueue==0)
near(weapon.data.enchantmentCharge,90)
-- Without lethal magic, Soultrap still precedes a lethal physical hit.
victim.dead=false;hp=100;soul=false;generic.effects[1].magnitudeMin=1;generic.effects[1].magnitudeMax=1
local before=#physical;a=strike();drain();frame();assert(hp==99 and soul and #physical==before)
frame();assert(hp<=0 and captured==2 and #physical==before+1)
-- Empty charge: physical still commits, without magic, and the empty receipt stays terminal.
victim.dead=false;hp=100;soul=false;weapon.data.enchantmentCharge=9
before=#applied;a=strike({damage={health=20}});drain();request=latest
frame();assert(#applied==before and hp==80);near(weapon.data.enchantmentCharge,9)
weapon.data.enchantmentCharge=100;localBow.meleeContact(shooter,request);drain();frame()
near(weapon.data.enchantmentCharge,100);assert(hp==80 and #applied==before)
-- Active Dodge admits no charge/magic/physical and no successful-contact XP.
balance.combat.avoidance.enabled=true
I.RequiemMovement={isDodgeInvulnerable=function()return true end}
local paid=weapon.data.enchantmentCharge;before=#physical;local priorXP=xp
strike();drain();frame();frame();near(weapon.data.enchantmentCharge,paid)
assert(#physical==before+1 and physical[#physical].successful==false and xp==priorXP)
I.RequiemMovement=nil;balance.combat.avoidance.enabled=false
-- Self and area recipients use the existing exact per-recipient API, one debit.
victim.dead=false;hp=100;generic.effects={effect('firedamage',core.magic.RANGE.Self,5),effect('firedamage',core.magic.RANGE.Touch,1,1)}
enchantments[source.enchantmentId].effects=require('scripts.Requiem.equipment_display_effects').contactEffects(generic.effects)
world.activeActors={shooter,victim,nearby,distant,elsewhere}
weapon.data.enchantmentCharge=100;before=#applied;strike({damage={health=0}});drain()
assert(#nativeQueue==3);local destinations={};for _,r in ipairs(nativeQueue)do destinations[r.target]=true end
assert(destinations[shooter] and destinations[victim] and destinations[nearby] and not destinations[elsewhere])
near(weapon.data.enchantmentCharge,90);frame();frame();assert(#applied==before+3)
-- Current save/load while payment is pending reissues the SAME transaction.
generic.effects={effect('soultrap')};weapon.data.enchantmentCharge=100
enchantments[source.enchantmentId].effects=require('scripts.Requiem.equipment_display_effects').contactEffects(generic.effects)
before=#physical;a=strike({damage={health=0}})
local localState=preserve(localBow.save());local globalState=preserve(global.save());queue={}
localBow.load(localState);global.load(globalState);localBow.update(victim,.016);drain()
near(weapon.data.enchantmentCharge,90);assert(#nativeQueue==1);frame();frame();assert(#physical==before+1)
assert(global.save().meleeCarriers[generic.id]==carrier,'current save recreated the native payload carrier')
-- A paid native effect queue is engine-owned and must not be enqueued on load again.
weapon.data.enchantmentCharge=100;before=#physical;a=strike({damage={health=0}});drain()
assert(#nativeQueue==1)
localState=preserve(localBow.save());globalState=preserve(global.save())
localBow.load(localState);global.load(globalState);frame();frame();assert(#physical==before+1 and #nativeQueue==0)
near(weapon.data.enchantmentCharge,90)
-- One receipt cannot be redirected to another target or item.
local target=victim;local redirect={};for k,v in pairs(latest)do redirect[k]=v end;redirect.target=nearby
local beforeQueue=#queue;global.meleeHit(redirect);assert(#queue==beforeQueue)
-- A delayed/lost Prepared reply retries one paid receipt instead of allowing
-- physical death to overtake the already queued native Soultrap application.
weapon.data.enchantmentCharge=100;before=#physical;a=strike({damage={health=0}})
while #queue>0 do
 local e=table.remove(queue,1)
 if e.name=='RequiemMeleeEnchantContact' then localBow.meleeContact(e.target,e.data)
 elseif e.name=='RequiemMeleeEnchantHit' then global.meleeHit(e.data)
 elseif e.name=='RequiemBowEnchantPayload' then localBow.payload(e.target,e.data)
 elseif e.name~='RequiemMeleeEnchantPrepared' then error(e.name)end
end
assert(#nativeQueue==1 and #physical==before)
localBow.update(victim,cfg.preparationTimeoutSeconds+.1)
assert(#physical==before,'payment timeout must not commit before its acknowledgement')
drain();assert(#nativeQueue==1);near(weapon.data.enchantmentCharge,90)
frame();frame();assert(#physical==before+1)
-- An expired exact weapon returns a terminal unpaid reply and cannot hang the
-- already admitted physical contact or charge another currently held weapon.
before=#physical;a=strike({damage={health=0}})
local valid=weapon.isValid;weapon.isValid=function()return false end
drain();frame();assert(#physical==before+1 and #nativeQueue==0)
weapon.isValid=valid;near(weapon.data.enchantmentCharge,90)
-- Authoritative Bound payloads are free; a matching name/ENCH never grants free magic.
local boundId='$bound-contact';local eid='$bound-ench'
enchantments[eid]={id=eid,type=core.magic.ENCHANTMENT_TYPE.CastOnUse,isAutocalc=false,cost=0,charge=0,effects={}}
enchantments[eid..'-payload']={id=eid..'-payload',type=core.magic.ENCHANTMENT_TYPE.CastOnUse,
 isAutocalc=false,cost=0,charge=0,effects={effect('soultrap')}}
enchantments[eid].effects=require('scripts.Requiem.equipment_display_effects').contactEffects(enchantments[eid..'-payload'].effects)
f.records[boundId]={id=boundId,kind='weapon',type=1,enchant=eid}
tables.RequiemBoundWeaponRecords.records[boundId]={logicalId='requiem_bound_katana',enchantmentId=eid,
 payloadEnchantmentId=eid..'-payload',melee=true}
local bound=f.object(boundId);weapon=bound;before=#physical;strike({damage={health=0}});drain();frame();frame()
assert(#physical==before+1 and bound.data.enchantmentCharge==nil)
assert(select(3,rules.meleeSource(bound)).free)

-- A reviewed mental sequence enters the existing victim owner from the paid
-- Prepared receipt. It never creates/applies a native enchantment carrier.
local bipolar=assert(balance.enchantingMvp.reviewedUniqueMelee.byKey.bipolar)
enchantments[bipolar.enchantmentId]={id=bipolar.enchantmentId,type=core.magic.ENCHANTMENT_TYPE.CastOnUse,
 isAutocalc=false,cost=10,charge=1000,effects={}}
enchantments[bipolar.enchantmentId..'_payload']={id=bipolar.enchantmentId..'_payload',
 type=core.magic.ENCHANTMENT_TYPE.CastOnUse,isAutocalc=false,cost=10,charge=1000,effects={}}
for _,extra in ipairs(require('scripts.Requiem.item_passive_summaries').extras(bipolar.recordId))do
 enchantments[bipolar.enchantmentId].effects[#enchantments[bipolar.enchantmentId].effects+1]=
  require('scripts.Requiem.equipment_display_effects').descriptionEffect(extra.key)
end
f.records[bipolar.recordId]={id=bipolar.recordId,kind='weapon',type=types.Weapon.TYPE.LongBladeTwoHand,
 enchant=bipolar.enchantmentId}
weapon=f.object(bipolar.recordId);weapon.data.enchantmentCharge=1000
victim.dead=false;hp=100
local mental={}
I.RequiemIllusionControl={onWeaponContact=function(attack,id)
 assert(attack.weapon==weapon and attack.attacker==shooter and attack.requiemMeleeEnchantment)
 local _,_,profile=rules.meleeSource(attack.weapon);assert(profile.mentalSequence.power==30)
 mental[#mental+1]={attack=attack,id=id}
end}
before=#physical;a=strike({damage={health=0}});drain()
assert(#mental==1 and mental[1].attack==a and mental[1].id==a.requiemContactId and #nativeQueue==0)
near(weapon.data.enchantmentCharge,990)
assert(not global.save().meleeCarriers[bipolar.enchantmentId..'_payload'])
local paidRequest=latest
localBow.meleeContact(shooter,paidRequest);drain();frame();frame()
assert(#mental==1 and #physical==before+1);near(weapon.data.enchantmentCharge,990)
-- Empty, avoided and invalid sources never invoke the mental owner.
weapon.data.enchantmentCharge=9;a=strike({damage={health=0}});drain();frame();frame()
assert(#mental==1 and #nativeQueue==0);near(weapon.data.enchantmentCharge,9)
balance.combat.avoidance.enabled=true;I.RequiemMovement={isDodgeInvulnerable=function()return true end}
weapon.data.enchantmentCharge=1000;strike({damage={health=0}});drain();frame();frame()
assert(#mental==1);near(weapon.data.enchantmentCharge,1000)
balance.combat.avoidance.enabled=false;I.RequiemMovement=nil
-- Current load while PAYMENT waits reuses the same charge/mental source ID.
a=strike({damage={health=0}})
localState=preserve(localBow.save());globalState=preserve(global.save());queue={}
localBow.load(localState);global.load(globalState);localBow.update(victim,.016);drain()
assert(#mental==2 and mental[2].attack.weapon==weapon and mental[2].attack.attacker==shooter
 and mental[2].id==a.requiemContactId)
near(weapon.data.enchantmentCharge,990)
-- Saving after Prepared never calls the effect owner again.
localState=preserve(localBow.save());globalState=preserve(global.save())
localBow.load(localState);global.load(globalState);frame();frame()
assert(#mental==2 and #nativeQueue==0);near(weapon.data.enchantmentCharge,990)
print('PASS Bipolar paid mental receipt: exact attack/contact source, one debit, no native carrier/effects, replay/empty/Dodge and current-save stages')
print('PASS owned melee transaction: same physical receipt after one Avoidance/payment, Soultrap before native magical and physical death, native Self/area delivery, empty/Dodge, duplicate/redirect and current-save phases, free authenticated Bound; engine gameplay UNTESTED')
]=]))
setfenv(run,setmetatable({read=read},{__index=_G}))
run()
