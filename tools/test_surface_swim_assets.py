"""Check the installed Swim clips against their native clocks, planar travel and waterline."""
import argparse
import json
import struct
from pathlib import Path

import numpy as np

from build_bed_animation import parent
from build_surface_swim import (CAPTURE, CHAIN, GROUPS, LIP, ROOT, TO_NATIVE, animation_keys, local_matrix,
                                matrix_quaternion, node_transform_offset, read_kf, sample, tracks, unit)


def joint_angles(base, joint, end):
    first, second = base-joint, end-joint
    cosine = np.sum(first*second, axis=1)/(np.linalg.norm(first, axis=1)*np.linalg.norm(second, axis=1))
    return np.degrees(np.arccos(np.clip(cosine, -1., 1.)))


def check_stroke(group, stroke, start, stop, surface=True):
    names = ('Bip01 Spine2', 'Bip01 Pelvis', 'Bip01 R Hand', 'Bip01 L Hand',
             'Bip01 R Foot', 'Bip01 L Foot', 'Bip01 Neck', 'Bip01 L UpperArm', 'Bip01 R UpperArm',
             'Bip01 R Thigh', 'Bip01 L Thigh', 'Bip01 R Forearm', 'Bip01 L Forearm',
             'Bip01 R Calf', 'Bip01 L Calf')
    samples = []
    toes = []
    sole_axes = []
    for stamp in np.linspace(start, stop, 121):
        matrices = {}

        def world(name):
            if name not in matrices:
                local = local_matrix(sample(stroke[name], stamp))
                upstream = parent(name)
                matrices[name] = world(upstream) @ local if upstream else local
            return matrices[name]

        root = world('Bip01')[:3, 3].copy()
        root[2] = 119.7
        samples.append([world(name)[:3, 3] - root for name in names])
        if surface and group.endswith('forward'):
            for side in ('L', 'R'):
                prefix = f'Bip01 {side} '
                hand = world(prefix+'Hand')
                knuckle = hand @ local_matrix(sample(stroke[prefix+'Finger1'], stamp))
                finger = knuckle @ local_matrix(sample(stroke[prefix+'Finger11'], stamp))
                forearm_axis = (hand-world(prefix+'Forearm'))[:3, 3]
                hand_axis = (knuckle-hand)[:3, 3]
                cosine = hand_axis @ forearm_axis / (np.linalg.norm(hand_axis)*np.linalg.norm(forearm_axis))
                assert cosine > np.cos(np.deg2rad(35)), (group, side, 'bent wrist')
                assert max(knuckle[2, 3], finger[2, 3]) < root[2]-1, (group, side, 'exposed fingers')
                foot = world('Bip01 '+side+' Foot')
                toe = 'Bip01 '+side+' Toe0'
                # Beast toes are separate joints. The common rigid foot has no toe joint.
                tip = sample(stroke[toe], stamp)[1] if toe in stroke else (5., 15.7, .8 if side == 'L' else -.8)
                toes.append((foot @ [*tip, 1])[:3] - root)
                sole_axes.append(foot[0, 2])
    (chest, hips, right_hand, left_hand, right_foot, left_foot, neck, left, right,
     right_thigh, left_thigh, right_elbow, left_elbow, right_knee, left_knee) = np.swapaxes(samples, 0, 1)
    if group.endswith('forward'):
        # Measure toward the head along the swimmer's body. A world-Z test
        # alone misses a shrug when the body lies almost horizontally.
        axis = neck-hips
        axis /= np.linalg.norm(axis, axis=1)[:, None]
        width = np.linalg.norm(left-right, axis=1)
        back = np.cross(right-left, axis)
        back /= np.linalg.norm(back, axis=1)[:, None]
        for shoulder in (left, right):
            height = np.sum((shoulder-neck)*axis, axis=1)/width
            assert np.all((-0.28 < height) & (height < -0.08)), (group, height.min(), height.max())
            if surface:
                # A dropped outer shoulder creases the bare upper back, even
                # when its height along the torso still matches the capture.
                depth = np.sum((shoulder-neck)*back, axis=1)/width
                assert np.all(abs(depth) < .18), (group, 'shoulder off chest plane', depth.min(), depth.max())
    if not surface:
        return
    for wrist, elbow, shoulder in ((left_hand, left_elbow, left), (right_hand, right_elbow, right)):
        if group.endswith('forward'):
            reach = wrist[:, 1] - shoulder[:, 1]
            height = wrist[:, 2]
            assert np.min(reach) > 0 and np.ptp(reach) > 19 and np.ptp(wrist[:, 0]) > 20, group
            assert np.all((-12 < height) & (height < -2.5)), (group, 'wrist depth')
            extended = height[reach >= np.quantile(reach, .75)].mean()
            catch = reach <= np.quantile(reach, .25)
            gathered = height[catch].mean()
            assert np.max(elbow[:, 2]) < -1.9 and np.max(elbow[catch, 2]) < -6.5, (group, 'elbow depth')
            assert extended > -5 and gathered < extended-4, (group, 'reach / pull depth', extended, gathered)
        else:
            assert np.max(elbow[:, 2]) < -6, (group, 'exposed elbow', np.max(elbow[:, 2]))
            assert np.max(wrist[:, 2]) < -6 and np.min(wrist[:, 2]) > -26, (group, 'wrist depth')
    if group.endswith('forward'):
        assert np.max(chest[:, 2]) < 0 and np.max(hips[:, 2]) < -2, (group, 'torso breaches water')
        left_toe, right_toe = np.asarray(toes).reshape(-1, 2, 3).transpose(1, 0, 2)
        highest_toe = max(left_toe[:, 2].max(), right_toe[:, 2].max())
        assert highest_toe < -2, (group, 'toe clearance', highest_toe)
        for foot in (right_foot, left_foot):
            assert np.max(foot[:, 2]) < -8 and np.ptp(foot[:, 2]) > 4, (group, 'ankle depth')
        # The glide needs both legs long and both feet close at the same
        # time. The old kick brought the feet together with the knees tucked.
        # Omit the last sample, which repeats the beginning of the loop.
        leg_length = .5 * (np.linalg.norm(right_foot-right_thigh, axis=1)
                           + np.linalg.norm(left_foot-left_thigh, axis=1))[:-1]
        separation = np.linalg.norm(left_foot-right_foot, axis=1)[:-1]
        knee_angles = np.array([joint_angles(right_thigh, right_knee, right_foot),
                               joint_angles(left_thigh, left_knee, left_foot)])[:, :-1]
        glide = (knee_angles.min(axis=0) > 171) & (separation < 10)
        hold = glide.mean()
        min_hold, max_hold = (.13, .24) if group == 'swimwalkforward' else (.04, .12)
        assert min_hold < hold < max_hold and np.count_nonzero(glide != np.roll(glide, 1)) == 2, (
            group, 'continuous closed-leg glide', hold)
        for thigh, ankle, toe in ((left_thigh, left_foot, left_toe), (right_thigh, right_foot, right_toe)):
            assert np.all((thigh-ankle)[:-1, 1][glide] > 55), (group, 'legs trail pelvis')
            assert np.all((ankle-toe)[:-1, 1][glide] > 10), (group, 'toes trail ankles')
        toe_gap = (right_toe-left_toe)[:-1, 0]
        assert np.all((6 < toe_gap[glide]) & (toe_gap[glide] < 14)), (group, 'crossed or flared toes')
        assert np.asarray(sole_axes).reshape(-1, 2)[:-1][glide].min() > .96, (group, 'rolled sole')
        tuck = leg_length <= np.quantile(leg_length, .2)
        assert np.all(knee_angles.min(axis=1) < 80) and separation.max() > 35 and np.ptp(leg_length) > 12, (
            group, 'missing recovery or outward kick')
        # Both arms extend together in front of the face as the feet close.
        for wrist, elbow, shoulder in ((left_hand, left_elbow, left), (right_hand, right_elbow, right)):
            angle = joint_angles(shoulder, elbow, wrist)
            assert np.min(angle[:-1][glide]) > 166 and np.min(angle) < 100, (group, 'elbow extension / pull')
            assert np.min((wrist-shoulder)[:-1, 1][glide]) > 30, (group, 'short forward reach')
        gap = (right_hand-left_hand)[:-1, 0]
        assert np.all((6 < gap[glide]) & (gap[glide] < width[:-1][glide]*.55)), (group, 'glide hand spacing')
        axis = (neck-hips)[:-1]
        pitch = np.degrees(np.arctan2(axis[:, 2], np.linalg.norm(axis[:, :2], axis=1)))
        hip_z = hips[:-1, 2]
        flattening = pitch[tuck].mean() - pitch[glide].mean()
        rise = hip_z[glide].mean() - hip_z[tuck].mean()
        assert flattening > 2 and rise > 1, (group, 'kick-to-glide', flattening, rise)
        return pitch[glide].mean(), flattening, rise


