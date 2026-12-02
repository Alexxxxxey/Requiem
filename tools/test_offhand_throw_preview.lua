-- Actual selected-item PLAYER/GLOBAL/LOAD owners; contact combat has its own test.
local balance=require('scripts.Requiem.balance_config')
local cfg=assert(balance.offhandThrowTest,'missing offhand preview config')
local common=require('scripts.Requiem.guard_common')
assert(cfg.enabled and cfg.group=='requiemoffhandthrow')
local asideGroup=balance.magicCasting.channelAnimation.weaponAsideGroup
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local mt={}
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},mt)end
mt.__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
mt.__sub=function(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
mt.__mul=function(a,b)
 if type(a)=='number'then return vec(a*b.x,a*b.y,a*b.z)end
 return vec(a.x*b,a.y*b,a.z*b)
end
mt.__index={length=function(v)return math.sqrt(v.x*v.x+v.y*v.y+v.z*v.z)end,
 length2=function(v)return v.x*v.x+v.y*v.y+v.z*v.z end,
 dot=function(a,b)return a.x*b.x+a.y*b.y+a.z*b.z end,
 normalize=function(v)local n=v:length();return vec(v.x/n,v.y/n,v.z/n)end}
local function same(a,b)near(a.x,b.x);near(a.y,b.y);near(a.z,b.z)end
local WT={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,BluntOneHand=3,
 BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,
 MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13}
local function forbidden()error('throw preview changed equipment or applied contact gameplay')end
local function object(id,kind)
 return {id=id..'@instance',recordId=id,kind=kind or 'weapon',count=20,
  isValid=function(o)return not o.invalid end,sendEvent=forbidden,remove=forbidden}
end
local function fixture(initialHeld,setup)
 local function isAside(g)return g==asideGroup or g==balance.magicCasting.channelAnimation.freeRightAsideGroup end
 local f={now=0,held=initialHeld==true,action=false,assigned=false,menu=nil,paused=false,mode=1,
  dead=false,mobile=true,castMode='none',staffBusy=false,guard='IDLE',use=false,
  group=nil,time=0,speed=1,plays={},asidePlays={},allPlays={},active={},playHandlers={},cancels={},events={},vfx={},vfxSpawns={},removed={},messages={},
  rays={},launches={},projectiles={},cancelledProjectiles={},keys={},asset=true,bone=true,launchAttempts=0,
  deductions=0,selectionValid=true}
 f.right=object('test short sword');f.left=nil;f.knife=object('test selected throwing knife')
 f.records={[f.right.recordId]={id=f.right.recordId,type=WT.ShortBladeOneHand,model='right.nif'},
  [f.knife.recordId]={id=f.knife.recordId,type=WT.MarksmanThrown,model='meshes/w/w_dagger_dragon.nif'}}
 f.actor={id='player',recordId='player',player=true,actor=true,position=vec(0,0,0),
  rotation=setmetatable({},{__mul=function(_,v)return v end}),cell={id='test cell'},
  controls={use=0},ATTACK_TYPE={NoAttack=0},isValid=function(o)return not o.invalid end,
  getBoundingBox=function()return {halfSize=vec(20,20,90)}end,sendEvent=forbidden}
 f.actor.object=f.actor;f.knife.parentContainer=f.actor;f.right.parentContainer=f.actor
 f.selection=f.knife
 f.knife.remove=function(item,amount)
  assert(item==f.knife and amount==1,'wrong selected item/count consumed')
  if f.removeThrows then error('synthetic inventory remove failure')end
  assert(#f.launches>0,'item spent before successful SFP launch')
  item.count=item.count-amount;f.deductions=f.deductions+amount
 end
 f.actor.sendEvent=function(_,name,data)
  f.events[#f.events+1]={name=name,data=data}
 end
 f.actor.cell.isInSameSpace=function(_,other)return other.cell==f.actor.cell end
 local inventory={getAll=function(_,kind)
  if kind==nil or kind==f.types.Weapon then return {f.knife,f.right}end;return {}
 end,find=function(_,id)return id==f.knife.recordId and f.knife or nil end}
 f.types={Actor={EQUIPMENT_SLOT={CarriedRight=1,CarriedLeft=2},STANCE={Nothing=0,Weapon=1,Spell=2},
  objectIsInstance=function(o)return o and o.actor==true end,
  getEquipment=function(_,slot)if slot==1 then return f.right elseif slot==2 then return f.left end end,
  getStance=function()return f.stance or 1 end,isDead=function()return f.dead end,
  isOnGround=function()return not f.airborne end,isSwimming=function()return false end,canMove=function()return f.mobile end,inventory=function()return inventory end,
  setEquipment=forbidden,setStance=forbidden,activeSpells=forbidden,activeEffects=function()return {getEffect=function(_,id) assert(id=='levitate');return nil end}end},
  Player={objectIsInstance=function(o)return o==f.actor end,CONTROL_SWITCH={Controls=1,Fighting=2,Magic=3},
   getControlSwitch=function()return f.controlsEnabled~=false end,setControlSwitch=forbidden},
  Weapon={TYPE=WT,objectIsInstance=function(o)return o and o.kind=='weapon' end,
   record=function(o)return f.records[type(o)=='string'and o or o.recordId]end},
  Armor={objectIsInstance=function(o)return o and o.kind=='armor'end},
  Light={objectIsInstance=function(o)return o and o.kind=='light'end},
  Item={itemData=forbidden}}
 f.types.NPC={objectIsInstance=function(o)return o==f.actor end,
  record=function()return {race=f.beast and 'argonian'or 'breton'}end,
  races={records={breton={isBeast=false},argonian={isBeast=true}}}}
 f.types.NPC.races.record=function(id)return f.types.NPC.races.records[id]end
 f.types.Weapon.records=f.records
 f.animation={BONE_GROUP={RightArm=4,LeftArm=3,Torso=2,LowerBody=1},
  BLEND_MASK={LeftArm=4,RightArm=8,UpperBody=14,All=15},PRIORITY={Block=8,Hit=6,Weapon=7},
  hasGroup=function(_,g)return (f.asset and g==cfg.group)or(isAside(g) and not f.asideMissing)end,
  hasBone=function(_,name)return f.bone and name==cfg.socketBone end,
  getTextKeyTime=function(_,key)
   local group,name=key:match('^(.-): (.*)$')
   if isAside(group) then
    if name=='start'then return f.asideMissingKey and -1 or 12.25 end
    return ({stop=14.35,release=13.05})[name] or -1
   end
   for name,t in pairs({start=0,ready=.3,release=.5,stop=.8})do
    if key==cfg.group..': '..name then return f.missingKey==name and -1 or t end
   end;return -1
  end,
  getCurrentTime=function(_,g)return f.active[g]and f.active[g].time or -1 end,
  getSpeed=function(_,g)return f.active[g]and f.active[g].speed or -1 end,
  getActiveGroup=function(_,bone)
   if bone==3 then return f.active[cfg.group]and cfg.group or ''end
   if bone==4 then return f.active[asideGroup]and asideGroup or 'right-weapon-sentinel'end
   return 'idle1h'
  end,
  isPlaying=function(_,g)return f.active[g]~=nil or g=='right-weapon-sentinel'end,
  setSpeed=function(_,g,s)
   assert(f.active[g],'speed changed on inactive animation');f.active[g].speed=s
   if g==cfg.group then f.speed=s end
  end,
  cancel=function(_,g)
   assert(g==cfg.group or isAside(g),'cancelled foreign/right animation');f.cancels[#f.cancels+1]=g
   f.active[g]=nil;if g==f.group then f.group=nil end
  end,
  addVfx=function(_,model,options)
   if f.vfxThrows then error('synthetic missing hand/model')end
   assert(model==f.records[f.knife.recordId].model and options.boneName==cfg.socketBone,
    'selected original model was not attached to the animated socket')
   assert(options.vfxId==cfg.vfxId and options.loop==true)
   assert(options.startTime==nil and options.startPoint==nil and options.speed==nil,
    'addVfx has no public seek or speed API')
   f.vfxSpawns[#f.vfxSpawns+1]={model=model,bone=options.boneName,bodyGroup=f.group,bodyTime=f.time,at=f.now}
   f.vfx[options.vfxId]=true
  end,
  removeVfx=function(_,id)assert(id==cfg.vfxId);f.vfx[id]=nil;f.removed[#f.removed+1]=id end}
 f.I={UI={getMode=function()return f.menu end},
  RequiemCastingController={getMode=function()return f.castMode end},
  RequiemStaffCasting={isBusy=function()return f.staffBusy end},
  OSSC={isCasting=function()return f.osscBusy==true end,triggerQuickCast=forbidden},
  RequiemGuard={getState=function()return f.guard end},
  RequiemAttackTempo={isPowerMovementLocked=function()return false end,
   getMeleeStrikeState=function()return nil end},
  AnimationController={playBlendedAnimation=function(g,options)
   for _,handler in ipairs(f.playHandlers)do handler(g,options)end
   if f.foreignPlay then
    assert(not f.player.interface.isBusy(),'foreign shared-group play ran before throw/lease cleanup')
    assert(not f.active[cfg.group]and not f.vfx[cfg.vfxId],'foreign play was preceded by incomplete throw cleanup')
   end
   if f.animationThrows then error('synthetic missing animation')end
   if f.animationSkip then options.skip=true;return end
   assert(g==cfg.group or isAside(g),'unexpected pose source')
   if g==cfg.group then
    assert(options.blendMask==f.animation.BLEND_MASK.LeftArm)
    assert(not options.priority[f.animation.BONE_GROUP.RightArm]
     and not options.priority[f.animation.BONE_GROUP.Torso],'throw claimed right arm/torso')
   elseif not f.foreignPlay then
    if f.asideThrows then error('synthetic right pose missing')end
    if f.asideSkip then options.skip=true;return end
    assert(options.blendMask==f.animation.BLEND_MASK.RightArm
     and options.priority[4]==8 and not options.priority[3]and not options.priority[2],
     'aside claimed the throw arm or torso')
    assert(options.speed==0 and options.autoDisable==false,'aside can advance into cast release')
   end
   local keys=g==cfg.group and {start=0,ready=.3,release=.5,stop=.8}
    or{start=12.25,release=13.05,stop=14.35}
   f.active[g]={time=assert(keys[options.startKey]),stopAt=assert(keys[options.stopKey]),speed=options.speed or 1}
   f.allPlays[#f.allPlays+1]={group=g,options=options}
   if g==cfg.group then
    f.group=g;f.time=f.active[g].time;f.stopAt=f.active[g].stopAt;f.speed=f.active[g].speed
    f.plays[#f.plays+1]=options
   else f.asidePlays[#f.asidePlays+1]=options end
  end,addTextKeyHandler=function(g,fn)assert(g==cfg.group);f.keys[g]=fn end,
  addPlayBlendedAnimationHandler=function(fn)f.playHandlers[#f.playHandlers+1]=fn end},
  SkillProgression={skillUsed=forbidden},Combat={onHit=forbidden},MagExp={
   launchSpell=function(data)
    f.launchAttempts=f.launchAttempts+1
    if f.launchThrows then error('synthetic SFP failure')end
    if f.launchFails then return nil end
    f.launches[#f.launches+1]=data
    local projectile={id='preview'..#f.launches,isValid=function(o)return not o.invalid end,
     remove=function(o)o.invalid=true;f.removedProjectiles=(f.removedProjectiles or 0)+1 end}
    f.projectiles[projectile.id]=projectile;return projectile
   end,
   cancelSpell=function(id)
    f.cancelledProjectiles[#f.cancelledProjectiles+1]=id
    local projectile=f.projectiles[id];if projectile then projectile.invalid=true end
   end}}
 f.core={getSimulationTime=function()return f.now end,isWorldPaused=function()return f.paused end,
  getRealTime=function()return f.now end,l10n=function()return function(key)return key end end,
  sendGlobalEvent=function(name,data)f.events[#f.events+1]={name=name,data=data}end,
  magic={RANGE={Self=0,Touch=1,Target=2},effects={records={}}}}
 if setup then setup(f)end
 package.loaded['openmw.core']=f.core;package.loaded['openmw.self']=f.actor
 package.loaded['openmw.types']=f.types;package.loaded['openmw.animation']=f.animation
 package.loaded['openmw.interfaces']=f.I
 package.loaded['openmw.input']={KEY={G=34},getBooleanActionValue=function(key)
  if key=='Use'then return f.use end
  assert(key==common.offhandThrowActionKey,'wrong remappable throw action')
  return f.action
 end,isKeyPressed=function(key)assert(key==34);return f.held end,
 isMouseButtonPressed=function()return false end}
 package.loaded['openmw.storage']={playerSection=function(name)
  assert(name=='OMWInputBindings');return {get=function(_,key)
   assert(key==common.offhandThrowBindingSettingKey,'wrong throw binding storage key')
   return f.assigned and {}or nil
  end}
 end}
 package.loaded['openmw.util']={vector2=function(x,y)return {x=x,y=y}end,vector3=vec,
  transform={rotateX=function()return f.actor.rotation end,rotateZ=function()return f.actor.rotation end}}
 package.loaded['openmw.camera']={MODE={FirstPerson=1,ThirdPerson=2,Preview=3},getMode=function()return f.mode end,
  getTrackedPosition=function()return vec(0,0,150)end,getPosition=function()return vec(0,0,150)end,
  getViewTransform=function()return {inverse=function()return setmetatable({},
   {__mul=function(_,v)return vec(v.x,-v.z,150+v.y)end})end}end,
  viewportToWorldVector=function()return vec(0,1,0)end}
 package.loaded['openmw.nearby']={castRay=function(a,b,options)
  assert(options.ignore==f.actor);f.rays[#f.rays+1]={a,b}
  return {hit=f.wall==true,hitPos=f.wall and a or nil}
 end}
 package.loaded['openmw.ui']={showMessage=function(message)f.messages[#f.messages+1]=message end}
 package.loaded['openmw.world']={createObject=forbidden,vfx={spawn=forbidden}}
 package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
 package.loaded['scripts.Requiem.elemental_projectile_aim']=nil
 package.loaded['scripts.Requiem.cast_animation']=nil
 package.loaded['scripts.Requiem.offhand_throw_rules']=nil
 package.loaded['scripts.Requiem.offhand_throw_inventory']={
  getSelected=function()
   local item=f.selection
   if not f.selectionValid or not item or item.invalid or item.count<=0
    or item.parentContainer~=f.actor then return nil end
   return item
  end,
  update=function(dt)f.inventoryUpdates=(f.inventoryUpdates or 0)+1 end,reset=function()end,eventHandlers={}}
 package.loaded['scripts.Requiem.offhand_throw_inventory_global']={
  selected=function(actor)assert(actor==f.actor);return f.selectionValid and f.selection or nil end,
  validate=function(actor,item)
   return actor==f.actor and item==f.knife and f.selectionValid and not item.invalid
    and item.count>0 and item.parentContainer==f.actor
  end,
  select=function(data)f.selection=data.item end,
  update=function(dt)f.globalInventoryUpdates=(f.globalInventoryUpdates or 0)+1 end,
  save=function()return {item=f.selection}end,
  load=function(data)f.selection=data and data.item or nil end}
 package.loaded['scripts.Requiem.bow_enchantments_global']={hit=forbidden}
 package.loaded['scripts.Requiem.offhand_throw_arrow_stick']={surface=forbidden}
 package.loaded['scripts.Requiem.gameplay_input']=nil
 f.player=dofile('scripts/Requiem/offhand_throw_test_player.lua')
 assert(f.player.interfaceName=='RequiemOffhandThrowTest'and type(f.player.interface.isBusy)=='function')
 if f.player.engineHandlers.onInit then f.player.engineHandlers.onInit()end
 function f.frame()f.actor.controls.use=f.heldUse and 1 or 0;f.player.engineHandlers.onFrame()end
 function f.press(mapped)
  f.held=false;f.action=false;f.frame()
  if mapped then f.action=true else f.held=true end;f.frame()
 end
 function f.step(time)
  f.now=f.now+time
  for _,state in pairs(f.active)do state.time=math.min(state.stopAt,state.time+time*state.speed)end
  if f.active[cfg.group]then f.time=f.active[cfg.group].time;f.speed=f.active[cfg.group].speed end
  f.player.engineHandlers.onUpdate(time)
  f.frame()
 end
 function f.advance(time)
  local remaining=time
  while remaining>1e-8 do local dt=math.min(.01,remaining);f.step(dt);remaining=remaining-dt end
 end
 function f.ready()
  for _=1,1000 do
   assert(f.player.interface.isBusy(),'preview cancelled before READY')
   if f.speed==0 then return end;f.advance(.01)
  end
  error('preview never reached READY')
 end
 function f.releaseInput()
  f.held=false;f.action=false;f.frame()
  f.step(0) -- input queues the edge; the next simulation update resumes READY.
 end
 function f.throw()
  f.press();f.ready();f.releaseInput();f.marker()
 end
 function f.marker()assert(f.keys[cfg.group]);f.keys[cfg.group](cfg.group,cfg.group..': release')end
 function f.previews()
  local out={};for _,event in ipairs(f.events)do
   if event.name=='RequiemOffhandThrowLaunch'then out[#out+1]=event.data end
  end;return out
 end
 function f.foreignAside()
  f.foreignPlay=true
  f.I.AnimationController.playBlendedAnimation(asideGroup,{startKey='start',stopKey='stop',
   speed=1,autoDisable=false,blendMask=14,priority={[2]=8,[3]=8,[4]=8}})
  f.foreignPlay=false
 end
 f.frame() -- held-state initialization; never manufactures an input edge.
 if f.I.AnimationController.addPlayBlendedAnimationHandler then
  assert(#f.playHandlers==1,'aside foreign-play hook must register once per script, not once per throw')
 end
 return f
end

local f,request,right,count
do
 local probe=fixture()
 local dodge=true
 probe.I.RequiemMovement={isDodging=function()return dodge end}
 probe.press();assert(not probe.player.interface.isBusy())
 dodge=false;probe.frame();assert(not probe.player.interface.isBusy(),'held throw crossed Dodge exit')
 probe.press();probe.ready();probe.releaseInput()
 dodge=true;probe.marker()
 assert(not probe.player.interface.isBusy() and #probe.previews()==0,'Dodge allowed a pending knife release')
end
for _,hold in ipairs({1,5,30})do
 f=fixture();right=f.right;count=f.knife.count
 f.press();assert(f.player.interface.isBusy()and #f.plays==1 and f.vfx[cfg.vfxId])
 assert(#f.asidePlays==1 and f.active[asideGroup]and f.active[asideGroup].speed==0)
 assert(#f.vfxSpawns==1 and f.vfxSpawns[1].bodyGroup==cfg.group)
 f.marker();assert(#f.previews()==0,'a windup callback launched before button-up')
 f.ready();near(f.time,.3);local frozen=f.time;local model=f.vfxSpawns[1].model
 assert(model==f.records[f.knife.recordId].model)
 f.advance(hold);f.marker()
 assert(f.player.interface.isBusy()and #f.previews()==0 and #f.vfxSpawns==1 and #f.plays==1,
  'READY hold timed out, replayed animation or emitted a flight')
 near(f.time,frozen);near(f.speed,0)
 near(f.active[asideGroup].time,12.25);near(f.active[asideGroup].speed,0)
 f.releaseInput();assert(#f.vfxSpawns==1 and #f.plays==2 and #f.previews()==0)
 assert(f.vfxSpawns[1].model==model and f.vfx[cfg.vfxId],
  'release restarted the selected model instead of resuming its socket')
 near(f.speed,1)
 f.marker();f.marker();assert(#f.previews()==1 and not f.vfx[cfg.vfxId])
 f.advance(1);assert(not f.player.interface.isBusy()and #f.vfxSpawns==1 and #f.plays==2)
 assert(not f.active[cfg.group]and not f.active[asideGroup],'completion retained an arm lease')
 f.advance(2);assert(#f.previews()==1 and #f.plays==2,'completion manufactured another input edge')
 assert(f.right==right and f.knife.count==count)
 request=f.previews()[1]
 assert(request.actor==f.actor and request.rightWeapon==right and request.sequence==1)
 assert(request.item==f.knife and request.recordId==f.knife.recordId,
  'release omitted the exact selected inventory instance')
 assert(request.stance==1,'GLOBAL authorization omitted the snapshotted stance')
 assert(request.origin.x<0 and request.direction.y>0);near(request.direction:length(),1)
end

-- Missing notifications still launch once after a real release; large updates
-- can cross release and stop together, including after an unlimited READY hold.
f=fixture();f.press();f.ready();f.releaseInput();f.step(.6)
assert(#f.previews()==1 and not f.player.interface.isBusy())
f.marker();f.advance(.4);assert(#f.previews()==1)

-- Early button-up queues release after the minimum windup, never on that edge.
f=fixture();f.press();f.releaseInput();f.marker()
assert(#f.previews()==0 and #f.vfxSpawns==1 and f.player.interface.isBusy())
for _=1,1000 do if #f.plays==2 then break end;f.advance(.01)end
assert(#f.vfxSpawns==1 and #f.plays==2 and #f.previews()==0 and f.now>0)
assert(f.now>=cfg.windupSeconds-1e-6,'early-up bypassed minimum windup')
near(f.time,.3);near(f.speed,1)
f.marker();f.advance(1);assert(#f.previews()==1 and not f.player.interface.isBusy())

-- A held key cannot auto-fire even when one native update skips all windup keys.
f=fixture();f.press();f.step(2);f.marker()
assert(#f.previews()==0 and #f.vfxSpawns==1 and f.player.interface.isBusy())

-- A registered action disables G fallback, and requires its own fresh edge.
f=fixture();f.assigned=true;f.press();assert(#f.plays==0)
f.press(true);assert(#f.plays==1);f.ready();f.advance(1);assert(#f.previews()==0)
f.releaseInput();f.marker();assert(#f.previews()==1)
f=fixture(true);f.frame();assert(#f.plays==0,'held at initialization counted as a press')
f.press();assert(#f.plays==1)

local blockers={
 shield=function(v)v.left=object('shield','armor')end,
 torch=function(v)v.left=object('torch','light')end,
 leftWeapon=function(v)v.left=object('left dagger')end,
 leftMisc=function(v)v.left=object('left item','misc')end,
 cast=function(v)v.castMode='preparing'end,
 staff=function(v)v.staffBusy=true end,
 ossc=function(v)v.osscBusy=true end,
 guard=function(v)v.guard='BLOCK'end,
 menu=function(v)v.menu='Inventory'end,
 paused=function(v)v.paused=true end,
 dead=function(v)v.dead=true end,
 immobile=function(v)v.mobile=false end,
 controls=function(v)v.controlsEnabled=false end,
 spellStance=function(v)v.stance=2 end,
 use=function(v)v.use=true end,
 heldUse=function(v)v.heldUse=true end,
 handtohand=function(v)v.active.handtohand={time=0,stopAt=1,speed=1}end,
 activeThrown=function(v)v.active.throwweapon={time=0,stopAt=1,speed=1}end,
 noSelection=function(v)v.selection=nil end,
 lostSelection=function(v)v.selectionValid=false end,
 exhaustedSelection=function(v)v.knife.count=0 end,
 removedSelection=function(v)v.knife.parentContainer=nil end,
}
for _,kind in ipairs({'MarksmanBow','MarksmanCrossbow','Arrow','Bolt'})do
 blockers[kind]=function(v)v.records[v.right.recordId].type=WT[kind]end
end
for name,block in pairs(blockers)do
 f=fixture();block(f);f.press();assert(#f.plays==0,'preview accepted '..name)
 f=fixture();f.press();block(f);f.advance(.2);f.marker()
 assert(#f.previews()==0 and not f.player.interface.isBusy()and not f.vfx[cfg.vfxId],
  'pre-release cancel failed: '..name)
 assert(not f.active[asideGroup],'cancelled throw retained its right pose: '..name)
end
for _,mutate in ipairs({function(v)v.mode=2 end,
 function(v)v.right=object(v.right.recordId)end,
 function(v)v.selection=object(v.knife.recordId)end,
 function(v)v.actor.cell={id='other cell'}end,
 function(v)v.stance=0 end})do
 f=fixture();f.press();mutate(f);f.advance(.2);f.marker()
 assert(#f.previews()==0 and not f.player.interface.isBusy()and not f.vfx[cfg.vfxId])
end
for _,phase in ipairs({'hold','release'})do
 for _,block in ipairs({blockers.menu,blockers.shield,blockers.cast,
  function(v)v.right=object(v.right.recordId)end})do
  f=fixture();f.press();f.ready();f.advance(5)
  if phase=='release'then f.releaseInput();assert(#f.plays==2 and #f.vfxSpawns==1)end
  block(f);f.frame();f.marker();f.advance(1)
  assert(#f.previews()==0 and not f.player.interface.isBusy()and not f.vfx[cfg.vfxId],
   'cancelled '..phase..' emitted its queued release')
 end
end
f=fixture();f.press();f.releaseInput();f.menu='Inventory';f.frame()
f.menu=nil;f.advance(5);f.marker()
assert(#f.previews()==0 and #f.vfxSpawns==1 and not f.player.interface.isBusy(),
 'a cancelled early-up request resumed later')
for _,mapped in ipairs({false,true})do
 for _,mode in ipairs({'ChargenClassCreate','Console','Alchemy','RequiemPerks'})do
  f=fixture();f.assigned=mapped;f.menu=mode;f.press(mapped)
  assert(#f.plays==0 and not f.player.interface.isBusy(),'throw started through '..mode)
  f.menu=nil;f.frame()
  assert(#f.plays==0 and not f.player.interface.isBusy(),'throw deferred held '..mode..' input')
  f.releaseInput();f.press(mapped)
  assert(#f.plays==1 and f.player.interface.isBusy(),'fresh throw press did not rearm')
  f.ready();f.menu=mode;f.frame()
  assert(not f.player.interface.isBusy()and #f.previews()==0,'menu entry released a prepared throw')
  f.menu=nil;f.frame();f.advance(1)
  assert(#f.plays==1 and #f.previews()==0 and not f.player.interface.isBusy(),
   'prepared throw restarted after menu close while held')
 end
end
for _,hook in ipairs({'onLoad','onInactive'})do
 f=fixture();f.press();f.ready();f.advance(5);local saved=f.player.engineHandlers.onSave()
 assert(type(saved)=='table'and not saved.state and not saved.phase and not saved.rightWeapon,
  'in-progress throw preparation persisted')
 f.player.engineHandlers[hook](saved);f.marker();f.frame()
 assert(#f.previews()==0 and not f.player.interface.isBusy()and not f.vfx[cfg.vfxId])
 assert(not f.active[asideGroup]and not f.active[cfg.group],'load/inactive left an arm lease')
 assert(f.knife.count==20 and f.deductions==0,'cancelled preparation spent its selected item')
 assert(#f.plays==1,'held input restarted after lifecycle reset')
end
for _,kind in ipairs({'ShortBladeOneHand','LongBladeOneHand','LongBladeTwoHand','BluntOneHand',
 'BluntTwoClose','BluntTwoWide','SpearTwoWide','AxeOneHand','AxeTwoHand','MarksmanThrown','bare'})do
 for _,stance in ipairs({0,1})do
  f=fixture();f.stance=stance
  if kind=='bare'then f.right=nil else f.records[f.right.recordId].type=WT[kind]end
  local equipped=f.right
  f.throw();assert(#f.previews()==1 and f.right==equipped,'supported hands rejected: '..kind..' stance '..stance)
  local authority=dofile('scripts/Requiem/offhand_throw_test_global.lua')
  authority.eventHandlers.RequiemOffhandThrowLaunch(f.previews()[1])
  assert(#f.launches==1,'GLOBAL rejected supported hands: '..kind..' stance '..stance)
 end
end

-- Shared quickbuff may be borrowed only while genuinely idle. One public hook
-- clears both own arms BEFORE a real cast can play that same native group.
for _,phase in ipairs({'windup','hold','release'})do
 f=fixture();f.press()
 if phase~='windup'then f.ready();f.advance(5)end
 if phase=='release'then f.releaseInput()end
 assert(#f.playHandlers==1 and f.active[asideGroup])
 f.foreignAside()
 assert(not f.player.interface.isBusy()and f.active[asideGroup]and f.active[asideGroup].speed==1)
 local foreign=f.active[asideGroup];f.marker();f.advance(1)
 assert(f.active[asideGroup]==foreign and #f.previews()==0,'throw cleanup destroyed a subsequent real cast')
end
for _,change in ipairs({function(v)v.active[asideGroup].speed=1 end,
 function(v)v.active[asideGroup].time=12.3 end,
 function(v)v.active[asideGroup]=nil end})do
 f=fixture();f.press();f.ready();change(f);local foreign=f.active[asideGroup]
 f.frame();f.marker()
 assert(not f.player.interface.isBusy()and #f.previews()==0 and not f.active[cfg.group])
 assert(f.active[asideGroup]==foreign,'lost pose lease cancelled foreign playback')
end
for _,setup in ipairs({
 function(v)v.I.AnimationController.addPlayBlendedAnimationHandler=nil end,
 function(v)v.animation.getSpeed=nil end,
 function(v)v.asideMissing=true end,
 function(v)v.asideMissingKey=true end,
 function(v)v.asideThrows=true end,
 function(v)v.asideSkip=true end,
 function(v)v.active[asideGroup]={time=12.25,stopAt=14.35,speed=0}end,
})do
 f=fixture(false,setup);local foreign=f.active[asideGroup];f.press()
 assert(not f.player.interface.isBusy()and #f.previews()==0 and not f.vfx[cfg.vfxId])
 assert(f.active[asideGroup]==foreign,'failed pose admission removed foreign group')
end
f=fixture();f.press();f.ready();f.releaseInput();f.marker();f.advance(1)
f.press();assert(#f.playHandlers==1,'per-throw public play handler leak')
f=fixture();f.airborne=true;f.press();assert(not f.player.interface.isBusy() and #f.previews()==0)
f=fixture();f.asset=false;f.press();assert(not f.player.interface.isBusy()and #f.previews()==0)
f=fixture();f.bone=false;f.press();assert(not f.player.interface.isBusy()and #f.previews()==0)
for _,failure in ipairs({'animationThrows','animationSkip','vfxThrows'})do
 f=fixture();f[failure]=true;f.press();f.marker()
 assert(not f.player.interface.isBusy()and #f.previews()==0 and not f.vfx[cfg.vfxId],failure)
end
for _,key in ipairs({'ready','release'})do
 f=fixture();f.missingKey=key;f.press();assert(#f.plays==0 and #f.previews()==0)
end
f=fixture();f.press();f.ready();f.selectionValid=false;f.releaseInput();f.marker()
assert(not f.player.interface.isBusy()and #f.previews()==0 and not f.vfx[cfg.vfxId])
f=fixture();f.press();f.ready();f.wall=true;f.releaseInput();f.marker();f.advance(1)
assert(#f.previews()==0 and not f.vfx[cfg.vfxId]and not f.player.interface.isBusy())
f=fixture();f.mode=2;f.throw()
assert(#f.previews()==1);assert(f.previews()[1].origin.x<0)
same(f.previews()[1].direction,vec(0,1,0))
assert(#f.vfxSpawns==1 and f.vfxSpawns[1].model==f.records[f.knife.recordId].model)
f=fixture();f.mode=2;f.beast=true;f.throw()
assert(#f.previews()==1 and #f.vfxSpawns==1 and f.vfxSpawns[1].model==f.records[f.knife.recordId].model)
for _,model in ipairs({'meshes/w/w_dart_ebony.nif','meshes/w/w_star_iron.nif','meshes/w/modded_thrown.nif'})do
 f=fixture(false,function(v)v.records[v.knife.recordId].model=model end)
 f.throw();assert(#f.vfxSpawns==1 and f.vfxSpawns[1].model==model and #f.previews()==1,
  'selected model requires a per-model generated asset')
end

-- GLOBAL owns launch authorization, exact source hands and duplicate requests.
f=fixture();f.throw();request=f.previews()[1]
local server=dofile('scripts/Requiem/offhand_throw_test_global.lua')
local deliver=assert(server.eventHandlers.RequiemOffhandThrowLaunch)
count=f.knife.count;deliver(request);assert(#f.launches==1 and f.knife.count==count-1 and f.deductions==1)
local launch=f.launches[1]
assert(launch.attacker==f.actor and launch.spellId==cfg.spellId and launch.isFree==true)
assert(launch.boltModel==f.records[f.knife.recordId].model and launch.particleTex==''and launch.hitModel=='')
assert(launch.muteAudio and launch.muteLight and launch.muteCastVfx and launch.unreflectable)
assert(launch.area==0 and launch.impactImpulse==0 and launch.spawnOffset==0
 and launch.bounceEnabled==false and launch.piercing==false)
assert(launch.spinSpeed==0 and not launch.initialRotation,
 'original thrown model acquired a speculative spin or grip/flight correction')
assert(not launch.itemObject and not launch.hitObject and not launch.hitPos)
same(launch.startPos,request.origin);same(launch.direction,request.direction)
deliver(request);assert(#f.launches==1 and f.deductions==1,'duplicate global launch or item deduction')
local fired=0
for _,event in ipairs(f.events)do
 if event.name=='RequiemOffhandThrownFired'then fired=fired+1 end
end
assert(fired==1,'successful source deduction did not produce exactly one fired receipt')
local function invalid(change)
 local data={};for k,v in pairs(request)do data[k]=v end
 -- Each negative gets a fresh authority. A consumed invalid sequence or a
 -- previous denial must not accidentally make later malformed payloads pass.
 local isolated=dofile('scripts/Requiem/offhand_throw_test_global.lua')
 data.sequence=request.sequence+1;change(data)
 isolated.eventHandlers.RequiemOffhandThrowLaunch(data)
 assert(#f.launches==1 and f.deductions==1,'GLOBAL accepted forged selected-item launch')
end
invalid(function(d)d.actor=object('not player')end)
invalid(function(d)d.item=object(f.knife.recordId)end)
invalid(function(d)d.recordId='foreign thrown record'end)
invalid(function(d)d.item=nil end)
invalid(function(d)d.rightWeapon=object('foreign right')end)
invalid(function(d)d.stance=0 end)
invalid(function(d)d.stance=nil end)
invalid(function(d)d.origin=vec(0,0,cfg.maxOriginDistance+1)end)
invalid(function(d)d.direction=vec(0,0,0)end)
invalid(function(d)d.direction=vec(0,2,0)end)
invalid(function(d)d.origin=vec(0/0,0,0)end)
invalid(function(d)d.direction=vec(math.huge,0,0)end)
invalid(function(d)d.sequence=-1 end)
invalid(function(d)d.sequence=1.5 end)
invalid(function(d)d.sequence='2'end)
for name,block in pairs(blockers)do
 local previousLeft,previousType=f.left,f.records[f.right.recordId].type
 local previousStance,previousDead,previousPaused=f.stance,f.dead,f.paused
 local previousSelection,previousSelectionValid=f.selection,f.selectionValid
 local previousCount,previousContainer=f.knife.count,f.knife.parentContainer
 block(f)
 -- GLOBAL can validate equipment, actor state, stance and pause. UI/input/local
 -- casting admission belongs to PLAYER and was exercised above.
 if name=='shield'or name=='torch'or name=='leftWeapon'or name=='leftMisc'or WT[name]
  or name=='dead'or name=='paused'or name=='spellStance'or name=='noSelection'
  or name=='lostSelection'or name=='exhaustedSelection'or name=='removedSelection'then
  invalid(function()end)
 end
 f.left=previousLeft;f.records[f.right.recordId].type=previousType
 f.stance,f.dead,f.paused=previousStance,previousDead,previousPaused
 f.selection,f.selectionValid=previousSelection,previousSelectionValid
 f.knife.count,f.knife.parentContainer=previousCount,previousContainer
end
local saved=server.engineHandlers.onSave()
server=dofile('scripts/Requiem/offhand_throw_test_global.lua')
server.engineHandlers.onLoad(saved)
assert(#f.cancelledProjectiles>=1,'load left the spent-item carrier alive')
assert(f.projectiles.preview1.invalid and not f.removedProjectiles,'load bypassed public SFP cancellation')
assert(#f.launches==1 and f.knife.count==count-1 and f.deductions==1,
 'load replayed or refunded an accepted spent throw')
server.eventHandlers.RequiemOffhandThrowLaunch(request)
assert(#f.launches==1 and f.deductions==1,'load forgot accepted sequence deduplication')
assert(f.right.recordId==right.recordId)
for _,failure in ipairs({'launchFails','launchThrows'})do
 f=fixture();f.throw();f[failure]=true
 server=dofile('scripts/Requiem/offhand_throw_test_global.lua')
 local handle=server.eventHandlers.RequiemOffhandThrowLaunch
 request=f.previews()[1];handle(request);handle(request)
 assert(f.launchAttempts==1 and #f.launches==0 and f.knife.count==count and f.deductions==0,failure)
end
f=fixture();f.throw();local sfp=f.I.MagExp;f.I.MagExp=nil
server=dofile('scripts/Requiem/offhand_throw_test_global.lua')
request=f.previews()[1];server.eventHandlers.RequiemOffhandThrowLaunch(request)
f.I.MagExp=sfp;server.eventHandlers.RequiemOffhandThrowLaunch(request)
assert(f.launchAttempts==0 and f.knife.count==count and f.deductions==0,
 'missing SFP spent an item or retried its terminal release')
f=fixture();f.throw();f.removeThrows=true
server=dofile('scripts/Requiem/offhand_throw_test_global.lua')
request=f.previews()[1]
server.eventHandlers.RequiemOffhandThrowLaunch(request)
server.eventHandlers.RequiemOffhandThrowLaunch(request)
assert(#f.launches==1 and f.launchAttempts==1 and f.deductions==0 and f.knife.count==count,
 'failed item deduction retried or spent the inventory source')
assert(#f.cancelledProjectiles==1 and f.projectiles.preview1.invalid,
 'failed item deduction left a free projectile alive')
for _,event in ipairs(f.events)do
 assert(event.name~='RequiemOffhandThrownFired','failed item deduction reported success')
end
-- Consuming the final inventory unit cannot cancel the accepted recovery pose
-- or restore the spent item on load.
f=fixture();f.knife.count=1;f.throw()
server=dofile('scripts/Requiem/offhand_throw_test_global.lua')
server.eventHandlers.RequiemOffhandThrowLaunch(f.previews()[1])
assert(f.knife.count==0 and f.deductions==1 and #f.launches==1)
f.advance(1);assert(not f.player.interface.isBusy()and not f.active[asideGroup])
saved=server.engineHandlers.onSave();server.engineHandlers.onLoad(saved)
assert(f.knife.count==0 and f.deductions==1,'load refunded the final inventory unit')

-- Current-save sequence data must survive recreation of both Lua owners, so a
-- new user throw after loading remains newer than GLOBAL's accepted request.
f=fixture();f.throw()
server=dofile('scripts/Requiem/offhand_throw_test_global.lua')
server.eventHandlers.RequiemOffhandThrowLaunch(f.previews()[1]);f.advance(1)
local playerSaved=f.player.engineHandlers.onSave()
saved=server.engineHandlers.onSave()
f.player=dofile('scripts/Requiem/offhand_throw_test_player.lua')
f.player.engineHandlers.onLoad(playerSaved)
server=dofile('scripts/Requiem/offhand_throw_test_global.lua')
server.engineHandlers.onLoad(saved)
f.throw();local nextRequest=f.previews()[2]
assert(nextRequest and nextRequest.sequence>f.previews()[1].sequence,
 'current load reset PLAYER behind GLOBAL accepted sequence')
server.eventHandlers.RequiemOffhandThrowLaunch(nextRequest)
assert(#f.launches==2 and f.knife.count==18 and f.deductions==2,
 'a new throw after load was rejected or charged twice')

-- The actual settings owner exposes the same action/binding consumed by PLAYER.
local actions,groups={},{}
package.loaded['openmw.input'].ACTION_TYPE={Boolean='boolean'}
package.loaded['openmw.input'].registerAction=function(action)actions[action.key]=action end
f.I.Settings={registerRenderer=function()end,registerPage=function()end,registerGroup=function(group)groups[group.key]=group end}
package.loaded['openmw.storage']={playerSection=function() return {get=function()return {} end} end}
dofile('scripts/Requiem/settings_menu.lua')
assert(actions[common.offhandThrowActionKey].type=='boolean'
 and actions[common.offhandThrowActionKey].defaultValue==false)
local binding=false
for _,setting in ipairs(groups[common.castingSettingsGroupKey].settings)do
 if setting.key==common.offhandThrowBindingSettingKey then
  assert(setting.renderer==require('scripts.Requiem.settings_binding').rendererKey and setting.argument.key==common.offhandThrowActionKey)
  binding=true
 end
end
assert(binding,'preview binding absent from casting settings')

-- LOAD creates a private harmless non-learnable Target carrier, no native damage.
local native={id='firedamage',harmful=true,baseCost=7}
local content={magicEffects={records={firedamage=native}},spells={records={},TYPE={Spell=1}},RANGE={Self=0,Touch=1,Target=2}}
package.loaded['openmw.content']=content
dofile('scripts/Requiem/offhand_throw_test_content.lua')
assert(content.magicEffects.records.firedamage==native and native.harmful==true)
local effect=assert(content.magicEffects.records[cfg.effectId])
assert(effect.template==native and effect.harmful==false and effect.baseCost==0)
assert(effect.hasDuration==false and effect.hasMagnitude==false and effect.onTarget==true)
assert(effect.onSelf==false and effect.onTouch==false and not effect.allowsSpellmaking and not effect.allowsEnchanting)
local spell=assert(content.spells.records[cfg.spellId])
assert(spell.cost==0 and spell.isAutocalc==false and spell.starterSpellFlag==false and #spell.effects==1)
local row=spell.effects[1];assert(row.id==cfg.effectId and row.range==2 and(row.area or 0)==0)
assert((row.duration or 0)==0 and(row.magnitudeMin or 0)==0 and(row.magnitudeMax or 0)==0)
print('PASS: selected original-model/socket throw; left/right arm ownership, READY/input/cancel/load; exact GLOBAL item authorization, successful-launch-only deduction, failures and dedup; contact combat checked separately')
