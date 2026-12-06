"""Check whistle joint limits, compact motion and optional actual skin-pad contact."""
import argparse
import math
from pathlib import Path

from build_bed_animation import (add, animation_keys, boundary_value, dot, inverse, length,
    mul, read_kf, scale, sub, tracks, turn)
from build_casting_animation import RIGS, bone_parent, reference_pose
from build_pack_guar_whistle import PAD_POINTS, closed_fingers

ROOT = Path(__file__).resolve().parents[1]/'optional/requiem_cities_lite/Animations'


def skin_pad_points(path, detailed):
    from test_guard_skin_contact import read_mesh, skin_point
    nodes, _, instances, skins, shapes, geometry = read_mesh(path)
    result = {}
    digits = (0, 1, 2, 3, 4) if detailed else (0, 1, 2)
    for _, (data, skin) in shapes.items():
        if skin not in instances:
            continue
        skin_data, _, links = instances[skin]
        for (bind, weights), bone_id in zip(skins[skin_data], links):
            name = nodes[bone_id][0]
            for digit in digits:
                distal = 'Bip01 R Finger'+str(digit)+('2' if detailed else '1')
                if name != distal:
                    continue
                points = [skin_point(bind, geometry[data][0][i]) for i, weight in weights if weight > .7]
                end = max(point[0] for point in points)
                pad = [point for point in points if point[0] > end-.3]
                result[digit] = tuple(sum(point[axis] for point in pad)/len(pad) for axis in range(3))
    assert set(result) == set(digits), (path, 'missing distal skin pads')
    return result


