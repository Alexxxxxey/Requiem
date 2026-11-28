"""Read-only source-weight elbow regression and posed union visibility probes.

The source BODY meshes overlap. Negative oriented triangles buried below the
actual outward-facing skin must not be projected as if they were exterior.
Seven interior samples are a bounded surface probe, not exhaustive intersection
proof, native KF playback, contact or anatomical acceptance.
"""
import argparse
import hashlib
import json
from pathlib import Path
import unittest

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
PARTS = ('Tri Right Upper Arm', 'Tri Right Forearm', 'Tri Right Wrist',
         'Tri Left Upper Arm', 'Tri Left Forearm', 'Tri Left Wrist')
SOURCE_WEIGHT_PARTS = ('Tri Right Forearm', 'Tri Left Forearm',
                      'Tri Right Wrist', 'Tri Left Wrist',
                      'Tri Right Hand', 'Tri Left hand')


def arm_pose(body, row, upper_degrees, forearm_degrees):
    """Actual palette LBS, including the native elbow axis after arm lowering."""
    p = np.asarray(row['vertices'])
    q, frame, total = p.copy(), np.zeros((len(p), 3, 3)), np.zeros(len(p))
    bones = body['bones']
    for entries in row['weights'].values():
        a = np.asarray(entries)
        np.add.at(total, a[:, 0].astype(int), a[:, 1])

    def ancestors(name):
        while name:
            yield name
            name = bones[name]['parent']

    for bone, entries in row['weights'].items():
        chain = list(ancestors(bone))
        root = next((n for n in chain if n in ('Bip01 L UpperArm', 'Bip01 R UpperArm')), None)
        a = np.asarray(entries)
        ids, w = a[:, 0].astype(int), a[:, 1]
        fraction = w/total[ids]
        moved = p[ids]
        rotation = np.eye(3)
        if root:
            side = 'R' if ' R ' in root else 'L'
            pivot = np.asarray(bones[root]['world'])[:3, 3]
            angle = np.radians(upper_degrees*(1 if side == 'R' else -1))
            c, s = np.cos(angle), np.sin(angle)
            parent_rotation = np.asarray(((c, 0, s), (0, 1, 0), (-s, 0, c)))
            forearm = 'Bip01 '+side+' Forearm'
            if forearm in chain:
                hinge = np.asarray(bones[forearm]['world'])
                hand = np.asarray(bones['Bip01 '+side+' Hand']['world'])[:3, 3]
                axis = hinge[:3, 2]/np.linalg.norm(hinge[:3, 2])
                if np.cross(axis, hand-hinge[:3, 3])[1] < 0:
                    axis = -axis
                theta = np.radians(forearm_degrees)
                # Rodrigues rotation applied in source space; its parent turn
                # carries this same axis/pivot into the actual lowered arm.
                v = moved-hinge[:3, 3]
                moved = (v*np.cos(theta)+np.cross(axis, v)*np.sin(theta)+
                         np.outer(v@axis, axis)*(1-np.cos(theta)))+hinge[:3, 3]
                x, y, z = axis
                skew = np.asarray(((0, -z, y), (z, 0, -x), (-y, x, 0)))
                rotation = np.cos(theta)*np.eye(3)+np.sin(theta)*skew+(1-np.cos(theta))*np.outer(axis, axis)
            moved = (moved-pivot)@parent_rotation.T+pivot
            rotation = parent_rotation@rotation
        q[ids] += (moved-p[ids])*fraction[:, None]
        np.add.at(frame, ids, fraction[:, None, None]*rotation)
    return q, frame


