"""Bounded asset checks for the whole-body study, not anatomy acceptance."""
import argparse
import hashlib
import json
from pathlib import Path
import unittest

import numpy as np

from build_requiem_ribcage_study import build, DEFAULT_STUDY
from requiem_body import DEFAULT_PROFILE, ROOT


def section_points(body, names, height):
    points = []
    for row in body['meshes']:
        if row['name'] not in names:
            continue
        tri = np.asarray(row['vertices'])[np.asarray(row['faces'])]
        for corner in range(3):
            a, b = tri[:, corner], tri[:, (corner+1) % 3]
            dz = b[:, 2]-a[:, 2]
            hit = (abs(dz) > 1e-10) & ((a[:, 2]-height)*(b[:, 2]-height) <= 0)
            t = (height-a[hit, 2])/dz[hit]
            points.extend(a[hit]+t[:, None]*(b[hit]-a[hit]))
    assert points, (names, height)
    return np.asarray(points)


class AnatomyStudyChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source_bytes = SOURCE.read_bytes()
        base = json.loads(DEFAULT_PROFILE.read_text())
        old = json.loads(DEFAULT_STUDY.read_text())
        new = json.loads((ROOT/'tools/body_assets/female_fit_anatomy_study_v2.json').read_text())
        cls.before, _ = build(SOURCE, base, old)
        cls.after, cls.review = build(SOURCE, base, new)
        cls.old = {r['name']: r for r in cls.before['meshes']}

    def test_source_rig_uv_weights_and_protected_endpoints(self):
        self.assertEqual(self.before['bones'], self.after['bones'])
        for row in self.after['meshes']:
            old = self.old[row['name']]
            for key in ('faces', 'uv', 'weights', 'nativeLayout', 'sourceVertices'):
                self.assertEqual(old[key], row[key], (row['name'], key))
            if row['name'] in ('Tri Left hand', 'Tri Right Hand', 'Tri Right Foot'):
                self.assertEqual(old['vertices'], row['vertices'], row['name'])
            if row['name'] == 'Tri Neck':
                keep = np.asarray(row['sourceVertices'])[:, 2] >= 122.5
                np.testing.assert_array_equal(np.asarray(old['vertices'])[keep],
                                              np.asarray(row['vertices'])[keep])
        self.assertEqual(hashlib.sha256(self.source_bytes).hexdigest(),
                         hashlib.sha256(SOURCE.read_bytes()).hexdigest())

    def test_whole_surface_has_no_new_fold_or_degenerate_triangle(self):
        for row in self.after['meshes']:
            old = self.old[row['name']]
            faces = np.asarray(row['faces'])
            a, b = np.asarray(old['vertices'])[faces], np.asarray(row['vertices'])[faces]
            na = np.cross(a[:, 1]-a[:, 0], a[:, 2]-a[:, 0])
            nb = np.cross(b[:, 1]-b[:, 0], b[:, 2]-b[:, 0])
            self.assertTrue(np.all(np.linalg.norm(nb, axis=1) > 1e-10), row['name'])
            self.assertTrue(np.all((na*nb).sum(1) > 0), row['name'])
            normals = np.asarray(row['normals'])
            self.assertTrue(np.isfinite(normals).all())
            np.testing.assert_allclose(np.linalg.norm(normals, axis=1), 1, atol=1e-6)
        self.assertEqual(self.review['strictChartOverlaps'], 0)
        posterior = self.review['posteriorSurfaceValidation']
        self.assertEqual(posterior['strictXZChartOverlaps'], 0)
        self.assertTrue(posterior['fullCorePosteriorOrientationPreserved'])
        self.assertFalse(posterior['sourceGeometryDeleted'])
        self.assertGreater(self.review['wholeBodyRefinement']['minimumSampledJacobian'], .5)

    def test_silhouette_changes_address_waist_glutes_and_calf_without_thin_knees(self):
        torso, hip = ('Tri Chest 0',), ('Tri Groin 0', 'Tri Right Upper Leg')
        leg = ('Tri Right Upper Leg', 'Tri Right Knee', 'Tri Right Ankle')
        def width(body, names, z):
            points = section_points(body, names, z)
            # Native source parts contain mirrored geometry. Measure one calf,
            # rather than both legs plus the unchanged space between them.
            if names == leg:
                points = points[points[:, 0] > 0]
            return float(np.ptp(points[:, 0]))
        self.assertGreater(width(self.after, torso, 94)/width(self.before, torso, 94), 1.03)
        self.assertLess(width(self.after, torso, 104)/width(self.before, torso, 104), .99)
        calf_ratio = width(self.after, leg, 31)/width(self.before, leg, 31)
        self.assertGreater(calf_ratio, .8)
        self.assertLess(calf_ratio, .95)
        self.assertGreater(width(self.after, leg, 43.5)/width(self.before, leg, 43.5), .99)
        self.assertGreater(section_points(self.after, hip, 76)[:, 1].min(),
                           section_points(self.before, hip, 76)[:, 1].min()+.3)
        self.assertLess(section_points(self.after, hip, 68.6)[:, 1].min(),
                        section_points(self.before, hip, 68.6)[:, 1].min()-.1)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, required=True)
    args, remaining = parser.parse_known_args()
    SOURCE = args.source
    unittest.main(argv=[__file__]+remaining, verbosity=2)
