-- Actual Combat contact/relay/payment and victim damage owners; engine-shaped
-- objects are modeled. This does not establish an OpenMW gameplay test.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local fixture=assert(read('tools/test_bow_enchantments.lua'):match('^(.-)\nlocal a=attack%(%)'))
fixture=fixture:gsub('{x=x,length=', '{x=x,y=0,z=0,length=',1)
local run=assert(loadstring(fixture..'\n'..[=[
local profile=assert(balance.enchantingMvp.weaponOnStrike.scourge)
local activation=assert(balance.staffTest.scourge)
local rules=require('scripts.Requiem.bow_enchantments')
-- OpenMW saves GameObject references by identity. Copy only ordinary state
-- tables so current-save replay binds the same actor/weapon instances.
local function saveCopy(value)
 if type(value)~='table' or value.isActor or type(value.isValid)=='function' then return value end
 local out={};for k,v in pairs(value)do out[k]=saveCopy(v)end;return out
end
core.isWorldPaused=function()return false end
assert(balance.combat.meleeContact.effectUpdateFrames==2)

assert(profile.damage==100 and profile.cost==10 and profile.charge==1500
 and profile.daedraOnly and profile.hybridActivation and profile.damageType=='magic')
assert(profile.ignoreMagicResistance and profile.ignoreSpellAbsorption and not profile.procChancePercent)
assert(activation.enchantmentId==profile.enchantmentId and activation.chargeCost==100
 and activation.maxCharge==profile.charge)
-- Both actual LOAD owners, in either callback order, must leave one inert
-- activation ENCH. The contact registrar must never overwrite its cost100.
local registerBody=assert(read('scripts/Requiem/content.lua'):match(
 '(local function registerSupernaturalWeaponEffects.-)\nlocal function registerDaedraControlSpells'))
local function loadContent(staffFirst)
 local original={id='curse of scourge',cost=60,charge=300,effects={{id='summondremora'},{id='summonscamp'}}}
 local entries={['curse of scourge']=original};local writes=0
 local records=setmetatable({},{__index=entries,__newindex=function(_,id,value)
  if id==profile.enchantmentId then writes=writes+1 end;entries[id]=value
 end})
 local templates=setmetatable({},{__index=function(t,id)local r={id=id};rawset(t,id,r);return r end})
 local attackSpeedId=balance.pureBonuses.effects.attackSpeed.id
 templates[attackSpeedId]={id=attackSpeedId,original=true}
 local content={magicEffects={records=templates},enchantments={records=records,TYPE=core.magic.ENCHANTMENT_TYPE},
  spells={records={},TYPE={Spell=1}},RANGE=core.magic.RANGE}
 -- This artifact fixture excludes the independently tested original-payload registrar.
 local loadBalance=setmetatable({enchantingMvp=setmetatable({remainingMeleeOnStrike={profiles={}}},
  {__index=balance.enchantingMvp})},{__index=balance})
 local build=assert(loadstring(registerBody..'\nreturn registerSupernaturalWeaponEffects'))
 setfenv(build,setmetatable({balance=loadBalance,content=content,LPreferred=function(key)return key end},{__index=_G}))
 local contact=build()
 local prior=package.loaded['openmw.content'];package.loaded['openmw.content']=content
 local staff=dofile('scripts/Requiem/staff_test_content.lua').engineHandlers.onContentFilesLoaded
 if staffFirst then staff();contact() else contact();staff()end
 package.loaded['openmw.content']=prior
 local native=assert(entries[profile.enchantmentId]);local marker=assert(templates[profile.effectId])
 assert(writes==1,'hybrid ENCH acquired two independent LOAD writers')
 assert(native.type==core.magic.ENCHANTMENT_TYPE.CastOnUse and not native.isAutocalc
  and native.cost==100 and native.charge==1500 and #native.effects==1)
 assert(native.effects[1].id==profile.effectId and native.effects[1].range==core.magic.RANGE.Self
  and native.effects[1].duration==0 and native.effects[1].area==0)
 assert(marker.harmful==false and marker.onSelf==true and not marker.onTouch and not marker.onTarget
  and not marker.hasMagnitude and not marker.hasDuration and not marker.allowsEnchanting
  and not marker.allowsSpellmaking and marker.baseCost==0)
 assert(not content.spells.records[profile.hitSpellId],'contact created a parallel native spell')
 assert(entries['curse of scourge']==original and original.cost==60 and original.charge==300
  and #original.effects==2,'shared original ENCH was modified')
 return native
end
loadContent(false)
local enchant=loadContent(true)
enchantments[profile.enchantmentId]=enchant
f.records[profile.recordId]={id=profile.recordId,kind='weapon',type=1,enchant=profile.enchantmentId}
near(rules.shotCost(enchant,0,profile),10);near(rules.shotCost(enchant,.4,profile),6)
near(rules.shotCost(enchant,0),100) -- native activation quote stays separate
near(rules.shotCost(enchant,999,profile),math.max(balance.enchantingMvp.bowOnStrike.minimumCost,
 10*(1-balance.enchantingMvp.bowOnStrike.maximumCostReduction)))
local weapon=f.object(profile.recordId);weapon.data.enchantmentCharge=1500
assert(select(3,rules.meleeSource(weapon))==profile and not rules.source(weapon))
assert(rules.weaponDefinition(profile.hitSpellId)==profile and not rules.weaponDefinition(profile.hitSpellId..'_bolt'))
for _,id in ipairs({'foreign_scourge',profile.recordId..'_x'})do
 f.records[id]={id=id,kind='weapon',type=1,enchant=profile.enchantmentId}
 assert(not rules.meleeSource(f.object(id)),'shared ENCH conferred artifact identity')
end
-- Reuse the real current poison/temper origin cache, preserving exact ENCH auth.
local origins,variants={},{}
local sections={RequiemWeaponPoisonCache={origins=origins,items={},coats={},recordTokens={}},
 RequiemSmithingUpgradeCache={entries={},variants=variants}}
package.loaded['openmw.storage']={globalSection=function(name)
 local section=assert(sections[name],name)
 return {getCopy=function(_,key)return f.copy(section[key])end}
end}
package.loaded['scripts.Requiem.weapon_poison_cache']=nil
package.loaded['scripts.Requiem.smithing_upgrade_cache']=nil
f.records['$scourge_poisoned']={id='$scourge_poisoned',kind='weapon',type=1,enchant=profile.enchantmentId}
origins['$scourge_poisoned']='$scourge_tempered'
variants['$scourge_tempered']={originalRecordId=profile.recordId,multiplier=1.2}
local derivative=f.object('$scourge_poisoned');derivative.data.enchantmentCharge=30
assert(select(3,rules.meleeSource(derivative))==profile)

local health={current=1000}
types.NPC={objectIsInstance=function(a)return a==victim and victim.kind=='npc'end,
 record=function()return victim.record end}
types.Creature={TYPE={Creatures=0,Daedra=1,Undead=2,Humanoid=3},
 objectIsInstance=function(a)return a==victim and victim.kind=='creature'end,
 record=function()return victim.record end}
types.Player.objectIsInstance=function(a)return a==shooter end
types.Actor.spells=function()return {}end
types.Actor.stats={dynamic={health=function()return health end,magicka=function(a)return a.magicka end}}
local effectReads={}
types.Actor.activeEffects=function(a)return {getEffect=function(_,id)
 effectReads[id]=(effectReads[id] or 0)+1;return {magnitude=(a.effects or {})[id] or 0}
end}end
victim.object=victim;victim.magicka={current=10,base=100,modifier=0};victim.essential=true
shooter.object=shooter
package.loaded['openmw.self']=victim
core.isWorldPaused=function()return false end
core.sound.isSoundPlaying=function()return false end;core.sound.stopSound3d=function()end
local tags=dofile('scripts/Requiem/actor_tags.lua');I.RequiemActorTags=tags.interface
local owner
local function target(id,nativeType,model,kind)
 victim.recordId=id;victim.kind=kind or 'creature'
 victim.record={name=id,model=model or '',type=nativeType,race='dunmer',class='warrior'}
 tags.engineHandlers.onInit()
 if owner then owner.engineHandlers.onLoad(owner.engineHandlers.onSave())end
end
owner=dofile('scripts/Requiem/elemental_stream_actor.lua')
local attacks={}
I.Combat.onHit=function(a)
 assert(a.sourceType==I.Combat.ATTACK_SOURCE_TYPES.Magic and a.requiemResolvedElemental)
 attacks[#attacks+1]=a;health.current=math.max(0,health.current-a.damage.health)
 if health.current<=0 then victim.dead=true end
end
local combat=read('scripts/Requiem/combat.lua')
local body=assert(combat:match("I.Combat.addOnHitHandler%(function%(attack%)\n(    if not attack.requiemAvoidanceResolved then.-)\nend%)"))
local chunk=assert(loadstring('return function(attack)\n'..body..'\nend'))
setfenv(chunk,setmetatable({self=victim,I=I},{__index=_G}));local hook=chunk()
local physical={}
local magicHit=I.Combat.onHit
I.Combat.onHit=function(attack)
 if attack.sourceType==I.Combat.ATTACK_SOURCE_TYPES.Magic then return magicHit(attack)end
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
local function drainContacts(deliver)
 while #queue>0 do
  local e=table.remove(queue,1)
  if e.name=='RequiemMeleeEnchantContact' then lastContact=e.data;relay(e.target,e.data)
  elseif e.name=='RequiemMeleeEnchantHit' then f.global.eventHandlers.RequiemMeleeEnchantHit(e.data)
  elseif e.name=='RequiemMeleeEnchantPrepared' then localBow.prepared(e.target,e.data)
  elseif e.name=='RequiemElementalStreamHit' then
   packets[#packets+1]=e.data;if deliver~=false then owner.eventHandlers.RequiemElementalStreamHit(e.data)end
  elseif e.name=='RequiemElementalStreamVisualImpact' then
   -- Existing common presentation; no native spell or Banish lifecycle.
  else error('Scourge emitted unexpected event '..e.name) end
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
local oldAvoidance=balance.combat.avoidance.enabled;balance.combat.avoidance.enabled=false
local function strike(options)
 local a={successful=true,attacker=shooter,weapon=weapon,sourceType='melee',hitPos=victim.position,
  damage={health=0,fatigue=0,magicka=0}}
 for k,v in pairs(options or {})do a[k]=v end
 hook(a);return a
end
local originalRandom=math.random
math.random=function()error('Scourge must not roll proc, absorption or reflection')end
victim.effects={resistmagicka=1000,weaknesstomagicka=300,spellabsorption=100,
 resistfire=100,resistfrost=100,resistshock=100}
I.RequiemWard={resolveEnchantmentHit=function()error('contact consulted Ward/Mirror')end}
I.Combat.resolvePhysicalSpellComponent=function()error('pure damage consulted physical armor')end
-- Native type, named Daedra, non-native Staada model and generated summons all
-- use the same actual canonical classifier rather than a summons-only list.
for _,id in ipairs({'scamp','atronach_flame','clannfear','hunger','winged twilight','daedroth',
 'dremora','atronach_storm','atronach_frost','golden saint','ogrim','dark seducer'})do
 target(id,0);health.current=1000
 local before=weapon.data.enchantmentCharge
 local priorPhysical=#physical
 local a=strike();hook(a);assert(#physical==priorPhysical);drainContacts()
 assert(#physical==priorPhysical+1 and physical[#physical]==a,'must resume the same physical attack once')
 assert(weapon.data.enchantmentCharge==before-10,id..': expected contact debit')
 assert(health.current==900,id..': expected 100 damage, got '..(1000-health.current))
 assert(packets[#packets].damage==100 and packets[#packets].spellId==profile.hitSpellId)
end
target('staada',0,'r/Golden Saint.nif');health.current=1000
strike();drainContacts();near(health.current,900)
target('Generated:otherDaedraFamily',1);health.current=1000
strike();drainContacts();near(health.current,900)
assert(not effectReads.spellabsorption,'pure contact scanned absorption')
assert(#attacks==#packets*2 and victim.essential and not victim.dead)
assert(attacks[#attacks-1].attacker==shooter and attacks[#attacks-1].damage.health==0
 and attacks[#attacks].attacker==nil and attacks[#attacks].damage.health==100)
-- No damage, debit, payload or receipt for living/undead/NPC or removed tag.
for _,case in ipairs({{'rat',0},{'skeleton',2},{'ordinary_npc',nil,'','npc'}})do
 target(unpack(case));local before=weapon.data.enchantmentCharge;local count=#packets
 strike();drainContacts();near(weapon.data.enchantmentCharge,before);assert(#packets==count)
end
target('dremora',1);tags.eventHandlers.RequiemActorTagsSet({remove={'daedra'}})
local count=#packets;local before=weapon.data.enchantmentCharge
strike();drainContacts();near(weapon.data.enchantmentCharge,before);assert(#packets==count)
-- Runtime-added canonical Daedra works even when native NPC/type disagrees.
target('ordinary_npc',nil,'','npc');tags.eventHandlers.RequiemActorTagsSet({add={'daedra'}})
health.current=1000;strike();drainContacts();near(health.current,900)
-- Victim rechecks the canonical tag if it changed while the paid packet waited.
target('dremora',1);health.current=1000;strike();drainContacts(false)
local paid=packets[#packets];tags.eventHandlers.RequiemActorTagsSet({remove={'daedra'}})
owner.eventHandlers.RequiemElementalStreamHit(paid);near(health.current,1000)
target('dremora',1);health.current=1000
-- Current-save contact receipts cannot double-spend or double-deliver.
strike();drainContacts();local first=packets[#packets];before=weapon.data.enchantmentCharge
local saved=saveCopy(f.global.engineHandlers.onSave());f.global.engineHandlers.onLoad(saved)
local localSaved=localBow.save();localBow.load(localSaved)
relay(shooter,lastContact);drainContacts();near(weapon.data.enchantmentCharge,before)
local victimSaved=owner.engineHandlers.onSave();owner.engineHandlers.onLoad(victimSaved)
owner.eventHandlers.RequiemElementalStreamHit(first);near(health.current,900)
-- A contact without the victim's canonical receipt cannot buy a payload.
global.meleeHit({actor=shooter,target=victim,weapon=weapon,contactId='not-daedra-confirmed',reduction=0})
near(weapon.data.enchantmentCharge,before)
-- Empty terminal contact does not become funded when replayed after recharge.
weapon.data.enchantmentCharge=9;strike();drainContacts();local empty=lastContact
near(weapon.data.enchantmentCharge,9)
weapon.data.enchantmentCharge=20;relay(shooter,empty);drainContacts();near(weapon.data.enchantmentCharge,20)
strike();strike();strike();drainContacts();near(weapon.data.enchantmentCharge,0)
-- The perk quote, real debit, and registered derivative all agree on six.
reduction=.4;weapon.data.enchantmentCharge=10;strike();strike();drainContacts()
near(weapon.data.enchantmentCharge,4)
types.Actor.getEquipment=function()error('must use contact snapshot, not current equipment')end
strike({weapon=derivative});derivative.parentContainer=nil;drainContacts();near(derivative.data.enchantmentCharge,24)
for _,id in ipairs({'foreign_scourge',profile.recordId..'_x'})do
 local foreign=f.object(id);foreign.data.enchantmentCharge=100
 strike({weapon=foreign});drainContacts();near(foreign.data.enchantmentCharge,100)
end
-- Low-health Daedra takes ordinary attributed lethal damage, never despawn.
health.current=80;victim.dead=false;weapon.data.enchantmentCharge=10;reduction=0
strike();drainContacts();near(health.current,0)
assert(attacks[#attacks].attacker==shooter and attacks[#attacks].damage.health==100 and victim.essential)
assert(#spells==0,'Scourge added a second native payload')
math.random=originalRandom;balance.combat.avoidance.enabled=oldAvoidance
print('PASS Scourge: real Combat/relay/payment/victim; all12 Daedra families, Staada/generated/runtime tags; fixed100 ignores MR/weakness/absorption/Ward/Mirror/armor; hit10/use100 split, perk6, exact poison-temper identity, terminal/save dedup, attributed lethal damage; native gameplay UNTESTED')
]=]))
setfenv(run,setmetatable({read=read},{__index=_G}));assert(xpcall(run,debug.traceback))
