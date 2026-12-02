"""Fit a continuous double Chop to the common and beast Morrowind rigs."""
import argparse
import json
import re
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation
from bake_furniture_contacts import fit_pose_targets, rig_fk
from build_ground_carry import ARM, CHAIN, ROOT, Z, append_frame, bank_for
from build_dive_swim_transition import interpolate
from build_kimodo_run_animation import CHANGE, MAPPING, align
from build_swim_thrust import axis_rotation
from build_surface_swim import animation_keys, direction_frame, encode_sequence, local_matrix, matrix_quaternion, parent, rotate_joint, sample, tracks, unit

FORWARD = np.array((0., 1., 0.))


def ease(value):
    return value*value*(3-2*value)


def standing_pose(rig, shield=False):
    folder = ROOT/'Animations'/rig
    def pose_at(file,group):
        bank = bank_for(folder/file)
        stamp = animation_keys(bank)[group+': loop start']
        return {n:sample(c,stamp) for n,c in tracks(bank).items()}
    if shield:
        all_bones = pose_at('requiem_shield_ground.kf','requiemgroundshieldidle')
        all_bones.update(pose_at('requiem_shield_front.kf','requiemshieldfrontidle'))
    else:
        all_bones = pose_at('requiem_ground_carry.kf','requiemgroundidle')
    joints = [n for n in all_bones if n in CHAIN[3:] or n.startswith(('Bip01 R ', 'Bip01 L ')) and
              any(part in n for part in ('Clavicle','UpperArm','Forearm','Hand','Finger')) or n=='Weapon Bone']
    return all_bones, joints


def anchors(meshes, rig):
    native = bank_for(meshes/(rig+'.kf'))
    stock, keys = tracks(native), animation_keys(native)
    idle, joints = standing_pose(rig)
    ready, contact = (keys['weapononehand: chop '+key] for key in ('min hit','hit'))
    poses = {}
    for side, sign in [('right', 1), ('left', -1)]:
        for key, across in [('ready', 0), ('reach', 1)]:
            stamp = ready + across*(contact-ready)
            pose = {n: list(v) for n,v in idle.items()}
            for n in joints:
                q, pos, scale = sample(stock[n],stamp)
                pose[n] = [q,pos,scale]
            # The right arm always retains its native grip and hinge. Twist from
            # the chest, and incline the plane of the descending stroke to each side.
            twist = sign*(-24 + 51*across)
            basis = np.eye(4)
            for n in (*CHAIN[:-1], *ARM[:2]):
                if n in ('Bip01 Spine1','Bip01 Spine2'):
                    rotate_joint(pose[n],basis,Z,np.deg2rad(twist*.5))
                elif n==ARM[1]:
                    rotate_joint(pose[n],basis,FORWARD,np.deg2rad(sign*43))
                basis = basis @ local_matrix(pose[n])
            # Keep the starting hand outside the face and carry the finish down
            # past the centreline. Aim the upper arm as a unit to retain the elbow bend and grip.
            fore = basis @ local_matrix(pose[ARM[2]])
            wrist = fore @ local_matrix(pose[ARM[3]])
            reach = unit(wrist[:3,3]-basis[:3,3])
            start_dir = np.array((.54,.48,.69) if sign==1 else (-.71,.55,.42))
            end_dir = np.array((-.51,.73,-.46) if sign==1 else (.58,.66,-.47))
            correction = align(reach, unit(end_dir if across else start_dir))
            # Open the silhouette at the top without twisting the wrist. Roll
            # the bent arm about its reach, keeping the hand in exactly the same place.
            reach_axis = correction @ reach
            open_angle = (58 if rig=='xbase_animkna' else 40) if sign==1 else -18
            correction = axis_rotation(reach_axis,np.deg2rad(open_angle)*(1-across)) @ correction
            parent = basis[:3,:3] @ local_matrix(pose[ARM[1]])[:3,:3].T
            pose[ARM[1]][0] = matrix_quaternion((parent.T @ correction @ basis[:3,:3]).ravel())
            poses[side,key] = {n:pose[n] for n in joints}
    trunk = np.eye(4)
    for n in CHAIN[:3]:
        trunk = trunk @ local_matrix(idle[n])
    return {n:idle[n] for n in joints}, poses, trunk


