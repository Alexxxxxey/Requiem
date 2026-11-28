local plan=require('scripts.Requiem.settlement_schedule')
local cfg=require('scripts.Requiem.balance_config').settlementSchedule
local count,intro=0,0
for _,row in pairs(plan.residents) do count=count+1;if row.role=='intro' then intro=intro+1 end end
assert(count==29 and intro==2)
assert(plan.period(5.999)=='night' and plan.period(6)=='morning' and plan.period(13)=='afternoon')
assert(plan.period(18)=='evening' and plan.period(22)=='night')
local _,d=plan.period(25);assert(d==0)
for _,period in ipairs({'morning','afternoon','evening','night'}) do
    for _,storm in ipairs({true,false}) do
        local occupied={}
        for _,row in pairs(plan.residents) do
            local place,kind,target=plan.goal(row,period,false,storm)
            assert(place=='street' or plan.places[place])
            if kind=='chair' or kind=='bed' then
                assert(type(target)=='number' and (not occupied[target] or plan.seatOptions(plan.places[place],target)),row.id)
                occupied[target]=true
            end
        end
    end
end
-- Every free civilian gets both kinds of outings across a full rotation.
-- A street homeowner also spends some time at home on every fair day.
local visits={}
for day=0,9 do
    local atHome={}
    for slot=0,47 do
        local hours=day*24+slot/2
        local period=plan.period(hours)
        local seats,customers={},0
        for index,row in pairs(plan.residents) do
            local place,kind,target=plan.goal(row,period,false,false,hours)
            if kind=='chair' then assert(target and (not seats[target] or plan.seatOptions(plan.places[place],target)),row.id);seats[target]=true end
            if period=='morning' or period=='afternoon' then
                if place==row.home then atHome[index]=true end
                if kind=='shop' or target==plan.places.tradehouse.guestSeat then
                    visits[index]=visits[index] or {}
                    visits[index][kind]=true
                    assert(place=='tradehouse')
                    if kind=='shop' then customers=customers+1;assert(target==plan.places.tradehouse.counter) end
                    local wetPlace,wetKind=plan.goal(row,period,false,true,hours)
                    assert(wetKind~='shop' and (row.role=='visitor' or wetPlace~='tradehouse'))
                end
            end
        end
        assert(customers<=1)
    end
    for index,row in pairs(plan.residents) do
        if row.role=='streetResident' then assert(atHome[index],row.id) end
    end
end
for index,row in pairs(plan.residents) do
    if row.role=='streetResident' or row.role=='houseResident' or row.role=='visitor' then
        assert(visits[index].chair and visits[index].shop,row.id)
    else assert(not visits[index],row.id) end
end
local r=plan.residents
local function goal(i,p,q,storm,place,kind)
    local a,b=plan.goal(r[i],p,q,storm)
    assert(a==place and b==kind,r[i].id..' '..a..' '..b)
end
goal(0x1f7c1,'night',false,false,'indrele','bed')
goal(0x1f7c1,'morning',false,true,'indrele','chair')
goal(0x1f7c4,'night',true,true,'street','quest')
goal(0x7547e,'afternoon',false,false,'street','post')
goal(0x4219c,'night',false,true,'street','post')
goal(0x4219b,'night',false,false,'tradehouse','chair')
goal(0x4ea86,'night',false,false,'terurise','pilot')
local q={isRunning=true,variables={due=46,initialized=1,deposited=0,outing=0}}
assert(not plan.lookoutReserved(q,40) and plan.lookoutReserved(q,45) and not plan.lookoutReserved(q,58))
q.variables.deposited=1;q.variables.outing=1;assert(plan.lookoutReserved(q,46))
q.variables.outing=0;assert(not plan.lookoutReserved(q,46))
local hour=23
local function vec(x)
    return setmetatable({x=x,length=function(v)return math.abs(v.x)end},{__sub=function(a,b)return vec(a.x-b.x)end})
