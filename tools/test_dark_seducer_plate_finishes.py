#!/usr/bin/env python3
"""Read-only actual cut-wall/crown material positive and negative controls."""
import argparse
import hashlib
import json
from pathlib import Path
import sys

import bpy

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
from verify_requiem_body_scene import verify_formed_plate_finish
from dark_seducer_plate_chart import get_plate_grid_shape


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--scene', type=Path, required=True)
    parser.add_argument('--profile', type=Path, required=True)
    parser.add_argument('--reference-scene', type=Path, default=ROOT / 'docs/assets/dark_seducer/frame_fit_v12/armor_t_pose.blend')
    parser.add_argument('--reference-profile', type=Path, default=ROOT / 'tools/body_assets/dark_seducer_frame_fit_v12.json')
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    paths = [path.resolve() for path in (args.scene, args.profile, args.reference_scene, args.reference_profile)]
    pins = {str(path): digest(path) for path in paths}
    config = json.loads(paths[1].read_text())['geometry']['skirt']['sculptedPlates']
    reference = json.loads(paths[3].read_text())['geometry']['skirt']['sculptedPlates']
    assert config.get('shellRimMaterial') and not reference.get('shellRimMaterial')
    names = [f'Hip {side} / curved leaf {tier}' for side in (-1, 1) for tier in (0, 1)]
    bpy.ops.wm.open_mainfile(filepath=str(paths[2]))
    historical = [verify_formed_plate_finish(bpy.data.objects[name], reference) for name in names]
    bpy.ops.wm.open_mainfile(filepath=str(paths[0]))
    positive = [verify_formed_plate_finish(bpy.data.objects[name], config) for name in names]
    target = bpy.data.objects[names[0]]
    tier=int(target.name.rsplit(' ',1)[-1]);rows,columns=get_plate_grid_shape(config,tier);count=rows*columns
    negative = []
    for role, select, material in (
        ('wrong cut-wall material', lambda face: min(face.vertices) < count <= max(face.vertices), config['plateMaterial']),
        ('wrong crown material', lambda face: max(face.vertices) < count, config['shellRimMaterial']),
    ):
        face = next(face for face in target.data.polygons if select(face))
        original = face.material_index
        try:
            face.material_index = next(index for index, value in enumerate(target.data.materials) if value.name == material)
            try:
                verify_formed_plate_finish(target, config)
            except AssertionError as error:
                negative.append(dict(case=role, object=target.name, actualPolygon=face.index,
                    status='PASS rejected actual shell-face material mutation', reason=str(error)))
            else:
                raise AssertionError((role, 'Invalid actual plate finish was accepted'))
        finally:
            face.material_index = original
    restored = verify_formed_plate_finish(target, config)
    unchanged = all(digest(Path(path)) == pin for path, pin in pins.items())
    assert unchanged
    result = dict(status='PASS actual forged-plate face finishes and negative controls',
        inputSha256=pins, checkerSha256=digest(Path(__file__)),
        verifierSha256=digest(ROOT / 'tools/verify_requiem_body_scene.py'),
        currentActualPlateFinishes=positive, historicalSingleFinishV12=historical,
        negativeControls=negative, restoredActualPlateFinish=restored,
        inputFilesUnchanged=unchanged,
        scope='Actual saved paired shell polygons, all four cores; legacy exact single-finish contract retained. Wrong physical wall/crown assignments rejected in memory only. No saved scene, profile or material graph is modified; not native or full-clearance acceptance.')
    args.output.resolve().write_text(json.dumps(result, indent=2) + '\n')
    print('PLATE_FINISH_REGRESSION', result['status'], flush=True)


if __name__ == '__main__':
    main()
