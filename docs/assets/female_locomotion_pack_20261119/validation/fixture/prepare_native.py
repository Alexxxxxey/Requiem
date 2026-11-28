from pathlib import Path
import shutil,plistlib,struct
root=Path('/private/tmp/requiem-female-locomotion-20261119');p=root/'native';p.mkdir(exist_ok=True)
src=Path('/private/tmp/requiem-running-jump-20261119/native');shutil.copytree(src/'data',p/'data',dirs_exist_ok=True)
for name in ['settings.cfg','openmw.cfg']:(p/name).write_text((src/name).read_text().replace(str(src),str(p)))
a=p/'Female Locomotion Review.app';shutil.copytree(src/'Running Jump Review.app',a,dirs_exist_ok=True)
e=a/'Contents/MacOS/sprint-camera-check';e.write_text(e.read_text().replace(str(src),str(p)));e.chmod(0o755)
i=a/'Contents/Info.plist';v=plistlib.loads(i.read_bytes());v.update(CFBundleName='Female Locomotion Review',CFBundleIdentifier='org.requiem.female-locomotion');i.write_bytes(plistlib.dumps(v))
# Owned test NPC records cloned read-only from vanilla, outside live profile.
raw=Path('/Users/aleksey/Games/The Elder Scrolls III Morrowind GOTY/Data Files/Morrowind.esm').read_bytes()
def subs(data):
 out=[];i=0
 while i<len(data):
  key,n=struct.unpack_from('<4sI',data,i);out.append((key,data[i+8:i+8+n]));i+=8+n
 return out
def sub(k,d):return struct.pack('<4sI',k,len(d))+d
def rec(k,d):return struct.pack('<4sIII',k,len(d),0,0)+d
wanted={'ranis athrys':'rq_female_loco_probe','caius cosades':'rq_male_loco_probe'};added=[];i=0
while i<len(raw)and len(added)<2:
 k,n,_,_=struct.unpack_from('<4sIII',raw,i);body=raw[i+16:i+16+n];i+=16+n
 if k!=b'NPC_':continue
 ss=subs(body);name=next((v.rstrip(b'\0').decode('cp1251')for k,v in ss if k==b'NAME'),'')
 if name not in wanted:continue
 fields=[]
 for k,v in ss:
  if k in [b'SCRI',b'NPCO',b'AI_W',b'AI_F',b'AI_T',b'AI_E',b'AI_A']:continue
  if k==b'NAME':v=wanted[name].encode()+b'\0'
  fields.append(sub(k,v))
 added.append(rec(b'NPC_',b''.join(fields)))
assert len(added)==2
addon=p/'data/SlowRunProbe.omwaddon';b=addon.read_bytes();addon.write_bytes(b+b''.join(added))
(p/'data/SlowRunProbe.omwscripts').write_text((p/'data/SlowRunProbe.omwscripts').read_text()+'\nNPC: scripts/slow_run/npc.lua\n')
f=p/'data/scripts/slow_run/global.lua';s=f.read_text();s=s.replace("print('SLOW_RUN_FIXTURE_READY',p.recordId)","""for i,id in ipairs({'rq_female_loco_probe','rq_male_loco_probe'})do
  local a=world.createObject(id,1)
  a:teleport(world.getCellByName('Slow Run Timing Study'),util.vector3(i==1 and -500 or 500,0,2),{onGround=true})
  a:sendEvent('FemaleProbeStart',{})
 end
 print('SLOW_RUN_FIXTURE_READY',p.recordId)""");f.write_text(s)
