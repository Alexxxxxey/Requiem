local registry=require('scripts.Requiem.settlement_schedule')
local fort=registry.get('pelagiad')
local function fortNight(id)
    return fort.goal(fort.residents[id],'night',false,false,23)
end
local place,kind,bed=fortNight(0x5955)
assert(place=='pelagiad, fort pelagiad' and kind=='bed' and bed==0x594d)
place,kind,bed=fortNight(0x5956)
assert(place=='pelagiad, fort pelagiad' and kind=='bed' and bed==0x43928)
assert(fortNight(0x5953)=='pelagiad, halfway tavern')

local guild=registry.get('balmora')
local guildPlaces={}
for _,index in ipairs({0x10820,0x10821,0x10822,0x10823,0x10824,0x10825}) do
    local row=guild.residents[index]
    assert(row.role~='protected',row.id)
    if row.nativeDay then assert(select(2,guild.goal(row,'morning',false,false,9))=='native') end
    for _,candidate in ipairs(row.factionBeds) do
        guildPlaces[tostring(candidate[2])..'/'..tostring(candidate[3] or 1)]=true
    end
end
local guildCount=0
for _ in pairs(guildPlaces) do guildCount=guildCount+1 end
assert(guildCount==4,'Balmora Mages Guild must provide both tiers on both beds')
local first,second=0x10820,0x10823
guild.roster={first,second}
local room={name=guild.residents[first].day}
local objects,actors,tasks={},{},{}
local hour,sim=23,0
local function object(index,record,kind)
    local obj={id=index,recordId=record,kind=kind,cell=room,enabled=true,owner={},position={x=0,y=0,z=0},
        isValid=function()return true end}
    objects[index]=obj
    return obj
