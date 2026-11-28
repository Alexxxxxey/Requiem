"""Focused actual-mesh knee alignment checks, not native animation acceptance."""
import argparse
import hashlib
import json
from pathlib import Path
import unittest

import numpy as np

from test_requiem_anatomy_study import section_points
from test_requiem_pelvis_study import coincident_groups, facing_dots
from test_requiem_profile_study import leg_pose_points, triangle_areas


LEG_PARTS = ('Tri Right Upper Leg', 'Tri Right Knee', 'Tri Right Ankle', 'Tri Right Foot')


def front_peak(body, z, side):
    points = section_points(body, LEG_PARTS, z)
    points = points[points[:, 0]*side > 0]
    return points[np.argmax(points[:, 1])]


def outward_angle(vector, side):
    return float(np.degrees(np.arctan2(side*vector[0], vector[1])))


def native_axis_leg_pose(body, row, hip_degrees, knee_degrees):
    """Bounded LBS probe about the stored thigh/calf local-Z rest axes.

    Unlike the pre-existing world-X probe this retains the actual slight
    sagittal hinge tilt. It remains an authoring probe, not a native KF pose.
    """
    p = np.asarray(row['vertices'], float)
    q, bones = p.copy(), body['bones']
    hip = np.asarray(bones['Bip01 R Thigh']['world'])
    knee = np.asarray(bones['Bip01 R Calf']['world'])
    total = np.zeros(len(p))
    for values in row['weights'].values():
        a = np.asarray(values)
        np.add.at(total, a[:, 0].astype(int), a[:, 1])

    def descendant(name, ancestor):
        while name:
            if name == ancestor:
                return True
            name = bones[name]['parent']
        return False

    def rotate(points, degrees, joint):
        axis = joint[:3, 2]/np.linalg.norm(joint[:3, 2])
        v, angle = points-joint[:3, 3], np.radians(degrees)
        return (v*np.cos(angle)+np.cross(axis, v)*np.sin(angle)+
                np.outer(v@axis, axis)*(1-np.cos(angle)))+joint[:3, 3]

    for name, values in row['weights'].items():
        if not descendant(name, 'Bip01 R Thigh'):
            continue
        a = np.asarray(values)
        ids = a[:, 0].astype(int)
        moved = p[ids]
        if descendant(name, 'Bip01 R Calf'):
            moved = rotate(moved, knee_degrees, knee)
        moved = rotate(moved, hip_degrees, hip)
        q[ids] += (moved-p[ids])*(a[:, 1]/total[ids])[:, None]
    return q


class KneeFitChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.before = json.loads(BEFORE.read_text())
        cls.after = json.loads(AFTER.read_text())
        cls.old = {m['name']: m for m in cls.before['meshes']}
        cls.new = {m['name']: m for m in cls.after['meshes']}
        cls.field_before = json.loads(FIELD_BASELINE.read_text())
        cls.field_old = {m['name']: m for m in cls.field_before['meshes']}
        cls.metrics = {'protectedSurfaceScope': 'Final X-only knee stage versus matching pre_knee_field; frozen study6 remains the independent old-patella/direction reference',
            'beforeBodySha256': hashlib.sha256(BEFORE.read_bytes()).hexdigest(),
            'afterBodySha256': hashlib.sha256(AFTER.read_bytes()).hexdigest(),
            'fieldBaselineSha256': hashlib.sha256(FIELD_BASELINE.read_bytes()).hexdigest(),
            'scope': 'Rest skin alignment and bounded authoring LBS probes; not anatomical/native KF/contact acceptance',
            'directions': [], 'poses': []}

    def test_native_contract_and_protected_leg_surfaces_are_exact(self):
        self.assertEqual(self.before['bones'], self.after['bones'])
        self.assertEqual(set(self.old), set(self.new))
        for name, old in self.old.items():
            new = self.new[name]
            for key in ('faces', 'uv', 'sourceWeights', 'sourceVertices', 'nativeLayout', 'renderState'):
                self.assertEqual(old.get(key), new.get(key), (name, key))
        changed = 0
        for name in LEG_PARTS:
            old, new = self.old[name], self.new[name]
            p, q = np.asarray(old['vertices']), np.asarray(new['vertices'])
            self.assertEqual(old['weights'], new['weights'], name)
            field_old = self.field_old[name]
            field_p = np.asarray(field_old['vertices'])
            self.assertEqual(field_old['weights'], new['weights'], name)
            np.testing.assert_array_equal(field_p[:, 1:], q[:, 1:],
                                          err_msg=('final X-only field', name))
            # Study7 also changes the approved thigh depth. Isolate the knee
            # pass against its matching pre-field build, rather than treating
            # those earlier Y changes as a knee-alignment regression.
            protected = ((field_p[:, 2] <= 32.3) | (field_p[:, 2] >= 56.3)
                         | (field_p[:, 1] <= 3.))
            np.testing.assert_array_equal(field_p[protected], q[protected], err_msg=name)
            np.testing.assert_array_equal(np.asarray(field_old['normals'])[protected],
                                          np.asarray(new['normals'])[protected], err_msg=name)
            # Keep the independent old-patella reference within its actual
            # local footprint; the separate contour test measures its retreat.
            landmark = (p[:, 2] > 39.6) & (p[:, 2] < 49.) & (p[:, 1] > 3.)
            if np.any(landmark):
                self.assertLess(float(abs(field_p[landmark, 1]-p[landmark, 1]).max()), .5, name)
            changed += int(np.any(q != field_p, axis=1).sum())
        for name in ('Tri Right Ankle', 'Tri Right Foot'):
            self.assertEqual(self.old[name]['vertices'], self.new[name]['vertices'], name)
            self.assertEqual(self.old[name]['normals'], self.new[name]['normals'], name)
        self.assertGreater(changed, 100)
        self.metrics['changedLegVertices'] = changed

    def test_actual_anterior_knee_direction_agrees_with_unchanged_joint_and_toes(self):
        for side, label in ((1, 'R'), (-1, 'L')):
            bones = self.after['bones']
            joint = np.asarray(bones[f'Bip01 {label} Calf']['world'])[:3, 3]
            foot = np.asarray(bones[f'Bip01 {label} Foot']['world'])[:3, 3]
            toe = np.asarray(bones[f'Bip01 {label} Toe0']['world'])[:3, 3]
            foot_angle = outward_angle(toe-foot, side)
            self.assertLess(abs(foot_angle), 3, 'The source foot is not strongly inward')
            for z in (42, 43.5, 44.3, 45, 46):
                a, b = front_peak(self.before, z, side), front_peak(self.after, z, side)
                old_angle = outward_angle(a-joint, side)
                new_angle = outward_angle(b-joint, side)
                self.assertLess(abs(new_angle-foot_angle), 3, (label, z))
                self.assertLess(abs(new_angle-foot_angle), abs(old_angle-foot_angle), (label, z))
                self.metrics['directions'].append({'side': label, 'z': z,
                    'beforeKneeOutwardDegrees': old_angle,
                    'afterKneeOutwardDegrees': new_angle,
                    'unchangedToeOutwardDegrees': foot_angle})

    def test_rest_orientation_and_normals_do_not_hide_surface_failure(self):
        minimum_area_ratio, maximum_normal_change, maximum_field_normal_change = 1., 0., 0.
        for name in LEG_PARTS:
            old, new = self.old[name], self.new[name]
            p, q, f = np.asarray(old['vertices']), np.asarray(new['vertices']), np.asarray(old['faces'])
            self.assertTrue(np.all(facing_dots(p, q, f) > 0), name)
            old_area, new_area = triangle_areas(p, f), triangle_areas(q, f)
            self.assertGreater(float(new_area.min()), 1e-10)
            minimum_area_ratio = min(minimum_area_ratio, float((new_area/old_area).min()))
            a, b = np.asarray(old['normals']), np.asarray(new['normals'])
            self.assertTrue(np.isfinite(b).all(), name)
            np.testing.assert_allclose(np.linalg.norm(b, axis=1), 1, atol=1e-6)
            angle = np.degrees(np.arccos(np.clip((a*b).sum(1), -1, 1)))
            maximum_normal_change = max(maximum_normal_change, float(angle.max()))
            field_n = np.asarray(self.field_old[name]['normals'])
            field_angle = np.degrees(np.arccos(np.clip((field_n*b).sum(1), -1, 1)))
            maximum_field_normal_change = max(maximum_field_normal_change, float(field_angle.max()))
        self.assertGreater(minimum_area_ratio, .8)
        # Reject a concentrated side-surface crease from a narrow front gate.
        # This is an art regression bound, not anatomical normal metrology.
        self.assertLess(maximum_field_normal_change, 20)
        self.metrics['minimumRestAreaRatio'] = minimum_area_ratio
        self.metrics['maximumLegNormalChangeDegrees'] = maximum_normal_change
        self.metrics['maximumFinalFieldLegNormalChangeDegrees'] = maximum_field_normal_change
        self.metrics['normalReviewScope'] = ('The overall normal difference includes removal of the old strong medial patella knob; '
            'the separate final-field bound checks that X alignment adds no concentrated side crease')

    def test_actual_front_contour_softens_the_old_knob_without_an_abrupt_shift(self):
        medial_reductions = []
        for z in (44.3, 45):
            # Review the old misplaced medial prominence before the final
            # X alignment, so simply moving the same knob cannot pass.
            sections = []
            for body in (self.before, self.field_before):
                p = section_points(body, ('Tri Right Knee',), z)
                sections.append(p[(p[:, 0] >= 5.5) & (p[:, 0] <= 8) & (p[:, 1] > 3)])
            a, b = sections
            self.assertGreater(len(a), 5)
            np.testing.assert_array_equal(a[:, [0, 2]], b[:, [0, 2]])
            mean_delta = float((b[:, 1]-a[:, 1]).mean())
            self.assertLess(mean_delta, -.1, ('old medial knob remains', z))
            medial_reductions.append({'z': z, 'meanAnteriorYDelta': mean_delta,
                                     'maximumRetreat': float((a[:, 1]-b[:, 1]).max())})
        heights = np.arange(34, 54.0001, .25)
        maximum_added_slope = 0.
        for side in (-1, 1):
            delta = np.asarray([front_peak(self.after, z, side)[0]-
                                front_peak(self.before, z, side)[0] for z in heights])
            maximum_added_slope = max(maximum_added_slope, float(abs(np.diff(delta)/.25).max()))
        self.assertLess(maximum_added_slope, .2)
        self.metrics['maximumAddedFrontPeakVerticalSlope'] = maximum_added_slope
        self.metrics['oldMedialKnobReductionBeforeFinalField'] = medial_reductions

    def test_shared_seams_and_bounded_hip_knee_poses(self):
        groups = coincident_groups(np.concatenate([self.old[n]['vertices'] for n in LEG_PARTS]))
        poses = ((15, 0), (0, -45), (15, -45), (0, -90), (15, -90))
        probes = [(mode, hip, knee) for mode in ('world-X', 'native-rest-axis')
                  for hip, knee in poses]
        for mode, hip, knee in probes:
            pose = native_axis_leg_pose if mode == 'native-rest-axis' else leg_pose_points
            old_points, new_points, all_before, all_after = [], [], [], []
            worst, inherited = None, {}
            for name in LEG_PARTS:
                old, new = self.old[name], self.new[name]
                p, q, f = np.asarray(old['vertices']), np.asarray(new['vertices']), np.asarray(old['faces'])
                a, b = pose(self.before, old, hip, knee), pose(self.after, new, hip, knee)
                old_points.append(a)
                new_points.append(b)
                old_fail = set(np.flatnonzero(facing_dots(p, a, f) <= 0))
                new_fail = set(np.flatnonzero(facing_dots(q, b, f) <= 0))
                self.assertTrue(new_fail.issubset(old_fail), (name, hip, knee, new_fail-old_fail))
                if old_fail:
                    inherited[name] = sorted(int(i) for i in old_fail)
                self.assertGreater(float(triangle_areas(b, f).min()), 1e-10)
                changed = np.any(np.linalg.norm(q-p, axis=1)[f] > 1e-8, axis=1)
                ar, br = triangle_areas(a, f)/triangle_areas(p, f), triangle_areas(b, f)/triangle_areas(q, f)
                all_before.extend(ar[changed])
                all_after.extend(br[changed])
                ids = np.flatnonzero(changed)
                if len(ids):
                    i = int(ids[np.argmin((br/ar)[ids])])
                    row = {'mesh': name, 'face': i, 'relativeNormalizedArea': float(br[i]/ar[i]),
                        'beforePosedRestAreaRatio': float(ar[i]), 'afterPosedRestAreaRatio': float(br[i])}
                    if worst is None or row['relativeNormalizedArea'] < worst['relativeNormalizedArea']:
                        worst = row
            old_points, new_points = np.concatenate(old_points), np.concatenate(new_points)
            coherent = [ids for ids in groups if np.ptp(old_points[ids], axis=0).max() < .0002]
            self.assertGreater(len(coherent), 100)
            seam_spread = max(float(np.ptp(new_points[ids], axis=0).max()) for ids in coherent)
            self.assertLess(seam_spread, .0002)
            # Deep flexion is a separate stronger probe, with its additional
            # local compression explicitly reported rather than excluded.
            bound = .9 if knee == -90 else .95
            self.assertGreaterEqual(worst['relativeNormalizedArea'], bound, (hip, knee, worst))
            self.metrics['poses'].append({'axisMode': mode, 'hipDegrees': hip, 'kneeDegrees': knee,
                'affectedFaces': len(all_before), 'worstLocalAreaChange': worst,
                'localAreaBound': bound, 'seamSpread': seam_spread,
                'inheritedRestRelativeFacingIndices': inherited})


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--before', type=Path, required=True)
    parser.add_argument('--after', type=Path, required=True)
    parser.add_argument('--field-baseline', type=Path, required=True,
                        help='Matching study7 build with kneeFit disabled, including the approved thigh-depth and patella changes; isolates final X-only protection')
    parser.add_argument('--report', type=Path)
    args = parser.parse_args()
    BEFORE, AFTER, FIELD_BASELINE = args.before, args.after, args.field_baseline
    result = unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(KneeFitChecks))
    if args.report:
        assert args.report.resolve() not in (BEFORE.resolve(), AFTER.resolve())
        report = dict(KneeFitChecks.metrics)
        report.update(status='PASS / bounded checks only' if result.wasSuccessful() else 'FAIL',
            suites=result.testsRun, knownLimits=[
                'Native motion/contact and final visual acceptance are untested',
                'Deep 90-degree flexion permits and reports up to ten-percent extra local area compression',
                'The source skeleton/foot stance is retained; source anatomy is not certified'])
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(report, ensure_ascii=False, indent=2)+'\n')
    raise SystemExit(0 if result.wasSuccessful() else 1)
