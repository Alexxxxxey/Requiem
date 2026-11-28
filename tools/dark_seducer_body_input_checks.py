"""Shared read-only provenance/delta checks for the approved Seducer body inputs.

The original6158 body remains pinned. The sole additional authorization is the
explicit V5 neck-only Z compression below. This verifies actual JSON deltas and
discrete geometric witnesses; it never evaluates or copies the shaping field.
"""
from collections import defaultdict
import hashlib
import itertools
import json
import math
from pathlib import Path
import statistics


ROOT = Path(__file__).resolve().parents[1]
FROZEN_BODY = ROOT / 'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/body.json'
FROZEN_BODY_SHA256 = '6158c3f53d06573b553e9cd43ef436eb8d1bc2f7c540f6c0cde895129dc61811'
V4_PROFILE = ROOT / 'tools/body_assets/dark_seducer_frame_fit_v4.json'
V4_PROFILE_SHA256 = '25e9ecc3ef327e744254c0a9af4e5cdbd509d8195153aa9ef3eaaa2c2a3d5682'
V4_T_SCENE = ROOT / 'docs/assets/dark_seducer/frame_fit_v4/armor_t_pose.blend'
APPROVED_PARTS = ('Tri Neck', 'Tri Chest 0')
APPROVED_ROI = dict(z=[115., 122.67], maxAbsX=5.5, y=[-3.94, 6.07])
MAXIMUM_DOWNWARD_NATIVE = 1.5
HEAD_TRANSLATION_NATIVE = [0., 0., -1.5]
EPS = 1e-8


def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def resolved(path):
    value = Path(path)
    return value.resolve() if value.is_absolute() else (ROOT / value).resolve()


def length(vector):
    return math.sqrt(sum(value * value for value in vector))


def subtract(a, b):
    return tuple(x - y for x, y in zip(a, b))


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def inside_roi(point):
    x, y, z = point
    return (APPROVED_ROI['z'][0] <= z <= APPROVED_ROI['z'][1]
        and abs(x) <= APPROVED_ROI['maxAbsX'] and APPROVED_ROI['y'][0] <= y <= APPROVED_ROI['y'][1])


def seam_review(points, after, changed):
    """All baseline coincident/near-coincident BODY points, across mesh parts.

    Source segmented closures are retained; this does not assert a watertight
    body. Only an existing geometric seam may be compared, never invented.
    """
    tolerance = 1e-5
    buckets = defaultdict(list)
    pairs = []
    offsets = list(itertools.product((-1, 0, 1), repeat=3))
    for index, point in enumerate(points):
        key = tuple(math.floor(value / tolerance) for value in point)
        for offset in offsets:
            for other in buckets.get(tuple(a + b for a, b in zip(key, offset)), ()):
                if not (index in changed or other in changed):
                    continue
                gap = length(subtract(point, points[other]))
                if gap <= tolerance:
                    pairs.append((other, index, gap))
        buckets[key].append(index)
    assert pairs, 'No existing shared neck seam witnesses were found'
    maximum_increase = maximum_exact_delta = 0.
    exact = 0
    for a, b, before_gap in pairs:
        after_gap = length(subtract(after[a], after[b]))
        maximum_increase = max(maximum_increase, after_gap - before_gap)
        assert after_gap <= before_gap + 1e-7, ('Existing BODY seam opened', a, b, before_gap, after_gap)
        if before_gap == 0.:
            exact += 1
            error = length(subtract(subtract(after[a], points[a]), subtract(after[b], points[b])))
            maximum_exact_delta = max(maximum_exact_delta, error)
            assert error <= EPS, ('Exact BODY duplicate received a different displacement', a, b, error)
    return dict(existingSeamPairs=len(pairs), exactlyCoincidentPairs=exact,
        maximumNearSeamGapIncreaseNative=maximum_increase,
        maximumExactWeldDisplacementDifferenceNative=maximum_exact_delta,
        scope='Preservation of actual baseline coincident/near-coincident segmented BODY points, not a new weld or watertightness claim')


