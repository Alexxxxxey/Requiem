"""Copy the one-handed locomotion clocks and body tracks onto empty-handed groups."""
import argparse
from struct import pack, unpack
from bisect import bisect_left, bisect_right
from functools import lru_cache
from math import ceil, cos, sin, radians, atan2, acos
from operator import itemgetter
from pathlib import Path

import numpy as np

from build_surface_swim import CHAIN, direction_frame, local_matrix, matrix_quaternion, unit
from build_swim_thrust import axis_rotation
from build_bed_animation import encode_sequence
from build_dive_swim_transition import sample
from build_ground_carry import BODIES
from build_offhand_throw_animation import animation_keys, boundary_value, read_kf, tracks

ANIMATIONS = Path(__file__).resolve().parents[1] / 'Animations'
COMMON = ANIMATIONS / 'xbase_anim'
DIRECTIONS = ('forward', 'back', 'left', 'right')


@lru_cache(maxsize=12)
def source(path):
    bank = read_kf(path.read_bytes())
    events = next(data[2] for kind, data in bank if kind == 'NiTextKeyExtraData')
    return animation_keys(bank), tracks(bank), events


def gaits():
    for mode in ('walk', 'run'):
        for direction in (*DIRECTIONS, 'forwardleft', 'forwardright', 'backleft', 'backright',
                          'strafeleft', 'straferight'):
            gait = mode + direction
            target = gait + 'hh' if direction in DIRECTIONS else 'requiemground' + gait + 'hh'
            targets = [target]
            if direction not in DIRECTIONS:
                targets.append('requiemcarry' + gait + 'hh')
            yield 'requiem_ground_carry', 'requiemground' + gait, targets
    for direction in ('left', 'right'):
        yield 'requiem_ground_carry', 'requiemgroundturn' + direction, ['turn' + direction + 'hh']
    yield 'requiem_ground_carry', 'requiemgroundjogback', ['requiemjogbackhh']
    for side in ('left', 'right'):
        group = 'requiemgroundjogback' + side
        yield 'requiem_ground_carry', group, [group + 'hh', 'requiemcarryjogback' + side + 'hh']
    for bank, group in [('zz_requiem_sprint', 'requiemsprintforward'),
                        ('requiemsprintforwarddress', 'requiemsprintforwarddress')]:
        yield bank, group, [group + 'hh']
    for suffix in (*DIRECTIONS, 'forwarddress', 'idle', 'turnleft', 'turnright',
                   *('run' + direction for direction in DIRECTIONS)):
        base = 'requiemcrouch' + suffix
        targets = [base + 'hh']
        if suffix in DIRECTIONS:
            targets.append('sneak' + suffix + 'hh')
        yield 'requiem_crouch_sword', base + 'sword', targets
    for gait in ('standing', 'walk', 'walkleft', 'walkright', 'forward', 'forwardleft', 'forwardright', 'back'):
        base = 'requiemjump' + gait
        yield 'requiem_armed_jump', base + 'armed', [base + 'hh']
    for direction in ('forward', 'backward', 'left', 'right'):
        yield 'requiem_dodge', 'requiemdodgesword' + direction, ['requiemdodgehh' + direction]
    yield 'requiem_carry_swim', 'requiemswimswordcarry', ['requiemswimfistcarry']
    yield 'native', 'jump1h', ['jumphh']


def bank_path(root, bank, meshes):
    if bank == 'native':
        return meshes / ('xbase_animkna.kf' if root.name == 'xbase_animkna' else 'xbase_anim.kf')
    path = root / (bank + '.kf')
    return path if path.exists() else COMMON / path.name


def clip_channel(channel, start, stop, fallback):
    kind, knots = channel
    if not knots:
        return [(0., fallback, ()), (stop-start, fallback, ())]
    first = bisect_left(knots, start, key=itemgetter(0))
    last = bisect_right(knots, stop, key=itemgetter(0))
    window = (kind, knots[max(first-1, 0):last+1])
    times = {start, stop, *(t for t, _, _ in knots[first:last])}
    if kind != 1:
        count = ceil((stop-start)*60)
        times.update(start + (stop-start)*i/count for i in range(1, count))
    return [(t-start, boundary_value(window, t, fallback), ()) for t in sorted(times)]


