#!/usr/bin/env python3
"""Read-only, bounded geometric regression review of the Seducer neck.

Run in Blender, for example:
  blender --background --factory-startup --python-exit-code 1 \
    --python tools/check_dark_seducer_neck.py -- \
    --scene path/to/armor_full_body_view.blend \
    --profile tools/body_assets/dark_seducer_frame_fit_v3.json \
    --baseline path/to/known_bad_v2.blend --pose-diagnostics

For a recut V4 head, supply --baseline-profile when the historical scene uses
the older source mesh. --proportion-policy head-v4 enforces the same declared
figure bounds on both scenes and can prove the V3 small-head negative control.
The default auto policy preserves V1–V3 neck-test acceptance while reporting
their proportion failures; revision4+ enforces those figure bounds as well.

The explicit limits below reject the observed pinched throat and lower-neck
cuff. They are art regression bounds for this particular asset, not standards
of anatomy, exact mathematical C1 continuity or native animation acceptance.
The fitting implementation and its target curves are never used as an oracle.
Only an optional diagnostic uses the existing Head-bone rotation helper and
the same Head-delta follower relation as the authoring pose owner.
"""
import argparse
from collections import Counter
import hashlib
import json
import math
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from check_dark_seducer_fit import evaluated_surface
import blender_dark_seducer_blockout as owner
from extract_cc0_seducer_head import COMMIT as CC0_COMMIT, INPUTS as CC0_INPUTS, neck_boundary
import dark_seducer_body_input_checks as body_input_checks


ROOT = Path(__file__).resolve().parents[1]
S = owner.S
BODY_SHA256 = body_input_checks.FROZEN_BODY_SHA256
HEAD_SHA256 = 'c64fe01dec84ba480b38170ece21d37522360d4768e93bfaf55297f99de41166'
HEAD_NAME = 'HEAD / CC0 female foundation + own character fit'
REFERENCE_HEAD = ROOT / 'tools/body_assets/seducer_head_v1/female_head.json'
CHIN_SOURCE_VERTEX = 732

# Declared bounds for the user's V4 source-relative, roughly eight-head art
# direction. They reject V3's measured9.681/.783/.581 assembly, rather than
# asserting universal or clinical human proportions. They test actual surfaces
# and landmarks, independently of the configured8.5 scale/chin translation.
V4_PROPORTION_BOUNDS = {
    'headCountsInStature': (7.5, 8.5),
    'chinToInnerClavicleRelativeHead': (.40, .62),
    'cranialBandWidthRelativeHead': (.64, .75),
}

# These tolerances address visible defects in the archived V2/Trial1 meshes.
# .12 allows the existing .055 overlap and the coarse BODY/subdivision edge
# tessellation; it does not assert a weld. Sampled slope limits distinguish the
# old22.3/15 degree join from the measured placement14.5/5.3 degree join.
# .15 throat/quarter-neck excursions reject the old1.337 throat indentation and
# Trial1's1.3 excess variation, while retaining the modest source neck shape.
ART_REGRESSION_LIMITS = {
    'maximumAttachmentDistanceNative': .12,
    'maximumLongitudinalTangentDifferenceDegrees': 20.,
    'maximumMedianLongitudinalTangentDifferenceDegrees': 10.,
    'maximumFrontInwardWaistNative': .15,
    'maximumFrontTotalVariationExcessNative': .30,
    'maximumRearQuarterTotalVariationExcessNative': .15,
    # The original four-unit neck-base band missed the user-rejected nape
    # apex higher up. These broader witnesses extend to actual eye height:
    # placement had1.64 chord indentation/1.14 forward return/.28 base ridge.
    # The allowances retain a mild curve, rather than demanding a straight
    # nape or declaring a physiological standard for all characters.
    'maximumFullPosteriorChordGapNative': .60,
    'maximumFullPosteriorForwardReturnNative': .35,
    'maximumFullPosteriorVariationExcessNative': .70,
    'maximumLowPosteriorBaseRidgeNative': .15,
    'maximumPoseAttachmentDistanceDriftNative': .001,
    'collarNearContactWarningNative': .05,
}
POSE_RECIPES = (
    ('nod_up', 'X', 15.), ('nod_down', 'X', -15.),
    ('turn_left', 'Z', 30.), ('turn_right', 'Z', -30.),
)


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def resolve(value):
    path = Path(value)
    return path.resolve() if path.is_absolute() else (ROOT / path).resolve()


def json_write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2,
        default=lambda item: item.item() if hasattr(item, 'item') else item.tolist()) + '\n')


def retained_cc0_source_review(head_source):
    """Verify a recut against the pinned graphical mesh, not a fitting target.

    A higher planar cut can be independently reconstructed from the historical
    V1 head without requiring the external OBJ/temp files to remain installed.
    Per-source-face cyclic geometry and UVs must match that simple clip. This
    covers the new boundary as well as all retained facial data.
    """
    assert sha256(REFERENCE_HEAD) == HEAD_SHA256, 'Historical CC0 foundation changed'
    reference = json.loads(REFERENCE_HEAD.read_text())
    cut = float(head_source['neckCutY'])
    assert np.isfinite(np.asarray(head_source['vertices'])).all(), 'Nonfinite source head geometry'
    assert len(head_source['vertexProvenance']) == len(head_source['vertices'])
    assert len(head_source['faces']) == len(head_source['faceUV']) == len(head_source['sourceFaceIds'])
    assert all(len(face) == len(uv) and np.isfinite(np.asarray(uv)).all()
        for face, uv in zip(head_source['faces'], head_source['faceUV']))
    assert reference['neckCutY'] <= cut < 5.7863, 'The cut must remain below the retained chin'
    expected = {}
    for face, tex, source_id in zip(reference['faces'], reference['faceUV'], reference['sourceFaceIds']):
        poly = [(np.asarray(reference['vertices'][i]), np.asarray(uv)) for i, uv in zip(face, tex)]
        clipped = []
        for (point, uv), (other, other_uv) in zip(poly, poly[1:] + poly[:1]):
            inside, other_inside = point[1] >= cut, other[1] >= cut
            if inside:
                clipped.append(np.r_[point, uv])
            if inside != other_inside:
                t = (cut - point[1]) / (other[1] - point[1])
                crossing = point + t * (other - point)
                crossing[1] = cut
                clipped.append(np.r_[crossing, uv + t * (other_uv - uv)])
        if len(clipped) >= 3:
            assert source_id not in expected
            expected[source_id] = np.asarray(clipped)
    assert len(set(head_source['sourceFaceIds'])) == len(head_source['faces'])
    assert set(head_source['sourceFaceIds']) == set(expected), 'Recut source faces changed'
    maximum_error = 0.
    for face, tex, source_id in zip(head_source['faces'], head_source['faceUV'], head_source['sourceFaceIds']):
        actual = np.asarray([np.r_[head_source['vertices'][i], uv] for i, uv in zip(face, tex)])
        wanted = expected[source_id]
        assert actual.shape == wanted.shape, ('Recut polygon changed', source_id)
        # A clip may rotate the first retained corner; its winding must remain.
        error = min(float(abs(actual - np.roll(wanted, shift, axis=0)).max()) for shift in range(len(wanted)))
        maximum_error = max(maximum_error, error)
    assert maximum_error < 1e-10, 'Recut source geometry/UV differs from the pinned CC0 foundation'
    ring = neck_boundary(head_source)
    assert ring == head_source['neckBoundaryOrderedVertexIds'], 'Stored neck order differs from source winding'
    return dict(status='PASS pinned CC0 source and independent planar recut',
        historicalFoundationSha256=HEAD_SHA256, neckCutSourceY=cut,
        neckBoundaryNodes=len(ring), maximumSourceFaceGeometryUVError=maximum_error)


