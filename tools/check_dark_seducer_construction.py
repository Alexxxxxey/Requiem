#!/usr/bin/env python3
"""Focused read-only footwear construction / rigid-Hip authoring review.

Run with Blender:
  blender --background --python tools/check_dark_seducer_construction.py --       --study-dir docs/assets/dark_seducer/frame_fit_v6       --profile tools/body_assets/dark_seducer_frame_fit_v6.json

Reports exact noncoplanar triangle crossings, finite directional coverage and
actual stored-pose edge lengths. This does not certify complete collision,
native animation or artistic acceptance. Only the report file is written.
"""
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import re
import sys
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree
sys.path.insert(0, str(Path(__file__).resolve().parent))
from armor_mesh_contacts import pack, intersections as contact_intersections
import check_dark_seducer_fit as fit
import check_dark_seducer_neck as neck
from dark_seducer_plate_chart import get_plate_grid_shape
ROOT = Path(__file__).resolve().parents[1]
SETTINGS = {}
FIT_SETTINGS = {}
EPS = 0.0
BODY_RAY_PAD = 0.0
SOLE_RAY_TOP = 0.0

def closed(rows):
    v = np.concatenate([x['vertices'] for x in rows])
    f = np.concatenate([x['faces'] + sum((len(q['vertices']) for q in rows[:i])) for i, x in enumerate(rows)])
    spacing = SETTINGS['topologyWeldToleranceNative']
    unique, inv = np.unique(np.rint(v / spacing), axis=0, return_inverse=True)
    ff = inv[f]
    ff = ff[np.all(np.diff(np.sort(ff, axis=1), axis=1) != 0, axis=1)]
    c = Counter((tuple(sorted((int(a), int(b)))) for face in ff for a, b in ((face[0], face[1]), (face[1], face[2]), (face[2], face[0]))))
    return dict(status='PASS' if all((n == 2 for n in c.values())) else 'FAIL', objects=[x['name'] for x in rows], roundedWeldKeySpacingNative=spacing, boundaryEdges=sum((n == 1 for n in c.values())), nonManifoldEdges=sum((n > 2 for n in c.values())), maximumEdgeIncidence=max(c.values()), scope='Actual evaluated component union after configured coordinate welding; every retained edge must have incidence two. Deliberately omitted surfaces are outside this closure witness.')

def interval(ray, x, y):
    first = ray.hit(np.array([x, y, SOLE_RAY_TOP]), np.array([0.0, 0.0, -1.0]))
    if first is None:
        return None
    top = first['point'][2]
    nxt = ray.hit(np.array([x, y, top - FIT_SETTINGS['rayEpsilonNative']]), np.array([0.0, 0.0, -1.0]))
    return None if nxt is None else [float(nxt['point'][2]), float(top)]

def intersections(pa, pb):
    return contact_intersections(pa, pb, EPS)

def visibility(body_rays, point):
    p = np.array(point)
    for axis in range(3):
        for sign in (-1, 1):
            d = np.zeros(3)
            d[axis] = sign
            hit = body_rays.hit(p + d * BODY_RAY_PAD, -d)
            if hit and abs(hit['distance'] - BODY_RAY_PAD) < FIT_SETTINGS['visibilityDepthToleranceNative']:
                return True
    return False

def summarize(items):
    groups = {}
    for r in items:
        key = r['bObject']
        q = groups.setdefault(key, dict(crossingTrianglePairs=0, maximumSegmentNative=0.0, counterpartObjects={}, examples=[]))
        q['crossingTrianglePairs'] += 1
        q['counterpartObjects'][r['aObject']] = q['counterpartObjects'].get(r['aObject'], 0) + 1
        q['maximumSegmentNative'] = max(q['maximumSegmentNative'], r['segmentLengthNative'])
        if len(q['examples']) < FIT_SETTINGS['maxExamples']:
            q['examples'].append({k: v for k, v in r.items() if k not in ('aIndex', 'bIndex')})
    return dict(crossingTrianglePairs=len(items), groups=groups)

def radial_occlusion(hip, rays, side):
    """Finite directional depth witness, not a signed solid-interior distance."""
    direction = np.array([float(side), 0.0, 0.0]) if side else np.array([0.0, 1.0, 0.0])
    points = np.concatenate((hip['vertices'], hip['triangles'].mean(1)))
    depths = []
    examples = []
    for point in points:
        hit = rays.hit(point + direction * BODY_RAY_PAD, -direction)
        depth = None if hit is None else BODY_RAY_PAD - hit['distance']
        if depth is not None and depth > FIT_SETTINGS['visibilityDepthToleranceNative']:
            depths.append(depth)
            if len(examples) < FIT_SETTINGS['maxExamples']:
                examples.append(dict(pointNative=point.tolist(), depthNative=float(depth), occluder=hit))
    return dict(direction=direction.tolist(), sampledNodesAndCentroids=len(points), occludedSamples=len(depths), maximumRadialOcclusionNative=float(max(depths)) if depths else 0.0, examples=examples, scope='Orthographic radial depth behind the first actual source surface; supplementary witness only, not Euclidean penetration or a watertight-body inside test.')

def heel_counter_wall(upper):
    """Measure the evaluated low rear wall, independently of its generator.

    On a piecewise-linear surface, a coordinate extremum in a horizontal
    band occurs at an original vertex or an edge/plane intersection. Include
    both instead of sampling a prescribed authored ring or radial formula.
    This catches the observed outward lower-heel shelf, not general anatomy.
    """
    keys = ('heelCounterWallProbeZ', 'heelCounterWallToleranceNative')
    if not any(key in SETTINGS for key in keys):
        return None
    assert all(key in SETTINGS for key in keys), 'Incomplete optional heel-wall settings'
    lower, upper_z = (float(value) for value in SETTINGS[keys[0]])
    tolerance = float(SETTINGS[keys[1]])
    assert np.isfinite([lower, upper_z, tolerance]).all() and lower < upper_z and tolerance > 0
    vertices, triangles = upper['vertices'], upper['triangles']
    assert np.isfinite(vertices).all(), 'Nonfinite actual heel wall'
    numerical = SETTINGS['topologyWeldToleranceNative']
    minimum_z, maximum_z = float(vertices[:, 2].min()), float(vertices[:, 2].max())
    assert minimum_z - numerical <= lower < upper_z <= maximum_z + numerical, \
        ('Heel-wall planes outside the actual upper', lower, upper_z, minimum_z, maximum_z)
    # A float32 neutral bone evaluation can move an end ring by <1e-6 native.
    # Snap only an outside plane within the existing numerical weld tolerance;
    # keep the requested and effective planes in the receipt.
    effective_lower = max(lower, minimum_z)
    effective_upper = min(upper_z, maximum_z)

    def plane_points(z):
        parts = [vertices[abs(vertices[:, 2] - z) <= 1e-10]]
        for i, j in ((0, 1), (1, 2), (2, 0)):
            a, b = triangles[:, i], triangles[:, j]
            delta = b[:, 2] - a[:, 2]
            mask = (abs(delta) > 1e-12) & ((a[:, 2] - z) * (b[:, 2] - z) <= 0)
            t = (z - a[mask, 2]) / delta[mask]
            parts.append(a[mask] + (b[mask] - a[mask]) * t[:, None])
        points = np.concatenate(parts)
        assert len(points), ('Missing actual heel-wall section', z)
        return points

    base = plane_points(effective_lower)
    high = plane_points(effective_upper)
    inside = vertices[(vertices[:, 2] >= effective_lower)
                      & (vertices[:, 2] <= effective_upper)]
    band = np.concatenate((inside, base, high))
    base_point = base[np.argmin(base[:, 1])]
    rear_point = band[np.argmin(band[:, 1])]
    excess = max(0., float(base_point[1] - rear_point[1]))
    return dict(status='PASS' if excess <= tolerance else 'FAIL',
                object=upper['name'], requestedProbeZ=[lower, upper_z],
                effectiveProbeZ=[effective_lower, effective_upper],
                basePlaneSnapNative=effective_lower - lower,
                toleranceNative=tolerance, maximumOutwardShelfNative=excess,
                baseRearmostPointNative=base_point.tolist(),
                bandRearmostPointNative=rear_point.tolist(),
                originalVerticesInBand=len(inside), baseSectionPoints=len(base),
                upperSectionPoints=len(high),
                scope='Actual neutral main-upper rear -Y extremum in the declared low band; '
                      'no overlay, ray-padding, radial-generator or anatomical assumption. '
                      'This rejects the observed low outward heel shelf, not every possible crease.')


