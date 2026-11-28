#!/usr/bin/env python3
"""Read-only, bounded Dark Seducer ankle-flex authoring diagnostic.

Run with Blender, for example:
  blender --background --python-exit-code 1 \
    --python tools/check_dark_seducer_boot_flex.py -- \
    --study-dir docs/assets/dark_seducer/frame_fit_v7 \
    --profile tools/body_assets/dark_seducer_frame_fit_v7.json

Writes foot_flex_review.json and four foot_motion/*.png images. An optional
--output-dir relocates these artifacts. No input scene or model is saved.
The two 15-degree poses are deliberately limited art regression witnesses,
not a native-animation, complete-collision, or artistic-acceptance claim.
"""

import argparse
import hashlib
import json
import math
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import blender_dark_seducer_blockout as owner
import check_dark_seducer_construction as construction
import check_dark_seducer_fit as fit
import check_dark_seducer_neck as neck
import dark_seducer_body_input_checks as body_checks


FOOT_BONES = ('Bip01 L Foot', 'Bip01 R Foot')


def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def collect():
    graph = bpy.context.evaluated_depsgraph_get()
    source = [fit.evaluated_surface(obj, graph)
              for obj in bpy.data.collections['Body reference'].objects
              if obj.type == 'MESH']
    skin = [row for row in source if row['sourcePart'] not in fit.UNDERWEAR]
    foot = next(row for row in skin if row['sourcePart'] == 'Tri Right Foot')
    assert foot['vertices'][:, 0].min() < 0 < foot['vertices'][:, 0].max(), \
        'Expected the existing source-foot mesh to contain both physical feet'
    boots = [fit.evaluated_surface(obj, graph)
             for obj in bpy.data.collections['Armor'].objects
             if obj.type in ('MESH', 'CURVE') and obj.name.startswith('Boot')
             and not obj.hide_render]
    assert boots, 'Missing actual owned boot surfaces'
    return foot, skin, boots


def actual_relative_angles(rig):
    values = {}
    for side in ('L', 'R'):
        calf, foot = [rig.pose.bones[f'Bip01 {side} {part}'].matrix
                      @ rig.data.bones[f'Bip01 {side} {part}'].matrix_local.inverted()
                      for part in ('Calf', 'Foot')]
        values[side] = math.degrees((calf.inverted() @ foot).to_quaternion().angle)
    return values


def upper_closure(boots):
    result = {}
    for side in (-1, 1):
        rows = [row for row in boots
                if row['name'] == f'Boot / plain leather foot {side}'
                or row['name'].startswith(f'Boot / rounded last end {side} ')]
        assert len(rows) >= 3, ('Missing owned upper/caps', side)
        result[str(side)] = construction.closed(rows)
    return result