def input_bundle(profile_path):
    profile = json.loads(profile_path.read_text())
    body_path = resolve(profile['bodyJson'])
    head_path = resolve(profile['geometry']['head']['sourceMesh'])
    assert sha256(body_path) == profile['bodyJsonSha256']
    assert sha256(head_path) == profile['geometry']['head']['sourceSha256']
    body, head_source = json.loads(body_path.read_text()), json.loads(head_path.read_text())
    body_receipt = body_input_checks.review_body_input(profile, body_path, body)
    provenance_path = next((head_path.parent / name for name in ('provenance.json', 'head_provenance.json')
        if (head_path.parent / name).is_file()), None)
    assert provenance_path, 'Missing retained CC0 provenance'
    provenance = json.loads(provenance_path.read_text())
    assert provenance['sourceAssetLicense'] == 'CC0-1.0' and provenance['commit'] == CC0_COMMIT
    assert provenance['derivedHead']['sha256'] == sha256(head_path)
    assert all(provenance['inputs'][name]['sha256'] == value[0] for name, value in CC0_INPUTS.items())
    assert any('explicitly released as CC0' in line for line in provenance['baseHeader'])
    assert provenance['topology']['neckCutY'] == head_source['neckCutY']
    assert provenance['sourceFilesUnchanged'] and not provenance['programLogicImported']
    license_path = head_path.parent / 'MPFB_LICENSE.md'
    if not license_path.is_file():
        license_path = REFERENCE_HEAD.parent / 'MPFB_LICENSE.md'
    assert sha256(license_path) == CC0_INPUTS['LICENSE.md'][0], 'Retained CC0 license changed'
    source_receipt = retained_cc0_source_review(head_source)
    source_receipt.update(sourceSha256=sha256(head_path), provenancePath=str(provenance_path),
        provenanceSha256=sha256(provenance_path), licensePath=str(license_path), licenseSha256=sha256(license_path))
    return dict(profile=profile, body=body, head=head_source, sourceReceipt=source_receipt,
        bodyReceipt=body_receipt,
        paths=[profile_path, body_path, head_path, provenance_path, license_path, REFERENCE_HEAD,
            Path(body_input_checks.__file__).resolve(),
            *[Path(path) for path in body_receipt['protectedInputPaths']]])


def surface(obj, graph):
    result = evaluated_surface(obj, graph)
    cross = np.cross(result['triangles'][:, 1] - result['triangles'][:, 0],
        result['triangles'][:, 2] - result['triangles'][:, 0])
    double_area = np.linalg.norm(cross, axis=1)
    assert np.isfinite(result['vertices']).all() and double_area.min() > 1e-10, (obj.name, 'Invalid evaluated geometry')
    result['minimumDoubleTriangleAreaNative'] = float(double_area.min())
    return result


def tree(surfaces):
    vertices, faces = [], []
    for row in surfaces:
        offset = len(vertices)
        vertices.extend(row['vertices'].tolist())
        faces.extend((row['faces'] + offset).tolist())
    return BVHTree.FromPolygons(vertices, faces, all_triangles=True)


def boundary(surface):
    counts = Counter(tuple(sorted((int(a), int(b)))) for face in surface['faces']
        for a, b in zip(face, (*face[1:], face[0])))
    assert all(count <= 2 for count in counts.values()), 'Nonmanifold head edge'
    edges = [edge for edge, count in counts.items() if count == 1]
    assert edges, 'The owned head must retain a measurable lower boundary'
    adjacency = {}
    for a, b in edges:
        adjacency.setdefault(a, set()).add(b)
        adjacency.setdefault(b, set()).add(a)
    assert all(len(neighbors) == 2 for neighbors in adjacency.values()), 'Branching head boundary'
    seen, queue = set(), [next(iter(adjacency))]
    while queue:
        point = queue.pop()
        if point in seen:
            continue
        seen.add(point)
        queue.extend(adjacency[point] - seen)
    assert len(seen) == len(adjacency), 'Unexpected additional head boundary'
    return edges, sorted(adjacency)


def attachment_review(head_surface, body_ring):
    edges, ids = boundary(head_surface)
    vertices = head_surface['vertices']
    samples = list(vertices[ids])
    for a, b in edges:
        samples.extend(vertices[a] * (1 - t) + vertices[b] * t for t in (.25, .5, .75))
    segments = list(zip(body_ring, np.roll(body_ring, -1, axis=0)))
    distances = []
    for point in samples:
        distances.append(min(float(np.linalg.norm(point - (a + np.clip(
            np.dot(point - a, b - a) / np.dot(b - a, b - a), 0, 1) * (b - a))))
            for a, b in segments))
    return dict(evaluatedEdges=len(edges), evaluatedUniqueVertices=len(ids),
        nodeAndEdgeInteriorSamples=len(samples),
        minimumDistanceToBodyPolylineNative=min(distances),
        maximumDistanceToBodyPolylineNative=max(distances))


