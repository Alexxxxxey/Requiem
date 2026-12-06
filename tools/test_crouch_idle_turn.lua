-- Exercise the actual presenter with finite animation clocks and native lanes.
local cfg=require('scripts.Requiem.balance_config').movement.crouchWalkAnimation
cfg.sourceTurn.enabled=false -- Retained crouch/old-recovery contracts; source turns have their own model.
local self={controls={movement=0,sideMovement=0,sneak=true,run=false},cell={id='floor'}}
local yaw,first,ground,swim,stance=0,false,true,false,0
self.rotation={getYaw=function()return yaw end}
local states,plays,handlers={},{},{}
local anim={PRIORITY={SwimIdle=3,Movement=5},BLEND_MASK={All=15},BONE_GROUP={LowerBody=1}}
local missing,veto
function anim.hasGroup(_,name)return name~=missing end
function anim.getTextKeyTime(_,key)
 local name,part=key:match('^(.-): (.+)$')
 if part=='start' or part=='loop start' then return 0 end
 if name:match('standingreversal') then return .58 end
 if name:match('crouchreversal') then return .72 end
 return name:match('^requiemcrouchturn') and .7 or 3.6
end
function anim.getCurrentTime(_,g)return states[g] and states[g].time or -1 end
function anim.isPlaying(_,g)return states[g]~=nil end
function anim.cancel(_,g)states[g]=nil end
function anim.setSpeed(_,g,v)if states[g]then states[g].speed=v end end
function anim.getActiveGroup()
 local group,priority=nil,-1
 for name,state in pairs(states)do
  if state.priority>priority then group,priority=name,state.priority end
 end
 return group
