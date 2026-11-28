#!/usr/bin/env python3
"""Read-only regression for the actual closed-skirt BVH miss and real openings.

Run in Blender with -- --study-dir DIR --profile JSON --output JSON.
Use --require-bvh-miss for the archived V12 integrated-trial witness. Only the
JSON report is written; all removed triangles exist in memory only.
"""
import argparse
from collections import Counter
import json
from pathlib import Path
import sys

import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
import check_dark_seducer_fit as fit


def synthetic_triangle():
    return dict(name='Strict negative-control triangle', faces=np.array([[0, 1, 2]]),
        triangles=np.array([[[0., 0., 0.], [1., 0., 0.], [0., 1., 0.]]]))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--study-dir', type=Path, required=True)
    parser.add_argument('--profile', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--require-bvh-miss', action='store_true')
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    scene = args.study_dir.resolve() / 'armor_t_pose.blend'
    profile_path = args.profile.resolve()
    inputs = {str(p): fit.sha256(p) for p in (scene, profile_path)}
    profile = json.loads(profile_path.read_text())
    bpy.ops.wm.open_mainfile(filepath=str(scene))
    assert bpy.context.scene['armorStudyProfileSha256'] == inputs[str(profile_path)]
    graph = bpy.context.evaluated_depsgraph_get()
    source = [fit.evaluated_surface(obj, graph) for obj in bpy.data.collections['Body reference'].objects if obj.type == 'MESH']
    cloth = fit.evaluated_surface(bpy.data.objects['Skirt / continuous opaque cloth'], graph)
    edges = Counter(tuple(sorted((int(a), int(b)))) for face in cloth['faces'] for a, b in zip(face, np.roll(face, -1)))
    assert edges and set(edges.values()) == {2}, 'Positive witness must actually be closed'
    assert np.isfinite(cloth['vertices']).all() and np.all(cloth['areas'] > 1e-12)
    body = next(row for row in source if row['sourcePart'] == 'Tri Groin 0')
    point = body['vertices'][71].copy()
    waist = fit.measured_skirt_waist(cloth, profile['geometry']['skirt'])
    direction = point.copy(); direction[:2] -= waist['actualOriginXY']; direction[2] = 0.
    direction /= np.linalg.norm(direction)
    pad = profile['fitChecks']['rayPadNative']
    origin = point + direction * pad
    legacy = fit.SurfaceRays([cloth]); actual = fit.SurfaceRays([cloth], strict_on_miss=True)
    legacy_hit = legacy.hit(origin, -direction)
    if args.require_bvh_miss:
        assert legacy_hit is None, 'Expected the archived exact BVH miss, not another fixture'
    strict_hit = actual._strict_hit(origin, -direction)
    current_hit = actual.hit(origin, -direction)
    assert strict_hit is not None and current_hit is not None and current_hit['distance'] < pad
    assert strict_hit['rayMethod'] == 'strictFloat64TriangleFallback' and min(strict_hit['strictBarycentric']) >= 0.
    if args.require_bvh_miss:
        assert current_hit['rayMethod'] == 'strictFloat64TriangleFallback'
    visible = fit.visible_skirt_body_sources(source, profile)
    selected = [row for row in visible if row['sourcePart'] in ('Tri Chest 0', 'Tri Groin 0', 'Tri Right Upper Leg', 'Tri Groin 1')]
    body_rays = fit.SurfaceRays(visible)
    grid = fit.bary_grid(profile['fitChecks']['sampleGridDenominator'])
    positive = fit.skirt_review(selected, cloth, body_rays, grid, profile, profile['fitChecks'])
    assert positive['status'] == 'PASS'
    # Remove real front faces around the original missed ray, including both
    # sides of its thickness; the remaining back wall must not count as cover.
    centers = cloth['triangles'].mean(axis=1)
    removed = (abs(centers[:, 0]) < .6) & (centers[:, 1] > 0.) & (abs(centers[:, 2] - point[2]) < .6)
    assert removed.any()
    broken = dict(cloth)
    for key in ('faces', 'triangles', 'normals', 'areas', 'oneSided'):
        broken[key] = cloth[key][~removed]
    broken['materials'] = [value for value, keep in zip(cloth['materials'], ~removed) if keep]
    broken_rays = fit.SurfaceRays([broken], strict_on_miss=True)
    broken_hit = broken_rays.hit(origin, -direction)
    assert broken_hit is None or broken_hit['distance'] > pad, 'Actual front hole must remain uncovered'
    hole = fit.skirt_review(selected, broken, body_rays, grid, profile, profile['fitChecks'])
    assert hole['status'] == 'FAIL'
    assert sum(row['counts']['missingClothHits'] + row['counts']['outsideCloth'] for row in hole['samples'].values()) > 0
    # Test the strict path itself at and just beyond exact triangle boundaries.
    # An AABB-only candidate outside the hypotenuse is not an accepted hit.
    triangle = fit.SurfaceRays([synthetic_triangle()], strict_on_miss=True)
    boundary = triangle._strict_hit([.5, .5, 1.], [0., 0., -1.])
    assert boundary is not None and boundary['strictBarycentric'][0] == 0.
    negative_cases = [
        ('outsideHypotenuse', [.5, .5 + 1e-12, 1.], [0., 0., -1.]),
        ('outsideAABB', [-1e-12, .5, 1.], [0., 0., -1.]),
        ('behindOrigin', [.2, .2, -1.], [0., 0., -1.]),
        ('parallel', [.2, .2, 1.], [1., 0., 0.]),
        ('zeroDirection', [.2, .2, 1.], [0., 0., 0.]),
        ('nonfiniteOrigin', [float('nan'), .2, 1.], [0., 0., -1.]),
    ]
    for name, case_origin, case_direction in negative_cases:
        assert triangle._strict_hit(case_origin, case_direction) is None, name
    unchanged = all(fit.sha256(Path(name)) == value for name, value in inputs.items())
    assert unchanged
    result = dict(status='PASS strict actual ray recovery and real-hole/outside-triangle rejection',
        checkerSha256=fit.sha256(Path(__file__)), fitCheckerSha256=fit.sha256(Path(fit.__file__)),
        inputSha256=inputs, actualClosedEdges=len(edges), originalBodyPointNative=point.tolist(),
        legacyBVHMissRequired=args.require_bvh_miss, legacyBVHHit=legacy_hit,
        strictOriginalRayHit=strict_hit, currentOriginalRayHit=current_hit,
        originalRayCounters=dict(actual.strict_receipt), positiveActualCoverage=positive,
        negativeActualFrontHole=dict(status='PASS rejected actual removed front faces',
            removedTriangles=int(removed.sum()), originalRayHit=broken_hit, review=hole),
        exactTriangleBoundaryHit=boundary, rejectedStrictNegativeCases=[row[0] for row in negative_cases],
        inputFilesUnchanged=unchanged,
        scope='QA precision only: strict original evaluated triangles on an opt-in BVH miss. Actual saved neutral geometry and in-memory negative controls; not full collision, motion, native or artistic acceptance.')
    args.output.resolve().write_text(json.dumps(result, indent=2) + '\n')
    print('STRICT_RAY_REGRESSION', result['status'], args.output, flush=True)


if __name__ == '__main__':
    main()
