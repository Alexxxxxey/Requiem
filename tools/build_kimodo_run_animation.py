"""Retarget the pinned Kimodo study to an opt-in native runforward KF.

Uses the existing native KF reader/writer. No Kimodo SDK or game mutation is
needed at build time. Input rig is the documented Robert/Morrowind bind rig.
"""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np
from scipy.interpolate import CubicSpline
from scipy.spatial.transform import Rotation

from build_bed_animation import encode_sequence
from build_offhand_throw_animation import animation_keys, boundary_value, read_kf, tracks, SOURCES

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT/'tools/animation_assets/kimodo_run_trial.json'
ACTIVE = ROOT/'tools/animation_assets/active_run_trial.json'
CHANGE = np.array([[-1., 0, 0], [0, 0, 1], [0, 1, 0]])
MAPPING = dict(zip(
    ['Pelvis', 'Spine', 'Spine1', 'Spine2', 'Neck', 'Head'],
    ['Hips', 'Spine1', 'Spine2', 'Chest', 'Neck2', 'Head']))
for side, source in [('L', 'Left'), ('R', 'Right')]:
    for bone, joint in [('Clavicle', 'Shoulder'), ('UpperArm', 'Arm'),
                        ('Forearm', 'ForeArm'), ('Hand', 'Hand'),
                        ('Thigh', 'Leg'), ('Calf', 'Shin'), ('Foot', 'Foot'),
                        ('Toe0', 'ToeBase')]:
        MAPPING[side+' '+bone] = source+joint
MAPPING = {'Bip01 '+k: v for k, v in MAPPING.items()}


def selected_trial(movement='run'):
    """Current owned Run/Sprint authoring selection; no runtime owner."""
    selection = json.loads(ACTIVE.read_text())
    if movement != 'run':
        assert movement == 'sprint', movement
        selection = selection['sprint']
    return ROOT/selection['motionDirectory'], ROOT/selection['artProfile']


def periodic(values, samples):
    """Close a small source mismatch, then resample with periodic tangents."""
    values = np.array(values, dtype=float, copy=True)
    phase = np.linspace(0, 1, len(values))
    ease = phase*phase*(3-2*phase)
    values -= ease.reshape((-1,)+(1,)*(values.ndim-1))*(values[-1]-values[0])
    values[-1] = values[0]
    return CubicSpline(phase, values, bc_type='periodic')(samples)


def align(before, after):
    before, after = before/np.linalg.norm(before), after/np.linalg.norm(after)
    cross = np.cross(before, after)
    q = np.r_[cross, 1+before@after]
    return Rotation.from_quat(q/np.linalg.norm(q)).as_matrix()


def straight_wrist(rotation, wrist_offset, knuckles):
    """Continue the forearm through the middle of the closed hand."""
    return align(rotation @ knuckles, wrist_offset) @ rotation


def layout(rotations, bind, bind_rot, bones, root_positions):
    positions = {'Bip01': root_positions.copy()}
    for bone in MAPPING:
        parent = bones[bone]['parent']
        if bone == 'Bip01 Pelvis':
            positions[bone] = positions[parent].copy()
        else:
            anchor = 'Bip01 Pelvis' if bone.endswith('Thigh') else parent
            offset = bind_rot[anchor].T@(bind[bone][:3, 3]-bind[anchor][:3, 3])
            positions[bone] = positions[anchor]+np.einsum('tij,j->ti', rotations[anchor], offset)
    return positions


def solve_leg_target(h, k, f, target, reach_margin, pole_bias=None):
    """Shared fixed-length leg solve; preserve the current knee bending plane."""
    a, b = np.linalg.norm(k-h), np.linalg.norm(f-k)
    delta = target-h
    d = np.linalg.norm(delta)
    reach = a+b-reach_margin
    clamped = d > reach
    if clamped:
        delta *= reach/d
        d, target = reach, h+delta
    direction = delta/d
    pole_source=k-h if pole_bias is None else k-h+pole_bias
    pole = pole_source-direction*(pole_source@direction)
    if np.linalg.norm(pole) < 1e-7:
        forward = np.array([0., 1., 0.])
        pole = forward-direction*(forward@direction)
    pole /= np.linalg.norm(pole)
    along = (a*a+d*d-b*b)/(2*d)
    solved_knee = h+direction*along+pole*np.sqrt(max(0., a*a-along*along))
    return solved_knee, target, clamped


def refine_stride(rotations, positions, art):
    """Scale fore-aft ankle travel with a fixed-length two-bone solve."""
    ratios, clamped = [], 0
    for side in ['L', 'R']:
        hip, knee, foot = ['Bip01 '+side+' '+n for n in ('Thigh', 'Calf', 'Foot')]
        old_h, old_k, old_f = [positions[n].copy() for n in (hip, knee, foot)]
        new_feet = []
        for i, (h, k, f) in enumerate(zip(old_h, old_k, old_f)):
            target = f.copy()
            target[1] = h[1]+(f[1]-h[1])*art['strideScale']
            solved_knee, target, limited = solve_leg_target(h, k, f, target, art['legReachMargin'])
            clamped += int(limited)
            rotations[hip][i] = align(k-h, solved_knee-h)@rotations[hip][i]
            rotations[knee][i] = align(f-k, target-solved_knee)@rotations[knee][i]
            new_feet.append(target)
        old_range = np.ptp(old_f[:, 1]-old_h[:, 1])
        ratios.append(float(np.ptp(np.array(new_feet)[:, 1]-old_h[:, 1])/old_range))
    return float(np.mean(ratios)), clamped


def swing_bump(progress, peak):
    """C1 recovery envelope: exactly zero throughout the planted half-cycle."""
    valid = (progress > 0) & (progress < 1)
    branch = np.where(progress < peak, progress/peak, (1-progress)/(1-peak))
    return np.where(valid, np.sin(np.pi/2*np.clip(branch, 0, 1))**2, 0.)


