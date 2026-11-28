-- Native geometry/animation probe; never registered in the gameplay manifest.
local self=require('openmw.self')
local core=require('openmw.core')
local types=require('openmw.types')
local util=require('openmw.util')
local nearby=require('openmw.nearby')
local anim=require('openmw.animation')
local I=require('openmw.interfaces')
local bed=require('scripts.Requiem.bed_motion')
local chair=require('scripts.Requiem.chair_motion')
local landing=require('scripts.Requiem.teleport_safety')
local cfg=require('scripts.Requiem.balance_config').nightRest
local poses
local job,stage,seed,fit,group,root,rotation,clip,current
local variants,clips,notes,details,seen,usable
local directions={{200,0,100},{-200,0,100},{0,200,100},{0,-200,100}}
local segments={{1,2},{2,3},{2,4},{4,5},{5,6},{2,7},{7,8},{8,9},{1,10},{10,11},{11,12},{1,13},{13,14},{14,15}}
local function note(s)
 if #notes<12 then notes[#notes+1]=s end
end
local function finish(status)
 if current then anim.cancel(self,current);current=nil end
 core.sendGlobalEvent('FAuditResult',{serial=job.serial,probe=job.probe,status=status,
  variants=variants,clips=clips,notes=table.concat(notes,';'),details=table.concat(details,';')})
 if job.witness then core.sendGlobalEvent('FAuditWitness',{serial=job.serial,probe=job.probe,witness=job.witness})end
 job=nil
end
local function move(point,yaw,nextStage)
 stage='moving';job.nextStage=nextStage
 core.sendGlobalEvent('FAuditMove',{serial=job.serial,probe=job.probe,position=point,rotation=yaw})
