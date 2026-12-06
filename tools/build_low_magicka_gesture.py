"""Fit the authored Kimodo temple touch to the three neutral third-person rigs."""
import argparse
import json
from pathlib import Path

import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation, Slerp

from bake_furniture_contacts import fit_pose_targets, rig_fk
from build_ground_carry import BODIES, append_frame
from build_kimodo_run_animation import CHANGE, align
from build_surface_swim import ROOT, animation_keys, encode_sequence, read_kf, rotate_joint, sample, tracks

GROUP = 'requiemlowmagicka'
WRIST = 'Bip01 R Hand'
ELBOW = 'Bip01 R Forearm'
SHOULDER = 'Bip01 R UpperArm'
HEAD = 'Bip01 Head'


def smoothstep(x):
    x = float(np.clip(x, 0, 1))
    return x*x*(3-2*x)


def build(meshes, rig, captured):
    source = 'xbase_animkna.kf' if rig == 'xbase_animkna' else 'xbase_anim.kf'
    native = read_kf((meshes/source).read_bytes())
    stamp = animation_keys(native)['idle: start']
    rest = {n: sample(ch, stamp)[:2] for n, ch in tracks(native).items() if n.startswith('Bip01')}
    bones = json.loads((ROOT/'docs/assets'/BODIES[rig]).read_text())['bones']
    fk = rig_fk(bones)
    base = fk(rest)
    wrist = base[WRIST][:3, 3]
    elbow = base[ELBOW][:3, 3]
    neutral_hand = base[WRIST][:3, :3]
    finger = base['Bip01 R Finger11'][:3, 3]
    finger_base = base['Bip01 R Finger1'][:3, 3]
    # Continue the distal phalanx to the pad, which has no native end bone.
    pad = neutral_hand.T @ (finger + .75*(finger-finger_base) - wrist)
    upright = Rotation.from_euler('x', 165, degrees=True).as_matrix() @ neutral_hand
    contact_hand = align(upright @ pad, np.array([-.28, -.17, 1.])) @ upright
    hand_curve = Slerp([0, 1], Rotation.from_matrix([neutral_hand, contact_hand]))
    rows = {}
    raw_hand, raw_elbow = (gaussian_filter1d(captured[j] @ CHANGE.T, 2.0, axis=0)
                           for j in ('RightHand', 'RightForeArm'))
    plateau = raw_hand[50:91].mean(axis=0)
    # Reverse the same lift on recovery so threshold changes can reverse mid-gesture.
    times = np.arange(61)/30
    source_frames = np.interp(times, [0, 1.85, 2], [0, 40, 50])
    lift_poses = []
    for t, f in zip(times, source_frames):
        pose = {n: list(v) for n, v in rest.items()}
        hand, pole = [np.array([np.interp(f, np.arange(len(path)), c) for c in path.T])
                      for path in (raw_hand, raw_elbow)]
        lift = np.clip((hand[2]-raw_hand[0, 2])/(plateau[2]-raw_hand[0, 2]), 0, 1)
        weight = smoothstep(lift)
        # Distribute a small pitch above the hips; feet retain their idle transforms.
        for n, degrees in [('Bip01 Spine1', 2.), ('Bip01 Spine2', 2.), (HEAD, 5.)]:
            world = fk(pose)
            rotate_joint(pose[n], world[bones[n]['parent']], np.array([-1., 0, 0]), np.deg2rad(degrees)*weight)
        world = fk(pose)
        head = world[HEAD]
        temple = head[:3, 3] + head[:3, :3] @ [9.6, 3.5, -5.9]
        rotation = hand_curve(weight).as_matrix()
        target = (1-lift)*world[WRIST][:3, 3] + lift*(temple-contact_hand@pad)
        # Keep the source approach arc in front of the chest, then settle the pad.
        residual = hand - ((1-lift)*raw_hand[0] + lift*plateau)
        arc = smoothstep(t/.35)*(1-smoothstep((lift-.78)/.2))
        target += residual*np.array([25., 45., 9.])*arc
        elbow_pole = elbow + (pole-raw_elbow[0])*np.array([33., 45., 50.])
        # Blend pole toward the anatomical low elbow as the fingers settle.
        elbow_pole = (1-weight)*elbow_pole + weight*(world[SHOULDER][:3,3] + [4., 12., -16.])
        pose, _ = fit_pose_targets(pose, bones, fk, {WRIST: target}, {WRIST: elbow_pole})
        # Set the palm orientation after the elbow solve to preserve the fingertip target.
        relative = fk(pose)[ELBOW][:3,:3].T @ rotation
        pose[WRIST][0] = Rotation.from_matrix(relative).as_quat()[[3,0,1,2]]
        if t < .3:
            blend = smoothstep(t/.3)
            for n in (SHOULDER, ELBOW, WRIST):
                q = Rotation.from_quat(np.array([rest[n][0], pose[n][0]])[:,[1,2,3,0]])
                pose[n][0] = Slerp([0,1],q)(blend).as_quat()[[3,0,1,2]]
        lift_poses.append(pose)
        append_frame(rows, t, pose)
    for t, pose in zip(times + 3., reversed(lift_poses)):
        append_frame(rows, t, pose)
    return encode_sequence(rows, [(0., GROUP+': start'), (2., GROUP+': loop start'),
                                  (3., GROUP+': loop stop'), (5., GROUP+': stop')])


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes', type=Path)
    args = parser.parse_args()
    with np.load(ROOT/'tools/animation_assets/low_magicka/right_arm.npz') as take:
        for rig in BODIES:
            path = ROOT/'Animations'/rig/'requiem_low_magicka.kf'
            path.write_bytes(build(args.meshes, rig, take))
