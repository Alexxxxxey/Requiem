"""Read-only FBX sampler for the shared native-run retargeter.

Run in Blender background mode. Exports source bind-relative global rotation
deltas in Y-up/+Z-forward coordinates, not a claimed SOMA conversion. Never
writes the FBX, dependency data or installed animation.
"""
import argparse
import hashlib
import json
from pathlib import Path
import sys

import bpy
import numpy as np

NATIVE_MAP = {
    'Pelvis': 'Hips', 'Spine': 'Spine', 'Spine1': 'Spine1', 'Spine2': 'Spine2',
    'Neck': 'Neck', 'Head': 'Head',
}
for side, label in [('L', 'Left'), ('R', 'Right')]:
    for native, mixamo in [('Clavicle', 'Shoulder'), ('UpperArm', 'Arm'),
                           ('Forearm', 'ForeArm'), ('Hand', 'Hand'),
                           ('Thigh', 'UpLeg'), ('Calf', 'Leg'),
                           ('Foot', 'Foot'), ('Toe0', 'ToeBase')]:
        NATIVE_MAP[side+' '+native] = label+mixamo
NATIVE_MAP = {'Bip01 '+name: joint for name, joint in NATIVE_MAP.items()}
DIRECTION_CHILDREN = {'Pelvis': 'Spine', 'Spine': 'Spine1', 'Spine1': 'Spine2',
                      'Spine2': 'Neck', 'Neck': 'Head'}
for side in ['L', 'R']:
    for parent, child in [('Clavicle', 'UpperArm'), ('UpperArm', 'Forearm'),
                          ('Forearm', 'Hand'), ('Thigh', 'Calf'),
                          ('Calf', 'Foot'), ('Foot', 'Toe0')]:
        DIRECTION_CHILDREN[side+' '+parent] = side+' '+child
DIRECTION_CHILDREN = {'Bip01 '+name: 'Bip01 '+child for name, child in DIRECTION_CHILDREN.items()}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--source', type=Path, required=True)
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--motion-kind', choices=('locomotion', 'furniture', 'locomotion-set', 'melee', 'archery'), default='locomotion')
    args = p.parse_args(sys.argv[sys.argv.index('--')+1:])
    raw = args.source.read_bytes()
    source_hash = hashlib.sha256(raw).hexdigest()
    bpy.ops.import_scene.fbx(filepath=str(args.source.resolve()), use_anim=True)
    rigs = [obj for obj in bpy.context.scene.objects if obj.type == 'ARMATURE']
    assert len(rigs) == 1, 'Expected one FBX skeleton'
    rig = rigs[0]
    action = rig.animation_data.action
    first, last = map(int, action.frame_range)
    names = [bone.name.split(':')[-1] for bone in rig.data.bones]
    assert len(set(names)) == len(names) and set(NATIVE_MAP.values()) <= set(names)
    original_names = [bone.name for bone in rig.data.bones]
    parents = [original_names.index(bone.parent.name) if bone.parent else -1 for bone in rig.data.bones]
    # Blender world: Z up, source character faces-Y. Target carrier: Y up,+Z.
    basis = np.array([[1., 0, 0], [0, 0, 1], [0, -1., 0]])
    bind = [(rig.matrix_world@bone.matrix_local) for bone in rig.data.bones]
    rest_rot = np.array([np.array(matrix.to_quaternion().to_matrix()) for matrix in bind])
    rotations, positions = [], []
    for frame in range(first, last+1):
        bpy.context.scene.frame_set(frame)
        world = [rig.matrix_world@rig.pose.bones[name].matrix for name in original_names]
        posed_rot = np.array([np.array(matrix.to_quaternion().to_matrix()) for matrix in world])
        rotations.append(basis@(posed_rot@np.swapaxes(rest_rot, 1, 2))@basis.T)
        positions.append(np.array([matrix.translation[:] for matrix in world])@basis.T)
    positions, rotations = np.array(positions), np.array(rotations)
    hips = positions[:, names.index('Hips')]
    forward = float(hips[-1, 2]-hips[0, 2])
    if args.motion_kind == 'locomotion':
        assert forward > .01, 'Expected forward root travel; inspect orientation or In Place setting'
    # Pin the verified rest-facing convention instead of silently guessing axes.
    rest_points = np.array([matrix.translation[:] for matrix in bind])@basis.T
    assert rest_points[names.index('LeftUpLeg'), 0] > rest_points[names.index('RightUpLeg'), 0]
    assert rest_points[names.index('LeftToeBase'), 2] > rest_points[names.index('LeftFoot'), 2]
    mapping = NATIVE_MAP
    children = DIRECTION_CHILDREN
    if args.motion_kind in ('melee', 'archery'):
        wanted = set(mapping.values()) | {s+'Hand'+f+'1' for s in ('Right','Left') for f in ('Index','Pinky')}
        if args.motion_kind == 'archery':
            wanted = {s + joint for s in ('Left', 'Right')
                      for joint in ('Arm', 'ForeArm', 'Hand', 'UpLeg', 'Leg', 'Foot', 'ToeBase')}
            mapping = {k: v for k, v in mapping.items() if v in wanted}
            children = {k: v for k, v in children.items() if k in mapping and v in mapping}
        indices = [i for i,n in enumerate(names) if n in wanted]
        parents = [indices.index(parents[i]) if parents[i] in indices else -1 for i in indices]
        names = [names[i] for i in indices]
        bind = [bind[i] for i in indices]
        positions, rotations = positions[:,indices], rotations[:,indices]
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    np.savez_compressed(out/'motion.npz', posed_joints=positions,
                        global_rot_mats=rotations, root_positions=hips,
                        source_bind_world=np.array([np.array(m) for m in bind]))
    fps = bpy.context.scene.render.fps/bpy.context.scene.render.fps_base
    (out/'skeleton.json').write_text(json.dumps(dict(names=names, parents=parents, fps=fps,
        native_bone_map=mapping, direction_children=children,
        representation='Mixamo source bind-relative global rotation deltas; Y-up,+Z-forward; not SOMA'), indent=2)+'\n')
    receipt = dict(source_file=args.source.name, source_sha256=source_hash,
                   motion_kind=args.motion_kind,
                   source_modified=False, action=action.name, frame_range=[first, last],
                   frames=len(positions), fps=fps, duration_seconds=(last-first)/fps,
                   root_forward_meters=forward, native_bone_map=mapping,
                   scope='Direct Mixamo-to-native authoring input; not Kimodo inference or SOMA retarget',
                   source_motion_sha256=hashlib.sha256((out/'motion.npz').read_bytes()).hexdigest())
    assert hashlib.sha256(args.source.read_bytes()).hexdigest() == source_hash
    (out/'import_receipt.json').write_text(json.dumps(receipt, indent=2)+'\n')
    print(json.dumps(receipt, indent=2))


if __name__ == '__main__':
    main()
