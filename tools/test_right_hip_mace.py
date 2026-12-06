"""Check mace carry, handoffs and wrist rotation in the exported player rigs."""
import json

import numpy as np
from scipy.spatial.transform import Rotation

from build_right_hip_transfer import BODIES, HAND, PELVIS, ROOT, SOCKET, SOURCES
from build_right_hip_transfer import animation_keys, bank_for, local_matrix, rig_fk, sample, tracks
from test_guard_skin_contact import read_mesh


def check(rig, reference):
    folder = ROOT / 'Animations' / rig
    bones = json.loads((ROOT / 'docs/assets' / reference).read_text())['bones']
    fk = rig_fk(bones)
    timing = animation_keys(bank_for(folder / 'requiem_shield_transfer.kf'))
    mounts = bank_for(folder / 'requiem_hip_mounts.kf')
    socket = SOCKET['mace']
    belt = local_matrix(sample(tracks(mounts)[socket], animation_keys(mounts)['rqhipmace: start']))
    assert belt[0, 1] < -.97 and belt[1, 1] < 0, (rig, 'stowed shaft direction')
    nodes, parents, *_ = read_mesh(folder / 'rqfavoritemace.nif')
    index, (_, favorite) = next(item for item in nodes.items() if item[1][0] == 'RqFavoriteMace')
    assert nodes[parents[index]][0] == PELVIS
    assert np.allclose(favorite[:12], np.r_[belt[:3, 3], belt[:3, :3].ravel()], atol=.001)
    for shield in (False, True):
        file = 'requiem_hip_mace_shield_transfer.kf' if shield else 'requiem_hip_mace_transfer.kf'
        bank = bank_for(folder / file)
        keys, channels = animation_keys(bank), tracks(bank)
        for group in (g for groups in SOURCES.values() for g in groups if g != 'rqcrouchdraw'):
            ref = group + 'shield: '
            prefix = group + ('maceshield: ' if shield else 'mace: ')
            start, stop = (keys[prefix + mark] for mark in ('start', 'stop'))
            grip = (timing[ref + 'grip phase'] - timing[ref + 'start']) / (timing[ref + 'stop'] - timing[ref + 'start'])
            t = start + grip * (stop - start)
            world = fk({n: sample(c, t)[:2] for n, c in channels.items() if n in bones})
            held = world[HAND] @ local_matrix(sample(channels['Weapon Bone'], t))
            assert np.allclose(held, world[PELVIS] @ belt, atol=.002), (rig, prefix, 'handoff')
            if shield:
                if 'draw' in group:
                    stop = keys[prefix + 'blade end']
                else:
                    start = keys[prefix + 'blade end']
            wrist = Rotation.from_matrix([local_matrix(sample(channels[HAND], t))[:3, :3]
                                          for t in np.linspace(start, stop, 65)])
            steps = (wrist[:-1].inv() * wrist[1:]).magnitude()
            direct = (wrist[0].inv() * wrist[-1]).magnitude()
            assert np.rad2deg(steps.sum() - direct) < 3, (rig, prefix, 'wrist roll')
    print(rig, 'PASS mace carry, handoff and wrist rotation')


if __name__ == '__main__':
    for rig, reference in BODIES.items():
        check(rig, reference)
