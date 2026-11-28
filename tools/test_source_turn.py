"""Actual source-turn bank: one half-turn, phase-safe yaw bins and Robert feet."""
import json
import argparse
import bisect
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
from bake_furniture_contacts import rig_fk
from bed_sleep_study import sample_pose
from build_offhand_throw_animation import animation_keys, read_kf, tracks
from build_kimodo_run_animation import row_foot_floor
from build_crouch_walk import OUTPUT, REFERENCE
from refine_walk_support import sole_patches
from test_crouch_kneeling import posed_surface

bank=read_kf(OUTPUT.read_bytes());channels=tracks(bank);keys=animation_keys(bank)
meta=json.loads(Path('docs/assets/crouch_walk_20261120/build.json').read_text())['source_turns']
body=json.loads(REFERENCE.read_text());fk=rig_fk(body['bones'])
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--before',type=Path)
parser.add_argument('--report',type=Path)
parser.add_argument('--changed-prefix',action='append',default=[],help='Exclude an intentionally changed prior clip family from --before preservation')
parser.add_argument('--expect-old-posture',action='store_true',help='Require --before to reproduce raised heels and backward Run lean')
args=parser.parse_args()
if args.expect_old_posture and not args.before:parser.error('--expect-old-posture requires --before')
summary={}
# Keep exact interpolation neighbours, but avoid rebuilding the entire large
# bank's timestamp list for every bone at every sample in a single clip.
from animation_test_support import clip_channels
def forward_lean(world):
 right=world['Bip01 R Thigh'][:3,3]-world['Bip01 L Thigh'][:3,3]
 right[2]=0;right/=np.linalg.norm(right);forward=np.cross([0,0,1],right)
 torso=world['Bip01 Neck'][:3,3]-world['Bip01 Pelvis'][:3,3]
 return float(np.degrees(np.arctan2(torso@forward,torso[2])))

def support_pitch(body,ch,a,b):
 fk_=rig_fk(body['bones']);cfg=json.loads(Path('tools/animation_assets/full_turns.json').read_text())['walking']['soleFit']
 patches={s:sole_patches(body,s,cfg)for s in ('L','R')};angles=[]
 for stamp in np.linspace(a,b,121):
  world=fk_(sample_pose(ch,stamp))
  for side in ('L','R'):
   heels=[];fore=[];height=[]
   for mesh,vertices,heel,toe in patches[side]:
    _,surface=posed_surface(mesh,body['bones'],world)
    heels.extend(surface[heel]);fore.extend(surface[toe])
    height.append(float(surface[vertices[:,0]*(-1 if side=='L'else 1)>0,2].min()))
   if min(height)<.5:
    heel,fore=np.mean(heels,axis=0),np.mean(fore,axis=0)
    angles.append(float(np.degrees(np.arctan2(heel[2]-fore[2],np.linalg.norm(heel[:2]-fore[:2])))))
 assert angles
 return max(angles)

