"""Bounded study-only shoulder-root shape correction in the common field.

The root and underside are reshaped together across BODY parts; caps, source
weights, skeleton and endpoint coordinates are retained. This is not native
animation or weight-fit acceptance.
"""
import numpy as np

from requiem_body import lobe, smoothstep


def shoulder_transition(points, config):
    p = np.asarray(points, dtype=float)
    if not config.get('enabled', True):
        return p.copy()
    x, y, z = p.T
    ax = abs(x)
    protect = 1-smoothstep(*config['headJoinFade'], z)
    protect *= 1-smoothstep(*config['armEndFade'], ax)
    delta = np.zeros_like(p)
    root = config['rootInward']
    mask = lobe(ax, *root['xLobe'])*lobe(z, *root['zLobe'])
    mask *= lobe(y, *root['yLobe'])*protect
    delta[:, 0] -= np.sign(x)*root['amount']*mask
    under = config['undersideLift']
    mask = lobe(ax, *under['xLobe'])*lobe(z, *under['zLobe'])
    mask *= lobe(y, *under['yLobe'])*protect
    delta[:, 2] += under['amount']*mask
    cap = config['deltoidTop']
    mask = lobe(ax, *cap['xLobe'])*lobe(z, *cap['zLobe'])
    mask *= lobe(y, *cap['yLobe'])*protect
    delta[:, 2] += cap['amount']*mask
    return p+delta


def jacobian(points, config, epsilon=0.001):
    points = np.asarray(points, dtype=float)
    columns = []
    for axis in np.eye(3)*epsilon:
        columns.append((shoulder_transition(points+axis, config)
                        -shoulder_transition(points-axis, config))/(2*epsilon))
    return np.stack(columns, axis=2)


# Joint fitting works on the actual owned study mesh after its broad fields and
# surface reconstruction. Caps remain present but are not outer-fit neighbors.
def _joint_data(body, config):
    from collections import defaultdict
    import hashlib
    import json
    chosen = [row for row in body['meshes'] if row['name'] in config['parts']]
    assert {row['name'] for row in chosen} == set(config['parts'])
    assert body['sha256'] == config['sourceSha256'], 'Unreviewed body source'
    topology = [[row['name'], len(row['vertices']), row['faces']] for row in chosen]
    digest = hashlib.sha256(json.dumps(topology, separators=(',', ':')).encode()).hexdigest()
    assert digest == config['topologySha256'], 'Unreviewed joint topology'
    p = np.concatenate([row['vertices'] for row in chosen])
    normals = np.concatenate([row['normals'] for row in chosen])
    faces, kinds, weights = [], [], []
    offset = 0
    for kind, row in enumerate(chosen):
        faces.extend((np.asarray(row['faces'])+offset).tolist())
        kinds.extend([kind]*len(row['faces']))
        values = [{} for _ in row['vertices']]
        for name, entries in row['weights'].items():
            for index, value in entries:
                values[index][name] = value
        weights.extend(values)
        offset += len(row['vertices'])
    faces, kinds = np.asarray(faces), np.asarray(kinds)
    _, first, inverse = np.unique(np.round(p, config['weldDecimals']), axis=0,
                                  return_index=True, return_inverse=True)
    q = p[first].copy()
    triangles = inverse[faces]
    edge_faces = defaultdict(list)
    for i, tri in enumerate(triangles):
        for a, b in ((0, 1), (1, 2), (2, 0)):
            edge_faces[tuple(sorted((tri[a], tri[b])))].append(i)
    adjacency = [set() for _ in triangles]
    for ids in edge_faces.values():
        if len(ids) == 2:
            a, b = ids
            adjacency[a].add(b)
            adjacency[b].add(a)
    caps = np.zeros(len(triangles), dtype=bool)
    seen = set()
    for start in range(len(triangles)):
        if start in seen:
            continue
        pending, component = [start], []
        seen.add(start)
        while pending:
            i = pending.pop()
            component.append(i)
            for j in adjacency[i]:
                if j not in seen:
                    seen.add(j)
                    pending.append(j)
        nodes = q[np.unique(triangles[component])]
        cap_config = config['capClassification']
        if (len(component) <= cap_config['maximumComponentFaces']
                and all(chosen[kinds[i]]['name'] == cap_config['part'] for i in component)
                and abs(nodes[:, 0]).min() > cap_config['minimumAbsX']
                and nodes[:, 2].min() > cap_config['minimumZ']):
            caps[component] = True
    assert int(caps.sum()) == config['capClassification']['expectedFaces']
    neighbors = [set() for _ in q]
    for tri in triangles[~caps]:
        for a, b in ((0, 1), (1, 2), (2, 0)):
            neighbors[tri[a]].add(tri[b])
            neighbors[tri[b]].add(tri[a])
    degree = np.asarray(list(map(len, neighbors)))
    width = int(degree.max())
    neighbor_indices = np.asarray([list(values)+[i]*(width-len(values))
                                   for i, values in enumerate(neighbors)])
    neighbor_valid = np.arange(width)[None] < degree[:, None]
    return dict(chosen=chosen, p=p, normals=normals, faces=faces, kinds=kinds,
                q=q, triangles=triangles, first=first, inverse=inverse,
                weights=weights, caps=caps, neighbors=neighbors, degree=degree,
                neighborIndices=neighbor_indices, neighborValid=neighbor_valid,
                topologySha256=digest)


