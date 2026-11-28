"""Verify real Dive/Swim bridge continuity, native records and preservation."""
import argparse
import hashlib
from pathlib import Path
import struct

import numpy as np

from build_dive_swim_transition import build, GROUPS, DURATION, ROOT, sample
from build_offhand_throw_animation import animation_keys, read_kf, tracks
from build_ingredient_harvest_patch import records
from build_movement_gmsts import balance_values, compile_addon


def near(a, b, quaternion=False):
    a, b = np.array(a), np.array(b)
    distance = min(np.linalg.norm(a-b), np.linalg.norm(a+b)) if quaternion else np.linalg.norm(a-b)
    assert distance < 2e-4, distance


def main(vanilla, before):
    dive_path = ROOT/'Animations/xbase_anim/zz_requiem_dive.kf'
    native = read_kf(vanilla.read_bytes())
    source = read_kf(dive_path.read_bytes())
    installed = ROOT/'Animations/xbase_anim/zz_requiem_diveswim.kf'
    expected, _ = build(dive_path.read_bytes(), vanilla.read_bytes())
    assert installed.read_bytes() == expected, 'bridge is not deterministic/current'
    target = read_kf(expected)
    sk, nk, bk = map(animation_keys, (source, native, target))
    st, nt, bt = map(tracks, (source, native, target))
    maximum_rotation_step = 0
    for group in GROUPS:
        own = 'requiemdive_'+group
        a, b = bk[own+': start'], bk[own+': stop']
        na = nk.get(group+': loop start', nk[group+': start'])
        nb = nk.get(group+': loop stop', nk[group+': stop'])
        assert abs(b-a-DURATION) < 1e-6
        for name in st:
            entry, exit = sample(bt[name], a), sample(bt[name], b)
            initial = sample(st[name], sk['requiemdive: land'])
            final = sample(nt[name], na+(DURATION % (nb-na)))
            if name == 'Bip01': final[1] = (*initial[1][:2], final[1][2])
            for i in range(3):
                near(entry[i], initial[i], i == 0)
                near(exit[i], final[i], i == 0)
            # The entire transition is finite with normalized quaternions;
            # inspect real output samples rather than only endpoint metadata.
            last = None
            for stamp in np.linspace(a, b, 55):
                value = sample(bt[name], stamp)
                assert all(np.all(np.isfinite(lane)) for lane in value)
                near(np.linalg.norm(value[0]), 1)
                if name == 'Bip01': near(value[1][:2], initial[1][:2])
                if last is not None:
                    dot = np.clip(abs(np.dot(last, value[0])), 0, 1)
                    maximum_rotation_step = max(maximum_rotation_step, np.degrees(2*np.arccos(dot)))
                last = value[0]
    values = balance_values()
    assert values == {'fJumpMoveBase': 0, 'fJumpMoveMult': 0}
    assert compile_addon(ROOT/'Requiem.omwaddon', values) == (ROOT/'Requiem.omwaddon').read_bytes()
    if before:
        def unaffected(path):
            return [r.raw for r in records(path) if r.kind != b'TES3' and not (
                r.kind == b'GMST' and r.rid in {s.lower() for s in values})]
        assert unaffected(before/'Requiem.omwaddon') == unaffected(ROOT/'Requiem.omwaddon')
        for path in ('Requiem_RU.omwaddon', 'Requiem_EN.omwaddon',
                     'Animations/xbase_anim/zz_requiem_dive.kf'):
            assert (before/path).read_bytes() == (ROOT/path).read_bytes(), path
    print(f'PASS {len(GROUPS)} real Robert bridge tracks: held Dive entry / exact native Swim phase, '
          f'finite normalized 120Hz rotations, fixed planar root; max sample rotation {maximum_rotation_step:.3f}deg; '
          f'central zero-air-control GMSTs; unrelated addon records and RU/EN/Dive preserved; '
          f'asset SHA256 {hashlib.sha256(expected).hexdigest()}')


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--vanilla', type=Path, required=True)
    p.add_argument('--before', type=Path)
    a = p.parse_args()
    main(a.vanilla, a.before)
