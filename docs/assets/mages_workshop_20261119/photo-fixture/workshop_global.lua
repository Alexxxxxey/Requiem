local world=require('openmw.world')
local util=require('openmw.util')
local started=false
return {engineHandlers={onUpdate=function()
 if started or not world.players[1]then return end;started=true
 local p=world.players[1];world.setGameTimeScale(0)
 local vars=world.mwscript.getGlobalVariables(p);vars.chargenstate=-1;vars.gamehour=13
 p:teleport('Balmora, Guild of Mages',util.vector3(200,-110,6),{onGround=true})
 print('WORKSHOP_PHOTO_READY; same reviewed addon; no probe NPCs')
end}}
