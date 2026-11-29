"""Build the planted one-handed stance and fit the ground carry to the sheathed gaits."""
import argparse
import json
import math
from pathlib import Path

import numpy as np

from build_surface_swim import (CHAIN, ROOT, animation_keys, direction_frame, encode_sequence,
                                local_matrix, matrix_quaternion, read_kf, sample, tracks, unit)
from bake_furniture_contacts import fit_pose_targets, rig_fk
from build_dive_swim_transition import interpolate
from build_swim_thrust import axis_rotation, without_wrist_roll

ARM = ['Bip01 R ' + name for name in ('Clavicle', 'UpperArm', 'Forearm', 'Hand')]
Z = np.array((0., 0., 1.))
DIRECTIONS = {'forward': 0, 'forwardleft': 45, 'forwardright': -45,
              'left': 0, 'right': 0, 'back': 0, 'backleft': -45, 'backright': 45,
              'strafeleft': 0, 'straferight': 0}


def cycle(bank, group):
    keys = animation_keys(bank)
    start, end = (keys[group + ': loop ' + k] for k in ('start', 'stop'))
    events = next(data[2] for kind, data in bank if kind == 'NiTextKeyExtraData')
    feet = {}
    for stamp, labels in events:
        if start-.0001 <= stamp <= end+.0001:
            for label in labels.lower().splitlines():
                if label.strip() in ('soundgen: left', 'soundgen: right'):
                    feet[label.strip().split()[-1]] = ((stamp-start)/(end-start)) % 1
    return start, end-start, feet


def foot_phase(phase, source, target):
    # The underlying native gait emits the footsteps. Put each donor foot's
    # plant at its corresponding audible contact, including wraparound.
    p = (phase-source['left']) % 1
    right = (source['right']-source['left']) % 1
    other = (target['right']-target['left']) % 1
    mapped = p*other/right if p < right else other+(p-right)*(1-other)/(1-right)
    return (target['left']+mapped) % 1


def shoulder_swing(bank, group):
    """Periodic fore/aft timing of the sheathed upper arm, in the donor's footstep clock."""
    donor = tracks(bank)
    start, duration, feet = cycle(bank, group)
    phases = np.arange(64) / 64
    angles = []
    for phase in phases:
        stamp = start + phase*duration
        rotation = np.eye(3)
        for joint in (*CHAIN[:-1], *ARM[:2]):
            rotation = rotation @ local_matrix(sample(donor[joint], stamp))[:3, :3]
        upper = rotation @ sample(donor[ARM[2]], stamp)[1]
        angles.append(math.atan2(upper[1], -upper[2]))

    # Retain the stride and its asymmetry. A nearly fixed strafe shoulder has
    # no reliable reversal, so derive its beat from the opposite foot instead.
    harmonics = np.fft.rfft(angles)
    harmonics[0] = 0
    harmonics[3:] = 0
    swing = np.fft.irfft(harmonics, n=len(phases))
    if np.ptp(swing) < math.radians(15):
        swing = np.cos(2*np.pi*(phases - feet['left']))
    else:
        swing = 2*(swing-swing.min())/np.ptp(swing) - 1
    return lambda phase: np.interp(phase, phases, swing, period=1.0)


def right_hand(native, running):
    bones, keys = tracks(native), animation_keys(native)
    rest = {n: sample(ch, keys['idle1h: start']) for n,ch in bones.items()
            if n in ARM or n.startswith('Bip01 R Finger') or n == 'Weapon Bone'}
    clavicle, upper, elbow, wrist = ARM
    del rest[clavicle]  # Keep the donor shoulder girdle throughout the stride.
    fore_axis = unit(rest[wrist][1])
    upper_axis = unit(rest[elbow][1])
    hit = keys['weapontwowide: thrust hit']
    stock = local_matrix(sample(bones[elbow], hit))[:3,:3]
    hinge = unit(np.cross(upper_axis, stock @ fore_axis))
    straight = axis_rotation(hinge, -math.acos(np.clip(upper_axis @ stock @ fore_axis,-1,1))) @ stock
    neutral = local_matrix(sample(bones[wrist], keys['idle: start']))[:3,:3]
    hand = without_wrist_roll(local_matrix(sample(bones[wrist], hit))[:3,:3], neutral, fore_axis)
    shaft = hand @ local_matrix(rest['Weapon Bone'])[:3,1]
    wrist_axis = unit(np.cross(fore_axis, shaft))
    pitch_axis = np.array((1., 0., 0.))

    arc = 28. if running else 19.
    mean_flexion = 36. if running else 25.
    base_bend = axis_rotation(hinge, math.radians(mean_flexion)) @ straight
    reach = rest[elbow][1] + base_bend @ rest[wrist][1]
    carry = (direction_frame((.085, 1., .015), (.20, 0., -1.))
             @ direction_frame(base_bend @ shaft, reach).T)

    def fit(pose, shoulder, swing, follow):
        # Swing the humerus freely from the shoulder. The elbow folds on the
        # backswing and the forearm changes direction slightly after the upper arm.
        upper_world = axis_rotation(pitch_axis, math.radians(arc*swing - 12.)) @ carry
        flexion = mean_flexion + arc*(.30*follow - .73*swing)
        bend = axis_rotation(hinge, math.radians(flexion)) @ straight
        fore_world = upper_world @ bend

        # Cushion the blade pitch in the hand without steering the arm by the
        # weapon tip. Keep the native socket and the closed finger transforms.
        pitch = math.asin(np.clip((fore_world @ shaft)[2], -1., 1.))
        desired_pitch = math.radians(1. + 5.*follow)
        hand_pose = without_wrist_roll(axis_rotation(wrist_axis, desired_pitch-pitch) @ hand, neutral, fore_axis)
        pose.update(rest)
        pose[upper] = [matrix_quaternion((shoulder.T @ upper_world).ravel()), *rest[upper][1:]]
        pose[elbow] = [matrix_quaternion(bend.ravel()), *rest[elbow][1:]]
        pose[wrist] = [matrix_quaternion(hand_pose.ravel()), *rest[wrist][1:]]
    return fit