SOURCE = ROOT/'docs/assets/ground_chops_20261129'


def mix_pose(first, last, ratio):
    return {n: [interpolate(q, last[n][0], ratio, True),
                interpolate(pos, last[n][1], ratio), scale]
            for n, (q, pos, scale) in first.items()}


def arm_position(pose, trunk):
    shoulder = trunk
    for n in (*CHAIN[3:-1], ARM[0]):
        shoulder = shoulder @ local_matrix(pose[n])
    upper = shoulder @ local_matrix(pose[ARM[1]])
    hand = upper @ local_matrix(pose[ARM[2]]) @ local_matrix(pose[ARM[3]])
    return shoulder, upper, hand[:3,3]


def keep_hand_on_side(pose, trunk, side, boundary):
    # The generic human solver draws the right elbow inward between cuts.
    # Keep the grip outside the character's centreline as in the reference.
    shoulder, upper, hand = arm_position(pose,trunk)
    if side*(hand[0]-boundary)>=0:
        return
    reach = hand-upper[:3,3]
    length = np.linalg.norm(reach)
    x = np.clip((boundary-upper[0,3])/length,-.98,.98)
    target = np.r_[x,unit(reach[1:])*np.sqrt(1-x*x)]
    aim = align(reach,target)
    pose[ARM[1]][0] = matrix_quaternion((shoulder[:3,:3].T @ aim @ upper[:3,:3]).ravel())


def retarget(rig, poses, trunk):
    """Fit the generated joint rotation curves between exact native grip/impact keys."""
    bones = json.loads((ROOT/'docs/assets/sleep_motion_20261120/rigs'/(rig+'.json')).read_text())['bones']
    with np.load(SOURCE/'kimodo_upper_body.npz') as capture:
        names = capture['names'].tolist()
        rotations = capture['rotations'].astype(float)
        positions = capture['positions'].astype(float)
    mapped = {n:names.index(j) for n,j in MAPPING.items() if j in names}
    world = {}
    for n,i in mapped.items():
        bind = np.array(bones[n]['world'])
        bind_rotation = Rotation.from_matrix(bind[:3,:3]).as_matrix()
        basis = CHANGE @ rotations[:,i] @ CHANGE.T @ bind_rotation
        child = next((c for c in mapped if parent(c)==n), None)
        if child:
            offset = bind_rotation.T @ (np.array(bones[child]['world'])[:3,3]-bind[:3,3])
            direction = (positions[:,mapped[child]]-positions[:,i]) @ CHANGE.T
            basis = np.stack([align(a,b) for a,b in zip(basis @ offset,direction)]) @ basis
        world[n] = basis
    local = {n:Rotation.from_matrix(world[parent(n)].transpose(0,2,1) @ basis)
             for n,basis in world.items() if parent(n) in world}
    wrist = positions[:,mapped[ARM[-1]]]-positions[:,mapped[ARM[1]]]
    sequence = [(0,'right','ready'),(12,'right','reach'),(32,'left','ready'),
                (44,'left','reach'),(64,'right','ready')]
    frames = []
    for (a,side,key),(b,other,end_key) in zip(sequence,sequence[1:]):
        first,last = poses[side,key],poses[other,end_key]
        start_x,end_x = (arm_position(p,trunk)[2][0] for p in (first,last))
        travel = wrist[b]-wrist[a]
        phase = np.maximum.accumulate(np.clip((wrist[a:b+1]-wrist[a]) @ travel/(travel @ travel),0,1))
        for index in range(a if a==0 else a+1,b+1):
            t = (index-a)/(b-a)
            progress = float(.7*phase[index-a] + .3*t)
            pose = mix_pose(first,last,progress)
            for n,curve in local.items():
                if n not in pose or n.endswith(' Hand'):
                    continue
                # Preserve the native endpoint orientations. Transfer the learned
                # shoulder, elbow and spine deviations in the joint's local frame.
                baseline = curve[a] * Rotation.from_rotvec((curve[a].inv()*curve[b]).as_rotvec()*progress)
                deviation = (baseline.inv()*curve[index]).as_rotvec()
                limit = np.radians(32 if n.endswith(('UpperArm','Forearm')) else 15)
                deviation *= min(1.,limit/max(np.linalg.norm(deviation),1e-8))
                base = local_matrix(pose[n])[:3,:3]
                pose[n][0] = matrix_quaternion((base @ Rotation.from_rotvec(deviation).as_matrix()).ravel())
            if key=='reach' and a<index<b:
                sign = 1 if other=='right' else -1
                boundary = (1-t)*start_x+t*end_x + sign*4*np.sin(np.pi*t)**2
                keep_hand_on_side(pose,trunk,sign,boundary)
            frames.append(pose)
    return frames


