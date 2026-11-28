"""Fit a right-arm thrust to the moving swimming rigs. All group keys are visual."""
import argparse
import math
from pathlib import Path

import numpy as np

from build_dive_swim_transition import interpolate
from build_surface_swim import (CHAIN, ROOT, animation_keys, direction_frame,
                                encode_sequence, local_matrix, matrix_quaternion, read_kf,
                                quaternion_matrix, rotate_joint, sample, tracks, unit)


def kimodo_arm_motion():
    """Retarget the generated arm relative to its own swimming chest frame."""
    with np.load(ROOT / 'docs/assets/swim_thrust_20261128/right_arm.npz') as take:
        joints = dict(zip(take['names'], take['positions'].astype(float).swapaxes(0, 1)))
    def unit_rows(vectors):
        return vectors / np.linalg.norm(vectors, axis=1, keepdims=True)

    right = unit_rows(joints['RightArm'] - joints['LeftArm'])
    spine = joints['Chest'] - joints['Hips']
    along = unit_rows(spine - right * np.sum(spine * right, axis=1, keepdims=True))
    basis = np.stack((right, along, np.cross(right, along)), axis=1)

    def relative(child, parent):
        return np.einsum('fij,fj->fi', basis, joints[child] - joints[parent])

    wrist = relative('RightHand', 'RightArm')
    elbow = relative('RightForeArm', 'RightArm')
    clavicle = relative('RightArm', 'RightShoulder')
    clavicle_angle = np.arcsin(unit_rows(clavicle)[:, 1])
    # Close the loop exactly despite small differences in the model's two carry poses.
    protraction = clavicle_angle - np.linspace(clavicle_angle[0], clavicle_angle[-1], len(wrist))
    motion = []
    for phase, (start, stop) in enumerate(((0, 11), (11, 22), (22, 44))):
        vector = wrist[stop] - wrist[start]
        progress = (wrist[start:stop+1] - wrist[start]) @ vector / (vector @ vector)
        progress = np.maximum.accumulate(np.clip(progress, 0, 1))
        progress[0], progress[-1] = 0., 1.
        for frame in range(start if phase == 0 else start+1, stop+1):
            if frame % 2 and frame != stop:
                continue
            p = progress[frame-start]
            # Preserve the take's elbow arc between the fitted Morrowind key poses.
            bend = (elbow[frame] - ((1-p)*elbow[start] + p*elbow[stop])) / np.linalg.norm(elbow[frame])
            coverage = (p, 1., 1-p)[phase]
            motion.append((frame/44, phase, p, coverage, .45*protraction[frame], bend))
    return motion


def axis_rotation(axis, angle):
    half = angle / 2
    return np.array(quaternion_matrix(np.r_[math.cos(half), axis*math.sin(half)])).reshape(3, 3)


def without_wrist_roll(hand, neutral, fore_axis):
    delta = matrix_quaternion((hand @ neutral.T).ravel())
    twist = unit(np.r_[delta[0], fore_axis*np.dot(delta[1:], fore_axis)])
    return np.array(quaternion_matrix(twist)).reshape(3, 3).T @ hand


def weapon_stroke(rest, native, keys, motion, elbow, wrist):
    """Fit local arm poses on the native spear elbow hinge, before aiming the shoulder."""
    t = keys['weapontwowide: thrust hit']
    stock_elbow = local_matrix(sample(native[elbow], t))[:3, :3]
    upper_axis, fore_axis = unit(rest[elbow][1]), unit(rest[wrist][1])
    hinge = unit(np.cross(upper_axis, stock_elbow @ fore_axis))
    bend_side = np.cross(hinge, upper_axis)

    def flexion(rotation):
        direction = rotation @ fore_axis
        return math.atan2(bend_side @ direction, upper_axis @ direction)

    straight = axis_rotation(hinge, -flexion(stock_elbow)) @ stock_elbow
    carried = local_matrix(rest[elbow])[:3, :3]
    carry_bend = flexion(carried)
    untwisted = axis_rotation(hinge, carry_bend) @ straight
    roll = matrix_quaternion((untwisted.T @ carried).ravel())
    if roll[0] < 0:
        roll = -np.asarray(roll)
    carry_roll = 2*math.atan2(np.dot(roll[1:], fore_axis), roll[0])

    neutral = local_matrix(sample(native[wrist], keys['idle: start']))[:3, :3]
    hand = without_wrist_roll(local_matrix(sample(native[wrist], t))[:3, :3], neutral, fore_axis)
    shaft = local_matrix(rest['Weapon Bone'])[:3, 1]
    swing_axis = unit(np.cross(hand @ shaft, fore_axis))
    poses = []
    for _, phase, progress, blend, _, _ in motion:
        extension = (0., progress, 1.)[phase]
        bend = math.radians(72 - 50*extension)
        target_elbow = axis_rotation(hinge, bend) @ straight
        swing = axis_rotation(swing_axis, math.radians(-13 + 25*extension))
        target_hand = without_wrist_roll(swing @ hand, neutral, fore_axis)
        reach = rest[elbow][1] + target_elbow @ rest[wrist][1]
        grip_frame = direction_frame(target_elbow @ target_hand @ shaft, reach)
        # Blend flexion and forearm roll independently to stay in the hinge plane.
        elbow_frame = (axis_rotation(hinge, carry_bend + blend*(bend-carry_bend))
                       @ straight @ axis_rotation(fore_axis, (1-blend)*carry_roll))
        wrist_q = interpolate(rest[wrist][0], matrix_quaternion(target_hand.ravel()), blend, quaternion=True)
        poses.append((grip_frame, matrix_quaternion(elbow_frame.ravel()), wrist_q))
    return poses


