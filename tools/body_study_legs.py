"""Shared, study-only leg silhouette adjustment; no source or native writes.

Operate on already-morphed rest coordinates and every overlapping BODY part.
The fixed skeleton/foot endpoints stay where they are. Art section values live
in the caller's study profile, never in runtime gameplay balance.
"""
import numpy as np

from requiem_body import lobe, smoothstep


def _section(profile, key, z):
    """C1 monotone cubic Hermite interpolation without gain overshoot."""
    xs = np.asarray(profile['z'], dtype=float)
    ys = np.asarray(profile[key], dtype=float)
    h = np.diff(xs)
    slopes = np.diff(ys)/h
    tangents = np.r_[slopes[0], (slopes[:-1]+slopes[1:])*.5, slopes[-1]]
    for i, slope in enumerate(slopes):
        if slope == 0:
            tangents[i] = tangents[i+1] = 0
            continue
        if tangents[i]/slope < 0:
            tangents[i] = 0
        if tangents[i+1]/slope < 0:
            tangents[i+1] = 0
        length = (tangents[i]/slope)**2+(tangents[i+1]/slope)**2
        if length > 9:
            tangents[i] *= 3/np.sqrt(length)
            tangents[i+1] *= 3/np.sqrt(length)
    index = np.clip(np.searchsorted(xs, z)-1, 0, len(xs)-2)
    t = np.clip((z-xs[index])/h[index], 0, 1)
    return ((2*t**3-3*t*t+1)*ys[index]
            +(t**3-2*t*t+t)*h[index]*tangents[index]
            +(-2*t**3+3*t*t)*ys[index+1]
            +(t**3-t*t)*h[index]*tangents[index+1])


def leg_transition(points, config):
    """Trim the calf bulb and soften its knee bridge with a continuous field.

    Native part names do not determine the adjustment: coincident source skin
    and closure vertices receive identical coordinates. Source closure caps
    and coarse ring topology are retained, not hidden or called repaired.
    """
    p = np.asarray(points, dtype=float)
    if not config.get('enabled', True):
        return p.copy()
    x, y, z = p.T
    a, b, c, d = config['verticalFade']
    fade = smoothstep(a, b, z)*(1-smoothstep(c, d, z))
    start, end = np.asarray(config['axisStart']), np.asarray(config['axisEnd'])
    t = (z-start[2])/(end[2]-start[2])
    center_x = start[0]+t*(end[0]-start[0])
    center_y = start[1]+t*(end[1]-start[1])
    gain_x = (_section(config['sections'], 'scaleX', z)-1)*fade
    gain_y = (_section(config['sections'], 'scaleY', z)-1)*fade
    side = np.tanh(x/config['midlineSoftness'])
    q = p.copy()
    q[:, 0] += (x-side*center_x)*gain_x
    q[:, 1] += (y-center_y)*gain_y
    return q


def knee_coordinates(points, config):
    """Align the anterior knee skin with its unchanged native joint/foot.

    A bounded bilateral X shear moves the anterior prominence outward without
    rotating the leg, changing its sagittal profile, moving its posterior skin,
    or altering bones/binds/weights. Every overlapping BODY part sees the same
    coordinate field; the caller transports normals through its Jacobian.
    All support and displacement values belong to the study's art profile.
    """
    p = np.asarray(points, dtype=float)
    out = p.copy()
    if not config.get('enabled', False):
        return out
    shape = config['anteriorShift']
    x, y, z = p.T
    gain = lobe(abs(x), *shape['lateralLobe'])*lobe(z, *shape['zLobe'])
    gain *= smoothstep(*shape['anteriorFade'], y)
    out[:, 0] += np.sign(x)*shape['amount']*gain
    return out


def _calf_bone(name):
    return ' Calf' in name


