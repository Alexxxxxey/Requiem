local world=require('openmw.world')
local util=require('openmw.util')
local done=false
return {engineHandlers={onUpdate=function()
 if done or not world.players[1]then return end;done=true
 local p=world.players[1];world.setGameTimeScale(0)
 local g=world.mwscript.getGlobalVariables(p);g.chargenstate=-1;g.gamehour=13
 p:teleport('Balmora, Guild of Mages',util.vector3(-450,-495,-250),{onGround=true})
 p:sendEvent('OpenStairsStart',{})
 print('OPEN_STAIRS_REVIEW_READY; one initial teleport; ordinary PLAYER walk thereafter')
end}}
