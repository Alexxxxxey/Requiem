#!/usr/bin/env python3
"""Build the surface strokes, underwater breaststroke and melee carry for both rigs."""
import argparse
import json
import math
import struct
from pathlib import Path

import numpy as np

from build_bed_animation import aim, parent
from build_dive_swim_transition import animation_keys, encode_sequence, read_kf, sample, tracks
from build_offhand_throw_animation import matrix_quaternion, node_transform_offset, quaternion_matrix

ROOT = Path(__file__).resolve().parents[1]
GROUPS = tuple('swim' + speed + direction for speed in ('walk', 'run')
               for direction in ('forward', 'back', 'left', 'right'))
CHAIN = ('Bip01', 'Bip01 Pelvis', 'Bip01 Spine', 'Bip01 Spine1', 'Bip01 Spine2',
         'Bip01 Neck', 'Bip01 Head')
# Centre of the lip seam in the native rigid Head attachment, in mesh units.
LIP = np.array((0., -6.5, -4.8, 1.))
# Reference waterline 119.7 on the 133-unit humanoid rig. Allow for bob and
# small downward look angles before the native dive takes over.
SURFACE_LIP_HEIGHT = 124.8
SAMPLE_RATE = 60


def local_matrix(pose):
    matrix = np.eye(4)
    matrix[:3, :3] = np.array(quaternion_matrix(pose[0])).reshape(3, 3)
    matrix[:3, 3] = pose[1]
    return matrix


def rotate_joint(pose, parent, axis, radians):
    quaternion = (math.cos(radians / 2), *(axis * math.sin(radians / 2)))
    rotation = np.array(quaternion_matrix(quaternion)).reshape(3, 3)
    basis = parent[:3, :3]
    local = basis.T @ rotation @ basis @ local_matrix(pose)[:3, :3]
    pose[0] = matrix_quaternion(local.ravel())


def fit_face(poses, attachment, forward):
    # Bip01 Neck parents both clavicles on these rigs. Large corrections here
    # throw both wrists above the surface during the recovery. Lift the gaze
    # at the head joint, leaving the shoulder girdle free to follow the stroke.
    parent = np.eye(4)
    for index, name in enumerate(CHAIN):
        if forward and name in ('Bip01 Pelvis', 'Bip01 Spine1', 'Bip01 Neck'):
            # Flatten the hips, arch through the upper back and aim the
            # shoulder girdle slightly down for the underwater reach.
            trim = {'Bip01 Pelvis': -7, 'Bip01 Spine1': 8, 'Bip01 Neck': -5}[name]
            rotate_joint(poses[name], parent, np.array((1., 0., 0.)), math.radians(trim))
        elif name in ('Bip01 Spine2', 'Bip01 Neck', 'Bip01 Head'):
            head = parent.copy()
            for child in CHAIN[index:]:
                head = head @ local_matrix(poses[child])
            gaze = -(head @ attachment)[:3, 1]
            downward = max(0., math.asin(np.clip(-gaze[2], -1., 1.)))
            share, limit = {'Bip01 Spine2': (.10, 5), 'Bip01 Neck': (.10, 4),
                            'Bip01 Head': (.85, 48)}[name]
            pitch = min(math.radians(limit), share * downward)
            if pitch > 0:
                axis = np.cross(gaze, (0., 0., 1.))
                rotate_joint(poses[name], parent, axis / np.linalg.norm(axis), pitch)
        parent = parent @ local_matrix(poses[name])
    return (parent @ attachment @ LIP)[2]


WATERLINE = 119.7
CAPTURE = ROOT / 'docs/assets/mixamo_swimming_20261125'
# From the sampler's Y-up/right-handed space to the native Z-up rig.
TO_NATIVE = np.array(((-1., 0., 0.), (0., 0., 1.), (0., 1., 0.)))


def unit(vector):
    return vector / np.linalg.norm(vector)


def aim_limb(poses, names, upstream, first_segment, second_segment):
    upper, lower, tip = names
    basis = upstream[:3, :3]
    for joint, child, segment in ((upper, lower, first_segment), (lower, tip, second_segment)):
        rotation = basis @ local_matrix(poses[joint])[:3, :3]
        adjustment = aim(rotation @ poses[child][1], segment)
        desired = np.array(quaternion_matrix(adjustment)).reshape(3, 3) @ rotation
        poses[joint][0] = matrix_quaternion((basis.T @ desired).ravel())
        basis = desired
    return basis