def shoe_construction(armor, side):
    global SOLE_RAY_TOP
    sole = next((r for r in armor if r['name'] == f'Boot / leather sole {side}'))
    heel = next((r for r in armor if r['name'] == f'Boot / low leather heel {side}'))
    shoe = [r for r in armor if r['name'] == f'Boot / plain leather foot {side}' or r['name'].startswith(f'Boot / rounded last end {side} ')]
    assert len(shoe) >= 3, 'Missing actual shoe upper/end caps'
    rays = fit.SurfaceRays([sole])
    SOLE_RAY_TOP = float(sole['vertices'][:, 2].max()) + FIT_SETTINGS['rayPadNative']
    missing = []
    raw_missing = 0
    center = heel['vertices'][:, :2].mean(0)
    points = np.concatenate((heel['vertices'], heel['triangles'].mean(1)))
    for i, point in enumerate(points):
        origin = np.array([point[0], point[1], SOLE_RAY_TOP])
        if rays.hit(origin, np.array([0.0, 0.0, -1.0])) is not None:
            continue
        raw_missing += 1
        d = center - point[:2]
        length = float(np.linalg.norm(d))
        if length:
            origin[:2] += d / length * min(length, SETTINGS['projectedFootprintToleranceNative'])
        if rays.hit(origin, np.array([0.0, 0.0, -1.0])) is None:
            missing.append(dict(sample=i, point=point.tolist()))
    top = float(heel['vertices'][:, 2].max())
    top_points = heel['vertices'][abs(heel['vertices'][:, 2] - top) < EPS]
    overlaps = []
    bad = []
    for point in top_points:
        iv = interval(rays, point[0], point[1])
        if iv is None or not iv[0] < point[2] < iv[1]:
            bad.append(dict(point=point.tolist(), soleIntervalZ=iv))
        else:
            overlaps.append(float(point[2] - iv[0]))
    lower = []
    lower_bad = []
    for row in shoe:
        centers = row['triangles'].mean(1)
        mask = (row['normals'][:, 2] < -0.2) & (centers[:, 2] < float(sole['vertices'][:, 2].max()) + EPS)
        for point in centers[mask]:
            iv = interval(rays, point[0], point[1])
            if iv is None or point[2] >= iv[1]:
                lower_bad.append(dict(point=point.tolist(), soleIntervalZ=iv))
            else:
                lower.append(float(iv[1] - point[2]))
    closure = dict(shoeUpper=closed(shoe), sole=closed([sole]), heel=closed([heel]))
    wall = heel_counter_wall(next(row for row in shoe
                                 if row['name'] == f'Boot / plain leather foot {side}'))
    nonempty = len(top_points) > 0 and len(lower) + len(lower_bad) > 0
    passed = nonempty and (not (missing or bad or lower_bad)) and all((r['status'] == 'PASS' for r in closure.values())) and (wall is None or wall['status'] == 'PASS')
    result = dict(status='PASS' if passed else 'FAIL', side=side, projectedSamples=len(points), rawProjectedMisses=raw_missing, heelFootprintProjectedOutsideSole=len(missing), projectedToleranceNative=SETTINGS['projectedFootprintToleranceNative'], outsideExamples=missing[:FIT_SETTINGS['maxExamples']], heelCapPoints=len(top_points), heelCapWithoutSoleOverlap=len(bad), heelCapExamples=bad[:FIT_SETTINGS['maxExamples']], minimumHeelIntoSoleNative=min(overlaps) if overlaps else None, shoeBottomSamples=len(lower) + len(lower_bad), shoeBottomWithoutSoleOverlap=len(lower_bad), shoeBottomExamples=lower_bad[:FIT_SETTINGS['maxExamples']], minimumSoleAboveShoeBottomNative=min(lower) if lower else None, closures=closure, scope='Actual evaluated heel vertices/triangle-centroid projection and physical component overlap; no claim that finite projection samples prove all-direction contact.')
    if wall is not None:
        result['heelCounterWall'] = wall
    return result

def rigid_binding(obj):
    """Read actual complete deform weights, including inherited orphan layers."""
    declared = obj.get('rigidAttachmentWeights')
    if isinstance(declared, str):
        declared = json.loads(declared)
    declared = {str(k): float(v) for k, v in dict(declared or {}).items()}
    if obj.type != 'MESH':
        return dict(status='FAIL', actualType=obj.type, declaredWeights=declared, reason='Expected rest-baked owned mesh for complete constant-weight readback; legacy curve binding is still measured by the independent evaluated edge witness.')
    names = {g.index: g.name for g in obj.vertex_groups}
    bad = []
    maximum = 0.0
    actual_groups = set()
    for vertex in obj.data.vertices:
        actual = {names.get(g.group, f'ORPHAN_GROUP_{g.group}'): float(g.weight) for g in vertex.groups if g.weight > 1e-08}
        actual_groups.update(actual)
        if set(actual) != set(declared):
            if len(bad) < FIT_SETTINGS['maxExamples']:
                bad.append(dict(vertex=vertex.index, actual=actual))
        maximum = max(maximum, max((abs(actual.get(k, 0.0) - v) for k, v in declared.items()), default=0.0))
    modifiers = [m for m in obj.modifiers if m.type == 'ARMATURE']
    dq = len(modifiers) == 1 and modifiers[0].use_deform_preserve_volume
    passed = bool(declared) and abs(sum(declared.values()) - 1.0) < 1e-07 and (not bad) and (maximum < 1e-07) and dq
    return dict(status='PASS' if passed else 'FAIL', declaredWeights=declared, actualGroups=sorted(actual_groups), maximumDeclaredWeightError=maximum, nonmatchingExamples=bad, preserveVolumeDualQuaternion=dq, scope='Every vertex must have exactly the same declared complete weights; rigid shape is separately measured from evaluated edges.')

def collect_scene():
    graph = bpy.context.evaluated_depsgraph_get()
    source = [fit.evaluated_surface(obj, graph) for obj in bpy.data.collections['Body reference'].objects if obj.type == 'MESH']
    armor = [fit.evaluated_surface(obj, graph) for obj in bpy.data.collections['Armor'].objects if obj.type in ('MESH', 'CURVE') and (not obj.hide_render)]
    return (graph, source, armor)

def hip_review(source, armor, pose, rest):
    global BODY_RAY_PAD
    source = [r for r in source if r['sourcePart'] not in fit.UNDERWEAR]
    hips = [r for r in armor if r['name'].startswith('Hip ') or r['name'].startswith('Hip /')]
    cloth = [r for r in armor if r['name'] == 'Skirt / continuous opaque cloth']
    mount = [r for r in armor if r['name'].startswith('Skirt / leather hip mounting strip')]
    assert hips and cloth, 'Missing actual Hip/cloth surfaces'
    BODY_RAY_PAD = float(np.ptp(np.concatenate([r['vertices'] for r in source]), axis=0).max()) + FIT_SETTINGS['rayPadNative']
    body_pack = pack(source)
    cloth_pack = pack(cloth)
    mount_pack = pack(mount) if mount else None
    body_rays = fit.SurfaceRays(source)
    cloth_rays = fit.SurfaceRays(cloth)
    visual_rays = fit.SurfaceRays(source + armor)
    body_hits = []
    internal = 0
    cloth_hits = []
    mount_hits = []
    mount_exposed = []
    contacts = dict(body=0, cloth=0, mounting=0)
    rigid = []
    depths = {}
    for hip in hips:
        hp = pack([hip])
        lengths = np.linalg.norm(hip['triangles'][:, [1, 2, 0]] - hip['triangles'], axis=2)
        if pose == 't':
            rest[hip['name']] = (hip['vertices'].shape, hip['faces'].copy(), lengths)
        ref = rest[hip['name']]
        same = hip['vertices'].shape == ref[0] and np.array_equal(hip['faces'], ref[1])
        error = float(abs(lengths - ref[2]).max()) if same else None
        obj = bpy.data.objects[hip['name']]
        binding = rigid_binding(obj)
        rigid.append(dict(object=hip['name'], status='PASS' if same and error <= SETTINGS['rigidEdgeToleranceNative'] and (binding['status'] == 'PASS') else 'FAIL', sameEvaluatedTopology=same, maximumEdgeLengthErrorNative=error, binding=binding))
        bh, _, contact = intersections(body_pack, hp)
        contacts['body'] += contact
        for witness in bh:
            if visibility(body_rays, witness['midpointNative']):
                body_hits.append(witness)
            else:
                internal += 1
        ch, _, contact = intersections(cloth_pack, hp)
        contacts['cloth'] += contact
        cloth_hits.extend(ch)
        if mount_pack:
            mh, _, contact = intersections(mount_pack, hp)
            contacts['mounting'] += contact
            mount_hits.extend(mh)
            for witness in mh:
                if visibility(visual_rays, witness['midpointNative']):
                    mount_exposed.append(witness)
        if 'curved leaf' in hip['name'] or hip['name'] == 'Hip / central pointed shield':
            side = int(obj.get('hipLeafSide', -1 if hip['name'].startswith('Hip -1 ') else 1 if hip['name'].startswith('Hip 1 ') else 0))
            depths[hip['name']] = dict(body=radial_occlusion(hip, body_rays, side), cloth=radial_occlusion(hip, cloth_rays, side))
    passed = not (body_hits or cloth_hits or mount_exposed) and all((r['status'] == 'PASS' for r in rigid))
    return dict(status='PASS bounded rigid/crossing witnesses' if passed else 'FAIL', rigidEdges=dict(maximumEdgeLengthErrorNative=max((r['maximumEdgeLengthErrorNative'] or 0.0 for r in rigid)), toleranceNative=SETTINGS['rigidEdgeToleranceNative'], details=rigid), bodyToHip=summarize(body_hits), bodyInternalOrOccludedCrossingsExcluded=internal, clothToHip=summarize(cloth_hits), mountingStripToHip=summarize(mount_hits), mountingStripVisibleContactWitnesses=summarize(mount_exposed), mountingContactPolicy='Only explicitly named leather mounting strips are separate attachment surfaces. All intersections remain logged; any contact visible in six cardinal rays through actual BODY/cloth/armor union fails. Hidden-contact classification is a bounded witness, not full visibility certification.', radialDepthWitnesses=depths, nonTransverseOrTangentCandidatePairs=contacts, attachmentExclusionsApplied=[])


