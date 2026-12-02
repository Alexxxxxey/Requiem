"""Build the native left-hand bow socket, shot and bow-specific locomotion."""
import argparse
from bisect import bisect_left, bisect_right
import hashlib
import json
import struct
from operator import itemgetter
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

from build_bed_animation import SOURCES, encode_sequence
from build_casting_animation import RIGS
from build_dive_swim_transition import interpolate
from build_ground_carry import BODIES, CHAIN, append_frame, bank_for
from build_kimodo_run_animation import align, build as retarget_body, solve_leg_target
from build_offhand_throw_animation import (
    Reader, read_keyframe_data, node_transform_offset, animation_keys, matrix_quaternion, mirror_value, quaternion_matrix, read_kf,
    skeleton_socket, tracks,
)
from build_surface_swim import ROOT, TO_NATIVE, local_matrix, sample, unit

SOCKET = 'Weapon Bone Left'
EQUIP_SAMPLES = ROOT / 'docs/assets/bow_20261202/Standing_Equip_Bow'
QUIVER = 'Bip01 MarksmanBow'
SHOT_SAMPLES = ROOT / 'docs/assets/bow_20261201'
DRAW, AIM, RELEASE = 'Standing_Draw_Arrow', 'Standing_Aim_Idle_01', 'Standing_Aim_Recoil'
DIRECTIONS = ('forward', 'back', 'left', 'right')
WORLD_MIRROR = np.diag([-1., 1., 1.])
ROOT_MIRROR = np.diag([1., -1., 1.])
JOINT_MIRROR = np.diag([1., 1., -1.])


def reflected(name, values):
    rotation, position, scale = values
    if name == 'Weapon Bone':
        # OpenMW adds a (-1, 1, 1) scale below an attachment named "Left".
        # Include that scale so the bow, string and ArrowBone mirror the hand.
        outer, inner = JOINT_MIRROR, WORLD_MIRROR
    elif name == 'Bip01':
        outer, inner = WORLD_MIRROR, ROOT_MIRROR
    elif name == 'Bip01 Pelvis':
        # The axial chain changes basis between the root and paired limbs.
        outer, inner = ROOT_MIRROR, JOINT_MIRROR
    else:
        return [mirror_value(rotation, 4), mirror_value(position, 3), scale]

    matrix = np.reshape(quaternion_matrix(rotation), (3, 3))
    return [matrix_quaternion((outer @ matrix @ inner).ravel()), outer @ position, scale]


def opposite(name):
    if ' L ' in name:
        return name.replace(' L ', ' R ')
    return name.replace(' R ', ' L ')


def source_window(track, start, end):
    """Include the bracketing keys for interpolation at group boundaries."""
    window = []
    for kind, rows in track:
        first = max(0, bisect_left(rows, start, key=itemgetter(0)) - 1)
        last = bisect_right(rows, end, key=itemgetter(0)) + 1
        window.append((kind, rows[first:last]))
    return window


def arm_chain(pose, side):
    world = np.eye(4)
    for bone in (*CHAIN[:-1], f'Bip01 {side} Clavicle'):
        world = world @ local_matrix(pose[bone])
    matrices = [world]
    for joint in ('UpperArm', 'Forearm', 'Hand'):
        matrices.append(matrices[-1] @ local_matrix(pose[f'Bip01 {side} {joint}']))
    return matrices


def ramp(stamp, begin, end):
    fraction = np.clip((stamp - begin) / (end - begin), 0., 1.)
    return fraction * fraction * (3 - 2 * fraction)


def labels_for(bank, group, start, end):
    result = []
    events = next(data[2] for kind, data in bank if kind == 'NiTextKeyExtraData')
    for time, lines in events:
        if not start <= time <= end:
            continue
        for label in lines.lower().splitlines():
            label = label.strip()
            if label.startswith((group + ':', 'sound:', 'soundgen:')):
                result.append((time, label))
    return result


