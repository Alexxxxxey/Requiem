-- Real shared GLOBAL Ward owners: Player, concurrent NPCs and native bipeds.
-- Reuses actual target-projectile delivery and native consumers, without AI.
local file=assert(io.open('tools/test_targeted_projectile_defenses.lua'))
local fixture=assert(file:read('*a'):match('^(.-)\n%-%- Run the actual WardPower'));file:close()
assert(loadstring(fixture..'\n'..[=[
local wardProfiles=require('scripts.Requiem.ward_profiles')
local mirror=npc
local ward=bystander
local biped=actor('dremora','creature');biped.biped=true
local beast=actor('hound','creature')
local ringNpc=actor('ring-npc','npc')
local unprotected=actor('unprotected','npc')
local actors={defender,mirror,ward,biped,ringNpc,unprotected,beast}
local function rotate(facing)
 return setmetatable({},{__mul=function(_,v)return vec(v.x*facing.y+v.y*facing.x,-v.x*facing.x+v.y*facing.y,v.z)end})
end
for i,a in ipairs(actors)do
 a.position=vec(i*500,i*100,0);a.rotation=rotate(vec(i%2==0 and 1 or 0,i%2==0 and 0 or 1,0))
 a.equipment={};a.events={}
end
types.Creature.record=function(a)return {isBiped=a.biped==true}end
Actor.EQUIPMENT_SLOT={CarriedRight=1,CarriedLeft=2,LeftRing=11,RightRing=12}
Actor.STANCE={Weapon=1,Spell=2}
Actor.getEquipment=function(a,slot)return slot and a.equipment[slot] or a.equipment end
Actor.getStance=function()return 1 end
Actor.canMove=function()return true end
local hpReads,mpReads=0,0
Actor.stats.dynamic.health=function()hpReads=hpReads+1;return {current=100,base=100,modifier=0}end
Actor.stats.dynamic.magicka=function()mpReads=mpReads+1;error('GLOBAL Ward cannot read/write local Magicka')end
types.Weapon={TYPE={},objectIsInstance=function()return false end}
local block=balance.blockingWards.profiles.warlockBlock
local ring={id='npc-warlock-ring',recordId=block.recordId,count=1,parentContainer=ringNpc,
 clothing=true,isValid=function(o)return o.valid~=false end}
ringNpc.equipment[11]=ring
types.Clothing={TYPE={Ring=8},objectIsInstance=function(o)return o and o.clothing==true end,
 record=function(o)return o.recordId==block.recordId and {type=8,enchant=block.enchantmentId}end}
types.Armor={TYPE={Shield=1},objectIsInstance=function()return false end}
core.magic.ENCHANTMENT_TYPE.ConstantEffect=3
core.magic.enchantments.records[block.enchantmentId]={type=3,charge=0,cost=0}
balance.reflectChannel.debugLogging=false;balance.reflectChannel.testBootstrap.enabled=false
balance.reflectChannel.testBootstrap.autoIncomingProjectile=false
balance.reflectChannel.visuals={enabled=true,sustainAura=true,firstPersonAura=true,effectId='reflect'}
core.magic.effects.records.reflect={hitStatic='ward-aura',particle='ward-particle'}
types.Static.record=function(id)return id=='ward-aura' and {model='ward-aura.nif'}end
local vfx,removed={},{ }
package.loaded['openmw.world'].vfx={spawn=function(model,pos,opts)
 assert(model=='ward-aura.nif');vfx[opts.vfxId]={pos=pos};return true
end,remove=function(id)vfx[id]=nil;removed[id]=(removed[id]or 0)+1 end}
local sfpFilter,filters,cancels=nil,0,0
I.MagExp.addTargetFilter=function(fn)filters=filters+1;assert(filters==1,'one shared SFP filter only');sfpFilter=fn end
I.MagExp.cancelSpell=function()cancels=cancels+1 end
local hud,breaks,refunds={},{},{}
for _,a in ipairs(actors)do
 a.sendEvent=function(who,name,data)
  who.events[#who.events+1]={name=name,data=data}
  if name=='RequiemWardPowerHudState' then hud[who]=data
  elseif name=='RequiemReflectWardBreak' then breaks[who]=(breaks[who]or 0)+1
  elseif name=='RequiemWardMagickaRefund' then refunds[who]=(refunds[who]or 0)+data.amount end
 end
end
local sfpApi=I.MagExp;I.MagExp=nil -- SFP may initialize after this global owner.
local g=dofile('scripts/Requiem/reflect_channel_global.lua');g.engineHandlers.onInit()
local lastResult
local function flush()
 local limit=0
 while #queue>0 do
  limit=limit+1;assert(limit<100,'projectile exchange must finish')
  local e=table.remove(queue,1)
  if e.name=='RequiemTargetedProjectileWardCheck' then g.eventHandlers[e.name](e.data)
  elseif e.name=='RequiemTargetedProjectileWardResult' then lastResult=e.data;server.eventHandlers[e.name](e.data)
  else error('unexpected '..e.name)end
 end
end
local function state(a,provider,active,snapshot,source)
 g.eventHandlers.RequiemReflectChannelState({actor=a,player=a,active=active~=false,
  provider=provider,snapshot=snapshot or wardProfiles.snapshot(provider,0,false,false),blockingSource=source,
  origin=vec(-999,-999,-999),direction=vec(0,0,-1),thirdPerson=false})
end
local function power(a)return hud[a] and hud[a].current or 0 end
local function full(a,provider,snapshot,source)
 state(a,provider,false);state(a,provider,true,snapshot,source);g.engineHandlers.onUpdate(1);flush()
end
state(defender,'reflect');state(mirror,'reflect');state(ward,'ward2');state(biped,'reflect')
local ringSource=require('scripts.Requiem.blocking_ward_sources').find(ringNpc)
state(ringNpc,'warlockBlock',true,{maxPower=99999,refundFraction=1},ringSource)
g.engineHandlers.onUpdate(1);flush()
assert(filters==0,'unavailable SFP must not be registered')
I.MagExp=sfpApi;g.engineHandlers.onUpdate(0);g.engineHandlers.onUpdate(0)
assert(filters==1 and hud[ringNpc].maxPower==100)
near(power(defender),200);near(power(mirror),200);near(power(ward),60);near(power(biped),200);near(power(ringNpc),100)
local auraCount=0;for _ in pairs(vfx)do auraCount=auraCount+1 end
assert(auraCount==5,'each protected actor needs an independent shared-owner aura')
state(beast,'reflect');assert(not hud[beast],'quadruped received an active Ward')
g.eventHandlers.RequiemReflectChannelState({actor=mirror,player=ward,active=false,provider='reflect'})
assert(hud[mirror].active and hud[ward].active,'mismatched actor/player packet changed an owner')
core.magic.spells.records.hostile10={effects={effect('ward-small',10)}}
core.magic.spells.records.hostile40={effects={effect('ward-medium',40)}}
core.magic.spells.records.hostile61={effects={effect('ward-big',61)}}
core.magic.enchantments.records.contact={type=core.magic.ENCHANTMENT_TYPE.CastOnStrike,effects={effect('ward-small',10)}}
local serial=0
local function sfp(a,from,id,pid)
 serial=serial+1
 local packet={actor=a,attacker=from,spellId=id or 'hostile10',projectile={id=pid or 'sfp-'..serial}}
 local n=#launches;g.eventHandlers.MagExp_ProjectileCollision(packet);flush();return packet,#launches-n
end
local hit,n=sfp(mirror,defender,'hostile40')
assert(n==1 and cancels==1);near(power(mirror),160);near(power(defender),200);near(power(ward),60)
local outgoing=launches[#launches]
assert(outgoing.attacker==mirror and outgoing.unreflectable and outgoing.userData.requiemReflected)
near(outgoing.direction.x,1);near(outgoing.direction.y,0)
near(outgoing.startPos.x,mirror.position.x);near(outgoing.startPos.z,mirror.position.z+balance.reflectChannel.actorOriginHeight)
assert(sfpFilter(ward)==true and sfpFilter(mirror)==false and sfpFilter(mirror)==true,'SFP veto leaked between actors')
g.eventHandlers.MagExp_OnMagicHit(hit);near(power(mirror),160)
-- Same piercing projectile id may hit another actor once, without sharing WP.
hit,n=sfp(ward,defender,'hostile10',hit.projectile.id)
assert(n==0 and cancels==2 and sfpFilter(ward)==false);near(power(ward),50);near(power(mirror),160)
-- A returned SFP callback cannot reflect again on a different owner.
local returnedId=outgoing and 'flight:1'
local before=#launches
sfp(biped,mirror,'hostile40',returnedId)
assert(#launches==before);near(power(biped),160)
-- SFP versions with only the reflected magic-hit callback still allow a Ward
-- to block that returned payload once, without starting another return.
local magicReturn={actor=ward,attacker=mirror,spellId='hostile10',projectile={id='returned-magic-hit'},
 userData={requiemReflected=true}}
g.eventHandlers.MagExp_OnMagicHit(magicReturn);flush();near(power(ward),40)
assert(#launches==before and sfpFilter(ward)==false and sfpFilter(ward)==true)
g.eventHandlers.MagExp_OnMagicHit(magicReturn);flush();near(power(ward),40)
assert(sfpFilter(biped)==false and sfpFilter(ward)==true)
sfp(biped,mirror,'hostile40',returnedId)
assert(#launches==before);near(power(biped),160)
-- Existing owned elemental/mental hit consumers route to actual defender.
local function stream(a,from,id,reflected)
 g.eventHandlers.RequiemElementalStreamWardCheck({hitId=id,spellId='requiem_firesparks_segment',
  target=a,attacker=from,damage=10,resourceDamage=0,reflected=reflected});flush()
end
local animalEvents=#beast.events
stream(beast,defender,'unprotected-animal')
assert(#beast.events==animalEvents+1 and beast.events[#beast.events].data.wardChecked
 and beast.events[#beast.events].data.wardBroke==false and not hud[beast])
local count=#defender.events
stream(biped,defender,'actor-fire');near(power(biped),150);assert(#defender.events==count+1)
assert(defender.events[#defender.events].name=='RequiemElementalStreamHit' and defender.events[#defender.events].data.reflected)
stream(biped,defender,'actor-fire');near(power(biped),150)
stream(mirror,biped,'actor-fire');near(power(mirror),150);near(power(biped),150)
count=#biped.events;stream(mirror,biped,'actor-returned',true);near(power(mirror),140);assert(#biped.events==count)
local fear=balance.illusion.controls.requiem_illusion_fear_target
local mental={target=mirror,attacker=defender,hitId='npc-fear',sourceId='npc-fear',spellId='requiem_illusion_fear_target',
 power=fear.basePower,durationSeconds=fear.durationSeconds,wardPower=10}
count=#defender.events;g.eventHandlers.RequiemIllusionControlWardCheck(mental);flush();near(power(mirror),130)
assert(#defender.events==count+1 and defender.events[#defender.events].data.reflected)
-- Real outbound targeted return, authoritative native payload and Ward loop gate.
local function targeted(from,to,reflected)
 delivery.launch({actor=from,spellId=burden,origin=from.position+vec(0,0,105),direction=vec(0,1,0),reflected=reflected})
 local id='flight:'..#launches
 server.eventHandlers.MagExp_ProjectileCollision({projectileId=id,hitObject=to,hitPos=to.position});flush()
 return lastResult
end
before=#launches;local result=targeted(unprotected,mirror)
assert(result.decision=='REFLECT' and #launches==before+2);near(power(mirror),90)
outgoing=launches[#launches]
assert(outgoing.attacker==mirror and outgoing.userData.requiemTargetedReturn)
near(outgoing.startPos.x,mirror.position.x);near(outgoing.direction.x,1)
local payloadCount=#payloads
server.eventHandlers.MagExp_ProjectileCollision({projectileId='flight:'..#launches,hitObject=unprotected,hitPos=unprotected.position});flush()
assert(#payloads==payloadCount+1 and payloads[#payloads].target==unprotected and payloads[#payloads].opts.caster==mirror)
-- Player to NPC and NPC to player each meet that defender's distinct pool.
result=targeted(defender,mirror);assert(result.decision=='REFLECT');near(power(mirror),50);near(power(defender),200)
server.eventHandlers.MagExp_ProjectileCollision({projectileId='flight:'..#launches,hitObject=defender,hitPos=defender.position});flush()
assert(lastResult.decision=='BLOCK');near(power(defender),160);near(power(mirror),50)
result=targeted(mirror,defender);assert(result.decision=='REFLECT');near(power(defender),120)
server.eventHandlers.MagExp_ProjectileCollision({projectileId='flight:'..#launches,hitObject=mirror,hitPos=mirror.position});flush()
assert(lastResult.decision=='BLOCK');near(power(mirror),10)
-- Break of a single actor passes full spell, stops its aura, preserves others.
local remainingPlayer,remainingBiped=power(defender),power(biped)
local oldCancels=cancels;hit,n=sfp(ward,defender,'hostile61')
assert(n==0 and cancels==oldCancels and breaks[ward]==1 and not hud[ward].active)
near(power(defender),remainingPlayer);near(power(biped),remainingBiped)
assert(vfx['requiem_reflect_world_aura_051:'..ward.id]==nil and vfx['requiem_reflect_world_aura_051:'..mirror.id])
state(ward,'ward2');assert(not hud[ward].active,'queued heartbeat bypassed broken-owner lockout')
g.engineHandlers.onUpdate(balance.reflectChannel.wardPower.breakLockoutSeconds)
-- Per-actor refund is sent to the same local owner, never a GLOBAL stat write.
local improved=wardProfiles.snapshot('ward2',100,true,false)
full(ward,'ward2',improved);local oldRefund=refunds[ward]or 0
hit,n=sfp(ward,defender,'hostile40');near((refunds[ward]or 0)-oldRefund,10)
assert(not refunds[defender] and not refunds[ringNpc] and mpReads==0)
-- Fixed block source revalidates exact live NPC item before all hits.
local other=power(defender);ringNpc.equipment[11]=nil
hit,n=sfp(ringNpc,defender,'hostile10');assert(n==0 and not hud[ringNpc].active);near(power(defender),other)
-- Weapon contact bypass remains uniform for protected NPCs and bipeds.
full(mirror,'reflect');full(biped,'reflect')
for _,a in ipairs({defender,mirror,biped})do
 local old=power(a);hit,n=sfp(a,unprotected,'contact');assert(n==0);near(power(a),old)
end
-- Stop/inactive, death and invalid-object cleanup never clear another pool.
state(ward,'ward2',false);assert(not hud[ward].active and hud[mirror].active)
local old=power(biped);mirror.dead=true
hit,n=sfp(mirror,defender,'hostile10');assert(n==0 and not hud[mirror].active);near(power(biped),old)
mirror.dead=false;full(mirror,'reflect');mirror.valid=false;g.engineHandlers.onUpdate(.1)
assert(not hud[mirror].active and vfx['requiem_reflect_world_aura_051:'..mirror.id]==nil)
assert(hud[biped].active)
-- Global load discards every actor source/pool/VFX; pending hits cannot restore it.
g.engineHandlers.onLoad()
for _,a in ipairs({defender,mirror,ward,biped,ringNpc})do assert(not hud[a].active);near(power(a),0)end
assert(next(vfx)==nil and filters==1)
count=#biped.events;stream(biped,defender,'after-load');assert(#biped.events==count+1 and biped.events[#biped.events].data.wardChecked)
-- New explicit activation receives a fresh empty per-actor pool after load.
mirror.valid=true;state(mirror,'reflect');near(power(mirror),0);g.engineHandlers.onUpdate(1);near(power(mirror),200)
assert(not hud[defender].active and not hud[biped].active)
mirror.rotation=rotate(vec(-1,0,0));mirror.position=mirror.position+vec(100,200,0)
hit,n=sfp(mirror,defender,'hostile10');assert(n==1)
near(launches[#launches].direction.x,-1);near(launches[#launches].startPos.x,mirror.position.x)
-- Finished NPC owners retire rather than retaining one update closure per visit.
local aliveQueries={}
local originalDead=Actor.isDead
Actor.isDead=function(a)aliveQueries[a]=(aliveQueries[a]or 0)+1;return originalDead(a)end
local pauseQueries=0
core.isWorldPaused=function()pauseQueries=pauseQueries+1;return paused end
g.engineHandlers.onUpdate(0)
local activeUpdateQueries=pauseQueries
local retired={}
for i=1,12 do
 local a=actor('finished-ward-'..i,'npc');a.rotation=rotate(vec(0,1,0));a.equipment={}
 a.sendEvent=function(who,name,data)if name=='RequiemWardPowerHudState' then hud[who]=data end end
 retired[#retired+1]=a
 state(a,'ward2');state(a,'ward2',false);g.engineHandlers.onUpdate(0)
end
local previousQueries={};for _,a in ipairs(retired)do previousQueries[a]=aliveQueries[a]end
pauseQueries=0
g.engineHandlers.onUpdate(1)
assert(pauseQueries==activeUpdateQueries,'finished NPC owner closures still receive periodic updates')
for _,a in ipairs(retired)do
 assert(aliveQueries[a]==previousQueries[a],'finished actor owner still receives updates')
 assert(not vfx['requiem_reflect_world_aura_051:'..a.id])
end
state(retired[1],'ward2');near(power(retired[1]),0);g.engineHandlers.onUpdate(1);near(power(retired[1]),60)
-- Retirement releases runtime closures, while bounded incoming identities remain.
-- A blocked request never reached the victim's own seen cache, so GLOBAL must
-- retain it across owner retirement as well as across its public request routes.
local remembered=retired[2]
remembered.sendEvent=function(who,name,data)
 who.events[#who.events+1]={name=name,data=data}
 if name=='RequiemWardPowerHudState' then hud[who]=data end
end
local function retireRemembered()
 state(remembered,'reflect',false);g.engineHandlers.onUpdate(2)
end
full(remembered,'reflect');stream(remembered,defender,'blocked-before-retirement')
retireRemembered()
local incomingEvents,attackerEvents,returnLaunches=#remembered.events,#defender.events,#launches
stream(remembered,defender,'blocked-before-retirement')
assert(#remembered.events==incomingEvents and #defender.events==attackerEvents and #launches==returnLaunches)
full(remembered,'reflect')
local oldMental={target=remembered,attacker=defender,sourceId='mental-before-retirement',spellId='requiem_illusion_fear_target',
 power=10,durationSeconds=30,wardPower=10}
g.eventHandlers.RequiemIllusionControlWardCheck(oldMental);flush();retireRemembered()
incomingEvents,attackerEvents=#remembered.events,#defender.events
g.eventHandlers.RequiemElementalStreamWardCheck(oldMental);flush()
assert(#remembered.events==incomingEvents and #defender.events==attackerEvents,'cross-route retired mental hit replayed')
full(remembered,'reflect');local blockedResult=targeted(unprotected,remembered)
assert(blockedResult.decision=='REFLECT');retireRemembered()
incomingEvents,returnLaunches=#remembered.events,#launches
g.eventHandlers.RequiemTargetedProjectileWardCheck({target=remembered,attacker=unprotected,
 hitId='targeted:'..tostring(blockedResult.projectileId),projectileId=blockedResult.projectileId,spellId=burden});flush()
assert(#remembered.events==incomingEvents and #launches==returnLaunches and lastResult==blockedResult)
full(remembered,'reflect');local oldSfp=sfp(remembered,defender,'hostile10')
retireRemembered();full(remembered,'reflect')
local beforePower,beforeCancels=power(remembered),cancels;returnLaunches=#launches
g.eventHandlers.MagExp_ProjectileCollision(oldSfp);g.eventHandlers.MagExp_OnMagicHit(oldSfp);flush()
near(power(remembered),beforePower);assert(cancels==beforeCancels and #launches==returnLaunches)
assert(xp==0 and noise==0 and mpReads==0)
report('PASS: actual GLOBAL shared per-actor Ward owners: simultaneous Player/NPC/NPC/biped/fixed ring, one SFP filter, independent WP/recharge/break/refund/veto/VFX/dedup, actor-relative NPC returns, four real projectile routes and bidirectional targeted/native payloads, cross-actor return guard/contact bypass, exact NPC source, dead/inactive/invalid/load isolation; no AI, global MP/stat writes or XP')
]=]))()
