"""Bounded native frame evidence for the former bed cue/commit preflash."""
from pathlib import Path
import sys,json,math,argparse,hashlib,numpy as np
sys.path.insert(0,str(Path.cwd()/'tools'))
from test_sleep_variants import sampler
from bake_furniture_contacts import rig_fk
p=argparse.ArgumentParser(description='Reconstruct zero-blend transfer cues from the four-case native Robert fixture; later blended walking is excluded')
p.add_argument('--before',type=Path,required=True);p.add_argument('--after',type=Path,required=True);p.add_argument('--assets',type=Path,default=Path('Animations'));p.add_argument('--report',type=Path,required=True);p.add_argument('--standing-reference',type=Path,default=Path('docs/assets/sleep_motion_20261120/checks/v2/transfer_standing_reference.json'));a=p.parse_args()
reference=json.loads(a.standing_reference.read_text())
for name,expected in reference['neutral_banks_sha256'].items():assert hashlib.sha256((a.assets/'xbase_anim'/name).read_bytes()).hexdigest()==expected,'neutral bank differs from the logged fixture'
body=json.loads(Path('docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json').read_text());fk=rig_fk(body['bones']);cache={}
def get(group):
 if group.startswith('requiemchairstep'):
  slab=int(group.removeprefix('requiemchairstep'))-4;file='requiem_chair_step'+('_'+str(slab)if slab else'')+'.kf'
 elif group.startswith('requiembedsouth'):file='requiem_bed.kf'
 elif group.startswith('requiemstridefloor'):file='requiem_stride_floor.kf'
 else:return
 if file not in cache:cache[file]=sampler((a.assets/'xbase_anim'/file).read_bytes())
 return cache[file]
out=[]
for label,path in [('before',a.before),('after',a.after)]:
 lines=[l.split('FM_FRAME',1)[1].split()for l in path.read_text().splitlines()if 'FM_FRAME'in l];rows=[]
 for i,r in enumerate(lines):
  if r[3] not in ['placing','exit','rise']:continue
  if r[3]!='rise'and not r[4].startswith('requiemchairstep'):continue
  if r[3]=='rise':points=np.array(reference['groups'][r[4]]['joints'])
  else:
   ch,keys,at=get(r[4]);t=float(r[5]);w=fk({n:[at(n,c,t)for c in [0,1]]for n in ch});points=np.array([w[n][:3,3]for n in ['Bip01 Pelvis','Bip01 L Foot','Bip01 R Foot']])
  width=.9 if int(r[0])in [1,3]else 1.;yaw=float(r[9]);c,s=math.cos(yaw),math.sin(yaw);rot=np.array([[c,s,0],[-s,c,0],[0,0,1]]);root=np.array([float(v)for v in r[6:9]]);pos=points*[width,width,1];pos=pos@rot.T+root
  rows.append((r,pos))
 cases=[]
 for case in range(1,5):
  for phase in ['placing','exit']:
   relevant=[v for v in rows if int(v[0][0])==case]
   if phase=='placing':records=[v for v in relevant if v[0][3]=='placing'][:2]
   else:
    i=next(i for i,v in enumerate(relevant)if v[0][3]=='exit');records=relevant[i-1:i+1]
    previous=records[0][0];assert abs(float(previous[5])-reference['groups'][previous[4]]['recorded_stop_time'])<.01,'preceding bed frame is not the recorded standing endpoint'
   assert len(records)==2
   steps=[float(np.linalg.norm(b-a,axis=1).max())for (_,a),(_,b)in zip(records,records[1:])]
   cases.append(dict(case=case,phase=phase,frames=len(records),maximum_joint_step=max(steps,default=0),first_two=[pos.tolist()for _,pos in records[:2]],scope='Zero-blend transfer cue/commit; subsequent blended walking is separate'))
 out.append(dict(label=label,cases=cases));print(label,[(r['case'],r['phase'],round(r['maximum_joint_step'],3))for r in cases],flush=True)
a.report.write_text(json.dumps(out,indent=2)+'\n')
assert max(c['maximum_joint_step']for c in out[0]['cases'])>80
assert max(c['maximum_joint_step']for c in out[1]['cases'])<4