class Clip:
    """A cropped source group with its original interpolation and event clock."""
    def __init__(self, bank, group):
        keys = animation_keys(bank)
        shot = group == 'bowandarrow'
        self.start = keys[group + (': equip start' if shot else ': start')]
        self.end = keys[group + (': unequip stop' if shot else ': stop')]
        self.labels = labels_for(bank, group, self.start, self.end)
        self.group = group
        self.channels = {n: source_window(c, self.start, self.end) for n, c in tracks(bank).items()}

    def pose(self, elapsed):
        return {n: sample(c, self.start + elapsed) for n, c in self.channels.items()}


def equip_take(rig, stock):
    skeleton = json.loads((EQUIP_SAMPLES / 'skeleton.json').read_text())
    body = json.loads((ROOT / 'docs/assets' / BODIES[rig]).read_text())
    with np.load(EQUIP_SAMPLES / 'motion.npz') as motion:
        last = len(motion['posed_joints']) - 1
        # Use the shared retargeter's one-shot, stationary-root mode.
        profile = dict(motionKind='furniture', animationGroup='equipbow', timingMode='source',
                       targetRig='xbase_animkna' if 'kna' in rig else 'xbase_anim',
                       sampleFps=60, trunkLeanDegrees=0, neckLeanDegrees=0, headLeanDegrees=0,
                       footOutwardDegrees=0, footYawCorrectionStrength=0, footYawCorrectionMaxDegrees=0,
                       poseRefinementsEnabled=False, groundPercentile=0,
                       groundReference='footSkinMinimum' if 'meshes' in body else 'virtualToePercentile')
        data, _ = retarget_body(motion, skeleton, body, stock, 0, last, profile)
        names = skeleton['names']
        palm = motion['global_rot_mats'][:, names.index('Left_arch1')]
        delta = TO_NATIVE @ palm @ palm[-1].T @ TO_NATIVE.T
        points = motion['posed_joints'] @ TO_NATIVE.T
        curve = unit(points[-1,names.index('Left_arch2')] - points[-1,names.index('Left_arch1')])
        # Principal tip-to-tip axis of the skinned Bow_MAT mesh on FBX frame 28.
        limb = np.array([.654366, .487654, .577926])
        x = unit(curve - (curve @ limb) * limb)
        final = np.column_stack((x, limb, np.cross(x, limb)))
    return Clip(read_kf(data), 'equipbow'), Rotation.from_matrix(delta @ final)


def quiver_mount():
    # Spine2 local +X points up, +Y forward and -Z towards the right shoulder.
    # The sheath's +Y runs from the closed base towards the arrow feathers.
    long_axis = unit(np.array([.94, 0., -.342]))
    across = unit(np.cross(long_axis, np.array([0., -1., 0.])))
    axes = np.column_stack((across, long_axis, np.cross(across, long_axis)))
    return [matrix_quaternion(axes.ravel()), np.array([-8., -12., -8.]), (1.,)]


def worn_bow_frame(pose):
    chain = [local_matrix(pose[n]) for n in CHAIN[:5]]
    return np.linalg.multi_dot([*chain, local_matrix(quiver_mount())])


def retail_arrow_curve(mesh):
    # The equipped arrow is a child of Bone08/Bone09/ArrowBone inside the
    # weapon mesh. Sample its actual clock so the hand follows model changes
    # before the string is nocked. All measurements are in weapon space.
    assert hashlib.sha256(mesh).hexdigest() == '9e3b6a99797ee7928e0070445bc50f27ba611bb0553be72f1315b2bfa3c333d7'
    reader = Reader(mesh)

    def controller(node):
        reader.pos = mesh.index(b'NiKeyframeData', node_transform_offset(mesh,node)) + len(b'NiKeyframeData')
        return read_keyframe_data(reader)

    upper, arrow = controller('Bone08'), controller('ArrowBone')
    values = struct.unpack_from('<13f',mesh,node_transform_offset(mesh,'Bone09'))
    middle = np.eye(4)
    middle[:3,3] = values[:3]
    middle[:3,:3] = np.reshape(values[3:12],(3,3))

    def curve(t):
        bone = local_matrix(sample(upper,t)) @ middle @ local_matrix(sample(arrow,t))
        # Near the lower edge of the feathers on the retail iron arrow.
        return (bone @ np.array([0.,-54.,0.,1.]))[:3], -bone[:3,1]

    return curve