def check_deep(rig, original, markers):
    deep = read_kf((ROOT/'Animations'/rig/'requiem_deep_swim.kf').read_bytes())
    keys, fitted = animation_keys(deep), tracks(deep)
    assert len(keys) == 16
    names = json.loads((CAPTURE/'skeleton.json').read_text())['names']
    with np.load(CAPTURE/'motion.npz') as data:
        points = data['posed_joints'] @ TO_NATIVE.T
    half = (len(points)-1)//2
    for speed in ('walk', 'run'):
        group = f'swim{speed}forward'
        for key in ('start', 'loop start', 'loop stop', 'stop'):
            for prefix in ('requiemdeep', 'requiemdeeparms'):
                assert keys[f'{prefix}{group}: {key}'] == markers[f'{group}: {key}']
        start, end = [markers[group+': loop '+key] for key in ('start', 'stop')]
        check_stroke(group, fitted, start, end, surface=False)
        # Compare the four bent limb chains directly with the sampled FBX,
        # independently of the builder's rotation and bind-frame conversion.
        for frame in range(0, half, 2):
            stamp = start+(end-start)*frame/half
            world = {}

            def matrix(name):
                if name not in world:
                    pose = sample(fitted[name], stamp)
                    upstream = parent(name)
                    local = local_matrix(pose)
                    world[name] = matrix(upstream) @ local if upstream else local
                return world[name]

            for name in CHAIN:
                a = local_matrix(sample(original[name], stamp))
                b = local_matrix(sample(fitted[name], stamp))
                assert np.allclose(a, b, atol=.12), (rig, name, group, frame)
            for side, label in [('L', 'Left'), ('R', 'Right')]:
                for segment, child, source, tip in [('UpperArm','Forearm','Arm','ForeArm'),
                        ('Forearm','Hand','ForeArm','Hand'), ('Thigh','Calf','UpLeg','Leg'),
                        ('Calf','Foot','Leg','Foot')]:
                    actual = (matrix(f'Bip01 {side} {child}')-matrix(f'Bip01 {side} {segment}'))[:3, 3]
                    src = points[[frame,frame+half], names.index(label+tip)]-points[
                        [frame,frame+half], names.index(label+source)]
                    target = np.mean(src/np.linalg.norm(src, axis=1)[:,None], axis=0)
                    assert actual @ target/(np.linalg.norm(actual)*np.linalg.norm(target))>.985, (
                        rig, group, side, segment, frame)
    print(f'PASS {rig}: both deep loops follow the recorded limbs and native head, root and clocks')
    return fitted


