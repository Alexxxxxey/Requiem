#!/usr/bin/env python3
"""Bounded checks for the uninstalled, raw-Robert shoulder/hip width trial.

The source/candidate comparisons use delivered geometry, not the builder's
reported measurements. Field samples test continuity/invertibility only; this
does not establish anatomical quality or native animation/equipment fit.
"""
import argparse
from collections import defaultdict
import hashlib
import itertools
import json
from pathlib import Path
import struct
import unittest

import numpy as np
from PIL import Image

from build_dark_seducer_blockout import export_body
from requiem_body import deform


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_STUDY = ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1'
SOURCE_SHA256 = 'd8245a982758795baf710f299f6a4e7fe6986d15a825604c65433efdd3887bcd'
CONTEXT = None


def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def supports(points, profile):
    """Bounds only, independently of the production field's interpolation."""
    x, _, z = np.asarray(points).T
    ax = abs(x)
    shoulder, pelvis = profile['frame']['shoulders'], profile['frame']['pelvis']
    upper = ((z > shoulder['verticalFade'][0]) & (z < shoulder['verticalFade'][-1])
             & (ax > shoulder['medialFade'][0]) & (ax < shoulder['armEndFade'][-1]))
    lower = ((z > pelvis['verticalFade'][0]) & (z < pelvis['verticalFade'][-1])
             & (ax > pelvis['medialFade'][0]))
    return upper, lower


def triangles(row):
    return np.asarray(row['vertices'])[np.asarray(row['faces'])]


def section_span(rows, names, z):
    """Intersect actual source/candidate triangle edges with a horizontal plane."""
    points = []
    for row in rows:
        if row['name'] not in names:
            continue
        for triangle in triangles(row):
            for a, b in ((0, 1), (1, 2), (2, 0)):
                p, q = triangle[a], triangle[b]
                if p[2] == q[2] or not min(p[2], q[2]) <= z <= max(p[2], q[2]):
                    continue
                points.append(p[0] + (q[0]-p[0])*(z-p[2])/(q[2]-p[2]))
    assert len(points) > 2
    return float(max(points)-min(points))


def load(args):
    study = args.study_dir.resolve()
    report = json.loads((study/'build_report.json').read_text())
    source_json = json.loads((study/'source_body.json').read_text())
    body = json.loads((study/'body.json').read_text())
    profile = json.loads((study/'profile.json').read_text())
    source_path = args.source.resolve() if args.source else Path(source_json['source']).resolve()
    model = study/report['nativeModel']
    paths = [source_path, study/'source_body.json', study/'body.json', study/'profile.json']
    # These pins describe the historical uninstalled-trial build. The failed
    # runtime was explicitly removed on2026-11-20; current deployment is checked
    # by test_requiem_visuals. Live pin checks require an explicit baseline.
    if args.installed_baseline:
        paths.extend(ROOT/name for name in profile['nativePreviewPins'])
    baseline = json.loads(args.installed_baseline.read_text()) if args.installed_baseline else None
    return dict(study=study, report=report, source_json=source_json, body=body,
        profile=profile, source_path=source_path, model=model,
        source=export_body(source_path), native=export_body(model), baseline=baseline,
        snapshots={str(path): digest(path) for path in paths})