def _neighbor_average(values, data):
    extra = (None,)*(values.ndim-1)
    valid = data['neighborValid'][(slice(None), slice(None))+extra]
    denominator = np.maximum(data['degree'], 1)[(...,)+extra]
    average = (values[data['neighborIndices']]*valid).sum(1)/denominator
    return np.where((data['degree'] > 0)[(...,)+extra], average, values)


def _joint_mask(points, config):
    a, b, c, d = config['lateralFade']
    x = abs(points[:, 0])
    mask = smoothstep(a, b, x)*(1-smoothstep(c, d, x))
    a, b, c, d = config['verticalFade']
    return mask*smoothstep(a, b, points[:, 2])*(1-smoothstep(c, d, points[:, 2]))


def _moving_bone(name):
    return any(part in name for part in (' UpperArm', ' Forearm', ' Hand', ' Finger'))


def _pose_problem(points, body, data, config):
    faces = data['triangles']
    tri = points[faces]
    cross = np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0])
    area = np.linalg.norm(cross, axis=1)
    normal = cross/np.maximum(area[:, None], 1e-15)
    center = tri.mean(1)
    region = config['metricRegion']
    valid = ((abs(center[:, 0]) > region['absX'][0])
             & (abs(center[:, 0]) < region['absX'][1])
             & (center[:, 2] > region['z'][0])
             & (center[:, 2] < region['z'][1]))
    if config.get('includeAllUpperArmFaces', False):
        valid |= np.asarray([data['chosen'][kind]['name'].endswith('Upper Arm')
                             for kind in data['kinds']])
    valid &= ~data['caps']
    pivot = np.asarray([np.asarray(body['bones']['Bip01 '+('R' if p[0] > 0 else 'L')
                                               +' UpperArm']['world'])[:3, 3]
                        for p in points])
    deltas, rotations = {}, {}
    for angle in config['weightFit']['posesDegrees']:
        theta = np.radians(angle*np.sign(points[:, 0]))
        c, s = np.cos(theta), np.sin(theta)
        v = points-pivot
        deltas[angle] = (np.column_stack((c*v[:, 0]+s*v[:, 2], v[:, 1],
                                         -s*v[:, 0]+c*v[:, 2]))+pivot-points)
        theta = theta[faces].mean(1)
        c, s = np.cos(theta), np.sin(theta)
        matrix = np.zeros((len(faces), 3, 3))
        matrix[:, 0, 0] = matrix[:, 2, 2] = c
        matrix[:, 1, 1] = 1
        matrix[:, 0, 2], matrix[:, 2, 0] = s, -s
        rotations[angle] = matrix
    return dict(points=points, faces=faces, area=area, normal=normal, valid=valid,
                deltas=deltas, rotations=rotations)


def _pose_surface(weights, angle, problem):
    points = problem['points']+weights[:, None]*problem['deltas'][angle]
    tri = points[problem['faces']]
    u, v = tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0]
    cross = np.cross(u, v)
    w = weights[problem['faces']].mean(1)
    frame = np.eye(3)[None]*(1-w[:, None, None])+problem['rotations'][angle]*w[:, None, None]
    expected = np.linalg.solve(frame.transpose(0, 2, 1), problem['normal'][:, :, None])[:, :, 0]
    expected /= np.maximum(np.linalg.norm(expected, axis=1)[:, None], 1e-15)
    return points, tri, cross, expected


