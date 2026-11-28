"""Check the shipped beast gestures in the animated neck frame at matching clip phases."""
import argparse
from pathlib import Path

import numpy as np

from build_offhand_throw_animation import animation_keys, read_kf, tracks
from build_surface_swim import local_matrix, sample

ROOT = Path(__file__).resolve().parents[1] / 'Animations'


def arm_pose(channels, side, time):
    prefix = f'Bip01 {side} '
    joints = {}
    world = np.eye(4)
    for name in ('Clavicle', 'UpperArm', 'Forearm', 'Hand'):
        world = world @ local_matrix(sample(channels[prefix + name], time))
        joints[name] = world
    for digit in ('Finger0', 'Finger1', 'Finger2'):
        finger = world @ local_matrix(sample(channels[prefix + digit], time))
        joints[digit + '1'] = finger @ local_matrix(sample(channels[prefix + digit + '1'], time))
    return joints


def check(human_path, beast_path, count):
    human, beast = (read_kf(path.read_bytes()) for path in (human_path, beast_path))
    keys = [animation_keys(bank) for bank in (human, beast)]
    channels = [tracks(bank) for bank in (human, beast)]
    groups = [key[:-7] for key in keys[0] if key.endswith(': start')]
    assert len(groups) == count
    for group in groups:
        for phase in np.linspace(0, 1, 17):
            times = [k[group + ': start'] * (1-phase) + k[group + ': stop'] * phase for k in keys]
            for side in ('L', 'R'):
                reference, result = [arm_pose(ch, side, t) for ch, t in zip(channels, times)]
                for bone, wanted in reference.items():
                    actual = result[bone]
                    error = np.linalg.norm(actual[:3, 3] - wanted[:3, 3])
                    assert error < .02, (group, side, bone, phase, 'position', error)
                    assert np.allclose(actual[:3, :3], wanted[:3, :3], atol=.001), (group, side, bone, phase, 'rotation')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--beast-dir', type=Path, default=ROOT / 'xbase_animkna')
    args = parser.parse_args()
    for bank, count in (('requiem_intoxication.kf', 19), ('requiem_intoxication_strafe.kf', 4)):
        check(ROOT / 'xbase_anim' / bank, args.beast_dir / bank, count)
    print('PASS: both arms and fingers in all 23 exported intoxication groups, including mirrored turns and strafes')
