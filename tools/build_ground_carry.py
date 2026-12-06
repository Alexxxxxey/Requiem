"""Build the planted one-handed stance and fit the ground carry to the sheathed gaits."""
import argparse
import json
import math
import re
from pathlib import Path

import numpy as np

import sword_strafe

from build_surface_swim import (CHAIN, ROOT, animation_keys, direction_frame, encode_sequence,
                                local_matrix, matrix_quaternion, read_kf, rotate_joint, sample, tracks, unit)
from bake_furniture_contacts import fit_pose_targets, rig_fk
from build_dive_swim_transition import interpolate
from build_kimodo_run_animation import align, straight_wrist
from build_swim_thrust import axis_rotation, without_wrist_roll

BODIES = {'xbase_anim': 'run_baseline_robert_20261119/male_body.json',
          'xbase_anim_female': 'bodies/female_fit_v1/robert_frame_study_v1/source_body.json',
          'xbase_animkna': 'sleep_motion_20261120/rigs/xbase_animkna.json'}

ARM = ['Bip01 R ' + name for name in ('Clavicle', 'UpperArm', 'Forearm', 'Hand')]
Z = np.array((0., 0., 1.))
DIRECTIONS = {'forward': 0, 'forwardleft': 45, 'forwardright': -45,
              'left': 0, 'right': 0, 'back': 0, 'backleft': -45, 'backright': 45,
              'strafeleft': 0, 'straferight': 0}
STRAIGHT_GAITS = ('walkforward', 'walkback', 'runforward', 'runback', 'jogback')
CARRY_SHOULDER_LEAD = math.radians(37)  # Midway between the two lateral run cycles.
CARRY_SHOULDER_SWING = .45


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


def arm_cycle(bank, group):
    """Shoulder swing on the donor's own footstep clock."""
    donor = tracks(bank)
    start, duration, feet = cycle(bank, group)
    phases = np.arange(64) / 64
    angles = []
    for phase in phases:
        stamp = start + phase*duration
        rotation = np.eye(3)
        for joint in (*CHAIN[:-1], *ARM[:2]):
            rotation = rotation @ local_matrix(sample(donor[joint], stamp))[:3, :3]
        elbow = sample(donor[ARM[2]], stamp)
        upper = rotation @ elbow[1]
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
    def swing_at(phase):
        return np.interp(phase, phases, swing, period=1.0)
    return swing_at


def right_hand(native, running, *, shield_sprint=False):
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
    pitch_axis = np.array((1., 0., 0.))

    # Fit the closed native grip once. After this the blade is a rigid
    # passenger of the hand, including when the ribs turn into a sidestep.
    bend, pitch, arc, follow_gain = (29, -.32, 14, 6) if running else (23, -.42, 10, 6)
    if shield_sprint:
        bend, pitch, arc, follow_gain = 19, -.44, 13, 4
    bend_angle = math.radians(bend)
    base_bend = axis_rotation(hinge,bend_angle) @ straight
    reach = rest[elbow][1] + base_bend @ rest[wrist][1]
    hanging, blade = unit((.44 if running else .31,-.08,-1.)), unit((.48,.78,pitch))
    radial = base_bend.T @ unit(reach)
    cant = math.acos(np.clip(shaft @ radial,-1,1)) - math.acos(hanging @ blade)
    hand = without_wrist_roll(axis_rotation(unit(np.cross(shaft,radial)),cant) @ hand,neutral,fore_axis)
    grip = hand @ local_matrix(rest['Weapon Bone'])[:3,1]
    relaxed = direction_frame(hanging,blade) @ direction_frame(reach,base_bend @ grip).T
    if running and not shield_sprint:
        # Give the closing elbow room beside the ribs as the shoulder swings back.
        outward = axis_rotation(np.array((0.,1.,0.)),math.radians(-5))
        relaxed = outward @ axis_rotation(pitch_axis,math.radians(-6)) @ relaxed
    if not shield_sprint:
        knuckles = np.mean([rest['Bip01 R Finger'+i][1] for i in ('1','2')],axis=0)
        hand = straight_wrist(neutral, fore_axis, knuckles)
    idle_chest = np.eye(3)
    for n in CHAIN[:5]:
        idle_chest = idle_chest @ local_matrix(sample(bones[n],keys['idle: start']))[:3,:3]
    def fit(pose, shoulder, swing, follow):
        chest = np.eye(3)
        for n in CHAIN[:5]:
            chest = chest @ local_matrix(pose[n])[:3,:3]
        ribs = chest @ idle_chest.T
        heading = math.atan2(ribs[1,0],ribs[0,0])
        upper_world = axis_rotation(Z,heading) @ axis_rotation(pitch_axis,math.radians(arc)*swing) @ relaxed
        # The elbow trails the shoulder slightly as the arm reverses.
        bend = axis_rotation(hinge,bend_angle+math.radians(follow_gain*follow-2*swing)) @ straight
        pose.update(rest)
        pose[upper] = [matrix_quaternion((shoulder.T @ upper_world).ravel()), *rest[upper][1:]]
        pose[elbow] = [matrix_quaternion(bend.ravel()), *rest[elbow][1:]]
        pose[wrist] = [matrix_quaternion(hand.ravel()), *rest[wrist][1:]]
    return fit