MIXAMO = ROOT/'docs/assets/mixamo_sword_combo_20261129'


def combo_samples(motion):
    """Resample the source pair, closing its last follow onto the first backswing."""
    times = np.r_[np.linspace(25,35,13),np.linspace(35,48,11)[1:],np.linspace(48,55,11)[1:],
                  np.linspace(55,63,13)[1:],np.linspace(0,14,11)[1:],np.linspace(14,25,11)[1:]]
    positions = motion['posed_joints'] @ CHANGE.T
    rotations = CHANGE @ motion['global_rot_mats'] @ CHANGE.T

    def blend_rotations(a,b,weight):
        shape = b.shape
        turn = Rotation.from_matrix((a.swapaxes(-1,-2) @ b).reshape(-1,3,3))
        vector = turn.as_rotvec().reshape(*shape[:-2],3)*weight
        return a @ Rotation.from_rotvec(vector.reshape(-1,3)).as_matrix().reshape(shape)

    first = times.astype(int)
    ratio = (times-first)[:,None,None]
    points = (1-ratio)*positions[first]+ratio*positions[first+1]
    bases = blend_rotations(rotations[first],rotations[first+1],ratio)
    # After the second cut, join its follow to the opening windup before the
    # FBX starts its third swing. Interpolate here, before solving the native
    # elbow. Interpolating two solved arm twists would bend the joint sideways.
    blend = ease(np.arange(1,8)/7)[:,None,None]
    follow = 64
    points[45:52] = (1-blend)*positions[follow]+blend*points[45:52]
    bases[45:52] = blend_rotations(rotations[follow],bases[45:52],blend)
    return points,bases


def combo_weight_shift(source, names, bones, idle):
    """Keep the recorded pelvis motion shared by the body and weapon-view rigs."""
    times = np.interp(np.arange(65), [0,12,22,32,44,54,64], [17,29,30,34,63,14,17])
    pts = source @ CHANGE.T
    lo = times.astype(int)
    blend = (times-lo)[:,None,None]
    poses = (1-blend)*pts[lo]+blend*pts[lo+1]
    blend = ease(np.arange(11)/10)[:,None,None]
    poses[44:55] = (1-blend)*pts[63]+blend*pts[14]
    hips = poses[:,names.index('Hips')]
    balance = hips-(poses[:,names.index('LeftFoot')]+poses[:,names.index('RightFoot')])/2
    shifts = np.column_stack((52*balance[:,0],12*balance[:,1],-2.8+19*(hips[:,2]-.94)))
    # Retain the donor's transfer of weight over each support foot.
    for toe,markers,samples,takeoff in (
        ('LeftToeBase',[0,12,22,54,64],[29,35,14,14,29],54),
        ('RightToeBase',[0,22,32,44,54,64],[24,24,63,63,24,24],22),
    ):
        time = np.interp(np.arange(65),markers,samples)
        low = time.astype(int)
        weight = (time-low)[:,None]
        pads = pts[:,names.index(toe),:2]
        path = (1-weight)*pads[low]+weight*pads[low+1]
        shifts[:,:2] += .28*((path-path[takeoff])*np.array([40.,13.]))
    rest = rig_fk(bones)({n:v[:2] for n,v in idle.items()})
    pelvis = 'Bip01 Pelvis'
    basis = rest[bones[pelvis]['parent']][:3,:3]
    q,pos,scale = idle[pelvis]
    base = {n:idle[n] for n in CHAIN[:3]}
    return [{**base,pelvis:[q,pos+basis.T @ delta,scale]} for delta in shifts]


