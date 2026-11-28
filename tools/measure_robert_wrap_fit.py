"""Measure neutral fit on the body and the two panel surfaces decoded from NIF."""
import argparse
import json
from pathlib import Path

import numpy as np
from scipy.spatial import cKDTree

from body_study_wraps import SkinSurface
from build_dark_seducer_blockout import export_body
from test_kimodo_run_animation import intersecting_triangles


SKIN = ('Tri Groin 0', 'Tri Right Upper Leg', 'Tri Chest 0')


def skin_distances(points, triangles):
    """Use the nearest skin vertex as an upper bound; check every qualifying face."""
    minimum = triangles.min(axis=1)
    maximum = triangles.max(axis=1)
    upper_bounds = cKDTree(triangles.reshape(-1, 3)).query(points)[0]
    distances = []
    for point, bound in zip(points, upper_bounds):
        box_distance = np.maximum(np.maximum(minimum - point, point - maximum), 0)
        candidates = triangles[np.einsum('ij,ij->i', box_distance, box_distance) <= bound**2 + 1e-9]
        _, _, squared = SkinSurface.closest_on_triangles(point, candidates)
        distances.append(np.sqrt(squared.min()))
    return np.asarray(distances)


def clearance(points, weights, triangles, pelvis):
    distances = skin_distances(points, triangles)
    offsets = points[:, :2] - pelvis[:2]
    front = offsets[:, 1] >= abs(offsets[:, 0])
    rear = -offsets[:, 1] >= abs(offsets[:, 0])
    results = {}
    for sector, selected in [('all', np.ones(len(points), dtype=bool)), ('front', front),
                             ('sides', ~(front | rear)), ('back', rear)]:
        values = distances[selected]
        area = weights[selected]
        order = values.argsort()
        cumulative = area[order].cumsum()
        median_index = order[np.searchsorted(cumulative, cumulative[-1] * .5)]
        results[sector] = {'samples': len(values), 'mean': round(float(np.average(values, weights=area)), 4),
                           'median': round(float(values[median_index]), 4)}
    return results


def measure(path, profile):
    pattern = json.loads(profile.read_text())
    config = pattern['shortOuterWrap']
    body = export_body(path, expected_mesh_count=19)
    meshes = {mesh['name']: mesh for mesh in body['meshes']}
    skin = np.concatenate([np.asarray(meshes[name]['vertices'])[meshes[name]['faces']] for name in SKIN])
    underwrap = meshes['Tri Groin 1']
    underwrap_triangles = np.asarray(underwrap['vertices'])[underwrap['faces']]
    pelvis = np.asarray(body['bones']['Bip01 Pelvis']['world'])[:3, 3]
    columns, rows = config['thetaSegments'] + 1, config['verticalSegments'] + 1
    if (rows - 1) % 2:
        raise ValueError('Lower half must end on a grid row')
    count = columns * rows
    bands, hems, outer_hems = [], [], []
    crossing_faces = 0
    for panel in config['panels']:
        mesh = meshes[panel['nativeName']]
        points = np.asarray(mesh['vertices'])
        faces = np.asarray(mesh['faces'])
        outer_count = 2 * config['verticalSegments'] * config['thetaSegments']
        inner_faces = faces[outer_count:2 * outer_count]
        np.testing.assert_array_equal(inner_faces, faces[:outer_count, ::-1] + count)
        inner_grid = points[count:2 * count].reshape(rows, columns, 3)
        if np.any(inner_grid[-1, :, 2] <= inner_grid[0, :, 2]):
            raise ValueError('Expected the first grid row to be the free hem')
        bands.append(points[inner_faces[:outer_count // 2]])
        visible_band = points[faces[:outer_count // 2]]
        nearby = underwrap_triangles[:, :, 2].min(axis=1) <= visible_band[:, :, 2].max() + 1e-6
        if np.any(nearby):
            crossings = intersecting_triangles(visible_band, underwrap_triangles[nearby])
            crossing_faces += len({index for index, _ in crossings})
        hems.append(np.stack((inner_grid[0, :-1], inner_grid[0, 1:]), axis=1))
        outer_hems.append(points[:columns])
    band = np.concatenate(bands)
    area = np.linalg.norm(np.cross(band[:, 1] - band[:, 0], band[:, 2] - band[:, 0]), axis=1) * .5
    hem = np.concatenate(hems)
    length = np.linalg.norm(hem[:, 1] - hem[:, 0], axis=1)
    hem_points = np.concatenate(outer_hems)
    spans = np.ptp(hem_points, axis=0)
    return {'pattern': pattern['id'], 'nifSha256': body['sha256'],
            'lowerHalfInnerClearance': clearance(band.mean(axis=1), area, skin, pelvis),
            'hemInnerClearance': clearance(hem.mean(axis=1), length, skin, pelvis),
            'lowerHalfOuterFacesCrossingUnderlyingGroinWrap': crossing_faces,
            'outerHemFrontViewWidth': round(float(spans[0]), 4),
            'outerHemSideViewDepth': round(float(spans[1]), 4)}, hem_points


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--reference', type=Path, required=True, help='Reference Imperial NIF')
    parser.add_argument('--reference-profile', type=Path, required=True)
    parser.add_argument('--candidate', type=Path)
    parser.add_argument('--candidate-profile', type=Path)
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    if bool(args.candidate) != bool(args.candidate_profile):
        parser.error('Pass --candidate and --candidate-profile together')
    report = {
        'units': 'native model units, neutral bind',
        'method': ('Unsigned shortest distance from each inner lower-half face centroid or inner hem-edge midpoint '
                   'to actual pelvis, upper-leg and chest skin triangles. Means and medians use face area or hem-edge '
                   'length. Front and back sectors are each 90 degrees around the pelvis origin. Outer hem width and '
                   'depth use axis-aligned silhouette extents. Pose intersections are tested separately.'),
        'skinParts': list(SKIN),
    }
    report['reference'], before = measure(args.reference, args.reference_profile)
    if args.candidate:
        report['candidate'], after = measure(args.candidate, args.candidate_profile)
        if before.shape == after.shape:
            report['maxCorrespondingHemHeightChange'] = round(float(np.max(abs(after[:, 2] - before[:, 2]))), 5)
    output = json.dumps(report, indent=2) + '\n'
    if args.output:
        args.output.write_text(output)
    else:
        print(output, end='')


if __name__ == '__main__':
    main()