def source_review(profile, body, head_source):
    body_objects = {}
    max_position = max_uv = max_weight = max_head_uv = 0.
    for row in body['meshes']:
        obj = next(obj for obj in bpy.data.collections['Body reference'].objects
            if obj.type == 'MESH' and obj.name.endswith(' / ' + row['name']))
        body_objects[row['name']] = obj
        assert obj.data.shape_keys is None and np.max(abs(np.asarray(obj.matrix_world) - np.eye(4))) < 1e-8
        assert [list(face.vertices) for face in obj.data.polygons] == row['faces']
        max_position = max(max_position, float(abs(np.asarray([v.co[:] for v in obj.data.vertices]) / S - row['vertices']).max()))
        layer = obj.data.uv_layers['Source UV'].data
        for loop in obj.data.loops:
            max_uv = max(max_uv, float(abs(np.asarray(layer[loop.index].uv) - row['uv'][loop.vertex_index]).max()))
        actual = {group.name: {} for group in obj.vertex_groups}
        names = {group.index: group.name for group in obj.vertex_groups}
        for vertex in obj.data.vertices:
            for value in vertex.groups:
                actual[names[value.group]][vertex.index] = value.weight
        assert set(actual) == set(row['weights'])
        for bone, pairs in row['weights'].items():
            expected = dict(pairs)
            assert actual[bone].keys() == expected.keys()
            max_weight = max(max_weight, max((abs(actual[bone][i] - w) for i, w in pairs), default=0.))
    assert max_position < 3e-5 and max_uv < 1e-7 and max_weight < 1e-7, 'Frozen BODY readback changed'
    head = bpy.data.objects[HEAD_NAME]
    assert head['sourceMeshSha256'] == profile['geometry']['head']['sourceSha256']
    assert len(head.data.vertices) == len(head_source['vertices'])
    assert [list(face.vertices) for face in head.data.polygons] == [list(reversed(face)) for face in head_source['faces']]
    for poly, source_uv in zip(head.data.polygons, head_source['faceUV']):
        for loop, expected in zip(poly.loop_indices, reversed(source_uv)):
            max_head_uv = max(max_head_uv, float(abs(np.asarray(head.data.uv_layers['Retained CC0 source UV'].data[loop].uv) - expected).max()))
    assert max_head_uv < 1e-7
    neck_row = next(row for row in body['meshes'] if row['name'] == 'Tri Neck')
    vertices = np.asarray(neck_row['vertices'])
    top_ids = np.flatnonzero(vertices[:, 2] > vertices[:, 2].max() - .1)
    weights = {name: dict(pairs) for name, pairs in neck_row['weights'].items()}
    head_only = all(abs(weights['Bip01 Head'].get(int(i), 0.) - 1.) < 1e-7 for i in top_ids)
    assert head_only, 'BODY attachment is no longer rigidly Head-owned'
    return dict(status='PASS declared neck-derivative body readback' if profile.get('bodyDerivative') else 'PASS frozen source/body readback', storedBodyParts=len(body_objects),
        maximumBodyPositionErrorNative=max_position, maximumBodyUVError=max_uv,
        maximumFullBodyWeightError=max_weight, maximumRetainedHeadCornerUVError=max_head_uv,
        bodyAttachmentSourceVertices=len(top_ids), bodyAttachmentAllHeadWeightOne=head_only), body_objects


def derivative_reference(inputs):
    """Read the pinned V4 rig/head without modifying either saved scene."""
    receipt = inputs['bodyReceipt']
    if receipt['kind'] == 'frozen6158':
        return None
    bpy.ops.wm.open_mainfile(filepath=receipt['referenceScene'])
    rig = bpy.data.objects['Robert reference rig — authoring only']
    head = bpy.data.objects[HEAD_NAME]
    reference_profile = json.loads(Path(receipt['referenceProfile']).read_text())
    reference_head_cfg = reference_profile['geometry']['head']
    assert head['sourceMeshSha256'] == reference_head_cfg['sourceSha256'] == inputs['profile']['geometry']['head']['sourceSha256']
    return dict(rig=body_input_checks.authoring_rig_snapshot(rig),
        headVertices=np.asarray([head.matrix_world @ vertex.co for vertex in head.data.vertices]) / S,
        headConfig=reference_head_cfg)


def derivative_scene_review(inputs, reference):
    if reference is None:
        return None
    rig = bpy.data.objects['Robert reference rig — authoring only']
    rig_receipt = body_input_checks.compare_authoring_rig(rig, reference['rig'])
    head = bpy.data.objects[HEAD_NAME]
    current = np.asarray([head.matrix_world @ vertex.co for vertex in head.data.vertices]) / S
    source = np.asarray(inputs['head']['vertices'])
    assert current.shape == reference['headVertices'].shape == source.shape
    cfg = inputs['profile']['geometry']['head']
    assert cfg['scaleXYZNative'] == reference['headConfig']['scaleXYZNative'], 'The approved current head size changed'
    reference_end = float(reference['headConfig']['neckBlendEndY'])
    current_end = float(cfg['neckBlendEndY'])
    assert max(reference_end, current_end) <= 6.35, 'The declared V5 owned-neck support was broadened'
    support_end = max(reference_end, current_end)
    legacy_mask = (source[:, 2] >= 1.15) | (source[:, 1] >= reference_end)
    mask = (source[:, 2] >= 1.15) | (source[:, 1] >= support_end)
    excluded_support = legacy_mask & ~mask
    translation = np.asarray(inputs['bodyReceipt']['headTranslationNative'])
    local_delta = current - reference['headVertices'] - translation
    error = float(abs(local_delta[mask]).max())
    assert error < 3e-5, ('Protected V4 face/skull changed beyond the declared rigid translation', error)
    chin = next(i for i, row in enumerate(inputs['head']['vertexProvenance']) if row.get('sourceVertex') == CHIN_SOURCE_VERTEX)
    return dict(status='PASS exact reference rig and translated protected V4 face/skull', rig=rig_receipt,
        protectedSourcePredicate='source front>=1.15 OR source height>=MAX(V4,V5 declared neckBlendEndY); the union of owned lower-neck support is independently fitted',
        protectedHeadVertices=int(mask.sum()), maximumTranslationCoordinateErrorNative=error,
        ownedNeckSupport=dict(referenceEndSourceY=reference_end, currentEndSourceY=current_end,
            unionEndSourceY=support_end, maximumApprovedEndSourceY=6.35,
            excludedSupportVertices=int(excluded_support.sum()),
            excludedSourceHeightRows=np.unique(source[excluded_support, 1]).tolist(),
            excludedSourceHeightRowCount=len(np.unique(source[excluded_support, 1])),
            maximumExcludedSupportLocalDeltaNative=float(np.linalg.norm(local_delta[excluded_support], axis=1).max()) if excluded_support.any() else 0.,
            ownedSupportVertices=int((~mask).sum()),
            maximumOwnedNeckLocalDeltaNative=float(np.linalg.norm(local_delta[~mask], axis=1).max()) if (~mask).any() else 0.,
            scope='Support comes only from the two declared fit intervals, never from observed errors; local deltas exclude the approved rigid head translation'),
        declaredTranslationNative=translation.tolist(), actualChinTranslationNative=(current[chin] - reference['headVertices'][chin]).tolist(),
        unchangedHeadScaleXYZNative=cfg['scaleXYZNative'],
        scope='Stored protected skin/cranial coordinates and actual authoring rest rig against pinned V4, not every head-fit vertex or all-motion acceptance')


