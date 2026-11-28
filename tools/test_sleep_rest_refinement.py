"""Packed supine rest: softer stance, quiet breathing, support and preserved approach.

Original Robert geometry, both sides/sexes. Contact tests do not establish forces,
acting, clothing or every furniture placement. Compare the preceding installed
bank as a negative control for the old wide/fast/head-bobbing rest.
"""
import argparse,json,re
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
from bake_furniture_contacts import rig_fk
from bed_sleep_study import attach_head,ContactSkin,support_gap,skin_patch
from test_sleep_variants import sampler
from audit_sleep_roll import thigh_twist
from test_bed_entry_refinement import support as entry_support
ROOT=Path(__file__).resolve().parents[1]
BANK='requiem_bed_lowpillow.kf'


def rest_metrics(assets):
    cfg=json.loads((ROOT/'tools/animation_assets/furniture_study/sleep_variants_v1.json').read_text());profile=next(p for p in cfg['supportProfiles']if p['name']=='lowpillow')
    ch,keys,at=sampler((assets/'xbase_anim'/BANK).read_bytes());heads=json.loads((ROOT/cfg['headReference']).read_text());rows=[]
    for sex,path in [('female','docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json'),('male','docs/assets/run_baseline_robert_20261119/male_body.json')]:
        body=attach_head(json.loads((ROOT/path).read_text()),heads,'f'if sex=='female'else'm');rig=body['bones'];bind={n:np.array(b['world'])for n,b in rig.items()};fk=rig_fk(rig);whole=ContactSkin(body['meshes'],bind)
        patches={k:ContactSkin([m for m in body['meshes']if k in m['name']],bind)for k in ['Groin','Chest','head support']}
        for s,negative in [('L',True),('R',False)]:patches['heel '+s]=ContactSkin([skin_patch(m,(np.array(m['vertices'])[:,0]<0)==negative)for m in body['meshes']if any(k in m['name']for k in ['Ankle','Foot'])],bind)
        for side in ['south','north']:
            group='requiembed'+side+'sleep2lowpillow';a,b=[keys[group+': '+k]for k in ['loop start','loop stop']];head=[];chest=[];width=[];flex=[];twist=[];ankles=[];gaps={k:[]for k in patches};floor=[];seam=[]
            def world(t):return fk({n:[at(n,c,t)for c in [0,1]]for n in ch})
            def canonical(v):
                v=v.copy();v[:,0]*=-1 if side=='north'else 1;v[:,2]+=cfg['nativeGroundOffsetUnits'];return v
            for t in np.linspace(a,b,round((b-a)*60)+1):
                w=world(t);head.append(w['Bip01 Head'][:3,3]);chest.append(w['Bip01 Spine2'][:3,3]);width.append(float(np.linalg.norm(w['Bip01 L Foot'][:2,3]-w['Bip01 R Foot'][:2,3])))
                for s in ['L','R']:
                    twist.append(abs(thigh_twist(w,bind,s)))
                    calf,foot=['Bip01 '+s+' '+n for n in ['Calf','Foot']]
                    neutral=bind[calf][:3,:3].T@bind[foot][:3,:3]
                    delta=Rotation.from_matrix(w[calf][:3,:3].T@w[foot][:3,:3]@neutral.T)
                    axis=bind[calf][:3,:3].T@np.array([-1.,0,0]);q=delta.as_quat()
                    hinge=np.r_[axis*(q[:3]@axis),q[3]];hinge/=np.linalg.norm(hinge)
                    ankles.append(float(np.degrees((delta*Rotation.from_quat(hinge).inv()).magnitude())))
                    h,k,f=[w['Bip01 '+s+' '+n][:3,3]for n in ['Thigh','Calf','Foot']];flex.append(float(np.degrees(np.arccos(np.clip((k-h)@(f-k)/np.linalg.norm(k-h)/np.linalg.norm(f-k),-1,1)))))
                for k,p in patches.items():gaps[k].append(support_gap(canonical(p(w)),profile))
                floor.append(support_gap(canonical(whole(w)),profile))
            wa,wb=world(a),world(b)
            for n in wa:seam.append(float(np.linalg.norm(wa[n][:3,3]-wb[n][:3,3])))
            row=dict(sex=sex,group=group,loopSeconds=b-a,footSeparation=[min(width),max(width)],kneeFlex=[min(flex),max(flex)],maxThighTwist=max(twist),headVerticalRange=float(np.ptp(np.array(head)[:,2])),chestVerticalRange=float(np.ptp(np.array(chest)[:,2])),minimumSkinGap=min(floor),contacts={k:[min(v),max(v)]for k,v in gaps.items()},loopJointSeam=max(seam))
            row['maxAnkleOffHingeDegrees']=max(ankles)
            row['passed']=(5.3<row['loopSeconds']<5.9 and max(width)<28 and 4<min(flex)and max(flex)<9 and max(twist)<25 and max(ankles)<1 and row['headVerticalRange']<.12 and .04<row['chestVerticalRange']<.2 and min(floor)>.1 and max(seam)<.01 and all(.15<min(v)and max(v)<3 for v in gaps.values()))
            rows.append(row)
    return rows


