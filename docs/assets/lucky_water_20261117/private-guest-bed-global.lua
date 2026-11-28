local world=require('openmw.world');return{eventHandlers={ReviewBedResult=function(d)print('PLAYER_BED_RESULT',d.ref,d.status,d.detail);world.players[1]:sendEvent('ReviewBedCycleFinished',{})end}}
