-- Actual owner; model native priority-vector replacement and lexical lane ties.
local cfg=require('scripts.Requiem.balance_config').magicCasting.channelAnimation
local live,plays,cancels={},0,0
local missing,skip=false,false
local function isHold(g)return g:match('^requiemcast_hold_')end
local keys={start=0,ready=.65,release=.92,stop=1.6}
local function key(g,k)return isHold(g) and (k=='stop' and 402.4 or 400) or keys[k]end
local function samePriority(a,b)for lane=1,4 do if (a[lane] or 0)~=(b[lane] or 0)then return false end end return true end
local function active(lane)
 local winner,best=nil,-1
 for g,s in pairs(live)do
  local bit=2^(lane-1)
  if math.floor(s.mask/bit)%2==1 then
   local p=s.priority[lane] or 0
   if p>best or p==best and g<winner then winner,best=g,p end
  end
 end
 return winner
end
local animation={BONE_GROUP={LowerBody=1,Torso=2,LeftArm=3,RightArm=4},
 PRIORITY={WeaponLowerBody=1,Block=8,Knockdown=9},BLEND_MASK={LeftArm=4,RightArm=8,UpperBody=14},
 hasGroup=function(_,g)return not(missing and isHold(g))end,
 getTextKeyTime=function(_,text)local g,k=text:match('^(.-): (.*)$');return key(g,k)or -1 end,
 getCurrentTime=function(_,g)return live[g]and live[g].time or -1 end,
 getSpeed=function(_,g)return live[g]and live[g].speed end,
 getLoopCount=function(_,g)return live[g]and live[g].loops end,
 getActiveGroup=function(_,lane)return active(lane)end,
 setSpeed=function(_,g,v)assert(live[g]);live[g].speed=v end,
 cancel=function(_,g)live[g]=nil;cancels=cancels+1 end}
local function play(g,o)
 if skip and isHold(g)then o.skip=true;return end
 for name,s in pairs(live)do if samePriority(s.priority,o.priority)then live[name]=nil end end
 live[g]={time=key(g,o.startKey),speed=o.speed,loops=o.loops,mask=o.blendMask,priority=o.priority}
 plays=plays+1
end
package.loaded['openmw.animation']=animation
package.loaded['openmw.self']={}
package.loaded['openmw.interfaces']={AnimationController={playBlendedAnimation=play}}
local owner=require('scripts.Requiem.cast_animation')
local timeline=owner.new(function()end)
local function route(variant,channel)
 local hand=variant=='both'and'both'or variant:match('^left')and'left'or'right'
 return {group='requiemcastaimed'..(channel and 'channel' or '')..variant,hands=hand,isChannel=channel,
 leftArmOnly=hand=='left',rightArmOnly=hand=='right',startKey='start',readyKey='ready',releaseKey='release',stopKey='stop'}
end
local function tick(dt)
 for g,s in pairs(live)do
  s.time=s.time+s.speed*dt
  if isHold(g)and s.time>=402.4 then s.time=400+(s.time-400)%2.4;s.loops=s.loops-1 end
 end
 timeline.update(dt)
end
for _,variant in ipairs({'left','left1h','left2c','left2w','leftcrossbow','right','both','rightweapon'})do
 for _,channel in ipairs({false,true})do
  local r=route(variant,channel);assert(timeline.start(r,.65,'spell'))
  local base=live[r.group];tick(.65)
  assert(timeline.phase()=='hold'and live[r.group]==base and base.speed==0)
  local hold=r.group:gsub('^requiemcast','requiemcast_hold_')
  do
   local s=assert(live[hold]);assert(s.mask==(variant=='both'and 12 or r.leftArmOnly and 4 or 8))
   assert(s.priority[1]==1 and not s.priority[2]and s.speed==1)
   assert(active(1)==nil and active(2)==nil)
   for _,lane in ipairs(variant=='both'and{3,4}or{r.leftArmOnly and 3 or 4})do assert(active(lane)==hold)end
   tick(7.2);assert(live[r.group]==base and base.time==.65 and live[hold]==s and s.loops<cfg.fingerIdle.loopCount)
  end
  local count=plays;assert(timeline.resume());assert(not live[hold]and live[r.group]==base and base.time==.65 and plays==count)
  tick(.3);assert(timeline.phase()=='recovery')
  if channel then
   base.speed=0;timeline.holdFingers();assert(live[hold])
   assert(timeline.suspend());assert(not live[hold]and not live[r.group]);assert(timeline.restoreHold());assert(live[hold])
  end
  timeline.cancel('reset');assert(not next(live))
 end