def cloth_binding_review(obj, profile=None):
    """Read complete actual weights; never infer binding from an object tag."""
    source_mode = bool(obj.get('sourceClothBinding'))
    rigid_mode = bool(obj.get('rigidAttachmentWeights'))
    assert not (source_mode and rigid_mode), (obj.name, 'Ambiguous source/rigid binding owner')
    if source_mode:
        assert profile is not None
        reference_review = fit.source_cloth_binding_review(obj, profile)
        allowed = set(bpy.data.objects['Robert reference rig — authoring only'].data.bones.keys())
    elif rigid_mode:
        reference_review = rigid_binding(obj)
        allowed = set(bpy.data.objects['Robert reference rig — authoring only'].data.bones.keys())
    else:
        reference_review = None
        allowed = {'Bip01 Pelvis', 'Bip01 L Thigh', 'Bip01 R Thigh'}
    if obj.type != 'MESH':
        return dict(status='FAIL', reason='Expected an owned skinned mesh', actualType=obj.type)
    palette = {group.index: group.name for group in obj.vertex_groups}
    sums, bad = [], []
    for vertex in obj.data.vertices:
        weights = {palette.get(value.group, f'ORPHAN_{value.group}'): float(value.weight)
                   for value in vertex.groups if value.weight != 0}
        total = sum(weights.values())
        sums.append(total)
        valid = bool(weights) and set(weights) <= allowed and abs(total - 1.) <= 1e-6 \
            and all(np.isfinite(value) and 0 <= value <= 1. + 1e-6 for value in weights.values())
        if not valid and len(bad) < FIT_SETTINGS['maxExamples']:
            bad.append(dict(vertex=vertex.index, weights=weights, sum=total))
    armatures = [modifier for modifier in obj.modifiers if modifier.type == 'ARMATURE']
    rig = bpy.data.objects.get('Robert reference rig — authoring only')
    valid_owner = len(armatures) == 1 and armatures[0].object == rig \
        and rig is not None and len(rig.data.bones) == 39
    unsupported = [modifier.type for modifier in obj.modifiers
                   if modifier.type not in ('ARMATURE', 'SOLIDIFY', 'BEVEL', 'WEIGHTED_NORMAL')]
    passed = bool(sums) and not bad and valid_owner and not unsupported and obj.data.shape_keys is None \
        and (reference_review is None or reference_review['status'] == 'PASS')
    return dict(status='PASS' if passed else 'FAIL', vertices=len(sums),
                minimumWeightSum=min(sums) if sums else None, maximumWeightSum=max(sums) if sums else None,
                badExamples=bad, actualGroupNames=list(palette.values()),
                actualExistingRigOwner=valid_owner, unsupportedModifiers=unsupported,
                sourceSurfaceWeights=reference_review,
                scope='Actual complete normalized weights and existing 39-bone owner; legacy Pelvis/Thigh field or independently verified full source-surface field. No claim that this makes metal rigid or proves native cloth motion.')


def surface_distances(points, target, limit):
    values, examples = [], []
    for point in points:
        nearest = target['tree'].find_nearest(tuple(point))
        value = None if nearest[0] is None else float(nearest[3])
        values.append(value)
        if (value is None or value > limit) and len(examples) < FIT_SETTINGS['maxExamples']:
            examples.append(dict(pointNative=point.tolist(), nearestDistanceNative=value))
    passed = bool(values) and all(value is not None and value <= limit for value in values)
    return dict(status='PASS' if passed else 'FAIL', samples=len(values), maximumAllowedNative=limit,
                minimumDistanceNative=min((value for value in values if value is not None), default=None),
                maximumDistanceNative=max((value for value in values if value is not None), default=None), examples=examples)


def waist_fit_review(source, belt, profile):
    """Measure actual belt fit against torso skin, excluding arm occluders."""
    settings = profile['constructionChecks'].get('waistFit')
    if settings is None:
        return None
    minimum, maximum = float(settings['minimumClearanceNative']), float(settings['maximumGapNative'])
    assert 0 < minimum < maximum
    torso = [row for row in fit.visible_skirt_body_sources(source,profile)
             if row['sourcePart'] in ('Tri Chest 0', 'Tri Groin 0', 'Tri Groin 1')]
    assert torso, 'No actual torso surfaces for waistband fitting'
    rays = fit.SurfaceRays(torso)
    points = np.concatenate((belt['vertices'], belt['triangles'].mean(axis=1)))
    origin_xy = belt['vertices'][:, :2].mean(axis=0)
    pad = float(np.ptp(np.concatenate([row['vertices'] for row in torso]), axis=0).max()) + FIT_SETTINGS['rayPadNative']
    gaps, missing, bad, examples = [], 0, 0, []
    for point in points:
        direction = point - np.r_[origin_xy, point[2]]
        length = np.linalg.norm(direction)
        assert length > FIT_SETTINGS['rayEpsilonNative']
        direction /= length
        hit = rays.hit(point + direction*pad, -direction)
        gap = None if hit is None else float(hit['distance']-pad)
        if gap is None:
            missing += 1
        else:
            gaps.append(gap)
        if gap is None or not minimum <= gap <= maximum:
            bad += 1
            if len(examples) < FIT_SETTINGS['maxExamples']:
                examples.append(dict(pointNative=point.tolist(), gapNative=gap, torsoHit=hit))
    return dict(status='PASS actual fitted waistband' if gaps and not bad else 'FAIL',
        actualBelt=belt['name'], actualTorsoParts=[row['sourcePart'] for row in torso],
        sampledVerticesAndTriangleInteriors=len(points), missingTorsoHits=missing,
        failures=bad, minimumAllowedClearanceNative=minimum, maximumAllowedGapNative=maximum,
        minimumGapNative=min(gaps) if gaps else None,
        medianGapNative=float(np.median(gaps)) if gaps else None,
        p90GapNative=float(np.quantile(gaps,.9)) if gaps else None,
        maximumGapNative=max(gaps) if gaps else None, examples=examples,
        scope='Actual evaluated belt skin and every triangle centroid, directional first torso BODY hits from the measured belt centre; arms excluded. Finite fit witnesses, not a signed closed-solid distance.')


