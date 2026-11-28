"""Independent proportion-field asset checks; no native/anatomical acceptance."""
import argparse
import json
from pathlib import Path
import unittest

import numpy as np

from test_requiem_anatomy_study import section_points
from test_requiem_shoulder_study import pose_points


class ProportionStudyChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.before = json.loads(BEFORE.read_text())
        cls.after = json.loads(AFTER.read_text())
        cls.old = {row['name']: row for row in cls.before['meshes']}
        cls.new = {row['name']: row for row in cls.after['meshes']}

    def test_actual_contract_and_unchanged_regions(self):
        self.assertEqual(self.before['bones'], self.after['bones'])
        self.assertEqual(set(self.old), set(self.new))
        for name, new in self.new.items():
            old = self.old[name]
            for key in ('faces', 'uv', 'weights', 'nativeLayout', 'sourceVertices', 'sourceWeights'):
                self.assertEqual(old.get(key), new.get(key), (name, key))
            p, q = np.asarray(old['vertices']), np.asarray(new['vertices'])
            np.testing.assert_array_equal(p[:, 1:], q[:, 1:], err_msg=name)
            protected = (p[:, 2] <= 82) | (p[:, 2] >= 102) | (abs(p[:, 0]) >= 20)
            np.testing.assert_array_equal(p[protected], q[protected], err_msg=name)
            np.testing.assert_array_equal(np.asarray(old['normals'])[protected], np.asarray(new['normals'])[protected])
            if any(s in name.lower() for s in ('hand', 'forearm', 'wrist', 'foot', 'neck')):
                np.testing.assert_array_equal(p, q, err_msg=name)

    def test_surface_orientation_and_normal_transport(self):
        for name, new in self.new.items():
            old = self.old[name]
            f = np.asarray(new['faces'])
            p, q = np.asarray(old['vertices']), np.asarray(new['vertices'])
            a, b = p[f], q[f]
            na = np.cross(a[:, 1]-a[:, 0], a[:, 2]-a[:, 0])
            nb = np.cross(b[:, 1]-b[:, 0], b[:, 2]-b[:, 0])
            self.assertTrue(np.all((na*nb).sum(1) > 0), name)
            self.assertTrue(np.all(np.linalg.norm(nb, axis=1) > 1e-10), name)
            n = np.asarray(new['normals'])
            self.assertTrue(np.isfinite(n).all(), name)
            np.testing.assert_allclose(np.linalg.norm(n, axis=1), 1, atol=1e-6)

    def test_whole_waist_has_gentle_lower_minimum_without_pelvis_or_calf_change(self):
        def widths(body):
            heights = np.arange(86, 101, .125)
            widths = [float(abs(section_points(body, ('Tri Chest 0', 'Tri Groin 0'), z)[:, 0]).max()) for z in heights]
            return heights, np.asarray(widths)
        z, a = widths(self.before)
        _, b = widths(self.after)
        self.assertGreater(b.min()/a.min(), .9)
        self.assertLess(b.min()/a.min(), .95)
        self.assertGreaterEqual(z[b.argmin()], 90)
        self.assertLessEqual(z[b.argmin()], 94)
        self.assertLess(abs(b[(z >= 92) & (z <= 98)]).min(), b[(z >= 97) & (z <= 99)].min())
        # Similar total calf/pelvic size must not be sacrificed to this change.
        for name in ('Tri Right Knee', 'Tri Right Ankle', 'Tri Right Upper Leg'):
            self.assertEqual(self.old[name]['vertices'], self.new[name]['vertices'])

    def test_shared_seams_stay_coherent_in_authoring_poses(self):
        names = ('Tri Chest 0', 'Tri Groin 0', 'Tri Left Upper Arm', 'Tri Right Upper Arm')
        rows = [self.new[n] for n in names]
        original = np.concatenate([self.old[n]['vertices'] for n in names])
        groups = {}
        for i, key in enumerate(np.round(original, 4)):
            groups.setdefault(tuple(key), []).append(i)
        groups = [g for g in groups.values() if len(g) > 1]
        self.assertGreater(len(groups), 100)
        for degrees in (0, 45, 75, -45):
            points = np.concatenate([pose_points(self.after, row, degrees) for row in rows])
            self.assertLess(max(float(np.ptp(points[g], axis=0).max()) for g in groups), .0002)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--before', type=Path, required=True)
    parser.add_argument('--after', type=Path, required=True)
    args, rest = parser.parse_known_args()
    BEFORE, AFTER = args.before, args.after
    unittest.main(argv=[__file__]+rest, verbosity=2)
