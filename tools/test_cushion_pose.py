"""Measure floor-cushion foot support in shipped KF playback, on both rigs.

Continuity alone permitted the old airborne, sliding rise. Require meaningful
stationary floor contacts before the final standing key; sample actual FK,
including controller cycles and IK reach, rather than authored target values.
Native body/skin observation is still a separate check.
"""
from bisect import bisect_left
import argparse
import json
import math
from pathlib import Path

from audit_furniture_placements import skeleton
from test_furniture_curves import separation
from build_bed_animation import (aim, animation_keys, boundary_value, cycle_periods, dot,
                                 inverse, read_kf, scale, sub, tracks, turn, unit)

ROOT=Path(__file__).resolve().parents[1]


def planted_span(samples,index,side,floor):
    anchor=None;start=longest=0
    for time,pose in samples:
        p=pose[index]
        grounded=abs(p[2]-floor)<=1.25 and side*p[0]>=2 and p[1]>=8
        if not grounded:anchor=None;continue
        if anchor is None or math.dist(p,anchor)>.35:anchor=p;start=time
        longest=max(longest,time-start)
    return longest


def knee_axes(rig, side):
    # Express the same lateral hinge axis in the two adjacent bind bones.
    # Straightening the bind shin first also handles the bent beast skeleton.
    matrices = [rig['Bip01 '+side+' '+n]['world'] for n in ('Thigh','Calf','Foot')]
    hip, knee, ankle = ([row[3] for row in matrix[:3]] for matrix in matrices)
    thigh, shin = unit(sub(knee,hip)), unit(sub(ankle,knee))
    lateral = (-1.,0.,0.)
    axis = unit(sub(lateral, scale(thigh,dot(lateral,thigh))))
    calf_axis = turn(inverse(aim(shin,thigh)),axis)
    def local(matrix,vector):
        return tuple(sum(matrix[j][i]*vector[j] for j in range(3)) for i in range(3))
    return local(matrices[0],axis),local(matrices[1],calf_axis)


def max_knee_twist(bones,cycles,axes,begin,end):
    # A knee can flex through its full range while its lateral axis stays
    # fixed relative to the femur. Endpoint-only checks miss tibial twists.
    maximum = 0.
    for side,(thigh_axis,calf_axis) in axes.items():
        name = 'Bip01 '+side+' Calf'
        mode,rows = bones[name][0]
        times = [row[0] for row in rows]
        for frame in range(math.ceil((end-begin)*60)+1):
            at = min(end,begin+frame/60) % cycles[name]
            idx = bisect_left(times,at)
            q = boundary_value((mode,rows[max(0,idx-1):idx+1] or rows[-1:]),at,None)
            cosine = dot(thigh_axis,turn(unit(q),calf_axis))
            maximum = max(maximum,math.degrees(math.acos(max(-1,min(1,cosine)))))
    return maximum


def toe_offsets(rig, tracks):
    points = []
    for side in ('L','R'):
        foot, toe = ('Bip01 '+side+' '+part for part in ('Foot','Toe0'))
        if toe in tracks and tracks[toe][1][1]:
            # The beast bank stores the native fixed toe translation.
            offset = tracks[toe][1][1][0][1]
        else:
            bind, tip = rig[foot]['world'], rig[toe]['world']
            direction = [tip[i][3]-bind[i][3] for i in range(3)]
            offset = [sum(bind[j][i]*direction[j] for j in range(3)) for i in range(3)]
        points.append((foot,offset))
    return points


