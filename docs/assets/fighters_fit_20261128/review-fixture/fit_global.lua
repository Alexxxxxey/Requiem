local world=require('openmw.world');local util=require('openmw.util');local core=require('openmw.core');local types=require('openmw.types');local route=require('tools.fit_lane');local rows=require('tools.fit_views');local step=0;local wait=0;local index=0
local function view()
 index=index+1;local r=rows[index];if not r then local p=world.players[1];p:teleport('Balmora',util.vector3(unpack(route.points[1])),{onGround=true});step=5;wait=120;return end
 local p=world.players[1];if r.openDorm~=nil then local o=world.getObjectByFormId(core.getFormId('Requiem_Cities.omwaddon',0x3a01));if (r.openDorm and types.Door.isClosed(o))or(not r.openDorm and types.Door.isOpen(o))then o:activateBy(p)end end;local q=util.vector3(unpack(r.stand));if p.cell.name~=r.cell or(p.position-q):length()>64 then p:teleport(r.cell,q,{onGround=true})end;p:sendEvent('FitView',r)
end
return {engineHandlers={onUpdate=function()
 local p=world.players[1];if not p then return end
 if step==0 then world.setGameTimeScale(0);world.mwscript.getGlobalVariables(p).chargenstate=-1;p:teleport('Balmora',util.vector3(-22322,-13732,509),{onGround=true});step=1;wait=120 end
 if wait>0 then wait=wait-1;if wait==0 then
  if step==1 then world.getObjectByFormId(core.getFormId('Morrowind.esm',0x8029)):activateBy(p);step=2;wait=120
  elseif step==2 then print('FIT_DOOR_IN',p.cell.name,tostring(p.position));assert(p.cell.name=='Balmora, Guild of Fighters' and math.abs(p.position.y+64)<20,'Wrong entry destination');world.getObjectByFormId(core.getFormId('Morrowind.esm',0xdd8d)):activateBy(p);step=3;wait=120
  elseif step==5 then print('FIT_LANE_START');p:sendEvent('FitLane',route)
  elseif step==3 then print('FIT_DOOR_OUT',p.cell.name,tostring(p.position));assert(p.cell.name~='Balmora, Guild of Fighters','Exit failed');step=4;view() end
 end end
end},eventHandlers={FitNext=function()local r=rows[index];if r and r.openDorm~=nil then local o=world.getObjectByFormId(core.getFormId('Requiem_Cities.omwaddon',0x3a01));print('FIT_DORM_STATE',r.name,types.Door.isOpen(o));assert(types.Door.isOpen(o)==r.openDorm,'Door pose failed')end;view()end,FitLaneDone=function(d)print('FIT_LANE_DONE',d.pass);assert(d.pass,'Exterior lane failed');print('FIT_VIEWS_DONE')end}}
