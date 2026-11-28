-- Actual shared cast-animation timeline: optional offhand policy and ordinary defaults.
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.magicCasting.channelAnimation
local originalReleaseSpeed=cfg.releaseSpeed
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local function fixture()
 local f={group=nil,time=0,speed=0,plays=0,cancels=0,options=nil,missing=nil,active={}}
 f.keys={start=100,ready=100.25,release=101.5,stop=102}
 f.rightKeys={start=12.25,release=12.6,stop=13.1}
 f.sourceKeys={requiemoffhandthrow=f.keys,eqcastr=f.keys,requiemcastweaponaside=f.rightKeys}
 local function sync()
  local active=f.group and f.active[f.group]
  if active then f.time,f.speed,f.stopAt=active.time,active.speed,active.stopAt end
 end
 local animation={BONE_GROUP={RightArm=4,LeftArm=3,Torso=2},
  BLEND_MASK={RightArm=8,LeftArm=4,UpperBody=14},PRIORITY={Block=8},
  hasGroup=function(_,group)return f.sourceKeys[group]~=nil and group~=f.missingGroup end,
  getTextKeyTime=function(_,key)
   local group,name=key:match('^(.-): (.*)$')
   local keys=f.sourceKeys[group]
   return keys and name~=f.missing and keys[name]or -1
  end,
  getCurrentTime=function(_,group)return f.active[group]and f.active[group].time or -1 end,
  getSpeed=function(_,group)return f.active[group]and f.active[group].speed or nil end,
  isPlaying=function(_,group)return f.active[group]~=nil end,
  getActiveGroup=function(_,bone)
   local chosen
   for group,active in pairs(f.active)do
    local options=active.options
    if math.floor(options.blendMask/2^(bone-1))%2==1 then
     local priority=type(options.priority)=='table'and options.priority[bone]or options.priority
     priority=priority or 0
     if not chosen or priority>chosen.priority or priority==chosen.priority and active.serial>chosen.serial then
      chosen={group=group,priority=priority,serial=active.serial}
     end
    end
   end
   return chosen and chosen.group or nil
  end,
  setSpeed=function(_,group,speed)
   assert(f.active[group]);f.active[group].speed=speed;sync()
  end,
  cancel=function(_,group)
   assert(f.active[group]);f.active[group]=nil;f.cancels=f.cancels+1
   if group==f.group then f.group=nil end
  end}
 local I={AnimationController={playBlendedAnimation=function(group,options)
  if f.skip then options.skip=true;return end
  if f.playThrows then error('synthetic play-hook failure')end
  assert(not f.active[group],'replayed the same live animation instead of resuming it')
  local keys=assert(f.sourceKeys[group]);local first,last=assert(keys[options.startKey]),assert(keys[options.stopKey])
  f.active[group]={time=first,speed=options.speed,stopAt=last,options=options,serial=f.plays+1}
  if group~='requiemcastweaponaside'then f.group=group end
  f.plays=f.plays+1;f.options=options
  sync()
 end}}
 package.loaded['openmw.animation']=animation
 package.loaded['openmw.interfaces']=I
 package.loaded['openmw.self']={}
 package.loaded['openmw.types']={Actor={}}
 local router=dofile('scripts/Requiem/cast_animation.lua')
 f.router=router;f.timeline=router.new(function()end);f.animation=animation;f.interfaces=I
 function f.tick(dt)
  for _,active in pairs(f.active)do active.time=math.min(active.stopAt,active.time+active.speed*dt)end
  sync()
  f.timeline.update(dt)
 end
 function f.advance(seconds)
  local remaining=seconds
  while remaining>1e-8 do local dt=math.min(.01,remaining);f.tick(dt);remaining=remaining-dt end
 end
 return f
end
local function offhandRoute()
 return {profile='offhand-test',mode='offhand-test',backend='native',
  group='requiemoffhandthrow',startKey='start',readyKey='ready',
  releaseKey='release',stopKey='stop',leftArmOnly=true,releaseSpeed=1,
  readyLeadSeconds=.1}