def standing_step(rig, shield=False):
    """Fit both ankles against the actual pelvis at every exported sample."""
    bones = json.loads((ROOT/'docs/assets/sleep_motion_20261120/rigs'/(rig+'.json')).read_text())['bones']
    stance, _ = standing_pose(rig,shield)
    base = {n:v[:2] for n,v in stance.items()}
    fk = rig_fk(bones)
    rest = fk(base)
    left,right,toe = 'Bip01 L Foot','Bip01 R Foot','Bip01 R Toe0'
    toe_ray = rest[toe][:3,3]-rest[right][:3,3]
    pitch_axis = unit(np.cross(toe_ray,Z))
    legs = [n for n in base if n.endswith((' Thigh',' Calf',' Foot',' Toe0'))]
    config = (ROOT/'scripts/Requiem/balance_config.lua').read_text()
    stride = float(re.search(r'^\s*standingAttackStepDistance\s*=\s*([\d.]+)',config,re.M)[1])

    def fit(frame,side,t):
        if t>=7:
            # A fresh opener enters from the home stance. A late reverse
            # enters with its foot still advanced at every arm return pose.
            step = 1 if side=='left' else np.interp(t,[7.52,7.98],[0,1])
        elif t>=4:
            step = np.interp(t,[4,4.5],[0,1])
        elif t>=3.5:
            step = np.interp(t,[3.5,4],[1,0]) if side=='right' else 0
        elif side=='right':
            step = np.interp(t,[.06,.45,.52,.98],[1,0,0,1])
        else:
            step = np.interp(t,[2.06,2.45],[1,0])

        # The capsule advances with the opener. The left foot trails it until
        # contact, then lifts and joins the player at the new world position.
        if side=='right' and t>=7:
            trailing = step
        elif side=='right' and 4.5<=t<7:
            trailing = np.interp(t,[4.5,5.5],[0,1])
        elif side=='right' and t<2.5:
            trailing = np.interp(t,[.52,.98,2,2.5],[0,1,1,0])
        elif side=='left' and t<=.5:
            trailing = 1-2*t
        else:
            trailing = 0
        gather = (side=='right' and 2<t<2.5) or (side=='left' and t<.5)
        rear = np.array((0.,-stride*ease(trailing),4.5*np.sin(np.pi*trailing)**2 if gather else 0.))
        lift = np.sin(np.pi*step)**2
        pitch = .11*np.sin(2*np.pi*step)*np.sin(np.pi*step)
        rotation = axis_rotation(pitch_axis,pitch)
        travel = np.array((0.,12*ease(step),6.5*lift))
        targets = {left:rest[left][:3,3]+rear,right:rest[toe][:3,3]+travel-rotation @ toe_ray}
        pose = {**base,'Bip01 Pelvis':frame['Bip01 Pelvis'][:2]}
        poles = {left:rest['Bip01 L Calf'][:3,3]+.55*rear,right:rest['Bip01 R Calf'][:3,3]+.55*travel}
        solved,limited = fit_pose_targets(pose,bones,fk,targets,poles,anatomical=True)
        assert not limited, (rig,side,t,'unreachable standing step')
        world = fk(solved)
        for foot,orientation in ((left,rest[left][:3,:3]),(right,rotation @ rest[right][:3,:3])):
            parent_rot = world[bones[foot]['parent']][:3,:3]
            solved[foot][0] = matrix_quaternion((parent_rot.T @ orientation).ravel())
        result = {**frame,**{n:[*solved[n],stance[n][2]] for n in legs}}
        # OpenMW extracts planar Bip01 motion for animation-driven physics.
        # Each alternative opener is a separate playback interval.
        if side=='right':
            root_travel = sum(ease(np.interp(t,[a,b],[0,1])) for a,b in
                              ((.52,.98),(4,4.5),(7.52,7.98)))
            q,pos,scale = frame['Bip01']
            result['Bip01'] = [q,pos+FORWARD*(stride*root_travel),scale]
        return result
    return fit