def lead_sword_shoulder(pose, world, left_room=0, right_room=0):
    """Carry the right shoulder forward while keeping the donor's stride rhythm."""
    right = world[ARM[0]] @ local_matrix(pose[ARM[1]])
    left_socket = world['Bip01 Neck'] @ local_matrix(pose['Bip01 L Clavicle'])
    left = left_socket @ local_matrix(pose['Bip01 L UpperArm'])
    across = right[:3, 3] - left[:3, 3]
    forward = unit(np.cross(Z,across))
    if left_room:
        rotate_joint(pose['Bip01 L UpperArm'],left_socket,forward,math.radians(left_room))
    if right_room:
        rotate_joint(pose[ARM[1]],world[ARM[0]],forward,math.radians(-right_room))
    donor_yaw = math.atan2(across[1], across[0])
    correction = CARRY_SHOULDER_LEAD + CARRY_SHOULDER_SWING * donor_yaw - donor_yaw
    # The thighs branch at Spine. Turn the two chest joints above it and
    # compensate at Head. Neck also parents the shoulder sockets on this rig.
    rotate_joint(pose['Bip01 Spine1'], world['Bip01 Spine'], Z, .5*correction)
    rotate_joint(pose['Bip01 Spine2'], world['Bip01 Spine1'], Z, .5*correction)
    rotate_joint(pose['Bip01 Head'], world['Bip01 Neck'], Z, -correction)


def lower_carry_shoulder(pose, reference_height):
    # Compare socket heights to the neck so root bob and spine lean remain free.
    neck = np.eye(4)
    for n in CHAIN[:-1]:
        neck = neck @ local_matrix(pose[n])
    clav,upper = ARM[:2]
    joint = neck @ local_matrix(pose[clav])
    offset = joint[:3,:3] @ pose[upper][1]
    height = joint[2,3] + offset[2] - neck[2,3]
    if height <= reference_height:
        return
    target_z = reference_height - (joint[2,3] - neck[2,3])
    target = np.r_[unit(offset[:2])*math.sqrt(offset@offset-target_z**2),target_z]
    lowered = align(offset,target) @ joint[:3,:3]
    pose[clav][0] = matrix_quaternion((neck[:3,:3].T @ lowered).ravel())
    pose[upper][0] = matrix_quaternion((lowered.T @ joint[:3,:3] @ local_matrix(pose[upper])[:3,:3]).ravel())