end
-- Failure is cosmetic: the original READY and its resumability survive.
for _,failure in ipairs({'missing','skip','knockdown'})do
 local r=route('left');missing=failure=='missing';skip=failure=='skip'
 if failure=='knockdown'then play('knockdown',{startKey='start',speed=0,loops=0,blendMask=4,priority={[3]=9}})end
 assert(timeline.start(r,.65));local base=live[r.group];tick(.65)
 assert(live[r.group]==base and not live.requiemcast_hold_aimedleft)
 assert(timeline.resume()and live[r.group]==base);timeline.cancel();live={};missing,skip=false,false
end
-- Lost main state cleans the loop. A foreign replacement is never cancelled.
local r=route('both');assert(timeline.start(r,.65));tick(.65);live[r.group]=nil;tick(.01)
assert(not next(live)and timeline.phase()=='none')
assert(timeline.start(r,.65));tick(.65)
local h='requiemcast_hold_aimedboth';live[h].speed=2
local foreign=live[h];timeline.cancel();assert(live[h]==foreign);live={}
-- An already-running foreign cosmetic group is not acquired or overwritten.
live[h]={time=401,speed=1,loops=5,mask=12,priority={[1]=1,[3]=8,[4]=8}}
foreign=live[h];assert(not owner.holdFingers(r));assert(live[h]==foreign)
print('PASS: finger loops preserve native cast state, arm-only priority/masks, all hands, channel/Flight, release/cancel, failed layer and foreign ownership')
-- Actual player presentation owner: timed concentration, adoption and reset.
local report=print
live={}
package.loaded['openmw.core']={isWorldPaused=function()return false end,sendGlobalEvent=function()end}
package.loaded['openmw.camera']={MODE={FirstPerson=1},getMode=function()return 1 end}
package.loaded['openmw.storage']={playerSection=function()return {get=function()return nil end}end}
package.loaded['openmw.types']={}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
animation.getCompletion=function(_,g)
 local s=live[g];if s then return s.time/1.6 end
end
local player=dofile('scripts/Requiem/channel_animation_player.lua');local api=player.interface
local function frame(dt)tick(dt);player.engineHandlers.onFrame(dt)end
for _,reason in ipairs({'release','load','inactive','cancel'})do
 assert(api.start('reflect',.5));local g=api.getGroup();local base=assert(live[g])
 for _=1,50 do frame(.01)end
 local h=g:gsub('^requiemcast','requiemcast_hold_')
 assert(api.getPhase()=='hold'and live[g]==base and live[h])
 local frozen=base.time
 for _=1,700 do frame(.01)end
 assert(live[g]==base and base.time==frozen and live[h].loops<cfg.fingerIdle.loopCount)
 if reason=='release'then api.stop(reason,true);assert(not live[h]);api.stop('cleanup',false)
 elseif reason=='load'then player.engineHandlers.onLoad()
 elseif reason=='inactive'then player.engineHandlers.onInactive()
 else api.stop(reason,false)end
 assert(not next(live),'actual player left a finger loop after '..reason)
end
assert(api.start('reflect',nil,true))
local g=api.getGroup();local h=g:gsub('^requiemcast','requiemcast_hold_')
assert(api.getPhase()=='hold'and live[h]);player.engineHandlers.onLoad();assert(not next(live))
report('PASS: actual player active channel, seven-second loop, release/load/inactive/cancel cleanup and prepared adoption')
