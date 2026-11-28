#!/usr/bin/env python3
"""Read-only frozen-surface regression guard for a bounded armor revision.

Run through Blender --python, followed by -- --study-dir DIR --profile JSON
[--before-dir DIR] [--change-scope boot|skirt|plate|fit] [--render-baseline]. The default
boot mode preserves the historical V6 comparison. Skirt mode compares V8 by
default, permitting only Skirt/Belt/Hip changes and reporting old/new side-Hip
differences separately. Fit mode compares V15 by default and permits only
Hip/Skirt form changes while preserving BODY/head/rig/Belt/other armor.
Only review artifacts are written;
--render-baseline adds four before-images from the unchanged saved A scene,
using the current profile's exact boot-detail cameras after the guard passes.
"""
import argparse
import hashlib
import json
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[1]
S = .0125
POSES = ('t', 'a', 'cast', 'stride', 'sit')
SURFACE_TYPES = ('MESH', 'CURVE')


def allowed_change_prefixes(scope):
    if scope == 'fit':
        return ('Hip ', 'Skirt /')
    if scope == 'plate':
        return ('Hip ',)
    return ('Boot',) if scope == 'boot' else ('Skirt /', 'Belt /', 'Hip ')


def frozen_armor(armor, scope):
    return {name: surface for name, surface in armor.items()
            if not name.startswith(allowed_change_prefixes(scope))}


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def digest(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(',', ':')).encode()).hexdigest()


def matrix_native(matrix):
    value = np.asarray(matrix, dtype=float).copy()
    value[:3, 3] /= S
    return value


def canonical_face(indices):
    """Retain winding and adjacency; ignore only cyclic start and row order."""
    values = list(indices)
    start = values.index(min(values))
    return tuple(values[start:] + values[:start])


def evaluated_surface(obj, graph):
    """Read actual modifier output; never call the armor construction owner."""
    evaluated = obj.evaluated_get(graph)
    mesh = evaluated.to_mesh(preserve_all_data_layers=True, depsgraph=graph)
    try:
        mesh.calc_loop_triangles()
        vertices = np.asarray([evaluated.matrix_world @ vertex.co for vertex in mesh.vertices], dtype=float) / S
        faces = np.asarray(sorted(canonical_face(face.vertices) for face in mesh.loop_triangles), dtype=np.int32).reshape((-1, 3))
        topology = {
            'edges': sorted(tuple(sorted(edge.vertices)) for edge in mesh.edges),
            'polygons': sorted(canonical_face(poly.vertices) for poly in mesh.polygons),
            'triangles': faces.tolist(),
        }
        normal_matrix = evaluated.matrix_world.to_3x3().inverted().transposed()
        normals = np.asarray([(normal_matrix @ vertex.normal).normalized() for vertex in mesh.vertices], dtype=float)
        triangles = vertices[faces]
        face_normals = np.cross(triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0])
        lengths = np.linalg.norm(face_normals, axis=1)
        face_normals = np.divide(face_normals, lengths[:, None], out=np.zeros_like(face_normals), where=lengths[:, None] > 0.)
        shading = {
            'smoothPolygons': sorted((canonical_face(poly.vertices), poly.use_smooth) for poly in mesh.polygons),
            'sharpEdges': sorted((tuple(sorted(edge.vertices)), edge.use_edge_sharp) for edge in mesh.edges),
        }
        uv = {}
        for layer in mesh.uv_layers:
            rows = []
            for poly in mesh.polygons:
                indices = list(poly.vertices)
                start = indices.index(min(indices))
                values = [tuple(loop.uv) for loop in layer.data[poly.loop_start:poly.loop_start + poly.loop_total]]
                rows.append((canonical_face(indices), values[start:] + values[:start]))
            uv[layer.name] = digest(sorted(rows))
    finally:
        evaluated.to_mesh_clear()
    source_binding = {
        'parent': obj.parent.name if obj.parent else None,
        'parentType': obj.parent_type,
        'parentBone': obj.parent_bone,
        'vertexGroupNames': [group.name for group in obj.vertex_groups],
        'weights': ([[[obj.vertex_groups[group.group].name, group.weight] for group in vertex.groups]
                     for vertex in obj.data.vertices] if obj.type == 'MESH' else None),
        'modifiers': [[modifier.name, modifier.type, modifier.show_viewport, modifier.show_render]
                      for modifier in obj.modifiers],
        'hiddenRender': obj.hide_render,
    }
    return dict(vertices=vertices, faces=faces, normals=normals, faceNormals=face_normals,
                topologySha256=digest(topology), shadingSha256=digest(shading),
                uvSha256=digest(uv), bindingSha256=digest(source_binding),
                bindingWithoutVisibilitySha256=digest({key:value for key,value in source_binding.items() if key!='hiddenRender'}),
                hiddenRender=bool(obj.hide_render),
                evaluatedVertices=len(vertices), evaluatedTriangles=len(faces))


