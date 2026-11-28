"""Build the walking jump and short vertical-hop landing from the installed Robert clips."""
import argparse
import json

import numpy as np
from scipy.spatial.transform import Rotation

from bake_furniture_contacts import fit_pose_targets, rig_fk
from bed_sleep_study import ease, mix, sample_pose
from build_bed_animation import encode_sequence
from build_kimodo_run_animation import ROOT, row_foot_floor
from build_movement_transitions import pose_rows
from build_offhand_throw_animation import animation_keys, read_kf, tracks

BANK = ROOT / 'Animations/xbase_anim'
MARKERS = ('start', 'apex', 'land', 'stop')


def source(kind, group):
    parsed = read_kf((BANK / f'zz_requiem_{kind}_jump.kf').read_bytes())
    keys = animation_keys(parsed)
    return tracks(parsed), [keys[f'{group}: {key}'] for key in MARKERS]


def walking_jump(body, standing, running):
    quiet, stationary_times = standing
    stride, running_times = running
    rest = sample_pose(quiet, stationary_times[-1])
    times = np.array([0, 7, 14, 20]) / 30
    samples = []
    for t in np.linspace(0, times[-1], 41):
        pose = sample_pose(quiet, np.interp(t, times, stationary_times))
        run = sample_pose(stride, np.interp(t, times, running_times))
        for bone, channels in pose.items():
            leg = bone.endswith(('Thigh', 'Calf', 'Foot'))
            arm = bone.endswith(('Clavicle', 'UpperArm', 'Forearm', 'Hand'))
            for axis, value in enumerate(channels):
                if value is None:
                    continue
                value = mix(value, run[bone][axis], .50 if leg else .30, axis == 0)
                if arm:
                    value = mix(value, rest[bone][axis], .50, axis == 0)
                channels[axis] = value
        samples.append((t, pose))
    # Keep the tucked feet in flight; calibrate support only at departure/contact.
    rows = pose_rows(samples)
    sample_times = [t for t, _ in samples]
    floors = row_foot_floor(body, rows, sample_times)
    heights = rows['Bip01'][1]
    for i, (t, (_, _, z), extra) in enumerate(heights):
        weight = np.interp(t, times, [1., 0., 1., 1.])
        heights[i] = (t, (0., 0., z-floors[i]*ease(weight)), extra)
    keys = [(t, 'requiemjumpwalk: '+name) for t, name in zip(times, MARKERS)]
    return encode_sequence(rows, keys)


def standing_recovery(body, standing):
    channels, (_, _, land, stop) = standing
    bones = body['bones']
    fk = rig_fk(bones)
    # The left sole contacts first. Let the right foot descend into its own
    # footprint; hold each planted ankle while the pelvis absorbs the impact.
    anchors = {'Bip01 L Foot': land, 'Bip01 R Foot': 18.5/30}
    contacts = {bone: fk(sample_pose(channels, t))[bone] for bone, t in anchors.items()}
    samples = []
    for t in np.linspace(land, stop, 27):
        pose = sample_pose(channels, t)
        world = fk(pose)
        targets, rotations = {}, {}
        for foot, anchor in anchors.items():
            weight = float(ease((t-anchor)*30+1))
            targets[foot] = mix(world[foot][:3, 3], contacts[foot][:3, 3], weight)
            q = Rotation.from_matrix(world[foot][:3, :3]).as_quat()
            anchor_q = Rotation.from_matrix(contacts[foot][:3, :3]).as_quat()
            rotations[foot] = Rotation.from_quat(mix(q, anchor_q, weight, True)).as_matrix()
        pose, _ = fit_pose_targets(pose, bones, fk, targets, anatomical=True)
        fitted = fk(pose)
        for foot, rotation in rotations.items():
            parent = fitted[bones[foot]['parent']][:3, :3]
            pose[foot][0] = Rotation.from_matrix(parent.T @ rotation).as_quat(scalar_first=True)
        samples.append((t-land, pose))
    rows = pose_rows(samples)
    floors = row_foot_floor(body, rows, [t for t, _ in samples])
    heights = rows['Bip01'][1]
    rows['Bip01'][1] = [(t, (0., 0., z-floor), extra)
                         for (t, (_, _, z), extra), floor in zip(heights, floors)]
    return encode_sequence(rows, [(0., 'rqlandlight: start'), (stop-land, 'rqlandlight: stop')])


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    rig = json.loads((ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json').read_text())
    standing = source('standing', 'requiemjumpstanding')
    outputs = {'walking_jump': walking_jump(rig, standing, source('running', 'requiemjumpforward')),
               'light_landing': standing_recovery(rig, standing)}
    for name, raw in outputs.items():
        path = BANK / f'zz_requiem_{name}.kf'
        if args.check:
            assert path.read_bytes() == raw, f'{path} differs from its sources'
        else:
            path.write_bytes(raw)