end
-- Deliberately differ from the shared release speed, so an ignored override fails.
cfg.releaseSpeed=2
for _,hold in ipairs({1,5,30})do
 local f=fixture();local timeline=f.timeline
 assert(timeline.start(offhandRoute(),.5,'offhand-test'))
 assert(f.options.blendMask==4 and f.options.priority[3]==8)
 assert(f.options.priority[4]==nil and f.options.priority[2]==nil,'offhand claimed right arm or torso')
 assert(f.options.autoDisable==false and f.options.loops==0)
 f.advance(.5);assert(timeline.phase()=='hold');near(f.time,f.keys.ready);near(f.speed,0)
 local frozen=f.time;f.advance(hold)
 assert(timeline.phase()=='hold'and f.plays==1 and f.cancels==0)
 near(f.time,frozen);near(f.speed,0)
 assert(timeline.resume()and timeline.phase()=='release')
 near(f.speed,1);near(f.time,frozen)
 f.advance(1.24);assert(timeline.phase()=='release');near(f.speed,1)
 f.advance(.02);assert(timeline.phase()=='recovery'and f.plays==1 and f.cancels==0)
 assert(not timeline.resume(),'one released timeline resumed twice')
 f.advance(.6);assert(timeline.phase()=='none'and f.plays==1 and f.cancels==1)
end

-- Only the throw may engine-clamp at READY and restart its own visual segment.
-- Unlike a timer freeze, the native stop key also handles an overshooting frame.
do
 local f=fixture();local route=offhandRoute();route.clampAtReady=true
 assert(f.timeline.start(route,.5,'clamped-offhand')and f.options.stopKey=='ready')
 f.tick(2);assert(f.timeline.phase()=='hold'and f.plays==1);near(f.time,f.keys.ready)
 f.advance(30);assert(f.timeline.phase()=='hold'and f.plays==1);near(f.time,f.keys.ready)
 assert(f.timeline.resume()and f.plays==2 and f.cancels==1)
 assert(f.options.startKey=='ready'and f.options.stopKey=='stop')
 near(f.time,f.keys.ready);near(f.speed,1)
 f.advance(1.26);assert(f.timeline.phase()=='recovery')
 f.advance(.6);assert(f.timeline.phase()=='none'and f.plays==2 and f.cancels==2)
end

-- An explicit READY is an authenticated timeline boundary, never a derived fallback.
for _,bad in ipairs({'missing','before-start','after-release'})do
 local f=fixture()
 if bad=='missing'then f.missing='ready'
 elseif bad=='before-start'then f.keys.ready=f.keys.start
 else f.keys.ready=f.keys.release end
 assert(not f.timeline.start(offhandRoute(),.5,'bad-offhand'),'invalid explicit READY: '..bad)
 assert(f.timeline.phase()=='none'and f.plays==0)
end
for _,phase in ipairs({'windup','hold','release'})do
 local f=fixture();assert(f.timeline.start(offhandRoute(),.5,'cancel'))
 if phase~='windup'then f.advance(.5)end
 if phase=='release'then assert(f.timeline.resume())end
 f.timeline.cancel();assert(f.timeline.phase()=='none'and not f.group)
 assert(not f.timeline.resume());f.advance(10);assert(f.plays==1)
end

-- The dedicated weapon-aside pose parks only the right arm. Its separate
-- group must survive the left windup, unlimited READY, restart and recovery.
for _,hold in ipairs({1,5,30})do
 local f=fixture();local lease=assert(f.router.holdRightArm())
 assert(lease.group==cfg.weaponAsideGroup and lease.group=='requiemcastweaponaside'and lease.owns())
 local right=assert(f.active[lease.group]);local options=right.options
 assert(options.startKey=='start' and options.stopKey=='stop')
 assert(options.blendMask==8 and options.priority[4]==8
  and options.priority[3]==nil and options.priority[2]==nil,'right hold claimed left arm or torso')
 assert(options.speed==0 and options.autoDisable==false and options.loops==0)
 near(right.time,f.rightKeys.start);near(right.speed,0)
 local route=offhandRoute();route.clampAtReady=true
 assert(f.timeline.start(route,.5,'concurrent-offhand'))
 assert(f.animation.getActiveGroup(nil,4)==lease.group and f.animation.getActiveGroup(nil,3)==route.group)
 assert(f.options.blendMask==4 and f.options.priority[4]==nil and f.options.priority[2]==nil)
 f.advance(.5);assert(f.timeline.phase()=='hold'and lease.owns())
 f.advance(hold)
 assert(f.timeline.phase()=='hold'and lease.owns()and f.active[lease.group]==right and f.plays==2)
 near(right.time,f.rightKeys.start);near(right.speed,0)
 assert(f.timeline.resume());f.advance(1.26)
 assert(f.timeline.phase()=='recovery'and lease.owns()and f.active[lease.group]==right)
 f.advance(.6);assert(f.timeline.phase()=='none'and lease.owns()and f.plays==3)
 near(right.time,f.rightKeys.start);near(right.speed,0)
 lease.cancel();assert(not lease.owns()and f.active[lease.group]==nil and f.cancels==3)
 lease.cancel();assert(f.cancels==3,'right lease cancelled twice')
