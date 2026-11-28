-- Actual Combat hook/attacker relay/GLOBAL payment, with native-shaped objects.
-- Native animation/contact timing and gameplay remain UNTESTED.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local fixture=assert(read('tools/test_bow_enchantments.lua'):match('^(.-)\nlocal a=attack%(%)'))
local run=assert(loadstring(fixture..'\n'..[=[
local profile=balance.enchantingMvp.weaponOnStrike.goldbrand
local elton=balance.enchantingMvp.weaponOnStrike.eltonbrand
local rules=require('scripts.Requiem.bow_enchantments')
-- OpenMW saves GameObject references by identity. Copy only ordinary state
-- tables so current-save replay binds the same actor/weapon instances.
local function saveCopy(value)
 if type(value)~='table' or value.isActor or type(value.isValid)=='function' then return value end
 local out={};for k,v in pairs(value)do out[k]=saveCopy(v)end;return out
end
core.isWorldPaused=function()return false end
assert(balance.combat.meleeContact.effectUpdateFrames==2)

assert(profile.damage==30 and profile.charge==1000 and profile.cost==10)
assert(elton.damage==45 and elton.charge==1000 and elton.cost==10)
assert(rules.weaponDefinition(profile.hitSpellId)==profile)
assert(not rules.weaponDefinition(profile.hitSpellId..'_bolt'))
assert(rules.weaponDefinition(elton.hitSpellId)==elton and elton.hitSpellId~=profile.hitSpellId)
assert(not rules.weaponDefinition(elton.hitSpellId..'_bolt'))
for _,p in ipairs({profile,elton})do
 enchantments[p.enchantmentId]={id=p.enchantmentId,isAutocalc=false,
  type=core.magic.ENCHANTMENT_TYPE.CastOnUse,charge=p.charge,cost=p.cost,
  effects={}}
 f.records[p.recordId]={id=p.recordId,kind='weapon',type=1,enchant=p.enchantmentId}
end
local sword=f.object(profile.recordId);sword.data.enchantmentCharge=1000
local origins,variants={},{}
local sections={RequiemWeaponPoisonCache={origins=origins,items={},coats={},recordTokens={}},
 RequiemSmithingUpgradeCache={entries={},variants=variants}}
package.loaded['openmw.storage']={globalSection=function(name)
 local section=assert(sections[name],name)
 return {getCopy=function(_,key)return f.copy(section[key])end}
end}
package.loaded['scripts.Requiem.weapon_poison_cache']=nil
package.loaded['scripts.Requiem.smithing_upgrade_cache']=nil
local identity=require('scripts.Requiem.smithing_upgrade_cache')
local record,enchant,p=rules.meleeSource(sword)
assert(record==f.records[profile.recordId] and enchant==enchantments[profile.enchantmentId] and p==profile)
assert(not rules.source(sword),'melee marker must not enter the native bow payload')
for _,id in ipairs({'foreign_goldbrand','katana_goldbrand_unique_x'})do
 f.records[id]={id=id,kind='weapon',type=1,enchant=profile.enchantmentId}
 assert(not rules.meleeSource(f.object(id)),'sharing an ENCH is not ownership: '..id)
end
f.records['$tempered_poisoned']={id='$tempered_poisoned',kind='weapon',type=1,enchant=profile.enchantmentId}
origins['$tempered_poisoned']='$tempered'
variants['$tempered']={originalRecordId=profile.recordId,multiplier=1.2}
local derivative=f.object('$tempered_poisoned');derivative.data.enchantmentCharge=100
assert(identity.originalRecordId(derivative)==profile.recordId)
assert(not require('scripts.Requiem.weapon_poison_cache').entry(derivative),
 'the spent poison carrier keeps its origin after the last poison charge')
assert(select(3,rules.meleeSource(derivative))==profile)
f.records[profile.recordId].enchant='bow_fire';assert(not rules.meleeSource(sword))
f.records[profile.recordId].enchant=profile.enchantmentId
enchant.type=core.magic.ENCHANTMENT_TYPE.CastOnStrike;assert(not rules.meleeSource(sword))
enchant.type=core.magic.ENCHANTMENT_TYPE.CastOnUse

local combat=read('scripts/Requiem/combat.lua')
local hookBody=assert(combat:match("I.Combat.addOnHitHandler%(function%(attack%)\n(    if not attack.requiemAvoidanceResolved then.-)\nend%)"))
local hookChunk=assert(loadstring('return function(attack)\n'..hookBody..'\nend'))
setfenv(hookChunk,setmetatable({self=victim,I=I},{__index=_G}));local hook=hookChunk()
local physical={}
I.Combat.onHit=function(attack)
 assert(attack.requiemMeleeEnchantment and attack.requiemAvoidanceResolved)
 assert(hook(attack)~=false,'resumed physical contact re-entered the payment gate')
 physical[#physical+1]=attack
end

local relayBody=assert(combat:match('(RequiemMeleeEnchantContact=function%(data%)\n.-\n        end),'))
local function relay(source,data)
 local chunk=assert(loadstring('return {'..relayBody..'}'))
 setfenv(chunk,setmetatable({self=source},{__index=_G}));chunk().RequiemMeleeEnchantContact(data)
end
assert(combat:find("weaponContacts = require('scripts.Requiem.bow_enchantments_actor').save()",1,true))
assert(combat:find(".load(type(data)=='table' and data.weaponContacts)",1,true))
local oldAvoidance=balance.combat.avoidance.enabled
balance.combat.avoidance.enabled=false
local packets,lastContact={},nil
local function drainMelee()
 while #queue>0 do
  local e=table.remove(queue,1)
  if e.name=='RequiemMeleeEnchantContact' then lastContact=e.data;relay(e.target,e.data)
  elseif e.name=='RequiemMeleeEnchantHit' then f.global.eventHandlers.RequiemMeleeEnchantHit(e.data)
  elseif e.name=='RequiemMeleeEnchantPrepared' then localBow.prepared(e.target,e.data)
  elseif e.name=='RequiemElementalStreamHit' then packets[#packets+1]=e
  else error('unexpected event '..e.name) end
 end
 local waiting={}
 for id,row in pairs(localBow.save().pending)do
  if row.stage=='EFFECTS' and row.waitUpdates==2 then waiting[id]=row.attack end
 end
 localBow.update(victim,1/60)
 for id,attack in pairs(waiting)do
  assert(localBow.save().pending[id].attack==attack,'physical contact resumed before two engine updates')
 end
 localBow.update(victim,1/60)
 assert(next(localBow.save().pending)==nil,'prepared physical contact did not resume')
end
local function strike(options)
 local a={successful=true,attacker=shooter,weapon=sword,sourceType='melee',
  hitPos=victim.position,damage={health=93.5,fatigue=0,magicka=0}}
 for k,v in pairs(options or {})do a[k]=v end
 hook(a);return a
end
local a=strike();hook(a);assert(#physical==0);drainMelee()
assert(#physical==1 and physical[1]==a,'must resume the same physical attack once')
near(sword.data.enchantmentCharge,990);assert(#packets==1 and #spells==0)
local payload=packets[1].data
assert(packets[1].target==victim and payload.attacker==shooter and payload.spellId==profile.hitSpellId)
assert(payload.damage==30 and payload.resourceDamage==0 and payload.absorptionMagicka==10)
assert(payload.elementalProfile==nil and payload.physicalDamage==nil,'no spell perk profile or duplicate physical damage')
-- A blocked contact remains successful even when Guard later leaves zero damage.
strike({damage={health=0,fatigue=0,magicka=0}});drainMelee()
near(sword.data.enchantmentCharge,980);assert(#packets==2)
strike({successful=false});strike({sourceType='magic',requiemResolvedElemental=true})
strike({sourceType='ranged'});drainMelee();assert(#packets==2)
-- The actual first hook invokes deterministic active Dodge before the observer.
balance.combat.avoidance.enabled=true
I.RequiemMovement={isDodgeInvulnerable=function()return true end}
a=strike();assert(not a.successful and a.damage.health==0);drainMelee()
near(sword.data.enchantmentCharge,980);assert(#packets==2)
I.RequiemMovement=nil;balance.combat.avoidance.enabled=false

-- GLOBAL rejects duplicate delivery, including a duplicate restored with state.
local confirmed=lastContact
relay(shooter,confirmed);drainMelee();near(sword.data.enchantmentCharge,980)
local state=saveCopy(f.global.engineHandlers.onSave());local localState=saveCopy(localBow.save())
local oldHit=packets[#packets].data.hitId
f.global.engineHandlers.onNewGame();localBow.load(nil)
f.global.engineHandlers.onLoad(state);localBow.load(localState)
relay(shooter,confirmed);drainMelee();near(sword.data.enchantmentCharge,980)
strike();drainMelee();near(sword.data.enchantmentCharge,970)
assert(packets[#packets].data.hitId~=oldHit and localBow.save().contactSerial>localState.contactSerial)
-- Empty hits have terminal receipts and cannot be resurrected by recharge.
sword.data.enchantmentCharge=9;local before=#packets;strike();drainMelee()
local failed=lastContact;assert(#packets==before);near(sword.data.enchantmentCharge,9)
sword.data.enchantmentCharge=20;relay(shooter,failed);drainMelee()
near(sword.data.enchantmentCharge,20);assert(#packets==before)
sword.data.enchantmentCharge=10;strike();strike();drainMelee()
near(sword.data.enchantmentCharge,0);assert(#packets==before+1)

-- Discounts are quoted by the attacker context once. NPC attacks never read
-- a player victim's perks. No current-equipment lookup may replace the source.
reduction=.4;sword.data.enchantmentCharge=30;strike();drainMelee()
near(sword.data.enchantmentCharge,24);assert(packets[#packets].data.absorptionMagicka==10)
types.Actor.getEquipment=function()error('must use the confirmed weapon, not current equipment')end
strike({weapon=derivative});derivative.parentContainer=nil;drainMelee()
near(derivative.data.enchantmentCharge,94)
local npc=actor('npc-attacker',0)
I.RequiemPerks={getEnchantingStatus=function()error('NPC must not read victim/player perks')end}
strike({attacker=npc});drainMelee();near(sword.data.enchantmentCharge,14)
relay(victim,lastContact);drainMelee();near(sword.data.enchantmentCharge,14)
I.RequiemPerks={getEnchantingStatus=function()return {fundamentals=false,weaponChargeCostReduction=.4}end}
strike();drainMelee();near(sword.data.enchantmentCharge,4)
-- A potentially lethal physical contact pays while its victim is still alive.
-- The actor queues the owned magic before resuming that same physical attack.
sword.data.enchantmentCharge=20;local lethal=strike({damage={health=1000,fatigue=0,magicka=0}})
assert(not victim.dead);drainMelee();near(sword.data.enchantmentCharge,10)
assert(physical[#physical]==lethal)
-- A different exact artifact uses the same transaction with its own power,
-- charge instance and private hit ID. Switching equipment cannot redirect it.
local eltonSword=f.object(elton.recordId);eltonSword.data.enchantmentCharge=1000
assert(select(3,rules.meleeSource(eltonSword))==elton)
for _,id in ipairs({'foreign_eltonbrand',elton.recordId..'_x'})do
 f.records[id]={id=id,kind='weapon',type=1,enchant=elton.enchantmentId}
 assert(not rules.meleeSource(f.object(id)),'foreign Elton source admitted: '..id)
end
f.records[elton.recordId].enchant=profile.enchantmentId
assert(not rules.meleeSource(eltonSword),'another owned ENCH must not change the artifact identity')
f.records[elton.recordId].enchant=elton.enchantmentId
f.records['$elton_poisoned']={id='$elton_poisoned',kind='weapon',type=1,enchant=elton.enchantmentId}
origins['$elton_poisoned']='$elton_tempered'
variants['$elton_tempered']={originalRecordId=elton.recordId,multiplier=1.2}
local eltonDerivative=f.object('$elton_poisoned');eltonDerivative.data.enchantmentCharge=30
assert(identity.originalRecordId(eltonDerivative)==elton.recordId)
assert(select(3,rules.meleeSource(eltonDerivative))==elton)
I.RequiemPerks={getEnchantingStatus=function()return {fundamentals=true,weaponChargeCostReduction=0}end}
local goldCharge=sword.data.enchantmentCharge
strike({weapon=eltonSword});drainMelee()
near(eltonSword.data.enchantmentCharge,990);near(sword.data.enchantmentCharge,goldCharge)
local eltonHit=packets[#packets].data
assert(eltonHit.damage==45 and eltonHit.spellId==elton.hitSpellId and eltonHit.absorptionMagicka==10
 and eltonHit.resourceDamage==0 and not eltonHit.elementalProfile and not eltonHit.physicalDamage)
local eltonContact=lastContact
state=saveCopy(f.global.engineHandlers.onSave());localState=saveCopy(localBow.save())
f.global.engineHandlers.onLoad(state);localBow.load(localState)
relay(shooter,eltonContact);drainMelee();near(eltonSword.data.enchantmentCharge,990)
strike({weapon=eltonSword});drainMelee();near(eltonSword.data.enchantmentCharge,980)
assert(packets[#packets].data.hitId~=eltonHit.hitId and packets[#packets].data.damage==45)
I.RequiemPerks={getEnchantingStatus=function()return {fundamentals=true,weaponChargeCostReduction=.4}end}
strike({weapon=eltonDerivative});drainMelee();near(eltonDerivative.data.enchantmentCharge,24)
assert(packets[#packets].data.damage==45 and packets[#packets].data.absorptionMagicka==10)
eltonSword.data.enchantmentCharge=5;before=#packets
strike({weapon=eltonSword});drainMelee();near(eltonSword.data.enchantmentCharge,5);assert(#packets==before)
local eltonEmpty=lastContact;eltonSword.data.enchantmentCharge=30
relay(shooter,eltonEmpty);drainMelee();near(eltonSword.data.enchantmentCharge,30)
assert(#spells==0,'neither weapon may duplicate the owned fire with native ENCH effects')
-- Only bounded current-version receipts are retained, with no time-based GC.
sword.data.enchantmentCharge=0
for n=1,balance.destructionStreams.ownedDelivery.recentHitLimit+3 do strike();drainMelee() end
assert(#global.save().meleeOrder==balance.destructionStreams.ownedDelivery.recentHitLimit)
balance.combat.avoidance.enabled=oldAvoidance
print('PASS Goldbrand/Eltonbrand: actual Combat/GLOBAL payment, exact artifact/tempered-poison identity, separate fixed30/45 packets, base10/discount6, Guard/Avoidance/empty/NPC/magic recursion, duplicate/current-load/bounded receipts; native gameplay UNTESTED')
]=]))
setfenv(run,setmetatable({read=read},{__index=_G}));run()