def union_visibility(body, degrees):
    """Ray-test seven samples on each negative-oriented retained arm triangle."""
    triangles, expected, part_names, face_ids, region, rest_areas = [], [], [], [], [], []
    for row in body['meshes']:
        if row['name'] not in PARTS:
            continue
        points, faces = np.asarray(row['vertices']), np.asarray(row['faces'])
        posed, frames = arm_pose(body, row, 75, degrees)
        rest = points[faces]
        rest_cross = np.cross(rest[:, 1]-rest[:, 0], rest[:, 2]-rest[:, 0])
        normal = np.linalg.solve(frames[faces].mean(1).transpose(0, 2, 1),
                                 rest_cross[:, :, None])[:, :, 0]
        normal /= np.maximum(np.linalg.norm(normal, axis=1)[:, None], 1e-15)
        center_x = abs(rest.mean(1)[:, 0])
        triangles.extend(posed[faces])
        expected.extend(normal)
        part_names.extend([row['name']]*len(faces))
        face_ids.extend(range(len(faces)))
        rest_areas.extend(np.linalg.norm(rest_cross, axis=1))
        region.extend((center_x > 23) & (center_x < 44))
    triangles, expected, region = map(np.asarray, (triangles, expected, region))
    first_edge = triangles[:, 1]-triangles[:, 0]
    second_edge = triangles[:, 2]-triangles[:, 0]
    posed_cross = np.cross(first_edge, second_edge)
    oriented = (posed_cross*expected).sum(1)/np.asarray(rest_areas)
    negative = np.flatnonzero(region & (oriented < 0))
    barycentrics = np.asarray([
        [1/3, 1/3, 1/3], [.9, .05, .05], [.05, .9, .05], [.05, .05, .9],
        [.45, .45, .1], [.45, .1, .45], [.1, .45, .45]])
    output = []
    for face in negative:
        direction, samples = expected[face], []
        # Moller-Trumbore rays against the actual full retained arm union.
        # A cover counts only when it faces outward along this ray, not when
        # it is an inward-facing entrance into a neighbouring surface.
        cross_direction = np.cross(direction, second_edge)
        determinant = (first_edge*cross_direction).sum(1)
        nonparallel = abs(determinant) > 1e-10
        inverse = np.where(nonparallel, 1/np.where(nonparallel, determinant, 1), 0)
        outward = (posed_cross*direction).sum(1) > 0
        for coefficients in barycentrics:
            origin = coefficients@triangles[face]+direction*1e-5
            relative = origin-triangles[:, 0]
            u = (relative*cross_direction).sum(1)*inverse
            cross_relative = np.cross(relative, first_edge)
            v = (direction*cross_relative).sum(1)*inverse
            distance = (second_edge*cross_relative).sum(1)*inverse
            valid = (nonparallel & outward & (u >= -1e-8) & (v >= -1e-8)
                     & (u+v <= 1+1e-8) & (distance > .0005))
            nearest = int(np.argmin(np.where(valid, distance, np.inf)))
            hit = bool(valid[nearest])
            samples.append({
                'barycentric': coefficients.tolist(), 'behindOutwardFacingSkin': hit,
                'coverPart': part_names[nearest] if hit else None,
                'coverFace': face_ids[nearest] if hit else None,
                'coverDepth': float(distance[nearest]) if hit else None})
        output.append({
            'part': part_names[face], 'face': face_ids[face], 'oriented': float(oriented[face]),
            'behindOutwardFacingSkin': all(row['behindOutwardFacingSkin'] for row in samples),
            'samples': samples})
    return {
        'elbowDegrees': degrees, 'negativeFaceCount': len(output),
        'coveredNegativeFaceCount': sum(row['behindOutwardFacingSkin'] for row in output),
        'faces': output}


class ElbowVisibilityChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.before = json.loads(BEFORE.read_text())
        cls.after = json.loads(AFTER.read_text())
        cls.old = {r['name']: r for r in cls.before['meshes']}
        cls.new = {r['name']: r for r in cls.after['meshes']}
        cls.metrics = {
            'sourceSixSha256': hashlib.sha256(BEFORE.read_bytes()).hexdigest(),
            'afterSha256': hashlib.sha256(AFTER.read_bytes()).hexdigest(),
            'scope': 'Unchanged source elbow weights, actual source face axial spacing, source-coherent seams and seven-sample posed union visibility. Native animation/contact and exhaustive surface intersection remain untested.',
            'visibility': [], 'seams': []}

    def test_source_elbow_weights_rig_uv_topology_and_hand_endpoints_are_exact(self):
        self.assertEqual(self.before['sha256'], self.after['sha256'])
        self.assertEqual(self.before['bones'], self.after['bones'])
        for name, row in self.old.items():
            new = self.new[name]
            for key in ('faces', 'uv', 'nativeLayout', 'renderState'):
                self.assertEqual(row.get(key), new.get(key), (name, key))
        for name in SOURCE_WEIGHT_PARTS:
            row, new = self.old[name], self.new[name]
            self.assertEqual(row['weights'], new['weights'], name)
            self.assertEqual(row.get('sourceWeights', row['weights']),
                             new.get('sourceWeights', new['weights']), name)
            if 'hand' in name.lower():
                self.assertEqual(row['vertices'], new['vertices'], name)
                self.assertEqual(row['normals'], new['normals'], name)
        # Actual previously compressed outer face, independently selected by
        # the rendered ray receipt. Test its native source spacing directly.
        old, new = self.old['Tri Right Forearm'], self.new['Tri Right Forearm']
        self.assertEqual(old['faces'][451], [257, 315, 258])
        ids = np.array(old['faces'][451])
        native = np.asarray(old['sourceVertices'])[ids, 0]
        previous = np.asarray(old['vertices'])[ids, 0]
        current = np.asarray(new['vertices'])[ids, 0]
        source_span, before_span, after_span = map(float, (np.ptp(native), np.ptp(previous), np.ptp(current)))
        self.assertGreater(source_span, 2)
        self.assertLess(before_span/source_span, .8)
        self.assertAlmostEqual(after_span/source_span, 1., delta=1e-5)
        self.metrics['outerFace451AxialSpan'] = {'source': source_span, 'studySix': before_span,
            'after': after_span, 'afterToSourceRatio': after_span/source_span}

    def test_actual_native_hinges_preserve_source_coherent_part_seams(self):
        for side in ('Left', 'Right'):
            names = ['Tri '+side+' '+n for n in ('Upper Arm', 'Forearm', 'Wrist')]
            names.append('Tri Left hand' if side == 'Left' else 'Tri Right Hand')
            for first, second in zip(names, names[1:]):
                a, b = self.old[first], self.old[second]
                p, q = np.asarray(a['vertices']), np.asarray(b['vertices'])
                pairs = np.argwhere(np.linalg.norm(p[:, None]-q[None], axis=2) < .0002)
                self.assertGreater(len(pairs), 20)
                for angle in (0, 30, 65, 90, 110):
                    pa, _ = arm_pose(self.after, self.new[first], 75, angle)
                    pb, _ = arm_pose(self.after, self.new[second], 75, angle)
                    spread = float(np.linalg.norm(pa[pairs[:, 0]]-pb[pairs[:, 1]], axis=1).max())
                    self.assertLess(spread, .0002, (first, second, angle))
                    self.metrics['seams'].append({'parts': [first, second], 'elbowDegrees': angle,
                        'pairs': len(pairs), 'maximumSpread': spread})

    def test_negative_oriented_samples_remain_below_actual_union_exterior(self):
        for angle in (65, 90, 110):
            result = union_visibility(self.after, angle)
            self.metrics['visibility'].append(result)
            uncovered = [face for face in result['faces'] if not face['behindOutwardFacingSkin']]
            self.assertEqual(uncovered, [], (angle, uncovered))
        self.metrics['visibilityMethod'] = {
            'parts': list(PARTS), 'sourceRestAbsXRegion': [23, 44],
            'armDegreesFromSourceT': 75,
            'barycentrics': [[1/3,1/3,1/3],[.9,.05,.05],[.05,.9,.05],[.05,.05,.9],
                            [.45,.45,.1],[.45,.1,.45],[.1,.45,.45]],
            'rayOriginOffsetNative': .00001, 'minimumCoverDepthNative': .0005,
            'coverRequirement': 'Another actual posed triangle in the same retained arm union, facing outward along the transported expected rest normal; all seven samples covered',
            'limits': 'Finite interior sampling does not prove every edge or every camera/animation frame. All source faces remain; the original exploratory all-triangle/relative-turn failures were not reclassified as passes.'}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--before', type=Path, default=ROOT/'docs/assets/bodies/female_fit_v1/pelvis_study_v6/body.json')
    parser.add_argument('--after', type=Path, default=ROOT/'docs/assets/bodies/female_fit_v1/form_study_v7/body.json')
    parser.add_argument('--report', type=Path)
    args = parser.parse_args()
    BEFORE, AFTER = args.before, args.after
    result = unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(ElbowVisibilityChecks))
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(dict(ElbowVisibilityChecks.metrics, suites=result.testsRun,
            status='PASS bounded source-weight/posed-union probes; native and anatomical acceptance separate' if result.wasSuccessful() else 'FAIL'), indent=2)+'\n')
    raise SystemExit(0 if result.wasSuccessful() else 1)