def preservation(before,assets):
    rows=[]
    for rig in ['xbase_anim','xbase_animkna']:
        old,ok,oa=sampler((before/rig/BANK).read_bytes());new,nk,na=sampler((assets/rig/BANK).read_bytes());assert ok.keys()==nk.keys()
        affected=[g[:-7]for g in nk if g.endswith(': start')and re.fullmatch(r'requiem(?:bed|ground|highbed|climbbed)(?:south|north)sleep2lowpillow(?:(?:up|down)\d+)?: start',g)]
        assert len(affected)==776
        editable=[]
        for g in affected:
            assert ok[g+': start']==nk[g+': start'] and ok[g+': loop start']==nk[g+': loop start']
            assert abs((nk[g+': loop stop']-ok[g+': loop stop'])-3.9)<.005
            editable.append((nk[g+': start']-.04,max(ok[g+': stop'],nk[g+': stop'])+.04))
        count=0;rounding=0
        for n in old:
            for c in [0,1]:
                oc,nc=old[n][c],new[n][c];assert oc[0]==nc[0]
                def retained(curve):
                    times=np.array([t for t,_,_ in curve[1]]);mask=np.zeros(len(times),dtype=bool)
                    for lo,hi in editable:mask|=(times>=lo)&(times<=hi)
                    return {t:np.array(v)for i,(t,v,_)in enumerate(curve[1])if not mask[i]}
                a,b=retained(oc),retained(nc);assert a.keys()==b.keys(),(rig,n,c,'unrelated clock')
                for t,v in a.items():
                    delta=np.abs(v-b[t]);delta=np.minimum(delta,np.abs(v+b[t]))if c==0 else delta;error=float(max(delta));assert error<1e-6,(rig,n,c,t,error);rounding=max(rounding,error);count+=1
        early=reverse=0
        for side in ['south','north']:
            g='requiembed'+side+'sleep2lowpillow';s,a,b,e=[nk[g+': '+k]for k in ['start','loop start','loop stop','stop']]
            for t in np.linspace(0,2.7,82):
                for n in new:
                    x,y=oa(n,1,s+t),na(n,1,s+t)
                    if x is not None:early=max(early,float(np.max(np.abs(np.array(x)-y))))
                    x,y=oa(n,0,s+t),na(n,0,s+t)
                    if x is not None:assert abs(np.dot(x,y))>1-1e-5,(g,t,n,'early rotation')
            for t in np.linspace(0,a-s,145):
                for n in new:
                    x,y=na(n,1,s+t),na(n,1,e-t)
                    if x is not None:reverse=max(reverse,float(np.max(np.abs(np.array(x)-y))))
                    x,y=na(n,0,s+t),na(n,0,e-t)
                    if x is not None:assert abs(np.dot(x,y))>1-1e-4,(g,t,n,'reverse rotation')
        assert early<.01 and reverse<.05,(rig,early,reverse)
        rows.append(dict(rig=rig,editedSupineGroups=len(affected),preservedProneGroups=776,preservedKnots=count,rounding=rounding,earlyEntryError=early,reverseError=reverse))
    return rows


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--assets',type=Path,required=True);p.add_argument('--before',type=Path,required=True);p.add_argument('--rejected-assets',type=Path);p.add_argument('--report',type=Path,required=True);a=p.parse_args()
    current=rest_metrics(a.assets);old=rest_metrics(a.before);entry=entry_support(a.assets);r=dict(scope=__doc__,current=current,before=old,entrySupport=entry,preservation=preservation(a.before,a.assets));a.report.write_text(json.dumps(r,indent=2)+'\n')
    assert all(x['passed']for x in current),'Rest geometry/motion criteria failed; see report'
    assert all(x['passed']for x in entry),'Earlier palm/floor-foot support regressed'
    assert all(not x['passed']and x['headVerticalRange']>.4 and x['footSeparation'][0]>34 for x in old),'Negative control did not expose prior motion'
    if a.rejected_assets:
        rejected=rest_metrics(a.rejected_assets);assert all(not x['passed']and x['maxThighTwist']>60 for x in rejected),'Rejected hip twist escaped the regression'
        r['rejectedHip']=rejected;a.report.write_text(json.dumps(r,indent=2)+'\n')
    print('PASS supported quiet supine rest, old-motion controls, preserved prone/early entry and reverse rise')