def check_carry(rig, native, markers, surface, deep):
    bank = read_kf((ROOT/'Animations'/rig/'requiem_carry_swim.kf').read_bytes())
    held = tracks(bank)
    keys = animation_keys(bank)
    assert {key.split(': ')[1]: time for key, time in keys.items() if key.startswith('requiemswimcarry: ')} == {
        'start': 0, 'loop start': 0, 'loop stop': 1, 'stop': 1}
    arm = ['Bip01 R '+joint for joint in ('Clavicle', 'UpperArm', 'Forearm', 'Hand')]
    fingers = [name for name in native if name.startswith('Bip01 R Finger')]
    assert set(held) == set(arm + fingers + ['Weapon Bone'])
    fixed = {name: local_matrix(sample(track, 0)) for name, track in held.items()}
    for name, track in held.items():
        for time in (.25, .5, .75, 1):
            assert np.allclose(local_matrix(sample(track, time)), fixed[name]), (rig, name)
    sword = keys['requiemswimswordcarry: start']
    hand = local_matrix(sample(held[arm[-1]],sword))
    knuckles = np.mean([sample(held['Bip01 R Finger'+i],sword)[1] for i in ('1','2')],axis=0)
    assert np.dot(hand[:3,:3]@knuckles,hand[:3,3])>.999*np.linalg.norm(knuckles)*np.linalg.norm(hand[:3,3])
    for name in ['Bip01 R Hand', 'Weapon Bone', *fingers]:
        stock = local_matrix(sample(native[name], markers['idle1h: start']))
        assert np.allclose(fixed[name], stock, atol=1e-5), (rig, name)
    for speed in ('walk', 'run'):
        group = 'swim'+speed+'forward'
        for stroke in (surface[group], deep):
            times = [markers[group+': loop '+key] for key in ('start', 'stop')]
            for stamp in np.linspace(*times, 41):
                neck = np.eye(4)
                for name in CHAIN[:-1]:
                    neck = neck @ local_matrix(sample(stroke[name], stamp))
                shoulder = neck @ fixed[arm[0]] @ fixed[arm[1]]
                elbow = shoulder @ fixed[arm[2]]
                wrist = elbow @ fixed[arm[3]]
                weapon = wrist @ fixed['Weapon Bone']
                assert elbow[2, 3] < shoulder[2, 3]-4, (rig, group, 'raised elbow')
                assert wrist[0, 3] > shoulder[0, 3]+8, (rig, group, 'wrist crosses flank')
                assert weapon[1, 1] > .90, (rig, group, 'weapon points away from forward')
    print(f'PASS {rig}: stationary right-hand grip, lowered elbow and forward weapon through both swim cycles')