RIGHT_ARM = 'Bip01 R UpperArm'
RIGHT_ELBOW = 'Bip01 R Forearm'


def free_arm_keys(channels, keys, group, idle, native):
    """Fit the empty right arm on the clip's own clock, in actor space."""
    start, stop = (keys[group + ': ' + mark] for mark in ('start', 'stop'))
    lo, hi = (keys.get(group + ': loop ' + mark, default)
              for mark, default in [('start', start), ('stop', stop)])
    stride = (group.startswith(('requiemgroundwalk', 'requiemgroundrun', 'requiemgroundjog', 'requiemsprint'))
              or group.startswith('requiemcrouch') and 'idle' not in group and 'turn' not in group)
    side = 'L' if stride else 'R'
    chain = [*CHAIN[:-1], 'Bip01 ' + side + ' Clavicle', 'Bip01 ' + side + ' UpperArm',
             'Bip01 ' + side + ' Forearm', 'Bip01 ' + side + ' Hand']
    # Clip the source windows once. Native banks contain many unrelated groups.
    windows = {n: [(1, clip_channel(ch, start, stop, idle[n][i])) for i, ch in enumerate(channels[n][:2])]
               for n in {*chain, 'Bip01 R UpperArm', 'Bip01 R Clavicle', 'Bip01 L UpperArm', 'Bip01 L Clavicle'} if n in channels}

    def bone(name, t):
        pose = sample(windows[name], t-start) if name in windows else idle[name]
        return local_matrix(pose)

    native_keys, native_tracks, _ = native
    hit = sample(native_tracks[RIGHT_ELBOW], native_keys['weapontwowide: thrust hit'])
    upper_axis = unit(idle[RIGHT_ELBOW][1])
    fore_axis = unit(idle['Bip01 R Hand'][1])
    bent = local_matrix(hit)[:3, :3]
    hinge = unit(np.cross(upper_axis, bent @ fore_axis))
    straight = axis_rotation(hinge, -acos(np.clip(upper_axis @ bent @ fore_axis, -1, 1))) @ bent
    upper_frame = direction_frame(upper_axis, np.cross(hinge, upper_axis))

    def neck(t):
        rotation = np.eye(3)
        for n in CHAIN[:-1]:
            rotation = rotation @ bone(n, t)[:3, :3]
        return rotation

    def shoulder_frame(t, neck_rotation):
        sockets = [bone('Bip01 ' + side + ' Clavicle', t) for side in ('L', 'R')]
        centers = [socket[:3, 3] + socket[:3, :3] @ bone('Bip01 ' + side + ' UpperArm', t)[:3, 3]
                   for socket, side in zip(sockets, ('L', 'R'))]
        across = neck_rotation @ (centers[1] - centers[0])
        across[2] = 0.
        across = unit(across)
        up = (0., 0., 1.)
        return np.column_stack((across, np.cross(up, across), up))

    result = {RIGHT_ARM: [], RIGHT_ELBOW: []}
    times = sorted({*np.linspace(start, stop, ceil((stop-start)*60)+1), lo, hi})
    for t in times:
        other = t
        if stride:
            # The other arm passes its opposite extreme half a stride later.
            half = (hi-lo)/2
            if t < lo:
                other = start + (t-start)*(lo+half-start)/(lo-start)
            elif t > hi:
                other = lo+half + (t-hi)*(stop-lo-half)/(stop-hi)
            else:
                other = lo + ((t-lo+half) % (hi-lo))
        here = neck(t)
        there = neck(other) if stride else here
        body = shoulder_frame(t, here)
        donor_body = shoulder_frame(other, there) if stride else body
        parent = here @ bone('Bip01 R Clavicle', t)[:3, :3]
        socket = there @ bone(chain[-4], other)[:3, :3]
        upper = socket @ bone(chain[-3], other)[:3, :3]
        elbow = bone(chain[-2], other)
        u = unit(upper @ elbow[:3, 3])
        f = unit(upper @ elbow[:3, :3] @ bone(chain[-1], other)[:3, 3])
        u, f = donor_body.T @ u, donor_body.T @ f
        bend = acos(np.clip(u @ f, -1, 1))
        if stride:
            pitch = atan2(u[1], -u[2])
            clearance = .58 if 'crouch' in group else .29
            u = unit((clearance, sin(pitch), -cos(pitch)))
            forward = (.12, cos(pitch), sin(pitch))
        elif group.startswith('requiemground') or group == 'requiemcrouchidlesword':
            lateral = .22 if group == 'requiemgroundidle' else .34
            u = unit((lateral, u[1] + .10, u[2]))
            forward = (.08, 1., 0.)
        else:
            # Retain the timing and direction of jumps, dodges and the swim carry.
            forward = f - u*(f @ u)
            u = unit((u[0]*.6, u[1], u[2]))
            weight = np.clip(bend / radians(36), 0., 1.)
            forward = weight*forward + (1.-weight)*np.array((0., 1., 0.))
        bend = max(radians(36), bend)
        rotation = direction_frame(u, forward) @ upper_frame.T
        local = parent.T @ body @ rotation
        for n, matrix in [(RIGHT_ARM, local), (RIGHT_ELBOW, axis_rotation(hinge, bend) @ straight)]:
            result[n].append((t-start, matrix_quaternion(matrix.ravel()), ()))
    return result