def append_frame(rows, stamp, pose, start_idle=False):
    for bone, values in pose.items():
        channels = rows.setdefault(bone,[[],[],[]])
        for index,(channel,value) in enumerate(zip(channels,values)):
            value=tuple(value)
            # The idle root is also the reference for separately baked attack KFs.
            # Preserve its native sign at that clip boundary.
            if index==0 and channel and not (start_idle and bone=='Bip01') and np.dot(value,channel[-1][1])<0:
                value=tuple(-v for v in value)
            if len(channel)>=2 and channel[-2][1]==channel[-1][1]==value:
                channel.pop()
            channel.append((stamp,value,()))


def stance_legs(native, is_beast):
    rig = 'xbase_animkna' if is_beast else 'xbase_anim'
    bones = json.loads((ROOT/'docs/assets/sleep_motion_20261120/rigs'/(rig+'.json')).read_text())['bones']
    fk = rig_fk(bones)
    channels, keys = tracks(native), animation_keys(native)
    rest_time = keys['idle: start']
    base = {n: sample(ch, rest_time) for n, ch in channels.items()}
    planted = {n: [q, pos] for n, (q, pos, _) in base.items()}
    rest = fk(planted)
    planted['Bip01'][1] = np.array(base['Bip01'][1]) - (0., 0., .4 if is_beast else 2.4)
    targets, poles, foot_rotations = {}, {}, {}
    fixed = set(CHAIN[:3])
    for side, sign in (('L', -1), ('R', 1)):
        leg = 'Bip01 '+side+' '
        thigh, calf, foot, toe = (leg+part for part in ('Thigh','Calf','Foot','Toe0'))
        forward = axis_rotation(Z, math.radians(22 if side=='L' else -3))[:, 1]
        ankle = rest[foot][:3, 3].copy()
        ankle[:2] = (sign*(13 if is_beast else 10), rest['Bip01 Pelvis'][1,3]+sign*7)
        targets[foot] = ankle
        poles[foot] = ankle + forward*35
        toes = rest[toe][:3,3] - rest[foot][:3,3]
        yaw = math.atan2(-forward[0], forward[1]) - math.atan2(-toes[0], toes[1])
        foot_rotations[foot] = axis_rotation(Z, yaw) @ rest[foot][:3,:3]
        fixed.update((thigh, calf, foot, toe))

    planted, limited = fit_pose_targets(planted, bones, fk, targets, poles, anatomical=True)
    assert not limited, (rig, 'unreachable stance')
    solved = fk(planted)
    for foot, rotation in foot_rotations.items():
        parent = solved[bones[foot]['parent']][:3,:3]
        planted[foot][0] = matrix_quaternion((parent.T @ rotation).ravel())

    return bones, fk, {n:planted[n] for n in fixed.intersection(planted)}, fk(planted)


