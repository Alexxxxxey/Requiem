local world=require('openmw.world')
local util=require('openmw.util')
local started=false
return {eventHandlers={SlowRunReset=function(data)
 local p=world.players[1];if not p then return end
 p:teleport(world.getCellByName('Slow Run Timing Study'),util.vector3(0,-500,2),{onGround=true})
 print('FIXTURE_GAIT_RESET',data.stage)
end},engineHandlers={onUpdate=function()
 local p=world.players[1];if not p then return end
 if started then
  local v=p.position
  if math.abs(v.x)>1500 or math.abs(v.y)>1500 or v.z < -20 then
   p:teleport(world.getCellByName('Slow Run Timing Study'),util.vector3(0,-1000,2),{onGround=true})
   print('WALK_REVIEW_RECENTER')
  end
  return
 end
 started=true
 world.setGameTimeScale(0)
 local g=world.mwscript.getGlobalVariables(p);g.chargenstate=-1;g.gamehour=13
 p:teleport(world.getCellByName('Slow Run Timing Study'),util.vector3(0,-1000,2),{onGround=true})
 local inv=require('openmw.types').Actor.inventory(p)
 for _,id in ipairs({'common_shirt_01','common_pants_01'}) do world.createObject(id):moveInto(inv) end
 p:sendEvent('SlowRunStart',{})
 print('SLOW_RUN_FIXTURE_READY',p.recordId)
end}}
