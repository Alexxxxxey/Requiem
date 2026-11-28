-- Four explicit households use the real planner, geometry and furniture owner.
local cfg=require('scripts.Requiem.balance_config').nightRest
local registry=require('scripts.Requiem.settlement_schedule')
local expected={
    [0x009167]={0x0076e3,0x0076e4}, [0x03d0cc]={0x03d056,0x03d0aa},
    [0x0139cd]={0x0139a4,0x013a17}, [0x02ddd0]={0x0437af,0x02dea7},
}
local meta={}
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},meta)end
meta.__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
meta.__sub=function(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
meta.__mul=function(a,n)return vec(a.x*n,a.y*n,a.z*n)end
meta.__index={length=function(a)return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)end}
local function rotate(yaw)
    return setmetatable({yaw=yaw,getYaw=function(self)return self.yaw end},{__mul=function(a,b)
        if not b.x then return rotate(a.yaw+b.yaw) end
        return vec(math.cos(a.yaw)*b.x-math.sin(a.yaw)*b.y,math.sin(a.yaw)*b.x+math.cos(a.yaw)*b.y,b.z)
    end})
end
local rotation=rotate(0)
local clock,hour=0,23
local tasks,objects={},{}
-- Other placed beds in the same room also resolve through the native FormId
-- lookup. Their identity must never make an exact correction match this bed.
for index in pairs(cfg.bedDirections) do
    objects[index]={id=index,isValid=function()return true end}
end
local world={players={},activeActors={},getObjectByFormId=function(form)return assert(objects[form.index],form.index)end,
    getExteriorCell=function()return {}end}
local function actor(index,name,cell)
    return {id=index,recordId=name,enabled=true,cell=cell,position=vec(500,500,0),
        isValid=function()return true end,hasScript=function()return true end,
        sendEvent=function(_,name,data)if name=='RequiemSettlementTask' then tasks[index]=data end end,
        teleport=function(self,room,position)self.cell=room;self.position=position end}
end
package.loaded['openmw.core']={getFormId=function(_,i)return {index=i} end,
    getSimulationTime=function()return clock end,getGameTime=function()return hour*3600 end,
    weather={getCurrent=function()end}}
package.loaded['openmw.world']=world
package.loaded['openmw.util']={vector3=vec,transform={rotateZ=rotate}}
package.loaded['openmw.types']={Actor={isDead=function(a)return a.dead end},
    Activator={objectIsInstance=function(a)return a.model~=nil end,record=function(a)return {model=a.model}end},
    NPC={objectIsInstance=function(a)return not a.model end},Player={objectIsInstance=function()return false end},
    Static={},Door={},Lockable={}}