def reach_arm(poses, names, shoulder, target, pole):
    upper, forearm, hand = names
    upper_world = shoulder @ local_matrix(poses[upper])
    origin = upper_world[:3, 3]
    direction = unit(target - origin)
    lengths = [np.linalg.norm(poses[name][1]) for name in (forearm, hand)]
    a, b = lengths
    distance = np.linalg.norm(target - origin)
    limit = a + b - 2
    if distance > limit:
        distance = limit + 2 * (1 - math.exp(-(distance-limit)/2))
    distance = max(abs(a-b)+.01, distance)
    along = (a*a-b*b+distance*distance)/(2*distance)
    outside = unit(pole - direction*np.dot(pole, direction))
    elbow = origin + direction*along + outside*math.sqrt(max(0., a*a-along*along))
    wrist = origin + direction*distance
    # Keep the directional stroke's elbow submerged with its wrist.
    bend_start = WATERLINE - 11
    if elbow[2] > bend_start:
        forearm_offset = wrist - elbow
        elbow[2] = bend_start + 4 * -math.expm1(-(elbow[2]-bend_start)/4)
        elbow_xy = math.sqrt(max(0., a*a - (elbow[2]-origin[2])**2))
        elbow[:2] = origin[:2] + elbow_xy * unit(elbow[:2]-origin[:2])
        wrist = elbow + forearm_offset
    aim_limb(poses, names, shoulder, elbow-origin, wrist-elbow)


def fit_surface_pull(poses, names, clavicle, shoulder, elbow, wrist, side, center_x, extension):
    # Move the capture's horizontal oval in front of the chest. Near full
    # extension the hand skims the water; as it sweeps back the palm dips.
    forward = wrist[1] - shoulder[1]
    pull = np.clip((24 - forward)/40, 0., 1.)
    pull = pull*pull*(3 - 2*pull)
    wrist_z = WATERLINE - 3.5 - 7*pull
    elbow_z = WATERLINE - 7 - 1.5*pull
    wrist_z += extension * (WATERLINE - 4.6 - wrist_z)
    upper_length = np.linalg.norm(elbow-shoulder)
    forearm_length = np.linalg.norm(wrist-elbow)
    # At full reach the elbow lies close to the shoulder-to-wrist line.
    # Fit the bend here so the clavicle can stay seated on the upper chest.
    straight_elbow_z = shoulder[2] + (wrist_z-shoulder[2])*upper_length/(upper_length+forearm_length)
    elbow_z += extension * (straight_elbow_z - 1.5 - elbow_z)
    delta = np.array((wrist[0]-shoulder[0], 13 + .72*forward))

    # At those two depths each rigid segment has a known horizontal reach.
    # Intersect their circles in plan, choosing the outward bend on each arm.
    upper_reach = math.sqrt(upper_length**2 - (elbow_z-shoulder[2])**2)
    forearm_reach = math.sqrt(forearm_length**2 - (wrist_z-elbow_z)**2)
    distance = np.linalg.norm(delta)
    axis = delta / distance
    full_reach = upper_reach + forearm_reach
    # Ease into extension so the elbow keeps bending smoothly near full reach.
    if distance > full_reach - 3:
        distance = full_reach - 3*math.exp(-(distance-full_reach+3)/3)
    distance = max(distance, abs(upper_reach-forearm_reach)+.1)
    # Finish the kick with the wrists just apart in front of the head.
    # Blend heading and reach separately so the elbows open on the way out.
    lateral = center_x + (-4.5 if side == 'L' else 4.5) - shoulder[0]
    glide_reach = full_reach - .035
    heading = np.array((lateral, math.sqrt(glide_reach**2-lateral**2))) / glide_reach
    axis = unit(axis + extension*(heading-axis))
    distance += extension * (glide_reach-distance)
    along = (upper_reach**2 - forearm_reach**2 + distance**2)/(2*distance)
    across = math.sqrt(max(0., upper_reach**2-along**2))
    outward = np.array((-axis[1], axis[0])) * (1 if side == 'L' else -1)
    elbow_xy = along*axis + across*outward
    aim_limb(poses, names, clavicle, np.r_[elbow_xy, elbow_z-shoulder[2]],
             np.r_[distance*axis-elbow_xy, wrist_z-elbow_z])


