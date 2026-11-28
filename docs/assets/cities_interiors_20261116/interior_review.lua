local world=require('openmw.world');local util=require('openmw.util');local started=false
local poses={['Balmora, Guild of Mages']={-450,-495,-244},['Balmora, Guild of Fighters']={253,192,-117},['Balmora, Lucky Lockup']={279,-259,4}}
local function go(d)local p=world.players[1];if p then p:teleport(d.cell,util.vector3(unpack(poses[d.cell])),{onGround=true})end end
return {engineHandlers={onUpdate=function()local p=world.players[1];if p and not started then started=true;world.setGameTimeScale(0);local g=world.mwscript.getGlobalVariables(p);g.chargenstate=-1;g.gamehour=12;go({cell='Balmora, Guild of Mages'})end end},eventHandlers={CitiesReviewGo=go}}
