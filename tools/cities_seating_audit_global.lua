-- Opt-in Eight Plates live admission / sit / rise audit. Never ship in a gameplay manifest.
local world=require('openmw.world')
local core=require('openmw.core')
local util=require('openmw.util')
local types=require('openmw.types')
local jobs={{index=56487,plugin="Morrowind.esm"},{index=56489,plugin="Morrowind.esm"},{index=56490,plugin="Morrowind.esm"},{index=56494,plugin="Morrowind.esm"},{index=56495,plugin="Morrowind.esm"},{index=56496,plugin="Morrowind.esm"},{index=56497,plugin="Morrowind.esm"},{index=56498,plugin="Morrowind.esm"},{index=56499,plugin="Morrowind.esm"},{index=56500,plugin="Morrowind.esm"},{index=56501,plugin="Morrowind.esm"},{index=56568,plugin="Morrowind.esm"},{index=56570,plugin="Morrowind.esm"},{index=56572,plugin="Morrowind.esm"},{index=56573,plugin="Morrowind.esm"},{index=56574,plugin="Morrowind.esm"},{index=56575,plugin="Morrowind.esm"},{index=56666,plugin="Morrowind.esm"},{index=56674,plugin="Morrowind.esm"},{index=8262,plugin="Requiem_Cities.omwaddon"},{index=8213,plugin="Requiem_Cities.omwaddon"},{index=8214,plugin="Requiem_Cities.omwaddon"},{index=8216,plugin="Requiem_Cities.omwaddon"},{index=8217,plugin="Requiem_Cities.omwaddon"},{index=8228,plugin="Requiem_Cities.omwaddon"},{index=8491,plugin="Requiem_Cities.omwaddon"}}
local probes={};local started=false;local index=0;local waiting=false;local count=0
local function obj(id,plugin)return world.getObjectByFormId(core.getFormId(plugin,id))end
local liveIndex=0;local delay=0
local function nextLive()
 liveIndex=liveIndex+1
 if liveIndex>#jobs*2 then print("SEAT_LIVE_DONE",#jobs*2);return end
 local n=(liveIndex-1)%2+1;local j=math.floor((liveIndex-1)/2)+1
 probes[3-n]:teleport("Balmora, Eight Plates",util.vector3(100,700,-261),{onGround=true})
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
 p:teleport('Balmora, Eight Plates',util.vector3(100,900,-260),{onGround=true})
 for n,base in ipairs({'brara morvayn','huleeya'})do
  local npc=world.createObject(base);npc:addScript('scripts/Requiem/chair_actor.lua');npc:addScript('tools/cities_seating_audit_actor.lua')
  npc:teleport('Balmora, Eight Plates',util.vector3(100+n*50,1000,-260),{onGround=true});probes[n]=npc
 end
 nextJob()
end},eventHandlers={SeatAuditMove=function(d)
 probes[d.probe]:teleport('Balmora, Eight Plates',d.pos,{onGround=d.ground==true})
 probes[d.probe]:sendEvent('SeatAuditMoved',{serial=d.serial})
end,SeatLiveResult=function(d)
 print('SEAT_LIVE',jobs[d.serial].plugin,jobs[d.serial].index,d.probe,d.status,d.detail or '')
 delay=8
end,SeatAuditResult=function(d)
 if not waiting or d.serial~=index then return end
 print('SEAT_AUDIT',jobs[index].plugin,jobs[index].index,d.probe,d.fits,d.detail)
 count=count+1;if count==2 then waiting=false;nextJob()end
end}}