def refine_recovery(rotations, positions, phase, art):
    """Drive the thigh forward and recover the heel, without changing stance.

    The ankle's backward/forward extrema delimit each leg's recovery. The
    knee folds early, then the thigh drives through; neither correction is a
    whole-cycle stride stretch, root offset or IK change to planted contacts.
    """
    result = {}
    for side in ['L', 'R']:
        hip, knee, foot = ['Bip01 '+side+' '+n for n in ('Thigh', 'Calf', 'Foot')]
        forward = positions[foot][:, 1]-positions[hip][:, 1]
        start = float(phase[np.argmin(forward[:-1])])
        end = float(phase[np.argmax(forward[:-1])])
        length = (end-start) % 1
        assert .2 < length < .8, (side, start, end)
        progress = ((phase-start) % 1)/length
        drive = art['swingThighDriveDegrees']*swing_bump(progress, art['swingThighPeak'])
        fold = art['swingKneeFoldDegrees']*swing_bump(progress, art['swingKneePeak'])
        zeros = np.zeros(len(phase))
        rotations[hip] = Rotation.from_rotvec(np.radians(np.column_stack([drive, zeros, zeros]))).as_matrix()@rotations[hip]
        rotations[knee] = Rotation.from_rotvec(np.radians(np.column_stack([drive-fold, zeros, zeros]))).as_matrix()@rotations[knee]
        result[side] = {'start_phase': start, 'end_phase': end,
                        'thigh_drive_max': float(drive.max()), 'knee_fold_max': float(fold.max())}
    return result


def refine_lateral(rotations, positions, art):
    """Recenter each ankle lane without changing its forward/vertical target.

    Both hips stay on the native rig. Per-leg outward bias is removed while
    retaining a bounded part of the original lateral excursion. The same
    fixed-length solver used for stride carries the knee with the ankle;
    foot world rotation stays owned by the existing heading correction.
    """
    result = {}
    for side, sign in [('L', -1), ('R', 1)]:
        hip, knee, foot = ['Bip01 '+side+' '+n for n in ('Thigh', 'Calf', 'Foot')]
        hs, ks, fs = [positions[n].copy() for n in (hip, knee, foot)]
        outward = sign*(fs[:, 0]-hs[:, 0])
        # The repeated loop endpoint must not bias the lane center.
        center = float(outward[:-1].mean())
        targets = fs.copy()
        offset = art['lateralAnkleMeanOutwardUnits']+(outward-center)*art['lateralAnkleExcursionScale']
        targets[:, 0] = hs[:, 0]+sign*offset
        limited_samples = 0
        for i, (h, k, f, target) in enumerate(zip(hs, ks, fs, targets)):
            new_knee, target, limited = solve_leg_target(h, k, f, target, art['legReachMargin'])
            limited_samples += int(limited)
            rotations[hip][i] = align(k-h, new_knee-h)@rotations[hip][i]
            rotations[knee][i] = align(f-k, target-new_knee)@rotations[knee][i]
        result[side] = dict(mean_outward_before=center,
                            mean_outward_target=float(offset[:-1].mean()),
                            max_lateral_shift=float(np.max(abs(targets[:, 0]-fs[:, 0]))),
                            reach_limited_samples=limited_samples)
    return result


def offset_leg_lanes(rotations, positions, art):
    """Clear thicker native leg surfaces along the pelvis's lateral axis.

    Keep source ankle height/travel and foot heading; the shared fixed-length
    solve moves knees with the ankles. Actor/world X alone is wrong for strafe.
    """
    amount=art.get('legLaneOffsetUnits',0.)
    knee_bias=art.get('kneePoleOutwardUnits',0.)
    if not amount and not knee_bias:return 0
    axis=positions['Bip01 R Thigh']-positions['Bip01 L Thigh']
    if art.get('legLaneHorizontalOnly',True):axis[:,2]=0
    axis/=np.linalg.norm(axis,axis=1)[:,None]
    limited=0
    for side,sign in [('L',-1),('R',1)]:
        if side not in art.get('legLaneSides',['L','R']):continue
        hip,knee,foot=['Bip01 '+side+' '+n for n in ['Thigh','Calf','Foot']]
        for i,(h,k,f) in enumerate(zip(positions[hip],positions[knee],positions[foot])):
            new_k,new_f,clamped=solve_leg_target(h,k,f,f+sign*axis[i]*amount,art['legReachMargin'],sign*axis[i]*knee_bias)
            rotations[hip][i]=align(k-h,new_k-h)@rotations[hip][i]
            rotations[knee][i]=align(f-k,new_f-new_k)@rotations[knee][i]
            limited+=int(clamped)
    return limited


def skinned_feet(body, rotations, positions):
    """Yield bind vertices and their posed positions on each visible foot mesh."""
    for mesh in body['meshes']:
        if 'foot' not in mesh['name'].lower():continue
        vertices=np.column_stack([mesh['vertices'],np.ones(len(mesh['vertices']))])
        posed=np.zeros((len(positions['Bip01']),len(vertices),3))
        for bone,entries in mesh['weights'].items():
            entries=np.array(entries);ids=entries[:,0].astype(int);weights=entries[:,1]
            inverse=np.linalg.inv(np.array(body['bones'][bone]['world']))
            local=(vertices[ids]@inverse.T)[:,:3]
            transformed=np.einsum('tij,nj->tni',rotations[bone],local)+positions[bone][:,None,:]
            posed[:,ids]+=transformed*weights[None,:,None]
        yield vertices, posed


def skin_foot_floor(body, rotations, positions):
    """Lowest actual foot surface, not a toe helper outside the visible mesh."""
    floors = [float(posed[:, :, 2].min()) for _, posed in skinned_feet(body, rotations, positions)]
    assert floors,'groundReference=footSkinMinimum requires actual weighted foot geometry'
    return min(floors)


def stance_travel_correction(skin, landing, axis):
    """Cancel travel of the lowest sole patch along one ground axis and release it in swing."""
    mid_z = (skin[1:, :, 2] + skin[:-1, :, 2]) * .5
    near_sole = np.exp(-(mid_z - mid_z.min(axis=1, keepdims=True)) / .5)
    travel = np.sum(np.diff(skin[:, :, axis], axis=0) * near_sole, axis=1) / near_sole.sum(axis=1)
    height = (landing[1:] + landing[:-1]) * .5
    support = np.clip((3-height)/2, 0., 1.)
    support = support*support*(3-2*support)
    increments = -travel * support
    # Restore the net displacement while the foot is clear of the ground.
    release = np.maximum(height-3, 0.)**2
    increments -= increments.sum()*release/release.sum()
    offset = np.r_[0., np.cumsum(increments)]
    return offset - np.average(offset[:-1], weights=support)