def proportion_review(profile, head_source, head, head_surface, body_objects, graph, policy):
    """Actual bare figure measurements, including the previously missed scale.

    Source provenance identifies the chin after a recut changes local indices.
    Its actual subdivided surface is sampled nearest the stored source anchor;
    both values are retained, so this is not a nominal profile-scale check.
    """
    source = np.asarray(head_source['vertices'])
    chin_ids = [index for index, row in enumerate(head_source['vertexProvenance'])
        if row.get('sourceVertex') == CHIN_SOURCE_VERTEX]
    assert len(chin_ids) == 1, 'The retained anatomical source chin is missing/ambiguous'
    chin_id = chin_ids[0]
    raw = np.asarray([head.matrix_world @ vertex.co for vertex in head.data.vertices]) / S
    chin_anchor = raw[chin_id]
    chin_point, normal, face, distance = tree([head_surface]).find_nearest(Vector(chin_anchor))
    assert chin_point is not None and distance < .2, 'The retained chin anchor is no longer near its actual surface'
    chin = np.asarray(chin_point)
    body_vertices = np.concatenate([surface(obj, graph)['vertices'] for obj in body_objects.values()])
    foot_z, crown_z = float(body_vertices[:, 2].min()), float(head_surface['vertices'][:, 2].max())
    head_height, stature = crown_z - float(chin[2]), crown_z - foot_z
    assert head_height > 0 and stature > head_height
    rig = bpy.data.objects['Robert reference rig — authoring only']
    clavicle_points = [np.asarray(rig.matrix_world @ rig.pose.bones[name].head) / S
        for name in ('Bip01 L Clavicle', 'Bip01 R Clavicle')]
    clavicle_z = float(np.mean([point[2] for point in clavicle_points]))
    cranial_ids = np.flatnonzero((source[:, 1] >= 7.1) & (source[:, 1] <= 7.5))
    assert len(cranial_ids) > 20
    # The provenance-selected, ear-free band supplies the height interval;
    # width is measured on the actual evaluated skin inside that interval.
    # Whole-head bounds would count the intentionally extended ears.
    cranial_z = [float(raw[cranial_ids, 2].min()), float(raw[cranial_ids, 2].max())]
    evaluated_cranial = head_surface['vertices'][(head_surface['vertices'][:, 2] >= cranial_z[0])
        & (head_surface['vertices'][:, 2] <= cranial_z[1])]
    assert len(evaluated_cranial) > 20
    cranial_width = float(np.ptp(evaluated_cranial[:, 0]))
    values = dict(headCountsInStature=stature / head_height,
        chinToInnerClavicleRelativeHead=(float(chin[2]) - clavicle_z) / head_height,
        cranialBandWidthRelativeHead=cranial_width / head_height)
    guards = {name: dict(actual=values[name], minimum=low, maximum=high,
        status='PASS' if low <= values[name] <= high else 'FAIL')
        for name, (low, high) in V4_PROPORTION_BOUNDS.items()}
    enforced = policy == 'head-v4' or (policy == 'auto' and profile.get('revision', 0) >= 4)
    passed = all(row['status'] == 'PASS' for row in guards.values())
    return dict(status=('PASS' if passed else 'FAIL') + ' declared V4 art proportion bounds',
        enforced=enforced, requestedPolicy=policy, guards=guards,
        chinSourceVertex=CHIN_SOURCE_VERTEX, chinExtractedVertex=chin_id,
        chinStoredPointNative=chin_anchor.tolist(), chinEvaluatedPointNative=chin.tolist(),
        chinStoredToEvaluatedDistanceNative=float(distance),
        headCrownZ=crown_z, footZ=foot_z, headHeightNative=head_height, statureNative=stature,
        innerClaviclePointsNative=[point.tolist() for point in clavicle_points],
        innerClavicleHeightZ=clavicle_z, chinToInnerClavicleVerticalNative=float(chin[2]) - clavicle_z,
        cranialBandSourceY=[7.1, 7.5], cranialBandSourceVertices=len(cranial_ids),
        cranialBandEvaluatedZ=cranial_z, cranialBandEvaluatedVertices=len(evaluated_cranial),
        cranialBandStoredWidthNative=float(np.ptp(raw[cranial_ids, 0])),
        cranialBandWidthNative=cranial_width, headOverallEarInclusiveWidthNative=float(np.ptp(head_surface['vertices'][:, 0])),
        **values, headScaleXYZNative=profile['geometry']['head']['scaleXYZNative'],
        scope='Bare actual skin, excluding hair/helmet/shoes. Clavicle is a skeleton proxy, not clinical neck length; bounds express this V4 art direction, not universal anatomy. Historical V1–V3 auto mode reports these guards without changing their earlier neck-test acceptance.')


