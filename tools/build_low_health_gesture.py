"""Fit Kimodo's left-handed abdomen hold to the native standing pose and limb lengths."""
import argparse
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation, Slerp

from bake_furniture_contacts import fit_pose_targets, rig_fk
from build_ground_carry import BODIES, append_frame
from build_kimodo_run_animation import CHANGE
from build_swim_thrust import without_wrist_roll
from build_low_magicka_gesture import smoothstep
from build_surface_swim import ROOT, animation_keys, encode_sequence, local_matrix, read_kf, rotate_joint, sample, tracks, unit

GROUP = 'requiemlowhealth'
WRIST = 'Bip01 L Hand'
ELBOW = 'Bip01 L Forearm'
SHOULDER = 'Bip01 L UpperArm'


def hand_basis(length, across):
    length = length / np.linalg.norm(length)
    normal = np.cross(length, across)
    normal /= np.linalg.norm(normal)
    return np.column_stack((length, np.cross(normal, length), normal))


def build(meshes, rig, take):
    source = 'xbase_animkna.kf' if rig == 'xbase_animkna' else 'xbase_anim.kf'
    bank = read_kf((meshes/source).read_bytes())
    stamp = animation_keys(bank)['idle: start']
    rest = {n: sample(c, stamp)[:2] for n, c in tracks(bank).items() if n.startswith('Bip01')}
    bones = json.loads((ROOT/'docs/assets'/BODIES[rig]).read_text())['bones']
    fk = rig_fk(bones)
    base = fk(rest)
    wrist = base[WRIST][:3, 3]
    index = base['Bip01 L Finger1'][:3, 3]
    outer = base['Bip01 L Finger2'][:3, 3]
    hand = base[WRIST][:3, :3]
    knuckles = (index + outer)/2
    source_basis = hand_basis(knuckles-wrist, index-outer)
    # Centre of the palm between the carpus and the knuckles.
    palm = hand.T @ (.64*(knuckles-wrist))
    sample_pose = {n: np.mean(take[n][24:72], axis=0) @ CHANGE.T for n in take}
    fingers = (sample_pose['LeftHandIndex1'] + sample_pose['LeftHandPinky1'])/2 - sample_pose['LeftHand']
    # Follow the Robert abdominal wall across the waist; remove the inward
    # component of the raw take, which otherwise drives the fingers into the skin.
    fingers[1] = .10*fingers[0]
    fingers[2] = -.28*fingers[0]  # Fingers slope toward the opposite hip.
    grip = hand_basis(fingers, sample_pose['LeftHandIndex1']-sample_pose['LeftHandPinky1']) @ source_basis.T @ hand
    orient = Slerp([0, 1], Rotation.from_matrix([hand, grip]))
    knuckle_direction = unit(grip @ palm)
    forearm_length = np.linalg.norm(wrist-base[ELBOW][:3,3])
    forearm_axis = unit(rest[WRIST][1])
    neutral_wrist = local_matrix(rest[WRIST])[:3,:3]
    head = sample_pose['Head']-sample_pose['Hips']
    bend = np.degrees(np.arctan2(head[1], head[2])) * 1.8
    # Localise the contact to the spine so the palm follows the folding belly.
    belly = 'Bip01 Spine1'
    female = rig == 'xbase_anim_female'
    front_depth = 10.16 if female else 10.48
    # The skinned belly moves relative to Spine1 as the ribcage rises.
    belly_expansion = .62 if female else .33
    rest_contact = base[belly][:3, 3] + [-1.4, front_depth, -2.0]
    contact = np.linalg.solve(base[belly], np.r_[rest_contact,1.])
    rows, entry = {}, []
    times = np.arange(61)/30
    def pose_at(w, breath):
        pose = {n:list(v) for n,v in rest.items()}
        for joint, share, opening in ((belly,.57,3.), ('Bip01 Spine2',.43,6.), ('Bip01 Head',.22,1.5)):
            world = fk(pose)
            parent = world[bones[joint]['parent']]
            rotate_joint(pose[joint], parent, np.array([-1.,0.,0.]), np.deg2rad(bend*share*w-opening*breath))
            if joint == 'Bip01 Spine2':
                pose[joint][1] = np.asarray(pose[joint][1]) + parent[:3,:3].T @ [0., .95*breath, .95*breath]
        world = fk(pose)
        target = (world[belly]@contact)[:3]-grip@palm
        target[1] += belly_expansion*breath
        target = (1-w)*world[WRIST][:3,3] + w*target
        target[1] += 5.5*4*w*(1-w)
        elbow_pole = (1-w)*world[ELBOW][:3,3] + w*(target-forearm_length*knuckle_direction)
        pose, _ = fit_pose_targets(pose, bones, fk, {WRIST:target}, {WRIST:elbow_pole})
        desired_wrist = fk(pose)[ELBOW][:3,:3].T @ orient(w).as_matrix()
        # Pronation belongs to the forearm. Transfer its axial component
        # upstream while leaving the wrist position and palm orientation intact.
        wrist_local = without_wrist_roll(desired_wrist, neutral_wrist, forearm_axis)
        forearm = local_matrix(pose[ELBOW])[:3,:3] @ desired_wrist @ wrist_local.T
        pose[ELBOW][0] = Rotation.from_matrix(forearm).as_quat()[[3,0,1,2]]
        pose[WRIST][0] = Rotation.from_matrix(wrist_local).as_quat()[[3,0,1,2]]
        return pose

    for t in times:
        pose = pose_at(smoothstep(t/2.), 0.)
        entry.append(pose)
        append_frame(rows,t,pose)
    # A faster intake and a long exhale, both easing to zero velocity at the ends.
    inhale, cycle = 1.1, 2.8
    for t in np.arange(1, round(cycle*30))/30:
        breath = smoothstep(t/inhale if t <= inhale else (cycle-t)/(cycle-inhale))
        append_frame(rows,2.+t,pose_at(1.,breath))
    release = 2.+cycle
    for t, pose in zip(times+release, reversed(entry)):
        append_frame(rows,t,pose)
    return encode_sequence(rows, [(0.,GROUP+': start'), (2.,GROUP+': loop start'),
                                  (release,GROUP+': loop stop'), (release+2.,GROUP+': stop')])


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes', type=Path)
    args = parser.parse_args()
    with np.load(ROOT/'tools/animation_assets/low_health/abdomen.npz') as take:
        for rig in BODIES:
            (ROOT/'Animations'/rig/'requiem_low_health.kf').write_bytes(build(args.meshes,rig,take))
