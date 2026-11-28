"""Check continuous travel and the splice into the shipped lie-down on both rigs."""
import math
import argparse,json
from pathlib import Path

from build_bed_animation import add, animation_keys, boundary_value, read_kf, tracks, turn

repo=Path(__file__).resolve().parents[1]
parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--assets',type=Path,default=repo/'Animations');args=parser.parse_args();root=args.assets
profile=json.loads((repo/'tools/animation_assets/furniture_study/chair_approach_v1.json').read_text())
for rig in ('xbase_anim','xbase_animkna'):
    bed = read_kf((root/rig/'requiem_bed.kf').read_bytes())
    bed_keys, bed_bones = animation_keys(bed), tracks(bed)
    for family in ('bed','ground','high','climb','floor','chairfront','chairleft','chairright'):
        blocks = read_kf((root/rig/('requiem_stride_'+family+'.kf')).read_bytes())
        keys, bones = animation_keys(blocks), tracks(blocks)
        root_q = bones['Bip01'][0][1][0][1]
        if family=='floor':
            from build_bed_stride import hip_motion, ray_time
            lead = read_kf((root/rig/'requiem_bed_lead.kf').read_bytes())
            lead_keys, lead_bones = animation_keys(lead), tracks(lead)
            for ray in (0,102,220):
                end = keys[f'requiemstridefloor0: e{ray:03d}']
                assert lead_keys[f'requiembedlead: e{ray:03d}']==end
                for distance in (0,2,4,8,22,40,62):
                    t = end-2+ray_time(distance)
                    pelvis = turn(root_q,boundary_value(lead_bones['Bip01 Pelvis'][1],t,None))
                    assert math.dist(pelvis,(0,0,76-hip_motion(None,distance)[2]))<.03,(rig,ray,distance,pelvis)
                    for side in ('L','R'):
                        for part in ('Thigh','Calf','Foot'):
                            bone=f'Bip01 {side} {part}'
                            assert boundary_value(lead_bones[bone][0],t,None)==boundary_value(bones[bone][0],t,None)
            print('PASS:',rig,'floor lead carries the stride phase while physics owns horizontal travel')
        pelvis = bones['Bip01 Pelvis'][1]
        period = keys['requiemstride'+family+'0: stop']
        count = int(period/2)
        for tier in ((0,) if family=='floor' else (0,16,44) if family.startswith('chair') else (0,16,32)):
            group = 'requiemstride'+family+str(tier)
            if family=='floor':
                goal = (0,0,76)
            elif family.startswith('chair'):
                direction=family.removeprefix('chair');seat,correction=((80,-80),(35,-45),(20,80))[((0,16,44).index(tier))]
                name='requiemchair'+('' if direction=='front' else direction)+str(seat)+(('up' if correction>0 else 'down')+str(abs(correction)) if correction else '')
                chair=read_kf((root/rig/'requiem_chair.kf').read_bytes());cb=tracks(chair);ck=animation_keys(chair)
                goal=turn(root_q,boundary_value(cb['Bip01 Pelvis'][1],ck[name+': start'],None))
            else:
                offset = ('down80','','up80')[tier//16]
                entry = bed_keys['requiem'+family+'south'+offset+': start']
                goal = turn(root_q,boundary_value(bed_bones['Bip01 Pelvis'][1],entry,None))
            # Includes both poles, a diagonal and a level approach, with and
            # without crossing the cyclic pelvis track's time origin.
            for ray in (0,count//3,count//2,count-1):
                end = keys[group+': e%03d'%ray]
                def position(t):
                    z = boundary_value(bones['Bip01'][1],t,None)
                    return add(z,turn(root_q,boundary_value(pelvis,t%period,None)))
                assert math.dist(position(end),goal)<.01, (rig,group,ray)
                previous = None
                for frame in range(25):
                    pos = position(end-.6+frame/60)
                    if previous:
                        # Settling the weight onto the last planted feet may
                        # change pelvis height. Horizontal travel stays uniform.
                        from build_bed_stride import directions
                        direction=list(directions())[ray]
                        horizontal=math.hypot(pos[0]-previous[0],pos[1]-previous[1])
                        expected=math.hypot(direction[0],direction[1])*64/60
                        if rig in profile['rigs']and family in profile['families']and math.hypot(*direction[:2])>1e-6:
                            axial=sum((pos[i]-previous[i])*direction[i]for i in (0,1))/math.hypot(*direction[:2])
                            assert abs(abs(axial)-expected)<.005,(rig,group,ray,frame,'axial travel')
                        else:assert abs(horizontal-expected)<.005,(rig,group,ray,frame)
                        assert math.dist(pos,previous)<3,(rig,group,ray,frame,'pelvis discontinuity')
                    previous = pos
        print('PASS:',rig,family,'continuous frame distances and matched endpoint')
