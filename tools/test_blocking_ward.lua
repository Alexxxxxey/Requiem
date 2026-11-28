-- Actual equipped-block PLAYER/GLOBAL Ward and all existing projectile routes.
-- Only the external OpenMW/SFP services and Guard-ready witness are mocked.
local file=assert(io.open('tools/test_targeted_projectile_defenses.lua'))
local fixture=assert(file:read('*a'):match('^(.-)\n%-%- Run the actual WardPower'));file:close()
assert(loadstring(fixture..'\n'..[=[
local profile=assert(balance.blockingWards.profiles.warlockBlock)
local wardProfiles=require('scripts.Requiem.ward_profiles')
local fixed=wardProfiles.snapshot('warlockBlock',100,true,true)
assert(fixed.maxPower==100 and fixed.upkeep==0 and fixed.physicalDR==0
 and fixed.refundFraction==0 and not fixed.empowered)
assert(wardProfiles.provider('warlockBlock')=='warlockBlock'
 and wardProfiles.reflectsProjectiles('warlockBlock'))
local ready,menu,stance=false,nil,1
local silenced=true
local now=0
local health={current=100,base=100,modifier=0}
local magicka={current=0,base=100,modifier=0}
local manaReads,costCalls,skillReads,controlWrites,channelAnimations,hitAnimations,nativeAdds=0,0,0,0,0,0,0
local ring={id='warlock-a',recordId=profile.recordId,count=1,parentContainer=defender,
 clothing=true,isValid=function(a)return a.valid~=false end}
local ring2={id='warlock-b',recordId=profile.recordId,count=1,parentContainer=defender,
 clothing=true,isValid=function(a)return a.valid~=false end}
local equipment={[11]=ring}
local records={[profile.recordId]={id=profile.recordId,type=8,enchant=profile.enchantmentId}}
Actor.EQUIPMENT_SLOT={CarriedRight=1,CarriedLeft=2,LeftRing=11,RightRing=12}
Actor.STANCE={Weapon=1,Spell=2}
Actor.getEquipment=function(_,slot)return slot and equipment[slot] or equipment end
Actor.getStance=function()return stance end
Actor.canMove=function()return true end
Actor.spells=function()return {remove=function(_,id)assert(id==balance.reflectChannel.guardSpellId)end}end
Actor.stats.dynamic.health=function(a)return a==defender and health or {current=100,base=100,modifier=0}end
Actor.stats.dynamic.magicka=function()manaReads=manaReads+1;return magicka end
Actor.activeEffects=function()return {getEffect=function()return nil end}end
local previousSpells=Actor.activeSpells
Actor.activeSpells=function(a)
 local spells=previousSpells(a)
 local add=getmetatable(spells).__index.add
 getmetatable(spells).__index.add=function(_,opts)nativeAdds=nativeAdds+1;return add(spells,opts)end
 return spells
end
types.Weapon={TYPE={},objectIsInstance=function()return false end}
types.Clothing={TYPE={Ring=8},objectIsInstance=function(o)return o and o.clothing==true end,
 record=function(o)return records[o.recordId]end}
types.Armor={TYPE={Shield=1},objectIsInstance=function(o)return o and o.armor==true end,
 record=function(o)return records[o.recordId]end}
types.NPC.stats={skills={mysticism=function()skillReads=skillReads+1;return {base=100,modified=100}end}}
types.Player.CONTROL_SWITCH={Fighting=1}
types.Player.getControlSwitch=function()return true end
types.Player.setControlSwitch=function()controlWrites=controlWrites+1 end
types.Item={itemData=function()error('blocking ring must not read/write item charge')end}
core.magic.ENCHANTMENT_TYPE.ConstantEffect=3
core.magic.enchantments.records[profile.enchantmentId]={type=3,charge=0,cost=0}
package.loaded['openmw.self']=defender
defender.object=defender;defender.controls={use=77};defender.ATTACK_TYPE={NoAttack=0}
package.loaded['openmw.animation']={removeVfx=function()end,cancel=function()hitAnimations=hitAnimations+1 end,
 hasGroup=function()hitAnimations=hitAnimations+1;return true end,
 PRIORITY={Hit=1},BLEND_MASK={All=1}}
package.loaded['openmw.async']={callback=function(_,fn)return fn end}
package.loaded['openmw.vfs']={fileExists=function()return false end}
package.loaded['openmw.camera']={MODE={ThirdPerson=2},getMode=function()return 1 end,
 viewportToWorldVector=function()return vec(0,1,0)end,getPosition=function()return vec(0,0,120)end}
package.loaded['openmw.util'].vector2=function()return {}end
local useHandler
package.loaded['openmw.input']={bindAction=function(name,fn)assert(name=='Use');useHandler=fn end,
 isMouseButtonPressed=function()error('Ward must read actual Guard, not the button')end}
I.RequiemGuard={isWardReady=function()return ready end}
I.UI={getMode=function()return menu end}
I.RequiemChannelAnimation={start=function()channelAnimations=channelAnimations+1;return true end,
 stop=function()channelAnimations=channelAnimations+1 end}
I.RequiemPerks={isActive=function()error('fixed artifact must not consult perks '..debug.traceback())end}
I.AnimationController={playBlendedAnimation=function()hitAnimations=hitAnimations+1 end}
package.loaded['scripts.Requiem.casting_status_rules']={blocksMagic=function()return false end,magicAttempt=function()return true end,blocksSpell=function()return silenced end}
package.loaded['scripts.Requiem.magic_cost_rules']={getChannelCost=function(_,base)costCalls=costCalls+1;return base end}
core.sound={playSound3d=function()end,playSoundFile3d=function()end}
core.getSimulationTime=function()return now end
package.loaded['openmw.world'].vfx={spawn=function()end,remove=function()end}
balance.reflectChannel.visuals={enabled=false,sustainAura=false,firstPersonAura=false}
balance.reflectChannel.debugLogging=false;balance.reflectChannel.testBootstrap.enabled=false
balance.reflectChannel.testBootstrap.autoIncomingProjectile=false
local sfpFilter
I.MagExp.addTargetFilter=function(fn)sfpFilter=fn end
local cancelled=0
I.MagExp.cancelSpell=function()cancelled=cancelled+1 end
local p,g
local hud,breaks,results,states={},{},{},{}
local previousSend=defender.sendEvent
defender.sendEvent=function(a,name,data)
 if name=='RequiemWardPowerHudState' then hud[#hud+1]=data
 elseif name=='RequiemReflectWardBreak' then breaks[#breaks+1]=data
 elseif name=='RequiemWardMagickaRefund' then error('fixed ring refunded Magicka')
 else previousSend(a,name,data)end
end
local function flush()
 local limit=0
 while #queue>0 or #breaks>0 do
  limit=limit+1;assert(limit<100,'one source must not create a message loop')
  if #queue>0 then
   local e=table.remove(queue,1)
   if e.name=='RequiemReflectChannelState' then states[#states+1]=e.data;g.eventHandlers[e.name](e.data)
   elseif e.name=='RequiemTargetedProjectileWardCheck' then g.eventHandlers[e.name](e.data)
   elseif e.name=='RequiemTargetedProjectileWardResult' then results[#results+1]=e.data;server.eventHandlers[e.name](e.data)
   else error('unexpected event '..e.name)end
  else p.eventHandlers.RequiemReflectWardBreak(table.remove(breaks,1))end
 end
end
g=dofile('scripts/Requiem/reflect_channel_global.lua')
p=dofile('scripts/Requiem/reflect_channel_player.lua');I.RequiemReflectChannel=p.interface
g.engineHandlers.onInit();p.engineHandlers.onInit();flush()
local resetAnimations=channelAnimations
local function power()return hud[#hud].current,hud[#hud].active,hud[#hud].provider end
local function frame()
 if defender.kind=='player' then
  defender.controls.use=77
  p.engineHandlers.onFrame()
 end
 flush()
end
local function step(dt)
 now=now+dt;p.engineHandlers.onUpdate(dt);frame();g.engineHandlers.onUpdate(dt);flush()
end
local function advance(seconds,fps)
 fps=fps or 60;for _=1,math.floor(seconds*fps+.5)do step(1/fps)end
end
local function stop()
 ready=false;frame();assert(not p.interface.isActive() and not select(2,power()))
end
local function start()
 ready=true;frame();assert(p.interface.isActive() and select(3,power())=='warlockBlock');near(power(),0)
end
assert(not p.interface.setExternalActive(true,'forged','warlockBlock'))
assert(not p.interface.setExternalActive(true,'forged','warlockBlock',{castSource={kind='staff'}}))
frame();assert(not p.interface.isActive(),'worn ring alone must not activate')
start();advance(1);near(power(),100)
assert(not p.interface.isRequested() and p.interface.getPhysicalDamageReductionPercent()==0)
assert(manaReads==0 and skillReads==0 and costCalls==0 and magicka.current==0)
assert(controlWrites==0 and channelAnimations==resetAnimations and hitAnimations==0)
assert(defender.controls.use==77 and useHandler(nil,true)==true,'ring replaced normal Guard input')
assert(nativeAdds==0 and noise==0 and xp==0)
-- SFP cancellation/veto/dedup and an actual outward unreflectable projectile.
core.magic.spells.records.hostile10={effects={effect('fire-small',10)}}
core.magic.spells.records.hostile101={effects={effect('fire-big',101)}}
local n=#launches
local hit={actor=defender,attacker=npc,spellId='hostile10',projectile={id='ring-sfp'}}
g.eventHandlers.MagExp_ProjectileCollision(hit);flush();near(power(),90)
assert(cancelled==1 and #launches==n+1 and sfpFilter(defender)==false and sfpFilter(defender)==true)
assert(launches[#launches].unreflectable and launches[#launches].userData.requiemReflected)
g.eventHandlers.MagExp_OnMagicHit(hit);flush();near(power(),90);assert(#launches==n+1)
-- Owned mental and elemental routes use exactly the same remaining pool.
local fear=balance.illusion.controls.requiem_illusion_fear_target
local count=#npc.events
local mental={hitId='ring-mental',sourceId='ring-mental',spellId='requiem_illusion_fear_target',
 target=defender,attacker=npc,power=fear.basePower,durationSeconds=fear.durationSeconds,wardPower=10}
g.eventHandlers.RequiemIllusionControlWardCheck(mental);flush();near(power(),80)
assert(#npc.events==count+1 and npc.events[#npc.events].data.reflected)
local stream={hitId='ring-stream',spellId='requiem_firesparks_segment',target=defender,attacker=npc,damage=10,resourceDamage=0}
count=#npc.events;g.eventHandlers.RequiemElementalStreamWardCheck(stream);flush();near(power(),70)
assert(#npc.events==count+1 and npc.events[#npc.events].data.reflected)
stream.hitId='ring-returned-stream';stream.reflected=true
count=#npc.events;g.eventHandlers.RequiemElementalStreamWardCheck(stream);flush();near(power(),60)
assert(#npc.events==count,'returned elemental projectile reflected again')
local function incoming(reflected)
 delivery.launch({actor=npc,spellId=banish,origin=vec(0,100,120),direction=vec(0,-1,0),reflected=reflected})
 local id='flight:'..#launches
 server.eventHandlers.MagExp_ProjectileCollision({projectileId=id,hitObject=defender,hitPos=defender.position})
 flush();return id,results[#results]
end
n=#launches;local id,result=incoming()
assert(result.decision=='REFLECT' and #launches==n+2);near(power(),40)
local payloadCount=#payloads
server.eventHandlers.MagExp_ProjectileCollision({projectileId='flight:'..#launches,hitObject=npc,hitPos=npc.position});flush()
assert(#payloads==payloadCount+1 and payloads[#payloads].target==npc and payloads[#payloads].opts.caster==defender)
server.eventHandlers.MagExp_ProjectileCollision({projectileId=id,hitObject=defender});flush();near(power(),40)
n=#launches;id,result=incoming(true)
assert(result.decision=='BLOCK' and #launches==n+1);near(power(),20)
advance(.5);near(power(),20);advance(.5);near(power(),45)
-- Weapon contacts still bypass the Ward, without charging its pool.
core.magic.enchantments.records.contact={type=core.magic.ENCHANTMENT_TYPE.CastOnStrike,effects={effect('fire-small',10)}}
g.eventHandlers.MagExp_ProjectileCollision({actor=defender,attacker=npc,spellId='contact',projectile={id='ring-contact'}})
flush();near(power(),45)
-- Magical break retains the physical Guard and never owns a hit/spell pose.
local oldHits,oldAnimations,oldWrites=hitAnimations,channelAnimations,controlWrites
n=cancelled;g.eventHandlers.MagExp_ProjectileCollision({actor=defender,attacker=npc,spellId='hostile101',projectile={id='ring-break'}})
flush();assert(not p.interface.isActive() and not select(2,power()) and ready)
assert(cancelled==n and hitAnimations==oldHits and channelAnimations==oldAnimations and controlWrites==oldWrites)
frame();assert(not p.interface.isActive(),'break lockout was skipped')
advance(1.3);assert(p.interface.isActive() and power()<10)
advance(1);near(power(),100)
-- Ordinary stale stops and direct forged block requests cannot revoke source.
assert(not p.interface.setExternalActive(false,'late-spell-stop','ward2') and p.interface.isActive())
local snapshot=states[#states]
local clone={};for k,v in pairs(snapshot)do clone[k]=v end
clone.snapshot={maxPower=99999,physicalDR=100,refundFraction=1,upkeep=-1}
stop();g.eventHandlers.RequiemReflectChannelState(clone);g.engineHandlers.onUpdate(1)
near(power(),100);assert(hud[#hud].maxPower==100,'GLOBAL trusted caller potency')
-- Stop this forged fixture packet before the real PLAYER restarts.
clone.active=false;clone.blockingSource=nil;g.eventHandlers.RequiemReflectChannelState(clone)
-- An unworn second instance/slot/enchantment cannot authenticate a start.
local originalSource=snapshot.blockingSource
for _,field in ipairs({'object','slot','enchantmentId','provider'})do
 local forged={};for k,v in pairs(originalSource)do forged[k]=v end
 if field=='object' then forged.object=ring2
 elseif field=='slot' then forged.slot=Actor.EQUIPMENT_SLOT.CarriedRight
 elseif field=='enchantmentId' then forged.enchantmentId='foreign'
 else forged.provider='ward2'end
 clone.active=true;clone.blockingSource=forged
 g.eventHandlers.RequiemReflectChannelState(clone);assert(not select(2,power()),'forged source accepted '..field)
end
-- Two equipped copies do not sum and source switching starts empty.
start();advance(1);equipment[12]=ring2;frame();near(power(),100)
equipment[11]=nil;frame();near(power(),0);advance(1);near(power(),100)
equipment[11]=ring;equipment[12]=nil;frame();near(power(),0);stop()
-- GLOBAL revalidates immediately even before the PLAYER observes unequip.
for _,route in ipairs({'sfp','owned','mental','targeted','update','pause','disabled','enchant'})do
 start();advance(1)
 if route=='pause' then paused=true
 elseif route=='disabled' then balance.reflectChannel.enabled=false
 elseif route=='enchant' then records[profile.recordId].enchant='foreign'
 else equipment[11]=nil end
 if route=='sfp' then
  n=#launches;g.eventHandlers.MagExp_ProjectileCollision({actor=defender,attacker=npc,spellId='hostile10',projectile={id='lost-sfp'}});flush();assert(#launches==n)
 elseif route=='owned' then
  count=#defender.events;g.eventHandlers.RequiemElementalStreamWardCheck({hitId='lost-owned',spellId='requiem_firesparks_segment',target=defender,attacker=npc,damage=10});flush();assert(#defender.events==count+1 and not defender.events[#defender.events].data.reflected)
 elseif route=='mental' then
  count=#defender.events;mental.hitId='lost-mental';mental.sourceId='lost-mental';g.eventHandlers.RequiemIllusionControlWardCheck(mental);flush();assert(#defender.events==count+1 and not defender.events[#defender.events].data.reflected)
 elseif route=='targeted' then
  local before=#payloads;id,result=incoming();assert(result.decision=='PASS' and #payloads==before+1)
 elseif route=='update' then g.engineHandlers.onUpdate(.1)
 else
  n=#launches;g.eventHandlers.MagExp_ProjectileCollision({actor=defender,attacker=npc,spellId='hostile10',projectile={id='lost-'..route}});flush();assert(#launches==n)
 end
 assert(not select(2,power()),'GLOBAL retained lost source at '..route)
 ready=false;frame();equipment[11]=ring;paused=false;balance.reflectChannel.enabled=true;records[profile.recordId].enchant=profile.enchantmentId
end
-- Menus, pause, death, stance, private ENCH mutation and inactivity all stop.
for _,reason in ipairs({'menu','pause','death','stance','enchant','disabled','inactive','load'})do
 start();advance(.4)
 if reason=='menu' then menu='Inventory'
 elseif reason=='pause' then paused=true
 elseif reason=='death' then defender.dead=true
 elseif reason=='stance' then stance=2
 elseif reason=='enchant' then records[profile.recordId].enchant='foreign'
 elseif reason=='disabled' then balance.blockingWards.enabled=false
 elseif reason=='inactive' then p.engineHandlers.onInactive()
 else p.engineHandlers.onLoad();g.engineHandlers.onLoad()end
 if reason~='inactive' and reason~='load' then frame()else flush()end
 assert(not p.interface.isActive() and not select(2,power()),'stop failed '..reason)
 ready=false;menu=nil;paused=false;defender.dead=false;stance=1;records[profile.recordId].enchant=profile.enchantmentId;balance.blockingWards.enabled=true
 frame()
end
-- GLOBAL load clears equipped protection independently, with no saved WP.
start();advance(1);g.engineHandlers.onLoad();assert(not select(2,power()));stop()
-- Explicit spell/provider priority; ring may resume only after its owner ends.
silenced=false;magicka.current=100;I.RequiemPerks.isActive=function()return false end
start();assert(p.interface.setExternalActive(true,'channel-prepared','ward2'))
flush();frame();assert(p.interface.isActive() and p.interface.getProvider()=='ward2')
p.eventHandlers.RequiemReflectWardBreak({provider='warlockBlock',blockingSource=originalSource,lockoutSeconds=1.25})
assert(p.interface.isActive() and p.interface.getWardBreakLockout()==0,'late block break cancelled explicit spell')
p.engineHandlers.onUpdate(.1);near(magicka.current,98)
assert(p.interface.setExternalActive(false,'release','ward2'));flush();frame()
assert(p.interface.getProvider()=='warlockBlock' and p.interface.isActive());stop()
-- Explicit paid artifacts also preempt the automatic source and own their stop.
local paidSource={kind='staff',token='paid-hasedoki',recordId=balance.staffTest.hasedoki.recordId}
local credit=.2
I.RequiemStaffCasting={isActiveSource=function(source,id)
 return source==paidSource and id==balance.staffTest.hasedoki.spellId
end,consumePaidTime=function()local value=credit;credit=0;return value end,onChannelStopped=function()end}
start();assert(p.interface.setExternalActive(true,'staff-paid','hasedoki',{castSource=paidSource}))
flush();frame();assert(p.interface.getProvider()=='hasedoki' and p.interface.isActive())
p.engineHandlers.onUpdate(.05);assert(p.interface.isActive())
assert(p.interface.setExternalActive(false,'release','hasedoki',{castSource=paidSource}));flush();frame()
assert(p.interface.getProvider()=='warlockBlock' and p.interface.isActive());stop()
-- Equipped current state remains stable across frame rates, without extra cost.
silenced=true
local readBaseline,costBaseline,skillBaseline,animationBaseline,writeBaseline=manaReads,costCalls,skillReads,channelAnimations,controlWrites
for _,fps in ipairs({30,60,144})do start();advance(1,fps);near(power(),100);stop()end
assert(manaReads==readBaseline and costCalls==costBaseline and skillReads==skillBaseline)
assert(channelAnimations==animationBaseline and controlWrites==writeBaseline)
assert(nativeAdds==2,'the returned hit and later unguarded PASS each add one native payload: '..tostring(nativeAdds))
-- Actual authored Spellbreaker uses the same local/GLOBAL pool, with its
-- exact shield source and stronger fixed200/200 profile; simultaneous ring
-- never sums with it. Keep ordinary Guard/charge/cost ownership untouched.
local spellbreaker=assert(balance.blockingWards.profiles.spellbreakerBlock)
assert(spellbreaker.sourceType=='shield'and spellbreaker.recordId=='spell_breaker_unique'
 and spellbreaker.enchantmentId=='requiem_shield_spellbreaker_en')
local spellSnapshot=wardProfiles.snapshot('spellbreakerBlock',100,true,true)
assert(spellSnapshot.maxPower==200 and spellSnapshot.upkeep==0 and spellSnapshot.physicalDR==0
 and spellSnapshot.refundFraction==0 and not spellSnapshot.empowered
 and spellbreaker.ward.chargePerSecond==200)
local shield={id='spellbreaker-real',recordId=spellbreaker.recordId,count=1,parentContainer=defender,
 armor=true,isValid=function(a)return a.valid~=false end}
records[spellbreaker.recordId]={id=spellbreaker.recordId,type=types.Armor.TYPE.Shield,
 enchant=spellbreaker.enchantmentId}
core.magic.enchantments.records[spellbreaker.enchantmentId]={type=3,cost=0,charge=0}
equipment[Actor.EQUIPMENT_SLOT.CarriedLeft]=shield
ready=true;frame()
assert(p.interface.getProvider()=='spellbreakerBlock');near(power(),0)
advance(1);near(power(),200)
local reflectedBefore=#launches
g.eventHandlers.MagExp_ProjectileCollision({actor=defender,attacker=npc,spellId='hostile10',
 projectile={id='spellbreaker-sfp'}});flush();near(power(),190)
assert(#launches==reflectedBefore+1 and launches[#launches].unreflectable)
assert(p.interface.getPhysicalDamageReductionPercent()==0 and defender.controls.use==77)
-- Immediate source removal retires protection before another physical frame.
equipment[Actor.EQUIPMENT_SLOT.CarriedLeft]=nil
reflectedBefore=#launches
g.eventHandlers.MagExp_ProjectileCollision({actor=defender,attacker=npc,spellId='hostile10',
 projectile={id='spellbreaker-unequipped'}});flush();assert(#launches==reflectedBefore)
frame();assert(p.interface.getProvider()=='warlockBlock');near(power(),0)
advance(1);near(power(),100);stop()
assert(manaReads==readBaseline and costCalls==costBaseline and skillReads==skillBaseline)
assert(channelAnimations==animationBaseline and controlWrites==writeBaseline)
-- Darksun's authored block provider reuses the same single pool. Its
-- native anti-vampire item script is preserved by the native record model.
local darksun=assert(balance.blockingWards.profiles.darksunBlock)
assert(darksun.sourceType=='shield'and darksun.recordId=='darksun_shield_unique'
 and darksun.enchantmentId=='requiem_shield_darksun_en')
local darkSnapshot=wardProfiles.snapshot('darksunBlock',100,true,true)
assert(darkSnapshot.maxPower==100 and darkSnapshot.upkeep==0 and darkSnapshot.physicalDR==0
 and darkSnapshot.refundFraction==0 and not darkSnapshot.empowered
 and darksun.ward.chargePerSecond==100)
local darkShield={id='darksun-real',recordId=darksun.recordId,count=1,parentContainer=defender,
 armor=true,isValid=function(a)return a.valid~=false end}
records[darksun.recordId]={id=darksun.recordId,type=types.Armor.TYPE.Shield,
 enchant=darksun.enchantmentId,mwscript='darksunScript'}
core.magic.enchantments.records[darksun.enchantmentId]={type=3,cost=0,charge=0}
equipment[Actor.EQUIPMENT_SLOT.CarriedLeft]=darkShield
ready=true;frame();assert(p.interface.getProvider()=='darksunBlock');near(power(),0)
advance(1);near(power(),100)
reflectedBefore=#launches
g.eventHandlers.MagExp_ProjectileCollision({actor=defender,attacker=npc,spellId='hostile10',
 projectile={id='darksun-sfp'}});flush();near(power(),90)
assert(#launches==reflectedBefore+1 and launches[#launches].unreflectable)
equipment[Actor.EQUIPMENT_SLOT.CarriedLeft]=nil
reflectedBefore=#launches
g.eventHandlers.MagExp_ProjectileCollision({actor=defender,attacker=npc,spellId='hostile10',
 projectile={id='darksun-unequipped'}});flush();assert(#launches==reflectedBefore)
frame();assert(p.interface.getProvider()=='warlockBlock');near(power(),0);stop()
assert(manaReads==readBaseline and costCalls==costBaseline and skillReads==skillBaseline)
assert(channelAnimations==animationBaseline and controlWrites==writeBaseline)
-- The exact museum alias and its registered tempered descendants use the same
-- native owner for Player/NPC/biped actors. Replacing an original with a museum
-- instance retires its old pool/receipts even though the provider stays equal.
assert(spellbreaker.recordIds[1]==spellbreaker.recordId
 and spellbreaker.recordIds[2]=='spell_breaker_unique_x')
local museumId=spellbreaker.recordIds[2]
records[museumId]={id=museumId,type=types.Armor.TYPE.Shield,enchant=spellbreaker.enchantmentId}
types.Creature.record=function()return {isBiped=true}end
defender.rotation=setmetatable({},{__mul=function(_,v)return v end})
local origins={}
package.loaded['scripts.Requiem.smithing_upgrade_cache']={originalRecordId=function(item)
 return origins[item.recordId] or item.recordId
end}
local function activateSource()
 ready=true;p.engineHandlers.onUpdate(0);frame()
 assert(p.interface.isActive() and p.interface.getProvider()=='spellbreakerBlock');near(power(),0)
end
local function stopSource()
 ready=false;p.engineHandlers.onUpdate(0);frame();assert(not p.interface.isActive())
end
for _,kind in ipairs({'player','npc','creature'})do
 defender.kind=kind;ready=false;g.engineHandlers.onLoad()
 p=dofile('scripts/Requiem/reflect_channel_player.lua');I.RequiemReflectChannel=p.interface
 p.engineHandlers.onInit();flush()
 local museum={id='museum-'..kind,recordId=museumId,count=1,parentContainer=defender,
  armor=true,isValid=function(a)return a.valid~=false end}
 equipment[Actor.EQUIPMENT_SLOT.CarriedLeft]=shield
 activateSource();advance(1);near(power(),200)
 local oldSource=assert(states[#states].blockingSource)
 assert(oldSource.object==shield and oldSource.recordId==spellbreaker.recordId)
 equipment[Actor.EQUIPMENT_SLOT.CarriedLeft]=museum
 p.engineHandlers.onUpdate(0);frame();near(power(),0)
 local currentSource=assert(states[#states].blockingSource)
 assert(currentSource.object==museum and currentSource.recordId==spellbreaker.recordId
  and currentSource.slot==Actor.EQUIPMENT_SLOT.CarriedLeft)
 advance(1);near(power(),200)
 p.eventHandlers.RequiemReflectWardBreak({provider='spellbreakerBlock',blockingSource=oldSource,lockoutSeconds=1.25})
 assert(p.interface.isActive() and p.interface.getWardBreakLockout()==0,'stale original break cancelled museum source')
 reflectedBefore=#launches
 g.eventHandlers.MagExp_ProjectileCollision({actor=defender,attacker=npc,spellId='hostile10',
  projectile={id='museum-spellbreaker-'..kind}});flush();near(power(),190)
 assert(#launches==reflectedBefore+1 and launches[#launches].unreflectable)
 equipment[Actor.EQUIPMENT_SLOT.CarriedLeft]=nil
 reflectedBefore=#launches
 g.eventHandlers.MagExp_ProjectileCollision({actor=defender,attacker=npc,spellId='hostile10',
  projectile={id='museum-removed-'..kind}});flush();assert(#launches==reflectedBefore)
 stopSource()
 -- Only a current registered museum origin authenticates a generated shield.
 local generatedId='Generated:museum-spellbreaker-'..kind
 records[generatedId]={id=generatedId,type=types.Armor.TYPE.Shield,enchant=spellbreaker.enchantmentId}
 museum.recordId=generatedId;equipment[Actor.EQUIPMENT_SLOT.CarriedLeft]=museum
 equipment[11]=nil
 ready=true;p.engineHandlers.onUpdate(0);frame();assert(not p.interface.isActive(),'unregistered borrowed ENCH accepted')
 origins[generatedId]=museumId;activateSource();advance(1);near(power(),200)
 records[generatedId].enchant='foreign';g.engineHandlers.onUpdate(0);flush()
 assert(not select(2,power()),'mutated museum temper source retained GLOBAL pool')
 stopSource();records[generatedId].enchant=spellbreaker.enchantmentId
 activateSource();advance(1);near(power(),200)
 p.engineHandlers.onLoad();g.engineHandlers.onLoad();flush()
 assert(not p.interface.isActive() and not select(2,power()),'current load restored museum Mirror pool')
 ready=false;equipment[Actor.EQUIPMENT_SLOT.CarriedLeft]=nil;equipment[11]=ring
end
defender.kind='player'
report('PASS: museum Spellbreaker Player/NPC/biped fixed200/200 shared Mirror, exact canonical source/instance/slot, original-to-museum empty reset, stale break isolation, immediate removal, authenticated temper origins, ENCH mutation and current-load cleanup')
report('PASS: authored Darksun100/100 exact scripted shield source, real local/GLOBAL return and immediate unequip; simultaneous Warlock never sums and no native Reflect/charge/Magicka/Guard control changes')
report('PASS: authored Spellbreaker200/200 exact shield source, real local/GLOBAL return and immediate unequip; simultaneous Warlock stays separate100 with no sum, native Reflect, charge, Magicka or Guard-control changes')
report('PASS: actual equipped-block PLAYER/GLOBAL provider: actual Guard witness, fixed 100WP/100WP per second start0, no Magicka/charge/skill/perks/XP/native Reflect, four projectile routes/dedup/return guard, contact bypass, ordinary Guard input/pose preserved, break lockout without stagger, exact native source revalidated on all hit paths/update, forged/duplicate/switch/source/menu/pause/death/stance/disable/inactive/load, explicit spell/staff priority and stale stop/break isolation, 30/60/144FPS')
]=]))()