def fit_run_support(body, rotations, positions, root_positions, phase, art, lateral_sway):
    """Fit planted feet to the floor, optionally bringing the incoming sole down sooner."""
    cfg = art.get('softLanding')
    feet = list(skinned_feet(body, rotations, positions))
    floor = min(posed[:, :, 2].min() for _, posed in feet)
    contacts = {}
    for side, sign in [('L', -1), ('R', 1)]:
        hip, knee, foot = ['Bip01 '+side+' '+joint for joint in ('Thigh', 'Calf', 'Foot')]
        skin = np.concatenate([posed[:, vertices[:, 0]*sign > 0, :] for vertices, posed in feet], axis=1)
        clearance = skin[:, :, 2].min(axis=1) - floor
        relative = (phase - art['footstepPhases'][side] + .5) % 1 - .5
        clearance[-1] = clearance[0]
        landing = clearance
        shift = np.zeros((len(phase), 3))
        if cfg:
            # The forward landing envelope peaks on approach and fades through support.
            ramps = np.clip(np.stack([(relative + .34)/.20, (.26-relative)/.18]), 0., 1.)
            weight = np.prod(ramps*ramps*(3-2*ramps), axis=0)
            sample = phase + cfg['advancePhase']*weight
            landing = CubicSpline(phase, clearance, bc_type='periodic')(sample)
            landing *= 1 - (1-cfg['approachHeightScale'])*weight
            shift[:, 2] = cfg['pelvisDrop'] + landing - clearance
        if art.get('plantRunSoles'):
            # Include the pelvis sway applied to the exported branches below.
            skin[:, :, 0] -= lateral_sway[:, None]
            shift[:, 0] = stance_travel_correction(skin, landing, 0)
        shift[:, 1] = stance_travel_correction(skin, landing, 1)
        # Select the incoming crossing, even when the trailing stance wraps the seam.
        crossings = np.flatnonzero((landing[:-1] > 1) & (landing[1:] <= 1))
        impact = min(crossings, key=lambda i: abs(relative[i]))
        contacts[side] = float(np.interp(1., landing[impact:impact+2][::-1], phase[impact:impact+2][::-1]))
        for i, (h, k, f) in enumerate(zip(positions[hip], positions[knee], positions[foot])):
            target = f + shift[i]
            solved, ankle, limited = solve_leg_target(h, k, f, target, art['legReachMargin'])
            assert not limited, (side, i, 'landing exceeds native leg reach')
            rotations[hip][i] = align(k-h, solved-h) @ rotations[hip][i]
            rotations[knee][i] = align(f-k, ankle-solved) @ rotations[knee][i]
    if cfg:
        root_positions[:, 2] -= cfg['pelvisDrop']
    return contacts


def row_foot_floor(body, rows, times):
    """Evaluate the real foot surface on exported local animation channels."""
    bind={n:np.array(b['world'])for n,b in body['bones'].items()}
    world={}
    def pose(name):
        if name in world:return world[name]
        parent=body['bones'][name]['parent']
        local=np.linalg.inv(bind[parent])@bind[name] if parent else bind[name].copy()
        matrices=np.repeat(local[None],len(times),axis=0)
        if name in rows:
            q,p,_=rows[name]
            if q:
                values=np.array([boundary_value((1,q),float(t),None)for t in times])
                matrices[:,:3,:3]=Rotation.from_quat(values[:,[1,2,3,0]]).as_matrix()
            if p:matrices[:,:3,3]=[boundary_value((1,p),float(t),None)for t in times]
        world[name]=pose(parent)@matrices if parent else matrices
        return world[name]
    floors=[]
    for mesh in body['meshes']:
        if 'foot'not in mesh['name'].lower():continue
        vertices=np.column_stack([mesh['vertices'],np.ones(len(mesh['vertices']))])
        posed=np.zeros((len(times),len(vertices),3))
        for bone,entries in mesh['weights'].items():
            entries=np.array(entries);ids=entries[:,0].astype(int);weights=entries[:,1]
            transform=pose(bone)@np.linalg.inv(bind[bone])
            posed[:,ids]+=np.einsum('tij,nj->tni',transform[:,:3],vertices[ids])*weights[None,:,None]
        floors.append(posed[:,:,2].min(axis=1))
    return np.min(floors,axis=0)


def relax_clavicles(data, rig, group, degrees):
    """Lower the shoulder girdle; retain all descendant local arm motion.

    Work on the completed KF, after source timing/ground/transition fitting.
    Only two clavicle rotation tracks change. Fade through the existing native
    entrance/exit so the native endpoints and every foot/root channel survive.
    """
    if not degrees:
        return data
    assert np.isfinite(degrees) and 0 < degrees < 90
    from audit_kimodo_run_width import sample_world, multiply, rigid_inverse
    parsed = read_kf(data)
    channels, keys = tracks(parsed), animation_keys(parsed)
    start, a, b, stop = [keys[group+': '+k] for k in
                         ('start', 'loop start', 'loop stop', 'stop')]
    assert start <= a < b <= stop
    bind = {name: row['world'] for name, row in rig['bones'].items()}
    local = {name: multiply(rigid_inverse(bind[row['parent']]), bind[name])
             if row['parent'] else bind[name] for name, row in rig['bones'].items()}
    rows = {name: [list(ch[1]) for ch in tracks_] for name, tracks_ in channels.items()}
    cache = {}
    for side in ('L', 'R'):
        bone, child = ['Bip01 '+side+' '+n for n in ('Clavicle', 'UpperArm')]
        result = []
        for stamp, quaternion, extra in rows[bone][0]:
            p = ((stamp-start)/(a-start) if stamp < a else
                 (stop-stamp)/(stop-b) if stamp > b else 1.)
            p = float(np.clip(p, 0., 1.))
            weight = p*p*(3-2*p)
            if weight <= 0:
                result.append((stamp, quaternion, extra))
                continue
            if stamp not in cache:
                cache[stamp] = {n: np.array(v) for n, v in
                    sample_world(rig['bones'], local, channels, stamp, matrices=True).items()}
            world = cache[stamp]
            up = world['Bip01 Neck'][:3, 3]-world['Bip01 Spine2'][:3, 3]
            up /= np.linalg.norm(up)
            direction = world[child][:3, 3]-world[bone][:3, 3]
            axis = np.cross(direction, -up)
            axis /= np.linalg.norm(axis)
            rotation = Rotation.from_rotvec(axis*np.radians(degrees*weight)).as_matrix()
            parent = rig['bones'][bone]['parent']
            corrected = world[parent][:3, :3].T@rotation@world[bone][:3, :3]
            q = Rotation.from_matrix(corrected).as_quat()[[3, 0, 1, 2]]
            if q@quaternion < 0:
                q *= -1
            result.append((stamp, tuple(q), extra))
        rows[bone][0] = result
    text = next(value[2] for kind, value in parsed if kind == 'NiTextKeyExtraData')
    return encode_sequence(rows, text)


