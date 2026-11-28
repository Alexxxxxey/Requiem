-- Actual post-Avoidance contact/attacker relay/GLOBAL transaction. Engine APIs
-- are modeled; these checks do not establish native gameplay confirmation.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local fixture=assert(read('tools/test_bow_enchantments.lua'):match('^(.-)\nlocal a=attack%(%)'))
local run=assert(loadstring(fixture..'\n'..[=[
local cfg=balance.enchantingMvp.weaponOnStrike
local razor=cfg.razor
local rules=require('scripts.Requiem.bow_enchantments')
-- OpenMW saves GameObject references by identity. Copy only ordinary state
-- tables so current-save replay binds the same actor/weapon instances.
local function saveCopy(value)
 if type(value)~='table' or value.isActor or type(value.isValid)=='function' then return value end
 local out={};for k,v in pairs(value)do out[k]=saveCopy(v)end;return out
end
core.isWorldPaused=function()return false end
assert(balance.combat.meleeContact.effectUpdateFrames==2)

assert(razor.damage==500 and razor.procChancePercent==10 and razor.charge==1000 and razor.cost==10)
assert(razor.ignoreMagicResistance and razor.ignoreSpellAbsorption and razor.damageType=='magic')
for _,profile in ipairs({cfg.goldbrand,cfg.eltonbrand,razor})do
 enchantments[profile.enchantmentId]={id=profile.enchantmentId,isAutocalc=false,
  type=core.magic.ENCHANTMENT_TYPE.CastOnUse,cost=profile.cost,charge=profile.charge,
  effects={}}
 f.records[profile.recordId]={id=profile.recordId,kind='weapon',type=1,enchant=profile.enchantmentId}
 assert(rules.weaponDefinition(profile.hitSpellId)==profile)
 assert(not rules.weaponDefinition(profile.hitSpellId..'_bolt'))
end
local sword=f.object(razor.recordId);sword.data.enchantmentCharge=1000
assert(select(3,rules.meleeSource(sword))==razor and not rules.source(sword))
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
for _,id in ipairs({'foreign_razor',razor.recordId..'_x'})do
 f.records[id]={id=id,kind='weapon',type=1,enchant=razor.enchantmentId}
 assert(not rules.meleeSource(f.object(id)),'sharing the Razor ENCH must not confer ownership')
end
f.records['$razor_poisoned']={id='$razor_poisoned',kind='weapon',type=1,enchant=razor.enchantmentId}
origins['$razor_poisoned']='$razor_tempered'
variants['$razor_tempered']={originalRecordId=razor.recordId,multiplier=1.2}
local derivative=f.object('$razor_poisoned');derivative.data.enchantmentCharge=30
assert(identity.originalRecordId(derivative)==razor.recordId)
assert(not require('scripts.Requiem.weapon_poison_cache').entry(derivative))
assert(select(3,rules.meleeSource(derivative))==razor)
local combat=read('scripts/Requiem/combat.lua')
local body=assert(combat:match("I.Combat.addOnHitHandler%(function%(attack%)\n(    if not attack.requiemAvoidanceResolved then.-)\nend%)"))
local chunk=assert(loadstring('return function(attack)\n'..body..'\nend'))
setfenv(chunk,setmetatable({self=victim,I=I},{__index=_G}));local hook=chunk()
local physical={}
I.Combat.onHit=function(attack)
 assert(attack.requiemMeleeEnchantment and attack.requiemAvoidanceResolved)
 assert(hook(attack)~=false,'resumed physical contact re-entered the payment gate')
 physical[#physical+1]=attack
end

local relayBody=assert(combat:match('(RequiemMeleeEnchantContact=function%(data%)\n.-\n        end),'))
local function relay(source,data)
 local load=assert(loadstring('return {'..relayBody..'}'))
 setfenv(load,setmetatable({self=source},{__index=_G}));load().RequiemMeleeEnchantContact(data)
end
local packets,lastContact={},nil
local function drainContacts()
 while #queue>0 do
  local e=table.remove(queue,1)
  if e.name=='RequiemMeleeEnchantContact' then lastContact=e.data;relay(e.target,e.data)
  elseif e.name=='RequiemMeleeEnchantHit' then f.global.eventHandlers.RequiemMeleeEnchantHit(e.data)
  elseif e.name=='RequiemMeleeEnchantPrepared' then localBow.prepared(e.target,e.data)
  elseif e.name=='RequiemElementalStreamHit' then packets[#packets+1]=e
  elseif e.name=='RequiemBowEnchantPayload' then localBow.payload(e.target,e.data)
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
local oldAvoidance=balance.combat.avoidance.enabled
balance.combat.avoidance.enabled=false
local function strike(options)
 local a={successful=true,attacker=shooter,weapon=sword,sourceType='melee',hitPos=victim.position,
  damage={health=0,fatigue=0,magicka=0}}
 for key,value in pairs(options or {})do a[key]=value end
 hook(a);return a
end
local originalRandom,roll,rolls=math.random,0,0
math.random=function()rolls=rolls+1;return roll end
local hit=strike();hook(hit);assert(#physical==0);drainContacts()
assert(#physical==1 and physical[1]==hit,'must resume the same physical attack once')
near(sword.data.enchantmentCharge,990);assert(rolls==1 and #packets==1)
local first=packets[1].data
assert(first.damage==500 and first.resourceDamage==0 and first.spellId==razor.hitSpellId
 and first.attacker==shooter and first.hitPos==victim.position
 and not first.elementalProfile and not first.physicalDamage)
-- Strict [0,.1) success interval: the exact 10% boundary is a paid failure.
roll=.1;strike();drainContacts();near(sword.data.enchantmentCharge,980)
assert(rolls==2 and #packets==1)
local failed=lastContact
local globalState=saveCopy(f.global.engineHandlers.onSave());local localState=saveCopy(localBow.save())
f.global.engineHandlers.onNewGame();localBow.load(nil)
f.global.engineHandlers.onLoad(globalState);localBow.load(localState)
roll=0;relay(shooter,failed);drainContacts()
near(sword.data.enchantmentCharge,980);assert(rolls==2 and #packets==1,'failed proc was retried after load')
roll=.099999;strike();drainContacts();near(sword.data.enchantmentCharge,970)
assert(rolls==3 and #packets==2 and packets[2].data.hitId~=first.hitId)
roll=.999999;strike();drainContacts();near(sword.data.enchantmentCharge,960)
assert(rolls==4 and #packets==2)
strike({successful=false});strike({sourceType='magic',requiemResolvedElemental=true});strike({sourceType='ranged'})
for _,id in ipairs({'foreign_razor',razor.recordId..'_x'})do
 local foreign=f.object(id);foreign.data.enchantmentCharge=100
 strike({weapon=foreign});drainContacts();near(foreign.data.enchantmentCharge,100)
end
drainContacts();near(sword.data.enchantmentCharge,960);assert(rolls==4)
balance.combat.avoidance.enabled=true
I.RequiemMovement={isDodgeInvulnerable=function()return true end}
hit=strike();assert(not hit.successful);drainContacts();assert(rolls==4)
I.RequiemMovement=nil;balance.combat.avoidance.enabled=false
-- Empty contact is also terminal: recharge cannot buy a late roll.
sword.data.enchantmentCharge=9;strike();drainContacts();local empty=lastContact
assert(rolls==4);near(sword.data.enchantmentCharge,9)
sword.data.enchantmentCharge=20;roll=0;relay(shooter,empty);drainContacts()
assert(rolls==4);near(sword.data.enchantmentCharge,20)
strike();strike();strike();drainContacts();near(sword.data.enchantmentCharge,0)
assert(rolls==6 and #packets==4,'only two funded rapid contacts may roll')
-- Existing Fundamentals cost is paid once, independently from proc success.
reduction=.4;sword.data.enchantmentCharge=10;roll=.1
strike();strike();drainContacts();near(sword.data.enchantmentCharge,4)
assert(rolls==7 and #packets==4)
roll=0;types.Actor.getEquipment=function()error('current equipment is not the contact source')end
strike({weapon=derivative});derivative.parentContainer=nil;drainContacts()
near(derivative.data.enchantmentCharge,24);assert(rolls==8 and #packets==5)
-- Ordinary owned fire contacts retain deterministic damage/cost and never roll.
for _,profile in ipairs({cfg.goldbrand,cfg.eltonbrand})do
 local weapon=f.object(profile.recordId);weapon.data.enchantmentCharge=30
 strike({weapon=weapon});drainContacts();near(weapon.data.enchantmentCharge,24)
 local payload=packets[#packets].data
 assert(payload.damage==profile.damage and payload.spellId==profile.hitSpellId and payload.absorptionMagicka==10)
 assert(rolls==8,'a deterministic fire profile acquired Razor RNG')
end
-- A bow enchantment is an on-hit effect too. Native resistance/absorption stay,
-- but neither a Ward callback nor native Reflect may intercept this payload.
I.RequiemWard={resolveEnchantmentHit=function()error('on-hit bow must bypass Ward/Mirror')end}
local before=#spells;bow.data.enchantmentCharge=50
local receipt=assert(f.global.interface.releaseBowShot(shooter,bow,0))
f.global.interface.hitBowShot({actor=shooter,target=victim,hitPos=victim.position},receipt)
drainContacts();near(bow.data.enchantmentCharge,40)
assert(#spells==before+1 and spells[#spells].target==victim and spells[#spells].params.caster==shooter)
assert(rolls==8,'ordinary bow hit acquired proc RNG')
assert(spells[#spells].params.ignoreReflect and not spells[#spells].params.ignoreSpellAbsorption
 and not spells[#spells].params.ignoreResistances)
math.random=originalRandom;balance.combat.avoidance.enabled=oldAvoidance
print('PASS Mehrunes Razor: actual Combat/relay/GLOBAL, paid once then 10% roll, strict boundary/zero/empty/rapid/load, exact and tempered-poison identity, deterministic fire regression, ordinary bow Ward/Mirror bypass; native gameplay UNTESTED')
]=]))
setfenv(run,setmetatable({read=read},{__index=_G}));run()
