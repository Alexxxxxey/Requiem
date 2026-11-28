import sys,json,gzip,re
from pathlib import Path
from collections import defaultdict
import numpy as np
from scipy.spatial.transform import Rotation
sys.path.insert(0,str(Path.cwd()/'tools'))
from build_offhand_throw_animation import animation_keys,read_kf,tracks
from bed_sleep_study import sample_pose
from bake_furniture_contacts import rig_fk
from animation_test_support import clip_channels
ROOT=Path.cwd();dst=Path('/private/tmp/rq-sneak-ground-support-20261122')
bank=read_kf((ROOT/'Animations/xbase_anim/zz_requiem_crouch_walk.kf').read_bytes());keys=animation_keys(bank);allch=tracks(bank)
build=json.loads((ROOT/'docs/assets/crouch_walk_20261120/build.json').read_text())['source_turns'];art=json.loads((ROOT/'tools/animation_assets/full_turns.json').read_text())
records={}
for mode in ('sneakWalking','sneakRunning'):
 for side in ('left','right'):
  for v in build[mode][side]['variants']:
   records[v['prefix']]=(mode,side,v)
cache={};output={'method':'Offline world-foot reconstruction using actual KF/body FK plus recorded native actor XY and yaw. Native blends and native bone transforms are not observable here; only fully constrained source windows are considered. This is diagnostic, not a native sole readback.','native_samples':{},'source_metrics':{}}
for sex,bodypath in [('female','docs/assets/walking_refinement_20261120/female_body.json'),('male','docs/assets/run_baseline_robert_20261119/male_body.json')]:
 if not Path(bodypath).exists():
  from build_crouch_walk import REFERENCE
  bodypath=REFERENCE
 body=json.loads(Path(bodypath).read_text());fk=rig_fk(body['bones']);sessions=defaultdict(list); spans=defaultdict(list); last_turn=None; handoffs=[]
 lines=(dst/'native'/(sex.capitalize()+'.log')).read_text().splitlines()
 for line in lines:
  if '\tCROUCH 'not in line:continue
  r=line.split('\tCROUCH ')[1].split();t,stage,group=float(r[0]),r[1],r[2]
  match=next(((prefix,entry)for prefix,entry in records.items()if group.startswith(prefix)and group[len(prefix):].isdigit()),None)
  if not match:
   if group in ('requiemcrouchforward','requiemcrouchrunforward') and last_turn and last_turn['stage']==stage:
    a,b=keys[group+': loop start'],keys[group+': loop stop']
    if group not in cache:cache[group]=clip_channels(allch,a,b)
    pose=sample_pose(cache[group],float(r[3]));pose['Bip01'][1]=np.array([0.,0.,pose['Bip01'][1][2]]);w=fk(pose)
    gap={name:float(np.linalg.norm(w[name][:3,3]-last_turn['world'][name][:3,3]))for name in ['Bip01 Pelvis','Bip01 L Foot','Bip01 R Foot','Bip01 L Hand','Bip01 R Hand']}
    handoffs.append(dict(stage=stage,last_turn_phase=last_turn['phase'],sample_gap=gap,frame_interval=t-last_turn['time']))
   last_turn=None
   continue
  prefix,(mode,side,data)=match;stamp=float(r[3]);a,b=keys[group+': start'],keys[group+': stop'];phase=(stamp-a)/(b-a)
  if group not in cache:cache[group]=clip_channels(allch,a,b)
  pose=sample_pose(cache[group],stamp);world=fk(pose)
  last_turn=dict(stage=stage,phase=phase,world=world,time=t)
  actor=np.array([float(v)for v in r[4:7]]);yaw=float(r[8]);rot=Rotation.from_euler('z',-yaw).as_matrix()
  sessions[stage].append((t,actor,float(r[7]),phase))
  entry=art[mode]['entrySeconds']/data['duration']+.02;leave=1-art[mode]['exitSeconds']/data['duration']-.02
  if not entry<phase<leave:continue
  for s in ('L','R'):
   plan=data['steps'][s];intervals=[(0,plan[0][0])]+[(x[1],y[0])for x,y in zip(plan,plan[1:])]+[(plan[-1][1],1)]
   for i,(start,stop)in enumerate(intervals):
    if start<phase<stop:
     local=world[f'Bip01 {s} Foot'][:3,3];foot=actor+rot@local
     spans[(stage,prefix,s,i)].append((t,foot,actor,float(r[7]),phase))
 stats=[]
 for (stage,prefix,foot,interval),rows in spans.items():
  if len(rows)<3 or rows[-1][0]-rows[0][0]<.08:continue
  points=np.array([r[1]for r in rows]);actors=np.array([r[2]for r in rows]);duration=rows[-1][0]-rows[0][0]
  slip=float(np.linalg.norm(points[-1,:2]-points[0,:2]));travel=float(np.linalg.norm(actors[-1,:2]-actors[0,:2]));stats.append(dict(stage=stage,prefix=prefix,foot=foot,duration=duration,estimated_world_foot_drift=slip,actor_travel=travel,average_actor_speed=float(np.mean([r[3]for r in rows]))))
 output['native_samples'][sex]=sorted(stats,key=lambda x:x['estimated_world_foot_drift'],reverse=True)
 output.setdefault('source_handoffs',{})[sex]=handoffs
 # Full source continuity and body height for the phase played by the native right/quarter turns.
 if sex=='female':
  for prefix,(mode,side,data)in records.items():
   if side!='right':continue
   group=prefix+'0';a,b=keys[group+': start'],keys[group+': stop'];ch=clip_channels(allch,a,b);times=np.linspace(a,b,241);poses=[sample_pose(ch,t)for t in times];wp=[fk(p)for p in poses]
   height=np.array([p['Bip01 Pelvis'][2,3]for p in wp]);pitches=[]
   for w in wp:
    v=w['Bip01 Neck'][:3,3]-w['Bip01 Pelvis'][:3,3];right=w['Bip01 R Thigh'][:3,3]-w['Bip01 L Thigh'][:3,3];right[2]=0;right/=np.linalg.norm(right);fwd=np.cross([0,0,1],right);pitches.append(float(np.degrees(np.arctan2(v@fwd,v[2]))))
   output['source_metrics'][prefix]={'mode':mode,'entry_phase':data['entryPhase'],'pelvis_z_range':[float(height.min()),float(height.max())],'pelvis_z_swing':float(np.ptp(height)),'forward_lean_range':[min(pitches),max(pitches)],'forward_lean_swing':max(pitches)-min(pitches),'loop_period':data['loopPeriod'],'steps':data['steps']}
(dst/'audit.json').write_text(json.dumps(output,indent=2)+'\n')
for sex,rows in output['native_samples'].items():
 print(sex,'worst world-foot reconstruction windows:',json.dumps(rows[:3]))
print('quarter handoffs',json.dumps({s:[h for h in hs if 'quarter' in h['stage']]for s,hs in output['source_handoffs'].items()}));print('height ranges',json.dumps({k:round(v['pelvis_z_swing'],2)for k,v in output['source_metrics'].items()}))
