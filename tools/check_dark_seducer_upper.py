"""Read-only upper armor authoring checks; run through Blender --python.

Use -- --study-dir DIR --profile JSON [--before-dir DIR] [--poses t,a].
The report separates formed-panel safety from unresolved raw UpperArm contacts.
No scene, profile, source mesh, dependency or installed resource is modified.
"""
import argparse
import hashlib
import json
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Vector, geometry
from mathutils.bvhtree import BVHTree


S = .0125
REPO = Path(__file__).resolve().parents[1]
BACKING = 'Cuirass / continuous closed front'


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def arrays(obj, graph):
    evaluated = obj.evaluated_get(graph)
    data = bpy.data.meshes.new_from_object(evaluated)
    data.calc_loop_triangles()
    vertices = np.asarray([evaluated.matrix_world @ p.co / S for p in data.vertices])
    faces = np.asarray([tuple(t.vertices) for t in data.loop_triangles], dtype=int)
    bpy.data.meshes.remove(data)
    return vertices, faces


def snapshot(path, include_body=False):
    digest = sha(path)
    bpy.ops.wm.open_mainfile(filepath=str(path))
    bpy.context.view_layer.update()
    graph = bpy.context.evaluated_depsgraph_get()
    owned = {obj.name: arrays(obj, graph) for obj in bpy.context.scene.objects
             if obj.type in ('MESH', 'CURVE') and obj.name.startswith(('Cuirass', 'Pauldron'))}
    body = {}
    if include_body:
        body = {obj.name: arrays(obj, graph) for obj in bpy.data.collections['Body reference'].objects
                if obj.type == 'MESH'}
    assert sha(path) == digest
    return owned, body, digest


def combined(parts):
    vertices, faces, owners = [], [], []
    for name, (points, triangles) in parts:
        start = len(vertices)
        vertices.extend(points.tolist())
        faces.extend((triangles + start).tolist())
        owners.extend([name] * len(triangles))
    assert vertices and faces, 'Expected actual saved BODY surfaces'
    vertices, faces = np.asarray(vertices), np.asarray(faces, dtype=int)
    tree = BVHTree.FromPolygons(vertices.tolist(), faces.tolist(), all_triangles=True)
    return vertices, faces, owners, tree


def finite_hits(vertices, faces, target_vertices, target_faces, owners, tree):
    own_tree = BVHTree.FromPolygons(vertices.tolist(), faces.tolist(), all_triangles=True)
    pairs = own_tree.overlap(tree)
    count, examples = 0, []
    for own_index, target_index in pairs:
        one, two = vertices[faces[own_index]], target_vertices[target_faces[target_index]]
        for triangle, target in ((one, two), (two, one)):
            for j in range(3):
                origin = Vector(triangle[j])
                direction = Vector(triangle[(j + 1) % 3]) - origin
                length = direction.length
                if length < 1e-8:
                    continue
                hit = geometry.intersect_ray_tri(Vector(target[0]), Vector(target[1]), Vector(target[2]),
                                                 direction.normalized(), origin, True)
                if hit is not None and 1e-5 < (hit - origin).length < length - 1e-5:
                    count += 1
                    if len(examples) < 8:
                        examples.append({'ownTriangle': int(own_index), 'bodyTriangle': int(target_index),
                                         'bodyPart': owners[target_index], 'pointNative': list(hit)})
                    break
            else:
                continue
            break
    return {'bvhOverlapCandidates': len(pairs), 'finitePairHits': count, 'examples': examples}