def check_crossed_entry(bones, cycles, cache, tips, begin, end, floor, label):
    # Trace both feet to their toe tips. Separated calf centre-lines can
    # still hide a foot going straight through the opposite shin.
    smallest = math.inf
    most_flexed = 0.
    least_forward = math.inf
    support = []
    for i in range(61,math.floor((end-begin)*60)+1):
        t = i/60
        pose = skeleton(bones,begin+t,cache,cycles,tips)
        left_hip,left_knee,left_foot,right_hip,right_knee,right_foot,left_toe,right_toe = pose[9:]
        for hip,knee,foot in ((left_hip,left_knee,left_foot),(right_hip,right_knee,right_foot)):
            cosine = dot(unit(sub(knee,hip)),unit(sub(foot,knee)))
            most_flexed = max(most_flexed,math.degrees(math.acos(max(-1,min(1,cosine)))))
            least_forward = min(least_forward,knee[1]-hip[1])
        segments = [(left_foot,left_toe,right_knee,right_foot),
                    (right_foot,right_toe,left_knee,left_foot),
                    (right_foot,right_toe,left_foot,left_toe)]
        smallest = min(smallest,*(separation(*pair) for pair in segments))
        if 2.05 <= t <= 2.14:
            support.append((left_foot,right_foot))
    assert smallest >= 8,(label,'foot intersects opposite leg',smallest)
    assert least_forward > 3,(label,'knee travels behind pelvis',least_forward)
    assert most_flexed < 148,(label,'excessive transient knee flexion',most_flexed)
    for left,right in support:
        assert math.dist(left,support[0][0]) < .45 and abs(left[2]-8) < .6,(label,'left heel misses pad')
        assert math.dist(right,(11,31,floor)) < .55,(label,'right foot leaves before weight transfers')
    return dict(minFootClearance=smallest,maxEntryFlexion=most_flexed,minForwardKnee=least_forward)


def audit(root):
    rows=[]
    for rig in ('xbase_anim','xbase_animkna'):
        blocks=read_kf((root/rig/'requiem_cushion.kf').read_bytes())
        keys=animation_keys(blocks);bones=tracks(blocks);cycles=cycle_periods(blocks);cache={}
        rig_bones=json.loads((ROOT/'docs/assets/sleep_motion_20261120/rigs'/(rig+'.json')).read_text())['bones']
        axes={side:knee_axes(rig_bones,side) for side in ('L','R')}
        tips=toe_offsets(rig_bones,bones)
        ankle_height=18 if rig=='xbase_animkna' else 7
        for height in range(0,41,5):
            name='requiemcushion'+str(height)
            start=keys[name+': loop stop'];end=keys[name+': stop']
            samples=[(i/60,skeleton(bones,start+i/60,cache,cycles))for i in range(math.floor((end-start)*60)+1)]
            left=planted_span(samples,11,-1,ankle_height-height)
            right=planted_span(samples,14,1,ankle_height-height)
            assert left>=1.2,(rig,name,'left foot has no stable load-bearing floor interval',left)
            assert right>=1.7,(rig,name,'right foot slides or floats during the rise',right)
            # The cross-legged pose must unfold near the pad, not rise into
            # an unsupported seated shape before either foot reaches the floor.
            base=samples[0][1][0][2]
            early=max(p[0][2]-base for t,p in samples if t<=1.4)
            assert early<=4,(rig,name,'hips rise before first foot plant',early)
            entry=max_knee_twist(bones,cycles,axes,keys[name+': start']+.22,keys[name+': loop start'])
            rise=max_knee_twist(bones,cycles,axes,start,end-.22)
            assert max(entry,rise)<1,(rig,name,'shin twisted away from native knee hinge',entry,rise)
            loop=keys[name+': loop start']
            seated=skeleton(bones,loop,cache,cycles)
            entry_metrics={}
            if seated[11][0]>seated[14][0]:
                entry_metrics=check_crossed_entry(bones,cycles,cache,tips,keys[name+': start'],loop,
                                                  ankle_height-height,(rig,name))
            rows.append(dict(**entry_metrics,entryKneeAxisDegrees=entry,riseKneeAxisDegrees=rise,rig=rig,group=name,leftFloorPlantSeconds=left,rightFloorPlantSeconds=right,earlyHipRise=early))
    return rows


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--assets',type=Path,default=ROOT/'Animations')
    p.add_argument('--report',type=Path)
    args=p.parse_args();rows=audit(args.assets)
    if args.report:args.report.write_text(json.dumps(rows,indent=2)+'\n')
    print('PASS',len(rows),'cushion profiles: anatomical knee hinge during entry and rise, sequential floor plants')
