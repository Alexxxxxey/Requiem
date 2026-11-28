"""Bent Walk turn on real Robert bodies: reference posture, feet, gaze, source preservation."""
import argparse,json,hashlib
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
from animation_test_support import clip_channels
from audit_kimodo_run_width import REFERENCE
from bake_furniture_contacts import rig_fk
from bed_sleep_study import sample_pose
from build_offhand_throw_animation import read_kf,tracks,animation_keys
from build_sneak_walk_turn import MAIN,OUTPUT,forward_lean
from test_crouch_kneeling import posed_surface

parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--before-hashes',type=Path)
parser.add_argument('--rejected-bank',type=Path,help='Previous total-lean-only turn; must fail the spine-shape criterion')
parser.add_argument('--report',type=Path)
args=parser.parse_args()
if args.before_hashes:
 for file,sha in json.loads(args.before_hashes.read_text()).items():
  assert hashlib.sha256(Path(file).read_bytes()).hexdigest()==sha,'accepted shared bank changed: '+file
original=read_kf(MAIN.read_bytes());old,okeys=tracks(original),animation_keys(original)
newbank=read_kf(OUTPUT.read_bytes());new,nkeys=tracks(newbank),animation_keys(newbank)
spec=json.loads(Path('tools/animation_assets/full_turns.json').read_text())['sneakWalkingBent']
contacts=json.loads(Path('tools/animation_assets/full_turns.json').read_text())['walking']['contacts']
meta=json.loads(Path('docs/assets/crouch_walk_20261120/build.json').read_text())['source_turns']
assert spec['deriveFrom']=='walking' and spec['referenceGroup']=='requiemcrouchforward'
assert len([k for k in nkeys if k.endswith(': start')])==98
report={}
chain=('Bip01 Pelvis','Bip01 Spine','Bip01 Spine1','Bip01 Spine2','Bip01 Neck')
def curve_angles(world):
 # Measure geometric bends between projected bone segments, independently
 # of local Euler/quaternion conventions and the overall pelvis tilt.
 right=world['Bip01 R Thigh'][:3,3]-world['Bip01 L Thigh'][:3,3]
 right[2]=0;right/=np.linalg.norm(right)
 segments=[world[b][:3,3]-world[a][:3,3]for a,b in zip(chain,chain[1:])]
 segments=[v-right*(v@right)for v in segments]
 return np.array([np.degrees(np.arctan2(-right@np.cross(a,b),a@b))for a,b in zip(segments,segments[1:])])
