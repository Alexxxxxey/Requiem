local world=require('openmw.world');local util=require('openmw.util');local types=require('openmw.types');local started=false;local opened={}
local function go(d)
 local p=world.players[1];if not p then return end
 p:teleport(d.cell,d.cell=='Balmora'and util.vector3(-22878,-16960,571)or util.vector3(279,-259,4),{onGround=true})
 if d.cell=='Balmora'or opened[d.cell]then return end;opened[d.cell]=true
 for _,o in ipairs(world.getCellByName(d.cell):getAll())do if types.NPC.objectIsInstance(o)then o:teleport(d.cell,util.vector3(350,-250,1),{onGround=true})end;if types.Door.objectIsInstance(o)and not types.Door.isTeleport(o)and types.Door.isClosed(o)then o:teleport(d.cell,o.position,{onGround=false,rotation=util.transform.rotateZ(o.rotation:getYaw()+math.pi/2)})end end
end
return{engineHandlers={onUpdate=function()local p=world.players[1];if p and not started then started=true;world.setGameTimeScale(0);local g=world.mwscript.getGlobalVariables(p);g.chargenstate=-1;g.gamehour=12;go({cell='Balmora, Lucky Lockup'})end end},eventHandlers={CitiesReviewGo=go}}
