local world=require('openmw.world');local util=require('openmw.util');local core=require('openmw.core');local rows=require('tools.fit_views');local lane=require('tools.fit_lane');local step=0;local wait=0;local index=0
local function view()
 index=index+1;local r=rows[index];local p=world.players[1]
 if not r then p:teleport('Balmora',util.vector3(unpack(lane.points[1])),{onGround=true});step=5;wait=180;return end
 local q=util.vector3(unpack(r.stand));if p.cell.name~=r.cell or(p.position-q):length()>64 then p:teleport(r.cell,q,{onGround=true})end;p:sendEvent('FitView',r)
end
return {engineHandlers={onUpdate=function()
 local p=world.players[1];if not p then return end
 if step==0 then world.setGameTimeScale(0);world.mwscript.getGlobalVariables(p).chargenstate=-1
 local door=world.getObjectByFormId(core.getFormId('Morrowind.esm',0xa3b6));local dest=require('tools.fit_exit');p:teleport('Balmora',util.vector3(unpack(dest)),{onGround=true});step=1;wait=180 end
 if wait>0 then wait=wait-1;if wait==0 then
 if step==1 then world.getObjectByFormId(core.getFormId('Morrowind.esm',0xa0bb)):activateBy(p);step=2;wait=180
 elseif step==2 then print('FIT_DOOR_IN',p.cell.name,p.position);assert(p.cell.name=='Balmora, Guild of Mages'and(p.position-util.vector3(unpack(require('tools.fit_inside')))):length()<20,'Wrong entry');world.getObjectByFormId(core.getFormId('Morrowind.esm',0xa3b6)):activateBy(p);step=3;wait=180
 elseif step==3 then print('FIT_DOOR_OUT',p.cell.name,p.position);assert(p.cell.name=='Balmora','Wrong exit');step=4;view()
 elseif step==5 then print('FIT_LANE_START');p:sendEvent('FitLane',lane)end end end
end},eventHandlers={FitNext=function()view()end,FitLaneDone=function(d)print('FIT_LANE_DONE',d.pass);assert(d.pass,'Exterior lane failed');print('FIT_VIEWS_DONE')end}}
