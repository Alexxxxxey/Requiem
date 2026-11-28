"""Independent asset and weighted-pose checks for the shoulder study.

These tests do not certify anatomy, native animations or all joint collisions.
"""
import argparse
import json
from pathlib import Path
import unittest

import numpy as np


def pose_points(body, row, degrees):
    """Independent linear skinning for the authoring UpperArm-only rotation."""
    p = np.asarray(row['vertices'], float)
    q, total = p.copy(), np.zeros(len(p))
    moving = {}
    for bone, data in body['bones'].items():
        current = bone
        while current:
            if current in ('Bip01 L UpperArm', 'Bip01 R UpperArm'):
                moving[bone] = current
                break
            current = body['bones'][current]['parent']
    for rows in row['weights'].values():
        a = np.asarray(rows)
        np.add.at(total, a[:, 0].astype(int), a[:, 1])
    assert np.all(total > 0)
    for bone, rows in row['weights'].items():
        if bone not in moving:
            continue
        pivot = np.asarray(body['bones'][moving[bone]]['world'])[:3, 3]
        angle = np.radians(degrees*np.sign(pivot[0]))
        c, s = np.cos(angle), np.sin(angle)
        rotation = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
        a = np.asarray(rows)
        ids, weights = a[:, 0].astype(int), a[:, 1]
        delta = (p[ids]-pivot)@rotation.T+pivot-p[ids]
        q[ids] += delta*(weights/total[ids])[:, None]
    return q


def area(points, faces):
    tri = points[faces]
    return np.linalg.norm(np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0]), axis=1)/2


class ShoulderStudyChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.before = json.loads(BEFORE.read_text())
        cls.after = json.loads(AFTER.read_text())
        cls.old = {m['name']: m for m in cls.before['meshes']}
        cls.new = {m['name']: m for m in cls.after['meshes']}

    def test_contract_and_changes_are_local(self):
        self.assertEqual(self.before['bones'], self.after['bones'])
        self.assertEqual(set(self.old), set(self.new))
        for name, row in self.new.items():
            old = self.old[name]
            for key in ('faces', 'uv', 'nativeLayout', 'sourceVertices'):
                self.assertEqual(old[key], row[key], (name, key))
            p, q = np.asarray(old['vertices']), np.asarray(row['vertices'])
            allowed = (abs(p[:, 0]) > 7) & (abs(p[:, 0]) < 28) & (p[:, 2] > 99) & (p[:, 2] < 122.5)
            np.testing.assert_array_equal(p[~allowed], q[~allowed], err_msg=name)
            self.assertGreater(float(area(q, np.asarray(row['faces'])).min()), 1e-10)
            normals = np.asarray(row['normals'])
            self.assertTrue(np.isfinite(normals).all(), name)
            np.testing.assert_allclose(np.linalg.norm(normals, axis=1), 1, atol=1e-6)
            total = np.zeros(len(p))
            for bone, rows in row['weights'].items():
                self.assertIn(bone, self.after['bones'])
                a = np.asarray(rows)
                self.assertTrue(np.all(a[:, 1] >= 0), (name, bone))
                np.add.at(total, a[:, 0].astype(int), a[:, 1])
            np.testing.assert_allclose(total, 1, atol=2e-6)
            if name not in ('Tri Chest 0', 'Tri Left Upper Arm', 'Tri Right Upper Arm'):
                self.assertEqual(old['weights'], row['weights'], name)
            elif old['weights'] != row['weights']:
                self.assertEqual(old['weights'], row['sourceWeights'], name)
                for bone in set(old['weights']) | set(row['weights']):
                    before_weights, after_weights = np.zeros(len(p)), np.zeros(len(p))
                    for index, value in old['weights'].get(bone, []):
                        before_weights[index] = value
                    for index, value in row['weights'].get(bone, []):
                        after_weights[index] = value
                    np.testing.assert_array_equal(before_weights[~allowed], after_weights[~allowed],
                                                  err_msg=(name, bone))
                if name.endswith('Upper Arm'):
                    moving = np.zeros(len(p))
                    for bone, values in old['weights'].items():
                        if any(token in bone for token in (' UpperArm', ' Forearm', ' Hand', ' Finger')):
                            for index, value in values:
                                moving[index] += value
                    rigid = moving >= .98
                    for bone in set(old['weights']) | set(row['weights']):
                        before_weights, after_weights = np.zeros(len(p)), np.zeros(len(p))
                        for index, value in old['weights'].get(bone, []):
                            before_weights[index] = value
                        for index, value in row['weights'].get(bone, []):
                            after_weights[index] = value
                        np.testing.assert_array_equal(before_weights[rigid], after_weights[rigid],
                                                      err_msg=('Protected rigid arm', name, bone))

    def test_old_native_copier_refuses_to_discard_owned_weights(self):
        from requiem_body import native_copy
        self.assertTrue(any(row.get('sourceWeights') != row['weights']
                            for row in self.after['meshes'] if 'sourceWeights' in row))
        with self.assertRaisesRegex(AssertionError, 'skin-weight export'):
            native_copy(Path('/source-not-read-by-weight-guard.nif'), self.after, {})

    def test_coincident_root_points_stay_together_through_poses(self):
        rows = [self.new[n] for n in ('Tri Chest 0', 'Tri Left Upper Arm', 'Tri Right Upper Arm')]
        original = np.concatenate([row['sourceVertices'] for row in rows])
        groups = {}
        for i, key in enumerate(np.round(original, 4)):
            if 7 < abs(key[0]) < 26 and 99 < key[2] < 122:
                groups.setdefault(tuple(key), []).append(i)
        pairs = [ids for ids in groups.values() if len(ids) > 1]
        self.assertGreater(len(pairs), 50)
        for degrees in (-45, 0, 45, 75):
            posed = np.concatenate([pose_points(self.after, row, degrees) for row in rows])
            spread = max(float(np.ptp(posed[ids], axis=0).max()) for ids in pairs)
            self.assertLess(spread, .0002, degrees)
            for row in rows:
                self.assertTrue(np.isfinite(pose_points(self.after, row, degrees)).all())

    def test_arm_root_pose_compression_improves(self):
        results = []
        for name in ('Tri Left Upper Arm', 'Tri Right Upper Arm'):
            old, new = self.old[name], self.new[name]
            p, q, faces = np.asarray(old['vertices']), np.asarray(new['vertices']), np.asarray(old['faces'])
            centers = p[faces].mean(1)
            root = (abs(centers[:, 0]) > 8) & (abs(centers[:, 0]) < 24) & (centers[:, 2] > 101) & (centers[:, 2] < 119)
            old_ratio = area(pose_points(self.before, old, 75), faces)[root]/area(p, faces)[root]
            new_ratio = area(pose_points(self.after, new, 75), faces)[root]/area(q, faces)[root]
            results.append((old_ratio, new_ratio))
        old_ratio, new_ratio = [np.concatenate([r[i] for r in results]) for i in (0, 1)]
        self.assertGreater(float(new_ratio.min()), float(old_ratio.min()))
        self.assertGreaterEqual(float(np.quantile(new_ratio, .1)), float(np.quantile(old_ratio, .1))*.95)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--before', type=Path, required=True)
    parser.add_argument('--after', type=Path, required=True)
    args, rest = parser.parse_known_args()
    BEFORE, AFTER = args.before, args.after
    unittest.main(argv=[__file__]+rest, verbosity=2)
