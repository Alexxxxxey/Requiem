"""Fit the one-handed sprint carry to the existing Fast Run footfalls."""
import argparse
from pathlib import Path

import numpy as np

from build_ground_carry import (ARM, BODIES, CHAIN, ROOT, append_frame, arm_cycle,
                                bank_for, cycle, right_hand)
from build_surface_swim import animation_keys, encode_sequence, local_matrix, matrix_quaternion, sample, tracks
from build_swim_thrust import axis_rotation


def build(meshes, rig):
    folder = ROOT/'Animations'/rig
    shared = ROOT/'Animations/xbase_anim'
    sprint = bank_for(shared/'zz_requiem_sprint.kf')
    source = tracks(sprint)
    start, duration, _ = cycle(sprint, 'requiemsprintforward')
    swing = arm_cycle(sprint, 'requiemsprintforward')
    family = 'xbase_animkna' if rig=='xbase_animkna' else 'xbase_anim'
    native = bank_for(meshes/(family+'.kf'))

    # Fit the low shield as a rigid unit. Its closed hand and strapped forearm
    # retain the ground carry angles while the upper arm follows the stride.
    low = bank_for(folder/'requiem_shield_carry.kf')
    rest = animation_keys(low)['requiemshieldcarryidle: start']
    shield = {n:sample(c,rest) for n,c in tracks(low).items()}
    stock = tracks(native)
    idle = animation_keys(native)['idle: start']
    left = 'Bip01 L UpperArm'
    left_chain = (*CHAIN[:-1], 'Bip01 L Clavicle')
    idle_arm = np.eye(3)
    for n in (*left_chain,left):
        idle_arm = idle_arm @ local_matrix(shield[n] if n in shield else sample(stock[n],idle))[:3,:3]

    # The shield action presenter already distributes the spine bend through
    # the chest. Sample its exact shoulder frame when fitting the carried arms.
    spine = bank_for(ROOT/'Animations'/family/'requiem_shield_actions.kf')
    spine_start = animation_keys(spine)['requiemshieldalignrequiemsprintforward: start']
    aligned = tracks(spine)
    # Turn the long edge along the direction of travel and give the lower
    # corner of a tower shield room beside the knee at its highest lift.
    shield_bearing = axis_rotation(np.array([0.,1.,0.]),np.radians(9)) @ axis_rotation(
        np.array([0.,0.,1.]),np.radians(-27))
    rows, labels = {}, []
    for name, with_shield in (('requiemsprintswordcarry',False),('requiemsprintshieldcarry',True)):
        sword = right_hand(native, running=True, shield_sprint=with_shield)
        offset = duration+.125 if with_shield else 0.
        for t in np.linspace(0.,duration,65):
            phase = t/duration
            pose = {n:sample(source[n],start+t) for n in (*CHAIN[:-1],ARM[0],'Bip01 L Clavicle')}
            if with_shield:
                pose.update({n:sample(c,spine_start+start+t) for n,c in aligned.items()})
            chest = np.eye(3)
            for n in CHAIN[:-1]:
                chest = chest @ local_matrix(pose[n])[:3,:3]
            shoulder = chest @ local_matrix(pose[ARM[0]])[:3,:3]
            # Keep the right shoulder's sprint rhythm, fitting a relaxed closed
            # grip on its pivot. The free left arm stays on the original clip.
            sword(pose, shoulder, .55*swing(phase), .55*swing(phase-.08))
            arm = {n:v for n,v in pose.items() if n.startswith('Bip01 R ') or n=='Weapon Bone'}
            if with_shield:
                arm.update({n:list(v) for n,v in shield.items()})
                # Use the sprint clavicle so the shoulders still counterrotate.
                clavicle = 'Bip01 L Clavicle'
                arm[clavicle] = pose[clavicle]
                parent = chest @ local_matrix(arm[clavicle])[:3,:3]
                pitch = axis_rotation(np.array([1.,0.,0.]),np.radians(9-4*swing(phase)))
                arm[left][0] = matrix_quaternion((parent.T @ pitch @ shield_bearing @ idle_arm).ravel())
                arm.update({n:pose[n] for n in aligned})
            append_frame(rows,offset+t,arm)
        for t,key in ((0,'start'),(0,'loop start'),(duration,'loop stop'),(duration,'stop')):
            labels.append((offset+t,name+': '+key))
    return encode_sequence(rows,labels)


if __name__=='__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    parser.add_argument('--check',action='store_true')
    args = parser.parse_args()
    for rig in BODIES:
        data = build(args.meshes,rig)
        path = ROOT/'Animations'/rig/'requiem_armed_sprint.kf'
        if args.check:
            assert path.read_bytes()==data,path
        else:
            path.write_bytes(data)
        print(rig,len(data))
