"""Read-only geometry, authored-pose, layer and liner evidence for own wraps.

Only JSON receipts are written. Body/cloth geometry, materials, weights and
render settings are never modified. Open source skin parts and short hems make
global point-inside counts unsuitable as a visible-intersection acceptance gate.
"""
import argparse
import hashlib
import json
from collections import defaultdict
from itertools import product
from pathlib import Path

import numpy as np

from body_study_wraps import ROOT, DEFAULT_OUTPUT, review_geometry


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def pose_points(row, matrices):
    points = np.asarray(row['vertices'])
    output, total = np.zeros_like(points), np.zeros(len(points))
    for bone, entries in row['weights'].items():
        if not entries:
            continue
        values = np.asarray(entries)
        ids, weights = values[:, 0].astype(int), values[:, 1]
        matrix = matrices[bone]
        output[ids] += (points[ids]@matrix[:3, :3].T+matrix[:3, 3])*weights[:, None]
        np.add.at(total, ids, weights)
    return output/total[:, None]


def recipe_matrices(body, recipe):
    """Reproduce the existing renderer's authored hierarchical rotations."""
    output = {name: np.eye(4) for name in body['bones']}

    def descendant(name, ancestor):
        while name:
            if name == ancestor:
                return True
            name = body['bones'][name]['parent']
        return False

    def event(name, axis, degrees):
        pivot = np.asarray(body['bones'][name]['world'])[:3, 3]
        pivot = output[name][:3, :3]@pivot+output[name][:3, 3]
        x, y, z = np.asarray(axis)/np.linalg.norm(axis)
        cosine, sine = np.cos(np.radians(degrees)), np.sin(np.radians(degrees))
        skew = np.asarray(((0, -z, y), (z, 0, -x), (-y, x, 0)))
        rotation = (cosine*np.eye(3)+sine*skew
                    +(1-cosine)*np.outer((x, y, z), (x, y, z)))
        matrix = np.eye(4)
        matrix[:3, :3], matrix[:3, 3] = rotation, pivot-rotation@pivot
        for bone in output:
            if descendant(bone, name):
                output[bone] = matrix@output[bone]

    for side, sign in (('L', -1), ('R', 1)):
        event('Bip01 '+side+' UpperArm', (0, 1, 0), sign*recipe['armsDegreesFromT'])
    for row in recipe['boneRotations']:
        event(row['bone'], row['resolvedWorldAxis'], row['degrees'])
    return output


def authored_matrices(body, body_sha, config):
    recipe_path, actual_path = ROOT/config['poseRecipeSource'], ROOT/config['matrixSource']
    recipes, actual = json.loads(recipe_path.read_text()), json.loads(actual_path.read_text())
    assert sha(actual_path) == config['matrixSourceSha256']
    matrices = {row['pose']: recipe_matrices(body, row['recipe'])
                for row in recipes['formStudy']['poses']}
    maximum_error = 0.
    for name, data in actual['poses'].items():
        assert data['bodyJsonSha256'] == body_sha
        saved = {bone: np.asarray(matrix) for bone, matrix in data['boneDeltasNative'].items()}
        for bone, matrix in saved.items():
            maximum_error = max(maximum_error, float(abs(matrices[name][bone]-matrix).max()))
        # Use actual Blender readback for the four saved control poses.
        matrices[name] = saved
    assert maximum_error < config['maximumMatrixCalibrationError']
    return matrices, {'poseRecipeSource': str(recipe_path), 'poseRecipeSha256': sha(recipe_path),
                      'actualMatrixSource': str(actual_path), 'actualMatrixSha256': sha(actual_path),
                      'matrixCalibrationMaximumAbsoluteErrorVsActualBlender': maximum_error}


class PosedSkinUnion:
    """First forward skin crossing diagnostic; source parts are not watertight."""
    def __init__(self, body, matrices, config):
        triangles = []
        for row in body['meshes']:
            if row['name'] in config['bodySkinParts']:
                triangles.extend(pose_points(row, matrices)[np.asarray(row['faces'])])
        self.triangles = np.asarray(triangles)
        projected = self.triangles[:, :, [0, 2]]
        self.a = projected[:, 0]
        self.b, self.c = projected[:, 1]-self.a, projected[:, 2]-self.a
        self.determinant = self.b[:, 0]*self.c[:, 1]-self.b[:, 1]*self.c[:, 0]
        self.cell, self.tolerance = config['rayCellSize'], config['rayTolerance']
        self.grid = defaultdict(list)
        low, high = np.floor(projected.min(1)/self.cell).astype(int), np.floor(projected.max(1)/self.cell).astype(int)
        for index, (minimum, maximum) in enumerate(zip(low, high)):
            for key in product(*(range(a, b+1) for a, b in zip(minimum, maximum))):
                self.grid[key].append(index)

    def contains(self, point):
        ids = np.asarray(self.grid.get(tuple(np.floor(point[[0, 2]]/self.cell).astype(int)), []), int)
        ids = ids[abs(self.determinant[ids]) > 1e-10]
        if not len(ids):
            return False
        delta = point[[0, 2]]-self.a[ids]
        u = (delta[:, 0]*self.c[ids, 1]-delta[:, 1]*self.c[ids, 0])/self.determinant[ids]
        v = (self.b[ids, 0]*delta[:, 1]-self.b[ids, 1]*delta[:, 0])/self.determinant[ids]
        y = (self.triangles[ids, 0, 1]+u*(self.triangles[ids, 1, 1]-self.triangles[ids, 0, 1])
             +v*(self.triangles[ids, 2, 1]-self.triangles[ids, 0, 1]))
        hits = np.flatnonzero((u >= -1e-8) & (v >= -1e-8) & (u+v <= 1+1e-8)
                             & (y > point[1]+self.tolerance))
        if not len(hits):
            return False
        # Normal.Y is the opposite of the projected X/Z determinant. A free
        # thigh first-entry is not an exit from the current body's interior.
        first = hits[np.argmin(y[hits])]
        return bool(self.determinant[ids[first]] < 0)


