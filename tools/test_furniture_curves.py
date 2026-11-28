"""Check shipped contact choreography, joint continuity and coarse self clearance.
These bone checks supplement native unclothed visual review; they do not certify
skin/outfit meshes or collisions with every placed furniture replacement.
"""
import argparse,json,math
from pathlib import Path
from build_bed_animation import read_kf,animation_keys,tracks,cycle_periods
from audit_furniture_placements import skeleton,BONES
ROOT=Path(__file__).resolve().parents[1]
def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def add(a,b,k):return tuple(x+k*y for x,y in zip(a,b))
def clamp(x):return min(1,max(0,x))
def separation(a,b,c,d):
    u,v,w=sub(b,a),sub(d,c),sub(a,c)
    aa,bb,cc,dd,ee=dot(u,u),dot(u,v),dot(v,v),dot(u,w),dot(v,w)
    det=aa*cc-bb*bb
    s=clamp((bb*ee-cc*dd)/det) if det>1e-10 else 0
    t=clamp((bb*s+ee)/cc) if cc else 0
    s=clamp((bb*t-dd)/aa) if aa else 0
    t=clamp((bb*s+ee)/cc) if cc else 0
    return math.dist(add(a,u,s),add(c,v,t))
def audit(animation_root=None, seats_only=False):
    report=[]
    animation_root=animation_root or ROOT/'Animations'
    heights=range(20,81,5) if seats_only else (35,)
    banks={'requiem_chair.kf':tuple(f'requiemchair{side}{h}' for h in heights for side in ('','left','right'))+('requiemchair65up15',),
           'requiem_cushion.kf':tuple('requiemcushion'+str(tier)for tier in range(0,41,5))+('requiemcushion15down20','requiemcushion30up20')}
    if not seats_only:
        banks['requiem_bed.kf']=tuple('requiem'+kind+side for kind in ('bed','ground','hammock','high','climb','highbed','climbbed')for side in ('south','north'))
    for rig in ('xbase_anim','xbase_animkna'):
        for file,groups in banks.items():
            blocks=read_kf((animation_root/rig/file).read_bytes());keys=animation_keys(blocks);bones=tracks(blocks);cycles=cycle_periods(blocks);cache={}
            for group in groups:
                start,loop,end_loop,stop=(keys[group+': '+k] for k in ('start','loop start','loop stop','stop'))
                get=lambda t:skeleton(bones,t,cache,cycles)
                first,last=get(start),get(stop)
                assert max(math.dist(first[i],last[i])for i in (0,2,5,8,11,14))<.02,(rig,group,'unmatched stand endpoint')
                assert max(math.dist(a,b)for a,b in zip(get(loop),get(end_loop)))<.02,(rig,group,'loop seam')
                previous,velocity=None,None;max_delta=max_dv=0;minimum={'forearms':1e9,'calves':1e9,'leftArmRightLeg':1e9,'rightArmLeftLeg':1e9}
                for frame in range(math.floor((stop-start)*60)+1):
                    p=get(start+frame/60)
                    for name,idx in (('forearms',(4,5,7,8)),('calves',(10,11,13,14)),('leftArmRightLeg',(4,5,12,13)),('rightArmLeftLeg',(7,8,9,10))):
                        minimum[name]=min(minimum[name],separation(*(p[i]for i in idx)))
                    if previous:
                        delta=[sub(b,a)for a,b in zip(previous,p)]
                        max_delta=max(max_delta,max(math.sqrt(dot(d,d))for d in delta))
                        if velocity:max_dv=max(max_dv,max(math.dist(a,b)for a,b in zip(velocity,delta)))
                        velocity=delta
                    previous=p
                assert max_delta<7,(rig,group,'bone jump',max_delta)
                assert max_dv<3,(rig,group,'velocity discontinuity',max_dv)
                # Eight units between calf centre-lines leaves room for both
                # lower legs. The old swapped ankle targets fail this by
                # bringing the segments through one another during the roll.
                assert minimum['calves']>=8,(rig,group,'crossing lower legs',minimum['calves'])
                assert minimum['forearms']>=12,(rig,group,'crossing forearms',minimum['forearms'])
                assert min(minimum['leftArmRightLeg'],minimum['rightArmLeftLeg'])>=8,(rig,group,'arm through opposite thigh',minimum)
                report.append(dict(rig=rig,group=group,maxBoneStep60Hz=max_delta,maxVelocityChange60Hz=max_dv,minBoneSeparation=minimum))
    return report
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--report',type=Path);p.add_argument('--root',type=Path)
    p.add_argument('--seats-only',action='store_true',help='Check every frontal and lateral chair height and all cushion heights on both rigs')
    args=p.parse_args()
    rows=audit(args.root,args.seats_only)
    if args.report:args.report.write_text(json.dumps(rows,indent=2)+'\n')
    print('PASS',len(rows),'profiles: continuous joints and matched stand/loop endpoints; self-clearance metrics recorded')