for sex,path in [('female',REFERENCE),('male',Path('docs/assets/run_baseline_robert_20261119/male_body.json'))]:
 body=json.loads(path.read_text());fk=rig_fk(body['bones'])
 a,b=okeys['requiemcrouchforward: loop start'],okeys['requiemcrouchforward: loop stop'];ref=clip_channels(old,a,b)
 reference=[forward_lean(fk(sample_pose(ref,t)))for t in np.linspace(a,b,61)];target=float(np.mean(reference))
 reference_curve=np.mean([curve_angles(fk(sample_pose(ref,t)))for t in np.linspace(a,b,121)],axis=0)
 if args.rejected_bank:
  rejected=read_kf(args.rejected_bank.read_bytes());rk=animation_keys(rejected);rc=tracks(rejected)
  x,y=rk['requiemlowwalkturnright0: start'],rk['requiemlowwalkturnright0: stop'];rclip=clip_channels(rc,x,y)
  rejected_curve=np.mean([curve_angles(fk(sample_pose(rclip,t)))for t in np.linspace(x,y,121)],axis=0)
  assert np.max(abs(rejected_curve-reference_curve))>10,'negative control no longer exposes the lumbar mismatch'
 for side in ('right','left'):
  source=meta['walking'][side];variant=meta['sneakWalkingBent'][side]
  assert abs(source['duration']-variant['duration'])<1e-9 and source['heading']==variant['heading']
  for heading in (0,90,180,240):
   index=heading//meta['step'];source_group=source['prefix']+str(index);group=variant['prefix']+str(index)
   a,b=okeys[source_group+': start'],okeys[source_group+': stop'];c,d=nkeys[group+': start'],nkeys[group+': stop']
   before,after=clip_channels(old,a,b),clip_channels(new,c,d)
   assert abs((b-a)-(d-c))<2e-5
   foot_xy=[];foot_z=[];support_xy=[];gaze=[];skin=[];leans=[];source_leans=[];center=[];curves=[]
   for phase in np.linspace(0,1,121):
    p,q=sample_pose(before,a+phase*(b-a)),sample_pose(after,c+phase*(d-c));u,w=fk(p),fk(q)
    leans.append(forward_lean(w));source_leans.append(forward_lean(u))
    curves.append(curve_angles(w))
    center.append(float(np.linalg.norm(w['Bip01 Pelvis'][:2,3]-u['Bip01 Pelvis'][:2,3])))
    for s in ('L','R'):
     foot=f'Bip01 {s} Foot';delta=w[foot][:3,3]-u[foot][:3,3];foot_xy.append(float(np.linalg.norm(delta[:2])));foot_z.append(float(abs(delta[2])))
     label=s if side=='right'else('L'if s=='R'else'R')
     if any(start+.035<phase<stop-.035 for start,stop in contacts.get(label,[])):
      support_xy.append(float(np.linalg.norm(delta[:2])))
     assert (Rotation.from_matrix(u[foot][:3,:3]).inv()*Rotation.from_matrix(w[foot][:3,:3])).magnitude()<.004
     for limb in ('Clavicle','UpperArm','Forearm','Hand'):
      bone=f'Bip01 {s} {limb}'
      assert (Rotation.from_quat(p[bone][0],scalar_first=True).inv()*Rotation.from_quat(q[bone][0],scalar_first=True)).magnitude()<.002
    gaze.append(float((Rotation.from_matrix(u['Bip01 Neck'][:3,:3]).inv()*Rotation.from_matrix(w['Bip01 Neck'][:3,:3])).magnitude()))
    for mesh in body['meshes']:
     if 'foot'in mesh['name'].lower()or'knee'in mesh['name'].lower():
      _,surface=posed_surface(mesh,body['bones'],w);skin.append(float(surface[:,2].min()))
   assert max(abs(v-target)for v in leans)<.3,(sex,side,heading,'not like accepted Sneak Walk',min(leans),max(leans),target)
   assert abs(float(np.mean(source_leans))-target)>20,'negative control no longer distinguishes upright source'
   curve_error=np.max(abs(np.array(curves)-reference_curve),axis=0)
   assert max(curve_error)<.5,(sex,side,heading,'spine curvature differs from Sneak Walk',curve_error)
   # Sparse quaternion interpolation through an anatomical fit can bow a
   # swinging ankle slightly; planted source windows retain a tighter bound.
   assert max(foot_xy)<.20 and max(foot_z)<.15,(sex,side,heading,'source foot path changed',max(foot_xy),max(foot_z))
   assert max(support_xy)<.08,(sex,side,heading,'planted source path changed',max(support_xy))
   assert max(gaze)<.003 and max(center)<.03,(sex,side,heading,'gaze/hip centering drift',max(gaze),max(center))
   assert min(skin)>-.05,(sex,side,heading,'skin below floor',min(skin))
   report[f'{sex}_{side}_{heading}']={'reference_lean_mean':target,'lean_min':min(leans),'lean_max':max(leans),
    'source_lean_mean':float(np.mean(source_leans)),'maximum_foot_xy_error':max(foot_xy),'maximum_foot_z_error':max(foot_z),
    'maximum_planted_foot_xy_error':max(support_xy),
    'maximum_neck_gaze_error_radians':max(gaze),'minimum_skin_z':min(skin),'maximum_hip_xy_error':max(center)}
   report[f'{sex}_{side}_{heading}'].update(reference_spine_bends_degrees=reference_curve.tolist(),
    maximum_spine_bend_error_degrees=curve_error.tolist())
if args.report:args.report.write_text(json.dumps(report,indent=2)+'\n')
print('PASS16 Robert side/heading/body cases: Sneak-Walk lumbar/spine curvature and lean, ordinary foot paths/gaze/arms, unchanged accepted shared bank')
