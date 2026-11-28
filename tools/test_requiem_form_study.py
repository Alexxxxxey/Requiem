"""Independent surface/contract/pose checks for the complete Body3 form study.

Real triangle-ray intersections inspect the new volumes. The drawings remain
qualitative, and authoring skinning checks do not certify native animation.
"""
import argparse
import hashlib
import json
from pathlib import Path
import unittest
from itertools import product

import numpy as np

from test_requiem_shoulder_study import pose_points
from test_requiem_profile_study import triangle_areas, section_extent


def anterior_samples(body, xs, zs):
    row = next(m for m in body['meshes'] if m['name'] == 'Tri Chest 0')
    p, faces = np.asarray(row['vertices']), np.asarray(row['faces'])
    tri = p[faces]
    a, b, c = tri[:, 0, [0, 2]], tri[:, 1, [0, 2]], tri[:, 2, [0, 2]]
    u, v = b-a, c-a
    cross = lambda f, g: f[..., 0]*g[..., 1]-f[..., 1]*g[..., 0]
    den = cross(u, v)
    valid = abs(den) > 1e-10
    den = np.where(valid, den, 1.)
    values = np.empty((len(xs), len(zs)))
    for i, x in enumerate(xs):
        points = np.column_stack([np.full(len(zs), x), zs])
        w = points[:, None]-a
        s, t = cross(w, v)/den, cross(u, w)/den
        inside = valid & (s >= -1e-8) & (t >= -1e-8) & (s+t <= 1+1e-8)
        y = tri[:, 0, 1]+s*(tri[:, 1, 1]-tri[:, 0, 1])+t*(tri[:, 2, 1]-tri[:, 0, 1])
        values[i] = np.where(inside, y, -np.inf).max(1)
    assert np.isfinite(values).all()
    return values


def oriented_pose_area(body, row, posed, degrees):
    """Compare to the rotated local normal, not the unrotated rest normal.

    A surface can turn past90 degrees normally in an arm pose. Such a change
    is not a fold. Mean skin-weight rotation supplies an independent local
    reference frame while actual triangle cross products detect inversion.
    """
    p, f = np.asarray(row['vertices']), np.asarray(row['faces'])
    moving, total = np.zeros(len(p)), np.zeros(len(p))
    for bone, entries in row['weights'].items():
        current, is_arm = bone, False
        while current:
            if current in ('Bip01 L UpperArm', 'Bip01 R UpperArm'):
                is_arm = True
                break
            current = body['bones'][current]['parent']
        a = np.asarray(entries)
        ids, w = a[:, 0].astype(int), a[:, 1]
        np.add.at(total, ids, w)
        if is_arm:
            np.add.at(moving, ids, w)
    fraction = (moving/total)[f].mean(1)
    angles = np.radians(degrees*np.sign(p[f].mean(1)[:, 0]))
    c, s = np.cos(angles), np.sin(angles)
    r = np.zeros((len(f), 3, 3))
    r[:, 0, 0] = r[:, 2, 2] = c
    r[:, 1, 1] = 1
    r[:, 0, 2], r[:, 2, 0] = s, -s
    frame = (1-fraction[:, None, None])*np.eye(3)+fraction[:, None, None]*r
    old, new = p[f], posed[f]
    normal = np.cross(old[:, 1]-old[:, 0], old[:, 2]-old[:, 0])
    expected = np.linalg.solve(frame.transpose(0, 2, 1), normal[:, :, None])[:, :, 0]
    cross = np.cross(new[:, 1]-new[:, 0], new[:, 2]-new[:, 0])
    return (cross*expected).sum(1)


