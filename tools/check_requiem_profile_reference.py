"""Read-only sagittal-depth audit against the existing Body3 drawings.

This evidence compares actual rest-mesh section extrema with explicit drawn
pixel intervals. It is not a body editor, an anatomy verdict or a prescription
to translate the torso to match a different pose. Only the output JSON is
written; all input hashes are checked again before completion.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
REFERENCE_ROOT = ROOT / 'docs/assets/character_visuals/body3_b4_reference_v1/color'
AUDIT_ROOT = ROOT / 'docs/assets/bodies/female_fit_v1'


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def section(body, names, height):
    """Independent intersection of source triangle edges with horizontal plane."""
    values = []
    for row in body['meshes']:
        if row['name'] not in names:
            continue
        tri = np.asarray(row['vertices'], float)[np.asarray(row['faces'], int)]
        for i in range(3):
            a, b = tri[:, i], tri[:, (i+1) % 3]
            dz = b[:, 2]-a[:, 2]
            chosen = (abs(dz) > 1e-10) & ((a[:, 2]-height)*(b[:, 2]-height) <= 0)
            t = (height-a[chosen, 2])/dz[chosen]
            values.extend(a[chosen]+t[:, None]*(b[chosen]-a[chosen]))
    assert values, (names, height)
    points = np.asarray(values)
    back, front = float(points[:, 1].min()), float(points[:, 1].max())
    return {'backY': back, 'frontY': front, 'depthY': front-back,
            'sectionCenterY': (back+front)/2, 'edgeIntersections': len(points)}


def drawn_interval(rgb, y, crop):
    """Explicit skin/chroma scan; exclusions below control cloth/occlusion use.

    The threshold is not a semantic skin classifier: linen can share chroma.
    Save the complete substantial runs and flag covered rows rather than claim
    that a threshold can recover hidden anatomy.
    """
    row = rgb[y, crop[0]:crop[1]].astype(int)
    mask = (row[:, 0]-row[:, 1] > 6) & (row[:, 0] > 70)
    original = mask.copy()
    mask[1:-1] |= original[:-2] & original[2:]
    indices = np.flatnonzero(mask)
    groups = np.split(indices, np.where(np.diff(indices) > 1)[0]+1)
    groups = [g for g in groups if len(g) >= 4]
    assert groups, (y, crop)
    runs = [[int(g[0]+crop[0]), int(g[-1]+crop[0])] for g in groups]
    return {'rowY': y, 'backPixelX': runs[0][0], 'frontPixelX': runs[-1][1],
            'substantialChromaRuns': runs, 'edgeUncertaintyPixelsEach': 2,
            'method': 'R-G>6,R>70; bridge isolated single highlight pixels; runs>=4; explicit visibility flags govern use'}


def build(before_path, after_path, output_path):
    before_path, after_path, output_path = map(Path, (before_path, after_path, output_path))
    registration_path = AUDIT_ROOT / 'proportion_study_v4/concept_comparison/registration.json'
    projection_path = AUDIT_ROOT / 'proportion_study_v4/concept_comparison/model_projections.json'
    inputs = [before_path, after_path, registration_path, projection_path,
              REFERENCE_ROOT/'body_turnaround.png', REFERENCE_ROOT/'body_turnaround_t_pose.png']
    resolved = [p.resolve() for p in inputs]
    assert output_path.resolve() not in resolved, 'Never overwrite an input'
    assert output_path.resolve().is_relative_to(ROOT/'docs/assets'), 'Evidence output only'
    hashes = {str(p.resolve()): sha(p) for p in inputs}
    before, after = [json.loads(p.read_text()) for p in (before_path, after_path)]
    registration = json.loads(registration_path.read_text())
    projections = json.loads(projection_path.read_text())
    expected_before = str(before_path.resolve())
    assert projections['sourceSha256'].get(expected_before) == hashes[expected_before], 'Registration baseline differs'
    assert before['bones'] == after['bones'], 'This audit expects the retained rig'
    by_name = {row['name']: row for row in after['meshes']}
    assert set(by_name) == {row['name'] for row in before['meshes']}
    for row in before['meshes']:
        q = by_name[row['name']]
        assert row['faces'] == q['faces']
        np.testing.assert_array_equal(np.asarray(row['vertices'])[:, [0, 2]],
                                      np.asarray(q['vertices'])[:, [0, 2]])
    result = {'date': '2026-11-18',
        'status': 'TESTED / reproducible pixel and actual-section evidence only',
        'sourceHashes': hashes, 'toolSha256': sha(Path(__file__)),
        'inputsModified': False, 'geometryOrPoseEdited': False,
        'scope': 'Translation-invariant sagittal depths, not calibrated anatomy or native-motion proof',
        'registration': 'Existing isotropic sole/deltoid scale; ankle-surface axis for horizontal overlay. No per-part warp.',
        'measurementUncertaintyNativeApprox': [1, 2],
        'uncertaintyLimits': ['Each drawn edge about2pixels; floor/shoulder anchors approximate',
            'Different knee height and posture shift anatomical correspondence',
            'Original A-profile arm partly occludes torso; T-profile preferred',
            'Opaque chest/hip cloth cannot establish bare surface',
            'Model proxy head excluded; no whole-figure anatomical diagnosis'],
        'policy': 'Do not infer a corrective whole-torso Y translation from ankle-aligned outline offsets',
        'references': []}
    regions = [('bareAbdomen', ('Tri Chest 0', 'Tri Groin 0'), (84, 88, 92, 96)),
               ('bareThigh', ('Tri Right Upper Leg', 'Tri Right Knee'), (50, 55, 58, 60))]
    pelvis_y = float(np.asarray(before['bones']['Bip01 Pelvis']['world'])[1, 3])
    for ref in registration['references']:
        cfg = ref['views']['profile']
        image_path = REFERENCE_ROOT/ref['file']
        rgb = np.asarray(Image.open(image_path).convert('RGB'))
        anchors = projections['poses'][ref['pose']]['views']['profile']['anchors']
        ppm = ((cfg['floorY']-cfg['shoulderY']) /
               (anchors['shoulderCrestNativeZ']-anchors['soleNativeZ']))
        crop = (995, 1155) if ref['id'] == 't' else (495, 665)
        entry = {'id': ref['id'], 'file': str(image_path.relative_to(ROOT)),
            'sha256': sha(image_path), 'role': 'primary T-profile' if ref['id']=='t' else 'secondary A-profile with occlusion caution',
            'registrationPose': ref['pose'], 'pixelsPerNativeUnit': ppm,
            'profileScanCropX': list(crop),
            'floorY': cfg['floorY'], 'shoulderY': cfg['shoulderY'],
            'ankleAnchorPixelX': cfg['axisX'],
            'modelAnkleSurfaceAxisNativeY': anchors['profileAnkleAxisNativeY'],
            'modelSoleNativeZ': anchors['soleNativeZ'],
            'modelShoulderCrestNativeZ': anchors['shoulderCrestNativeZ'],
            'regions': []}
        for region, names, heights in regions:
            records = []
            for z in heights:
                pixel_y = round(cfg['floorY']-(z-anchors['soleNativeZ'])*ppm)
                drawn = drawn_interval(rgb, pixel_y, crop)
                reference_depth = (drawn['frontPixelX']-drawn['backPixelX'])/ppm
                old, new = section(before, names, z), section(after, names, z)
                excluded = ref['id'] != 't' and region == 'bareAbdomen' and z == 96
                caution = []
                if ref['id'] != 't':
                    caution.append('Arm may obscure true posterior torso edge in the A drawing')
                if excluded:
                    caution.append('Near/inside chest-wrap lower boundary: retained for transparency but excluded as bare target')
                if region == 'bareThigh' and z == 60 and ref['id'] != 't':
                    caution.append('Near hip-wrap hem; lower confidence thanZ50–58')
                record = {'nativeZ': z, 'modelParts': list(names), 'drawnInterval': drawn,
                    'referenceDepthNative': reference_depth,
                    'referenceDepthEdgeUncertaintyNative': 4/ppm,
                    'useAsBareSurfaceEvidence': not excluded,
                    'cautions': caution, 'before': old, 'after': new,
                    'beforeDepthMinusReferencePercent': (old['depthY']/reference_depth-1)*100,
                    'afterDepthMinusReferencePercent': (new['depthY']/reference_depth-1)*100,
                    'actualDepthChangePercent': (new['depthY']/old['depthY']-1)*100}
                if region == 'bareAbdomen' and z == 92:
                    ankle_y = anchors['profileAnkleAxisNativeY']
                    offsets = {side: (drawn[key]-cfg['axisX'])/ppm+ankle_y-old[value]
                               for side, key, value in [('back', 'backPixelX', 'backY'),
                                                        ('front', 'frontPixelX', 'frontY')]}
                    # Sensitivity demonstration only, not a geometry target.
                    pelvis_guess = 1071 if ref['id']=='t' else 576
                    pelvis_uncertainty = 6 if ref['id']=='t' else 8
                    entry['horizontalAnchorSensitivity'] = {
                        'atNativeZ': z, 'ankleAlignedEdgeOffsetNative': offsets,
                        'constantShiftCancellingMeanOffsetNative': sum(offsets.values())/2,
                        'hypotheticalDrawnPelvisAxisPixelX': pelvis_guess,
                        'drawnPelvisGuessUncertaintyPixels': pelvis_uncertainty,
                        'modelPelvisBoneNativeY': pelvis_y,
                        'pelvisAnchoredRelativeShiftNative': (pelvis_guess-cfg['axisX'])/ppm+ankle_y-pelvis_y,
                        'scope': 'Pelvis axis is an inference through opaque cloth; demonstrates registration/posture sensitivity, not measured joint position or recommended torso displacement'}
                records.append(record)
            entry['regions'].append({'region': region, 'records': records})
        result['references'].append(entry)
    for p in inputs:
        assert sha(p) == hashes[str(p.resolve())], ('Input changed during audit', p)
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(json.dumps(result, ensure_ascii=False, indent=2)+'\n')
    return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--before', type=Path, required=True)
    parser.add_argument('--after', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    evidence = build(args.before, args.after, args.output)
    print(json.dumps({r['id']: {region['region']: [
        {'z': row['nativeZ'], 'reference': round(row['referenceDepthNative'], 3),
         'before': round(row['before']['depthY'], 3), 'after': round(row['after']['depthY'], 3),
         'usableBare': row['useAsBareSurfaceEvidence']} for row in region['records']]
        for region in r['regions']} for r in evidence['references']}, ensure_ascii=False))