end
local controller={addPlayBlendedAnimationHandler=function(f)handlers[#handlers+1]=f end}
function controller.playBlendedAnimation(name,options)
 for _,handler in ipairs(handlers)do handler(name,options) end
 if name==veto then options.skip=true end
 if options.skip then return end
 local departing={idle=states.requiemcrouchidle~=nil,group=anim.getActiveGroup()}
 for group,state in pairs(states)do if state.priority==options.priority then states[group]=nil end end
 states[name]={time=0,speed=options.speed or 1,priority=options.priority,finite=options.loops==0}
 plays[#plays+1]={name=name,options=options,departing=departing}
end
package.loaded['openmw.animation']=anim
package.loaded['openmw.self']=self
package.loaded['openmw.interfaces']={AnimationController=controller}
package.loaded['openmw.camera']={MODE={FirstPerson=1},getMode=function()return first and 1 or 2 end}
package.loaded['openmw.types']={Actor={STANCE={Nothing=0,Weapon=1},getStance=function()return stance end,
 canMove=function()return true end,isOnGround=function()return ground end,isSwimming=function()return swim end,
 getCurrentSpeed=function()return 100 end}}
local outfit,carried,offHand
local types=package.loaded['openmw.types']
types.Weapon={TYPE={MarksmanBow=9,LongBladeOneHand=1},record=function(item)return item end,objectIsInstance=function(item)return item==carried end}
types.Armor={TYPE={Shield=1},objectIsInstance=function(item)return item==offHand end,
 record=function(item)return item end}
types.Actor.EQUIPMENT_SLOT={Skirt=8,CarriedRight=16,CarriedLeft=17}
types.Actor.getEquipment=function(_,slot)
 if slot==16 then return carried end
 if slot==17 then return offHand end
 assert(slot==8);return outfit
end
types.NPC={record=function()return {isMale=false}end}
local transfer=false
local presenter=require('scripts.Requiem.crouch_walk_animation').new(cfg,.05,nil,require('scripts.Requiem.dress_gait'),function() return transfer end)
local function native(name,priority)
 controller.playBlendedAnimation(name,{priority=priority,blendMask=15,startKey='start',stopKey='stop',loops=999})
end
local function step(rate,seconds)
 for _=1,math.floor(seconds*60+.5)do
  for name,state in pairs(states)do
   state.time=state.time+state.speed/60
   local stop=anim.getTextKeyTime(nil,name..': stop')
   if state.finite and state.time>=stop then states[name]=nil end
  end
  yaw=(yaw+math.rad(rate)/60)%(2*math.pi)
  presenter.update(false,1/60)
 end
end
local function count(name)
 local total=0
 for _,p in ipairs(plays)do if p.name==name then total=total+1 end end
 return total
end
-- OpenMW can already be playing the native gait without sending its start
-- through our callback. Change speed on that same lane without a new event.
self.controls.movement=1
states.sneakforward={time=.4,speed=1,priority=anim.PRIORITY.Movement}
step(0,.1)
assert(anim.getActiveGroup()=='requiemcrouchforward','missed native start stranded slow Sneak')
outfit={recordId='req_ahem_robert_wrap'}
local beforeChange=states.requiemcrouchforward.time
presenter.update(false,1/60)
assert(anim.getActiveGroup()=='requiemcrouchforwarddress')
local period=anim.getTextKeyTime(self,'requiemcrouchforward: loop stop')
assert(math.abs(plays[#plays].options.startPoint-beforeChange/period)<1e-5)
self.controls.run=true;step(0,.1)
assert(anim.getActiveGroup()=='requiemcrouchrunforward','missed native start stranded fast Sneak')
outfit=nil
presenter.stop();states={};plays={}
self.controls.movement=0;self.controls.run=false
native('idlesneak',2);step(0,2)
assert(anim.getActiveGroup()=='requiemcrouchidle' and count('requiemcrouchidle')==1)
step(80,.4);assert(anim.getActiveGroup()==cfg.turn.right)
assert(states[cfg.turn.right].finite and states.idlesneak)
local before=count(cfg.turn.right);step(80,.1)
assert(count(cfg.turn.right)==before,'turn restarted every update')
step(0,1);assert(anim.getActiveGroup()=='requiemcrouchidle')
before=count(cfg.turn.right);step(0,2);assert(count(cfg.turn.right)==before,'standing replayed a turn')
step(-90,.4);assert(anim.getActiveGroup()==cfg.turn.left)
step(0,1)
before=#plays
for _=1,30 do step(30,1/60);step(-30,1/60)end
assert(#plays==before,'small yaw jitter caused stepping')
step(100,.3);assert(states[cfg.turn.right])
first=true;presenter.update(false,1/60)
assert(not states[cfg.turn.right] and not states.requiemcrouchidle)
first=false;step(0,.1);assert(states.requiemcrouchidle)
step(-100,.3);assert(states[cfg.turn.left])
presenter.update(true);assert(not states[cfg.turn.left],'inventory froze a turn')
step(0,.2)
step(100,.3);self.cell={id='other'};step(0,.1)
assert(not states[cfg.turn.right],'turn crossed cell boundary')
step(100,.3);self.controls.movement=1;native('sneakforward',5);step(0,.1)
assert(anim.getActiveGroup()=='requiemcrouchforward' and not states[cfg.turn.right])
self.controls.movement=0;anim.cancel(nil,'requiemcrouchforward');native('idlesneak',2);step(0,.1)
assert(states.requiemcrouchidle)
stance=1;presenter.update(false,1/60);assert(not states.requiemcrouchidle)
stance=0;step(0,.1);ground=false;presenter.update(false,1/60);assert(not states.requiemcrouchidle)
ground=true;step(0,.1);swim=true;presenter.update(false,1/60);assert(not states.requiemcrouchidle)
swim=false;step(0,.1);presenter.stop();assert(not states.requiemcrouchidle)
-- Direct owned idle/gait blending keeps its outgoing pose until accepted.
local function transitionFixture()
 presenter.stop();states={};plays={};self.controls.sneak=true;self.controls.movement=0
 self.controls.sideMovement=0;self.controls.run=false;ground=true;swim=false;stance=0
 native('idlesneak',2);step(0,.1)
 assert(states.requiemcrouchidle)
end
-- Input can precede the engine's idle change. Keep the kneel visible until
-- the native request arrives, without replaying idle or holding a stale pose.
transitionFixture()
self.controls.sneak=false
step(0,1/60)
assert(anim.getActiveGroup()=='requiemcrouchidle')
native('idle',2)
assert(plays[#plays].departing.idle)
step(0,1/60)
assert(anim.getActiveGroup()=='idle' and count('idle')==1)
transitionFixture()
self.controls.sneak=false
step(0,1/60)
self.controls.sneak=true
step(0,1/60)
assert(count('requiemcrouchidle')==1 and states.requiemcrouchidle)
self.controls.sneak=false
step(0,2/60)
assert(not states.requiemcrouchidle,'missing standing idle stranded the kneel')
transitionFixture()
self.controls.sneak=false
self.controls.movement=1
step(0,1/60)
assert(not states.requiemcrouchidle,'waiting for standing idle delayed movement')
for _,running in ipairs({false,true})do
 for _,direction in ipairs({'forward','back','left','right'})do
 transitionFixture();self.controls.run=running
 self.controls.movement=direction=='forward'and 1 or direction=='back'and -1 or 0
 self.controls.sideMovement=direction=='right'and 1 or direction=='left'and -1 or 0
 native(direction=='back'and'sneakback'or'sneakforward',5);step(0,1/60)
 local suffix=direction..((direction=='left'or direction=='right')and'forward'or'')
 local group=(running and 'requiemcrouchrun'or'requiemcrouch')..suffix
 assert(anim.getActiveGroup()==group,'wrong slow/fast Sneak loop')
 assert(plays[#plays].departing.idle,'entry cancelled the kneeling pose before blending')
 assert(not states.requiemcrouchidle,'entry left owned idle behind')
 assert(math.abs(states[group].speed-100/(running and cfg.runVelocity[direction] or cfg.nativeVelocity[direction]))<1e-9,'gait clock does not use its own stride')
 local clock=states[group].time;step(0,.2);assert(states[group].time>clock)
 self.controls.movement,self.controls.sideMovement=0,0;step(0,1/60)
 assert(anim.getActiveGroup()=='requiemcrouchidle','stop exposed an intermediate native pose')
 assert(plays[#plays].departing.group==group,'stop cancelled its outgoing gait before blending')
 assert(not states[group]and plays[#plays].options.speed==1,'settling froze a gait or scaled idle')
 local total=count('requiemcrouchidle');step(0,.3);assert(count('requiemcrouchidle')==total,'settling restarted idle every frame')
 end
end
transitionFixture();veto='requiemcrouchrunforward';self.controls.run=true;self.controls.movement=1;native('sneakforward',5);step(0,1/60)
assert(anim.getActiveGroup()=='sneakforward'and not states.requiemcrouchidle,'veto retained the departing idle over movement');veto=nil
-- A half-turn chooses one finite recovery. Continuous full turns cannot
-- repeatedly rearm it, and a new action immediately owns its native lane.
local function begin(sneak)
 presenter.stop();states={};self.controls.sneak=sneak;self.controls.movement=0
 native(sneak and 'idlesneak' or 'idle',sneak and 2 or 0);step(0,.4)
end
local quick=cfg.fastTurn
begin(true);step(900,.2)
assert(anim.getActiveGroup()==quick.crouchRight)
assert(states[quick.crouchRight].finite and states[quick.crouchRight].priority==5)
step(0,1);assert(anim.getActiveGroup()=='requiemcrouchidle')
step(-900,.2);assert(anim.getActiveGroup()==quick.crouchLeft)
presenter.update(true);assert(not states[quick.crouchLeft])
begin(false);step(900,.2);assert(anim.getActiveGroup()==quick.standingRight)
native('turnright',5);assert(anim.getActiveGroup()==quick.standingRight,'native turn replaced the recovery')
step(0,1);assert(not states[quick.standingRight] and anim.getActiveGroup()=='idle')
step(-900,.2);assert(anim.getActiveGroup()==quick.standingLeft)
first=true;presenter.update(false,1/60);assert(not states[quick.standingLeft]);first=false
begin(false);before=count(quick.standingRight);step(900,.5);step(0,1)
assert(count(quick.standingRight)==before+1,'continuous spin replayed a half-turn')
step(900,.2);assert(states[quick.standingRight])
self.controls.movement=1;native('walkforward',5);step(0,.1)
assert(not states[quick.standingRight] and anim.getActiveGroup()=='walkforward')
begin(false);step(120,1.5);assert(not states[quick.standingRight],'slow 180-degree arc started the rapid clip')
begin(true);step(900,.2);self.cell={id='after-turn'};step(0,.1)
assert(not states[quick.crouchRight],'fast turn crossed cells')
begin(false);step(900,.2);stance=1;presenter.update(false,1/60)
assert(not states[quick.standingRight]);stance=0
begin(false);step(900,.2);self.controls.jump=true;native('jump',4);step(0,1/60)
assert(not states[quick.standingRight] and anim.getActiveGroup()=='jump');self.controls.jump=false
begin(true);step(900,.2);native('knockdown',9);step(0,1/60)
assert(not states[quick.crouchRight] and anim.getActiveGroup()=='knockdown')
missing=quick.standingRight
begin(false);step(900,.2)
assert(anim.getActiveGroup()=='idle','missing rapid asset lost native idle');missing=nil
handlers[#handlers+1]=function(name,options)
 if name==quick.standingRight then options.skip=true end
end
begin(false);step(900,.2)
assert(not states[quick.standingRight] and anim.getActiveGroup()=='idle','veto lost native idle')
-- Real drawn equipment adopts the same stance and foot clock. Native carriers
-- vary by grip and may ask for the legs alone (crossbow).
for _,grip in ipairs({'1h','2c','2w'}) do
 local suffix=grip=='1h' and 'sword' or 'armed'
 transitionFixture();carried={type=grip=='1h' and 1 or 2};stance=1;step(0,.1)
 assert(anim.getActiveGroup()==('requiemcrouchidle'..suffix))
 step(80,.4);assert(anim.getActiveGroup()==cfg.turn.right..suffix)
 step(0,1);assert(anim.getActiveGroup()==('requiemcrouchidle'..suffix))
 self.controls.sideMovement=-1
 controller.playBlendedAnimation('sneakleft'..grip,{priority=5,blendMask=1})
 step(0,.1);assert(anim.getActiveGroup()==('requiemcrouchleft'..suffix) and plays[#plays].options.blendMask==15)
 local clock=states['requiemcrouchleft'..suffix].time
 self.controls.run=true;presenter.update(false,1/60)
 assert(anim.getActiveGroup()==('requiemcrouchrunleft'..suffix))
 assert(math.abs(plays[#plays].options.startPoint-(clock/3.6+cfg.runPhaseOffset.left)%1)<1e-6)
 self.controls.run=false;self.controls.sideMovement=0;self.controls.movement=1
 native('sneakforward'..grip,5);step(0,.1)
 assert(anim.getActiveGroup()==('requiemcrouchforward'..suffix))
 outfit={recordId='req_ahem_robert_wrap'};step(0,.1)
 assert(anim.getActiveGroup()==('requiemcrouchforwarddress'..suffix))
 if grip=='1h' then
  offHand={type=types.Armor.TYPE.Shield};step(0,.1)
  assert(anim.getActiveGroup()=='requiemcrouchforwarddressarmedshield')
  offHand=nil;step(0,.1);assert(anim.getActiveGroup()==('requiemcrouchforwarddress'..suffix))
 end
 first=true;step(0,.1);assert(not states['requiemcrouchforwarddress'..suffix])
 first=false;native('sneakforward'..grip,5);step(0,.1)
 assert(states['requiemcrouchforwarddress'..suffix])
 swim=true;step(0,.1);assert(not states['requiemcrouchforwarddress'..suffix])
 swim=false;carried=nil;outfit=nil
 native('sneakforwardhh',5);step(0,.1);assert(anim.getActiveGroup()=='requiemcrouchforwardhh')
end
-- Raised fists follow the same slow and fast Sneak in every input direction.
for _,axes in ipairs({{1,0},{-1,0},{0,-1},{0,1},{1,-1},{1,1},{-1,-1},{-1,1}}) do
 transitionFixture();stance=1
 local f,s=axes[1],axes[2]
 local dir=f>0 and 'forward' or f<0 and 'back' or s>0 and 'right' or 'left'
 self.controls.movement,self.controls.sideMovement=f,s
 controller.playBlendedAnimation('sneak'..dir..'hh',{priority=5,blendMask=1})
 for _,run in ipairs({false,true,false}) do
  self.controls.run=run;step(0,.1)
  local gait=(run and 'requiemcrouchrun' or 'requiemcrouch')..dir..'hh'
  assert(states[gait] and plays[#plays].options.blendMask==15,gait)
 end
 self.controls.movement,self.controls.sideMovement=0,0
 native('idlesneak',2);step(0,.1)
 assert(anim.getActiveGroup()=='requiemcrouchidlehh','fist stop kept a moving Sneak gait')
end
-- Drawing during an established stride can evict the outgoing group before
-- the Lua update. The belt then hides the lower lane until native equip ends.
transitionFixture();self.controls.movement=1;native('sneakforward',5);step(0,.45)
local outgoingTime=states.requiemcrouchforward.time
assert(outgoingTime>.3)
states.requiemcrouchforward=nil
carried={type=1};stance=1;transfer=true
native('weapononehand',8);presenter.update(false,1/60)
assert(presenter.activeGait()=='requiemcrouchforwardsword')
assert(math.abs(plays[#plays].options.startPoint-outgoingTime/3.6)<1e-6,'equip restarted the supporting foot')
states.weapononehand=nil;native('rqcrouchbelt40',6)
local requests=count('requiemcrouchforwardsword')
step(0,.2)
assert(count('requiemcrouchforwardsword')==requests and states.requiemcrouchforwardsword.time>0)
self.controls.movement=0;self.controls.sideMovement=-1;step(0,.1)
assert(presenter.activeGait()=='requiemcrouchleftsword')
self.controls.movement=-1;self.controls.sideMovement=0;self.controls.run=true;step(0,.1)
assert(presenter.activeGait()=='requiemcrouchrunbacksword')
transfer=false;states.rqcrouchbelt40=nil;native('idlesneak',6);step(0,.1)
assert(presenter.activeGait()=='requiemcrouchrunbacksword','native equip end stopped the stride')
self.controls.movement=0;self.controls.run=false;step(0,.1)
assert(presenter.activeGait()=='requiemcrouchidlesword')
print('PASS Sneak draw retains an evicted foot phase, repeated belt updates, direction, Run and finish')
-- Turn to movement changes the engine's sideways carrier at the start of
-- unequip. With it disabled the native rightward carrier remains in place.
for _,carrier in ipairs({'forward','right','back'}) do
 transitionFixture();carried={type=1};stance=1;self.controls.sideMovement=1
 native('sneakright1h',5);step(0,.35)
 local saved=states.requiemcrouchrightsword.time
 transfer=true;stance=0;native('weapononehand',8);native('sneak'..carrier..'1h',5)
 presenter.update(false,1/60)
 local gait='requiemcrouchright'..(carrier=='right' and '' or carrier)
 assert(presenter.activeGait()==gait,carrier)
 assert(math.abs(plays[#plays].options.startPoint-saved/3.6)<1e-6,'stow lost the armed plant')
 states.weapononehand=nil;native('rqcrouchbelt30',6);step(0,.2)
 saved=states[gait].time
 native('sneak'..carrier,5);native('idlesneak',2);presenter.update(false,1/60)
 assert(presenter.activeGait()==gait,'background idlesneak changed the carrier at unequip end')
 assert(math.abs(plays[#plays].options.startPoint-saved/3.6)<1e-6,'stow release reset the leg clock')
 local resumed=count(gait)
 transfer=false;states.rqcrouchbelt30=nil
 presenter.update(false,1/60)
 assert(presenter.activeGait()==gait and count(gait)==resumed,'belt release restarted the gait')
end
print('PASS rightward Sneak stow uses native turn and retains phase across both handoffs')

transitionFixture();carried={type=types.Weapon.TYPE.MarksmanBow};stance=1;step(0,.1)
assert(anim.getActiveGroup()=='requiemcrouchidlebow')
self.controls.movement=1
native('sneakforwardbow',5);step(0,.1)
assert(anim.getActiveGroup()=='requiemcrouchforwardbow')
self.controls.run=true;step(0,.1)
assert(anim.getActiveGroup()=='requiemcrouchrunforwardbow')
print('PASS idle/gait transitions: outgoing pose retained, distinct speed-scaled Walk/Run loops, direct settle and veto recovery; idle turns: small crouch steps, rapid standing/crouch recoveries, no spin replay/jitter, native lane arbitration and action/pause/camera/cell cleanup')
