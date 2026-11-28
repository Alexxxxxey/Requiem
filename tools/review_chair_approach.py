"""Export an honest old/new chair approach followed by the same installed sit.

Offline native-KF study on original Robert. Does not capture the game or
replace its navigation/turn owner. Timing reads the central runtime config.
"""
import argparse,json,math,re
from pathlib import Path
import numpy as np
from build_bed_animation import cycle_periods,encode_sequence,turn,inverse,add
from build_bed_stride import directions,ray_time
from build_offhand_throw_animation import read_kf,tracks,animation_keys,boundary_value

ROOT=Path(__file__).resolve().parents[1]

def export(bank,chair,output,eased):
    parsed=read_kf(bank);ch=tracks(parsed);periods=cycle_periods(parsed);keys=animation_keys(parsed)
    seat=read_kf(chair);sc=tracks(seat);sp=cycle_periods(seat);sk=animation_keys(seat)
    ray=min(enumerate(directions()),key=lambda row:math.dist(row[1],(-1,0,0)))[0]
    group='requiemstridechairleft25';base=keys[group+': start']+2*ray
    sit='requiemchairleft35';sa,sb=sk[sit+': start'],sk[sit+': loop start']
    config=(ROOT/'scripts/Requiem/balance_config.lua').read_text()
    def value(n):return float(re.search(r'\b'+n+r'\s*=\s*([.\d]+)',config)[1])
    speed=value('finalStepSpeed');up=value('chairApproachStartSeconds');down=value('chairApproachStopSeconds')
    distance=44.;duration=distance/speed+(up+down)/2 if eased else distance/speed
    begin=.2;hold=.15;stop=begin+duration+hold+sb-sa+.3
    stamps=np.linspace(0,stop,math.ceil(stop*60)+1)
    def remaining(t):
        if not eased:return max(0,distance-speed*t)
        if t<up:
            u=t/up;travel=speed*up*(u**3-.5*u**4)
        elif t<duration-down:travel=speed*up/2+speed*(t-up)
        else:
            u=min(1,(t-duration+down)/down)
            travel=speed*up/2+speed*(duration-up-down)+speed*down*(u-u**3+.5*u**4)
        return max(0,distance-travel)
    rows={n:[[],[],[]]for n in ch}
    for t in stamps:
        if t<begin+duration+hold:
            channels,cycles=ch,periods;stamp=base+ray_time(remaining(max(0,min(duration,t-begin))));lift=35
        else:channels,cycles=sc,sp;stamp=sa+min(sb-sa,t-begin-duration-hold);lift=35
        pose={}
        for n in rows:
            time=stamp%cycles[n]if n in cycles else stamp
            pose[n]=[boundary_value(channels[n][ci],time,None)for ci in [0,1]]
        q,p=pose['Bip01'];world=add(turn(q,pose['Bip01 Pelvis'][1]),add(p,(0,0,lift)))
        pose['Bip01'][1]=(0,0,0);pose['Bip01 Pelvis'][1]=turn(inverse(q),world)
        for n,(q,p)in pose.items():
            if q is not None:rows[n][0].append((float(t),q,()))
            if p is not None:rows[n][1].append((float(t),p,()))
    g='requiemapproachstudy';output.write_bytes(encode_sequence(rows,[(0,g+': start'),(float(stop),g+': stop')]))
    return dict(approach_seconds=duration,study_seconds=float(stop),ray=ray,starting_distance=distance,
                speed=speed,start_seconds=up if eased else 0,stop_seconds=down if eased else 0,
                scope='Last alignment only, then identical installed V3 left35 entry; not native game footage')

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--before',type=Path,required=True);p.add_argument('--after',type=Path,required=True);p.add_argument('--chair',type=Path,default=ROOT/'Animations/xbase_anim/requiem_chair.kf');p.add_argument('--output',type=Path,required=True);a=p.parse_args();a.output.mkdir(parents=True,exist_ok=True)
    results={n:export(path.read_bytes(),a.chair.read_bytes(),a.output/(n+'.kf'),n=='after')for n,path in [('before',a.before),('after',a.after)]}
    (a.output/'timing.json').write_text(json.dumps(results,indent=2)+'\n')
    (a.output/'scene.json').write_text(json.dumps({'note':'Offline comparison of final approach; identical V3 sit afterwards. No navigation or in-game contacts certified.'})+'\n')
    print(json.dumps(results,indent=2))
