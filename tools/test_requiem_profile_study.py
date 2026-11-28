"""Independent mesh checks for bounded profile depth, not anatomy acceptance.

The tests inspect actual section intersections and authoring skinning rather
than reproducing the profile field or treating the AI drawing as metrology.
"""
import argparse
import json
from pathlib import Path
import unittest

import numpy as np

from test_requiem_anatomy_study import section_points
from test_requiem_shoulder_study import pose_points


def section_extent(body, names, height, single_leg=False):
    points = section_points(body, names, height)
    if single_leg:
        points = points[points[:, 0] > 0]
    assert len(points), (names, height)
    low, high = points.min(0), points.max(0)
    return {'depth': float(high[1]-low[1]),
            'centerY': float((high[1]+low[1])/2),
            'width': float(high[0]-low[0])}


def leg_pose_points(body, row, hip_degrees, knee_degrees):
    """Independent bounded sagittal LBS around stored R thigh/calf pivots.

    Calf/foot descendants receive knee then hip rotation; thigh descendants
    receive hip only. This is an authoring deformation probe, not a native KF.
    """
    p = np.asarray(row['vertices'], float)
    q = p.copy()
    bones = body['bones']
    hip = np.asarray(bones['Bip01 R Thigh']['world'])[:3, 3]
    knee = np.asarray(bones['Bip01 R Calf']['world'])[:3, 3]

    def descendant(name, ancestor):
        while name:
            if name == ancestor:
                return True
            name = bones[name]['parent']
        return False

    def rotate(points, degrees, pivot):
        angle = np.radians(degrees)
        c, s = np.cos(angle), np.sin(angle)
        matrix = np.asarray(((1, 0, 0), (0, c, -s), (0, s, c)))
        return (points-pivot)@matrix.T+pivot

    total = np.zeros(len(p))
    for values in row['weights'].values():
        a = np.asarray(values)
        np.add.at(total, a[:, 0].astype(int), a[:, 1])
    assert np.all(total > 0)
    for name, values in row['weights'].items():
        if not descendant(name, 'Bip01 R Thigh'):
            continue
        a = np.asarray(values)
        ids, weights = a[:, 0].astype(int), a[:, 1]
        moved = p[ids]
        if descendant(name, 'Bip01 R Calf'):
            moved = rotate(moved, knee_degrees, knee)
        moved = rotate(moved, hip_degrees, hip)
        q[ids] += (moved-p[ids])*(weights/total[ids])[:, None]
    return q


def triangle_areas(points, faces):
    tri = points[faces]
    return np.linalg.norm(np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0]), axis=1)/2


class ProfileStudyChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.before = json.loads(BEFORE.read_text())
        cls.after = json.loads(AFTER.read_text())
        cls.old = {row['name']: row for row in cls.before['meshes']}
        cls.new = {row['name']: row for row in cls.after['meshes']}

    def test_source_rig_topology_uv_weights_and_xz_are_exact(self):
        self.assertEqual(self.before['sha256'], self.after['sha256'])
        self.assertEqual(self.before['source'], self.after['source'])
        self.assertEqual(self.before['bones'], self.after['bones'])
        self.assertEqual(set(self.old), set(self.new))
        self.assertEqual(len(self.old), 17)
        changes = 0
        for name, new in self.new.items():
            old = self.old[name]
            for key in ('faces', 'uv', 'weights', 'sourceWeights', 'sourceVertices', 'nativeLayout', 'renderState'):
                self.assertEqual(old.get(key), new.get(key), (name, key))
            p, q = np.asarray(old['vertices']), np.asarray(new['vertices'])
            np.testing.assert_array_equal(p[:, [0, 2]], q[:, [0, 2]], err_msg=name)
            changes += int(np.any(p != q, axis=1).sum())
        self.assertGreater(changes, 500, 'No meaningful profile correction')

    def test_protected_head_arms_hips_calves_and_endpoints_are_exact(self):
        for name, new in self.new.items():
            old = self.old[name]
            p, q = np.asarray(old['vertices']), np.asarray(new['vertices'])
            # Pelvis/glute bridge68–82, knee pivot/below43.5 and upper chest100+
            # are fixed. Upper knee transition above43.5 may follow the thigh.
            protected = ((p[:, 2] <= 43.5) | ((p[:, 2] >= 68) & (p[:, 2] <= 82)) |
                         (p[:, 2] >= 100) | (abs(p[:, 0]) >= 20))
            np.testing.assert_array_equal(p[protected], q[protected], err_msg=name)
            np.testing.assert_array_equal(np.asarray(old['normals'])[protected],
                                          np.asarray(new['normals'])[protected], err_msg=name)
            if any(token in name.lower() for token in ('neck', 'upper arm', 'forearm', 'wrist', 'hand', 'ankle', 'foot')):
                np.testing.assert_array_equal(p, q, err_msg=name)
                self.assertEqual(old['normals'], new['normals'], name)

    def test_rest_surface_orientation_and_normals_remain_valid(self):
        for name, new in self.new.items():
            old = self.old[name]
            p, q = np.asarray(old['vertices']), np.asarray(new['vertices'])
            faces = np.asarray(new['faces'])
            a, b = p[faces], q[faces]
            na = np.cross(a[:, 1]-a[:, 0], a[:, 2]-a[:, 0])
            nb = np.cross(b[:, 1]-b[:, 0], b[:, 2]-b[:, 0])
            self.assertTrue(np.all((na*nb).sum(1) > 0), (name, 'new facing reversal'))
            self.assertTrue(np.all(np.linalg.norm(nb, axis=1) > 1e-10), (name, 'degenerate face'))
            normals = np.asarray(new['normals'])
            self.assertTrue(np.isfinite(normals).all(), name)
            np.testing.assert_allclose(np.linalg.norm(normals, axis=1), 1, atol=1e-6)

    def test_actual_section_depth_grows_without_whole_torso_translation(self):
        trunk = ('Tri Chest 0', 'Tri Groin 0')
        thigh = ('Tri Right Upper Leg', 'Tri Right Knee')
        # These are actual bare-surface stations, not values read from the fit
        # function. Coarse source triangles need not reproduce pointwise gains.
        trunk_ratios = {}
        for names, heights, is_leg, minimum_gain, maximum_gain in (
                (trunk, (92, 94, 96), False, 1.04, 1.14),
                (thigh, (54, 56, 59), True, 1.08, 1.17)):
            for height in heights:
                a = section_extent(self.before, names, height, is_leg)
                b = section_extent(self.after, names, height, is_leg)
                ratio = b['depth']/a['depth']
                self.assertGreater(ratio, minimum_gain, (names, height, ratio))
                self.assertLess(ratio, maximum_gain, (names, height, ratio))
                self.assertLess(abs(b['centerY']-a['centerY']), .15,
                                (names, height, 'depth gain must not imitate the roughly4-unit registration shift'))
                self.assertEqual(a['width'], b['width'], (names, height))
                if not is_leg:
                    trunk_ratios[height] = ratio
        # The rejected first pass concentrated bulk high on the abdomen.
        # Inspect the actual surface: a meaningful lower gain must taper upward
        # rather than retain that bulge. No field formula is used by this check.
        self.assertGreater(trunk_ratios[92], 1.10)
        self.assertGreater(trunk_ratios[92], trunk_ratios[94])
        self.assertGreater(trunk_ratios[94], trunk_ratios[96])
        # Check the shoulders/zero-breast upper foundation itself has not been
        # moved forward to match the covered breast silhouette of the drawing.
        for height in (104, 108, 112):
            a = section_points(self.before, trunk, height)
            b = section_points(self.after, trunk, height)
            np.testing.assert_array_equal(a, b, err_msg=('upper zero-breast foundation', height))

    def test_waist_width_curve_is_exact_and_shared_points_survive_poses(self):
        trunk = ('Tri Chest 0', 'Tri Groin 0')
        for height in np.arange(84, 103, .25):
            a = section_extent(self.before, trunk, height)
            b = section_extent(self.after, trunk, height)
            self.assertEqual(a['width'], b['width'], height)
        names = ('Tri Chest 0', 'Tri Groin 0', 'Tri Right Upper Leg',
                 'Tri Right Knee', 'Tri Neck', 'Tri Left Upper Arm', 'Tri Right Upper Arm')
        originals = np.concatenate([self.old[name]['vertices'] for name in names])
        groups = {}
        for i, point in enumerate(np.round(originals, 4)):
            groups.setdefault(tuple(point), []).append(i)
        groups = [ids for ids in groups.values() if len(ids) > 1]
        self.assertGreater(len(groups), 100)
        for angle in (0, 45, 75, -45):
            before = np.concatenate([pose_points(self.before, self.old[name], angle) for name in names])
            after = np.concatenate([pose_points(self.after, self.new[name], angle) for name in names])
            coherent = [ids for ids in groups if np.ptp(before[ids], axis=0).max() < .0002]
            self.assertGreater(len(coherent), 100)
            self.assertLess(max(float(np.ptp(after[ids], axis=0).max()) for ids in coherent), .0002, angle)

    def test_bounded_leg_swing_and_flex_preserve_seams_and_face_area(self):
        names = ('Tri Groin 0', 'Tri Groin 1', 'Tri Right Upper Leg',
                 'Tri Right Knee', 'Tri Right Ankle', 'Tri Right Foot')
        original = np.concatenate([self.old[name]['vertices'] for name in names])
        groups = {}
        for i, point in enumerate(np.round(original, 4)):
            groups.setdefault(tuple(point), []).append(i)
        groups = [ids for ids in groups.values() if len(ids) > 1]
        self.assertGreater(len(groups), 100)
        for hip, knee in ((15, 0), (0, -45), (15, -45)):
            old_points, new_points = [], []
            old_ratios, new_ratios = [], []
            for name in names:
                old, new = self.old[name], self.new[name]
                p, q = np.asarray(old['vertices']), np.asarray(new['vertices'])
                faces = np.asarray(new['faces'])
                a = leg_pose_points(self.before, old, hip, knee)
                b = leg_pose_points(self.after, new, hip, knee)
                self.assertTrue(np.isfinite(b).all(), (name, hip, knee))
                old_points.append(a)
                new_points.append(b)
                changed = np.linalg.norm(q-p, axis=1) > 1e-8
                affected = np.any(changed[faces], axis=1)
                # Measure the new field's own faces, not an unrelated static
                # source cap that could dominate a whole-mesh minimum.
                old_ratios.extend((triangle_areas(a, faces)/triangle_areas(p, faces))[affected])
                new_ratios.extend((triangle_areas(b, faces)/triangle_areas(q, faces))[affected])
                self.assertGreater(float(triangle_areas(b, faces).min()), 1e-10,
                                   (name, hip, knee, 'degenerate posed face'))
            old_points, new_points = np.concatenate(old_points), np.concatenate(new_points)
            coherent = [ids for ids in groups if np.ptp(old_points[ids], axis=0).max() < .0002]
            self.assertGreater(len(coherent), 100)
            self.assertLess(max(float(np.ptp(new_points[ids], axis=0).max()) for ids in coherent), .0002)
            old_ratios, new_ratios = np.asarray(old_ratios), np.asarray(new_ratios)
            self.assertGreater(len(old_ratios), 500)
            self.assertGreater(float((new_ratios/old_ratios).min()), .95,
                               (hip, knee, 'new local posed compression'))
            self.assertGreaterEqual(float(new_ratios.min()), float(old_ratios.min())*.9,
                                    (hip, knee, 'new pose compression'))
            self.assertGreaterEqual(float(np.quantile(new_ratios, .01)),
                                    float(np.quantile(old_ratios, .01))*.9)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--before', type=Path, required=True)
    parser.add_argument('--after', type=Path, required=True)
    args, rest = parser.parse_known_args()
    BEFORE, AFTER = args.before, args.after
    unittest.main(argv=[__file__]+rest, verbosity=2)