def move_wrist(pose, side, offset, elbow_out=0.):
    _, shoulder, elbow, wrist = arm_chain(pose, side)
    vectors = [elbow[:3,3]-shoulder[:3,3], wrist[:3,3]-elbow[:3,3]]
    fit_shot_arm(pose, side, vectors, 0., offset, elbow_out)


def finger_pads(pose):
    # The vanilla skeleton ends at the distal finger joints. Approximate
    # their pads half a segment beyond each joint, in the hand's local frame.
    tips = []
    for digit in ('0', '1'):
        name = 'Bip01 R Finger' + digit
        distal = local_matrix(pose[name+'1'])
        point = [np.linalg.norm(distal[:3,3])*.5, 0., 0., 1.]
        tips.append(local_matrix(pose[name]) @ distal @ point)
    return (tips[0]+tips[1])*.5


def align_pickup(pose, arrow_curve, t, lift):
    """Align the visible arrow and fingers to the worn sheath at pickup."""
    mount = worn_bow_frame(pose)
    target = (mount @ [-6.5, 28. + lift, 0., 1.])[:3]
    wrist = arm_chain(pose,'L')[-1]
    bow = wrist @ local_matrix(pose[SOCKET])
    feather, shaft = arrow_curve(t)
    old_feather = bow[:3,3] + bow[:3,:3] @ WORLD_MIRROR @ feather
    turn = align(bow[:3,:3] @ WORLD_MIRROR @ shaft, mount[:3,1])
    move_wrist(pose,'L', target - wrist[:3,3] - turn @ (old_feather-wrist[:3,3]))
    fore = arm_chain(pose,'L')[2][:3,:3]
    set_rotation(pose,'Bip01 L Hand',fore.T @ turn @ wrist[:3,:3])
    pinch = (arm_chain(pose,'R')[-1] @ finger_pads(pose))[:3]
    move_wrist(pose,'R',target-pinch,.65)


def fit_feather_contact(pose, feather, weight):
    # Distribute the residual between both arms. A wrist-only fit makes the
    # elbow reverse when the animated ArrowBone swings around the bow.
    feather = WORLD_MIRROR @ feather
    joints = ('UpperArm','Forearm','Hand')
    strength = np.array([.65,.40,1.,1.,.55,.18])
    axes = np.eye(3)
    pinch = finger_pads(pose)
    target_residual = None
    for _ in range(10):
        left, right = arm_chain(pose,'L'), arm_chain(pose,'R')
        bow = left[-1] @ local_matrix(pose[SOCKET])
        a = bow[:3,:3] @ feather + bow[:3,3]
        b = (right[-1] @ pinch)[:3]
        if target_residual is None:
            target_residual = (1-weight)*(b-a)
        residual = b-a-target_residual
        if np.linalg.norm(residual)<.04:
            break
        levers = [a-m[:3,3] for m in left[1:]] + [m[:3,3]-b for m in right[1:]]
        jac = np.hstack([gain*np.cross(axes,r).T for r,gain in zip(levers,strength)])
        step = (jac.T @ np.linalg.solve(jac@jac.T + np.eye(3),residual)).reshape(6,3)
        step *= strength[:,None]
        step *= min(1.,.15/max(1e-8,np.linalg.norm(step,axis=1).max()))
        for i,(side,chain) in enumerate((('L',left),('R',right))):
            for j,joint in enumerate(joints):
                name = f'Bip01 {side} {joint}'
                parent = chain[j][:3,:3]
                set_rotation(pose,name,parent.T @ Rotation.from_rotvec(step[3*i+j]).as_matrix()
                             @ parent @ rotation(pose,name))