package.loaded['openmw.interfaces']={Activation={addHandlerForType=function()end}}
package.loaded['openmw.storage']={LIFE_TIME={Temporary=2},globalSection=function()return {setLifeTime=function()end}end}
local motion=require('scripts.Requiem.bed_motion')
local owner=dofile('scripts/Requiem/night_rest_global.lua')
local planner=dofile('scripts/Requiem/settlement_schedule_global.lua')
local families=0
for index,binding in pairs(cfg.sharedBeds) do
    families=families+1
    local indices=assert(expected[index])
    local room={name=binding.cell}
    local town=registry.get(index==0x02ddd0 and 'vivec' or 'ald_ruhn')
    local roster=town.roster;town.roster=indices
    local bed={id=index,recordId='shared-'..index,enabled=true,cell=room,position=vec(0,0,0),rotation=rotation,
        model=index==0x0139cd and 'f/active_de_bed_20.nif' or 'f/active_de_bed_06.nif',
        owner={recordId=index==0x0139cd and binding.occupants[2] or index==0x02ddd0 and binding.occupants[2] or binding.occupants[1]},
        isValid=function()return true end}
    local first,second=actor(indices[1],binding.occupants[1],room),actor(indices[2],binding.occupants[2],room)
    local guest=actor('visitor','visitor',room)
    objects[index],objects[indices[1]],objects[indices[2]]=bed,first,second
    world.players={{cell=room}};world.activeActors={first,second,guest}
    assert(motion.capacity(bed)==2 and motion.sharing(bed)==binding)
    local clone=setmetatable({id='copy'},{__index=bed})
    assert(motion.capacity(clone)==1,'sharing must be tied to the placed reference')
    assert(not motion.accepts(bed,guest,1) and not motion.accepts(bed,guest,2))
    assert(not motion.accepts(bed,first,2) and not motion.accepts(bed,second,1))
    assert(motion.sides(bed,true,1)[1]==false and motion.sides(bed,false,2)[1]==true)
    local left,right=motion.anchor(bed,false,{berth=1}),motion.anchor(bed,true,{berth=2})
    assert(left.z==right.z and (right-left):length()>2*cfg.restingHalfWidth)
    assert((motion.anchor(bed,false,{berth=2})-right):length()==0,'approach cannot change the assigned half')
    if binding.exitAlong then
        local entry=motion.aisle(bed,false,{berth=1})
        local exit=motion.aisle(bed,false,{berth=1,exiting=true})
        assert(math.abs((exit-entry):length()-math.abs(binding.exitAlong))<.001 and entry.z==exit.z)
        assert((motion.anchor(bed,false,{berth=1,exiting=true})-left):length()==0,'exit clearance must not move the sleeper')
    end
    for berth,n in ipairs(indices) do
        local row=town.residents[n]
        assert(row.id==binding.occupants[berth] and row.home==room.name and row.bed==index and row.bedBerth==berth)
        for day=0,9 do
            local place,kind,target=town.goal(row,'night',false,false,day*24+23)
            assert(place==room.name and kind=='bed')
            assert((berth==1 and target==index) or (berth==2 and target[1]==index and target[2]==2))
        end
    end
    tasks={};planner.engineHandlers.onLoad();planner.engineHandlers.onUpdate(1)
    for berth,n in ipairs(indices) do
        local task=assert(tasks[n],binding.occupants[berth])
        assert(task.kind=='bed' and task.furniture==bed and (task.berth or 1)==berth)
    end
    local function settle(who,berth,token)
        owner.eventHandlers.RequiemNightRestPlace({actor=who,bed=bed,assigned=true,move='settle',
            north=berth==1,fit={berth=berth},token=token,matchPose=true})
    end
    owner.engineHandlers.onLoad()
    settle(second,2,'second');settle(first,1,'first')
    clock=clock+1;owner.engineHandlers.onUpdate()
    assert((first.position-left):length()==0 and (second.position-right):length()==0)
    local saved=owner.engineHandlers.onSave()
    assert(saved[bed.id].actor==first and saved[motion.slotKey(bed,2)].actor==second)
    owner.engineHandlers.onLoad(saved)
    settle(guest,2,'guest');settle(first,2,'wrong-half')
    assert(owner.engineHandlers.onSave()[motion.slotKey(bed,2)].actor==second)
    owner.eventHandlers.RequiemNightRestPlace({actor=first,bed=bed,assigned=true,move='exit',fit={berth=1},token='stale'})
    assert(owner.engineHandlers.onSave()[bed.id].actor==first)
    owner.eventHandlers.RequiemNightRestPlace({actor=first,bed=bed,assigned=true,move='exit',fit={berth=1},token='first'})
    assert(owner.interface.available(bed,first,1) and not owner.interface.available(bed,first,2))
    assert(owner.engineHandlers.onSave()[motion.slotKey(bed,2)].actor==second)
    assert(not owner.interface.available(bed,guest,1),'a vacant half remains assigned to its spouse')
    second.dead=true;world.activeActors={first,guest}
    assert(not owner.interface.available(bed,guest,2),'a dead spouse does not grant sharing to a stranger')
    town.roster=roster
end
assert(families==4)
local vivec=registry.get('vivec')
local dralor=vivec.residents[0x0437af]
assert(dralor.role~='protected' and vivec.residents[0x0450aa].role=='protected')
assert(not registry.nextHop(vivec,dralor.day,dralor.home))
assert(registry.nextHop(vivec,dralor.day,dralor.home,nil,dralor.homePassages).to=='vivec, redoran treasury')
assert(not vivec.places['vivec, redoran treasury'].transit,'household access must not make the treasury public')
for _,town in ipairs({registry.get('ald_ruhn'),vivec}) do
    for _,row in pairs(town.residents) do
        if row.id=='goras andrelo' or row.id=='mivanu andrelo' or row.id=='arns saren' or row.id=='toris saren' then
            assert(not row.bedBerth)
        end
    end
end
print('PASS four explicit pairs, ten nights, actual planner permission/task propagation, two same-height lanes, exact reference, assigned sides, concurrent placement, current save, independent wake and unrelated treasury residents')