def rig_snapshot(rig):
    metadata, numeric = {}, {'objectMatrix': matrix_native(rig.matrix_world)}
    for bone in rig.data.bones:
        metadata[bone.name] = dict(parent=bone.parent.name if bone.parent else None,
                                   useDeform=bone.use_deform, useConnect=bone.use_connect,
                                   inheritScale=bone.inherit_scale,
                                   useLocalLocation=bone.use_local_location,
                                   useInheritRotation=bone.use_inherit_rotation)
        numeric[bone.name + '/restMatrix'] = matrix_native(bone.matrix_local)
        numeric[bone.name + '/head'] = np.asarray(bone.head_local, dtype=float) / S
        numeric[bone.name + '/tail'] = np.asarray(bone.tail_local, dtype=float) / S
        pose = rig.pose.bones[bone.name]
        numeric[bone.name + '/poseMatrix'] = matrix_native(pose.matrix)
        numeric[bone.name + '/basisMatrix'] = matrix_native(pose.matrix_basis)
        metadata[bone.name]['constraints'] = [[constraint.name, constraint.type, constraint.mute]
                                               for constraint in pose.constraints]
    return dict(metadataSha256=digest(metadata), numeric=numeric, bones=len(metadata))


def snapshot(path):
    path = path.resolve()
    before = sha(path)
    bpy.ops.wm.open_mainfile(filepath=str(path))
    bpy.context.view_layer.update()
    graph = bpy.context.evaluated_depsgraph_get()
    groups = {}
    for label, collection_name in (('body', 'Body reference'), ('head', 'Proxy head'), ('armor', 'Armor')):
        collection = bpy.data.collections.get(collection_name)
        assert collection is not None, ('Missing actual saved collection', collection_name)
        groups[label] = {obj.name: evaluated_surface(obj, graph) for obj in collection.all_objects
                         if obj.type in SURFACE_TYPES}
        assert groups[label], ('Empty actual saved collection', collection_name)
    rigs = {obj.name: rig_snapshot(obj) for obj in bpy.context.scene.objects if obj.type == 'ARMATURE'}
    assert rigs, 'No saved actual authoring rig'
    assert sha(path) == before, ('Read-only scene changed', str(path))
    return dict(groups=groups, rigs=rigs, path=str(path), sha256=before)


def maximum_error(before, after):
    if before.shape != after.shape:
        return None
    return float(np.abs(before - after).max(initial=0.))


def compare_surfaces(before, after, tolerance, allowed_covered_underwear=()):
    missing, added = sorted(before.keys() - after.keys()), sorted(after.keys() - before.keys())
    rows = []
    for name in sorted(before.keys() & after.keys()):
        old, new = before[name], after[name]
        error = maximum_error(old['vertices'], new['vertices'])
        normal_error = maximum_error(old['normals'], new['normals'])
        face_normal_error = maximum_error(old['faceNormals'], new['faceNormals'])
        flags = {key: old[key] == new[key] for key in
                 ('topologySha256', 'shadingSha256', 'uvSha256', 'bindingSha256')}
        visibility_exception=not flags['bindingSha256'] and name in allowed_covered_underwear \
            and not old['hiddenRender'] and new['hiddenRender'] \
            and old['bindingWithoutVisibilitySha256']==new['bindingWithoutVisibilitySha256']
        # Blender sphere constructors may reorder otherwise identical faces,
        # changing floating-point vertex-normal accumulation by one ULP. The
        # actual oriented triangles and their independently recomputed normals
        # remain exact; raw shading-normal deltas are explicitly reported.
        passed = (error is not None and error <= tolerance and face_normal_error == 0.
            and all(value for key,value in flags.items() if key!='bindingSha256')
            and (flags['bindingSha256'] or visibility_exception))
        rows.append(dict(object=name, status='PASS' if passed else 'FAIL',
                         maximumCoordinateErrorNative=error, maximumNormalComponentError=normal_error,
                         maximumCanonicalGeometricNormalError=face_normal_error,
                         evaluatedVertices=new['evaluatedVertices'], evaluatedTriangles=new['evaluatedTriangles'],
                         unchanged=flags, beforeTopologySha256=old['topologySha256'],
                         afterTopologySha256=new['topologySha256'],
                         coveredOriginalUnderwearVisibilityException=None if not visibility_exception else
                            dict(beforeHidden=old['hiddenRender'],afterHidden=new['hiddenRender'],
                                geometryWeightsParentAndModifiersUnchanged=True)))
    return dict(status='PASS' if not missing and not added and all(row['status'] == 'PASS' for row in rows) else 'FAIL',
                comparedObjects=len(rows), missingObjects=missing, addedObjects=added,
                maximumCoordinateErrorNative=max((row['maximumCoordinateErrorNative'] or 0. for row in rows), default=0.),
                objects=rows)