def stance_frames(native, stance):
    _, _, planted, solved = stance
    channels, keys = tracks(native), animation_keys(native)
    rest_time = keys['idle: start']
    fit = right_hand(native, running=False)
    length = keys['idle1h: stop'] - keys['idle1h: start']
    for phase in np.linspace(0., 1., round(length*30)+1):
        stamp = rest_time + phase*(keys['idle: stop']-rest_time)
        pose = {n: sample(ch, stamp) for n, ch in channels.items()}
        for n in planted:
            pose[n][:2] = planted[n]
        breath = math.sin(2*math.pi*phase)
        chest = 'Bip01 Spine1'
        spine = solved['Bip01 Spine'][:3,:3]
        tilt = axis_rotation(np.array((1.,0.,0.)), math.radians(.8*breath))
        pose[chest][0] = matrix_quaternion((spine.T @ tilt @ spine @ local_matrix(pose[chest])[:3,:3]).ravel())
        shoulder = np.eye(3)
        for n in (*CHAIN[:-1], ARM[0]):
            shoulder = shoulder @ local_matrix(pose[n])[:3,:3]
        fit(pose, shoulder, .06*breath, .06*math.sin(2*math.pi*(phase-.08)))
        yield phase*length, pose


def strafe_entry(rows, offset, duration, ready, landing, root, native_start):
    # Use the stock entrance clock to settle from ready into the first footfall.
    for phase in np.linspace(0., 1., round(duration*60)+1)[:-1]:
        weight = phase**2 * (3 - 2*phase)
        pose = {bone: [interpolate(a, b, weight, quaternion=(i == 0))
                       for i, (a, b) in enumerate(zip(ready[bone], values))]
                for bone, values in landing.items()}
        xy = sample(root, native_start + phase*duration)[1][:2]
        pose['Bip01'][1] = (*xy, pose['Bip01'][1][2])
        append_frame(rows, offset + phase*duration, pose)


def bank_for(path):
    return read_kf(path.read_bytes())


def crossover(stance, root, start, length, contacts, running):
    """Keep the support foot at its footprint while the other foot crosses."""
    bones, fk, base, rest = stance
    root_start = np.asarray(sample(root, start)[1])[:2]
    stride = np.asarray(sample(root, start + length)[1])[:2] - root_start

    def ground(phase):
        turn = math.floor(phase)
        xy = np.asarray(sample(root, start + (phase - turn) * length)[1])[:2]
        return xy - root_start + turn * stride

    support = .42 if running else .53
    height = 10.5 if running else 6.5
    footprints = {side: ground(contact + support / 2) for side, contact in contacts.items()}
    pelvis = 'Bip01 Pelvis'
    root_rot = rest['Bip01'][:3, :3]
    hip_rot = root_rot.T @ axis_rotation(Z, math.radians(39)) @ rest[pelvis][:3, :3]
    # The rear knee opens with the left toes. The front knee tracks forward.
    knee_directions = {'left': np.array((-37., 6., 24.)), 'right': np.array((10., 45., 24.))}

    def fit(pose, phase):
        cycle_pos = (phase - contacts['right']) % 1
        bob = math.cos(4 * math.pi * (cycle_pos - .12))
        offset = np.array((1.6 * math.sin(2 * math.pi * cycle_pos), 0.,
                           -13.2 + (2.2 if running else 1.4) * bob))
        lower = dict(base)
        lower[pelvis] = [matrix_quaternion(hip_rot.ravel()), base[pelvis][1] + root_rot.T @ offset]
        targets, poles = {}, {}
        current = ground(phase)
        for foot, side, sign in (('Bip01 L Foot', 'left', -1), ('Bip01 R Foot', 'right', 1)):
            elapsed = phase - contacts[side]
            swing = np.clip((elapsed % 1 - support) / (1 - support), 0., 1.)
            # Zero horizontal velocity and acceleration where the foot plants or lifts.
            weight = swing**3 * (10 + swing * (-15 + 6 * swing))
            target = rest[foot][:3, 3].copy()
            target[0] = sign * 3
            target[1] += sign * 11
            target[:2] += footprints[side] + (math.floor(elapsed) + weight) * stride - current
            target[2] += height * math.sin(math.pi * swing)**2
            targets[foot] = target
            poles[foot] = target + knee_directions[side]
        solved, limited = fit_pose_targets(lower, bones, fk, targets, poles, anatomical=True)
        assert not limited, ('crossover beyond leg reach', phase)
        world = fk(solved)
        for foot in targets:
            rotation = world[bones[foot]['parent']][:3, :3].T @ rest[foot][:3, :3]
            solved[foot][0] = matrix_quaternion(rotation.ravel())
        # The thighs are children of Spine on the native rigs. Restore the
        # donor chest orientation above that branch to preserve both foot plants.
        chest = 'Bip01 Spine1'
        chest_world = np.eye(3)
        for n in CHAIN[:4]:
            chest_world = chest_world @ local_matrix(pose[n])[:3, :3]
        for n in base:
            pose[n][:2] = solved[n]
        pose[chest][0] = matrix_quaternion((world['Bip01 Spine'][:3, :3].T @ chest_world).ravel())
    return fit