def ease_between(phase, start, end):
    t = np.clip((phase-start)/(end-start), 0., 1.)
    return t*t*(3 - 2*t)


def finish_surface_kick(poses, spine, side, body_axis, phase, fast):
    # While the hands are reaching, finish the whip behind the pelvis.
    # During recovery the knees flex before the heels turn out again.
    close = ease_between(phase, .08, .41 if fast else .37)
    narrow = close * (1 - ease_between(phase, .63, .94))
    reach = close * (1 - ease_between(phase, .45 if fast else .51, .80))
    if not narrow:
        return
    prefix = f'Bip01 {side} '
    names = [prefix+part for part in ('Thigh', 'Calf', 'Foot')]
    thigh, calf, foot = names
    hip = spine @ local_matrix(poses[thigh])
    knee = hip @ local_matrix(poses[calf])
    ankle = knee @ local_matrix(poses[foot])
    sign = -1 if side == 'L' else 1
    # Median distal toes in the rigid common foot's joint space. The beast
    # skeleton supplies a toe joint with its own digitigrade proportions.
    toe = poses[prefix+'Toe0'][1] if prefix+'Toe0' in poses else (5., 15.7, -.8*sign)

    # Keep a soft knee in the long line of the glide. Resolve the lateral
    # sweep separately from knee flexion, retaining both native bone lengths.
    slope = math.atan2(body_axis[2], body_axis[1]) * .55
    segments = []
    for original, tilt, dx in ((knee[:3, 3]-hip[:3, 3], slope+math.radians(4), -sign),
                               (ankle[:3, 3]-knee[:3, 3], slope-math.radians(4), -sign)):
        x = original[0] + narrow * (dx-original[0])
        sagittal = unit(original[1:])
        rearward = np.array((-math.cos(tilt), -math.sin(tilt)))
        direction = unit(sagittal + reach*(rearward-sagittal))
        segments.append(np.r_[x, direction*math.sqrt(original@original-x*x)])
    shin_basis = aim_limb(poses, names, spine, *segments)

    # Release the turned-out catch. Match the width axis of each sole as
    # well as its toes, so the ankles do not roll over one another.
    pointed = unit(np.array((.025*sign, -math.cos(slope), -math.sin(slope))))
    target = direction_frame(pointed, (1., 0., 0.)) @ direction_frame(toe, (0., 0., 1.)).T
    start = np.array(matrix_quaternion(ankle[:3, :3].ravel()))
    end = np.array(matrix_quaternion(target.ravel()))
    if start @ end < 0:
        end = -end
    basis = np.array(quaternion_matrix(unit(start + narrow*(end-start)))).reshape(3, 3)
    poses[foot][0] = matrix_quaternion((shin_basis.T @ basis).ravel())


def direction_frame(forward, side):
    forward = unit(forward)
    normal = unit(np.cross(forward, side))
    return np.column_stack((forward, np.cross(normal, forward), normal))


