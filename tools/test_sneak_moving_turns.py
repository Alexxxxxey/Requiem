"""Moving Sneak turns: gait-phase continuity, live upper body and planted feet."""
import argparse,json
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
from animation_test_support import clip_channels,in_place
from bake_furniture_contacts import rig_fk
from bed_sleep_study import sample_pose
from build_crouch_walk import OUTPUT, REFERENCE
from build_offhand_throw_animation import animation_keys, read_kf, tracks
from test_crouch_kneeling import posed_surface
from turn_travel_support import movement_profiles, distance

parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--before',type=Path)
parser.add_argument('--report',type=Path)
args=parser.parse_args()
bank=read_kf(OUTPUT.read_bytes());channels=tracks(bank);keys=animation_keys(bank)
profile=json.loads(Path('tools/animation_assets/full_turns.json').read_text())
meta=json.loads(Path('docs/assets/crouch_walk_20261120/build.json').read_text())['source_turns']
report={}
joints=['Bip01 Pelvis','Bip01 L Foot','Bip01 R Foot','Bip01 L Hand','Bip01 R Hand']
for sex,path in [('female',REFERENCE),('male',Path('docs/assets/run_baseline_robert_20261119/male_body.json'))]:
 body=json.loads(path.read_text());fk=rig_fk(body['bones'])
 for mode in ('sneakWalking','sneakRunning'):
  spec=profile[mode];loop=spec['referenceGroup'];la,lb=keys[loop+': loop start'],keys[loop+': loop stop'];loop_ch=clip_channels(channels,la,lb)
  baseline_heights=[fk(in_place(sample_pose(loop_ch,t)))['Bip01 Pelvis'][2,3]for t in np.linspace(la,lb,61)]
  for side in ('left','right'):
   sign=-1 if side=='right'else 1
   for index,data in enumerate(meta[mode][side]['variants']):
    group=data['prefix']+'0';a,b=keys[group+': start'],keys[group+': stop'];ch=clip_channels(channels,a,b)
    assert abs(b-a-spec['durationSeconds'])<2*float(np.spacing(np.float32(b)))+1e-5
    skin=[];heights=[];drift=[];angles=[];upper=[];gaps=[]
    base_root=Rotation.from_quat(sample_pose(ch,a)['Bip01'][0],scalar_first=True)
    for p in np.linspace(0,1,61):
     pose=sample_pose(ch,a+p*(b-a));world=fk(pose)
     heights.append(float(world['Bip01 Pelvis'][2,3]));upper.append(pose['Bip01 L UpperArm'][0])
     delta=(Rotation.from_quat(pose['Bip01'][0],scalar_first=True)*base_root.inv()).as_matrix()
     angles.append(float(np.arctan2(delta[1,0],delta[0,0])))
     for mesh in body['meshes']:
      if not any(v in mesh['name'].lower()for v in ('foot','knee')):continue
      _,surface=posed_surface(mesh,body['bones'],world);skin.append(float(surface[:,2].min()))
    assert min(skin)>-.06,(sex,mode,side,index,'skin penetrates',min(skin))
    assert max(heights)<max(baseline_heights)+.8,(sex,mode,side,index,'rose above accepted gait')
    headings=sign*np.degrees(np.unwrap(angles));headings-=headings[0]
    assert abs(headings[-1]-180)<.05 and min(np.diff(headings))>-.03
    arms=Rotation.from_quat(upper,scalar_first=True);arm_motion=float(np.degrees((arms[0].inv()*arms).magnitude().max()))
    assert arm_motion>1,(sex,mode,side,index,'upper body is still held static')
    for p,gait_phase in [(0,data['entryPhase']),(1,data['exitLoopPhase'])]:
     w=fk(sample_pose(ch,a+p*(b-a)));u=fk(in_place(sample_pose(loop_ch,la+gait_phase*(lb-la))))
     undo=Rotation.from_euler('z',-sign*180*p,degrees=True).as_matrix()
     errors=[float(np.linalg.norm(undo@w[n][:3,3]-u[n][:3,3]))for n in joints]
     gaps.append(float(np.mean(errors)))
     assert max(errors)<.6,(sex,mode,side,index,'gait boundary pop',errors)
    # The source's live arm clock must survive the entire authored turn.
    for p in np.linspace(0,1,len(data['heading'])):
     pose=sample_pose(ch,a+p*(b-a));phase=(data['entryPhase']+p*data['duration']/data['loopPeriod'])%1
     gait=in_place(sample_pose(loop_ch,la+phase*(lb-la)))
     for s in ('L','R'):
      bone=f'Bip01 {s} UpperArm'
      delta=Rotation.from_quat(pose[bone][0],scalar_first=True).inv()*Rotation.from_quat(gait[bone][0],scalar_first=True)
      assert delta.magnitude()<.002,(sex,mode,side,index,'gait arm clock diverged')
    for foot in ('L','R'):
     plan=data['steps'][foot];planted=[(0,plan[0][0])]
     planted.extend((x[1],y[0])for x,y in zip(plan,plan[1:]));planted.append((plan[-1][1],1))
     for start,stop in planted:
      start=max(start,spec['entrySeconds']/data['duration']+.02)
      stop=min(stop,1-spec['exitSeconds']/data['duration']-.02)
      if stop-start<.025:continue
      positions=[]
      for p in np.linspace(start,stop,9):
       w=fk(sample_pose(ch,a+p*(b-a)))
       positions.append(w[f'Bip01 {foot} Foot'][:2,3]+[0,distance(p*data['duration'],movement_profiles()[mode])])
      error=float(np.linalg.norm(np.array(positions)-positions[0],axis=1).max());drift.append(error)
      # This now includes world travel as well as KF interpolation and its
      # float32 bank clock; use the same sub-unit bound as the heading matrix.
      assert error<.20,(sex,mode,side,index,foot,'world planted foot slides',error)
    report[sex+'_'+mode+'_'+side+'_'+str(index)]={'seconds':b-a,'entry_phase':data['entryPhase'],'exit_phase':data['exitLoopPhase'],
     'maximum_pelvis_height':max(heights),'minimum_skin_z':min(skin),'maximum_planted_ankle_xy_drift':max(drift,default=0),
     'maximum_boundary_mean_joint_gap':max(gaps),'upper_arm_motion_degrees':arm_motion}