def check_wrist_skin(arm, keys):
    # Reproduce the pinched seam seen on Robert in OpenMW. All selected skin
    # vertices are shared between the hand and the forearm, so their relative
    # distances only depend on the local wrist pose.
    body = json.loads((ROOT/'docs/assets/run_baseline_robert_20261119/male_body.json').read_text())
    forearm, hand = 'Bip01 R Forearm', 'Bip01 R Hand'
    inverse_forearm = np.linalg.inv(body['bones'][forearm]['world'])
    bind_hand = inverse_forearm @ body['bones'][hand]['world']
    vertices, weights = [], []
    for mesh in body['meshes']:
        if mesh['name'] not in ('Tri Right Wrist', 'Tri Right Hand'):
            continue
        points = np.c_[mesh['vertices'], np.ones(len(mesh['vertices']))] @ inverse_forearm.T
        depth = (points[:, :3]-bind_hand[:3, 3]) @ unit(bind_hand[:3, 3])
        hand_weight = dict(mesh['weights'][hand])
        forearm_weight = dict(mesh['weights'][forearm])
        for i in np.flatnonzero(abs(depth+.5)<.55):
            w = hand_weight.get(i, 0)
            if .20 < w < .65 and abs(w+forearm_weight.get(i, 0)-1) < 1e-4:
                vertices.append(points[i])
                weights.append(w)
    points, w = np.array(vertices), np.array(weights)[:, None]
    def spans(xyz):
        return np.linalg.norm(xyz[:, None]-xyz[None, :], axis=2)
    reference = spans(points[:, :3])
    across = np.triu(reference > .5*reference.max(), 1)
    assert across.sum() > 100, 'missing wrist seam'
    for gait in ('walk', 'run'):
        start = keys[f'requiemswimthrust{gait}weapon90x45: start']
        for phase in np.linspace(0, 1, 21):
            pose = local_matrix(sample(arm[hand], start+phase))
            hand_points = points @ (pose @ np.linalg.inv(bind_hand)).T
            skin = points[:, :3]*(1-w) + hand_points[:, :3]*w
            ratios = spans(skin)[across] / reference[across]
            assert ratios.min() > .90 and ratios.max() < 1.10, (gait, phase, 'pinched wrist mesh')
    print('PASS Robert right wrist mesh: transverse spans retained from gather through return')


