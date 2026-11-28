"""Regression for the ordinary lowpillow roll on unchanged Robert geometry.

Actual packed KF, both sexes/sides, 60 Hz bearing/twist and 30 Hz triangle
crossings. The rejected bank must reproduce the thigh and bearing defects.
This does not certify acting, clothing, replacement bodies or every placed bed.
"""
import argparse,json,re
from pathlib import Path
import numpy as np
from audit_sleep_roll import audit,audit_contacts
from test_sleep_variants import sampler
ROOT=Path(__file__).resolve().parents[1]
BANK='requiem_bed_lowpillow.kf'


def motion_failures(report,contacts):
    failures=[];metrics=[]
    for case in report['cases']:
        rows=case['frames'];bearing=[r for r in rows if r['time']>=4.0]
        twist=max(abs(v)for r in rows for v in r['thighTwist'].values())
        winding=max(float(np.ptp(np.unwrap(np.radians([r['thighTwist'][s]for r in rows])))*180/np.pi)for s in ['L','R'])
        hip=[r['gaps']['Groin']for r in bearing];chest=[r['gaps']['Chest']for r in bearing]
        minimum=min(v for r in rows for v in r['gaps'].values())
        rate=max(v for r in rows for n,v in r['jointAngularSpeed'].items()if any(k in n for k in ['Forearm','Calf','Head','UpperArm','Thigh']))
        sign=-1 if 'north'in case['group']else 1
        hand_ahead=lambda r,s:sign*(r['joints']['Bip01 '+s+' Hand'][0]-r['joints']['Bip01 Spine2'][0])
        # Observable requested timing: while still supine, hands remain on
        # the abdomen side of Chest; they reach toward Head during the turn.
        before=[hand_ahead(r,s)for r in rows if 3.9<=r['time']<=4.01 for s in ['L','R']]
        during=[hand_ahead(r,s)for r in rows if 5.3<=r['time']<=5.5 for s in ['L','R']]
        row=dict(sex=case['sex'],group=case['group'],maxThighTwist=twist,unwrappedTwistSpan=winding,hipGap=[min(hip),max(hip)],chestGap=[min(chest),max(chest)],minimumPatchGap=minimum,peakLimbAngularSpeed=rate,preRollHandsAheadOfChest=min(before),lateRollHandsAheadOfChest=max(during))
        metrics.append(row)
        if twist>=100 or winding>=120:failures.append('thigh axial turn: '+case['group'])
        if min(hip)<-.1 or max(hip)>3 or min(chest)<-.1 or max(chest)>3:failures.append('hip/chest bearing: '+case['group'])
        if minimum<-.1:failures.append('bedding penetration: '+case['group'])
        if rate>900:failures.append('limb angular discontinuity: '+case['group'])
        if min(before)<0 or max(during)>0:failures.append('arms raised before roll / missing during roll: '+case['group'])
    for row in contacts:
        if row['intersections']:failures.append('surface crossing: '+row['sex']+' / '+str(row['pair']))
    return failures,metrics


def preservation(before,assets):
    result=[]
    for rig in ['xbase_anim','xbase_animkna']:
        old,ok,oa=sampler((before/rig/BANK).read_bytes());new,nk,na=sampler((assets/rig/BANK).read_bytes())
        assert ok==nk,'Group timing changed'
        groups=[k[:-7]for k in nk if k.endswith(': start')]
        affected=[g for g in groups if re.fullmatch(r'requiembed(north|south)lowpillow(?:(?:up|down)\d+)?',g)]
        assert len(affected)==194
        # Preserve both breathing choices and every other family. Entry/rise
        # cue holds belong to the edited transition; float32 clocks can put
        # their boundary on either side of the marker at high bank times.
        windows=[]
        for group in affected:
            s,a,b,e=[nk[group+': '+m]for m in ['start','loop start','loop stop','stop']]
            windows.extend([(s,a+.04),(b-.04,e)])
        knots=0;rounding=0
        for name in new:
            for c in [0,1]:
                oc,nc=old[name][c][1],new[name][c][1]
                assert len(oc)==len(nc),(rig,name,'knot count')
                times=np.array([row[0]for row in nc]);editable=np.zeros(len(times),dtype=bool)
                for lo,hi in windows:editable|=(times>=lo)&(times<=hi)
                for i,((ot,ov,_),(nt,nv,_))in enumerate(zip(oc,nc)):
                    assert ot==nt,(rig,name,'clock')
                    if not editable[i]:
                        delta=np.abs(np.array(ov)-nv)
                        if c==0:delta=np.minimum(delta,np.abs(np.array(ov)+nv))
                        rounding=max(rounding,float(max(delta)))
                        assert max(delta)<1e-6,(rig,name,c,nt,'unrelated knot changed')
                        knots+=1
        reverse_error=0
        for group in ['requiembedsouthlowpillow','requiembednorthlowpillow']:
            s,a,b,e=[nk[group+': '+m]for m in ['start','loop start','loop stop','stop']]
            for t in np.linspace(3.2,6.4,97):
                for name in new:
                    x,y=na(name,1,s+t),na(name,1,e-t)
                    if x is not None:reverse_error=max(reverse_error,float(np.max(np.abs(np.array(x)-y))))
                    x,y=na(name,0,s+t),na(name,0,e-t)
                    if x is not None:assert abs(np.dot(x,y))>1-1e-4,(rig,group,t,name,'reverse rotation')
        assert reverse_error<.05,(rig,reverse_error)
        result.append(dict(rig=rig,changedRollGroups=len(affected),retainedOtherGroups=len(groups)-len(affected),preservedKnots=knots,maxUneditedComponentRounding=rounding,reverseTranslationError=reverse_error))
    return result


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--before',type=Path,help='Optional pre-edit snapshot for scope/reverse checks');p.add_argument('--rejected-assets',type=Path,help='Optional known-bad bank to check negative controls');p.add_argument('--assets',type=Path,default=ROOT/'Animations');p.add_argument('--output',type=Path,required=True);a=p.parse_args()
    a.output.mkdir(parents=True,exist_ok=True)
    retained=preservation(a.before,a.assets)if a.before else [];rejected=[]
    for label,assets in [('candidate',a.assets)]+([('rejected',a.rejected_assets)]if a.rejected_assets else []):
        out=a.output/label;audit(assets,out);contacts=audit_contacts(out)
        failures,metrics=motion_failures(json.loads((out/'audit.json').read_text()),contacts)
        if label=='candidate':
            assert not failures,failures
            accepted=metrics
        else:
            assert any('thigh axial'in f for f in failures),failures
            assert any('bearing'in f for f in failures),failures
            rejected=failures
    report=dict(scope=__doc__,status='TESTED bounded offline',preservation=retained,metrics=accepted,rejectedFailures=rejected)
    (a.output/'receipt.json').write_text(json.dumps(report,indent=2)+'\n')
    print('PASS ordinary lowpillow roll; both Robert bodies/sides, reverse, unedited knots and rejected controls',flush=True)
