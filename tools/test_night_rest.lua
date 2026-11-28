-- Drive the actual local routine and deferred global moves with the placed TES3 references.
local cfg=require('scripts.Requiem.balance_config').nightRest
local sleepRolls=0
math.random=function(n)assert(n==#cfg.sleepVariantChoices);sleepRolls=sleepRolls+1;return (sleepRolls-1)%n+1 end
local meta={}
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},meta) end
meta.__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z) end
meta.__sub=function(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z) end
meta.__index={length=function(a)return math.sqrt(a.x^2+a.y^2+a.z^2) end}
local rotation=setmetatable({},{__mul=function(_,v)return v end})
local cell={name=cfg.cell}
local self={controls={},id='placed',recordId=cfg.resident,cell=cell,enabled=true,isValid=function()return true end}
self.object=self
function self:enableAI(value) self.aiEnabled=value end
local bed={id='bed',recordId=cfg.bed,cell=cell,position=vec(130,148,-97),rotation=rotation,
    enabled=true,owner={recordId=cfg.resident},isValid=self.isValid}
local now=21
local function lookup(id)return ({[cfg.residentIndex]=self,[cfg.bedIndex]=bed})[id] end
local queue,packages={},{{type='Wander',distance=24,duration=5}}
local clock,playing,looping,speed=0,false,false,1
local actor={isDead=function()return false end,canMove=function()return true end,getWalkSpeed=function()return 140 end,
    stats={dynamic={fatigue=function()return {current=100} end}}}
local anim={PRIORITY={Scripted=13},hasGroup=function(_,g)return g~='requiemchairstep4' and g~='requiemstridefloor0' end,isPlaying=function()return playing end,
    cancel=function()playing=false end,getTextKeyTime=function()return 1 end,getCurrentTime=function()return clock end,
    setSpeed=function(_,_,v)speed=v end, playQueued=function()playing,looping=true,true;clock=1 end,
    clearAnimationQueue=function()playing=false end,skipAnimationThisFrame=function()end,
    setLoopingEnabled=function(_,_,value)looping=value end}