if args.before:
 oldbank=read_kf(args.before.read_bytes());old,oldkeys=tracks(oldbank),animation_keys(oldbank);fk=rig_fk(json.loads(REFERENCE.read_text())['bones']);negative={}
 for mode in ('sneakWalking','sneakRunning'):
  group=profile[mode]['prefix']+'right0';a,b=oldkeys[group+': start'],oldkeys[group+': stop'];ch=clip_channels(old,a,b)
  loop=profile[mode]['referenceGroup'];la,lb=oldkeys[loop+': loop start'],oldkeys[loop+': loop stop'];loop_ch=clip_channels(old,la,lb)
  # The prior flow refinement already matched full-clip joins. Reproduce its
  # missed world-support failure instead of testing only actor-relative feet.
  data=meta[mode]['right']['variants'][0];spec=profile[mode];drifts=[]
  for foot in ('L','R'):
   plan=data['steps'][foot]
   windows=[(0,plan[0][0])]+[(x[1],y[0])for x,y in zip(plan,plan[1:])]+[(plan[-1][1],1)]
   for start,stop in windows:
    start=max(start,spec['entrySeconds']/data['duration']+.02)
    stop=min(stop,1-spec['exitSeconds']/data['duration']-.02)
    if stop-start<.025:continue
    positions=[fk(sample_pose(ch,a+p*(b-a)))[f'Bip01 {foot} Foot'][:2,3]
        +[0,distance(p*data['duration'],movement_profiles()[mode])]for p in np.linspace(start,stop,9)]
    drifts.append(float(np.linalg.norm(np.array(positions)-positions[0],axis=1).max()))
  assert max(drifts)>5,'negative control no longer reproduces world sliding'
  negative[mode]={'maximum_modelled_world_ankle_drift':max(drifts)}
 report['before']=negative
if args.report:args.report.write_text(json.dumps(report,indent=2)+'\n')
print('PASS both original Robert bodies:16 phase-aware Sneak turns, gait-continuous boundaries/arms, low support and planted feet')