def steady_forward_run(pose, fk):
    world = fk({n: v[:2] for n, v in pose.items()})
    neck, head = CHAIN[-2:]
    neck_basis = world[neck][:3, :3]
    segment = world[head][:3, 3] - world[neck][:3, 3]
    # In a rear view retain a quarter of the donor's lateral neck swing.
    # Rotate about travel so the forward reach of the head stays intact.
    roll = -.75 * math.atan2(segment[0], segment[2])
    upright = axis_rotation(np.array([0., 1., 0.]), roll)
    rotate_joint(pose[neck], world[CHAIN[-3]], np.array([0., 1., 0.]), roll)
    new_neck = upright @ neck_basis
    pose[head][0] = matrix_quaternion((new_neck.T @ world[head][:3, :3]).ravel())

    # Both clavicles branch from Neck. Fit their slope independently so a
    # steadier head does not push the weapon shoulder down on the backswing.
    across = world[ARM[1]][:3, 3] - world['Bip01 L UpperArm'][:3, 3]
    axis = unit(np.cross(Z, across))
    level = axis_rotation(axis, .65 * math.atan2(across[2], np.linalg.norm(across[:2])))
    for side in ('L', 'R'):
        clavicle = 'Bip01 ' + side + ' Clavicle'
        upper = 'Bip01 ' + side + ' UpperArm'
        # Level the socket about the neck, keeping each arm's swing plane.
        # This leaves the free elbow room to pass the ribs on the backswing.
        rotation = new_neck.T @ world[clavicle][:3, :3]
        offset = world[upper][:3, 3] - world[neck][:3, 3]
        anchor = new_neck.T @ level @ offset - rotation @ pose[upper][1]
        pose[clavicle][:2] = [matrix_quaternion(rotation.ravel()), anchor]
        if side == 'L':
            rotate_joint(pose[upper], world[clavicle], axis, math.radians(3))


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


def stance_frames(native, stance, *, turn_chest=False):
    _, fk, planted, solved = stance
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
        fit(pose, shoulder, .08*breath, .08*math.sin(2*math.pi*(phase-.08)))
        if turn_chest:
            lead_sword_shoulder(pose, fk({n:v[:2] for n,v in pose.items()}))
        yield phase*length, pose


def standing_turn(bones, fk, ready, first, *, anatomical=True):
    """Pivot around the stationary actor. Each sole stays in world space until its step."""
    rest = fk({n:v[:2] for n,v in ready.items()})
    # Native turn speed is 1 at 180 degrees/s. Two steps cover 60 degrees.
    angle = math.radians(-60 if first=='R' else 60)
    period = abs(angle)/math.pi
    for phase in np.linspace(0.,1.,61):
        if phase==0 or phase==1:
            yield phase*period,ready
            continue
        targets,poles,soles = {},{},{}
        support = 0.
        for side in ('L','R'):
            u = np.clip(2*phase-(0 if side==first else 1),0.,1.)
            progress = u*u*(3-2*u)
            lift = math.sin(math.pi*u)**2
            # Subtract the heading already supplied by the engine.
            turn = axis_rotation(Z,angle*(progress-phase))
            prefix = 'Bip01 '+side+' '
            thigh,calf,foot = (prefix+n for n in ('Thigh','Calf','Foot'))
            hip,knee,ankle = (rest[n][:3,3] for n in (thigh,calf,foot))
            target = turn@ankle + Z*(4.5*lift)
            pole = knee-hip-(ankle-hip)*((knee[2]-hip[2])/(ankle[2]-hip[2]))
            targets[foot],poles[foot] = target,target+turn@pole
            soles[foot] = turn@rest[foot][:3,:3]
            support += lift*(1 if side=='L' else -1)
        pose = {n:list(v) for n,v in ready.items()}
        pelvis = 'Bip01 Pelvis'
        shift = np.array([2.3*support,.6*support,.65*abs(support)])
        pose[pelvis][1] = pose[pelvis][1]+rest['Bip01'][:3,:3].T@shift
        rotate_joint(pose['Bip01 Spine1'],rest['Bip01 Spine'],np.array((0.,1.,0.)),math.radians(2*support))
        rotate_joint(pose['Bip01 R UpperArm'],rest['Bip01 R Clavicle'],np.array((1.,0.,0.)),
                     math.radians(3*support))
        solved,limited = fit_pose_targets({n:v[:2] for n,v in pose.items()},bones,fk,targets,poles,anatomical=anatomical)
        assert not limited, (first,phase,'turn reach')
        world = fk(solved)
        for side in ('L','R'):
            prefix = 'Bip01 '+side+' '
            foot = prefix+'Foot'
            parent = world[bones[foot]['parent']][:3,:3]
            solved[foot][0] = matrix_quaternion((parent.T@soles[foot]).ravel())
            for joint in ('Thigh','Calf','Foot'):
                bone = prefix+joint
                pose[bone][:2] = solved[bone]
        yield phase*period,pose


