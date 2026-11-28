from pathlib import Path
import sys,json,hashlib
import numpy as np
sys.path.insert(0,str(Path('tools').resolve()))
from build_kimodo_run_animation import build
from build_offhand_throw_animation import read_kf,tracks,animation_keys,boundary_value
from test_kimodo_run_animation import world_pose,intersecting_triangles
root=Path('.');body=json.loads((root/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json').read_text());rig=body['bones'];bind={n:np.array(b['world'])for n,b in rig.items()};inv={n:np.linalg.inv(b)for n,b in bind.items()};meshes=[]
for row in body['meshes']:
 if not any(x in row['name']for x in ['Upper Leg','Knee','Ankle','Foot']):continue
 v=np.array(row['vertices']);faces=np.array(row['faces']);left=v[:,0]<0;meshes.append((row,np.column_stack([v,np.ones(len(v))]),faces[left[faces].all(axis=1)],faces[(~left[faces]).all(axis=1)]))
for kind in ['sit_to_stand','sitting_idle']:
 p=root/'docs/assets/furniture_motion_sources_20261119'/kind;a=json.loads((p/'art_profile.json').read_text());g=a['animationGroup'];raw=(p/'robert.kf').read_bytes();kf=read_kf(raw);channels=tracks(kf);keys=animation_keys(kf)
 assert set(keys)=={g+': start',g+': stop'};rebuild,_=build(np.load(p/'motion.npz'),json.loads((p/'skeleton.json').read_text()),body,Path('/private/tmp/requiem-run-width-20261119/source/xbase_anim.kf').read_bytes(),art=a);assert raw==rebuild
 for ch in channels.values():
  for track in ch:
   if track[1]:assert np.isfinite(np.array([v for t,v,e in track[1]])).all()
 assert all(np.linalg.norm(v)==0 for t,v,e in channels['Bip01'][1][1])
 failures=[]
 for stamp in np.linspace(0,keys[g+': stop'],61):
  w=world_pose(channels,stamp,rig,bind);lt=[];rt=[]
  for row,v,lf,rf in meshes:
   posed=np.zeros((len(v),3))
   for n,entries in row['weights'].items():
    e=np.array(entries);ids=e[:,0].astype(int);weights=e[:,1];posed[ids]+=(v[ids]@(w[n]@inv[n]).T)[:,:3]*weights[:,None]
   lt.append(posed[lf]);rt.append(posed[rf])
  hit=intersecting_triangles(np.concatenate(lt),np.concatenate(rt))
  if hit:failures.append(dict(time=float(stamp),triangle_pairs=len(hit)))
 r=dict(status='OFFLINE SOURCE PREVIEW / NOT INSTALLED',deterministic=True,root_motion_zero=True,skin_poses=61,leg_intersection_poses=len(failures),failures=failures,kf_sha256=hashlib.sha256(raw).hexdigest());(p/'validation.json').write_text(json.dumps(r,indent=2)+'\n');print(kind,'intersection poses',len(failures))