def captured_stroke(skeleton):
    """One seamless native-clock stroke from the two successive captured pulls."""
    info = json.loads((CAPTURE/'skeleton.json').read_text())
    names = info['names']
    arms = [names.index(side+'Arm') for side in ('Left', 'Right')]
    with np.load(CAPTURE/'motion.npz') as motion:
        points = motion['posed_joints'] @ TO_NATIVE.T
        deltas = TO_NATIVE @ motion['global_rot_mats'] @ TO_NATIVE.T
        bind_shoulders = motion['source_bind_world'][arms, :3, 3]
    mapping = info['native_bone_map']
    bind = {}

    def rest(name, upstream=None):
        if name not in bind:
            raw = struct.unpack_from('<13f', skeleton, node_transform_offset(skeleton, name))
            local = np.eye(4)
            local[:3, :3] = np.array(raw[3:12]).reshape(3, 3)
            local[:3, 3] = raw[:3]
            upstream = upstream or parent(name)
            bind[name] = rest(upstream) @ local if upstream else local
        return bind[name]

    # Native clavicles are children of the neck, whereas the FBX shoulder
    # pivots sit farther down the chest. Rotation alone loses that offset.
    native_span = rest('Bip01 L UpperArm')[:3, 3] - rest('Bip01 R UpperArm')[:3, 3]
    scale = np.linalg.norm(native_span)/np.linalg.norm(bind_shoulders[0]-bind_shoulders[1])
    neck = points[:, names.index('Neck')]
    trunk = neck-points[:, names.index('Hips')]
    trunk /= np.linalg.norm(trunk, axis=1)[:, None]
    half = (len(points)-1)//2
    # Use the actual kick to time the surface glide on either native clock.
    reach = np.mean([np.linalg.norm(points[:, names.index(side+'Foot')] -
                                    points[:, names.index(side+'UpLeg')], axis=1)
                     for side in ('Left', 'Right')], axis=0)
    reach = .5 * (reach[:half] + reach[half:2*half])
    extension = (reach - reach.min()) / np.ptp(reach)
    glide = extension**2 * (3 - 2*extension)
    stroke, shoulder_height = {}, {}
    for side, label in [('L', 'Left'), ('R', 'Right')]:
        prefix = f'Bip01 {side} '
        height = scale*np.sum((points[:, names.index(label+'Arm')]-neck)*trunk, axis=1)
        folded = .5*(height[:half]+height[half:2*half])
        shoulder_height[prefix+'Clavicle'] = np.append(folded, folded[0])
        for part in ('Clavicle', 'UpperArm', 'Forearm', 'Hand', 'Thigh', 'Calf', 'Foot'):
            name = prefix + part
            bone = rest(name)
            index = names.index(mapping[name])
            base = deltas[:, index] @ bone[:3, :3]
            if part == 'Hand':
                # A T-pose and the native hanging hands have different palm axes.
                # Match the thumb edge as well as the line along the fingers.
                along = rest(prefix+'Finger1', name)[:3, 3] - bone[:3, 3]
                thumb = rest(prefix+'Finger0', name)[:3, 3] - bone[:3, 3]
                local = direction_frame(along, thumb).T @ bone[:3, :3]
                fingers = points[:, names.index(label+'HandMiddle1')] - points[:, index]
                thumbs = points[:, names.index(label+'HandThumb2')] - points[:, index]
                base = [direction_frame(f, t) @ local for f, t in zip(fingers, thumbs)]
            else:
                child = info['direction_children'][name]
                target = points[:, names.index(mapping[child])] - points[:, index]
                if part == 'Foot' and child.encode() not in skeleton:
                    # The common rig's rigid foot ends at the ankle without a toe node.
                    rest_direction = np.array((0., 15., -6.))
                else:
                    rest_direction = rest(child, name)[:3, 3] - bone[:3, 3]
                axis = bone[:3, :3].T @ rest_direction
                base = [np.array(quaternion_matrix(aim(v, goal))).reshape(3, 3) @ rot
                        for v, goal, rot in zip(base @ axis, target, base)]
            q = np.array([matrix_quaternion(m.ravel()) for m in base])
            # Both captures span 68 frames. Fold the takes onto the same phase
            # to keep their asymmetry and make the native one-stroke loop close.
            a, b = q[:half], q[half:2*half]
            cycle = a + np.where((a*b).sum(axis=1)[:, None]<0, -b, b)
            cycle /= np.linalg.norm(cycle, axis=1)[:, None]
            stroke[name] = np.concatenate((cycle, cycle[:1]))
    return stroke, shoulder_height, np.append(glide, glide[0])


def lift_gliding_hips(poses, pitch):
    """Pitch the pelvis forward around the upper chest, keeping the face and grip in place."""
    root = local_matrix(poses['Bip01'])
    old_chest = root.copy()
    for name in CHAIN[1:5]:
        old_chest = old_chest @ local_matrix(poses[name])
    # Spread the counter-rotation across the back. The chest and everything
    # above it recover their original orientation before fitting the arms.
    basis = root
    axis = np.array((1., 0., 0.))
    for name, share in zip(CHAIN[1:5], (-1., 0., .30, .70)):
        if share:
            rotate_joint(poses[name], basis, axis, share*pitch)
        basis = basis @ local_matrix(poses[name])
        if name == 'Bip01 Spine':
            # Both thigh roots are under Spine. The hips rise while the
            # fitted kick keeps its world directions and knee flexion.
            for side in ('L', 'R'):
                rotate_joint(poses[f'Bip01 {side} Thigh'], basis, axis, pitch)
    offset = root[:3, :3].T @ (old_chest[:3, 3] - basis[:3, 3])
    poses['Bip01 Pelvis'][1] = np.add(poses['Bip01 Pelvis'][1], offset)