def check_thrust(rig, original, markers):
    file = ROOT / 'Animations' / rig / 'requiem_swim_thrust.kf'
    bank = read_kf(file.read_bytes())
    keys, arm = animation_keys(bank), tracks(bank)
    assert all(bone.startswith('Bip01 R ') or bone == 'Weapon Bone' for bone in arm)
    assert {k.split(': ')[1] for k in keys} == {'start', 'ready', 'reach', 'stop'}
    if rig == 'xbase_anim':
        check_wrist_skin(arm, keys)
    neutral = local_matrix(sample(original['Bip01 R Hand'], markers['idle: start']))[:3, :3]

    def wrist_roll(hand):
        delta = matrix_quaternion((hand[:3, :3] @ neutral.T).ravel())
        return np.degrees(2*np.arctan2(abs(delta[1:] @ unit(hand[:3, 3])), abs(delta[0])))

    # Use the native loaded spear pose as an independent reference for which
    # side of a straight arm is flexion. Absolute joint angles hide reversal.
    loaded = markers['weapontwowide: thrust max attack']
    elbow = local_matrix(sample(original['Bip01 R Forearm'], loaded))
    fore_axis = unit(sample(original['Bip01 R Hand'], loaded)[1])
    upper_axis = unit(elbow[:3, 3])
    normal = unit(np.cross(upper_axis, elbow[:3, :3] @ fore_axis))
    bend_side = np.cross(normal, upper_axis)

    for gait in ('walk', 'run'):
        clock = 'swim' + gait + 'forward: loop '
        bases = []
        for stamp in np.linspace(markers[clock+'start'], markers[clock+'stop'], 32, endpoint=False):
            neck = np.eye(4)
            for name in CHAIN[:-1]:
                neck = neck @ local_matrix(sample(original[name], stamp))
            bases.append(neck)
        neck = np.mean(bases, axis=0)
        u, _, vt = np.linalg.svd(neck[:3, :3])
        neck[:3, :3] = u @ vt
        for grip in ('weapon', 'fist'):
            native_hit = ('weapontwowide' if grip == 'weapon' else 'handtohand') + ': thrust hit'
            impact_hand = local_matrix(sample(original['Bip01 R Hand'], markers[native_hit]))
            socket = local_matrix(sample(original['Weapon Bone'], markers['idle1h: start']))
            carry_hand = local_matrix(sample(original['Bip01 R Hand'], markers['idle1h: start']))
            for pitch, yaw in ((0,0), (-30,0), (20,0), (10,-30), (10,30), (-90,-45), (90,45)):
                p, y = np.radians((pitch, yaw))
                forward = np.array([np.cos(p)*np.sin(y), np.cos(p)*np.cos(y), np.sin(p)])
                group = f'requiemswimthrust{gait}{grip}{pitch+90}x{yaw+45}: '
                release_flexion = []
                # Check the local hand, not just where the shaft or knuckles point.
                # The original bad grip passed the world-space aim test at 90° bend.
                for phase in np.linspace(0, 1, 21):
                    stamp = keys[group+'start'] + phase
                    wrist = local_matrix(sample(arm['Bip01 R Hand'], stamp))
                    knuckle = wrist[:3, :3] @ sample(arm['Bip01 R Finger1'], stamp)[1]
                    forearm = wrist[:3, 3]
                    cosine = knuckle @ forearm / (np.linalg.norm(knuckle)*np.linalg.norm(forearm))
                    assert cosine > np.cos(np.radians(25)), (rig, group, phase, 'folded wrist')
                    if grip == 'fist' and .25 <= phase <= .5:
                        assert np.allclose(wrist, impact_hand, atol=1e-5), (rig, group, phase, 'impact grip')
                    if grip == 'weapon':
                        elbow = local_matrix(sample(arm['Bip01 R Forearm'], stamp))
                        pointing = elbow[:3, :3] @ unit(forearm)
                        bend = np.degrees(np.arctan2(bend_side @ pointing, upper_axis @ pointing))
                        assert abs(normal @ pointing) < np.sin(np.radians(.5)), (rig, group, phase, 'sideways elbow')
                        assert 15 < bend < 85, (rig, group, phase, 'reversed or locked elbow')
                        if .25 <= phase <= .5:
                            release_flexion.append(bend)
                        limit = .02 if .25 <= phase <= .5 else wrist_roll(carry_hand)+.1
                        assert wrist_roll(wrist) < limit, (rig, group, phase, 'axial wrist twist')
                        assert np.allclose(local_matrix(sample(arm['Weapon Bone'], stamp)), socket, atol=1e-5)
                if grip == 'weapon':
                    assert np.all(np.diff(release_flexion) < 0), (rig, group, 'elbow closes in release')
                    assert release_flexion[0] - release_flexion[-1] > 45, (rig, group, 'short elbow extension')
                wrists = {}
                for key in ('start', 'ready', 'reach', 'stop'):
                    stamp = keys[group+key]
                    hand = neck.copy()
                    for joint in ('Clavicle', 'UpperArm', 'Forearm', 'Hand'):
                        hand = hand @ local_matrix(sample(arm['Bip01 R '+joint], stamp))
                        if joint == 'UpperArm':
                            shoulder = hand[:3, 3]
                    wrists[key] = hand[:3, 3]
                    if key == 'reach':
                        if grip == 'weapon':
                            held = hand @ socket
                            axis = held[:3, 1]
                            lateral = np.array([np.cos(y), -np.sin(y), 0])
                            assert (held[:3, 3]-shoulder) @ lateral > 6, (rig, group, 'shaft crosses body')
                        else:
                            axis = hand[:3, :3] @ sample(arm['Bip01 R Finger1'],stamp)[1]
                        assert axis @ forward / np.linalg.norm(axis) > .998, (rig, group, 'aim')
                shift = wrists['reach'] - wrists['ready']
                assert shift @ forward > 24 and shift @ forward / np.linalg.norm(shift) > .98, (rig,group,'stroke')
                assert np.linalg.norm(wrists['start']-wrists['stop']) < .1, (rig,group,'return')
    print(f'PASS {rig}: native elbow flexion, wrist bend and axial roll, shaft clearance, aimed right-hand reach and closed return for both grips and speeds')


