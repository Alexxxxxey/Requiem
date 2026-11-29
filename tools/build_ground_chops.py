"""Fit a continuous Kimodo double Chop to the two Morrowind upper-body rigs."""
import argparse
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation
from build_ground_carry import ARM, CHAIN, ROOT, Z, append_frame, bank_for
from build_dive_swim_transition import interpolate
from build_kimodo_run_animation import CHANGE, MAPPING, align
from build_swim_thrust import axis_rotation
from build_surface_swim import animation_keys, encode_sequence, local_matrix, matrix_quaternion, parent, rotate_joint, sample, tracks, unit

FORWARD = np.array((0., 1., 0.))


def ease(value):
    return value*value*(3-2*value)


def anchors(meshes, rig):
    native = bank_for(meshes/(rig+'.kf'))
    carry = bank_for(ROOT/'Animations'/rig/'requiem_ground_carry.kf')
    stock, keys = tracks(native), animation_keys(native)
    rest = animation_keys(carry)['requiemgroundidle: start']
    idle = {n: sample(ch, rest) for n,ch in tracks(carry).items()}
    joints = [n for n in stock if n in CHAIN[3:] or n.startswith(('Bip01 R ', 'Bip01 L ')) and
              any(part in n for part in ('Clavicle','UpperArm','Forearm','Hand','Finger')) or n=='Weapon Bone']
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


def build(meshes, rig):
    idle, poses, trunk = anchors(meshes,rig)
    frames = retarget(rig,poses,trunk)
    # Both directions sample the same take. An outgoing reach and the next
    # windup share their entire first half, including a mid-arc interruption.
    sections = {'right':(frames[44:65],frames[0:13]), 'left':(frames[12:33],frames[32:45])}
    rows, labels = {}, []
    for side, other, offset in [('right','left',0.),('left','right',6.)]:
        approach, cut = sections[side]
        outgoing, _ = sections[other]
        group = 'requiemgroundchop'+side
        keys = {'start':0,'join':.5,'ready':1,'reach':2,'poised':2.5,'relax':2.875,
                'carry':3.5,'entryguard':4,'raised':4.5,'stop':5.5}
        labels.extend((offset+t,group+': '+key) for key,t in keys.items())
        def bake(start, end, positions, skip_first=True):
            for i,pose in enumerate(positions):
                if i or not skip_first:
                    append_frame(rows,offset+start+(end-start)*i/(len(positions)-1),pose)
        bake(0,1,approach,False)
        bake(1,2,cut)
        bake(2,2.5,outgoing[:11])
        bake(2.5,2.875,[outgoing[10],outgoing[10]])
        # The idle exit reverses the next side's entry exactly. A late input
        # can resume at any point during relaxation without a snap.
        bake(2.875,3.5,[mix_pose(idle,outgoing[10],ease(u)) for u in np.linspace(1,0,25)])
        bake(3.5,4,[mix_pose(idle,approach[10],ease(u)) for u in np.linspace(0,1,25)])
        bake(4,4.5,approach[10:])
        bake(4.5,5.5,cut)
    return encode_sequence(rows,labels)


if __name__=='__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    parser.add_argument('--check',action='store_true')
    args = parser.parse_args()
    for rig in ('xbase_anim','xbase_animkna'):
        data = build(args.meshes,rig)
        path = ROOT/'Animations'/rig/'requiem_ground_chops.kf'
        if args.check:
            assert path.read_bytes()==data, path
        else:
            path.write_bytes(data)
        print(rig,len(data))
