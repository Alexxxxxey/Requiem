"""Fine bed tiers must resolve to real, matching neutral approach endpoints.

Validate the actual stride banks, retained gait/controller keys and both rigs.
A valid bed KF alone does not prove standingKey selects an available stride.
"""
import argparse,json
from pathlib import Path
import numpy as np
from build_bed_animation import read_kf,tracks,animation_keys,cycle_periods
from test_sleep_variants import sampler
from bake_furniture_contacts import rig_fk
from build_bed_stride import directions
ROOT=Path(__file__).resolve().parents[1]

def audit(before,assets):
    rows=[];rays=len(list(directions()))
    for rig in ['xbase_anim','xbase_animkna']:
        fk=rig_fk(json.loads((ROOT/'docs/assets/sleep_motion_20261120/rigs'/(rig+'.json')).read_text())['bones'])
        bc,bk,ba=sampler((assets/rig/'requiem_bed.kf').read_bytes())
        for family,kind in [('bed','bed'),('ground','ground'),('high','highbed'),('climb','climbbed')]:
            name='requiem_stride_'+family+'.kf';old=read_kf((before/rig/name).read_bytes());newraw=(assets/rig/name).read_bytes();new=read_kf(newraw);oc,nc=tracks(old),tracks(new);ok,nk=animation_keys(old),animation_keys(new)
            assert cycle_periods(old)==cycle_periods(new),'gait clock changed'
            assert all(nk.get(k)==v for k,v in ok.items()),'prior stride marker changed'
            for n in oc:
                for c in [0,1,2]:
                    expected=oc[n][c];actual=nc[n][c];assert expected[0]==actual[0]
                    if n=='Bip01'and c==1:assert actual[1][:len(expected[1])]==expected[1]
                    else:assert actual==expected,(rig,family,n,c,'prior gait changed')
            sc,sk,sa=sampler(newraw);count=0;worst=0
            for offset in range(1,81):
                stride='requiemstride'+family+('pillow'+str(offset)if offset%5 else str(16+offset//5));assert stride+': start'in sk,stride
                if offset%5:assert stride+': start'not in ok,'negative control unexpectedly has fine support'
                for side in ['south','north']:
                    bed='requiem'+kind+side+'pillowup'+str(offset);bw=fk({n:[ba(n,c,bk[bed+': start'])for c in [0,1]]for n in bc})
                    for ray in [0,rays//2,rays-1]:
                        t=sk[stride+': e%03d'%ray];sw=fk({n:[sa(n,c,t)for c in [0,1]]for n in sc})
                        error=max(np.linalg.norm(sw[n][:3,3]-bw[n][:3,3])for n in bw if n!='Bip01');worst=max(worst,float(error));count+=1
            row=dict(rig=rig,family=family,retained_groups=33,added_groups=64,endpoint_cases=count,max_joint_endpoint_error_units=worst,prior_gait_keys_and_cycles_identical=True);assert worst<.03,row;rows.append(row);print(row,flush=True)
    return rows
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--before',type=Path,required=True);p.add_argument('--assets',type=Path,default=ROOT/'Animations');p.add_argument('--report',type=Path,required=True);a=p.parse_args();rows=audit(a.before,a.assets);a.report.write_text(json.dumps(rows,indent=2)+'\n')