def build(source, rig):
    bank = read_kf(source)
    keys, native = animation_keys(bank), tracks(bank)
    folder = ROOT / 'Animations' / rig
    carry = tracks(read_kf((folder / 'requiem_carry_swim.kf').read_bytes()))
    rest = {bone: sample(track, 0) for bone, track in carry.items()}
    clav, upper, elbow, wrist = ['Bip01 R ' + part for part in ('Clavicle', 'UpperArm', 'Forearm', 'Hand')]
    rows = {name: [[], [], []] for name in rest}
    labels = []
    motion = kimodo_arm_motion()
    armed = weapon_stroke(rest, native, keys, motion, elbow, wrist)
    # Skinning uses linear quaternion keys. Keep constant offsets, scales and finger
    # poses sparse, including across adjacent groups with identical grips.
    def emit(name, index, stamp, value):
        seq = rows[name][index]
        value = tuple(value)
        if index == 0 and seq and np.dot(seq[-1][1], value) < 0:
            value = tuple(-v for v in value)
        if len(seq) >= 2 and seq[-1][1] == seq[-2][1] == value:
            seq.pop()
        seq.append((stamp, value, ()))

    frames = {}
    offset = 0
    for gait in ('walk', 'run'):
        group = 'swim' + gait + 'forward: loop '
        # Average the actual moving neck frame, where the arm lane attaches.
        bases = []
        for t in np.linspace(keys[group+'start'], keys[group+'stop'], 32, endpoint=False):
            neck = np.eye(4)
            for name in CHAIN[:-1]:
                neck = neck @ local_matrix(sample(native[name], t))
            bases.append(neck)
        neck = np.mean(bases, axis=0)
        u, _, vt = np.linalg.svd(neck[:3, :3])
        neck[:3, :3] = u @ vt
        # Predict how the live shoulder frame will turn the arm by the Hit key.
        # Store inverse rotations on the movement cycle, relative to this pose.
        for layer in ('deep', 'surface'):
            variant = 'surface_fast' if (rig.endswith('kna') and gait == 'run' and layer == 'surface') else layer
            cycle = tracks(read_kf((folder / ('requiem_' + variant + '_swim.kf')).read_bytes()))
            samples = []
            for t in np.linspace(keys[group+'start'], keys[group+'stop'], 48, endpoint=False):
                frame = np.eye(4)
                for name in CHAIN[:-1]:
                    frame = frame @ local_matrix(sample(cycle[name], t))
                basis = neck[:3, :3] @ frame[:3, :3].T
                samples.append('{' + ','.join(f'{v:.6f}' for v in basis.ravel()) + '}')
            frames[layer+gait] = samples
        shoulder = neck @ local_matrix(rest[clav])
        arm = shoulder @ local_matrix(rest[upper])
        upper_axis = unit(rest[elbow][1])
        fore_axis = unit(rest[wrist][1])
        elbow_frame = direction_frame(upper_axis, local_matrix(rest[elbow])[:3, :3] @ fore_axis)
        carry_upper = matrix_quaternion(arm[:3, :3].ravel())
        for grip in ('weapon', 'fist'):
            ref = {name: list(pose) for name, pose in rest.items()}
            if grip == 'fist':
                for name in ref:
                    if 'Finger' in name:
                        ref[name] = sample(native[name], keys['handtohand: thrust hit'])
                impact_wrist = sample(native[wrist], keys['handtohand: thrust hit'])
                knuckle = local_matrix(impact_wrist)[:3, :3] @ unit(ref['Bip01 R Finger1'][1])
                grip_frame = direction_frame(knuckle, fore_axis)
            for pitch in range(-90, 91, 10):
                for yaw in range(-45, 46, 15):
                    name = f'requiemswimthrust{gait}{grip}{pitch+90}x{yaw+45}'
                    for stamp, key in ((0, 'start'), (.25, 'ready'), (.5, 'reach'), (1, 'stop')):
                        labels.append((offset+stamp, name+': '+key))
                    p, y = np.radians((pitch, yaw))
                    forward = np.array([math.cos(p)*math.sin(y), math.cos(p)*math.cos(y), math.sin(p)])
                    lateral = np.array([math.cos(y), -math.sin(y), 0.])
                    up = np.cross(lateral, forward)
                    if grip == 'weapon':
                        side = .84*lateral - .54*up
                        aimed = direction_frame(forward, side)
                    else:
                        outside = unit(.55*lateral - .84*up)
                        strike_fore = direction_frame(forward, .70*lateral + .71*up) @ grip_frame.T
                        fore_direction = strike_fore @ fore_axis
                    shoulder_axis = unit(np.cross(arm[:3, 3]-shoulder[:3, 3], forward))
                    for i, (stamp, phase, progress, blend, protraction, elbow_arc) in enumerate(motion):
                        pose = {n:list(v) for n,v in ref.items()}
                        if blend:
                            rotate_joint(pose[clav], neck, shoulder_axis, protraction)
                            live_shoulder = neck @ local_matrix(pose[clav])
                            arc = blend*.35*(elbow_arc[0]*lateral + elbow_arc[2]*up)
                            if grip == 'weapon':
                                local_grip, pose[elbow][0], pose[wrist][0] = armed[i]
                                upper_frame = aimed @ local_grip.T
                                curve = direction_frame(forward, side + arc) @ aimed.T
                            else:
                                sweep = math.radians(71)
                                angle = (-sweep, (2*progress-1)*sweep, sweep)[phase]
                                upper_direction = math.cos(angle)*outside + math.sin(angle)*forward
                                upper_frame = direction_frame(upper_direction, fore_direction) @ elbow_frame.T
                                curve = (direction_frame(upper_direction + arc, fore_direction)
                                         @ direction_frame(upper_direction, fore_direction).T)
                            raised = matrix_quaternion(upper_frame.ravel())
                            upper_q = interpolate(carry_upper, raised, blend, quaternion=True)
                            upper_world = np.array(quaternion_matrix(upper_q)).reshape(3, 3)
                            curved_upper = curve @ upper_world
                            pose[upper][0] = matrix_quaternion((live_shoulder[:3,:3].T @ curved_upper).ravel())
                            if grip == 'fist':
                                elbow_q = matrix_quaternion((upper_frame.T @ strike_fore).ravel())
                                elbow_q = interpolate(ref[elbow][0], elbow_q, blend, quaternion=True)
                                fore_world = upper_world @ np.array(quaternion_matrix(elbow_q)).reshape(3, 3)
                                pose[elbow][0] = matrix_quaternion((curved_upper.T @ fore_world).ravel())
                                pose[wrist][0] = interpolate(ref[wrist][0], impact_wrist[0], blend, quaternion=True)
                        for bone, channels in pose.items():
                            for index, value in enumerate(channels):
                                emit(bone,index,offset+stamp,value)
                    offset += 1.25
    return encode_sequence(rows, labels), frames


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes', type=Path)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    calibration = ['-- Generated by tools/build_swim_thrust.py from the installed swimming rigs.', 'return {']
    for rig in ('xbase_anim', 'xbase_animkna'):
        path = ROOT / 'Animations' / rig / 'requiem_swim_thrust.kf'
        blob, frames = build((args.meshes / (rig+'.kf')).read_bytes(), rig)
        if args.check:
            assert path.read_bytes() == blob, path
        else:
            path.write_bytes(blob)
        print(rig, len(blob))
        calibration.append(f'    {rig} = {{')
        for key, rotations in frames.items():
            calibration.append(f'        {key} = {{')
            for i in range(0, len(rotations), 4):
                calibration.append('            '+','.join(rotations[i:i+4])+',')
            calibration.append('        },')
        calibration.append('    },')
    text = '\n'.join([*calibration, '}', ''])
    path = ROOT / 'scripts/Requiem/swim_thrust_frames.lua'
    if args.check:
        assert path.read_text() == text, path
    else:
        path.write_text(text)
