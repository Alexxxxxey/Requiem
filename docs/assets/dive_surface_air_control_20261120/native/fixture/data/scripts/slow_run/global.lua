local world=require('openmw.world')
local util=require('openmw.util')
local core=require('openmw.core')
local begin,index
local cases={{'standing','Dive Dry Study',66},{'low','Dive Low Study',130},
 {'reverse','Dive Dry Study',514},{'deep','Dive Deep Study',514},
 {'idle','Dive Deep Study',514},{'turn','Dive Deep Study',514},
 {'shallow','Dive Shallow Study',514},{'camera','Dive Deep Study',514}}
return {engineHandlers={onUpdate=function()
 local p=world.players[1];if not p then return end
 if not begin then
  begin=core.getSimulationTime();world.setGameTimeScale(0)
  local g=world.mwscript.getGlobalVariables(p);g.chargenstate=-1;g.gamehour=13
 end
 local n=math.floor((core.getSimulationTime()-begin)/6)+1
 if n>#cases or index==n then return end
 index=n
 p:teleport(world.getCellByName(cases[n][2]),util.vector3(0,-120,cases[n][3]),
  {onGround=true,rotation=util.transform.rotateZ(0)})
 p:sendEvent('DiveCase',{name=cases[n][1],index=n})
 print('STUDY_CASE_BEGIN',cases[n][1],n)
end}}