def garment_endpoint_indices(surface, pose, references, fraction, sewn_top=False):
    obj = bpy.data.objects[surface['name']]
    evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = evaluated.to_mesh()
    try:
        polygons = [tuple(poly.vertices) for poly in mesh.polygons]
    finally:
        evaluated.to_mesh_clear()
    if pose == 't':
        z = surface['vertices'][:, 2]
        span = float(np.ptp(z))
        assert span > EPS, ('No actual vertical attachment extent', surface['name'])
        references[surface['name']] = dict(polygons=polygons,
            verticesShape=surface['vertices'].shape,
            top=np.flatnonzero(z >= z.max() - fraction * span),
            bottom=np.flatnonzero(z <= z.min() + fraction * span))
        if sewn_top:
            # A long skirt's upper ten percent legitimately extends well below
            # its belt. Test its actual sewn boundary, not that arbitrary band.
            # The tab's much shorter complete endpoint band remains unchanged.
            counts = Counter()
            incidence = Counter()
            for polygon in obj.data.polygons:
                vertices = list(polygon.vertices)
                incidence.update(vertices)
                counts.update(tuple(sorted((vertices[i], vertices[(i + 1) % len(vertices)])))
                              for i in range(len(vertices)))
            boundary = {}
            for (a, b), count in counts.items():
                if count == 1:
                    boundary.setdefault(a, []).append(b)
                    boundary.setdefault(b, []).append(a)
            mapped = obj.get('sourceClothVertexMap')
            if mapped is not None:
                mapping=np.asarray(json.loads(mapped) if isinstance(mapped,str) else list(mapped),dtype=int)
                levels=fit.actual_lining_row_levels()[mapping]
                top=[index for index in boundary if levels[index]==levels.min()]
                assert len(top)>=2 and all(len(neighbors)==2 for neighbors in boundary.values()), \
                    ('Expected actual mapped sewn boundary',surface['name'])
                source_points=np.asarray([obj.matrix_world@vertex.co for vertex in obj.data.vertices])/fit.S
                count=len(source_points)
                assert len(surface['vertices'])==count*2,('Expected actual closed Solidify panel',surface['name'])
                assert np.max(abs(surface['vertices'][:count]-source_points))<FIT_SETTINGS['poseRestMatrixTolerance']
                references[surface['name']]['top']=np.asarray(top+[index+count for index in top])
                references[surface['name']]['topSelection']='Every actual upper mapped boundary vertex and opposite shell face; source rows independently derived from lining boundary topology'
                return references[surface['name']]
            corners = [index for index, count in incidence.items() if count == 1]
            assert len(corners) == 4 and all(len(value) == 2 for value in boundary.values()), \
                ('Expected one actual sewn quad-panel boundary', surface['name'])
            source_points = np.asarray([obj.matrix_world @ vertex.co for vertex in obj.data.vertices]) / fit.S
            start, end = sorted(corners, key=lambda index: source_points[index, 2], reverse=True)[:2]
            paths = []
            for first in boundary[start]:
                path = [start, first]
                while path[-1] != end:
                    previous, current = path[-2:]
                    candidates = [index for index in boundary[current] if index != previous]
                    assert len(candidates) == 1 and len(path) <= len(boundary)
                    path.append(candidates[0])
                paths.append(path)
            top = max(paths, key=lambda path: float(source_points[path, 2].mean()))
            count = len(source_points)
            assert len(surface['vertices']) == count * 2, ('Expected actual closed Solidify panel', surface['name'])
            assert np.max(abs(surface['vertices'][:count] - source_points)) < FIT_SETTINGS['poseRestMatrixTolerance'], \
                ('Evaluated panel source-vertex correspondence changed', surface['name'])
            references[surface['name']]['top'] = np.asarray(top + [index + count for index in top])
            references[surface['name']]['topSelection'] = 'Actual upper source boundary and its opposite Solidify face; no garment-depth-band test'
    reference = references[surface['name']]
    same = surface['vertices'].shape == reference['verticesShape'] \
        and polygons == reference['polygons']
    assert same, ('Attachment evaluated topology changed between poses', surface['name'])
    return reference


def skirt_side_contacts(source, armor):
    """Retain measured side-leaf defects separately from new attachments."""
    global BODY_RAY_PAD
    skin = [row for row in source if row['sourcePart'] not in fit.UNDERWEAR]
    sides = [row for row in armor if row['name'].startswith(
        ('Hip -1 / curved leaf ', 'Hip -1 / leaf ', 'Hip 1 / curved leaf ', 'Hip 1 / leaf '))]
    cloth = next(row for row in armor if row['name'] == 'Skirt / continuous opaque cloth')
    all_cloth = [row for row in armor if row['name'].startswith('Skirt /')]
    assert sides, 'Missing actual side-Hip surfaces'
    BODY_RAY_PAD = float(np.ptp(np.concatenate([row['vertices'] for row in skin]), axis=0).max()) \
        + FIT_SETTINGS['rayPadNative']
    body_hits, _, _ = intersections(pack(skin), pack(sides))
    body_rays = fit.SurfaceRays(skin)
    visible = [hit for hit in body_hits if visibility(body_rays, hit['midpointNative'])]
    cloth_hits, _, _ = intersections(pack([cloth]), pack(sides))
    all_cloth_hits, _, _ = intersections(pack(all_cloth), pack(sides))
    arm_armor = [row for row in armor if row['name'].startswith(('Glove ', 'Glove /', 'Forearm '))]
    arm_hits, _, _ = intersections(pack(arm_armor), pack(sides)) if arm_armor else ([], 0, 0)
    return dict(body=summarize(visible), cloth=summarize(cloth_hits),
                allClothLayers=summarize(all_cloth_hits), armArmor=summarize(arm_hits),
                excludedInternalBodyPairs=len(body_hits) - len(visible),
                scope='Actual transverse triangle-pair witnesses on side leaves/trim only. Existing contacts and metal bending remain KNOWN ISSUE, not successful production articulation.')


def skirt_side_deformation(armor, pose, references):
    """Measure real authored mesh edges, not pose-dependent quad diagonals."""
    rows = []
    for surface in armor:
        if not surface['name'].startswith(('Hip -1 / curved leaf ', 'Hip -1 / leaf ',
                                          'Hip 1 / curved leaf ', 'Hip 1 / leaf ')):
            continue
        obj = bpy.data.objects[surface['name']]
        assert obj.type == 'MESH' and len(obj.data.vertices) == len(surface['vertices']), \
            ('Expected the existing rest-baked side-leaf mesh', surface['name'])
        edges = np.asarray([tuple(edge.vertices) for edge in obj.data.edges], dtype=int)
        lengths = np.linalg.norm(surface['vertices'][edges[:, 1]] - surface['vertices'][edges[:, 0]], axis=1)
        if pose == 't':
            references[surface['name']] = (edges.copy(), lengths.copy())
        old_edges, old_lengths = references[surface['name']]
        same = np.array_equal(edges, old_edges)
        maximum = float(abs(lengths - old_lengths).max()) if same else None
        rows.append(dict(object=surface['name'], actualEdges=len(edges),
            sameStoredMeshEdges=same, maximumEdgeLengthChangeNative=maximum,
            wouldPassRigidEdgeTolerance=same and maximum <= SETTINGS['rigidEdgeToleranceNative']))
    assert rows, 'Missing side-leaf edge diagnostics'
    enforced = bool(SETTINGS.get('enforceRigidHipPlates'))
    passed = all(row['wouldPassRigidEdgeTolerance'] for row in rows)
    return dict(status=('PASS actual rigid side-leaf edges' if passed else 'FAIL actual side-leaf rigidity')
                    if enforced else 'MEASURED advisory; no rigid articulation acceptance',
                enforcedRigidPolicy=enforced,
                maximumEdgeLengthChangeNative=max((row['maximumEdgeLengthChangeNative'] or 0.) for row in rows),
                rigidReferenceToleranceNative=SETTINGS['rigidEdgeToleranceNative'], objects=rows)


def skirt_cloth_deformation(armor, pose, references):
    """Measure textile edge distortion independently of selected contact ROIs."""
    rows=[]
    for surface in armor:
        if not surface['name'].startswith('Skirt /'):
            continue
        obj=bpy.data.objects[surface['name']]
        if obj.type!='MESH' or not obj.get('sourceClothBinding'):
            continue
        # Solidify retains the original outer-face indices; its inward shell
        # need not be confused with source cloth edge stretch.
        assert len(surface['vertices'])>=len(obj.data.vertices)
        edges=np.asarray([tuple(edge.vertices) for edge in obj.data.edges],dtype=int)
        points=surface['vertices'][:len(obj.data.vertices)]
        lengths=np.linalg.norm(points[edges[:,1]]-points[edges[:,0]],axis=1)
        if pose=='t':references[surface['name']]=(edges.copy(),lengths.copy(),points.copy())
        old_edges,old,original=references[surface['name']]
        assert np.array_equal(edges,old_edges),'Textile source topology changed between saved poses'
        valid=old>SETTINGS['topologyWeldToleranceNative']
        ratio=lengths[valid]/old[valid];assert len(ratio)
        worst=np.flatnonzero(valid)[int(ratio.argmax())]
        rows.append(dict(object=surface['name'],measuredEdges=int(valid.sum()),
            maximumEdgeStretchRatio=float(ratio.max()),p99EdgeStretchRatio=float(np.quantile(ratio,.99)),
            minimumEdgeRatio=float(ratio.min()),
            worstEdge=dict(vertices=edges[worst].tolist(),restLengthNative=float(old[worst]),
                posedLengthNative=float(lengths[worst]),restPointsNative=original[edges[worst]].tolist(),
                posedPointsNative=points[edges[worst]].tolist())))
    if not rows:return None
    return dict(status='MEASURED advisory textile edge distortion',
        maximumEdgeStretchRatio=max(row['maximumEdgeStretchRatio'] for row in rows),objects=rows,
        scope='Actual outer-face source mesh edges versus saved T pose; no generator formulas or quad-diagonal comparison. Advisory until a declared cloth deformation budget is accepted; not native cloth simulation.')


def skirt_plate_stack(armor,profile):
    """Check real upper/lower formed shells and their trim for penetration."""
    if not profile['geometry']['skirt'].get('sculptedPlates'):
        return None
    pattern=re.compile(r'^Hip (-1|1) / (?:curved leaf|leaf) ([01])(?: /|$)')
    sides={}
    for side in (-1,1):
        tiers={0:[],1:[]}
        for surface in armor:
            match=pattern.match(surface['name'])
            if match and int(match[1])==side:tiers[int(match[2])].append(surface)
        assert tiers[0] and tiers[1],('Missing actual sculpted plate stack',side)
        hits,candidates,tangent=intersections(pack(tiers[0]),pack(tiers[1]))
        sides[str(side)]=dict(status='PASS' if not hits else 'FAIL',
            upperObjects=[row['name'] for row in tiers[0]],lowerObjects=[row['name'] for row in tiers[1]],
            actualTransverseCrossings=summarize(hits),nonTransverseCandidates=tangent,
            candidatePairs=candidates)
    return dict(status='PASS actual formed plate nesting' if all(row['status']=='PASS' for row in sides.values()) else 'FAIL actual plate nesting',
        sides=sides,scope='Actual upper/lower closed plate shells plus silver rims and engraving. Noncoplanar transverse crossings fail; exact tangent contact is not penetration. No assumed generator spacing or metadata thickness.')