def append_standing_turn(rows, labels, offset, bones, fk, ready, direction, *groups, footsteps=False, anatomical=True):
    first = 'R' if direction == 'right' else 'L'
    for elapsed, pose in standing_turn(bones, fk, ready, first, anatomical=anatomical):
        append_frame(rows, offset + elapsed, pose)
    for time, key in ((0, 'start'), (0, 'loop start'), (elapsed, 'loop stop'), (elapsed, 'stop')):
        labels.extend((offset + time, group + ': ' + key) for group in groups)
    if footsteps:
        other = 'left' if direction == 'right' else 'right'
        labels.extend(((offset + elapsed / 2, 'soundgen: ' + direction), (offset + elapsed, 'soundgen: ' + other)))
    return elapsed


def strafe_entry(rows, offset, duration, guard, ready, landing, travel, native_start, *, lead_left_elbow=False,
                 delay_left_shoulder=False, soles=None):
    # Use the stock entrance clock to settle from ready into the first footfall.
    _,fk,_,standing = guard
    toes = ('Bip01 L Toe0','Bip01 R Toe0')
    if soles:
        def floor(world):
            return min(world[n][2,3]+min(points @ world[n][2,:3]) for n,points in soles.items())
        low = floor(fk({n:v[:2] for n,v in ready.items()}))
        high = floor(fk({n:v[:2] for n,v in landing.items()}))
    for phase in np.linspace(0., 1., round(duration*(120 if soles else 60))+1)[:-1]:
        weight = phase**2 * (3 - 2*phase)
        pose = {bone: [interpolate(a, b, weight, quaternion=(i == 0))
                       for i, (a, b) in enumerate(zip(ready[bone], values))]
                for bone, values in landing.items()}
        if lead_left_elbow:
            # Pick up the free hand before the pelvis moves over the right foot.
            elbow = 'Bip01 L Forearm'
            pose[elbow][0] = interpolate(ready[elbow][0],landing[elbow][0],
                                        weight+.65*weight*(1-weight),quaternion=True)
        if delay_left_shoulder:
            # Allow the rear thigh to pass before the open hand swings inward.
            arm = 'Bip01 L UpperArm'
            pose[arm][0] = interpolate(ready[arm][0],landing[arm][0],weight**1.6,quaternion=True)
        xy = travel(native_start + phase*duration)
        # Blending flexed knees to the moving pose can drive the support toe
        # through the floor between the two grounded endpoint poses.
        world = fk({n:v[:2] for n,v in pose.items()})
        if soles:
            # The captured walk rolls onto the forefoot. Keep the actual sole
            # on the floor as its contact moves away from the toe joint.
            lift = low+(high-low)*weight-floor(world)
        else:
            lift = max(0.,*(standing[n][2,3]-world[n][2,3] for n in toes))
        pose['Bip01'][1] = (*xy, pose['Bip01'][1][2]+lift)
        append_frame(rows, offset + phase*duration, pose)