def nonmanifold_edges(faces):
    edges = {}
    for face in faces:
        for a, b in zip(face, np.roll(face, -1)):
            key = tuple(sorted((int(a), int(b))))
            edges[key] = edges.get(key, 0) + 1
    return sum(count != 2 for count in edges.values())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--study-dir', type=Path, required=True)
    parser.add_argument('--profile', type=Path, required=True)
    parser.add_argument('--before-dir', type=Path, default=REPO / 'docs/assets/dark_seducer/frame_fit_v5')
    parser.add_argument('--poses', default='t,a')
    parser.add_argument('--legacy-replay-review', type=Path,
                        help='Optional existing independent historical-replay receipt; recorded as evidence, not rerun')
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else [])
    root, profile_path, before = args.study_dir.resolve(), args.profile.resolve(), args.before_dir.resolve()
    profile = json.loads(profile_path.read_text())
    build = json.loads((root / 'armor_study_report.json').read_text())
    assert build['armorStudy']['profileSha256'] == sha(profile_path), 'Profile does not match saved study'
    tolerance, results = 1e-5, []
    for pose in args.poses.split(','):
        baseline, _, before_sha = snapshot(before / f'armor_{pose}_pose.blend')
        scene_path = root / f'armor_{pose}_pose.blend'
        owned, body, scene_sha = snapshot(scene_path, include_body=True)
        torso = combined((name, data) for name, data in body.items()
                         if any(name.endswith(' / ' + part) for part in ('Tri Chest 0', 'Tri Groin 0')))
        arms = combined((name, data) for name, data in body.items() if 'Upper Arm' in name)
        old_shoulders = np.concatenate([v for name, (v, _) in baseline.items() if name.startswith('Pauldron')])
        new_shoulders = np.concatenate([v for name, (v, _) in owned.items() if name.startswith('Pauldron')])
        growth = np.r_[old_shoulders[:, :2].min(0) - new_shoulders[:, :2].min(0),
                       new_shoulders[:, :2].max(0) - old_shoulders[:, :2].max(0)]
        panels, current_arm, baseline_arm = [], [], []
        for name, (vertices, faces) in baseline.items():
            row = finite_hits(vertices, faces, *arms)
            if row['finitePairHits']:
                baseline_arm.append({'mesh': name, **row})
        for name, (vertices, faces) in owned.items():
            if (name.startswith(('Cuirass / formed leaf', 'Cuirass / formed underbust band'))
                    and '/ folded edge' not in name):
                points = np.vstack((vertices, np.asarray([vertices[face].mean(0) for face in faces])))
                gaps, misses = [], 0
                for point in points:
                    origin = np.array([0., 1., point[2]])
                    direction = point - origin
                    length = np.linalg.norm(direction)
                    hit, normal, index, distance = torso[3].ray_cast(Vector(origin), Vector(direction / length), 80.)
                    if hit is None:
                        misses += 1
                    else:
                        gaps.append(float(length - distance))
                panels.append({'mesh': name, 'sampledNodesAndTriangleCentroids': len(points),
                               'radialRayMisses': misses, 'minimumRadialBodyClearanceNative': min(gaps) if gaps else None,
                               'nonManifoldTriangleEdges': nonmanifold_edges(faces),
                               'bodyContacts': finite_hits(vertices, faces, *torso)})
            row = finite_hits(vertices, faces, *arms)
            if row['finitePairHits']:
                current_arm.append({'mesh': name, **row})
        old_v, old_f = baseline[BACKING]
        new_v, new_f = owned[BACKING]
        backing_error = float(np.abs(old_v - new_v).max()) if old_v.shape == new_v.shape else None
        expected = 2 * len(profile['geometry']['cuirass'].get('formedLeafPanels', [])) + 1
        panel_count_ok = (len(panels) == expected) if profile['geometry']['cuirass'].get('formedPanels') else not panels
        backing_ok = (backing_error is not None and backing_error <= tolerance
                      and np.array_equal(old_f, new_f) and nonmanifold_edges(new_f) == 0)
        panel_ok = panel_count_ok and all(row['radialRayMisses'] == 0
                     and row['minimumRadialBodyClearanceNative'] > 0
                     and row['nonManifoldTriangleEdges'] == row['bodyContacts']['finitePairHits'] == 0 for row in panels)
        compact = float(growth.max()) <= tolerance
        assert sha(scene_path) == scene_sha
        row = {'pose': pose, 'sourceSceneSha256': scene_sha, 'sourceSceneUnchanged': True,
               'beforeSceneSha256': before_sha, 'backingMaximumCoordinateErrorNative': backing_error,
               'backingFacesUnchanged': bool(np.array_equal(old_f, new_f)), 'backingGuard': backing_ok,
               'formedPanelGuard': panel_ok, 'compactShoulderGuard': compact,
               'shoulderMaximumXYGrowthNative': float(growth.max()),
               'oldShoulderXYBounds': [old_shoulders[:, :2].min(0).tolist(), old_shoulders[:, :2].max(0).tolist()],
               'newShoulderXYBounds': [new_shoulders[:, :2].min(0).tolist(), new_shoulders[:, :2].max(0).tolist()],
               'panels': panels, 'baselineRawUpperArmPairHits': sum(x['finitePairHits'] for x in baseline_arm),
               'currentRawUpperArmPairHits': sum(x['finitePairHits'] for x in current_arm),
               'baselineUpperArmContacts': baseline_arm, 'currentUpperArmContacts': current_arm}
        results.append(row)
        print(json.dumps({key: value for key, value in row.items()
                          if key not in ('panels', 'baselineUpperArmContacts', 'currentUpperArmContacts')}, indent=2), flush=True)
    passed = all(row['backingGuard'] and row['formedPanelGuard'] and row['compactShoulderGuard'] for row in results)
    report = {'status': 'PASS bounded upper construction guards; raw UpperArm clearance not certified' if passed
                        else 'FAIL bounded upper construction guards',
              'profileSha256': sha(profile_path), 'sourceBodyJsonSha256': build['armorStudy']['bodyJsonSha256'],
              'checkerSha256': sha(Path(__file__)), 'beforeDirectory': str(before), 'numericToleranceNative': tolerance,
              'scope': 'Evaluated saved pose surfaces: unchanged closed backing, formed-panel BODY projection/triangle contacts, manifoldness and shoulder XY. Static authoring only.',
              'upperArmScope': 'Raw segmented UpperArm triangle-pair contacts are explicitly reported for both versions. No internal-cap/exposed-skin classification or zero whole-arm collision acceptance is claimed.',
              'results': results}
    if args.legacy_replay_review:
        path = args.legacy_replay_review.resolve()
        report['historicalReplayEvidence'] = {'file': str(path), 'sha256': sha(path),
                                             'scope': 'Existing historical replay evidence recorded without a new replay run'}
    (root / 'upper_fit_review.json').write_text(json.dumps(report, indent=2) + '\n')
    assert passed, report['status']


if __name__ == '__main__':
    main()