def spread_upper_arms(data, rig, degrees):
    """Open the upper-arm lanes without lifting the lowered shoulder girdle.

    Apply a constant abduction in the moving torso frame, after clavicle fit.
    Descendant local elbow/wrist/finger animation and every non-arm channel
    survive; this optional native-KF edit adds no runtime movement owner.
    """
    assert np.isfinite(degrees) and 0 < degrees < 45
    from audit_kimodo_run_width import sample_world, multiply, rigid_inverse
    parsed = read_kf(data)
    channels = tracks(parsed)
    bind = {name: row['world'] for name, row in rig['bones'].items()}
    local = {name: multiply(rigid_inverse(bind[row['parent']]), bind[name])
             if row['parent'] else bind[name] for name, row in rig['bones'].items()}
    rows = {name: [list(ch[1]) for ch in values] for name, values in channels.items()}
    cache = {}
    for side, sign in (('L', 1), ('R', -1)):
        bone = 'Bip01 '+side+' UpperArm'
        corrected = []
        for stamp, quaternion, extra in rows[bone][0]:
            if stamp not in cache:
                cache[stamp] = {n: np.array(v) for n, v in
                    sample_world(rig['bones'], local, channels, stamp, matrices=True).items()}
            world = cache[stamp]
            up = world['Bip01 Neck'][:3, 3]-world['Bip01 Spine2'][:3, 3]
            lateral = world['Bip01 R Clavicle'][:3, 3]-world['Bip01 L Clavicle'][:3, 3]
            axis = np.cross(up, lateral)
            axis /= np.linalg.norm(axis)
            delta = Rotation.from_rotvec(axis*np.radians(sign*degrees)).as_matrix()
            parent = rig['bones'][bone]['parent']
            rotation = world[parent][:3, :3].T@delta@world[bone][:3, :3]
            value = Rotation.from_matrix(rotation).as_quat()[[3, 0, 1, 2]]
            if value@quaternion < 0: value *= -1
            corrected.append((stamp, tuple(value), extra))
        rows[bone][0] = corrected
    text = next(value[2] for kind, value in parsed if kind == 'NiTextKeyExtraData')
    return encode_sequence(rows, text)