def full_posterior_review(body_ring, neck_tree, union, graph):
    """Independent broader nape witness, including the previously missed apex.

    The bottom landmark is the immutable BODY rear rim. The upper landmark is
    the actual evaluated eye height, not any target from the fitting profile.
    Chord deviation and forward return measure a pronounced S without treating
    every posterior concavity or monotone taper as an anatomical error.
    """
    eyes = [obj for obj in bpy.data.collections['Proxy head'].objects
        if obj.name.startswith('HEAD / eyeball ')]
    assert len(eyes) == 2, 'Missing actual eye-height landmarks'
    eye_z = float(np.mean([surface(obj, graph)['vertices'][:, 2].mean() for obj in eyes]))
    rear_rim = body_ring[int(np.argmin(body_ring[:, 1]))]
    # A point slightly below the open rim avoids a float-sensitive ray hitting
    # or missing the exact last BODY triangle edge.
    lower_z = float(rear_rim[2] - .05)

    def rear_y(bvh, z):
        point, normal, index, distance = bvh.ray_cast(Vector((0., -100., z)), Vector((0., 1., 0.)))
        assert point is not None, ('Missing posterior surface', z)
        return float(point.y)

    lower_y, upper_y = rear_y(neck_tree, lower_z), rear_y(union, eye_z)
    assert eye_z > lower_z + 5., 'Unexpected nape/eye landmark order'
    zs = np.linspace(lower_z, eye_z, 401)
    values = np.asarray([rear_y(union, float(z)) for z in zs])
    chord = lower_y + (upper_y - lower_y) * (zs - lower_z) / (eye_z - lower_z)
    gap = values - chord
    forward_return = values - np.minimum.accumulate(values)
    gap_index, return_index = int(gap.argmax()), int(forward_return.argmax())
    # Independent low-base windows expose a rear protrusion just above the
    # original rim, even if the upper nape band itself looks smooth.
    base_lower, base_upper = float(rear_rim[2] - 1.), float(rear_rim[2] + 2.)
    base_zs = np.linspace(base_lower, base_upper, 121)
    base_y = np.asarray([rear_y(union, float(z)) for z in base_zs])
    base_chord = base_y[0] + (base_y[-1] - base_y[0]) * (base_zs - base_lower) / (base_upper - base_lower)
    ridge = base_chord - base_y
    ridge_index = int(ridge.argmax())
    return dict(bodyRearRimPointNative=rear_rim.tolist(), lowerBodySampleZ=lower_z,
        actualEvaluatedEyeMeanZ=eye_z, endpointRearY=[lower_y, upper_y],
        maximumChordInwardGapNative=max(0., float(gap[gap_index])), maximumChordGapZ=float(zs[gap_index]),
        maximumForwardReturnNative=max(0., float(forward_return[return_index])),
        maximumForwardReturnZ=float(zs[return_index]),
        totalVariationExcessNative=float(np.abs(np.diff(values)).sum() - abs(values[-1] - values[0])),
        maximumLowBaseOutwardRidgeNative=max(0., float(ridge[ridge_index])),
        maximumLowBaseRidgeZ=float(base_zs[ridge_index]),
        curveSamples=[dict(z=float(z), rearY=float(y), endpointChordY=float(c)) for z, y, c in zip(zs, values, chord)],
        baseSamples=[dict(z=float(z), rearY=float(y), endpointChordY=float(c)) for z, y, c in zip(base_zs, base_y, base_chord)],
        scope='Actual center-posterior surface from BODY attachment through eye height; finite art regression witness, not a prescription of straight or medically ideal anatomy.')


def source_posterior_reference(head_source, cfg, eye_z):
    """Unfitted CC0 geometry comparator for V4's larger skull.

    Only the declared affine placement is applied. No renderer fit helper,
    BODY-ring target, contour, face-protection gate or modifier is evaluated.
    The source topology/UV has already passed the independent pinned reclip.
    """
    source = np.asarray(head_source['vertices'])
    sx, sy, sz = cfg['scaleXYZNative']
    vertices = np.column_stack((source[:, 0] * sx,
        source[:, 2] * sy + cfg['frontOffset'],
        (source[:, 1] - cfg['verticalOrigin']) * sz + cfg['chinZ']))
    raw_tree = BVHTree.FromPolygons(vertices.tolist(), [list(reversed(face)) for face in head_source['faces']])
    cut_z = (head_source['neckCutY'] - cfg['verticalOrigin']) * sz + cfg['chinZ']
    lower_z = float(cut_z + .01)
    assert eye_z > lower_z + 5., 'Unexpected source posterior witness landmarks'
    zs = np.linspace(lower_z, eye_z, 401)
    values = []
    for z in zs:
        point, normal, index, distance = raw_tree.ray_cast(Vector((0., -100., float(z))), Vector((0., 1., 0.)))
        assert point is not None, ('Missing unfitted CC0 posterior surface', z)
        values.append(float(point.y))
    values = np.asarray(values)
    chord = np.linspace(values[0], values[-1], len(values))
    gap, forward_return = values - chord, values - np.minimum.accumulate(values)
    index = int(gap.argmax())
    return dict(status='MEASURED unfitted source comparator',
        sourceSha256=cfg['sourceSha256'], sourceNeckCutY=float(head_source['neckCutY']),
        lowerSourceCutZNative=float(cut_z), lowerSampleZNative=lower_z,
        upperActualEyeZNative=float(eye_z), affineScaleXYZNative=list(cfg['scaleXYZNative']),
        affineFrontOffsetNative=cfg['frontOffset'], affineVerticalOriginSource=cfg['verticalOrigin'],
        affineChinZNative=cfg['chinZ'],
        maximumChordInwardGapNative=max(0., float(gap[index])), maximumChordGapZ=float(zs[index]),
        maximumForwardReturnNative=max(0., float(forward_return.max())),
        curveSamples=[dict(z=float(z), rearY=float(y), endpointChordY=float(c)) for z, y, c in zip(zs, values, chord)],
        method='Pinned CC0 head JSON polygons, affine X/Z/Y placement only, un-subdivided sagittal BVH rays; no fitting code, target contour or anatomy assertion.')