def compare_rigs(before, after, tolerance):
    rows = []
    for name in sorted(before.keys() & after.keys()):
        old, new = before[name], after[name]
        same_keys = old['numeric'].keys() == new['numeric'].keys()
        errors = {key: maximum_error(old['numeric'][key], new['numeric'][key])
                  for key in old['numeric'].keys() & new['numeric'].keys()}
        metadata_same = old['metadataSha256'] == new['metadataSha256']
        passed = same_keys and metadata_same and all(error is not None and error <= tolerance for error in errors.values())
        rows.append(dict(object=name, status='PASS' if passed else 'FAIL', bones=new['bones'],
                         exactMetadata=metadata_same, sameNumericFields=same_keys,
                         maximumNativeTranslationOrMatrixComponentError=max((value or 0. for value in errors.values()), default=0.),
                         nonzeroErrors={key: value for key, value in errors.items() if value != 0.}))
    return dict(status='PASS' if before.keys() == after.keys() and all(row['status'] == 'PASS' for row in rows) else 'FAIL',
                missingObjects=sorted(before.keys() - after.keys()), addedObjects=sorted(after.keys() - before.keys()), objects=rows,
                matrixUnits='Translations/head/tail in native units; rotation/scale components dimensionless')


def clip_polygon(polygon, axis, value, sign):
    result = []
    for previous, current in zip(polygon[-1:] + polygon[:-1], polygon):
        d0, d1 = sign * (previous[axis] - value), sign * (current[axis] - value)
        inside0, inside1 = d0 >= 0., d1 >= 0.
        if inside0 != inside1:
            result.append(previous + (current - previous) * (d0 / (d0 - d1)))
        if inside1:
            result.append(current)
    return result


def bounds(surfaces, side, max_z=None):
    """Bounds of actual triangle surfaces clipped to the requested halfspaces."""
    points, object_names = [], []
    for name, surface in surfaces.items():
        triangles = surface['vertices'][surface['faces']]
        included = False
        for triangle in triangles:
            if (side * triangle[:, 0]).max() < 0. or (max_z is not None and triangle[:, 2].min() > max_z):
                continue
            polygon = clip_polygon(list(triangle), 0, 0., side)
            if polygon and max_z is not None:
                polygon = clip_polygon(polygon, 2, max_z, -1.)
            if polygon:
                points.extend(polygon)
                included = True
        if included:
            object_names.append(name)
    if not points:
        return None
    points = np.asarray(points)
    low, high = points.min(0), points.max(0)
    span = high - low
    return dict(low=low.tolist(), high=high.tolist(), span=span.tolist(), widthXNative=float(span[0]),
                lengthYNative=float(span[1]), heightZNative=float(span[2]), objects=sorted(object_names))


def footwear_bounds(snapshot_data, max_z):
    boot = {name: value for name, value in snapshot_data['groups']['armor'].items() if name.startswith('Boot')}
    foot = {name: value for name, value in snapshot_data['groups']['body'].items() if 'foot' in name.lower()}
    assert boot and foot, 'Missing actual Boot* or source Foot surfaces'
    categories = {'bootUnion': boot,
                  'leatherUpper': {name: value for name, value in boot.items() if name.startswith(('Boot / plain leather foot', 'Boot / rounded last end'))},
                  'sole': {name: value for name, value in boot.items() if name.startswith('Boot / leather sole')},
                  'heel': {name: value for name, value in boot.items() if name.startswith('Boot / low leather heel')}}
    out = {}
    for side in (-1, 1):
        row = {key: bounds(value, side, max_z) for key, value in categories.items()}
        row['sourceFootFull'] = bounds(foot, side)
        row['sourceFootLower'] = bounds(foot, side, max_z)
        assert all(row[key] for key in row), ('Empty required neutral footwear bounds', side)
        out[str(side)] = row
    return out


