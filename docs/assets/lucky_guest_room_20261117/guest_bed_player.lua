-- Private wrapper delegates actual PLAYER input/frames to the unmodified bed owner.
local owner=require('scripts.Requiem.bed_player');local I=require('openmw.interfaces');local self=require('openmw.self');local core=require('openmw.core');local types=require('openmw.types');local input=require('openmw.input');local camera=require('openmw.camera')
local job;local elapsed=0;local rest=0;local started=false;local lying=false;local requestedRise=false;local last
local changed=owner.eventHandlers.UiModeChanged;owner.eventHandlers.UiModeChanged=function(d)print('PLAYER_BED_UI',d.oldMode or 'nil',d.newMode or 'nil',tostring(d.arg),'mode',I.UI.getMode());changed(d);local q=owner.engineHandlers.onSave();print('BED_AFTER_UI',q and q.phase,'profile',d.arg and require('scripts.Requiem.bed_motion').profile(d.arg)and'yes'or'no')end
local frame=owner.engineHandlers.onFrame
local function done(status,detail)local d=job;job=nil;core.sendGlobalEvent('ReviewBedResult',{ref=d.ref,status=status,detail=detail or tostring(self.position)})end
owner.eventHandlers.ReviewBedPlayer=function(d)types.Actor.stats.dynamic.health(self).base=100;types.Actor.stats.dynamic.health(self).current=100;job=d;elapsed=0;rest=0;started=false;lying=false;requestedRise=false;last=nil;I.Controls.overrideMovementControls(false);types.Player.setControlSwitch(self,types.Player.CONTROL_SWITCH.Controls,true);camera.setMode(camera.MODE.ThirdPerson,true);I.UI.setPauseOnMode(I.UI.MODE.Rest,false)end
owner.engineHandlers.onFrame=function(dt)
 frame(dt);if not job then return end;elapsed=elapsed+dt
 if not started and elapsed>.8 then started=true;I.RequiemBed.prepareAdmission(job.bed);I.UI.addMode(I.UI.MODE.Rest,{target=job.bed});print('PLAYER_BED_BEGIN',job.ref)end
 local scene=owner.engineHandlers.onSave();local phase=scene and scene.phase
 if phase~=last then print('PLAYER_BED_PHASE',job.ref,phase or 'idle',tostring(self.position));last=phase end
 if phase=='resting'then lying=true;rest=rest+dt;if rest>1.2 and not requestedRise then requestedRise=true;owner.engineHandlers.onKeyPress({code=input.KEY.W})end end
 if started and lying and requestedRise and not scene then
  if types.Actor.isOnGround(self)and math.abs(self.position.z-257)<5 then done('PASS')else done('FAIL','ungrounded floor return '..tostring(self.position))end
 elseif elapsed>35 then done('FAIL','timeout phase '..tostring(phase)..' lying '..tostring(lying))end
end
return owner
