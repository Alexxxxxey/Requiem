-- Opt-in Eight Plates live admission / sit / rise audit. Never ship in a gameplay manifest.
local world=require('openmw.world')
local core=require('openmw.core')
local util=require('openmw.util')
local types=require('openmw.types')
local jobs={{index=0x63d,plugin="Requiem_Cities.omwaddon"},{index=0xde53,plugin="Morrowind.esm"},{index=0xde52,plugin="Morrowind.esm"}}
local probes={};local started=false;local index=0;local waiting=false;local count=0
local function obj(id,plugin)return world.getObjectByFormId(core.getFormId(plugin,id))end
local liveIndex=0;local delay=0
local function nextLive()
 liveIndex=liveIndex+1
 if liveIndex>#jobs*2 then for n,p in ipairs(probes) do p:teleport("Balmora, Guild of Mages",util.vector3(200+50*n,-80,6),{onGround=true}) end; print("SEAT_LIVE_DONE",#jobs*2);return end
 local n=(liveIndex-1)%2+1;local j=math.floor((liveIndex-1)/2)+1
 probes[3-n]:teleport("Balmora, Guild of Mages",util.vector3(200,-80,6),{onGround=true})
 probes[n]:sendEvent("SeatLive",{serial=j,probe=n,chair=obj(jobs[j].index,jobs[j].plugin)})
end
local function nextJob()
 index=index+1
 if index>#jobs then print('SEAT_AUDIT_DONE',#jobs);nextLive();return end
 local job=jobs[index];local ref=obj(job.index,job.plugin)
 waiting=true;count=0
 for n,p in ipairs(probes)do p:sendEvent('SeatAudit',{serial=index,probe=n,chair=ref})end
end
return {engineHandlers={onUpdate=function()
 if delay>0 then delay=delay-1;if delay==0 then nextLive()end end
 local p=world.players[1];if not p or started then return end
 started=true;world.setGameTimeScale(0)
 local vars=world.mwscript.getGlobalVariables(p);vars.chargenstate=-1;vars.gamehour=12
 p:teleport('Balmora, Guild of Mages',util.vector3(200,-110,6),{onGround=true})
 for n,base in ipairs({'brara morvayn','huleeya'})do
  local npc=world.createObject(base);npc:addScript('scripts/Requiem/chair_actor.lua');npc:addScript('tools/workshop_actor.lua')
  npc:teleport('Balmora, Guild of Mages',util.vector3(200+n*50,-80,6),{onGround=true});probes[n]=npc
 end
 nextJob()
end},eventHandlers={SeatAuditMove=function(d)
 probes[d.probe]:teleport('Balmora, Guild of Mages',d.pos,{onGround=d.ground==true})
 probes[d.probe]:sendEvent('SeatAuditMoved',{serial=d.serial})
end,SeatLiveResult=function(d)
 print('SEAT_LIVE',jobs[d.serial].plugin,jobs[d.serial].index,d.probe,d.status,d.detail or '')
 delay=8
end,SeatAuditResult=function(d)
 if not waiting or d.serial~=index then return end
 print('SEAT_AUDIT',jobs[index].plugin,jobs[index].index,d.probe,d.fits,d.detail)
 count=count+1;if count==2 then waiting=false;nextJob()end
end}}
