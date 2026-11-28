"""Bounded60Hz joint continuity of both new sleep transitions on both rigs."""
import argparse,json,math
from pathlib import Path
import numpy as np
from test_sleep_variants import sampler
from bake_furniture_contacts import rig_fk
ROOT=Path(__file__).resolve().parents[1]
def audit(assets):
    rows=[]
    for rig in ['xbase_anim','xbase_animkna']:
        bones=json.loads((ROOT/'docs/assets/sleep_motion_20261120/rigs'/(rig+'.json')).read_text())['bones'];fk=rig_fk(bones)
        ch,keys,at=sampler((assets/rig/'requiem_bed.kf').read_bytes())
        for kind in ['bed','ground','highbed','climbbed']:
            for side in ['south','north']:
                for suffix in ['','sleep2','pillow','sleep2pillow']:
                    group='requiem'+kind+side+suffix;a,b=[keys[group+': '+k]for k in ['start','loop start']];prev=velocity=None;jump=dv=0;max_width=0;rest_jump=rest_dv=0;rest_start=keys[group+': loop start'];rest_stop=keys[group+': loop stop'];b=keys[group+': stop']
                    for t in np.linspace(a,b,math.ceil((b-a)*60)+1):
                        w=fk({n:[at(n,c,t)for c in [0,1]]for n in ch});points=np.array([w[n][:3,3]for n in ch])
                        lateral=w['Bip01 L Thigh'][:3,3]-w['Bip01 R Thigh'][:3,3];lateral/=np.linalg.norm(lateral)
                        max_width=max(max_width,abs((w['Bip01 L Calf'][:3,3]-w['Bip01 R Calf'][:3,3])@lateral))
                        if prev is not None:
                            v=points-prev;jump=max(jump,float(np.linalg.norm(v,axis=1).max()))
                            if velocity is not None:dv=max(dv,float(np.linalg.norm(v-velocity,axis=1).max()))
                            if rest_start+.05<t<rest_stop-.05:
                                rest_jump=max(rest_jump,float(np.linalg.norm(v,axis=1).max()))
                                if velocity is not None:rest_dv=max(rest_dv,float(np.linalg.norm(v-velocity,axis=1).max()))
                            velocity=v
                        prev=points
                    row=dict(rig=rig,group=group,max_joint_step_60hz=jump,max_velocity_change_60hz=dv,max_anatomical_knee_width=max_width,max_rest_joint_step_60hz=rest_jump,max_rest_velocity_change_60hz=rest_dv);rows.append(row);print(row,flush=True)
    return rows
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--assets',type=Path,default=ROOT/'Animations');p.add_argument('--report',type=Path,required=True);a=p.parse_args();rows=audit(a.assets);a.report.write_text(json.dumps(rows,indent=2)+'\n');assert all(r['max_joint_step_60hz']<7 and r['max_velocity_change_60hz']<3 and r['max_rest_joint_step_60hz']<.7 and r['max_rest_velocity_change_60hz']<.7 for r in rows),'joint discontinuity; see report'