def mixamo_sections(meshes, rig, shield=False):
    """Transfer the two recorded cuts and fit the feet to each native stance."""
    idle,joints = standing_pose(rig,shield)
    body = {n:idle[n] for n in joints}
    bones = json.loads((ROOT/'docs/assets/sleep_motion_20261120/rigs'/(rig+'.json')).read_text())['bones']
    info = json.loads((MIXAMO/'skeleton.json').read_text())
    mapping = info['native_bone_map']
    with np.load(MIXAMO/'motion.npz') as motion:
        positions, rotations = combo_samples(motion)
        pelvis = combo_weight_shift(motion['posed_joints'],info['names'],bones,idle)
    points = dict(zip(info['names'],positions.swapaxes(0,1)))
    deltas = dict(zip(info['names'],rotations.swapaxes(0,1)))
    # Keep the same upper-body heading when a moving gait takes over the legs.
    shoulder_line = points['RightArm']-points['LeftArm']
    yaw = np.unwrap(np.arctan2(shoulder_line[:,1],shoulder_line[:,0]))
    facing = Rotation.from_rotvec((-.37*yaw)[:,None]*Z).as_matrix()
    desired = {}
    joint_order = [n for n in mapping if n in body]
    for n in joint_order:
        if n.endswith(('UpperArm','Forearm')):
            continue
        j = mapping[n]
        bind = np.array(bones[n]['world'])
        basis = deltas[j] @ Rotation.from_matrix(bind[:3,:3]).as_matrix()
        child = info['direction_children'].get(n)
        if child:
            axis = bind[:3,:3].T @ (np.array(bones[child]['world'])[:3,3]-bind[:3,3])
            line = points[mapping[child]]-points[j]
            basis = np.stack([align(v,w) for v,w in zip(basis @ axis,line)]) @ basis
        if n.endswith(' Hand'):
            # Keep the weapon in the native closed grip. The index-to-pinky
            # axis and knuckles define the donor palm, including the blade roll.
            prefix = n[:-4]
            index,outer = (np.array(idle[prefix+k][1]) for k in ('Finger1','Finger2'))
            palm = direction_frame(index-outer,(index+outer)/2)
            index,outer = (points[j+k]-points[j] for k in ('Index1','Pinky1'))
            basis = np.stack([direction_frame(a-b,(a+b)/2) @ palm.T for a,b in zip(index,outer)])
        desired[n] = facing @ basis
    # Match both recorded arm segments on the actual native hinge. Split the
    # turning grip at the forearm so the wrist seam only carries the bend.
    native = bank_for(meshes/(rig+'.kf'))
    stock, keys = tracks(native), animation_keys(native)
    for side,label in [('R','Right'),('L','Left')]:
        upper,elbow,hand = ['Bip01 '+side+' '+part for part in ('UpperArm','Forearm','Hand')]
        arm_axis,fore_axis = (unit(idle[n][1]) for n in (elbow,hand))
        bent = local_matrix(sample(stock[elbow],keys['weapontwowide: thrust hit']))[:3,:3]
        neutral = local_matrix(sample(stock[hand],keys['idle: start']))[:3,:3]
        hinge = unit(np.cross(arm_axis,bent @ fore_axis))
        bind_frame = direction_frame(arm_axis,bent @ fore_axis)
        rest_angle = np.arccos(np.clip(arm_axis @ bent @ fore_axis,-1,1))
        arm = points[label+'ForeArm']-points[label+'Arm']
        fore = points[label+'Hand']-points[label+'ForeArm']
        desired[upper], desired[elbow] = [], []
        for i,(u,v) in enumerate(zip(arm,fore)):
            shoulder = facing[i] @ direction_frame(u,v) @ bind_frame.T
            angle = np.arccos(np.clip(unit(u) @ unit(v),-1,1))
            lower = shoulder @ axis_rotation(hinge,angle-rest_angle) @ bent
            palm = desired[hand][i]
            q = Rotation.from_matrix(lower.T @ palm @ neutral.T).as_quat()
            roll = 2*np.arctan2(q[:3] @ fore_axis,q[3])
            desired[upper].append(shoulder)
            desired[elbow].append(lower @ axis_rotation(fore_axis,roll))
    trunk = np.eye(4)
    for n in CHAIN[:3]:
        trunk = trunk @ local_matrix(idle[n])
    frames = []
    for index in range(len(positions)):
        pose = dict(body)
        world = {CHAIN[2]:trunk[:3,:3]}
        for n in joint_order:
            upstream = world[parent(n)]
            rotation = upstream.T @ desired[n][index]
            q = matrix_quaternion(rotation.ravel())
            if n=='Bip01 Spine1':
                q = interpolate(body[n][0],q,.5,True)
            pose[n] = [q,*body[n][1:]]
            world[n] = upstream @ local_matrix(pose[n])[:3,:3]
        frames.append({**pose,**pelvis[index]})

    if shield:
        # Keep the carried shield below the swing. The clavicle follows the
        # chest while the hanging arm absorbs part of its turn.
        left = [n for n in joints if n.startswith('Bip01 L ')]
        fk = rig_fk(bones)
        rest = fk({n:v[:2] for n,v in idle.items()})
        upper = 'Bip01 L UpperArm'
        outward = Rotation.from_euler('yx',[9,-12],degrees=True).as_matrix()
        for index,frame in enumerate(frames):
            frame.update({n:list(idle[n]) for n in left})
            world = fk({n:v[:2] for n,v in {**idle,**frame}.items()})
            ribs = world['Bip01 Spine2'][:3,:3] @ rest['Bip01 Spine2'][:3,:3].T
            follow = Rotation.from_rotvec(.45*Rotation.from_matrix(ribs).as_rotvec()).as_matrix()
            frame[upper][0] = matrix_quaternion((world['Bip01 L Clavicle'][:3,:3].T @ follow
                                                @ outward @ rest[upper][:3,:3]).ravel())
            # As the first cut rises into the reverse, pass the outside of
            # the shield rim. Both cuts share these exact recovery frames.
            settle = [21,29] if rig=='xbase_animkna' else [20,25]
            lift = ease(np.interp(index,[12,15],[0,1])) * ease(np.interp(index,settle,[1,0]))
            if lift:
                joint = ARM[1]
                frame[joint] = list(frame[joint])
                rotate_joint(frame[joint],world[ARM[0]],Z,np.deg2rad(-32 if rig=='xbase_animkna' else -24)*lift)
    return {n:idle[n] for n in frames[0]}, {'right':(frames[44:65],frames[:13]), 'left':(frames[12:33],frames[32:45])}