def fit_limbs(poses, stroke, shoulder_height, phase, surface, extension, fast):
    world = {}
    for joint in CHAIN:
        upstream = parent(joint)
        world[joint] = world.get(upstream, np.eye(4)) @ local_matrix(poses[joint])
    neck = world['Bip01 Neck']
    body_axis = unit(neck[:3, 3]-world['Bip01 Pelvis'][:3, 3])
    trunk = neck[:3, :3].T @ body_axis
    for name, cycle in stroke.items():
        # Gather the surface arms before the legs finish their kick. The FBX
        # supplies the sweep on both sides; the kick keeps its native clock.
        arm = name.endswith(('Clavicle', 'UpperArm', 'Forearm', 'Hand'))
        source_phase = phase - .34 if surface and arm else phase
        at = (source_phase % 1)*(len(cycle)-1)
        index = int(at)
        weight = at-index
        a, b = cycle[index:index+2]
        if a @ b < 0:
            b = -b
        rotation = np.array(quaternion_matrix(unit(a+weight*(b-a)))).reshape(3, 3)
        upstream = world[parent(name)]
        local_rotation = upstream[:3, :3].T @ rotation
        poses[name][0] = matrix_quaternion(local_rotation.ravel())
        if name in shoulder_height:
            low, high = shoulder_height[name][index:index+2]
            target = low + weight*(high-low)
            upper = name.replace('Clavicle', 'UpperArm')
            shoulder = poses[name][1] + local_rotation @ poses[upper][1]
            poses[name][1] = poses[name][1] + (target - shoulder @ trunk)*trunk
            if extension:
                # Tilt the outer end during the reach, about the inner collar
                # joint. Translating the whole clavicle pulls the back skin
                # away from the neck on the native body.
                tilt = math.radians(15) * extension * (1 if ' R ' in name else -1)
                rotate_joint(poses[name], neck, body_axis, tilt)
        world[name] = upstream @ local_matrix(poses[name])
    if surface:
        for side in ('L', 'R'):
            # On the common rig the raised pelvis brings the recovering heels
            # up to the waterline. Incline the whole captured kick at the hip.
            if 'Bip01 L Toe0' not in poses:
                rotate_joint(poses[f'Bip01 {side} Thigh'], world['Bip01 Spine'],
                             np.array((1., 0., 0.)), math.radians(20))
            finish_surface_kick(poses, world['Bip01 Spine'], side, body_axis, phase, fast)
            prefix = f'Bip01 {side} '
            names = [prefix+part for part in ('UpperArm', 'Forearm', 'Hand')]
            shoulder, elbow, wrist = [world[n][:3, 3] for n in names]
            clavicle = world[prefix+'Clavicle']
            fit_surface_pull(poses, names, clavicle, shoulder, elbow, wrist, side, neck[0, 3], extension)
            forearm = clavicle @ local_matrix(poses[names[0]]) @ local_matrix(poses[names[1]])
            # Let the hand follow the new forearm line while keeping the
            # captured palm roll and some fingertip pitch during the catch.
            palm = world[names[2]][:3, :3]
            fingers = unit(palm @ poses[prefix+'Finger1'][1])
            reach = forearm[:3, :3] @ poses[names[2]][1]
            reach[2] = min(reach[2], 0.)
            catch_direction = unit(.45*fingers + .55*unit(reach))
            forward = np.array((0., 1., 0.))
            turn = aim(fingers, unit(catch_direction + extension*(forward-catch_direction)))
            palm = np.array(quaternion_matrix(turn)).reshape(3, 3) @ palm
            poses[names[2]][0] = matrix_quaternion((forearm[:3, :3].T @ palm).ravel())
            # Uncurl the two native finger chains as the open hand reaches.
            for part in ('Finger1', 'Finger11', 'Finger2', 'Finger21'):
                digit = poses[prefix+part]
                rotation = np.array(digit[0])
                identity = np.array((1. if rotation[0] >= 0. else -1., 0., 0., 0.))
                digit[0] = unit(rotation + .92*extension*(identity-rotation))


