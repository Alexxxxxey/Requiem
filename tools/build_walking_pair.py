"""Install the fitted female forward Walk and restore the common bank's native Walk."""
import argparse
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

from audit_kimodo_run_width import REFERENCE, multiply, rigid_inverse, sample_world
from build_bed_animation import encode_sequence
from build_kimodo_run_animation import ROOT, align, build
from build_offhand_throw_animation import animation_keys, read_kf, tracks

SOURCE = ROOT / 'docs/assets/mixamo_walking_20261120'
PROFILE = ROOT / 'tools/animation_assets/mixamo_walking_trial.json'
WALK_FILE = 'zz_requiem_walk.kf'


def fit_walk_arms(data, rig, settings):
    """Balance each arm against the opposite half-step, keeping its original twist."""
    parsed = read_kf(data)
    channels = tracks(parsed)
    keys = animation_keys(parsed)
    start, stop = (keys['walkforward: ' + key] for key in ('loop start', 'loop stop'))
    assert start == 0 and stop > 0
    rows = {name: [list(ch[1]) for ch in parts] for name, parts in channels.items()}
    bind = {name: row['world'] for name, row in rig.items()}
    local = {name: multiply(rigid_inverse(bind[row['parent']]), bind[name])
             if row['parent'] else bind[name] for name, row in rig.items()}
    weight = settings['oppositeSwingWeight']
    angle = np.radians(settings['forearmInwardDegrees'])
    assert 0 <= weight <= .5

    def pose(time):
        return {n: np.asarray(m) for n, m in sample_world(rig, local, channels, time, matrices=True).items()}

    for i, (time, _, _) in enumerate(rows['Bip01 L UpperArm'][0]):
        world = pose(time)
        opposite = pose((time + stop / 2) % stop)
        up = world['Bip01 Neck'][:3, 3] - world['Bip01 Spine2'][:3, 3]
        width = world['Bip01 R Clavicle'][:3, 3] - world['Bip01 L Clavicle'][:3, 3]
        forward = np.cross(up, width)
        forward /= np.linalg.norm(forward)
        for side, other, sign in [('L', 'R', -1), ('R', 'L', 1)]:
            prefix, mirror = 'Bip01 ' + side + ' ', 'Bip01 ' + other + ' '
            parent = world[rig[prefix + 'UpperArm']['parent']][:3, :3]
            for part, child in [('UpperArm', 'Forearm'), ('Forearm', 'Hand')]:
                bone = prefix + part
                direction = world[prefix + child][:3, 3] - world[bone][:3, 3]
                reflected = opposite[mirror + child][:3, 3] - opposite[mirror + part][:3, 3]
                reflected[0] *= -1  # Actor X is lateral in this straight forward clip.
                target = direction + weight * (reflected - direction)
                if part == 'Forearm':
                    target = Rotation.from_rotvec(sign * angle * forward).apply(target)
                fitted = align(direction, target) @ world[bone][:3, :3]
                q = Rotation.from_matrix(parent.T @ fitted).as_quat()[[3, 0, 1, 2]]
                stamp, original, extra = rows[bone][0][i]
                assert stamp == time
                if q @ original < 0:
                    q *= -1
                rows[bone][0][i] = (time, tuple(q), extra)
                parent = fitted
    text = next(block[2] for kind, block in parsed if kind == 'NiTextKeyExtraData')
    return encode_sequence(rows, text)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--vanilla', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True, help='Destination Animations directory')
    args = parser.parse_args()
    motion = np.load(SOURCE / 'motion.npz')
    skeleton = json.loads((SOURCE / 'skeleton.json').read_text())
    body = json.loads(REFERENCE.read_text())
    vanilla = args.vanilla.read_bytes()
    profile = json.loads(PROFILE.read_text())
    shared, _ = build(motion, skeleton, body, vanilla, art=profile)
    female = fit_walk_arms(shared, body['bones'], profile['forwardWalkFit'])
    destination = args.output / 'xbase_anim_female' / WALK_FILE
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_bytes(female)
    # Also handle rebuilding into a directory that contains the previous trial.
    (args.output / 'xbase_anim' / WALK_FILE).unlink(missing_ok=True)
