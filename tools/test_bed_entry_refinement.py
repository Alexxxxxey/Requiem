"""Bounded regression for ordinary pillow-bed entry, using packed KF and Robert skin.

Check contact overlap between the bracing palm and the last floor foot, retained
rest/unrelated tracks, the accepted late roll, and reverse rise. This establishes
geometric support in the fixture, not forces, acting or every outfit/placement.
"""
import argparse,json,re
from pathlib import Path
import numpy as np
from bed_sleep_study import ContactSkin,skin_patch,ease
from bake_furniture_contacts import rig_fk
from test_sleep_variants import sampler
ROOT=Path(__file__).resolve().parents[1]
BANK='requiem_bed_lowpillow.kf'


def preserved(before,assets):
    result=[]
    for rig in ['xbase_anim','xbase_animkna']:
        old,ok,oa=sampler((before/rig/BANK).read_bytes());new,nk,na=sampler((assets/rig/BANK).read_bytes())
        assert ok==nk,'Group clocks changed'
        groups=[k[:-7]for k in nk if k.endswith(': start')]
        affected=[g for g in groups if re.fullmatch(r'requiembed(north|south)(?:sleep2)?lowpillow(?:(?:up|down)\d+)?',g)]
        assert len(affected)==388
        windows=[]
        for g in affected:
            s,a,b,e=[nk[g+': '+k]for k in ['start','loop start','loop stop','stop']]
            windows.extend([(s,a+.04),(b-.04,e)])
        retained=0;rounding=0
        for n in new:
            for c in [0,1]:
                oc,nc=old[n][c][1],new[n][c][1];assert len(oc)==len(nc)
                times=np.array([r[0]for r in nc]);editable=np.zeros(len(times),dtype=bool)
                for lo,hi in windows:editable|=(times>=lo)&(times<=hi)
                for i,((ot,ov,_),(nt,nv,_))in enumerate(zip(oc,nc)):
                    assert ot==nt
                    if not editable[i]:
                        delta=np.abs(np.array(ov)-nv)
                        if c==0:delta=np.minimum(delta,np.abs(np.array(ov)+nv))
                        rounding=max(rounding,float(max(delta)));assert max(delta)<1e-6,(rig,n,nt,'unrelated knot')
                        retained+=1
        reverse=0;roll=0
        for g in ['requiembed'+s+v+'lowpillow'for s in ['north','south']for v in ['','sleep2']]:
            s,a,b,e=[nk[g+': '+k]for k in ['start','loop start','loop stop','stop']]
            for t in np.linspace(0,a-s,round((a-s)*30)+1):
                for n in new:
                    x,y=na(n,1,s+t),na(n,1,e-t)
                    if x is not None:reverse=max(reverse,float(np.max(np.abs(np.array(x)-y))))
                    x,y=na(n,0,s+t),na(n,0,e-t)
                    if x is not None:assert abs(np.dot(x,y))>1-1e-4,(g,t,n,'reverse rotation')
            if a-s>3.1:
                for t in np.linspace(3.1,a-s,round((a-s-3.1)*30)+1):
                    for n in new:
                        x,y=oa(n,1,s+t),na(n,1,s+t)
                        if x is not None:roll=max(roll,float(np.max(np.abs(np.array(x)-y))))
                        x,y=oa(n,0,s+t),na(n,0,s+t)
                        if x is not None:assert abs(np.dot(x,y))>1-1e-5,(g,t,n,'late transition changed')
        assert reverse<.05 and roll<.05,(rig,reverse,roll)
        result.append(dict(rig=rig,editedGroups=len(affected),retainedOtherGroups=len(groups)-len(affected),preservedKnots=retained,maxRounding=rounding,reverseError=reverse,lateRollError=roll))
    return result


def support(assets):
    ch,keys,at=sampler((assets/'xbase_anim'/BANK).read_bytes());rows=[]
    for sex,path in [('female','docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json'),('male','docs/assets/run_baseline_robert_20261119/male_body.json')]:
        body=json.loads((ROOT/path).read_text());rig=body['bones'];fk=rig_fk(rig);bind={n:np.array(b['world'])for n,b in rig.items()}
        for side in ['south','north']:
            label='left'if side=='south'else'right';negative=side=='south'
            palm=ContactSkin([m for m in body['meshes']if label in m['name'].lower()and'hand'in m['name'].lower()],bind)
            foot=ContactSkin([skin_patch(m,(np.array(m['vertices'])[:,0]<0)==negative)for m in body['meshes']if'Foot'in m['name']],bind)
            for variant in ['','sleep2']:
                g='requiembed'+side+variant+'lowpillow';start=keys[g+': start']
                def world(t):return fk({n:[at(n,c,start+t)for c in [0,1]]for n in ch})
                floor=float(foot(world(0))[:,2].min());contacts=[];floor_gaps=[]
                for t in np.arange(1.5,2.6,1/60):
                    w=world(t);p=palm(w);inside=(abs(p[:,0])<61)&(abs(p[:,1])<35)
                    palm_gap=float(p[inside,2].min()+1)if inside.any()else 1000
                    floor_gap=float(foot(w)[:,2].min()-floor)
                    # The existing bank lowers its presentation by one unit
                    # during 1.7–2.3s; separate that offset from sole drift.
                    planted_gap=floor_gap+float(ease((t-1.7)/.6))
                    if -.2<palm_gap<2 and abs(planted_gap)<.5 and -1.2<floor_gap<.5:
                        contacts.append(float(t));floor_gaps.append(floor_gap)
                longest=run=0;previous=-1
                for t in contacts:
                    run=run+1 if t-previous<.025 else 1;longest=max(longest,run);previous=t
                rows.append(dict(sex=sex,group=g,overlapSeconds=longest/60,contactTimes=contacts,packedFloorGap=[min(floor_gaps),max(floor_gaps)]if floor_gaps else[],passed=longest>=6))
    return rows


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--assets',type=Path,required=True);p.add_argument('--before',type=Path,required=True);p.add_argument('--report',type=Path,required=True);a=p.parse_args()
    rows=support(a.assets);negative=support(a.before);report=dict(scope=__doc__,preservation=preserved(a.before,a.assets),support=rows,before=negative)
    a.report.write_text(json.dumps(report,indent=2)+'\n')
    assert all(r['passed']for r in rows),'Missing palm/floor-foot support overlap; see report'
    assert any(not r['passed']for r in negative),'Previous motion did not fail the contact-order check'
    print('PASS ordinary entry: support overlap, reverse rise, late roll and unrelated/rest tracks')