def build(meshes, rig):
    shared = ROOT/'Animations/xbase_anim'
    is_beast = rig == 'xbase_animkna'
    native = bank_for(meshes/('xbase_animkna.kf' if is_beast else 'xbase_anim.kf'))
    native_tracks = tracks(native)
    stance = stance_legs(native,is_beast)
    idle = list(stance_frames(native, stance))
    native_keys = animation_keys(native)
    donors = {'walkforward': native, 'walkback': native, 'runforward': native, 'runback': native}
    if not is_beast:
        donors.update(walkback=bank_for(shared/'zz_requiem_walkback.kf'),
                      runforward=bank_for(shared/'zz_requiem_kimodo_run.kf'))
        if rig == 'xbase_anim_female':
            donors['walkforward'] = bank_for(ROOT/'Animations'/rig/'zz_requiem_walk.kf')
    donors['runback'] = bank_for(shared/'zz_requiem_directional_run.kf')
    swings = {}
    rows, labels, offset = {}, [], 0.
    for mode in ('walk','run'):
        fit = right_hand(native, running=(mode == 'run'))
        for direction, degrees in DIRECTIONS.items():
            backing = direction.startswith('back')
            source = mode+('back' if backing else 'forward')
            lateral = direction.removeprefix('strafe') in ('left','right')
            if lateral:
                source = mode+direction.removeprefix('strafe')
            bank = donors.get(source, native)
            group = 'requiemjogback' if source == 'runback' else source
            if group not in swings:
                swings[group] = shoulder_swing(bank, group)
            swing = swings[group]
            carrier = source+'1h'
            variants = [('requiemground'+mode+direction, carrier)]
            if group == 'requiemjogback':
                variants.append(('requiemgroundjog'+direction, group))
            for name, clock in variants:
                clockbank = bank if clock == group else native
                ca, length, feet = cycle(clockbank, clock)
                a, duration, contacts = cycle(bank, group)
                donor = tracks(bank)
                clockroot = tracks(clockbank)['Bip01']
                step = crossover(stance,clockroot,ca,length,feet,mode=='run') if lateral else None
                entry = ca - native_keys[carrier+': start'] if lateral else 0.
                base_start, base_length, _ = cycle(native, carrier)
                count = max(48, round(length*60))
                for k in range(count+1):
                    phase = k/count
                    donor_phase = foot_phase(phase,feet,contacts)
                    t = a+donor_phase*duration
                    pose = {n:sample(donor[n],t) if n in donor else sample(track,base_start+phase*base_length)
                            for n,track in native_tracks.items()}
                    if step:
                        step(pose,phase)
                    parent = np.eye(4)
                    world = {}
                    for bone in (*CHAIN[:-1], ARM[0]):
                        parent = parent @ local_matrix(pose[bone])
                        world[bone] = parent
                    fit(pose, world[ARM[0]][:3,:3], swing(donor_phase), swing(donor_phase-.08))
                    # The native armed torso applies one quarter of the diagonal yaw.
                    yaw = math.radians(degrees)
                    for bone, parent_name, delta in [('Bip01 Spine1','Bip01 Spine',.25*yaw),
                                                     ('Bip01 Head','Bip01 Neck',-.25*yaw)]:
                        if delta:
                            parent_rot = world[parent_name][:3,:3]
                            local = local_matrix(pose[bone])[:3,:3]
                            pose[bone][0] = matrix_quaternion((parent_rot.T @ axis_rotation(Z,delta) @ parent_rot @ local).ravel())
                    # Match the native movement accumulation on its original axes.
                    xy = sample(clockroot, ca+phase*length)[1]
                    pose['Bip01'][1] = (*xy[:2],pose['Bip01'][1][2])
                    if entry and k == 0:
                        strafe_entry(rows, offset-entry, entry, idle[0][1], pose, clockroot, ca-entry)
                    append_frame(rows, offset+phase*length, pose)
                for g in (name,name.replace('requiemground','requiemcarry')):
                    labels.extend((offset+dt,g+': '+key) for dt,key in (
                        (-entry,'start'),(0,'loop start'),(length,'loop stop'),(length,'stop')))
                offset += length+.25
    for dt, pose in idle:
        append_frame(rows, offset+dt, pose, start_idle=(dt==0))
    for group in ('requiemgroundidle', 'requiemcarryidle'):
        for dt, key in ((0,'start'),(0,'loop start'),(idle[-1][0],'loop stop'),(idle[-1][0],'stop')):
            labels.append((offset+dt, group+': '+key))
    return encode_sequence(rows,sorted(labels))


if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    parser.add_argument('--check',action='store_true')
    args=parser.parse_args()
    for rig in ('xbase_anim','xbase_anim_female','xbase_animkna'):
        data=build(args.meshes,rig)
        path=ROOT/'Animations'/rig/'requiem_ground_carry.kf'
        if args.check:
            assert path.read_bytes()==data,path
        else:
            path.write_bytes(data)
        print(rig,len(data))