def render_images(output, case):
    scene = bpy.context.scene
    camera = scene.camera
    assert camera is not None, 'Missing existing authoring camera'
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 16
    scene.render.resolution_x = 900
    scene.render.resolution_y = 1000
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    camera.data.type = 'ORTHO'
    camera.data.ortho_scale = 29 * fit.S
    target = Vector((11, 5, 10)) * fit.S
    paths = []
    for view, eye in (('profile', (145, 2, 18)), ('front', (10, 165, 17))):
        camera.location = Vector(eye) * fit.S
        camera.rotation_euler = (target - camera.location).to_track_quat('-Z', 'Y').to_euler()
        path = output / f'{case}_{view}.png'
        scene.render.filepath = str(path)
        bpy.ops.render.render(write_still=True)
        assert path.is_file(), ('Missing rendered diagnostic image', path)
        paths.append(str(path))
    return paths


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--study-dir', type=Path, required=True)
    parser.add_argument('--profile', type=Path, required=True)
    parser.add_argument('--output-dir', type=Path,
                        help='Artifact root; defaults to study-dir')
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    study = args.study_dir.resolve()
    profile_path = args.profile.resolve()
    scene_path = study / 'armor_t_pose.blend'
    study_report = study / 'armor_study_report.json'
    output = args.output_dir.resolve() if args.output_dir else study
    images = output / 'foot_motion'
    images.mkdir(parents=True, exist_ok=True)
    report_path = output / 'foot_flex_review.json'

    inputs = neck.input_bundle(profile_path)
    profile = inputs['profile']
    saved_report = json.loads(study_report.read_text())
    assert saved_report['armorStudy']['profileSha256'] == digest(profile_path), \
        'Scene study report belongs to a different profile; wait for the matching build'
    construction.SETTINGS = profile['constructionChecks']
    construction.FIT_SETTINGS = profile['fitChecks']
    construction.EPS = construction.SETTINGS['crossingEpsilonNative']
    angles = tuple(float(value) for value in construction.SETTINGS['bootFlexAnglesDegrees'])
    angle_tolerance = float(construction.SETTINGS['bootFlexAngleToleranceDegrees'])
    assert len(angles) == 2 and all(math.isfinite(value) and value != 0 for value in angles) \
        and min(angles) < 0 < max(angles), 'Declare one flex pose in each direction'
    assert math.isfinite(angle_tolerance) and angle_tolerance > 0
    poses = tuple(('dorsiflexion' if value > 0 else 'plantarflexion', value)
                  for value in angles)
    protected = [*inputs['paths'], scene_path, study_report]
    before = {str(path): digest(path) for path in protected}
    grid = fit.bary_grid(profile['fitChecks']['sampleGridDenominator'])

    bpy.ops.wm.open_mainfile(filepath=str(scene_path))
    rig = bpy.data.objects['Robert reference rig — authoring only']
    source_receipt, _ = neck.source_review(profile, inputs['body'], inputs['head'])
    rig_reference = body_checks.authoring_rig_snapshot(rig)
    initial_angles = actual_relative_angles(rig)
    assert max(initial_angles.values()) < angle_tolerance, \
        ('The stored T scene already has relative ankle flex', initial_angles)
    foot, skin, boots = collect()
    baseline = fit.footwear_review(foot, skin, boots, grid, profile['fitChecks'])
    result = dict(
        status='RUNNING',
        scope='Two bounded authoring ankle-flex poses on both existing Foot bones. '
              'Actual source skin and leather are evaluated using unchanged six-direction '
              'node/interior coverage checks. Not native export, complete collision, '
              'all-motion or artistic acceptance.',
        inputSha256=before,
        checkerSha256=digest(Path(__file__)),
        study=str(study), profile=str(profile_path),
        bodyInputReview=inputs['bodyReceipt'], headSourceReview=inputs['sourceReceipt'],
        storedSourceReadback=source_receipt,
        initialCalfFootRelativeDegrees=initial_angles,
        requestedFlexAnglesDegrees=angles,
        angleNumericalToleranceDegrees=angle_tolerance,
        coverageSettings=profile['fitChecks'],
        baselineCoverage=baseline,
        cases=[], visualReview='UNREVIEWED actual diagnostic images retained')
    report_path.write_text(json.dumps(result, indent=2) + '\n')

    for name, degrees in poses:
        # Reopen the unchanged scene for each independent pose. No pose,
        # camera, render setting, or helper is written back to an input.
        bpy.ops.wm.open_mainfile(filepath=str(scene_path))
        rig = bpy.data.objects['Robert reference rig — authoring only']
        pose_before = {bone.name: np.asarray(bone.matrix_basis).copy()
                       for bone in rig.pose.bones}
        previous_owner = owner.RIG, owner.BODY
        try:
            owner.RIG, owner.BODY = rig, inputs['body']
            for bone in FOOT_BONES:
                owner.rotate_reference_bone(bone, 'X', degrees)
        finally:
            owner.RIG, owner.BODY = previous_owner
        bpy.context.view_layer.update()

        actual = actual_relative_angles(rig)
        angle_error = max(abs(value - abs(degrees)) for value in actual.values())
        assert angle_error < angle_tolerance, \
            ('Requested relative ankle flex was not exercised', name, actual)
        unchanged_basis = max(float(abs(np.asarray(bone.matrix_basis)
                                        - pose_before[bone.name]).max())
                              for bone in rig.pose.bones if bone.name not in FOOT_BONES)
        assert unchanged_basis == 0., 'The diagnostic changed another pose lane'
        rig_receipt = body_checks.compare_authoring_rig(rig, rig_reference)
        current_source, _ = neck.source_review(profile, inputs['body'], inputs['head'])
        foot, skin, boots = collect()
        coverage = fit.footwear_review(foot, skin, boots, grid, profile['fitChecks'])
        closure = upper_closure(boots)
        finite = all(np.isfinite(row['vertices']).all() for row in boots)
        passed = coverage['status'] == 'PASS' and finite \
            and all(row['status'] == 'PASS' for row in closure.values())
        row = dict(name=name, requestedWorldAxis='X', requestedDegrees=degrees,
                   actualCalfFootRelativeDegrees=actual,
                   maximumAngleErrorDegrees=angle_error,
                   nonFootPoseBasisMaximumChange=unchanged_basis,
                   status='PASS bounded authoring foot flex' if passed else 'FAIL',
                   actualRigUnchanged=rig_receipt,
                   storedSourceReadback=current_source,
                   coverage=coverage, posedUpperClosure=closure,
                   evaluatedBootVerticesFinite=finite,
                   images=render_images(images, name))
        result['cases'].append(row)
        report_path.write_text(json.dumps(result, indent=2) + '\n')
        print('BOOT_FLEX_CASE', name, row['status'], flush=True)

    result['inputFilesUnchanged'] = all(digest(Path(path)) == value
                                        for path, value in before.items())
    assert result['inputFilesUnchanged'], 'A read-only flex input changed during review'
    failures = [row['name'] for row in result['cases'] if not row['status'].startswith('PASS')]
    if baseline['status'] != 'PASS':
        failures.insert(0, 'baselineCoverage')
    result['failures'] = failures
    result['status'] = 'FAIL' if failures else 'PASS bounded authoring foot flex'
    result['savedInputSceneModified'] = False
    report_path.write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps(dict(status=result['status'], output=str(report_path), failures=failures)), flush=True)
    if failures:
        raise SystemExit(1)


if __name__ == '__main__':
    main()