def inspect(meshes, body_third=None, body_first=None):
    for rig, source in RIGS.items():
        rest, reference, _ = reference_pose((meshes/source).read_bytes())
        blocks = read_kf((ROOT/rig/'rqcity_whistle.kf').read_bytes())
        own = tracks(blocks)
        detailed = rig.endswith('.1st')
        fist = closed_fingers(rest, detailed)
        spare_digits = {n.split('Finger')[1][0] for n in own if 'Finger' in n}-{'0', '1'}
        spare_bones = [n for n in own if 'Finger' in n and n.split('Finger')[1][0] in spare_digits]
        outer_digit = str(max(int(digit) for digit in spare_digits))
        hinge_limits = {
            'Bip01 R Finger01': (-60 if detailed else -90, 0),
            'Bip01 R Finger02': (-70, 0),
            'Bip01 R Finger11': (25 if detailed else 35, 105 if detailed else 135),
            'Bip01 R Finger12': (15, 65),
        }
        keys = animation_keys(blocks)
        assert set(keys) == {'rqcitywhistle: start', 'rqcitywhistle: stop'}
        assert keys['rqcitywhistle: start'] == 0 and abs(keys['rqcitywhistle: stop']-1.13) < 1e-6
        assert all(name.startswith('Bip01 R ') for name in own)
        for name, (rotation, position, size) in own.items():
            assert len(position[1]) == 1 and not size[1]
            assert length(sub(position[1][0][1], rest[name][0])) < 1e-5
            assert all(abs(dot(value, value)-1) < 1e-5 for _, value, _ in rotation[1])
            assert all(a[0] < b[0] for a, b in zip(rotation[1], rotation[1][1:]))
            for time in (0, 1.13):
                assert abs(dot(boundary_value(rotation, time, None), rest[name][1])) > .99999
            if 'Finger' in name:
                closed = fist[name]
                assert abs(dot(boundary_value(rotation, .2, None), closed)) > .9999, (rig, name, 'fist not formed first')

        def pose(time):
            cache = {}

            def bone(name):
                if name not in cache:
                    position, rotation = rest[name]
                    if name in own:
                        rotation = boundary_value(own[name][0], time, None)
                    parent = bone_parent(name)
                    if parent:
                        p, q = bone(parent)
                        position, rotation = add(p, turn(q, position)), mul(q, rotation)
                    cache[name] = position, rotation
                return cache[name]
            return bone

        def tip(bone, digit, points=None):
            name = sorted(n for n in own if n.startswith('Bip01 R Finger'+str(digit)))[-1]
            position, rotation = bone(name)
            offsets = points or PAD_POINTS[detailed]
            offset = offsets[digit] if digit in offsets else (length(rest[name][0]), 0, 0)
            return add(position, turn(rotation, offset))

        start = reference['Bip01 R Hand'][0]
        finish = pose(.5)('Bip01 R Hand')[0]
        chord = sub(finish, start)
        distance = length(chord)
        previous = start
        traveled = 0
        for frame in range(69):
            time = min(1.13, frame/60)
            bone = pose(time)
            wrist = bone('Bip01 R Hand')[0]
            shoulder = bone('Bip01 R UpperArm')[0]
            elbow = bone('Bip01 R Forearm')[0]
            assert elbow[0]-shoulder[0] < .4*length(rest['Bip01 R Forearm'][0]), (rig, time, 'elbow flare')
            fraction = dot(sub(wrist, start), chord)/(distance*distance)
            closest = add(start, scale(chord, max(0, min(1, fraction))))
            assert length(sub(wrist, closest)) < .1, (rig, time, 'wrist left compact path')
            step = length(sub(wrist, previous))
            assert step < distance*.08, (rig, time, 'wrist discontinuity')
            traveled += step
            previous = wrist
            if .35 <= time <= .75:
                assert length(sub(tip(bone, 0), tip(bone, 1))) < .05, (rig, time, 'open pinch')
                hand_rotation = bone('Bip01 R Hand')[1]
                assert turn(hand_rotation, (0, 0, 1))[2] > .9999, (rig, 'horizontal knuckle row')
                assert turn(hand_rotation, (0, 1, 0))[1] < -.9999, (rig, 'palm away from mouth')
                index = bone('Bip01 R Finger1')[0]
                little = bone('Bip01 R Finger'+outer_digit)[0]
                knuckles = sub(index, little)
                assert knuckles[2] > 2.5 and abs(knuckles[0]) < .01 and abs(knuckles[1]) < .01, (rig, 'knuckles not stacked vertically')
                assert bone('Bip01 R Finger0')[0][2] > index[2], (rig, 'thumb below index')
                for digit in spare_digits:
                    base = bone('Bip01 R Finger'+digit)[0]
                    assert length(sub(tip(bone, digit), wrist)) < length(sub(base, wrist)), (rig, digit, 'open spare finger')
                    local_tip = turn(inverse(hand_rotation), sub(tip(bone, digit), wrist))
                    assert -.3 < local_tip[1] < 1.8, (rig, digit, 'closed fingertip hovers off palm')
                for name in spare_bones:
                    closed = fist[name]
                    assert abs(dot(boundary_value(own[name][0], time, None), closed)) > .99999, (rig, name, 'spare finger changed from fist')
                head = bone('Bip01 Head')[0]
                if rig.endswith('.1st'):
                    assert wrist[2]-head[2] < -3.4, (rig, 'first-person fist raised into screen center')
                contact = tip(bone, 0)
                assert abs(contact[0]-head[0]) < .05, (rig, 'pinch beside mouth center')
                assert abs(index[0]-head[0]) < 1.6, (rig, 'fist beside mouth')
                assert contact[2]-index[2] > 1, (rig, 'fist covers mouth')
                root = boundary_value(own['Bip01 R Finger1'][0], time, None)
                assert turn(root, (1, 0, 0))[0] > .6, (rig, 'index base bends sideways/backwards')
                thumb_root = boundary_value(own['Bip01 R Finger0'][0], time, None)
                assert abs(dot(thumb_root, rest['Bip01 R Finger0'][1])) > math.cos(math.radians(75)/2), (rig, 'excessive thumb-base rotation')
                for name, (low, high) in hinge_limits.items():
                    if name not in own:
                        continue
                    q = boundary_value(own[name][0], time, None)
                    assert abs(q[1])+abs(q[2]) < 1e-5, (rig, name, 'phalange twists off its hinge')
                    bend = math.degrees(2*math.atan2(q[3], q[0]))
                    assert low <= bend <= high, (rig, name, 'reversed or excessive flexion', bend)
                assert length(sub(tip(bone, 0), head)) < (25 if rig.endswith('.1st') else 18), (rig, 'pinch away from face')
        assert traveled < distance*2.01, (rig, 'wide arc')
        body = body_third if rig == 'xbase_anim' else body_first if rig == 'xbase_anim.1st' else None
        if body:
            measured = skin_pad_points(body, detailed)
            bone = pose(.5)
            gap = length(sub(tip(bone, 0, measured), tip(bone, 1, measured)))
            assert gap < .15, (rig, body, 'actual skin pads do not meet', gap)
            wrist, hand_rotation = bone('Bip01 R Hand')
            for digit in set(measured)-{0, 1}:
                local_pad = turn(inverse(hand_rotation), sub(tip(bone, digit, measured), wrist))
                assert .1 < local_pad[1] < 1.8, (rig, digit, 'skin pad hovers off or passes through palm', local_pad)
            print('PASS', rig, 'actual skinned thumb/index pad gap', round(gap, 4))
        print('PASS', rig, 'bounded finger bases, hinge-only flexion, pad contact, vertical fist and compact motion')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes', type=Path)
    parser.add_argument('--body-third', type=Path)
    parser.add_argument('--body-first', type=Path)
    args = parser.parse_args()
    inspect(args.meshes, args.body_third, args.body_first)