local ai={
    forEachPackage=function(cb)for _,p in ipairs(packages) do cb(p) end end,
    filterPackages=function(cb)for i=#packages,1,-1 do if not cb(packages[i]) then table.remove(packages,i) end end end,
    startPackage=function(p)
        assert(p.cancelOther==false)
        if p.duration then p.duration=p.duration/3600 end
        table.insert(packages,1,p)
    end,
}
package.loaded['openmw.self']=self
package.loaded['openmw.core']={getFormId=function(_,i)return i end,getSimulationTime=function()return clock end,getGameTime=function()return now*3600 end,
    sendGlobalEvent=function(_,v)queue[#queue+1]=v end}
package.loaded['openmw.util']={vector3=vec,transform={rotateZ=function()return rotation end}}
package.loaded['openmw.nearby']={getObjectByFormId=lookup}
package.loaded['openmw.world']={getObjectByFormId=lookup,activeActors={}}
package.loaded['openmw.types']={Actor=actor,Activator={objectIsInstance=function(v)return v==bed end,
    record=function()return {model='f/furn_com_bed_03.nif'} end}}
package.loaded['openmw.animation']=anim
local prepareBed
local section={setLifeTime=function()end,set=function(s,k,v)s[k]=v end}
package.loaded['openmw.storage']={globalSection=function()return section end,LIFE_TIME={Temporary=2}}
package.loaded['openmw.interfaces']={Activation={addHandlerForType=function(_,f)prepareBed=f end},AI=ai,AnimationController={playBlendedAnimation=function(_,options)
    playing,looping,speed=true,options.loops>0,options.speed or 1; clock=options.startKey=='loop start' and 1 or 0
end}}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end}
local rules=require('scripts.Requiem.night_rest_bed')
local routine=require('scripts.Requiem.night_rest_actor')
local global=dofile('scripts/Requiem/night_rest_global.lua')
local place=global.eventHandlers.RequiemNightRestPlace
function self:teleport(_,pos)self.position=pos end
local function drain()for _,v in ipairs(queue) do place(v) end;queue={} end
local function step()routine.update(1,false) end
local bedside=require('scripts.Requiem.bed_motion').aisle(bed,false)
local entry=require('scripts.Requiem.bed_motion').anchor(bed,false)
self.position=vec(-20,92,-120)
routine.active(false)
step();assert(#packages==1)
now=22;bed.enabled=false;step();assert(#packages==1)
bed.enabled=true;packages[2]={type='Follow'};step();assert(#packages==2 and not routine.source())
packages[2]=nil;step();assert(packages[1].type=='Travel' and not routine.source())
self.position=bedside;step();assert(#queue==1 and not routine.source())
drain();assert((self.position-entry):length()==0);step()
assert(playing and looping and not routine.source())
clock=1;self.position=entry;step()
local episode=assert(routine.source());now=25;assert(routine.source()==episode)
local sleepChoice,rollCount=routine.save().sleepVariant,sleepRolls
assert(sleepChoice==2 and routine.save().group:find('sleep2',1,true),'first deterministic roll selects the second clip')
routine.inactive();routine.load(routine.save());playing=false;step()
assert(playing and routine.source()==episode)
assert(routine.save().sleepVariant==sleepChoice and sleepRolls==rollCount,'same episode/load must not reroll')
now=30;assert(not routine.source());step();assert(not looping)
playing=false;step();drain();step();step()
assert((self.position-bedside):length()==0 and #packages==1 and packages[1].duration==5)
now=46;step();step();drain();step();clock=1;step()
assert(routine.source() and routine.source()~=episode)
assert(routine.save().sleepVariant==2 and sleepRolls==rollCount+1,'new night keeps only the enabled supine clip')
assert(routine.wake('hostile-hit') and not routine.source() and speed==cfg.attackedRiseSpeed);playing=false;step();drain();step();step()
assert(not playing and #packages==1 and not routine.source())
-- A hit can arrive while OpenMW still has the bedside-to-mattress teleport queued.
now=70;step();step();assert(#queue==1)
assert(routine.wake('hostile-hit'))
local delayedEnter=queue[1];queue={};step()
place(delayedEnter);assert((self.position-entry):length()==0)
step();drain();step();assert((self.position-bedside):length()==0 and not routine.source())
-- An old delayed request must never move a different NPC or place someone by day.
local copy={id='copy',recordId=cfg.resident,enabled=true,isValid=self.isValid,cell=cell,position=bedside}
place({actor=copy,night=rules.night(),move='enter'})
now=54;place({actor=self,night=1,move='enter'});assert((self.position-bedside):length()==0)
print('PASS: Teruise night schedule, exact bed, Travel/hold ownership, visible sleep confirmation, midnight, save/load, morning rise and hit release')

local world=package.loaded['openmw.world']
local types=package.loaded['openmw.types']
types.NPC='NPC'
local outside={isExterior=true,gridX=cfg.exteriorGrid[1],gridY=cfg.exteriorGrid[2]}
local active,scriptAttached,actorLoaded,bedLoaded=false,false,false,false
local controlled,requests=false,0
world.players={{cell=outside}}
self.isActive=function()return active end
self.isValid=function()return actorLoaded end
bed.isValid=function()return bedLoaded end
world.getCellByName=function(name)assert(name==cfg.cell);return cell end
function cell:getAll(kind)
    if kind==types.NPC then actorLoaded=true
    else assert(kind==types.Activator);bedLoaded=true end
end
function self:hasScript()return scriptAttached end
function self:addScript(script)
    assert(script=='scripts/Requiem/illusion_control_actor.lua' and not scriptAttached)
    scriptAttached=true
end
function self:sendEvent(event,data)
    assert(event=='RequiemNightRestPrepare')
    requests=requests+1
    routine.prepare(data.night,controlled)
end
local homeSpot=vec(-20,92,-120)
local sleeping=entry
local function outsideUpdate()
    active=false;world.players[1].cell=outside;global.engineHandlers.onUpdate()
end
local function enterHouse()
    active=true;world.players[1].cell=cell;global.engineHandlers.onUpdate();routine.active(controlled)
end
routine.load(nil);self.position=homeSpot;playing=false
now=94;outsideUpdate();outsideUpdate()
assert(scriptAttached and bedLoaded and requests==1 and #queue==1)
drain();assert((self.position-sleeping):length()==0)
assert(not playing and not routine.source())
routine.load(routine.save());enterHouse()
local directEpisode=assert(routine.source())
assert(playing and clock==1 and #queue==0 and #packages==2)
routine.inactive();outsideUpdate();routine.load(routine.save());playing=false;enterHouse()
assert(playing and clock==1 and routine.source()==directEpisode and #packages==2)
assert(routine.wake('hostile-hit'));playing=false;step();drain();step()
routine.inactive();outsideUpdate();enterHouse();step()
assert(not playing and not routine.source() and #queue==0 and #packages==1)

-- A still-inactive resident also leaves the mattress if dawn occurs outside.
now=118;outsideUpdate();drain();now=126;outsideUpdate();drain();enterHouse()
assert((self.position-bedside):length()==0 and not playing and not routine.source())
-- Neither a competing package, spell control nor a disabled bed can trigger the shortcut.
now=142;self.position=homeSpot;packages[2]={type='Follow'}
outsideUpdate();enterHouse();assert(#queue==0 and not playing)
packages[2]=nil;controlled=true;outsideUpdate();enterHouse();assert(#queue==0 and not playing)
controlled=false;bed.enabled=false;outsideUpdate();enterHouse();assert(#queue==0 and not playing)
-- Direct arrival from elsewhere has no exterior preparation and must still skip the fall.
bed.enabled=true;routine.active(false);assert(playing and clock==1 and not routine.source())
drain();step();assert((self.position-sleeping):length()==0 and routine.source())
-- Leaving midway through a visible approach completes it while the house is empty.
now=150;step();playing=false;step();drain();step()
now=166;self.position=homeSpot;step();assert(packages[1].type=='Travel')
routine.inactive();outsideUpdate();drain();enterHouse()
assert(routine.source() and playing and clock==1 and #packages==2 and packages[1].type=='Wander')
print('PASS: evening walk, offscreen bed before first home frame, sleep loop on activation, same-night hit/reentry, morning outside, competing owners and direct arrival')

-- Physical placement is shared. Same-frame claims must not both win while
-- the engine still has the NPC's teleport queued.
local motion=require('scripts.Requiem.bed_motion')
local player={cell=cell,isValid=self.isValid,enabled=true}
local refused
function player:sendEvent(name,data)assert(name=='RequiemBedRefused');refused=data end
function player:teleport(_,position)self.position=position end
world.players,world.activeActors={player},{self,player}
bed.scale=1
local movePlayer=global.eventHandlers.RequiemPlayerBedMove
local function enter(north)
    refused=nil
    movePlayer({actor=player,bed=bed,north=north,move='enter'})
end
local function exitBed()movePlayer({actor=player,bed=bed,move='exit'}) end
global.engineHandlers.onLoad(nil)
player.position=motion.aisle(bed,true)
self.position=motion.aisle(bed,false)
assert(motion.atEntry(bed,true,player))
prepareBed(bed,self);assert(section.bed==nil)
assert(prepareBed(bed,player)==nil and section.bed==bed.id)
enter(false);assert(refused and next(global.engineHandlers.onSave())==nil)
place({actor=self,night=rules.night(),move='enter'})
self.position=motion.aisle(bed,false) -- simulate deferred physical move
enter(true);assert(refused.occupied)
clock=clock+cfg.placementTimeoutSeconds
self.position=motion.anchor(bed)
enter(true);assert(refused.occupied)
self.position=homeSpot
enter(true);assert(not refused and (player.position-motion.anchor(bed)):length()==0)
local guest=global.engineHandlers.onSave()
assert(guest[bed.id].bed==bed and guest[bed.id].north)
global.engineHandlers.onLoad(guest)
self.position=bedside;place({actor=self,night=rules.night(),move='enter'})
assert((self.position-bedside):length()==0)
exitBed();assert((player.position-motion.aisle(bed,true)):length()==0 and next(global.engineHandlers.onSave())==nil)
player.position=bedside;enter(false);assert(not refused)
player.position=homeSpot;exitBed();assert(player.position==homeSpot)
bed.scale=1.1;player.position=motion.aisle(bed,false);enter(false);assert(not refused);exitBed()
bed.scale=1;player.position=homeSpot;enter(false);assert(refused)
-- A shortcut stages on the measured aisle before entering. Occupied beds
-- reject it at the origin. Direct entry retains a safe exit across a save.
local function shortcut(move,fit)
    refused=nil
    movePlayer({actor=player,bed=bed,north=false,fit=fit,move=move})
end
self.position=motion.anchor(bed,false)
shortcut('stage');assert(refused.occupied and player.position==homeSpot)
shortcut('mount',{returnPosition=homeSpot});assert(refused.occupied and player.position==homeSpot)
self.position=bedside
shortcut('stage');assert(not refused and motion.atEntry(bed,false,player))
self.position=motion.anchor(bed,false)
enter(false);assert(refused.occupied and next(global.engineHandlers.onSave())==nil)
self.position=bedside
shortcut('stage')
enter(false);assert(not refused);exitBed()
assert((player.position-bedside):length()==0)
player.position=homeSpot
shortcut('mount',{returnPosition=homeSpot});assert(not refused and (player.position-motion.anchor(bed,false)):length()==0)
global.engineHandlers.onLoad(global.engineHandlers.onSave())
exitBed();assert(player.position==homeSpot)
-- Requiem's ordinary knockout remains usable without additional animation sources.
packages={{type='Wander',distance=24,duration=5}}
routine.load(nil);self.position=bedside;anim.hasGroup=function(_,g)return g=='knockout' end
step();step();assert(queue[#queue].vanilla);drain()
assert((self.position-rules.point(bed,cfg.entry)):length()==0)
print('PASS: either aisle, blocked or occupied slot, simultaneous NPC/player claims, current-save owner, external displacement and vanilla fallback')

-- Explicit use is independent of the pilot's identity, clock and house.
routine.load(nil);packages={{type='Wander',distance=24,duration=5}}
local mat={id='roll',recordId='test-roll',enabled=true,isValid=function()return true end,
    position=vec(300,0,13),rotation=rotation,scale=1,cell=cell}
types.NPC={objectIsInstance=function(v)return v==self end}
types.Player={objectIsInstance=function(v)return v==player end}
types.Activator.objectIsInstance=function(v)return v==bed or v==mat end
types.Activator.record=function(v)return {model=v==mat and 'meshes/f/active_de_bedroll.nif' or 'f/furn_com_bed_03.nif'} end
actor.isOnGround=function()return true end
actor.getPathfindingAgentBounds=function()return {halfExtents=vec(24,24,60)} end
local nearby=package.loaded['openmw.nearby']
nearby.COLLISION_TYPE={World=1,Door=2,HeightMap=4}
nearby.castRay=function(from,to)return {hit=to.z<from.z and to.x==from.x and to.y==from.y,hitPos=vec(from.x,from.y,0)} end
self.recordId='visiting NPC';anim.hasGroup=function(_,g)return g~='requiemchairstep4' and g~='requiemstridefloor0' end
self.position=motion.aisle(mat,false);player.position=homeSpot
now=12
assert(routine.request({bed=mat,north=false,wakeOnFootsteps=false},false))
assert(not routine.request({bed=mat},false) and self.aiEnabled==false and routine.usingBed())
drain();step();step();drain();clock=1;step();step()
local sleepingEpisode=assert(routine.source())
assert(not routine.hearsFootsteps() and motion.group(false,mat)=='requiemgroundsouth')
local beforeHammock=sleepRolls
assert(motion.pickSleepVariant(nil,{kind='hammock'})==1 and motion.pickSleepVariant(nil,{kind='high'})==1 and motion.pickSleepVariant(nil,{kind='climb'})==1)
assert(sleepRolls==beforeHammock,'hammocks retain their prior pose without consuming a roll')
routine.inactive();routine.load(routine.save());routine.active(false)
now=38;assert(routine.source()==sleepingEpisode)
assert(routine.wake('requested') and not routine.source() and speed==1)
assert(routine.wake('hostile-hit') and speed==cfg.attackedRiseSpeed)
playing=false;step();drain();step()
assert(not routine.usingBed() and self.aiEnabled and (self.position-motion.aisle(mat,false)):length()==0)
self.position=motion.aisle(mat,true)
assert(routine.request({bed=mat,north=true,wakeOnFootsteps=true},false))
drain();step();step();drain();clock=1;step();step()
assert(routine.source()~=sleepingEpisode and routine.hearsFootsteps())
assert(routine.wake('footsteps') and speed==1 and not routine.source())
print('PASS: assigned floor bedding, two approaches, grounded support, current-save episode, ignore/hear, natural rise accelerated mid-motion, AI release')

-- Now install the shared standing clips in this fixture and exercise the
-- real local cue, the global next-update commit, cancellation and resume.
local sim=1000
package.loaded['openmw.core'].getSimulationTime=function()return sim end
meta.__mul=function(a,k)return vec(a.x*k,a.y*k,a.z*k)end
meta.__div=function(a,k)return a*(1/k)end
rotation.getYaw=function()return 0 end
rotation.inverse=function()return rotation end
do
    local sample={kind='ground',contact=0}
    local surface=motion.surface(mat,false,sample)
    local probe={position=surface}
    local onGround=actor.isOnGround
    local function observe()return motion.refine(mat,false,probe,sample,.04,true)end
    for _=1,4 do
        local confirmed,contact=observe()
        assert(not confirmed and contact==0,'grounded tentative height must be available during settling')
    end
    actor.isOnGround=function()return false end
    local confirmed,contact=observe()
    assert(not confirmed and contact==nil and not sample.samplePos)
    actor.isOnGround=onGround
    probe.position=surface+vec(100,0,0)
    confirmed,contact=observe()
    assert(not confirmed and contact==nil,'outside the bed cannot authorize a tentative step')
    probe.position=surface
    local samples=require('scripts.Requiem.balance_config').furnitureStep.settleFrames
    for _=1,samples do assert(not observe(),'lost support must restart the confirmation window') end
    assert(observe(),'continuous grounded samples should confirm support')
end
local util=package.loaded['openmw.util']
util.normalizeAngle=function(a)return a end
util.clamp=function(n,lo,hi)return math.max(lo,math.min(hi,n))end
self.rotation=rotation
self.isActive=function()return true end
anim.hasGroup=function()return true end
anim.hasAnimation=function()return true end
local cue
function self:sendEvent(name,data)assert(name=='RequiemBedWillPlace');cue=data end
local function atMat(north)
    routine.load(nil);global.engineHandlers.onLoad(nil);queue={};cue=nil
    self.position=motion.aisle(mat,north);packages={{type='Wander',distance=24,duration=5}}
    assert(routine.request({bed=mat,north=north==true},false))
    assert(routine.save().phase=='turn' and not routine.source())
    routine.update(.02,false);assert(queue[1].matchPose)
    drain();assert(cue and self.position~=cue.root)
end
atMat()
routine.willPlace(cue)
assert(routine.wake('hostile-hit'));drain()
sim=sim+.02;global.engineHandlers.onUpdate()
assert((self.position-motion.aisle(mat,false)):length()==0)
local progress=0
anim.getCompletion=function()return progress end
atMat(true)
routine.willPlace(cue);global.engineHandlers.onUpdate()
assert((self.position-motion.aisle(mat,true)):length()==0)
sim=sim+.02;global.engineHandlers.onUpdate()
assert((self.position-cue.root):length()==0)
for _=1,12 do routine.update(.02,false) end
assert(routine.save().phase=='step' and not routine.source())
routine.load(routine.save());routine.inactive();assert(routine.save().phase=='step')
routine.update(.02,false);progress=1
for _=1,80 do routine.update(.02,false) end
drain();assert(routine.save().phase=='lying' and not routine.source())
clock=1;routine.update(.02,false)
assert(routine.source() and routine.wake('hostile-hit') and speed==cfg.attackedRiseSpeed)
print('PASS: bed pose cue and reservation commit, interrupted transfer, last step across load, sleep confirmation and hit')

-- Retain the bed claim until the matched exit moves the capsule. Reloading
-- between the local cue and the deferred global commit must replay that cue.
playing=false;progress=1;routine.update(.02,false)
assert(routine.save().phase=='exit' and routine.usingBed() and not self.aiEnabled)
drain();assert(cue.exiting and cue.bed==mat and self.position~=cue.root)
routine.willPlace(cue)
local duringTransfer=routine.save()
local claims=global.engineHandlers.onSave()
assert(duringTransfer.armed and claims[mat.id].actor==self)
global.engineHandlers.onLoad(claims);routine.load(duringTransfer);routine.inactive()
routine.update(.02,false);drain();assert(cue.exiting)
routine.willPlace(cue)
global.engineHandlers.onUpdate();assert(self.position~=cue.root)
sim=sim+.02;global.engineHandlers.onUpdate()
assert(self.position==cue.root and global.engineHandlers.onSave()[mat.id]==nil)
progress=0;routine.update(.02,false)
local landing=routine.save()
assert(landing.bridge.stride.group=='requiemstridefloor0' and not self.aiEnabled)
routine.load(landing);routine.inactive();routine.update(.02,false)
progress=1
for _=1,100 do
    routine.update(.02,false)
    if not routine.activity() then break end
end
assert(not routine.activity() and self.aiEnabled and #packages==1 and #queue==0)
print('PASS: NPC rise holds AI, matches a single floor transfer across load and releases the native stride at the aisle')

-- Third-person body proportions change the horizontal distance to the last
-- bed key independently of its height above the floor.
types.NPC.races={records={qa={weight={female=.8},height={female=1.2}}}}
types.NPC.record=function()return {race='qa',isMale=false} end
self.scale=1.25
local key=motion.standingKey(mat,true,self,{kind='ground',contact=0})
assert((key-self.position-vec(0,54,-16.5)):length()<.001)
print('PASS: last standing key uses the independent race weight, height and placed scale')

-- The native route may insert AvoidDoor above our Travel while opening an
-- interior door. It must not end the bed assignment or erase foreign control.
routine.load(nil);packages={{type='Wander',distance=24,duration=5}};queue={}
self.scale=1;self.position=vec(550,0,0);now=22
anim.hasGroup=function(_,g)return g~='requiemchairstep4' and g~='requiemstridefloor0' end
nearby.findPath=function()return 'success',{}end
nearby.FIND_PATH_STATUS={Success='success'}
local floorRay=nearby.castRay
nearby.castRay=function(from,to)return {hit=to.z<from.z and to.x==from.x and to.y==from.y,hitPos=vec(from.x,from.y,0)}end
assert(routine.request({bed=mat,schedule='door-night',north=false},false))
assert(routine.save().phase=='walk')
meta.__index.dot=function(a,b)return a.x*b.x+a.y*b.y+a.z*b.z end
local door={cell=cell,recordId='bedroom',id='bedroom',closed=true,locked=true,enabled=true,position=vec(450,0,0),
 rotation=setmetatable({},{__mul=function(_,p)return vec(p.y,p.x,p.z)end}),isValid=function()return true end}
local activations=0
door.activateBy=function(_,who)assert(who==self);activations=activations+1;door.closed=not door.closed end
types.Door={objectIsInstance=function(o)return o==door end,isTeleport=function()return false end,isClosed=function(o)return o.closed end,isOpen=function(o)return not o.closed end}
types.Lockable={isLocked=function(o)return o.locked end,getTrapSpell=function(o)return o.trap end}
nearby.castRay=function(from,to)return {hit=self.position.x>door.position.x,hitObject=door,hitPos=from+vec(-100,0,0)}end
step();assert(queue[#queue].door==door and queue[#queue].key=='door-night' and activations==0)
queue={};door.trap='trap';step();assert(#queue==0 and activations==0);door.trap=nil
routine.load(routine.save());door.locked=false;step();assert(activations==1)
door.closed=false
local travelPackage=packages[1];assert(travelPackage.type=='Travel')
local avoid={type='AvoidDoor'};table.insert(packages,1,avoid)
step();assert(routine.save().phase=='walk' and packages[1]==avoid and packages[2]==travelPackage)
routine.load(routine.save());step();assert(routine.save().phase=='walk' and packages[2]==travelPackage)
assert(activations==1,'do not close while still outside')
self.position=vec(350,0,0);step();assert(activations==2 and door.closed,'close behind the cleared capsule')
step();assert(activations==2,'finished crossing must not toggle again')
local combat={type='Combat'};table.insert(packages,1,combat)
step();assert(not routine.activity() and packages[1]==combat and packages[2]==avoid and #packages==3)
-- AvoidDoor alone never grants permission to begin a new bed routine.
assert(not routine.request({bed=mat,schedule='door-night'},false))
nearby.castRay=floorRay
print('PASS: bedroom request on the physical route, trap refusal, unlocked activation, owned AvoidDoor across load and foreign Combat preservation')