end
local cell={name='Seyda Neen',isExterior=true}
local actor={position=vec(0),cell=cell,object={},isActive=function()return true end}
local travel,events,foreign={}, {}, false
local api={getObjectByFormId=function(n)if n==0x50ed1 then return actor end end}
local core={getGameTime=function()return hour*3600 end,getSimulationTime=function()return 100 end,
    getFormId=function(_,i)return i end,sendGlobalEvent=function(_,data)events[#events+1]=data end}
actor.recordId='arrille'
assert(plan.shopClosed(actor,api,core));assert(not plan.shopClosed({recordId='arrille'},api,core))
hour=12;assert(not plan.shopClosed(actor,api,core));hour=23
package.loaded['openmw.self']=actor
package.loaded['openmw.core']=core
package.loaded['openmw.types']={Actor={isDead=function()return false end,canMove=function()return true end}}
package.loaded['openmw.interfaces']={AI={isFleeing=function()return false end,
    forEachPackage=function(cb)if foreign then cb({type=type(foreign)=='string' and foreign or 'Follow'})end;for _,p in ipairs(travel)do cb(p)end end,
    startPackage=function(p)assert(p.cancelOther==false);travel[#travel+1]=p end,
    filterPackages=function(keep)for i=#travel,1,-1 do if not keep(travel[i]) then table.remove(travel,i) end end end}}
package.loaded['openmw.nearby']={}
package.loaded['openmw.util']={}
local controller=dofile('scripts/Requiem/settlement_schedule_actor.lua')
local h,e=controller.engineHandlers,controller.eventHandlers
local task={key='home',index=0x1f7c1,source='street',kind='door',point=vec(800),door={},
    period='night',day=0,after=22.25}
e.RequiemSettlementTask(task);assert(#travel==1 and #events==0)
foreign=true;h.onUpdate(2);assert(#travel==0 and #events==0)
foreign=false;h.onUpdate(2);assert(#travel==1)
foreign='AvoidDoor';h.onUpdate(2);assert(#travel==1,'native door avoidance must retain own route')
foreign=false
e.RequiemSettlementDialogue(true);assert(#travel==0)
h.onUpdate(2);assert(#travel==0)
e.RequiemSettlementDialogue(false);h.onUpdate(2);assert(#travel==1)
local s=h.onSave();h.onLoad(s);h.onUpdate(2);assert(#travel==1)
actor.position=vec(800);h.onUpdate(2);assert(#travel==0 and events[1].door==task.door and not events[1].unseen)
actor.position=vec(0);actor.isActive=function()return false end
hour=22.1;e.RequiemSettlementTask(task);assert(#events==1)
hour=23;e.RequiemSettlementTask(task);assert(#events==2 and events[2].unseen)
actor.isActive=function()return true end
e.RequiemSettlementTask({key='watch',source='street',kind='post',duty=true,
    point=vec(0),period='night',day=0})
actor.position=vec(cfg.dutyRadius+1);h.onUpdate(2);assert(#travel==1)
foreign=true;h.onUpdate(2);assert(#travel==0)
print('PASS Seyda Neen roster, four periods, occupancy, storm shelter, quest, service, route and save')

-- Drive the global owner's real dispatch and arrival handlers against one private home.
local home=plan.places.fargoth
local inside={name=home.cell,isExterior=false}
local vacant={isValid=function()return false end}
local function object(record,location)
    return {recordId=record,cell=location,owner={},position=vec(0),enabled=true,isValid=function()return true end}
end
local outer,inner=object('door',cell),object('door',inside)
outer.owner.recordId='fargoth'
local fargoth=object('fargoth',cell)
fargoth.id='placed-fargoth'
local sent,sends,attachments=nil,0,0
fargoth.hasScript=function()return true end
fargoth.addScript=function()attachments=attachments+1 end
fargoth.sendEvent=function(_,_,step)sent=step;sends=sends+1 end
local objects={[0x1f7c4]=fargoth,[home.inner]=inner,[home.outer]=outer}
local doorType={objectIsInstance=function(o)return o==outer or o==inner end,isTeleport=function()return true end,
    destCell=function(o)return o==outer and inside or cell end,destPosition=function()return vec(0) end}
local lockType={isLocked=function(o)return o.locked end,getLockLevel=function(o)return o.level or 0 end,
    getKeyRecord=function(o)return o.key end,getTrapSpell=function(o)return o.trap end,
    lock=function(o,level)o.level,o.locked=level,true end,unlock=function(o)o.locked=false end}
local blankCell={getAll=function()end}
local bed=object('bed',inside)
bed.owner.recordId='fargoth'
objects[home.bed]=bed
package.loaded['openmw.types']={Door=doorType,Lockable=lockType,Actor={isDead=function()return false end},
    NPC={objectIsInstance=function(o)return o==fargoth end},
    Activator={objectIsInstance=function(o)return o==bed end},Static={}}
package.loaded['openmw.util']={vector3=function(x)return vec(x) end}
local world={players={{cell=cell}},activeActors={fargoth},getObjectByFormId=function(i)return objects[i] or vacant end,
    getExteriorCell=function()return blankCell end,getCellByName=function()return blankCell end,
    mwscript={getGlobalScript=function()end}}
package.loaded['openmw.world']=world
local sim=100
core.getSimulationTime=function()return sim end
core.weather={getCurrent=function()end}
local global=dofile('scripts/Requiem/settlement_schedule_global.lua')
local engine=global.engineHandlers
local function tick()
    sim=sim+2
    engine.onUpdate(2)
    for _=1,count do engine.onUpdate(0.001) end
end
local function sleepState(value)
    global.eventHandlers.RequiemSettlementArrival({actor=fargoth,index=0x1f7c4,key=sent.key,resting=value})
end
hour=7
outer.locked,outer.level=true,25
tick();assert(outer.locked)
fargoth.cell=inside;tick();assert(sent.home and not outer.locked)
sleepState(true);assert(outer.locked and outer.level==25)
outer.locked=false
engine.onLoad(engine.onSave());tick();sleepState(true);assert(not outer.locked)
sleepState(false);assert(not outer.locked)
fargoth.cell=cell;tick();assert(outer.locked)
-- An unrelated lock installed while the owner is out is not ours to open.
outer.level=65;fargoth.cell=inside;tick();assert(outer.locked and outer.level==65)
for _,special in ipairs({'key','trap'}) do
    outer.level,outer[special]=25,'foreign'
    engine.onLoad(nil);tick();assert(outer.locked)
    outer[special]=nil
end
outer.locked,outer.level=false,0
fargoth.cell=cell;tick();assert(outer.locked and outer.level==25)
print('PASS private departure, awake home, sleep, wake, picked latch across reload and external lock exceptions')

-- OpenMW can unload a dormant actor's entire script container. Checking or
-- reinstalling its local controller before deciding to send defeats deduplication.
engine.onLoad(nil);world.activeActors={}
fargoth.hasScript=function()return false end
local before=sends
tick();assert(sends==before and attachments==0,'offscreen post should wait for activation')
world.activeActors={fargoth};tick()
assert(sends==before+1 and sent.kind=='post' and attachments==1)
world.activeActors={}
for _=1,16 do tick() end
assert(sends==before+1 and attachments==1,'unchanged post woke an inactive NPC')

hour=23;tick();assert(sent.kind=='door' and sent.fast,'late night trip was not delivered')
before=sends
for _=1,5 do tick() end
assert(sends>before,'an overdue offscreen door must retry')
fargoth.cell=inside;tick();assert(sent.kind=='bed' and sent.home)
before=sends
for _=1,5 do tick() end
assert(sends>before,'bed placement still needs confirmation')
sleepState(true);assert(outer.locked)
before=sends
for _=1,16 do tick() end
assert(sends==before,'confirmed offscreen sleep woke the NPC')
sleepState(false);assert(not outer.locked)
engine.onLoad(engine.onSave());tick()
assert(sent.kind=='bed' and sends==before+1)
for _=1,16 do tick() end
assert(sends==before+1 and not outer.locked,'interrupted night retried after reload')
hour=31;tick();assert(sent.kind=='door' and sent.source=='fargoth','dawn departure was suppressed')
print('PASS no idle actor wakeup, deferred post, due door/bed retries, confirmed sleep, wake and reload')

-- Two residents need real offscreen work after the same Wait. Saving after
-- the first delivery must keep the late-arrival allowance for the second.
local site=plan.places.indrele
local shack={name=site.cell}
local indrele=object('indrele rathryon',cell)
indrele.id='placed-indrele'
local outgoing,incoming=object('door',cell),object('door',shack)
objects[0x1f7c1],objects[site.outer],objects[site.inner]=indrele,outgoing,incoming
package.loaded['openmw.types'].NPC.objectIsInstance=function(o)return o==fargoth or o==indrele end
doorType.objectIsInstance=function(o)return o==outer or o==inner or o==outgoing or o==incoming end
doorType.destCell=function(o)if o==outer then return inside elseif o==outgoing then return shack else return cell end end
local delivered={}
local function record(who,_,step)
    assert(step.kind=='door' and step.fast and step.after<=hour)
    delivered[#delivered+1]=who.id
end
indrele.sendEvent,fargoth.sendEvent=record,record
indrele.hasScript=function()return true end
hour=23;fargoth.cell=cell
engine.onLoad(nil)
engine.onUpdate(1);assert(#delivered==1)
local midway=engine.onSave()
engine.onUpdate(.01);assert(#delivered==2 and delivered[1]~=delivered[2])
delivered={};engine.onLoad(midway)
engine.onUpdate(.01);assert(#delivered==1)
engine.onUpdate(.01);assert(#delivered==2 and delivered[1]~=delivered[2])
print('PASS one offscreen dispatch per update and save/load during a time skip')

-- The player can leave the street between two deliveries in the same sweep.
hour=7;indrele.cell=shack
world.activeActors={fargoth}
delivered={};engine.onLoad(nil)
engine.onUpdate(1);assert(#delivered==1 and delivered[1]==indrele.id)
world.activeActors={};engine.onUpdate(.01)
assert(#delivered==1,'an unloaded post used the previous frame’s active actor list')
print('PASS cell transition during dispatch')

-- Two doors into one shop have independent locks, including across an
-- unobserved daytime opening and a reload after the player picks one.
local balmora=plan.get('balmora')
local merchantId=0xa2b3
balmora.roster={merchantId}
local shopRow=balmora.residents[merchantId]
local shop=balmora.places[shopRow.day]
local street={name='Balmora',isExterior=true,gridX=-3,gridY=-2}
local store={name=shop.cell}
local vendor=object(shopRow.id,store)
vendor.id='clagius';vendor.hasScript=function()return true end;vendor.sendEvent=function()end
objects[merchantId]=vendor
local mattress=object('bed',store)
mattress.owner.recordId=shopRow.id;objects[shopRow.bed]=mattress
local api=package.loaded['openmw.types']
api.NPC.objectIsInstance=function(o)return o==vendor end
api.Activator.objectIsInstance=function(o)return o==mattress end
doorType.objectIsInstance=function(o)return o.recordId=='retail-door' end
doorType.destCell=function(o)return o.to end
local function retailDoor(index,source,destination)
    local door=object('retail-door',source)
    door.to=destination;objects[index]=door
    return door
end
local other=assert(shop.additionalEntrances[1])
local front=retailDoor(shop.outer,street,store)
local rear=retailDoor(other.outer,street,store)
local exitFront=retailDoor(shop.inner,store,street)
local exitRear=retailDoor(other.inner,store,street)
world.players[1].cell=street;world.activeActors={vendor}
engine.onLoad(nil);hour=21.99;tick();assert(not front.locked and not rear.locked)
hour=22;tick();assert(front.locked and rear.locked and not exitFront.locked and not exitRear.locked)
front.locked=false;engine.onLoad(engine.onSave());hour=25;tick();assert(not front.locked and rear.locked)
hour=47;tick();assert(front.locked and rear.locked,'new closing after skipping a full day')
rear.level=65;hour=54;tick();assert(not front.locked and rear.locked and rear.level==65)
front.trap='quest trap';hour=70;tick();assert(not front.locked and rear.level==65)
print('PASS independent retail entrances, exact closing hours, free egress, picked latch through reload, skipped day and foreign lock')

-- Accept the invitation in the tavern and race ahead while Ahnassi is unloaded.
local pelagiad=plan.get('pelagiad')
local ahnassiId=0x00be73
local row=pelagiad.residents[ahnassiId]
pelagiad.roster={ahnassiId}
local village={name='Pelagiad',isExterior=true,gridX=0,gridY=-8}
local tavern,house={name=row.day},{name=row.home}
local ahnassi=object(row.id,tavern)
ahnassi.id=row.id
ahnassi.hasScript=function()return true end
ahnassi.sendEvent=function(_,_,step)sent=step end
objects[ahnassiId]=ahnassi
api.NPC.objectIsInstance=function(o)return o==ahnassi end
local stage=75
api.Player={quests=function()return {romance_ahnassi={stage=stage}} end}
doorType.record=function()return {} end
local scale=30
core.getGameTimeScale=function()return scale end
api.Actor.getWalkSpeed=function(actor)assert(actor==ahnassi);return 100 end
local exit=plan.nextHop(pelagiad,row.day,row.home)
local entry=plan.nextHop(pelagiad,'street',row.home)
retailDoor(exit.door,tavern,village)
retailDoor(exit.back,village,tavern)
local keyed=retailDoor(entry.door,village,house)
keyed.key,keyed.owner.recordId,keyed.locked={id=row.keyedEntrance.key},row.id,true
retailDoor(entry.back,house,village)
world.players[1].cell=tavern
world.activeActors={ahnassi}
engine.onLoad(nil);hour=10;tick();assert(sent.kind=='post' and sent.source==row.day)
stage=80;tick()
assert(sent.kind=='door' and sent.nextPlace=='street' and not sent.fast and sent.after>hour)
world.players[1].cell=house
world.activeActors={}
ahnassi.position=vec(sent.point.x+cfg.doorDistance+400)
tick()
local leaving=engine.onSave()
assert(leaving.journeys[ahnassiId].walkUntil==sim+4 and math.abs(sent.after-hour-4*scale/3600)<0.000001)
engine.onLoad(leaving);tick()
assert(engine.onSave().journeys[ahnassiId].walkUntil==leaving.journeys[ahnassiId].walkUntil and sent.after>hour)
tick();assert(sent.source==row.day and sent.after==hour,'the unloaded tavern should take only four seconds')
world.activeActors={ahnassi}
global.eventHandlers.RequiemSettlementArrival({actor=ahnassi,index=ahnassiId,key=sent.key,door=sent.door,unseen=true})
assert(ahnassi.cell==tavern,'late offscreen event moved a visible actor')
world.activeActors={}
ahnassi.cell=village;tick()
assert(sent.kind=='door' and sent.nextPlace==row.home and not sent.fast and sent.after>hour)
local streetDeadline=sent.after
engine.onLoad(engine.onSave());tick()
assert(sent.after==streetDeadline,'reloading restarted the walk across Pelagiad')
world.activeActors={ahnassi}
engine.onLoad(engine.onSave());hour=streetDeadline+1;tick()
assert(sent.kind=='door' and not sent.fast,'a visible Ahnassi must walk to the door after a time skip')
assert(engine.onSave().journeys[ahnassiId].walkUntil==nil)
-- Leave again after she has walked closer. Even with a frozen game clock the
-- remaining distance sets a fresh deadline, independent of the first leg.
ahnassi.position=vec(sent.point.x+cfg.doorDistance+200)
world.activeActors={};scale=0;tick()
assert(engine.onSave().journeys[ahnassiId].walkUntil==sim+2 and sent.after>hour)
tick();assert(sent.after==hour and not sent.fast)
ahnassi.cell=house;tick()
assert(sent.kind=='post' and sent.source==row.home and sent.point.x==row.questResidence.point[1])
print('PASS invitation, timed remaining walks, unload/reload, frozen clock, visible street and home post')