def bank_for(path):
    return read_kf(path.read_bytes())


def mirrored_shield_walk(stance, ready, bank, opposite):
    """Reflect the opposite shield walk at its actual feet, including pelvis travel."""
    bones, fk, _, _ = stance
    source = tracks(bank)
    start, duration, plants = cycle(bank,'requiemgroundshieldwalk'+opposite)
    lower = [n for n in ready if n in CHAIN[:3] or n.endswith((' Thigh',' Calf',' Foot',' Toe0'))]
    flip = np.diag((-1.,1.,1.))
    bind = {n:np.asarray(bones[n]['world'])[:3,:3] for n in lower}
    other = {n:n.replace(' L ',' @ ').replace(' R ',' L ').replace(' @ ',' R ') for n in lower}
    chest = 'Bip01 Spine1'
    standing = fk({n:v[:2] for n,v in ready.items()})
    stride = sample(source['Bip01'],start+duration)[1][0]-sample(source['Bip01'],start)[1][0]

    motion = {n:source[n] for n in (*lower,chest) if n in source}
    first = fk({n:sample(c,start)[:2] for n,c in motion.items()})[chest][:3,:3]
    def fit(pose, phase):
        world = fk({n:sample(c,start+phase*duration)[:2] for n,c in motion.items()})
        mirrored = {}
        for n in lower:
            donor = other[n]
            transform = np.eye(4)
            transform[:3,:3] = flip @ world[donor][:3,:3] @ bind[donor].T @ flip @ bind[n]
            transform[:3,3] = flip @ world[donor][:3,3]
            mirrored[n] = transform
        # The reflection reverses the root heading by half a turn. Express the
        # same world-space pelvis and feet under the standing root so OpenMW
        # can blend either sidestep directly to idle at any footfall.
        mirrored['Bip01'][:3,:3] = standing['Bip01'][:3,:3]
        for n,transform in mirrored.items():
            parent = bones[n]['parent']
            local = np.linalg.solve(mirrored[parent],transform) if parent else transform
            pose[n][:2] = [matrix_quaternion(local[:3,:3].ravel()),local[:3,3]]
        # The capture uses the rig's bind lengths. The drawn stance has
        # slightly different shin/thigh lengths. Fit those to the same soles.
        targets = {}
        for side in ('L','R'):
            calf,foot = ('Bip01 '+side+' '+joint for joint in ('Calf','Foot'))
            pose[calf][1],pose[foot][1] = ready[calf][1],ready[foot][1]
            targets[foot] = mirrored[foot][:3,3]
        legs,limited = fit_pose_targets({n:pose[n][:2] for n in lower},bones,fk,targets)
        assert not limited, ('mirrored walk beyond reach',opposite,phase)
        for n in legs:
            pose[n][:2] = legs[n]
        # Share the capture's weight shift above the hips with the weapon-only carry.
        for n in (*CHAIN[3:], 'Bip01 L Clavicle','Bip01 R Clavicle'):
            pose[n][:2] = ready[n][:2]
        rock = flip @ world[chest][:3,:3] @ first.T @ flip
        pose[chest][0] = matrix_quaternion((mirrored['Bip01 Spine'][:3,:3].T @ rock @ standing[chest][:3,:3]).ravel())
        for n in ('Bip01 L UpperArm','Bip01 L Forearm','Bip01 L Hand'):
            pose[n][0] = interpolate(ready[n][0],pose[n][0],.25,quaternion=True)
    return fit, round(duration*60), -stride, {'left':plants['right'],'right':plants['left']}


