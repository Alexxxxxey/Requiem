#!/usr/bin/env python3
"""Author short Robert Dive-to-native-Swim bridges, without overriding Swim."""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np

from build_bed_animation import encode_sequence
from build_offhand_throw_animation import animation_keys, boundary_value, read_kf, tracks

ROOT = Path(__file__).resolve().parents[1]
DURATION = .45  # Authored clock; runtime duration is centrally configurable.
GROUPS = ('idleswim',) + tuple('swim'+mode+direction for mode in ('walk', 'run')
                              for direction in ('forward', 'back', 'left', 'right')) + (
                                  'swimturnleft', 'swimturnright')


def sample(track, stamp):
    return [boundary_value(channel, stamp, default) for channel, default in zip(
        track, ((1., 0., 0., 0.), (0., 0., 0.), (1.,)))]


def interpolate(a, b, weight, quaternion=False):
    if quaternion:
        return boundary_value((1, [(0., tuple(a), ()), (1., tuple(b), ())]), weight, a)
    return tuple(x+(y-x)*weight for x, y in zip(a, b))


def build(dive, vanilla):
    parsed, native = read_kf(dive), read_kf(vanilla)
    dkeys, nkeys = animation_keys(parsed), animation_keys(native)
    source, target = tracks(parsed), tracks(native)
    names = list(source)
    assert all(name in target for name in names)
    endpoint = {name: sample(source[name], dkeys['requiemdive: land']) for name in names}
    rows = {name: [[], [], []] for name in names}
    text, receipt = [], {}
    for index, group in enumerate(GROUPS):
        a = nkeys.get(group+': loop start', nkeys[group+': start'])
        b = nkeys.get(group+': loop stop', nkeys[group+': stop'])
        assert b > a
        offset = index*(DURATION+.1)
        own = 'requiemdive_'+group
        text.extend([(offset, own+': start'), (offset+DURATION, own+': stop')])
        receipt[group] = {'group': own, 'nativeLoopSeconds': b-a, 'authoredSeconds': DURATION}
        for t in np.linspace(0, DURATION, round(DURATION*120)+1):
            phase = (t % (b-a))
            u = t/DURATION
            weight = u*u*(3-2*u)
            for name in names:
                goal = sample(target[name], a+phase)
                if name == 'Bip01':
                    # Native accumulation strips planar root travel. Match its
                    # visible pose, never add a second world-space movement.
                    goal[1] = (*endpoint[name][1][:2], goal[1][2])
                for lane, (start, end) in enumerate(zip(endpoint[name], goal)):
                    value = interpolate(start, end, weight, lane == 0)
                    rows[name][lane].append((offset+t, value, ()))
    return encode_sequence(rows, sorted(text)), receipt


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--vanilla', type=Path, required=True)
    parser.add_argument('--output', type=Path, default=ROOT/'Animations/xbase_anim/zz_requiem_diveswim.kf')
    args = parser.parse_args()
    dive = ROOT/'Animations/xbase_anim/zz_requiem_dive.kf'
    data, receipt = build(dive.read_bytes(), args.vanilla.read_bytes())
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes(data)
    print(json.dumps({'sha256': hashlib.sha256(data).hexdigest(), 'groups': receipt}, indent=2))


if __name__ == '__main__':
    main()
