"""Bake the stock-Robert dress strides into independent OpenMW animation groups."""

from bisect import bisect_left
import json
from pathlib import Path

import numpy as np

from bake_furniture_contacts import fit_pose_targets, rig_fk
from build_bed_animation import cycle_periods, encode_sequence
from build_offhand_throw_animation import animation_keys, boundary_value, read_kf, tracks

ROOT = Path(__file__).resolve().parents[1]
ANIMATIONS = ROOT / 'Animations/xbase_anim'
GAITS = (
    ('requiemsprintforward', 'zz_requiem_sprint.kf', 23),
    ('requiemcrouchforward', 'zz_requiem_crouch_walk.kf', 16),
)


def dress_stride(source, group, heel_height, rig):
    blocks = read_kf(source)
    channels = tracks(blocks)
    keys = animation_keys(blocks)
    start, end = (keys[f'{group}: {key}'] for key in ('start', 'stop'))
    if cycle_periods(blocks):
        raise ValueError('The source uses cyclic controllers and needs a cyclic sampler')
    text_keys = next(row[2] for kind, row in blocks if kind == 'NiTextKeyExtraData')
    markers = []
    for time, text in text_keys:
        if start <= time <= end:
            labels = []
            for line in text.splitlines():
                if line.lower().startswith(group + ':'):
                    labels.append(group + 'dress' + line[len(group):])
                elif ':' not in line or line.lower().startswith(('sound:', 'soundgen:')):
                    labels.append(line)
            if labels:
                markers.append((time - start, '\n'.join(labels)))

    stamps = {id(ch): [key[0] for key in ch[1]] for parts in channels.values() for ch in parts}

    def sample(channel, time):
        mode, values = channel
        index = bisect_left(stamps[id(channel)], time)
        nearby = values[max(0, index - 1):index + 1]
        return boundary_value((mode, nearby), time, None)

    def crop(channel):
        mode, values = channel
        if not values:
            return []
        if mode != 1:
            raise ValueError('Cropping this source would require preserving non-linear tangents')
        return ([(0, sample(channel, start), ())]
                + [(t - start, value, ()) for t, value, _ in values if start < t < end]
                + [(end - start, sample(channel, end), ())])

    result = {bone: [crop(ch) for ch in parts] for bone, parts in channels.items()}
    leg_bones = [f'Bip01 {side} {part}' for side in ('L', 'R') for part in ('Thigh', 'Calf', 'Foot')]
    for bone in leg_bones:
        result[bone][0] = []
    fk = rig_fk(rig)
    times = set(np.linspace(start, end, round((end - start) * 96) + 1))
    times.update(t for t, _ in text_keys if start <= t <= end)
    for t in sorted(times):
        pose = {bone: [sample(ch, t) for ch in parts[:2]] for bone, parts in channels.items() if bone in rig}
        world = fk(pose)
        targets, poles = {}, {}
        for side, sign in (('L', -1), ('R', 1)):
            foot = f'Bip01 {side} Foot'
            ankle = world[foot][:3, 3].copy()
            knee = world[f'Bip01 {side} Calf'][:3, 3].copy()
            # Give each leg its own track and reduce heel lift only above the support phase.
            ankle[0] = sign * (7 + .18 * abs(ankle[0]))
            ankle[2] -= .60 * max(0, ankle[2] - heel_height)
            knee[0] = sign * 8
            targets[foot], poles[foot] = ankle, knee
        fitted, _ = fit_pose_targets(pose, rig, fk, targets, poles=poles, anatomical=True)
        for bone in leg_bones:
            rotation = fitted[bone][0]
            keys_out = result[bone][0]
            if keys_out and np.dot(rotation, keys_out[-1][1]) < 0:
                rotation = -rotation
            keys_out.append((t - start, tuple(rotation), ()))
    return encode_sequence(result, markers)


if __name__ == '__main__':
    skeleton = json.loads((ROOT / 'docs/assets/sleep_motion_20261120/rigs/xbase_anim.json').read_text())['bones']
    for name, filename, heel in GAITS:
        asset = dress_stride((ANIMATIONS / filename).read_bytes(), name, heel, skeleton)
        (ANIMATIONS / (name + 'dress.kf')).write_bytes(asset)
