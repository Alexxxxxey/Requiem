"""Fit intoxicated poses over each rig's fixed-facing lateral foot contacts."""
import argparse
import json
from pathlib import Path

import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.spatial.transform import Rotation

from bake_furniture_contacts import fit_pose_targets, rig_fk
from bed_sleep_study import sample_pose
from build_bed_animation import encode_sequence
from build_female_locomotion_pack import compose
from build_intoxication_animation import BASE, PELVIS, RIGS, ROOT
from build_movement_transitions import pose_rows
from build_offhand_throw_animation import animation_keys, read_kf, tracks


def cycle(bank, group):
    keys = animation_keys(bank)
    start, end = (keys[group + ': loop ' + which] for which in ('start', 'stop'))
    contacts = {}
    for kind, value in bank:
        if kind == 'NiTextKeyExtraData':
            for time, lines in value[2]:
                if start <= time <= end:
                    for key in lines.lower().splitlines():
                        if key in ('soundgen: left', 'soundgen: right'):
                            contacts[key.split()[-1]] = (time - start) / (end - start)
    return start, end - start, contacts


def quaternion(matrix):
    return Rotation.from_matrix(matrix).as_quat(scalar_first=True)


def make_clip(rig, native, captured, speed, side):
    group = speed + side
    native_start, native_period, steps = cycle(native, group)
    captured_group = 'requiemdrunk' + ('walk' if speed == 'walk' else 'runforward')
    drunk_start, drunk_period, sways = cycle(captured, captured_group)
    native_channels = {n: ch for n, ch in tracks(native).items() if n in rig and n.startswith('Bip01')}
    drunk_channels = tracks(captured)
    # Align the uneven captured footfalls with the planted feet of the strafe.
    # Continue one step past either end for identical spline tangents at the seam.
    opposite = 'right' if side == 'left' else 'left'
    half = (sways[side] - sways[opposite]) % 1
    foot_phase = steps[side]
    warp = PchipInterpolator([half-1, 0, half, 1, 1+half], [foot_phase-1, 0, foot_phase, 1, 1+foot_phase])
    fk = rig_fk(rig)
    phases = np.linspace(0, 1, 91)
    drunk = [sample_pose(drunk_channels, drunk_start + drunk_period*((sways[opposite]+p) % 1)) for p in phases]
    worlds = [fk(pose) for pose in drunk]
    hips = np.array([world[PELVIS][:3, 3] - world[BASE][:3, 3] for world in worlds])
    centered = hips - hips[:-1].mean(axis=0)
    rotations = Rotation.from_matrix(np.array([world[PELVIS][:3, :3] for world in worlds]))
    tilt = rotations * rotations[:-1].mean().inv()
    samples = []
    feet = ['Bip01 L Foot', 'Bip01 R Foot']
    origin = np.array(sample_pose(native_channels, native_start)[BASE][1])
    finish = np.array(sample_pose(native_channels, native_start+native_period)[BASE][1])
    duration = abs(finish[0]-origin[0]) / (100 if speed == 'walk' else 160)
    for i, phase in enumerate(phases):
        pose = sample_pose(native_channels, native_start + native_period*warp(phase))
        pose[BASE][1] = np.array(pose[BASE][1]) - [*origin[:2], 0]
        reference = fk(pose)
        carrier = reference[BASE][:3, :3]
        pelvis = reference[PELVIS]
        offset = np.clip(centered[i], -5, 5)*.6 - [0, 0, 3]
        pose[PELVIS] = [
            quaternion(carrier.T @ tilt[i].as_matrix() @ pelvis[:3, :3]),
            carrier.T @ (pelvis[:3, 3] + offset - reference[BASE][:3, 3]),
        ]
        for bone in drunk[i]:
            if bone in pose and any(part in bone for part in ('Spine', 'Neck', 'Head', 'Clavicle', 'Arm', 'Forearm', 'Hand', 'Finger')):
                pose[bone] = drunk[i][bone]
        targets = {foot: reference[foot][:3, 3] for foot in feet}
        poles = {foot: reference[rig[foot]['parent']][:3, 3] for foot in feet}
        pose, _ = fit_pose_targets(pose, rig, fk, targets, poles=poles)
        fitted = fk(pose)
        for foot in feet:
            parent = rig[foot]['parent']
            pose[foot][0] = quaternion(fitted[parent][:3, :3].T @ reference[foot][:3, :3])
            assert np.linalg.norm(fitted[foot][:3, 3] - targets[foot]) < 1.0, (group, phase, foot)
        samples.append((phase*duration, pose))
    # Stock start/stop transforms can differ slightly. Close the pose exactly
    # and keep only accumulated sideways travel between identical foot plants.
    last = dict(samples[0][1])
    last[BASE] = [last[BASE][0], last[BASE][1] + [finish[0]-origin[0], 0, 0]]
    samples[-1] = (duration, last)
    name = 'requiemdrunk'+group
    keys = [(0, name+': start'), (0, name+': loop start'),
            (half*duration, 'SoundGen: '+side.title()), (duration, 'SoundGen: '+opposite.title()),
            (duration, name+': loop stop'), (duration, name+': stop')]
    return encode_sequence(pose_rows(samples), keys)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--stock-dir', type=Path, required=True, help='directory with original xbase_anim and xbase_animkna KF files')
    args = parser.parse_args()
    for skeleton in ('xbase_anim', 'xbase_animkna'):
        rig = json.loads((RIGS/(skeleton+'.json')).read_text())['bones']
        output = ROOT/'Animations'/skeleton
        native = read_kf((args.stock_dir/(skeleton+'.kf')).read_bytes())
        captured = read_kf((output/'requiem_intoxication.kf').read_bytes())
        clips = [make_clip(rig, native, captured, speed, side)
                 for speed in ('walk', 'run') for side in ('left', 'right')]
        (output/'requiem_intoxication_strafe.kf').write_bytes(compose(clips, .125))
        print(skeleton, 'four fitted strafe loops')