end

-- Invalid source profiles and unavailable native presentation fail without a
-- claimed group; the helper must not throw through a controller's admission.
for _,failure in ipairs({'group','start','stop','skip','throw','getSpeed','controller'})do
 local f=fixture()
 if failure=='group'then f.missingGroup='requiemcastweaponaside'
 elseif failure=='start'or failure=='stop'then f.missing=failure
 elseif failure=='skip'then f.skip=true
 elseif failure=='throw'then f.playThrows=true
 elseif failure=='getSpeed'then f.animation.getSpeed=nil
 else f.interfaces.AnimationController=nil end
 assert(f.router.holdRightArm()==nil,'right hold accepted '..failure)
 assert(next(f.active)==nil and f.plays==0 and f.timeline.phase()=='none','failed right hold leaked an animation')
end

-- A foreign weapon-aside group is never adopted, even if its current values happen
-- to equal our desired frozen START. The later lease must have created its pose.
for _,speed in ipairs({0,1})do
 local f=fixture()
 local foreign={time=f.rightKeys.start,speed=speed,stopAt=f.rightKeys.stop,serial=1,
  options={blendMask=8,priority={[4]=8}}}
 f.active.requiemcastweaponaside=foreign
 assert(f.router.holdRightArm()==nil,'right hold adopted an already active weapon-aside group')
 assert(f.active.requiemcastweaponaside==foreign and f.plays==0 and f.cancels==0)
 near(foreign.time,f.rightKeys.start);near(foreign.speed,speed)
end

-- A later owner may resume/replace the same named group. Releasing our lease
-- must neither destroy that state nor cancel the concurrently owned left arm.
for _,lost in ipairs({'speed','time','group','replacement'})do
 local f=fixture();local lease=assert(f.router.holdRightArm())
 assert(f.timeline.start(offhandRoute(),.5,'foreign-right-owner'))
 local left=f.active.requiemoffhandthrow;local right=f.active[lease.group]
 if lost=='speed'then right.speed=1
 elseif lost=='time'then right.time=f.rightKeys.start+.1
 elseif lost=='group'then f.active[lease.group]=nil
 else
  f.active[lease.group]={time=f.rightKeys.release,speed=1,stopAt=f.rightKeys.stop,
   options=right.options,serial=right.serial+10}
 end
 local replacement=f.active[lease.group];local cancellations=f.cancels
 assert(not lease.owns(),'right lease retained ownership after '..lost)
 lease.cancel()
 assert(f.cancels==cancellations and f.active[lease.group]==replacement,'cancel destroyed foreign '..lost)
 assert(f.active.requiemoffhandthrow==left,'right lease cancelled the left arm')
 f.timeline.cancel()
end

-- Ordinary routes claim the selected arm; empowerment claims both.
for _,mode in ipairs({'preparedNormal','quick','preparedEmpowered'})do
 local f=fixture()
 local route=f.router.resolve({type='release',animationProfile='boundWeapon'},mode)
 assert(route.readyKey=='ready' and (route.leftArmOnly==(mode~='preparedEmpowered')))
 route.group='eqcastr'
 assert(f.timeline.start(route,.5,'ordinary'))
 assert(f.options.blendMask==(mode=='preparedEmpowered' and 12 or 4))
 f.advance(.5);assert(f.timeline.phase()=='hold');near(f.time,f.keys.ready)
 assert(f.timeline.resume());near(f.speed,2)
 f.tick(.01);near(f.speed,2)
 f.timeline.cancel()
end
cfg.releaseSpeed=originalReleaseSpeed
print('PASS: actual shared offhand timeline explicit READY/left-only/native-speed release; concurrent frozen RightArm leases, source failures and foreign-owner-safe cancellation; unchanged ordinary defaults')