def _knee_pose_problem(body, data, config):
    """Actual external skin, with the same sagittal calf turns as the gallery."""
    points, faces = data['q'], data['triangles']
    tri = points[faces]
    cross = np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0])
    area = np.linalg.norm(cross, axis=1)
    normal = cross/np.maximum(area[:, None], 1e-15)
    center = tri.mean(1)
    low, high = config['metricRegionZ']
    valid = (center[:, 2] > low) & (center[:, 2] < high) & ~data['caps']
    pivots = np.asarray([np.asarray(body['bones']['Bip01 '+('R' if p[0] > 0 else 'L')+
                                                 ' Calf']['world'])[:3, 3]
                         for p in points])
    deltas, rotations = {}, {}
    for angle in config['weightFit']['posesDegrees']:
        c, s = np.cos(np.radians(angle)), np.sin(np.radians(angle))
        rotation = np.asarray(((1, 0, 0), (0, c, -s), (0, s, c)))
        deltas[angle] = (points-pivots)@rotation.T+pivots-points
        rotations[angle] = np.broadcast_to(rotation, (len(faces), 3, 3))
    return dict(points=points, faces=faces, area=area, normal=normal, valid=valid,
                deltas=deltas, rotations=rotations)


def fit_knee_joints(body, config):
    """Refit the owned calf/thigh transition with the shared joint solver.

    Reuse the shoulder author's welded graph, bounded harmonic fit and oriented
    pose constraints. Only the moving bone group and rest pivots differ. This
    stage changes current skin weights on existing palette entries; source
    weights remain provenance, all geometry/normals/bones/endpoints stay exact.
    """
    import copy
    from body_study_shoulders import (_assign_joint_weights, _fit_weights,
                                      _joint_data, _pose_metrics)
    if not config.get('enabled', False):
        return copy.deepcopy(body), {'status': 'disabled'}
    target = copy.deepcopy(body)
    data = _joint_data(target, config)
    nodes = [data['weights'][i] for i in data['first']]
    old = np.asarray([sum(v for name, v in row.items() if _calf_bone(name))/sum(row.values())
                      for row in nodes])
    z = data['q'][:, 2]
    a, b, c, d = config['verticalFade']
    mask = smoothstep(a, b, z)*(1-smoothstep(c, d, z))
    a, b, c, d = config['rigidFractionFade']
    mask *= smoothstep(a, b, old)*(1-smoothstep(c, d, old))
    problem = _knee_pose_problem(target, data, config)
    fitted = _fit_weights(old, mask, problem, data, config,
                          maximum_delta=config['weightFit']['maximumCalfWeightDelta'])
    _, counts = _assign_joint_weights(data, fitted, mask, config,
                                      moving_bone=_calf_bone, moving_default_bone='Calf')
    offset = 0
    for old_row in body['meshes']:
        row = next(r for r in target['meshes'] if r['name'] == old_row['name'])
        assert old_row['vertices'] == row['vertices'] and old_row['normals'] == row['normals']
        if row['name'] not in config['parts']:
            assert old_row['weights'] == row['weights']
            continue
        allowed = mask[data['inverse'][offset:offset+len(row['vertices'])]] > 0
        for bone in set(old_row['weights']) | set(row['weights']):
            before, after = np.zeros(len(row['vertices'])), np.zeros(len(row['vertices']))
            for i, w in old_row['weights'].get(bone, []):
                before[i] = w
            for i, w in row['weights'].get(bone, []):
                after[i] = w
            np.testing.assert_array_equal(before[~allowed], after[~allowed], err_msg=(row['name'], bone))
        assert row['sourceWeights'] == old_row.get('sourceWeights', old_row['weights'])
        offset += len(row['vertices'])
    assert body['bones'] == target['bones']
    return target, {
        'status': 'IMPLEMENTED / bounded joint fitting; actual pose renders and native acceptance require separate review',
        'scope': 'Shared welded harmonic/oriented solver, calf versus existing thigh/pelvis groups; no geometry/normal/rig changes',
        'parts': config['parts'], 'topologySha256': data['topologySha256'],
        'closedCapFacesExcludedFromFit': int(data['caps'].sum()),
        'weightVerticesChangedByPart': counts,
        'maximumNormalizedCalfFractionDelta': float(abs(fitted-old).max()),
        'protectedWeightsOutsideSupportRetainedExactly': True,
        'supportZ': [config['verticalFade'][0], config['verticalFade'][-1]],
        'rigidFractionEndpoints': [config['rigidFractionFade'][0], config['rigidFractionFade'][-1]],
        'sourceWeightsStored': True, 'sourceProvenancePreserved': True,
        'existingBonePaletteOnly': True, 'geometryNormalsRigUVTopologyRetainedExactly': True,
        'before': _pose_metrics(old, problem), 'after': _pose_metrics(fitted, problem),
        'nativeWeightsExport': 'UNIMPLEMENTED; do not discard owned joint weights through the old native copier'}