-- A native daytime package still has to complete the shared resident's trip
-- from the bedroom before handing control back to native AI.
local town=registry.get('ald_ruhn')
local row=town.residents[0x3d056]
local edge=assert(registry.nextHop(town,row.home,row.day))
local home,day=objects[0x3d056].cell,{name=row.day}
local function door(index,cell,dest)
    local value={id=index,recordId='door',cell=cell,dest=dest,enabled=true,position=vec(0,0,0),isValid=function()return true end}
    objects[index]=value;return value
end
local front=door(edge.door,home,day)
door(edge.back,day,home)
local types=package.loaded['openmw.types']
for key,value in pairs({objectIsInstance=function(o)return o.recordId=='door' end,isTeleport=function()return true end,
    destCell=function(o)return o.dest end,destPosition=function()return vec(0,0,0)end,destRotation=function()return rotation end}) do
    types.Door[key]=value
end
types.Lockable.isLocked=function()return false end
local oldRoster=town.roster;town.roster={0x3d056}
world.players={{cell=home}};world.activeActors={}
hour=7;tasks={};planner.engineHandlers.onLoad();planner.engineHandlers.onUpdate(1)
local task=assert(tasks[0x3d056])
assert(task.kind=='door' and task.door==front,'native day control must wait for the return journey')
objects[0x3d056].position=task.point
planner.eventHandlers.RequiemSettlementArrival({actor=objects[0x3d056],index=0x3d056,key=task.key,door=front})
assert(objects[0x3d056].cell==day,'native day arrival must cross the bedroom teleport')
clock=clock+10;planner.engineHandlers.onUpdate(1)
assert(tasks[0x3d056].kind=='native')
town.roster=oldRoster;hour=23
print('PASS actual native-day return door, arrival revalidation and native handoff at the original work cell')

local tulsBed={id=0x03f7a8,recordId='tuls-bed',enabled=true,cell={name='ald-ruhn, temple'},
    position=vec(0,0,0),rotation=rotation,model='f/active_de_bed_16.nif',isValid=function()return true end}
objects[tulsBed.id]=tulsBed
local other=setmetatable({id='unreviewed-bed'},{__index=tulsBed})
assert(math.abs(motion.anchor(tulsBed,false).x+18)<.001 and math.abs(motion.anchor(other,false).x-18)<.001)
for _,north in ipairs({false,true}) do
    local head=motion.rotation(tulsBed,north)*vec(north and 60 or -60,0,0)
    assert(head.x<0,'both entry clips must put the head at the placed pillows')
    assert(motion.surface(tulsBed,north).z==motion.surface(other,north).z)
end
assert(motion.capacity(tulsBed)==1 and motion.capacity(other)==1)
local placedCorrections={
    [0x020510]={'ald-ruhn, tuveso beleth: smith','f/active_de_bed_24.nif'},
    [0x02047a]={"ald-ruhn, boldrisa andrano's house",'f/active_de_bed_26.nif'},
    [0x0204cd]={'ald-ruhn, morvayn quarters','f/active_de_bed_07.nif'},
    [0x0204ce]={'ald-ruhn, morvayn quarters','f/active_de_bed_07.nif'},
    [0x010b5b]={"ald velothi, ienas arvel's shack",'f/active_de_bed_29.nif'},
    [0x067d17]={'ald velothi, outpost','f/active_de_bed_24.nif'},
    [0x00716f]={'ald-ruhn, guild of mages','f/active_de_bed_16.nif'},
    [0x066db7]={'imperial prison ship','f/active_de_bed_30.nif'},
    [0x03500c]={'vivec, canon quarters','f/active_de_bed_16.nif'},
}
for index,data in pairs(placedCorrections) do
    local placed={id=index,recordId='pillow-'..index,enabled=true,cell={name=data[1]},
        position=vec(0,0,0),rotation=rotation,model=data[2],isValid=function()return true end}
    objects[index]=placed
end
for index in pairs(placedCorrections) do
    local placed=objects[index]
    for _,north in ipairs({false,true}) do
        local head=motion.rotation(placed,north)*vec(north and 60 or -60,0,0)
        assert(head.x<0,'each reviewed placed pillow correction must affect both clips')
    end
end
print('PASS Tuls Valen placed pillow direction, mirrored pelvis anchor, both entry headings, unchanged height and other references')

