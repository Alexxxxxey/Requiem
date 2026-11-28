-- Real player animation owner + shared arm lease, with concurrent engine lanes.
-- Native visual acceptance is separate from this lifecycle model.
local cfg=require('scripts.Requiem.balance_config').magicCasting.channelAnimation
local aside=assert(cfg.weaponAsideGroup)
local supportingGroups={[aside]=true,[cfg.freeRightAsideGroup]=true,[cfg.freeLeftAsideGroup]=true}
local function fixture()
 local f={live={},plays={},stance=1,right={weapon=true},paused=false}
 local actor={}
 local anim={BLEND_MASK={LeftArm=4,RightArm=8,UpperBody=14},
  BONE_GROUP={RightArm=4,LeftArm=3,Torso=2},PRIORITY={Block=8},
  hasGroup=function(_,g)return g:find('requiemcast',1,true)==1 end,
  getTextKeyTime=function(_,k)
   local key=k:match(': (.+)$')
   local channel=k:find('channel',1,true)
   return ({start=10,charge=10.65,ready=channel and 10.92 or 10.65,release=channel and 10.94 or 10.92,stop=11.6})[key] or -1
  end,
  getCurrentTime=function(_,g)return f.live[g] and f.live[g].time or -1 end,
  getSpeed=function(_,g)return f.live[g] and f.live[g].speed end,
  setSpeed=function(_,g,v)assert(f.live[g]);f.live[g].speed=v end,
  getCompletion=function(_,g)local s=f.live[g];return s and (s.time-s.first)/(s.stopAt-s.first) or 1 end,
  cancel=function(_,g)f.live[g]=nil end}
 local I={AnimationController={playBlendedAnimation=function(g,o)
  if f.failLeft and not supportingGroups[g] then o.skip=true;error('synthetic unavailable left arm')end
  assert(not f.live[g],'replayed a live group')
  local first=anim.getTextKeyTime(actor,g..': '..o.startKey)
  f.live[g]={first=first,time=first,speed=o.speed,options=o,stopAt=anim.getTextKeyTime(actor,g..': '..o.stopKey)}
  f.plays[#f.plays+1]=g
 end}}
 package.loaded['openmw.self']=actor
 package.loaded['openmw.animation']=anim
 package.loaded['openmw.interfaces']=I
 package.loaded['openmw.core']={isWorldPaused=function()return f.paused end}
 package.loaded['openmw.types']={Actor={STANCE={Weapon=1,Spell=2},EQUIPMENT_SLOT={CarriedRight=1,CarriedLeft=2},
  getStance=function()return f.stance end,
  getEquipment=function(_,slot)return slot==1 and f.right or slot==2 and f.left or nil end},
  Weapon={TYPE={},objectIsInstance=function(o)return o.weapon==true end,record=function()return {type=1}end}}
 package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
 package.loaded['scripts.Requiem.flight_animated_compat']={new=function()
  return {available=function()return false end,probe=function()end,stop=function()end,reset=function()end}
 end}
 package.loaded['scripts.Requiem.cast_animation']=nil
 local module=dofile('scripts/Requiem/channel_animation_player.lua')
 f.api=module.interface;f.handlers=module.engineHandlers
 function f.tick(dt)
  if not f.paused then for _,s in pairs(f.live)do s.time=math.min(s.stopAt,s.time+s.speed*dt)end end
  module.engineHandlers.onFrame(dt)
 end
 function f.advance(seconds)for _=1,math.floor(seconds/.01+.5)do f.tick(.01)end end
 return f
end
for _,duration in ipairs({.15,.35,.7,1.4})do
 local f=fixture();assert(f.api.start('reflect',duration))
 f.advance(duration)
 assert(f.api.getPhase()=='hold')
 assert(math.abs(f.live[f.api.getGroup()].time-10.92)<1e-5,'active channel froze before its full working pose')
end
-- Both normal and empowered channels pass the compact charge at nonzero
-- speed, then remain at the terminal pose throughout provider adoption.
for _,empowered in ipairs({false,true})do
 local f=fixture();f.stance=2;f.right=nil
 assert(f.api.start('reflect',.92,false,empowered and 'preparedEmpowered' or nil,'ward',
  {type='channel',animationProfile='reflect'}))
 f.advance(.65);local g=f.api.getGroup()
 assert(f.api.getPhase()=='windup' and f.live[g].speed>0,'channel paused at charge')
 f.advance(.27);assert(f.api.getPhase()=='hold' and math.abs(f.live[g].time-10.92)<1e-5)
 local plays=#f.plays
 assert(f.api.start('reflect',nil,true,empowered and 'channelEmpowered' or nil))
 f.advance(5);assert(#f.plays==plays and math.abs(f.live[g].time-10.92)<1e-5)
 f.api.stop('release',true);f.advance(2);assert(f.api.getPhase()=='none')
end
do
 local f=fixture();assert(f.api.start('reflect',nil,true))
 local pose=f.live[f.api.getGroup()]
 assert(pose.options.startKey=='ready' and pose.options.startPoint==0 and pose.time==10.92,
  'provider fallback must hold the exact terminal key, not a fractional windup')
 local group=f.api.getGroup();f.live[group]=nil
 f.advance(.2)
 assert(f.live[group] and f.live[group].options.startKey=='ready' and f.live[group].time==10.92,
  'watchdog restored a fractional preparation instead of the terminal key')
end
for _,family in ipairs({'default','boundWeapon','reflect','summon'})do
 local f=fixture();assert(f.api.start(family,.4))
 local left=f.api.getGroup();local held=assert(f.live[aside])
 assert(left:sub(-6)=='left1h' and f.live[left])
 assert(held.options.blendMask==8 and held.options.priority[4]==8 and held.options.priority[3]==nil)
 assert(f.live[left].options.blendMask==4 and f.live[left].options.priority[4]==nil)
 f.advance(.4);assert(f.api.getPhase()=='hold')
 f.advance(5);assert(f.live[aside]==held and held.speed==0 and held.time==10)
 -- Provider adoption and pause cannot restart or end the supporting pose.
 local n=#f.plays;assert(f.api.start(family,nil,true));assert(#f.plays==n)
 f.paused=true;f.tick(10);assert(f.live[aside]==held);f.paused=false
 f.api.stop('button-up',true);assert(f.api.getPhase()=='release' and f.live[aside]==held)
 f.advance(.3);assert(f.live[aside]==held,'weapon returned before left recovery')
 f.advance(1);assert(f.api.getPhase()=='none' and not f.live[aside])
 assert(f.right.weapon,'presentation changed equipment')
end
for _,exit in ipairs({'cancel','load','inactive','replace','failed-start'})do
 local f=fixture()
 if exit=='failed-start'then f.failLeft=true;assert(not f.api.start('default',.4))
 else
  assert(f.api.start('default',.4));f.advance(.4)
  if exit=='cancel'then f.api.stop('interrupted',false)
  elseif exit=='load'then f.handlers.onLoad()
  elseif exit=='inactive'then f.handlers.onInactive()
  else f.left={shield=true};assert(f.api.start('summon',.4))end
 end
 assert(not f.live[aside],'supporting arm leaked after '..exit)
end
for _,case in ipairs({'spell-stance','no-weapon','occupied-left'})do
 local f=fixture()
 if case=='spell-stance'then f.stance=2 elseif case=='no-weapon'then f.right=nil else f.left={shield=true}end
 assert(f.api.start('default',.4));assert(not f.live[aside],case)
 if case~='occupied-left' then assert(f.live[cfg.freeRightAsideGroup],case..' failed to lower the free right hand') end
end
do
 local f=fixture();local foreign={time=10,speed=0};f.live[aside]=foreign
 assert(not f.api.start('default',.4) and f.live[aside]==foreign and #f.plays==0)
 f.handlers.onLoad();assert(f.live[aside]==foreign,'load cancelled an unowned arm')
end
do
 local f=fixture();assert(f.api.start('default',.4))
 local foreign={time=10.2,speed=1};f.live[aside]=foreign
 f.api.stop('lost-right-owner',false)
 assert(f.live[aside]==foreign,'cleanup cancelled a foreign right arm')
end
-- Continuous Quick/prepared routes retain the supporting hand through release.
for _,stance in ipairs({1,2})do
 for _,mode in ipairs({'quick','preparedNormal'})do
  local f=fixture();f.stance=stance;f.right=nil
  assert(f.api.start('default',.4,false,mode,'probe',{animationProfile='default'}))
  assert(f.live[cfg.freeRightAsideGroup]);f.advance(.4)
  assert(f.api.getPhase()=='hold');f.advance(3);assert(f.api.getPhase()=='hold')
  assert(f.api.stop('release',true));f.advance(.1);assert(f.live[cfg.freeRightAsideGroup])
  f.advance(2);assert(not f.live[cfg.freeRightAsideGroup])
 end
end
for _,mode in ipairs({'preparedEmpowered','channelEmpowered'})do
 local f=fixture();f.stance=2
 if mode=='preparedEmpowered'then assert(f.api.start('default',.4,false,mode,'probe',{animationProfile='default'}))end
 assert(not f.live[cfg.freeRightAsideGroup] and not f.live[cfg.freeLeftAsideGroup] and not f.live[aside])
end
do
 local f=fixture();f.stance=2
 assert(f.api.start('bound',.4,false,'preparedNormal','bound',{animationProfile='bound',animationHand='right'}))
 assert(f.live[cfg.freeLeftAsideGroup] and not f.live[cfg.freeRightAsideGroup])
 f.api.stop('cancel',false);assert(not f.live[cfg.freeLeftAsideGroup])
end
print('PASS: Quick-left weapon aside across windup/hold/channel adoption/recovery; cancel/load/inactive/replacement/failure cleanup; equipment policy and foreign ownership')