def first_person_sections(meshes, body_rig, sections, shield=False):
    """Bake the matching body rig's torso and shoulder motion into the view arm."""
    native = bank_for(meshes/'xbase_anim.1st.kf')
    time = animation_keys(native)['idle1h: start']
    view_rest = {n:sample(track,time) for n,track in tracks(native).items()}
    body_rest, _ = standing_pose(body_rig,shield)
    arms = [ARM]
    if shield: arms.append([n.replace(' R ',' L ') for n in ARM])
    idle = {n:v for n,v in view_rest.items() if n=='Weapon Bone' or
            any(n in arm or n.startswith(arm[0].removesuffix('Clavicle')+'Finger') for arm in arms)}
    if shield:
        from build_guard_animation import braced_wrist
        wrist = 'Bip01 L Hand'
        q,p,size = idle[wrist]
        idle[wrist] = [braced_wrist(q,p),p,size]

    def neck_world(pose):
        world = np.eye(4)
        for n in CHAIN[:-1]:
            world = world @ local_matrix(pose[n])
        return world

    # OpenMW owns the view torso and camera. Express the donor clavicle
    # in the view neck's local space, relative to each rig's resting neck.
    view_neck = neck_world(view_rest)
    body_to_view = np.eye(4)
    body_to_view[:3,3] = view_neck[:3,3]-neck_world(body_rest)[:3,3]
    to_view_neck = np.linalg.solve(view_neck,body_to_view)

    def transfer(frame):
        result = dict(idle)
        parent = to_view_neck @ neck_world({**body_rest, **frame})
        for clavicle, *links in arms:
            shoulder = parent @ local_matrix(frame[clavicle])
            result[clavicle] = [matrix_quaternion(shoulder[:3,:3].ravel()),shoulder[:3,3],idle[clavicle][2]]
            for n in links:
                result[n] = [frame[n][0], *idle[n][1:]]
        if shield:
            result[wrist][0] = braced_wrist(*result[wrist][:2])
        return result

    return idle, {side:([transfer(f) for f in approach], [transfer(f) for f in cut])
                  for side,(approach,cut) in sections.items()}


