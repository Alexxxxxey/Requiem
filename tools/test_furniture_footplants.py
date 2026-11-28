"""Shipped KF feet must stay on their plants while the body crosses the gap.

This catches the old pelvis glide despite continuous body motion and matching
endpoints. The optional asset root admits a pre-change negative control.
"""
import argparse,json,math
from pathlib import Path
from build_bed_animation import read_kf,animation_keys,tracks,cycle_periods
from build_bed_stride import directions
from audit_furniture_placements import skeleton

def audit(root,family='floor'):
    report=[];rays=list(directions())
    chosen=[(i,d)for i,d in enumerate(rays)if abs(d[2])<1e-6 and any(abs(d[0]-x)<.001 for x in (-1,0,1,math.sqrt(.5),-math.sqrt(.5)))]
    for rig in ('xbase_anim','xbase_animkna'):
        blocks=read_kf((root/rig/('requiem_stride_'+family+'.kf')).read_bytes())
        keys,bones,cycles=animation_keys(blocks),tracks(blocks),cycle_periods(blocks);cache={}
        for ray,direction in chosen:
            end=keys[f'requiemstride{family}0: e{ray:03d}']
            def pose(remaining):
                time=2-remaining/64 if remaining<=64 else 1-(remaining-64)/448*(1-1/64)
                return skeleton(bones,end-2+time,cache,cycles)
            lead=11 if direction[0]>=0 else 14
            trail=14 if lead==11 else 11
            maximum=0
            # Lead already landed while the following foot advances; then
            # the opposite plant. Repeat a full step further back as well.
            profile=json.loads((Path(__file__).parent/'animation_assets/furniture_study/chair_approach_v1.json').read_text())
            length=profile['stepLength']if rig in profile['rigs']and family in profile['families']else 48
            factor=length/48
            for foot,interval in ((lead,(24,12)),(trail,(46,30)),(lead,(72,60)),(trail,(94,78))):
                interval=tuple(r*factor for r in interval)
                first,last=(pose(r)[foot]for r in interval)
                drift=math.dist(first,last);maximum=max(maximum,drift)
                assert drift<.6,(rig,ray,interval,'support foot sliding',drift)
            floor=[pose(0)[i][2]for i in (11,14)];min_clearance=999;min_width=999
            for frame in range(241):
                p=pose(frame/2)
                for i,index in enumerate((11,14)):
                    clearance=p[index][2]-floor[i];min_clearance=min(min_clearance,clearance)
                    assert clearance>-.6,(rig,ray,'foot through floor',frame,clearance)
                width=p[14][0]-p[11][0];min_width=min(min_width,width)
                assert width>9,(rig,ray,'feet cross during lateral shuffle',frame,width)
            report.append(dict(rig=rig,ray=ray,direction=direction,maxSupportDrift=maximum,
                               minFootClearance=min_clearance,minAnatomicalWidth=min_width))
    return report

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--assets',type=Path,default=Path(__file__).resolve().parents[1]/'Animations')
    p.add_argument('--family',default='floor',choices=['floor','chairfront','chairleft','chairright'])
    p.add_argument('--report',type=Path);a=p.parse_args();rows=audit(a.assets,a.family)
    if a.report:a.report.write_text(json.dumps(rows,indent=2)+'\n')
    print('PASS',len(rows),'ordinary/beast directional foot plants, floor clearance and noncrossing feet; max drift',max(r['maxSupportDrift']for r in rows))
