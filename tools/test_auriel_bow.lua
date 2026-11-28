-- Actual bow observer/payment, shared Sunburst area and victim resolver.
-- Native APIs are modeled; no starter full-charge/duplicate/reissuance tests.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local fixture=assert(read('tools/test_bow_enchantments.lua'):match('^(.-)\nlocal a=attack%(%)'))
fixture=fixture:gsub('{x=x,length=', '{x=x,y=0,z=0,length=',1)
local run=assert(loadstring(fixture..'\n'..[=[
local sun=balance.enchantingMvp.bowOnStrike.auriel
local function isNpc(a)return a.npc==true end
types.NPC={objectIsInstance=isNpc,record=function(a)return {class='warrior'}end}
types.Creature={TYPE={Undead=1,Daedra=2,Creatures=3,Humanoid=4},
 objectIsInstance=function(a)return not isNpc(a) and a~=shooter end,
 record=function(a)return {type=a.creatureType or 3}end}
types.Actor.spells=function()return {}end
types.Actor.activeEffects=function(a)return {getEffect=function(_,id)
 return {magnitude=(a.effects or {})[id] or 0}
end}end
room.isInSameSpace=function(cell,a)return a.cell==cell or (cell.isExterior and a.cell.isExterior)end
local content={magicEffects={records={firedamage={id='firedamage'},restorehealth={id='restorehealth'},
 demoralizecreature={},demoralizehumanoid={},dispel={}}},
 enchantments={records={},TYPE=core.magic.ENCHANTMENT_TYPE},spells={records={},TYPE={Spell=1}},RANGE=core.magic.RANGE}
local attackSpeedId=balance.pureBonuses.effects.attackSpeed.id
content.magicEffects.records[attackSpeedId]={id=attackSpeedId,original=true}
local block=assert(read('scripts/Requiem/content.lua'):match(
 '(local function registerSupernaturalWeaponEffects.-)\nlocal function registerDaedraControlSpells'))
-- This artifact fixture excludes the independently tested original-payload registrar.
local loadBalance=setmetatable({enchantingMvp=setmetatable({remainingMeleeOnStrike={profiles={}}},
 {__index=balance.enchantingMvp})},{__index=balance})
local load=assert(loadstring(block..'\nreturn registerSupernaturalWeaponEffects'))
setfenv(load,setmetatable({content=content,balance=loadBalance,LPreferred=core.l10n('Requiem')},{__index=_G}))
load()()
enchantments[sun.enchantmentId]=assert(content.enchantments.records[sun.enchantmentId])
local selector=assert(content.magicEffects.records[sun.effectId])
assert(selector.onTouch and not selector.onSelf and not selector.harmful
 and not selector.hasMagnitude and not selector.hasDuration and not selector.allowsEnchanting)
-- The worn/world item keeps a charged native carrier with no display-marker
-- row. Exact artifact identity owns Sun damage; it must not depend on effects.
assert(#enchantments[sun.enchantmentId].effects==0)
assert(enchantments[sun.enchantmentId].type==core.magic.ENCHANTMENT_TYPE.CastOnStrike)
assert(enchantments[sun.enchantmentId].isAutocalc==false
 and enchantments[sun.enchantmentId].cost==sun.cost
 and enchantments[sun.enchantmentId].charge==sun.charge)
assert(not require('scripts.Requiem.spell_catalog').get(sun.effectId))
for _,lang in ipairs({'ru','en'})do
 local text=read('l10n/Requiem/'..lang..'.yaml')
 assert(text:find('\nAurielBowEffectName:',1,true) and text:find('\nAurielBowEffectDescription:',1,true))
end
f.records[sun.recordId]={id=sun.recordId,kind='weapon',type=20,enchant=sun.enchantmentId}
bow=f.object(sun.recordId);bow.data.enchantmentCharge=300
local chargeInfo=assert(require('scripts.Requiem.enchanting_rules').rechargeInfo(bow))
near(chargeInfo.currentCharge,300);near(chargeInfo.maxCharge,sun.charge)
local origins={}
package.loaded['scripts.Requiem.smithing_upgrade_cache']={originalRecordId=function(item)return origins[item.recordId] or item.recordId end}
local blocked=actor('blocked',120);blocked.creatureType=1
victim.creatureType=1;nearby.creatureType=2;distant.creatureType=1;elsewhere.creatureType=1
local living=actor('living',115)
local vampire=actor('vampire',125);vampire.npc=true;vampire.effects={vampirism=1}
local corpse=actor('corpse',130);corpse.creatureType=1;corpse.dead=true
local actors={shooter,victim,victim,nearby,distant,elsewhere,blocked,living,vampire,corpse}
package.loaded['openmw.self']=shooter;shooter.object=shooter
package.loaded['openmw.nearby']={actors=actors,COLLISION_TYPE={World=1,Door=2,HeightMap=4},
 castRay=function(a,b,options)
  assert(options.collisionType==7)
  if b==blocked.position then return {hit=true,hitPos=vec(-999)}end
  return {hit=false}
 end}
package.loaded['openmw.camera']={}
core.getGameTime=function()error('time-of-day gate is forbidden')end
local bursts={}
-- Keep the existing dispatcher and route only the shared visual event here.
local oldSend=core.sendGlobalEvent
core.sendGlobalEvent=function(name,data)
 if name=='RequiemElementalStreamVisualCollision' then bursts[#bursts+1]=data
 else oldSend(name,data) end
end
local function clearEvents()for _,a in ipairs(actors)do a.events={}end end
clearEvents()
local hit=attack();localBow.observeHit(victim,hit);drain()
near(bow.data.enchantmentCharge,275);assert(#bursts==1 and #spells==0)
assert(#victim.events==1 and #nearby.events==1 and #vampire.events==1)
for _,a in ipairs({shooter,distant,elsewhere,blocked,living,corpse})do assert(#a.events==0,a.id)end
local payload=victim.events[1].data
near(payload.absorptionMagicka,sun.cost)
assert(payload.damage==50 and payload.resourceDamage==0 and payload.physicalDamage==nil
 and payload.spellId==sun.spellId..'_bolt' and payload.attacker==shooter and payload.fromWeapon==true)
near(bursts[1].scale,balance.restorationSun.spells[sun.spellId].impactScale*10/15)
assert(bursts[1].position==victim.position)
local oldId=payload.hitId
local saved=global.save();global.load(saved);clearEvents();attack();drain()
assert(victim.events[1].data.hitId~=oldId);near(bow.data.enchantmentCharge,250)
-- Same outcome in interiors and exteriors; the real pipeline never reads time.
for _,exterior in ipairs({false,true})do
 room.isExterior=exterior;clearEvents();attack();drain();assert(#victim.events==1)
end
room.isExterior=false
local before=bow.data.enchantmentCharge;local count=#bursts
victim.creatureType=3;attack();drain();near(bow.data.enchantmentCharge,before-25);assert(#bursts==count)
victim.creatureType=1
attack({successful=false});attack({sourceType='melee'});drain();near(bow.data.enchantmentCharge,before-50)
bow.data.enchantmentCharge=24;attack();drain();assert(#bursts==count);near(bow.data.enchantmentCharge,24)
reduction=.4;bow.data.enchantmentCharge=25;attack();attack();drain()
near(bow.data.enchantmentCharge,10);assert(#bursts==count+1);reduction=0
-- The native arrow's lethal hit still makes a paid burst for nearby enemies.
bow.data.enchantmentCharge=100;clearEvents();hit=attack();victim.dead=true;drain()
near(bow.data.enchantmentCharge,75);assert(#victim.events==0 and #nearby.events==1)
local classifier=require('scripts.Requiem.detection_actor')
assert(classifier.classify(victim)==nil and classifier.classify(victim,true)=='undead')
victim.dead=false
-- Exact artifact and registered derivative only; sharing an ENCH is insufficient.
local original=bow
f.records.foreign={id='foreign',kind='weapon',type=20,enchant=sun.enchantmentId}
bow=f.object('foreign');bow.data.enchantmentCharge=50;attack();drain();near(bow.data.enchantmentCharge,50)
origins.foreign=sun.recordId;attack();drain();near(bow.data.enchantmentCharge,25)
bow=original
-- Firing weapon, not later equipment, owns payment and power.
types.Actor.getEquipment=function()error('must not inspect current weapon')end
attack();bow.parentContainer=nil;drain();near(bow.data.enchantmentCharge,50)
assert(#spells==0,'native payload must not duplicate owned Sun damage')
print('PASS Auriel: empty charged world selector, actual bow observer/payment/Sunburst area; 50 Sun/10ft, no time/interior gate, category/LoS, unique victims, lethal primary, recharge/perk/empty/miss/identity, no spell XP or native payload')

-- Real victim-local Sun resolver; one outcome, no elemental resistance path.
local report=print
package.loaded['openmw.self']=victim;victim.object=victim
local health={current=1000}
types.Actor.stats={dynamic={health=function()return health end}}
core.isWorldPaused=function()return false end
core.sound.isSoundPlaying=function()return false end;core.sound.stopSound3d=function()end
local total,contacts=0,0
I.Combat.onHit=function(a)
 assert(a.requiemResolvedSun and not a.requiemResolvedElemental)
 total=total+a.damage.health;contacts=contacts+1
end
local owner=dofile('scripts/Requiem/elemental_stream_actor.lua')
local function apply(id)
 local d={};for k,v in pairs(payload)do d[k]=v end;d.attacker=shooter;d.hitId=id
 owner.eventHandlers.RequiemElementalStreamHit(d)
 return d
end
victim.effects={resistmagicka=40,weaknesstomagicka=10,resistfire=100}
local d=apply('sun-resist');near(total,35);assert(contacts==2)
owner.eventHandlers.RequiemElementalStreamHit(d);near(total,35)
victim.magicka={current=10,base=100,modifier=0}
types.Actor.stats.dynamic.magicka=function(a)return a.magicka end
victim.effects={spellabsorption=100};apply('sun-absorb');near(total,35);near(victim.magicka.current,35)
victim.creatureType=3;victim.effects={};apply('sun-living');near(total,35);victim.creatureType=1
-- A weapon Sunburst is contact magic: Ward/Mirror never intercept it, but
-- an otherwise identical Sunburst cast as a genuine projectile remains eligible.
types.Player.objectIsInstance=function(a)return a==shooter or a==victim end
victim.npc=true;victim.effects={vampirism=1}
balance.reflectChannel.visuals.firstPersonAura=false
balance.reflectChannel.testBootstrap.autoIncomingProjectile=false
local ward=dofile('scripts/Requiem/reflect_channel_global.lua')
local function startWard(provider,power)
 ward.eventHandlers.RequiemReflectChannelState({active=false,player=victim})
 -- A broken ward rejects activation during its lockout. Each independent
 -- defense scenario starts only after the configured lockout has expired.
 ward.engineHandlers.onUpdate(balance.reflectChannel.wardPower.breakLockoutSeconds)
 ward.eventHandlers.RequiemReflectChannelState({active=true,player=victim,provider=provider,
  snapshot={maxPower=power,refundFraction=0}})
 ward.engineHandlers.onUpdate(10)
end
local function findEvent(name)
 for _,e in ipairs(queue)do if e.name==name then return e end end
end
queue={};startWard('ward',100);apply('sun-weapon-ward');near(total,85)
assert(not findEvent('RequiemElementalStreamWardCheck') and not findEvent('RequiemElementalStreamHit'))
queue={};startWard('reflect',100);apply('sun-weapon-mirror');near(total,135)
assert(not findEvent('RequiemElementalStreamWardCheck') and not findEvent('RequiemElementalStreamHit'))
-- Carry the typed origin through GLOBAL too, without setting a reflected hit.
queue={};startWard('reflect',100)
ward.eventHandlers.RequiemElementalStreamWardCheck({target=victim,attacker=shooter,
 hitId='sun-weapon-global',spellId=payload.spellId,damage=50,resourceDamage=0,
 hitPos=victim.position,fromWeapon=true,absorptionMagicka=sun.cost})
local returned=assert(findEvent('RequiemElementalStreamHit'))
assert(returned.target==victim and returned.data.fromWeapon and not returned.data.reflected and not returned.data.wardBroke)
owner.eventHandlers.RequiemElementalStreamHit(returned.data);near(total,185)
local function spell(id)
 local d={};for k,v in pairs(payload)do d[k]=v end
 d.attacker=shooter;d.hitId=id;d.fromWeapon=nil
 owner.eventHandlers.RequiemElementalStreamHit(d)
 local request=assert(findEvent('RequiemElementalStreamWardCheck')).data
 ward.eventHandlers.RequiemElementalStreamWardCheck(request)
end
queue={};startWard('ward',100);spell('sun-spell-ward');near(total,185)
assert(not findEvent('RequiemElementalStreamHit'))
queue={};startWard('ward',20);spell('sun-spell-break')
returned=assert(findEvent('RequiemElementalStreamHit'))
assert(returned.target==victim and returned.data.wardChecked and returned.data.wardBroke and not returned.data.fromWeapon)
owner.eventHandlers.RequiemElementalStreamHit(returned.data);near(total,235)
queue={};startWard('reflect',100);spell('sun-spell-mirror')
returned=assert(findEvent('RequiemElementalStreamHit'))
assert(returned.target==shooter and returned.data.reflected and returned.data.damage==50 and not returned.data.fromWeapon)
report('PASS Auriel victim: Sun MR/weakness/absorption/save receipts; typed weapon burst bypasses Ward/Mirror while genuine Sunburst projectile block/break/Mirror remain')
]=]))
setfenv(run,setmetatable({read=read},{__index=_G}));run()