def check(meshes, rig):
    native = read_kf((meshes / f'{rig}.kf').read_bytes())
    source_keys, original = animation_keys(native), tracks(native)
    check_thrust(rig, original, source_keys)
    surface = {}
    for path in (ROOT/'Animations'/rig).glob('requiem_surface*swim.kf'):
        owned = read_kf(path.read_bytes())
        keys, fitted = animation_keys(owned), tracks(owned)
        groups = [group for group in GROUPS if f'requiemsurface{group}: start' in keys]
        assert len(keys) == 8 * len(groups), path
        for group in groups:
            assert group not in surface, (rig, 'duplicate surface group', group)
            for key in ('start', 'loop start', 'loop stop', 'stop'):
                for prefix in ('requiemsurface', 'requiemsurfacearms'):
                    assert keys[f'{prefix}{group}: {key}'] == source_keys[f'{group}: {key}']
            surface[group] = fitted
    assert set(surface) == set(GROUPS), (rig, 'missing surface groups', set(GROUPS)-set(surface))
    skeleton = (meshes / f'{rig}.nif').read_bytes()
    raw = struct.unpack_from('<13f', skeleton, node_transform_offset(skeleton, 'Head'))
    attachment = np.eye(4)
    attachment[:3, :3] = np.array(raw[3:12]).reshape(3, 3) * raw[12]
    attachment[:3, 3] = raw[:3]
    minimum = float('inf')
    glides = {}
    for group in GROUPS:
        fitted = surface[group]
        start, stop = (source_keys[f'{group}: {key}'] for key in ('start', 'stop'))
        loop = [source_keys[f'{group}: loop {key}'] for key in ('start', 'stop')]
        for time in np.linspace(start, stop, 181):
            matrix = np.eye(4)
            for name in CHAIN:
                pose = sample(fitted[name], time)
                assert abs(np.linalg.norm(pose[0]) - 1) < 1e-4
                if name == 'Bip01':
                    planar = sample(original[name], time)[1][:2]
                    assert np.linalg.norm(np.subtract(pose[1][:2], planar)) < .08, (rig, group, time)
                matrix = matrix @ local_matrix(pose)
            clearance = (matrix @ attachment @ LIP)[2] - 119.7
            assert clearance > 2, (rig, group, time, clearance)
            if group.endswith('forward') and loop[0] <= time <= loop[1]:
                assert 3 < clearance < 11, (rig, group, 'forward mouth height', clearance)
            minimum = min(minimum, clearance)
        glide = check_stroke(group, fitted, *loop)
        if glide is not None:
            glides[group] = glide
    walk_pitch, walk_flattening, walk_rise = glides['swimwalkforward']
    run_pitch, run_flattening, run_rise = glides['swimrunforward']
    assert run_pitch < walk_pitch-2, (rig, 'fast glide pitch', run_pitch, walk_pitch)
    assert run_flattening > walk_flattening+2 and run_rise > walk_rise+1, (rig, glides)
    print(f'PASS {rig}: glide pitch {walk_pitch:.1f}° / {run_pitch:.1f}°, '
          f'hip rise {walk_rise:.1f} / {run_rise:.1f} at ordinary / fast speed')
    deep = check_deep(rig, original, source_keys)
    check_carry(rig, original, source_keys, surface, deep)
    print(f'PASS {rig}: eight native clocks and planar tracks, minimum reference lip clearance {minimum:.2f}')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes', type=Path)
    args = parser.parse_args()
    for rig_name in ('xbase_anim', 'xbase_animkna'):
        check(args.meshes, rig_name)
