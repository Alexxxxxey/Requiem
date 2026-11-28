from pathlib import Path
import json,shutil
import build_cities_access_audit as a
r=Path('/private/tmp/lucky-followup-20261117');n=Path('/private/tmp/cities-interiors-20261116/native');a.CASES=tuple(c for c in a.CASES if c[0]=='lucky');a.export(Path.home()/'Library/Preferences/openmw/openmw.cfg',r/'stage/Requiem_Cities.omwaddon',r/'kitchen-walk',Path('/private/tmp/cities-interiors-20261116/geometry'),True);p=r/'kitchen-walk/cities_access_audit_jobs.json';jobs=json.loads(p.read_text())
for c in jobs:
 if c['key']=='lucky_floor_0':c['jobs'] += [dict(ref=0x5c6ec,plugin='Morrowind.esm',name='till on rotated worktable',floor=0,points=[[490,120,1],[500,140,1]]),dict(id='firebox',name='open firebox approach',floor=0,points=[[450,240,1]])]
 if c['key']=='lucky_floor_256':
  c['jobs'].append(dict(id='rear_corner',name='cleared rear corner',floor=256,points=[[-100,375,257]]))
  for f in c['jobs']:
   if f.get('ref')==0x24b4:f['points']=[[270,355,257]]
p.write_text(json.dumps(jobs,indent=2)+'\n');(n/'data/tools/cities_access_audit_jobs.lua').write_text('return '+a.lua(jobs)+'\n')
for source,target in [('cities_access_audit_player.lua','access_player.lua'),('cities_access_audit_global.lua','access_global.lua'),('cities_access_audit_routes.lua','cities_access_audit_routes.lua')]:shutil.copy2(r/'kitchen-walk/tools'/source,n/'data/tools'/target)
(n/'data/CitiesInteriorReview.omwscripts').write_text('GLOBAL: tools/access_global.lua\nPLAYER: tools/access_player.lua\n');Path('/private/tmp/cities-interiors-20261116/allow-main-launch').touch();print({c['key']:len(c['jobs'])for c in jobs})
