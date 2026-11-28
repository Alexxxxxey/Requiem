-- Hasedoki's real Ward provider and shared incoming-hit functions; no item-grant tests.
local report=print
local balance=require('scripts.Requiem.balance_config')
local staff=balance.staffTest.hasedoki
local cfg=balance.reflectChannel
local profiles=require('scripts.Requiem.ward_profiles')
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local snapshot=profiles.snapshot('hasedoki',100,true,true)
assert(snapshot.maxPower==400 and snapshot.physicalDR==80 and snapshot.upkeep==0)
assert(snapshot.refundFraction==0 and not snapshot.empowered)
assert(profiles.definition(staff.spellId)==staff.ward)
local held,paid,silenced,paused=true,0,true,false
local magicka={current=0,base=100,modifier=0}
local source={kind='staff',token='hasedoki-1',recordId=staff.recordId}
local states,stops={},{}
local fightingWrites,spellAnimations,magickaReads,costCalls=0,0,0,0
local self={controls={},ATTACK_TYPE={NoAttack=0}}
local I={RequiemStaffCasting={
 isActiveSource=function(s,id)return held and s.token==source.token and s.recordId==source.recordId and id==staff.spellId end,
 consumePaidTime=function()local value=paid;paid=0;return value end,
 onChannelStopped=function(s,reason)stops[#stops+1]={s,reason}end,
},RequiemChannelAnimation={start=function()spellAnimations=spellAnimations+1;return true end,
 stop=function()spellAnimations=spellAnimations+1 end}}
package.loaded['openmw.self']=self
package.loaded['openmw.interfaces']=I
package.loaded['openmw.animation']={removeVfx=function()end,cancel=function()end}
package.loaded['openmw.async']={callback=function(_,fn)return fn end}
package.loaded['openmw.input']={bindAction=function()end}
package.loaded['openmw.vfs']={fileExists=function()return false end}
local vector={normalize=function(s)return s end}
package.loaded['openmw.camera']={MODE={ThirdPerson=2},getMode=function()return 1 end,
 viewportToWorldVector=function()return vector end,getPosition=function()return vector end}
package.loaded['openmw.util']={vector2=function()return vector end}
package.loaded['openmw.ui']={showMessage=function()end}
package.loaded['openmw.types']={Actor={isDead=function()return false end,
 spells=function()return {remove=function()end}end,
 stats={dynamic={magicka=function()magickaReads=magickaReads+1;return magicka end}}},
 NPC={stats={skills={mysticism=function()return {modified=100,base=100}end}}},
 Player={CONTROL_SWITCH={Fighting=1},getControlSwitch=function()return true end,
 setControlSwitch=function()fightingWrites=fightingWrites+1 end}}
self.type=package.loaded['openmw.types'].Player
package.loaded['openmw.core']={isWorldPaused=function()return paused end,
 l10n=function()return function(key)return key end end,magic={effects={records={}}},
 sound={playSound3d=function()end},sendGlobalEvent=function(name,data)
  assert(name=='RequiemReflectChannelState');states[#states+1]=data
 end}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
package.loaded['scripts.Requiem.casting_status_rules']={blocksMagic=function()return false end,magicAttempt=function()return true end,blocksSpell=function()return silenced end}
package.loaded['scripts.Requiem.magic_cost_rules']={getChannelCost=function(_,base)costCalls=costCalls+1;return base end}
cfg.visuals={enabled=false,firstPersonHandSustain=false,thirdPersonHandSustain=false}
cfg.debugLogging=false
local owner=dofile('scripts/Requiem/reflect_channel_player.lua')
local api=owner.interface
local function start(s)return api.setExternalActive(true,'staff-paid','hasedoki',{castSource=s or source,empowered=true})end
local function stop(s)return api.setExternalActive(false,'release','hasedoki',{castSource=s or source})end
assert(not api.setExternalActive(true,'forged','hasedoki'))
assert(not start({kind='staff',token='wrong',recordId=staff.recordId}))
assert(not start(), 'Unpaid staff cannot start protection')
paid=.1;assert(start() and api.isActive())
assert(api.getProvider()=='hasedoki' and api.getPhysicalDamageReductionPercent()==80)
assert(states[#states].snapshot.maxPower==400 and states[#states].snapshot.refundFraction==0)
for n=1,60 do paid=.1;owner.engineHandlers.onFrame();owner.engineHandlers.onUpdate(1/60) end
assert(api.isActive() and magicka.current==0)
assert(magickaReads==0 and costCalls==0 and fightingWrites==0 and spellAnimations==0,
 'Staff must keep its pose/control switch and spend no Magicka even when silenced')
assert(not stop({kind='staff',token='old',recordId=staff.recordId}) and api.isActive())
held=false;owner.engineHandlers.onFrame()
assert(not api.isActive() and api.getPhysicalDamageReductionPercent()==0 and stops[#stops][2]=='staff-source-lost')
held=true;paid=.1;assert(start());paid=0
owner.engineHandlers.onUpdate(.11)
assert(not api.isActive() and stops[#stops][2]=='staff-payment-unavailable')
paid=.1;assert(start());assert(stop() and not states[#states].active)
paid=.1;assert(start());owner.engineHandlers.onLoad()
assert(not api.isActive() and stops[#stops][2]=='reset')
paid=.1;assert(start())
owner.eventHandlers.RequiemReflectWardBreak({lockoutSeconds=1.25})
assert(not api.isActive() and stops[#stops][2]=='ward-break' and not start())
owner.engineHandlers.onUpdate(1.25)
paid=.1;assert(start());assert(stop())
-- A delayed old staff stop cannot cancel a newer ordinary ward.
silenced=false;magicka.current=100
assert(api.setExternalActive(true,'channel-prepared','ward2'))
assert(api.isActive() and api.getProvider()=='ward2' and not stop())
owner.engineHandlers.onUpdate(.1);near(magicka.current,98)
api.setExternalActive(false,'release','ward2')
report('PASS: Hasedoki paid Ward at zero Magicka/under Silence, fixed 400WP/80DR, no perks/refund/empowerment, source loss/release/payment exhaustion/break/reset, ordinary Ward isolation')
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local src=read('scripts/Requiem/reflect_channel_global.lua')
local chunk=assert(src:match('(local function resetWardPower.-)\n%-%- OpenMW 0.51'))
local broke,refund=0,0
local env=setmetatable({state={active=true,snapshot=snapshot,player={sendEvent=function(_,name)
 if name=='RequiemReflectWardBreak' then broke=broke+1 elseif name=='RequiemWardMagickaRefund' then refund=refund+1 end
end}},wardPowerCurrent=0,wardRechargeDelay=0,wardCfg=cfg.wardPower,cfg={},
 providerProfile=function()return staff.ward end,providerName=function()return 'hasedoki' end,
 wardPowerRules={sourcePower=function(_,d)return d.power,{}end},
 number=function(v,f)return tonumber(v)or f or 0 end,wardMaxPower=function()return snapshot.maxPower end,
 publishWardPowerHud=function()end},{__index=_G})
local fn=assert(loadstring(chunk..'\nreturn {reset=resetWardPower,update=updateWardPower,hit=consumeWardPowerForSpell}'));setfenv(fn,env)
local power=fn();power.reset('start');power.update(1);near(env.wardPowerCurrent,400)
assert(power.hit('hostile',{power=300}));near(env.wardPowerCurrent,100)
power.update(.75);near(env.wardPowerCurrent,100)
power.update(.25);near(env.wardPowerCurrent,200)
assert(not power.hit('hostile',{power=201}) and broke==1 and refund==0 and not env.state.active)
local returned,cancelled=0,0
local target={}
local hitEnv=setmetatable({state={active=true,player=target},cfg=cfg,core=require('openmw.core'),reflectedSfp={},handledSfp={},handledSfpOrder={},
 recordId=function(v)return v end,sameObject=function(a,b)return a==b end,sfpProjectileKey=function(d)return d.projectile end,
 requiemDebugEnabled=function()return false end,consumeWardPowerForSpell=function()return true end,
 armSfpVetoToken=function()end,queuePlayerProtectionCheck=function()end,queueDamageCheck=function()end,
 I={MagExp={cancelSpell=function()cancelled=cancelled+1 end}},providerName=function()return 'hasedoki' end,
 emitReflected=function()returned=returned+1 end},{__index=_G})
local handler=assert(src:match('(local function handleSfpCollision%b().-)\nlocal function handleMagicHit'))
local onHit=assert(src:match('(local function isOnHitEnchantment%b().-)\nlocal function canReflect'))
fn=assert(loadstring(onHit..'\n'..handler..'\nreturn handleSfpCollision'));setfenv(fn,hitEnv)
fn()({actor=target,attacker={},spellId='hostile',projectile=1},'collision')
assert(cancelled==1 and returned==0,'Hasedoki blocks without reflecting')
report('PASS: existing GLOBAL WP charges to400, spends/recovers/breaks with no refund, SFP cancels hit without reflection')
-- LOAD only replaces the original ENCH with an inert self marker, no native shield/resist/Reflect payload.
local templates=setmetatable({},{__index=function(t,id)local v={id=id};rawset(t,id,v);return v end})
local content={spells={records={},TYPE={Spell=0}},magicEffects={records=templates},enchantments={records={},TYPE={CastOnUse=2}},RANGE={Self=0,Target=2}}
package.loaded['openmw.content']=content
dofile('scripts/Requiem/staff_test_content.lua').engineHandlers.onContentFilesLoaded()
local enchant=content.enchantments.records[staff.enchantmentId]
assert(enchant.type==2 and enchant.cost==staff.chargeCost and #enchant.effects==1)
assert(enchant.effects[1].id==staff.markerEffectId and enchant.effects[1].range==0)
local marker=templates[staff.markerEffectId]
assert(marker.onSelf and not marker.onTarget and marker.baseCost==0 and not marker.hasMagnitude)
assert(not marker.allowsEnchanting and marker.school=='mysticism')
local params=require('scripts.Requiem.staff_profiles').descriptionParams(staff)
assert(params.power==400 and params.protection==80)
report('PASS: original artifact inert Self ENCH and shared RU/EN power/protection parameters')
-- Couple the actual staff paid/start/update/cancel functions to the actual Ward
-- owner. One-frame GLOBAL replies exercise prefetch without restarting WP/pose.
local staffSrc=read('scripts/Requiem/staff_test_player.lua')
local cancelChunk=assert(staffSrc:match('(local function channelProvider.-)\nlocal function keyTime'))
local paidChunk=assert(staffSrc:match('(local function channelCurrent.-)\nlocal function beginRelease'))
local updateChunk=assert(staffSrc:match('(local function update%b().-)\nlocal function reset'))
local equippedChunk=assert(staffSrc:match('(local function sourceStillEquipped%b().-)\nlocal function allowed'))
local clock,queue,finalized=0,{},0
local item={recordId=staff.recordId};self.cell={id='cell'}
local senv=setmetatable({I=I,cfg=balance.staffTest,self=self,
 core={getSimulationTime=function()return clock end,isWorldPaused=function()return false end},
 animation={setSpeed=function()end,getCurrentTime=function()return .5 end,cancel=function()end},
 heldInput=function()return held end,allowed=function()return true end,equipped=function()return item end,
 promoteReady=function()end,registered=true,paymentSerial=0,
 ui={showMessage=function()end},L=function(key)return key end,
 paymentEvent=function(name,receipt)
  if name=='RequiemStaffTestPay' then queue[#queue+1]=receipt
  elseif name=='RequiemStaffTestFinalize' then finalized=finalized+1 end
 end},{__index=_G})
fn=assert(loadstring(equippedChunk..'\n'..cancelChunk..'\n'..paidChunk..'\n'..updateChunk..
 '\nreturn {request=requestPayment,paid=paid,update=update,cancel=cancel,current=channelCurrent,consume=consumePaidTime}'))
setfenv(fn,senv);local inputOwner=fn()
I.RequiemReflectChannel=api
I.RequiemStaffCasting={isActiveSource=inputOwner.current,consumePaidTime=inputOwner.consume,
 onChannelStopped=function(_,reason)inputOwner.cancel(reason)end}
for _,fps in ipairs({30,60,144})do
 held=true;queue={};finalized=0
 senv.state={phase='ready',weapon=item,profile=staff,cell=self.cell,release=.5}
 inputOwner.request(clock)
 for frame=1,fps do
  local ready=queue;queue={}
  for _,receipt in ipairs(ready) do
   inputOwner.paid({token=receipt.token,item=item,recordId=staff.recordId,ok=true})
  end
  clock=clock+1/fps
  owner.engineHandlers.onUpdate(1/fps)
  inputOwner.update(1/fps)
  assert(api.isActive() and api.getProvider()=='hasedoki' and senv.state,
      'Staff Ward flickered/stopped at '..fps..'FPS frame '..frame)
 end
 assert(finalized>=9 and finalized<=12,'Paid intervals drift from one second of maintained protection')
 held=false;inputOwner.cancel('release')
 assert(not api.isActive() and not senv.state and api.getPhysicalDamageReductionPercent()==0)
end
report('PASS: actual staff payment/prefetch/activation/update/cancel wired to Ward at30/60/144FPS; stable hold, release restores melee/protection off')
