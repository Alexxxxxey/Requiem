"""Check the side-sitting wrist turn and hand placement on the exported KF."""
import argparse
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

from bake_furniture_contacts import rig_fk
from test_sleep_variants import sampler

ROOT = Path(__file__).resolve().parents[1]
BANK = ROOT / 'Animations/xbase_anim/requiem_cushion_sidefold.kf'
RIG = ROOT / 'docs/assets/sleep_motion_20261120/rigs/xbase_anim.json'


def max_step(rotations):
    rotations = np.asarray(rotations)
    relative = rotations[1:] @ rotations[:-1].transpose(0, 2, 1)
    return float(np.degrees(Rotation.from_matrix(relative).magnitude()).max())


def check(bank):
    rig = json.loads(RIG.read_text())['bones']
    forward_kinematics = rig_fk(rig)
    channels, keys, sample = sampler(bank.read_bytes())
    for height in (15, 30):
        group = f'requiemcushionsidefold{height}'
        start = keys[group + ': start']
        end = keys[group + ': stop']
        frames = np.arange(round((end - start) * 30) + 1)
        world = []
        for frame in frames:
            time = start + frame / 30
            pose = {name: (sample(name, 0, time), sample(name, 1, time))
                    for name in channels if name in rig}
            world.append(forward_kinematics(pose))

        for side in ('L', 'R'):
            forearm, hand = (f'Bip01 {side} {part}' for part in ('Forearm', 'Hand'))
            arm_rotation = np.array([w[forearm][:3, :3] for w in world])
            hand_rotation = np.array([w[hand][:3, :3] for w in world])
            wrist_rotation = arm_rotation.transpose(0, 2, 1) @ hand_rotation
            # The old planted wrist almost hid a 165-degree forearm flip in world space.
            for joint, track in [('forearm', arm_rotation), ('wrist', wrist_rotation)]:
                step = max_step(track)
                assert step < 15, (group, side, joint, step)

        # The palm should follow the thigh as it folds. The earlier wrist went
        # beyond the knee and held still in the air while the knee moved away.
        loop_stop = round((keys[group + ': loop stop'] - start) * 30)
        for frame in range(40, loop_stop + 1):
            w = world[frame]
            hip, knee, wrist, finger = (w['Bip01 R ' + name][:3, 3]
                                       for name in ('Thigh', 'Calf', 'Hand', 'Finger21'))
            palm = wrist + 0.45 * (finger - wrist)
            thigh = knee - hip
            along = (palm - hip) @ thigh / (thigh @ thigh)
            assert 0.25 < along < 1, (group, frame, 'palm outside thigh', along)
            distance = np.linalg.norm(palm - (hip + along * thigh))
            assert distance < 15, (group, frame, 'palm away from thigh', distance)
        print(f'PASS {group}: both wrist turns and right-hand placement')


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--bank', type=Path, default=BANK)
    check(cli.parse_args().bank)