def skirt_plate_shell_offsets(armor, profile):
    """Bound every actual paired shell offset, including boundary miter tips."""
    factor = SETTINGS.get('maxPlateShellVertexOffsetFactor')
    if factor is None:
        return None
    config = profile['geometry']['skirt']['sculptedPlates']
    nominal = float(config['thicknessNative']); factor = float(factor)
    assert np.isfinite(nominal) and nominal > 0. and np.isfinite(factor) and factor > 0.
    limit = nominal * factor
    by_name = {surface['name']: surface for surface in armor}
    plates = []
    for side in (-1, 1):
        for tier in (0, 1):
            nr,nc=get_plate_grid_shape(config,tier);count=nr*nc
            assert count>0
            name = f'Hip {side} / curved leaf {tier}'
            surface = by_name.get(name); obj = bpy.data.objects.get(name)
            record = dict(object=name, expectedFrontVertices=count, expectedEvaluatedVertices=2 * count,
                sourceGridShape=[nr,nc],
                nominalThicknessNative=nominal, maximumOffsetFactor=factor, maximumAllowedOffsetNative=limit)
            if surface is None or obj is None or obj.type != 'MESH':
                plates.append(dict(**record, status='FAIL missing actual core mesh'))
                continue
            raw_count = len(obj.data.vertices); actual_count = len(surface['vertices'])
            record.update(actualSourceVertices=raw_count, actualEvaluatedVertices=actual_count)
            if raw_count not in (count, 2 * count) or actual_count != 2 * count:
                plates.append(dict(**record, status='FAIL actual core vertex pairing'))
                continue
            # Current authored cores have Solidify baked before rig binding;
            # historical unbaked cores can still expose only their front grid.
            # In either case derive the real front boundary from actual faces.
            front_faces = [list(face.vertices) for face in obj.data.polygons if max(face.vertices) < count]
            source_edges = Counter(tuple(sorted((int(a), int(b))))
                for face in front_faces for a, b in zip(face, face[1:] + face[:1]))
            boundary_edges = {edge for edge, incidence in source_edges.items() if incidence == 1}
            boundary_vertices = sorted({index for edge in boundary_edges for index in edge})
            actual_walls = {}; malformed = 0
            for face in surface['faces']:
                if min(face) < count <= max(face):
                    pair = tuple(sorted({int(index) % count for index in face}))
                    if len(pair) != 2 or pair not in boundary_edges:
                        malformed += 1
                    else:
                        actual_walls.setdefault(pair, []).append(tuple(int(index) for index in face))
            invalid_walls = []
            for a, b in sorted(boundary_edges):
                faces = actual_walls.get((a, b), [])
                incidence = Counter(tuple(sorted((x, y))) for face in faces
                    for x, y in zip(face, face[1:] + face[:1]))
                expected = {tuple(sorted(edge)) for edge in ((a, b), (a + count, b + count), (a, a + count), (b, b + count))}
                if len(faces) != 2 or {edge for edge, value in incidence.items() if value == 1} != expected \
                        or sum(value == 2 for value in incidence.values()) != 1 or len(incidence) != 5:
                    invalid_walls.append([a, b])
            correspondence = bool(boundary_edges) and not malformed and not invalid_walls \
                and set(actual_walls) == boundary_edges and all(value in (1, 2) for value in source_edges.values())
            points = surface['vertices']; distances = np.linalg.norm(points[count:] - points[:count], axis=1)
            finite = bool(np.isfinite(points).all() and np.isfinite(distances).all())
            worst = int(np.argmax(distances)) if finite else None
            interior = np.setdiff1d(np.arange(count), boundary_vertices)
            passed = correspondence and finite and bool(np.all(distances <= limit))
            record.update(status='PASS actual full shell offsets' if passed else 'FAIL actual full shell offsets',
                actualWallCorrespondence=dict(status='PASS' if correspondence else 'FAIL',
                    sourceBoundaryEdges=len(boundary_edges), sourceBoundaryVertices=len(boundary_vertices),
                    actualWallTriangles=sum(len(faces) for faces in actual_walls.values()) + malformed,
                    malformedCrossShellTriangles=malformed, invalidBoundaryWalls=invalid_walls),
                pairedVerticesMeasured=count, finiteCoordinatesAndOffsets=finite,
                minimumOffsetNative=float(distances.min()) if finite else None,
                medianOffsetNative=float(np.median(distances)) if finite else None,
                maximumOffsetNative=float(distances.max()) if finite else None,
                maximumBoundaryOffsetNative=float(distances[boundary_vertices].max()) if finite and boundary_vertices else None,
                maximumInteriorOffsetNative=float(distances[interior].max()) if finite and len(interior) else None,
                exceedingVertices=int(np.count_nonzero(distances > limit)) if finite else None,
                worstPair=None if worst is None else dict(frontVertex=worst, innerVertex=worst + count,
                    boundaryVertex=worst in boundary_vertices, frontPointNative=points[worst].tolist(),
                    innerPointNative=points[worst + count].tolist(), offsetNative=float(distances[worst])))
            plates.append(record)
    return dict(status='PASS actual full plate shell offsets' if all(row['status'].startswith('PASS') for row in plates) else 'FAIL actual full plate shell offsets',
        plates=plates, maximumOffsetFactor=factor,
        scope='Every actual evaluated front/inner core pair, including all boundary corners, with verified source-boundary wall correspondence. This bounds Solidify miter extension missed by interior face probes; not uniform signed thickness, full contact, native or art acceptance.')


def skirt_outer_panel_laps(outer_panels, profile):
    """Measure every actual closed outer-panel pair through the common gate."""
    if not profile['geometry']['skirt']['garmentConstruction']['outerPanels'].get('separatePanelConstruction'):
        return None
    # Separate hems and raised lap edges must retain their real ordering;
    # opaque lining alone cannot prove that adjacent cut pieces are clear.
    lap_hits = []
    panels = list(sorted(outer_panels.items()))
    for index, (_, first) in enumerate(panels):
        for _, second in panels[index + 1:]:
            hits, _, _ = intersections(pack([first]), pack([second]))
            lap_hits.extend(hits)
    return dict(status='PASS' if not lap_hits else 'FAIL',
        **summarize(lap_hits), scope='Actual closed outer-panel pairs, including exposed lap edges and hem walls; tangent contact is not a transverse crossing.')


def integrated_cloth_material_review(surface, main=False):
    """Read real face assignments, never infer sewn facings from empty slots."""
    obj=bpy.data.objects[surface['name']]
    assert obj.type=='MESH'
    materials=[fit.material_base(material.name) for material in obj.data.materials]
    counts=Counter(materials[face.material_index] for face in obj.data.polygons)
    required={'Skirt cloth','Cloth facing'}
    allowed=required|({'Cloth seam'} if main else set())
    passed=required<=set(counts)<=allowed and all(counts[name]>0 for name in required) \
        and set(surface['materials'])<=allowed
    return dict(object=surface['name'],status='PASS' if passed else 'FAIL',
        actualRawPolygonMaterials=dict(counts),requiredNonemptyFaceMaterials=sorted(required),
        allowedFaceMaterials=sorted(allowed),scope='Actual stored textile face assignments and evaluated material use; no detached seam meshes or empty-slot evidence.')


def continuous_cloth_body_contacts(source, cloth, profile=None):
    """Same visible-source crossing policy over the entire actual lining."""
    global BODY_RAY_PAD
    retained_skin=(fit.visible_skirt_body_sources(source,profile) if profile is not None else
        [row for row in source if row['sourcePart'] not in fit.UNDERWEAR or row['sourcePart']=='Tri Groin 1'])
    BODY_RAY_PAD=float(np.ptp(np.concatenate([row['vertices'] for row in retained_skin]),axis=0).max())+FIT_SETTINGS['rayPadNative']
    rays=fit.SurfaceRays(retained_skin)
    hits,_,_=intersections(pack(retained_skin),pack([cloth]))
    visible=[hit for hit in hits if visibility(rays,hit['midpointNative'])]
    covered=profile['geometry']['skirt'].get('coveredSourceUnderwearParts',[]) if profile else []
    advisory=None
    if covered:
        covered_rows=[row for row in source if row['sourcePart'] in covered]
        covered_hits,_,_=intersections(pack(covered_rows),pack([cloth]))
        advisory=dict(**summarize(covered_hits),sourceParts=covered,
            scope='All original covered-underwear transverse pairs, including hidden internal faces; recorded advisory only because these exact original garment parts are hidden under owned armor. No BODY geometry or skin contact is excluded.')
    return dict(**summarize(visible),enforced=True,
        excludedInternalBodyPairs=len(hits)-len(visible),
        sourceParts=[row['sourcePart'] for row in retained_skin],
        coveredOriginalUnderwearAdvisory=advisory,
        scope='Actual continuous lining against visible source BODY, using explicit covered-underwear policy or historical retained Groin 1; same exact transverse and six-cardinal visibility policy in every tested pose.')


