"""Reduced prone arch and ordinary first-leg transfer on original Robert bodies.

Packed KF, 60 Hz both-side geometry, preservation and explicit negative controls.
This is a bounded geometry regression, not biomechanical or outfit certification.
"""
import argparse,json,re
from pathlib import Path
import numpy as np
from bake_furniture_contacts import rig_fk
from bed_sleep_study import attach_head,ContactSkin,support_gap
from audit_sleep_roll import thigh_twist
from test_sleep_variants import sampler
from test_bed_entry_refinement import support as entry_support
from test_sleep_rest_refinement import rest_metrics
ROOT=Path(__file__).resolve().parents[1]
BANK='requiem_bed_lowpillow.kf'


def measure(assets):
    cfg=json.loads((ROOT/'tools/animation_assets/furniture_study/sleep_variants_v1.json').read_text());profile=next(p for p in cfg['supportProfiles']if p['name']=='lowpillow')
    ch,keys,at=sampler((assets/'xbase_anim'/BANK).read_bytes());heads=json.loads((ROOT/cfg['headReference']).read_text());rows=[]
    for sex,path in [('female','docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json'),('male','docs/assets/run_baseline_robert_20261119/male_body.json')]:
        body=attach_head(json.loads((ROOT/path).read_text()),heads,'f'if sex=='female'else'm');rig=body['bones'];bind={n:np.array(b['world'])for n,b in rig.items()};fk=rig_fk(rig)
        patches={k:ContactSkin([m for m in body['meshes']if k.lower()in m['name'].lower()],bind)for k in ['Groin','Chest','head support','left hand','right hand']};whole=ContactSkin(body['meshes'],bind)
        for side in ['south','north']:
            sign=-1 if side=='north'else 1;group='requiembed'+side+'lowpillow';s,a,b,e=[keys[group+': '+k]for k in ['start','loop start','loop stop','stop']]
            def world(t):return fk({n:[at(n,c,t)for c in [0,1]]for n in ch})
            def canonical(v):
                v=v.copy();v[:,0]*=sign;v[:,2]+=cfg['nativeGroundOffsetUnits'];return v
            gaps={k:[]for k in patches};floors=[];slopes=[];bends=[]
            for t in np.linspace(a,b,round((b-a)*60)+1):
                w=world(t);chain=np.array([w['Bip01 '+n][:3,3]for n in ['Spine','Spine1','Spine2']]);delta=np.diff(chain,axis=0);angles=np.degrees(np.arctan2(delta[:,2],-sign*delta[:,0]));slopes.extend(abs(angles));bends.append(abs(angles[1]-angles[0]))
                for k,p in patches.items():gaps[k].append(support_gap(canonical(p(w)),profile))
                floors.append(support_gap(canonical(whole(w)),profile))
            resting=dict(maxSpineSegmentSlope=max(slopes),maxLumbarBend=max(bends),minimumSkinGap=min(floors),contacts={k:[min(v),max(v)]for k,v in gaps.items()})
            resting['passed']=bool(max(slopes)<18 and max(bends)<12 and min(floors)>.1 and all(.1<min(v)and max(v)<3 for v in gaps.values()))
            for variant in ['', 'sleep2']:
                g='requiembed'+side+variant+'lowpillow';start=keys[g+': start'];leg='L'if side=='north'else'R';turn=[];hip=[];elevation=[];rates=[];trunk_bends=[];previous=None
                upper,lower=['Bip01 '+leg+' '+n for n in ['Thigh','Calf']];neutral=bind['Bip01 Pelvis'][:3,:3].T@(bind[lower][:3,3]-bind[upper][:3,3]);neutral/=np.linalg.norm(neutral)
                for t in np.linspace(1.5,3.1,97):
                    w=world(start+t);v=w[lower][:3,3]-w[upper][:3,3];v/=np.linalg.norm(v);base=w['Bip01 Pelvis'][:3,:3]@neutral
                    chain=np.array([w['Bip01 '+n][:3,3]for n in ['Pelvis','Spine','Spine1','Spine2','Neck']]);segments=np.diff(chain,axis=0);segments/=np.linalg.norm(segments,axis=1)[:,None]
                    trunk_bends.extend(np.degrees(np.arccos(np.clip(np.sum(segments[:-1]*segments[1:],axis=1),-1,1))))
                    hip.append(float(np.degrees(np.arccos(np.clip(v@base,-1,1)))));elevation.append(float(np.degrees(np.arctan2(v[2],np.linalg.norm(v[:2])))));turn.append(abs(thigh_twist(w,bind,leg)))
                    if previous is not None:
                        rates.append(float(np.degrees(np.arccos(np.clip((np.trace(w[upper][:3,:3]@previous.T)-1)/2,-1,1))))*60)
                    previous=w[upper][:3,:3]
                mount=dict(maxThighTwist=max(turn),maxHipSwing=max(hip),maxKneeElevation=max(elevation),peakThighAngularSpeed=max(rates),maxTrunkChainBend=float(max(trunk_bends)))
                w=world(start+3.1);elbows=[]
                for arm in ['L','R']:
                    h,k,f=[w['Bip01 '+arm+' '+n][:3,3]for n in ['UpperArm','Forearm','Hand']]
                    elbows.append(float(np.degrees(np.arccos(np.clip((k-h)@(f-k)/np.linalg.norm(k-h)/np.linalg.norm(f-k),-1,1)))))
                head_gap=support_gap(canonical(patches['head support'](w)),profile)
                mount.update(settledHeadGap=head_gap,settledElbowFlex=elbows)
                mount['passed']=bool(max(turn)<30 and max(hip)<130 and max(elevation)<45 and max(rates)<700 and max(trunk_bends)<35 and .1<head_gap<2 and max(elbows)<110)
                rows.append(dict(sex=sex,group=g,rest=resting if not variant else None,mount=mount,passed=mount['passed']and(variant!=''or resting['passed'])))
    return rows


