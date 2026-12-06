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
from bake_furniture_contacts import fit_pose_targets, rig_fk

from build_bed_animation import SOURCES, encode_sequence
from build_casting_animation import RIGS
from build_dive_swim_transition import interpolate
from build_ground_carry import BODIES, CHAIN, STRAIGHT_GAITS, append_frame, append_standing_turn, bank_for
from build_kimodo_run_animation import align, build as retarget_body, solve_leg_target
from build_offhand_throw_animation import (
    Reader, read_keyframe_data, node_transform_offset, animation_keys, matrix_quaternion, mirror_value, quaternion_matrix, read_kf,
    skeleton_socket, tracks,
)
from build_surface_swim import ROOT, TO_NATIVE, local_matrix, sample, unit
from shield_spine import heading, limited, wrapped

SOCKET = 'Weapon Bone Left'
EQUIP_SAMPLES = ROOT / 'docs/assets/bow_20261202/Standing_Equip_Bow'
QUIVER = 'Bip01 MarksmanBow'
GRIP_PHASE = 8/27  # The left hand meets the holstered bow on source sample 8.
SHOT_SAMPLES = ROOT / 'docs/assets/bow_20261201'
DRAW, AIM, RELEASE = 'Standing_Draw_Arrow', 'Standing_Aim_Idle_01', 'Standing_Aim_Recoil'
DIRECTIONS = ('forward', 'back', 'left', 'right')
DIRECTIONAL_JUMPS = ('jumpwalkback', 'jumpwalkleft', 'jumpwalkright',
                     'jumpback', 'jumpforwardleft', 'jumpforwardright')
DIAGONAL_JUMPS = {
    straight+'diagonal'+side: (straight, sideways+side)
    for straight, sideways in (('jumpwalk','jumpwalk'), ('jumpwalkback','jumpwalk'),
                               ('jumpforward','jumpforward'), ('jumpback','jumpforward'))
    for side in ('left','right')
}
RUN_POSTURES = {
    'requiembowposture'+gait+side: (gait, (45 if side=='left' else -45) * (1 if gait=='runforward' else -1))
    for gait in ('runforward','runback','jogback') for side in ('left','right')
}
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


def diagonal_jump(straight, lateral):
    """Keep the longitudinal take's clock and land on the lateral take's foot."""
    def clock(clip):
        keys = {label:t-clip.start for t, label in clip.labels}
        return [keys[clip.group+': '+phase] for phase in ('start','apex','land','stop')]

    forward_times, side_times = clock(straight), clock(lateral)
    rows = {}
    stamps = set(np.linspace(0, forward_times[-1], round(forward_times[-1]*120)+1))
    stamps.update(forward_times)
    for t in sorted(stamps):
        side_time = np.interp(t, forward_times, side_times)
        # Both directions contribute to the tuck. Shift onto the outside foot
        # during descent so the two donors never average away ground contact.
        weight = .5 + .5*ramp(t,forward_times[1],forward_times[2])
        append_frame(rows,t,mix_pose(straight.pose(t),lateral.pose(side_time),weight))
    labels = [(t-straight.start,label) for t,label in straight.labels]
    return Clip(read_kf(encode_sequence(rows,labels)),straight.group)


def distribute_diagonal_turn(pose, degrees, bind):
    # Armed movement adds the full heading to the hips, a quarter to the
    # chest and none to the gaze. Fit the *rendered* joints so the side-on
    # bow stance and native turn cannot combine into a crease at the waist.
    theta = np.deg2rad(degrees)
    world, bearing = {}, {}
    parent = np.eye(3)
    for bone in CHAIN:
        parent = parent @ rotation(pose,bone)
        world[bone] = parent
        bearing[bone] = heading(parent @ bind[bone].T)
    hips = bearing['Bip01 Pelvis'] + theta
    chest = hips + limited(wrapped(bearing['Bip01 Spine2'] + theta/4 - hips),20,46)
    eyes = bearing['Bip01 Head']
    targets = (hips + .46*(chest-hips), chest, chest + .52*wrapped(eyes-chest), eyes)
    previous_delta = 0.
    for bone, parent_bone, target in zip(CHAIN[3:], CHAIN[2:], targets):
        native = 0. if bone=='Bip01 Head' else theta/4
        delta = wrapped(target-bearing[bone]-native)
        correction = Rotation.from_euler('z',delta-previous_delta).as_matrix()
        set_rotation(pose,bone,world[parent_bone].T @ correction @ world[bone])
        previous_delta = delta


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
    shot = mirrored(native.pose(pose_time))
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