def motion_review(garments, body, matrices, config):
    results = []
    for name, matrix in matrices.items():
        union, rows = PosedSkinUnion(body, matrix, config['poseReview']), []
        for row in garments['meshes']:
            points, faces = np.asarray(row['vertices']), np.asarray(row['faces'])
            posed = pose_points(row, matrix)
            rest_triangles, triangles = points[faces], posed[faces]
            old = np.linalg.norm(np.cross(rest_triangles[:, 1]-rest_triangles[:, 0], rest_triangles[:, 2]-rest_triangles[:, 0]), axis=1)
            new = np.linalg.norm(np.cross(triangles[:, 1]-triangles[:, 0], triangles[:, 2]-triangles[:, 0]), axis=1)
            assert np.isfinite(posed).all() and new.min() > config['normalEpsilon']
            inside = []
            if row['name'] in ('Hips linen continuous wrap', 'Hips linen diagonal overlap'):
                mids = np.asarray(row['midSurfacePoints'])
                cosine = (mids[:, 1]-config['sectionAxisY'])/np.linalg.norm(mids[:, :2]-[0, config['sectionAxisY']], axis=1)
                lower, upper = config['poseReview']['domainZ']
                domain = np.flatnonzero((mids[:, 2] >= lower) & (mids[:, 2] <= upper)
                                       & (cosine >= config['poseReview']['minimumFrontCosine']))
                for index in domain:
                    if union.contains(posed[index]) or union.contains(posed[index+len(mids)]):
                        inside.append(int(index))
            worst, outer = int(np.argmin(new/old)), row.get('outerFaceCount', 0)
            rows.append({'mesh': row['name'], 'minimumPosedDoubleArea': float(new.min()),
                         'minimumPosedRestAreaRatio': float((new/old).min()), 'worstFace': worst,
                         'worstFaceRegion': 'outer' if worst < outer else 'inner' if worst < 2*outer else 'thickness wall',
                         'frontFitDomainInsideMidpoints': inside})
        results.append({'pose': name, 'meshes': rows})
    return {'status': 'PASS finite nondegenerate authored pose geometry; body-interior probes MEASURED only',
            'scope': 'Eight authored poses. Actual saved Blender deltas for T/A/Sit/Squat; calibrated existing-renderer recipes for the other four. Open source body crossings, cloth self-overlap and short-hem viewpoints prevent inside counts from certifying visible intersections. Native animation/contact and whole-triangle clearance are not certified.',
            'poses': results}


def layer_review(garments, matrices):
    layers = []
    for overlay in garments['meshes']:
        if 'sharedCoreAttachment' not in overlay:
            continue
        core_name = overlay['bindingAdjustment']['sourceMesh']
        core = next(row for row in garments['meshes'] if row['name'] == core_name)
        results = []
        for name, matrix in matrices.items():
            core_points, points = pose_points(core, matrix), pose_points(overlay, matrix)
            gaps, count = [], len(overlay['midSurfacePoints'])
            for index, reference in enumerate(overlay['sharedCoreAttachment']):
                triangle = core_points[reference['coreVertices']]
                normal = np.cross(triangle[1]-triangle[0], triangle[2]-triangle[0])
                normal /= np.linalg.norm(normal)
                reference_point = np.asarray(reference['barycentric'])@triangle
                gaps.append(float(np.dot(points[count+index]-reference_point, normal)))
            gaps = np.asarray(gaps)
            results.append({'pose': name, 'minimumSignedCoreOuterToOverlayInnerGap': float(gaps.min()),
                            'medianGap': float(np.median(gaps)), 'p01Gap': float(np.quantile(gaps, .01)),
                            'negativeAttachmentGaps': int(np.count_nonzero(gaps < 0)),
                            'worstMidIndex': int(gaps.argmin())})
        layers.append({'overlay': overlay['name'], 'core': core_name, 'poses': results})
    return {'status': 'MEASURED local signed attachment gaps; visual acceptance is separate',
            'scope': 'All shared-field chest/hip layers. Overlay-inner point distance from its actual posed core outer attachment triangle. Negative measures are local order warnings, particularly at natural folded inner surfaces; this is not a camera-visible intersection, full triangle-intersection or native-motion certificate.',
            'layers': layers}


