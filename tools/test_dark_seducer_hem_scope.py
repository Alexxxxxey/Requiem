#!/usr/bin/env python3
"""Read-only actual hem-scope proof with above-cut and real-hole controls.

Run in Blender with -- --study-dir DIR --profile JSON --output JSON.
The model/profile stay unchanged. Removed interior triangles exist in memory.
"""
import argparse
import json
from pathlib import Path
import sys

import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
import check_dark_seducer_fit as fit


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--study-dir', type=Path, required=True)
    parser.add_argument('--profile', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    scene = args.study_dir.resolve() / 'armor_t_pose.blend'; path = args.profile.resolve()
    inputs = {str(p): fit.sha256(p) for p in (scene, path)}
    profile = json.loads(path.read_text()); config = profile['geometry']['skirt']; settings = profile['fitChecks']
    bpy.ops.wm.open_mainfile(filepath=str(scene))
    assert bpy.context.scene['armorStudyProfileSha256'] == inputs[str(path)]
    graph = bpy.context.evaluated_depsgraph_get()
    sources = [fit.evaluated_surface(obj, graph) for obj in bpy.data.collections['Body reference'].objects if obj.type == 'MESH']
    cloth = fit.evaluated_surface(bpy.data.objects['Skirt / continuous opaque cloth'], graph)
    visible = fit.visible_skirt_body_sources(sources, profile)
    selected = [row for row in visible if row['sourcePart'] in ('Tri Chest 0', 'Tri Groin 0', 'Tri Right Upper Leg', 'Tri Groin 1')]
    body_rays = fit.SurfaceRays(visible); cloth_rays = fit.SurfaceRays([cloth], strict_on_miss=True)
    grid = fit.bary_grid(settings['sampleGridDenominator'])
    waist = fit.measured_skirt_waist(cloth, config); hem = fit.measured_skirt_hem(cloth)
    # Reproduce the earlier flat-minimum-Z demand at every actual visible sample.
    # Every failed demand must be proven below its own real camera-side cut.
    previous_failures = []
    for source in selected:
        for point, receipt in fit.samples(source, grid):
            if not config['z'][0] + settings['rayEpsilonNative'] < point[2] < config['z'][1] - settings['rayEpsilonNative']:
                continue
            direction = point - np.r_[waist['actualOriginXY'], point[2]]
            length = np.linalg.norm(direction)
            if length <= settings['rayEpsilonNative']:
                continue
            direction /= length
            theta = np.arctan2(direction[0], direction[1])
            if point[2] >= float(np.interp(theta, waist['angles'], waist['heights'])) - settings['rayEpsilonNative']:
                continue
            origin = point + direction * settings['rayPadNative']
            body_hit = body_rays.hit(origin, -direction)
            if body_hit is None or abs(body_hit['distance'] - settings['rayPadNative']) > settings['visibilityDepthToleranceNative']:
                continue
            hit = cloth_rays.hit(origin, -direction)
            gap = None if hit is None else settings['rayPadNative'] - hit['distance']
            if gap is not None and gap >= -settings['visibilityDepthToleranceNative']:
                continue
            bottom = fit.projected_skirt_hem(hem, point, direction)
            assert bottom is not None and point[2] < bottom['heightNative'], 'A genuine coverage failure must not be excused by hem scope'
            previous_failures.append(dict(**receipt, pointNative=point.tolist(), previousClothAheadNative=gap,
                actualHem=bottom, heightBelowActualHemNative=bottom['heightNative'] - float(point[2])))
    assert previous_failures, 'Expected actual above-flat-minimum samples below the angular cut'
    positive = fit.skirt_review(selected, cloth, body_rays, grid, profile, settings)
    assert positive['status'] == 'PASS' and positive.get('actualHemBoundary')
    assert sum(row['counts']['belowActualHemBoundary'] for row in positive['samples'].values()) >= len(previous_failures)
    # Same screen X/XY, just above the actual local cut: it must not be excluded
    # and an actual front cloth surface must be ahead of this geometric probe.
    above = np.array(previous_failures[0]['pointNative'])
    above[2] = previous_failures[0]['actualHem']['heightNative'] + .1
    direction = above - np.r_[waist['actualOriginXY'], above[2]]; direction /= np.linalg.norm(direction)
    above_bottom = fit.projected_skirt_hem(hem, above, direction)
    assert above_bottom is not None and above[2] > above_bottom['heightNative']
    above_hit = cloth_rays.hit(above + direction * settings['rayPadNative'], -direction)
    assert above_hit is not None and above_hit['distance'] < settings['rayPadNative']
    # Remove a real, interior front patch well above the measured lower cut.
    # Boundary scope must not use those new in-memory face edges as a hem.
    centers = cloth['triangles'].mean(axis=1)
    remove = (abs(centers[:, 0]) < 3.) & (centers[:, 1] > 0.) & (centers[:, 2] > 73.) & (centers[:, 2] < 78.)
    assert remove.any()
    broken = dict(cloth)
    for key in ('faces', 'triangles', 'normals', 'areas', 'oneSided'):
        broken[key] = cloth[key][~remove]
    broken['materials'] = [value for value, keep in zip(cloth['materials'], ~remove) if keep]
    hole = fit.skirt_review(selected, broken, body_rays, grid, profile, settings)
    assert hole['status'] == 'FAIL'
    assert hole['actualHemBoundary'] == positive['actualHemBoundary']
    assert sum(row['counts']['missingClothHits'] + row['counts']['outsideCloth'] for row in hole['samples'].values()) > 0
    unchanged = all(fit.sha256(Path(name)) == value for name, value in inputs.items()); assert unchanged
    result = dict(status='PASS actual lower-hem scope and retained above-cut/hole demands',
        checkerSha256=fit.sha256(Path(__file__)), fitCheckerSha256=fit.sha256(Path(fit.__file__)), inputSha256=inputs,
        actualHemBoundary=hem['receipt'], previousFlatCoverageFailures=previous_failures,
        positiveActualCoverage=positive,
        sameXYAboveActualHem=dict(pointNative=above.tolist(), actualHem=above_bottom,
            excludedBelowHem=False, actualRequiredClothHit=above_hit),
        negativeActualInteriorHole=dict(status='PASS rejected real interior hole above the unchanged actual hem',
            removedTriangles=int(remove.sum()), review=hole),
        inputFilesUnchanged=unchanged,
        scope='Actual neutral lower source boundary and visible BODY probes; no global ROI change, ignored hole or expanded tolerance. No motion, native or art acceptance.')
    args.output.resolve().write_text(json.dumps(result, indent=2) + '\n')
    print('HEM_SCOPE_REGRESSION', result['status'], len(previous_failures), args.output, flush=True)


if __name__ == '__main__':
    main()