def fit_directional_arms(poses):
    neck = np.eye(4)
    for joint in CHAIN[:-1]:
        neck = neck @ local_matrix(poses[joint])
    clavicles = [neck @ local_matrix(poses[f'Bip01 {side} Clavicle']) for side in ('L', 'R')]
    shoulders = [(clavicle @ local_matrix(poses[f'Bip01 {side} UpperArm']))[:3, 3]
                 for side, clavicle in zip(('L', 'R'), clavicles)]
    right = shoulders[1]-shoulders[0]
    right[2] = 0
    right = unit(right)
    facing = np.array((-right[1], right[0], 0.))
    for side, sign, clavicle in zip(('L', 'R'), (-1, 1), clavicles):
        names = [f'Bip01 {side} {part}' for part in ('UpperArm', 'Forearm', 'Hand')]
        hand_world = clavicle
        for joint in names:
            hand_world = hand_world @ local_matrix(poses[joint])
        target = hand_world[:3, 3].copy()
        target[2] = WATERLINE-6 + 2*math.tanh((target[2]-WATERLINE)/10)
        pole = (right*sign - .25*facing) + (0., 0., -.10)
        reach_arm(poses, names, clavicle, target, pole)


def build(source, skeleton, surface=True, groups=None):
    bank = read_kf(source)
    markers, native = animation_keys(bank), tracks(bank)
    raw = struct.unpack_from('<13f', skeleton, node_transform_offset(skeleton, 'Head'))
    attachment = np.eye(4)
    attachment[:3, :3] = np.array(raw[3:12]).reshape(3, 3) * raw[12]
    attachment[:3, 3] = raw[:3]
    rows = {name: [[], [], []] for name in native}
    keys = []
    key_names = ('start', 'loop start', 'loop stop', 'stop')
    stroke, shoulder_height, glide = captured_stroke(skeleton)
    glide_phases = np.linspace(0., 1., len(glide))
    # The common fast kick already raises the waist. A smaller added rotation
    # keeps the back of the trousers submerged at maximum leg extension.
    # Beast rigs share the more upright walk pose at both speeds.
    shared_forward = markers['swimwalkforward: start'] == markers['swimrunforward: start']
    glide_pitch = {'swimwalkforward': math.radians(17),
                   'swimrunforward': math.radians(28 if shared_forward else 14)}
    if groups is None:
        groups = tuple(g for g in GROUPS if g != 'swimrunforward') if surface and shared_forward else GROUPS
    intervals = {}
    prefix = 'requiemsurface' if surface else 'requiemdeep'
    for group in groups:
        if not surface and not group.endswith('forward'):
            continue
        marks = tuple(markers[f'{group}: {key}'] for key in key_names)
        # The beast rig shares the actual source interval for both forward speeds.
        intervals.setdefault(marks, group)
        for layer in (prefix, prefix+'arms'):
            keys.extend((time, f'{layer}{group}: {key}') for time, key in zip(marks, key_names))

    # Keep the native absolute float clock as well as its markers. This avoids
    # gradual phase drift against the native arms during a long continuous swim.
    for marks, group in sorted(intervals.items()):
        first, loop_start, loop_stop, last = marks
        grid = np.linspace(first, last, round((last - first) * SAMPLE_RATE) + 1)
        times = np.unique(np.array([*grid, loop_start, loop_stop], dtype=np.float32))
        frames = []
        for time in times:
            stamp = float(time)
            poses = {name: sample(native[name], stamp) for name in rows}
            lip = fit_face(poses, attachment, group.endswith('forward')) if surface else 0
            frames.append((stamp, poses, lip))
        loop_low = min(z for stamp, _, z in frames if loop_start <= stamp <= loop_stop)
        for stamp, poses, lip_z in frames:
            # Keep a quarter of the original bob above the lowest lip position.
            if surface:
                lift = max(0., SURFACE_LIP_HEIGHT - lip_z + .25 * (lip_z - loop_low))
                x, y, z = poses['Bip01'][1]
                poses['Bip01'][1] = (x, y, z + lift)
            if group.endswith('forward'):
                phase = np.clip((stamp-loop_start)/(loop_stop-loop_start), 0., 1.)
                weight = np.interp(phase, glide_phases, glide) if surface else 0.
                extension = min(weight/.95, 1.)
                extension = extension**2 * (3 - 2*extension)
                fit_limbs(poses, stroke, shoulder_height, phase, surface, extension, group == 'swimrunforward')
                if surface:
                    lift_gliding_hips(poses, weight*glide_pitch[group])
            else:
                fit_directional_arms(poses)
            for name, channels in rows.items():
                for channel, value in zip(channels, poses[name]):
                    channel.append((stamp, value, ()))
    return encode_sequence(rows, sorted(keys))


