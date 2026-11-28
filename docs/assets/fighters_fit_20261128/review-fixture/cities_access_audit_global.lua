-- Opt-in review only: each floor/whole-chain case has one isolated start.
-- Never register this audit in a shipped gameplay manifest.
local world=require('openmw.world');local core=require('openmw.core');local util=require('openmw.util');local types=require('openmw.types')
local cases=require('tools.cities_access_audit_jobs')
local index=0;local frames=0;local once=false;local parkedBand;local openPoses={}
local function parkBystanders(c,p)
 -- Keep their navigation agents loaded, but on an untested floor away from
 -- the PLAYER. Removing every NPC can leave stale/missing interior navmeshes.
 local band
 for i,row in ipairs(c.parking or{})do if not band or math.abs(row.floor-p.position.z)>math.abs(c.parking[band].floor-p.position.z)then band=i end end
 if not band or band==parkedBand then return end
 parkedBand=band;local points=c.parking[band].points
 for i,row in ipairs(c.residents or{})do
  local o=world.getObjectByFormId(core.getFormId(row.plugin,row.ref))
  if o and o:isValid()then local q=points[(i-1)%#points+1];o:teleport(c.cell,util.vector3(unpack(q)),{onGround=true});print('ACCESS_PARK_NPC',c.key,row.ref,c.parking[band].floor)end
 end
end
local function nextCell()
 index=index+1;if not cases[index]then print('ACCESS_ALL_DONE');return end
 local c=cases[index];local p=world.players[1]
 world.getCellByName(c.cell):getAll();parkedBand=nil
 p:teleport(c.cell,util.vector3(unpack(c.entry)),{onGround=true});frames=30
end
return {engineHandlers={onUpdate=function()
 local p=world.players[1];if not p then return end
 if not once then once=true;world.setGameTimeScale(0);local g=world.mwscript.getGlobalVariables(p);g.chargenstate=-1;g.gamehour=12;nextCell()end
 if cases[index]then parkBystanders(cases[index],p)end
 if frames>0 then frames=frames-1;if frames==0 then
  local c=cases[index]
  -- Exercise native activation and wait for the actual open state. The
  -- armoury is deliberately locked; log its real difficulty before an explicit
  -- review-only unlock in this disposable world. This is not a lockpick test.
  -- Other interiors retain the prior
  -- pose-only isolation, which does not certify rental/lock activation.
  for _,o in ipairs(world.getCellByName(c.cell):getAll())do
   if types.Door.objectIsInstance(o)and not types.Door.isTeleport(o)and not openPoses[tostring(o)]then
    openPoses[tostring(o)]=true
    if c.reviewUnlockDoors and types.Lockable.isLocked(o)then
     print('ACCESS_REVIEW_UNLOCK',o,types.Lockable.getLockLevel(o))
     types.Lockable.unlock(o)
    end
    if types.Door.isClosed(o)then
     if c.nativeDoors then o:activateBy(p)
     else o:teleport(c.cell,o.position,{onGround=false,rotation=util.transform.rotateZ(o.rotation:getYaw()+math.pi/2)})end
    end
    print(c.nativeDoors and 'ACCESS_ACTIVATE_DOOR' or 'ACCESS_OPEN_POSE_DOOR',o)
   end
  end
  frames=-90
 end end
 if frames<0 then frames=frames+1;if frames==0 then
  local c=cases[index]
  for _,o in ipairs(world.getCellByName(c.cell):getAll())do
   if types.Door.objectIsInstance(o)and not types.Door.isTeleport(o)then
    print('ACCESS_DOOR_STATE',o,types.Door.isOpen(o),o.rotation:getYaw())
   end
  end
  local jobs={};for _,j in ipairs(c.jobs)do local o=j.ref and world.getObjectByFormId(core.getFormId(j.plugin,j.ref));if o or not j.ref then local row={};for k,v in pairs(j)do row[k]=v end;row.object=o;jobs[#jobs+1]=row end end
  p:sendEvent('AccessCell',{key=c.key,entry=c.entry,entryFloor=c.entryFloor,levels=c.levels,jobs=jobs,obstacles=c.obstacles,area=c.area,stairs=c.stairs,settleSeconds=c.settleSeconds})
 end end
end},eventHandlers={AccessCellDone=function(d)print('ACCESS_CELL_DONE',d.key,d.pass,d.fail);nextCell()end}}
