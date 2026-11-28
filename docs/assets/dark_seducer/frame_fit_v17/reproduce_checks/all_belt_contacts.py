"""Bounded actual core/trim versus every existing Belt / surface, canonical EPS."""
import argparse,hashlib,json,sys
from pathlib import Path
import bpy
ROOT=Path('/Users/aleksey/Code/Requiem/Requiem');sys.path.insert(0,str(ROOT/'tools'))
import check_dark_seducer_construction as c
import check_dark_seducer_fit as f
p=argparse.ArgumentParser();p.add_argument('--study-dir',type=Path,required=True);p.add_argument('--profile',type=Path,required=True)
a=p.parse_args(sys.argv[sys.argv.index('--')+1:]);study=a.study_dir.resolve();profile=a.profile.resolve()
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
paths=[profile,Path(c.__file__),ROOT/'tools/armor_mesh_contacts.py',*(study/f'armor_{pose}_pose.blend' for pose in ('t','stride'))]
pins={str(path):sha(path) for path in paths};cfg=json.loads(profile.read_text());c.SETTINGS=cfg['constructionChecks'];c.FIT_SETTINGS=cfg['fitChecks'];c.EPS=c.SETTINGS['crossingEpsilonNative']
rows={}
for pose in ('t','stride'):
 bpy.ops.wm.open_mainfile(filepath=str(study/f'armor_{pose}_pose.blend'));graph=bpy.context.evaluated_depsgraph_get()
 belt=[f.evaluated_surface(obj,graph) for obj in bpy.data.collections['Armor'].objects if obj.type in ('MESH','CURVE') and obj.name.startswith('Belt /')]
 sides=[f.evaluated_surface(obj,graph) for obj in bpy.data.collections['Armor'].objects if obj.type in ('MESH','CURVE') and obj.name.startswith(('Hip -1 / curved leaf ','Hip -1 / leaf ','Hip 1 / curved leaf ','Hip 1 / leaf '))]
 assert belt and sides
 hits,_,_=c.intersections(c.pack(belt),c.pack(sides));row=c.summarize(hits)
 row.update(status='PASS actual all-Belt/core-trim contacts' if not hits else 'FAIL actual all-Belt/core-trim contacts',beltObjects=[r['name'] for r in belt],sideCoreAndTrimObjects=[r['name'] for r in sides])
 rows[pose]=row;print('ACTUAL_ALL_BELT',pose,len(hits),flush=True)
assert all(sha(Path(path))==value for path,value in pins.items())
r=dict(status='PASS all-Belt contacts T/stride' if all(row['status'].startswith('PASS') for row in rows.values()) else 'FAIL all-Belt contacts T/stride',inputSha256=pins,checkerSha256=sha(Path(__file__)),crossingEpsilonNative=c.EPS,poses=rows,inputFilesUnchanged=True,scope='Every Belt / object, including hidden originals, versus canonical actual Hip side core/trim prefixes in saved T and stride. Actual evaluated triangles; unchanged canonical pack/intersections and EPS. Skirt suspension tabs intentionally touching metal are excluded by their own names. Not general collision, all-pose belt or art acceptance.')
(study/'all_belt_contact_review.json').write_text(json.dumps(r,indent=2)+'\n');raise SystemExit(0 if r['status'].startswith('PASS') else 1)