def _pose_metrics(weights, problem):
    result = {}
    valid = problem['valid']
    for angle in problem['deltas']:
        _, _, cross, expected = _pose_surface(weights, angle, problem)
        ratio = np.linalg.norm(cross, axis=1)/problem['area']
        oriented = (cross*expected).sum(1)/problem['area']
        result[str(angle)] = {
            'minimumAreaRatio': float(ratio[valid].min()),
            'p01AreaRatio': float(np.quantile(ratio[valid], .01)),
            'p10AreaRatio': float(np.quantile(ratio[valid], .1)),
            'medianAreaRatio': float(np.median(ratio[valid])),
            'minimumOrientedAreaRatio': float(oriented[valid].min()),
            'inwardOrientedFaces': int(np.count_nonzero(oriented[valid] < 0))}
    return result


def _fit_weights(old, mask, problem, data, config, maximum_delta=None):
    shape = config['weightFit']
    if maximum_delta is None:
        maximum_delta = shape['maximumArmWeightDelta']
    lower = np.maximum(0, old-maximum_delta*mask)
    upper = np.minimum(1, old+maximum_delta*mask)
    weights = old.copy()
    for _ in range(shape['harmonicIterations']):
        weights += mask*shape['harmonicStep']*(_neighbor_average(weights, data)-weights)
        weights = np.clip(weights, lower, upper)
        weights[mask == 0] = old[mask == 0]
    for _ in range(shape['constraintIterations']):
        delta, counts = np.zeros(len(weights)), np.zeros(len(weights))
        for angle in problem['deltas']:
            _, tri, cross, expected = _pose_surface(weights, angle, problem)
            u, v = tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0]
            oriented = (cross*expected).sum(1)/problem['area']
            ids = np.flatnonzero(problem['valid'] & (oriented < shape['minimumOrientedArea']))
            if not len(ids):
                continue
            gb, gc = np.cross(v[ids], expected[ids]), np.cross(expected[ids], u[ids])
            gradients = np.stack((-gb-gc, gb, gc), axis=1)
            faces = problem['faces'][ids]
            derivative = (gradients*problem['deltas'][angle][faces]).sum(2)/problem['area'][ids, None]
            support = mask[faces]
            denominator = (derivative**2*support).sum(1)+shape['denominatorEpsilon']
            step = ((shape['minimumOrientedArea']-oriented[ids])[:, None]
                    *derivative*support/denominator[:, None])
            for corner in range(3):
                np.add.at(delta, faces[:, corner], step[:, corner])
                np.add.at(counts, faces[:, corner], 1)
        step = np.clip(delta/np.maximum(counts, 1), -shape['maximumWeightStep'], shape['maximumWeightStep'])
        weights += step*shape['constraintRelaxation']
        weights = np.clip(weights, lower, upper)
    # Source float weights can sum to1±1e-7. Never normalize protected vertices.
    weights[mask == 0] = old[mask == 0]
    return weights

