"""Re-skin logged native chair approach poses against actual placed geometry."""
from pathlib import Path
import sys,math,json,argparse,numpy as np
sys.path.insert(0,str(Path.cwd()/'tools'))
from test_chair_table_clearance import Scene
from test_kimodo_run_animation import world_pose,intersecting_triangles
from build_offhand_throw_animation import read_kf,tracks,boundary_value
from build_bed_animation import cycle_periods
parser=argparse.ArgumentParser(description='Offline Robert skin contact checks using actual logged native approach frames')
parser.add_argument('--log',type=Path,required=True);parser.add_argument('--assets',type=Path,default=Path('Animations'));parser.add_argument('--cache',type=Path,required=True);parser.add_argument('--output',type=Path,required=True)
a=parser.parse_args();a.cache.mkdir(parents=True,exist_ok=True)
scene=Scene(Path.home()/'Library/Preferences/openmw/openmw.cfg',Path('optional/requiem_cities/Requiem_Cities.omwaddon'),a.cache);out=[]
parsed=read_kf((a.assets/'xbase_anim/requiem_stride_chairleft.kf').read_bytes());ch=tracks(parsed);periods=cycle_periods(parsed)
obstacles={i:np.concatenate([v[f]for v,f in scene.transformed(i)])for i in [0xdcb5,0xdcad]}
for case,sex,width,path in [(1,'male',1.,'docs/assets/run_baseline_robert_20261119/male_body.json'),(2,'female',.9,'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json')]:
 body=json.loads(Path(path).read_text());rig=body['bones'];bind={n:np.array(b['world'])for n,b in rig.items()};inv={n:np.linalg.inv(b)for n,b in bind.items()};meshes=[]
 for m in body['meshes']:meshes.append((m,np.column_stack([m['vertices'],np.ones(len(m['vertices']))]),np.array(m['faces'])))
 total=0;failures=[]
 for line in a.log.read_text().splitlines():
  if 'FM_FRAME'not in line:continue
  row=line.split('FM_FRAME',1)[1].split()
  if int(row[0])!=case or row[3]!='step'or not row[4].startswith('requiemstridechairleft'):continue
  stamp=float(row[5]);root=np.array([float(x)for x in row[6:9]]);yaw=float(row[9]);c,s=math.cos(yaw),math.sin(yaw);rot=np.array([[c,s,0],[-s,c,0],[0,0,1]])
  sampled={n:[(v[0],[(0,boundary_value(v,stamp%periods[n]if n in periods else stamp,None),())])if v[1]else v for v in channels]for n,channels in ch.items()}
  w=world_pose(sampled,0,rig,bind);tris=[]
  for m,v,f in meshes:
   posed=np.zeros((len(v),3))
   for n,weights in m['weights'].items():
    e=np.array(weights);ids=e[:,0].astype(int);posed[ids]+=(v[ids]@(w[n]@inv[n]).T)[:,:3]*e[:,1,None]
   posed=(posed*np.array([width,width,1.]))@rot.T+root;tris.append(posed[f])
  tri=np.concatenate(tris);total+=1
  for i,other in obstacles.items():
   if intersecting_triangles(tri,other):failures.append({'time':stamp,'obstacle':hex(i)})
 out.append({'case':case,'body':sex,'actual_native_step_frames':total,'intersections':failures});print(out[-1],flush=True)
a.output.write_text(json.dumps(out,indent=2)+'\n')
assert all(a['actual_native_step_frames']>5 and not a['intersections']for a in out)