(p/'data/scripts/slow_run/input.lua').write_text('''local core=require('openmw.core');local start
return {interfaceName='RequiemSprintInput',interface={isCustomPressed=function()local t=start and core.getSimulationTime()-start or 0;return t>=22 and t<26 end,isRunPressed=function()return false end},eventHandlers={SlowRunStart=function()start=core.getSimulationTime()end}}
''')
(p/'data/scripts/slow_run/player.lua').write_text('''local self=require('openmw.self');local types=require('openmw.types');local camera=require('openmw.camera')
local anim=require('openmw.animation');local core=require('openmw.core');local emit=print
local owner=require('scripts.Requiem.movement');local update=owner.engineHandlers.onUpdate;local frame=owner.engineHandlers.onFrame
local elapsed,started,done=0,false,false
local function axes(dt)
 if not started then return end
 local t=elapsed;local forward= t>=2 and t<6 or t>=20 and t<27
 self.controls.movement=forward and 1 or 0
 self.controls.sideMovement=t>=6 and t<8 and -1 or t>=8 and t<10 and 1 or t>=10 and t<12 and -1 or t>=12 and t<14 and 1 or 0
 self.controls.run=t>=4 and t<6 or t>=10 and t<14 or t>=20 and t<27
 self.controls.sneak=false;self.controls.yawChange=t>=14 and t<16 and -.8*dt or t>=16 and t<18 and .8*dt or 0
 self.controls.jump=(t>=18.5 and t<18.57)or(t>=21 and t<21.07)or(t>=24 and t<24.07)
 types.Actor.setStance(self,types.Actor.STANCE.Nothing)
 local f=types.Actor.stats.dynamic.fatigue(self);f.current=1000
end
owner.eventHandlers.SlowRunStart=function()
 started=true;elapsed=0;types.Actor.setEquipment(self,{})
 for id in pairs(types.Actor.stats.attributes)do local s=types.Actor.stats.attributes[id](self);s.base=30;s.damage=0;s.modifier=0 end
 for id in pairs(types.NPC.stats.skills)do local s=types.NPC.stats.skills[id](self);s.base=0;s.damage=0;s.modifier=0 end
 local f=types.Actor.stats.dynamic.fatigue(self);f.base=1000;f.current=1000
 emit('FEMALE_PROBE_READY',types.NPC.record(self).isMale,anim.hasGroup(self,'requiemfemalejump'))
end
owner.engineHandlers.onFrame=function(dt)
 if frame then frame(dt)end;axes(dt)
 if started then camera.setMode(elapsed>=24.1 and elapsed<24.28 and camera.MODE.FirstPerson or camera.MODE.ThirdPerson,true);camera.showCrosshair(false)end
end
owner.engineHandlers.onUpdate=function(dt)
 if not started or core.isWorldPaused()then return end;elapsed=elapsed+dt;axes(dt);update(dt)
 if elapsed<29 then
  local g=anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)or'<none>'
  emit(string.format('FEMALE_SAMPLE %.6f %s %.6f %.6f %.6f %s %.6f %.6f %.6f %s',elapsed,g,anim.getCurrentTime(self,g)or-1,types.Actor.getCurrentSpeed(self),self.position.z,tostring(camera.getMode()),anim.getTextKeyTime(self,'runforward: loop stop')or-1,anim.getTextKeyTime(self,'idle: loop stop')or-1,anim.getCurrentTime(self,'requiemfemalejump')or-1,tostring(anim.hasGroup(self,'requiemfemalejump'))))
 elseif not done then done=true;emit('FEMALE_PROBE_COMPLETE')end
end
return owner
''')
(p/'data/scripts/slow_run/npc.lua').write_text('''local self=require('openmw.self');local types=require('openmw.types');local anim=require('openmw.animation');local core=require('openmw.core')
if not self.recordId:find('rq_.*_loco_probe')then return {}end
local elapsed,started=0,false
return {eventHandlers={FemaleProbeStart=function()started=true;types.Actor.setEquipment(self,{});print('NPC_SEX_PROBE',self.recordId,types.NPC.record(self).isMale,anim.hasGroup(self,'requiemfemalejump'))end},engineHandlers={onUpdate=function(dt)
 if not started or core.isWorldPaused()then return end;elapsed=elapsed+dt
 self.controls.movement=elapsed>=3 and elapsed<8 and .4 or elapsed>=9 and elapsed<14 and 1 or 0
 self.controls.sideMovement=0;self.controls.run=elapsed>=9 and elapsed<14
 types.Actor.setStance(self,types.Actor.STANCE.Nothing)
 if elapsed<16 then local g=anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)or'<none>';print('NPC_LOCO_SAMPLE',self.recordId,elapsed,g,anim.getCurrentTime(self,g),anim.hasGroup(self,'requiemfemalejump'),anim.getTextKeyTime(self,'runforward: loop stop'),anim.getTextKeyTime(self,'idle: loop stop'))end
end}}
''')
print(p)