reference=read_kf(Path('Animations/xbase_anim/zz_requiem_kimodo_run.kf').read_bytes())
ref_ch,ref_keys=tracks(reference),animation_keys(reference)
reference_lean=[forward_lean(fk(sample_pose(ref_ch,t)))for t in np.linspace(ref_keys['runforward: loop start'],ref_keys['runforward: loop stop'],61)]
summary['ordinary_run_forward_lean_reference']={'min':min(reference_lean),'mean':float(np.mean(reference_lean)),'max':max(reference_lean)}
for mode in ('standing','walking','running','kneeling','sneakWalking','sneakRunning'):
 for side,sign in [('right',-1),('left',1)]:
  data=meta[mode][side];prefix=data['prefix'];a=keys[prefix+'0: start'];b=keys[prefix+'0: stop']
  duration=b-a;count=len(data['heading']);times=np.linspace(a,b,count)
  local_channels=clip_channels(channels,a,b)
  assert abs(duration-data['duration'])<max(5e-5,2*float(np.spacing(np.float32(b))))
  bearings=[];samples=[];centers=[];spans=[];lifts=[];leans=[]
  for t in times:
   pose=sample_pose(local_channels,t);samples.append(pose);world=fk(pose)
   leans.append(forward_lean(world))
   centers.append(float(np.linalg.norm(world['Bip01 Pelvis'][:2,3])))
   feet=[world['Bip01 '+s+' Foot'][:3,3]for s in ('L','R')]
   spans.append(float(np.linalg.norm(feet[0][:2]-feet[1][:2])))
   lifts.extend(float(f[2])for f in feet)
   for q,p in pose.values():
    assert np.isfinite(q).all()and np.isfinite(p).all()
    assert abs(np.linalg.norm(q)-1)<1e-4
   assert np.linalg.norm(pose['Bip01'][1][:2])<1e-5
   if mode in ('walking','running'):
    assert np.linalg.norm(world['Bip01 Pelvis'][:2,3])<.02,(mode,side,'visual body drift')
   hips=world['Bip01 R Thigh'][:3,3]-world['Bip01 L Thigh'][:3,3]
   if data.get('headingBone')=='root':
    relative=Rotation.from_quat(pose['Bip01'][0],scalar_first=True)*Rotation.from_quat(samples[0]['Bip01'][0],scalar_first=True).inv()
    matrix=relative.as_matrix();bearings.append(np.arctan2(matrix[1,0],matrix[0,0]))
   else:bearings.append(np.arctan2(hips[1],hips[0]))
  heading=sign*np.degrees(np.unwrap(bearings));heading-=heading[0]
  assert np.min(np.diff(heading))>-.03,(mode,side,'reversed during exit',heading)
  assert abs(heading[-1]-180)<.03,(mode,side,heading[-1])
  assert np.max(abs(heading-data['heading']))<.04,(mode,side,'metadata differs from actual KF')
  rows={n:[list(c[1])for c in ch]for n,ch in local_channels.items()}
  for sex,reference in [('female',REFERENCE),('male',Path('docs/assets/run_baseline_robert_20261119/male_body.json'))]:
   floor=row_foot_floor(json.loads(reference.read_text()),rows,np.linspace(a,b,121))
   assert floor.min()>-.05,(mode,side,sex,'floor',floor.min())
   assert floor.max()<(12 if data.get('loopPeriod')else .5),(mode,side,sex,'unexpected clearance',floor.max())
   if mode=='walking':
    pitch=support_pitch(json.loads(reference.read_text()),channels,a,b)
    assert pitch<14,(mode,side,sex,'supporting foot still on excessive tiptoe',pitch)
  rates={}
  for name in samples[0]:
   rotations_=Rotation.from_quat([p[name][0]for p in samples],scalar_first=True)
   rates[name]=float((rotations_[:-1].inv()*rotations_[1:]).magnitude().max()/(duration/(count-1)))
  for index in range(meta['maximum']//meta['step']+1):
   name=prefix+str(index);start=keys[name+': start'];stop=keys[name+': stop']
   assert abs((stop-start)-duration)<max(1e-4,2*float(np.spacing(np.float32(stop))))
   variant=clip_channels(channels,start,stop)
   # KF stores absolute bank clocks as float32. Bound the difference between
   # normalized variant clocks by four timestamp ULPs and actual bone speed.
   clock_error=4*float(np.spacing(np.float32(max(abs(start),abs(stop)))))
   for phase,k in [(0,0),(.5,(count-1)//2),(1,count-1)]:
    pose=sample_pose(variant,start+(stop-start)*k/(count-1));original=samples[k]
    expected=Rotation.from_euler('z',-sign*index*meta['step'],degrees=True)*Rotation.from_quat(original['Bip01'][0],scalar_first=True)
    actual=Rotation.from_quat(pose['Bip01'][0],scalar_first=True)
    assert (actual.inv()*expected).magnitude()<3e-4+clock_error*rates['Bip01'],(name,'root compensation')
    for n in pose:
     if n=='Bip01':continue
     if data.get('travelSpeed')and any(part in n for part in (' Thigh',' Calf',' Foot',' Toe')):
      # These heading bins now also fit native travel direction anatomically;
      # world support is checked in test_turn_travel_support.py.
      continue
     assert min(np.linalg.norm(np.array(pose[n][0])-original[n][0]),np.linalg.norm(np.array(pose[n][0])+original[n][0]))<3e-4+clock_error*rates[n]
     assert np.linalg.norm(np.array(pose[n][1])-original[n][1])<.015,(name,n,'clock/position mismatch')
  summary[mode+'_'+side]={'seconds':duration,'maximum_pelvis_xy_units':max(centers),
      'maximum_ankle_separation_units':max(spans),'maximum_ankle_z_units':max(lifts),
      'forward_lean_min':min(leans),'forward_lean_mean':float(np.mean(leans)),'forward_lean_max':max(leans)}
  if mode=='walking':summary[mode+'_'+side]['maximum_support_heel_pitch_degrees']=support_pitch(body,channels,a,b)
  if mode=='running':
   assert min(leans)>min(reference_lean)-.5 and max(leans)<max(reference_lean)+.5,'Run turn straightens relative to ordinary Run'
   assert abs(np.mean(leans)-np.mean(reference_lean))<2,'Run turn does not retain ordinary Run lean'
for side in ('left','right'):
 group='requiemrunpivot'+side;spans=[]
 for t in np.linspace(keys[group+': start'],keys[group+': stop'],61):
  world=fk(sample_pose(channels,t));delta=world['Bip01 L Foot'][:2,3]-world['Bip01 R Foot'][:2,3]
  spans.append(float(np.linalg.norm(delta)))
 summary['sprint_'+side]={'maximum_ankle_separation_units':max(spans)}
 assert summary['running_'+side]['maximum_ankle_separation_units']<max(spans)*.90,'ordinary Run amplitude did not decrease from Sprint'
if args.before:
 previous=read_kf(args.before.read_bytes());old=tracks(previous);oldkeys=animation_keys(previous);preserved=[]
 for key in oldkeys:
  if not key.endswith(': start'):continue
  group=key[:-len(': start')]
  if any(group.startswith(p) for p in args.changed_prefix+(['requiemwalkturn','requiemjogturn'] if args.expect_old_posture else [])):continue
  a,b=oldkeys[group+': start'],oldkeys[group+': stop'];c,d=keys[group+': start'],keys[group+': stop']
  before_ch,after_ch=clip_channels(old,a,b),clip_channels(channels,c,d)
  assert abs((b-a)-(d-c))<1e-4,group
  for phase in (0,.3,.7,1):
   before=sample_pose(before_ch,a+(b-a)*phase);after=sample_pose(after_ch,c+(d-c)*phase)
   for bone in before:
    for index in (0,1):
     x,y=np.array(before[bone][index]),np.array(after[bone][index]);error=np.linalg.norm(x-y)
     if index==0:error=min(error,np.linalg.norm(x+y))
     assert error<2e-4,(group,bone,'unrelated clip changed')
  preserved.append(group)
 summary['preserved_groups']=preserved
 for side in ('right','left'):
  group='requiemwalkturn'+side+'0';a,b=oldkeys[group+': start'],oldkeys[group+': stop']
  pitch=support_pitch(body,old,a,b)
  if args.expect_old_posture:assert pitch>45,'negative control no longer reproduces raised supporting heels'
  summary['before_walking_'+side+'_support_pitch']=pitch
  group='requiemjogturn'+side+'0';a,b=oldkeys[group+': start'],oldkeys[group+': stop']
  leans=[forward_lean(fk(sample_pose(old,t)))for t in np.linspace(a,b,31)]
  if args.expect_old_posture:assert np.mean(leans)<0,'negative control no longer reproduces upright/backward Run turn'
  summary['before_running_'+side+'_forward_lean']=float(np.mean(leans))
if args.report:
 args.report.parent.mkdir(parents=True,exist_ok=True)
 args.report.write_text(json.dumps(summary,indent=2)+'\n')
print('PASS actual source bank: all twelve turns, centered Walk/Run hips, monotonic 180-degree exits, phase-preserving compensation bins and both Robert foot surfaces')
