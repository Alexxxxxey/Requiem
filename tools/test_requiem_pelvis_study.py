"""Independent pelvic-depth asset checks, not native/anatomical acceptance.

Actual section extrema and existing authoring LBS probes are used instead of
repeating the deformation formula. The pose report retains local compression
outliers and inherited facing issues; a passing suite is not a full skin fit.
"""
import argparse
import hashlib
import json
from pathlib import Path
import unittest

import numpy as np

from test_requiem_anatomy_study import section_points
from test_requiem_profile_study import leg_pose_points, section_extent, triangle_areas
from test_requiem_shoulder_study import pose_points


PELVIS_PARTS = ('Tri Chest 0', 'Tri Groin 0', 'Tri Right Upper Leg')
LEG_PARTS = ('Tri Groin 0', 'Tri Groin 1', 'Tri Right Upper Leg',
             'Tri Right Knee', 'Tri Right Ankle', 'Tri Right Foot')


def coincident_groups(points):
    groups = {}
    for i, point in enumerate(np.round(points, 4)):
        groups.setdefault(tuple(point), []).append(i)
    return [ids for ids in groups.values() if len(ids) > 1]


def facing_dots(rest, posed, faces):
    a, b = rest[faces], posed[faces]
    return (np.cross(a[:, 1]-a[:, 0], a[:, 2]-a[:, 0]) *
            np.cross(b[:, 1]-b[:, 0], b[:, 2]-b[:, 0])).sum(1)


def posterior_surface_samples(body, xs, zs):
    """Raycast the actual skin triangles along Y at fixed X/Z stations.

    Whole horizontal sections can miss a hollow at an intermediate X. Keep
    the barycentric skin normal at the nearest posterior intersection too,
    since a local normal ripple can spoil a smooth section silhouette.
    """
    triangles, normals = [], []
    for row in body['meshes']:
        if row['name'] in PELVIS_PARTS:
            faces = np.asarray(row['faces'])
            triangles.extend(np.asarray(row['vertices'])[faces])
            normals.extend(np.asarray(row['normals'])[faces])
    triangles, normals = np.asarray(triangles), np.asarray(normals)
    projected = triangles[:, :, [0, 2]]
    a, b = projected[:, 1]-projected[:, 0], projected[:, 2]-projected[:, 0]
    determinant = a[:, 0]*b[:, 1]-a[:, 1]*b[:, 0]
    valid = abs(determinant) > 1e-10
    triangles, normals, projected = triangles[valid], normals[valid], projected[valid]
    a, b, determinant = a[valid], b[valid], determinant[valid]
    ys = np.full((len(xs), len(zs)), np.nan)
    sampled_normals = np.full((len(xs), len(zs), 3), np.nan)
    for i, x in enumerate(xs):
        for j, z in enumerate(zs):
            d = np.asarray((x, z))-projected[:, 0]
            u = (d[:, 0]*b[:, 1]-d[:, 1]*b[:, 0])/determinant
            v = (a[:, 0]*d[:, 1]-a[:, 1]*d[:, 0])/determinant
            ids = np.flatnonzero((u >= -1e-8) & (v >= -1e-8) & (u+v <= 1+1e-8))
            if not len(ids):
                continue
            y = (triangles[:, 0, 1] + u*(triangles[:, 1, 1]-triangles[:, 0, 1]) +
                 v*(triangles[:, 2, 1]-triangles[:, 0, 1]))
            k = ids[np.argmin(y[ids])]
            ys[i, j] = y[k]
            n = (1-u[k]-v[k])*normals[k, 0]+u[k]*normals[k, 1]+v[k]*normals[k, 2]
            sampled_normals[i, j] = n/np.linalg.norm(n)
    return ys, sampled_normals


class PelvisStudyChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.before = json.loads(BEFORE.read_text())
        cls.after = json.loads(AFTER.read_text())
        cls.old = {row['name']: row for row in cls.before['meshes']}
        cls.new = {row['name']: row for row in cls.after['meshes']}
        cls.metrics = {'date': '2026-11-18',
            'scope': 'Bounded rest mesh/sections/authoring LBS checks; not native KF, collision or anatomical acceptance',
            'beforeBodySha256': hashlib.sha256(BEFORE.read_bytes()).hexdigest(),
            'afterBodySha256': hashlib.sha256(AFTER.read_bytes()).hexdigest(),
            'sections': [], 'legPoses': []}

    def test_source_contract_xz_weights_and_protected_regions_are_exact(self):
        self.assertEqual(self.before['source'], self.after['source'])
        self.assertEqual(self.before['sha256'], self.after['sha256'])
        self.assertEqual(self.before['bones'], self.after['bones'])
        self.assertEqual(set(self.old), set(self.new))
        self.assertEqual(len(self.new), 17)
        changed_count = 0
        for name, new in self.new.items():
            old = self.old[name]
            for key in ('faces', 'uv', 'weights', 'sourceWeights', 'sourceVertices', 'nativeLayout', 'renderState'):
                self.assertEqual(old.get(key), new.get(key), (name, key))
            p, q = np.asarray(old['vertices']), np.asarray(new['vertices'])
            np.testing.assert_array_equal(p[:, [0, 2]], q[:, [0, 2]], err_msg=name)
            protected = (p[:, 2] <= 60) | (p[:, 2] >= 86) | (abs(p[:, 0]) >= 20)
            np.testing.assert_array_equal(p[protected], q[protected], err_msg=name)
            np.testing.assert_array_equal(np.asarray(old['normals'])[protected],
                                          np.asarray(new['normals'])[protected], err_msg=name)
            changed_count += int(np.any(p != q, axis=1).sum())
            if any(token in name.lower() for token in ('neck', 'upper arm', 'forearm', 'wrist', 'hand', 'knee', 'ankle', 'foot')):
                self.assertEqual(old['vertices'], new['vertices'], name)
                self.assertEqual(old['normals'], new['normals'], name)
        self.assertGreater(changed_count, 500)
        self.metrics['changedVertices'] = changed_count
        self.metrics['boneCountUnchanged'] = len(self.before['bones'])
        self.metrics['meshCountUnchanged'] = len(self.new)

    def test_rest_surface_facing_and_normals_remain_valid(self):
        smallest_ratio = float('inf')
        worst_face = None
        for name, new in self.new.items():
            old = self.old[name]
            p, q = np.asarray(old['vertices']), np.asarray(new['vertices'])
            faces = np.asarray(new['faces'])
            self.assertTrue(np.all(facing_dots(p, q, faces) > 0), name)
            areas = triangle_areas(q, faces)
            self.assertTrue(np.all(areas > 1e-10), name)
            old_areas = triangle_areas(p, faces)
            ratio = areas/old_areas
            i = int(np.argmin(ratio))
            if float(ratio[i]) < smallest_ratio:
                smallest_ratio = float(ratio[i])
                worst_face = {'mesh': name, 'face': i,
                    'restCentroidNative': p[faces[i]].mean(0).tolist(),
                    'beforeArea': float(old_areas[i]), 'afterArea': float(areas[i]),
                    'relativeArea': smallest_ratio}
            n = np.asarray(new['normals'])
            self.assertTrue(np.isfinite(n).all(), name)
            np.testing.assert_allclose(np.linalg.norm(n, axis=1), 1, atol=1e-6)
        self.metrics['minimumRestAreaRatio'] = smallest_ratio
        self.metrics['worstRestAreaChange'] = worst_face

    def test_pelvic_sections_gain_balanced_depth_with_exact_frontal_width(self):
        for z in (68, 70, 72, 74, 76, 78, 80, 82, 84):
            a = section_extent(self.before, PELVIS_PARTS, z)
            b = section_extent(self.after, PELVIS_PARTS, z)
            old = section_points(self.before, PELVIS_PARTS, z)
            new = section_points(self.after, PELVIS_PARTS, z)
            gain = b['depth']/a['depth']
            self.assertEqual(a['width'], b['width'], z)
            self.assertLess(abs(b['centerY']-a['centerY']), .1, z)
            self.assertLess(new[:, 1].min(), old[:, 1].min(), ('posterior gain', z))
            self.assertGreater(new[:, 1].max(), old[:, 1].max(), ('anterior gain', z))
            if z in (72, 74, 76):
                self.assertGreater(gain, 1.08, z)
                self.assertLess(gain, 1.11, z)
            self.metrics['sections'].append({'z': z, 'before': a, 'after': b,
                'depthGainPercent': 100*(gain-1), 'centerYDelta': b['centerY']-a['centerY']})
        # Waist shape and the completed lower-leg pass are not new targets.
        # An intersected triangle can span the bounded vertex-field support;
        # protected vertices themselves remain bit-exact in the source suite.
        largest_protected_section_delta = 0.
        for z in (43.5, 55, 58, 90, 92, 96, 104):
            a = section_points(self.before, PELVIS_PARTS + ('Tri Right Knee',), z)
            b = section_points(self.after, PELVIS_PARTS + ('Tri Right Knee',), z)
            np.testing.assert_allclose(a, b, rtol=0, atol=.001,
                                       err_msg=('protected section', z))
            largest_protected_section_delta = max(largest_protected_section_delta,
                                                   float(abs(b-a).max()))
        self.metrics['maximumProtectedSectionInterpolationDelta'] = largest_protected_section_delta

    def test_added_posterior_transition_has_no_sharp_underbutt_step(self):
        heights = np.arange(62, 84.0001, .125)
        curves = []
        for body in (self.before, self.after):
            curves.append(np.asarray([[p[:, 1].min(), p[:, 1].max()]
                for z in heights for p in [section_points(body, PELVIS_PARTS, z)]]))
        delta = curves[1]-curves[0]
        added_slopes = np.diff(delta, axis=0)/.125
        # Measure new deformation, not an unrelated source chart corner.
        # A broad ten-percent volume adjustment must not create a narrow ledge.
        maximum = abs(added_slopes).max(0)
        self.assertLess(float(maximum[0]), .2, 'posterior step')
        self.assertLess(float(maximum[1]), .2, 'anterior step')
        self.metrics['transition'] = {'nativeZBand': [62, 84], 'samplingStep': .125,
            'maximumAddedPosteriorSlope': float(maximum[0]),
            'maximumAddedAnteriorSlope': float(maximum[1]),
            'scope': 'Section-extrema slope increment only; visual contour and contact review remain required'}

    def test_local_posterior_surface_does_not_gain_a_concave_band(self):
        # Inspect both buttocks, away from the naturally sharp central cleft.
        # A 2-unit stencil measures a local surface hollow rather than small
        # piecewise-linear curvature jumps at individual triangle edges.
        positive_x = np.arange(2, 12.0001, .5)
        xs = np.r_[-positive_x[::-1], positive_x]
        zs = np.arange(62, 80.0001, .25)
        old_y, old_n = posterior_surface_samples(self.before, xs, zs)
        new_y, new_n = posterior_surface_samples(self.after, xs, zs)
        self.assertTrue(np.isfinite(old_y).all() and np.isfinite(new_y).all())
        self.assertTrue(np.isfinite(old_n).all() and np.isfinite(new_n).all())
        delta = new_y-old_y
        added_slope = np.diff(delta, axis=1)/.25
        step = 8  # two native units at the quarter-unit ray grid
        added_curvature = (delta[:, 2*step:]-2*delta[:, step:-step]+delta[:, :-2*step])/4
        normal_change = np.degrees(np.arccos(np.clip((old_n*new_n).sum(2), -1, 1)))
        worst_slope = float(abs(added_slope).max())
        worst_curvature = float(abs(added_curvature).max())
        worst_normal_change = float(normal_change.max())
        self.metrics['localPosteriorSurface'] = {
            'absoluteXBand': [2, 12], 'nativeZBand': [62, 80],
            'xStep': .5, 'zStep': .25, 'curvatureStencil': 2,
            'rays': int(old_y.size),
            'maximumAddedVerticalSlope': worst_slope,
            'maximumAddedFiniteScaleCurvature': worst_curvature,
            'maximumInterpolatedNormalChangeDegrees': worst_normal_change,
            'scope': 'Actual posterior triangle/skin-normal samples; preserves broad lower-glute continuity, not anatomical acceptance'}
        # These bounds reject the reviewed wide hollow while allowing the
        # gradual surface rotation expected from a ten-percent depth change.
        self.assertLess(worst_slope, .22, 'new localized posterior step')
        self.assertLess(worst_curvature, .075, 'new localized posterior hollow')
        self.assertLess(worst_normal_change, 9, 'new posterior shading ripple')

    def test_shared_seams_remain_coherent_in_four_arm_poses(self):
        names = ('Tri Chest 0', 'Tri Groin 0', 'Tri Right Upper Leg',
                 'Tri Neck', 'Tri Left Upper Arm', 'Tri Right Upper Arm')
        originals = np.concatenate([self.old[name]['vertices'] for name in names])
        groups = coincident_groups(originals)
        for angle in (0, 45, 75, -45):
            before = np.concatenate([pose_points(self.before, self.old[name], angle) for name in names])
            after = np.concatenate([pose_points(self.after, self.new[name], angle) for name in names])
            coherent = [ids for ids in groups if np.ptp(before[ids], axis=0).max() < .0002]
            self.assertGreater(len(coherent), 100)
            self.assertLess(max(float(np.ptp(after[ids], axis=0).max()) for ids in coherent), .0002, angle)

    def test_bounded_leg_poses_preserve_seams_and_do_not_add_facing_failures(self):
        groups = coincident_groups(np.concatenate([self.old[name]['vertices'] for name in LEG_PARTS]))
        local_compression_failures = []
        for hip, knee in ((15, 0), (0, -45), (15, -45)):
            before_points, after_points, old_ratios, new_ratios = [], [], [], []
            inherited_facings, after_facings = {}, {}
            local_outlier = None
            for name in LEG_PARTS:
                old, new = self.old[name], self.new[name]
                p, q, faces = np.asarray(old['vertices']), np.asarray(new['vertices']), np.asarray(new['faces'])
                a = leg_pose_points(self.before, old, hip, knee)
                b = leg_pose_points(self.after, new, hip, knee)
                self.assertTrue(np.isfinite(b).all(), name)
                before_points.append(a)
                after_points.append(b)
                changed = np.linalg.norm(q-p, axis=1) > 1e-8
                affected = np.any(changed[faces], axis=1)
                ar = triangle_areas(a, faces)/triangle_areas(p, faces)
                br = triangle_areas(b, faces)/triangle_areas(q, faces)
                self.assertGreater(float(triangle_areas(b, faces).min()), 1e-10)
                old_ratios.extend(ar[affected])
                new_ratios.extend(br[affected])
                old_flips = np.flatnonzero(facing_dots(p, a, faces) <= 0)
                new_flips = np.flatnonzero(facing_dots(q, b, faces) <= 0)
                self.assertTrue(set(new_flips).issubset(set(old_flips)), (name, hip, knee))
                if len(old_flips):
                    inherited_facings[name] = old_flips.tolist()
                if len(new_flips):
                    after_facings[name] = new_flips.tolist()
                ids = np.flatnonzero(affected)
                if len(ids):
                    i = int(ids[np.argmin((br/ar)[ids])])
                    candidate = {'mesh': name, 'face': i,
                        'restCentroidNative': p[faces[i]].mean(0).tolist(),
                        'beforePosedRestAreaRatio': float(ar[i]),
                        'afterPosedRestAreaRatio': float(br[i]),
                        'relativeNormalizedArea': float(br[i]/ar[i])}
                    if local_outlier is None or candidate['relativeNormalizedArea'] < local_outlier['relativeNormalizedArea']:
                        local_outlier = candidate
            before_points, after_points = np.concatenate(before_points), np.concatenate(after_points)
            coherent = [ids for ids in groups if np.ptp(before_points[ids], axis=0).max() < .0002]
            self.assertGreater(len(coherent), 100)
            self.assertLess(max(float(np.ptp(after_points[ids], axis=0).max()) for ids in coherent), .0002)
            ar, br = np.asarray(old_ratios), np.asarray(new_ratios)
            self.assertGreater(len(ar), 500)
            self.assertGreaterEqual(float(br.min()), float(ar.min())*.95)
            self.assertGreaterEqual(float(np.quantile(br, .01)), float(np.quantile(ar, .01))*.95)
            self.metrics['legPoses'].append({'hipDegrees': hip, 'kneeDegrees': knee,
                'changedFacesChecked': len(ar), 'beforeMinimumAreaRatio': float(ar.min()),
                'afterMinimumAreaRatio': float(br.min()),
                'beforeP01AreaRatio': float(np.quantile(ar, .01)),
                'afterP01AreaRatio': float(np.quantile(br, .01)),
                'inheritedRestRelativeFacingFailures': inherited_facings,
                'afterRestRelativeFacingFailures': after_facings,
                'worstLocalNormalizedAreaChange': local_outlier})
            if local_outlier['relativeNormalizedArea'] < .95:
                local_compression_failures.append((hip, knee, local_outlier))
        self.assertFalse(local_compression_failures, local_compression_failures)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--before', type=Path, required=True)
    parser.add_argument('--after', type=Path, required=True)
    parser.add_argument('--report', type=Path)
    args, rest = parser.parse_known_args()
    BEFORE, AFTER = args.before, args.after
    result = unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(PelvisStudyChecks))
    if args.report:
        assert args.report.resolve() not in (BEFORE.resolve(), AFTER.resolve())
        report = dict(PelvisStudyChecks.metrics)
        report.update(status='PASS / bounded checks only' if result.wasSuccessful() else 'FAIL',
                      suites=result.testsRun,
                      knownLimits=['Clothed concept silhouettes are not bare pelvic measurements',
                        'Local hip/knee-pose compression is bounded against the source; native motion may pose a different limit',
                        'An inherited tiny Groin 1 face shrinks in rest area; it remains nondegenerate and keeps its facing',
                        'Inherited rest-relative Groin facing issues remain; no new indices in tested probes',
                        'No native KF, all-contact or final anatomical acceptance'])
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(report, ensure_ascii=False, indent=2)+'\n')
    raise SystemExit(0 if result.wasSuccessful() else 1)
