local world=require('openmw.world')
local util=require('openmw.util')
local core=require('openmw.core')
local begin,index
local cases={{'deep','Dive Deep Study'},{'shallow','Dive Shallow Study'},
 {'dry','Dive Dry Study'},{'fall','Dive Deep Study'},{'camera','Dive Deep Study'}}
return {engineHandlers={onUpdate=function()
 local p=world.players[1];if not p then return end
 if not begin then
  begin=core.getSimulationTime();world.setGameTimeScale(0)
  local g=world.mwscript.getGlobalVariables(p);g.chargenstate=-1;g.gamehour=13
 end
 local n=math.floor((core.getSimulationTime()-begin)/6)+1
 if n>#cases then return end
 if index==n then return end
 index=n
 p:teleport(world.getCellByName(cases[n][2]),util.vector3(0,-120,514),{onGround=true})
 p:sendEvent('DiveCase',{name=cases[n][1],index=n})
 print('DIVE_CASE_BEGIN',cases[n][1],n)
end}}