def belt_cloth_contacts(armor, profile, pose):
    """Read the whole closed leather band against every actual textile layer."""
    if not profile['constructionChecks'].get('enforceRestBeltClothClearance'):
        return None
    belt=next(surface for surface in armor if surface['name']=='Belt / leather')
    textile={'Skirt cloth','Cloth facing','Cloth seam'}
    layers=[surface for surface in armor if surface['name'].startswith('Skirt /')
            and set(surface['materials'])&textile]
    assert layers,'No actual textile stack for physical belt fitting'
    hits,_,_=intersections(pack([belt]),pack(layers))
    closure=closed([belt]);finite=bool(np.isfinite(belt['vertices']).all() and np.all(belt['areas']>1e-12))
    enforced=pose in ('t','a','cast');ordering=None
    if enforced:
        lining=next(surface for surface in layers if surface['name']=='Skirt / continuous opaque cloth')
        waist=fit.measured_skirt_waist(lining,profile['geometry']['skirt'])
        origin=waist['actualOriginXY']
        if origin is None:origin=belt['vertices'][:,:2].mean(axis=0)
        rays=fit.SurfaceRays(layers)
        pad=float(np.ptp(np.concatenate([surface['vertices'] for surface in layers]),axis=0).max())+FIT_SETTINGS['rayPadNative']
        counts=dict(selected=0,aboveActualWaistBoundary=0,missingClothHits=0,clothOutsideBelt=0)
        gaps=[];examples=[]
        for point in np.concatenate((belt['vertices'],belt['triangles'].mean(axis=1))):
            angle=np.arctan2(point[0]-origin[0],point[1]-origin[1])
            height=float(np.interp(angle,waist['angles'],waist['heights']))
            if point[2]>=height-FIT_SETTINGS['rayEpsilonNative']:
                counts['aboveActualWaistBoundary']+=1;continue
            counts['selected']+=1
            direction=point-np.r_[origin,point[2]];direction/=np.linalg.norm(direction)
            hit=rays.hit(point+direction*pad,-direction)
            gap=None if hit is None else float(hit['distance']-pad)
            if gap is None:counts['missingClothHits']+=1
            else:gaps.append(gap);counts['clothOutsideBelt']+=gap < -EPS
            if (gap is None or gap < -EPS) and len(examples)<FIT_SETTINGS['maxExamples']:
                examples.append(dict(beltPointNative=point.tolist(),beltAheadOfActualClothNative=gap,clothHit=hit))
        ordering=dict(status='PASS' if counts['selected'] and not counts['missingClothHits'] and not counts['clothOutsideBelt'] else 'FAIL',
            counts=counts,minimumBeltAheadOfClothNative=min(gaps) if gaps else None,
            actualWaistBoundary=waist['receipt'],examples=examples,
            scope='Actual belt vertices and triangle centroids below the measured sewn waist must lie outside the first actual textile-stack hit. Above-waist opening is ignored; no BODY or generator-height substitute.')
    passed=not hits and closure['status']=='PASS' and finite and (ordering is None or ordering['status']=='PASS')
    return dict(status='PASS actual closed-band/textile clearance' if passed else 'FAIL actual belt/textile construction',
        enforced=enforced,closedMainLeatherBand=closure,
        finitePositiveArea=finite,actualClothLayers=[surface['name'] for surface in layers],
        actualTransverseCrossings=summarize(hits),
        actualRadialLayerOrdering=ordering,
        scope='The entire evaluated closed main leather band versus all actual skirt textile layers, including inward faces. No BODY-ray proxy or metadata clearance. Zero transverse contact required in T/A/cast; moving counts remain explicit diagnostics. Exact tangent seams are not penetration.')