def build(meshes, rig):
    shared = ROOT/'Animations/xbase_anim'
    is_beast = rig == 'xbase_animkna'
    native = bank_for(meshes/('xbase_animkna.kf' if is_beast else 'xbase_anim.kf'))
    native_tracks = tracks(native)
    stance = stance_legs(native,is_beast)
    gait_reference = next(stance_frames(native, stance))[1]
    donors = {'walkforward': native, 'walkback': native, 'runforward': native, 'runback': native}
    if not is_beast:
        donors.update(walkback=bank_for(shared/'zz_requiem_walkback.kf'),
                      runforward=bank_for(shared/'zz_requiem_kimodo_run.kf'))
        if rig == 'xbase_anim_female':
            donors['walkforward'] = bank_for(ROOT/'Animations'/rig/'zz_requiem_walk.kf')
    donors['runback'] = bank_for(shared/'zz_requiem_directional_run.kf')
    arm_cycles = {}
    # Use the measured shoulder reversals from the existing Kimodo run take.
    # Foot contacts below put that small pendulum on each actual gait clock.
    kimodo = bank_for(ROOT/'docs/assets/mixamo_slow_run_20261119/comparison_reference_v4.kf')
    run_swing = arm_cycle(kimodo,'runforward')
    _,_,kimodo_feet = cycle(kimodo,'runforward')
    sword_cycles = {}
    config = (ROOT/'scripts/Requiem/balance_config.lua').read_text()
    distances = {key:float(value) for key,value in
                 re.findall(r'^\s*crossover(RunLeft|RunRight)Distance\s*=\s*([\d.]+)',config,re.M)}
    run = donors['runforward']
    run_start, run_length, run_feet = cycle(run,'runforward')
    left_arm = {n:ch for n,ch in tracks(run).items()
                if n.startswith('Bip01 L ') and n.split()[-1].startswith(('UpperArm','Forearm','Hand','Finger'))}
    def free_arm(phase):
        t = run_start + run_length*foot_phase(phase,sword_strafe.contacts(False),run_feet)
        return {n:sample(ch,t) for n,ch in left_arm.items()}
    for side in ('left','right'):
        source = 'run'+side
        _,length,_ = cycle(native,source+'1h')
        sword_cycles[source] = sword_strafe.running_cycle(stance,gait_reference,free_arm,
            right_hand(native,running=True),distances['Run'+side.title()],
            max(48,round(length*60)),rightward=side=='right')
    # Retain the little vertical motion present in the two lateral captures.
    lateral_heights = []
    for frames in sword_cycles.values():
        heights = []
        for frame in frames:
            world = stance[1]({n:v[:2] for n,v in frame.items()})
            heights.append(world[ARM[1]][2,3]-world['Bip01 Neck'][2,3])
        lateral_heights.append(heights)
    relaxed_height = np.mean([np.mean(h) for h in lateral_heights])
    shoulder_range = np.mean([np.ptp(h) for h in lateral_heights]) / 2
    from standing_dodge_strafe import sole_points
    body = json.loads((ROOT/'docs/assets'/BODIES[rig]).read_text())
    soles = {'Bip01 '+s+' Foot':sole_points(body,'Bip01 '+s+' Foot','Bip01 '+s+' Toe0') for s in ('L','R')}
    shield_walk = bank_for(ROOT/'Animations'/rig/'requiem_shield_strafe.kf')
    walks = {side:mirrored_shield_walk(stance,gait_reference,shield_walk,opposite)
             for side,opposite in (('left','right'),('right','left'))}
    guard = sword_strafe.planted_guard(stance,gait_reference,sword_cycles['runright'])
    idle = list(stance_frames(native,guard,turn_chest=True))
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
            if mode=='run':
                swing, swing_feet = run_swing, kimodo_feet
            else:
                if group not in arm_cycles:
                    arm_cycles[group] = arm_cycle(bank,group)
                swing = arm_cycles[group]
                _,_,swing_feet = cycle(bank,group)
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
                entry = ca - animation_keys(clockbank)[clock+': start']
                if offset < entry:
                    offset = entry
                count = max(48, round(length*60))
                sword_run = lateral and mode=='run'
                if lateral:
                    reverse = direction.endswith('left')
                    if sword_run:
                        distance = -distances['RunLeft'] if reverse else distances['RunRight']
                        feet = sword_strafe.contacts(reverse)
                        sword_cycle = sword_cycles[source]
                        assert len(sword_cycle)==count
                    else:
                        step, count, distance, feet = walks['left' if reverse else 'right']
                    origin = np.asarray(sample(clockroot,ca)[1])[:2]
                    stride = np.array([distance,0.])
                    def travel(t):
                        return origin+((t-ca)/length)*stride
                base_start, base_length, _ = cycle(native, carrier)
                for k in range(count+1):
                    phase = k/count
                    if sword_run:
                        frame = sword_cycle[(-k if reverse else k) % count]
                        pose = {n:list(v) for n,v in frame.items()}
                    else:
                        donor_phase = foot_phase(phase,feet,contacts)
                        t = a+donor_phase*duration
                        pose = {n:sample(donor[n],t) if n in donor else sample(track,base_start+phase*base_length)
                                for n,track in native_tracks.items()}
                        if lateral:
                            step(pose,phase)
                            # The free elbow follows the same-side running arm, at walking cadence.
                            clock = run_start + run_length*foot_phase(phase,feet,run_feet)
                            for n in ('Bip01 L UpperArm','Bip01 L Forearm','Bip01 L Hand'):
                                pose[n][0] = interpolate(pose[n][0],sample(left_arm[n],clock)[0],.65,quaternion=True)
                        parent = np.eye(4)
                        world = {}
                        for bone in (*CHAIN[:-1], ARM[0]):
                            parent = parent @ local_matrix(pose[bone])
                            world[bone] = parent
                        arm_phase = foot_phase(phase,feet,swing_feet)
                        fit(pose,world[ARM[0]][:3,:3],swing(arm_phase),swing(arm_phase-.08))
                        # Leave room for the passing thigh as the ribs turn into the walk.
                        walking = mode=='walk'
                        lead_sword_shoulder(pose,world,left_room=5 if walking and backing else 0,
                            right_room=(10 if lateral else 5) if walking and not backing else 0)
                        # The native armed torso applies one quarter of the diagonal yaw.
                        yaw = math.radians(degrees)
                        for bone, parent_name, delta in [('Bip01 Spine1','Bip01 Spine',.25*yaw),
                                                         ('Bip01 Head','Bip01 Neck',-.25*yaw)]:
                            if delta:
                                parent_rot = world[parent_name][:3,:3]
                                local = local_matrix(pose[bone])[:3,:3]
                                pose[bone][0] = matrix_quaternion((parent_rot.T @ axis_rotation(Z,delta) @ parent_rot @ local).ravel())
                        if not lateral:
                            lower_carry_shoulder(pose, relaxed_height+shoulder_range*swing(arm_phase))
                        if source == 'runforward':
                            steady_forward_run(pose, stance[1])
                    # Match the native movement accumulation on its original axes.
                    xy = travel(ca+phase*length) if lateral else sample(clockroot, ca+phase*length)[1]
                    pose['Bip01'][1] = (*xy[:2],pose['Bip01'][1][2])
                    if entry and k == 0:
                        if not lateral:
                            def travel(t):
                                return sample(clockroot,t)[1][:2]
                        strafe_entry(rows, offset-entry, entry, guard,idle[0][1],
                                     pose, travel, ca-entry,lead_left_elbow=sword_run and not reverse,
                                     delay_left_shoulder=source=='walkleft',soles=soles if mode=='walk' else None)
                    append_frame(rows, offset+phase*length, pose)
                for g in (name,name.replace('requiemground','requiemcarry')):
                    labels.extend((offset+dt,g+': '+key) for dt,key in (
                        (-entry,'start'),(0,'loop start'),(length,'loop stop'),(length,'stop')))
                for side, contact in feet.items():
                    stamp = offset+contact*length
                    labels.append((stamp, name+': '+side+' plant'))
                    if lateral:
                        # Only the full-body crossover owns the audible footfalls.
                        labels.append((stamp, 'soundgen: '+side))
                offset += length+.25
    for dt, pose in idle:
        append_frame(rows, offset+dt, pose, start_idle=(dt==0))
    for group in ('requiemgroundidle', 'requiemcarryidle'):
        for dt, key in ((0,'start'),(0,'loop start'),(idle[-1][0],'loop stop'),(idle[-1][0],'stop')):
            labels.append((offset+dt, group+': '+key))
    offset += idle[-1][0]+.25
    for direction in ('left', 'right'):
        length = append_standing_turn(rows, labels, offset, guard[0], guard[1], idle[0][1], direction,
                                      'requiemgroundturn'+direction, 'requiemcarryturn'+direction)
        offset += length + .25
    # Shield and bare-sword legs share these keys, including the entrance
    # and both plant markers. Each equipment pose has its own runtime owner.
    shared = {'requiemground'+gait for gait in STRAIGHT_GAITS}
    labels += [(t,label.replace('requiemground','requiemgroundshield',1))
               for t,label in labels if label.partition(':')[0] in shared]
    return encode_sequence(rows,sorted(labels))