def build_carry(source, deep):
    """Seat the native closed grip beside the swimmer, relative to the moving neck."""
    from build_kimodo_run_animation import straight_wrist
    bank = read_kf(source)
    markers, native = animation_keys(bank), tracks(bank)
    swim = tracks(read_kf(deep))
    middle = .5 * (markers['swimwalkforward: loop start'] + markers['swimwalkforward: loop stop'])
    grip_time = markers['idle1h: start']
    prefix = 'Bip01 R '
    joints = [prefix + part for part in ('Clavicle', 'UpperArm', 'Forearm', 'Hand')]
    fingers = [name for name in native if name.startswith(prefix + 'Finger')]
    pose = {name: sample(native[name], grip_time) for name in [*joints, *fingers, 'Weapon Bone']}
    pose[joints[0]] = sample(swim[joints[0]], middle)
    shoulder = np.eye(4)
    for name in CHAIN[:-1]:
        shoulder = shoulder @ local_matrix(sample(swim[name], middle))
    shoulder = shoulder @ local_matrix(pose[joints[0]])
    upper = shoulder @ local_matrix(pose[joints[1]])
    elbow = upper @ local_matrix(pose[joints[2]])
    wrist = elbow @ local_matrix(pose[joints[3]])
    socket = wrist @ local_matrix(pose['Weapon Bone'])
    # Lower the elbow along the flank. Rotate the forearm and its closed
    # hand together so the weapon points ahead without bending the wrist.
    arm = elbow[:3, 3] - upper[:3, 3]
    forearm = wrist[:3, 3] - elbow[:3, 3]
    grip_frame = direction_frame(np.array((.035, 1., .09)), np.array((.70, 0., -.71)))
    grip_turn = grip_frame @ direction_frame(socket[:3, 1], forearm).T
    bend_frame = direction_frame(np.array((.09, -.74, -.67)), grip_turn @ forearm)
    upper_rotation = bend_frame @ direction_frame(arm, forearm).T @ upper[:3, :3]
    pose[joints[1]][0] = matrix_quaternion((shoulder[:3, :3].T @ upper_rotation).ravel())
    pose[joints[2]][0] = matrix_quaternion((upper_rotation.T @ grip_turn @ elbow[:3, :3]).ravel())
    knuckles = np.mean([pose[prefix+'Finger'+i][1] for i in ('1','2')],axis=0)
    hand = pose[joints[3]]
    straight = straight_wrist(local_matrix(hand)[:3,:3],hand[1],knuckles)
    sword_hand = [matrix_quaternion(straight.ravel()),*hand[1:]]
    rows = {}
    labels = []
    for group,start,poses in [('requiemswimcarry',0.,pose),('requiemswimswordcarry',1.25,pose|{joints[3]:sword_hand})]:
        for n,values in poses.items():
            curves = rows.setdefault(n,[[],[],[]])
            for lane,v in zip(curves,values):
                lane.extend([(start,v,()),(start+1,v,())])
        labels.extend((start+t,group+': '+key) for t,key in ((0,'start'),(0,'loop start'),(1,'loop stop'),(1,'stop')))
    return encode_sequence(rows,labels)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes', type=Path, help='Extracted stock xbase_anim[/kna] KF and NIF files')
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    for rig in ('xbase_anim', 'xbase_animkna'):
        source = (args.meshes/(rig+'.kf')).read_bytes()
        skeleton = (args.meshes/(rig+'.nif')).read_bytes()
        deep = build(source, skeleton, surface=False)
        assets = {'surface': build(source, skeleton), 'deep': deep, 'carry': build_carry(source, deep)}
        if rig == 'xbase_animkna':
            # Beast walk and run use the very same absolute keys in the stock
            # KF. Separate banks let both exported poses keep that native clock.
            assets['surface_fast'] = build(source, skeleton, groups=('swimrunforward',))
        for variant, data in assets.items():
            out = ROOT/'Animations'/rig/f'requiem_{variant}_swim.kf'
            if args.check:
                assert out.read_bytes() == data, out
            else:
                out.write_bytes(data)
            print(rig, variant, len(data), 'bytes')
