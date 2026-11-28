local world=require('openmw.world')
local util=require('openmw.util')
local started=false
return {engineHandlers={onUpdate=function()
 local p=world.players[1];if not p or started then return end;started=true
 world.setGameTimeScale(0)
 local g=world.mwscript.getGlobalVariables(p);g.chargenstate=-1;g.gamehour=13
 p:teleport(world.getCellByName('Slow Run Timing Study'),util.vector3(0,0,2),{onGround=true})
 p:sendEvent('SlowRunStart',{})
 print('SLOW_RUN_FIXTURE_READY',p.recordId)
end}}
