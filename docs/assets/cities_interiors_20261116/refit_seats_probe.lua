-- Opt-in Eight Plates live admission / sit / rise audit. Never ship in a gameplay manifest.
local world=require('openmw.world')
local core=require('openmw.core')
local util=require('openmw.util')
local types=require('openmw.types')
local jobs={{index=1542,plugin="Requiem_Cities.omwaddon",cell="Balmora, Guild of Mages",live=false},{index=1545,plugin="Requiem_Cities.omwaddon",cell="Balmora, Guild of Mages",live=true},{index=1548,plugin="Requiem_Cities.omwaddon",cell="Balmora, Guild of Mages",live=false},{index=1551,plugin="Requiem_Cities.omwaddon",cell="Balmora, Guild of Mages",live=false},{index=1554,plugin="Requiem_Cities.omwaddon",cell="Balmora, Guild of Mages",live=true},{index=1557,plugin="Requiem_Cities.omwaddon",cell="Balmora, Guild of Mages",live=false},{index=1560,plugin="Requiem_Cities.omwaddon",cell="Balmora, Guild of Mages",live=false},{index=1597,plugin="Requiem_Cities.omwaddon",cell="Balmora, Guild of Mages",live=true},{index=2858,plugin="Requiem_Cities.omwaddon",cell="Balmora, Guild of Mages",live=false},{index=56914,plugin="Morrowind.esm",cell="Balmora, Guild of Mages",live=false},{index=56915,plugin="Morrowind.esm",cell="Balmora, Guild of Mages",live=false},{index=56924,plugin="Morrowind.esm",cell="Balmora, Guild of Mages",live=false},{index=56925,plugin="Morrowind.esm",cell="Balmora, Guild of Mages",live=false},{index=56926,plugin="Morrowind.esm",cell="Balmora, Guild of Mages",live=true},{index=56927,plugin="Morrowind.esm",cell="Balmora, Guild of Mages",live=false},{index=2320,plugin="Requiem_Cities.omwaddon",cell="Balmora, Guild of Fighters",live=true},{index=2326,plugin="Requiem_Cities.omwaddon",cell="Balmora, Guild of Fighters",live=true},{index=2338,plugin="Requiem_Cities.omwaddon",cell="Balmora, Guild of Fighters",live=true},{index=2340,plugin="Requiem_Cities.omwaddon",cell="Balmora, Guild of Fighters",live=true},{index=2348,plugin="Requiem_Cities.omwaddon",cell="Balmora, Guild of Fighters",live=true},{index=56753,plugin="Morrowind.esm",cell="Balmora, Guild of Fighters",live=false},{index=56754,plugin="Morrowind.esm",cell="Balmora, Guild of Fighters",live=false},{index=56817,plugin="Morrowind.esm",cell="Balmora, Guild of Fighters",live=true},{index=56818,plugin="Morrowind.esm",cell="Balmora, Guild of Fighters",live=true},{index=56821,plugin="Morrowind.esm",cell="Balmora, Guild of Fighters",live=true},{index=56822,plugin="Morrowind.esm",cell="Balmora, Guild of Fighters",live=true},{index=378230,plugin="Morrowind.esm",cell="Balmora, Guild of Fighters",live=true},{index=9232,plugin="Requiem_Cities.omwaddon",cell="Balmora, Lucky Lockup",live=true},{index=9233,plugin="Requiem_Cities.omwaddon",cell="Balmora, Lucky Lockup",live=true},{index=9234,plugin="Requiem_Cities.omwaddon",cell="Balmora, Lucky Lockup",live=true},{index=9235,plugin="Requiem_Cities.omwaddon",cell="Balmora, Lucky Lockup",live=true},{index=9236,plugin="Requiem_Cities.omwaddon",cell="Balmora, Lucky Lockup",live=true},{index=9237,plugin="Requiem_Cities.omwaddon",cell="Balmora, Lucky Lockup",live=true},{index=9238,plugin="Requiem_Cities.omwaddon",cell="Balmora, Lucky Lockup",live=true},{index=9239,plugin="Requiem_Cities.omwaddon",cell="Balmora, Lucky Lockup",live=false},{index=9240,plugin="Requiem_Cities.omwaddon",cell="Balmora, Lucky Lockup",live=false},{index=9241,plugin="Requiem_Cities.omwaddon",cell="Balmora, Lucky Lockup",live=true},{index=9242,plugin="Requiem_Cities.omwaddon",cell="Balmora, Lucky Lockup",live=true},{index=9396,plugin="Requiem_Cities.omwaddon",cell="Balmora, Lucky Lockup",live=false},{index=9397,plugin="Requiem_Cities.omwaddon",cell="Balmora, Lucky Lockup",live=false},{index=9409,plugin="Requiem_Cities.omwaddon",cell="Balmora, Lucky Lockup",live=true},{index=14087,plugin="Requiem_Cities.omwaddon",cell="Balmora, Lucky Lockup",live=true},{index=14088,plugin="Requiem_Cities.omwaddon",cell="Balmora, Lucky Lockup",live=true}}
local beds={{index=1536,plugin="Requiem_Cities.omwaddon",cell="Balmora, Guild of Mages",live=true},{index=1539,plugin="Requiem_Cities.omwaddon",cell="Balmora, Guild of Mages",live=false},{index=56961,plugin="Morrowind.esm",cell="Balmora, Guild of Mages",live=true},{index=56962,plugin="Morrowind.esm",cell="Balmora, Guild of Mages",live=true},{index=2324,plugin="Requiem_Cities.omwaddon",cell="Balmora, Guild of Fighters",live=true},{index=56725,plugin="Morrowind.esm",cell="Balmora, Guild of Fighters",live=true},{index=56775,plugin="Morrowind.esm",cell="Balmora, Guild of Fighters",live=true},{index=56776,plugin="Morrowind.esm",cell="Balmora, Guild of Fighters",live=true},{index=9360,plugin="Requiem_Cities.omwaddon",cell="Balmora, Lucky Lockup",live=true},{index=9362,plugin="Requiem_Cities.omwaddon",cell="Balmora, Lucky Lockup",live=false},{index=9363,plugin="Requiem_Cities.omwaddon",cell="Balmora, Lucky Lockup",live=true},{index=42146,plugin="Morrowind.esm",cell="Balmora, Lucky Lockup",live=true},{index=42153,plugin="Morrowind.esm",cell="Balmora, Lucky Lockup",live=true}}
local liveJobs={28,29,30,33,34}
local forcedStarts={}
local naturalJobs={[2]=true,[16]=true,[26]=true,[27]=true,[29]=true,[32]=true,[33]=true,[38]=true,[43]=true}
local probes={};local started=false;local index=0;local waiting=false;local count=0
local function obj(id,plugin)return world.getObjectByFormId(core.getFormId(plugin,id))end
local function entrance(cell)
 if cell=='Balmora, Guild of Mages'then return util.vector3(-450,-495,-244)elseif cell=='Balmora, Guild of Fighters'then return util.vector3(253,192,-117)else return util.vector3(279,-259,4)end
