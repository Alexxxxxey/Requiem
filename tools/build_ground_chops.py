"""Bake both right-handed ground Chop arcs from the native one-hand pose and Requiem carry."""
import argparse
from pathlib import Path

import numpy as np
from build_ground_carry import ARM, CHAIN, ROOT, Z, append_frame, bank_for
from build_dive_swim_transition import interpolate
from build_kimodo_run_animation import align
from build_swim_thrust import axis_rotation
from build_surface_swim import animation_keys, encode_sequence, local_matrix, matrix_quaternion, rotate_joint, sample, tracks, unit

FORWARD = np.array((0., 1., 0.))


def ease(value):
    return value*value*(3-2*value)


def build(meshes, rig):
    native = bank_for(meshes/(rig+'.kf'))
    carry = bank_for(ROOT/'Animations'/rig/'requiem_ground_carry.kf')
    stock, keys = tracks(native), animation_keys(native)
    rest = animation_keys(carry)['requiemgroundidle: start']
    idle = {n: sample(ch, rest) for n,ch in tracks(carry).items()}
    joints = [n for n in stock if n in CHAIN[3:] or n.startswith(('Bip01 R ', 'Bip01 L ')) and
              any(part in n for part in ('Clavicle','UpperArm','Forearm','Hand','Finger')) or n=='Weapon Bone']
    ready, contact = (keys['weapononehand: chop '+key] for key in ('min hit','hit'))
    rows, labels = {}, []
    for side, sign, offset in [('right',1,0.),('left',-1,4.)]:
        name = 'requiemgroundchop'+side
        labels.extend((offset+t,name+': '+key) for t,key in ((0,'start'),(1,'ready'),(2,'reach'),(3,'stop')))
        for frame in range(181):
            t = frame/60
            # Reach the shoulder on even a short tap. The native release remains the hit clock.
            lift = .92*ease(min(1., t/.52)) + .08*ease(np.clip((t-.52)/.48, 0., 1.))
            across = ease(np.clip(t-1, 0., 1.))
            regain = ease(np.clip((t-2.17)/.83, 0., 1.))
            weight = lift*(1-regain)
            stamp = ready + across*(contact-ready)
            pose = {n: list(v) for n,v in idle.items()}
            for n in joints:
                q, pos, scale = sample(stock[n],stamp)
                pose[n] = [interpolate(idle[n][0],q,weight,True), interpolate(idle[n][1],pos,weight),scale]
            # The right arm always retains its native grip and hinge. Twist from
            # the chest, and incline the plane of the descending stroke to each side.
            twist = sign*weight*(-24 + 51*across)
            basis = np.eye(4)
            for n in (*CHAIN[:-1], *ARM[:2]):
                if n in ('Bip01 Spine1','Bip01 Spine2'):
                    rotate_joint(pose[n],basis,Z,np.deg2rad(twist*.5))
                elif n==ARM[1]:
                    rotate_joint(pose[n],basis,FORWARD,np.deg2rad(sign*weight*43))
                basis = basis @ local_matrix(pose[n])
            # Keep the starting hand outside the face and carry the finish down
            # past the centreline. Aim the upper arm as a unit to retain the elbow bend and grip.
            fore = basis @ local_matrix(pose[ARM[2]])
            wrist = fore @ local_matrix(pose[ARM[3]])
            reach = unit(wrist[:3,3]-basis[:3,3])
            start_dir = np.array((.54,.48,.69) if sign==1 else (-.71,.55,.42))
            end_dir = np.array((-.51,.73,-.46) if sign==1 else (.58,.66,-.47))
            course = unit(start_dir*(1-across) + end_dir*across + np.array((0.,.45,0.))*np.sin(np.pi*across))
            correction = align(reach,unit(reach*(1-weight)+course*weight))
            # Open the silhouette at the top without twisting the wrist. Roll
            # the bent arm about its reach, keeping the hand in exactly the same place.
            reach_axis = correction @ reach
            open_angle = (58 if rig=='xbase_animkna' else 40) if sign==1 else -18
            correction = axis_rotation(reach_axis,np.deg2rad(open_angle)*weight*(1-across)) @ correction
            parent = basis[:3,:3] @ local_matrix(pose[ARM[1]])[:3,:3].T
            pose[ARM[1]][0] = matrix_quaternion((parent.T @ correction @ basis[:3,:3]).ravel())
            append_frame(rows,offset+t,{n:pose[n] for n in joints})
    return encode_sequence(rows, labels)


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