-- A baked reversed model already carries the head end and pelvis offset.
-- Applying the old placed 180-degree setting again would undo both.
local integrated={id=tulsBed.id,recordId='integrated-tuls',enabled=true,cell=tulsBed.cell,
    position=tulsBed.position,rotation=rotation,
    model='requiem/furniture/beds/req_bed_pillow_de16_reverse.nif',isValid=function()return true end}
local legacy=motion.surface(tulsBed,false)
local baked=motion.surface(integrated,false)
assert(math.abs(legacy.x-baked.x)<.001 and math.abs(legacy.y-baked.y)<.001,'baked pelvis offset must retain placed direction')
for _,north in ipairs({false,true})do
    local head=motion.rotation(integrated,north)*vec(north and 60 or -60,0,0)
    assert(head.x<0,'built-in pillow direction must not be rotated twice')
end
print('PASS integrated reversed head/anchor does not double-apply placed direction')

-- The local controller must retain the assigned side even when the NPC starts
-- closer to its partner's aisle, and through a current-format save/load.
local self=objects[0x76e4]
self.dead=false;self.object=self;self.isActive=function()return false end
self.enableAI=function()end
package.loaded['openmw.self']=self
package.loaded['openmw.nearby']={}
package.loaded['openmw.animation']={PRIORITY={Scripted=13}}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end}
local actorType=package.loaded['openmw.types'].Actor
actorType.canMove=function()return true end
actorType.stats={dynamic={fatigue=function()return {current=100}end}}
package.loaded['openmw.interfaces'].AI={forEachPackage=function()end,filterPackages=function()end}
local emitted
package.loaded['openmw.core'].sendGlobalEvent=function(_,data)emitted=data end
local routine=require('scripts.Requiem.night_rest_actor')
assert(not routine.request({bed=objects[0x9167],berth=1,schedule='test',settled=true},false))
assert(routine.request({bed=objects[0x9167],berth=2,north=false,schedule='test',settled=true},false))
local saved=routine.save()
assert(saved.assignment.north==true and saved.assignment.fit.berth==2 and emitted.north==true)
routine.load(saved)
assert(routine.save().assignment.north==true and routine.save().assignment.fit.berth==2)
assert(routine.leaveScheduled() and emitted.move=='exit' and emitted.fit.exiting)
print('PASS actual local schedule admission, fixed partner side, offscreen placement event and current-save assignment')

-- A resident placed while unloaded may need the opposite bedside when the
-- room activates. Changing the clip also has to replace the root/heading.
local oldCell,oldPosition=self.cell,self.position
self.cell=tulsBed.cell
assert(routine.request({bed=tulsBed,north=true,schedule='refit',settled=true},false))
local asleep=routine.save();asleep.phase='asleep';asleep.pose=true
routine.load(asleep)
self.isActive=function()return true end
local oldFit,oldEdge=motion.fit,motion.clearEdge
motion.fit=function()return {contact=0}end
motion.clearEdge=function(_,north)return not north end
local animation=package.loaded['openmw.animation']
animation.hasGroup=function()return true end;animation.isPlaying=function()return true end;animation.cancel=function()end
package.loaded['openmw.interfaces'].AI.startPackage=function()end
package.loaded['openmw.interfaces'].AnimationController={playBlendedAnimation=function()end}
emitted=nil;routine.active(false)
assert(routine.save().assignment.north==false)
assert(emitted and emitted.move=='settle' and emitted.north==false,
    'offscreen side refitting must update physical placement before resuming sleep')
local centered={id='offscreen-centered-bed',recordId='offscreen-centered-bed',enabled=true,
    cell={name='centered test bedroom'},position=vec(0,0,0),rotation=rotation,
    model='f/active_de_bed_01.nif',isValid=function()return true end}
self.cell=centered.cell;self.position=motion.anchor(centered,false,{contact=0})
asleep.phase='settling';asleep.pose=true;asleep.group=motion.group(false,centered,self,{contact=0})
asleep.assignment.bed=centered;asleep.assignment.north=true;asleep.assignment.offscreen=true
asleep.assignment.fit={contact=0}
routine.load(asleep);emitted=nil;routine.active(false)
assert(emitted and emitted.move=='settle' and emitted.north==false,
    'matching default clip and centred anchor cannot prove the unloaded heading matches')