def append_clip(rows, labels, offset, root, bank, group, targets, idle, meshes):
    keys, channels, events = source(bank_path(root, bank, meshes))
    start, stop = keys[group + ': start'], keys[group + ': stop']
    sounds = set()
    for stamp, lines in events:
        if start <= stamp <= stop:
            for label in lines.lower().splitlines():
                prefix, _, key = label.strip().partition(': ')
                if prefix == group:
                    labels.extend((offset + (stamp-start), name + ': ' + key) for name in targets)
                    if key in ('left plant', 'right plant'):
                        sounds.add((stamp, 'soundgen: ' + key.split()[0]))
                elif prefix in ('sound', 'soundgen'):
                    sounds.add((stamp, label.strip()))
    if group.startswith('requiemgroundturn'):
        first = group.removeprefix('requiemgroundturn')
        other = 'left' if first == 'right' else 'right'
        sounds.update([((start+stop)/2, 'soundgen: '+first), (stop, 'soundgen: '+other)])
    # The native HH gait supplies footfalls beneath both visual layers.
    if not targets[0].startswith('requiemground'):
        labels.extend((offset + (t-start), label) for t, label in sounds)
    right = free_arm_keys(channels, keys, group, idle, source(bank_path(root, 'native', meshes)))
    for name, defaults in idle.items():
        track = channels.get(name, [(1, [])]*3)
        dest = rows.setdefault(name, [[], [], []])
        for i, channel in enumerate(track):
            if i == 0 and 'Finger' in name:
                knots = [(0., defaults[i], ()), (stop-start, defaults[i], ())]
            elif i == 0 and name in right:
                knots = right[name]
            else:
                knots = clip_channel(channel, start, stop, defaults[i])
            for t, value, _ in knots:
                stamp = unpack('<f', pack('<f', offset+t))[0]
                key = (stamp, value, ())
                if dest[i] and dest[i][-1][0] == stamp:
                    dest[i][-1] = key
                else:
                    dest[i].append(key)
    return offset + (stop-start) + .1


def build(rig, meshes):
    root = ANIMATIONS / rig
    _, stance, _ = source(root / 'requiem_boxing_idle.kf')
    idle = {n: sample(track, 0.) for n, track in stance.items()}
    rows, labels, offset = {}, [], 0.
    for bank, group, targets in gaits():
        offset = append_clip(rows, labels, offset, root, bank, group, targets, idle, meshes)
    return encode_sequence(rows, sorted(labels))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes', type=Path)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    for rig in BODIES:
        path = ANIMATIONS / rig / 'requiem_fist_gaits.kf'
        data = build(rig, args.meshes)
        if args.check:
            if path.read_bytes() != data:
                raise SystemExit(f'Stale animation bank: {path}')
        else:
            path.write_bytes(data)
        print(rig, len(data))
