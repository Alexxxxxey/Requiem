-- Actual charged weapon input, PLAYER/GLOBAL Ward owners and projectile consumers.
-- Reuse only the native OpenMW/SFP fixture; no copied effect/payment arithmetic.
local file=assert(io.open('tools/test_targeted_projectile_defenses.lua'))
local fixture=assert(file:read('*a'):match('^(.-)\n%-%- Run the actual WardPower'));file:close()
assert(loadstring(fixture..'\n'..[=[
near=function(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b)..debug.traceback())end
local item=assert(balance.staffTest.chrysamere)
local wardProfiles=require('scripts.Requiem.ward_profiles')
assert(item.kind=='channel' and item.channelInterface=='RequiemReflectChannel'
 and item.channelProvider=='chrysamere' and item.prefetchPayment)
assert(item.chargePerSecond==30 and item.tickSeconds==.1 and item.chargeCost==3)
assert(item.healingPerSecond==5 and item.durationSeconds==nil and item.releaseInterface==nil)
local fixed=wardProfiles.snapshot('chrysamere',100,true,true)
assert(fixed.maxPower==100 and fixed.upkeep==0 and fixed.physicalDR==0
 and fixed.refundFraction==0 and not fixed.empowered)
assert(wardProfiles.reflectsProjectiles('chrysamere') and wardProfiles.reflectsProjectiles('reflect'))
assert(not wardProfiles.reflectsProjectiles('ward2') and not wardProfiles.reflectsProjectiles('hasedoki'))
local health={current=10,base=1000,modifier=0}
local magicka={current=0,base=1000,modifier=0}
local manaReads,controlWrites,poses,nativeAdds=0,0,0,0
local stance,weapon=1,nil
local clock,held,menu=0,false,nil
local group,animTime,speed,plays=nil,0,0,0
local keys={start=0,ready=.65,release=.67,stop=1.5}
defender.controls={use=77};defender.ATTACK_TYPE={NoAttack=0};defender.object=defender
cell.id='chrysamere-test-cell'
local original={id='chrysamere-instance',recordId=item.recordId,weapon=true,count=1,
 parentContainer=defender,isValid=function()return true end}
weapon=original
local weaponRecords={[item.recordId]={id=item.recordId,enchant=item.enchantmentId,type=2}}
types.Weapon={TYPE={LongBladeTwoHand=2,SpearTwoWide=6,MarksmanBow=9},objectIsInstance=function(o)return o and o.weapon==true end,
 record=function(o)return weaponRecords[o.recordId]end}
local origins={}
package.loaded['scripts.Requiem.smithing_upgrade_cache']={originalRecordId=function(o)return origins[o.recordId] or o.recordId end}
Actor.EQUIPMENT_SLOT={CarriedRight=1,CarriedLeft=2};Actor.STANCE={Weapon=1,Spell=2}
Actor.getEquipment=function(_,slot)if slot then return weapon end;return {[1]=weapon}end
Actor.getStance=function()return stance end
Actor.canMove=function()return true end
Actor.getSelectedSpell=function()return nil end
Actor.getSelectedEnchantedItem=function()return weapon end
Actor.spells=function()return {remove=function(_,id)assert(id==balance.reflectChannel.guardSpellId)end}end
Actor.stats.dynamic.health=function(a)return a==defender and health or {current=100,base=100,modifier=0}end
Actor.stats.dynamic.magicka=function()manaReads=manaReads+1;return magicka end
types.NPC.stats={skills={mysticism=function()return {modified=100,base=100}end}}
types.NPC.record=function()return {class='commoner'}end
Actor.activeEffects=function()return {getEffect=function()return nil end}end
types.Player.CONTROL_SWITCH={Fighting=1,Controls=2}
types.Player.getControlSwitch=function()return true end
types.Player.setControlSwitch=function()controlWrites=controlWrites+1 end
local apiContext='player'
local charges,chargeWrites={},0
charges[original]={charge=nil} -- Native nil means fully charged, not zero.
types.Item={itemData=function(object)
 local data=assert(charges[object],'unknown ItemData instance')
 return setmetatable({},{__index=function(_,key)
  assert(key=='enchantmentCharge');return data.charge
 end,__newindex=function(_,key,value)
  assert(apiContext=='global','inventory ItemData is read-only in PLAYER')
  assert(key=='enchantmentCharge');chargeWrites=chargeWrites+1;data.charge=value
 end})
end}
assert(not pcall(function()types.Item.itemData(original).enchantmentCharge=1 end))
package.loaded['openmw.self']=defender
local animation={BONE_GROUP={RightArm=1,LeftArm=2,Torso=3},PRIORITY={Block=1},BLEND_MASK={UpperBody=1},
 removeVfx=function()end,
 getTextKeyTime=function(_,key)return keys[key:match(': (.*)')] or -1 end,
 getCurrentTime=function(_,name)return name==group and animTime or -1 end,
 setSpeed=function(_,name,value)assert(name==group);speed=value end,
 cancel=function(_,name)if name==group then group=nil end end,
 isPlaying=function(_,name)return name==group end}
package.loaded['openmw.animation']=animation
package.loaded['openmw.vfs']={fileExists=function()return false end}
package.loaded['openmw.async']={callback=function(_,fn)return fn end}
local useHandler
package.loaded['openmw.input']={bindAction=function(key,fn)assert(key=='Use');useHandler=fn end,
 isMouseButtonPressed=function(button)assert(button==2);return held end,getBooleanActionValue=function()return false end}
local storage=package.loaded['openmw.storage'] or {};package.loaded['openmw.storage']=storage
storage.globalSection=storage.globalSection or function()
 return {get=function()return {}end,getCopy=function()return {}end}
end
storage.playerSection=function(name)
 assert(name=='OMWInputBindings');return {get=function()return nil end}
end
package.loaded['openmw.camera']={MODE={ThirdPerson=2},getMode=function()return 1 end,
 viewportToWorldVector=function()return vec(0,1,0)end,getPosition=function()return vec(0,0,120)end}
I.RequiemChannelAnimation={start=function()poses=poses+1;return true end,stop=function()end}
I.RequiemPerks={isActive=function()error('artifact must not read perks')end}
I.AnimationController={playBlendedAnimation=function(name,options)
 assert(name:find('requiemcastaimed',1,true)==1 and not group)
 assert(options.startKey=='start' and options.stopKey=='stop' and not options.autoDisable)
 group=name;animTime=keys.start;speed=options.speed;plays=plays+1
end}
I.UI={getMode=function()return menu end}
I.RequiemCastingController={getMode=function()return 'none' end}
package.loaded['scripts.Requiem.casting_status_rules']={blocksMagic=function()return false end,magicAttempt=function()return true end,blocksSpell=function()return true end} -- Silence does not block a charged weapon.
package.loaded['scripts.Requiem.magic_cost_rules']={getChannelCost=function()error('staff must not use spell upkeep')end}
balance.reflectChannel.visuals={enabled=false,sustainAura=false,firstPersonAura=false}
balance.reflectChannel.debugLogging=false;balance.reflectChannel.testBootstrap.enabled=false
balance.reflectChannel.testBootstrap.autoIncomingProjectile=false
package.loaded['openmw.world'].vfx={spawn=function()end,remove=function()end}
core.sound={playSound3d=function()end,playSoundFile3d=function()end}
core.getSimulationTime=function()return clock end
core.magic.ENCHANTMENT_TYPE.CastOnUse=2
core.magic.enchantments.records[item.enchantmentId]={type=2,cost=item.chargeCost,charge=item.maxCharge}
local originalActive=Actor.activeSpells
Actor.activeSpells=function(a)
 local spells=originalActive(a)
 if a~=defender then return spells end
 local add=getmetatable(spells).__index.add
 getmetatable(spells).__index.add=function(_,opts)
  nativeAdds=nativeAdds+1
  assert(opts.id~=item.spellId,'held artifact must not create a timed native payload')
  return add(spells,opts)
 end
 return spells
end
local p,g,staffInput,staffGlobal
local hud,breaks,results,paidReplies={},{},{},{}
local finalized,cancelledPayments=0,0
local oldSend=defender.sendEvent
defender.sendEvent=function(a,name,data)
 if name=='RequiemWardPowerHudState' then hud[#hud+1]=data
 elseif name=='RequiemReflectWardBreak' then breaks[#breaks+1]=data
 elseif name=='RequiemWardMagickaRefund' then error('item Ward refunded Magicka')
 elseif name=='RequiemStaffTestPaid' then
  paidReplies[#paidReplies+1]=data
  local previous=apiContext;apiContext='player';staffInput.eventHandlers[name](data);apiContext=previous
 else oldSend(a,name,data)end
end
local function flush(allowPay)
 local deferred={}
 local guard=0
 while #queue>0 or #breaks>0 do
  guard=guard+1;assert(guard<1000,'Ward/payment exchange loop')
  if #queue>0 then
   local e=table.remove(queue,1)
   if e.name=='RequiemReflectChannelState' then g.eventHandlers[e.name](e.data)
   elseif e.name=='RequiemTargetedProjectileWardCheck' then g.eventHandlers[e.name](e.data)
   elseif e.name=='RequiemTargetedProjectileWardResult' then
    results[#results+1]=e.data;server.eventHandlers[e.name](e.data)
   elseif e.name=='RequiemStaffTestPay' and allowPay==false then deferred[#deferred+1]=e
   elseif staffGlobal and staffGlobal.eventHandlers[e.name] then
    if e.name=='RequiemStaffTestFinalize' then finalized=finalized+1
    elseif e.name=='RequiemStaffTestCancel' then cancelledPayments=cancelledPayments+1 end
    assert(apiContext=='player');apiContext='global';staffGlobal.eventHandlers[e.name](e.data);apiContext='player'
   else error('unexpected event '..e.name)end
  else p.eventHandlers.RequiemReflectWardBreak(table.remove(breaks,1))end
 end
 for _,e in ipairs(deferred)do queue[#queue+1]=e end
end
g=dofile('scripts/Requiem/reflect_channel_global.lua')
p=dofile('scripts/Requiem/reflect_channel_player.lua');I.RequiemReflectChannel=p.interface
g.engineHandlers.onInit();p.engineHandlers.onInit();flush()
staffGlobal=dofile('scripts/Requiem/staff_test_global.lua')
staffInput=dofile('scripts/Requiem/staff_test_player.lua');I.RequiemStaffCasting=staffInput.interface
staffInput.eventHandlers.RequiemStaffTestRecord({records={}})
local charge=require('scripts.Requiem.staff_charge')
assert(charge.inspect(original).cost==3)
assert(p.interface.canRelease==nil and p.interface.applied==nil)
assert(p.engineHandlers.onSave==nil and g.engineHandlers.onSave==nil,'obsolete timed save owner remains')
local function power()return hud[#hud].current,hud[#hud].active,hud[#hud].provider end
local function frame()
 defender.controls.use=77;staffInput.engineHandlers.onFrame();p.engineHandlers.onFrame();flush(false)
end
local function step(dt,deliver)
 if deliver~=false then flush()end -- one frame of GLOBAL reply latency
 if not paused then
  clock=clock+dt;if group then animTime=math.min(keys.stop,animTime+speed*dt)end
 end
 p.engineHandlers.onUpdate(dt);staffInput.engineHandlers.onUpdate(dt);frame()
 g.engineHandlers.onUpdate(dt);flush(false)
end
local function advance(seconds,fps,deliver)
 fps=fps or 60
 for _=1,math.floor(seconds*fps+.5)do step(1/fps,deliver)end
end
local function press()held=false;frame();held=true;frame()end
local function stop()
 held=false;frame();flush();assert(not p.interface.isActive() and not select(2,power()))
 advance(2);assert(not group)
end
local function start()
 press();advance(.8);assert(p.interface.isActive() and select(3,power())=='chrysamere')
end
local function incoming(attacker,spell,reflected)
 delivery.launch({actor=attacker or npc,spellId=spell or banish,origin=vec(0,100,120),direction=vec(0,-1,0),reflected=reflected})
 local id='flight:'..#launches
 server.eventHandlers.MagExp_ProjectileCollision({projectileId=id,hitObject=defender,hitPos=defender.position})
 flush();return id,results[#results]
end
assert(not p.interface.setExternalActive(true,'forged','chrysamere'))
assert(not p.interface.setExternalActive(true,'forged','chrysamere',{castSource={kind='staff',token='fake',recordId=item.recordId}}))
press();advance(.5)
assert(not p.interface.isActive() and #queue==0 and charges[original].charge==nil and health.current==10)
advance(.2,60,false)
assert(not p.interface.isActive() and #queue==1 and queue[1].name=='RequiemStaffTestPay')
local initialRequest=queue[1]
flush();near(power(),0)
assert(p.interface.isActive() and charges[original].charge==1497 and nativeAdds==0)
assert(p.interface.getPhysicalDamageReductionPercent()==0 and useHandler(nil,true)==false)
local beforeMana,reads,writes,animations=magicka.current,manaReads,controlWrites,poses
local beforeHealth=health.current
advance(1)
near(power(),100);near(health.current,beforeHealth+5)
assert(magicka.current==beforeMana and manaReads==reads and controlWrites==writes and poses==animations)
assert(defender.controls.use==0,'held item did not retain common attack lock')
-- Replayed payment requests cannot consume charge or restart/heal the provider.
local beforeCharge,paidHealth=charges[original].charge,health.current
queue[#queue+1]=initialRequest;flush()
assert(charges[original].charge==beforeCharge and health.current==paidHealth)
assert(not paidReplies[#paidReplies].ok and paidReplies[#paidReplies].reason=='terminal')
-- The same reflection capability reaches all four existing hit consumers.
local cancelled=0
I.MagExp.cancelSpell=function()cancelled=cancelled+1 end
core.magic.spells.records.hostile10={effects={effect('fire-small',10)}}
local sfpBefore=#launches
local sfpHit={actor=defender,attacker=npc,spellId='hostile10',projectile={id='sfp-small'}}
g.eventHandlers.MagExp_ProjectileCollision(sfpHit);flush()
assert(cancelled==1 and #launches==sfpBefore+1);near(power(),90)
assert(launches[#launches].attacker==defender and launches[#launches].userData.requiemReflected
 and launches[#launches].unreflectable and launches[#launches].spellId=='hostile10')
g.eventHandlers.MagExp_OnMagicHit(sfpHit);flush();near(power(),90)
assert(cancelled==1 and #launches==sfpBefore+1)
local control={sourceId='chrys-mental',spellId='requiem_illusion_calm_target',
 target=defender,attacker=npc,power=10,durationSeconds=5,wardPower=10}
local eventCount=#npc.events
g.eventHandlers.RequiemIllusionControlWardCheck(control);flush();near(power(),80)
assert(#npc.events==eventCount+1 and npc.events[#npc.events].data.reflected)
g.eventHandlers.RequiemIllusionControlWardCheck(control);flush();near(power(),80)
local stream={hitId='chrys-stream',spellId='requiem_firesparks_segment',
 target=defender,attacker=npc,damage=10,resourceDamage=0}
eventCount=#npc.events
g.eventHandlers.RequiemElementalStreamWardCheck(stream);flush();near(power(),70)
assert(#npc.events==eventCount+1 and npc.events[#npc.events].data.reflected)
stream={hitId='chrys-returned-stream',spellId=stream.spellId,
 target=defender,attacker=npc,damage=10,resourceDamage=0,reflected=true}
eventCount=#npc.events
g.eventHandlers.RequiemElementalStreamWardCheck(stream);flush();near(power(),60)
assert(#npc.events==eventCount,'returned elemental hit reflected again')
local n=#launches;local id,result=incoming(npc)
assert(result.decision=='REFLECT' and #launches==n+2);near(power(),40)
local returned=launches[#launches]
assert(returned.attacker==defender and returned.userData.requiemTargetedReturn and returned.unreflectable)
local beforePayload=#payloads
server.eventHandlers.MagExp_ProjectileCollision({projectileId='flight:'..#launches,hitObject=npc,hitPos=npc.position})
flush();assert(#payloads==beforePayload+1 and payloads[#payloads].target==npc)
assert(payloads[#payloads].opts.caster==defender and payloads[#payloads].opts.ignoreReflect)
server.eventHandlers.MagExp_ProjectileCollision({projectileId=id,hitObject=defender});flush();near(power(),40)
n=#launches;id,result=incoming(npc,banish,true)
assert(result.decision=='BLOCK' and #launches==n+1);near(power(),20)
advance(.5);near(power(),20);advance(.5);near(power(),45)
-- Release removes healing and protection together and refunds unused credit.
local finalizedBefore=finalized
stop();local stoppedHealth=health.current;local stoppedCharge=charges[original].charge
advance(1);near(health.current,stoppedHealth);assert(charges[original].charge==stoppedCharge)
assert(stoppedCharge==1500-finalized*3 and finalized>finalizedBefore-1)
assert(p.interface.getPhysicalDamageReductionPercent()==0 and useHandler(nil,true)==true)
-- Stable paid holds at multiple frame rates use the same local owner/one pool.
for _,fps in ipairs({30,60,144})do
 start();local hp=health.current;local f=finalized
 advance(1,fps);near(health.current,hp+5)
 assert(power()>=99.5 and power()<=100,'HUD must reach100 within its existing0.5 publication threshold')
 assert(finalized-f>=9 and finalized-f<=11,'credit drift at '..fps..'FPS')
 stop()
end
-- Menu, unequip, cell loss, death and inactivity all stop both components.
for _,kind in ipairs({'menu','unequip','cell','death','inactive'})do
 start();local hp=health.current;local oldCell=defender.cell
 if kind=='menu' then menu='Inventory'
 elseif kind=='unequip' then weapon=nil
 elseif kind=='cell' then defender.cell={id='different'}
 elseif kind=='death' then defender.dead=true
 else staffInput.engineHandlers.onInactive();p.engineHandlers.onInactive()end
 frame();flush();assert(not p.interface.isActive())
 advance(.2);near(health.current,hp)
 menu=nil;weapon=original;defender.cell=oldCell;defender.dead=false
 held=false;frame();advance(2)
end
-- Save/load resets the same held route; it never refills/restarts/replays healing.
start();advance(.3)
local savedInput,savedGlobal=staffInput.engineHandlers.onSave(),staffGlobal.engineHandlers.onSave()
local savedHealth=health.current
staffInput.engineHandlers.onLoad(savedInput);staffGlobal.engineHandlers.onLoad(savedGlobal)
p.engineHandlers.onLoad();g.engineHandlers.onLoad();staffInput.eventHandlers.RequiemStaffTestRecord({records={}})
flush();assert(not p.interface.isActive() and not select(2,power()))
advance(1);near(health.current,savedHealth);assert(not p.interface.isActive())
held=false;frame();advance(2)
-- Cancel after the payment request was queued: actual GLOBAL debit is refunded.
charges[original].charge=nil
press();advance(.7,60,false);assert(#queue==1 and queue[1].name=='RequiemStaffTestPay')
local hp=health.current;local canceledBefore=cancelledPayments
menu='Inventory';frame();flush()
assert(charges[original].charge==nil and health.current==hp and cancelledPayments>canceledBefore)
menu=nil;held=false;frame();advance(2)
-- A real provider rejection after async debit refunds without opening a channel.
press();advance(.7,60,false);assert(#queue==1)
p.eventHandlers.RequiemReflectWardBreak({lockoutSeconds=1.25});flush()
assert(charges[original].charge==nil and not p.interface.isActive() and health.current==hp)
held=false;frame();advance(2)
-- Empty reserve stops before any unpaid time; no healing lingers after depletion.
charges[original].charge=3;hp=health.current
press();advance(1)
assert(charges[original].charge==0 and not p.interface.isActive())
assert(health.current>hp and health.current<=hp+.5)
local exhaustedHealth=health.current;advance(1);near(health.current,exhaustedHealth)
held=false;frame();advance(2)
charges[original].charge=2;press();advance(1)
assert(not group and not p.interface.isActive() and health.current==exhaustedHealth)
held=false;frame();advance(2)
-- Exact registered poison/temper identities retain held payment and healing.
for _,kind in ipairs({'poison','temper'})do
 local rid='registered-chrys-'..kind
 weapon={id=rid..'-instance',recordId=rid,weapon=true,count=1,parentContainer=defender,isValid=original.isValid}
 weaponRecords[rid]={id=rid,enchant=item.enchantmentId,type=2};origins[rid]=item.recordId
 charges[weapon]={charge=nil};hp=health.current
 assert(charge.inspect(weapon).cost==3)
 start();advance(.3);assert(charges[weapon].charge<1500 and health.current>hp)
 stop()
end
weapon={id='foreign-chrys-instance',recordId='foreign-chrys',weapon=true,count=1,
 parentContainer=defender,isValid=original.isValid}
weaponRecords[weapon.recordId]={id=weapon.recordId,enchant=item.enchantmentId,type=2};charges[weapon]={charge=nil}
local foreignWrites=chargeWrites;hp=health.current
assert(charge.inspect(weapon)==nil)
press();advance(1);held=false;frame();assert(not group and not p.interface.isActive() and #queue==0)
assert(chargeWrites==foreignWrites and health.current==hp and charges[weapon].charge==nil)
-- Breaking the common WP pool interrupts this paid source and healing at once.
weapon=original;charges[original].charge=nil;start();advance(1);near(power(),100)
core.magic.spells.records.hostile101={effects={effect('fire-big',101)}}
g.eventHandlers.MagExp_ProjectileCollision({actor=defender,attacker=npc,spellId='hostile101',projectile={id='chrys-break'}})
flush();assert(not p.interface.isActive() and not select(2,power()))
hp=health.current;advance(1);near(health.current,hp)
held=false;frame();advance(2)
-- Native pause cannot spend paid time/heal; the existing healing helper caps HP.
start();paused=true;hp=health.current;local pausedCharge=charges[original].charge
p.engineHandlers.onUpdate(10);g.engineHandlers.onUpdate(10);p.engineHandlers.onFrame();near(health.current,hp)
assert(charges[original].charge==pausedCharge);paused=false
health.current=999;advance(1);near(health.current,1000);stop()

-- The second paid Mirror provider is a genuine hybrid: logical contact cost10
-- and held packet cost3 share ItemData, with no Chrysamere healing/passive.
local mercy=assert(balance.staffTest.bitterMercy)
local contact=assert(balance.enchantingMvp.reviewedUniqueMelee.byKey.bitterMercy)
assert(mercy.hybridActivation and mercy.channelProvider=='bitterMercy' and not mercy.testGrantCount
 and mercy.healingPerSecond==nil and mercy.passiveFireResistance==nil and mercy.maxCharge==1500
 and mercy.chargePerSecond==30 and mercy.chargeCost==3 and mercy.tickSeconds==.1)
local fixedMercy=wardProfiles.snapshot(mercy.spellId,100,true,true)
assert(wardProfiles.provider(mercy.spellId)=='bitterMercy' and wardProfiles.reflectsProjectiles('bitterMercy'))
assert(fixedMercy.maxPower==100 and fixedMercy.upkeep==0 and fixedMercy.physicalDR==0
 and fixedMercy.refundFraction==0 and not fixedMercy.empowered)
core.magic.enchantments.records[mercy.enchantmentId]={id=mercy.enchantmentId,type=2,
 cost=3,charge=1500,isAutocalc=false,
 effects={{id=mercy.markerEffectId,range=core.magic.RANGE.Self,area=0,duration=0}}}
core.magic.enchantments.records[mercy.enchantmentId..'_payload']={id=mercy.enchantmentId..'_payload',type=2,
 cost=contact.cost,charge=contact.charge,isAutocalc=false,
 effects={{id='shockdamage',range=core.magic.RANGE.Touch,area=0,duration=1,magnitudeMin=30,magnitudeMax=30}}}
weaponRecords[mercy.recordId]={id=mercy.recordId,enchant=mercy.enchantmentId,type=6}
local originalMercy={id='mercy-instance',recordId=mercy.recordId,weapon=true,count=1,
 parentContainer=defender,isValid=original.isValid}
weapon=originalMercy;charges[weapon]={charge=nil};health.current=500
local function startMercy()
 press();advance(.8);assert(p.interface.isActive() and select(3,power())=='bitterMercy')
end
assert(charge.inspect(weapon).cost==3 and charge.inspect(weapon).enchantment.cost==10,
 'held Mirror packet inherited logical contact cost')
local contactRules=require('scripts.Requiem.bow_enchantments')
local _,logical,descriptor=contactRules.meleeSource(weapon)
near(contactRules.shotCost(logical,0,descriptor),10)
for _,fps in ipairs({30,60,144})do
 charges[weapon].charge=nil;local finalBefore=finalized
 startMercy();local manaBefore,readsBefore,hp=magicka.current,manaReads,health.current
 advance(1,fps)
 assert(power()>=99.5 and power()<=100 and p.interface.getPhysicalDamageReductionPercent()==0)
 near(health.current,hp);assert(magicka.current==manaBefore and manaReads==readsBefore)
 stop();near(charges[weapon].charge,1500-(finalized-finalBefore)*3)
end
charges[weapon].charge=nil;startMercy();advance(1);near(power(),100)
local n=#launches;local _,result=incoming(npc,banish)
assert(result.decision=='REFLECT' and #launches==n+2,'Mercy did not return a blocked projectile')
stop();local hp=health.current
for _,kind in ipairs({'menu','unequip','inactive'})do
 startMercy()
 if kind=='menu' then menu='Inventory'
 elseif kind=='unequip' then weapon=nil
 else staffInput.engineHandlers.onInactive();p.engineHandlers.onInactive()end
 frame();flush();assert(not p.interface.isActive());advance(.2);near(health.current,hp)
 menu=nil;weapon=originalMercy;held=false;frame();advance(2)
end
startMercy();advance(.3)
local savedInput,savedGlobal=staffInput.engineHandlers.onSave(),staffGlobal.engineHandlers.onSave()
staffInput.engineHandlers.onLoad(savedInput);staffGlobal.engineHandlers.onLoad(savedGlobal)
p.engineHandlers.onLoad();g.engineHandlers.onLoad();staffInput.eventHandlers.RequiemStaffTestRecord({records={}})
flush();local savedCharge=charges[weapon].charge
advance(1);assert(not p.interface.isActive() and charges[weapon].charge==savedCharge);near(health.current,hp)
held=false;frame();advance(2)
charges[weapon].charge=9;press();advance(1.5)
assert(not p.interface.isActive() and charges[weapon].charge==0);near(health.current,hp)
held=false;frame();advance(2)
for _,kind in ipairs({'poison','temper'})do
 local rid='registered-mercy-'..kind
 weapon={id=rid..'-instance',recordId=rid,weapon=true,count=1,parentContainer=defender,isValid=original.isValid}
 weaponRecords[rid]={id=rid,enchant=mercy.enchantmentId,type=6};origins[rid]=mercy.recordId
 charges[weapon]={charge=nil};startMercy();advance(.3);near(health.current,hp)
 assert(charges[weapon].charge<1500);stop()
end
weapon=originalMercy;charges[weapon].charge=nil;startMercy();advance(1)
g.eventHandlers.MagExp_ProjectileCollision({actor=defender,attacker=npc,spellId='hostile101',projectile={id='mercy-break'}})
flush();assert(not p.interface.isActive() and not select(2,power()))
held=false;frame();advance(2);near(health.current,hp)
assert(magicka.current==0 and xp==0 and commits==0 and refunds==0 and nativeAdds==0)
assert(I.RequiemReflectChannel==p.interface and I.RequiemStaffCasting==staffInput.interface)
report('PASS Chrysamere actual charged held input/GLOBAL/local Ward: 100WP/100s start0, 30charge/s prepaid only, 5HP/s/cap, noMP/XP/perks/native payload, four return/block consumers/dedup/loopguard, release/source/menu/death/inactive/break/empty stop both, current-load reset/cancel/refund/provider refusal, exact/poison/temper/foreign, stable30/60/144FPS and pause')
report('PASS Bitter Mercy actual hybrid held Mirror: logical contact10 versus held3, shared1500,100WP start0,30charge/s at30/60/144FPS, projectile reflection, noHP/MP/XP/scaling, release/menu/source/inactive/break/empty/current-load stop and registered poison/temper')
]=]))()