def build(meshes, rig, source='mixamo', shield=False):
    first_person = rig.endswith('.1st')
    body_rig = rig.removesuffix('.1st')
    if source=='kimodo':
        idle, poses, trunk = anchors(meshes,body_rig)
        frames = retarget(body_rig,poses,trunk)
        sections = {'right':(frames[44:65],frames[0:13]), 'left':(frames[12:33],frames[32:45])}
    else:
        idle, sections = mixamo_sections(meshes,body_rig,shield)
    if first_person:
        idle, sections = first_person_sections(meshes,body_rig,sections,shield)
    continuous = source=='mixamo'
    fit_step = standing_step(body_rig,shield) if continuous and not first_person else None
    def carry_weights(first,last):
        u = np.linspace(first,last,25)
        return u*u*(2-u) if continuous else ease(u)
    rows, labels = {}, []
    left_offset = 10. if fit_step else 6.
    for side, other, offset in [('right','left',0.),('left','right',left_offset)]:
        approach, cut = sections[side]
        outgoing, _ = sections[other]
        group = ('requiemshieldchop' if shield else 'requiemgroundchop')+side
        keys = {'start':0,'join':.5,'ready':1,'reach':2,'poised':2.5,'relax':2.875,
                'carry':3.5,'entryguard':4,'raised':4.5,'stop':5.5}
        if continuous:
            keys['relax'] = keys['poised']
        entry = keys['carry']
        if fit_step:
            entry = 7.
            keys.update({'foot plant':keys['ready'],'entry':entry,'entryguard':entry+.5,
                         'raised':entry+1,'stop':entry+2,'home':4.})
            if side=='right':
                keys.update({'replant ready':5.5,'replant reach':6.5})
        labels.extend((offset+t,group+': '+key) for key,t in keys.items())
        def bake(start, end, positions, skip_first=True):
            for i,pose in enumerate(positions):
                if i or not skip_first:
                    time = start+(end-start)*i/(len(positions)-1)
                    append_frame(rows,offset+time,fit_step(pose,side,time) if fit_step else pose)
        bake(0,1,approach,False)
        bake(1,2,cut)
        bake(2,2.5,outgoing[:11])
        if keys['relax']>keys['poised']:
            bake(keys['poised'],keys['relax'],[outgoing[10],outgoing[10]])
        # The idle exit reverses the next side's entry exactly. A late input
        # can resume at any point during relaxation without a snap.
        bake(keys['relax'],3.5,[mix_pose(idle,outgoing[10],w) for w in carry_weights(1,0)])
        entry_poses = [mix_pose(idle,approach[10],w) for w in carry_weights(0,1)]
        if fit_step:
            bake(keys['carry'],keys['home'],[idle]*25)
            if side=='right':
                # A new opener during the single-cut step back can reverse
                # that exact foot path while the arm is still at rest.
                bake(4,4.5,[idle]*25)
                bake(4.5,5,entry_poses)
                bake(5,5.5,approach[10:])
                bake(5.5,6.5,cut)
        bake(entry,entry+.5,entry_poses,skip_first=not fit_step)
        bake(entry+.5,entry+1,approach[10:])
        bake(entry+1,entry+2,cut)
    # The KF writer ends every bone controller at the last supplied marker.
    return encode_sequence(rows,sorted(labels,key=lambda marker: marker[0]))


if __name__=='__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    parser.add_argument('--source',choices=('mixamo','kimodo'),default='mixamo')
    parser.add_argument('--check',action='store_true')
    args = parser.parse_args()
    for rig in ('xbase_anim','xbase_animkna','xbase_anim.1st','xbase_animkna.1st'):
        for shield in ((False,True) if args.source=='mixamo' else (False,)):
            data = build(args.meshes,rig,args.source,shield)
            path = ROOT/'Animations'/rig/('requiem_shield_chops.kf' if shield else 'requiem_ground_chops.kf')
            if args.check:
                assert path.read_bytes()==data, path
            else:
                path.write_bytes(data)
            print(rig,path.name,len(data),flush=True)
