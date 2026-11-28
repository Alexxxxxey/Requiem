"""Compare native fine canopy tiers with the same unshifted whole-body motion.

Independent FK comparison catches a Pelvis/non-Pelvis phase mismatch at large
float32 controller timestamps; checking marker names or root height alone cannot.
"""
import argparse,json,math
from pathlib import Path
import numpy as np
from test_sleep_variants import sampler
from bake_furniture_contacts import rig_fk
ROOT=Path(__file__).resolve().parents[1]

def audit(assets,bank='requiem_bed.kf'):
    rows=[]
    for rig in ['xbase_anim','xbase_animkna']:
        fk=rig_fk(json.loads((ROOT/'docs/assets/sleep_motion_20261120/rigs'/(rig+'.json')).read_text())['bones'])
        ch,keys,at=sampler((assets/rig/bank).read_bytes())
        for kind in ['bed','ground','highbed','climbbed']:
            for side in ['south','north']:
                profiles=json.loads((ROOT/'tools/animation_assets/furniture_study/sleep_variants_v1.json').read_text())['supportProfiles']
                for suffix in [variant+p['suffix']for p in profiles if 'pillow'in p['suffix']and p.get('bank','requiem_bed.kf')==bank for variant in ['','sleep2']]:
                    base='requiem'+kind+side+suffix;a,b=[keys[base+': '+m]for m in ['start','stop']];times=np.linspace(0,b-a,17);reference=[]
                    for t in times:reference.append(fk({n:[at(n,c,a+t)for c in [0,1]]for n in ch}))
                    worst=angle=0
                    for offset in range(1,81):
                        name=base+'up'+str(offset);start=keys[name+': start']
                        for t,ref in zip(times,reference):
                            w=fk({n:[at(n,c,start+t)for c in [0,1]]for n in ch})
                            for n in w:
                                # Bip01 is the stationary animation origin.
                                shift=np.array([0,0,offset if n!='Bip01'else 0])
                                worst=max(worst,float(np.linalg.norm(w[n][:3,3]-ref[n][:3,3]-shift)))
                                cosine=(np.trace(w[n][:3,:3]@ref[n][:3,:3].T)-1)/2;angle=max(angle,math.degrees(math.acos(np.clip(cosine,-1,1))))
                    row=dict(rig=rig,group=base,tiers=80,whole_body_position_delta_units=worst,rotation_delta_degrees=angle);rows.append(row);print(row,flush=True)
    return rows
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--assets',type=Path,default=ROOT/'Animations');p.add_argument('--bank',default='requiem_bed.kf');p.add_argument('--report',type=Path,required=True);a=p.parse_args();rows=audit(a.assets,a.bank);a.report.write_text(json.dumps(rows,indent=2)+'\n');assert all(r['whole_body_position_delta_units']<.2 and r['rotation_delta_degrees']<.2 for r in rows),'native tier phase mismatch; see report'