def skirt_construction(source, armor, pose, references, profile, baseline_contacts):
    global BODY_RAY_PAD
    settings = SETTINGS['skirtAttachments']
    count = int(settings['expectedTabsPerSide'])
    fraction = float(settings['endpointBandFraction'])
    assert count > 0 and 0 < fraction < .5
    by_name = {row['name']: row for row in armor}
    cloth = by_name['Skirt / continuous opaque cloth']
    belt = by_name['Belt / leather']
    cloth_pack, belt_pack = pack([cloth]), pack([belt])
    skin = [row for row in source if row['sourcePart'] not in fit.UNDERWEAR]
    BODY_RAY_PAD = float(np.ptp(np.concatenate([row['vertices'] for row in skin]), axis=0).max()) \
        + FIT_SETTINGS['rayPadNative']
    body_pack, body_rays = pack(skin), fit.SurfaceRays(skin)
    assert not any(name.startswith('Hip / central') for name in by_name), 'Obsolete rigid central shield still present'
    overlays = [by_name[f'Skirt / pointed {name} overlay'] for name in ('front', 'rear')]
    outer_pattern = re.compile(r'^Skirt / overlapping outer panel (\d+)$')
    outer_panels = {int(match[1]): row for row in armor
                    if (match := outer_pattern.match(row['name']))}
    outer_count = int(profile['geometry']['skirt']['garmentConstruction']['outerPanels']['count'])
    outer_complete = set(outer_panels) == set(range(outer_count))
    integrated = profile['geometry']['skirt'].get('tailoredDrape',{}).get('facingConstruction')=='integrated'
    expected_facings = set() if integrated else {f'Skirt / overlapping outer panel {index} / faced seam'
                                                for index in range(outer_count)}
    actual_facings = {name for name in by_name if re.match(r'^Skirt / overlapping outer panel \d+ / faced seam$', name)}
    outer_complete = outer_complete and actual_facings == expected_facings
    if integrated:
        detached=[name for name in by_name if name in ('Skirt / sewn hem facing','Skirt / front overlay sewn edge','Skirt / rear overlay sewn edge')
                  or name.startswith('Skirt / panel seam ') or name in actual_facings]
        outer_complete=outer_complete and not detached
    tab_pattern = re.compile(r'^Hip (-1|1) / belt suspension tab (\d+)$')
    rivet_pattern = re.compile(r'^Hip (-1|1) / suspension rivet (\d+)$')
    expected = {(side, index) for side in (-1, 1) for index in range(count)}
    tabs = {(int(match[1]), int(match[2])): row for row in armor
            if (match := tab_pattern.match(row['name']))}
    rivets = {(int(match[1]), int(match[2])): row for row in armor
              if (match := rivet_pattern.match(row['name']))}
    complete = set(tabs) == set(rivets) == expected
    binding_rows, attachment_rows, overlay_rows, outer_rows = [], [], [], []
    trim_surfaces = [row for row in armor if row['name'] in
                     ('Skirt / front overlay sewn edge', 'Skirt / rear overlay sewn edge')
                     or row['name'] in actual_facings
                     or re.match(r'^Hip (-1|1) / suspension stitch \d+ \d+$', row['name'])]
    new_surfaces = overlays + list(outer_panels.values()) + list(tabs.values()) + list(rivets.values()) + trim_surfaces
    overlay_names = {surface['name'] for surface in overlays}
    side_surfaces = [row for row in armor if row['name'].startswith(
        ('Hip -1 / curved leaf ', 'Hip -1 / leaf ', 'Hip 1 / curved leaf ', 'Hip 1 / leaf '))]
    binding_surfaces = new_surfaces + side_surfaces
    if profile['geometry']['skirt']['clothBinding'].get('mode') == 'source_surface':
        binding_surfaces += [cloth] + [row for row in armor if row['name'].startswith('Belt /')
            and bpy.data.objects[row['name']].type == 'MESH']
    for surface in binding_surfaces:
        binding_rows.append(dict(object=surface['name'], **cloth_binding_review(bpy.data.objects[surface['name']], profile)))
    trim_materials = []
    for surface in trim_surfaces:
        expected_material = 'Leather seam' if 'suspension stitch' in surface['name'] else 'Cloth facing'
        trim_materials.append(dict(object=surface['name'], expectedMaterial=expected_material,
            actualMaterials=sorted(set(surface['materials'])),
            status='PASS' if set(surface['materials']) == {expected_material} else 'FAIL'))
    if integrated:
        trim_materials += [integrated_cloth_material_review(cloth,main=True)]
        trim_materials += [integrated_cloth_material_review(surface) for surface in overlays+list(outer_panels.values())]
    outer_pack = pack(list(outer_panels.values()) + [by_name[name] for name in actual_facings]) if outer_panels else None
    outer_laps = skirt_outer_panel_laps(outer_panels, profile)
    for label, surface in zip(('front', 'rear'), overlays):
        endpoint = garment_endpoint_indices(surface, pose, references, fraction, sewn_top=True)
        topology = closed([surface])
        material_ok = bool(surface['materials']) and (integrated_cloth_material_review(surface)['status']=='PASS'
            if integrated else set(surface['materials']) == {'Skirt cloth'})
        finite = np.isfinite(surface['vertices']).all() and bool(np.all(surface['areas'] > 1e-12))
        top = surface_distances(surface['vertices'][endpoint['top']], belt_pack,
                                settings['maximumBeltDistanceNative'])
        proximity = surface_distances(surface['vertices'], cloth_pack,
                                      settings['maximumOverlayToClothDistanceNative'])
        layers, _, _ = intersections(cloth_pack, pack([surface]))
        outer_layers, _, _ = intersections(outer_pack, pack([surface])) if outer_pack else ([], 0, 0)
        facing = float(surface['vertices'][:, 1].mean()) * (1 if label == 'front' else -1) > 0
        passed = topology['status'] == top['status'] == proximity['status'] == 'PASS' \
            and material_ok and finite and facing and not layers and not outer_layers
        overlay_rows.append(dict(object=surface['name'], status='PASS' if passed else 'FAIL',
            closedThickness=topology, actualClothMaterial=material_ok, finitePositiveArea=bool(finite),
            actualFrontRearPlacement=facing, topToBelt=top, entireOverlayToCloth=proximity,
            transverseUnderlyingClothPairs=summarize(layers), transverseOuterPanelPairs=summarize(outer_layers)))
    for index, surface in sorted(outer_panels.items()):
        endpoint = garment_endpoint_indices(surface, pose, references, fraction, sewn_top=True)
        topology = closed([surface])
        top = surface_distances(surface['vertices'][endpoint['top']], belt_pack,
                                settings['maximumBeltDistanceNative'])
        proximity = surface_distances(surface['vertices'], cloth_pack,
                                      settings['maximumOuterPanelToClothDistanceNative'])
        material_ok = (integrated_cloth_material_review(surface)['status']=='PASS' if integrated
            else set(surface['materials']) == {'Skirt cloth'})
        finite = bool(np.isfinite(surface['vertices']).all() and np.all(surface['areas'] > 1e-12))
        outer_rows.append(dict(object=surface['name'], status='PASS' if
            topology['status'] == top['status'] == proximity['status'] == 'PASS' and material_ok and finite else 'FAIL',
            closedThickness=topology, topToBelt=top, entirePanelToCloth=proximity,
            actualClothMaterial=material_ok, finitePositiveArea=finite))
    for (side, index), tab in sorted(tabs.items()):
        endpoint = garment_endpoint_indices(tab, pose, references, fraction)
        leaf = by_name[f'Hip {side} / curved leaf 0']
        leaf_pack = pack([leaf])
        top = surface_distances(tab['vertices'][endpoint['top']], belt_pack,
                                settings['maximumBeltDistanceNative'])
        bottom = surface_distances(tab['vertices'][endpoint['bottom']], leaf_pack,
                                   settings['maximumLeafDistanceNative'])
        leather = set(tab['materials']) == {'Leather'}
        tab_closed = closed([tab])
        result = dict(tab=tab['name'], status='PASS' if top['status'] == bottom['status'] == tab_closed['status'] == 'PASS' and leather else 'FAIL',
                      topToActualBelt=top, bottomToActualTopLeaf=bottom,
                      actualLeatherMaterial=leather, closedThickness=tab_closed)
        rivet = rivets.get((side, index))
        if rivet is not None:
            center = rivet['vertices'].mean(0)
            tab_distance = surface_distances(np.asarray([center]), pack([tab]), settings['maximumRivetDistanceNative'])
            leaf_distance = surface_distances(np.asarray([center]), leaf_pack, settings['maximumRivetDistanceNative'])
            _, vectors = np.linalg.eigh(np.cov(rivet['vertices'].T))
            axis = vectors[:, 0]
            nearest = leaf_pack['tree'].find_nearest(tuple(center))
            dot = 0. if nearest[1] is None else abs(float(np.dot(axis, np.asarray(nearest[1]))))
            orientation = dot >= settings['minimumRivetAxisNormalDot']
            rivet_closed = closed([rivet])
            rivet_ok = tab_distance['status'] == leaf_distance['status'] == rivet_closed['status'] == 'PASS' \
                and orientation and set(rivet['materials']) == {'Edge'}
            result['rivet'] = dict(object=rivet['name'], status='PASS' if rivet_ok else 'FAIL',
                actualThicknessAxis=axis.tolist(), actualLeafNormal=None if nearest[1] is None else list(nearest[1]),
                axisNormalAbsoluteDot=dot, minimumAxisNormalDot=settings['minimumRivetAxisNormalDot'],
                centerToTab=tab_distance, centerToLeaf=leaf_distance, closedMesh=rivet_closed)
            if not rivet_ok:
                result['status'] = 'FAIL'
        else:
            result['status'] = 'FAIL'
        attachment_rows.append(result)
    new_body, new_cloth, new_arm = [], [], []
    arm_surfaces = [row for row in armor if row['name'].startswith(('Glove ', 'Glove /', 'Forearm '))]
    arm_pack = pack(arm_surfaces) if arm_surfaces else None
    for surface in new_surfaces:
        hits, _, _ = intersections(body_pack, pack([surface]))
        new_body.extend(hit for hit in hits if visibility(body_rays, hit['midpointNative']))
        if arm_pack is not None:
            hits, _, _ = intersections(arm_pack, pack([surface]))
            new_arm.extend(hits)
        if surface['name'] not in overlay_names:
            hits, _, _ = intersections(cloth_pack, pack([surface]))
            new_cloth.extend(hits)
    lining_contacts=None
    if SETTINGS.get('enforceMovingClothClearance'):
        lining_contacts=continuous_cloth_body_contacts(source,cloth,profile)
    side_contacts = skirt_side_contacts(source, armor)
    side_deformation = skirt_side_deformation(armor, pose, references.setdefault('_side_edges', {}))
    cloth_deformation = skirt_cloth_deformation(armor,pose,references.setdefault('_cloth_edges',{}))
    plate_stack = skirt_plate_stack(armor,profile)
    shell_offsets = skirt_plate_shell_offsets(armor,profile)
    belt_layers=belt_cloth_contacts(armor,profile,pose)
    baseline_regression = {key: dict(before=baseline_contacts[key]['crossingTrianglePairs'],
                                     after=side_contacts[key]['crossingTrianglePairs'])
                           for key in ('body', 'cloth', 'allClothLayers', 'armArmor')}
    # Revised leaf shape/topology changes triangle-pair counts. They remain
    # explicit diagnostics in moving poses, rather than a misleading count
    # threshold or an assertion of accepted rigid articulation.
    enforce_moving_clearance = bool(SETTINGS.get('enforceMovingHipClearance'))
    rest_side_clear = not (enforce_moving_clearance or pose in ('t', 'a', 'cast')) or all(
        side_contacts[key]['crossingTrianglePairs'] == 0
        for key in ('body', 'cloth', 'allClothLayers', 'armArmor'))
    rest_clearance = None
    if pose == 't':
        skirt_body=fit.visible_skirt_body_sources(source,profile)
        skirt_sources = [row for row in skirt_body if row['sourcePart'] in
                         ('Tri Chest 0', 'Tri Groin 0', 'Tri Right Upper Leg', 'Tri Groin 1')]
        rest_clearance = fit.skirt_review(skirt_sources, cloth, fit.SurfaceRays(skirt_body),
                                          fit.bary_grid(FIT_SETTINGS['sampleGridDenominator']), profile, FIT_SETTINGS)
    fitted_waist = waist_fit_review(source, belt, profile)
    passed = complete and outer_complete and all(row['status'] == 'PASS' for row in binding_rows + trim_materials + overlay_rows + outer_rows + attachment_rows) \
        and (outer_laps is None or outer_laps['status'] == 'PASS') \
        and not new_body and not new_cloth and not new_arm and rest_side_clear \
        and (lining_contacts is None or lining_contacts['crossingTrianglePairs']==0) \
        and (belt_layers is None or not belt_layers['enforced'] or belt_layers['status'].startswith('PASS')) \
        and (rest_clearance is None or rest_clearance['status'] == 'PASS') \
        and (fitted_waist is None or fitted_waist['status'].startswith('PASS')) \
        and (not SETTINGS.get('enforceRigidHipPlates') or side_deformation['status'].startswith('PASS')) \
        and (plate_stack is None or plate_stack['status'].startswith('PASS')) \
        and (shell_offsets is None or shell_offsets['status'].startswith('PASS'))
    return dict(status='PASS bounded garment construction' if passed else 'FAIL',
        completeNamedAttachmentPairs=complete, expectedAttachmentPairs=sorted(expected),
        actualTabPairs=sorted(tabs), actualRivetPairs=sorted(rivets),
        completeOuterPanelsAndFacings=outer_complete, expectedOuterPanels=outer_count,
        actualBinding=binding_rows, actualTrimMaterials=trim_materials,
        actualOuterPanelLaps=outer_laps,
        overlays=overlay_rows, outerPanels=outer_rows, attachments=attachment_rows,
        newGarmentToVisibleBody=summarize(new_body), newAttachmentToContinuousCloth=summarize(new_cloth),
        newGarmentToArmArmor=summarize(new_arm),
        actualContinuousClothToVisibleBody=lining_contacts,
        actualMainBeltToClothStack=belt_layers,
        sideHipKnownContacts=side_contacts, sideHipDeformationAdvisory=side_deformation,
        textileDeformationAdvisory=cloth_deformation,
        actualPlateStack=plate_stack, actualShellOffsets=shell_offsets,
        baselineSideHipContactCounts=baseline_regression,
        neutralSideHipContactClear=rest_side_clear,
        movingHipClearanceEnforced=enforce_moving_clearance,
        restContinuousClothCoverage=rest_clearance,
        actualWaistbandFit=fitted_waist,
        contactPolicy='Only tab/target-leaf attachment contact is intentional. No new BODY/main-cloth transverse contact is excluded. '
            + ('Every tested pose requires side-Hip BODY, cloth layers and arm armor to have zero transverse contacts.'
               if enforce_moving_clearance else
               'Side-Hip contacts in stride/sit remain KNOWN ISSUE diagnostics; T/A/cast side-Hip contacts must remain clear.')
            + ' Exact tangent contact is not penetration. This is bounded stored-pose acceptance, not native or all-animation certification.',
        scope='Actual layered cloth, all endpoint-band vertices, complete weights, rivet thickness-axis/target-surface geometry, and bounded stored-pose contacts. Metadata alone never establishes attachment.')