# Retain a smaller share of the donor's angular excursion on the bow side.
# The limits are per joint, in degrees, relative to the standing bow pose.
CARRY_SWAY = {
    'Bip01 Spine1': (.30, 4), 'Bip01 Spine2': (.25, 3),
    'Bip01 Neck': (.20, 3), 'Bip01 Head': (.30, 4),
    'Bip01 L Clavicle': (.20, 3), 'Bip01 L UpperArm': (.20, 5),
    'Bip01 L Forearm': (.20, 4), 'Bip01 L Hand': (.12, 2),
    'Bip01 R Clavicle': (.40, 6), 'Bip01 R UpperArm': (.70, 28),
    'Bip01 R Forearm': (.65, 20), 'Bip01 R Hand': (.40, 12),
}


def stance_carry(pose, rest, centers):
    for bone, (gain, limit) in CARRY_SWAY.items():
        delta = Rotation.from_matrix(rotation(pose, bone) @ centers[bone].T).as_rotvec()
        magnitude = np.linalg.norm(delta)
        angle = np.deg2rad(limit)
        # Smooth saturation keeps the reversal at each footfall continuous.
        if magnitude > 1e-8:
            delta *= angle * np.tanh(gain * magnitude / angle) / magnitude
        pose[bone] = list(rest[bone])
        set_rotation(pose, bone, Rotation.from_rotvec(delta).as_matrix() @ rotation(rest, bone))


