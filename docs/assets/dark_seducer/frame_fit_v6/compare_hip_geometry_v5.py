"""Read-only five-pose baseline comparison; exact equality is not rigidity or collision acceptance."""
import argparse,bpy,json,sys,hashlib
from pathlib import Path
import numpy as np
ROOT=Path(__file__).resolve().parents[4];sys.path.insert(0,str(ROOT/'tools'))
from check_dark_seducer_fit import evaluated_surface
p=argparse.ArgumentParser();p.add_argument('--reference-study-dir',type=Path,default=ROOT/'docs/assets/dark_seducer/frame_fit_v5');p.add_argument('--study-dir',type=Path,default=ROOT/'docs/assets/dark_seducer/frame_fit_v6');p.add_argument('--output',type=Path,default=Path(__file__).with_name('hip_geometry_baseline_v5_comparison.json'));args=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
folders={'V5':args.reference_study_dir.resolve(),'V6':args.study_dir.resolve()};poses=('t','a','cast','stride','sit');sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest();paths=[f/f'armor_{p}_pose.blend' for f in folders.values() for p in poses];before={str(p):sha(p) for p in paths}
def read(path):
 bpy.ops.wm.open_mainfile(filepath=str(path));g=bpy.context.evaluated_depsgraph_get();return {o.name:evaluated_surface(o,g) for o in bpy.data.collections['Armor'].objects if o.type in ('MESH','CURVE') and (o.name.startswith('Hip ') or o.name.startswith('Hip /'))}
result=dict(scope='Exact actual evaluated Hip surface comparison between saved V5 and V6, same five authoring poses; no geometry writes.',inputSha256=before,poses={})
for p in poses:
 old=read(folders['V5']/f'armor_{p}_pose.blend');new=read(folders['V6']/f'armor_{p}_pose.blend');rows=[]
 for name in sorted(old.keys()&new.keys()):
  x,y=old[name],new[name];same=x['vertices'].shape==y['vertices'].shape and np.array_equal(x['faces'],y['faces']);error=float(abs(x['vertices']-y['vertices']).max()) if same else None;rows.append(dict(object=name,sameEvaluatedTopology=same,maximumPositionDifferenceNative=error))
 result['poses'][p]=dict(objectCountV5=len(old),objectCountV6=len(new),onlyV5=sorted(old.keys()-new.keys()),onlyV6=sorted(new.keys()-old.keys()),maximumPositionDifferenceNative=max((r['maximumPositionDifferenceNative'] or 0.) for r in rows),different=[r for r in rows if not r['sameEvaluatedTopology'] or r['maximumPositionDifferenceNative']!=0.],exactlyEqualObjects=sum(r['sameEvaluatedTopology'] and r['maximumPositionDifferenceNative']==0. for r in rows));print('HIP_COMPARE',p,json.dumps(result['poses'][p]),flush=True)
result['allEvaluatedHipGeometryExactlyMatchesV5']=all(not row['different'] and not row['onlyV5'] and not row['onlyV6'] for row in result['poses'].values());result['status']='PASS exact V5 Hip geometry comparison' if result['allEvaluatedHipGeometryExactlyMatchesV5'] else 'FAIL';result['generatorScriptSha256']=sha(Path(__file__));result['inputsUnchanged']=all(sha(Path(p))==s for p,s in before.items());assert result['inputsUnchanged'];args.output.write_text(json.dumps(result,indent=2)+'\n')

if not result['allEvaluatedHipGeometryExactlyMatchesV5']:raise SystemExit(1)