def liner_review(garments, body, matrices, config):
    config = config['poseReview']['linerCoverage']
    source = next(row for row in body['meshes'] if row['name'] == config['bodyPart'])
    cloth = next(row for row in garments['meshes'] if row.get('constructionRole') == 'inner_liner')
    points, faces = np.asarray(source['vertices']), np.asarray(source['faces'])
    triangles = points[faces]
    center = triangles.mean(1)
    cross = np.cross(triangles[:, 1]-triangles[:, 0], triangles[:, 2]-triangles[:, 0])
    lower, upper = config['zRange']
    ids = np.flatnonzero((abs(center[:, 0]) < config['maximumAbsX']) & (center[:, 2] > lower)
                        & (center[:, 2] < upper) & (center[:, 1] > config['minimumY']) & (cross[:, 1] > 0))
    bary = np.asarray(config['samples'])
    assert len(ids) > 0 and len(bary) > 0
    results = []
    for name, matrix in matrices.items():
        triangles = pose_points(cloth, matrix)[np.asarray(cloth['faces'])]
        a = triangles[:, 0, [0, 2]]
        b, c = triangles[:, 1, [0, 2]]-a, triangles[:, 2, [0, 2]]-a
        determinant = b[:, 0]*c[:, 1]-b[:, 1]*c[:, 0]
        valid = determinant < -1e-10
        body_triangles = pose_points(source, matrix)[faces[ids]]
        samples = np.einsum('si,nij->nsj', bary, body_triangles).reshape(-1, 3)
        failures, distances = [], []
        for index, point in enumerate(samples):
            delta = point[[0, 2]]-a
            u = (delta[:, 0]*c[:, 1]-delta[:, 1]*c[:, 0])/np.where(valid, determinant, 1)
            v = (b[:, 0]*delta[:, 1]-b[:, 1]*delta[:, 0])/np.where(valid, determinant, 1)
            y = triangles[:, 0, 1]+u*(triangles[:, 1, 1]-triangles[:, 0, 1])+v*(triangles[:, 2, 1]-triangles[:, 0, 1])
            hit = (valid & (u >= -1e-8) & (v >= -1e-8) & (u+v <= 1+1e-8)
                   & (y > point[1]+config['minimumForwardDistance']))
            if not hit.any():
                failures.append({'sourceFace': int(ids[index//len(bary)]),
                                 'barycentric': bary[index%len(bary)].tolist(), 'bodyPoint': point.tolist()})
            else:
                distances.append(float((y[hit]-point[1]).min()))
        results.append({'pose': name, 'testedSourceFaces': ids.tolist(), 'sampleCount': len(samples),
                        'uncoveredCount': len(failures), 'uncoveredExamples': failures[:20],
                        'minimumCoverDistanceNative': min(distances) if distances else None})
    return {'status': 'PASS bounded forward-ray liner coverage' if not any(row['uncoveredCount'] for row in results) else 'KNOWN ISSUE uncovered liner samples',
            'scope': 'Seven forward-ray samples per selected actual visible-front pubic triangle, with bounds in the central art profile. An outward-facing liner hit must lie in front after each authored pose. Does not certify every camera/animation or whole-garment clearance.',
            'poses': results}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--garments', type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument('--output-dir', type=Path)
    args = parser.parse_args()
    garments = json.loads(args.garments.read_text())
    body_path, profile_path = Path(garments['sourceBody']), Path(garments['artProfile'])
    body, profile = json.loads(body_path.read_text()), json.loads(profile_path.read_text())
    assert sha(body_path) == garments['sourceBodySha256'] == profile['sourceBodySha256']
    assert sha(profile_path) == garments['artProfileSha256']
    assert garments['bones'] == body['bones']
    initial_hashes = [sha(path) for path in (args.garments, body_path, profile_path)]
    matrices, calibration = authored_matrices(body, garments['sourceBodySha256'], profile['poseReview'])
    common = dict(garmentSha256=initial_hashes[0], bodySha256=initial_hashes[1], artProfileSha256=initial_hashes[2])
    output = args.output_dir or args.garments.parent
    output.mkdir(parents=True, exist_ok=True)
    reviews = {
        'garment_geometry_review.json': review_geometry(garments, body),
        'garment_motion_review.json': dict(motion_review(garments, body, matrices, profile), **calibration),
        'garment_layer_review.json': layer_review(garments, matrices),
        'liner_coverage_review.json': liner_review(garments, body, matrices, profile)}
    for filename, result in reviews.items():
        (output/filename).write_text(json.dumps(dict(result, **common), indent=2)+'\n')
        print(filename, result['status'])
    matrix_receipt = dict(method='Actual four saved Blender deltas; four calibrated existing authored recipes',
                          sourceBodySha256=common['bodySha256'], **calibration,
                          poses={name: {bone: matrix.tolist() for bone, matrix in rows.items()}
                                 for name, rows in matrices.items()})
    (output/'audit_pose_matrices.json').write_text(json.dumps(matrix_receipt, indent=2)+'\n')
    assert initial_hashes == [sha(path) for path in (args.garments, body_path, profile_path)]


if __name__ == '__main__':
    main()
