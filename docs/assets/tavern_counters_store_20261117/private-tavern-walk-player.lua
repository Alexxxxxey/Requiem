local self=require('openmw.self');local core=require('openmw.core');local types=require('openmw.types');local util=require('openmw.util');local I=require('openmw.interfaces');local camera=require('openmw.camera');local walk=require('scripts.Requiem.bed_approach');local job;local step;local path;local elapsed=0;local sample=0
local function done(status)walk.stop(self);core.sendGlobalEvent('TavernWalkDone',{key=job.key,status=status,step=step,pos=tostring(self.position)});job=nil;path=nil end
return{eventHandlers={TavernWalk=function(d)job=d;step=1;elapsed=0;path=nil;sample=0;I.Controls.overrideMovementControls(true);types.Player.setControlSwitch(self,types.Player.CONTROL_SWITCH.Controls,true);camera.setMode(camera.MODE.FirstPerson,true);print('TAVERN_WALK_AGENT',types.Actor.getPathfindingAgentBounds(self).halfExtents)end},engineHandlers={onFrame=function(dt)
 if not job then return end;elapsed=elapsed+dt;sample=sample+dt;if sample>.3 then sample=0;print('TAVERN_WALK_POSITION',job.key,step,self.position)end
 if not path then local p=job.points[step];if not p then done('PASS');return end;path={points={util.vector3(unpack(p))},index=1}end
 local goal=path.points[1];local result=walk.step(self,path,dt);local d=goal-self.position;local turn=util.normalizeAngle(math.atan2(d.x,d.y)-self.rotation:getYaw());if math.abs(turn)>math.rad(8)then self.controls.movement=0;path.movement=0 end
 if result=='arrived'then
  if not types.Actor.isOnGround(self)then return end
  print('TAVERN_WALK_POINT',job.key,step,'PASS',self.position);step=step+1;path=nil;elapsed=0
 elseif result=='blocked'or elapsed>35 then done('BLOCKED')end
end}}
