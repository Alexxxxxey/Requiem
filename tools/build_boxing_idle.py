"""Build the empty-handed one-hand idle and the boxing guard transitions."""
import argparse
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

from bake_furniture_contacts import rig_fk
from build_bed_animation import aim, inverse, mul, turn, unit
from build_casting_animation import arm_pose, reference_pose
from build_ground_carry import BODIES
from build_kimodo_run_animation import build as retarget
from build_offhand_throw_animation import animation_keys, read_kf, tracks
from build_surface_swim import ROOT, direction_frame, encode_sequence, sample

CAPTURE = ROOT / 'tools/animation_assets/boxing_idle'


def raised_boxing_guard(stock, rig, rest, standing):
    """Fit the captured leading and trailing arms to the one-hand stance."""
    skeleton = json.loads((CAPTURE / 'skeleton.json').read_text())
    body = json.loads((ROOT / 'docs/assets' / BODIES[rig]).read_text())
    native_rig = 'xbase_animkna' if rig == 'xbase_animkna' else 'xbase_anim'
    profile = dict(motionKind='furniture', animationGroup='idlehh', timingMode='source',
                   targetRig=native_rig, sampleFps=skeleton['fps'], trunkLeanDegrees=0,
                   spineLeanDegrees=12,
                   neckLeanDegrees=0, headLeanDegrees=0, footOutwardDegrees=0,
                   footYawCorrectionStrength=0, footYawCorrectionMaxDegrees=0,
                   poseRefinementsEnabled=False, fingerReferenceGroup='idlehh', groundPercentile=0)
    with np.load(CAPTURE / 'motion.npz') as motion:
        clip, _ = retarget(motion, skeleton, body, stock, 0, len(motion['posed_joints']) - 1, profile)
    fk = rig_fk(body['bones'])
    captured = fk({name: sample(track, 0)[:2] for name, track in tracks(read_kf(clip)).items()})
    current = fk({name: pose[:2] for name, pose in standing.items()})
    def quaternion(matrix):
        return Rotation.from_matrix(matrix).as_quat()[[3, 0, 1, 2]]
    reference = {name: (matrix[:3, 3], quaternion(matrix[:3, :3])) for name, matrix in current.items()}
    raised = {}
    for side, opposite in (('L', 'R'), ('R', 'L')):
        prefix = 'Bip01 ' + side + ' '
        arm, elbow, hand = (prefix + part for part in ('UpperArm', 'Forearm', 'Hand'))
        # The sword idle leads with the opposite shoulder to Boxing.fbx.
        # Reflect the captured head-relative contacts, keeping the live clavicles.
        def target(joint):
            point = captured['Bip01 ' + opposite + ' ' + joint][:3, 3]
            return current['Bip01 Head'][:3, 3] + (point - captured['Bip01 Head'][:3, 3]) * (-1, 1, 1)
        shoulder = reference[arm][0]
        wrist = target('Hand') + (0., 0., 3.5)  # Knuckles level with the chin.
        solved = arm_pose(rest, reference, side, wrist - shoulder, 0,
                          elbow_pole=tuple(target('Forearm') - shoulder))
        offset, neutral = rest[hand]
        straight = unit(mul(aim(turn(neutral, (1, 0, 0)), unit(offset)), neutral))
        forward = turn(solved[elbow], offset)
        palm = direction_frame(forward, (0., -1., 0.))
        forearm = palm @ Rotation.from_quat(np.asarray(straight)[[1, 2, 3, 0]]).as_matrix().T
        raised[prefix + 'Clavicle'] = standing[prefix + 'Clavicle'][0]
        raised[arm] = mul(inverse(reference[prefix + 'Clavicle'][1]), solved[arm])
        raised[elbow] = mul(inverse(solved[arm]), quaternion(forearm))
        raised[hand] = straight
    return raised


def build_idle(meshes, rig):
    from build_guard_animation import fist_finger_rotation
    source = 'xbase_animkna.kf' if rig == 'xbase_animkna' else 'xbase_anim.kf'
    stock = (meshes / source).read_bytes()
    rest, _, _ = reference_pose(stock)
    donor = read_kf((ROOT / 'Animations' / rig / 'requiem_ground_carry.kf').read_bytes())
    keys = animation_keys(donor)
    start, stop = (keys['requiemgroundidle: ' + mark] for mark in ('loop start', 'loop stop'))
    duration = stop - start
    from build_fist_gaits import free_arm_keys, source as motion_source
    channels = tracks(donor)
    idle = {n: sample(track, start) for n, track in channels.items()}
    right = free_arm_keys(channels, keys, 'requiemgroundidle', idle, motion_source(meshes / source))
    rows = {}
    for name, track in channels.items():
        if not name.startswith('Bip01'):
            continue
        rows[name] = []
        for index, (kind, knots) in enumerate(track):
            if index == 0 and 'Finger' in name:
                q = fist_finger_rotation(rest, name, name.split()[1])
                clipped = [(0., q, ())]
            elif index == 0 and name in right:
                clipped = right[name]
            elif knots:
                assert kind == 1
                first, last = sample(track, start)[index], sample(track, stop)[index]
                clipped = [(0., first, ())]
                clipped.extend((t - start, value, ()) for t, value, _ in knots if start < t < stop)
                clipped.append((duration, last, ()))
            else:
                clipped = []
            rows[name].append(clipped)
    return encode_sequence(rows, [(0., 'idlehh: start'), (0., 'idlehh: loop start'),
                                  (duration, 'idlehh: loop stop'), (duration, 'idlehh: stop')])


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes', type=Path)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    for rig in BODIES:
        path = ROOT / 'Animations' / rig / 'requiem_boxing_idle.kf'
        data = build_idle(args.meshes, rig)
        if args.check:
            if data != path.read_bytes():
                raise SystemExit(f'Stale animation bank: {path}')
        else:
            path.write_bytes(data)
        print(rig, len(data))
