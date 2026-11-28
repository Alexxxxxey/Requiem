-- Opt-in isolated native review; never register in gameplay.
local world=require('openmw.world')
local core=require('openmw.core')
local types=require('openmw.types')
local util=require('openmw.util')
local started=false;local jobs={};local actors={};local cursor=0;local delay=0;local frozen=false;local scale=1;local stepping;local inspect=false
local bedFixture,freeFixture,benchFixture,tableFixture
-- Enable only in a disposable review profile: rendered ray scans cost CPU.
local measureTransfers=false
local inspectAlignment=false -- freeze the actual gap traversal for native F12/N motion sequences
local cushionsOnly=false -- opt-in native fixture; never register in gameplay
local playerSeatOnly=false -- exercise the actual PLAYER onFrame owner, not an NPC surrogate
local cushionSquare,cushionRound,cushionTilt,coin,cushionStack
local cell=playerSeatOnly and not cushionsOnly and 'Balmora, Lucky Lockup' or 'Balmora, Council Club'
local function v(x,y,z)return util.vector3(x,y,z)end
local function object(i)return world.getObjectByFormId(core.getFormId('Requiem_Cities.omwaddon',i))end
local function nextJob(index)
 cursor=index or cursor+1
 local j=jobs[cursor]
 if not j then print('FM_ALL_DONE',#jobs);world.players[1]:sendEvent('FMotionStop',{});return end
 if cushionsOnly then
  for _,o in ipairs({cushionSquare,cushionRound,cushionTilt,coin,cushionStack})do o.enabled=false end
  j.ref.enabled=true
  if j.blocker then j.blocker.enabled=true end
 end
 if not playerSeatOnly then
  local dining=j.name~='OPEN_BENCH'
  for _,id in ipairs({0x3210,0x3211,0x3212,0x3213})do object(id).enabled=dining end
  for _,id in ipairs({0xdeca,0xded1,0xded2,0xded3,0xded4,0xded5,0xded6,0xded7,0xded8,0xded9,0xdeda,0xdedb,0xdedc,0x5c45a})do world.getObjectByFormId(core.getFormId('Morrowind.esm',id)).enabled=dining end
  if bedFixture then bedFixture.enabled=j.kind=='bed';freeFixture.enabled=j.name=='OPEN_CHAIR';benchFixture.enabled=j.name=='OPEN_BENCH';tableFixture.enabled=false end
 end
 local a=actors[j.rig];actors[3-j.rig].enabled=false
 a:teleport(cell,j.start,{onGround=true,rotation=util.transform.rotateZ(j.yaw or 0)})
 a:sendEvent('FMotionInspect',{enabled=inspect})
 a:sendEvent('FMotionJob',{id=cursor,kind=j.kind,ref=j.ref,expected=j.expected})
 world.players[1]:sendEvent('FMotionView',{id=cursor,actor=a,target=j.target,eye=j.eye,kind=j.name,rig=j.rig,measureTransfers=measureTransfers,scanStep=playerSeatOnly and 2 or 6})
 print('FM_CASE',cursor,j.name,j.rig)
end
return {engineHandlers={onUpdate=function(dt)
 if not started then
  local p=world.players[1];if not p then return end;started=true
  world.setGameTimeScale(0);world.setSimulationTimeScale(1);local g=world.mwscript.getGlobalVariables(p);g.chargenstate=-1;g.gamehour=13
  p:teleport(cell,v(0,240,6),{onGround=true})
  if playerSeatOnly then
   for _,a in ipairs(world.getCellByName(cell):getAll(types.NPC))do if a~=p then a.enabled=false end end
  else for _,i in ipairs({0x10826,0x10827,0x10828,0x10829,0x1082a,0x596fa})do local a=world.getObjectByFormId(core.getFormId('Morrowind.esm',i));a.enabled=false end end
  for i,name in ipairs({'brara morvayn','huleeya'})do
   if playerSeatOnly and i==1 then actors[i]=p
   else local a=world.createObject(name);a:addScript('tools/furniture_motion_review_actor.lua');actors[i]=a end
  end
  local function make(base,pos,yaw)local o=world.createObject(base);o:teleport(cell,pos,{rotation=util.transform.rotateZ(yaw or 0)});return o end
  local fixtures
  if cushionsOnly then fixtures={}
  elseif playerSeatOnly then
   fixtures={}
   for _,id in ipairs({0x2419,0x241a})do
    local o=object(id)
    for _,side in ipairs({1,-1})do
     fixtures[#fixtures+1]={kind='seat',name=string.format('LUCKY_%x_%d',id,side),ref=o,
      start=o.position+o.rotation*v(70*side,4,-36),target=o.position+v(0,0,20),eye=o.position+o.rotation*v(120,-100,120)}
    end
   end
  else
  bedFixture=make('active_com_bed_03',v(0,400,-225))
  freeFixture=make('furn_de_p_chair_01',v(450,300,-213.6772423))
  benchFixture=make('furn_de_p_bench_03',v(300,450,-228.26109))
  tableFixture=make('furn_de_p_table_04',v(300,522,-216.8200684))
  fixtures={
   {kind='bed',name='BED',ref=bedFixture,start=v(-50,200,-250),target=v(0,400,-180),eye=v(180,260,-80)},
   {kind='seat',name='OPEN_CHAIR',ref=freeFixture,start=v(450,200,-250),target=v(450,300,-175),eye=v(290,140,-100)},
   {kind='seat',name='TABLE_CHAIR',ref=object(0x3210),start=v(160,350,-250),target=v(230,430,-175),eye=v(90,285,-95)},
   {kind='seat',name='OPEN_BENCH',ref=benchFixture,start=v(300,340,-250),target=v(300,470,-170),eye=v(125,520,-85)}}
  end
  if cushionsOnly then
   cushionSquare=make('furn_de_cushion_square_01',v(450,300,-250))
   cushionRound=make('furn_de_cushion_round_01',v(450,300,-250))
   cushionTilt=world.createObject('furn_de_cushion_square_01');cushionTilt:teleport(cell,v(450,300,-250),{rotation=util.transform.rotateX(math.rad(8))})
   coin=make('gold_001',v(450,300,-233))
   cushionStack=make('furn_de_cushion_square_02',v(450,300,-236))
   fixtures={}
   for _,spec in ipairs({{'SQUARE',cushionSquare},{'ROUND',cushionRound},{'TILTED',cushionTilt,false},{'COIN',cushionSquare,false,coin},{'STACK',cushionSquare,false,cushionStack}})do
    fixtures[#fixtures+1]={kind='seat',name=spec[1],ref=spec[2],expected=spec[3],blocker=spec[4],start=v(450,140,-250),target=v(450,300,-204),eye=v(610,110,-105)}
   end
  end
  for _,f in ipairs(fixtures)do if not playerSeatOnly or f.kind=='seat' and f.expected~=false then
   for rig=1,(playerSeatOnly and 1 or 2)do local j={};for k,val in pairs(f)do j[k]=val end;j.rig=rig;if f.name=='TABLE_CHAIR' and rig==2 then j.start=v(194,351,-250)end;jobs[#jobs+1]=j end
  end end
  delay=.8
 end
 if stepping and core.getSimulationTime()>=stepping then stepping=nil;frozen=true;world.setSimulationTimeScale(.001)end
 if delay>0 then delay=delay-dt;if delay<=0 then nextJob()end end
end},eventHandlers={FMotionDone=function(d)if not inspect then delay=.6 end end,FMotionCheckpoint=function(d)frozen=true;world.setSimulationTimeScale(.00001)end,FMotionPhase=function(d)
 world.players[1]:sendEvent('FMotionPhase',d)
 if inspectAlignment and d.phase=='step' then frozen=true;world.setSimulationTimeScale(.00001)end
end,FMotionAction=function(d)
 if d.key=='C' then if frozen then frozen=false;world.setSimulationTimeScale(scale)end
 elseif d.key=='H' then inspect=not inspect;for _,a in ipairs(actors)do a:sendEvent('FMotionInspect',{enabled=inspect})end
 elseif d.key=='P' then frozen=not frozen;world.setSimulationTimeScale(frozen and .001 or scale)
 elseif d.key=='S' then scale=scale==1 and .2 or 1;if not frozen then world.setSimulationTimeScale(scale)end
 elseif d.key=='N' then frozen=false;world.setSimulationTimeScale(1);stepping=core.getSimulationTime()+.05
 elseif d.key=='R' then nextJob(math.max(1,math.min(#jobs,cursor)))
 elseif d.key=='J' then nextJob(math.max(1,math.min(#jobs,d.index)))end
end}}
