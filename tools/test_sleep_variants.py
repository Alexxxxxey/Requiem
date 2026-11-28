"""Verify both sleep choices, common origins/support tiers and retained hammocks."""
import argparse,json,math,re
from bisect import bisect_left
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
from build_bed_animation import cycle_periods
from build_offhand_throw_animation import read_kf,tracks,animation_keys,boundary_value
ROOT=Path(__file__).resolve().parents[1]

def sampler(raw):
    parsed=read_kf(raw);ch=tracks(parsed);periods=cycle_periods(parsed);cache={id(c):[r[0]for r in c[1]]for cs in ch.values()for c in cs}
    def at(n,c,t):
        if n in periods:t%=periods[n]
        channel=ch[n][c];i=bisect_left(cache[id(channel)],t);rows=channel[1][max(0,i-1):i+1]or channel[1][-1:]
        return boundary_value((channel[0],rows),t,None)
    return ch,animation_keys(parsed),at

def same_rotation(v,w):
    return abs(np.dot(v,w)/(np.linalg.norm(v)*np.linalg.norm(w)))>1-2e-6

def check_supine_settle(ch,keys,at,cfg,rig,profiles):
    """Sample the installed curves from heel contact through the first resting pose."""
    from bake_furniture_contacts import rig_fk
    bones=json.loads((ROOT/cfg['rigReferenceDirectory']/(rig+'.json')).read_text())['bones']
    fk=rig_fk(bones)
    source=next(s for s in cfg['sources'] if s['suffix']=='sleep2')
    for profile in profiles:
        contact,rest=source['heelSettleSeconds'][profile['name']]
        for side in ('north','south'):
            group='requiembed'+side+source['suffix']+profile['suffix']
            start=keys[group+': start']
            assert abs(keys[group+': loop start']-start-rest)<.002,group
            flex=[]
            for t in np.linspace(contact,rest,round((rest-contact)*60)+1):
                world=fk({n:[at(n,c,start+t) for c in (0,1)] for n in ch})
                knees=[]
                for leg in ('L','R'):
                    hip,knee,heel=[world['Bip01 '+leg+' '+part][:3,3] for part in ('Thigh','Calf','Foot')]
                    a,b=knee-hip,heel-knee
                    knees.append(np.rad2deg(np.arccos(np.clip(a@b/(np.linalg.norm(a)*np.linalg.norm(b)),-1,1))))
                flex.append(knees)
            flex=np.asarray(flex)
            assert np.max(flex-np.minimum.accumulate(flex,axis=0))<.5,(rig,group,'knees lifted again')
            assert flex[-1].max()<7,(rig,group,'knees still raised at rest')

def audit(before,assets,bank='requiem_bed.kf'):
    result=[]
    for rig in ['xbase_anim','xbase_animkna']:
        prior=before/(rig+'.kf');prior=prior if prior.exists()else before/rig/'requiem_bed.kf'
        old,ok,oa=sampler(prior.read_bytes());new,nk,na=sampler((assets/rig/bank).read_bytes())
        cfg=json.loads((ROOT/'tools/animation_assets/furniture_study/sleep_variants_v1.json').read_text())
        profiles=[p for p in cfg['supportProfiles']if p.get('bank','requiem_bed.kf')==bank]
        check_supine_settle(new,nk,na,cfg,rig,profiles)
        expected=(198 if bank=='requiem_bed.kf'else 0)+len(cfg['families'])*2*len(cfg['sources'])*sum(97 if 'pillow'in p['suffix'] else 33 for p in profiles)
        groups=[k[:-7]for k in nk if k.endswith(': start')];assert len(groups)==expected
        if bank=='requiem_bed.kf':assert set(ok)<=set(nk),'prior group names/markers lost'
        else:assert not set(ok)&set(nk),'extension must not override an existing group'
        for cs in new.values():
            for c,channel in enumerate(cs[:2]):
                for t,v,_ in channel[1]:
                    assert np.isfinite(v).all()
                    if c==0:assert abs(np.linalg.norm(v)-1)<2e-6
        assert all(np.linalg.norm(v)<1e-7 for _,v,_ in new['Bip01'][1][1])
        hammocks=seams=origins=0
        for group in groups:
            base=group.replace('sleep2','')
            for profile in sorted(cfg['supportProfiles'],key=lambda p:len(p['suffix']),reverse=True):
                if profile['suffix']:base=base.replace(profile['suffix'],'')
            for marker in ['start','stop']:
                # Fine canopy tiers share the original neutral stance with
                # only the measured vertical offset changed.
                match=re.search(r'(up|down)(\d+)$',base);offset=(1 if match and match[1]=='up'else -1)*int(match[2])if match else 0
                reference_base=base
                if base+': '+marker not in ok:reference_base=base[:match.start()]
                for n in new:
                    for c in [0,1]:
                        v,w=na(n,c,nk[group+': '+marker]),oa(n,c,ok[reference_base+': '+marker])
                        if reference_base!=base and n=='Bip01 Pelvis'and c==1:
                            q=oa('Bip01',0,ok[reference_base+': '+marker]);rotation=Rotation.from_quat(np.array(q)[[1,2,3,0]]).as_matrix();w=np.array(w)+rotation.T@np.array([0,0,offset])
                        if v is None or w is None:continue
                        assert same_rotation(v,w) if c==0 else np.allclose(v,w,atol=.008),(rig,group,marker,n,c)
                origins+=1
            for n in new:
                for c in [0,1]:
                    v,w=na(n,c,nk[group+': loop start']),na(n,c,nk[group+': loop stop'])
                    if v is None:continue
                    assert same_rotation(v,w) if c==0 else np.allclose(v,w,atol=.008),(rig,group,'loop seam',n,c)
            seams+=1
            if any(group.startswith('requiem'+kind+side)for kind in ['hammock','high','climb']for side in ['north','south']):
                assert 'sleep2'not in group
                a,b=ok[group+': start'],ok[group+': stop'];x,y=nk[group+': start'],nk[group+': stop']
                for phase in [0,.15,.4,.6,.85,1]:
                    for n in new:
                        for c in [0,1]:
                            v,w=na(n,c,x+(y-x)*phase),oa(n,c,a+(b-a)*phase)
                            if v is None or w is None:continue
                            assert same_rotation(v,w) if c==0 else np.allclose(v,w,atol=.008),(rig,group,'hammock changed',n,c)
                hammocks+=1
        result.append(dict(rig=rig,groups=len(groups),matching_stand_endpoints=origins,closed_sleep_loops=seams,retained_hammock_groups=hammocks,finite_normalized=True,root_zero=True))
        print(result[-1],flush=True)
    return result
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--before',type=Path,required=True);p.add_argument('--assets',type=Path,default=ROOT/'Animations');p.add_argument('--bank',default='requiem_bed.kf');p.add_argument('--report',type=Path,required=True);a=p.parse_args();rows=audit(a.before,a.assets,a.bank);a.report.write_text(json.dumps(rows,indent=2)+'\n')