routine.load()
motion.fit=function(_,_,_,_,along,_,berth)return {contact=0,aisleAlong=along,berth=berth}end
motion.clearEdge=function(_,north,_,fit)return not north and fit.aisleAlong==-24 end
assert(routine.request({bed=centered,north=false,schedule='offset',settled=true},false),
    'NPC entry must try the existing aisle offsets when the central bedside is blocked')
assert(routine.save().assignment.fit.aisleAlong==-24 and emitted.fit.aisleAlong==-24)
local offsetSave=routine.save();routine.load(offsetSave)
assert(routine.save().assignment.fit.aisleAlong==-24,'the selected aisle offset survives a current save')
motion.fit,motion.clearEdge=oldFit,oldEdge
routine.load();self.cell=oldCell;self.position=oldPosition;self.isActive=function()return false end
print('PASS offscreen sleeper reactivation refits the clip and physical heading together')

-- A far bedroom must not start every attached NPC script merely because
-- the player is elsewhere in the same town. Prepare it near its real door.
local savedRoster=town.roster
town.roster={0x76e3,0x76e4};world.activeActors={};tasks={}
local temple={name='ald-ruhn, temple'}
world.players={{cell=temple,position=vec(0,0,0)}}
planner.engineHandlers.onLoad();clock=clock+10;planner.engineHandlers.onUpdate(1)
assert(next(tasks)==nil)
assert(planner.engineHandlers.onSave().journeys[0x76e3].deferred and planner.engineHandlers.onSave().journeys[0x76e4].deferred)
local quiet=planner.engineHandlers.onSave()
planner.engineHandlers.onLoad(quiet);clock=clock+10;planner.engineHandlers.onUpdate(1)
assert(next(tasks)==nil and planner.engineHandlers.onSave().journeys[0x76e3].deferred,
    'a quiet intent must remain quiet across a current save')
local manor='ald-ruhn, manor district'
local frontage
for _,link in ipairs(town.links[manor]) do if link.to=='ald-ruhn, sarethi manor' then frontage=link;break end end
assert(frontage and frontage.approach)
local links=town.links[manor];town.links[manor]={frontage}
local distance=require('scripts.Requiem.balance_config').settlementSchedule.preloadDoorDistance
local q=frontage.approach
world.players[1]={cell={name=manor},position=vec(q[1]+distance+1,q[2],q[3])}
planner.engineHandlers.onLoad();clock=clock+10;planner.engineHandlers.onUpdate(1)
assert(next(tasks)==nil,'a far door must not wake its residents')
world.players[1].position=vec(q[1]+distance-1,q[2],q[3])
clock=clock+10;planner.engineHandlers.onUpdate(1);clock=clock+10;planner.engineHandlers.onUpdate(1)
assert(tasks[0x76e3].kind=='bed' and tasks[0x76e4].kind=='bed','both berths must prepare before entering a nearby home')
assert(tasks[0x76e3].settled and tasks[0x76e4].settled,'an overdue quiet bedroom must catch up on materialisation')
local journeys=planner.engineHandlers.onSave()
tasks={};world.players[1]={cell=temple,position=vec(0,0,0)}
planner.engineHandlers.onLoad(journeys);clock=clock+10;planner.engineHandlers.onUpdate(1)
assert(next(tasks)==nil,'loading pending remote beds must not wake their whole building')
town.links[manor]=links

-- Once a visible route has started, it still completes after the player
-- leaves: lazy materialisation must not freeze a resident at the door.
town.roster={0x3d056};world.players[1]={cell=day,position=vec(0,0,0)};tasks={}
planner.engineHandlers.onLoad();clock=clock+10;planner.engineHandlers.onUpdate(1)
local departing=assert(tasks[0x3d056]);assert(departing.kind=='door')
world.players[1]={cell=temple,position=vec(0,0,0)}
objects[0x3d056].position=departing.point
clock=clock+10;planner.engineHandlers.onUpdate(1)
assert(tasks[0x3d056].kind=='door')
planner.eventHandlers.RequiemSettlementArrival({actor=objects[0x3d056],index=0x3d056,key=departing.key,door=departing.door})
assert(objects[0x3d056].cell==home)
clock=clock+10;planner.engineHandlers.onUpdate(1)
assert(tasks[0x3d056].kind=='bed','an already dispatched journey must finish with its bed handoff')
town.roster=savedRoster
print('PASS far-room deferral, physical door distance, both preloaded partners, quiet reload and continued offscreen journey')
