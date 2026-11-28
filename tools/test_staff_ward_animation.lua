-- Actual staff input + prepared timeline: Hasedoki reuses Healing's stance-corrected own pose.
local cfg=require('scripts.Requiem.balance_config').staffTest
local profile=cfg.hasedoki
assert(profile.animation==cfg.healing.animation and profile.animation.profile=='boundWeapon')
local now,held,menu=0,false,nil
local group,time,speed,plays=nil,0,0,0
local fingers,fingerTime,fingerLoops=nil,0,0
local self={cell={id='cell'},controls={},ATTACK_TYPE={NoAttack=0}}
self.object=self
local staff={recordId=profile.recordId,isValid=function()return true end}
local equipped=staff
local keys={start=0,charge=.65,ready=.92,release=.94,stop=1.6}
local queue,started,stopped,source={},0,0,nil
local script,paidSeconds
local animation={BONE_GROUP={LowerBody=1,Torso=2,LeftArm=3,RightArm=4},PRIORITY={Block=8,WeaponLowerBody=1},
 BLEND_MASK={UpperBody=14,LeftArm=4,RightArm=8},
 hasGroup=function()return true end,
 getTextKeyTime=function(_,key)
  if key:find('requiemcast_hold_',1,true)then return key:match(': (.*)')=='stop' and 402.4 or 400 end
  assert(key:find('requiemcastaimedchannelleft2w: ',1,true));return keys[key:match(': (.*)')] or -1
 end,
 getCurrentTime=function(_,g)return g==group and time or g==fingers and fingerTime or -1 end,
 getSpeed=function(_,g)return g==group and speed or g==fingers and 1 or nil end,
 getLoopCount=function(_,g)return g==fingers and fingerLoops or 0 end,
 getActiveGroup=function(_,lane)return lane==3 and (fingers or group) or nil end,
 setSpeed=function(_,g,v)assert(g==group,'must freeze/resume actual own group');speed=v end,
 cancel=function(_,g)if g==group then group=nil end;if g==fingers then fingers=nil end end,
 isPlaying=function(_,g)return g==group or g==fingers end}
local I={UI={getMode=function()return menu end},
 AnimationController={playBlendedAnimation=function(g,opts)
  if g:match('^requiemcast_hold_')then
   assert(not fingers and group and opts.blendMask==4 and opts.priority[1]==1 and opts.priority[3]==8 and not opts.priority[2])
   fingers=g;fingerTime=400;fingerLoops=opts.loops;return
  end
  assert(g=='requiemcastaimedchannelleft2w' and not group and opts.startKey=='start' and opts.stopKey=='stop')
  group=g;time=keys.start;speed=opts.speed;plays=plays+1
 end},RequiemReflectChannel={setExternalActive=function(value,reason,provider,options)
  assert(provider=='hasedoki' and options.castSource.kind=='staff')
  if value then
   source=options.castSource
   assert(script.interface.isActiveSource(source,profile.spellId))
   paidSeconds=script.interface.consumePaidTime(source);assert(paidSeconds>0)
   started=started+1
  else source=nil;stopped=stopped+1 end
  return true
 end}}
package.loaded['openmw.core']={getSimulationTime=function()return now end,isWorldPaused=function()return false end,
 l10n=function()return function(key)return key end end,sendGlobalEvent=function(name,data)
  if name=='RequiemStaffTestPay' then queue[#queue+1]=data end
 end}
package.loaded['openmw.self']=self
package.loaded['openmw.interfaces']=I
package.loaded['openmw.animation']=animation
package.loaded['openmw.ui']={showMessage=function()end}
package.loaded['openmw.storage']={playerSection=function()return {get=function()return nil end}end}
package.loaded['openmw.input']={getBooleanActionValue=function()return false end,isMouseButtonPressed=function()return held end}
package.loaded['openmw.types']={Actor={EQUIPMENT_SLOT={CarriedRight=1},STANCE={Weapon=1,Spell=2},
 getEquipment=function()return equipped end,getStance=function()return 1 end,
 isDead=function()return false end,canMove=function()return true end},
 Player={CONTROL_SWITCH={Controls=1,Fighting=2},getControlSwitch=function()return true end},
 Weapon={TYPE={BluntTwoWide=5},objectIsInstance=function()return true end,record=function()return {enchant=profile.enchantmentId,type=5}end}}
self.type=package.loaded['openmw.types'].Player
package.loaded['scripts.Requiem.staff_charge']={inspect=function()return {profile=profile}end,isStaff=function(o)return o==staff end}
script=dofile('scripts/Requiem/staff_test_player.lua')
local h=script.engineHandlers
script.eventHandlers.RequiemStaffTestRecord({records={hasedoki=staff.recordId}})
local function frame()self.controls.use=1;h.onFrame()end
local function advance(seconds)
 for _=1,math.floor(seconds/.01+.5)do
  local ready=queue;queue={}
  for _,r in ipairs(ready)do script.eventHandlers.RequiemStaffTestPaid({token=r.token,item=r.item,recordId=r.recordId,ok=true}) end
  now=now+.01
  if fingers then fingerTime=fingerTime+.01;if fingerTime>=402.4 then fingerTime=fingerTime-2.4;fingerLoops=fingerLoops-1 end end
  if group then time=math.min(keys.stop,time+speed*.01)end
  if source then
   if paidSeconds<=profile.tickSeconds then paidSeconds=paidSeconds+script.interface.consumePaidTime(source)end
   paidSeconds=paidSeconds-.01;assert(paidSeconds>=-1e-6)
  end
  h.onUpdate(.01);frame()
 end
end
local function press()held=false;frame();held=true;frame()end
press();advance(.2);held=false;frame()
assert(not group and started==0 and #queue==0,'early release must cancel preparation')
press();advance(.9)
assert(started==1 and source and speed==0 and group=='requiemcastaimedchannelleft2w')
local heldPose=time;local count=plays
advance(6)
assert(fingers and fingerLoops<2147483647 and time==heldPose and plays==count and source and started==1,'held Ward pose must not recover/replay/timeout')
held=false;frame()
assert(not fingers and not source and group=='requiemcastaimedchannelleft2w' and speed>0 and plays==count,'release must finish same owned state')
advance(2);assert(not group and stopped>=1 and self.controls.use==1)
-- Lost pose/menu/source and provider-first reset must cancel the actual requiemcastaimedchannelleft2w.
for _,reason in ipairs({'animation','menu','unequip','provider-reset'})do
 press();advance(.9);assert(source and group=='requiemcastaimedchannelleft2w')
 if reason=='animation' then group=nil;advance(.01)
 elseif reason=='menu' then menu='Inventory';frame();menu=nil
 elseif reason=='unequip' then equipped=nil;frame();equipped=staff
 else
  local old=source;source=nil
  script.interface.onChannelStopped(old,'reset')
  h.onLoad(h.onSave())
 end
 assert(not fingers and not group,'interruption left frozen own pose: '..reason)
 source=nil;held=false;frame();advance(2)
end
print('PASS: real Hasedoki/Healing shared requiemcastaimedchannelleft2w, early cancel, six-second maintained pose, ongoing paid ticks, same-state recovery, lost-pose/menu/source/reset cleanup')
