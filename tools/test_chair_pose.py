"""Inspect the authored motion and seated arms on both shipped third-person rigs."""
import math
import json
import argparse
from pathlib import Path

from build_bed_animation import (add, animation_keys, boundary_value, dot, mul,
                                 parent, read_kf, sub, tracks, turn, unit,cycle_periods)


def skeleton(bones, time):
    pose = {}

    def world(name):
        if name not in pose:
            rotation, position, _ = bones[name]
            t=time%cycles[name] if name in cycles else time
            q = boundary_value(rotation, t, None)
            pos = boundary_value(position, t, None)
            par = name.split('Finger')[0]+'Hand' if 'Finger' in name else parent(name)
            if par:
                pp, pq = world(par)
                pos, q = add(pp, turn(pq, pos)), mul(pq, q)
            pose[name] = pos, q
        return pose[name]
    return world


repo=Path(__file__).resolve().parents[1]
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--root',type=Path,default=repo/'Animations')
parser.add_argument('--side-study',type=Path,default=repo/'tools/animation_assets/furniture_study/side_table_v3_runtime_trial.json')
args=parser.parse_args();root=args.root
trial_config=json.loads(args.side_study.read_text())
trial_source=json.loads((repo/trial_config['studyDirectory']/'targets.json').read_text())
trial_duration=(trial_source['frames']-1)/30
for rig in ('xbase_anim', 'xbase_animkna'):
    # Rules belong to a KF source, not to a group-name wildcard globally.
    # Missing sidecars on the new neutral slabs produced a visible upward
    # entry pop and downward exit pop despite exact numerical pose matches.
    for slab in range(4):
        stem='requiem_chair_step'+(('_'+str(slab))if slab else '')
        blend=(root/rig/(stem+'.yaml')).read_text()
        assert 'from: "*"'in blend and 'to: "requiemchairstep*"'in blend and 'duration: 0\n'in blend,(rig,stem,'transfer compensation must not blend')
        bed_stem=stem.replace('chair_step','bed_transfer')
        assert (root/rig/(bed_stem+'.yaml')).read_text()==blend
        standing=read_kf((root/rig/(stem+'.kf')).read_bytes())
        entry=read_kf((root/rig/(bed_stem+'.kf')).read_bytes())
        standing_bones,entry_bones=tracks(standing),tracks(entry)
        assert set(entry_bones)=={'Bip01','Bip01 Pelvis'}, 'bed transfer must retain limbs from the incoming step'
        assert all(entry_bones[name]==standing_bones[name] for name in entry_bones), 'offset grid differs'
        assert animation_keys(entry)=={k.replace('requiemchairstep','requiemchairstepbed'):v
                                       for k,v in animation_keys(standing).items()}
    blocks = read_kf((root/rig/'requiem_chair.kf').read_bytes())
    keys = animation_keys(blocks)
    bones = tracks(blocks)
    cycles=cycle_periods(blocks)
    for route, flank in (('', 0), ('left', -1), ('right', 1)):
        for tier in ('20', '35', '50down25', '80'):
            group = 'requiemchair'+route+tier
            start, a, b, stop = (keys[group+': '+key] for key in ('start', 'loop start', 'loop stop', 'stop'))
            first, last = skeleton(bones, start), skeleton(bones, stop)
            for part in ('Pelvis', 'L Foot', 'R Foot'):
                bone = 'Bip01 '+part
                assert math.dist(first(bone)[0], last(bone)[0]) < .01
            if flank:
                # The whole standing body is beside the seat at both ends.
                for part in ('Pelvis', 'Head', 'L Foot', 'R Foot'):
                    assert first('Bip01 '+part)[0][0]*flank > 35, (rig, group, part)
                trial_entry=(rig==trial_config['rig'] and tier==str(trial_config['seatHeight'])
                             and abs(a-start-trial_duration)<.01)
                if trial_entry:
                    # The approved study reaches the flank while upright,
                    # then lowers; retaining the old early squat is a regression.
                    if trial_config.get('contactTrajectory'):
                        hip=skeleton(bones,start+10/30)('Bip01 Pelvis')[0]
                        assert 35<hip[0]*flank<50 and hip[2]>33,(rig,group,hip)
                        for fraction in (.2,.5,.8):
                            entry=skeleton(bones,start+(a-start)*fraction)('Bip01 Pelvis')[0]
                            rise=skeleton(bones,stop-(stop-b)*fraction)('Bip01 Pelvis')[0]
                            assert math.dist(entry,rise)<.01,(rig,group,'exit differs from cleared entry')
                    else:
                        hip=skeleton(bones,start+(a-start)*.25)('Bip01 Pelvis')[0]
                        assert 15<hip[0]*flank<35 and hip[2]>76-trial_config['seatHeight']-8,(rig,group,hip)
                for time in (() if trial_entry and trial_config.get('riseFromEntry') else (stop-(stop-b)*(.75/1.52),) if trial_entry else
                             (start+(a-start)*(.79/1.55), stop-(stop-b)*(.75/1.52))):
                    hip = skeleton(bones, time)('Bip01 Pelvis')[0]
                    assert 15 < hip[0]*flank < 32 and hip[1]+14 < 5, (rig, group, hip)
            for time in (a, (a+b)/2, b):
                world = skeleton(bones, time)
                hip = world('Bip01 Pelvis')[0]
                assert abs(hip[0]) < .01 and abs(hip[1]+14) < .01
                for side in ('L', 'R'):
                    prefix = 'Bip01 '+side+' '
                    shoulder, elbow, wrist, fingers = [world(prefix+part)[0]
                        for part in ('UpperArm', 'Forearm', 'Hand', 'Finger2')]
                    forearm = unit(sub(wrist, elbow))
                    upper = unit(sub(shoulder, elbow))
                    elbow_angle = math.degrees(math.acos(dot(forearm, upper)))
                    assert 65 < elbow_angle < 153, (rig, group, side, elbow_angle)
                    rot = bones[prefix+'Hand'][0]
                    assert abs(dot(boundary_value(rot, start, None), boundary_value(rot, time, None))) > .9999
                    assert dot(forearm, unit(sub(fingers, wrist))) > .83, (rig, group, side)
    print('PASS:', rig, 'front and mirrored entries, seated pose, relaxed arms and same-flank rise')
    for level, x, y, z in ((0,-60,-52,-33.33),(4,4,28,-80),(-4,52,-20,5),(0,0,76,-222)):
        col=round((x+160)/2);slab=col//41;columns=min(41,161-slab*41)
        step = read_kf((root/rig/('requiem_chair_step'+(('_'+str(slab)) if slab else '')+'.kf')).read_bytes())
        step_keys, step_bones = animation_keys(step), tracks(step);cycles=cycle_periods(step)
        group = 'requiemchairstep'+str(slab+4)
        start, stop = (step_keys[group+': '+key] for key in ('start','stop'))
        index = (col-slab*41)*129+(y+128)//2
        point = (2*index+(z+256)/352)/(2*columns*129-1)
        world = skeleton(step_bones,start+(stop-start)*point)
        assert math.dist(world('Bip01 Pelvis')[0], (x,y,76+z)) < .01
    print('PASS:', rig, 'physical origin correction in standing and stepping poses')
