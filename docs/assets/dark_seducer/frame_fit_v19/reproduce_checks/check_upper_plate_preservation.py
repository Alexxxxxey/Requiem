"""Prepared read-only exact saved upper leaf/core/trim V17 guard.

The existing fit-scope guard exempts all Hip objects. This additional witness
protects the upper leaf when only lower chart/ornament edits are intended.
"""
import argparse, hashlib, json, sys
from pathlib import Path
import bpy

ROOT=Path('/Users/aleksey/Code/Requiem/Requiem');sys.path.insert(0,str(ROOT/'tools'))
import check_dark_seducer_boot_revision as guard

def sha(path): return hashlib.sha256(path.read_bytes()).hexdigest()
def upper(name):
    return any(name.startswith(f'Hip {side} / curved leaf 0') or name.startswith(f'Hip {side} / leaf 0 /')
               for side in (-1,1))

def snapshot(path,expected_profile_sha=None):
    pin=sha(path);bpy.ops.wm.open_mainfile(filepath=str(path));bpy.context.view_layer.update()
    if expected_profile_sha is not None:
        assert bpy.context.scene.get('armorStudyProfileSha256')==expected_profile_sha,('Saved upper scene profile differs',str(path))
    graph=bpy.context.evaluated_depsgraph_get();collection=bpy.data.collections['Armor']
    data={obj.name:guard.evaluated_surface(obj,graph) for obj in collection.all_objects
          if obj.type in ('MESH','CURVE') and upper(obj.name)}
    assert data and all(any(n.startswith(f'Hip {s} / curved leaf 0') for n in data) for s in (-1,1))
    assert sha(path)==pin
    return data,pin

p=argparse.ArgumentParser();p.add_argument('--study-dir',type=Path,required=True)
p.add_argument('--profile',type=Path,required=True)
p.add_argument('--before-dir',type=Path,default=ROOT/'docs/assets/dark_seducer/frame_fit_v17')
p.add_argument('--output',type=Path);a=p.parse_args(sys.argv[sys.argv.index('--')+1:])
rows=[];pins={str(a.profile.resolve()):sha(a.profile)}
for pose in ('t','a','cast','stride','sit'):
    before=a.before_dir/f'armor_{pose}_pose.blend';after=a.study_dir/f'armor_{pose}_pose.blend'
    left,pins[str(before)]=snapshot(before);right,pins[str(after)]=snapshot(after,pins[str(a.profile.resolve())])
    result=guard.compare_surfaces(left,right,0.)
    result['pose']=pose
    result['exactCoordinatesZero']=result['maximumCoordinateErrorNative']==0.
    result['exactFullTopologyUVShadingBindings']=all(all(obj['unchanged'].values()) for obj in result['objects'])
    result['status']='PASS exact saved upper plate' if (result['status']=='PASS' and result['exactCoordinatesZero'] and result['exactFullTopologyUVShadingBindings']) else 'FAIL upper plate changed'
    rows.append(result);print('UPPER_PLATE',pose,result['status'],result['maximumCoordinateErrorNative'],flush=True)
assert all(sha(Path(path))==pin for path,pin in pins.items())
passed=all(row['status'].startswith('PASS') for row in rows)
result=dict(status='PASS exact upper plate across five poses' if passed else 'FAIL upper plate preservation',
            inputSha256=pins,checkerSha256=sha(Path(__file__)),inputFilesUnchanged=True,results=rows,
            scope='Actual evaluated saved upper core and every matching trim/inlay, exact0.0 coordinates, oriented triangles, topology, UVs, shading and full bindings; no reconstruction, no native/art acceptance.')
output=a.output or a.study_dir/'upper_plate_preservation_review.json';output.write_text(json.dumps(result,indent=2)+'\n')
raise SystemExit(0 if passed else 1)
