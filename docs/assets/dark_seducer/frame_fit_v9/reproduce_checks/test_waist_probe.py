#!/usr/bin/env python3
"""Read-only actual curved-waist coverage regression and below-waist hole control.

Run through Blender --python followed by -- --study-dir DIR --profile JSON.
Only JSON evidence is written; actual source scenes and profiles stay unchanged.
"""
import argparse
import copy
import json
from pathlib import Path
import sys

import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[5]
sys.path.insert(0, str(ROOT / 'tools'))
import check_dark_seducer_fit as fit



def actual_review(scene, profile):
    bpy.ops.wm.open_mainfile(filepath=str(scene))
    graph = bpy.context.evaluated_depsgraph_get()
    sources = [fit.evaluated_surface(obj, graph) for obj in bpy.data.collections['Body reference'].objects if obj.type == 'MESH']
    cloth = fit.evaluated_surface(bpy.data.objects['Skirt / continuous opaque cloth'], graph)
    selected = [row for row in sources if row['sourcePart'] in ('Tri Chest 0', 'Tri Groin 0', 'Tri Right Upper Leg', 'Tri Groin 1')]
    retained = [row for row in sources if row['sourcePart'] not in fit.UNDERWEAR or row['sourcePart'] == 'Tri Groin 1']
    rays = fit.SurfaceRays(retained)
    grid = fit.bary_grid(profile['fitChecks']['sampleGridDenominator'])
    return selected, cloth, rays, grid


def review(source, cloth, rays, grid, profile):
    return fit.skirt_review(source, cloth, rays, grid, profile, profile['fitChecks'])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--study-dir', type=Path, required=True)
    parser.add_argument('--profile', type=Path, required=True)
    parser.add_argument('--reference-dir', type=Path, default=ROOT / 'docs/assets/dark_seducer/frame_fit_v8')
    parser.add_argument('--reference-profile', type=Path, default=ROOT / 'tools/body_assets/dark_seducer_frame_fit_v8.json')
    parser.add_argument('--output', type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    study, path = args.study_dir.resolve(), args.profile.resolve()
    reference, reference_profile = args.reference_dir.resolve(), args.reference_profile.resolve()
    profile = json.loads(path.read_text())
    paths = [path, study / 'armor_t_pose.blend', reference_profile, reference / 'armor_t_pose.blend']
    inputs = {str(p): fit.sha256(p) for p in paths}
    source, cloth, rays, grid = actual_review(paths[1], profile)
    positive = review(source, cloth, rays, grid, profile)
    assert positive['status'] == 'PASS' and positive.get('actualWaistBoundary')
    # Remove an actual front surface patch below the real waist, in memory only.
    # A curved-waist ROI must still reject the resulting exposed source samples.
    centers = cloth['triangles'].mean(axis=1)
    remove = (abs(centers[:, 0]) < 3.) & (centers[:, 1] > 0.) & (centers[:, 2] > 73.) & (centers[:, 2] < 78.)
    assert remove.any()
    broken = dict(cloth)
    for name in ('faces', 'triangles', 'normals', 'areas', 'oneSided'):
        broken[name] = cloth[name][~remove]
    broken['materials'] = [material for material, keep in zip(cloth['materials'], ~remove) if keep]
    negative_hole = review(source, broken, rays, grid, profile)
    assert negative_hole['status'] == 'FAIL'
    assert sum(row['counts']['missingClothHits'] + row['counts']['outsideCloth'] for row in negative_hole['samples'].values()) > 0
    flat = copy.deepcopy(profile)
    flat['geometry']['skirt'].pop('garmentConstruction')
    old_flat_roi = review(source, cloth, rays, grid, flat)
    assert old_flat_roi['status'] == 'FAIL' and 'actualWaistBoundary' not in old_flat_roi
    old_profile = json.loads(reference_profile.read_text())
    old_inputs = actual_review(paths[3], old_profile)
    historical = review(*old_inputs, old_profile)
    assert historical['status'] == 'PASS' and 'actualWaistBoundary' not in historical
    unchanged = all(fit.sha256(Path(name)) == value for name, value in inputs.items())
    assert unchanged
    output = args.output.resolve() if args.output else study / 'waist_probe_regression.json'
    result = dict(status='PASS actual curved-waist ROI, below-waist hole rejection and historical flat-waist regression',
        checkerSha256=fit.sha256(Path(__file__)), fitCheckerSha256=fit.sha256(Path(fit.__file__)),
        inputSha256=inputs, positiveCurrent=positive,
        negativeActualHole=dict(status='PASS rejected actual missing front cloth patch', removedTriangles=int(remove.sum()), review=negative_hole),
        obsoleteFlatROINegative=dict(status='PASS historical flat ROI distinguishes the authorised exposed curved waist', review=old_flat_roi),
        historicalV8=historical, inputFilesUnchanged=unchanged,
        scope='Actual saved neutral scenes and an in-memory removed surface patch; not full solid containment, animation, native or artistic acceptance')
    output.write_text(json.dumps(result, indent=2) + '\n')
    print('WAIST_PROBE_REGRESSION', result['status'], output, flush=True)


if __name__ == '__main__':
    main()