def preserved(before,assets):
    result=[]
    for rig in ['xbase_anim','xbase_animkna']:
        old,ok,oa=sampler((before/rig/BANK).read_bytes());new,nk,na=sampler((assets/rig/BANK).read_bytes());assert ok==nk,'Group clocks changed'
        groups=[k[:-7]for k in nk if k.endswith(': start')];windows=[];edited=0
        for g in groups:
            s,a,b,e=[nk[g+': '+k]for k in ['start','loop start','loop stop','stop']]
            if 'sleep2'not in g:windows.append((s-.04,e+.04));edited+=1
            elif re.fullmatch(r'requiembed(?:south|north)sleep2lowpillow(?:(?:up|down)\d+)?',g):windows.extend([(s-.04,a+.04),(b-.04,e+.04)]);edited+=1
        assert edited==970
        retained=0;rounding=0
        for n in new:
            for c in [0,1]:
                oc,nc=old[n][c][1],new[n][c][1];assert len(oc)==len(nc)
                times=np.array([r[0]for r in nc]);editable=np.zeros(len(times),dtype=bool)
                for lo,hi in windows:editable|=(times>=lo)&(times<=hi)
                for i,((ot,ov,_),(nt,nv,_))in enumerate(zip(oc,nc)):
                    assert ot==nt
                    if not editable[i]:
                        delta=np.abs(np.array(ov)-nv);delta=np.minimum(delta,np.abs(np.array(ov)+nv))if c==0 else delta;error=float(max(delta));assert error<1e-6,(rig,n,c,nt,error);rounding=max(rounding,error);retained+=1
        reverse=0
        for side in ['south','north']:
            for variant in ['', 'sleep2']:
                g='requiembed'+side+variant+'lowpillow';s,a,b,e=[nk[g+': '+k]for k in ['start','loop start','loop stop','stop']]
                for t in np.linspace(0,a-s,round((a-s)*30)+1):
                    for n in new:
                        x,y=na(n,1,s+t),na(n,1,e-t)
                        if x is not None:reverse=max(reverse,float(np.max(np.abs(np.array(x)-y))))
                        x,y=na(n,0,s+t),na(n,0,e-t)
                        if x is not None:assert abs(np.dot(x,y))>1-1e-4,(g,t,n,'reverse rotation')
        assert reverse<.05
        result.append(dict(rig=rig,editedGroups=edited,fullyRetainedGroups=582,preservedKnots=retained,maxRounding=rounding,reverseTranslationError=reverse))
    return result


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--assets',type=Path,required=True);p.add_argument('--before',type=Path,required=True);p.add_argument('--report',type=Path,required=True);a=p.parse_args()
    current=measure(a.assets);old=measure(a.before);entry=entry_support(a.assets);supine=rest_metrics(a.assets)
    report=dict(scope=__doc__,current=current,before=old,entrySupport=entry,supineRest=supine,preservation=preserved(a.before,a.assets));a.report.write_text(json.dumps(report,indent=2)+'\n')
    assert all(r['passed']for r in current),'Prone support/first-leg posture failed; see report'
    assert all(r['passed']for r in entry+supine),'Existing contact order/supine rest regression'
    assert any(not r['mount']['passed']for r in old)and any(r['rest']and not r['rest']['passed']for r in old),'Previous defects were not reproduced'
    print('PASS bounded prone support, first-leg posture, contact order, reverse and preserved supine/other motion')