def _assign_joint_weights(data, fitted, mask, config, moving_bone=None,
                          moving_default_bone='UpperArm'):
    import copy
    if moving_bone is None:
        moving_bone = _moving_bone
    rows = data['weights']
    nodes = [rows[i] for i in data['first']]
    old = np.asarray([sum(v for name, v in row.items() if moving_bone(name)) for row in nodes])
    nonmoving = []
    for row in nodes:
        values = {name: v for name, v in row.items() if not moving_bone(name)}
        total = sum(values.values())
        nonmoving.append({name: v/total for name, v in values.items()} if total > 1e-8 else None)
    new = []
    tolerance = config['weightFit']['changedTolerance']
    for i, row in enumerate(nodes):
        if mask[i] == 0 or abs(fitted[i]-old[i]) < tolerance:
            new.append(row)
            continue
        side = 'R' if data['q'][i, 0] > 0 else 'L'
        arms = ({name: v/old[i] for name, v in row.items() if moving_bone(name)}
                if old[i] > 1e-8 else {'Bip01 '+side+' '+moving_default_bone: 1.})
        still = nonmoving[i]
        if still is None:
            candidates = [j for j, values in enumerate(nonmoving)
                          if values is not None and data['q'][i, 0]*data['q'][j, 0] > 0]
            nearest = min(candidates, key=lambda j: np.linalg.norm(data['q'][i]-data['q'][j]))
            still = nonmoving[nearest]
        values = {name: v*fitted[i] for name, v in arms.items()}
        values.update({name: v*(1-fitted[i]) for name, v in still.items()})
        values = {name: v for name, v in values.items() if v > 1e-12}
        total = sum(values.values())
        new.append({name: v/total for name, v in values.items()})
    offset, counts = 0, {}
    for row in data['chosen']:
        old_weights = copy.deepcopy(row['weights'])
        output = {name: [] for name in old_weights}
        changed = 0
        for i in range(len(row['vertices'])):
            values = new[data['inverse'][offset+i]]
            changed += values != rows[offset+i]
            for name, value in values.items():
                assert name in old_weights, (row['name'], name, 'New bone palette entry')
                output[name].append([i, value])
        if changed:
            row['sourceWeights'] = copy.deepcopy(row.get('sourceWeights', old_weights))
            row['weights'] = output
        counts[row['name']] = int(changed)
        offset += len(row['vertices'])
    return old, counts


def _fair_joint_geometry(data, config):
    shape = config['geometryFairing']
    if not shape['pairs']:
        return {'pairs': 0, 'positionsChanged': False, 'maximumDisplacement': 0.0}
    q = data['q'].copy()
    original = q.copy()
    mask = _joint_mask(q, shape)
    for _ in range(shape['pairs']):
        for amount in (shape['lambda'], shape['mu']):
            q += (_neighbor_average(q, data)-q)*(mask*amount)[:, None]
    # The closed fan centers follow their surrounding seam's mean motion.
    # They are not fitted to the outer skin, inset or deleted.
    centroids = original[data['triangles']].mean(1)
    for sign in (-1, 1):
        ids = np.flatnonzero(data['caps'] & (centroids[:, 0]*sign > 0))
        nodes = np.unique(data['triangles'][ids])
        boundary = nodes[data['degree'][nodes] > 0]
        interior = nodes[data['degree'][nodes] == 0]
        if len(interior):
            q[interior] += np.mean(q[boundary]-original[boundary], axis=0)
    p = data['p']+(q-original)[data['inverse']]
    faces, triangles = data['faces'], data['triangles']
    tri = p[faces]
    cross = np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0])
    lengths = np.linalg.norm(cross, axis=1)
    assert lengths.min() > config['minimumTriangleDoubleArea']
    face_normals = cross/lengths[:, None]
    outer, cap = np.zeros_like(q), np.zeros_like(q)
    for corner in range(3):
        a = tri[:, (corner+1)%3]-tri[:, corner]
        b = tri[:, (corner+2)%3]-tri[:, corner]
        denom = np.linalg.norm(a, axis=1)*np.linalg.norm(b, axis=1)
        angles = np.arccos(np.clip((a*b).sum(1)/np.maximum(denom, 1e-15), -1, 1))
        outside = ~data['caps']
        np.add.at(outer, triangles[outside, corner], face_normals[outside]*angles[outside, None])
        np.add.at(cap, triangles[~outside, corner], face_normals[~outside]*angles[~outside, None])
    cap_vertices = np.zeros(len(p), dtype=bool)
    cap_vertices[np.unique(faces[data['caps']])] = True
    outer_vertices = np.zeros(len(p), dtype=bool)
    outer_vertices[np.unique(faces[~data['caps']])] = True
    assert not np.any(cap_vertices & outer_vertices), 'Source cap shading lanes changed'
    target_normals = outer[data['inverse']]
    target_normals[cap_vertices] = cap[data['inverse']][cap_vertices]
    target_normals /= np.maximum(np.linalg.norm(target_normals, axis=1)[:, None], 1e-15)
    blend = mask[data['inverse']]
    normals = data['normals']*(1-blend[:, None])+target_normals*blend[:, None]
    normals /= np.maximum(np.linalg.norm(normals, axis=1)[:, None], 1e-15)
    normals[blend == 0] = data['normals'][blend == 0]
    oldtri = data['p'][faces]
    oldcross = np.cross(oldtri[:, 1]-oldtri[:, 0], oldtri[:, 2]-oldtri[:, 0])
    oldlength = np.linalg.norm(oldcross, axis=1)
    cosine = (oldcross*cross).sum(1)/np.maximum(oldlength*lengths, 1e-15)
    assert np.all(cosine > 0), 'Rest face facing inversion'
    offset = 0
    for row in data['chosen']:
        count = len(row['vertices'])
        row['vertices'] = p[offset:offset+count].tolist()
        row['normals'] = normals[offset:offset+count].tolist()
        offset += count
    maximum = float(np.linalg.norm(p-data['p'], axis=1).max())
    data['p'], data['q'], data['normals'] = p, q, normals
    return {'pairs': shape['pairs'], 'positionsChanged': True,
            'maximumDisplacement': maximum,
            'minimumRestTriangleAreaRatio': float((lengths/oldlength).min()),
            'minimumOldRestNormalCosine': float(cosine.min()),
            'normalFit': 'Geometric outer angle-weighted normals across welded skin seam; source cap lanes separate',
            'capsRetained': True}


