local world=require('openmw.world')
local util=require('openmw.util')
local started=false
return {engineHandlers={onUpdate=function()
 local p=world.players[1];if not p then return end
 if started then
  local v=p.position
  if math.abs(v.x)>1500 or math.abs(v.y)>1500 or v.z < -20 then
   p:teleport(world.getCellByName('Slow Run Timing Study'),util.vector3(0,0,2),{onGround=true})
   print('DIRECTIONAL_REVIEW_RECENTER')
  end
  return
 end
 started=true
 world.setGameTimeScale(0)
 local g=world.mwscript.getGlobalVariables(p);g.chargenstate=-1;g.gamehour=13
 p:teleport(world.getCellByName('Slow Run Timing Study'),util.vector3(0,0,2),{onGround=true})
 p:sendEvent('SlowRunStart',{})
 print('SLOW_RUN_FIXTURE_READY',p.recordId)
end}}