def shot_takes():
    takes = {}
    for clip in (DRAW, AIM, RELEASE):
        directory = SHOT_SAMPLES / clip
        names = json.loads((directory / 'skeleton.json').read_text())['names']
        with np.load(directory / 'motion.npz') as data:
            takes[clip] = {}
            for side in ('Left', 'Right'):
                chain = [names.index(side + bone) for bone in ('Arm', 'ForeArm', 'Hand')]
                points = data['posed_joints'][:, chain] @ TO_NATIVE.T
                takes[clip][side[0]] = np.diff(points, axis=1)
    return takes


def segments(frames, phase):
    frame = np.clip(phase, 0., 1.) * (len(frames) - 1)
    index = min(int(frame), len(frames) - 2)
    fraction = frame - index
    return (1 - fraction)*frames[index] + fraction*frames[index+1]


def mix_pose(a, b, weight):
    return {n: [interpolate(x, y, weight, lane == 0) for lane, (x, y) in enumerate(zip(v, b[n]))]
            for n, v in a.items()}


def mirrored(pose):
    return {SOCKET if n == 'Weapon Bone' else opposite(n): reflected(n, v) for n, v in pose.items()}


def rotation(pose, name):
    return local_matrix(pose[name])[:3, :3]


def set_rotation(pose, name, matrix):
    pose[name][0] = matrix_quaternion(matrix.ravel())


def fit_shot_arm(pose, side, vectors, free, recoil, elbow_out=0.):
    """Fit the captured wrist and elbow to this view's limb lengths and bow trajectory."""
    upper, forearm, hand = [f'Bip01 {side} {n}' for n in ('UpperArm', 'Forearm', 'Hand')]
    parent, shoulder, elbow, wrist = arm_chain(pose, side)
    origin, old_elbow, old_wrist = [m[:3, 3] for m in (shoulder, elbow, wrist)]
    upper_axis = old_elbow - origin
    fore_axis = old_wrist - old_elbow
    arm_length = np.linalg.norm(upper_axis)
    upper_direction, fore_direction = map(unit, vectors)
    free_wrist = origin + arm_length*upper_direction + np.linalg.norm(fore_axis)*fore_direction
    target = (1-free)*old_wrist + free*free_wrist + recoil
    # Retain part of the rig's bend plane, particularly when the front arm
    # approaches full extension. This also keeps the skin's axial roll stable.
    pole = .73*arm_length*upper_direction + .27*upper_axis
    if elbow_out:
        across = origin - arm_chain(pose,'L')[1][:3,3]
        outside = unit(across + np.array([0.,-5.,2.]))
        pole = (1-elbow_out)*pole + elbow_out*arm_length*outside
    bent, end, _ = solve_leg_target(origin, old_elbow, old_wrist, target, .04, pole-upper_axis)
    upper_world = align(upper_axis, bent-origin) @ shoulder[:3, :3]
    fore_world = align(fore_axis, end-bent) @ elbow[:3, :3]
    set_rotation(pose, upper, parent[:3, :3].T @ upper_world)
    set_rotation(pose, forearm, upper_world.T @ fore_world)
    set_rotation(pose, hand, fore_world.T @ wrist[:3, :3])


