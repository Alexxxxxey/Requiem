local self=require('openmw.self');return{engineHandlers={onUpdate=function()self:enableAI(false);self.controls.movement=0;self.controls.sideMovement=0 end}}
