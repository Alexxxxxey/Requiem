"""Fit the Kimodo braced recovery pose to native limb lengths and fixed feet."""
import argparse
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation, Slerp

from bake_furniture_contacts import fit_pose_targets, rig_fk
from build_ground_carry import BODIES, append_frame
from build_kimodo_run_animation import CHANGE
from build_low_health_gesture import hand_basis
from build_low_magicka_gesture import smoothstep
from build_surface_swim import ROOT, animation_keys, encode_sequence, local_matrix, read_kf, rotate_joint, sample, tracks, unit
from build_swim_thrust import without_wrist_roll

ENTRY, INHALE, CYCLE = 1.0, 0.9, 2.4
FORWARD_BEND = np.array([-1., 0., 0.])


def build(meshes, rig, take):
    body = json.loads((ROOT/'docs/assets'/BODIES[rig]).read_text())
    bones = body['bones']
    fk = rig_fk(bones)
    source = 'xbase_animkna.kf' if rig == 'xbase_animkna' else 'xbase_anim.kf'
    bank = read_kf((meshes/source).read_bytes())
    stamp = animation_keys(bank)['idle: start']
    rest = {n: sample(c, stamp)[:2] for n, c in tracks(bank).items() if n.startswith('Bip01')}
    base = fk(rest)
    # Take the forward lean from the most bent part of the generated performance.
    trunk = (take['Head'] - take['Hips']) @ CHANGE.T
    lean = np.percentile(np.degrees(np.arctan2(trunk[:, 1], trunk[:, 2])), 90)
    knee_angles = []
    for side in ('Left', 'Right'):
        thigh = take[side+'Shin'] - take[side+'Leg']
        shin = take[side+'Foot'] - take[side+'Shin']
        cosine = np.sum(thigh*shin, axis=1)/(np.linalg.norm(thigh, axis=1)*np.linalg.norm(shin, axis=1))
        knee_angles.extend(np.arccos(np.clip(cosine, -1, 1)))
    knee_flex = np.clip(np.median(knee_angles), np.radians(24), np.radians(38))
    hip_drop = (base['Bip01 L Thigh'][2,3]-base['Bip01 L Foot'][2,3])*(1-np.cos(knee_flex/2))
    sides = [('Bip01 L ', -1), ('Bip01 R ', 1)]
    # Offset to the front skin of the thigh, including the thickness of the palm.
    support_depth = 9.02 if rig == 'xbase_anim_female' else 9.12

    def pose_at(weight, breath, braced):
        pose = {n:list(v) for n,v in rest.items()}
        if weight == 0 and breath == 0:
            return pose

        def pitch(name, degrees):
            parent = fk(pose)[bones[name]['parent']]
            rotate_joint(pose[name], parent, FORWARD_BEND, np.radians(degrees))

        if braced:
            pelvis = 'Bip01 Pelvis'
            pose[pelvis][1] = pose[pelvis][1] + base[bones[pelvis]['parent']][:3,:3].T @ [0., -8.*weight, -(hip_drop+1.5)*weight]
            # Both thighs descend from Spine. Hinge at the hip before solving
            # the knees, then restore each planted sole's native orientation.
            pitch(pelvis, 1.25*lean*weight)
            feet = {p+'Foot':base[p+'Foot'][:3,3] for p,_ in sides}
            poles = {p+'Foot':base[p+'Calf'][:3,3] + weight*np.array([3.*sign,16.,0.]) for p,sign in sides}
            pose, _ = fit_pose_targets(pose, bones, fk, feet, poles)
            planted = fk(pose)
            for foot in feet:
                parent = planted[bones[foot]['parent']][:3,:3]
                pose[foot][0] = Rotation.from_matrix(parent.T @ base[foot][:3,:3]).as_quat()[[3,0,1,2]]
        pitch('Bip01 Spine1', (16. if braced else 10.)*weight-3.*breath)
        pitch('Bip01 Spine2', 6.*weight-5.*breath)
        pitch('Bip01 Head', (9. if braced else 3.)*weight-2.*breath)
        if not braced:
            return pose
        world = fk(pose)
        targets, poles, orientations = {}, {}, {}
        for prefix, sign in sides:
            wrist, elbow = prefix+'Hand', prefix+'Forearm'
            knee, hip = (world[prefix+n][:3,3] for n in ('Calf','Thigh'))
            # Palm rests on the forward face of the distal thigh, thumb toward the midline.
            up = unit(hip-knee)
            front = unit(np.cross(up,[1.,0.,0.]))
            pad = knee + 13.5*up + support_depth*front + np.array([sign*1.1,0.,0.])
            hand = base[wrist][:3,:3]
            index, outer = (base[prefix+n][:3,3] for n in ('Finger1','Finger2'))
            along = (index+outer)*.5-base[wrist][:3,3]
            grip = hand_basis(-up + [.10*sign,0.,0.], [-sign,0.,0.]) @ hand_basis(along,index-outer).T @ hand
            targets[wrist] = (1-weight)*world[wrist][:3,3]+weight*(pad-grip@hand.T@(.64*along))
            targets[wrist][1] += 5.*weight*(1-weight)
            poles[wrist] = world[elbow][:3,3]+weight*np.array([8.*sign,-6.,0.])
            orientations[wrist] = Slerp([0,1], Rotation.from_matrix([hand,grip]))(weight).as_matrix()
        pose, _ = fit_pose_targets(pose,bones,fk,targets,poles)
        world = fk(pose)
        for prefix,_ in sides:
            wrist, elbow = prefix+'Hand', prefix+'Forearm'
            local = world[elbow][:3,:3].T@orientations[wrist]
            neutral = local_matrix(rest[wrist])[:3,:3]
            hand = without_wrist_roll(local,neutral,unit(rest[wrist][1]))
            forearm = local_matrix(pose[elbow])[:3,:3]@local@hand.T
            for n, rotation in ((elbow,forearm),(wrist,hand)):
                pose[n][0] = Rotation.from_matrix(rotation).as_quat()[[3,0,1,2]]
        return pose

    rows, keys = {}, []
    for group, braced, offset in [('requiemlowfatigue', True, 0.), ('requiemfatiguemoving', False, 5.)]:
        entry = []
        for tick in range(round(30*(2*ENTRY+CYCLE))+1):
            t = tick/30
            if t <= ENTRY:
                pose = pose_at(smoothstep(t/ENTRY), 0., braced)
                entry.append(pose)
            elif t < ENTRY+CYCLE:
                u = t-ENTRY
                breath = smoothstep(u/INHALE if u <= INHALE else (CYCLE-u)/(CYCLE-INHALE))
                pose = pose_at(1., breath, braced)
            else:
                pose = entry[round((2*ENTRY+CYCLE-t)*30)]
            append_frame(rows, offset+t, pose)
        for t,key in [(0.,'start'),(ENTRY,'loop start'),(ENTRY+CYCLE,'loop stop'),(2*ENTRY+CYCLE,'stop')]:
            keys.append((t+offset, group+': '+key))
    return encode_sequence(rows, keys)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes', type=Path)
    args = parser.parse_args()
    with np.load(ROOT/'tools/animation_assets/low_fatigue/braced.npz') as take:
        for rig in BODIES:
            (ROOT/'Animations'/rig/'requiem_low_fatigue.kf').write_bytes(build(args.meshes, rig, take))
