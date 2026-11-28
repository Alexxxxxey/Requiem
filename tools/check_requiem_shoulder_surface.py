"""Measure strict non-coplanar intersections in the owned shoulder study.

This bounded diagnostic excludes identified internal Chest caps and triangles
sharing a welded vertex. It is not a full manifold/contact/native-motion test.
"""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np

from body_study_shoulders import _joint_data, _moving_bone, _pose_problem, _pose_surface


def segment_hits_triangle(segment, triangle):
    direction = segment[1]-segment[0]
    e1, e2 = triangle[1]-triangle[0], triangle[2]-triangle[0]
    h = np.cross(direction, e2)
    determinant = h@e1
    if abs(determinant) < 1e-10:
        return False
    inverse = 1/determinant
    offset = segment[0]-triangle[0]
    u = inverse*(offset@h)
    if not 1e-7 < u < 1-1e-7:
        return False
    cross = np.cross(offset, e1)
    v = inverse*(direction@cross)
    if v < 1e-7 or u+v > 1-1e-7:
        return False
    t = inverse*(e2@cross)
    return 1e-7 < t < 1-1e-7


def intersections(points, faces):
    triangles = points[faces]
    lo, hi = triangles.min(1), triangles.max(1)
    count, examples = 0, []
    for i in range(len(triangles)):
        candidates = np.flatnonzero(np.all(hi[i] > lo+1e-8, axis=1)
                                    & np.all(hi > lo[i]+1e-8, axis=1)
                                    & (np.arange(len(triangles)) > i))
        for j in candidates:
            if set(faces[i]) & set(faces[j]):
                continue
            edges = ((0, 1), (1, 2), (2, 0))
            if (any(segment_hits_triangle(triangles[i, [a, b]], triangles[j]) for a, b in edges)
                    or any(segment_hits_triangle(triangles[j, [a, b]], triangles[i]) for a, b in edges)):
                count += 1
                if len(examples) < 8:
                    examples.append([int(i), int(j)])
    return {'strictIntersectionPairs': count, 'examples': examples}


def review(path, config):
    raw = path.read_bytes()
    body = json.loads(raw)
    data = _joint_data(body, config)
    problem = _pose_problem(data['q'], body, data, config)
    weights = np.asarray([sum(v for bone, v in data['weights'][i].items() if _moving_bone(bone))
                          for i in data['first']])
    poses = {}
    for angle in config['weightFit']['posesDegrees']:
        points, *_ = _pose_surface(weights, angle, problem)
        poses[str(angle)] = intersections(points, data['triangles'][~data['caps']])
    return {'bodyJsonSha256': hashlib.sha256(raw).hexdigest(), 'poses': poses,
            'internalCapFacesExcludedFromReviewOnly': int(data['caps'].sum()),
            'outerTrianglesChecked': int(np.count_nonzero(~data['caps']))}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--before', type=Path, required=True)
    parser.add_argument('--after', type=Path, required=True)
    parser.add_argument('--profile', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    assert args.output.resolve() not in {args.before.resolve(), args.after.resolve(), args.profile.resolve()}, 'Do not overwrite a review input'
    config = json.loads(args.profile.read_text())['jointFit']
    result = {'scope': __doc__.strip(), 'before': review(args.before, config), 'after': review(args.after, config)}
    assert all(row['strictIntersectionPairs'] == 0 for row in result['after']['poses'].values()), result
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2)+'\n')
    print(json.dumps({name: {pose: row['strictIntersectionPairs'] for pose, row in result[name]['poses'].items()}
                      for name in ('before', 'after')}))
