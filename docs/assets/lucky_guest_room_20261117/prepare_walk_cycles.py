from pathlib import Path
import json,shutil,re
from build_cities_access_audit import lua
from requiem_cities_lucky_study import angled
r=Path('/private/tmp/lucky-open-stair-20261117');n=Path('/private/tmp/cities-interiors-20261116/native');original=json.loads((r/'walk/cities_access_audit_jobs.json').read_text());template=next(c for c in original if c['key']=='lucky_floor_256');cases=[]
for ref in(0xa4a9,0x2490):
 c={**template,'key':'guest_bed_'+hex(ref),'entry':[*angled(.5,.5),257],'jobs':[j for j in template['jobs']if j.get('ref')==ref]};assert len(c['jobs'])==1;cases.append(c)
(r/'cycle-walk-jobs.json').write_text(json.dumps(cases,indent=2)+'\n');(n/'data/tools/cities_access_audit_jobs.lua').write_text('return '+lua(cases)+'\n')
p=n/'data/tools/access_player.lua';s=Path('tools/cities_access_audit_player.lua').read_text()
a=angled(0,.5);b=angled(-.30,.5)
s=s.replace('local state;local path;', 'local bedAuditPending=false\nlocal state;local path;')
s=s.replace(' local direct=floorPath(self.position,feet,floor,quietSafe)', ''' -- Private physical walk: explicit doorway/room trace, ordinary controls and collision.
 if state.key:find('guest_bed_')then
  local middle=util.vector3(MIDX,MIDY,257);local door=util.vector3(DOORX,DOORY,257)
  local points=job.bed and{door,middle,feet}or{middle,door,feet};local length=0;local previous=self.position
  for _,q in ipairs(points)do length=length+(q-previous):length();previous=q end
  return{points=points,index=1,length=length,start=self.position,floorRoute=true}
 end
 local direct=floorPath(self.position,feet,floor,quietSafe)'''.replace('MIDX',str(b[0])).replace('MIDY',str(b[1])).replace('DOORX',str(a[0])).replace('DOORY',str(a[1])))
s=s.replace("walk.stop(self);print('ACCESS_RESULT'", "walk.stop(self);print('ACCESS_RESULT'")
needle="state[status=='PASS' and 'pass' or 'fail']=state[status=='PASS' and 'pass' or 'fail']+1;job.done=true"
s=s.replace(needle,needle+"\n if status=='PASS'and job.bed then bedAuditPending=true;self:sendEvent('ReviewBedPlayer',{bed=job.object,ref=job.ref});print('BED_WALK_PAUSED_FOR_CYCLE',job.ref)end")
s=s.replace('return {eventHandlers={AccessCell=function(d)',"return {eventHandlers={ReviewBedCycleFinished=function()bedAuditPending=false end,AccessCell=function(d)")
s=s.replace(' if not state then return end',' if not state or bedAuditPending then return end')
p.write_text(s)
p=n/'data/tools/access_global.lua';s=Path('tools/cities_access_audit_global.lua').read_text().replace("print('ACCESS_ALL_DONE');return end","print('ACCESS_ALL_DONE');print('PLAYER_BEDS_ALL_DONE');return end");s=s.replace('g.gamehour=12;nextCell()','g.gamehour=12;g.rent_balmora_lucky=1;nextCell()');p.write_text(s)
(n/'data/tools/guest_bed_global.lua').write_text("local world=require('openmw.world');return{eventHandlers={ReviewBedResult=function(d)print('PLAYER_BED_RESULT',d.ref,d.status,d.detail);world.players[1]:sendEvent('ReviewBedCycleFinished',{})end}}\n")
# Retain the actual PLAYER bed owner; start the cycle only at the physically reached aisle.
p=n/'data/tools/guest_bed_player.lua';s=p.read_text().replace("elseif elapsed>65", "elseif elapsed>35");p.write_text(s)
(n/'data/CitiesInteriorReview.omwscripts').write_text('GLOBAL: tools/access_global.lua\nGLOBAL: scripts/Requiem/night_rest_global.lua\nGLOBAL: scripts/Requiem/property_rest_global.lua\nGLOBAL: tools/guest_bed_global.lua\nPLAYER: tools/access_player.lua\nPLAYER: scripts/Requiem/property_rest_player.lua\nPLAYER: tools/guest_bed_player.lua\n')
Path('/private/tmp/cities-interiors-20261116/allow-main-launch').touch();print('Prepared two full doorway-walk / PLAYER bed / doorway-return cases')
