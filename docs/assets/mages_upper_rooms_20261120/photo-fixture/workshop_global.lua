local world=require('openmw.world')
local util=require('openmw.util')
local done=false
return {engineHandlers={onUpdate=function()
 local p=world.players[1];if not p or done then return end
 done=true;world.setGameTimeScale(0)
 local v=world.mwscript.getGlobalVariables(p);v.chargenstate=-1;v.gamehour=12
 p:teleport('Balmora, Guild of Mages',util.vector3(200,-110,6),{onGround=true})
end}}