def measure_scene(scene_path, profile, body, head_source, proportion_policy='auto'):
    bpy.ops.wm.open_mainfile(filepath=str(scene_path))
    source_receipt, body_objects = source_review(profile, body, head_source)
    head, neck = bpy.data.objects[HEAD_NAME], body_objects['Tri Neck']
    graph = bpy.context.evaluated_depsgraph_get()
    hs, ns = surface(head, graph), surface(neck, graph)
    head_tree, neck_tree, union = tree([hs]), tree([ns]), tree([hs, ns])
    stored = np.asarray([v.co[:] for v in neck.data.vertices]) / S
    upper_ids = np.flatnonzero(stored[:, 2] > stored[:, 2].max() - .1)
    body_ring, unique_index = np.unique(np.round(stored[upper_ids], 6), axis=0, return_index=True)
    upper_ids = upper_ids[unique_index]
    cy = float((body_ring[:, 1].min() + body_ring[:, 1].max()) * .5)
    angles = np.arctan2(body_ring[:, 0], body_ring[:, 1] - cy)
    order = np.argsort(angles)
    body_ring, upper_ids, angles = body_ring[order], upper_ids[order], angles[order]
    periodic_angles = np.r_[angles[-1] - math.tau, angles, angles[0] + math.tau]
    periodic_z = np.r_[body_ring[-1, 2], body_ring[:, 2], body_ring[0, 2]]

    def radial_hit(bvh, theta, z):
        outward = np.array([math.sin(theta), math.cos(theta), 0.])
        center = np.array([0., cy, z])
        point, normal, index, distance = bvh.ray_cast(Vector(center + outward * 100), Vector(-outward))
        if point is None:
            return None
        return dict(radius=float(np.dot(np.asarray(point) - center, outward)), point=list(point),
            geometricNormal=list(normal), outwardAxisDot=float(np.dot(normal, outward)))

    tangents = []
    for theta in np.linspace(-math.pi, math.pi, 72, endpoint=False):
        z = float(np.interp(theta, periodic_angles, periodic_z))
        samples = [radial_hit(neck_tree, theta, z - .175), radial_hit(neck_tree, theta, z - .075),
            radial_hit(head_tree, theta, z + .075), radial_hit(head_tree, theta, z + .175)]
        if any(row is None for row in samples):
            tangents.append(dict(theta=float(theta), joinZ=z, status='MISSING_GEOMETRY'))
            continue
        rb0, rb1, rh0, rh1 = [row['radius'] for row in samples]
        mb, mh = (rb1 - rb0) / .1, (rh1 - rh0) / .1
        tangents.append(dict(theta=float(theta), joinZ=z, status='MEASURED',
            bodyRadialSlope=mb, headRadialSlope=mh,
            longitudinalTangentDifferenceDegrees=abs(math.degrees(math.atan(mh) - math.atan(mb))),
            extrapolatedJoinRadiusDifferenceNative=abs(rb1 + mb * .075 - rh0 + mh * .075), samples=samples))
    valid = [row for row in tangents if row['status'] == 'MEASURED']
    assert valid
    proportions = proportion_review(profile, head_source, head, hs, body_objects, graph, proportion_policy)
    lower = float(np.median(body_ring[:, 2]))
    sections, waists = [], []
    directions = (('front', 0.), ('back', math.pi), ('right', math.pi / 2), ('left', -math.pi / 2),
        ('front_right', math.pi / 4), ('front_left', -math.pi / 4),
        ('rear_right', 3 * math.pi / 4), ('rear_left', -3 * math.pi / 4))
    minimum_outward_dot = 1.
    for name, theta in directions:
        # The V4 chin is only about .6 above this cut. A fixed4-unit front or
        # quarter band would therefore classify real lips/jaw contours as a
        # lower-neck cuff. Use the actual chin plane as the upper landmark,
        # without changing the limits or the historical V1–V3 sampling band.
        chin_limited = profile.get('revision', 0) >= 4 and (name == 'front' or '_' in name)
        upper = min(lower + 4., float(proportions['chinEvaluatedPointNative'][2])) if chin_limited else lower + 4.
        assert upper > lower + .1, ('Insufficient lower-neck witness interval', name, lower, upper)
        zs = np.linspace(lower, upper, 161)
        values = [radial_hit(union, theta, float(z)) for z in zs]
        assert all(row is not None for row in values), (name, 'Missing neck section')
        minimum_outward_dot = min(minimum_outward_dot, min(row['outwardAxisDot'] for row in values))
        radii = np.asarray([row['radius'] for row in values])
        index, anchor = int(radii.argmin()), min(radii[0], radii[-1])
        depth = max(0., float(anchor - radii[index]))
        band = dict(lowerZ=lower, upperZ=upper, samples=len(zs),
            scope='V4 lower neck through actual evaluated chin plane' if chin_limited else 'Historical four-native-unit base band')
        waists.append(dict(direction=name, band=band, minimumRadiusNative=float(radii[index]), minimumZ=float(zs[index]),
            endpointRadiiNative=[float(radii[0]), float(radii[-1])], inwardWaistDepthNative=depth,
            inwardWaistFraction=depth / anchor,
            # A monotone decreasing nape is not a cuff; excess variation,
            # rather than an unconditional fall in radius, measures reversal.
            totalVariationExcessNative=float(np.abs(np.diff(radii)).sum() - abs(radii[-1] - radii[0]))))
        sections.append(dict(direction=name, band=band, samples=[dict(z=float(z), **row) for z, row in zip(zs, values)]))
    attachment = attachment_review(hs, body_ring)
    full_posterior = full_posterior_review(body_ring, neck_tree, union, graph)
    metrics = dict(maximumAttachmentDistanceNative=attachment['maximumDistanceToBodyPolylineNative'],
        maximumLongitudinalTangentDifferenceDegrees=max(row['longitudinalTangentDifferenceDegrees'] for row in valid),
        maximumMedianLongitudinalTangentDifferenceDegrees=float(np.median([row['longitudinalTangentDifferenceDegrees'] for row in valid])),
        maximumFrontInwardWaistNative=next(row['inwardWaistDepthNative'] for row in waists if row['direction'] == 'front'),
        maximumFrontTotalVariationExcessNative=next(row['totalVariationExcessNative'] for row in waists if row['direction'] == 'front'),
        maximumRearQuarterTotalVariationExcessNative=max(row['totalVariationExcessNative'] for row in waists if row['direction'].startswith('rear_')),
        maximumFullPosteriorChordGapNative=full_posterior['maximumChordInwardGapNative'],
        maximumFullPosteriorForwardReturnNative=full_posterior['maximumForwardReturnNative'],
        maximumFullPosteriorVariationExcessNative=full_posterior['totalVariationExcessNative'],
        maximumLowPosteriorBaseRidgeNative=full_posterior['maximumLowBaseOutwardRidgeNative'])
    posterior_reference = None
    if profile.get('revision', 0) >= 4:
        posterior_reference = source_posterior_reference(head_source, profile['geometry']['head'],
            full_posterior['actualEvaluatedEyeMeanZ'])
        # V3's absolute eye-height chord counts V4's larger source skull as a
        # defect. Retain that raw measurement as advisory; bound only excess
        # indentation introduced beyond the independently placed CC0 source.
        metrics.pop('maximumFullPosteriorChordGapNative')
        posterior_reference['maximumActualChordExcessNative'] = max(0.,
            full_posterior['maximumChordInwardGapNative'] - posterior_reference['maximumChordInwardGapNative'])
        full_posterior['legacyAbsoluteChordAdvisory'] = dict(
            actual=full_posterior['maximumChordInwardGapNative'],
            historicalMaximum=ART_REGRESSION_LIMITS['maximumFullPosteriorChordGapNative'],
            status='INFORMATIONAL / V4 source-relative chord enforced',
            reason='The source skull itself exceeds the historical absolute chord; its unchanged natural concavity is not an owned fitting regression.')
    guards = {name: dict(actual=value, maximum=ART_REGRESSION_LIMITS[name],
        status='PASS' if value <= ART_REGRESSION_LIMITS[name] else 'FAIL') for name, value in metrics.items()}
    if posterior_reference is not None:
        value = posterior_reference['maximumActualChordExcessNative']
        limit = ART_REGRESSION_LIMITS['maximumFullPosteriorChordGapNative']
        guards['maximumSourceRelativePosteriorChordExcessNative'] = dict(actual=value,
            maximum=limit, status='PASS' if value <= limit else 'FAIL',
            scope='V4 actual chord minus independently affine-placed unfitted CC0 source chord; original0.60 tolerance unchanged')
    guards['allLongitudinalWitnessesPresent'] = dict(status='PASS' if len(valid) == 72 else 'FAIL', actual=len(valid), expected=72)
    guards['outwardSectionWinding'] = dict(status='PASS' if minimum_outward_dot >= -1e-5 else 'FAIL', minimumAxisDot=minimum_outward_dot)
    if proportions['enforced']:
        guards.update({'proportion_' + name: row for name, row in proportions['guards'].items()})
    result = dict(status='PASS bounded neck geometry' if all(row['status'] == 'PASS' for row in guards.values()) else 'FAIL bounded neck geometry',
        scene=str(scene_path), sceneSha256=sha256(scene_path), sourceReadback=source_receipt,
        sceneProfileSha256=bpy.context.scene.get('armorStudyProfileSha256'),
        artRegressionLimits=ART_REGRESSION_LIMITS, guards=guards, attachmentBoundary=attachment,
        headGeometry=dict(evaluatedVertices=len(hs['vertices']), evaluatedTriangles=len(hs['faces']),
            minimumDoubleTriangleAreaNative=hs['minimumDoubleTriangleAreaNative']),
        geometricLongitudinalJoin=dict(samples=tangents, missing=72 - len(valid)),
        neckWaistWitnesses=waists, sectionCurves=sections, fullPosteriorNape=full_posterior,
        figureProportions=proportions, unfittedSourcePosteriorReference=posterior_reference)
    state = dict(head=head, neck=neck, bodyObjects=body_objects, headSurface=hs,
        bodyRing=body_ring, upperBodyIndices=upper_ids,
        attachmentMaximum=attachment['maximumDistanceToBodyPolylineNative'])
    return result, state


