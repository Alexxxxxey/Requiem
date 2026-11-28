"""Independent weighted-knee surface probes; not native KF/contact acceptance."""
import argparse
import hashlib
import json
from pathlib import Path
import unittest

import numpy as np

from test_requiem_pelvis_study import coincident_groups
from test_requiem_profile_study import triangle_areas


PARTS = ('Tri Right Upper Leg', 'Tri Right Knee')


def calf_fraction(row):
    total, calf = np.zeros(len(row['vertices'])), np.zeros(len(row['vertices']))
    for name, values in row['weights'].items():
        a = np.asarray(values)
        ids = a[:, 0].astype(int)
        np.add.at(total, ids, a[:, 1])
        if ' Calf' in name:
            np.add.at(calf, ids, a[:, 1])
    return calf/total


def calf_pose_points(body, row, degrees):
    """Actual palette/weights, both native calf pivots and gallery world-X turns.

    The thigh's additional sit/squat rotation is a rigid parent transform of
    this local knee surface. This inspects its shape before that placement.
    """
    p = np.asarray(row['vertices'])
    pivot = np.asarray([np.asarray(body['bones']['Bip01 '+('R' if x > 0 else 'L')+
                                                  ' Calf']['world'])[:3, 3] for x in p[:, 0]])
    c, s = np.cos(np.radians(degrees)), np.sin(np.radians(degrees))
    r = np.asarray(((1, 0, 0), (0, c, -s), (0, s, c)))
    return p+calf_fraction(row)[:, None]*((p-pivot)@r.T+pivot-p)


def oriented_area_ratio(body, row, posed, degrees):
    p, f = np.asarray(row['vertices']), np.asarray(row['faces'])
    tri, moved = p[f], posed[f]
    rest_cross = np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0])
    cross = np.cross(moved[:, 1]-moved[:, 0], moved[:, 2]-moved[:, 0])
    w = calf_fraction(row)[f].mean(1)
    c, s = np.cos(np.radians(degrees)), np.sin(np.radians(degrees))
    r = np.asarray(((1, 0, 0), (0, c, -s), (0, s, c)))
    frame = (1-w[:, None, None])*np.eye(3)+w[:, None, None]*r
    expected = np.linalg.solve(frame.transpose(0, 2, 1), rest_cross[:, :, None])[:, :, 0]
    expected /= np.maximum(np.linalg.norm(expected, axis=1)[:, None], 1e-15)
    return (cross*expected).sum(1)/np.linalg.norm(rest_cross, axis=1)


def rear_meridian_points(body, degrees, x, zs):
    """Barycentric points on actual posterior triangles, then actual skinning.

    Parameterize the same outer skin by its rest X/Z. This follows the curved
    posed surface through a notch instead of hiding it in whole-part extrema.
    """
    triangles, posed = [], []
    for row in body['meshes']:
        if row['name'] not in PARTS:
            continue
        f = np.asarray(row['faces'])
        triangles.extend(np.asarray(row['vertices'])[f])
        posed.extend(calf_pose_points(body, row, degrees)[f])
    triangles, posed = np.asarray(triangles), np.asarray(posed)
    projected = triangles[:, :, [0, 2]]
    a, b = projected[:, 1]-projected[:, 0], projected[:, 2]-projected[:, 0]
    determinant = a[:, 0]*b[:, 1]-a[:, 1]*b[:, 0]
    valid = abs(determinant) > 1e-10
    triangles, posed, projected = triangles[valid], posed[valid], projected[valid]
    a, b, determinant = a[valid], b[valid], determinant[valid]
    result = []
    for z in zs:
        d = np.asarray((x, z))-projected[:, 0]
        u = (d[:, 0]*b[:, 1]-d[:, 1]*b[:, 0])/determinant
        v = (a[:, 0]*d[:, 1]-a[:, 1]*d[:, 0])/determinant
        ids = np.flatnonzero((u >= -1e-8) & (v >= -1e-8) & (u+v <= 1+1e-8))
        assert len(ids), (x, z)
        y = (triangles[:, 0, 1]+u*(triangles[:, 1, 1]-triangles[:, 0, 1])+
             v*(triangles[:, 2, 1]-triangles[:, 0, 1]))
        k = ids[np.argmin(y[ids])]
        result.append((1-u[k]-v[k])*posed[k, 0]+u[k]*posed[k, 1]+v[k]*posed[k, 2])
    return np.asarray(result)


class KneeJointChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.before, cls.after = json.loads(BEFORE.read_text()), json.loads(AFTER.read_text())
        cls.old = {r['name']: r for r in cls.before['meshes']}
        cls.new = {r['name']: r for r in cls.after['meshes']}
        cls.metrics = {'beforeSha256': hashlib.sha256(BEFORE.read_bytes()).hexdigest(),
            'afterSha256': hashlib.sha256(AFTER.read_bytes()).hexdigest(),
            'scope': 'Actual weighted external skin and local sit/squat flexion; not native KF, ground contact or anatomical acceptance',
            'poses': [], 'rearCurves': []}

    def test_only_owned_joint_weights_change_with_source_and_endpoints_preserved(self):
        self.assertEqual(self.before['bones'], self.after['bones'])
        maximum_delta, changed_count = 0., 0
        for name, old in self.old.items():
            new = self.new[name]
            for key in ('vertices', 'normals', 'faces', 'uv', 'nativeLayout', 'sourceVertices', 'renderState'):
                self.assertEqual(old.get(key), new.get(key), (name, key))
            self.assertEqual(old.get('sourceWeights', old['weights']), new.get('sourceWeights', new['weights']), name)
            if name not in PARTS:
                self.assertEqual(old['weights'], new['weights'], name)
                continue
            self.assertEqual(set(old['weights']), set(new['weights']), name)
            p = np.asarray(old['vertices'])
            w, v = calf_fraction(old), calf_fraction(new)
            protected = ((p[:, 2] <= 32) | (p[:, 2] >= 56) | (w <= .01) | (w >= .99))
            total_new = np.zeros(len(p))
            for bone in old['weights']:
                a, b = np.zeros(len(p)), np.zeros(len(p))
                for i, value in old['weights'][bone]:
                    a[i] = value
                for i, value in new['weights'][bone]:
                    b[i] = value
                np.testing.assert_array_equal(a[protected], b[protected], err_msg=(name, bone))
                self.assertTrue(np.all(b >= 0))
                total_new += b
            np.testing.assert_allclose(total_new, 1, rtol=0, atol=2e-6)
            maximum_delta = max(maximum_delta, float(abs(v-w).max()))
            changed_count += int((abs(v-w) > 1e-8).sum())
        self.assertGreater(changed_count, 100)
        self.assertLessEqual(maximum_delta, .35+1e-8)
        self.metrics['maximumCalfFractionDelta'] = maximum_delta
        self.metrics['changedCalfFractionVertices'] = changed_count

    def test_real_bent_rear_skin_has_no_near_reverse_cusp(self):
        zs = np.arange(38, 51.0001, .125)
        for angle in (-85, -95):
            for x in (-11, -10, -8.66, -8, -6, 6, 8, 8.66, 10, 11):
                values = []
                for body in (self.before, self.after):
                    p = rear_meridian_points(body, angle, x, zs)
                    n = 4  # half-unit chords, not single triangle normal noise
                    a, b = p[n:-n]-p[:-2*n], p[2*n:]-p[n:-n]
                    cosine = (a*b).sum(1)/(np.linalg.norm(a, axis=1)*np.linalg.norm(b, axis=1))
                    turn = np.degrees(np.arccos(np.clip(cosine, -1, 1)))
                    speed = np.linalg.norm(p[2*n:]-p[:-2*n], axis=1)/(2*n*.125)
                    values.append((float(turn.max()), float(speed.min())))
                before, after = values
                self.assertLess(after[0], min(70, before[0]*.8), (angle, x, values))
                self.assertGreater(after[1], .3, (angle, x, values))
                self.metrics['rearCurves'].append({'kneeDegrees': angle, 'x': x,
                    'beforeMaximumHalfUnitTurnDegrees': before[0], 'afterMaximumHalfUnitTurnDegrees': after[0],
                    'beforeMinimumTangentSpeed': before[1], 'afterMinimumTangentSpeed': after[1]})

    def test_pose_faces_remain_oriented_and_coincident_seams_agree(self):
        groups = coincident_groups(np.concatenate([self.old[n]['vertices'] for n in PARTS]))
        self.assertEqual(len(groups), 98, 'Reviewed two-part joint topology')
        for angle in (0, -30, -60, -85, -95):
            old_points, new_points, old_oriented, new_oriented, areas = [], [], [], [], []
            for name in PARTS:
                old, new = self.old[name], self.new[name]
                p, f = np.asarray(new['vertices']), np.asarray(new['faces'])
                a, b = calf_pose_points(self.before, old, angle), calf_pose_points(self.after, new, angle)
                old_points.append(a)
                new_points.append(b)
                center = p[f].mean(1)
                region = (center[:, 2] > 34) & (center[:, 2] < 54)
                old_oriented.extend(oriented_area_ratio(self.before, old, a, angle)[region])
                new_oriented.extend(oriented_area_ratio(self.after, new, b, angle)[region])
                areas.extend((triangle_areas(b, f)/triangle_areas(p, f))[region])
                self.assertTrue(np.isfinite(b).all())
                self.assertGreater(float(triangle_areas(b, f).min()), 1e-10)
            a, b = np.concatenate(old_points), np.concatenate(new_points)
            coherent = [ids for ids in groups if np.ptp(a[ids], axis=0).max() < .0002]
            self.assertEqual(len(coherent), len(groups))
            spread = max(float(np.ptp(b[ids], axis=0).max()) for ids in coherent)
            self.assertLess(spread, .0002)
            self.assertGreater(float(min(new_oriented)), .3)
            self.metrics['poses'].append({'kneeDegrees': angle,
                'beforeMinimumOrientedArea': float(min(old_oriented)),
                'afterMinimumOrientedArea': float(min(new_oriented)),
                'afterMinimumAreaRatio': float(min(areas)),
                'beforeInwardOrientedFaces': int(np.count_nonzero(np.asarray(old_oriented) < 0)),
                'afterInwardOrientedFaces': int(np.count_nonzero(np.asarray(new_oriented) < 0)),
                'maximumCoincidentSeamSpread': spread})


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--before', type=Path, required=True, help='Same study before legJointFit')
    parser.add_argument('--after', type=Path, required=True)
    parser.add_argument('--report', type=Path)
    args = parser.parse_args()
    BEFORE, AFTER = args.before, args.after
    result = unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(KneeJointChecks))
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(dict(KneeJointChecks.metrics, suites=result.testsRun,
            status='PASS bounded weight/surface probes' if result.wasSuccessful() else 'FAIL'), indent=2)+'\n')
    raise SystemExit(0 if result.wasSuccessful() else 1)