class FrameStudyChecks(unittest.TestCase):
    def test_raw_source_provenance_and_historical_build_boundary(self):
        c, r = CONTEXT, CONTEXT['report']
        self.assertEqual(digest(c['source_path']), SOURCE_SHA256)
        self.assertEqual(c['source_json']['sha256'], SOURCE_SHA256)
        self.assertEqual(c['body']['sha256'], SOURCE_SHA256)
        self.assertEqual(c['profile']['sourceSha256'], SOURCE_SHA256)
        self.assertEqual(r['sourceNifSha256'], SOURCE_SHA256)
        for file, field in (('source_body.json', 'sourceBodyJsonSha256'), ('body.json', 'bodyJsonSha256'),
                            ('profile.json', 'profileSha256')):
            self.assertEqual(digest(c['study']/file), r[field])
        self.assertEqual(digest(Path(r['profileSource'])), r['profileSha256'])
        self.assertEqual(digest(c['model']), r['nativeSha256'])
        self.assertFalse(c['study'].is_relative_to(ROOT/'optional'))
        self.assertEqual(r['installedPreviewBefore'], r['installedPreviewAfter'])
        for name, expected in r['installedPreviewBefore'].items():
            self.assertIsNotNone(expected, name)
            if c['baseline'] is not None:
                self.assertEqual(digest(ROOT/name), expected, name)
                self.assertEqual(expected, c['baseline'][str((ROOT/name).resolve())], name)
        self.assertTrue(r['installedPreviewUnchanged'])
        self.assertFalse(r['newUnderwear'])
        self.assertFalse(r['gameplayOrSaveChanges'])

    def test_raw_reference_and_all_source_nonposition_contracts(self):
        c = CONTEXT
        self.assertEqual(c['source']['bones'], c['source_json']['bones'])
        self.assertEqual(c['source']['bones'], c['body']['bones'])
        self.assertEqual(len(c['body']['meshes']), 17)
        self.assertTrue(c['profile']['frameOnly'])
        self.assertEqual(c['profile']['frame']['pelvis']['depthGain'], 0)
        for raw, reference, candidate in zip(c['source']['meshes'], c['source_json']['meshes'], c['body']['meshes']):
            with self.subTest(mesh=raw['name']):
                # The binary decoder uses tuples for fixed-width weight/bind
                # rows; JSON correctly represents the same values as lists.
                json_raw = json.loads(json.dumps(raw))
                for key, value in json_raw.items():
                    self.assertEqual(reference[key], value, ('Raw reference differs', key))
                for key in ('name', 'sourceTexture', 'faces', 'uv', 'weights', 'renderState', 'nativeLayout'):
                    self.assertEqual(candidate[key], json_raw[key], key)
                self.assertEqual(candidate['sourceVertices'], raw['vertices'])
                self.assertNotIn('sourceWeights', candidate, 'This trial must retain raw source binding')

    def test_only_x_changes_in_bounded_shoulder_and_pelvis_regions(self):
        profile = CONTEXT['profile']
        moved_total = 0
        for raw, target in zip(CONTEXT['source']['meshes'], CONTEXT['body']['meshes']):
            before, after = np.asarray(raw['vertices']), np.asarray(target['vertices'])
            self.assertTrue(np.isfinite(after).all())
            np.testing.assert_array_equal(after[:, 1:], before[:, 1:])
            upper, lower = supports(before, profile)
            np.testing.assert_array_equal(after[~(upper | lower)], before[~(upper | lower)])
            changed = after[:, 0] != before[:, 0]
            moved_total += int(changed.sum())
            np.testing.assert_array_equal(np.asarray(target['normals'])[~changed], np.asarray(raw['normals'])[~changed])
            outward = np.sign(before[:, 0])*(after[:, 0]-before[:, 0])
            self.assertGreaterEqual(float(outward.min()), -1e-12)
            maximum = np.where(upper, profile['frame']['shoulders']['spreadPerSide'],
                               abs(before[:, 0])*profile['frame']['pelvis']['widthGain'])
            self.assertTrue(np.all(outward <= maximum+1e-12), raw['name'])
        self.assertGreater(moved_total, 500)
        self.assertLess(moved_total, sum(len(r['vertices']) for r in CONTEXT['body']['meshes']))

    def test_actual_width_increases_remain_a_small_trial(self):
        old, new = CONTEXT['source']['meshes'], CONTEXT['body']['meshes']
        for z in (108., 112.):
            width_before = section_span(old, {'Tri Chest 0'}, z)
            width_after = section_span(new, {'Tri Chest 0'}, z)
            self.assertTrue(.5 < width_after-width_before <= 1.600001, (z, width_before, width_after))
            self.assertTrue(1 < width_after/width_before < 1.09)
        for z in (70., 74.):
            names = {'Tri Groin 0', 'Tri Right Upper Leg'}
            ratio = section_span(new, names, z)/section_span(old, names, z)
            self.assertTrue(1.04 < ratio <= 1.070001, (z, ratio))
        hands = {'Tri Left hand', 'Tri Right Hand', 'Tri Right Foot', 'Tri Right Ankle', 'Tri Right Knee'}
        for raw, target in zip(old, new):
            if raw['name'] in hands:
                self.assertEqual(raw['vertices'], target['vertices'], raw['name'])

    def test_mirrored_field_and_existing_cross_part_seams_remain_coherent(self):
        old = np.concatenate([r['vertices'] for r in CONTEXT['source']['meshes']])
        new = np.concatenate([r['vertices'] for r in CONTEXT['body']['meshes']])
        mirrored = old*np.asarray([-1, 1, 1])
        np.testing.assert_array_equal(deform(mirrored, CONTEXT['profile']), new*np.asarray([-1, 1, 1]))
        ids = np.concatenate([np.full(len(r['vertices']), i) for i, r in enumerate(CONTEXT['source']['meshes'])])
        grid, matches, tolerance = defaultdict(list), 0, 1e-4
        offsets = list(itertools.product((-1, 0, 1), repeat=3))
        for i, point in enumerate(old):
            cell = np.floor(point/tolerance).astype(int)
            for delta in offsets:
                for j in grid.get(tuple(cell+delta), ()):
                    if ids[i] == ids[j]:
                        continue
                    distance = np.linalg.norm(point-old[j])
                    if distance > tolerance:
                        continue
                    matches += 1
                    new_distance = np.linalg.norm(new[i]-new[j])
                    self.assertLessEqual(new_distance, 1.4*distance+1e-10)
                    if distance == 0:
                        np.testing.assert_array_equal(new[i], new[j])
            grid[tuple(cell)].append(i)
        self.assertGreater(matches, 50, 'There must be real cross-part seam witnesses')

    def test_existing_faces_do_not_newly_collapse_or_reverse(self):
        minimum_area_ratio, minimum_orientation = float('inf'), 1.
        for raw, target in zip(CONTEXT['source']['meshes'], CONTEXT['body']['meshes']):
            before, after = triangles(raw), triangles(target)
            normal_before = np.cross(before[:, 1]-before[:, 0], before[:, 2]-before[:, 0])
            normal_after = np.cross(after[:, 1]-after[:, 0], after[:, 2]-after[:, 0])
            length_before, length_after = np.linalg.norm(normal_before, axis=1), np.linalg.norm(normal_after, axis=1)
            valid = length_before > 1e-10
            self.assertTrue(np.isfinite(after).all())
            self.assertTrue(np.all(length_after[valid] > 1e-10), raw['name'])
            ratio = length_after[valid]/length_before[valid]
            orientation = (normal_before[valid]*normal_after[valid]).sum(axis=1)/(length_before[valid]*length_after[valid])
            minimum_area_ratio = min(minimum_area_ratio, float(ratio.min()))
            minimum_orientation = min(minimum_orientation, float(orientation.min()))
        self.assertGreater(minimum_area_ratio, .75)
        self.assertGreater(minimum_orientation, .9)

    def test_sampled_field_determinant_stays_positive_between_vertices(self):
        profile = CONTEXT['profile']
        grid = np.asarray(list(itertools.product(np.linspace(-35, 35, 141), (-8., 0., 12.), np.linspace(49, 124, 151))))
        source = np.concatenate([r['vertices'] for r in CONTEXT['source']['meshes']])
        centroids = np.concatenate([triangles(r).mean(axis=1) for r in CONTEXT['source']['meshes']])
        samples = np.concatenate((source, centroids, grid))
        step = .0005
        columns = [(deform(samples+axis*step, profile)-deform(samples-axis*step, profile))/(2*step)
                   for axis in np.eye(3)]
        determinant = np.linalg.det(np.stack(columns, axis=2))
        self.assertTrue(np.isfinite(determinant).all())
        self.assertGreater(float(determinant.min()), .75)
        self.assertLess(float(determinant.max()), 1.4)
        # Probe the actual fade boundaries as well as the dense interior.
        a = np.asarray([[x, 0, z] for x in (0., 3., 6., 9., 12., 18., 29.5)
                        for z in (51., 65., 78., 90., 99., 106., 116., 122.)])
        self.assertLess(float(np.max(abs(deform(a+1e-6, profile)-deform(a-1e-6, profile)))), 1e-5)

    def test_native_roundtrip_keeps_source_weights_binds_and_float32_shapes(self):
        c = CONTEXT
        self.assertEqual(c['native']['bones'], c['source']['bones'])
        for raw, target, native in zip(c['source']['meshes'], c['body']['meshes'], c['native']['meshes']):
            with self.subTest(mesh=raw['name']):
                self.assertEqual(native['name'], raw['name'])
                for key in ('faces', 'uv', 'weights', 'renderState'):
                    self.assertEqual(native[key], raw[key], key)
                for key in ('vertices', 'normals'):
                    np.testing.assert_array_equal(np.asarray(native[key], dtype=np.float32),
                                                  np.asarray(target[key], dtype=np.float32))
                self.assertEqual(native['nativeLayout']['world'], raw['nativeLayout']['world'])
                self.assertEqual([r['inverseBind'] for r in native['nativeLayout']['boneSpheres']],
                                 [r['inverseBind'] for r in raw['nativeLayout']['boneSpheres']])
                # This writer retains source Y/Z and all unaffected native
                # normal bytes rather than reconstructing every source vertex.
                moved = np.asarray(raw['vertices'])[:, 0] != np.asarray(target['vertices'])[:, 0]
                np.testing.assert_array_equal(np.asarray(native['vertices'])[:, 1:], np.asarray(raw['vertices'])[:, 1:])
                np.testing.assert_array_equal(np.asarray(native['normals'])[~moved], np.asarray(raw['normals'])[~moved])

    def test_native_bounds_and_only_own_flat_preview_textures(self):
        c, raw = CONTEXT, CONTEXT['model'].read_bytes()
        self.assertNotIn(b'bbr\\', raw.lower())
        self.assertNotIn(b'bbr/', raw.lower())
        for row in c['native']['meshes']:
            points, layout = np.asarray(row['vertices']), row['nativeLayout']
            for sphere in [dict(offset=layout['boundsOffset'])]+layout['boneSpheres']:
                test = points
                if 'inverseBind' in sphere:
                    bind = sphere['inverseBind']
                    test = points[sphere['vertexIndices']] @ (np.reshape(bind[:9], (3, 3))*bind[12]).T + bind[9:12]
                *center, radius = struct.unpack_from('<4f', raw, sphere['offset'])
                self.assertGreaterEqual(radius, 0)
                self.assertLessEqual(float(np.linalg.norm(test-center, axis=1).max()), radius+1e-4)
            texture = row['sourceTexture'].replace('\\', '/')
            role = 'cloth' if row['name'] in ('Tri Chest 1', 'Tri Groin 1') else 'skin'
            self.assertEqual(texture, 'textures/Requiem/bodies/robert_frame_'+role+'_preview.dds')
            with Image.open(c['study']/'native'/texture) as image:
                self.assertEqual(image.size, (32, 32))
                self.assertEqual(image.convert('RGBA').getextrema(), tuple((v, v) for v in c['profile']['preview'][role+'RGBA']))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--study-dir', type=Path, default=DEFAULT_STUDY)
    parser.add_argument('--source', type=Path)
    parser.add_argument('--installed-baseline', type=Path)
    args = parser.parse_args()
    global CONTEXT
    CONTEXT = load(args)
    result = unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(FrameStudyChecks))
    for path, expected in CONTEXT['snapshots'].items():
        assert digest(path) == expected, ('Read-only input changed during tests', path)
    print('UNTESTED: anatomical preference, native assembly/motion/equipment; this is an uninstalled width trial')
    raise SystemExit(0 if result.wasSuccessful() else 1)


if __name__ == '__main__':
    main()
