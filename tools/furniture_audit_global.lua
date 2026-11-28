-- Temporary native QA only. Installed by audit_furniture_placements.py in /tmp.
local world=require('openmw.world')
local core=require('openmw.core')
local types=require('openmw.types')
local util=require('openmw.util')
local jobs=require('scripts.furniture_audit.manifest')
local probes,results={},{}
local cursor,frame,started,waiting=0,0,false,false
local last=0
local function object(index)return world.getObjectByFormId(core.getFormId('Morrowind.esm',index))end
local function report(status,variants,clips,notes,details)
 local row=jobs[cursor]
 print('FAUDIT_RESULT',row.index,status,variants or 0,clips or 0,notes or '',details or '')
 waiting=false
end
local ranks={PASS=1,BLOCKED=2,UNSUPPORTED=3,WARN=4,FAIL=5}
local function receive(data)
 if not waiting or data.serial~=cursor then return end
 results[data.probe]=data
 if not results[1] or not results[2] then return end
 local a,b=results[1],results[2]
 local status=(ranks[a.status] or 9)>=(ranks[b.status] or 9) and a.status or b.status
 if (a.status=='PASS' and b.status=='BLOCKED') or (b.status=='PASS' and a.status=='BLOCKED') then status='WARN' end
 report(status,a.variants+b.variants,a.clips+b.clips,a.notes..' | '..b.notes,a.details..' | '..b.details)
end
return {engineHandlers={onUpdate=function()
 local p=world.players[1];if not p then return end
 if not started then
  started=true;world.setSimulationTimeScale(.01);world.setGameTimeScale(0)
  local globals=world.mwscript.getGlobalVariables(p)
  globals.chargenstate=-1;globals.gamehour=23.2
  for i,name in ipairs({'brara morvayn','huleeya'}) do
   local npc=world.createObject(name)
   npc:addScript('scripts/furniture_audit/actor.lua')
   probes[i]=npc
  end
  print('FAUDIT_START',#jobs)
 end
 frame=frame+1
 if waiting then
  if core.getRealTime()-last>30 then report('FAIL',0,0,'TIMEOUT','no probe response') end
  return
 end
 cursor=cursor+1
 if cursor>#jobs then print('FAUDIT_DONE',#jobs);waiting=true;last=core.getRealTime()+999999;return end
 local row=jobs[cursor]
 local cell
 if row.cell:sub(1,10)=='@exterior:' then
  local x,y=row.cell:match('@exterior:([%-0-9]+),([%-0-9]+)');cell=world.getExteriorCell(tonumber(x),tonumber(y))
 else cell=world.getCellByName(row.cell) end
 cell:getAll()
 local ref=object(row.index)
 if not ref:isValid() then report('FAIL',0,0,'MISSING','reference unavailable');return end
 if not ref.enabled then report('DISABLED',0,0,'','');return end
 local pos=ref.position+util.vector3(0,240,120)
 p:teleport(ref.cell,pos,{onGround=false})
 results={};waiting=true;last=core.getRealTime()
 local pillows={}
 for _,index in ipairs(row.pillows) do
  local pillow=object(index)
  if pillow:isValid() and pillow.enabled and pillow.cell==ref.cell then pillows[#pillows+1]=pillow end
 end
 for i,npc in ipairs(probes) do
  npc:teleport(ref.cell,pos,{onGround=false})
  npc:sendEvent('FAuditJob',{serial=cursor,probe=i,ref=ref,kind=row.kind,pillows=pillows})
 end
end},eventHandlers={FAuditWitness=function(d)
 local w=d.witness
 print('FAUDIT_WITNESS',jobs[d.serial].index,d.probe,w.score,w.group,w.progress,w.sample,
  w.root[1],w.root[2],w.root[3],w.yaw,w.hit,w.bones,w.seed)
end,FAuditResult=receive,FAuditMove=function(data)
 if not waiting or data.serial~=cursor then return end
 local npc=probes[data.probe]
 npc:teleport(npc.cell,data.position,{onGround=false,rotation=data.rotation})
 npc:sendEvent('FAuditMoved',{serial=cursor})
end}}