def shoot(rest, native, takes, clock, t, first_person):
    start, attach, minimum, maximum, release, finish = [
        clock['shoot ' + n] for n in ('start', 'attach', 'min attack', 'max attack', 'release', 'follow stop')]
    # On the initial reach, transition between fixed endpoints.
    # Blending a moving wrist through 180 degrees can reverse its shortest arc.
    pose_time = t
    if start <= t < attach:
        pose_time = attach
    if finish < t < clock['unequip detach']:
        pose_time = clock['unequip detach']
    shot = mirrored(native.pose(pose_time))
    if t > finish:
        weight = ramp(t, clock['unequip start'], clock['unequip detach'])
    else:
        nock = attach + .70*(minimum-attach)
        if t < maximum:
            clip = DRAW
            phase = np.interp(pose_time, [start, attach, nock, maximum], [0., 9/31, 17/31, 1.])
        elif t <= release:
            clip, phase = AIM, 0.
        else:
            clip, phase = RELEASE, (t-release)/(finish-release)
            # Apply recoil relative to the actual held pose. The source clip
            # has a different rest frame and does not finish at our carried bow.
            shot = mirrored(native.pose(release))
        weight = ramp(t, start, attach) * (1-ramp(t, release+.05, finish))
        for side in ('L', 'R'):
            capture = segments(takes[clip][side], phase)
            vectors = capture
            if clip == DRAW:
                blend = ramp(t, minimum, maximum)
                vectors = (1-blend)*vectors + blend*takes[AIM][side][0]
            elif clip == RELEASE:
                blend = ramp(phase, 0., .20)
                vectors = (1-blend)*takes[AIM][side][0] + blend*vectors
            free = (1-ramp(t, attach, nock)) if clip == DRAW else 0.
            if side == 'L':
                free *= .16 if first_person else .42
            recoil = np.zeros(3)
            if clip == RELEASE:
                base = takes[RELEASE][side][0]
                _, shoulder, elbow, wrist = arm_chain(shot, side)
                lengths = (np.linalg.norm(elbow[:3, 3]-shoulder[:3, 3]),
                           np.linalg.norm(wrist[:3, 3]-elbow[:3, 3]))
                recoil = sum(length*(unit(now)-unit(old)) for length, now, old in zip(lengths, capture, base))
                recoil *= .45 if side == 'R' else .18
            fit_shot_arm(shot, side, vectors, free, recoil)

    # Move the upper body into the native aiming frame without moving either
    # planted foot. The two wrists and bow retain their relative contact even
    # when the engine plays an independent gait underneath a moving shot.
    if not first_person:
        thorax = 'Bip01 Spine1'
        set_rotation(shot, thorax, spine_basis(rest).T @ spine_basis(shot) @ rotation(shot, thorax))
        for n in rest:
            if n in CHAIN[:3] or any(joint in n for joint in ('Thigh', 'Calf', 'Foot', 'Toe', 'Tail')):
                shot[n] = rest[n]
    return mix_pose(rest, shot, weight)


def spine_basis(pose):
    return np.linalg.multi_dot([rotation(pose, n) for n in CHAIN[:3]])


def fit_movement_seam(pose, reference):
    # OpenMW takes everything through Spine from the gait, then Spine1 and
    # both arms from the shot. Use one basis at that cut. Re-express every
    # child in it so the visible chest, legs and tail follow their donor paths.
    old = spine_basis(pose)
    correction = reference.T @ old
    set_rotation(pose, 'Bip01 Spine', rotation(pose, 'Bip01 Spine') @ correction.T)
    for name in ('Bip01 Spine1', 'Bip01 L Thigh', 'Bip01 R Thigh', 'Bip01 Tail'):
        if name in pose:
            pose[name] = list(pose[name])
            set_rotation(pose, name, correction @ rotation(pose, name))
            pose[name][1] = correction @ pose[name][1]


def crouch_carry(pose, ready_arm):
    # The shield crouch supplies the legs and trunk. Its swinging support hand
    # can pass a long bow through the raised knee. Carry the grip outside it.
    shoulder, upper, _, hand = arm_chain(pose, 'L')
    _, rest_upper, rest_elbow, rest_hand = ready_arm
    across = arm_chain(pose, 'R')[1][:3, 3] - upper[:3, 3]
    yaw = np.arctan2(across[1], across[0])
    swing = np.clip((hand[1, 3] - upper[1, 3]) / 55., -.4, .4)
    bearing = Rotation.from_euler('z', yaw).as_matrix() @ Rotation.from_euler(
        'yx', [19., 17. + 10.*swing], degrees=True).as_matrix()
    upper_world = bearing @ rest_upper[:3, :3]
    set_rotation(pose, 'Bip01 L UpperArm', shoulder[:3, :3].T @ upper_world)
    set_rotation(pose, 'Bip01 L Forearm', rest_upper[:3, :3].T @ rest_elbow[:3, :3])
    set_rotation(pose, 'Bip01 L Hand', rest_elbow[:3, :3].T @ rest_hand[:3, :3])


