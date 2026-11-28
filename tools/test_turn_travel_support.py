"""World-space Sneak-turn support across phase, side, heading and Robert body."""
import argparse,json
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
from animation_test_support import clip_channels
from bake_furniture_contacts import rig_fk
from bed_sleep_study import sample_pose
from build_crouch_walk import OUTPUT,REFERENCE
from build_offhand_throw_animation import animation_keys,read_kf,tracks
from test_crouch_kneeling import posed_surface
from turn_travel_support import movement_profiles,distance,speed_scale

parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--report',type=Path)
args=parser.parse_args()
bank=read_kf(OUTPUT.read_bytes());channels=tracks(bank);keys=animation_keys(bank)
metadata=json.loads(Path('docs/assets/crouch_walk_20261120/build.json').read_text())['source_turns']
art=json.loads(Path('tools/animation_assets/full_turns.json').read_text());profiles=movement_profiles();report={}
for sex,path in [('female',REFERENCE),('male',Path('docs/assets/run_baseline_robert_20261119/male_body.json'))]:
 body=json.loads(path.read_text());fk=rig_fk(body['bones'])
 for mode in ('sneakWalking','sneakRunning'):
  spec=art[mode];profile=profiles[mode]
  for side,sign in [('right',-1),('left',1)]:
   for index,data in enumerate(metadata[mode][side]['variants']):
    assert data['travelSpeed'] and data['travelDistance']
    for phase,velocity,travel in zip(np.linspace(0,1,len(data['travelSpeed'])),data['travelSpeed'],data['travelDistance']):
     assert abs(velocity-profile['velocity']*speed_scale(phase*data['duration'],profile))<1e-5
     assert abs(travel-distance(phase*data['duration'],profile))<1e-5
    for heading in (0,90,180,240):
     group=data['prefix']+str(heading//metadata['step']);a,b=keys[group+': start'],keys[group+': stop'];ch=clip_channels(channels,a,b)
     rotation=Rotation.from_euler('z',sign*heading,degrees=True).as_matrix();direction=rotation@np.array([0.,1.,0.]);drifts=[];floor=[];heights=[]
     for p in np.linspace(0,1,33):
      w=fk(sample_pose(ch,a+p*(b-a)));heights.append(float(w['Bip01 Pelvis'][2,3]))
      for mesh in body['meshes']:
       if 'foot' in mesh['name'].lower()or'knee'in mesh['name'].lower():
        _,surface=posed_surface(mesh,body['bones'],w);floor.append(float(surface[:,2].min()))
     assert min(floor)>-.06,(sex,mode,side,index,heading,'skin below floor',min(floor))
     for foot in ('L','R'):
      steps=data['steps'][foot];windows=[(0,steps[0][0])]+[(x[1],y[0])for x,y in zip(steps,steps[1:])]+[(steps[-1][1],1)]
      for start,stop in windows:
       start=max(start,spec['entrySeconds']/data['duration']+.02);stop=min(stop,1-spec['exitSeconds']/data['duration']-.02)
       if stop-start<.025:continue
       positions=[]
       for phase in np.linspace(start,stop,11):
        world=fk(sample_pose(ch,a+phase*(b-a)));positions.append((rotation@world[f'Bip01 {foot} Foot'][:3,3]+direction*distance(phase*data['duration'],profile))[:2])
       drift=float(np.linalg.norm(np.array(positions)-positions[0],axis=1).max());drifts.append(drift)
       assert drift<.20,(sex,mode,side,index,heading,foot,'world support slides',drift)
     report[f'{sex}_{mode}_{side}_{index}_{heading}']={'maximum_world_ankle_xy_drift':max(drifts,default=0),'minimum_skin_z':min(floor),'pelvis_z_min':min(heights),'pelvis_z_max':max(heights)}
if args.report:args.report.write_text(json.dumps(report,indent=2)+'\n')
print('PASS128 phase/side/heading/body cases: world travel, actual foot/knee skin and central speed profile')