end
for _,index in ipairs(guild.roster) do
    local row=guild.residents[index]
    local actor=object(index,row.id,'npc')
    actor.rank=2
    actor.hasScript=function()return true end
    actor.sendEvent=function(_,_,task)tasks[index]=task end
    actors[#actors+1]=actor
    object(row.seat,'chair','seat')
end
local a,b=guild.residents[first].preferredBunk[2],guild.residents[second].preferredBunk[2]
if a==b then
    for _,candidate in ipairs(guild.residents[second].factionBeds) do
        if candidate[2]~=a then b=candidate[2];break end
    end
end
guild.residents[first].preferredBunk={room.name,a}
guild.residents[second].preferredBunk={room.name,b}
guild.residents[first].factionBeds={{room.name,a},{room.name,b}}
guild.residents[second].factionBeds={{room.name,b},{room.name,a}}
for _,index in ipairs({a,b}) do
    local bunk=object(index,'bunk','bed')
    bunk.owner={factionId='mages guild',factionRank=2}
end
local world={players={{cell=room}},activeActors=actors,getObjectByFormId=function(i)return assert(objects[i],i) end,
    getExteriorCell=function()return {} end}
local function kind(n)return {objectIsInstance=function(o)return o.kind==n end}end
local types={NPC=kind('npc'),Activator=kind('bed'),Static=kind('seat'),Actor={isDead=function()return false end},Door={},Lockable={}}
types.NPC.isExpelled=function(actor)return actor.expelled end
types.NPC.getFactionRank=function(actor,faction)assert(faction=='mages guild');return actor.rank end
package.loaded['openmw.world']=world;package.loaded['openmw.types']=types
package.loaded['openmw.interfaces']={RequiemBedReservations={available=function(obj)return not obj.occupied end}}
package.loaded['openmw.util']={vector3=function(x,y,z)return {x=x,y=y,z=z} end}
package.loaded['openmw.core']={getFormId=function(_,i)return i end,getGameTime=function()return hour*3600 end,
    getSimulationTime=function()return sim end,weather={getCurrent=function()end}}
local engine=dofile('scripts/Requiem/settlement_schedule_global.lua').engineHandlers
local function tick()
    sim=sim+30
    engine.onUpdate(30)
end
objects[a].occupied=true
tick()
assert(tasks[first].furniture==objects[b] and tasks[second].kind~='bed')
local data=engine.onSave()
engine.onLoad(data);objects[a].occupied=false;tick()
assert(tasks[first].furniture==objects[b] and tasks[second].furniture==objects[a])
objects[b].owner.recordId='personal'
objects[a].owner.factionId='another faction'
tick();assert(tasks[first].kind~='bed' and tasks[second].kind~='bed')
objects[b].owner.recordId=nil;objects[a].owner.factionId='mages guild'
actors[1].rank=1;actors[2].expelled=true
tick();assert(tasks[first].kind~='bed' and tasks[second].kind~='bed')
actors[1].rank=0;actors[2].expelled=false;objects[b].globalVariable='quest';objects[a].enabled=false
tick();assert(tasks[first].kind~='bed' and tasks[second].kind~='bed')
actors[1].rank=2;objects[b].globalVariable=nil;objects[a].enabled=true
hour=30;tick();assert(tasks[first].kind=='post' and tasks[second].kind=='post')
hour=47;tick();assert(tasks[first].furniture==objects[a] and tasks[second].furniture==objects[b])
print('PASS personal fort beds, Shadbak at the inn, alternate faction bunks, simultaneous claims, reload, rank, expulsion, foreign ownership and next night')

-- The scheduler can reserve two tiers of one reference before either NPC arrives.
for _,index in ipairs(guild.roster) do
    guild.residents[index].factionBeds={{room.name,a},{room.name,a,2}}
end
guild.residents[first].preferredBunk={room.name,a}
guild.residents[second].preferredBunk={room.name,a,2}
package.loaded['openmw.interfaces'].RequiemBedReservations.available=function(obj,actor,berth)
    return berth==2 and not obj.upperOccupied or berth~=2 and not obj.occupied
end
objects[a].owner.factionRank=1
actors[1].rank=2
actors[2].rank=2
engine.onLoad(nil)
hour=23
tick()
assert(tasks[first].furniture==objects[a] and not tasks[first].berth)
assert(tasks[second].furniture==objects[a] and tasks[second].berth==2)
local shared=engine.onSave()
assert(shared.bunkClaims[a].index==first and shared.bunkClaims[tostring(a)..'/upper'].index==second)
engine.onLoad(shared)
tick()
assert(tasks[first].furniture==objects[a] and tasks[second].berth==2)
objects[a].upperOccupied=true
tick()
assert(tasks[first].furniture==objects[a] and tasks[second].kind~='bed')
print('PASS scheduled lower and upper tier, distinct pending claims, task propagation, reload and occupied upper fallback')

-- Galbedir can sleep outside the actual sabotage scene. Quest membership and
-- the presence of a legacy script are never the night admission condition.
local galbedir=0x10825
guild.roster={galbedir}
local row=guild.residents[galbedir]
local npc=object(galbedir,row.id,'npc')
npc.rank=2
npc.hasScript=function()return true end
npc.sendEvent=function(_,_,task)tasks[galbedir]=task end
world.activeActors={npc}
object(row.seat,'seat','seat')
local stage=0
local variables={doonce=0}
types.Player={quests=function()return setmetatable({},{__index=function()return {stage=stage}end})end}
world.mwscript={getLocalScript=function()return {recordId='galbedirscript',variables=variables}end}
objects[a].upperOccupied=false
engine.onLoad(nil)
tick()
assert(tasks[galbedir].kind=='bed')
stage,variables.doonce=10,1
tick()
assert(tasks[galbedir].kind=='native')
variables.doonce=5
tick()
assert(tasks[galbedir].kind=='bed')
hour=9
tick()
assert(tasks[galbedir].kind=='native')
hour=23
row.nativeScene={quest='hr_rescuesarethi',untilStage=70}
stage=0
tick()
assert(tasks[galbedir].kind=='native')
stage=70
tick()
assert(tasks[galbedir].kind=='bed')
row.nativeScene={script='galbedirscript',activeLocal='sleeperon'}
variables.sleeperon=1
tick()
assert(tasks[galbedir].kind=='native')
variables.sleeperon=0
tick()
assert(tasks[galbedir].kind=='bed')
print('PASS scripted quest resident sleeps, active sabotage yields, finished scene returns to bed and daytime uses native AI')

-- An undiscovered resident's preferred room may differ from the available
-- bunk beside the player. A pure goal preview must not hide that fallback.
guild.roster={first};world.activeActors={};tasks={}
local resident=guild.residents[first]
local remote='balmora, guild of fighters'
resident.day=remote
resident.factionBeds={{remote,b},{room.name,a}}
resident.preferredBunk=resident.factionBeds[1]
local discovered=false
objects[first].isValid=function()return discovered end
world.getCellByName=function(name)
    assert(name==remote)
    return {getAll=function()discovered=true end}
end
engine.onLoad(nil);tick()
assert(discovered and tasks[first].kind=='bed' and tasks[first].furniture==objects[a],
    'resolve dynamic quarters before deferring an undiscovered resident')
print('PASS undiscovered resident resolves an available focused bunk beyond the pure preview')