def build(motion, skeleton, rig, vanilla, first=None, last=None, art=None):
    art = art or json.loads(ART.read_text())
    group = art.get('animationGroup', 'runforward')
    jumping = art.get('motionKind') == 'jump'
    furniture = art.get('motionKind') == 'furniture'
    locomotion_set = art.get('motionKind') == 'locomotion-set'
    dodge = art.get('motionKind') == 'dodge'
    noncyclic = jumping or furniture or dodge
    first = art['firstFrame'] if first is None else first
    last = art['lastFrame'] if last is None else last
    target_rig=art.get('targetRig','xbase_anim')
    assert target_rig in ('xbase_anim','xbase_animkna')
    assert hashlib.sha256(vanilla).hexdigest() == SOURCES[target_rig+'.kf']
    source = read_kf(vanilla)
    native, keys = tracks(source), animation_keys(source)
    loop_a, loop_b = keys['runforward: loop start'], keys['runforward: loop stop']
    v0 = np.array(boundary_value(native['Bip01'][1], loop_a, (0, 0, 0)))
    v1 = np.array(boundary_value(native['Bip01'][1], loop_b, (0, 0, 0)))
    vanilla_velocity = (v1[1]-v0[1])/(loop_b-loop_a)
    velocity = vanilla_velocity
    names = skeleton['names']
    bones = rig['bones']
    bind = {n: np.array(b['world']) for n, b in bones.items()}
    bind_rot = {n: Rotation.from_matrix(m[:3, :3]).as_matrix() for n, m in bind.items()}
    # Scale source displacement to native leg length; bone lengths stay native.
    points = motion['posed_joints']
    source_map = skeleton.get('native_bone_map', MAPPING)
    si = [names.index(source_map['Bip01 L '+n]) for n in ('Thigh', 'Calf', 'Foot')]
    native_leg = sum(np.linalg.norm(bind[b][:3, 3]-bind[a][:3, 3]) for a, b in
                     [('Bip01 L Thigh', 'Bip01 L Calf'), ('Bip01 L Calf', 'Bip01 L Foot')])
    source_leg = sum(np.linalg.norm(points[first, b]-points[first, a]) for a, b in zip(si, si[1:]))
    scale = native_leg/source_leg
    distance = float((motion['root_positions'][last, 2]-motion['root_positions'][first, 2])*scale)
    duration = (last-first)/skeleton['fps'] if noncyclic or locomotion_set else distance/velocity
    phase = np.linspace(0, 1, max(33, round(duration*art['sampleFps'])+1))
    resample = (lambda values, samples: CubicSpline(np.linspace(0, 1, len(values)), values)(samples)) if noncyclic else periodic
    times = phase*duration
    rotations = {}
    mismatch = {}
    for bone, joint in source_map.items():
        matrices = CHANGE @ motion['global_rot_mats'][first:last+1, names.index(joint)] @ CHANGE.T @ bind_rot[bone]
        # Imported rigs can have different rest limb directions. Preserve the
        # source's actual joint directions while retaining its twist delta;
        # applying rotation deltas alone would inherit Robert's rest splay.
        child = skeleton.get('direction_children', {}).get(bone)
        if child:
            source_direction = (points[first:last+1, names.index(source_map[child])]
                                -points[first:last+1, names.index(joint)])@CHANGE.T
            local_direction = bind_rot[bone].T@(bind[child][:3, 3]-bind[bone][:3, 3])
            current_direction = np.einsum('tij,j->ti', matrices, local_direction)
            matrices = np.array([align(before, after) for before, after in
                                 zip(current_direction, source_direction)])@matrices
        q = Rotation.from_matrix(matrices).as_quat()
        for i in range(1, len(q)):
            if q[i]@q[i-1] < 0: q[i] *= -1
        mismatch[bone] = float(np.degrees((Rotation.from_quat(q[-1]).inv()*Rotation.from_quat(q[0])).magnitude()))
        q = resample(q, phase)
        q /= np.linalg.norm(q, axis=1)[:, None]
        rotations[bone] = Rotation.from_quat(q).as_matrix()
    for bone in rotations:
        if any(part in bone for part in ('Thigh', 'Calf', 'Foot', 'Toe')): continue
        lean = art['trunkLeanDegrees']
        if bone in ('Bip01 Pelvis', 'Bip01 Spine'):
            # Native thighs branch here. A chest-only adjustment keeps their support intact.
            lean = art.get('hipLeanDegrees', lean)
        elif bone.endswith('Neck'):
            lean = art['neckLeanDegrees']
        elif bone.endswith('Head'):
            lean = art['headLeanDegrees']
        # A stance can pitch just the spine, preserving planted hips and the
        # captured world orientations of its arm chains and gaze.
        if bone in ('Bip01 Spine', 'Bip01 Spine1', 'Bip01 Spine2'):
            lean = art.get('spineLeanDegrees', lean)
        rotations[bone] = Rotation.from_rotvec(np.radians([-lean, 0, 0])).as_matrix()@rotations[bone]
    yaw_stats = {}
    for side, sign in [('L', -1), ('R', 1)]:
        foot, toe = ['Bip01 '+side+' '+n for n in ('Foot', 'Toe0')]
        local_forward = bind_rot[foot].T@(bind[toe][:3, 3]-bind[foot][:3, 3])
        directions = np.einsum('tij,j->ti', rotations[foot], local_forward)
        headings = np.arctan2(directions[:, 0], directions[:, 1])
        target = np.radians(sign*art['footOutwardDegrees'])
        correction = (headings-target)*art['footYawCorrectionStrength']
        limit = np.radians(art['footYawCorrectionMaxDegrees'])
        correction = np.clip(correction, -limit, limit)
        rotations[foot] = Rotation.from_rotvec(np.column_stack([np.zeros(len(phase)), np.zeros(len(phase)), correction])).as_matrix()@rotations[foot]
        yaw_stats[side] = {'mean_before': float(np.degrees(headings).mean()),
                           'mean_after': float(np.degrees(headings-correction).mean())}
    root_rotation = Rotation.from_quat([0, 0, 2**-.5, 2**-.5]).as_matrix()
    rotations['Bip01'] = np.repeat(root_rotation[None], len(phase), axis=0)
    root = resample(motion['root_positions'][first:last+1, :2], phase)*scale
    if locomotion_set:
        # Preserve authored travel on both ground axes. Remove its linear
        # component before closing lateral pelvis sway (strafe is not sway).
        lateral = motion['root_positions'][first:last+1, 0]
        residual = lateral-np.linspace(lateral[0],lateral[-1],len(lateral))
        root[:,0] = periodic(residual[:,None],phase)[:,0]*scale
    if jumping:
        # Physics owns the flight arc. Keep crouch/recovery on the ground,
        # but remove the source's airborne hip trajectory to avoid double lift.
        contact = (art['landingFrame']-first)/(last-first)
        baseline = np.interp(phase, [0, contact], [root[0, 1],
            motion['root_positions'][art['landingFrame'], 1]*scale])
        if art.get('rootVerticalMode')=='fixedTakeoff':
            # A water-entry pose has no ground landing at source height.
            # Native flight owns all travel; retain only source joint pose.
            root[:,1] = root[0,1]
        else:
            root[phase <= contact, 1] = baseline[phase <= contact]
    root[:, 0] -= root[:, 0].mean()
    root_positions = np.column_stack([np.zeros(len(phase)), phase*distance, root[:, 1]])
    positions = layout(rotations, bind, bind_rot, bones, root_positions)
    refine = art['poseRefinementsEnabled']
    adjust_stride = refine or (locomotion_set and art.get('strideScale', 1.) != 1.)
    stride_gain, clamped = refine_stride(rotations, positions, art) if adjust_stride else (1., 0)
    # Match root travel to the fitted ankle excursion. Native timing preserves
    # velocity; source timing preserves the authored duration instead.
    distance *= stride_gain
    duration = distance/velocity
    timing_mode = art.get('timingMode', 'nativeVelocity')
    assert timing_mode in ('nativeVelocity', 'source'), timing_mode
    source_duration = (last-first)/skeleton['fps']
    if timing_mode == 'source':
        assert not refine, 'the full pose-refinement profile uses native timing'
        assert np.isfinite(source_duration) and source_duration > 0
        duration = source_duration
        velocity = distance/duration
    times = phase*duration
    root_positions[:, 1] = 0 if jumping else phase*distance
    if locomotion_set:
        root_positions[:,0] = -phase*(motion['root_positions'][last,0]-motion['root_positions'][first,0])*scale
        if art.get('stationary',False): root_positions[:,:2]=0
    if furniture:
        root_positions[:, 1] = resample(motion['root_positions'][first:last+1, 2:3], phase)[:, 0]*scale
    positions = layout(rotations, bind, bind_rot, bones, root_positions)
    recovery = refine_recovery(rotations, positions, phase, art) if refine else {}
    positions = layout(rotations, bind, bind_rot, bones, root_positions)
    lateral = refine_lateral(rotations, positions, art) if refine else {}
    positions = layout(rotations, bind, bind_rot, bones, root_positions)
    lane_limited=offset_leg_lanes(rotations,positions,art)
    if art.get('legLaneOffsetUnits',0.) or art.get('kneePoleOutwardUnits',0.):
        positions=layout(rotations,bind,bind_rot,bones,root_positions)
    for side,degrees in art.get('thighTwistDegrees',{}).items():
        bone='Bip01 '+side+' Thigh';axis=positions['Bip01 '+side+' Calf']-positions[bone]
        axis/=np.linalg.norm(axis,axis=1)[:,None]
        rotations[bone]=Rotation.from_rotvec(axis*np.deg2rad(degrees)).as_matrix()@rotations[bone]
    if art.get('thighTwistDegrees'):positions=layout(rotations,bind,bind_rot,bones,root_positions)
    if art.get('softLanding') or art.get('plantRunSoles'):
        contacts = fit_run_support(rig, rotations, positions, root_positions, phase, art, root[:, 0])
        art = dict(art, footstepPhases=contacts)
        positions = layout(rotations, bind, bind_rot, bones, root_positions)
    foot_plant=None
    if locomotion_set and art.get('footPlant',{}).get('enabled'):
        from refine_walk_support import flatten_walk_stance
        foot_plant=flatten_walk_stance(rig,rotations,positions,phase,duration,art['footPlant'])
        positions=layout(rotations,bind,bind_rot,bones,root_positions)
    positions['Bip01 Pelvis'][:, 0] -= root[:, 0]
    # Propagate visual lateral sway down the body without root-motion drift.
    for bone in MAPPING:
        if bone != 'Bip01 Pelvis': positions[bone][:, 0] -= root[:, 0]
    rows = {}
    order = ['Bip01']+list(MAPPING)
    # Native thigh is a child of Spine, unlike SOMA's pelvis branch. Derive
    # branch translation from the pelvis so leaning never pulls the hips apart.
    for bone in order:
        parent = bones[bone]['parent']
        if bone == 'Bip01':
            local_r, local_p = rotations[bone], positions[bone]
        else:
            inv = np.swapaxes(rotations[parent], 1, 2)
            local_r = inv @ rotations[bone]
            local_p = np.einsum('tij,tj->ti', inv, positions[bone]-positions[parent])
        q = Rotation.from_matrix(local_r).as_quat()[:, [3, 0, 1, 2]]
        for i in range(1, len(q)):
            if q[i]@q[i-1] < 0: q[i] *= -1
        rows[bone] = [[(float(t), tuple(v), ()) for t, v in zip(times, channel)] for channel in (q, local_p)]+[[]]
    # A constant ground offset keeps generated vertical bounce/flight intact.
    lowest = np.minimum(positions['Bip01 L Toe0'][:, 2], positions['Bip01 R Toe0'][:, 2])
    ground_samples = lowest[phase >= (art['landingFrame']-first)/(last-first)] if jumping else lowest
    ground_offset = float(np.percentile(ground_samples, art['groundPercentile']))
    toe_ground_offset=ground_offset
    ground_reference=art.get('groundReference','virtualToePercentile')
    assert ground_reference in ('virtualToePercentile','footSkinMinimum','takeoffFootSkin')
    if ground_reference=='footSkinMinimum':
        ground_offset=skin_foot_floor(rig,rotations,positions)
    elif ground_reference=='takeoffFootSkin':
        assert jumping and art.get('rootVerticalMode')=='fixedTakeoff'
        ground_offset=skin_foot_floor(rig,{n:v[:1] for n,v in rotations.items()},
            {n:v[:1] for n,v in positions.items()})
    rows['Bip01'][1] = [(t, (v[0], v[1], v[2]-ground_offset), e) for t, v, e in rows['Bip01'][1]]
    if furniture:
        # Furniture choreography belongs to the pelvis; keep the collision
        # root still. Preserve the sampled source hip path for offline review.
        root_track=rows['Bip01'][1]
        rows['Bip01 Pelvis'][1]=[(t,tuple(np.array(v)+root_rotation.T@np.array(root_track[i][1])),e)
                                for i,(t,v,e) in enumerate(rows['Bip01 Pelvis'][1])]
        rows['Bip01'][1]=[(t,(0.,0.,0.),e)for t,v,e in root_track]
    # Robert's skin has toe helpers; vanilla actor skeletons stop at Foot.
    # Their virtual positions above are useful for grounding, not KF channels.
    for side in ['L', 'R']:
        del rows['Bip01 '+side+' Toe0']
    # Fingers are not predicted by this model. Use the matching native grip;
    # historical profiles retain their exact Run/constant furniture defaults.
    finger_group=art.get('fingerReferenceGroup','idle' if furniture else 'runforward')
    static_grip = furniture or art.get('staticFingerPose',False)
    finger_a=keys[finger_group+(': start' if static_grip else ': loop start')]
    finger_b=finger_a if static_grip else keys[finger_group+': loop stop']
    for bone in native:
        if 'Finger' not in bone: continue
        rows[bone] = [[(float(t), boundary_value(ch, finger_a+p*(finger_b-finger_a), fallback), ())
                       for t, p in zip(times, phase)] if ch[1] else []
                      for ch, fallback in zip(native[bone], [(1, 0, 0, 0), (0, 0, 0), (1,)])]
        for ch in rows[bone]:
            if ch and not noncyclic: ch[-1] = (duration, ch[0][1], ())
    if locomotion_set:
        support=None
        if art.get('groundSupport')=='footSkinPerFrame':
            # Walking has continuous support. Correct only visual root Z on
            # the exported pose; retain all local channels and horizontal
            # stride. Other locomotion profiles keep their exact defaults.
            support_times=np.unique(np.r_[times,np.linspace(0,duration,
                round(duration*art['groundSupportSampleFps'])+1)])
            original_root=rows['Bip01'][1]
            root_values=np.array([boundary_value((1,original_root),float(t),None)for t in support_times])
            floor=row_foot_floor(rig,rows,support_times)
            floor[-1]=floor[0]
            rows['Bip01'][1]=[(float(t),(v[0],v[1],v[2]-float(dz)),())
                              for t,v,dz in zip(support_times,root_values,floor)]
            support=dict(mode='footSkinPerFrame',minimum_root_drop=float(floor.min()),
                         maximum_root_drop=float(floor.max()),mean_root_drop=float(floor.mean()))
        text=[(0.,group+': start'),(0.,group+': loop start'),
              (duration,group+': loop stop'),(duration,group+': stop')]
        if art.get('footsteps',True):
            for side in ['L','R']:
                if 'footstepPhases' in art:
                    contact=art['footstepPhases'][side]
                else:
                    contact=foot_plant[side]['stance_start_phase'] if foot_plant else phase[np.argmin(positions['Bip01 '+side+' Toe0'][:-1,2])]
                text.append((float(contact*duration),'SoundGen: '+('Left'if side=='L'else'Right')))
        output=encode_sequence(rows,sorted(text))
        if art.get('clavicleDepressionDegrees',0.):
            output=relax_clavicles(output,rig,group,art['clavicleDepressionDegrees'])
        if art.get('upperArmOutwardDegrees',0.):
            output=spread_upper_arms(output,rig,art['upperArmOutwardDegrees'])
        return output,dict(animation_group=group,motion_kind='locomotion-set',source_frames=[first,last],
            duration=duration,source_to_native_scale=float(scale),ground_offset=ground_offset,art_config=art,
            native_ground_velocity=[0.,0.] if art.get('stationary',False) else
                [float(-(motion['root_positions'][last,0]-motion['root_positions'][first,0])*scale/duration),float(distance/duration)],
            source_seam_degrees=mismatch,source_motion_sha256=None,channels=len(rows),
            lane_reach_limited_samples=lane_limited,
            visual_ground_support=support,
            foot_plant=foot_plant,
            validation={'native_kf_roundtrip':'PASS'},scope='Own native locomotion group; source cadence scaled by native movement speed')
    if dodge:
        # Partition the capture into native horizontal accumulation, visual
        # cross-axis sway and sole clearance. Keep the full one-shot clock.
        path = resample((motion['root_positions'][first:last+1] - motion['root_positions'][first]) @ CHANGE.T, phase)*scale
        axis = art['travelAxis']
        travel = path[:,axis]/path[-1,axis]*art['signedDistance']
        toe_indices = [names.index(source_map['Bip01 '+side+' Toe0']) for side in ('L','R')]
        pads = points[first:last+1, toe_indices, 1].min(axis=1)
        clearance = np.maximum(0, resample(pads-pads[0],phase))*scale
        floor = row_foot_floor(rig,rows,times) if rig.get('meshes') else lowest-ground_offset
        for i,t in enumerate(times):
            xy = [0.,0.]
            xy[axis] = travel[i]
            z = rows['Bip01'][1][i][1][2] + clearance[i]-floor[i]
            rows['Bip01'][1][i] = (float(t), (*xy,z), ())
            residual = np.zeros(3)
            residual[1-axis] = path[i,1-axis]
            rows['Bip01 Pelvis'][1][i] = (float(t),tuple(root_rotation.T @ residual),())
        return encode_sequence(rows,[(0.,group+': start'),(duration,group+': stop')]), dict(duration=duration,source_to_native_scale=float(scale))
    if furniture:
        text=[(0.,group+': start'),(duration,group+': stop')]
        output=encode_sequence(rows,text)
        assert set(tracks(read_kf(output)))==set(rows)
        return output,dict(animation_group=group,motion_kind='furniture',source_frames=[first,last],
            duration=duration,source_to_native_scale=float(scale),ground_offset=ground_offset,art_config=art,
            lateral_origin_units=float(np.mean(motion['root_positions'][first:last+1,0])*scale),
            source_motion_sha256=None,channels=len(rows),
            validation={'native_kf_roundtrip':'PASS','cyclic_closure':'NOT APPLICABLE'},
            scope='OFFLINE furniture source study on original Robert; no installed chair/cushion override')
    if jumping:
        # Non-cyclic source: never close its endpoints or attach run transitions.
        # Named segments let the native flight/landing state own the timing.
        text = [(0., group+': start')]
        for marker, frame in [('apex', art['apexFrame']), ('land', art['landingFrame']),
                              ('stop', last)]:
            text.append(((frame-first)/skeleton['fps'], group+': '+marker))
        if art.get('fitJumpSupport'):
            # Fit the visible soles at push-off and through the recovery.
            # The apex keeps its source pose; native physics supplies travel.
            apex, land = text[1][0], text[2][0]
            # Sample between body keys too: the lowest toe can switch feet.
            support_times = np.linspace(0., duration, round(duration*art['groundSupportSampleFps'])+1)
            floors = row_foot_floor(rig, rows, support_times)
            offsets = np.interp(support_times, [0., apex, land],
                                [floors[0], 0., np.interp(land, support_times, floors)])
            offsets[support_times >= land] = floors[support_times >= land]
            root = (1, rows['Bip01'][1])
            rows['Bip01'][1] = [(t, (0., 0., boundary_value(root, t, None)[2]-offset), ())
                                for t, offset in zip(support_times, offsets)]
        output = encode_sequence(rows, text)
        assert set(tracks(read_kf(output))) == set(rows)
        return output, dict(animation_group=group, motion_kind='jump', source_frames=[first, last],
            duration=duration, source_to_native_scale=float(scale), ground_offset=ground_offset,
            art_config=art, markers=dict((key.split(': ')[1], stamp) for stamp, key in text),
            source_motion_sha256=None, channels=len(rows),
            validation={'native_kf_roundtrip': 'PASS', 'cyclic_closure': 'NOT APPLICABLE'},
            scope='Robert original; visual pose only; native jump trajectory/payment unchanged')
    # Keep the vanilla entrance/exit duration and forward root curves. A loop
    # starting at full velocity would subtly change the first steps' travel.
    start, stop = keys['runforward: start'], keys['runforward: stop']
    lead, tail = loop_a-start, stop-loop_b
    entrance_y = v0[1]-boundary_value(native['Bip01'][1], start, (0, 0, 0))[1]
    for bone, channels in rows.items():
        for ci, channel in enumerate(channels):
            if not channel: continue
            first_value, last_value = channel[0][1], channel[-1][1]
            def transition(p, incoming):
                stamp = start+p*lead if incoming else loop_b+p*tail
                fallback = first_value if incoming else last_value
                old = boundary_value(native.get(bone, [(1, []), (1, []), (1, [])])[ci], stamp, fallback)
                before, after = (old, first_value) if incoming else (last_value, old)
                value = boundary_value((1, [(0., before, ()), (1., after, ())]), p*p*(3-2*p), fallback)
                if bone == 'Bip01' and ci == 1:
                    y = old[1]-boundary_value(native[bone][ci], start, (0, 0, 0))[1] if incoming else entrance_y+distance+old[1]-v1[1]
                    value = (0., y, value[2])
                return value
            beginning = [(float(p*lead), transition(p, True), ()) for p in np.linspace(0, 1, 13)[:-1]]
            middle = [(t+lead, (v[0], v[1]+entrance_y, v[2]) if bone == 'Bip01' and ci == 1 else v, e) for t, v, e in channel]
            ending = [(float(lead+duration+p*tail), transition(p, False), ()) for p in np.linspace(0, 1, 13)[1:]]
            channels[ci] = beginning+middle+ending
    if ground_reference=='footSkinMinimum':
        # Retain the old native entrance/exit where their existing blended
        # poses are below the floor. A lower running cycle must not deepen
        # those old contacts. Only the root-position channel is resampled.
        original=rows['Bip01'][1]
        knots=np.unique(np.r_[[t for t,_,_ in original],
            np.linspace(0,lead,max(2,round(lead*art['groundTransitionSampleFps'])+1)),
            np.linspace(lead+duration,lead+duration+tail,max(2,round(tail*art['groundTransitionSampleFps'])+1))])
        # Use this same builder's legacy branch as the exact transition
        # reference, including native fallback/interpolation and KF rounding.
        legacy_art=dict(art,groundReference='virtualToePercentile')
        legacy,_=build(motion,skeleton,rig,vanilla,first,last,legacy_art)
        legacy_root=tracks(read_kf(legacy))['Bip01'][1]
        baseline=np.array([boundary_value(legacy_root,float(t),(0,0,0))for t in knots])
        raw_target=np.array([boundary_value((1,original),float(t),(0,0,0))for t in knots])
        rows['Bip01'][1]=[(float(t),tuple(v),())for t,v in zip(knots,baseline)]
        floor=row_foot_floor(rig,rows,knots)
        desired=np.maximum(baseline[:,2]-raw_target[:,2],0)
        transition=(knots<lead)|(knots>lead+duration)
        drop=np.where(transition,np.minimum(desired,np.maximum(floor-art['groundTransitionClearanceUnits'],0)),desired)
        baseline[:,2]-=drop
        rows['Bip01'][1]=[(float(t),tuple(v),())for t,v in zip(knots,baseline)]
    text = [(0, group+': start'), (lead, group+': loop start')]
    for side in ['L', 'R']:
        # Earliest lowest toe pose approximates the corresponding footfall.
        foot_phase = phase[np.argmin(positions['Bip01 '+side+' Toe0'][:-1, 2])]
        text.append((float(lead+foot_phase*duration), 'SoundGen: '+('Left' if side == 'L' else 'Right')))
    text += [(lead+duration, group+': loop stop'), (lead+duration+tail, group+': stop')]
    output = encode_sequence(rows, sorted(text))
    receipt = dict(animation_group=group, source_frames=[first, last], loop_duration=duration, duration=lead+duration+tail,
                   entrance_duration=lead, exit_duration=tail, stride_units=distance,
                   source_to_native_scale=float(scale), native_root_velocity=float(velocity),
                   vanilla_root_velocity=float(vanilla_velocity),
                   timing_mode=timing_mode, source_loop_duration=source_duration,
                   ground_offset=ground_offset, source_seam_degrees=mismatch,
                   ground_reference=ground_reference,virtual_toe_ground_offset=toe_ground_offset,
                   art_config=art, effective_stride_gain=stride_gain,
                   reach_limited_samples=clamped, foot_yaw_degrees=yaw_stats,
                   swing_recovery=recovery,
                   lateral_refinement=lateral,
                   channels=len(rows), source_motion_sha256=None,
                   scope=f'native {group} humanoid trial; movement ramp separately owned by movement.lua')
    # Numerical asset checks are independent of a successful game load.
    parsed = tracks(read_kf(output))
    assert set(parsed) == set(rows)
    for bone in MAPPING.keys() & parsed.keys():
        for channel in parsed[bone][:2]:
                if channel[1]:
                    a = boundary_value(channel, lead, ())
                    b = boundary_value(channel, lead+duration, ())
                    assert np.allclose(a, b, atol=1e-5), bone
    receipt['validation'] = {'native_kf_roundtrip': 'PASS', 'closed_local_pose': 'PASS'}
    depression = art.get('clavicleDepressionDegrees', 0.)
    if depression:
        output = relax_clavicles(output, rig, group, depression)
        receipt['clavicle_depression_degrees'] = depression
    return output, receipt


if __name__ == '__main__':
    selected_motion, selected_profile = selected_trial()
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--vanilla', type=Path, required=True)
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--trial', type=Path, default=selected_motion)
    p.add_argument('--rig', type=Path, default=ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json')
    p.add_argument('--profile', type=Path, default=selected_profile)
    a = p.parse_args()
    out, receipt = build(np.load(a.trial/'motion.npz'), json.loads((a.trial/'skeleton.json').read_text()),
                         json.loads(a.rig.read_text()), a.vanilla.read_bytes(), art=json.loads(a.profile.read_text()))
    receipt['source_motion_sha256'] = hashlib.sha256((a.trial/'motion.npz').read_bytes()).hexdigest()
    receipt['kf_sha256'] = hashlib.sha256(out).hexdigest()
    a.output.parent.mkdir(parents=True, exist_ok=True)
    a.output.write_bytes(out)
    a.output.with_suffix('.json').write_text(json.dumps(receipt, indent=2)+'\n')
    print(json.dumps(receipt, indent=2))
