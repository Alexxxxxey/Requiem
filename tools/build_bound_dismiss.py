"""Bake the side sweep sampled from Disarmed.fbx into the native weapon grips.

Pass a directory with the extracted vanilla humanoid, beast and FP base KFs.
Only joint positions from the sweep are needed (FBX centimetres, +Y up, +Z
forward). The shoulder-relative samples include the original body follow-through.
"""
import argparse
import json
from pathlib import Path

import numpy as np

from build_dive_swim_transition import interpolate
from build_kimodo_run_animation import align
from build_ground_carry import append_frame
from build_offhand_throw_animation import OUTPUTS
from build_surface_swim import (CHAIN, ROOT, TO_NATIVE, aim_limb, animation_keys,
                                direction_frame, encode_sequence, local_matrix,
                                matrix_quaternion, read_kf, sample, tracks)

SOURCE = ROOT / 'tools/animation_assets/bound_dismiss.json'
GROUPS = {'weapononehand': 'one', 'weapontwohand': 'two', 'weapontwowide': 'wide', 'bowandarrow': 'bow'}


def smooth(value):
    t = np.clip(value, 0, 1)
    return t*t*(3-2*t)


def build(rig, native, capture):
    rows, keys = {}, []
    bow = read_kf((ROOT/'Animations'/rig/'requiem_bow.kf').read_bytes())
    channels, times = tracks(native), animation_keys(native)
    fps = capture['fps']
    for index, (native_group, suffix) in enumerate(GROUPS.items()):
        group = 'rqbounddismiss'+suffix
        left = suffix == 'bow'
        side = 'L' if left else 'R'
        origin = index*2.
        start = times[native_group+': unequip start']
        ready = {n:sample(c,start) for n,c in channels.items()}
        if left:
            bow_start = animation_keys(bow)['bowandarrow: unequip start']
            ready.update({n:sample(c,bow_start) for n,c in tracks(bow).items()})
        empty = {n:sample(c,times['idle: start']) for n,c in channels.items()}
        arm = ['Bip01 '+side+' '+part for part in ('Clavicle','UpperArm','Forearm','Hand')]
        names = [n for n in ready if n.startswith(('Bip01 L ', 'Bip01 R '))
                 and n.split(' ',2)[2].startswith(('Clavicle','UpperArm','Forearm','Hand','Finger'))]
        # All groups share this bank. The one-hand runtime mask leaves the
        # shield arm with its normal owner. Two-handed grips relax that arm.
        socket = 'Weapon Bone Left' if left else 'Weapon Bone'
        if socket in ready:
            names.append(socket)
        neck = np.eye(4)
        for n in CHAIN[:-1]:
            neck = neck @ local_matrix(empty[n])
        frames = np.asarray(capture['frames']) @ TO_NATIVE.T
        if left:
            frames[:,:,0] *= -1
        wrist_basis = None
        lead = 4
        finish = lead + len(frames)-1 + 6
        for tick in range(finish+1):
            t = tick/fps
            frame = min(max(tick-lead, 0), len(frames)-1)
            shoulder, upper, elbow, hand, index_base, pinky = frames[frame]
            pose = {n:ready[n].copy() for n in names}
            clavicle = local_matrix(ready[arm[0]])
            root = neck @ clavicle
            shoulder_turn = align(root[:3,:3] @ ready[arm[1]][1], upper-shoulder)
            root[:3,:3] = shoulder_turn @ root[:3,:3]
            pose[arm[0]][0] = matrix_quaternion((neck[:3,:3].T @ root[:3,:3]).ravel())
            fore_basis = aim_limb(pose, arm[1:], root, elbow-upper, hand-elbow)
            palm = direction_frame((index_base+pinky)/2-hand, index_base-pinky)
            if wrist_basis is None:
                wrist_basis = palm.T @ fore_basis @ local_matrix(ready[arm[-1]])[:3,:3]
            pose[arm[-1]][0] = matrix_quaternion((fore_basis.T @ palm @ wrist_basis).ravel())
            for n in names:
                if n == socket:
                    continue
                q = pose[n][0]
                if n in arm:
                    q = interpolate(ready[n][0], q, smooth(tick/lead), quaternion=True)
                    relax = smooth((tick-(lead+12))/(finish-lead-12))
                elif n.startswith('Bip01 '+side+' Finger'):
                    relax = smooth((frame-(capture['releaseFrame']-capture['firstFrame'])+2)/4)
                else:
                    relax = smooth(tick/(lead+4))
                pose[n][0] = interpolate(q, empty[n][0], relax, quaternion=True)
            append_frame(rows, origin+t, pose)
        release = (lead+capture['releaseFrame']-capture['firstFrame'])/fps
        keys.extend([(origin,group+': start'),(origin+release,group+': release'),(origin+finish/fps,group+': stop')])
    return encode_sequence(rows,keys)


def check_release(data, native):
    """Measure the exported wrist on the neutral trunk used beneath the overlay."""
    result = read_kf(data)
    arms, keys = tracks(result), animation_keys(result)
    stock = tracks(native)
    idle = animation_keys(native)['idle: start']
    neck = np.eye(4)
    for n in CHAIN[:-1]:
        neck = neck @ local_matrix(sample(stock[n], idle))
    for suffix in GROUPS.values():
        group = 'rqbounddismiss'+suffix
        release = keys[group+': release']
        side = 'L' if suffix == 'bow' else 'R'
        x = []
        for t in (release-2/30, release+1/30):
            joint = neck.copy()
            for part in ('Clavicle', 'UpperArm', 'Forearm', 'Hand'):
                joint = joint @ local_matrix(sample(arms['Bip01 '+side+' '+part],t))
            x.append(joint[0,3])
        assert (x[1]-x[0]) * (-1 if side == 'L' else 1) > 10, group
        grip = arms['Bip01 '+side+' Finger11']
        before = sample(grip, keys[group+': start'])[0]
        after = sample(grip, release+2/30)[0]
        assert abs(np.dot(before,after)) < .97, group


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('meshes',type=Path)
    p.add_argument('--check',action='store_true')
    args = p.parse_args()
    capture = json.loads(SOURCE.read_text())
    for rig, filename in OUTPUTS.items():
        native = read_kf((args.meshes/filename).read_bytes())
        data = build(rig,native,capture)
        check_release(data,native)
        target = ROOT/'Animations'/rig/'requiem_bound_dismiss.kf'
        # Briefly blend from the current grip, then follow the baked release.
        rules = 'blending_rules:\n  - from: "*"\n    to: "rqbounddismiss*"\n    easing: sineInOut\n    duration: 0.08\n'
        if args.check:
            assert target.read_bytes() == data and target.with_suffix('.yaml').read_text() == rules, target
        else:
            target.write_bytes(data)
            target.with_suffix('.yaml').write_text(rules)
        print(rig, 'four outward releases verified')