def main():
    global SETTINGS, FIT_SETTINGS, EPS
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--study-dir', type=Path, required=True)
    parser.add_argument('--profile', type=Path, required=True)
    parser.add_argument('--output', type=Path)
    parser.add_argument('--groups', choices=('all', 'footwear', 'hips', 'skirt'), default='all')
    parser.add_argument('--before-dir', type=Path,
                        help='For skirt diagnostics only: side-Hip contact reference, default V8')
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    study = args.study_dir.resolve()
    profile_path = args.profile.resolve()
    default_report = 'skirt_construction_review.json' if args.groups == 'skirt' else 'construction_fit_review.json'
    output = args.output.resolve() if args.output else study / default_report
    bundle = neck.input_bundle(profile_path)
    profile = bundle['profile']
    SETTINGS = profile['constructionChecks']
    FIT_SETTINGS = profile['fitChecks']
    EPS = SETTINGS['crossingEpsilonNative']
    for key in ('rigidEdgeToleranceNative', 'projectedFootprintToleranceNative', 'topologyWeldToleranceNative', 'crossingEpsilonNative'):
        assert SETTINGS[key] > 0, (key, 'Expected positive developer-facing tolerance')
    reference = fit.resolve(SETTINGS['referenceHeadScene'])
    poses = ('t', 'a', 'cast', 'stride', 'sit') if args.groups != 'footwear' else ('t', 'stride', 'sit')
    paths = [*bundle['paths'], reference, *(study / f'armor_{p}_pose.blend' for p in poses)]
    before_dir = None
    if args.groups == 'skirt':
        before_dir = args.before_dir.resolve() if args.before_dir else ROOT / 'docs/assets/dark_seducer/frame_fit_v8'
        paths.extend(before_dir / f'armor_{pose}_pose.blend' for pose in poses)
    before = {str(p): fit.sha256(p) for p in paths}
    bpy.ops.wm.open_mainfile(filepath=str(reference))
    head = bpy.data.objects[neck.HEAD_NAME]
    reference_head = np.array([v.co[:] for v in head.data.vertices])
    reference_faces = [tuple(f.vertices) for f in head.data.polygons]
    scope = ('Bounded actual garment layers, complete cloth weights, belt/tab/leaf endpoints, oriented rivets and new garment/body/cloth contacts. Existing moving side-Hip contacts and metal bending are separate KNOWN ISSUE diagnostics, not new articulation acceptance.'
             if args.groups == 'skirt' else
             'Bounded actual shoe construction and bilateral source-foot coverage in stored authoring poses.'
             if args.groups == 'footwear' else
             'Bounded actual rigid-Hip weights/edges and noncoplanar BODY/cloth crossings, with shoe construction included only for groups=all.')
    if args.groups == 'skirt' and SETTINGS.get('enforceMovingHipClearance'):
        scope = ('Bounded actual garment layers, full source-derived weights, belt/tab/leaf endpoints, oriented rivets, '
                 'and BODY/cloth/arm contacts in every stored pose. Moving side-Hip clearance is enforced; metal edge '
                 'rigidity is enforced only when separately configured. All formed upper/lower metal stacks are checked.')
    result = dict(status='RUNNING', scope=scope + ' Not complete collision, all-motion, native delivery or art acceptance.', groups=args.groups, profile=str(profile_path), study=str(study), inputSha256=before, checkerSha256=fit.sha256(Path(__file__)), settings=SETTINGS, bodyInputReview=bundle['bodyReceipt'], headSourceReview=bundle['sourceReceipt'], referenceHeadScene=str(reference), poses={})
    if args.groups == 'skirt':
        result['baselineDirectory'] = str(before_dir)
        result['posedContinuousClothCoverage'] = fit.pose_cloth_review(study, profile_path)
    rest = {}
    for pose in poses:
        scene = study / f'armor_{pose}_pose.blend'
        baseline_contacts = None
        if args.groups == 'skirt':
            bpy.ops.wm.open_mainfile(filepath=str(before_dir / f'armor_{pose}_pose.blend'))
            _, baseline_source, baseline_armor = collect_scene()
            baseline_contacts = skirt_side_contacts(baseline_source, baseline_armor)
        bpy.ops.wm.open_mainfile(filepath=str(scene))
        source_receipt, _ = neck.source_review(profile, bundle['body'], bundle['head'])
        graph, source, armor = collect_scene()
        head = bpy.data.objects[neck.HEAD_NAME]
        actual = np.array([v.co[:] for v in head.data.vertices])
        same = actual.shape == reference_head.shape and [tuple(f.vertices) for f in head.data.polygons] == reference_faces
        error = float(abs(actual - reference_head).max() / fit.S) if same else None
        row = dict(sourceReadback=source_receipt, headFrozenFromV5=dict(status='PASS' if same and error < FIT_SETTINGS['poseRestMatrixTolerance'] else 'FAIL', sameStoredTopology=same, maximumStoredPositionErrorNative=error))
        if args.groups in ('all', 'footwear') and pose in ('t', 'stride', 'sit'):
            skin = [r for r in source if r['sourcePart'] not in fit.UNDERWEAR]
            foot = next((r for r in source if r['sourcePart'] == 'Tri Right Foot'))
            boots = [r for r in armor if r['name'].startswith('Boot /')]
            assert foot['vertices'][:, 0].min() < 0 < foot['vertices'][:, 0].max(), 'Expected the actual bilateral source-foot mesh'
            row['footwearCoverage'] = fit.footwear_review(foot, skin, boots, fit.bary_grid(FIT_SETTINGS['sampleGridDenominator']), FIT_SETTINGS)
            row['footwearCoverage']['sourceMeshContainsBothPhysicalSides'] = True
            if pose == 't':
                row['shoeConstruction'] = {str(s): shoe_construction(armor, s) for s in (-1, 1)}
        if args.groups in ('all', 'hips'):
            row['hipConstruction'] = hip_review(source, armor, pose, rest)
        if args.groups == 'skirt':
            row['skirtConstruction'] = skirt_construction(source, armor, pose, rest, profile, baseline_contacts)
        result['poses'][pose] = row
        output.write_text(json.dumps(result, indent=2) + '\n')
        print('CONSTRUCTION_POSE', pose, 'hip', row.get('hipConstruction', {}).get('status'),
              'foot', row.get('footwearCoverage', {}).get('status'),
              'skirt', row.get('skirtConstruction', {}).get('status'), flush=True)
    result['inputFilesUnchanged'] = all((fit.sha256(Path(p)) == v for p, v in before.items()))
    assert result['inputFilesUnchanged'], 'Read-only review input changed'
    failures = []
    for pose, row in result['poses'].items():
        for name in ('headFrozenFromV5', 'footwearCoverage', 'hipConstruction', 'skirtConstruction'):
            if name in row and (not row[name]['status'].startswith('PASS')):
                failures.append(f'{pose}/{name}')
        for side, value in row.get('shoeConstruction', {}).items():
            if value['status'] != 'PASS':
                failures.append(f'{pose}/shoeConstruction/{side}')
    result['failures'] = failures
    if args.groups == 'skirt' and not result['posedContinuousClothCoverage']['status'].startswith('PASS'):
        failures.append('posedContinuousClothCoverage')
    result['status'] = 'FAIL' if failures else 'PASS bounded construction witnesses'
    output.write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps(dict(status=result['status'], output=str(output), failures=failures)), flush=True)
    if failures:
        raise SystemExit(1)
if __name__ == '__main__':
    main()
