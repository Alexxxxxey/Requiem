local world=require('openmw.world')
local util=require('openmw.util')
local started=false
return {engineHandlers={onUpdate=function()
 local p=world.players[1];if not p or started then return end;started=true
 world.setGameTimeScale(0)
 local g=world.mwscript.getGlobalVariables(p);g.chargenstate=-1;g.gamehour=13
 p:teleport(world.getCellByName('Slow Run Timing Study'),util.vector3(0,0,2),{onGround=true})
 p:sendEvent('SlowRunStart',{})
 for i,id in ipairs({'rq_female_loco_probe','rq_male_loco_probe'})do
  local a=world.createObject(id,1)
  a:teleport(world.getCellByName('Slow Run Timing Study'),util.vector3(i==1 and -500 or 500,0,2),{onGround=true})
  a:sendEvent('FemaleProbeStart',{})
 end
 print('SLOW_RUN_FIXTURE_READY',p.recordId)
end}}
