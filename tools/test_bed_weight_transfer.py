"""Check real skin support during ordinary-bed entry, not just nonintersection.

This fixture tests original Robert (both sexes), both approach sides and both
sleep choices. It does not establish forces, balance, comfort or native visual
acceptance. A two-unit contact band tolerates the different mesh density of
male/female heels; require two nearby vertices, not one isolated point. The
rejected bank is a required negative control for support gaps.
"""
import argparse,json
from pathlib import Path
import numpy as np
from bed_sleep_study import ContactSkin,skin_patch,ease
from bake_furniture_contacts import rig_fk
from test_sleep_variants import sampler
ROOT=Path(__file__).resolve().parents[1]


def audit(assets):
    rows=[];ch,keys,at=sampler((assets/'xbase_anim/requiem_bed.kf').read_bytes())
    for sex,path in [('female','docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json'),('male','docs/assets/run_baseline_robert_20261119/male_body.json')]:
        body=json.loads((ROOT/path).read_text());rig=body['bones'];bind={n:np.array(b['world'])for n,b in rig.items()};fk=rig_fk(rig)
        proximal=[]
        for m in body['meshes']:
            if 'Groin'in m['name']or'Upper Leg'in m['name']:
                proximal.append(m)
        bearing=ContactSkin(proximal+[m for m in body['meshes']if 'Chest'in m['name']],bind)
        palm=ContactSkin([m for m in body['meshes']if 'left'in m['name'].lower()and'hand'in m['name'].lower()],bind)
        feet={s:ContactSkin([skin_patch(m,(np.array(m['vertices'])[:,0]<0)==negative)for m in body['meshes']if 'Foot'in m['name']],bind)for s,negative in [('L',True),('R',False)]}
        for side in ['south','north']:
            for suffix in ['','sleep2']:
                group='requiembed'+side+suffix;start,end=[keys[group+': '+key]for key in ['start','loop start']];duration=end-start;sign=-1 if side=='north'else 1
                def world(t):
                    w=fk({n:[at(n,c,start+t)for c in [0,1]]for n in ch})
                    # Canonicalise the reflected group and swap its anatomy.
                    if sign<0:
                        flip=np.diag([-1,1,1]);mirrored={}
                        for n in w:
                            source=n.replace(' L ',' @ ').replace(' R ',' L ').replace(' @ ',' R ');m=w[source].copy()
                            m[:3,3]=flip@m[:3,3];m[:3,:3]=flip@m[:3,:3]@bind[source][:3,:3].T@flip@bind[n][:3,:3];mirrored[n]=m
                        w=mirrored
                    return w
                def mattress_gap(vertices):
                    inside=(vertices[:,0]>-61)&(vertices[:,0]<110)&(abs(vertices[:,1])<35)
                    return float(vertices[inside,2].min()+1)if inside.any()else 1e3
                support=[];near_contacts=[];heel={s:[]for s in 'LR'};hands=[];hand_xy=[];foot_drift=[];initial=world(0)
                for t in np.arange(1.7,duration-.5,1/60):
                    w=world(t);v=bearing(w);candidates=[mattress_gap(v),mattress_gap(palm(w))];count=0
                    for vertices in [v,palm(w),feet['L'](w),feet['R'](w)]:
                        inside=(vertices[:,0]>-61)&(vertices[:,0]<110)&(abs(vertices[:,1])<35);candidates.append(mattress_gap(vertices));count+=int(np.sum(inside&(abs(vertices[:,2]+1)<2.0)))
                    for side_name in ['L','R']:
                        vertices=feet[side_name](w);floor_z=feet[side_name](initial)[:,2].min();distance=np.abs(vertices[:,2]-floor_z);candidates.append(float(distance.min()));count+=int(np.sum(distance<.5))
                    support.append(min(candidates));near_contacts.append(count)
                for t in np.linspace(2.8,3.2,13):
                    w=world(t);hands.append(mattress_gap(palm(w)));hand_xy.append(w['Bip01 L Hand'][:2,3])
                for s,release,land in [('R',1.65,2.9),('L',1.95,3.3)]:
                    name='Bip01 '+s+' Foot'
                    for t in np.linspace(0,release-.1,21):foot_drift.append(float(abs(world(t)[name][2,3]+float(ease((t-1.7)/.6))-initial[name][2,3])))
                    for t in np.linspace(land+.1,3.7,13):heel[s].append(mattress_gap(feet[s](world(t))))
                row=dict(body=sex,group=group,bearing_gap_range=[min(support),max(support)],minimum_near_contact_vertices=min(near_contacts),palm_gap_range=[min(hands),max(hands)],palm_horizontal_drift=float(np.max(np.linalg.norm(np.array(hand_xy)-hand_xy[0],axis=1))),heel_gap_ranges={s:[min(v),max(v)]for s,v in heel.items()},floor_ankle_height_drift=max(foot_drift))
                row['passed']=(-.2<min(support)and max(support)<2.0 and min(near_contacts)>=2 and min(hands)>-.2 and max(hands)<1.9 and row['palm_horizontal_drift']<2 and all(min(v)>-.2 and max(v)<1.9 for v in heel.values())and max(foot_drift)<.5)
                rows.append(row);print(row,flush=True)
    return rows

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--assets',type=Path,required=True);p.add_argument('--rejected-assets',type=Path);p.add_argument('--report',type=Path,required=True);a=p.parse_args()
    result={'scope':__doc__,'candidate':audit(a.assets)}
    if a.rejected_assets:result['negative_control']=audit(a.rejected_assets)
    a.report.write_text(json.dumps(result,indent=2)+'\n')
    assert all(r['passed']for r in result['candidate']),'support/contact drift remains; see report'
    if a.rejected_assets:assert any(not r['passed']for r in result['negative_control']),'fixture failed to reject the previously floating transition'