def review_body_input(profile, body_path, body=None):
    """Return a serializable receipt; fail closed on undeclared body changes."""
    body_path = Path(body_path).resolve()
    body_sha = digest(body_path)
    assert body_sha == profile['bodyJsonSha256'], 'BODY input does not match the current profile pin'
    assert digest(FROZEN_BODY) == FROZEN_BODY_SHA256, 'The original6158 BODY was changed'
    if body_sha == FROZEN_BODY_SHA256:
        assert not profile.get('bodyDerivative'), 'A frozen input must not claim a nonzero derivative'
        return dict(status='PASS original frozen BODY input', kind='frozen6158',
            bodyJsonSha256=body_sha, baselineBodyJsonSha256=FROZEN_BODY_SHA256,
            protectedInputPaths=[str(FROZEN_BODY)])
    declaration = profile.get('bodyDerivative')
    assert declaration and declaration['kind'] == 'neck-shortening-v1', 'Unknown BODY derivative authorization'
    assert resolved(declaration['baseBodyJson']) == FROZEN_BODY.resolve()
    assert declaration['baseBodyJsonSha256'] == FROZEN_BODY_SHA256
    assert set(declaration['approvedParts']) == set(APPROVED_PARTS)
    assert declaration['roi'] == APPROVED_ROI, 'The declared ROI must not broaden the approved neck exception'
    assert declaration['maximumDownwardNative'] == MAXIMUM_DOWNWARD_NATIVE
    assert declaration['headTranslationNative'] == HEAD_TRANSLATION_NATIVE
    reference_scene = resolved(declaration['referenceScene'])
    reference_profile = resolved(declaration['referenceProfile'])
    assert reference_scene == V4_T_SCENE.resolve() and reference_profile == V4_PROFILE.resolve()
    assert digest(reference_scene) == declaration['referenceSceneSha256']
    assert digest(reference_profile) == declaration['referenceProfileSha256'] == V4_PROFILE_SHA256
    reference = json.loads(FROZEN_BODY.read_text())
    body = body if body is not None else json.loads(body_path.read_text())
    assert body['bones'] == reference['bones'], 'Bone hierarchy/rest transforms changed'
    for key, value in reference.items():
        if key not in ('meshes', 'bodyAsset'):
            assert body[key] == value, ('BODY source metadata changed', key)
    assert [row['name'] for row in body['meshes']] == [row['name'] for row in reference['meshes']]
    all_before, all_after, global_changed = [], [], set()
    counts, normal_counts = {}, {}
    max_downward = maximum_normal_angle = 0.
    minimum_orientation_cosine = minimum_area_ratio = 1.
    affected_triangles = vertical_edges = 0
    minimum_vertical_edge_ratio = 1.
    levels = defaultdict(list)
    for old, new in zip(reference['meshes'], body['meshes']):
        name = old['name']
        assert set(old) == set(new), (name, 'Mesh fields changed')
        for key in old:
            if key not in ('vertices', 'normals'):
                assert new[key] == old[key], (name, 'Protected mesh data changed', key)
        before, after = old['vertices'], new['vertices']
        assert len(before) == len(after) == len(old['normals']) == len(new['normals'])
        assert all(math.isfinite(value) for point in after for value in point)
        moved = set()
        offset = len(all_before)
        for index, (a, b) in enumerate(zip(before, after)):
            if a != b:
                assert name in APPROVED_PARTS and inside_roi(a), (name, index, 'Position change outside approved neck ROI', a)
                assert b[:2] == a[:2], (name, index, 'Neck exception does not permit X/Y changes')
                down = a[2] - b[2]
                assert -EPS <= down <= MAXIMUM_DOWNWARD_NATIVE + EPS, (name, index, 'Invalid axial displacement', down)
                max_downward = max(max_downward, down)
                moved.add(index)
                global_changed.add(offset + index)
            if name in APPROVED_PARTS:
                levels[a[2]].append(b[2])
        counts[name] = len(moved)
        support = set(moved)
        edges = set()
        for face in old['faces']:
            if moved.intersection(face):
                support.update(face)
                for j in range(1, len(face) - 1):
                    ids = (face[0], face[j], face[j + 1])
                    n0 = cross(subtract(before[ids[1]], before[ids[0]]), subtract(before[ids[2]], before[ids[0]]))
                    n1 = cross(subtract(after[ids[1]], after[ids[0]]), subtract(after[ids[2]], after[ids[0]]))
                    a0, a1 = length(n0), length(n1)
                    if a0 <= 1e-10:
                        assert a1 <= 1e-8, (name, ids, 'A retained degenerate source cap changed')
                        continue
                    assert a1 > 1e-10, (name, ids, 'Introduced collapsed triangle')
                    cosine = sum(a * b for a, b in zip(n0, n1)) / (a0 * a1)
                    assert cosine > 0., (name, ids, 'Introduced triangle inversion', cosine)
                    minimum_orientation_cosine = min(minimum_orientation_cosine, cosine)
                    minimum_area_ratio = min(minimum_area_ratio, a1 / a0)
                    affected_triangles += 1
                edges.update(tuple(sorted((a, b))) for a, b in zip(face, face[1:] + face[:1]))
        normal_count = 0
        for index, (a, b) in enumerate(zip(old['normals'], new['normals'])):
            if a == b:
                continue
            assert name in APPROVED_PARTS and (inside_roi(before[index]) or index in support), (name, index, 'Normal change outside bounded support')
            assert all(math.isfinite(value) for value in b) and abs(length(b) - 1.) < 1e-4
            angle = math.degrees(math.acos(max(-1., min(1., sum(x * y for x, y in zip(a, b)) / (length(a) * length(b))))))
            maximum_normal_angle = max(maximum_normal_angle, angle)
            normal_count += 1
        normal_counts[name] = normal_count
        for a, b in edges:
            original = subtract(before[b], before[a])
            if abs(original[2]) < .05 or math.hypot(*original[:2]) > 2 * abs(original[2]):
                continue
            ratio = (after[b][2] - after[a][2]) / original[2]
            assert ratio > 0., (name, a, b, 'Vertical edge order reversed', ratio)
            minimum_vertical_edge_ratio = min(minimum_vertical_edge_ratio, ratio)
            vertical_edges += 1
        all_before.extend(before)
        all_after.extend(after)
    assert {name for name, count in counts.items() if count} == set(APPROVED_PARTS)
    assert abs(max_downward - MAXIMUM_DOWNWARD_NATIVE) <= EPS
    ordered = []
    for original_z, values in sorted(levels.items()):
        assert max(values) - min(values) <= EPS, ('The approved common Z compression varies with X/Y or mesh part', original_z)
        ordered.append((original_z, statistics.mean(values)))
    minimum_axial_ratio = 1.
    maximum_axial_expansion = 0.
    for (z0, p0), (z1, p1) in zip(ordered, ordered[1:]):
        assert p1 > p0, ('Actual neck compression is not monotonic', z0, z1, p0, p1)
        assert (p1 - z1) <= (p0 - z0) + EPS, 'The axial compression magnitude decreases toward the head'
        if z1 - z0 > 1e-4:
            ratio = (p1 - p0) / (z1 - z0)
            minimum_axial_ratio = min(minimum_axial_ratio, ratio)
            maximum_axial_expansion = max(maximum_axial_expansion, ratio - 1.)
    old_neck = next(row for row in reference['meshes'] if row['name'] == 'Tri Neck')['vertices']
    new_neck = next(row for row in body['meshes'] if row['name'] == 'Tri Neck')['vertices']
    top = max(point[2] for point in old_neck)
    rim = [i for i, point in enumerate(old_neck) if point[2] > top - .1]
    rim_error = max(abs(new_neck[i][2] - old_neck[i][2] - HEAD_TRANSLATION_NATIVE[2]) for i in rim)
    assert rim_error <= EPS, 'The BODY attachment does not share the rigid head translation'
    seams = seam_review(all_before, all_after, global_changed)
    return dict(status='PASS approved neck-only BODY derivative', kind=declaration['kind'],
        bodyJsonSha256=body_sha, baselineBodyJsonSha256=FROZEN_BODY_SHA256,
        approvedParts=list(APPROVED_PARTS), approvedROI=APPROVED_ROI,
        changedVerticesByPart=counts, changedNormalsByPart=normal_counts,
        maximumDownwardNative=max_downward, maximumNormalChangeDegrees=maximum_normal_angle,
        unchangedTopologyUVFullWeightsBonesBindsSourceVerticesAndOtherMeshFields=True,
        axialCompression=dict(distinctBaselineZLevels=len(ordered), minimumObservedAxialRatio=minimum_axial_ratio,
            maximumObservedAxialExpansion=maximum_axial_expansion,
            method='Actual shared Z→Z-prime data, equal-source-Z consistency, strictly ordered levels and nonincreasing translation; no shaping-function evaluation'),
        meshGeometry=dict(affectedTriangles=affected_triangles, minimumTriangleOrientationCosine=minimum_orientation_cosine,
            minimumTriangleAreaRatio=minimum_area_ratio, verticalEdges=vertical_edges, minimumVerticalEdgeZRatio=minimum_vertical_edge_ratio),
        attachment=dict(sourceRimVertices=len(rim), maximumRigidTranslationErrorNative=rim_error), existingSeams=seams,
        headTranslationNative=HEAD_TRANSLATION_NATIVE, referenceScene=str(reference_scene),
        referenceSceneSha256=declaration['referenceSceneSha256'], referenceProfile=str(reference_profile),
        referenceProfileSha256=V4_PROFILE_SHA256,
        protectedInputPaths=[str(FROZEN_BODY), str(reference_scene), str(reference_profile)],
        scope='Pinned6158 delta, bounded actual discrete compression/face-orientation/seam witnesses; not all-volume injectivity, all-motion collision, native or artistic acceptance')


def authoring_rig_snapshot(rig):
    """Stored authoring rest rig, including roll through full rest matrices."""
    return dict(matrixWorld=[list(row) for row in rig.matrix_world], bones={bone.name: dict(
        parent=bone.parent.name if bone.parent else None,
        matrixLocal=[list(row) for row in bone.matrix_local], head=list(bone.head_local), tail=list(bone.tail_local),
        flags={name: getattr(bone, name) for name in ('use_connect', 'use_deform', 'use_inherit_rotation',
            'use_local_location', 'inherit_scale')}) for bone in rig.data.bones})


def compare_authoring_rig(rig, baseline):
    current = authoring_rig_snapshot(rig)
    assert current == baseline, 'The actual authoring rest rig changed from V4'
    return dict(status='PASS exact V4 authoring rest rig', bones=len(current['bones']),
        fullRestMatricesHeadsTailsParentsFlagsAndWorldTransformEqual=True)
