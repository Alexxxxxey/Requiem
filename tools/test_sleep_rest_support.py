"""Bounded rest-bearing and measured canopy-pillow regression on original Robert.

Checks hip/back/lower-leg/head contacts, not forces or natural acting.
The supplied rejected bank must expose the old floating-hip / pillow failures.
"""
import argparse,json
from pathlib import Path
import numpy as np
from bed_sleep_study import attach_head,ContactSkin,support_gap,skin_patch
from bake_furniture_contacts import rig_fk
from test_sleep_variants import sampler
ROOT=Path(__file__).resolve().parents[1]

def audit(assets,rejected=None):
    cfg=json.loads((ROOT/'tools/animation_assets/furniture_study/sleep_variants_v1.json').read_text())
    ref=json.loads((ROOT/cfg['headReference']).read_text());rows=[];negative=[]
    ch,keys,at=sampler((assets/'xbase_anim/requiem_bed.kf').read_bytes())
    for sex in ['female','male']:
        path=ROOT/('docs/assets/run_baseline_robert_20261119/male_body.json'if sex=='male'else'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json')
        body=attach_head(json.loads(path.read_text()),ref,'m'if sex=='male'else'f');bind={n:np.array(b['world'])for n,b in body['bones'].items()};fk=rig_fk(body['bones'])
        patches={k:ContactSkin([m for m in body['meshes']if k in m['name']],bind)for k in ['Groin','Chest','head support']}
        for side,negative_side in [('L',True),('R',False)]:patches['lower '+side]=ContactSkin([skin_patch(m,(np.array(m['vertices'])[:,0]<0)==negative_side)for m in body['meshes']if any(k in m['name']for k in ['Ankle','Foot'])],bind)
        skin=ContactSkin(body['meshes'],bind)
        for profile in cfg['supportProfiles']:
            bank=profile.get('bank','requiem_bed.kf')
            ch,keys,at=sampler((assets/'xbase_anim'/bank).read_bytes())
            for side in ['south','north']:
                for suffix in ['','sleep2']:
                    group='requiembed'+side+suffix+profile['suffix'];a,b=[keys[group+': '+m]for m in ['loop start','loop stop']];gaps={k:[]for k in patches};floor=[];head_centers=[]
                    for t in np.linspace(a,b,31):
                        w=fk({n:[at(n,c,t)for c in [0,1]]for n in ch})
                        def canonical(v):
                            v=v.copy();v[:,0]*=-1 if side=='north'else 1;v[:,2]+=cfg['nativeGroundOffsetUnits'];return v
                        for k,patch in patches.items():gaps[k].append(support_gap(canonical(patch(w)),profile))
                        floor.append(support_gap(canonical(skin(w)),profile));head=canonical(patches['head support'](w));head_centers.append((head.min(0)+head.max(0))/2)
                    row=dict(sex=sex,group=group,minimum_skin_gap=min(floor),contacts={k:[min(v),max(v)]for k,v in gaps.items()})
                    assert min(floor)>=.1,row
                    assert all(min(gaps[k])>=.15 and max(gaps[k])<3 for k in ['Groin','head support','lower L','lower R']),row
                    if suffix=='sleep2':assert max(gaps['Chest'])<3,row
                    if profile.get('pillow'):
                        lo,hi=np.array(profile['pillow']['topBounds']);assert all(np.all(c[:2]>=lo)and np.all(c[:2]<=hi)for c in head_centers),row
                    rows.append(row)
        if rejected:
            oc,ok,oa=sampler((rejected/'xbase_anim/requiem_bed.kf').read_bytes());g='requiembedsouthsleep2';w=fk({n:[oa(n,c,ok[g+': loop start'])for c in [0,1]]for n in oc});hip=patches['Groin'](w);hip[:,2]+=cfg['nativeGroundOffsetUnits'];head=patches['head support'](w);head[:,2]+=cfg['nativeGroundOffsetUnits']
            row=dict(sex=sex,hip_gap=float(hip[:,2].min()),canopy_head_gap=support_gap(head,cfg['supportProfiles'][1]));assert row['hip_gap']>3 or row['canopy_head_gap']<0,row;negative.append(row)
    return dict(scope=__doc__,cases=rows,rejected_v4=negative)

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--assets',type=Path,default=ROOT/'Animations');p.add_argument('--rejected-assets',type=Path);p.add_argument('--report',type=Path,required=True);a=p.parse_args();r=audit(a.assets,a.rejected_assets);a.report.write_text(json.dumps(r,indent=2)+'\n');print('PASS',len(r['cases']),'Robert rest/pillow cases;',len(r['rejected_v4']),'rejected controls')