def fit_shoulder_joints(body, config):
    """Pose-aware owned study fit; original weights retained as metadata.

    Coincident source seam weights already agree: this is a derivative/pose
    collapse repair, not seam averaging. Harmonic outer-root arm fractions are
    constrained by oriented surface area at45/75/-45 degrees around the actual
    fixed UpperArm pivots. Moving/nonmoving bone ratios are retained where
    defined, with existing-palette nearest-root fallback for rigid vertices.
    """
    import copy
    if not config.get('enabled', True):
        return copy.deepcopy(body), {'status': 'disabled'}
    target = copy.deepcopy(body)
    data = _joint_data(target, config)
    old = np.asarray([sum(v for name, v in data['weights'][i].items() if _moving_bone(name))
                      for i in data['first']])
    mask = _joint_mask(data['q'], config)
    mask *= 1-smoothstep(*config['sourceRigidArmFade'], old)
    before_problem = _pose_problem(data['q'].copy(), target, data, config)
    geometry_review = _fair_joint_geometry(data, config)
    problem = _pose_problem(data['q'], target, data, config)
    fitted = _fit_weights(old, mask, problem, data, config)
    _, counts = _assign_joint_weights(data, fitted, mask, config)
    review = {
        'status': 'IMPLEMENTED / owned study weights; native export/animation UNTESTED',
        'sourceSha256': target['sha256'], 'topologySha256': data['topologySha256'],
        'scope': 'Optional welded outer-surface geometry fairing, then re-solved harmonic arm fraction and oriented posed-area constraints',
        'geometryFit': geometry_review,
        'capsRetained': True, 'capFaceCount': int(data['caps'].sum()),
        'capFacesExcludedFromOuterFit': True, 'capsInsetOrDeleted': False,
        'coincidentSeamDiagnosis': 'Original weights already match; no source seam mismatch',
        'weightsRetained': False, 'sourceWeightsStored': True,
        'weightVerticesChangedByPart': counts, 'maximumArmWeightDelta': float(abs(fitted-old).max()),
        'existingBonePaletteOnly': True, 'positionsChanged': geometry_review['positionsChanged'],
        'topologyUVSkeletonBindUnchanged': True,
        'protectedWeightsOutsideSupportRetainedExactly': True,
        'sourceRigidArmFractionsRetainedExactlyAtOrAbove': config['sourceRigidArmFade'][1],
        'weightDeltaBoundsFollowC1Support': True,
        'supportAbsX': [config['lateralFade'][0], config['lateralFade'][3]],
        'supportZ': [config['verticalFade'][0], config['verticalFade'][3]],
        'poseMetricScope': 'Outer root triangles only; oriented area uses the local positive-determinant blended rotation frame, not old folded normals',
        'outerRootTriangles': int(problem['valid'].sum()),
        'before': _pose_metrics(old, before_problem), 'after': _pose_metrics(fitted, problem),
        'nativeWeightsExport': 'UNIMPLEMENTED; do not call the old source-weight NIF copier'}
    return target, review