def bound_deltas(before, after):
    return {side: {category: {axis: dict(before=before[side][category][axis], after=after[side][category][axis],
                                      delta=after[side][category][axis] - before[side][category][axis],
                                      afterToBefore=after[side][category][axis] / before[side][category][axis])
                             for axis in ('widthXNative', 'lengthYNative')}
                   for category in before[side]} for side in before}


def render_baseline(study, before_dir, profile, profile_sha, expected_scene_sha):
    """Render four configured before views in memory; never save the scene."""
    scene_path = before_dir / 'armor_a_pose.blend'
    assert sha(scene_path) == expected_scene_sha, 'Baseline A scene changed after frozen comparison'
    bpy.ops.wm.open_mainfile(filepath=str(scene_path))
    scene = bpy.context.scene
    camera = scene.camera
    assert camera is not None and camera.type == 'CAMERA', 'Missing saved baseline review camera'
    output = study / 'review_baseline'
    output.mkdir(exist_ok=True)
    pixels = tuple(profile['review']['detailCanvasPixels'])
    names = tuple('armor_boot_' + suffix for suffix in ('front', 'profile', 'back', 'ankle'))
    configured = {view['name']: view for view in profile['review']['detailViews']}
    assert all(name in configured for name in names), 'Missing one of the four explicit boot-detail cameras'
    recipe_sha = digest({name: configured[name] for name in names})
    views = []
    for name in names:
        recipe = configured[name]
        # These boot cameras are absolute profile recipes. Do not silently
        # reinterpret a future bone-relative or armor-hiding recipe.
        assert 'focusBone' not in recipe and not recipe.get('hideArmor', False), recipe
        eye, target, scale = recipe['eyeNative'], recipe['targetNative'], recipe['orthographicScaleNative']
        candidate_path = study / ('detail_' + name + '.png')
        candidate_header = candidate_path.read_bytes()[:24]
        assert candidate_header[:8] == b'\x89PNG\r\n\x1a\n', ('Missing actual candidate PNG', str(candidate_path))
        candidate_pixels = tuple(int.from_bytes(candidate_header[start:start + 4], 'big') for start in (16, 20))
        assert candidate_pixels == pixels, ('Candidate PNG canvas differs from profile', candidate_pixels, pixels)
        camera.data.type = 'ORTHO'
        camera.data.ortho_scale = scale * S
        camera.location = Vector(eye) * S
        camera.rotation_euler = (Vector(target) * S - camera.location).to_track_quat('-Z', 'Y').to_euler()
        scene.render.resolution_x, scene.render.resolution_y = pixels
        scene.render.resolution_percentage = 100
        scene.render.image_settings.file_format = 'PNG'
        path = output / ('v6_boot_' + name.removeprefix('armor_boot_') + '.png')
        scene.render.filepath = str(path)
        bpy.context.view_layer.update()
        bpy.ops.render.render(write_still=True)
        assert path.is_file(), ('Baseline render did not produce its requested PNG', str(path))
        views.append(dict(name=name, file=str(path.relative_to(study)), sha256=sha(path),
                          eyeNative=list(eye), targetNative=list(target), orthographicScaleNative=scale,
                          canvasPixels=list(pixels), resolutionPercentage=scene.render.resolution_percentage,
                          cameraMatrixNative=matrix_native(camera.matrix_world).tolist(),
                          cameraType=camera.data.type, shiftXY=[camera.data.shift_x, camera.data.shift_y],
                          currentCandidateFile=candidate_path.name, currentCandidateSha256=sha(candidate_path),
                          currentCandidateCanvasPixels=list(candidate_pixels)))
    unchanged = sha(scene_path) == expected_scene_sha
    assert unchanged, 'Rendering changed the saved baseline scene'
    receipt = dict(status='RENDERED read-only before-images; not artistic acceptance',
                   beforeScene=str(scene_path), beforeSceneSha256=expected_scene_sha, sceneFileUnchanged=unchanged,
                   currentProfileSha256=profile_sha, cameraRecipeSha256=recipe_sha, pose='a',
                   retainedSavedScenePresentation=dict(renderEngine=scene.render.engine,
                       cyclesSamples=scene.cycles.samples, viewTransform=scene.view_settings.view_transform,
                       look=scene.view_settings.look, exposure=scene.view_settings.exposure,
                       gamma=scene.view_settings.gamma, pixelAspectXY=[scene.render.pixel_aspect_x, scene.render.pixel_aspect_y]),
                   scope='Only camera, render dimensions and PNG output path change in memory. Existing baseline lighting, materials, geometry, visibility and pose remain loaded from V6. No save or source rebuild.',
                   views=views)
    receipt_path = output / 'render_receipt.json'
    receipt_path.write_text(json.dumps(receipt, indent=2) + '\n')
    return dict(file=str(receipt_path.relative_to(study)), sha256=sha(receipt_path), **receipt)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--study-dir', type=Path, required=True)
    parser.add_argument('--profile', type=Path, required=True)
    parser.add_argument('--output', type=Path,
                        help='Optional review JSON location; does not change any scene')
    parser.add_argument('--before-dir', type=Path)
    parser.add_argument('--change-scope', choices=('boot', 'skirt', 'plate', 'fit'), default='boot',
                        help='Only the named armor component may change; default boot preserves historical behavior')
    parser.add_argument('--render-baseline', action='store_true',
                        help='After PASS, render four V6 A-pose before-images using exact current boot-detail cameras')
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else [])
    default_before = 'frame_fit_v15' if args.change_scope == 'fit' else 'frame_fit_v6' if args.change_scope == 'boot' else 'frame_fit_v13' if args.change_scope == 'plate' else 'frame_fit_v8'
    before_dir = args.before_dir or ROOT / 'docs/assets/dark_seducer' / default_before
    study, profile_path, before_dir = args.study_dir.resolve(), args.profile.resolve(), before_dir.resolve()
    assert args.change_scope == 'boot' or not args.render_baseline, \
        'Skirt comparison images use the existing sheet composer; --render-baseline retains its explicit boot cameras'
    change_prefixes = allowed_change_prefixes(args.change_scope)
    armor_group = 'allNonFitArmor' if args.change_scope == 'fit' else 'allNonBootArmor' if args.change_scope == 'boot' else 'allNonPlateArmor' if args.change_scope == 'plate' else 'allNonSkirtArmor'
    profile_sha = sha(profile_path)
    profile = json.loads(profile_path.read_text())
    settings = profile['constructionChecks']
    tolerance = float(settings['rigidEdgeToleranceNative'])
    max_z = float(settings['bootRevisionLowerBoundsMaxZNative']) if args.change_scope == 'boot' else None
    assert tolerance > 0. and (max_z is None or max_z > 0.), 'Expected explicit positive construction-check thresholds'
    build_path, baseline_build_path = study / 'armor_study_report.json', before_dir / 'armor_study_report.json'
    build, baseline_build = json.loads(build_path.read_text()), json.loads(baseline_build_path.read_text())
    profile_match = build['armorStudy']['profileSha256'] == profile_sha
    body_input_same = build['armorStudy']['bodyJsonSha256'] == baseline_build['armorStudy']['bodyJsonSha256']
    results, neutral_bounds = [], None
    pinned = {str(path): sha(path) for path in (profile_path, build_path, baseline_build_path)}
    for pose in POSES:
        before_path, current_path = before_dir / f'armor_{pose}_pose.blend', study / f'armor_{pose}_pose.blend'
        old, new = snapshot(before_path), snapshot(current_path)
        pinned.update({old['path']: old['sha256'], new['path']: new['sha256']})
        covered=profile['geometry']['skirt'].get('coveredSourceUnderwearParts',[]) if args.change_scope=='skirt' else []
        assert len(set(covered))==len(covered) and set(covered)<={'Tri Chest 1','Tri Groin 1'}
        allowed_visibility=tuple('Requiem Fit / '+name for name in covered)
        groups = {key: compare_surfaces(old['groups'][key], new['groups'][key], tolerance,
            allowed_covered_underwear=allowed_visibility if key=='body' else ()) for key in ('body', 'head')}
        old_armor = frozen_armor(old['groups']['armor'], args.change_scope)
        new_armor = frozen_armor(new['groups']['armor'], args.change_scope)
        assert any(name.startswith('Shin ') for name in old_armor), 'Shin metal missing from frozen comparison'
        groups[armor_group] = compare_surfaces(old_armor, new_armor, tolerance)
        if args.change_scope == 'fit':
            old_belt = {name: value for name, value in old['groups']['armor'].items() if name.startswith('Belt /')}
            new_belt = {name: value for name, value in new['groups']['armor'].items() if name.startswith('Belt /')}
            assert old_belt, 'Main belt missing from frozen fit comparison'
            groups['frozenBelt'] = compare_surfaces(old_belt, new_belt, tolerance)
        side_hip_delta = None
        if args.change_scope == 'skirt':
            old_side_hip = {name: value for name, value in old['groups']['armor'].items()
                            if name.startswith(('Hip -1 /', 'Hip 1 /'))}
            new_side_hip = {name: value for name, value in new['groups']['armor'].items()
                            if name.startswith(('Hip -1 / curved leaf ', 'Hip -1 / leaf ',
                                                'Hip 1 / curved leaf ', 'Hip 1 / leaf '))}
            side_hip_delta = compare_surfaces(old_side_hip, new_side_hip, tolerance)
            side_hip_delta['interpretation'] = 'Advisory differences: the user authorizes side-leaf form changes in skirt scope. This is not a frozen-geometry or articulation acceptance requirement.'
        groups['rig'] = compare_rigs(old['rigs'], new['rigs'], tolerance)
        excluded = {'before': sorted(name for name in old['groups']['armor'] if name.startswith(change_prefixes)),
                    'after': sorted(name for name in new['groups']['armor'] if name.startswith(change_prefixes))}
        passed = all(value['status'] == 'PASS' for value in groups.values())
        exact_fit_coordinates = None
        if args.change_scope == 'fit':
            exact_fit_coordinates = {key: groups[key]['maximumCoordinateErrorNative'] == 0.
                                     for key in ('body', 'head', armor_group, 'frozenBelt')}
            exact_fit_coordinates['rig'] = all(obj['maximumNativeTranslationOrMatrixComponentError'] == 0.
                                               for obj in groups['rig']['objects'])
            passed = passed and all(exact_fit_coordinates.values())
        row = dict(pose=pose, status='PASS' if passed else 'FAIL', beforeSceneSha256=old['sha256'],
                   sourceSceneSha256=new['sha256'], groups=groups)
        row['excludedFitObjects' if args.change_scope == 'fit' else 'excludedBootObjects' if args.change_scope == 'boot' else 'excludedPlateObjects' if args.change_scope == 'plate' else 'excludedSkirtObjects'] = excluded
        if side_hip_delta is not None:
            row['sideHipChangesAdvisory'] = side_hip_delta
        if exact_fit_coordinates is not None:
            row['exactFrozenCoordinates'] = exact_fit_coordinates
        results.append(row)
        if pose == 't' and args.change_scope == 'boot':
            old_bounds, new_bounds = footwear_bounds(old, max_z), footwear_bounds(new, max_z)
            neutral_bounds = dict(pose='t', clippingPlaneNativeZ=max_z, before=old_bounds, after=new_bounds,
                                  changes=bound_deltas(old_bounds, new_bounds),
                                  method='Actual evaluated triangles clipped at Z<=configured ceiling and left/right X halfspaces, including plane-edge intersections. Full source Foot bounds also reported.',
                                  interpretation='Asset envelope measurements only. Concept illustrations are shape references, not orthographic metrology or universal anatomical norms.')
        print(json.dumps(dict(pose=pose, status=row['status'], groups={key: dict(status=value['status'],
              maximumCoordinateErrorNative=value.get('maximumCoordinateErrorNative')) for key, value in groups.items()})), flush=True)
    unchanged = {path: sha(Path(path)) == expected for path, expected in pinned.items()}
    passed = profile_match and body_input_same and all(unchanged.values()) and all(row['status'] == 'PASS' for row in results)
    report = dict(status='PASS frozen five-pose surfaces and rig' if passed else 'FAIL frozen five-pose revision guard',
                  checkerSha256=sha(Path(__file__)), profile=str(profile_path), profileSha256=profile_sha,
                  profileMatchesSavedStudy=profile_match, sourceBodyInputUnchanged=body_input_same,
                  sourceBodyJsonSha256=build['armorStudy']['bodyJsonSha256'], beforeDirectory=str(before_dir),
                  numericToleranceNative=tolerance,
                  coveredOriginalUnderwearVisibilityParts=profile['geometry']['skirt'].get('coveredSourceUnderwearParts',[]) if args.change_scope=='skirt' else [],
                  sourceVisibilityPolicy=('All BODY/head/rig, Belt / and non-Hip/non-Skirt armor remain exactly frozen, including hidden surfaces; no underwear visibility exception is permitted in fit scope.' if args.change_scope=='fit' else 'All BODY/head and non-Hip surfaces, including cloth/belt geometry, UV, complete weights and visibility, remain frozen.' if args.change_scope=='plate' else 'Only explicitly declared original Chest 1/Groin 1 underwear may become hidden under owned armor. Every original vertex/face/UV/weight/modifier and all skin/thigh visibility remain protected; each actual visibility exception is reported per object.'),
                  topologyPolicy='Exact oriented polygon/triangle multisets and undirected edge multiset; only face-row order and cyclic face starting corner ignored. UV remains attached to its exact oriented face/corner.',
                  normalPolicy='Canonical oriented-triangle geometric normals exact. Raw Blender vertex-normal component differences are recorded advisory: face accumulation order may change the last floating-point bit on identical sphere surfaces.',
                  changeScope=args.change_scope,
                  exclusionPolicy=('Only Armor object names beginning Boot are excluded. All Shin metal/rims/ornaments and all other armor, including hidden objects, remain compared.'
                      if args.change_scope == 'boot' else
                      'Only Hip and Skirt / object prefixes may change for the declared body-following fit revision. Belt / and every other armor object remain compared. This does not waive source cloth-map, contact, motion or artistic checks.'
                      if args.change_scope == 'fit' else
                      'Only Hip object prefixes may change. Every Skirt /, Belt /, Boot/Shin and upper object remains compared, including hidden armor. This does not approve new contact or articulation defects.'
                      if args.change_scope == 'plate' else
                      'Only Skirt /, Belt / and Hip object prefixes may change. All Boot/Shin/upper objects, including hidden armor, remain compared. User-authorized side-Hip form differences are reported advisory; the central shield may be removed and new attachment pieces added. This does not approve new articulation or contact defects.'),
                  scope='Read-only actual evaluated surfaces, canonical oriented edge/polygon/triangle topology, geometric normals, UV, source binding metadata/full weights and rest/posed rig in stored T/A/cast/stride/sit. This is not a fit/collision, native animation or artistic acceptance certificate.',
                  pinnedInputSha256=pinned, inputsUnchanged=unchanged, results=results, neutralFootwearBounds=neutral_bounds)
    if args.change_scope == 'fit':
        report['clothRefitPolicy'] = 'Owned Hip /Skirt form changes are declared. SOURCE cloth maps/full weights and existing rig ownership must independently pass the existing source-binding and canonical construction checks; this frozen guard does not certify refitted cloth.'
        report['exactFrozenCoordinatePolicy'] = 'Exact saved-coordinate and rig-numeric equality is required for fit-protected groups. Existing comparison tolerances and all legacy scopes are unchanged.'
    output = args.output.resolve() if args.output else study / ('fit_revision_review.json' if args.change_scope == 'fit' else 'boot_revision_review.json' if args.change_scope == 'boot' else 'plate_revision_review.json' if args.change_scope == 'plate' else 'skirt_revision_review.json')
    output.write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps(dict(status=report['status'], report=str(output))), flush=True)
    if not passed:
        raise SystemExit(1)
    if args.render_baseline:
        baseline_path = before_dir / 'armor_a_pose.blend'
        report['baselineRenderReview'] = render_baseline(study, before_dir, profile, profile_sha, pinned[str(baseline_path)])
        # Pin the actual inputs once more after rendering; the loaded source
        # scene is never saved, and unrelated input files also remain intact.
        report['inputsUnchanged'] = {path: sha(Path(path)) == expected for path, expected in pinned.items()}
        assert all(report['inputsUnchanged'].values()), 'An input changed during baseline rendering'
        output.write_text(json.dumps(report, indent=2) + '\n')
        print(json.dumps(dict(status=report['baselineRenderReview']['status'],
                              receipt=report['baselineRenderReview']['file'])), flush=True)


if __name__ == '__main__':
    main()