def standing_bow_jump(rest, bones):
    fk = rig_fk(bones)
    planted = {n:v[:2] for n,v in rest.items()}
    world = fk(planted)

    def frame(sway, t, apex, land, stop):
        if t<=0 or t>=stop:
            return rest
        tuck = ramp(t,0,apex)*(1-ramp(t,apex,land))
        compress = ramp(t,apex,land)*(1-ramp(t,land,stop))
        # The capsule supplies travel. Tuck both legs from the archer's
        # own staggered footprints and absorb contact over those same feet.
        pose = dict(planted)
        hips = 'Bip01 Pelvis'
        drop = np.array([0.,0.,-2*tuck-5*compress])
        pose[hips] = [rest[hips][0],rest[hips][1]+world['Bip01'][:3,:3].T @ drop]
        targets = {foot:world[foot][:3,3]+tuck*np.array(offset) for foot,offset in
                   (('Bip01 L Foot',(0.,-3.,13.)),('Bip01 R Foot',(0.,4.,17.)))}
        fitted,_ = fit_pose_targets(pose,bones,fk,targets)
        result = {n:[*v,rest[n][2]] for n,v in fitted.items()}
        for n in CARRY_SWAY:
            result[n][0] = interpolate(rest[n][0],sway[n][0],tuck+compress,True)
        return result
    return frame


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

    sword_steps = bank_for(folder/'requiem_ground_carry.kf') if not first_person else None
    if not first_person:
        bones = json.loads((ROOT/'docs/assets'/BODIES[rig]).read_text())['bones']
        spine_bind = {bone:np.array(bones[bone]['world'])[:3,:3] for bone in CHAIN}
        shared = ROOT/'Animations/xbase_anim'
        sneak_steps = bank_for(shared/'zz_requiem_crouch_walk.kf')
        dress_step = bank_for(shared/'requiemcrouchforwarddress.kf')

    def gait(name):
        """Return the body's clock and the matching shield upper-body layer."""
        if first_person:
            group = name + '1h'
            return Clip(stock, group), shield('actions', 'requiemshieldgrip'+group)
        if name.startswith('sneak'):
            return Clip(sneak_steps, 'requiemcrouch'+name[5:]), None
        if name.startswith('crouchrun'):
            return Clip(sneak_steps, 'requiem'+name), None
        if name=='crouchforwarddress':
            return Clip(dress_step, 'requiem'+name), None
        if name.startswith('crouch'):
            suffix = name[6:]
            return shield('crouch', 'requiemcrouch'+suffix+'armedshield'), None
        if name in DIAGONAL_JUMPS:
            forward, lateral = DIAGONAL_JUMPS[name]
            return diagonal_jump(shield('jump','requiem'+forward+'shield'),
                                 shield('jump','requiem'+lateral+'shield')), None
        if name in DIRECTIONAL_JUMPS:
            return shield('jump', 'requiem'+name+'shield'), None
        if name in ('jump','jumpstanding'):
            return shield('jump', 'requiemjumpstandingshield'), None
        if name in STRAIGHT_GAITS:
            return Clip(sword_steps, 'requiemground'+name), shield('front','requiemshieldfront'+name)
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

    def movement_pose(body, overlay, stamp):
        pose = carried(body, overlay, stamp)
        if not first_person:
            fit_movement_seam(pose, aim_basis)
        return pose

    idle_body, idle_overlay = gait('idle')
    if first_person:
        left = {**idle, **idle_overlay.pose(0)}
        shoulder = arm_chain(left, 'L')[0][:3, :3]
        _, h, _, f = arm_chain(left, 'L')
        target = arm_chain(grip, 'L')[-1][:3, 3]
        view_lift = shoulder.T @ align(f[:3, 3]-h[:3, 3], target-h[:3, 3]) @ shoulder
    rest_reference = carried(idle_body, idle_overlay, 0)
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
            weight = ramp(phase,0.,GRIP_PHASE)*(1-ramp(phase,GRIP_PHASE,16/27))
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
    stow_start = clock['unequip start']
    stow_length = donor.end - donor.start
    stow_detach = stow_start + stow_length*(1-GRIP_PHASE)
    stow_stop = stow_start + stow_length
    empty = {**bare, SOCKET: rest[SOCKET]}
    del empty['Weapon Bone']
    if not first_person:
        # Keep the motion root stationary. Put the retail idle's root offset
        # on the pelvis so the last pose meets the visible unarmed body.
        empty['Bip01 Pelvis'] = list(empty['Bip01 Pelvis'])
        empty['Bip01 Pelvis'][1] = (empty['Bip01 Pelvis'][1] +
            rotation(empty,'Bip01').T @ empty['Bip01'][1])
        empty['Bip01'] = [empty['Bip01'][0], (0.,0.,0.), empty['Bip01'][2]]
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
        groups.append('jogback')
        groups.extend(DIRECTIONAL_JUMPS)
        groups.extend(DIAGONAL_JUMPS)
        groups.extend(RUN_POSTURES)
        groups.append('jumpstanding')
        hop = standing_bow_jump(rest,bones)
    for requested in ['bowandarrow', *groups]:
        posture = RUN_POSTURES.get(requested)
        name = posture[0] if posture else requested
        if not first_person and name in ('turnleft', 'turnright'):
            # The equip capture retains its own femur roll, especially on the beast rig.
            append_standing_turn(rows, markers, offset, bones, rig_fk(bones), {**rest, QUIVER: quiver_mount()},
                                 name[4:], name+'bow', footsteps=True, anatomical=False)
            # Other bow groups retain their original bank times.
            clock_keys = animation_keys(stock)
            native = name+'1h'
            offset += clock_keys[native+': stop'] - clock_keys[native+': start'] + .25
            continue
        shooting = name == 'bowandarrow'
        body, overlay = (shot, None) if shooting else gait(name)
        fitted_jump = name in DIRECTIONAL_JUMPS or name in DIAGONAL_JUMPS
        custom = fitted_jump or name.startswith('crouch') or name in ('jogback','jumpstanding')
        target = name if shooting else ('requiem' if custom else '') + name + 'bow'
        if posture:
            target = requested
        duration = body.end-body.start
        labels = [(t-body.start, label.replace(body.group+':', target+':', 1)) for t, label in body.labels]
        if posture:
            phase_labels = {target+': '+k for k in ('start','loop start','loop stop','stop')}
            labels = [(t,label) for t,label in labels if label in phase_labels]
        elif not first_person and name in STRAIGHT_GAITS:
            # Native bow groups own their audio. Shield steps use the same
            # two silent markers while their underlying engine gait sounds.
            labels += [(t, 'soundgen: '+side) for t, label in labels for side in ('left','right')
                       if label == target+': '+side+' plant']
        if not first_person and name.startswith('sneak'):
            # Native NPC gait and the player's crouch presenter share one sequence.
            alias = 'requiemcrouch'+name[5:]+'bow'
            labels += [(t, label.replace(target+':', alias+':', 1)) for t, label in labels
                       if label.startswith(target+':')]
        if not first_person and name == 'jump':
            apex = next(t for t, label in labels if label == target+': apex')
            labels.extend((apex, target+': '+key) for key in ('loop start','loop stop'))
        sneak_stride = not first_person and (name.startswith(('sneak','crouchrun')) or name=='crouchforwarddress')
        moving = not shooting and name != 'idle' and not sneak_stride
        if moving:
            # Centre the donor motion on its own cycle. A shield strafe or
            # crouch can face a different direction even at its quietest pose.
            times = {label.split(': ')[1]: t for t, label in labels if label.startswith(target+':')}
            begin, end = times.get('loop start', 0.), times.get('loop stop', duration)
            if end <= begin:
                begin, end = 0., duration
            rotations = {bone: [] for bone in CARRY_SWAY}
            for stamp in np.linspace(begin, end, 24, endpoint=False):
                donor_pose = movement_pose(body, overlay, stamp)
                for bone in rotations:
                    rotations[bone].append(rotation(donor_pose, bone))
            centers = {n: Rotation.from_matrix(values).mean().as_matrix() for n, values in rotations.items()}
        stamps = set(np.linspace(0, duration, round(duration*60)+1))
        if not first_person and (name in STRAIGHT_GAITS or fitted_jump or sneak_stride):
            # The sword entrance and foot plants can fall between 60 Hz
            # samples. Keep those authored keys when changing the spine basis.
            for bone, channels in body.channels.items():
                if sneak_stride or bone in CHAIN[:3] or any(joint in bone for joint in ('Thigh','Calf','Foot','Toe','Tail')):
                    for _, keys in channels:
                        stamps.update(time-body.start for time, *_ in keys if body.start < time < body.end)
        if shooting:
            # The holster is last in this group. Extend just its tail while
            # leaving the bow mesh's equip and shot controller clock intact.
            retimed = {'bowandarrow: unequip detach': stow_detach, 'bowandarrow: unequip stop': stow_stop}
            labels = [(retimed.get(label,t),label) for t,label in labels]
            duration = stow_stop
            stamps = {t for t in stamps if t < stow_start}
            stamps.update(np.linspace(stow_start,stow_stop,round(stow_length*60)+1))
        stamps.update(t for t, _ in labels)
        if shooting and not first_person:
            stamps.update(np.linspace(attach,clock['shoot min attack'],89))
            stamps.add(clear)
        for t in sorted(stamps):
            if shooting and t <= clock['equip stop']:
                phase = np.interp(t, [0., clock['equip attach'], clock['equip stop']], [0., GRIP_PHASE, 1.])
                pose = equip_pose(phase)
            elif name == 'idle' or (shooting and t < clock['shoot start']):
                pose = rest
            elif shooting and t >= stow_start:
                phase = np.clip((stow_stop-t)/stow_length,0.,1.)
                pose = equip_pose(phase)
                if t > stow_detach:
                    pose = mix_pose(pose,empty,ramp(t,stow_detach,stow_stop))
            elif shooting and t > clock['shoot follow stop']:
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
            elif sneak_stride:
                # The sheathed stride supplies both arms. Close only the bow
                # fingers and keep the attachment on the existing left socket.
                pose = {**idle, **body.pose(t)}
                pose.pop('Weapon Bone', None)
                pose.update({n:v for n,v in fingers.items() if n.startswith('Bip01 L Finger') or n==SOCKET})
                fit_movement_seam(pose, aim_basis)
            else:
                pose = movement_pose(body, overlay, t)
                stance_carry(pose, rest, centers)
                if name=='jumpstanding':
                    pose = hop(pose,t,times['apex'],times['land'],duration)
                if posture:
                    distribute_diagonal_turn(pose,posture[1],spine_bind)
                    pose = {bone:pose[bone] for bone in ('Bip01 Spine1','Bip01 Spine2','Bip01 Neck','Bip01 Head')}
                if not first_person and name.startswith(('sneak', 'crouch')):
                    # Bring the grip in front of the ribs and turn both limbs
                    # across the body so the lower tip clears the rising knee.
                    move_wrist(pose, 'L', np.array([11., 12., 12.5]))
                    _, _, fore, wrist = arm_chain(pose,'L')
                    turn = Rotation.from_euler('z',-38,degrees=True).as_matrix()
                    set_rotation(pose,'Bip01 L Hand',fore[:3,:3].T @ turn @ wrist[:3,:3])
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