def nearby_groups(points, tolerance=.0002):
    """Independent distance clusters; decimal rounding can split a UV seam."""
    parent = list(range(len(points)))
    def root(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i
    cells = {}
    for i, point in enumerate(points):
        key = tuple(np.floor(point/tolerance).astype(int))
        for offset in product((-1, 0, 1), repeat=3):
            for j in cells.get(tuple(a+b for a,b in zip(key, offset)), ()):
                if np.linalg.norm(point-points[j]) <= tolerance:
                    parent[root(i)] = root(j)
        cells.setdefault(key, []).append(i)
    groups = {}
    for i in range(len(points)):
        groups.setdefault(root(i), []).append(i)
    return [ids for ids in groups.values() if len(ids) > 1]


def joint_pose_points(body, row, arms, elbow, hip, knee):
    """Independent hierarchical authoring probe, including native elbow axes."""
    bones, p = body['bones'], np.asarray(row['vertices'])
    total, out = np.zeros(len(p)), np.zeros_like(p)
    def ancestor(name, suffix):
        while name:
            if name in ('Bip01 L '+suffix, 'Bip01 R '+suffix):
                return name
            name = bones[name]['parent']
        return None
    def turn(points, pivot, axis, degrees):
        axis = np.asarray(axis)/np.linalg.norm(axis)
        v = points-pivot
        c,s = np.cos(np.radians(degrees)),np.sin(np.radians(degrees))
        return pivot+c*v+s*np.cross(axis,v)+(1-c)*(v@axis)[:,None]*axis
    def pivot(name):
        return np.asarray(bones[name]['world'])[:3,3]
    for name, entries in row['weights'].items():
        values = np.asarray(entries);ids,w = values[:,0].astype(int),values[:,1]
        moved = p[ids].copy()
        upper, forearm = ancestor(name,'UpperArm'),ancestor(name,'Forearm')
        thigh,calf = ancestor(name,'Thigh'),ancestor(name,'Calf')
        if forearm and elbow:
            axis = np.asarray(bones[forearm]['world'])[:3,2]
            hand = forearm.replace('Forearm','Hand')
            if np.cross(axis,pivot(hand)-pivot(forearm))[1] < 0:
                axis = -axis
            moved = turn(moved,pivot(forearm),axis,elbow)
        if upper:
            moved = turn(moved,pivot(upper),(0,1,0),arms*np.sign(pivot(upper)[0]))
        if calf:
            moved = turn(moved,pivot(calf),(1,0,0),knee)
        if thigh:
            moved = turn(moved,pivot(thigh),(1,0,0),hip)
        out[ids] += moved*w[:,None]
        np.add.at(total,ids,w)
    return out/total[:,None]


class FormStudyChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.before, cls.after = json.loads(BEFORE.read_text()), json.loads(AFTER.read_text())
        cls.old = {m['name']: m for m in cls.before['meshes']}
        cls.new = {m['name']: m for m in cls.after['meshes']}
        cls.metrics = {'scope': 'Actual surface/asset/arm-pose checks; not calibrated anatomy or native KF',
                       'beforeSha256': hashlib.sha256(BEFORE.read_bytes()).hexdigest(),
                       'afterSha256': hashlib.sha256(AFTER.read_bytes()).hexdigest()}

    def test_source_rig_topology_and_endpoint_contract(self):
        self.assertEqual(self.before['bones'], self.after['bones'])
        self.assertEqual(self.before['sha256'], self.after['sha256'])
        self.assertEqual(set(self.old), set(self.new))
        for name, row in self.new.items():
            old = self.old[name]
            for key in ('faces', 'uv', 'nativeLayout', 'renderState', 'sourceVertices'):
                self.assertEqual(old.get(key), row.get(key), (name, key))
            if old['weights'] != row['weights']:
                self.assertIn(name, ('Tri Chest 0', 'Tri Left Upper Arm', 'Tri Right Upper Arm',
                                     'Tri Right Upper Leg', 'Tri Right Knee'))
                self.assertEqual(row['sourceWeights'], old.get('sourceWeights', old['weights']))
                p = np.asarray(old['vertices'])
                if name in ('Tri Right Upper Leg', 'Tri Right Knee'):
                    support = (p[:, 2] > 32) & (p[:, 2] < 57)
                else:
                    support = ((abs(p[:, 0]) > 7) & (abs(p[:, 0]) < 28) &
                               (p[:, 2] > 99) & (p[:, 2] < 122))
                for bone in set(old['weights']) | set(row['weights']):
                    a, b = np.zeros(len(p)), np.zeros(len(p))
                    for i, w in old['weights'].get(bone, []):
                        a[i] = w
                    for i, w in row['weights'].get(bone, []):
                        b[i] = w
                    np.testing.assert_array_equal(a[~support], b[~support], err_msg=(name, bone))
            else:
                self.assertEqual(old.get('sourceWeights'), row.get('sourceWeights'), name)
            if any(token in name.lower() for token in ('hand', 'ankle', 'foot')):
                self.assertEqual(old['vertices'], row['vertices'], name)
                self.assertEqual(old['normals'], row['normals'], name)
            p, q = np.asarray(old['vertices']), np.asarray(row['vertices'])
            if 'Forearm' in name or 'Wrist' in name:
                # The shoulder-spread fade now falls away near the native elbow;
                # the distal arm no longer inherits its longitudinal squash.
                # Source elbow/wrist weights remain exact, as checked above.
                fixed = (abs(p[:, 0]) <= 22) | (abs(p[:, 0]) >= 44)
                np.testing.assert_array_equal(p[fixed], q[fixed], err_msg=name)
                np.testing.assert_array_equal(np.asarray(old['normals'])[fixed],
                                              np.asarray(row['normals'])[fixed], err_msg=name)
            protected = p[:, 2] >= 122.5
            np.testing.assert_array_equal(p[protected], q[protected], err_msg=name)

    def test_rest_faces_remain_finite_nondegenerate_and_consistently_facing(self):
        for name, row in self.new.items():
            p, q = np.asarray(self.old[name]['vertices']), np.asarray(row['vertices'])
            f = np.asarray(row['faces'])
            a, b = p[f], q[f]
            na = np.cross(a[:, 1]-a[:, 0], a[:, 2]-a[:, 0])
            nb = np.cross(b[:, 1]-b[:, 0], b[:, 2]-b[:, 0])
            self.assertTrue(np.all((na*nb).sum(1) > 0), name)
            self.assertTrue(np.all(triangle_areas(q, f) > 1e-10), name)
            n = np.asarray(row['normals'])
            self.assertTrue(np.isfinite(q).all() and np.isfinite(n).all(), name)
            np.testing.assert_allclose(np.linalg.norm(n, axis=1), 1, atol=1e-6)

    def test_bare_thigh_depth_and_proximal_pose_surface(self):
        """Actual sections and posed triangles, rather than gain-table echoes."""
        sections = []
        for z in (50, 55, 58):
            a = section_extent(self.before, ['Tri Right Upper Leg'], z, single_leg=True)
            b = section_extent(self.after, ['Tri Right Upper Leg'], z, single_leg=True)
            gain = b['depth']/a['depth']-1
            self.assertGreater(gain, .05, z)
            self.assertLess(gain, .15, z)
            self.assertLess(abs(b['centerY']-a['centerY']), .2, z)
            sections.append({'z': z, 'before': a, 'after': b, 'relativeDepthGain': gain})
        old, new = self.old['Tri Right Upper Leg'], self.new['Tri Right Upper Leg']
        p, q, f = np.asarray(old['vertices']), np.asarray(new['vertices']), np.asarray(new['faces'])
        proximal = p[:, 2] > 57
        np.testing.assert_array_equal(p[proximal][:, [0, 2]], q[proximal][:, [0, 2]])
        region = (p[f].mean(1)[:, 2] > 57) & (p[f].mean(1)[:, 2] < 67)
        self.assertGreater(int(region.sum()), 100)
        poses = []
        for hip, knee in ((20, -40), (70, -85), (80, -95)):
            a = joint_pose_points(self.before, old, 0, 0, hip, knee)
            b = joint_pose_points(self.after, new, 0, 0, hip, knee)
            before = triangle_areas(a, f)/triangle_areas(p, f)
            after = triangle_areas(b, f)/triangle_areas(q, f)
            relative = after[region]/before[region]
            self.assertGreater(float(relative.min()), .8, (hip, knee))
            self.assertLess(float(relative.max()), 1.25, (hip, knee))
            poses.append({'hipDegrees': hip, 'kneeDegrees': knee,
                          'normalizedAreaRatioRangeVersusStudy6':
                              [float(relative.min()), float(relative.max())]})
        self.metrics['thighProfile'] = {'sections': sections, 'poses': poses,
            'scope': 'Modest bare-thigh fullness with fixed X/Z above knee; drawings remain qualitative'}

    def test_new_anterior_volume_is_rounded_lower_set_and_mirrored(self):
        zs = np.arange(96., 112.0001, .25)
        xs = np.asarray([-8., -5.7, -3., 0., 3., 5.7, 8.])
        old, new = anterior_samples(self.before, xs, zs), anterior_samples(self.after, xs, zs)
        delta = new-old
        np.testing.assert_allclose(delta, delta[::-1], atol=.001)
        self.assertGreater(float(delta.max()), 3.)
        self.assertLess(float(delta.max()), 4.8)
        # The separate shoulder fairing can adjust the upper support by a few
        # thousandths. It must not create a meaningful anterior hollow.
        self.assertGreaterEqual(float(delta.min()), -.05)
        self.assertLess(float(abs(delta[3]).max()), .15, 'sternum should remain open and shallow')
        apex = float(zs[np.argmax(delta[5])])
        self.assertGreaterEqual(apex, 101.)
        self.assertLessEqual(apex, 104.5)
        # A rounded lower pole grows over several stations; no displaced flat
        # shelf or long sharp vertical rise at the previous breast cutoff.
        maximum_slope = float(abs(np.diff(delta[5])/.25).max())
        self.assertLess(maximum_slope, 1.6)
        high = float(delta[5, np.argmin(abs(zs-110))])
        low = float(delta[5, np.argmin(abs(zs-99))])
        self.assertLess(high, 1., 'upper root should not be a raised mound')
        self.assertLess(low, 1.5)
        self.metrics['breastSurface'] = {'sampleX': xs.tolist(), 'sampleZBand': [96,112],
            'maximumAddedDepthNative': float(delta.max()), 'apexZ': apex,
            'maximumAddedSagittalSlope': maximum_slope,
            'maximumSternumChange': float(abs(delta[3]).max()),
            'scope': 'Artistic bounded volume/transition probes; cloth drawings do not define exact bare breast size'}

    def test_upper_body_seams_and_facing_through_four_arm_poses(self):
        names = ('Tri Chest 0', 'Tri Left Upper Arm', 'Tri Right Upper Arm', 'Tri Neck')
        p = np.concatenate([self.old[n]['vertices'] for n in names])
        groups = {}
        for i, v in enumerate(np.round(p, 4)):
            groups.setdefault(tuple(v), []).append(i)
        groups = [ids for ids in groups.values() if len(ids) > 1]
        for angle in (-45, 0, 45, 75):
            a = np.concatenate([pose_points(self.before, self.old[n], angle) for n in names])
            b = np.concatenate([pose_points(self.after, self.new[n], angle) for n in names])
            coherent = [ids for ids in groups if np.ptp(a[ids], axis=0).max() < .0002]
            self.assertGreater(len(coherent), 100)
            self.assertLess(max(float(np.ptp(b[ids], axis=0).max()) for ids in coherent), .0002)
            for name in names:
                old, new = self.old[name], self.new[name]
                f = np.asarray(new['faces'])
                a = pose_points(self.before, old, angle)
                b = pose_points(self.after, new, angle)
                self.assertTrue(np.isfinite(b).all())
                self.assertGreater(float(triangle_areas(b, f).min()), 1e-10)
                old_facing = set(np.flatnonzero(oriented_pose_area(self.before, old, a, angle) <= 0))
                new_facing = set(np.flatnonzero(oriented_pose_area(self.after, new, b, angle) <= 0))
                self.assertTrue(new_facing.issubset(old_facing), (name, angle, new_facing-old_facing))

    def test_near_coincident_skin_seams_remain_coherent_through_joint_poses(self):
        names = [n for n in self.old if n not in ('Tri Chest 1','Tri Groin 1')]
        before = np.concatenate([self.old[n]['vertices'] for n in names])
        groups = nearby_groups(before)
        self.assertGreater(len(groups), 200)
        report = []
        for pose in ((0,0,0,0),(75,65,80,-85),(90,0,65,-95),(-45,0,15,-45)):
            a = np.concatenate([joint_pose_points(self.before,self.old[n],*pose) for n in names])
            b = np.concatenate([joint_pose_points(self.after,self.new[n],*pose) for n in names])
            coherent = [ids for ids in groups if np.ptp(a[ids],axis=0).max() < .0005]
            errors = [(float(np.ptp(b[ids],axis=0).max()),ids) for ids in coherent]
            largest, ids = max(errors)
            report.append({'armsElbowHipKneeDegrees':list(pose),
                'sourceCoherentGroups':len(coherent),'maximumNewSpreadNative':largest})
            self.assertLess(largest,.0005,(pose,largest,ids,b[ids].tolist()))
        self.metrics['distanceSeamProbes'] = report

    def test_focal_breast_mass_retained_through_arm_poses(self):
        old, new = self.old['Tri Chest 0'], self.new['Tri Chest 0']
        p, q, f = np.asarray(old['vertices']), np.asarray(new['vertices']), np.asarray(new['faces'])
        delta = q-p
        focal = ((abs(abs(q[:, 0])-5.7) < 1.5) & (abs(q[:, 2]-103.) < 1.5) &
                 (q[:, 1] > 5) & (delta[:, 1] > .1))
        mound = ((abs(q[:, 0]) > 1.5) & (abs(q[:, 0]) < 11) &
                 (q[:, 2] > 96) & (q[:, 2] < 112) & (q[:, 1] > 4) & (delta[:, 1] > .01))

        def arm_fraction(body, row):
            moving, total = np.zeros(len(p)), np.zeros(len(p))
            for bone, entries in row['weights'].items():
                current, arm = bone, False
                while current:
                    if current in ('Bip01 L UpperArm', 'Bip01 R UpperArm'):
                        arm = True
                        break
                    current = body['bones'][current]['parent']
                a = np.asarray(entries)
                ids, weights = a[:, 0].astype(int), a[:, 1]
                np.add.at(total, ids, weights)
                if arm:
                    np.add.at(moving, ids, weights)
            return moving/total

        before_fraction, after_fraction = arm_fraction(self.before, old), arm_fraction(self.after, new)
        self.assertGreater(int(focal.sum()), 20)
        np.testing.assert_array_equal(before_fraction[focal], np.zeros(int(focal.sum())))
        np.testing.assert_array_equal(after_fraction[focal], np.zeros(int(focal.sum())))
        tri = p[f]
        rest_cross = np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0])
        roi = np.any(mound[f], axis=1) & (rest_cross[:, 1] > 1e-8)
        focal_faces = np.all(focal[f], axis=1) & roi
        self.assertGreater(int(focal_faces.sum()), 10)
        face_delta = delta[f].mean(1)
        # Signed anterior displacement times the actual XZ triangle area is
        # a broad surface-volume proxy, not a closed physical breast volume.
        # Keep its sign; absolute/extent scaling could conceal a folded edge.
        rest_proxy = float((face_delta[roi, 1]*rest_cross[roi, 1]/2).sum())
        self.assertGreater(rest_proxy, 1.)
        rest_normal = rest_cross/np.maximum(np.linalg.norm(rest_cross, axis=1)[:, None], 1e-15)
        rest_projection = (face_delta*rest_normal).sum(1)
        review = {'focalVertices': int(focal.sum()), 'focalFaces': int(focal_faces.sum()),
            'broadFaces': int(roi.sum()), 'focalArmWeightFractionMaximum': float(after_fraction[focal].max()),
            'broadArmWeightFractionMaximum': float(after_fraction[mound].max()),
            'restSignedYPrismProxy': rest_proxy,
            'scope': 'Actual study7-minus-study6 mesh/weight/pose comparison; projected triangle proxy, not closed volume or native KF acceptance',
            'poses': []}
        for angle in (0, 45, 75, 90):
            a, b = pose_points(self.before, old, angle), pose_points(self.after, new, angle)
            np.testing.assert_array_equal(a[focal], p[focal])
            np.testing.assert_array_equal(b[focal], q[focal])
            posed_delta = b-a
            np.testing.assert_allclose(posed_delta[mound, 1], delta[mound, 1], rtol=0, atol=1e-12)
            tri = a[f]
            cross = np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0])
            normal = cross/np.maximum(np.linalg.norm(cross, axis=1)[:, None], 1e-15)
            posed_face_delta = posed_delta[f].mean(1)
            proxy = float((posed_face_delta[roi, 1]*cross[roi, 1]/2).sum())
            self.assertGreaterEqual(proxy/rest_proxy, .9, angle)
            ratio = triangle_areas(b, f)/triangle_areas(q, f)
            np.testing.assert_allclose(ratio[focal_faces], 1, rtol=0, atol=1e-12)
            before_bad = set(np.flatnonzero((oriented_pose_area(self.before, old, a, angle) <= 0) & roi))
            after_bad = set(np.flatnonzero((oriented_pose_area(self.after, new, b, angle) <= 0) & roi))
            self.assertTrue(after_bad.issubset(before_bad), (angle, after_bad-before_bad))
            projection = (posed_face_delta*normal).sum(1)
            ids = np.flatnonzero(roi & (abs(rest_projection) > 1e-12))
            projection_ratio = projection[ids]/rest_projection[ids]
            review['poses'].append({'armDegrees': angle, 'signedYPrismProxyRetention': proxy/rest_proxy,
                'focalAreaRatioRange': [float(ratio[focal_faces].min()), float(ratio[focal_faces].max())],
                'normalProjectionRetentionMinimum': float(projection_ratio.min()),
                'normalProjectionRetentionP05': float(np.quantile(projection_ratio, .05)),
                'normalProjectionRetentionMedian': float(np.median(projection_ratio)),
                'maximumAddedDeltaXZChange': float(np.linalg.norm((posed_delta-delta)[mound][:, [0, 2]], axis=1).max()),
                'newOrientedFacingFailures': sorted(int(i) for i in after_bad-before_bad)})
        self.metrics['breastPoseRetention'] = review


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--before', type=Path, required=True)
    parser.add_argument('--after', type=Path, required=True)
    parser.add_argument('--report', type=Path)
    args = parser.parse_args()
    BEFORE, AFTER = args.before, args.after
    result = unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(FormStudyChecks))
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(dict(FormStudyChecks.metrics,
            suites=result.testsRun, status='PASS bounded authoring checks' if result.wasSuccessful() else 'FAIL'), indent=2)+'\n')
    raise SystemExit(0 if result.wasSuccessful() else 1)
