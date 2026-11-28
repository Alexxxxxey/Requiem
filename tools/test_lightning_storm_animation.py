"""Independent shipped-KF outcomes for Lightning Storm's gather/backswing.

This checks skeletal motion, not arbitrary body meshes or native appearance.
"""
from pathlib import Path
import math
from build_bed_animation import read_kf,tracks,animation_keys,boundary_value,add,sub,mul,turn,dot
from build_casting_animation import RIGS,length,unit

def hand(bones,side,time):
    p,q=(0,0,0),(1,0,0,0)
    for part in ('Clavicle','UpperArm','Forearm','Hand'):
        rotation,position,_=bones['Bip01 '+side+' '+part]
        p=add(p,turn(q,boundary_value(position,time,None)))
        q=mul(q,boundary_value(rotation,time,None))
    return p,q

root=Path(__file__).resolve().parents[1]/'Animations'
largest=0
for rig in RIGS:
    bones=tracks(read_kf((root/rig/'requiem_casting.kf').read_bytes()))
    keys=animation_keys(read_kf((root/rig/'requiem_casting.kf').read_bytes()))
    group='requiemcastritualchannelboth'
    start=keys[group+': start'];ready=keys[group+': ready'];release=keys[group+': release']
    aimed=keys['requiemcastaimedchannelboth: ready']
    for side in ('L','R'):
        gathered=hand(bones,side,start+.45)[0]
        back=hand(bones,side,start+.65)[0]
        final,q=hand(bones,side,ready)
        assert gathered[1]-back[1]>3,(rig,side,'missing post-gather backswing',gathered,back)
        assert 3<length(sub(back,gathered))<9,(rig,side,'missing/excessive backswing')
        assert final[1]-back[1]>8,(rig,side,'missing forward cast stroke')
        assert length(sub(final,hand(bones,side,aimed)[0]))<.001,(rig,side,'different final aimed-channel palm')
        assert abs(dot(q,hand(bones,side,aimed)[1]))>.99999
        assert length(sub(final,hand(bones,side,release)[0]))<.001,(rig,side,'release changed the working pose')
    lateral=unit(sub(hand(bones,'R',start)[0],hand(bones,'L',start)[0]))
    for i in range(66):
        time=start+i*1.08/65
        left=hand(bones,'L',time)[0];right=hand(bones,'R',time)[0]
        assert dot(sub(right,left),lateral)>8,(rig,'crossed wrists',time-start)
    for name,(rotation,_,_) in bones.items():
        if not any(' '+side+' 'in name for side in ('L','R')):continue
        points=[unit(boundary_value(rotation,start+i*.92/120,None))for i in range(121)]
        steps=[math.degrees(2*math.acos(min(1,abs(dot(a,b)))))for a,b in zip(points,points[1:])]
        largest=max(largest,max(steps))
        assert max(steps)<12,(rig,name,'abrupt preparation rotation',max(steps))
print(f'PASS Lightning Storm: five rigs, post-gather backswing/forward stroke, empowered-channel final palms, stable release, separated wrists; maximum 120-step rotation {largest:.3f} degrees')
