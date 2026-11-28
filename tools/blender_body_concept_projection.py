"""Export actual evaluated study meshes into the existing orthographic cameras.

Read-only inspection of saved T/A scenes. The JSON is geometric audit data for
literal reference overlays, not a new mesh, image synthesis or native export.
Run with Blender --background --factory-startup --python this_file -- ... .
"""
import argparse
import hashlib
import json
from pathlib import Path
import sys

import bpy
import numpy as np
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
S = .0125
VIEWS = {'front': (0, 360, 70), 'profile': (360, 0, 70),
         'back': (0, -360, 70)}


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def project(scene, camera, point):
    q = world_to_camera_view(scene, camera, Vector(point))
    return [round(q.x * 1500, 5), round((1 - q.y) * 1400, 5)]


def scene_parts(scene):
    result = []
    for obj in scene.objects:
        if obj.type != 'MESH':
            continue
        groups = {group.name for group in obj.users_collection}
        if 'Body reference' in groups:
            result.append((obj, 'body'))
        elif 'Proxy head' in groups:
            result.append((obj, 'placeholderHead'))
    assert sum(kind == 'body' for _, kind in result) >= 17
    assert any(kind == 'placeholderHead' for _, kind in result)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--scenes', type=Path, required=True)
    parser.add_argument('--body-json', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    output = args.output.resolve()
    assert output.is_relative_to(ROOT / 'docs/assets'), 'Audit output only'
    output.parent.mkdir(parents=True, exist_ok=True)
    source_paths = [args.body_json] + [args.scenes / f'anatomy_{pose}_pose.blend'
                                     for pose in ('t', 'a')]
    hashes = {str(path.resolve()): sha(path) for path in source_paths}
    receipt = {
        'status': 'IMPLEMENTED / evaluated geometric projection audit only',
        'canvasPixels': [1500, 1400], 'nativeUnitScaleMeters': S,
        'cameraTargetNative': [0, 1, 70], 'orthographicScaleNative': 160,
        'sourceSha256': hashes, 'exporterSha256': sha(Path(__file__)),
        'sourceFilesModified': False, 'bodyGeometryWeightsOrPoseModified': False,
        'poseScope': 'Saved authoring poses; native motion not tested',
        'profileScope': 'Same +X nearer arm hidden only for T profile as source full-body renderer',
        'faceScope': 'Original evaluated triangles; facing flag from transformed triangle winding and orthographic camera direction',
        'poses': {},
    }
    body_study = json.loads(args.body_json.read_text()).get('bodyAsset', {}).get('ribcageStudy', {})
    receipt['breastVolumeCreated'] = bool(body_study.get('breastVolumeCreated', False))
    for pose in ('t', 'a'):
        path = args.scenes / f'anatomy_{pose}_pose.blend'
        bpy.ops.wm.open_mainfile(filepath=str(path.resolve()))
        scene, camera = bpy.context.scene, bpy.context.scene.camera
        scene.render.resolution_x, scene.render.resolution_y = 1500, 1400
        scene.render.resolution_percentage = 100
        camera.data.type, camera.data.ortho_scale = 'ORTHO', 160 * S
        camera.data.shift_x = camera.data.shift_y = 0
        parts = scene_parts(scene)
        original_visibility = {obj.name: obj.hide_render for obj, _ in parts}
        pose_rows = {}
        hand_checks = []
        world_parts = {}
        depsgraph = bpy.context.evaluated_depsgraph_get()
        for obj, kind in parts:
            evaluated = obj.evaluated_get(depsgraph)
            mesh = evaluated.to_mesh()
            mesh.calc_loop_triangles()
            world = np.asarray([evaluated.matrix_world @ v.co for v in mesh.vertices])
            faces = np.asarray([tuple(t.vertices) for t in mesh.loop_triangles], dtype=int)
            world_parts[obj.name] = (world, faces, kind)
            if ' hand' in obj.name.lower():
                rest = np.asarray([obj.matrix_world @ v.co for v in obj.data.vertices])
                assert len(rest) == len(world)
                drop = float((rest[:, 2].mean() - world[:, 2].mean()) / S)
                hand_checks.append({'mesh': obj.name, 'meanHandDropNative': drop,
                                    'armatureModifiers': sum(m.type == 'ARMATURE' for m in obj.modifiers)})
                assert drop > 20 if pose == 'a' else abs(drop) < 1e-4
            evaluated.to_mesh_clear()
        sole_z = min(float(world[:, 2].min() / S) for name, (world, _, _) in world_parts.items()
                     if ' foot' in name.lower())
        root = np.concatenate([world / S for name, (world, _, _) in world_parts.items()
                               if 'chest 0' in name.lower() or 'upper arm' in name.lower()])
        shoulder_crests = []
        for sign in (-1, 1):
            band = root[(root[:, 0] * sign >= 14) & (root[:, 0] * sign <= 20)
                        & (root[:, 2] > 108) & (root[:, 2] < 124)]
            assert len(band) > 2
            shoulder_crests.append(band[np.argmax(band[:, 2])].tolist())
        shoulder_z = float(np.mean([p[2] for p in shoulder_crests]))
        ankle = np.concatenate([world / S for name, (world, _, _) in world_parts.items()
                                if 'ankle' in name.lower()])
        ankle_band = ankle[(ankle[:, 2] > 7) & (ankle[:, 2] < 13)]
        ankle_y = float((ankle_band[:, 1].max() + ankle_band[:, 1].min()) / 2)
        for view, eye in VIEWS.items():
            camera.location = Vector(eye) * S
            camera.rotation_euler = (Vector((0, 1, 70)) * S - camera.location).to_track_quat('-Z', 'Y').to_euler()
            bpy.context.view_layer.update()
            toward_camera = np.asarray(camera.matrix_world.to_quaternion() @ Vector((0, 0, 1)))
            objects = []
            for obj, kind in parts:
                world, faces, _ = world_parts[obj.name]
                is_bra = obj.name.endswith(' / Tri Chest 1')
                is_arm = any(token in obj.name.lower() for token in (' hand', ' wrist', ' forearm', ' upper arm'))
                near_arm = is_arm and float(np.mean([v.co.x for v in obj.data.vertices])) > 0
                hidden = is_bra or (pose == 't' and view == 'profile' and near_arm)
                # The saved scenes deliberately hide only diagnostic helpers and
                # the upper garment. Reproduce the existing renderer's visibility.
                assert not original_visibility[obj.name] or is_bra
                triangles = world[faces]
                normals = np.cross(triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0])
                assert np.isfinite(world).all() and np.isfinite(normals).all()
                assert np.isfinite(toward_camera).all()
                objects.append({
                    'name': obj.name, 'kind': kind, 'maskEnabled': not hidden,
                    'hiddenReason': 'source upper garment' if is_bra else 'near arm profile visibility' if hidden else None,
                    'vertices2D': [project(scene, camera, point) for point in world],
                    'faces': faces.tolist(),
                    'facesFrontFacing': (np.einsum('ij,j->i', normals, toward_camera) >= 0).tolist(),
                    'nativeBounds': [(world.min(axis=0) / S).tolist(), (world.max(axis=0) / S).tolist()],
                })
            # Front/rear use body's symmetry plane, not the placeholder head's
            # bounds. Profile uses lower-shin/ankle axis to avoid toe-length bias.
            anchor_y = ankle_y if view == 'profile' else 0
            anchors = {
                'soleNativeZ': sole_z,
                'shoulderCrestNativeZ': shoulder_z,
                'shoulderCrestSamplesNative': shoulder_crests,
                'profileAnkleAxisNativeY': ankle_y,
                'floorAxis2D': project(scene, camera, Vector((0, anchor_y, sole_z)) * S),
                'shoulderAxis2D': project(scene, camera, Vector((0, anchor_y, shoulder_z)) * S),
            }
            assert anchors['floorAxis2D'][1] > anchors['shoulderAxis2D'][1]
            pose_rows[view] = {'cameraEyeNative': eye, 'cameraType': 'ORTHO',
                               'anchors': anchors, 'objects': objects}
        receipt['poses'][pose] = {'handEvaluationChecks': hand_checks, 'views': pose_rows}
    assert hashes == {str(path.resolve()): sha(path) for path in source_paths}
    output.write_text(json.dumps(receipt, ensure_ascii=False, separators=(',', ':')) + '\n')
    print('BODY_CONCEPT_PROJECTIONS_DONE', output, 'bytes', output.stat().st_size, flush=True)


if __name__ == '__main__':
    main()