def build(source, rig, equip, arrow_curve):
    stock = read_kf(source)
    first_person = rig.endswith('.1st')
    folder = ROOT / 'Animations' / rig
    banks = {}

    def shield(bank, group):
        if bank not in banks:
            path = folder / ('requiem_shield_' + bank + '.kf')
            if not path.exists() and rig == 'xbase_anim_female' and bank == 'crouch':
                path = ROOT / 'Animations/xbase_anim' / path.name
            banks[bank] = bank_for(path)
        return Clip(banks[bank], group)

    idle = Clip(stock, 'idle1h').pose(0)
    bare = Clip(stock, 'idle').pose(0)
    grip = mirrored(idle)
    fingers = {n: v for n, v in grip.items() if n.startswith('Bip01 L Finger')}
    fingers.update({n: v for n, v in bare.items() if n.startswith('Bip01 R Finger')})
    fingers[SOCKET] = grip[SOCKET]
    takes = shot_takes()

    def gait(name):
        """Return the body's clock and the matching shield upper-body layer."""
        if first_person:
            group = name + '1h'
            return Clip(stock, group), shield('actions', 'requiemshieldgrip'+group)
        if name.startswith('sneak') or name.startswith('crouch'):
            suffix = name[5:] if name.startswith('sneak') else name[6:]
            return shield('crouch', 'requiemcrouch'+suffix+'armedshield'), None
        if name == 'jump':
            return shield('jump', 'requiemjumpstandingshield'), None
        if name.startswith('turn'):
            return Clip(stock, name+'1h'), shield('front', 'requiemshieldfront'+name+'1h')
        bank = 'strafe' if name.endswith(('left', 'right')) else 'ground'
        return shield(bank, 'requiemgroundshield'+name), shield('front', 'requiemshieldfront'+name)

    def carried(body, overlay, t):
        pose = dict(idle)
        pose.update(body.pose(t))
        if overlay:
            pose.update(overlay.pose(min(t, overlay.end-overlay.start)))
        pose.pop('Weapon Bone')
        pose.update(fingers)
        if first_person:
            # Lift the shield elbow into the view rig's bow frame. The right
            # hand is empty and follows the reflected relaxed support arm.
            for n in idle:
                if n.startswith('Bip01 R ') and n.split()[-1] in ('UpperArm', 'Forearm', 'Hand'):
                    other = opposite(n)
                    pose[n] = reflected(other, sample(body.channels[other], body.start+t))
            n = 'Bip01 L UpperArm'
            pose[n] = list(pose[n])
            set_rotation(pose, n, view_lift @ rotation(pose, n))
        return pose

    idle_body, idle_overlay = gait('idle')
    if first_person:
        left = {**idle, **idle_overlay.pose(0)}
        shoulder = arm_chain(left, 'L')[0][:3, :3]
        _, h, _, f = arm_chain(left, 'L')
        target = arm_chain(grip, 'L')[-1][:3, 3]
        view_lift = shoulder.T @ align(f[:3, 3]-h[:3, 3], target-h[:3, 3]) @ shoulder
    rest_reference = carried(idle_body, idle_overlay, 0)
    ready_arm = arm_chain(rest_reference, 'L')
    aim_basis = spine_basis(rest_reference)
    donor, bow_frames = equip
    def equip_pose(phase):
        captured = donor.pose(phase*(donor.end-donor.start))
        pose = {n:list(v) for n,v in rest_reference.items()}
        if first_person:
            # Transfer the arm directions to the view rig, preserving its own
            # clavicle spacing and view-specific framing for the lowered bow.
            for side in ('L', 'R'):
                _, sh, el, wr = arm_chain(captured, side)
                vectors = [el[:3, 3]-sh[:3, 3], wr[:3, 3]-el[:3, 3]]
                if side == 'L':
                    vectors = [view_pitch @ v for v in vectors]
                fit_shot_arm(pose, side, vectors, 1., np.zeros(3))
        else:
            pose.update({n:v for n,v in captured.items() if n in pose and 'Finger' not in n})
            fit_movement_seam(pose, aim_basis)
        frame = phase*(len(bow_frames)-1)
        lo = min(int(frame),len(bow_frames)-2)
        a,b = bow_frames[lo:lo+2]
        bow_world = (a * Rotation.from_rotvec((a.inv()*b).as_rotvec()*(frame-lo))).as_matrix()
        if first_person:
            bow_world = view_pitch @ bow_world
        fore = arm_chain(pose,'L')[2][:3,:3]
        pose['Bip01 L Hand'] = list(pose['Bip01 L Hand'])
        set_rotation(pose,'Bip01 L Hand',fore.T @ bow_world @ rotation(pose,SOCKET).T)
        if not first_person and 0 < phase < 16/27:
            weight = ramp(phase,0.,8/27)*(1-ramp(phase,8/27,16/27))
            mount = worn_bow_frame(pose)
            wrist = arm_chain(pose,'L')[-1]
            bow = wrist @ local_matrix(pose[SOCKET])
            # The holstered steel grip is offset from the sheath origin.
            grip = (mount @ [3.,1.,-1.,1.])[:3]
            turn = Rotation.from_matrix(align(bow[:3,1],-mount[:3,1]))
            turn = Rotation.from_rotvec(weight*turn.as_rotvec()).as_matrix()
            offset = bow[:3,3] + weight*(grip-bow[:3,3]) - wrist[:3,3] - turn@(bow[:3,3]-wrist[:3,3])
            move_wrist(pose,'L',offset)
            fore = arm_chain(pose,'L')[2][:3,:3]
            set_rotation(pose,'Bip01 L Hand',fore.T @ turn @ wrist[:3,:3])
        return pose

    if first_person:
        _, sh, _, wr = arm_chain(donor.pose(donor.end), 'L')
        _, shv, _, wrv = arm_chain(rest_reference, 'L')
        view_pitch = align(wr[:3,3]-sh[:3,3], wrv[:3,3]-shv[:3,3])
    rest = equip_pose(1.)
    rows, markers, offset = {}, [], 0.
    shot = Clip(stock, 'bowandarrow')
    clock = {label.split(': ')[1]: t-shot.start for t, label in shot.labels if label.startswith('bowandarrow:')}
    if not first_person:
        attach = clock['shoot attach']
        clear = attach + .09
        pickup = shoot(rest,shot,takes,clock,attach,False)
        align_pickup(pickup,arrow_curve,attach,0.)
        raised = shoot(rest,shot,takes,clock,clear,False)
        align_pickup(raised,arrow_curve,clear,8.)
        arms = [n for n in rest if n.endswith(('UpperArm','Forearm','Hand'))]
        pickup_arms = {n:pickup[n] for n in arms}
        raised_arms = {n:raised[n] for n in arms}
    groups = ['idle', 'turnleft', 'turnright', 'jump']
    groups += [mode+d for mode in ('walk', 'run', 'sneak') for d in DIRECTIONS]
    if not first_person:
        groups += ['crouchidle', 'crouchturnleft', 'crouchturnright', 'crouchforwarddress']
        groups += ['crouchrun'+d for d in DIRECTIONS]
    for name in ['bowandarrow', *groups]:
        shooting = name == 'bowandarrow'
        body, overlay = (shot, None) if shooting else gait(name)
        target = name if shooting else ('requiem' if name.startswith('crouch') else '') + name + 'bow'
        duration = body.end-body.start
        labels = [(t-body.start, label.replace(body.group+':', target+':', 1)) for t, label in body.labels]
        if not first_person and name.startswith('sneak'):
            # Native NPC gait and the player's crouch presenter share one sequence.
            alias = 'requiemcrouch'+name[5:]+'bow'
            labels += [(t, label.replace(target+':', alias+':', 1)) for t, label in labels
                       if label.startswith(target+':')]
        if not first_person and name == 'jump':
            apex = next(t for t, label in labels if label == target+': apex')
            labels.extend((apex, target+': '+key) for key in ('loop start','loop stop'))
        stamps = set(np.linspace(0, duration, round(duration*60)+1))
        stamps.update(t for t, _ in labels)
        if shooting and not first_person:
            stamps.update(np.linspace(attach,clock['shoot min attack'],89))
            stamps.add(clear)
        for t in sorted(stamps):
            if shooting and t <= clock['equip stop']:
                phase = np.interp(t, [0., clock['equip attach'], clock['equip stop']], [0., 8/27, 1.])
                pose = equip_pose(phase)
            elif name == 'idle' or (shooting and t < clock['shoot start']):
                pose = rest
            elif shooting:
                pose = shoot(rest, shot, takes, clock, t, first_person)
                if not first_person and clock['shoot start'] < t < clock['shoot min attack']:
                    if t <= attach:
                        weight = ramp(t,clock['shoot start'],attach)
                        pose.update(mix_pose({n:rest[n] for n in arms},pickup_arms,weight))
                    elif t <= clear:
                        pose.update(mix_pose(pickup_arms,raised_arms,ramp(t,attach,clear)))
                    else:
                        pose.update(mix_pose(raised_arms,pose,ramp(t,clear,clock['shoot min attack'])))
                    if t >= attach:
                        weight = 1-ramp(t,clock['shoot min attack']-.12,clock['shoot min attack'])
                        fit_feather_contact(pose,arrow_curve(t)[0],weight)
            else:
                pose = carried(body, overlay, t)
            if not first_person and name.startswith(('sneak', 'crouch')):
                crouch_carry(pose, ready_arm)
            if not first_person and not shooting and name != 'idle':
                fit_movement_seam(pose, aim_basis)
            if not first_person:
                pose = {**pose, QUIVER: quiver_mount()}
            append_frame(rows, offset+t, pose)
        markers.extend((offset+t, label) for t, label in labels)
        offset += duration+.25

    for bone in rows.values():
        for channel in bone:
            compact = {float(np.float32(key[0])): key for key in channel}
            channel[:] = compact.values()
    socket_grip = fingers[SOCKET]
    transform = (*socket_grip[1], *quaternion_matrix(socket_grip[0]), socket_grip[2][0])
    socket = skeleton_socket('RequiemBowRoot', 'Bip01 L Hand', SOCKET, transform)
    return encode_sequence(rows, sorted(markers)), socket


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes', type=Path)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    arrow_curve = retail_arrow_curve((args.meshes / 'w_longbow_steel.nif').read_bytes())
    equip = {}
    for rig, filename in RIGS.items():
        source = (args.meshes / filename).read_bytes()
        assert hashlib.sha256(source).hexdigest() == SOURCES[filename], filename
        body = rig.removesuffix('.1st')
        if body not in equip:
            equip[body] = equip_take(body, (args.meshes / RIGS[body]).read_bytes())
        bank, socket = build(source, rig, equip[body], arrow_curve)
        folder = ROOT / 'Animations' / rig
        outputs = [(folder/'requiem_bow.kf', bank), (folder/'requiem_bow_socket.nif', socket)]
        if not rig.endswith('.1st'):
            q, pos, scale = quiver_mount()
            transform = (*pos, *quaternion_matrix(q), scale[0])
            outputs.append((folder/'requiem_bow_holster.nif',
                            skeleton_socket('RequiemBowHolster', 'Bip01 Spine2', QUIVER, transform)))
        if rig == 'xbase_anim.1st':
            # OpenMW shares the view KF bank but loads skeleton extensions
            # from the directory of the actual female first-person NIF.
            outputs.append((folder.parent/'base_anim_female.1st'/'requiem_bow_socket.nif', socket))
        for path, data in outputs:
            if args.check:
                assert path.read_bytes() == data, path
            else:
                path.parent.mkdir(exist_ok=True)
                path.write_bytes(data)
        print(rig, flush=True)


if __name__ == '__main__':
    main()