end
local function nextSeed()
 seed=seed+1
 local count=job.kind=='bed' and bed.capacity(job.ref)*2*#cfg.walkAisleOffsets or 4
 if seed>count then
  finish(usable==0 and 'BLOCKED' or (#notes>0 and 'FAIL' or 'PASS'));return
 end
 if job.kind=='seat' then
  move(job.ref.position+job.ref.rotation*util.vector3(unpack(directions[seed])),job.ref.rotation,'fit')
 else stage='fit' end
end
local function samplePoints(points)
 local h,w=bed.actorScales(self)
 local out={}
 for i,p in ipairs(points) do out[i]=root+rotation*util.vector3(p[1]*w,p[2]*w,p[3]*h) end
 return out
end
local function geometry(data)
 local options={ignore=job.ref,collisionType=nearby.COLLISION_TYPE.World+nearby.COLLISION_TYPE.Door+nearby.COLLISION_TYPE.HeightMap}
 local found={}
 for sample,points in ipairs(data.bones) do
  local world=samplePoints(points)
  local admitted=job.kind~='bed' or (sample>=5 and sample<=7 and job.poseAllowed) or job.entryAllowed
  if admitted then
  for _,line in ipairs(segments) do
   for _,dx in ipairs({-3,0,3}) do
    local offset=rotation*util.vector3(dx,0,0)
    local hit=nearby.castRay(world[line[1]]+offset,world[line[2]]+offset,options)
    if hit.hit then
     local floor=hit.hitNormal and hit.hitNormal.z>.8
     local lowFoot=(line[2]==12 or line[2]==15) and hit.hitPos.z-math.min(world[line[1]].z,world[line[2]].z)<=4
     if not (floor and lowFoot) then
      local name=hit.hitObject and hit.hitObject.recordId or 'terrain'
      -- Retain one reproducible visual witness, preferring the stable pose.
      -- These priorities belong only to the opt-in diagnostic, never gameplay.
      local score=(sample>=5 and sample<=7)and 30 or (sample==1 or sample==10)and 10 or 20
      if not job.witness or score>job.witness.score then
       job.witness={score=score,group=group,progress=data.progress[sample],sample=sample,
        root={root.x,root.y,root.z},yaw=rotation:getYaw(),hit=name,bones=line[1]..'-'..line[2],seed=seed}
      end
      local key=line[1]..'-'..line[2]..':'..name
      if not found[key] then
       found[key]=true;note('CLIP '..key..' @'..sample)
      end
     end
    end
   end
  end
  end
 end
 if job.kind=='bed' and #job.pillows>0 then
  local points=samplePoints(data.bones[5]);local direction=points[3]-points[1]
  direction=util.vector3(direction.x,direction.y,0)
  local middle=util.vector3(0,0,0)
  for _,pillow in ipairs(job.pillows) do middle=middle+pillow.position end
  middle=middle*(1/#job.pillows)
  local toward=middle-points[1];toward=util.vector3(toward.x,toward.y,0)
  if toward:length()>20 and direction:length()>1 then
   local dot=direction:dot(toward)/(direction:length()*toward:length())
   details[#details+1]=string.format('pillow=%.3f',dot)
   if dot<-.6 then note('PILLOW_REVERSED') end
  end
 end
end
local function play()
 if current then anim.cancel(self,current) end
 local progress=({.01,poses[group].progress[5],.95})[clip]
 local opts={startKey='start',stopKey='stop',startPoint=progress,speed=0,loops=0,autoDisable=false,priority=anim.PRIORITY.Scripted}
 I.AnimationController.playBlendedAnimation(group,opts)
 current=group;stage='check'
 if opts.skip then note('PLAY_VETO '..group) end
end
local function fitting()
 local row=job.kind=='bed' and bed.profile(job.ref) or chair.profile(job.ref)
 if not row then finish('UNSUPPORTED');return end
 if job.kind=='bed' then
  local side=math.floor((seed-1)/#cfg.walkAisleOffsets)
  local north=side%2==1;local berth=math.floor(side/2)+1
  local along=cfg.walkAisleOffsets[1+(seed-1)%#cfg.walkAisleOffsets]
  fit=bed.fit(job.ref,north,self,nearby,along,nil,berth)
  job.poseAllowed=bed.clearEdge(job.ref,north,self,fit,nearby,false)
  job.entryAllowed=job.poseAllowed
  details[#details+1]='bedside/'..tostring(north)..'/'..berth..'/'..along..'='..tostring(job.poseAllowed)
  if job.poseAllowed then usable=usable+1 end
  if not job.entryAllowed then
   details[#details+1]='approach-blocked/'..seed
  end
  root,rotation=bed.anchor(job.ref,north,fit),bed.rotation(job.ref,north)
  group=bed.group(north,job.ref,self,fit)
 else
  fit=chair.fit(job.ref,self,row,nearby,nil,function(f)return chair.canEnter(self,f,landing)end)
  if not fit then nextSeed();return end
  usable=usable+1
  root,rotation=fit.anchor,util.transform.rotateZ(fit.yaw)
  group=chair.group(fit,root.z)
 end
 local key=group..'/'..tostring(root)..'/'..tostring(rotation:getYaw())
 if job.kind=='bed' then key=key..'/'..tostring(job.poseAllowed) end
 if seen[key] then nextSeed();return end
 seen[key]=true;variants=variants+1
 if not poses[group] or not anim.hasGroup(self,group) then note('MISSING_CLIP '..group);nextSeed();return end
 geometry(poses[group])
 details[#details+1]=group
 clip=1;move(root,rotation,'play')
end
return {engineHandlers={onUpdate=function()
 if not job then return end
 self:enableAI(false)
 self.controls.movement=0;self.controls.sideMovement=0;self.controls.yawChange=0
 if not anim.hasAnimation(self) then return end
 if not poses then
  local race=types.NPC.record(self).race
  poses=require((race=='argonian' or race=='khajiit') and 'scripts.furniture_audit.xbase_animkna' or 'scripts.furniture_audit.xbase_anim')
 end
 if stage=='warm' then
  if job.kind=='bed' and not bed.profile(job.ref) then finish('UNSUPPORTED') else nextSeed() end
 elseif stage=='fit' then fitting()
 elseif stage=='play' then play()
 elseif stage=='check' then
  if anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)~=group then note('INACTIVE_CLIP '..group) end
  clips=clips+1;clip=clip+1
  if clip>3 then nextSeed() else play() end
 end
end},eventHandlers={FAuditJob=function(data)
 if current then anim.cancel(self,current);current=nil end
 job,stage,seed=data,'warm',0
 variants,clips,notes,details,seen,usable=0,0,{},{},{},0
end,FAuditMoved=function(data)
 if job and data.serial==job.serial then stage=job.nextStage end
end}}