end
local function parking(cell)
 if cell=='Balmora, Guild of Mages'then return util.vector3(-500,-160,-250)elseif cell=='Balmora, Guild of Fighters'then return util.vector3(530,250,-122)else return util.vector3(350,-250,1)end
end
local liveIndex=0;local delay=0;local nextBed;local requested=false
local function nextLive()
 liveIndex=liveIndex+1
 if liveIndex>#liveJobs*2 then print("SEAT_LIVE_DONE",#liveJobs*2);return end
 local n=(liveIndex-1)%2+1;local j=liveJobs[math.floor((liveIndex-1)/2)+1]
 world.getCellByName(jobs[j].cell):getAll()
 world.players[1]:teleport(jobs[j].cell,entrance(jobs[j].cell),{onGround=false})
 probes[3-n]:teleport(jobs[j].cell,parking(jobs[j].cell),{onGround=true})
 probes[n]:teleport(jobs[j].cell,obj(jobs[j].index,jobs[j].plugin).position+util.vector3(0,0,200),{onGround=false})
 probes[n]:sendEvent("SeatAudit",{serial=j,probe=n,chair=obj(jobs[j].index,jobs[j].plugin),live=true,natural=naturalJobs[j],start=forcedStarts[j]})
end
local bedIndex,bedCount=0,0
nextBed=function()
 bedIndex=bedIndex+1
 if bedIndex>#beds then print('BED_FIT_DONE',#beds);nextLive();return end
 local job=beds[bedIndex];world.players[1]:teleport(job.cell,entrance(job.cell),{onGround=false});bedCount=0
 for n,p in ipairs(probes)do p:teleport(job.cell,util.vector3(100,100,900),{onGround=false});p:sendEvent('BedFit',{serial=bedIndex,probe=n,bed=obj(job.index,job.plugin)})end
end
local function nextJob()
 index=index+1
 if index>#jobs then print('SEAT_AUDIT_DONE',#jobs);nextBed();return end
 local job=jobs[index];world.getCellByName(job.cell):getAll();local ref=obj(job.index,job.plugin)
 waiting=true;count=0
 world.players[1]:teleport(job.cell,entrance(job.cell),{onGround=false})
 probes[2]:teleport(job.cell,parking(job.cell),{onGround=false});probes[1]:teleport(job.cell,ref.position+util.vector3(0,0,200),{onGround=false})
 probes[1]:sendEvent('SeatAudit',{serial=index,probe=1,chair=ref})
end
return {engineHandlers={onUpdate=function()
 if delay>0 then delay=delay-1;if delay==0 then nextLive()end end
 local p=world.players[1];if not p or started or not requested then return end
 started=true;world.setGameTimeScale(0)
 local vars=world.mwscript.getGlobalVariables(p);vars.chargenstate=-1;vars.gamehour=12
 for n,base in ipairs({'brara morvayn','huleeya'})do
  local npc=world.createObject(base);npc:addScript('scripts/Requiem/chair_actor.lua');npc:addScript('tools/refit_seat_actor_probe.lua')
  probes[n]=npc
 end
 nextLive()
end},eventHandlers={StartRefitAudit=function()requested=true end,BedFitResult=function(d)
 print('BED_FIT',beds[d.serial].cell,beds[d.serial].index,d.probe,d.status,d.detail);bedCount=bedCount+1;if bedCount==2 then nextBed()end
end,SeatAuditMove=function(d)
 probes[d.probe]:teleport(jobs[d.serial].cell,d.pos,{onGround=d.ground==true})
 probes[d.probe]:sendEvent('SeatAuditMoved',{serial=d.serial})
end,SeatLiveResult=function(d)
 print('SEAT_LIVE',jobs[d.serial].plugin,jobs[d.serial].index,d.probe,d.status,d.detail or '')
 delay=8
end,SeatAuditResult=function(d)
 if not waiting or d.serial~=index then return end
 print('SEAT_AUDIT',jobs[index].plugin,jobs[index].index,d.probe,d.fits,d.detail)
 count=count+1
 if count==1 then
  local job=jobs[index];probes[1]:teleport(job.cell,parking(job.cell),{onGround=false});probes[2]:teleport(job.cell,obj(job.index,job.plugin).position+util.vector3(0,0,200),{onGround=false})
  probes[2]:sendEvent('SeatAudit',{serial=index,probe=2,chair=obj(job.index,job.plugin)})
 elseif count==2 then waiting=false;nextJob()end
end}}
