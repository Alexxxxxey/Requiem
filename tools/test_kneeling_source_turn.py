"""Full kneeling turn: actual support skin, planted feet and knee unloading."""
import json
from pathlib import Path
import numpy as np
from bake_furniture_contacts import rig_fk
from bed_sleep_study import sample_pose
from build_crouch_walk import OUTPUT, REFERENCE
from build_offhand_throw_animation import animation_keys, read_kf, tracks
from test_crouch_kneeling import posed_surface

bank=read_kf(OUTPUT.read_bytes());channels=tracks(bank);keys=animation_keys(bank)
profile=json.loads(Path('tools/animation_assets/full_turns.json').read_text())['kneeling']
report={}
for sex,path in [('female',REFERENCE),('male',Path('docs/assets/run_baseline_robert_20261119/male_body.json'))]:
 body=json.loads(path.read_text());fk=rig_fk(body['bones'])
 for side in ('left','right'):
  group=profile['prefix']+side+'0';a,b=keys[group+': start'],keys[group+': stop']
  knee=[];minimum=[];drift=[];headings=[]
  for p in np.linspace(0,1,121):
   pose=sample_pose(channels,a+p*(b-a));world=fk(pose)
   hips=world['Bip01 R Thigh'][:3,3]-world['Bip01 L Thigh'][:3,3]
   headings.append(float(np.arctan2(hips[1],hips[0])))
   skin=[];rear=[]
   for mesh in body['meshes']:
    name=mesh['name'].lower()
    if 'foot' not in name and 'knee' not in name:continue
    original,vertices=posed_surface(mesh,body['bones'],world)
    skin.append(vertices[:,2].min())
    if 'knee' in name:rear.extend(vertices[original[:,0]>0,2])
   minimum.append(float(min(skin)));knee.append(float(min(rear)))
   assert minimum[-1]>-.06,(sex,side,p,'support penetrates',minimum[-1])
  angular_speed=np.abs(np.diff(np.unwrap(headings)))/(b-a)*120
  assert angular_speed[24:102].min()>.35,(sex,side,'torso still pauses between steps',angular_speed[24:102].min())
  assert max(knee)>8,(sex,side,'rear knee was never unloaded')
  # During each planted interval both ankle position and orientation remain
  # fixed in source-world coordinates while the torso really turns around it.
  for foot in ('L','R'):
   intervals=profile['steps'][foot];boundaries=[(0,intervals[0][0])]
   boundaries.extend((x[1],y[0]) for x,y in zip(intervals,intervals[1:]))
   boundaries.append((intervals[-1][1],1))
   for start,stop in boundaries:
    points=[];rotations=[]
    for p in np.linspace(start+.003,stop-.003,9):
     w=fk(sample_pose(channels,a+p*(b-a)));bone=f'Bip01 {foot} Foot'
     points.append(w[bone][:2,3]);rotations.append(w[bone][:3,:3])
    error=float(np.linalg.norm(np.array(points)-points[0],axis=1).max());drift.append(error)
    assert error<.12,(sex,side,foot,start,stop,'planted ankle slid',error)
    assert max(np.linalg.norm(r-rotations[0]) for r in rotations)<.035,(sex,side,foot,'planted sole rotated')
  idle=sample_pose(channels,keys['requiemcrouchidle: start'])
  for t in (a,b):
   pose=sample_pose(channels,t)
   for bone in pose:
    if bone=='Bip01':continue
    for index in (0,1):
     x,y=np.array(pose[bone][index]),np.array(idle[bone][index]);error=np.linalg.norm(x-y)
     if index==0:error=min(error,np.linalg.norm(x+y))
     assert error<3e-4,(sex,side,bone,'does not settle in accepted idle')
  report[sex+'_'+side]={'minimum_support_skin_z':min(minimum),'rear_knee_max_z':max(knee),'planted_ankle_max_drift':max(drift),'minimum_middle_body_turn_degrees_per_second':float(np.degrees(angular_speed[24:102].min()))}
print(json.dumps(report,indent=2))
print('PASS original Robert kneeling turns: unloaded knee, planted soles, clear skin and accepted idle endpoints')