def pose_diagnostics(state, body, preview_dir=None):
    """Apply existing authoring Head owner in memory, never save the scene."""
    rig = bpy.data.objects['Robert reference rig — authoring only']
    assert np.max(abs(np.asarray(rig.matrix_world) - np.eye(4))) < 1e-8
    proxies = list(bpy.data.collections['Proxy head'].objects)
    original_basis = {bone.name: bone.matrix_basis.copy() for bone in rig.pose.bones}
    original_proxy = {obj.name: obj.matrix_world.copy() for obj in proxies}
    head_rest = rig.pose.bones['Bip01 Head'].matrix.copy()
    original_owner = owner.RIG, owner.BODY
    owner.RIG, owner.BODY = rig, body
    base_neck_ids = np.flatnonzero(state['headSurface']['vertices'][:, 2] <= np.median(state['bodyRing'][:, 2]) + 2.)
    rows = []
    scene, camera = bpy.context.scene, bpy.context.scene.camera
    render_snapshot = (scene.render.filepath, scene.render.resolution_x, scene.render.resolution_y,
        scene.render.resolution_percentage, camera.matrix_world.copy(), camera.data.type, camera.data.ortho_scale)

    def restore():
        for name, matrix in original_basis.items():
            rig.pose.bones[name].matrix_basis = matrix
        for obj in proxies:
            obj.matrix_world = original_proxy[obj.name]
        bpy.context.view_layer.update()

    try:
        for name, axis, degrees in POSE_RECIPES:
            restore()
            owner.rotate_reference_bone('Bip01 Head', axis, degrees)
            # Identical follower relation to render_form_study, using the
            # actual current bone matrix and every owned head/eye/brow object.
            delta = rig.pose.bones['Bip01 Head'].matrix @ head_rest.inverted()
            for obj in proxies:
                obj.matrix_world = delta @ original_proxy[obj.name]
            bpy.context.view_layer.update()
            graph = bpy.context.evaluated_depsgraph_get()
            hs, ns = surface(state['head'], graph), surface(state['neck'], graph)
            posed_ring = ns['vertices'][state['upperBodyIndices']]
            attachment = attachment_review(hs, posed_ring)
            drift = abs(attachment['maximumDistanceToBodyPolylineNative'] - state['attachmentMaximum'])
            collar_objects = [obj for obj in bpy.data.collections['Armor'].objects
                if obj.type in ('MESH', 'CURVE') and obj.name.startswith('Cuirass / collar')]
            collar = tree([surface(obj, graph) for obj in collar_objects]) if collar_objects else None
            distances = []
            if collar is not None:
                for point in hs['vertices'][base_neck_ids]:
                    nearest = collar.find_nearest(Vector(point))
                    if nearest[0] is not None:
                        distances.append(float(nearest[3]))
            images = []
            if preview_dir:
                preview_dir.mkdir(parents=True, exist_ok=True)
                for view, eye in (('front', (0, 220, 131)), ('profile', (220, 3, 131))):
                    camera.data.type, camera.data.ortho_scale = 'ORTHO', 44 * S
                    camera.location = Vector(eye) * S
                    camera.rotation_euler = (Vector((0, 3, 131)) * S - camera.location).to_track_quat('-Z', 'Y').to_euler()
                    scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = 900, 1000, 100
                    path = preview_dir / f'{name}_{view}.png'
                    scene.render.filepath = str(path)
                    bpy.ops.render.render(write_still=True)
                    images.append(str(path))
            rows.append(dict(pose=name, actualHeadBoneWorldAxis=axis, degrees=degrees,
                status='PASS bounded seam motion' if drift <= ART_REGRESSION_LIMITS['maximumPoseAttachmentDistanceDriftNative'] else 'FAIL bounded seam motion',
                actualBoneMatrix=[list(row) for row in rig.pose.bones['Bip01 Head'].matrix],
                attachment=attachment, maximumAttachmentDistanceDriftNative=drift,
                minimumSampledUnsignedDistanceToCollarNative=min(distances) if distances else None,
                collarDiagnosticStatus=('NEAR CONTACT / inspect actual posed views'
                    if distances and min(distances) < ART_REGRESSION_LIMITS['collarNearContactWarningNative']
                    else 'MEASURED UNSIGNED ONLY / collision acceptance UNTESTED'),
                collarObjects=[obj.name for obj in collar_objects], collarSampledHeadVertices=len(distances),
                collarScope='Unsigned nearest-surface samples, not an intersection solver or complete collision PASS.', images=images))
    finally:
        restore()
        owner.RIG, owner.BODY = original_owner
        scene.render.filepath, scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage, matrix, kind, scale = render_snapshot
        camera.matrix_world, camera.data.type, camera.data.ortho_scale = matrix, kind, scale
    return dict(status='PASS bounded authoring attachment motion; collar not certified' if all(row['status'].startswith('PASS') for row in rows) else 'FAIL bounded authoring attachment motion',
        collarDiagnosticStatus=('NEAR CONTACT / posed visual inspection required'
            if any(row['collarDiagnosticStatus'].startswith('NEAR CONTACT') for row in rows)
            else 'MEASURED UNSIGNED ONLY / collision acceptance UNTESTED'),
        method='Existing rotate_reference_bone Head rotations and render_form_study Head-delta follower relation, with actual source-weighted BODY and bone-bound armor evaluated in memory.',
        cases=rows, savedInputSceneModified=False,
        limits=['These four static authoring poses are not OpenMW KF, native face/neck export or all-motion acceptance.',
            'Collar distances are unsigned node probes; no complete collision or swept-motion claim.'])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--scene', type=Path, required=True)
    parser.add_argument('--profile', type=Path, required=True)
    parser.add_argument('--baseline', type=Path, help='Optional known-bad scene: its geometric guards must fail as a negative control')
    parser.add_argument('--baseline-profile', type=Path,
        help='Historical baseline profile/source, required when its planar head cut differs from the current one')
    parser.add_argument('--proportion-policy', choices=('auto', 'report-only', 'head-v4'), default='auto',
        help='Auto enforces declared figure bounds for revision4+; head-v4 also enforces them on historical negative controls')
    parser.add_argument('--output', type=Path)
    parser.add_argument('--require-profile-match', action='store_true', help='Require the current scene to carry this exact final profile hash')
    parser.add_argument('--pose-diagnostics', action='store_true')
    parser.add_argument('--pose-output', type=Path)
    parser.add_argument('--pose-preview-dir', type=Path, help='Optional actual PNGs; changes only in-memory camera and pose')
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    scene_path, profile_path = args.scene.resolve(), args.profile.resolve()
    assert not args.baseline_profile or args.baseline, '--baseline-profile requires --baseline'
    inputs = input_bundle(profile_path)
    profile, body, head_source = inputs['profile'], inputs['body'], inputs['head']
    baseline_inputs = input_bundle(args.baseline_profile.resolve()) if args.baseline_profile else inputs
    paths = [scene_path, *inputs['paths'], Path(__file__).resolve(),
        Path(owner.__file__).resolve(), Path(evaluated_surface.__code__.co_filename).resolve(),
        Path(sys.modules[neck_boundary.__module__].__file__).resolve()]
    if args.baseline:
        paths.extend([args.baseline.resolve(), *baseline_inputs['paths']])
    before = {str(path): sha256(path) for path in paths}
    reference = derivative_reference(inputs)
    current, state = measure_scene(scene_path, profile, body, head_source, args.proportion_policy)
    current['sourceAssetReview'] = inputs['sourceReceipt']
    current['bodyInputReview'] = inputs['bodyReceipt']
    current['neckDerivativeSceneReview'] = derivative_scene_review(inputs, reference)
    current['profileMatchesScene'] = current['sceneProfileSha256'] == sha256(profile_path)
    if args.require_profile_match:
        assert current['profileMatchesScene'], 'Final profile does not match the saved scene'
    pose_receipt = None
    if args.pose_diagnostics:
        pose_receipt = pose_diagnostics(state, body, args.pose_preview_dir.resolve() if args.pose_preview_dir else None)
        pose_path = args.pose_output.resolve() if args.pose_output else scene_path.parent / 'neck_pose_diagnostic.json'
        json_write(pose_path, pose_receipt)
    baseline = None
    if args.baseline:
        baseline, _ = measure_scene(args.baseline.resolve(), baseline_inputs['profile'],
            baseline_inputs['body'], baseline_inputs['head'], args.proportion_policy)
        baseline['sourceAssetReview'] = baseline_inputs['sourceReceipt']
        baseline['bodyInputReview'] = baseline_inputs['bodyReceipt']
    unchanged = before == {str(path): sha256(path) for path in paths}
    assert unchanged, 'An input changed during the read-only neck review'
    passed = current['status'].startswith('PASS') and (baseline is None or baseline['status'].startswith('FAIL'))
    if pose_receipt:
        passed &= pose_receipt['status'].startswith('PASS')
    result = dict(status='PASS bounded neck regression' if passed else 'FAIL bounded neck regression',
        current=current, negativeControl=baseline,
        negativeControlRejected=baseline['status'].startswith('FAIL') if baseline else None,
        poseDiagnosticStatus=pose_receipt['status'] if pose_receipt else 'UNTESTED / not requested',
        collarDiagnosticStatus=pose_receipt['collarDiagnosticStatus'] if pose_receipt else 'UNTESTED / not requested',
        blenderVersion=bpy.app.version_string,
        inputSha256=before, inputFilesUnchanged=unchanged,
        scope='Declared art regression witnesses for the observed neck pinch/cuff, V4 whole-figure proportion direction and finite authoring poses; not anatomical truth or exact C1/native animation acceptance.',
        limits=['Finite radial sections do not certify every triangle intersection or a watertight weld.',
            'The unchanged BODY is coarse; tangent comparisons are finite longitudinal samples, not symbolic C1 continuity.',
            'Correcting rigid head placement changes the posterior endpoint direction; monotone radius changes are not treated as cuffs.',
            'V4 front/quarter base bands stop at the actual chin plane so that lips/jaw above it are not counted as neck cuffs; historical profiles retain their original four-unit bands.',
            'V4 posterior chord gates fitting excess beyond an independently affine-placed unfitted CC0 source; its raw absolute chord is advisory. V1–V3 keep their original absolute guard.',
            'Figure bounds express this asset direction; the clavicle skeleton proxy is not a clinical neck-length measurement.',
            'Native exports/KF, equipment collisions through all poses and final artistic acceptance remain UNTESTED.'])
    output = args.output.resolve() if args.output else scene_path.parent / 'neck_geometric_audit.json'
    json_write(output, result)
    print(json.dumps(dict(status=result['status'], output=str(output), guards=current['guards'],
        negativeControlRejected=result['negativeControlRejected'], poseStatus=result['poseDiagnosticStatus']), indent=2))
    raise SystemExit(0 if passed else 1)


if __name__ == '__main__':
    main()
