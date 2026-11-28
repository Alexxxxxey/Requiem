#!/usr/bin/env python3
"""Actual shell-pair regression, including boundary miter and corner negatives.

Run in Blender with -- --scene BLEND --profile JSON --rejected-scene BLEND
--rejected-profile JSON --output JSON. Historical V11 is a positive control.
The only write is evidence; every scene/profile remains unchanged.
"""
import argparse
import json
from pathlib import Path
import sys

import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
import check_dark_seducer_construction as construction
import check_dark_seducer_fit as fit
from dark_seducer_plate_chart import get_plate_grid_shape


def actual_review(scene, profile, factor):
    bpy.ops.wm.open_mainfile(filepath=str(scene))
    construction.SETTINGS = dict(profile['constructionChecks'])
    construction.SETTINGS['maxPlateShellVertexOffsetFactor'] = factor
    _, _, armor = construction.collect_scene()
    return armor, construction.skirt_plate_shell_offsets(armor, profile)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--scene', type=Path, required=True)
    parser.add_argument('--profile', type=Path, required=True)
    parser.add_argument('--rejected-scene', type=Path, required=True)
    parser.add_argument('--rejected-profile', type=Path, required=True)
    parser.add_argument('--reference-scene', type=Path, default=ROOT / 'docs/assets/dark_seducer/frame_fit_v11/armor_t_pose.blend')
    parser.add_argument('--reference-profile', type=Path, default=ROOT / 'tools/body_assets/dark_seducer_frame_fit_v11.json')
    parser.add_argument('--maximum-offset-factor', type=float, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    paths = [value.resolve() for value in (args.scene, args.profile, args.rejected_scene,
        args.rejected_profile, args.reference_scene, args.reference_profile)]
    inputs = {str(path): fit.sha256(path) for path in paths}
    current_profile, bad_profile, old_profile = [json.loads(paths[index].read_text()) for index in (1, 3, 5)]
    factor = args.maximum_offset_factor
    if 'maxPlateShellVertexOffsetFactor' in current_profile['constructionChecks']:
        assert current_profile['constructionChecks']['maxPlateShellVertexOffsetFactor'] == factor
    _, rejected = actual_review(paths[2], bad_profile, factor)
    assert rejected['status'].startswith('FAIL')
    assert all(row['actualWallCorrespondence']['status'] == 'PASS' for row in rejected['plates'])
    assert any(row['maximumBoundaryOffsetNative'] > row['maximumAllowedOffsetNative'] for row in rejected['plates'])
    _, historical = actual_review(paths[4], old_profile, factor)
    assert historical['status'].startswith('PASS')
    armor, current = actual_review(paths[0], current_profile, factor)
    assert current['status'].startswith('PASS')
    # Mutate a real inner boundary corner on a temporary evaluated mesh copy.
    # Source count, topology/walls and nominal thickness remain unchanged, so
    # only the measured physical extension can reject this negative control.
    target_name = 'Hip -1 / curved leaf 1'
    original = next(row for row in armor if row['name'] == target_name)
    obj = bpy.data.objects[target_name]
    plate_config = current_profile['geometry']['skirt']['sculptedPlates']
    rows,columns=get_plate_grid_shape(plate_config,1);count=rows*columns
    source_edges = {}
    for face in obj.data.polygons:
        ids = list(face.vertices)
        if max(ids) >= count:
            continue
        for a, b in zip(ids, ids[1:] + ids[:1]):
            key = tuple(sorted((int(a), int(b)))); source_edges[key] = source_edges.get(key, 0) + 1
    corner = min(index for edge, value in source_edges.items() if value == 1 for index in edge)
    evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get()); temporary = evaluated.to_mesh()
    try:
        temporary.vertices[corner + count].co.x += current_profile['geometry']['skirt']['sculptedPlates']['thicknessNative'] * factor * 8 * fit.S
        mutated = dict(original)
        mutated['vertices'] = np.asarray([evaluated.matrix_world @ vertex.co for vertex in temporary.vertices], dtype=float) / fit.S
        negative_armor = [mutated if row['name'] == target_name else row for row in armor]
        negative = construction.skirt_plate_shell_offsets(negative_armor, current_profile)
    finally:
        evaluated.to_mesh_clear()
    changed = next(row for row in negative['plates'] if row['object'] == target_name)
    assert negative['status'].startswith('FAIL') and changed['actualWallCorrespondence']['status'] == 'PASS'
    assert changed['maximumBoundaryOffsetNative'] > changed['maximumAllowedOffsetNative']
    restored = construction.skirt_plate_shell_offsets(armor, current_profile)
    assert restored['status'].startswith('PASS')
    unchanged = all(fit.sha256(Path(name)) == value for name, value in inputs.items()); assert unchanged
    result = dict(status='PASS actual full-shell boundary and corner controls',
        checkerSha256=fit.sha256(Path(__file__)), constructionCheckerSha256=fit.sha256(Path(construction.__file__)),
        inputSha256=inputs, maximumOffsetFactorApplied=factor,
        positiveRepairedActual=current, positiveHistoricalV11=historical,
        negativeActualRejectedMiter=dict(status='PASS rejected actual old miter spikes', review=rejected),
        negativeTemporaryInnerCorner=dict(status='PASS rejected actual evaluated inner-boundary displacement',
            object=target_name, frontVertex=corner, innerVertex=corner + count, review=negative),
        restoredOriginalActual=restored, inputFilesUnchanged=unchanged,
        scope='All actual evaluated paired vertices and verified boundary walls; historical/rejected scenes read only and one temporary actual mesh mutation. No metadata-only acceptance, native, full-contact or all-motion claim.')
    args.output.resolve().write_text(json.dumps(result, indent=2) + '\n')
    print('SHELL_OFFSET_REGRESSION', result['status'], args.output, flush=True)


if __name__ == '__main__':
    main()