def build_draw(meshes, rig):
    from one_handed_draw import build_draw as fit_draw
    return fit_draw(meshes,rig)


if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    parser.add_argument('--check',action='store_true')
    parser.add_argument('--draw',action='store_true',help='fit the equip interval to the built one-handed stance')
    args=parser.parse_args()
    for rig in ('xbase_anim','xbase_anim_female','xbase_animkna'):
        if args.draw:
            from one_handed_draw import build_draw_belt, build_sheath, crouch_transfer
            from build_female_locomotion_pack import compose
            draw = build_draw(args.meshes,rig)
            fitted = read_kf(draw)
            native = bank_for(args.meshes/('xbase_animkna.kf' if rig=='xbase_animkna' else 'xbase_anim.kf'))
            sheath = build_sheath(fitted,native)
            keys = animation_keys(native)
            start,attach,end = [keys['weapononehand: equip '+k] for k in ('start','attach','stop')]
            kneeling_draw = compose([crouch_transfer(fitted,group,attach-start,end-start,drawing=True,grip=grip)
                                    for group,grip in [('rqcrouchdraw','sword'),('rqcrouchdrawarmed','armed')]],.1)
            returning = read_kf(sheath)
            marks = animation_keys(returning)
            kneeling_sheath = compose([crouch_transfer(returning,'rqcrouchsheath'+suffix,
                                       marks['requiemswordsheath: seated'],marks['requiemswordsheath: stop'],
                                       drawing=False,turn=turn)
                                      for suffix,turn in [('',0),('right',-90),('left',90)]],.1)
            belt = build_draw_belt(rig,fitted)
            outputs = [('requiem_sword_draw.kf',draw),('requiem_sword_draw_stride.kf',belt),
                       ('requiem_sword_sheath.kf',sheath),
                       ('requiem_crouch_sheath.kf',kneeling_sheath),('requiem_crouch_draw.kf',kneeling_draw),
                       ('requiem_crouch_sheath_stride.kf',build_draw_belt(rig,fitted,crouched=True))]
            # OpenMW reads blend rules from the incoming KF's companion file.
            # Interpolating between belt samples leaves the casing behind the hilt.
            rule = b'blending_rules:\n  - from: "*"\n    to: "*"\n    easing: linear\n    duration: 0\n'
            outputs.extend((Path(name).with_suffix('.yaml').name,rule) for name,_ in outputs.copy())
        else:
            outputs = [('requiem_ground_carry.kf',build(args.meshes,rig))]
        for name,data in outputs:
            path=ROOT/'Animations'/rig/name
            if args.check:
                assert path.read_bytes()==data,path
            else:
                path.write_bytes(data)
            print(rig,name,len(data))
